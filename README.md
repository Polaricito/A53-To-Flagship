# A53 to Flagship (One UI 8)

Flagship One UI experience tweaks for the **Samsung Galaxy A53 5G** (`SM-A536E` / `a53x`, Exynos 1280 `s5e8825`) running **One UI 8.0 (Android 16)** with **KernelSU** and **Vector / LSPosed**.

This project pairs a **KernelSU module (`v1.7`)** with a unified **Vector / LSPosed module (`v1.2`)** so you get lightweight live blur, window-level blur, flagship animations, Full AOD with subject cutout / erase background, native Google Circle to Search, and Soft Reboot fixes without heavy ROM flashes.

---

## Features

### KernelSU Module (`releases/A53-To-Flagship-OneUI8-v1.7.zip`)
- **Lightweight Live Blur (`kawase2`) & Window-Level Blur:** Enables real-time background blur and app-launch blur (`ro.surface_flinger.supports_background_blur=1`, `ro.sf.blurs_are_expensive=0`, `persist.sys.sf.disable_blurs=0`, `ro.launcher.blur.appLaunch=1`) using SurfaceFlinger's **Kawase2 dual-filtering** algorithm (`debug.renderengine.blur_algorithm=kawase2`) and explicitly enables Android's window-level blur setting (`settings put global disable_window_blurs 0`).
- **High-End Animations & Transitions:** Unlocks `HighEnd` launcher animations (`SEC_FLOATING_FEATURE_LAUNCHER_CONFIG_ANIMATION_TYPE=HighEnd`), 3D surface transitions, and `persist.sys.activity_anim_perf_override=true`.
- **Full AOD & Lockscreen Polish:** Enables `aodversion=7,clocktransition`, AOD brightness transition (`SEC_FLOATING_FEATURE_LCD_CONFIG_AOD_BRIGHTNESS_ANIMATION=1`), and native subject cutout / erase background support (`SEC_FLOATING_FEATURE_COMMON_DISABLE_NATIVE_AI=FALSE`).
- **Native Circle to Search System Flags:** Adds `com.google.android.feature.CONTEXTUAL_SEARCH` sysconfig XML, `SEC_FLOATING_FEATURE_COMMON_SUPPORT_AI_AGENT=TRUE`, `ro.com.google.cdb.spa1=bsxasm1`, `ro.opa.eligible_device=true`, and secures entry-point flags (`search_all_entrypoints_enabled=1`, `touch_and_hold_to_search=1`).
- **Performance & Memory Tuning:** Sets `vm.swappiness=80`, `vm.vfs_cache_pressure=60`, `debug.sf.latch_unsignaled=1`, and floating feature performance toggles.
- **Automatic SD Card Remount After Soft Reboot:** Clears stale namespace bind mounts via `nsenter` + `umount -l` and retriggers SD uevents before calling `sm mount` so external SD cards come back online automatically after KernelSU Jailbreak Mode Soft Reboots.

### LSPosed / Vector Module (`releases/A53-Flagship-LSPosed-v1.2.apk`)
- **Native Circle to Search Enabler (`android` / System Framework):** Intercepts lookups for `config_defaultContextualSearchPackageName` (`0x0104032b`), forces `SystemServer.deviceHasConfigString` to `true`, and resolves `com.google.android.googlequicksearchbox` in `ContextualSearchManagerService` so One UI's native `SearcleManager` launches Google Circle to Search cleanly (instead of only vibrating due to a null `ContextualSearchManager`).
- **Lite Live Blur Radius Scaler (`com.android.systemui` & `com.sec.android.app.launcher`):** Scales heavy One UI blur radii across `SemBlurInfo$Builder.build`, `SurfaceControl$Transaction.setBackgroundBlurRadius`, `WindowManager.LayoutParams.setBlurBehindRadius`, and `RenderEffect.createBlurEffect` (preserving small UI shadows `< 8f`) to eliminate Mali-G68 GPU frame drops.
- **On-Device Presets App (`A53 Flagship Tweaks`):** Simple dark-mode UI backed by `XSharedPreferences` to switch blur intensity live without a PC:
  - **35%** — Ultra Light (Max Smoothness)
  - **50%** — Soft *(Recommended default)*
  - **70%** — Balanced
  - **100%** — Stock (No Reduction)

---

## Requirements

- **Device:** Samsung Galaxy A53 5G (`SM-A536E` / `a53x`, Exynos 1280)
- **Firmware:** One UI 8.0 / Android 16 (tested on `A536EXXUOGZI3`, `ro.build.version.oneui=80000`)
- **Root:** KernelSU (including Jailbreak Mode / `late-load` + Soft Reboot)
- **Framework:** Zygisk (e.g. `zygisksu`) + **Vector** / LSPosed

---

## Installation

