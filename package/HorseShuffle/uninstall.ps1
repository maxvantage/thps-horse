# HORSE Shuffle for THPS 1+2 and THPS 3+4 - uninstaller.
# Removes the four HorseShuffle scripts from <game>\Base\Binaries\Win64\ue4ss\Mods of each game found. UE4SS itself
# (dwmapi.dll and the ue4ss\ folder) goes too, but only if nothing else uses it: if there are other mods or files in there,
# or other UE4SS add-ons are switched on, it stays. Nothing else is touched.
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
$OURS = 'HorseSpotsTool', 'HorseScoreTool', 'HorseFinaleTool', 'HorseTurnsTool'
$STOCK = @{}                              # the files UE4SS v4.0.0 comes with: path -> SHA-256
foreach ($line in Get-Content (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'ue4ss-files.txt')) {
    $hash, $path = $line.Trim() -split ' ', 2
    if ($path) { $STOCK[$path.Replace('/', '\')] = $hash }
}
$STOCK_DIRS = @{}
foreach ($path in $STOCK.Keys) { $d = Split-Path -Parent $path; while ($d) { $STOCK_DIRS[$d] = $true; $d = Split-Path -Parent $d } }

# reasons to keep UE4SS: anything in its folder that neither it nor HorseShuffle put there, or an add-on that is switched on
function Get-OtherUses($bin) {
    foreach ($item in Get-ChildItem -LiteralPath (Join-Path $bin 'ue4ss') -Recurse -Force) {
        $rel = $item.FullName.Substring($bin.Length).TrimStart('\')
        if ($item.PSIsContainer) { if (-not $STOCK_DIRS[$rel]) { $rel }; continue }
        if ($rel -in 'ue4ss\UE4SS.log', 'ue4ss\imgui.ini', 'ue4ss\UE4SS-settings.ini', 'ue4ss\Mods\mods.txt') { continue }
        if (-not $STOCK[$rel]) { $rel }
        elseif ((Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash -ne $STOCK[$rel]) { "$rel (changed)" }
    }
    $list = Join-Path $bin 'ue4ss\Mods\mods.txt'
    if (Test-Path $list) {
        foreach ($line in Get-Content $list) {
            if ($line -match '^\s*([^;:]+?)\s*:\s*[1-9]' -and $OURS -notcontains $Matches[1]) { "$($Matches[1]) (switched on in mods.txt)" }
        }
    }
}

foreach ($g in $found) {
    $dll = Join-Path $g.Bin 'dwmapi.dll'; $dir = Join-Path $g.Bin 'ue4ss'
    $mine = @($OURS | ForEach-Object { Join-Path $dir "Mods\$_" } | Where-Object { Test-Path $_ })
    if (-not $mine) { Write-Host "$($g.Name): HORSE Shuffle isn't installed, nothing to do."; continue }
    foreach ($m in $mine) { Remove-Item -LiteralPath $m -Recurse -Force }
    if ((Test-Path $dll) -and (Get-FileHash $dll -Algorithm SHA256).Hash -ne $UE4SS_DLL_SHA256) {
        Write-Host "$($g.Name): HORSE Shuffle removed. dwmapi.dll isn't the one we installed, so it and the ue4ss folder were left alone."; continue
    }
    $others = @(Get-OtherUses ([IO.Path]::GetFullPath($g.Bin)))
    if ($others) {
        Write-Host "$($g.Name): HORSE Shuffle removed. UE4SS (the mod loader) was kept, because other things are using it:"
        $others | Select-Object -First 8 | ForEach-Object { Write-Host "    $_" }
        if ($others.Count -gt 8) { Write-Host "    ... and $($others.Count - 8) more" }
        Write-Host "  If you don't need any of that, you can delete dwmapi.dll and the ue4ss folder yourself, in $($g.Bin)"
        continue
    }
    if (Test-Path $dll) { Remove-Item $dll -Force }
    Remove-Item -LiteralPath $dir -Recurse -Force
    Write-Host "$($g.Name): HORSE Shuffle removed. Back to normal."
}
