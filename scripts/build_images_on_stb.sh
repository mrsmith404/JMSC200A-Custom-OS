#!/system/bin/sh
set -e

BASE="/data/local/tmp/rom_build"
STAGE="$BASE/stage"
[ -d "$STAGE/rom_stage/system_add" ] && STAGE="$STAGE/rom_stage"
OUT="$BASE/out"
MNT="$BASE/mnt"
umount "$MNT" 2>/dev/null || true
mkdir -p "$OUT" "$MNT"

pad4k() {
    F="$1"
    SZ=$(wc -c < "$F")
    REM=$((SZ % 4096))
    if [ "$REM" -ne 0 ]; then
        NEW_SZ=$((SZ + 4096 - REM))
        truncate -s "$NEW_SZ" "$F"
    fi
}

prepare_rw_img() {
    SRC="$1"
    IMG="$2"
    EXPSZ="$3"
    echo "[*] Preparing $IMG from $SRC (expand to $EXPSZ)..."
    dd if="$SRC" of="$IMG" bs=4194304 2>/dev/null
    truncate -s "$EXPSZ" "$IMG"
    e2fsck -fy "$IMG" >/dev/null 2>&1 || true
    resize2fs -f "$IMG" >/dev/null 2>&1
    e2fsck -fy -E unshare_blocks "$IMG" >/dev/null 2>&1 || true
    e2fsck -fy "$IMG" >/dev/null 2>&1
    chcon u:object_r:magisk_file:s0 "$IMG" 2>/dev/null || true
}

finish_ro_img() {
    IMG="$1"
    sync
    umount "$MNT"
    e2fsck -fy "$IMG" >/dev/null 2>&1 || true
    resize2fs -M "$IMG" >/dev/null 2>&1
    e2fsck -fy "$IMG" >/dev/null 2>&1
    pad4k "$IMG"
    echo "[+] Built $IMG: $(ls -lh "$IMG" | awk '{print $5}')"
}

fix_perms_tree() {
    ROOT="$1"
    chown -R 0:0 "$ROOT"
    find "$ROOT" -type d -exec chmod 755 {} +
    find "$ROOT" -type f -exec chmod 644 {} +
    chcon -R u:object_r:system_file:s0 "$ROOT" 2>/dev/null || true
    find "$ROOT" -name "*.so" -exec chcon u:object_r:system_lib_file:s0 {} + 2>/dev/null || true
}

# 1. Reuse already-built odm_ext_a & vendor_a (just copy live if needed or skip unchanged)
echo "=== 1. Checking system_ext_custom.img ==="
SEXT="$OUT/system_ext_custom.img"
prepare_rw_img /dev/block/mapper/system_ext_a "$SEXT" 160M
mount -t ext4 -o loop,rw "$SEXT" "$MNT"
rm -rf "$MNT/priv-app/MicToggleProvider/oat"
cp -r "$STAGE/system_ext_add/priv-app/"* "$MNT/priv-app/"
cp -r "$STAGE/system_ext_add/etc/permissions/"* "$MNT/etc/permissions/"
for d in GoogleFeedback GoogleOneTimeInitializer GoogleServicesFramework MicToggleProvider; do
    [ -d "$MNT/priv-app/$d" ] && fix_perms_tree "$MNT/priv-app/$d"
done
chcon u:object_r:system_file:s0 "$MNT/etc/permissions/privapp-permissions-google-se.xml" 2>/dev/null || true
chmod 644 "$MNT/etc/permissions/privapp-permissions-google-se.xml"
finish_ro_img "$SEXT"

# 2. product_a (remove TVLauncher/TVRecommendations, keep CleanYourTV default)
echo "=== 2. product_custom.img ==="
PROD="$OUT/product_custom.img"
prepare_rw_img /dev/block/mapper/product_a "$PROD" 650M
mount -t ext4 -o loop,rw "$PROD" "$MNT"
rm -rf "$MNT/priv-app/TVLauncher" "$MNT/priv-app/TVRecommendations"
mkdir -p "$MNT/app" "$MNT/priv-app" "$MNT/etc/permissions" "$MNT/etc/sysconfig" "$MNT/overlay"
for d in GoogleCalendarSyncAdapter talkback CleanYourTV; do
    rm -rf "$MNT/app/$d/lib"
done
for d in AndroidMediaShell Katniss PrebuiltGmsCorePano Tubesky; do
    rm -rf "$MNT/priv-app/$d/lib"
done
cp -r "$STAGE/product_add/app/"* "$MNT/app/"
cp -r "$STAGE/product_add/priv-app/"* "$MNT/priv-app/"
cp -r "$STAGE/product_add/etc/permissions/"* "$MNT/etc/permissions/"
cp -r "$STAGE/product_add/etc/sysconfig/"* "$MNT/etc/sysconfig/"
cp -r "$STAGE/product_add/overlay/"* "$MNT/overlay/"
for d in GoogleCalendarSyncAdapter talkback CleanYourTV; do
    [ -d "$MNT/app/$d" ] && fix_perms_tree "$MNT/app/$d"
done
for d in AndroidMediaShell AtvRemoteService Backdrop Katniss PrebuiltGmsCorePano SssAuthbridgePrebuilt Tubesky; do
    [ -d "$MNT/priv-app/$d" ] && fix_perms_tree "$MNT/priv-app/$d"
