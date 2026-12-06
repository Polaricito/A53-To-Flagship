#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MOD_ROOT="$REPO_ROOT/lsposed-module"
BUILD_DIR="$MOD_ROOT/build"
OUT_APK="${1:-$REPO_ROOT/dist/A53-Flagship-LSPosed.apk}"

if [[ "$OUT_APK" != /* ]]; then
  OUT_APK="$REPO_ROOT/$OUT_APK"
fi

# Resolve Android SDK
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
if [ ! -d "$SDK" ]; then
  echo "ERROR: Android SDK directory not found ($SDK). Set ANDROID_HOME." >&2
  exit 1
fi

ANDROID_JAR=""
if [ -f "$SDK/platforms/android-35/android.jar" ]; then
  ANDROID_JAR="$SDK/platforms/android-35/android.jar"
else
  ANDROID_JAR="$(find "$SDK/platforms" -maxdepth 2 -name "android.jar" | sort -V | tail -n 1 || true)"
fi
if [ -z "$ANDROID_JAR" ] || [ ! -f "$ANDROID_JAR" ]; then
  echo "ERROR: No android.jar found under $SDK/platforms" >&2
  exit 1
fi

BT="$(find "$SDK/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n 1 || true)"
if [ -z "$BT" ] || [ ! -x "$BT/aapt2" ]; then
  echo "ERROR: Android build-tools not found under $SDK/build-tools" >&2
  exit 1
fi

echo "Using ANDROID_JAR=$ANDROID_JAR"
echo "Using BUILD_TOOLS=$BT"

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR/stubs" "$BUILD_DIR/classes" "$BUILD_DIR/dex" "$BUILD_DIR/res_flat"

# Ensure assets/xposed_init uses UTF-8 without BOM and LF
printf 'com.a53flagship.cts.CtsHook\n' > "$MOD_ROOT/assets/xposed_init"

# 1. Compile Xposed compileOnly stubs (never included in classes.dex)
mapfile -t STUB_FILES < <(find "$MOD_ROOT/xposed-stubs" -type f -name "*.java" | sort)
javac --release 11 -d "$BUILD_DIR/stubs" "${STUB_FILES[@]}"
jar cf "$BUILD_DIR/xposed-api.jar" -C "$BUILD_DIR/stubs" .

# 2. Compile module Java sources
mapfile -t SRC_FILES < <(find "$MOD_ROOT/src" -type f -name "*.java" | sort)
javac --release 11 -encoding UTF-8 \
  -cp "$ANDROID_JAR:$BUILD_DIR/xposed-api.jar" \
  -d "$BUILD_DIR/classes" \
  "${SRC_FILES[@]}"

# 3. Dex ONLY module classes
mapfile -t MOD_CLASSES < <(find "$BUILD_DIR/classes/com/a53flagship/cts" -maxdepth 1 -type f -name "*.class" | sort)
"$BT/d8" --min-api 34 --lib "$ANDROID_JAR" --output "$BUILD_DIR/dex" "${MOD_CLASSES[@]}"

# 4. Compile & link resources + assets
"$BT/aapt2" compile --dir "$MOD_ROOT/res" -o "$BUILD_DIR/res_flat"
mapfile -t FLAT_FILES < <(find "$BUILD_DIR/res_flat" -maxdepth 1 -type f -name "*.flat" | sort)
"$BT/aapt2" link -o "$BUILD_DIR/unsigned.apk" -I "$ANDROID_JAR" \
  --manifest "$MOD_ROOT/AndroidManifest.xml" \
  -A "$MOD_ROOT/assets" \
  "${FLAT_FILES[@]}"

# 5. Add classes.dex and zipalign
jar uf "$BUILD_DIR/unsigned.apk" -C "$BUILD_DIR/dex" classes.dex
"$BT/zipalign" -f -p 4 "$BUILD_DIR/unsigned.apk" "$BUILD_DIR/aligned.apk"

# 6. Keystore + sign
KS_PATH=""
KS_PASS="${KEYSTORE_PASSWORD:-a53cts123}"
KEY_PASS="${KEY_PASSWORD:-$KS_PASS}"
KS_ALIAS="${KEY_ALIAS:-a53cts}"

if [ -n "${KEYSTORE_BASE64:-}" ]; then
  KS_PATH="$BUILD_DIR/release.jks"
  printf '%s' "$KEYSTORE_BASE64" | base64 --decode > "$KS_PATH"
  echo "Signing APK with KEYSTORE_BASE64 secret (alias=$KS_ALIAS)"
else
  KS_PATH="$BUILD_DIR/ephemeral.jks"
  KS_PASS="a53cts123"
  KEY_PASS="a53cts123"
  KS_ALIAS="a53cts"
  keytool -genkeypair -keystore "$KS_PATH" \
    -storepass "$KS_PASS" -keypass "$KEY_PASS" -alias "$KS_ALIAS" \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=A53Flagship, OU=CI, O=Polaricito, L=NA, ST=NA, C=US" >/dev/null 2>&1
  echo "WARNING: KEYSTORE_BASE64 not set; signed with ephemeral CI keystore"
fi

mkdir -p "$(dirname "$OUT_APK")"
"$BT/apksigner" sign --ks "$KS_PATH" \
  --ks-pass "pass:$KS_PASS" \
  --key-pass "pass:$KEY_PASS" \
  --ks-key-alias "$KS_ALIAS" \
  --out "$OUT_APK" \
  "$BUILD_DIR/aligned.apk"

# 7. Verify APK signature and classes.dex contents
echo "=== APKSIGNER VERIFY ==="
"$BT/apksigner" verify --print-certs "$OUT_APK"

echo "=== DEXDUMP CLASSES ==="
DEX_CLASSES="$("$BT/dexdump" -f "$BUILD_DIR/dex/classes.dex" | grep "Class descriptor")"
echo "$DEX_CLASSES"

if echo "$DEX_CLASSES" | grep -q "de/robv/android/xposed"; then
  echo "ERROR: Xposed stub classes leaked into classes.dex!" >&2
  exit 1
fi
if ! echo "$DEX_CLASSES" | grep -q "Lcom/a53flagship/cts/CtsHook;"; then
  echo "ERROR: CtsHook missing from classes.dex!" >&2
  exit 1
fi

ls -lh "$OUT_APK"
