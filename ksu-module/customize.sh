#!/system/bin/sh

ui_print "=============================================="
ui_print "  A53 to Flagship (One UI 8) - SM-A536E"
ui_print "=============================================="

DEVICE=$(getprop ro.product.device)
ONEUI=$(getprop ro.build.version.oneui)

if [ "$DEVICE" != "a53x" ]; then
  ui_print "! Warning: Detected device '$DEVICE' (expected: a53x)."
  ui_print "! Continuing anyway..."
fi

if [ "$ONEUI" != "80000" ]; then
  ui_print "! Warning: Detected One UI version '$ONEUI' (expected: 80000 / One UI 8.0)."
fi

ui_print "- Setting module permissions..."
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755

if command -v chcon >/dev/null 2>&1; then
  chcon -R u:object_r:system_file:s0 "$MODPATH/system" 2>/dev/null
  chcon u:object_r:vendor_configs_file:s0 "$MODPATH/files/vendor_floating_feature.xml" 2>/dev/null
fi

ui_print "----------------------------------------------"
ui_print "  Installation complete."
ui_print "  IMPORTANT (KernelSU Jailbreak Mode):"
ui_print "  Run a 'Soft Reboot' from KernelSU Manager"
ui_print "  so SystemUI and One UI Home reload all"
ui_print "  changes (Live Blur, animations, and tweaks)."
ui_print "=============================================="
