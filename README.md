# JMSC200A Custom Android TV OS (`JMSC200A-CustomTV-mrsmith404`)

A **100% reset-proof, debloated, Google TV–styled Custom OS** built and verified for the **Reliance JioFiber Set-Top Box (`JMSC200A`)** — featuring an ad-free `CleanYourTV` (`ambient-glass`) launcher, full Google Play Store & Google Assistant remote mic support, Gboard default keyboard, unlocked Developer Options & ADB toggle, built-in remote button remapper (`:8080`), Magisk root (user app), OTA/TR-069 blocking, and custom Google TV boot branding.

> [!CAUTION]
> **STRICT MODEL COMPATIBILITY — READ FIRST!**
> - **Supported Model ONLY:** JioFiber Set-Top Box **`JMSC200A`** (Board/Codename: **`ohm`** / `MSTB`, SoC: **Amlogic `sc2` / S905X4**, Android 11 A/B, Kernel `5.4.125`, `2 GiB` dynamic `super`).
> - **DO NOT FLASH** onto `JHSD200`, `JMSB200A`, `JMC200`, `JHS200`, or any other Jio STB model! Flashing mismatched partitions can hard-brick other models.

![Home Screen Preview](preview/home_ambient_glass.png)

---

## Easiest 1-Click Start (No Manual File Hunting!)

