param(
    [string]$FastbootExe = ""
)

$ErrorActionPreference = "Continue"
$RelDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $RelDir

function Resolve-Tool([string]$Name, [string]$Explicit) {
    if ($Explicit -and (Test-Path $Explicit)) { return $Explicit }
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
    throw "Could not locate $Name. Install Android platform-tools or place it in .\platform-tools\"
}

$FastbootExe = Resolve-Tool "fastboot.exe" $FastbootExe

$SuperImg = Join-Path $RelDir "super_custom.img"
$SuperZip = Join-Path $RelDir "super_custom.img.zip"
$BootImg = Join-Path $RelDir "boot_a.img"
$OdmExtImg = Join-Path $RelDir "odm_ext_custom.img"
$VbmetaImg = Join-Path $RelDir "vbmeta_a.img"
$VbmetaSysImg = Join-Path $RelDir "vbmeta_system_a.img"

if (-not (Test-Path $SuperImg) -and (Test-Path $SuperZip)) {
    Write-Host "Extracting super_custom.img.zip -> super_custom.img ..." -ForegroundColor Cyan
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($SuperZip, $RelDir)
}

foreach ($f in @($SuperImg, $BootImg, $OdmExtImg, $VbmetaImg, $VbmetaSysImg)) {
    if (-not (Test-Path $f)) { throw "Missing required image: $f" }
}

$dev = (& $FastbootExe devices | Select-Object -First 1)
if (-not $dev) { throw "No fastboot device detected. Connect USB 2.0 (black) port in bootloader/fastbootd mode." }
$Serial = ($dev -split "\s+")[0]
if ($Serial -match '\?') { throw "USB serial unreadable ($Serial) - unplug USB from PC for 2s, replug, and retry." }
Write-Host "Using fastboot device: $Serial" -ForegroundColor Cyan

$unlocked = (cmd /c "`"$FastbootExe`" -s $Serial getvar unlocked 2>&1") -join "`n"
$userspace = (cmd /c "`"$FastbootExe`" -s $Serial getvar is-userspace 2>&1") -join "`n"
if ($userspace -notmatch "is-userspace:\s*yes") {
    if ($unlocked -match "unlocked:\s*no") {
        throw "Bootloader appears locked (unlocked: no). Unlock bootloader first using jiostb-rooted!"
    }
    Write-Host "Rebooting bootloader -> fastbootd..." -ForegroundColor Yellow
    & $FastbootExe -s $Serial reboot fastboot
    if ($LASTEXITCODE -ne 0) { throw "Failed to enter fastbootd" }
    $ready = $false
    for ($i = 0; $i -lt 15; $i++) {
        Start-Sleep -Seconds 2
        $d = & $FastbootExe devices
        if ($d -match [regex]::Escape($Serial)) {
            $u2 = (cmd /c "`"$FastbootExe`" -s $Serial getvar is-userspace 2>&1") -join "`n"
            if ($u2 -match "is-userspace:\s*yes") { $ready = $true; break }
        }
    }
    if (-not $ready) { throw "fastbootd did not become ready. Check USB 2.0 (black) port cable." }
}

cmd /c "`"$FastbootExe`" -s $Serial snapshot-update cancel 2>&1" | Out-Null

Write-Host "Disabling AVB/verity on vbmeta_a & vbmeta_system_a..." -ForegroundColor Cyan
& $FastbootExe -s $Serial --disable-verity --disable-verification flash vbmeta_a $VbmetaImg; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $FastbootExe -s $Serial --disable-verity --disable-verification flash vbmeta_system_a $VbmetaSysImg; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "Flashing boot_a (Magisk boot)..." -ForegroundColor Cyan
& $FastbootExe -s $Serial flash boot_a $BootImg; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "Flashing odm_ext_a (Google TV bootup.bmp)..." -ForegroundColor Cyan
& $FastbootExe -s $Serial flash odm_ext_a $OdmExtImg; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "Flashing super_custom.img (2 GiB)..." -ForegroundColor Yellow
& $FastbootExe -s $Serial flash super $SuperImg; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "`nCustom JMSC200A OS flashed successfully! Rebooting..." -ForegroundColor Green
& $FastbootExe -s $Serial reboot
