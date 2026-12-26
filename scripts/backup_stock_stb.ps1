param(
    [Parameter(Mandatory = $true)][string]$StbIp
)

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ScriptDir
$DumpDir = Join-Path $RepoRoot "backup_stock\dump"
New-Item -ItemType Directory -Force -Path $DumpDir | Out-Null

function Resolve-Adb {
    $cmd = Get-Command "adb.exe" -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($c in @(
        (Join-Path $RepoRoot "platform-tools\adb.exe"),
        (Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"),
        (Join-Path $env:USERPROFILE "Downloads\STB\platform-tools\adb.exe")
    )) {
        if (Test-Path $c) { return $c }
    }
    throw "adb.exe not found."
}

$Adb = Resolve-Adb
$Target = if ($StbIp -match ":\d+$") { $StbIp } else { "${StbIp}:5555" }
& $Adb connect $Target

$suCheck = & $Adb -s $Target shell "su -c id 2>&1"
if ($suCheck -notmatch "uid=0") {
    throw "Root shell (su) required for full partition backup. Root via jiostb-rooted first! Output: $suCheck"
}

Write-Host "Dumping JMSC200A stock partitions on STB -> /data/local/tmp/stk_bak ..." -ForegroundColor Cyan
$dumpCmd = @'
mkdir -p /data/local/tmp/stk_bak
for p in boot_a vbmeta_a vbmeta_system_a dtbo_a vendor_boot_a odm_ext_a oem_a logo env misc; do
  if [ -e "/dev/block/by-name/$p" ]; then
    dd if="/dev/block/by-name/$p" of="/data/local/tmp/stk_bak/${p}.img" bs=4194304 2>/dev/null
  fi
done
dd if=/dev/block/by-name/super of=/data/local/tmp/stk_bak/super_stock.img bs=4194304 2>/dev/null
lpdump > /data/local/tmp/stk_bak/lpdump.txt 2>/dev/null || true
chmod 644 /data/local/tmp/stk_bak/*
ls -lh /data/local/tmp/stk_bak
'@
$dumpCmd.Replace("`r`n", "`n") | & $Adb -s $Target shell "su"

Write-Host "Pulling backup files to $DumpDir ..." -ForegroundColor Cyan
& $Adb -s $Target pull /data/local/tmp/stk_bak/. $DumpDir
& $Adb -s $Target shell "su -c 'rm -rf /data/local/tmp/stk_bak'"

Get-FileHash "$DumpDir\*" -Algorithm SHA256 | ForEach-Object {
    "$($_.Hash.ToLower())  $(Split-Path $_.Path -Leaf)"
} | Set-Content (Join-Path $DumpDir "sha256sums.txt")

Write-Host "`nBackup complete and SHA-256 saved to $DumpDir\sha256sums.txt" -ForegroundColor Green
