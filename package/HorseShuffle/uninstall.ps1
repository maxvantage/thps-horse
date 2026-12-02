# HORSE Shuffle for THPS 3+4 - uninstaller. Removes dwmapi.dll (only if it is UE4SS's) and the ue4ss\ folder
# from THPS34\Base\Binaries\Win64. Nothing else is touched.
# Usage: double-click Uninstall.cmd, or:  powershell -ExecutionPolicy Bypass -File uninstall.ps1 [-GameDir <path to THPS34>]
param([string]$GameDir)
$ErrorActionPreference = 'Stop'
$UE4SS_DLL_SHA256 = (Get-Content (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'ue4ss-dwmapi.sha256') -Raw).Trim()

if (-not $GameDir) {
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if (-not $steam) { $steam = 'C:\Program Files (x86)\Steam' }
    $libs = @($steam -replace '/', '\')
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path $vdf) { foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) { $libs += $m.Groups[1].Value -replace '\\\\', '\' } }
    foreach ($l in ($libs | Select-Object -Unique)) {
        $d = Join-Path $l 'steamapps\common\THPS34'
        if (Test-Path (Join-Path $d 'Base\Binaries\Win64\THPS34.exe')) { $GameDir = $d; break }
    }
}
if (-not $GameDir) { throw "Couldn't find THPS 3+4. Run again with -GameDir 'D:\SteamLibrary\steamapps\common\THPS34'" }
if (Get-Process THPS34 -ErrorAction SilentlyContinue | Where-Object { -not $_.Path -or $_.Path.StartsWith($GameDir, [StringComparison]::OrdinalIgnoreCase) }) { throw "Please close Tony Hawk's Pro Skater 3 + 4 first." }
$bin = Join-Path $GameDir 'Base\Binaries\Win64'
$dll = Join-Path $bin 'dwmapi.dll'
if (Test-Path $dll) {
    if ((Get-FileHash $dll -Algorithm SHA256).Hash -ne $UE4SS_DLL_SHA256) { throw "dwmapi.dll in $bin isn't the UE4SS one; leaving it alone." }
    Remove-Item $dll -Force
}
if (Test-Path (Join-Path $bin 'ue4ss')) { Remove-Item (Join-Path $bin 'ue4ss') -Recurse -Force }
Write-Host "HORSE Shuffle removed. THPS 3+4 is back to normal."
