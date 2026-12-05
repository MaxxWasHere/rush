if not game:IsLoaded() then game.Loaded:Wait() end
local g = (getgenv and getgenv()) or _G
if g.__RUSH_AUTO or game.GameId ~= 9938400315 then return end
g.__RUSH_AUTO = 0
local src = game:HttpGet("https://raw.githubusercontent.com/MaxxWasHere/rush/main/dist/rush_simple.luau")
g.__RUSH_AUTO = 1
loadstring(src)()
