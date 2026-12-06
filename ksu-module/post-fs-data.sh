#!/system/bin/sh
MODDIR="${0%/*}"
LOGFILE="/data/local/tmp/a53_flagship.log"

log_msg() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)] [post-fs-data] $1" >> "$LOGFILE"
}

: > "$LOGFILE"
log_msg "Starting A53 to Flagship (One UI 8) v1.7 in $MODDIR"

bind_xml() {
  local src="$1"
  local dst="$2"
  local ctx="$3"

  if [ ! -f "$src" ] || [ ! -f "$dst" ]; then
    log_msg "SKIPPED: missing $src or $dst"
    return
  fi

  chmod 0644 "$src" 2>/dev/null
  if command -v chcon >/dev/null 2>&1; then
    chcon "$ctx" "$src" 2>/dev/null
  fi

  if cmp -s "$src" "$dst" 2>/dev/null; then
    log_msg "OK (already mounted/matches): $dst"
    return
  fi

  if grep -q " $dst " /proc/mounts 2>/dev/null; then
    umount -l "$dst" 2>/dev/null
    log_msg "Unmounted previous bind for $dst before updating"
  fi

  if mount -o bind "$src" "$dst" 2>/dev/null; then
    log_msg "OK (mount -o bind): $dst"
  else
    log_msg "ERROR mounting $dst"
  fi
}

bind_xml "$MODDIR/system/etc/floating_feature.xml" "/system/etc/floating_feature.xml" "u:object_r:system_file:s0"
bind_xml "$MODDIR/files/vendor_floating_feature.xml" "/vendor/etc/floating_feature.xml" "u:object_r:vendor_configs_file:s0"
bind_xml "$MODDIR/system/etc/sysconfig/com.google.android.mainline.patchlevel.2.xml" "/system/etc/sysconfig/com.google.android.mainline.patchlevel.2.xml" "u:object_r:system_file:s0"

set_prop_safe() {
  local key="$1"
  local val="$2"
  local cur
  cur=$(getprop "$key" 2>/dev/null)
  if [ "$cur" = "$val" ]; then
    return
  fi
  if [ -x /data/adb/ksud ]; then
    /data/adb/ksud resetprop "$key" "$val" 2>/dev/null
  elif command -v resetprop >/dev/null 2>&1; then
    resetprop -n "$key" "$val" 2>/dev/null || resetprop "$key" "$val" 2>/dev/null
  fi
  log_msg "Property applied: $key=$val (previous: '$cur')"
}

set_prop_safe "ro.surface_flinger.supports_background_blur" "1"
set_prop_safe "ro.sf.blurs_are_expensive" "0"
set_prop_safe "persist.sys.sf.disable_blurs" "0"
set_prop_safe "debug.renderengine.blur_algorithm" "kawase2"
set_prop_safe "ro.launcher.blur.appLaunch" "1"
set_prop_safe "ro.com.google.cdb.spa1" "bsxasm1"
set_prop_safe "ro.opa.eligible_device" "true"
set_prop_safe "persist.sys.activity_anim_perf_override" "true"
set_prop_safe "ro.surface_flinger.enable_frame_rate_override" "true"
set_prop_safe "debug.sf.latch_unsignaled" "1"
