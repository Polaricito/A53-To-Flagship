#!/system/bin/sh
MODDIR="${0%/*}"
echo "=== A53 to Flagship (One UI 8) v1.7 - Diagnostics ==="
echo ""

SYS_SRC="$MODDIR/system/etc/floating_feature.xml"
VND_SRC="$MODDIR/files/vendor_floating_feature.xml"
CTS_SRC="$MODDIR/system/etc/sysconfig/com.google.android.mainline.patchlevel.2.xml"
SYS_XML="/system/etc/floating_feature.xml"
VND_XML="/vendor/etc/floating_feature.xml"
CTS_XML="/system/etc/sysconfig/com.google.android.mainline.patchlevel.2.xml"
NEED_SOFT_REBOOT=0

remount_xml_if_needed() {
  local src="$1"
  local dst="$2"
  local ctx="$3"
  [ -f "$src" ] && [ -f "$dst" ] || return
  if ! cmp -s "$src" "$dst" 2>/dev/null; then
    chmod 0644 "$src" 2>/dev/null
    command -v chcon >/dev/null 2>&1 && chcon "$ctx" "$src" 2>/dev/null
    if grep -q " $dst " /proc/mounts 2>/dev/null; then
      umount -l "$dst" 2>/dev/null
    fi
    if mount -o bind "$src" "$dst" 2>/dev/null; then
      echo "[OK] Re-mounted $dst with current module version"
      NEED_SOFT_REBOOT=1
    else
      echo "[!!] Could not re-mount $dst"
    fi
  fi
}

remount_xml_if_needed "$SYS_SRC" "$SYS_XML" "u:object_r:system_file:s0"
remount_xml_if_needed "$VND_SRC" "$VND_XML" "u:object_r:vendor_configs_file:s0"
remount_xml_if_needed "$CTS_SRC" "$CTS_XML" "u:object_r:system_file:s0"

if grep -q "<SEC_FLOATING_FEATURE_GRAPHICS_SUPPORT_3D_SURFACE_TRANSITION_FLAG>TRUE</SEC_FLOATING_FEATURE_GRAPHICS_SUPPORT_3D_SURFACE_TRANSITION_FLAG>" "$SYS_XML" 2>/dev/null; then
  echo "[OK] 3D_SURFACE_TRANSITION_FLAG = TRUE (system)"
else
  echo "[!!] 3D_SURFACE_TRANSITION_FLAG NOT active in $SYS_XML"
fi

if grep -q "<SEC_FLOATING_FEATURE_LAUNCHER_CONFIG_ANIMATION_TYPE>HighEnd</SEC_FLOATING_FEATURE_LAUNCHER_CONFIG_ANIMATION_TYPE>" "$SYS_XML" 2>/dev/null; then
  echo "[OK] LAUNCHER_CONFIG_ANIMATION_TYPE = HighEnd (system)"
else
  echo "[!!] LAUNCHER_CONFIG_ANIMATION_TYPE is NOT HighEnd in $SYS_XML"
fi

if grep -q "<SEC_FLOATING_FEATURE_LAUNCHER_CONFIG_ANIMATION_TYPE>HighEnd</SEC_FLOATING_FEATURE_LAUNCHER_CONFIG_ANIMATION_TYPE>" "$VND_XML" 2>/dev/null; then
  echo "[OK] LAUNCHER_CONFIG_ANIMATION_TYPE = HighEnd (vendor)"
else
  echo "[!!] LAUNCHER_CONFIG_ANIMATION_TYPE is NOT HighEnd in $VND_XML"
fi

if grep -q "<SEC_FLOATING_FEATURE_COMMON_DISABLE_NATIVE_AI>FALSE</SEC_FLOATING_FEATURE_COMMON_DISABLE_NATIVE_AI>" "$SYS_XML" 2>/dev/null; then
  echo "[OK] COMMON_DISABLE_NATIVE_AI = FALSE (AOD Erase Background)"
else
  echo "[!!] COMMON_DISABLE_NATIVE_AI is NOT FALSE"
fi

if grep -q "<SEC_FLOATING_FEATURE_FRAMEWORK_CONFIG_AOD_ITEM>aodversion=7,clocktransition</SEC_FLOATING_FEATURE_FRAMEWORK_CONFIG_AOD_ITEM>" "$SYS_XML" 2>/dev/null; then
  echo "[OK] FRAMEWORK_CONFIG_AOD_ITEM = aodversion=7,clocktransition"
else
  echo "[!!] FRAMEWORK_CONFIG_AOD_ITEM missing clocktransition"
fi

if grep -q "<SEC_FLOATING_FEATURE_COMMON_SUPPORT_AI_AGENT>TRUE</SEC_FLOATING_FEATURE_COMMON_SUPPORT_AI_AGENT>" "$SYS_XML" 2>/dev/null; then
  echo "[OK] COMMON_SUPPORT_AI_AGENT = TRUE (Circle to Search)"
else
  echo "[!!] COMMON_SUPPORT_AI_AGENT NOT active in $SYS_XML"
fi

if pm list features 2>/dev/null | grep -q "feature:com.google.android.feature.CONTEXTUAL_SEARCH"; then
  echo "[OK] System feature CONTEXTUAL_SEARCH declared"
else
  echo "[!!] Feature CONTEXTUAL_SEARCH not loaded in PackageManager yet (requires Soft Reboot)"
  NEED_SOFT_REBOOT=1
fi

