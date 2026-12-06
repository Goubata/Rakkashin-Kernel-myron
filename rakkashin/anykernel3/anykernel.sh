### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers

### AnyKernel setup
# global properties
properties() { '
kernel.string=Rakkashin Kernel v3.2 for myron (POCO F8 Ultra / Redmi K90 Pro Max) | GKI 6.12.113 | KernelSU-Next v3.4.2 | by Rakkashin Goubata
do.devicecheck=1
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=myron
device.name2=
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties


### AnyKernel install
# boot shell variables
# myron ships init_boot, so boot only carries the kernel: swap Image, keep
# the rest of the installed boot image. That keeps whatever firmware is on
# the phone (HyperOS 3 or 4, any region): only the kernel changes.
BLOCK=boot;
IS_SLOT_DEVICE=auto;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

# boot install
split_boot; # skip ramdisk unpack/repack, GKI boot has no ramdisk to touch

flash_boot;
## end boot install


### Rakkashin Kernel Control module
# The zip carries the control module (rakkashin-control.zip), so one flash
# installs everything. Through KernelSU-Next (or Magisk) when flashed from
# Android; from a recovery it is staged in /data/adb/modules_update, which
# KernelSU-Next moves into place on the next boot. If neither works, install
# Rakkashin-Kernel-Control-*-myron.zip (released separately) as a module.
install_control_module() {
  local mz=$AKHOME/rakkashin-control.zip;
  local bb=$AKHOME/tools/busybox;
  local dest=/data/adb/modules_update/rakkashin;

  [ -f "$mz" ] || return 0;
  ui_print " " "Installing Rakkashin Kernel Control...";

  if $BOOTMODE; then
    if [ -x /data/adb/ksud ] && /data/adb/ksud module install "$mz" >/dev/null 2>&1; then
      ui_print "Control module installed (KernelSU-Next).";
      return 0;
    fi;
    if command -v magisk >/dev/null 2>&1 && magisk --install-module "$mz" >/dev/null 2>&1; then
      ui_print "Control module installed (Magisk).";
      return 0;
    fi;
  fi;

  # recovery, or no root manager answered: stage it for the next boot
  if [ -d /data/adb ] && touch /data/adb/.rk_w 2>/dev/null; then
    rm -f /data/adb/.rk_w;
    rm -rf "$dest";
    mkdir -p "$dest" && $bb unzip -oq "$mz" -d "$dest" && {
      find "$dest" -type d -exec chmod 0755 {} +;
      find "$dest" -type f -exec chmod 0644 {} +;
      chmod 0755 "$dest"/*.sh "$dest"/bin/* 2>/dev/null;
      chcon -R u:object_r:system_file:s0 "$dest" 2>/dev/null;
      mkdir -p /data/adb/modules/rakkashin;
      cp -f "$dest/module.prop" /data/adb/modules/rakkashin/module.prop;
      touch /data/adb/modules/rakkashin/update;
      ui_print "Control module staged; it becomes active after reboot.";
      return 0;
    };
  fi;

  ui_print "Couldn't install the control module here:";
  ui_print "install Rakkashin-Kernel-Control-*-myron.zip as a module.";
  return 0;
}
install_control_module;
