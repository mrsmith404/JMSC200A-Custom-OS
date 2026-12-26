"""Prepare all customized payload files with LF line endings for JMSC200A Custom OS."""
import argparse
import os
import shutil
import zipfile

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def extract_apk_libs(apk_src, dest_app_dir):
    with zipfile.ZipFile(apk_src, "r") as z:
        arm_libs = [n for n in z.namelist() if n.startswith("lib/armeabi-v7a/") and n.endswith(".so")]
        if not arm_libs:
            arm_libs = [n for n in z.namelist() if n.startswith("lib/armeabi/") and n.endswith(".so")]
        if arm_libs:
            lib_dir = os.path.join(dest_app_dir, "lib", "arm")
            os.makedirs(lib_dir, exist_ok=True)
            for lib in arm_libs:
                with open(os.path.join(lib_dir, os.path.basename(lib)), "wb") as lf:
                    lf.write(z.read(lib))


def place_single_apk(apk_src, dest_app_dir, apk_filename):
    os.makedirs(dest_app_dir, exist_ok=True)
    dst_apk = os.path.join(dest_app_dir, apk_filename)
    shutil.copy2(apk_src, dst_apk)
    extract_apk_libs(apk_src, dest_app_dir)


def main():
    parser = argparse.ArgumentParser(description="Stage JMSC200A Custom OS payload for on-STB ext4 build")
    parser.add_argument("--base", default=REPO_ROOT, help="Repository root containing backup_stock/, assets/, apps/, config/")
    parser.add_argument(
        "--openjio",
        default=os.path.join(os.path.dirname(REPO_ROOT), "OpenJioSTB-Systemless", "modules"),
        help="Path to OpenJioSTB-Systemless/modules (for DocumentsUI + Katniss splits)",
    )
    parser.add_argument(
        "--theme-dir",
        default=os.path.join(os.path.dirname(REPO_ROOT), "cleanyourtv", "themes", "ambient-glass"),
        help="Path to CleanYourTV ambient-glass theme directory",
    )
    args = parser.parse_args()

    base = os.path.abspath(args.base)
    backup_dump = os.path.join(base, "backup_stock", "dump")
    modules = os.path.join(backup_dump, "modules_bak")
    kept = os.path.join(base, "backup_stock", "kept_apks")
    stage = os.path.join(base, "work", "rom_stage")

    if os.path.exists(stage):
        shutil.rmtree(stage)

    for sub in [
        "system_add/app",
        "system_add/priv-app",
        "system_add/etc/init",
        "system_add/etc/permissions",
        "system_add/etc/mrsmith_remapper/www/cgi-bin",
        "system_add/etc/mrsmith_apks",
        "system_add/etc/mrsmith_theme/wallpapers",
        "system_add/usr/keylayout",
        "system_add/media",
        "system_add/bin",
        "product_add/app",
        "product_add/priv-app",
        "product_add/overlay",
        "product_add/etc/permissions",
        "product_add/etc/sysconfig",
        "system_ext_add/priv-app",
        "system_ext_add/etc/permissions",
        "odm_ext_add/logo_files",
    ]:
        os.makedirs(os.path.join(stage, sub), exist_ok=True)

    def write_lf(rel_path, content):
        p = os.path.join(stage, rel_path)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w", encoding="utf-8", newline="\n") as f:
            f.write(content.replace("\r\n", "\n"))

    # 1. Custom bootanimation.zip + bootup.bmp (odm_ext)
    shutil.copy2(os.path.join(base, "assets", "custom_boot", "bootanimation.zip"), os.path.join(stage, "system_add", "media", "bootanimation.zip"))
    shutil.copy2(os.path.join(base, "assets", "custom_boot", "bootup.bmp"), os.path.join(stage, "odm_ext_add", "logo_files", "bootup.bmp"))

    # 2. Hosts blocklist (Jio OTA / ACS / TR069 / heartbeat)
    with open(os.path.join(base, "config", "hosts_blocklist.txt"), "r", encoding="utf-8") as hf:
        write_lf("system_add/etc/hosts", hf.read())

    # 3. DevModeToggle priv-app + permission XML
    place_single_apk(
        os.path.join(base, "apps", "DevModeToggle", "prebuilt", "DevModeToggle.apk"),
        os.path.join(stage, "system_add", "priv-app", "DevModeToggle"),
        "DevModeToggle.apk",
    )
    with open(os.path.join(base, "config", "privapp-permissions-devmodetoggle.xml"), "r", encoding="utf-8") as pf:
        write_lf("system_add/etc/permissions/privapp-permissions-devmodetoggle.xml", pf.read())

    # 4. jio_mic_tts_fix + jio_packageinstaller_fix components
    shutil.copytree(os.path.join(modules, "jio_mic_tts_fix", "system", "app", "GoogleTTS"), os.path.join(stage, "system_add", "app", "GoogleTTS"), dirs_exist_ok=True)
    shutil.copy2(
        os.path.join(modules, "jio_mic_tts_fix", "system", "etc", "permissions", "privapp-permissions-atvremote.xml"),
        os.path.join(stage, "system_add", "etc", "permissions", "privapp-permissions-atvremote.xml"),
    )
    for kl_dir in [
        os.path.join(modules, "jio_mic_tts_fix", "system", "usr", "keylayout"),
        os.path.join(modules, "jio_packageinstaller_fix", "system", "usr", "keylayout"),
    ]:
        if os.path.isdir(kl_dir):
            for fn in os.listdir(kl_dir):
                shutil.copy2(os.path.join(kl_dir, fn), os.path.join(stage, "system_add", "usr", "keylayout", fn))

    os.makedirs(os.path.join(stage, "system_add", "priv-app", "PackageInstaller"), exist_ok=True)
    shutil.copy2(
        os.path.join(modules, "jio_packageinstaller_fix", "system", "priv-app", "PackageInstaller", "PackageInstaller.apk"),
        os.path.join(stage, "system_add", "priv-app", "PackageInstaller", "PackageInstaller.apk"),
    )
    os.makedirs(os.path.join(stage, "system_ext_add", "priv-app", "MicToggleProvider"), exist_ok=True)
    shutil.copy2(
        os.path.join(modules, "jio_packageinstaller_fix", "system", "system_ext", "priv-app", "MicToggleProvider", "MicToggleProvider.apk"),
        os.path.join(stage, "system_ext_add", "priv-app", "MicToggleProvider", "MicToggleProvider.apk"),
    )
    shutil.copy2(
        os.path.join(modules, "jio_mic_tts_fix", "system", "product", "overlay", "AtvRemoteOverlay.apk"),
        os.path.join(stage, "product_add", "overlay", "AtvRemoteOverlay.apk"),
    )

    # 5. DocumentsUI (file picker support)
    with zipfile.ZipFile(os.path.join(args.openjio, "jio_files_documentsui.zip"), "r") as z:
        os.makedirs(os.path.join(stage, "system_add", "priv-app", "DocumentsUI"), exist_ok=True)
        with open(os.path.join(stage, "system_add", "priv-app", "DocumentsUI", "DocumentsUI.apk"), "wb") as f:
            f.write(z.read("system/priv-app/DocumentsUI/DocumentsUI.apk"))
        with open(os.path.join(stage, "system_add", "etc", "permissions", "privapp-permissions-documentsui.xml"), "wb") as f:
            f.write(z.read("system/etc/permissions/privapp-permissions-documentsui.xml"))

    # 6. MindTheGapps-11-ATV -> product & system_ext (with lib/arm/*.so extracted for Android 11)
    shutil.copytree(os.path.join(modules, "MindTheGapps-11-ATV", "system", "product"), os.path.join(stage, "product_add"), dirs_exist_ok=True)
    shutil.copytree(os.path.join(modules, "MindTheGapps-11-ATV", "system", "system_ext"), os.path.join(stage, "system_ext_add"), dirs_exist_ok=True)
    for root_dir in [os.path.join(stage, "product_add"), os.path.join(stage, "system_ext_add")]:
        for dp, _, fs in os.walk(root_dir):
            for f in fs:
                if f.endswith(".apk") and any(seg in dp.split(os.sep) for seg in ("app", "priv-app")):
                    extract_apk_libs(os.path.join(dp, f), dp)

    # 7. Default Launcher: CleanYourTV
    place_single_apk(os.path.join(kept, "com.gathin.tvhome", "base.apk"), os.path.join(stage, "product_add", "app", "CleanYourTV"), "CleanYourTV.apk")

    # 8. Kept single-file user apps baked permanently
    for pkg, folder, apk_name in [
        ("com.jio.media.livetv", os.path.join("system_add", "priv-app", "JioLiveTV"), "JioLiveTV.apk"),
        ("com.jio.media.jiotvplus", os.path.join("system_add", "app", "JioTVPlus"), "JioTVPlus.apk"),
        ("com.alphainventor.filemanager", os.path.join("system_add", "app", "FileManagerPlus"), "FileManagerPlus.apk"),
        ("io.github.wingedpanther.openshelf", os.path.join("system_add", "app", "OpenShelf"), "OpenShelf.apk"),
    ]:
        place_single_apk(os.path.join(kept, pkg, "base.apk"), os.path.join(stage, folder), apk_name)

    # 9. Split APKs + user-app Magisk + updated Katniss splits
    for folder, pkg in [
        ("youtube", "com.google.android.youtube.tv"),
        ("gboard", "com.google.android.inputmethod.latin"),
        ("sendfilestotv", "com.yablio.sendfilestotv"),
        ("magisk", "com.topjohnwu.magisk"),
    ]:
        shutil.copytree(os.path.join(kept, pkg), os.path.join(stage, "system_add", "etc", "mrsmith_apks", folder), dirs_exist_ok=True)

    katniss_stage = os.path.join(stage, "system_add", "etc", "mrsmith_apks", "katniss")
    os.makedirs(katniss_stage, exist_ok=True)
    with zipfile.ZipFile(os.path.join(args.openjio, "jio_assistant_mic.zip"), "r") as z:
        for n in z.namelist():
            if n.startswith("system/priv-app/Katniss/") and n.endswith(".apk"):
                with open(os.path.join(katniss_stage, os.path.basename(n)), "wb") as kf:
                    kf.write(z.read(n))

    # 9b. CleanYourTV ambient-glass theme assets
    theme_dst = os.path.join(stage, "system_add", "etc", "mrsmith_theme")
    shutil.copy2(os.path.join(args.theme_dir, "config.json"), os.path.join(theme_dst, "config.json"))
    for fn in os.listdir(os.path.join(args.theme_dir, "wallpapers")):
        if fn.endswith((".jpg", ".jpeg", ".png", ".webp", ".txt")):
            shutil.copy2(os.path.join(args.theme_dir, "wallpapers", fn), os.path.join(theme_dst, "wallpapers", fn))

    # 10. Remote Remapper baked into /system/etc/mrsmith_remapper
    rem_src = os.path.join(modules, "jio_remote_remapper")
    rem_dst = os.path.join(stage, "system_add", "etc", "mrsmith_remapper")
    shutil.copy2(os.path.join(base, "assets", "busybox"), os.path.join(rem_dst, "busybox"))
    with open(os.path.join(rem_src, "hotkeys_daemon.sh"), "r", encoding="utf-8", errors="ignore") as f:
        write_lf("system_add/etc/mrsmith_remapper/hotkeys_daemon.sh", f.read())
    shutil.copytree(os.path.join(rem_src, "www"), os.path.join(rem_dst, "www"), dirs_exist_ok=True)
    api_p = os.path.join(rem_dst, "www", "cgi-bin", "api.sh")
    with open(api_p, "r", encoding="utf-8", errors="ignore") as f:
        api_txt = f.read().replace("/data/adb/modules/jio_remote_remapper/hotkeys_daemon.sh", "/system/etc/mrsmith_remapper/hotkeys_daemon.sh")
    write_lf("system_add/etc/mrsmith_remapper/www/cgi-bin/api.sh", api_txt)
    with open(os.path.join(base, "config", "default_hotkeys.conf"), "r", encoding="utf-8") as cf:
        write_lf("system_add/etc/mrsmith_remapper/default_hotkeys.conf", cf.read())

    # 11. Init RC + Boot Script
    write_lf(
        "system_add/etc/init/mrsmith_custom.rc",
        """on property:sys.boot_completed=1
    start mrsmith_boot
    start mrsmith_hotkeys
    start mrsmith_httpd

service mrsmith_boot /system/bin/sh /system/bin/mrsmith_boot.sh
    class late_start
    user root
    group root
    disabled
    oneshot
    seclabel u:r:magisk:s0

service mrsmith_hotkeys /system/bin/sh /system/etc/mrsmith_remapper/hotkeys_daemon.sh
    class late_start
    user root
    group root
    disabled
    seclabel u:r:magisk:s0

service mrsmith_httpd /system/etc/mrsmith_remapper/busybox httpd -f -p 8080 -h /system/etc/mrsmith_remapper/www -c /system/etc/mrsmith_remapper/www/httpd.conf
    class late_start
    user root
    group root
    disabled
    seclabel u:r:magisk:s0
""",
    )

    write_lf(
        "system_add/bin/mrsmith_boot.sh",
        """#!/system/bin/sh
LOG=/data/local/tmp/mrsmith_boot.log
echo "=== mrsmith_boot start $(date) ===" > "$LOG"

setprop persist.sys.bootvideo 0 2>/dev/null || true
setprop persist.vendor.media.bootvideo 0 2>/dev/null || true
setprop service.adb.tcp.port 5555 2>/dev/null || true
setprop persist.adb.tcp.port 5555 2>/dev/null || true

mkdir -p /data/adb 2>/dev/null || true
if [ ! -f /data/adb/hotkeys.conf ]; then
    cp /system/etc/mrsmith_remapper/default_hotkeys.conf /data/adb/hotkeys.conf 2>/dev/null || true
    chmod 644 /data/adb/hotkeys.conf 2>/dev/null || true
fi

install_split_dir() {
    D="$1"
    [ -d "$D" ] || return 0
    TOT=0
    for f in "$D"/*.apk; do
        [ -f "$f" ] || continue
        SZ=$(wc -c < "$f" 2>/dev/null || echo 0)
        TOT=$((TOT + SZ))
    done
    [ "$TOT" -gt 0 ] || return 0
    SID=$(pm install-create -r -g -S "$TOT" 2>/dev/null | sed -n 's/.*\\[\\([0-9]*\\)\\].*/\\1/p')
    [ -n "$SID" ] || return 1
    IDX=0
    for f in "$D"/*.apk; do
        [ -f "$f" ] || continue
        SZ=$(wc -c < "$f")
        pm install-write -S "$SZ" "$SID" "split_${IDX}.apk" "$f" >/dev/null 2>&1 || true
        IDX=$((IDX + 1))
    done
    pm install-commit "$SID" >> "$LOG" 2>&1 || true
}

if [ ! -f /data/system/.mrsmith_v4_done ]; then
    sleep 4
    settings put global device_provisioned 1
    settings put secure user_setup_complete 1
    settings put secure tv_user_setup_complete 1
    settings put global development_settings_enabled 1
    settings put global adb_enabled 1
    settings put global install_non_market_apps 1
    settings put secure install_non_market_apps 1

    pm enable com.jio.store/.activities.HomeActivity >/dev/null 2>&1 || true
    pm enable com.jio.store/.jobsheduler.DownloadService >/dev/null 2>&1 || true
    pm enable com.jio.store/.jobsheduler.InstallJobService >/dev/null 2>&1 || true
    pm enable com.jio.store/.receiver.InstallUninstallReceiver >/dev/null 2>&1 || true
    cmd appops set com.jio.store REQUEST_INSTALL_PACKAGES allow >/dev/null 2>&1 || true
    cmd appops set com.jio.store RUN_IN_BACKGROUND allow >/dev/null 2>&1 || true
    cmd appops set com.jio.store RUN_ANY_IN_BACKGROUND allow >/dev/null 2>&1 || true
    for jc in \
        com.jio.store/.receiver.BootCompletedReceiver \
        com.jio.store/.receiver.AppInstallReceiver \
        com.jio.store/.receiver.AutoUpdateReceiver \
        com.jio.store/.receiver.GlobalReceiver \
        com.jio.store/.receiver.SSOLoginReceiver \
        com.jio.store/.jobsheduler.AppInstallJobService \
        com.jio.store/.jobsheduler.CMDJobService \
        com.jio.store/.jobsheduler.UpdateRequestJobService \
        com.jio.store/.jobsheduler.GameInstallJobService \
        com.jio.store/.jobsheduler.AdsDownloadJobService \
        com.jio.store/.jobsheduler.AdsJobService \
        com.jio.store/.jobsheduler.PromoJobService \
        com.jio.store/androidx.work.impl.background.systemjob.SystemJobService \
        com.jio.store/androidx.work.impl.background.systemalarm.RescheduleReceiver; do
        pm disable "$jc" >/dev/null 2>&1 || true
    done
    cmd appops set com.jio.stb.jioservice REQUEST_INSTALL_PACKAGES ignore >/dev/null 2>&1 || true
    cmd appops set com.jio.sdk REQUEST_INSTALL_PACKAGES ignore >/dev/null 2>&1 || true
    pm disable com.jio.stb.jioservice/.JioCommandReceiver >/dev/null 2>&1 || true

    pm path com.google.android.youtube.tv >/dev/null 2>&1 || install_split_dir /system/etc/mrsmith_apks/youtube
    pm path com.google.android.inputmethod.latin >/dev/null 2>&1 || install_split_dir /system/etc/mrsmith_apks/gboard
    pm path com.yablio.sendfilestotv >/dev/null 2>&1 || install_split_dir /system/etc/mrsmith_apks/sendfilestotv
    MAGISK_PATH=$(pm path com.topjohnwu.magisk 2>/dev/null | head -n 1)
    if [ -z "$MAGISK_PATH" ] || echo "$MAGISK_PATH" | grep -q "/system/"; then
        pm install -r -g /system/etc/mrsmith_apks/magisk/base.apk >> "$LOG" 2>&1 || true
    fi
    if ! dumpsys package com.google.android.katniss 2>/dev/null | grep -q "versionCode=15040477"; then
        install_split_dir /system/etc/mrsmith_apks/katniss
        sleep 3
    fi

    ime enable com.google.android.inputmethod.latin/com.android.inputmethod.latin.LatinIME >> "$LOG" 2>&1 || true
    ime set com.google.android.inputmethod.latin/com.android.inputmethod.latin.LatinIME >> "$LOG" 2>&1 || true
    settings put secure default_input_method com.google.android.inputmethod.latin/com.android.inputmethod.latin.LatinIME

    cmd package set-home-activity --user 0 com.gathin.tvhome/.MainActivity >/dev/null 2>&1 || true
    touch /data/system/.mrsmith_v4_done
fi

# Prevent Jio virtual-remote server from aborting Bluetooth speaker PAIRING_REQUEST broadcasts
pm disable-user --user 0 com.jio.remote.btserver >/dev/null 2>&1 || true

# Seed CleanYourTV theme if missing and reload after /sdcard FUSE finishes mounting
ensure_clean_home_wallpapers() {
    [ -d /system/etc/mrsmith_theme ] || return 0
    W=0
    while [ "$W" -lt 20 ]; do
        [ -d /sdcard/Android/data ] && break
        sleep 1
        W=$((W + 1))
    done
    sleep 2

    THEME_WALLS="/sdcard/Android/data/com.gathin.tvhome/files/wallpapers"
    THEME_CFG="/sdcard/Android/data/com.gathin.tvhome/files/config.json"
    if [ ! -f "$THEME_CFG" ] || [ ! -d "$THEME_WALLS" ] || [ -z "$(ls -A "$THEME_WALLS" 2>/dev/null)" ]; then
        content delete --uri content://com.gathin.tvhome.theme/wallpapers >> "$LOG" 2>&1 || true
        content write --uri content://com.gathin.tvhome.theme/config.json < /system/etc/mrsmith_theme/config.json >> "$LOG" 2>&1 || true
        for wf in /system/etc/mrsmith_theme/wallpapers/*; do
            [ -f "$wf" ] || continue
            content write --uri "content://com.gathin.tvhome.theme/wallpapers/$(basename "$wf")" < "$wf" >> "$LOG" 2>&1 || true
        done
        echo "mrsmith_v4_ambient_glass" | content write --uri content://com.gathin.tvhome.theme/theme_revision >> "$LOG" 2>&1 || true
        echo "theme seeded" >> "$LOG"
    fi

    if dumpsys window windows 2>/dev/null | grep -q "mCurrentFocus=.*com\\.gathin\\.tvhome"; then
        am force-stop com.gathin.tvhome >/dev/null 2>&1 || true
        sleep 1
        am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1 || true
    else
        am force-stop com.gathin.tvhome >/dev/null 2>&1 || true
    fi
}

ensure_clean_home_wallpapers

ensure_assistant() {
    KATNISS_VIS="com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService"
    if dumpsys package com.google.android.katniss 2>/dev/null | grep -q "tvsearch.voice.recognition.KatnissRecognitionService"; then
        KATNISS_REC="com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService"
    else
        KATNISS_REC="com.google.android.katniss/com.google.android.apps.gsa.binaries.tv.serviceapi.KatnissRecognitionService"
    fi
    CUR_VIS=$(settings get secure voice_interaction_service 2>/dev/null)
    CUR_AST=$(settings get secure assistant 2>/dev/null)
    if [ "$CUR_VIS" != "$KATNISS_VIS" ] || [ "$CUR_AST" != "$KATNISS_VIS" ]; then
        pm grant com.google.android.katniss android.permission.RECORD_AUDIO 2>/dev/null || true
        pm grant com.google.android.katniss android.permission.ACCESS_FINE_LOCATION 2>/dev/null || true
        pm grant com.google.android.katniss android.permission.ACCESS_COARSE_LOCATION 2>/dev/null || true
        pm grant com.google.android.tts android.permission.RECORD_AUDIO 2>/dev/null || true
        cmd appops set com.google.android.katniss RECORD_AUDIO allow 2>/dev/null || true
        cmd appops set com.google.android.katniss SYSTEM_ALERT_WINDOW allow 2>/dev/null || true
        cmd role add-role-holder --user 0 android.app.role.ASSISTANT com.google.android.katniss >/dev/null 2>&1 || true
        settings put secure assistant "$KATNISS_VIS"
        settings put secure voice_interaction_service "$KATNISS_VIS"
        settings put secure voice_recognition_service "$KATNISS_REC"
        settings put secure assist_structure_enabled 1
        settings put secure assist_screenshot_enabled 1
        echo "ensure_assistant pass=$1 applied" >> "$LOG"
    fi
}

ensure_assistant 1
sleep 10
ensure_assistant 2
sleep 10
ensure_assistant 3

am start-foreground-service -n com.jio.stb.tifextn/.TIFExtnService >/dev/null 2>&1 || true
echo "home=$(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME 2>/dev/null | tail -n 1)" >> "$LOG"
""",
    )

    def dir_mb(p):
        return sum(os.path.getsize(os.path.join(dp, f)) for dp, _, fs in os.walk(p) for f in fs) / 1048576

    for s in ["system_add", "product_add", "system_ext_add", "odm_ext_add"]:
        print(f"{s:16s}: {dir_mb(os.path.join(stage, s)):7.2f} MiB")


if __name__ == "__main__":
    main()