> **Prerequisites first:** Your `JMSC200A` STB must already have ADB enabled ([Housekeeping-PoC](https://github.com/JFC-Group/Housekeeping-PoC)) and an **unlocked bootloader + Magisk root** ([jiostb-rooted](https://github.com/NENGTI/jiostb-rooted)), plus a **USB-A to USB-A Male data cable (without OTG)** plugged into the STB's **USB 2.0 (black)** port.

1. Click **`Code` → `Download ZIP`** on this repo (or `git clone https://github.com/mrsmith404/JMSC200A-Custom-OS.git`) and extract the folder.
2. Double-click **`1-Click-Flash.bat`**.
3. The script **automatically** handles everything for you:
   - Downloads Google `platform-tools` (`adb.exe` / `fastboot.exe`) if not installed.
   - Downloads the prebuilt `v4.1.0` ROM images from [Releases](https://github.com/mrsmith404/JMSC200A-Custom-OS/releases/tag/v4.1.0), extracts `super_custom.img.zip`, and verifies SHA-256 checksums.
   - Reboots your STB to `bootloader`, guides you through the 2-second USB replug if `????????????` appears, transitions to `fastbootd`, and flashes everything (`~2m 15s`).

*(Prefer manual download? Grab `JMSC200A-v4.1.0-FlashKit.zip` + the `.img` files from [Releases `v4.1.0`](https://github.com/mrsmith404/JMSC200A-Custom-OS/releases/tag/v4.1.0) into one folder, extract `JMSC200A-v4.1.0-FlashKit.zip`, and double-click `1-Click-Flash.bat`.)*

---

## Features & Changes Over Stock Jio OS

| Category | Included / Modified |
| :--- | :--- |
| **Build Info** | `ro.build.display.id=JMSC200A-CustomTV-mrsmith404`, `ro.build.type=userdebug` (7-tap Developer unlock works!) |
| **Launcher** | [`CleanYourTV`](https://github.com/Gathin23/cleanyourtv) (`com.gathin.tvhome`) set as default Home with **`ambient-glass`** theme (`config.json` + 8 wallpapers + `captions.txt`) auto-seeded and refreshed on every boot after `/sdcard` FUSE mount |
| **Bluetooth Audio** | Third-party Bluetooth speakers/headphones pairing fixed (`BTRemoteServer` removed so `PAIRING_REQUEST` isn't aborted, while keeping `iWediaBle` intact for physical Jio BLE remote pairing) |
| **Kept Jio Apps** | `JioLiveTV`, `JioTV+`, `JioStore` (manual UI installs working; silent auto-install/ad receivers disabled), `Jio Account (SSO)`, `JioCastDialServer`, `JioRcuUpdate` |
| **Google TV Stack** | `MindTheGapps-11-ATV` with extracted `lib/arm/*.so` (`AndroidMediaShell`, `Katniss`, `PrebuiltGmsCorePano`, `Tubesky`, `talkback`), Play Store, `GoogleTTS`, `DocumentsUI` |
| **Voice Assistant & Mic** | Updated `Katniss` splits (`15040477`) + `AtvRemoteOverlay` + keylayouts + multi-pass `ensure_assistant` (`ROLE_ASSISTANT` + `voice_interaction_service`) surviving both reboots and Factory Resets |
| **Default Keyboard** | **Gboard** (`LatinIME`) baked & auto-selected as `default_input_method` on first boot |
| **Essential Tools** | `YouTube TV`, `OpenShelf`, `File Manager+`, `Send Files to TV`, **Developer & ADB** (`DevModeToggle.apk` priv-app with `WRITE_SECURE_SETTINGS`) |
| **Root (`Magisk`)** | `Magisk` auto-installed to `/data/app/` as a **user app** on first boot (eliminates Magisk's *"Abnormal state: Running this app as a system app isn't supported"* popup after Factory Reset) |
| **Remote Remapper** | `hotkeys_daemon.sh` + `busybox httpd` (`http://<STB_IP>:8080` Web UI) running natively as `init` services via `mrsmith_custom.rc` |
| **Boot Branding** | `bootup.bmp` (`odm_ext_a`) replaced with clean **Google TV** splash + **Google TV** animated `bootanimation.zip` with `github.com/mrsmith404` |
| **OTA / Bloat Removed** | Permanently deleted `JioLauncher`, `TVLauncher`, `TVRecommendations`, `JioHttpUpdate`, `JioUsbUpdate`, `JioAdsPushService`, `JioCommandReceiver`, `JioRemoteDiagnostics`, `JioSurveillance`, `JioSmartStats`, `JioSTBSetup`, `JioSimpleSetup`, `JioUniversalSetup`, `JioSettings`, `TR069`, `PODLogService`, `AKA` (`com.jio.adc.aka`), `Bioscope` (`com.jio.bioscopecontentservice`), `JioMemoryManager`, `JioAppOptimizer`, `JioBackgroundScheduler`, `JioSTBInactivityTimer`, `JioVoice`, `JioScreensaver`, `BTRemoteServer`; OTA/ACS/TR-069 domains blocked in `/system/etc/hosts` |

---

## Prerequisites (Must Be Completed in Order!)

Before flashing this Custom OS on a stock **`JMSC200A`** STB, you must **first enable ADB**, then **unlock the bootloader & root with Magisk**:

### Step 1 — Enable ADB on Stock Jio STB
Locked stock Jio firmware disables ADB and Developer Options. Use:
- **[JFC-Group/Housekeeping-PoC](https://github.com/JFC-Group/Housekeeping-PoC)** to gain initial ADB shell access on your stock `JMSC200A` STB.

### Step 2 — Unlock Bootloader & Install Magisk Root
Once ADB is enabled, you **must** unlock the bootloader (`unlocked: yes`) and patch/flash `boot_a` with Magisk:
- **[NENGTI/jiostb-rooted](https://github.com/NENGTI/jiostb-rooted)** — follow its instructions for **`JMSC200A`** (`ohm`) to unlock the bootloader and install Magisk root.
- Verify before proceeding:
  - `adb shell su -c id` returns `uid=0(root)`
  - In bootloader (`adb reboot bootloader`), `fastboot getvar unlocked` reports **`unlocked: yes`**

### Step 3 — Mandatory Full Stock Backup
Always dump your own stock partitions before flashing anything:
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\backup_stock_stb.ps1 -StbIp 192.168.1.XXX
```
This saves `boot_a.img`, `vbmeta_a.img`, `vbmeta_system_a.img`, `dtbo_a.img`, `vendor_boot_a.img`, `odm_ext_a.img`, `oem_a.img`, `logo.img`, `env.img`, `misc.img`, `super_stock.img`, and `sha256sums.txt` into `backup_stock\dump\`.

---

## USB Cable, Port & Fastboot Instructions (READ CAREFULLY!)

### 1. Which USB Port on the Jio STB?
The `JMSC200A` has two USB ports:
- **USB 2.0 (BLACK port)** → Wired to Amlogic OTG gadget controller (`fdd00000.dwc2_a`). **USE THIS PORT ONLY!**
- **USB 3.1 (BLUE port)** → Host-only controller (`fde00000.dwc3`). **Will NOT detect** in ADB/Fastboot/Fastbootd!

### 2. Which Cable Works?
- Use a **USB-A to USB-A Male data cable (standard, without OTG)** — PC/Laptop USB-A port ↔ STB **USB 2.0 (black)** port.
- *(Note: Standard USB-A to USB-C cables do not work reliably for this box; use a direct USB-A to USB-A data cable.)*

### 3. First-Time Windows Fastboot Driver Setup (IMPORTANT!)
Generic Windows **`WinUsb Device`** does **not** register Android's WinUSB interface GUID, and outdated 2012 vendor drivers (`OPPO, Inc.`) can hide `fastboot devices`. You **must** install the official **Google USB Driver** (`android_winusb.inf` natively supports both `VID_18D1&PID_0D02` and `PID_4EE0`):

1. Keep your STB connected in `bootloader` (or `fastbootd`) mode via the **USB 2.0 (black)** port.
2. Download **[Google USB Driver (`latest_usb_driver_windows.zip`)](https://developer.android.com/studio/run/win-usb)** and extract it *(note: `1-Click-Flash.bat` automatically downloads it into `.\usb_driver\` if it detects a missing/outdated driver)*.
3. Press **`Win + X`** → open **Device Manager** → locate **`USB download gadget`** / **`Android`** / **`Android Bootloader Interface`** (under *Other devices*, *Universal Serial Bus devices*, or *AndroidUsbDeviceClass*).
4. Right-click it → **Update driver** → **Browse my computer for drivers** → **Let me pick from a list of available drivers on my computer**.
5. Click **Have Disk...** → **Browse...** → select **`usb_driver\android_winusb.inf`** → choose **`Android Bootloader Interface`** (or **`Android ADB Interface`**) → **Next / Yes**.
6. *(Important: If Windows shows a yellow `!` again after rebooting into `fastbootd` (`PID_4EE0`), repeat steps 4–5 once more for `fastbootd`.)*

### 4. Why Can't You Flash `super_custom.img` From a Pendrive?
1. **Stock Recovery** only accepts **OTA `.zip` packages signed by Reliance Jio's private key** (`Secure boot - yes`); unsigned zips and raw `.img` files are rejected.
2. **Flashing `super` from inside booted Android (`dd` from pendrive)** is **unsafe** because `system_a`, `product_a`, `vendor_a`, `odm_a`, and `system_ext_a` are live-mounted inside the single `2 GiB` `super` partition.
3. **`fastbootd` over USB** is the safest method because `super` is completely unmounted during flashing.

### 5. Critical `bootloader` → `fastbootd` Two-Step Connection Trick
On `JMSC200A` (`ohm`), running `adb reboot fastboot` directly often causes `fastbootd` not to initialize the USB OTG gadget on Windows. Instead, **always go through U-Boot `bootloader` first**:
1. Connect cable to STB **USB 2.0 (black)** port and Laptop.
2. Enter bootloader via ADB:
   ```cmd
   adb reboot bootloader
   ```
3. Check `fastboot devices`:
   - If it shows **`????????????    fastboot`** (common on first bootloader entry on Windows), **unplug the USB cable from the laptop side for 2 seconds and plug it back in** (leave the STB end plugged in). It will immediately register as **`RNOS...    fastboot`**.
4. Transition from `bootloader` → `fastbootd` (`is-userspace: yes`):
   ```cmd
   fastboot reboot fastboot
   ```
   *(Direct `fastboot flash` in raw U-Boot `bootloader` mode returns `FAILED (remote: 'unrecognized command')` — flashing must happen inside **`fastbootd`**.)*

### 6. Troubleshooting: If Fastboot Still Does Not Detect (`< waiting for any device >` / `????????????`)
- **Wrong order:** If you ran `adb reboot fastboot` directly instead of `adb reboot bootloader` first, reboot back to Android (`Reboot system now`) and start from `adb reboot bootloader` with the USB-A to USB-A cable already plugged into the **USB 2.0 (black)** port.
- **Serial stays `????????????` or blank:** Unplug the cable from the **PC/laptop** for 2 seconds and plug it back in while leaving the STB end connected.
- **Driver conflict (shows `OK` in Device Manager, missing in `fastboot devices`):** Generic `WinUsb Device` lacks Android's WinUSB interface GUID (`{f72fe0d4-cbcb-407d-8814-9ed673d0dd6b}`), and old vendor drivers (`OPPO, Inc. 2012`) cause `fastboot devices` to return blank or `????????????`. Follow **Section 3** above to install the official **Google USB Driver** (`usb_driver\android_winusb.inf` → **`Android Bootloader Interface`**).

---

## Option A: 1-Click Flashing (Automatic or Manual Release Download)

- **Automatic (Recommended):** Just extract the repo ZIP and double-click **`1-Click-Flash.bat`**. It automatically downloads `platform-tools` (if missing) + all [`v4.1.0`](https://github.com/mrsmith404/JMSC200A-Custom-OS/releases/tag/v4.1.0) images, verifies SHA-256, extracts `super_custom.img.zip`, and flashes via `bootloader` → `fastbootd`.
- **Manual / Offline:** Download all assets from **[Releases → `v4.1.0`](https://github.com/mrsmith404/JMSC200A-Custom-OS/releases/tag/v4.1.0)** into `release\` (or beside `1-Click-Flash.bat`), then double-click **`1-Click-Flash.bat`**.

### Rollback to Stock Anytime
With your backed-up stock files in `backup_stock\dump\`, double-click **`1-Click-Restore.bat`** to restore `vbmeta_a`, `vbmeta_system_a`, `boot_a`, `odm_ext_a`, `logo`, and `super_stock.img`.

---

## Option B: Build Custom Images From Your Own Stock STB

> [!NOTE]
> Large proprietary APKs, `MindTheGapps`, `OpenJioSTB` zips, and `2 GiB` raw `.img` dumps are excluded from git (`>100 MB` GitHub limit). You can rebuild the entire ROM locally from your stock dump + staged modules!

1. Ensure your stock dump (`backup_stock\dump\super_stock.img`, `modules_bak\`, and `kept_apks\`) is in `backup_stock\`, along with `OpenJioSTB-Systemless\modules` and `cleanyourtv\themes\ambient-glass` (or pass `--openjio` / `--theme-dir`).
2. Stage the payload (also extracts `.so` libs into `lib/arm/` for `MindTheGapps` APKs so Play Store / Assistant / Cast work on Android 11):
   ```cmd
   python scripts\prepare_payload.py
   ```
3. Push `work\rom_stage` and `scripts\build_images_on_stb.sh` to `/data/local/tmp/rom_build/` on your rooted STB (`su`), then build the `ext4` images directly on the STB kernel:
   - *Important Android 11 note:* `build_images_on_stb.sh` runs `chcon u:object_r:magisk_file:s0` on loop images before mounting because SELinux denies `kernel` (`loop*`) access to `shell_data_file` / `system_data_file` contexts.
4. Pull `system_custom.img`, `product_custom.img`, `system_ext_custom.img` back to PC and pack `release\super_custom.img` (`2 GiB` linear dynamic partitions):
   ```cmd
   python scripts\lpmake.py backup_stock\dump\super_stock.img release\super_custom.img ^
     system_a=work\custom_imgs\system_custom.img ^
     vendor_a=backup_stock\unpacked\vendor_a.img ^
     product_a=work\custom_imgs\product_custom.img ^
     odm_a=backup_stock\unpacked\odm_a.img ^
     system_ext_a=work\custom_imgs\system_ext_custom.img
   ```
5. Flash with **`1-Click-Flash.bat`**.

---

## Repository Structure

```text
.
├── 1-Click-Flash.bat                  # Guided Windows 1-click custom ROM flasher
├── 1-Click-Restore.bat                # Guided Windows 1-click stock rollback
├── apps/
│   └── DevModeToggle/                 # Privileged Developer Mode & ADB toggle app (source + APK)
├── assets/
│   └── custom_boot/                   # Google TV bootup.bmp splash & bootanimation.zip (mrsmith404)
├── config/                            # Default hotkeys, OTA hosts blocklist, privapp XML
├── preview/                           # Verified TV screenshots
├── release/
│   ├── flash_custom_rom.ps1           # fastbootd flash script (vbmeta, boot_a, odm_ext_a, super)
│   ├── restore_stock_rom.ps1          # Stock rollback script
│   └── PLACE_IMAGES_HERE.txt
├── scripts/
│   ├── backup_stock_stb.ps1           # Rooted ADB stock partition dumper + SHA-256
│   ├── guided_flash.ps1               # Bootloader -> replug check -> fastbootd orchestrator
│   ├── prepare_payload.py             # Stages ROM additions, native libs, boot scripts, theme
│   ├── build_images_on_stb.sh         # Builds shrunk ext4 system/product/system_ext on STB
│   ├── lpmake.py                      # Pure-Python Android liblp v10.2 super.img packer
│   └── lpunpack.py                    # Pure-Python Android liblp super.img unpacker
├── LICENSE
└── README.md
```

---

## Post-Flash & Factory Reset Notes

1. **First Boot / Factory Reset:** First boot runs `/system/bin/mrsmith_boot.sh` automatically — installs `YouTube TV`, `Gboard`, `Send Files to TV`, `Magisk` (user app), updated `Katniss` (`15040477`), sets `Gboard` default IME, applies `CleanYourTV` + `ambient-glass` theme, sets `ROLE_ASSISTANT`, and blocks JioStore silent auto-installs.
2. **ADB Authorization After Reset:** Wi-Fi ADB (`5555`) is auto-enabled even after a Factory Reset; simply tick *"Always allow from this computer"* on the TV RSA popup on first connection.
3. **Magisk After Reset:** Since Factory Reset wipes `/data/adb/magisk.db`, open the **Magisk** app once if an app requests root (no *"Abnormal state"* warning will appear).
4. **Remote Button Remapper Web UI:** Open `http://<STB_IP>:8080` in any browser on your Wi-Fi network to remap remote hotkeys.

---

## Credits & Disclaimer
- **Author / Maintainer:** [mrsmith404](https://github.com/mrsmith404)
- **Reverse Engineering & Build Automation:** Antigravity
- **ADB Unlock Research:** [JFC-Group/Housekeeping-PoC](https://github.com/JFC-Group/Housekeeping-PoC)
- **Bootloader Unlock & Magisk Root:** [NENGTI/jiostb-rooted](https://github.com/NENGTI/jiostb-rooted)
- **Launcher & Theme:** [Gathin23/cleanyourtv](https://github.com/Gathin23/cleanyourtv) (`ambient-glass`)
- **Other Upstream Projects:** `MindTheGapps`, `topjohnwu/Magisk`
- **Disclaimer:** Provided for educational use and modification of hardware you personally own. Always take a full backup before flashing; you assume all responsibility for modifications to your device.