1. Download both release files from [`releases/`](releases/):
   - `A53-To-Flagship-OneUI8-v1.7.zip`
   - `A53-Flagship-LSPosed-v1.2.apk`
2. Open **KernelSU Manager** → **Modules** → **Install**, and flash `A53-To-Flagship-OneUI8-v1.7.zip` *(wait to reboot until step 4)*.
3. Install `A53-Flagship-LSPosed-v1.2.apk`.
4. Open **Vector (LSPosed)** → **Modules** → enable **A53 Flagship Tweaks** and check **all 3 scopes**:
   - **System Framework (`android`)** — Circle to Search
   - **System UI (`com.android.systemui`)** — Quick Panel, Lockscreen & Volume
   - **One UI Home (`com.sec.android.app.launcher`)** — Folders, Edge Panel & App Launch
5. Perform **one Soft Reboot** from KernelSU Manager.
6. *(Optional)* Open **A53 Flagship Tweaks** from your app drawer to adjust blur intensity (`35% / 50% / 70% / 100%`). Lock and unlock the screen once to refresh cached views.

---

## Important Notes & Troubleshooting

- **Window-Level Blur & Power Saving Mode:** Android's `BlurController` automatically disables cross-window / window-level blurs (`mBlurEnabled=false`) whenever **Power Saving Mode (`low_power=1`)** is turned on. If window-level blur appears disabled, make sure **Power Saving Mode is turned off** in Samsung Settings / Quick Panel (this module already sets `disable_window_blurs=0` for Developer Options).
- **Do not chain rapid Soft Reboots:** On Exynos 1280, `vendor.fps_hal` uses a crash watchdog that can trigger an automatic full reboot if Soft Reboot is invoked repeatedly in quick succession. One Soft Reboot after setup is enough.
- **Firmware Scope:** The bundled `floating_feature.xml` and `vendor_floating_feature.xml` files are derived from `SM-A536E` One UI 8.0 (`A536EXXUOGZI3`). Verify compatibility before using on another firmware base or variant.
- **Root-Sensitive Apps:** This project focuses strictly on One UI flagship UX features and performance. Apps with strict anti-tamper / integrity checks (such as some games or banking apps) may still close on a rooted device independently of these modules.

---

## Building from Source

Both modules can be built cleanly without Gradle using Android SDK Build-Tools and JDK 11+:

### Windows (PowerShell 5.1+)
```powershell
# Package the KernelSU module ZIP
.\scripts\build-ksu.ps1

# Compile, dex, align, and sign the Vector/LSPosed APK
# (If -KeystorePath is omitted, a temporary debug keystore is created in lsposed-module\build\)
.\scripts\build-lsposed.ps1
```

Environment variables supported by `scripts\build-lsposed.ps1`:
- `JAVA_HOME` (or Android Studio JBR at `C:\Program Files\Android\Android Studio\jbr`)
- `ANDROID_HOME` / `ANDROID_SDK_ROOT` (defaults to `$env:LOCALAPPDATA\Android\Sdk`)

### Linux / macOS (Bash)
```bash
chmod +x scripts/build-ksu.sh scripts/build-lsposed.sh
./scripts/build-ksu.sh dist/A53-To-Flagship-OneUI8.zip
./scripts/build-lsposed.sh dist/A53-Flagship-LSPosed.apk
```

---

## Automated Releases (GitHub Actions CI/CD)

- **CI Build (`.github/workflows/build.yml`):** Runs on every push/PR to `main`, compiles both the KernelSU ZIP and the LSPosed APK, verifies `classes.dex` and APK signature, generates `SHA256SUMS.txt`, and uploads artifacts.
- **Auto-Release (`.github/workflows/release.yml`):** Triggered automatically whenever a `v*` tag is pushed (or created when publishing a new Release in GitHub UI), or manually via `workflow_dispatch`. It compiles fresh artifacts named after the tag (`A53-To-Flagship-OneUI8-<tag>.zip`, `A53-Flagship-LSPosed-<tag>.apk`, `SHA256SUMS.txt`) and attaches them to the GitHub Release.
- **Optional Release Signing Secrets:** Add `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, and `KEY_PASSWORD` in **Settings → Secrets and variables → Actions** to sign CI/release APKs with your persistent release keystore instead of an ephemeral CI certificate.

---

## Repository Structure

```text
.
├── ksu-module/           # KernelSU module source (floating_feature, props, scripts)
├── lsposed-module/       # Vector/LSPosed module Java source, manifest, resources & stubs
├── releases/             # Prebuilt KernelSU ZIP (v1.7) & signed LSPosed APK (v1.2)
├── scripts/              # Reproducible PowerShell build & packaging scripts
├── LICENSE               # MIT License
└── README.md
```

---

## License

Released under the [MIT License](LICENSE). Use at your own risk; always keep stock backups before modifying system overlays or properties.
