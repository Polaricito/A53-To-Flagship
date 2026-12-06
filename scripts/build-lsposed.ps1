param(
    [string]$OutputApk = (Join-Path (Split-Path -Parent $PSScriptRoot) "releases\A53-Flagship-LSPosed-v1.2.apk"),
    [string]$KeystorePath = "",
    [string]$KeystorePass = "a53cts123",
    [string]$KeyAlias = "a53cts"
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$modRoot = Join-Path $repoRoot "lsposed-module"
$buildDir = Join-Path $modRoot "build"

# Resolve JDK
$jdk = $env:JAVA_HOME
if ([string]::IsNullOrWhiteSpace($jdk) -or !(Test-Path (Join-Path $jdk "bin\javac.exe"))) {
    $studioJbr = "C:\Program Files\Android\Android Studio\jbr"
    if (Test-Path (Join-Path $studioJbr "bin\javac.exe")) {
        $jdk = $studioJbr
    } else {
        throw "JDK 11+ not found. Set JAVA_HOME to your JDK directory."
    }
}
$env:JAVA_HOME = $jdk
$env:PATH = "$(Join-Path $jdk 'bin');$env:PATH"

# Resolve Android SDK
$sdk = $env:ANDROID_HOME
if ([string]::IsNullOrWhiteSpace($sdk)) { $sdk = $env:ANDROID_SDK_ROOT }
if ([string]::IsNullOrWhiteSpace($sdk)) { $sdk = Join-Path $env:LOCALAPPDATA "Android\Sdk" }
if (!(Test-Path $sdk)) { throw "Android SDK not found. Set ANDROID_HOME." }

$androidJar = Get-ChildItem -Path (Join-Path $sdk "platforms") -Filter "android.jar" -Recurse |
    Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
if (-not $androidJar) { throw "No android.jar found under $sdk\platforms" }

$bt = Get-ChildItem -Path (Join-Path $sdk "build-tools") -Directory |
    Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty FullName
if (-not $bt) { throw "No build-tools directory found under $sdk\build-tools" }

# Clean build directory
if (Test-Path $buildDir) { Remove-Item -Recurse -Force $buildDir }
New-Item -ItemType Directory -Force -Path `
    (Join-Path $buildDir "stubs"), `
    (Join-Path $buildDir "classes"), `
    (Join-Path $buildDir "dex"), `
    (Join-Path $buildDir "res_flat") | Out-Null

# Normalize assets/xposed_init
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText((Join-Path $modRoot "assets\xposed_init"), "com.a53flagship.cts.CtsHook`n", $utf8NoBom)

# 1. Compile Xposed compileOnly stubs
$stubFiles = Get-ChildItem -Recurse -Filter "*.java" (Join-Path $modRoot "xposed-stubs") | ForEach-Object { $_.FullName }
& (Join-Path $jdk "bin\javac.exe") --release 11 -d (Join-Path $buildDir "stubs") @stubFiles
if ($LASTEXITCODE -ne 0) { throw "javac stubs failed: $LASTEXITCODE" }
& (Join-Path $jdk "bin\jar.exe") cf (Join-Path $buildDir "xposed-api.jar") -C (Join-Path $buildDir "stubs") .
if ($LASTEXITCODE -ne 0) { throw "jar stubs failed: $LASTEXITCODE" }

# 2. Compile module sources
$srcFiles = Get-ChildItem -Recurse -Filter "*.java" (Join-Path $modRoot "src") | ForEach-Object { $_.FullName }
& (Join-Path $jdk "bin\javac.exe") --release 11 -encoding UTF-8 `
    -cp "$androidJar;$(Join-Path $buildDir 'xposed-api.jar')" `
    -d (Join-Path $buildDir "classes") @srcFiles
if ($LASTEXITCODE -ne 0) { throw "javac module failed: $LASTEXITCODE" }

# 3. Dex ONLY module classes (never include stubs)
$modClasses = Get-ChildItem -Filter "*.class" (Join-Path $buildDir "classes\com\a53flagship\cts") | ForEach-Object { $_.FullName }
& (Join-Path $bt "d8.bat") --min-api 34 --lib $androidJar --output (Join-Path $buildDir "dex") @modClasses
if ($LASTEXITCODE -ne 0) { throw "d8 failed: $LASTEXITCODE" }

# 4. Compile & link resources + assets
& (Join-Path $bt "aapt2.exe") compile --dir (Join-Path $modRoot "res") -o (Join-Path $buildDir "res_flat")
if ($LASTEXITCODE -ne 0) { throw "aapt2 compile failed: $LASTEXITCODE" }
$flatFiles = Get-ChildItem -Filter "*.flat" (Join-Path $buildDir "res_flat") | ForEach-Object { $_.FullName }
& (Join-Path $bt "aapt2.exe") link -o (Join-Path $buildDir "unsigned.apk") -I $androidJar `
    --manifest (Join-Path $modRoot "AndroidManifest.xml") -A (Join-Path $modRoot "assets") @flatFiles
if ($LASTEXITCODE -ne 0) { throw "aapt2 link failed: $LASTEXITCODE" }

# 5. Add classes.dex and zipalign
& (Join-Path $jdk "bin\jar.exe") uf (Join-Path $buildDir "unsigned.apk") -C (Join-Path $buildDir "dex") classes.dex
if ($LASTEXITCODE -ne 0) { throw "jar uf failed: $LASTEXITCODE" }
& (Join-Path $bt "zipalign.exe") -f -p 4 (Join-Path $buildDir "unsigned.apk") (Join-Path $buildDir "aligned.apk")
if ($LASTEXITCODE -ne 0) { throw "zipalign failed: $LASTEXITCODE" }

# 6. Keystore + sign
if ([string]::IsNullOrWhiteSpace($KeystorePath)) {
    $KeystorePath = Join-Path $buildDir "debug-a53cts.jks"
    & (Join-Path $jdk "bin\keytool.exe") -genkeypair -keystore $KeystorePath `
        -storepass $KeystorePass -keypass $KeystorePass -alias $KeyAlias `
        -keyalg RSA -keysize 2048 -validity 10000 `
        -dname "CN=A53Flagship, OU=Dev, O=Polaricito, L=NA, ST=NA, C=US"
    if ($LASTEXITCODE -ne 0) { throw "keytool failed: $LASTEXITCODE" }
}

$outParent = Split-Path -Parent $OutputApk
if (!(Test-Path $outParent)) { New-Item -ItemType Directory -Force -Path $outParent | Out-Null }

& (Join-Path $bt "apksigner.bat") sign --ks $KeystorePath `
    --ks-pass "pass:$KeystorePass" --key-pass "pass:$KeystorePass" `
    --ks-key-alias $KeyAlias --out $OutputApk (Join-Path $buildDir "aligned.apk")
if ($LASTEXITCODE -ne 0) { throw "apksigner sign failed: $LASTEXITCODE" }

& (Join-Path $bt "apksigner.bat") verify --print-certs $OutputApk
if ($LASTEXITCODE -ne 0) { throw "apksigner verify failed: $LASTEXITCODE" }

Get-Item $OutputApk | Select-Object FullName, Length
