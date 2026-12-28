# HORSE Shuffle for Tony Hawk's Pro Skater 1 + 2 and 3 + 4 (Steam, PC) - installer
#
# What it does:
#   1. Finds THPS 1+2 and/or THPS 3+4 in your Steam libraries (installs into whichever you have).
#   2. Downloads UE4SS v4.0.0 (an open-source Unreal Engine mod loader, MIT license) from its official GitHub
#      release and checks its SHA-256 fingerprint.
#   3. Copies UE4SS + the four HorseShuffle scripts (shuffle, score to beat, big ending, quicker turns) into  <game>\Base\Binaries\Win64\  (dwmapi.dll + ue4ss\ folder).
#   4. Turns UE4SS into "play mode": no extra window, its cheat/console add-ons off, only HorseShuffle on.
# If UE4SS v4.0.0 is already there (an older HORSE Shuffle, or your own mods), it is kept as it is, with its mods and
# settings, and only the four scripts are added or updated.
# Nothing else in the game is changed. Run uninstall.ps1 (or Uninstall.cmd) to remove it again.
#
# Usage: double-click Install.cmd, or:  powershell -ExecutionPolicy Bypass -File install.ps1 [-GameDir <path to THPS12 or THPS34>]
param([string]$GameDir)
$ErrorActionPreference = 'Stop'
$UE4SS_URL    = 'https://github.com/UE4SS-RE/RE-UE4SS/releases/download/v4.0.0/UE4SS_v4.0.0.zip'
$UE4SS_SHA256 = '251AD0D1381A241750E036F5918CBF2B5D7EC58EBC608CB2DD09D459D0C81E45'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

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

Write-Host "HORSE Shuffle installer for THPS 1+2 and THPS 3+4`n"
$found = @(Get-GameDirs)
if (-not $found) { throw "Couldn't find THPS 1+2 or THPS 3+4 (Steam). Run again with -GameDir 'D:\SteamLibrary\steamapps\common\THPS34'" }
foreach ($g in $found) { Write-Host "Found: $($g.Name)  ($($g.Dir))"; Assert-Closed $g }

$tmp = Join-Path $env:TEMP ("HorseShuffle_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $tmp | Out-Null
try {
    Write-Host "Downloading UE4SS v4.0.0 from GitHub..."
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $zip = Join-Path $tmp 'UE4SS.zip'
    Invoke-WebRequest $UE4SS_URL -OutFile $zip -UseBasicParsing -Headers @{ 'User-Agent' = 'HorseShuffle-installer' }
    if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $UE4SS_SHA256) { throw "Downloaded UE4SS doesn't match the expected fingerprint; not installing." }
    Expand-Archive $zip -DestinationPath (Join-Path $tmp 'x')
    $src = Join-Path $tmp 'x'

    # check every game before touching any of them
    foreach ($g in $found) {
        $bin = $g.Bin; $dll = Join-Path $bin 'dwmapi.dll'
        if ((Test-Path $dll) -and (Get-FileHash $dll -Algorithm SHA256).Hash -ne (Get-FileHash (Join-Path $src 'dwmapi.dll') -Algorithm SHA256).Hash) {
            throw "There is already a different dwmapi.dll in $bin (another mod?). Not overwriting it."
        }
        $core = Join-Path $bin 'ue4ss\UE4SS.dll'
        if ((Test-Path $core) -and (Get-FileHash $core -Algorithm SHA256).Hash -ne (Get-FileHash (Join-Path $src 'ue4ss\UE4SS.dll') -Algorithm SHA256).Hash) {
            throw "There is already a different version of UE4SS in $bin (used by another mod?). Not overwriting it."
        }
    }
    foreach ($g in $found) {
        $bin = $g.Bin; $dll = Join-Path $bin 'dwmapi.dll'
        Write-Host "Installing into $bin ..."
        # copy only what isn't there yet: an existing UE4SS may hold other people's mods and settings
        $isNew = @{}
        foreach ($f in Get-ChildItem $src -Recurse -File) {
            $rel = $f.FullName.Substring($src.Length).TrimStart('\'); $dst = Join-Path $bin $rel
            if (Test-Path -LiteralPath $dst) { continue }
            New-Item -ItemType Directory -Force (Split-Path -Parent $dst) | Out-Null
            Copy-Item -LiteralPath $f.FullName $dst
            $isNew[$rel] = $true
        }

        # play mode: only HorseShuffle (written without a BOM; UE4SS rejects BOMs)
        $enc = New-Object System.Text.UTF8Encoding($false)
        $mods = "CheatManagerEnablerMod : 0`nConsoleCommandsMod : 0`nConsoleEnablerMod : 0`nSplitScreenMod : 0`nLineTraceMod : 0`nBPML_GenericFunctions : 0`nBPModLoaderMod : 0`n`n; Built-in keybinds, do not move up!`nKeybinds : 0`n"
        if ($isNew['ue4ss\Mods\mods.txt']) { [IO.File]::WriteAllText((Join-Path $bin 'ue4ss\Mods\mods.txt'), $mods, $enc) }
        else { Write-Host "  UE4SS is already there: keeping its mods and settings." }
        $iniPath = Join-Path $bin 'ue4ss\UE4SS-settings.ini'
        if ($isNew['ue4ss\UE4SS-settings.ini']) {
            $ini = [IO.File]::ReadAllText($iniPath)
            $ini = $ini -replace '(?m)^ConsoleEnabled = \d', 'ConsoleEnabled = 0' -replace '(?m)^GuiConsoleEnabled = \d', 'GuiConsoleEnabled = 0' -replace '(?m)^GuiConsoleVisible = \d', 'GuiConsoleVisible = 0'
            [IO.File]::WriteAllText($iniPath, $ini, $enc)
        }

        foreach ($mod in 'HorseSpotsTool', 'HorseScoreTool', 'HorseFinaleTool', 'HorseTurnsTool') {
            $modSrc = Join-Path $here $mod; $modDst = Join-Path $bin "ue4ss\Mods\$mod"
            New-Item -ItemType Directory -Force (Join-Path $modDst 'Scripts'), (Join-Path $modDst 'out') | Out-Null
            Copy-Item (Join-Path $modSrc 'Scripts\main.lua') (Join-Path $modDst 'Scripts\main.lua') -Force
            Copy-Item (Join-Path $modSrc 'enabled.txt') (Join-Path $modDst 'enabled.txt') -Force
            # keep settings the player has already adjusted
            foreach ($file in 'position.txt', 'finale.txt', 'turns.txt') {
                $set = Join-Path $modSrc $file; $setDst = Join-Path $modDst $file
                if ((Test-Path $set) -and -not (Test-Path $setDst)) { Copy-Item $set $setDst }
            }
        }
    }
}
finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }

Write-Host "`nDone! Start the game and play HORSE: every start spot on a level is used once before any repeats,`nand the score you're trying to beat is shown next to your own. One press between turns instead of two. Lose, and the ending is big and red, like the original games."
Write-Host "To remove it later, run Uninstall.cmd."
