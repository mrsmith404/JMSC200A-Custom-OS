param(
    [switch]$Restore
)

$ErrorActionPreference = "Continue"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ScriptDir

function Resolve-Tool([string]$Name) {
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = @(
        (Join-Path $RepoRoot "platform-tools\$Name"),
        (Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\$Name"),
        (Join-Path $env:USERPROFILE "Downloads\STB\platform-tools\$Name"),
        (Join-Path $env:USERPROFILE "Downloads\platform-tools\$Name")
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }
    throw "Missing $Name! Download Android SDK Platform-Tools and add to PATH or .\platform-tools\"
}

$Adb = Resolve-Tool "adb.exe"
$Fastboot = Resolve-Tool "fastboot.exe"

Write-Host "==========================================================" -ForegroundColor Cyan
if ($Restore) {
    Write-Host "  JMSC200A Stock ROM Restorer (mrsmith404)" -ForegroundColor Yellow
} else {
    Write-Host "  JMSC200A Custom TV OS Flasher (mrsmith404)" -ForegroundColor Green
}
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "IMPORTANT HARDWARE CHECK:" -ForegroundColor Yellow
Write-Host "  1. Model MUST be JMSC200A (ohm / Amlogic sc2) with UNLOCKED bootloader."
Write-Host "  2. Plug your USB cable into the STB's USB 2.0 (BLACK) port"
Write-Host "     (NOT the blue USB 3.1 port - USB 3.1 is host-only!)."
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
        Write-Host "[!] No fastboot device detected yet." -ForegroundColor Yellow
    }
    Write-Host "    -> Unplug USB cable from LAPTOP for 2 seconds, plug back in (keep STB USB 2.0 connected),"
    Read-Host "    -> then press Enter to re-check"
}

if ($Restore) {
    & (Join-Path $RepoRoot "release\restore_stock_rom.ps1") -FastbootExe $Fastboot
} else {
    & (Join-Path $RepoRoot "release\flash_custom_rom.ps1") -FastbootExe $Fastboot
}
