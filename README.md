# Rush

Client-side visuals for RUSH on Roblox. Skins, crosshair, camera and lighting. No remotes are fired.

## Load

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/MaxxWasHere/rush/main/dist/rush_simple.luau"))()
```

Insert opens the menu. The key can be rebound in settings.

## Hub build

Bundled from `src/`, same loader:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/MaxxWasHere/rush/main/dist/rush_hub.luau"))()
```

Rebuild it with `scripts/build.ps1`.
