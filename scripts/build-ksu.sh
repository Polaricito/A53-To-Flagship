#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MOD_DIR="$REPO_ROOT/ksu-module"
OUT_ZIP="${1:-$REPO_ROOT/dist/A53-To-Flagship-OneUI8.zip}"

if [[ "$OUT_ZIP" != /* ]]; then
  OUT_ZIP="$REPO_ROOT/$OUT_ZIP"
fi

if [ ! -d "$MOD_DIR" ]; then
  echo "ERROR: KernelSU module directory not found: $MOD_DIR" >&2
  exit 1
fi

# 1. Normalize .sh and .prop files to Unix LF without UTF-8 BOM and verify
while IFS= read -r -d '' file; do
  python3 - "$file" <<'PY'
import sys
path = sys.argv[1]
raw = open(path, "rb").read()
if raw.startswith(b"\xef\xbb\xbf"):
    raw = raw[3:]
raw = raw.replace(b"\r\n", b"\n").replace(b"\r", b"\n")
open(path, "wb").write(raw)
check = open(path, "rb").read()
assert b"\r" not in check, f"CRLF still present in {path}"
PY
  echo "[LF OK] ${file#"$MOD_DIR"/}"
done < <(find "$MOD_DIR" -type f \( -name "*.sh" -o -name "*.prop" \) -print0)

# 2. Validate XML overlays
for xml_rel in \
  "system/etc/floating_feature.xml" \
  "files/vendor_floating_feature.xml" \
  "system/etc/sysconfig/com.google.android.mainline.patchlevel.2.xml"; do
  xml_path="$MOD_DIR/$xml_rel"
  python3 -c 'import sys, xml.etree.ElementTree as ET; ET.parse(sys.argv[1])' "$xml_path"
  echo "[XML OK] $xml_rel"
done

# 3. Package ZIP with root-relative paths
mkdir -p "$(dirname "$OUT_ZIP")"
rm -f "$OUT_ZIP"
(
  cd "$MOD_DIR"
  zip -r -9 "$OUT_ZIP" . -x "*/.DS_Store" -x ".DS_Store" >/dev/null
)

echo "=== ZIP CONTENTS ==="
unzip -l "$OUT_ZIP"
ls -lh "$OUT_ZIP"