CTS_ENTRY=$(settings get secure search_all_entrypoints_enabled 2>/dev/null)
TOUCH_SEARCH=$(settings get secure touch_and_hold_to_search 2>/dev/null)
CDB_SPA1=$(getprop ro.com.google.cdb.spa1)
echo "- ro.com.google.cdb.spa1                      = ${CDB_SPA1:-<empty>}"
echo "- search_all_entrypoints_enabled              = ${CTS_ENTRY:-<empty>}"
echo "- touch_and_hold_to_search                    = ${TOUCH_SEARCH:-<empty>}"

BLUR_PROP=$(getprop ro.surface_flinger.supports_background_blur)
BLUR_EXP=$(getprop ro.sf.blurs_are_expensive)
BLUR_ALGO=$(getprop debug.renderengine.blur_algorithm)
WIN_BLUR=$(settings get global disable_window_blurs 2>/dev/null)
ANIM_PROP=$(getprop persist.sys.activity_anim_perf_override)
LOW_POWER=$(settings get global low_power 2>/dev/null)
SWAP_VAL=$(cat /proc/sys/vm/swappiness 2>/dev/null)
VFS_VAL=$(cat /proc/sys/vm/vfs_cache_pressure 2>/dev/null)

echo ""
echo "Active properties:"
echo "- ro.surface_flinger.supports_background_blur = ${BLUR_PROP:-<empty>}"
echo "- ro.sf.blurs_are_expensive                   = ${BLUR_EXP:-<empty>}"
echo "- debug.renderengine.blur_algorithm           = ${BLUR_ALGO:-<empty>}"
echo "- settings global disable_window_blurs        = ${WIN_BLUR:-<unset>} (0 = enabled)"
echo "- persist.sys.activity_anim_perf_override     = ${ANIM_PROP:-<empty>}"
echo "- settings global low_power (Power Saving)    = ${LOW_POWER:-<empty>}"
echo "- vm.swappiness                               = ${SWAP_VAL:-<n/a>}"
echo "- vm.vfs_cache_pressure                       = ${VFS_VAL:-<n/a>}"
if [ "$WIN_BLUR" != "0" ]; then
  settings put global disable_window_blurs 0 2>/dev/null
  echo "  [FIXED] Applied settings put global disable_window_blurs 0"
fi
if [ "$LOW_POWER" = "1" ]; then
  echo "  [WARN] Power Saving Mode is ON (low_power=1): Android forces window-level blurs OFF and caps refresh rate at 60 Hz."
fi
echo ""

cleanup_stale_sd_mounts() {
  local vol="$1"
  local vol_dev="${vol#public:}"
  local majmin
  majmin=$(echo "$vol_dev" | tr ',' ':')
  local freed=0
  command -v nsenter >/dev/null 2>&1 || return

  for mi in /proc/[0-9]*/mountinfo; do
    [ -r "$mi" ] || continue
    if awk -v mm="$majmin" '$3 == mm {found=1; exit} END {exit !found}' "$mi" 2>/dev/null; then
      local pid="${mi#/proc/}"
      pid="${pid%/mountinfo}"
      for mp in $(awk -v mm="$majmin" '$3 == mm {print $5}' "$mi" 2>/dev/null); do
        if nsenter -t "$pid" -m -- umount -l "$mp" 2>/dev/null; then
          echo "  - Cleared stale mount in PID $pid: $mp"
          freed=$((freed + 1))
        fi
      done
    fi
  done
  [ "$freed" -eq 0 ] && echo "  - No stale mounts blocking $majmin"
}

echo "SD Card status:"
if command -v sm >/dev/null 2>&1; then
  SD_VOLS=$(sm list-volumes public 2>/dev/null)
  if [ -z "$SD_VOLS" ]; then
    echo "- No SD card detected"
  else
    echo "$SD_VOLS" | while read -r vol state uuid; do
      [ -n "$vol" ] || continue
      echo "- $vol: $state ($uuid)"
      if [ "$state" != "mounted" ]; then
        echo "  Attempting to mount $vol..."
        cleanup_stale_sd_mounts "$vol"
        sm unmount "$vol" >/dev/null 2>&1
        sleep 1
        sm mount "$vol" >/dev/null 2>&1
        sleep 2
        NEW_STATE=$(sm list-volumes public 2>/dev/null | while read -r v2 s2 _; do [ "$v2" = "$vol" ] && echo "$s2" && break; done)
        if [ "$NEW_STATE" != "mounted" ]; then
          for blk in /sys/block/mmcblk*; do
            [ -d "$blk" ] || continue
            [ "$(cat "$blk/device/type" 2>/dev/null)" = "SD" ] || continue
            bname="${blk##*/}"
            [ -w "$blk/uevent" ] && echo change > "$blk/uevent" 2>/dev/null
            for part in "$blk/${bname}p"*; do
              [ -w "$part/uevent" ] && { echo change > "$part/uevent" 2>/dev/null; echo add > "$part/uevent" 2>/dev/null; }
            done
          done
          sleep 2
          sm mount "$vol" >/dev/null 2>&1
          sleep 2
          NEW_STATE=$(sm list-volumes public 2>/dev/null | while read -r v2 s2 _; do [ "$v2" = "$vol" ] && echo "$s2" && break; done)
        fi
        echo "  Mount result for $vol -> ${NEW_STATE:-unknown}"
      fi
    done
  fi
fi
echo ""

if [ "$NEED_SOFT_REBOOT" = "1" ] || [ "$BLUR_PROP" != "1" ] || [ "$BLUR_ALGO" != "kawase2" ] || [ "$BLUR_EXP" != "0" ] || [ "$CDB_SPA1" != "bsxasm1" ] || ! grep -q "HighEnd" "$SYS_XML" 2>/dev/null; then
  echo "NOTICE: Mount updated or features/properties still need reload."
  echo "Run a 'Soft Reboot' from KernelSU Manager to apply everything."
else
  echo "All features active and up to date."
fi
