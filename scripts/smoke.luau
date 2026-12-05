-- Smoke test for dist/rush_simple.luau. Run scripts/smoke.ps1, which splices the script in at the marker.
-- Permissive Roblox mock. Any property or method exists; instances keep what is set on them,
-- property-changed signals fire, files and JSON round-trip in memory.
local meta = setmetatable({}, { __mode = "k" })
local MT = {}
local conns, steps, queued = {}, {}, nil
local FILES, EVER, JSON, jsonN, decoded = {}, {}, {}, 0, 0
local TEXT = ""
local swallowed = {}
local realPcall = pcall
local EMPTY = { GetDescendants = true, GetChildren = true, GetPlayers = true }
local NILRET = { FindFirstChild = true, FindFirstChildOfClass = true, FindFirstAncestor = true, FindFirstAncestorOfClass = true, GetAttribute = true, GetFocusedTextBox = true }
local NUM = { ClockTime = 12, Brightness = 2, ExposureCompensation = 0, FieldOfView = 70, PlaceId = 1, GameId = 9938400315, X = 3, Y = 4, Z = 1, R = 1, G = 0.5, B = 0.25, FogStart = 0, FogEnd = 1000, Density = 0.3, Haze = 0, Rotation = 0, Magnitude = 1, Transparency = 0, Scale = 0.5, Offset = 2 }
local BOOL = { GlobalShadows = true, Enabled = true, Visible = true }
local function mock(name, leaf)
    local m = setmetatable({}, MT); meta[m] = { name = name, leaf = leaf, props = {}, sig = {} }; return m
end
MT.__index = function(self, k)
    local d = meta[self]
    if d.props[k] ~= nil then return d.props[k] end
    if k == nil or type(k) == "number" then
        if k == nil then error("table index is nil") end
        return nil
    end
    if k == "Name" then return d.leaf end
    if NUM[k] ~= nil and not (d.udim2 and (k == "X" or k == "Y")) then return NUM[k] end
    if BOOL[k] ~= nil then return BOOL[k] end
    local v = mock(d.name .. "." .. tostring(k), tostring(k)); d.props[k] = v; return v
end
MT.__newindex = function(self, k, v)
    local d = meta[self]
    if k == "Text" and d.cls == "TextBox" then v = TEXT end   -- name inputs read back TEXT for the run
    local old = d.props[k]; d.props[k] = v
    if old ~= v and d.sig[k] then for _, fn in ipairs(d.sig[k]) do fn() end end
end
MT.__call = function(self, ...)
    local d = meta[self]; local leaf = d.leaf
    if EMPTY[leaf] then return {} end
    if NILRET[leaf] then return nil end
    if leaf == "IsA" or leaf == "IsDescendantOf" then return false end
    if leaf == "IsLoaded" then return true end
    if leaf == "JSONEncode" then jsonN += 1; JSON["J" .. jsonN] = (select(2, ...)); return "J" .. jsonN end
    if leaf == "JSONDecode" then local t = JSON[(select(2, ...))]; if t == nil then error("bad json") end; decoded += 1; return t end
    if leaf == "ToHSV" then return 0.1, 0.5, 1 end
    if leaf == "GetPropertyChangedSignal" then
        local s = mock(d.name .. "()", leaf); meta[s].owner, meta[s].prop = (...), (select(2, ...)); return s
    end
    if leaf == "Connect" then
        local src, fn = ...
        local sd = meta[src]
        if sd and sd.owner then
            local od = meta[sd.owner]; od.sig[sd.prop] = od.sig[sd.prop] or {}; table.insert(od.sig[sd.prop], fn)
        else
            table.insert(conns, { name = d.name, fn = fn })
        end
        return mock("conn", "conn")
    end
    if leaf == "BindToRenderStep" then table.insert(steps, (select(4, ...))); return nil end
    local m = mock(d.name .. "()", leaf)
    if d.name == "Instance.new" then meta[m].cls = (...); meta[m].leaf = tostring((...)) end
    if d.name:sub(1, 6) == "UDim2." then meta[m].udim2 = true end
    return m
end
MT.__concat = function(a, b) return tostring(a) .. tostring(b) end
MT.__tostring = function(self) return "<" .. meta[self].name .. ">" end
for _, op in ipairs({ "__add", "__sub", "__mul", "__div", "__mod", "__unm" }) do MT[op] = function() return mock("arith", "arith") end end
MT.__len = function() return 0 end
MT.__lt = function() return false end
MT.__le = function() return true end