done
fix_perms_tree "$MNT/etc/permissions"
fix_perms_tree "$MNT/etc/sysconfig"
chmod 644 "$MNT/overlay/AtvRemoteOverlay.apk"
chcon u:object_r:vendor_overlay_file:s0 "$MNT/overlay/AtvRemoteOverlay.apk" 2>/dev/null || true
finish_ro_img "$PROD"

# 3. system_a (System-As-Root -> files under $MNT/system)
echo "=== 3. system_custom.img ==="
SYS="$OUT/system_custom.img"
prepare_rw_img /dev/block/mapper/system_a "$SYS" 1850M
mount -t ext4 -o loop,rw "$SYS" "$MNT"
SROOT="$MNT/system"
mkdir -p "$SROOT/app" "$SROOT/priv-app" "$SROOT/etc/permissions" "$SROOT/etc/init" "$SROOT/usr/keylayout"

# Remove Jio bloat, OTA, Launcher, Telemetry, task killers, and system-app Magisk (moved to user app)
rm -rf "$SROOT/app/Magisk"
for b in JioLauncher JioHttpUpdate JioUsbUpdate JioAdsPushService JioCommandReceiver JioRemoteDiagnostics JioSurveillance JioSmartStats JioSTBSetup JioSimpleSetup JioUniversalSetup JioSettings TR069 PODLogService JioAdc AKA Bioscope JioMemoryManager JioAppOptimizer JioBackgroundScheduler JioSTBInactivityTimer JioStbWidget JioVoice JioScreensaver BTRemoteServer PackageInstaller JioLiveTV; do
    rm -rf "$SROOT/priv-app/$b"
done

# Copy additions
cp -r "$STAGE/system_add/app/"* "$SROOT/app/"
cp -r "$STAGE/system_add/priv-app/"* "$SROOT/priv-app/"
cp -r "$STAGE/system_add/etc/permissions/"* "$SROOT/etc/permissions/"
cp -r "$STAGE/system_add/etc/init/"* "$SROOT/etc/init/"
cp -r "$STAGE/system_add/usr/keylayout/"* "$SROOT/usr/keylayout/"
rm -rf "$SROOT/etc/mrsmith_remapper" "$SROOT/etc/mrsmith_apks" "$SROOT/etc/mrsmith_theme"
cp -r "$STAGE/system_add/etc/mrsmith_remapper" "$SROOT/etc/"
cp -r "$STAGE/system_add/etc/mrsmith_apks" "$SROOT/etc/"
cp -r "$STAGE/system_add/etc/mrsmith_theme" "$SROOT/etc/"
cat "$STAGE/system_add/etc/hosts" > "$SROOT/etc/hosts"
cat "$STAGE/system_add/media/bootanimation.zip" > "$SROOT/media/bootanimation.zip"
cp "$STAGE/system_add/bin/mrsmith_boot.sh" "$SROOT/bin/mrsmith_boot.sh"

# Permissions & SELinux contexts
for d in GoogleTTS JioTVPlus FileManagerPlus OpenShelf; do
    [ -d "$SROOT/app/$d" ] && fix_perms_tree "$SROOT/app/$d"
done
for d in DevModeToggle DocumentsUI PackageInstaller JioLiveTV; do
    [ -d "$SROOT/priv-app/$d" ] && fix_perms_tree "$SROOT/priv-app/$d"
done
fix_perms_tree "$SROOT/etc/permissions"
fix_perms_tree "$SROOT/etc/init"
fix_perms_tree "$SROOT/usr/keylayout"
fix_perms_tree "$SROOT/etc/mrsmith_remapper"
fix_perms_tree "$SROOT/etc/mrsmith_apks"
fix_perms_tree "$SROOT/etc/mrsmith_theme"

chmod 755 "$SROOT/bin/mrsmith_boot.sh"
chcon u:object_r:shell_exec:s0 "$SROOT/bin/mrsmith_boot.sh" 2>/dev/null || true
chmod 755 "$SROOT/etc/mrsmith_remapper/busybox" "$SROOT/etc/mrsmith_remapper/hotkeys_daemon.sh" "$SROOT/etc/mrsmith_remapper/www/cgi-bin/api.sh"
chcon u:object_r:shell_exec:s0 "$SROOT/etc/mrsmith_remapper/busybox" "$SROOT/etc/mrsmith_remapper/hotkeys_daemon.sh" 2>/dev/null || true

# System build.prop tweaks
BPROP="$SROOT/build.prop"
sed -i 's/^ro\.build\.display\.id=.*/ro.build.display.id=JMSC200A-CustomTV-mrsmith404/' "$BPROP"
sed -i 's/^ro\.build\.type=.*/ro.build.type=userdebug/' "$BPROP"
for kv in \
    "ro.control_privapp_permissions=disable" \
    "persist.sys.bootvideo=0" \
    "persist.vendor.media.bootvideo=0" \
    "service.adb.tcp.port=5555" \
    "persist.adb.tcp.port=5555"; do
    K="${kv%%=*}"
    grep -q "^${K}=" "$BPROP" && sed -i "s|^${K}=.*|${kv}|" "$BPROP" || echo "$kv" >> "$BPROP"
done

finish_ro_img "$SYS"
chmod -R 755 "$OUT" 2>/dev/null || true
echo "=== ALL CUSTOM IMAGES BUILT ==="
ls -lh "$OUT"
