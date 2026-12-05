# Runs dist/rush_simple.luau against a mock Roblox API and fires every callback.
# Needs the luau CLI from github.com/luau-lang/luau/releases: pass its path or have it on PATH.
param([string]$Luau = "luau")
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$script = (Get-Content "$root/dist/rush_simple.luau" -Raw) -replace "`r", ""
$loader = ((Get-Content "$root/autoexec/rush.luau" -Raw) -replace "`r", "").Trim()
if (-not $script.Contains($loader)) { throw "autoexec/rush.luau does not match LOADER in dist/rush_simple.luau" }
$parts = (Get-Content "$PSScriptRoot/smoke.luau" -Raw) -split "--@SCRIPT@", 2
$tmp = Join-Path ([IO.Path]::GetTempPath()) "rush_smoke.luau"
[IO.File]::WriteAllText($tmp, $parts[0] + "`nlocal function SCRIPT()`n" + $script + "`nend`n" + $parts[1])
& $Luau $tmp
exit $LASTEXITCODE
