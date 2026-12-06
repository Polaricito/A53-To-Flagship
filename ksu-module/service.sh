#!/system/bin/sh
MODDIR="${0%/*}"
LOGFILE="/data/local/tmp/a53_flagship.log"

log_msg() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)] [service] $1" >> "$LOGFILE"
}

until [ "$(getprop sys.boot_completed)" = "1" ]; do
  sleep 1
done

ensure_bind() {
  local src="$1"
  local dst="$2"
  local ctx="$3"

  [ -f "$src" ] && [ -f "$dst" ] || return
  if cmp -s "$src" "$dst" 2>/dev/null; then
    return
  fi

  chmod 0644 "$src" 2>/dev/null
  command -v chcon >/dev/null 2>&1 && chcon "$ctx" "$src" 2>/dev/null

  if grep -q " $dst " /proc/mounts 2>/dev/null; then
    umount -l "$dst" 2>/dev/null
    log_msg "Unmounted previous bind in service.sh: $dst"
  fi

  if mount -o bind "$src" "$dst" 2>/dev/null; then
    log_msg "Bind applied in service.sh: $dst"
  else
    log_msg "ERROR binding in service.sh: $dst"
  fi
}

ensure_bind "$MODDIR/system/etc/floating_feature.xml" "/system/etc/floating_feature.xml" "u:object_r:system_file:s0"
ensure_bind "$MODDIR/files/vendor_floating_feature.xml" "/vendor/etc/floating_feature.xml" "u:object_r:vendor_configs_file:s0"
ensure_bind "$MODDIR/system/etc/sysconfig/com.google.android.mainline.patchlevel.2.xml" "/system/etc/sysconfig/com.google.android.mainline.patchlevel.2.xml" "u:object_r:system_file:s0"

