# HORSE Shuffle for THPS 1+2 and THPS 3+4 - uninstaller. Removes dwmapi.dll (only if it is UE4SS's) and the ue4ss\
# folder from <game>\Base\Binaries\Win64 of each game found. Nothing else is touched.
# Usage: double-click Uninstall.cmd, or:  powershell -ExecutionPolicy Bypass -File uninstall.ps1 [-GameDir <path to THPS12 or THPS34>]
param([string]$GameDir)
$ErrorActionPreference = 'Stop'
$UE4SS_DLL_SHA256 = (Get-Content (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'ue4ss-dwmapi.sha256') -Raw).Trim()
$GAMES = [ordered]@{ 'THPS12' = "Tony Hawk's Pro Skater 1 + 2"; 'THPS34' = "Tony Hawk's Pro Skater 3 + 4" }

# all supported games found in the Steam libraries, or just -GameDir
function Get-GameDirs {
    if ($GameDir) { $cands = @($GameDir) }
    else {
        $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
        if (-not $steam) { $steam = 'C:\Program Files (x86)\Steam' }
        $libs = @($steam -replace '/', '\')
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) { $libs += $m.Groups[1].Value -replace '\\\\', '\' }
        }
        $cands = foreach ($l in $libs) { foreach ($g in $GAMES.Keys) { "$($l.TrimEnd('\'))\steamapps\common\$g" } }
    }
    $seen = @{}
    foreach ($d in $cands) {
        $key = $d.TrimEnd('\').ToLower()
        if ($seen[$key]) { continue }; $seen[$key] = $true
        foreach ($g in $GAMES.Keys) {
            if (Test-Path "$d\Base\Binaries\Win64\$g.exe") { [pscustomobject]@{ Exe = $g; Name = $GAMES[$g]; Dir = $d; Bin = "$d\Base\Binaries\Win64" } }
        }
    }
}
function Assert-Closed($game) {
    $running = Get-Process $game.Exe -ErrorAction SilentlyContinue | Where-Object { -not $_.Path -or $_.Path.StartsWith($game.Dir, [StringComparison]::OrdinalIgnoreCase) }
    if ($running) { throw "Please close $($game.Name) first, then run this again." }
}

$found = @(Get-GameDirs)
if (-not $found) { throw "Couldn't find THPS 1+2 or THPS 3+4. Run again with -GameDir 'D:\SteamLibrary\steamapps\common\THPS34'" }
foreach ($g in $found) { Assert-Closed $g }
foreach ($g in $found) {
    $dll = Join-Path $g.Bin 'dwmapi.dll'; $dir = Join-Path $g.Bin 'ue4ss'
    if ((Test-Path $dll) -and (Get-FileHash $dll -Algorithm SHA256).Hash -ne $UE4SS_DLL_SHA256) {
        Write-Host "$($g.Name): dwmapi.dll isn't the UE4SS one we installed; leaving this game alone."; continue
    }
    if (-not (Test-Path $dll) -and -not (Test-Path $dir)) { Write-Host "$($g.Name): not installed, nothing to do."; continue }
    if (Test-Path $dll) { Remove-Item $dll -Force }
    if (Test-Path $dir) { Remove-Item $dir -Recurse -Force }
    Write-Host "$($g.Name): HORSE Shuffle removed. Back to normal."
}
