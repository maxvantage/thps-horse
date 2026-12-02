# HORSE Shuffle for Tony Hawk's Pro Skater 3 + 4 (Steam, PC) - installer
#
# What it does:
#   1. Finds THPS 3+4 in your Steam libraries.
#   2. Downloads UE4SS v4.0.0 (an open-source Unreal Engine mod loader, MIT license) from its official GitHub
#      release and checks its SHA-256 fingerprint.
#   3. Copies UE4SS + the HorseShuffle script into  THPS34\Base\Binaries\Win64\  (dwmapi.dll + ue4ss\ folder).
#   4. Turns UE4SS into "play mode": no extra window, its cheat/console add-ons off, only HorseShuffle on.
# Nothing else in the game is changed. Run uninstall.ps1 (or Uninstall.cmd) to remove it again.
#
# Usage: double-click Install.cmd, or:  powershell -ExecutionPolicy Bypass -File install.ps1 [-GameDir <path to THPS34>]
param([string]$GameDir)
$ErrorActionPreference = 'Stop'
$UE4SS_URL    = 'https://github.com/UE4SS-RE/RE-UE4SS/releases/download/v4.0.0/UE4SS_v4.0.0.zip'
$UE4SS_SHA256 = '251AD0D1381A241750E036F5918CBF2B5D7EC58EBC608CB2DD09D459D0C81E45'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

function Find-Game {
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if (-not $steam) { $steam = 'C:\Program Files (x86)\Steam' }
    $libs = @($steam -replace '/', '\')
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path $vdf) {
        foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) { $libs += $m.Groups[1].Value -replace '\\\\', '\' }
    }
    foreach ($l in ($libs | Select-Object -Unique)) {
        $d = Join-Path $l 'steamapps\common\THPS34'
        if (Test-Path (Join-Path $d 'Base\Binaries\Win64\THPS34.exe')) { return $d }
    }
    return $null
}

Write-Host "HORSE Shuffle installer for THPS 3+4`n"
if (-not $GameDir) { $GameDir = Find-Game }
if (-not $GameDir -or -not (Test-Path (Join-Path $GameDir 'Base\Binaries\Win64\THPS34.exe'))) {
    throw "Couldn't find Tony Hawk's Pro Skater 3 + 4 (Steam). Run again with -GameDir 'D:\SteamLibrary\steamapps\common\THPS34'"
}
$bin = Join-Path $GameDir 'Base\Binaries\Win64'
Write-Host "Game found: $GameDir"
if (Get-Process THPS34 -ErrorAction SilentlyContinue | Where-Object { -not $_.Path -or $_.Path.StartsWith($GameDir, [StringComparison]::OrdinalIgnoreCase) }) { throw "Please close Tony Hawk's Pro Skater 3 + 4 first, then run this again." }

$dll = Join-Path $bin 'dwmapi.dll'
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

    if ((Test-Path $dll) -and (Get-FileHash $dll -Algorithm SHA256).Hash -ne (Get-FileHash (Join-Path $src 'dwmapi.dll') -Algorithm SHA256).Hash) {
        throw "There is already a different dwmapi.dll in $bin (another mod?). Not overwriting it."
    }
    Write-Host "Installing into $bin ..."
    Copy-Item (Join-Path $src 'dwmapi.dll') $dll -Force
    Copy-Item (Join-Path $src 'ue4ss') $bin -Recurse -Force

    # play mode: only HorseShuffle (written without a BOM; UE4SS rejects BOMs)
    $enc = New-Object System.Text.UTF8Encoding($false)
    $mods = "CheatManagerEnablerMod : 0`nConsoleCommandsMod : 0`nConsoleEnablerMod : 0`nSplitScreenMod : 0`nLineTraceMod : 0`nBPML_GenericFunctions : 0`nBPModLoaderMod : 0`n`n; Built-in keybinds, do not move up!`nKeybinds : 0`n"
    [IO.File]::WriteAllText((Join-Path $bin 'ue4ss\Mods\mods.txt'), $mods, $enc)
    $iniPath = Join-Path $bin 'ue4ss\UE4SS-settings.ini'
    $ini = [IO.File]::ReadAllText($iniPath)
    $ini = $ini -replace '(?m)^ConsoleEnabled = \d', 'ConsoleEnabled = 0' -replace '(?m)^GuiConsoleEnabled = \d', 'GuiConsoleEnabled = 0' -replace '(?m)^GuiConsoleVisible = \d', 'GuiConsoleVisible = 0'
    [IO.File]::WriteAllText($iniPath, $ini, $enc)

    $modDst = Join-Path $bin 'ue4ss\Mods\HorseSpotsTool'
    New-Item -ItemType Directory -Force (Join-Path $modDst 'Scripts'), (Join-Path $modDst 'out') | Out-Null
    Copy-Item (Join-Path $here 'HorseSpotsTool\Scripts\main.lua') (Join-Path $modDst 'Scripts\main.lua') -Force
    Copy-Item (Join-Path $here 'HorseSpotsTool\enabled.txt') (Join-Path $modDst 'enabled.txt') -Force
}
finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }

Write-Host "`nDone! Start THPS 3+4 and play HORSE: every start spot on a level is used once before any repeats."
Write-Host "To remove it later, run Uninstall.cmd."