game, Enum, Instance = mock("game", "game"), mock("Enum", "Enum"), mock("Instance", "Instance")
Color3, Vector2, Vector3, UDim, UDim2, CFrame = mock("Color3", "Color3"), mock("Vector2", "Vector2"), mock("Vector3", "Vector3"), mock("UDim", "UDim"), mock("UDim2", "UDim2"), mock("CFrame", "CFrame")
ColorSequence, NumberSequence, ColorSequenceKeypoint = mock("ColorSequence", "x"), mock("NumberSequence", "x"), mock("ColorSequenceKeypoint", "x")
task = { delay = function(_, f) f() end, defer = function(f) f() end, spawn = function(f) f() end, wait = function() end }
queue_on_teleport = function(s) queued = s end
setclipboard = function() end
identifyexecutor = function() return "MockExec" end
GENV = {}
getgenv = function() return GENV end
writefile = function(p, t) FILES[p] = t; EVER[p] = t end
readfile = function(p) if FILES[p] == nil then error("no file " .. p) end; return FILES[p] end
isfile = function(p) return FILES[p] ~= nil end
isfolder = function() return true end
makefolder = function() end
delfile = function(p) FILES[p] = nil end
listfiles = function(dir)
    local o = {}
    for p in pairs(FILES) do if p:sub(1, #dir + 1) == dir .. "/" then table.insert(o, p) end end
    return o
end
pcall = function(f, ...)
    local r = table.pack(realPcall(f, ...))
    if not r[1] then swallowed[tostring(r[2])] = true end
    return table.unpack(r, 1, r.n)
end
--@SCRIPT@
local function run(label, text)
    TEXT = text
    conns, steps = {}, {}
    local ok, err = realPcall(SCRIPT)
    assert(ok, label .. " failed at load: " .. tostring(err))
    local UT, KC = Enum.UserInputType, Enum.KeyCode
    local inputs = {
        { UserInputType = UT.MouseButton1, KeyCode = KC.Unknown, Position = Vector3.new(10, 10, 1) },
        { UserInputType = UT.MouseMovement, KeyCode = KC.Unknown, Position = Vector3.new(20, 15, 0) },
        { UserInputType = UT.MouseWheel, KeyCode = KC.Unknown, Position = Vector3.new(20, 15, 1) },
        { UserInputType = UT.Keyboard, KeyCode = KC.C, Position = Vector3.new() },
        { UserInputType = UT.Keyboard, KeyCode = KC.Insert, Position = Vector3.new() },
        { UserInputType = UT.Keyboard, KeyCode = KC.Escape, Position = Vector3.new() },
    }
    local fails, seen, fired = 0, {}, 0
    local function fire(from, to)
        for i = from, to do
            local c = conns[i]
            for _, inp in ipairs(inputs) do
                fired += 1
                local ok2, e = realPcall(c.fn, inp, false)
                if not ok2 and not seen[tostring(e)] then seen[tostring(e)] = true; fails += 1; print("  CB FAIL", c.name, e) end
            end
        end
    end
    -- the unload button would tear everything down mid-run; cleanup is exercised once at the end
    local cleanup = GENV.__RUSH_CLEANUP
    GENV.__RUSH_CLEANUP = function() end
    local n1 = #conns
    fire(1, n1)                                  -- every callback wired at load
    local n2 = math.min(#conns, n1 + 3000)
    fire(n1 + 1, n2)                             -- callbacks created by the first pass (popups, list rows)
    fire(1, n1)                                  -- second pass flips toggles back
    for _, st in ipairs(steps) do
        for _ = 1, 3 do
            local ok3, e = realPcall(st, 0.016)
            if not ok3 then fails += 1; print("  STEP FAIL", e) end
        end
    end
    local okC, eC = realPcall(cleanup)
    assert(okC, label .. " cleanup failed: " .. tostring(eC))
    assert(fails == 0, label .. ": " .. fails .. " callback errors")
    print(label, "conns=" .. n1, "spawned=" .. (n2 - n1), "fired=" .. fired, "uncaught=" .. fails, "decoded=" .. decoded)
end

run("manual-empty", "")
run("manual-named", "name1")
local ever = {}; for p in pairs(EVER) do table.insert(ever, p) end; table.sort(ever)
print("files written:", table.concat(ever, ", "))
for _, p in ipairs({ "rush_client/configs/name1.json", "rush_client/wraps/name1.json", "rush_client/themes/name1.json", "rush_client/favorites.json", "rush_client/prefs.json" }) do
    assert(EVER[p], "never written: " .. p)
end
assert(queued ~= nil, "loader was never queued")

-- next session: saved wrap and config are on disk, config is the autoload, loader started us
FILES["rush_client/configs/name1.json"] = EVER["rush_client/configs/name1.json"]
FILES["rush_client/wraps/name1.json"] = EVER["rush_client/wraps/name1.json"]
FILES["rush_client/autoload.txt"] = "name1"
GENV.__RUSH_AUTO = 1
local before = decoded
run("auto-autoload", "")
assert(GENV.__RUSH_AUTO == 2, "auto flag not consumed")
assert(decoded - before >= 3, "autoload config or saved wrap was not read")

-- an automatic run must build nothing when the pref is off
FILES["rush_client/prefs.json"] = "JOFF"; JSON.JOFF = { autoExec = false }
GENV.__RUSH_AUTO = 1; conns = {}
assert(realPcall(SCRIPT) and #conns == 0, "auto run ignored autoExec=false")

-- only two errors may be swallowed by the script's own pcalls: a missing json file and the editor wrap's unset material
local extra = {}
for e in pairs(swallowed) do if not e:find("bad json", 1, true) and not e:find("table index is nil", 1, true) then table.insert(extra, e) end end
assert(#extra == 0, "swallowed errors: " .. table.concat(extra, " | "))
print("SMOKE OK")
