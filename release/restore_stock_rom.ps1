param(
    [string]$FastbootExe = ""
)

$ErrorActionPreference = "Continue"
$RelDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $RelDir
$DumpDir = Join-Path $RepoRoot "backup_stock\dump"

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

$SuperImg = Join-Path $DumpDir "super_stock.img"
$OdmExtImg = Join-Path $DumpDir "odm_ext_a.img"
$LogoImg = Join-Path $DumpDir "logo.img"
$BootImg = Join-Path $DumpDir "boot_a.img"
$VbmetaImg = Join-Path $DumpDir "vbmeta_a.img"
$VbmetaSysImg = Join-Path $DumpDir "vbmeta_system_a.img"

foreach ($f in @($SuperImg, $OdmExtImg, $BootImg, $VbmetaImg, $VbmetaSysImg)) {
    if (-not (Test-Path $f)) { throw "Missing stock backup image: $f" }
}

$dev = (& $FastbootExe devices | Select-Object -First 1)
if (-not $dev) { throw "No fastboot device detected." }
$Serial = ($dev -split "\s+")[0]
if ($Serial -match '\?') { throw "USB serial unreadable ($Serial) - unplug USB from PC for 2s, replug, and retry." }
Write-Host "Restoring stock backup to device: $Serial" -ForegroundColor Yellow

$userspace = (cmd /c "`"$FastbootExe`" -s $Serial getvar is-userspace 2>&1") -join "`n"
if ($userspace -notmatch "is-userspace:\s*yes") {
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
    if (-not $ready) { throw "fastbootd did not become ready." }
}
cmd /c "`"$FastbootExe`" -s $Serial snapshot-update cancel 2>&1" | Out-Null

& $FastbootExe -s $Serial flash vbmeta_a $VbmetaImg; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $FastbootExe -s $Serial flash vbmeta_system_a $VbmetaSysImg; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $FastbootExe -s $Serial flash boot_a $BootImg; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $FastbootExe -s $Serial flash odm_ext_a $OdmExtImg; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
if (Test-Path $LogoImg) {
    cmd /c "`"$FastbootExe`" -s $Serial flash logo `"$LogoImg`" 2>&1" | Out-Null
}
& $FastbootExe -s $Serial flash super $SuperImg; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host "`nStock backup restored! Rebooting..." -ForegroundColor Green
& $FastbootExe -s $Serial reboot