set_prop_safe() {
  local key="$1"
  local val="$2"
  local cur
  cur=$(getprop "$key" 2>/dev/null)
  [ "$cur" = "$val" ] && return
  if [ -x /data/adb/ksud ]; then
    /data/adb/ksud resetprop "$key" "$val" 2>/dev/null
  elif command -v resetprop >/dev/null 2>&1; then
    resetprop -n "$key" "$val" 2>/dev/null || resetprop "$key" "$val" 2>/dev/null
  fi
  log_msg "Property applied (service): $key=$val"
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

if [ -w /proc/sys/vm/swappiness ]; then
  echo 80 > /proc/sys/vm/swappiness 2>/dev/null
fi
if [ -w /proc/sys/vm/vfs_cache_pressure ]; then
  echo 60 > /proc/sys/vm/vfs_cache_pressure 2>/dev/null
fi

# Enable Circle to Search entrypoints if unset
CTS_ENTRY=$(settings get secure search_all_entrypoints_enabled 2>/dev/null)
if [ -z "$CTS_ENTRY" ] || [ "$CTS_ENTRY" = "null" ]; then
  settings put secure search_all_entrypoints_enabled 1 2>/dev/null
  log_msg "Circle to Search: search_all_entrypoints_enabled=1 applied"
fi
TOUCH_SEARCH=$(settings get secure touch_and_hold_to_search 2>/dev/null)
if [ -z "$TOUCH_SEARCH" ] || [ "$TOUCH_SEARCH" = "null" ]; then
  settings put secure touch_and_hold_to_search 1 2>/dev/null
  log_msg "Circle to Search: touch_and_hold_to_search=1 applied"
fi

# Enable Android window-level blurs (Developer Options toggle)
WIN_BLUR=$(settings get global disable_window_blurs 2>/dev/null)
if [ "$WIN_BLUR" != "0" ]; then
  settings put global disable_window_blurs 0 2>/dev/null
  log_msg "Window-level blur: disable_window_blurs=0 applied"
fi

get_vol_state() {
  local target="$1"
  sm list-volumes public 2>/dev/null | while read -r v s _; do
    if [ "$v" = "$target" ]; then
      echo "$s"
      break
    fi
  done
}

cleanup_stale_sd_mounts() {
  local vol="$1"
  local vol_dev="${vol#public:}"
  local majmin
  majmin=$(echo "$vol_dev" | tr ',' ':')
  command -v nsenter >/dev/null 2>&1 || return

  for mi in /proc/[0-9]*/mountinfo; do
    [ -r "$mi" ] || continue
    if awk -v mm="$majmin" '$3 == mm {found=1; exit} END {exit !found}' "$mi" 2>/dev/null; then
      local pid="${mi#/proc/}"
      pid="${pid%/mountinfo}"
      for mp in $(awk -v mm="$majmin" '$3 == mm {print $5}' "$mi" 2>/dev/null); do
        if nsenter -t "$pid" -m -- umount -l "$mp" 2>/dev/null; then
          log_msg "Cleared stale SD mount ($majmin) in PID $pid: $mp"
        fi
      done
    fi
  done
}

retrigger_sd_uevents() {
  for blk in /sys/block/mmcblk*; do
    [ -d "$blk" ] || continue
    local dev_type=""
    [ -r "$blk/device/type" ] && dev_type=$(cat "$blk/device/type" 2>/dev/null)
    if [ "$dev_type" != "SD" ]; then
      continue
    fi
    local bname="${blk##*/}"
    [ -w "$blk/uevent" ] && echo change > "$blk/uevent" 2>/dev/null
    for part in "$blk/${bname}p"*; do
      [ -d "$part" ] || continue
      if [ -w "$part/uevent" ]; then
        echo change > "$part/uevent" 2>/dev/null
        echo add > "$part/uevent" 2>/dev/null
        log_msg "Triggered SD uevent on $part"
      fi
    done
  done
}

remount_sd_cards() {
  command -v sm >/dev/null 2>&1 || return
  sleep 4

  local vols
  vols=$(sm list-volumes public 2>/dev/null)
  [ -n "$vols" ] || return

  echo "$vols" | while read -r vol state uuid; do
    [ -n "$vol" ] || continue
    case "$vol" in
      public:*) ;;
      *) continue ;;
    esac

    if [ "$state" = "mounted" ]; then
      log_msg "SD already mounted: $vol ($uuid)"
      continue
    fi

    log_msg "SD in state '$state': $vol ($uuid). Clearing stale mounts..."
    cleanup_stale_sd_mounts "$vol"
    sm unmount "$vol" >/dev/null 2>&1
    sleep 1
    sm mount "$vol" >/dev/null 2>&1
    sleep 3

    local new_state
    new_state=$(get_vol_state "$vol")
    if [ "$new_state" = "mounted" ]; then
      log_msg "SD mounted after namespace cleanup: $vol"
      continue
    fi

    local attempt=1
    while [ "$attempt" -le 2 ]; do
      cleanup_stale_sd_mounts "$vol"
      retrigger_sd_uevents
      sleep 2
      sm mount "$vol" >/dev/null 2>&1
      sleep 3
      new_state=$(get_vol_state "$vol")
      if [ "$new_state" = "mounted" ]; then
        log_msg "SD mounted after uevent retrigger (attempt $attempt): $vol"
        break
      fi
      attempt=$((attempt + 1))
    done

    if [ "$new_state" != "mounted" ]; then
      log_msg "WARNING: SD $vol remained in state '$new_state'"
    fi
  done

  log_msg "SD summary -> $(sm list-volumes public 2>/dev/null | tr '\n' ';')"
}

remount_sd_cards

log_msg "Final state -> swappiness=$(cat /proc/sys/vm/swappiness 2>/dev/null) vfs_cache_pressure=$(cat /proc/sys/vm/vfs_cache_pressure 2>/dev/null) blur_prop=$(getprop ro.surface_flinger.supports_background_blur) blur_algo=$(getprop debug.renderengine.blur_algorithm) win_blur=$(settings get global disable_window_blurs 2>/dev/null) cdb_spa1=$(getprop ro.com.google.cdb.spa1) cts_entry=$(settings get secure search_all_entrypoints_enabled 2>/dev/null)"
