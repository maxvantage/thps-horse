# Install / uninstall / status for UE4SS in a THPS game's Binaries folder.
# Touches ONLY <game>\Base\Binaries\Win64\dwmapi.dll and <game>\Base\Binaries\Win64\ue4ss\
# usage: .\scripts\ue4ss.ps1 -Game THPS34|THPS12 -Action install|uninstall|status
param(
    [Parameter(Mandatory)][ValidateSet('THPS12', 'THPS34')][string]$Game,
    [Parameter(Mandatory)][ValidateSet('install', 'uninstall', 'status', 'pull')][string]$Action
)
$ErrorActionPreference = 'Stop'
$root  = Split-Path $PSScriptRoot -Parent
$stage = Join-Path $root 'tools\ue4ss-v4.0.0'
$bin   = "C:\Program Files (x86)\Steam\steamapps\common\$Game\Base\Binaries\Win64"
$dll   = Join-Path $bin 'dwmapi.dll'
$dir   = Join-Path $bin 'ue4ss'
$stageDllHash = (Get-FileHash (Join-Path $stage 'dwmapi.dll') -Algorithm SHA256).Hash

if (-not (Test-Path (Join-Path $bin "$Game.exe"))) { throw "Game exe not found in $bin" }
if (Get-Process $Game -ErrorAction SilentlyContinue) { if ($Action -notin 'status', 'pull') { throw "$Game is running; close it first." } }

switch ($Action) {
    'status' {
        "dwmapi.dll : $(if (Test-Path $dll) { if ((Get-FileHash $dll -Algorithm SHA256).Hash -eq $stageDllHash) { 'present (UE4SS v4.0.0)' } else { 'present (NOT ours)' } } else { 'absent' })"
        "ue4ss\     : $(if (Test-Path $dir) { 'present' } else { 'absent' })"
    }
    'install' {
        if ((Test-Path $dll) -and (Get-FileHash $dll -Algorithm SHA256).Hash -ne $stageDllHash) {
            throw "A different dwmapi.dll already exists in $bin; not overwriting."
        }
        Copy-Item (Join-Path $stage 'dwmapi.dll') $dll -Force
        Copy-Item (Join-Path $stage 'ue4ss') $bin -Recurse -Force
        # our own Lua mod (enabled via its enabled.txt)
        $modDst = Join-Path $dir 'Mods\HorseSpotsTool'
        New-Item -ItemType Directory -Force (Join-Path $modDst 'out') | Out-Null
        Copy-Item (Join-Path $root 'mod\HorseSpotsTool\Scripts') $modDst -Recurse -Force
        Copy-Item (Join-Path $root 'mod\HorseSpotsTool\enabled.txt') $modDst -Force
        "Installed UE4SS v4.0.0 + HorseSpotsTool into $bin"
    }
    'pull' {
        $src = Join-Path $dir 'Mods\HorseSpotsTool\out'
        $dst = Join-Path $root "dumps\$Game\spots"
        New-Item -ItemType Directory -Force $dst | Out-Null
        Get-ChildItem $src -File -Filter *.csv | Copy-Item -Destination $dst -Force -PassThru | ForEach-Object { "pulled $($_.Name)" }
    }
    'uninstall' {
        if (Test-Path $dll) {
            if ((Get-FileHash $dll -Algorithm SHA256).Hash -ne $stageDllHash) { throw "dwmapi.dll in $bin is not UE4SS's; leaving it." }
            Remove-Item $dll -Force
        }
        if (Test-Path $dir) { Remove-Item $dir -Recurse -Force }
        "Removed UE4SS from $bin"
    }
}
