# Rush

Client-side visuals for RUSH on Roblox. Skins, wraps, charms, crosshair, camera and lighting. No game remotes are fired.

## Load

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/MaxxWasHere/rush/main/dist/rush_simple.luau"))()
```

Insert opens the menu. The key can be rebound in settings.

## Auto execute

Copy `autoexec/rush.luau` into your executor's autoexec folder. The script then loads every time you join RUSH and does nothing in other games.

With Auto Execute on in the misc tab it also reloads after a teleport or rejoin, on executors that have `queue_on_teleport`. Turning it off there stops both.

## What's in it

- Skins, wraps and charms for every weapon, with a 3D preview. Right-click an item to favorite it. Search matches names and rarities.
- 18 custom wraps, plus an editor for your own: three colors, material, reflectance, animation. Saved wraps go to `rush_client/wraps`.
- Random loadout for one weapon or all of them.
- Lighting presets, color grading, no fog, FOV, zoom, viewmodel offset and tilt.
- Crosshair with outline, center dot, opacity, rotation, spin and rainbow color.
- Configs with autoload, themes, keybinds, anti-AFK, rejoin and a panic key that unloads everything.

## Hub build

Bundled from `src/`, same loader:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/MaxxWasHere/rush/main/dist/rush_hub.luau"))()
```

## Development

`scripts/build.ps1` bundles `src/` into `dist/rush_hub.luau`.

`scripts/smoke.ps1` runs `dist/rush_simple.luau` against a mock Roblox API and fires every callback. It needs the [luau CLI](https://github.com/luau-lang/luau/releases):

```powershell
scripts/smoke.ps1 -Luau path\to\luau.exe
```
