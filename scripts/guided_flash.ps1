param(
    [switch]$Restore
)

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ScriptDir
$RelDir = Join-Path $RepoRoot "release"
$ReleaseBaseUrl = "https://github.com/mrsmith404/JMSC200A-Custom-OS/releases/download/v4.1.0"

function Ensure-PlatformTools {
    $cmdAdb = Get-Command "adb.exe" -ErrorAction SilentlyContinue
    $cmdFb = Get-Command "fastboot.exe" -ErrorAction SilentlyContinue
    if ($cmdAdb -and $cmdFb) {
        return @{ Adb = $cmdAdb.Source; Fastboot = $cmdFb.Source }
    }
    $localDirs = @(
        (Join-Path $RepoRoot "platform-tools"),
        (Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools"),
        (Join-Path $env:USERPROFILE "Downloads\STB\platform-tools"),
        (Join-Path $env:USERPROFILE "Downloads\platform-tools")
    )
    foreach ($d in $localDirs) {
        $a = Join-Path $d "adb.exe"
        $f = Join-Path $d "fastboot.exe"
        if ((Test-Path $a) -and (Test-Path $f)) {
            return @{ Adb = $a; Fastboot = $f }
        }
    }
    Write-Host "[*] Android Platform-Tools (adb/fastboot) not found. Downloading official Google zip..." -ForegroundColor Cyan
    $ptZip = Join-Path $RepoRoot "platform-tools-latest-windows.zip"
    & curl.exe -L --fail --progress-bar -o $ptZip "https://dl.google.com/android/repository/platform-tools-latest-windows.zip"
    if ($LASTEXITCODE -ne 0) { throw "Failed to download platform-tools." }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($ptZip, $RepoRoot)
    Remove-Item $ptZip -Force -ErrorAction SilentlyContinue
    return @{
        Adb = (Join-Path $RepoRoot "platform-tools\adb.exe")
        Fastboot = (Join-Path $RepoRoot "platform-tools\fastboot.exe")
    }
}

function Ensure-ReleaseImages {
    if (-not (Test-Path $RelDir)) { New-Item -ItemType Directory -Force -Path $RelDir | Out-Null }

    # Move any downloaded images placed next to 1-Click-Flash.bat into release\
    foreach ($fn in @("boot_a.img", "odm_ext_custom.img", "logo_custom.img", "vbmeta_a.img", "vbmeta_system_a.img", "super_custom.img", "super_custom.img.zip", "sha256sums.txt")) {
        $rootCopy = Join-Path $RepoRoot $fn
        $relCopy = Join-Path $RelDir $fn
        if ((Test-Path $rootCopy) -and -not (Test-Path $relCopy)) {
            Move-Item $rootCopy $relCopy -Force
        }
    }

    $needed = @("vbmeta_a.img", "vbmeta_system_a.img", "boot_a.img", "odm_ext_custom.img")
    $missing = @($needed | Where-Object { -not (Test-Path (Join-Path $RelDir $_)) })
    $hasSuper = (Test-Path (Join-Path $RelDir "super_custom.img")) -or (Test-Path (Join-Path $RelDir "super_custom.img.zip"))
    if (-not $hasSuper) { $missing += "super_custom.img.zip" }

    if ($missing.Count -gt 0) {
        Write-Host "[*] Missing ROM image(s) in release\: $($missing -join ', ')" -ForegroundColor Yellow
        $ans = Read-Host "Download prebuilt v4.1.0 ROM images from GitHub Release now (~1.01 GB)? [Y/n]"
        if ($ans -and $ans -notmatch '^[Yy]') {
            throw "Cannot flash without required images in $RelDir"
        }
        $missing += "sha256sums.txt"
        foreach ($f in ($missing | Select-Object -Unique)) {
            $dst = Join-Path $RelDir $f
            $url = "$ReleaseBaseUrl/$f"
            Write-Host "[*] Downloading $f ..." -ForegroundColor Cyan
            & curl.exe -L --fail --progress-bar -o $dst $url
            if ($LASTEXITCODE -ne 0) { throw "Failed to download $url" }
        }
    }

    $superImg = Join-Path $RelDir "super_custom.img"
    $superZip = Join-Path $RelDir "super_custom.img.zip"
    if (-not (Test-Path $superImg) -and (Test-Path $superZip)) {
        Write-Host "[*] Extracting super_custom.img.zip -> release\super_custom.img ..." -ForegroundColor Cyan
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [System.IO.Compression.ZipFile]::ExtractToDirectory($superZip, $RelDir)
    }

    $sumsFile = Join-Path $RelDir "sha256sums.txt"
    if (Test-Path $sumsFile) {
        Write-Host "[*] Verifying SHA-256 checksums..." -ForegroundColor Cyan
        $map = @{}
        Get-Content $sumsFile | ForEach-Object {
            if ($_ -match '^([0-9a-fA-F]{64})\s+(.+)$') {
                $map[$matches[2].Trim()] = $matches[1].ToLower()
            }
        }
        foreach ($f in @("boot_a.img", "odm_ext_custom.img", "vbmeta_a.img", "vbmeta_system_a.img", "super_custom.img")) {
            $p = Join-Path $RelDir $f
            if ($map.ContainsKey($f) -and (Test-Path $p)) {
                $h = (Get-FileHash $p -Algorithm SHA256).Hash.ToLower()
                if ($h -ne $map[$f]) {
                    throw "SHA-256 mismatch for $f! Expected $($map[$f]), got $h"
                }
            }
        }
        Write-Host "[+] Checksums verified OK." -ForegroundColor Green
    }
}

Write-Host "==========================================================" -ForegroundColor Cyan
if ($Restore) {
    Write-Host "  JMSC200A Stock ROM Restorer (mrsmith404)" -ForegroundColor Yellow
} else {
    Write-Host "  JMSC200A Custom TV OS v4.1.0 Flasher (mrsmith404)" -ForegroundColor Green
}
Write-Host "==========================================================" -ForegroundColor Cyan

$tools = Ensure-PlatformTools
$Adb = $tools.Adb
$Fastboot = $tools.Fastboot

if (-not $Restore) {
    Ensure-ReleaseImages
}

$ErrorActionPreference = "Continue"
Write-Host ""
Write-Host "IMPORTANT HARDWARE CHECK:" -ForegroundColor Yellow
Write-Host "  1. Model MUST be JMSC200A (ohm / Amlogic sc2) with UNLOCKED bootloader."
Write-Host "  2. Use a standard USB-A to USB-A Male data cable (without OTG)."
Write-Host "  3. Plug cable into STB's USB 2.0 (BLACK) port (NOT the blue USB 3.1 port)."
Write-Host ""

$fbDevs = & $Fastboot devices
if (-not $fbDevs) {
    $ip = Read-Host "Enter Jio STB IP address (e.g. 192.168.1.113) or press Enter if already in bootloader"
    if ($ip) {
        $target = if ($ip -match ":\d+$") { $ip } else { "${ip}:5555" }
        Write-Host "[*] Connecting to $target and rebooting to bootloader..." -ForegroundColor Cyan
        & $Adb connect $target
        & $Adb -s $target reboot bootloader
        Start-Sleep -Seconds 7
    }
}

while ($true) {
    $devs = (& $Fastboot devices | Select-Object -First 1)
    if ($devs -and ($devs -notmatch '\?')) {
        $serial = ($devs -split "\s+")[0]
        Write-Host "[+] Fastboot ready: $serial" -ForegroundColor Green
        break
    }
    if ($devs -match '\?') {
        Write-Host "[!] Fastboot detected unreadable serial (????????????) - normal first-boot quirk!" -ForegroundColor Yellow
    } else {
        $fbPnp = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match 'VID_18D1' }
        $badDrv = $false
        foreach ($p in $fbPnp) {
            $prov = (Get-PnpDeviceProperty -InstanceId $p.InstanceId -KeyName DEVPKEY_Device_DriverProvider -ErrorAction SilentlyContinue).Data
            if ($p.Status -ne 'OK' -or ($prov -notmatch 'Google')) { $badDrv = $true }
        }
        if ($badDrv) {
            $drvDir = Join-Path $RepoRoot "usb_driver"
            $infPath = Join-Path $drvDir "android_winusb.inf"
            if (-not (Test-Path $infPath)) {
                Write-Host "[*] Downloading official Google USB Driver into .\usb_driver\ ..." -ForegroundColor Cyan
                $drvZip = Join-Path $RepoRoot "latest_usb_driver_windows.zip"
                & curl.exe -L --fail --progress-bar -o $drvZip "https://dl.google.com/android/repository/latest_usb_driver_windows.zip"
                if ($LASTEXITCODE -eq 0) {
                    Add-Type -AssemblyName System.IO.Compression.FileSystem
                    [System.IO.Compression.ZipFile]::ExtractToDirectory($drvZip, $RepoRoot)
                    Remove-Item $drvZip -Force -ErrorAction SilentlyContinue
                }
            }
            Write-Host "[!] STB is connected in USB, but Google USB Driver (android_winusb.inf) is required!" -ForegroundColor Red
            Write-Host "    Fix: Win+X -> Device Manager -> Right-click 'USB download gadget' / 'Android'" -ForegroundColor Yellow
            Write-Host "      -> Update driver -> Browse my computer -> Let me pick -> Have Disk -> Browse:" -ForegroundColor Yellow
            Write-Host "         $infPath" -ForegroundColor Cyan
            Write-Host "      -> Select 'Android Bootloader Interface' -> Next/Yes." -ForegroundColor Yellow
        } else {
            Write-Host "[!] No fastboot device detected yet." -ForegroundColor Yellow
        }
    }
    Write-Host "    -> Unplug USB cable from LAPTOP for 2 seconds, plug back in (keep STB USB 2.0 connected),"
    Read-Host "    -> then press Enter to re-check"
}

if ($Restore) {
    & (Join-Path $RepoRoot "release\restore_stock_rom.ps1") -FastbootExe $Fastboot
} else {
    & (Join-Path $RepoRoot "release\flash_custom_rom.ps1") -FastbootExe $Fastboot
}
