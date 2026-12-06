if not game:IsLoaded() then game.Loaded:Wait() end

local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env.__RUSH_CLEANUP) == "function" then
    pcall(env.__RUSH_CLEANUP)
    env.__RUSH_CLEANUP = nil
end
local AUTO_RUN = env.__RUSH_AUTO == 1
if AUTO_RUN then env.__RUSH_AUTO = 2 end

local function svc(n)
    local s = game:GetService(n)
    if type(cloneref) == "function" then local ok, r = pcall(cloneref, s); if ok and r then return r end end
    return s
end

local Players, RS, RunService, UIS, Lighting, Http, Stats, Workspace =
    svc("Players"), svc("ReplicatedStorage"), svc("RunService"), svc("UserInputService"),
    svc("Lighting"), svc("HttpService"), svc("Stats"), svc("Workspace")
local LP = Players.LocalPlayer

local VERSION = "3.1"
local LOADER = [[if not game:IsLoaded() then game.Loaded:Wait() end
local g = (getgenv and getgenv()) or _G
if g.__RUSH_AUTO or game.GameId ~= 9938400315 then return end
g.__RUSH_AUTO = 0
local src = game:HttpGet("https://raw.githubusercontent.com/MaxxWasHere/rush/main/dist/rush_simple.luau")
g.__RUSH_AUTO = 1
loadstring(src)()]]
local queueTp = queue_on_teleport or queueonteleport or (type(syn) == "table" and syn.queue_on_teleport) or nil

local _getId = (type(getthreadidentity) == "function" and getthreadidentity) or (type(getidentity) == "function" and getidentity)
local _setId = (type(setthreadidentity) == "function" and setthreadidentity) or (type(setidentity) == "function" and setidentity)
local EXEC_ID = 8
if _getId then local ok, id = pcall(_getId); if ok and type(id) == "number" and id >= 2 then EXEC_ID = id end end

local S = { alive = true, conns = {}, cleanups = {}, steps = {}, open = true, popup = nil, listeningBind = nil }
function S.id() if _setId then pcall(_setId, EXEC_ID) end end
function S.safe(fn, ...)
    if type(fn) ~= "function" then return false end
    local r = table.pack(pcall(fn, ...)); S.id(); return table.unpack(r, 1, r.n)
end
function S.req(inst)
    if inst and inst:IsA("ModuleScript") then local ok, m = S.safe(require, inst); if ok then return m end end
    return nil
end
function S.track(c) if c then table.insert(S.conns, c) end; return c end
function S.bind(name, prio, fn)
    pcall(RunService.UnbindFromRenderStep, RunService, name)
    RunService:BindToRenderStep(name, prio, fn); S.steps[name] = true
end
function S.unbind(name)
    if S.steps[name] then pcall(RunService.UnbindFromRenderStep, RunService, name); S.steps[name] = nil end
end
function S.mk(cls, props, parent)
    S.id()
    local i = Instance.new(cls)
    if props then for k, v in pairs(props) do i[k] = v end end
    if parent then i.Parent = parent end
    return i
end
function S.border(parent, col)
    return S.mk("UIStroke", { Color = col or Color3.new(0, 0, 0), Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Miter }, parent)
end
function S.guiParent()
    S.id()
    if type(gethui) == "function" then local ok, h = pcall(gethui); if ok and typeof(h) == "Instance" then return h end end
    local ok, cg = pcall(function() return svc("CoreGui") end)
    return (ok and cg) or LP:WaitForChild("PlayerGui")
end
function S.keyLabel(kc)
    if not kc then return "None" end
    local map = {
        Insert = "Ins", Delete = "Del", RightShift = "RShift", LeftShift = "LShift",
        RightControl = "RCtrl", LeftControl = "LCtrl", RightAlt = "RAlt", LeftAlt = "LAlt",
        PageUp = "PgUp", PageDown = "PgDn", Backspace = "Back", MouseButton2 = "MB2", MouseButton3 = "MB3",
    }
    local n = typeof(kc) == "EnumItem" and kc.Name or tostring(kc)
    return map[n] or n
end
function S.parseKey(name)
    if type(name) ~= "string" or name == "" or name == "None" then return nil end
    if Enum.KeyCode[name] then return Enum.KeyCode[name] end
    if Enum.UserInputType[name] then return Enum.UserInputType[name] end
    return nil
end
function S.cToHex(c) return string.format("#%02X%02X%02X", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)) end
function S.hexToC(h, fb)
    if type(h) ~= "string" then return fb end
    local s = h:gsub("#", "")
    if #s == 6 then
        local r, g, b = tonumber(s:sub(1, 2), 16), tonumber(s:sub(3, 4), 16), tonumber(s:sub(5, 6), 16)
        if r and g and b then return Color3.fromRGB(r, g, b) end
    end
    return fb
end
function S.cToArr(c) return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) } end
function S.arrToC(a, fb)
    if type(a) == "table" and a[1] and a[2] and a[3] then return Color3.fromRGB(a[1], a[2], a[3]) end
    return fb
end

local FS = {
    ok = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function",
    mem = {}, root = "rush_client", cfgDir = "rush_client/configs", thmDir = "rush_client/themes", wrapDir = "rush_client/wraps",
}
function FS.init()
    if FS.ok and type(makefolder) == "function" then
        for _, d in ipairs({ FS.root, FS.cfgDir, FS.thmDir, FS.wrapDir }) do
            pcall(function() if type(isfolder) ~= "function" or not isfolder(d) then makefolder(d) end end)
        end
    end
end
function FS.write(path, txt)
    FS.mem[path] = txt
    if FS.ok then return pcall(writefile, path, txt) end
    return true
end
function FS.read(path)
    if FS.ok then
        local ok, ex = pcall(isfile, path)
        if ok and ex then local ok2, d = pcall(readfile, path); if ok2 and type(d) == "string" then return d end end
    end
    return FS.mem[path]
end
function FS.del(path)
    FS.mem[path] = nil
    if FS.ok and type(delfile) == "function" then pcall(delfile, path) end
end
function FS.listJson(dir)
    local out, seen = {}, {}
    if FS.ok and type(listfiles) == "function" then
        local ok, files = pcall(listfiles, dir)
        if ok and type(files) == "table" then
            for _, f in ipairs(files) do
                local nm = tostring(f):gsub("\\", "/"):match("([^/]+)%.json$")
                if nm and not seen[nm] then seen[nm] = true; table.insert(out, nm) end
            end
        end
    end
    for p in pairs(FS.mem) do
        if p:sub(1, #dir + 1) == dir .. "/" then
            local nm = p:match("([^/]+)%.json$")
            if nm and not seen[nm] then seen[nm] = true; table.insert(out, nm) end
        end
    end
    table.sort(out, function(a, b) return a:lower() < b:lower() end)
    return out
end
function FS.cleanName(s) return tostring(s or ""):gsub("[^%w%-%_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "") end
FS.init()

local BUILTIN_THEMES = {
    Default = { main = Color3.fromRGB(22, 22, 22), accent = Color3.fromRGB(59, 125, 216), bg = Color3.fromRGB(16, 16, 16), outline = Color3.fromRGB(48, 48, 48), text = Color3.fromRGB(235, 235, 235), muted = Color3.fromRGB(145, 145, 145), risk = Color3.fromRGB(225, 52, 52) },
    Violet  = { main = Color3.fromRGB(22, 21, 26), accent = Color3.fromRGB(139, 92, 246), bg = Color3.fromRGB(15, 14, 18), outline = Color3.fromRGB(52, 48, 66), text = Color3.fromRGB(238, 238, 244), muted = Color3.fromRGB(146, 144, 160), risk = Color3.fromRGB(225, 62, 78) },
    Cyan    = { main = Color3.fromRGB(19, 23, 27), accent = Color3.fromRGB(48, 178, 224), bg = Color3.fromRGB(13, 16, 20), outline = Color3.fromRGB(44, 58, 68), text = Color3.fromRGB(234, 242, 248), muted = Color3.fromRGB(134, 150, 162), risk = Color3.fromRGB(225, 62, 68) },
    Crimson = { main = Color3.fromRGB(24, 19, 20), accent = Color3.fromRGB(214, 58, 72),  bg = Color3.fromRGB(16, 13, 14), outline = Color3.fromRGB(58, 44, 46), text = Color3.fromRGB(242, 236, 237), muted = Color3.fromRGB(156, 138, 140), risk = Color3.fromRGB(245, 92, 92) },
    Emerald = { main = Color3.fromRGB(18, 24, 21), accent = Color3.fromRGB(46, 196, 134), bg = Color3.fromRGB(13, 17, 15), outline = Color3.fromRGB(42, 58, 50), text = Color3.fromRGB(234, 244, 239), muted = Color3.fromRGB(134, 154, 144), risk = Color3.fromRGB(225, 62, 68) },
    Rose    = { main = Color3.fromRGB(24, 19, 23), accent = Color3.fromRGB(226, 98, 162), bg = Color3.fromRGB(17, 13, 16), outline = Color3.fromRGB(60, 44, 54), text = Color3.fromRGB(244, 236, 241), muted = Color3.fromRGB(158, 138, 150), risk = Color3.fromRGB(235, 64, 72) },
    Amber   = { main = Color3.fromRGB(24, 21, 17), accent = Color3.fromRGB(228, 156, 42), bg = Color3.fromRGB(17, 15, 12), outline = Color3.fromRGB(60, 52, 40), text = Color3.fromRGB(245, 240, 232), muted = Color3.fromRGB(158, 146, 130), risk = Color3.fromRGB(225, 62, 58) },
    Mono    = { main = Color3.fromRGB(21, 21, 21), accent = Color3.fromRGB(195, 195, 195),bg = Color3.fromRGB(14, 14, 14), outline = Color3.fromRGB(52, 52, 52), text = Color3.fromRGB(240, 240, 240), muted = Color3.fromRGB(140, 140, 140), risk = Color3.fromRGB(220, 60, 60) },
}
local THEME_ORDER = { "Default", "Violet", "Cyan", "Crimson", "Emerald", "Rose", "Amber", "Mono" }

local T = {
    cur = table.clone(BUILTIN_THEMES.Default),
    preset = "Default",
    alphaPct = 100,
    scale = 1, blur = false, watermark = false,
    notifs = true, notifPos = "Top Left", silentLoad = false,
    kbMenu = true, kbMode = "Toggled",
    menuBind = Enum.KeyCode.Insert, panicBind = nil, autoExec = true,
    hooks = {},
}
function T.on(fn) table.insert(T.hooks, fn); fn(T.cur) end
function T.refresh() S.id(); for _, fn in ipairs(T.hooks) do pcall(fn, T.cur) end end
function T.winTrans() return math.clamp(1 - (T.alphaPct / 100), 0, 0.7) end
function T.savePrefs()
    local ok, js = pcall(Http.JSONEncode, Http, {
        silentLoad = T.silentLoad, menuBind = T.menuBind and T.menuBind.Name or "Insert",
        notifs = T.notifs, notifPos = T.notifPos, watermark = T.watermark,
        kbMenu = T.kbMenu, kbMode = T.kbMode, alphaPct = T.alphaPct, scale = T.scale, blur = T.blur,
        autoExec = T.autoExec, panicBind = T.panicBind and T.panicBind.Name or "None",
    })
    if ok then FS.write(FS.root .. "/prefs.json", js) end
end
do
    local raw = FS.read(FS.root .. "/prefs.json")
    if raw then
        local ok, p = pcall(Http.JSONDecode, Http, raw)
        if ok and type(p) == "table" then
            if type(p.silentLoad) == "boolean" then T.silentLoad = p.silentLoad end
            if type(p.notifs) == "boolean" then T.notifs = p.notifs end
            if type(p.notifPos) == "string" then T.notifPos = p.notifPos end
            if type(p.watermark) == "boolean" then T.watermark = p.watermark end
            if type(p.kbMenu) == "boolean" then T.kbMenu = p.kbMenu end
            if type(p.kbMode) == "string" then T.kbMode = p.kbMode end
            if type(p.alphaPct) == "number" then T.alphaPct = math.clamp(p.alphaPct, 30, 100) end
            if type(p.scale) == "number" then T.scale = math.clamp(p.scale, 0.75, 1.35) end
            if type(p.blur) == "boolean" then T.blur = p.blur end
            local mb = S.parseKey(p.menuBind); if mb then T.menuBind = mb end
            if type(p.autoExec) == "boolean" then T.autoExec = p.autoExec end
            T.panicBind = S.parseKey(p.panicBind)
        end
    end
    local defT = FS.read(FS.root .. "/default_theme.txt")
    if defT and defT ~= "" then
        if BUILTIN_THEMES[defT] then
            T.cur = table.clone(BUILTIN_THEMES[defT]); T.preset = defT
        else
            local tr = FS.read(FS.thmDir .. "/" .. defT .. ".json")
            if tr then
                local ok, td = pcall(Http.JSONDecode, Http, tr)
                if ok and type(td) == "table" then
                    for k, fb in pairs(BUILTIN_THEMES.Default) do T.cur[k] = S.arrToC(td[k], fb) end
                    T.preset = defT
                end
            end
        end
    end
    if env.RUSH_SILENT_LOAD == true then T.silentLoad = true end
end

if AUTO_RUN and not T.autoExec then return end
local function armAutoExec()
    if T.autoExec and type(queueTp) == "function" and not env.__RUSH_QUEUED then
        env.__RUSH_QUEUED = pcall(queueTp, LOADER)
    end
end
armAutoExec()

local RARITY = {
    Common = Color3.fromRGB(166, 172, 186), Rare = Color3.fromRGB(84, 190, 255),
    Epic = Color3.fromRGB(200, 132, 255), Legendary = Color3.fromRGB(255, 186, 92),
    Mythic = Color3.fromRGB(255, 92, 120), Abyssal = Color3.fromRGB(127, 96, 204),
    Limited = Color3.fromRGB(255, 161, 223), Custom = Color3.fromRGB(120, 175, 255),
}
local CUSTOM_WRAPS = {
    { id = "cw_rgb",     name = "Prismatic RGB",   c1 = Color3.fromRGB(255, 80, 180), c2 = Color3.fromRGB(60, 220, 255),  c3 = Color3.fromRGB(255, 255, 255), mat = Enum.Material.SmoothPlastic, ref = 0.25, anim = "rgb" },
    { id = "cw_pulse",   name = "Neon Pulse",      c1 = Color3.fromRGB(18, 18, 28),   c2 = Color3.fromRGB(32, 42, 68),    c3 = Color3.fromRGB(88, 166, 255),  mat = Enum.Material.Neon,          ref = 0.0,  anim = "pulse" },
    { id = "cw_shift",   name = "Nebula Shift",    c1 = Color3.fromRGB(88, 28, 135),  c2 = Color3.fromRGB(15, 23, 42),    c3 = Color3.fromRGB(56, 189, 248),  mat = Enum.Material.Glass,         ref = 0.2,  anim = "shift" },
    { id = "cw_chrome",  name = "Liquid Chrome",   c1 = Color3.fromRGB(220, 228, 238),c2 = Color3.fromRGB(120, 130, 145), c3 = Color3.fromRGB(245, 248, 255), mat = Enum.Material.Metal,         ref = 0.72 },
    { id = "cw_gold",    name = "Brushed Gold",    c1 = Color3.fromRGB(240, 192, 74), c2 = Color3.fromRGB(34, 30, 24),    c3 = Color3.fromRGB(255, 224, 130), mat = Enum.Material.SmoothPlastic, ref = 0.45, variant = "Rush Gold" },
    { id = "cw_diamond", name = "Ice Diamond",     c1 = Color3.fromRGB(168, 232, 255),c2 = Color3.fromRGB(48, 92, 138),   c3 = Color3.fromRGB(235, 248, 255), mat = Enum.Material.SmoothPlastic, ref = 0.4,  variant = "Rush Diamond" },
    { id = "cw_carbon",  name = "Obsidian Carbon", c1 = Color3.fromRGB(24, 26, 32),   c2 = Color3.fromRGB(14, 15, 19),    c3 = Color3.fromRGB(59, 125, 216),  mat = Enum.Material.Plastic,       ref = 0.12, variant = "Rush Carbon" },
    { id = "cw_force",   name = "Holo ForceField", c1 = Color3.fromRGB(56, 189, 248), c2 = Color3.fromRGB(139, 92, 246),  c3 = Color3.fromRGB(244, 114, 182), mat = Enum.Material.ForceField,    ref = 0.0,  anim = "shift" },
    { id = "cw_wave",    name = "Rainbow Wave",    c1 = Color3.fromRGB(255, 80, 180), c2 = Color3.fromRGB(60, 220, 255),  c3 = Color3.fromRGB(255, 255, 255), mat = Enum.Material.SmoothPlastic, ref = 0.2,  anim = "wave" },
    { id = "cw_foil",    name = "Holo Foil",       c1 = Color3.fromRGB(190, 200, 220),c2 = Color3.fromRGB(130, 140, 170), c3 = Color3.fromRGB(255, 255, 255), mat = Enum.Material.Foil,          ref = 0.4,  anim = "rgb", speed = 0.5 },
    { id = "cw_blood",   name = "Blood Moon",      c1 = Color3.fromRGB(132, 14, 26),  c2 = Color3.fromRGB(22, 8, 10),     c3 = Color3.fromRGB(255, 70, 70),   mat = Enum.Material.SmoothPlastic, ref = 0.18, anim = "pulse" },
    { id = "cw_toxic",   name = "Toxic",           c1 = Color3.fromRGB(28, 34, 22),   c2 = Color3.fromRGB(16, 18, 14),    c3 = Color3.fromRGB(140, 255, 60),  mat = Enum.Material.SmoothPlastic, ref = 0.1,  anim = "pulse" },
    { id = "cw_void",    name = "Void",            c1 = Color3.fromRGB(14, 10, 24),   c2 = Color3.fromRGB(40, 20, 80),    c3 = Color3.fromRGB(150, 90, 255),  mat = Enum.Material.Glass,         ref = 0.3,  anim = "shift" },
    { id = "cw_sunset",  name = "Sunset Fade",     c1 = Color3.fromRGB(255, 120, 60), c2 = Color3.fromRGB(120, 40, 110),  c3 = Color3.fromRGB(255, 210, 120), mat = Enum.Material.SmoothPlastic, ref = 0.2,  anim = "shift" },
    { id = "cw_sakura",  name = "Sakura",          c1 = Color3.fromRGB(255, 183, 206),c2 = Color3.fromRGB(248, 236, 240), c3 = Color3.fromRGB(214, 92, 140),  mat = Enum.Material.SmoothPlastic, ref = 0.15 },
    { id = "cw_frost",   name = "Frost",           c1 = Color3.fromRGB(210, 236, 250),c2 = Color3.fromRGB(120, 170, 210), c3 = Color3.fromRGB(255, 255, 255), mat = Enum.Material.Ice,           ref = 0.25 },
    { id = "cw_pearl",   name = "Pearl White",     c1 = Color3.fromRGB(244, 244, 248),c2 = Color3.fromRGB(200, 204, 214), c3 = Color3.fromRGB(255, 255, 255), mat = Enum.Material.SmoothPlastic, ref = 0.35 },
    { id = "cw_matte",   name = "Matte Black",     c1 = Color3.fromRGB(16, 16, 18),   c2 = Color3.fromRGB(28, 28, 32),    c3 = Color3.fromRGB(60, 60, 66),    mat = Enum.Material.Plastic,       ref = 0.0 },
    { id = "cw_studded", name = "Studded Metal",   c1 = Color3.fromRGB(170, 176, 186),c2 = Color3.fromRGB(70, 74, 84),    c3 = Color3.fromRGB(235, 200, 90),  mat = Enum.Material.Metal,         ref = 0.1,  variant = "Toon Studded Metal" },
    { id = "cw_camo",    name = "Camo",            c1 = Color3.fromRGB(128, 148, 96), c2 = Color3.fromRGB(64, 74, 52),    c3 = Color3.fromRGB(204, 192, 124), mat = Enum.Material.Plastic,       ref = 0.0,  variant = "Toon Camo" },
    { id = "cw_hazard",  name = "Hazard Stripes",  c1 = Color3.fromRGB(245, 200, 40), c2 = Color3.fromRGB(32, 32, 36),    c3 = Color3.fromRGB(255, 255, 255), mat = Enum.Material.Plastic,       ref = 0.0,  variant = "Toon Hazard Stripes" },
    { id = "cw_candy",   name = "Candy Stripes",   c1 = Color3.fromRGB(255, 96, 128), c2 = Color3.fromRGB(250, 240, 244), c3 = Color3.fromRGB(255, 255, 255), mat = Enum.Material.Plastic,       ref = 0.05, variant = "Toon Candy Stripes" },
    { id = "cw_stars",   name = "Stars",           c1 = Color3.fromRGB(64, 84, 204),  c2 = Color3.fromRGB(22, 26, 64),    c3 = Color3.fromRGB(255, 220, 90),  mat = Enum.Material.Plastic,       ref = 0.05, variant = "Toon Stars" },
    { id = "cw_halftone",name = "Halftone",        c1 = Color3.fromRGB(240, 240, 240),c2 = Color3.fromRGB(32, 32, 32),    c3 = Color3.fromRGB(255, 80, 80),   mat = Enum.Material.Plastic,       ref = 0.0,  variant = "Toon Halftone" },
    { id = "cw_lava",    name = "Lava",            c1 = Color3.fromRGB(255, 124, 44), c2 = Color3.fromRGB(44, 22, 18),    c3 = Color3.fromRGB(255, 210, 90),  mat = Enum.Material.CrackedLava,   ref = 0.0,  variant = "Toon Lava" },
    { id = "cw_circuit", name = "Glow Circuit",    c1 = Color3.fromRGB(44, 220, 255), c2 = Color3.fromRGB(16, 22, 32),    c3 = Color3.fromRGB(255, 255, 255), mat = Enum.Material.Plastic,       ref = 0.0,  variant = "Glow Circuit" },
}
local CW_BY_ID = {}; for _, cw in ipairs(CUSTOM_WRAPS) do CW_BY_ID[cw.id] = cw end

local WRAP_MATS = { "SmoothPlastic", "Plastic", "Metal", "Neon", "Glass", "ForceField", "Foil", "DiamondPlate", "Ice", "Marble", "Granite", "CorrodedMetal", "Wood", "Fabric" }
local WRAP_ANIMS = { rgb = "RGB", wave = "Wave", pulse = "Pulse", shift = "Shift" }
local VAR_BASE, VAR_NAMES = {}, {}
pcall(function()
    for _, v in ipairs(svc("MaterialService"):GetChildren()) do
        if v:IsA("MaterialVariant") then VAR_BASE[v.Name] = v.BaseMaterial; table.insert(VAR_NAMES, v.Name) end
    end
end)
table.sort(VAR_NAMES, function(a, b) return a:lower() < b:lower() end)
table.insert(VAR_NAMES, 1, "None")
local function wrapFromData(id, name, d)
    local okM, mat = pcall(function() return Enum.Material[d.mat] end)
    return {
        id = id, name = name,
        c1 = S.arrToC(d.c1, Color3.fromRGB(200, 200, 205)), c2 = S.arrToC(d.c2, Color3.fromRGB(48, 50, 58)), c3 = S.arrToC(d.c3, Color3.fromRGB(59, 125, 216)),
        mat = (okM and mat) or Enum.Material.SmoothPlastic, ref = math.clamp(tonumber(d.ref) or 0.1, 0, 1),
        anim = WRAP_ANIMS[d.anim] and d.anim or nil, speed = math.clamp(tonumber(d.speed) or 1, 0.25, 4),
        variant = (type(d.variant) == "string" and VAR_BASE[d.variant]) and d.variant or nil,
    }
end
local function wrapToData(cw)
    return { c1 = S.cToArr(cw.c1), c2 = S.cToArr(cw.c2), c3 = S.cToArr(cw.c3), mat = cw.mat.Name, ref = cw.ref, anim = cw.anim or "none", speed = cw.speed or 1, variant = cw.variant }
end
local EDITOR = wrapFromData("cw_editor", "Editor", {})
CW_BY_ID.cw_editor = EDITOR
for _, nm in ipairs(FS.listJson(FS.wrapDir)) do
    local ok, d = pcall(Http.JSONDecode, Http, FS.read(FS.wrapDir .. "/" .. nm .. ".json"))
    if ok and type(d) == "table" then
        local cw = wrapFromData("user:" .. nm, nm, d); cw.user = true
        table.insert(CUSTOM_WRAPS, cw); CW_BY_ID[cw.id] = cw
    end
end

local NIL_MARK = newproxy(false)
local R = {
    mods = {}, folders = {}, weapons = {}, skinsByW = {}, wraps = {}, charms = {},
    origAttrs = {}, custom = {}, snaps = setmetatable({}, { __mode = "k" }),
    selW = 1, sub = "Skins", search = "", favs = {}, onEquip = nil,
    pv = { model = nil, cw = nil, target = Vector3.zero, size = Vector3.one, yaw = 0.55, pitch = 0.16, zoom = 1, drag = false, lx = 0, ly = 0, dist = 3 },
}
do
    local ok, d = pcall(Http.JSONDecode, Http, FS.read(FS.root .. "/favorites.json"))
    if ok and type(d) == "table" then
        for _, k in ipairs(d) do if type(k) == "string" then R.favs[k] = true end end
    end
end
function R.toggleFav(k)
    R.favs[k] = (not R.favs[k]) or nil
    local arr = {}; for fk in pairs(R.favs) do table.insert(arr, fk) end
    local ok, js = pcall(Http.JSONEncode, Http, arr)
    if ok then FS.write(FS.root .. "/favorites.json", js) end
end
if AUTO_RUN then
    local pg = LP:WaitForChild("PlayerGui", 15)
    if pg then pg:WaitForChild("CrosshairGui", 15) end
    task.wait(1)
end
do
    local cfg, mod = RS:FindFirstChild("Configs"), RS:FindFirstChild("Modules")
    local cos, vm, wp = mod and mod:FindFirstChild("Cosmetics"), mod and mod:FindFirstChild("Viewmodel"), mod and mod:FindFirstChild("Weapons")
    R.mods = {
        WC = cfg and S.req(cfg:FindFirstChild("WeaponConfigs")),
        SD = cfg and S.req(cfg:FindFirstChild("SkinDefinitions")),
        WD = cfg and S.req(cfg:FindFirstChild("WrapDefinitions")),
        CD = cfg and S.req(cfg:FindFirstChild("CharmDefinitions")),
        RR = cfg and S.req(cfg:FindFirstChild("Rarities")),
        WA = cos and S.req(cos:FindFirstChild("WrapApplier")),
        VC = vm and S.req(vm:FindFirstChild("ViewmodelController")),
        WT = vm and S.req(vm:FindFirstChild("WeaponTemplate")),
        GM = wp and S.req(wp:FindFirstChild("GunModule")),
        LO = mod and S.req(mod:FindFirstChild("Loadout")),
    }
    R.folders = {
        W = RS:FindFirstChild("Weapons"), VM = RS:FindFirstChild("ViewmodelWeapons"),
        WS = RS:FindFirstChild("WeaponSkins"), B = RS:FindFirstChild("Bindables"),
    }
    if R.mods.RR and type(R.mods.RR.color) == "function" then
        for k in pairs(RARITY) do
            local ok, c = S.safe(R.mods.RR.color, k)
            if ok and typeof(c) == "Color3" then RARITY[k] = c end
        end
    end
    local seen = {}
    local function addW(wk, cat)
        if seen[wk] then return end; seen[wk] = true
        local wc = type(R.mods.WC) == "table" and R.mods.WC[wk]
        local nm = (type(wc) == "table" and type(wc.Display) == "table" and wc.Display.Name) or wk
        local vn = (type(wc) == "table" and type(wc.ViewmodelGun) == "string" and wc.ViewmodelGun) or wk
        table.insert(R.weapons, { key = wk, name = nm, cat = cat, vm = vn })
    end
    if R.folders.W then
        for _, cat in ipairs({ "Primary", "Secondary", "Melee", "Utility" }) do
            local f = R.folders.W:FindFirstChild(cat)
            if f then for _, ch in ipairs(f:GetChildren()) do addW(ch.Name, cat) end end
        end
    end
    if type(R.mods.WC) == "table" then
        for wk, wc in pairs(R.mods.WC) do
            if type(wk) == "string" and type(wc) == "table"
                and (wc.Display ~= nil or wc.ViewmodelGun ~= nil or (R.folders.WS and R.folders.WS:FindFirstChild(wk))) then
                addW(wk, "Other")
            end
        end
    end
    if #R.weapons == 0 then table.insert(R.weapons, { key = "Equipped", name = "Equipped Tool", cat = "Generic", vm = "Equipped" }) end

    local sTbl = R.mods.SD and R.mods.SD.Skins
    for _, w in ipairs(R.weapons) do
        local list = { { key = nil, name = "Default", rarity = "Common" } }
        local ws = type(sTbl) == "table" and sTbl[w.key]
        if type(ws) == "table" then
            for sk, sc in pairs(ws) do
                if type(sk) == "string" then
                    table.insert(list, { key = sk, name = (type(sc) == "table" and (sc.Name or sc.DisplayName)) or sk, rarity = (type(sc) == "table" and sc.Rarity) or "Rare" })
                end
            end
        end
        table.sort(list, function(a, b) return (a.key == nil) or (b.key ~= nil and a.name:lower() < b.name:lower()) end)
        R.skinsByW[w.key] = list
    end
    table.insert(R.wraps, { key = "Default", name = "Default", rarity = "Common", c1 = Color3.fromRGB(78, 82, 92), c2 = Color3.fromRGB(38, 40, 48) })
    local wTbl = R.mods.WD and R.mods.WD.WrapKeys
    if type(wTbl) == "table" then
        for wk, wc in pairs(wTbl) do
            if type(wk) == "string" and wk ~= "Default" and wk ~= "Random" and type(wc) == "table" then
                local g = type(wc.Groups) == "table" and wc.Groups or {}
                local c1 = (type(g[1]) == "table" and (g[1].Color or g[1].EffectColor)) or Color3.fromRGB(115, 128, 155)
                local c2 = (type(g[2]) == "table" and g[2].Color) or (type(g[3]) == "table" and g[3].Color) or c1:Lerp(Color3.new(0, 0, 0), 0.45)
                table.insert(R.wraps, { key = wk, name = wc.Name or wk, rarity = wc.Rarity or "Rare", c1 = c1, c2 = c2 })
            end
        end
    end
    table.sort(R.wraps, function(a, b) return (a.key == "Default") or (b.key ~= "Default" and a.name:lower() < b.name:lower()) end)
    table.insert(R.charms, { key = nil, name = "None", rarity = "Common" })
    local cTbl = R.mods.CD and R.mods.CD.CharmKeys
    if type(cTbl) == "table" then
        for ck, cc in pairs(cTbl) do
            if type(ck) == "string" and ck:sub(1, 1) ~= "_" then
                table.insert(R.charms, { key = ck, name = (type(cc) == "table" and cc.Name) or ck, rarity = (type(cc) == "table" and cc.Rarity) or "Rare" })
            end
        end
    end
    table.sort(R.charms, function(a, b) return (a.key == nil) or (b.key ~= nil and a.name:lower() < b.name:lower()) end)
end

function R.attr(kind, wk)
    local fn = (kind == "skin" and R.mods.SD and R.mods.SD.equippedAttr)
        or (kind == "wrap" and R.mods.WD and R.mods.WD.equippedAttr)
        or (kind == "inv"  and R.mods.WD and R.mods.WD.invertedAttr)
        or (kind == "charm" and R.mods.CD and R.mods.CD.equippedAttr)
    if type(fn) == "function" then local ok, n = S.safe(fn, wk); if ok and type(n) == "string" then return n end end
    local pre = kind == "skin" and "SkinEquipped_" or kind == "wrap" and "WrapEquipped_" or kind == "inv" and "WrapInverted_" or "CharmEquipped_"
    return pre .. wk
end
function R.setAttr(name, val)
    if R.origAttrs[name] == nil then local cur = LP:GetAttribute(name); R.origAttrs[name] = (cur == nil) and NIL_MARK or cur end
    pcall(LP.SetAttribute, LP, name, val); S.id()
end
function R.restoreAttr(name)
    local o = R.origAttrs[name]; if o == nil then return end
    pcall(LP.SetAttribute, LP, name, if o == NIL_MARK then nil else o); S.id(); R.origAttrs[name] = nil
end

local SKIP = { camerabone = true, campart = true, humanoidrootpart = true, rightupperarm = true, leftupperarm = true, sleever = true, sleevel = true, aimpart = true, muzzle = true, glass = true, ads = true, ["ads neon"] = true, scope = true, reticle = true, lens = true, aura = true }
local function paintable(p)
    if not p:IsA("BasePart") or p.Transparency >= 0.99 or p:GetAttribute("VMAuthoredTransparency") == 1 then return false end
    if p:GetAttribute("ArmSkinPiece") or p:FindFirstAncestor("Charm") then return false end
    local n = p.Name:lower()
    return not (SKIP[n] or n:find("glass") or n:find("reticle") or n:find("lens"))
end
function R.restoreModel(m)
    if not m then return end
    for _, p in ipairs(m:GetDescendants()) do
        local s = R.snaps[p]
        if s then
            pcall(function()
                p.Color, p.Material, p.Reflectance, p.MaterialVariant = s.c, s.m, s.r, s.mv
                if p:IsA("MeshPart") and s.tid ~= nil then p.TextureID = s.tid end
                for _, sa in ipairs(s.sas) do if sa then sa.Parent = p end end
            end)
            R.snaps[p] = nil
        end
    end
end
function R.paintCustom(m, cw, tNow)
    if not m or not cw then return end
    local c1, c2, c3 = cw.c1, cw.c2, cw.c3
    local t, wave, n = tNow * (cw.speed or 1), cw.anim == "wave", 0
    local vb = cw.variant and VAR_BASE[cw.variant]
    if cw.anim == "rgb" or wave then
        local h = (t * 0.22) % 1
        c1, c2, c3 = Color3.fromHSV(h, 0.78, 0.95), Color3.fromHSV((h + 0.33) % 1, 0.72, 0.55), Color3.fromHSV((h + 0.66) % 1, 0.5, 1)
    elseif cw.anim == "pulse" then
        local a = 0.5 + 0.5 * math.sin(t * 3.2)
        c3, c2 = cw.c3:Lerp(Color3.new(1, 1, 1), a * 0.45), cw.c2:Lerp(cw.c3, a * 0.22)
    elseif cw.anim == "shift" then
        local a = 0.5 + 0.5 * math.sin(t * 1.8)
        c1, c3 = cw.c1:Lerp(cw.c3, a * 0.65), cw.c3:Lerp(cw.c1, a * 0.65)
    end
    for _, p in ipairs(m:GetDescendants()) do
        if paintable(p) then
            if not R.snaps[p] then
                local sas = {}
                for _, ch in ipairs(p:GetChildren()) do if ch:IsA("SurfaceAppearance") then table.insert(sas, ch); ch.Parent = nil end end
                R.snaps[p] = { c = p.Color, m = p.Material, mv = p.MaterialVariant, r = p.Reflectance, tid = p:IsA("MeshPart") and p.TextureID or nil, sas = sas }
            end
            local g = p:GetAttribute("WrapGroup") or 1
            local col = (g == 2 and c2) or (g == 3 and c3) or c1
            if wave then n += 1; col = Color3.fromHSV((t * 0.22 + n * 0.04) % 1, 0.8, 0.95) end
            pcall(function()
                if p:IsA("MeshPart") then p.TextureID = "" end
                p.Color = col
                p.Material = vb or ((g == 3 and cw.anim == "pulse") and Enum.Material.Neon or cw.mat)
                p.Reflectance = cw.ref or 0
                p.MaterialVariant = vb and cw.variant or ""
            end)
        end
    end
end
function R.activeGun()
    local vc = R.mods.VC; if not vc then return nil, nil end
    local ok, rig = S.safe(vc.rigInView)
    if ok and rig then
        local okT, t = S.safe(vc.getActiveToolName); local okG, g = S.safe(vc.getActiveGun)
        if okT and t and okG and g then return t, g end
    end
    return nil, nil
end
function R.hotSwap(wk)
    local vc = R.mods.VC; if not vc then return end
    local aw = R.activeGun()
    if aw == wk and type(vc.setActiveGun) == "function" then S.safe(vc.setActiveGun, wk) end
end
function R.applyLiveCustom(delayToo)
    local wk, g = R.activeGun(); if not wk or not g then return end
    local cw = R.custom[wk]; if not cw then return end
    R.paintCustom(g, cw, os.clock())
    if delayToo then
        task.delay(0.36, function()
            if not S.alive then return end
            local wk2, g2 = R.activeGun()
            if wk2 == wk and g2 and R.custom[wk] == cw then R.paintCustom(g2, cw, os.clock()) end
        end)
    end
end
local Stud = { img = nil, tex = nil, on = false, arms = false, world = false, size = 0.3, alpha = 100, sets = setmetatable({}, { __mode = "k" }), snap = {} }
function Stud.image()
    if Stud.tex ~= nil then return Stud.tex end
    Stud.tex = false
    pcall(function()
        local n, r = 32, 10.5
        local img = svc("AssetService"):CreateEditableImage({ Size = Vector2.new(n, n) })
        local buf = buffer.create(n * n * 4)
        for y = 0, n - 1 do
            for x = 0, n - 1 do
                local dx, dy = x + 0.5 - n / 2, y + 0.5 - n / 2
                local d = math.sqrt(dx * dx + dy * dy)
                local edge = math.clamp(r + 0.5 - d, 0, 1)
                local lit = (-dx - dy) / (d + 1e-6) / math.sqrt(2)
                local rim = math.clamp((d - (r - 3.2)) / 3.2, 0, 1)
                local v, a = 255, rim * lit * 0.85 + (1 - rim) * 0.1
                if lit < 0 then v, a = 0, rim * -lit * 0.75 end
                buffer.writeu32(buf, (y * n + x) * 4, v + v * 256 + v * 65536 + math.floor(255 * a * edge) * 16777216)
            end
        end
        img:WritePixelsBuffer(Vector2.zero, Vector2.new(n, n), buf)
        Stud.img, Stud.tex = img, Content.fromObject(img)
    end)
    S.id()
    return Stud.tex
end
function Stud.strip(p)
    local set = Stud.sets[p]; if not set then return end
    for _, t in ipairs(set) do t:Destroy() end
    Stud.sets[p] = nil
end
function Stud.dress(p)
    local img = Stud.image(); if not img then return end
    local set = Stud.sets[p]
    if not set or not set[1] or set[1].Parent ~= p then
        set = {}
        for _, face in ipairs(Enum.NormalId:GetEnumItems()) do
            table.insert(set, S.mk("Texture", { Name = "__RushStud", Face = face, TextureContent = img }, p))
        end
        Stud.sets[p] = set
    end
    for _, t in ipairs(set) do t.StudsPerTileU, t.StudsPerTileV, t.Transparency = Stud.size, Stud.size, 1 - Stud.alpha / 100 end
end
function Stud.model(m, on)
    for _, p in ipairs(m:GetDescendants()) do
        if p:IsA("BasePart") then
            if on and paintable(p) then Stud.dress(p) else Stud.strip(p) end
        end
    end
end
function Stud.worldPart(p)
    if not p:IsA("BasePart") or p.Transparency > 0.5 or math.max(p.Size.X, p.Size.Y, p.Size.Z) < 3 then return end
    if Workspace.CurrentCamera and p:IsDescendantOf(Workspace.CurrentCamera) then return end
    local mdl = p:FindFirstAncestorOfClass("Model")
    if mdl and mdl:FindFirstChildOfClass("Humanoid") then return end
    for _, face in ipairs(Enum.NormalId:GetEnumItems()) do
        table.insert(Stud.snap, S.mk("Texture", { Name = "__RushStud", Face = face, TextureContent = Stud.tex, StudsPerTileU = 1, StudsPerTileV = 1 }, p))
    end
end
function Stud.setWorld(on)
    Stud.world = on
    if Stud.wconn then Stud.wconn:Disconnect(); Stud.wconn = nil end
    for _, t in ipairs(Stud.snap) do t:Destroy() end
    table.clear(Stud.snap)
    if on and Stud.image() then
        for _, p in ipairs(Workspace:GetDescendants()) do Stud.worldPart(p) end
        Stud.wconn = Workspace.DescendantAdded:Connect(function(p) task.defer(Stud.worldPart, p) end)
    end
end

local ARM_NAMES = { RightUpperArm = true, LeftUpperArm = true, SleeveR = true, SleeveL = true }
local Arms = { on = false, color = Color3.fromRGB(235, 235, 240), mat = "Original", alpha = 0, bare = false, snaps = setmetatable({}, { __mode = "k" }) }
function Arms.parts()
    local out, vc = {}, R.mods.VC
    if not vc then return out end
    local ok, cb = S.safe(vc.getCameraBone)
    if ok and typeof(cb) == "Instance" then
        for _, ch in ipairs(cb:GetChildren()) do
            if ch:IsA("BasePart") and ARM_NAMES[ch.Name] and not ch:GetAttribute("ArmSkinPiece") then table.insert(out, ch) end
        end
    end
    return out
end
function Arms.apply()
    for _, p in ipairs(Arms.parts()) do
        local s = Arms.snaps[p]
        if Arms.on then
            if not s then
                s = { c = p.Color, m = p.Material, mv = p.MaterialVariant, t = p.Transparency, d = {} }
                for _, ch in ipairs(p:GetChildren()) do
                    if ch:IsA("Decal") and ch.Name ~= "__RushStud" then s.d[ch] = ch.Transparency end
                end
                Arms.snaps[p] = s
            end
            pcall(function()
                p.Color = Arms.color
                if Arms.mat == "Original" then p.Material, p.MaterialVariant = s.m, s.mv
                else p.Material, p.MaterialVariant = Enum.Material[Arms.mat], "" end
                p.Transparency = math.max(s.t, Arms.alpha / 100)
                for d, o in pairs(s.d) do if d.Parent then d.Transparency = Arms.bare and 1 or o end end
            end)
        elseif s then
            pcall(function()
                p.Color, p.Material, p.MaterialVariant, p.Transparency = s.c, s.m, s.mv, s.t
                for d, o in pairs(s.d) do if d.Parent then d.Transparency = o end end
            end)
            Arms.snaps[p] = nil
        end
        if Stud.arms then Stud.dress(p) else Stud.strip(p) end
    end
end

local Gfx = { on = false, bloom = 45, rays = 30, haze = 0, clouds = 0, dof = 0, mblur = 0, vig = 0, grain = 0, bars = false, future = false, inst = {}, texs = {}, imgs = {}, blur = 0 }
local Px = {
    auraOn = false, auraStyle = "Sparks", auraColor = Color3.fromRGB(255, 170, 60), auraAmt = 100,
    glowOn = false, glowColor = Color3.fromRGB(90, 160, 255), outOn = false, outColor = Color3.fromRGB(255, 255, 255), outFill = 0,
    wx = "None", wxAmt = 100, hitOn = false, killFx = "None", fxColor = Color3.fromRGB(255, 80, 80), pulse = false, banner = false,
    bodies = setmetatable({}, { __mode = "k" }),
}
local Anim = {
    sway = 0, bob = 0, tilt = 0, breathe = false, land = false, inspect = false, flourish = "None", equip = "None",
    gun = nil, equipT = -10, killT = -10, sx = 0, sy = 0, roll = 0, phase = 0, mv = 0, dip = 0, dipV = 0, vy = 0, air = false, insp = 0,
}

function R.liveExtras()
    local _, g = R.activeGun()
    if g then
        Stud.model(g, Stud.on)
        if Px.gun then Px.gun(g) end
    end
    if g ~= Anim.gun then
        Anim.gun = g
        if g then Anim.equipT = os.clock() end
    end
    Arms.apply()
end
function R.refreshLive()
    R.applyLiveCustom(true); R.liveExtras()
    task.delay(0.4, function() if S.alive then R.liveExtras() end end)
end
if R.mods.VC and type(R.mods.VC.onEquipApplied) == "function" then
    local ok, unsub = S.safe(R.mods.VC.onEquipApplied, function() S.id(); task.defer(function() R.refreshLive(); if R.onEquip then pcall(R.onEquip) end end) end)
    if ok and type(unsub) == "function" then table.insert(S.cleanups, function() S.safe(unsub) end) end
end
if R.folders.B and R.folders.B:FindFirstChild("ViewmodelRebuilt") then
    S.track(R.folders.B.ViewmodelRebuilt.Event:Connect(function() task.defer(R.refreshLive) end))
end
if Workspace.CurrentCamera then
    S.track(Workspace.CurrentCamera.ChildAdded:Connect(function(ch) if ch.Name == "Viewmodel" then task.defer(R.refreshLive) end end))
end
S.track(LP.CharacterAdded:Connect(function() task.delay(0.5, function() if S.alive then R.refreshLive() end end) end))

local M = {
    origLight = { Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, ExposureCompensation = Lighting.ExposureCompensation, GlobalShadows = Lighting.GlobalShadows },
    origFOV = (R.mods.GM and R.mods.GM.userFOV) or (Workspace.CurrentCamera and Workspace.CurrentCamera.FieldOfView) or 95,
    lightOn = false, lightPreset = "Default", clockTime = Lighting.ClockTime, cc = nil,
    fovOn = false, fovVal = 100, zoomOn = true, zoomFov = 45, zoomAlpha = 0,
    vmOn = false, vmX = 0, vmY = 0, vmZ = 0,
    lowGfx = false, gfxSnap = {}, fpsCap = 240,
    xhOn = false, xhHideGame = true, xhStyle = "Cross", xhSize = 8, xhThick = 2, xhGap = 4,
    xhColor = Color3.fromRGB(255, 255, 255), origGameXH = nil,
    xhOutline = true, xhAlpha = 100, xhDot = false, xhDotSize = 3, xhRot = 0, xhSpin = 0, xhRgb = false,
    zoomSpeed = 12, vmRoll = 0,
    gradeOn = false, gradeSat = 0, gradeCon = 0, gradeBri = 0, gradeTint = Color3.new(1, 1, 1), grade = nil,
    fogSnap = nil, fxSnap = {}, afk = nil, noFog = false, cycle = 0,
}
local LIGHT_ORDER = { "Default", "Fullbright", "Midnight", "Sunset", "Cyber", "Clean", "Arctic", "Noir", "Vivid" }
local LIGHTS = {
    Default  = nil,
    Fullbright = { t = 14.0, b = 3.0, a = Color3.fromRGB(255, 255, 255), oa = Color3.fromRGB(255, 255, 255), e = 0.2, sat = 0.0, con = 0.0, tint = Color3.fromRGB(255, 255, 255), sh = false },
    Noir     = { t = 13.0, b = 2.0, a = Color3.fromRGB(120, 120, 120), oa = Color3.fromRGB(150, 150, 150),e = 0.05, sat = -1.0, con = 0.28, tint = Color3.fromRGB(255, 255, 255) },
    Vivid    = { t = 13.5, b = 2.3, a = Color3.fromRGB(140, 140, 150), oa = Color3.fromRGB(170, 172, 184),e = 0.1,  sat = 0.45, con = 0.16, tint = Color3.fromRGB(255, 250, 244) },
    Midnight = { t = 0.5,  b = 1.4, a = Color3.fromRGB(48, 56, 88),    oa = Color3.fromRGB(68, 78, 118),  e = 0.0,  sat = 0.08, con = 0.14, tint = Color3.fromRGB(210, 222, 255) },
    Sunset   = { t = 17.8, b = 2.2, a = Color3.fromRGB(130, 88, 78),   oa = Color3.fromRGB(190, 128, 96), e = 0.12, sat = 0.22, con = 0.12, tint = Color3.fromRGB(255, 226, 200) },
    Cyber    = { t = 22.0, b = 1.6, a = Color3.fromRGB(88, 52, 138),   oa = Color3.fromRGB(54, 108, 148), e = 0.1,  sat = 0.30, con = 0.20, tint = Color3.fromRGB(228, 212, 255) },
    Clean    = { t = 13.0, b = 2.4, a = Color3.fromRGB(145, 150, 158), oa = Color3.fromRGB(172, 178, 186),e = 0.15, sat = 0.05, con = 0.05, tint = Color3.fromRGB(255, 255, 255) },
    Arctic   = { t = 9.5,  b = 2.2, a = Color3.fromRGB(130, 160, 188), oa = Color3.fromRGB(168, 198, 224),e = 0.1,  sat = -0.05,con = 0.10, tint = Color3.fromRGB(224, 244, 255) },
}
function M.applyLight()
    local p = M.lightOn and LIGHTS[M.lightPreset] or nil
    for k, v in pairs(M.origLight) do pcall(function() Lighting[k] = v end) end
    if p then
        Lighting.ClockTime, Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ExposureCompensation = p.t, p.b, p.a, p.oa, p.e
        if p.sh == false then Lighting.GlobalShadows = false end
        if not M.cc or not M.cc.Parent then M.cc = S.mk("ColorCorrectionEffect", { Name = "__Rush_CC" }, Lighting) end
        M.cc.Saturation, M.cc.Contrast, M.cc.TintColor = p.sat, p.con, p.tint
    else
        if M.cc then M.cc:Destroy(); M.cc = nil end
        if M.lightOn then Lighting.ClockTime = M.clockTime end
    end
    if M.lowGfx then Lighting.GlobalShadows = false end
end
function M.applyGrade()
    if not M.gradeOn then
        if M.grade then M.grade:Destroy(); M.grade = nil end
        return
    end
    if not M.grade or not M.grade.Parent then M.grade = S.mk("ColorCorrectionEffect", { Name = "__Rush_Grade" }, Lighting) end
    M.grade.Saturation, M.grade.Contrast, M.grade.Brightness, M.grade.TintColor = M.gradeSat, M.gradeCon, M.gradeBri, M.gradeTint
end
function M.applyAtm()
    local haze = (Gfx.on and Gfx.haze > 0) and Gfx.haze / 100 or nil
    local s = M.fogSnap
    if s then
        -- maps bring their own Atmosphere, so the one we snapshotted can be gone
        local other
        for _, ch in ipairs(Lighting:GetChildren()) do if ch:IsA("Atmosphere") and ch ~= s.atm then other = ch end end
        if not s.atm.Parent or (s.own and other) then
            if s.own then s.atm:Destroy() end
            Lighting.FogStart, Lighting.FogEnd = s.fs, s.fe
            s = nil; M.fogSnap = nil
        end
    end
    if not (M.noFog or haze) then
        M.fogSnap = nil
        if s then
            Lighting.FogStart, Lighting.FogEnd = s.fs, s.fe
            if s.own then s.atm:Destroy() elseif s.atm.Parent then s.atm.Density, s.atm.Haze, s.atm.Glare = s.d, s.h, s.g end
        end
        return
    end
    if not s then
        local atm = Lighting:FindFirstChildOfClass("Atmosphere")
        local own = atm == nil
        if own then atm = S.mk("Atmosphere", { Name = "__Rush_Atm", Density = 0, Haze = 0, Glare = 0 }, Lighting) end
        s = { fs = Lighting.FogStart, fe = Lighting.FogEnd, atm = atm, own = own, d = atm.Density, h = atm.Haze, g = atm.Glare }
        M.fogSnap = s
    end
    if M.noFog then
        Lighting.FogStart, Lighting.FogEnd = 1e6, 1e6
        s.atm.Density, s.atm.Haze, s.atm.Glare = 0, 0, 0
    else
        Lighting.FogStart, Lighting.FogEnd = s.fs, s.fe
        s.atm.Density, s.atm.Haze, s.atm.Glare = 0.25 + haze * 0.3, haze * 2.2, haze * 0.6
    end
end
function M.applyNoFog(on) M.noFog = on; M.applyAtm() end
for _, ev in ipairs({ Lighting.ChildAdded, Lighting.ChildRemoved }) do
    S.track(ev:Connect(function(ch)
        if M.fogSnap and ch:IsA("Atmosphere") and ch.Name ~= "__Rush_Atm" then
            task.defer(function() if S.alive then S.id(); M.applyAtm() end end)
        end
    end))
end
function M.applyNoFx(on)
    if on then
        for _, root in ipairs({ Lighting, Workspace.CurrentCamera }) do
            for _, e in ipairs(root:GetChildren()) do
                if (e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect")) and e.Enabled and e.Name:sub(1, 6) ~= "__Rush" then
                    M.fxSnap[e] = true; e.Enabled = false
                end
            end
        end
    else
        for e in pairs(M.fxSnap) do if e.Parent then e.Enabled = true end end
        table.clear(M.fxSnap)
    end
end
function M.antiAfk(on)
    if M.afk then M.afk:Disconnect(); M.afk = nil end
    if on then
        local vu = svc("VirtualUser")
        M.afk = LP.Idled:Connect(function() pcall(function() vu:CaptureController(); vu:ClickButton2(Vector2.new()) end) end)
    end
end
function M.applyLowGfx(on)
    M.lowGfx = on
    if on then
        Lighting.GlobalShadows = false
        for _, inst in ipairs(Workspace:GetDescendants()) do
            if not inst:IsDescendantOf(Workspace.CurrentCamera)
                and not (Workspace:FindFirstChild("WeaponDisplay") and inst:IsDescendantOf(Workspace.WeaponDisplay))
                and not (inst:FindFirstAncestorOfClass("Model") and inst:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid")) then
                if inst:IsA("BasePart") and inst.Material ~= Enum.Material.SmoothPlastic then
                    M.gfxSnap[inst] = inst.Material; inst.Material = Enum.Material.SmoothPlastic
                elseif (inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam")) and inst.Enabled then
                    M.gfxSnap[inst] = true; inst.Enabled = false
                end
            end
        end
    else
        Lighting.GlobalShadows = M.origLight.GlobalShadows
        for inst, o in pairs(M.gfxSnap) do
            if inst and inst.Parent then if inst:IsA("BasePart") then inst.Material = o else inst.Enabled = o end end
        end
        table.clear(M.gfxSnap)
    end
end

Gfx.order = { "Cinematic", "Ultra", "Golden Hour", "Neon Night", "Dream", "Clean" }
Gfx.looks = {
    Cinematic       = { gfxBloom = 40,  gfxRays = 35, gfxHaze = 20, gfxClouds = 40, gfxDof = 15, gfxMblur = 30, gfxVig = 45, gfxGrain = 20, gfxBars = true },
    Ultra           = { gfxBloom = 55,  gfxRays = 50, gfxHaze = 15, gfxClouds = 55, gfxDof = 0,  gfxMblur = 0,  gfxVig = 15, gfxGrain = 0,  gfxBars = false },
    ["Golden Hour"] = { gfxBloom = 60,  gfxRays = 80, gfxHaze = 35, gfxClouds = 45, gfxDof = 10, gfxMblur = 15, gfxVig = 30, gfxGrain = 10, gfxBars = false, light = "Sunset" },
    ["Neon Night"]  = { gfxBloom = 85,  gfxRays = 0,  gfxHaze = 25, gfxClouds = 20, gfxDof = 0,  gfxMblur = 25, gfxVig = 40, gfxGrain = 15, gfxBars = false, light = "Cyber" },
    Dream           = { gfxBloom = 100, gfxRays = 60, gfxHaze = 40, gfxClouds = 60, gfxDof = 30, gfxMblur = 0,  gfxVig = 25, gfxGrain = 0,  gfxBars = false, light = "Vivid" },
    Clean           = { gfxBloom = 20,  gfxRays = 15, gfxHaze = 0,  gfxClouds = 0,  gfxDof = 0,  gfxMblur = 0,  gfxVig = 0,  gfxGrain = 0,  gfxBars = false },
}
-- fn(x, y) gets -1..1 and returns grey 0..255 and alpha 0..1
function Gfx.tex(key, n, fn)
    if Gfx.texs[key] == nil then
        Gfx.texs[key] = false
        pcall(function()
            local img = svc("AssetService"):CreateEditableImage({ Size = Vector2.new(n, n) })
            local buf = buffer.create(n * n * 4)
            for y = 0, n - 1 do
                for x = 0, n - 1 do
                    local v, a = fn((x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1)
                    buffer.writeu32(buf, (y * n + x) * 4, v + v * 256 + v * 65536 + math.floor(255 * a) * 16777216)
                end
            end
            img:WritePixelsBuffer(Vector2.zero, Vector2.new(n, n), buf)
            Gfx.texs[key] = Content.fromObject(img); table.insert(Gfx.imgs, img)
        end)
        S.id()
    end
    return Gfx.texs[key]
end
function Gfx.fx(key, cls, want, props)
    local e = Gfx.inst[key]
    if not want then
        if e then e:Destroy(); Gfx.inst[key] = nil end
        return
    end
    if not e or not e.Parent then e = S.mk(cls, { Name = "__Rush_" .. key }, Lighting); Gfx.inst[key] = e end
    for k, v in pairs(props) do e[k] = v end
end
function Gfx.setFuture(on)
    if type(sethiddenproperty) ~= "function" or type(gethiddenproperty) ~= "function" then return end
    if on and Gfx.tech == nil then
        local ok, t = pcall(gethiddenproperty, Lighting, "Technology")
        if ok and typeof(t) == "EnumItem" then Gfx.tech = t; pcall(sethiddenproperty, Lighting, "Technology", Enum.Technology.Future) end
    elseif not on and Gfx.tech ~= nil then
        pcall(sethiddenproperty, Lighting, "Technology", Gfx.tech); Gfx.tech = nil
    end
    S.id()
end
function Gfx.setClouds(pct)
    local c = Gfx.cloud
    if pct <= 0 then
        if c then
            local s = Gfx.cloudSnap
            if s then c.Cover, c.Density, c.Enabled = s[1], s[2], s[3] else c:Destroy() end
            Gfx.cloud, Gfx.cloudSnap = nil, nil
        end
        return
    end
    if not c or not c.Parent then
        local terr = Workspace:FindFirstChildOfClass("Terrain"); if not terr then return end
        c = terr:FindFirstChildOfClass("Clouds")
        if c then Gfx.cloudSnap = { c.Cover, c.Density, c.Enabled } else c = S.mk("Clouds", { Name = "__Rush_Clouds" }, terr); Gfx.cloudSnap = nil end
        Gfx.cloud = c
    end
    c.Enabled, c.Cover, c.Density = true, 0.35 + pct / 100 * 0.5, 0.4 + pct / 100 * 0.5
end
function Gfx.paintOverlay()
    if not Gfx.vigImg then return end
    local on = Gfx.on
    local vig = on and Gfx.vig > 0 and Gfx.tex("vig", 128, function(x, y)
        local k = math.clamp((math.sqrt(x * x + y * y) - 0.45) / 0.95, 0, 1)
        return 0, k * k
    end)
    Gfx.vigImg.Visible = vig and true or false
    if vig then Gfx.vigImg.ImageContent, Gfx.vigImg.ImageTransparency = vig, 1 - Gfx.vig / 100 end
    local grain = on and Gfx.grain > 0 and Gfx.tex("grain", 64, function() return math.random(0, 1) * 255, math.random() end)
    Gfx.grainImg.Visible = grain and true or false
    if grain then Gfx.grainImg.ImageContent, Gfx.grainImg.ImageTransparency = grain, 1 - Gfx.grain / 100 * 0.22 end
    local h = (on and Gfx.bars) and 0.1 or 0
    if h ~= Gfx.barH then
        Gfx.barH = h
        for _, bar in ipairs({ Gfx.barT, Gfx.barB }) do
            svc("TweenService"):Create(bar, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(1, 0, h, 0) }):Play()
        end
    end
end
function Gfx.apply()
    local on = Gfx.on
    local b, r, d = Gfx.bloom / 100, Gfx.rays / 100, Gfx.dof / 100
    Gfx.fx("Bloom", "BloomEffect", on and b > 0, { Intensity = 0.3 + b * 1.1, Size = 18 + b * 30, Threshold = 1.9 - b * 0.9 })
    Gfx.fx("Rays", "SunRaysEffect", on and r > 0, { Intensity = r * 0.35, Spread = 0.6 + r * 0.4 })
    Gfx.fx("Dof", "DepthOfFieldEffect", on and d > 0, { FarIntensity = d * 0.75, NearIntensity = 0, FocusDistance = 30, InFocusRadius = 70 - d * 30 })
    Gfx.fx("MBlur", "BlurEffect", on and Gfx.mblur > 0, { Size = 0 })
    if on and not Gfx.snap then
        Gfx.snap = { ShadowSoftness = Lighting.ShadowSoftness, EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale, EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale }
    end
    if Gfx.snap then
        for k, v in pairs(Gfx.snap) do Lighting[k] = on and (k == "ShadowSoftness" and 0.3 or 1) or v end
        if not on then Gfx.snap = nil end
    end
    Gfx.setFuture(on and Gfx.future)
    Gfx.setClouds(on and Gfx.clouds or 0)
    M.applyAtm()
    Gfx.paintOverlay()
end
function Gfx.step(dt)
    local g = Gfx.grainImg
    if g and g.Visible then g.Position = UDim2.fromOffset(-math.random(0, 127), -math.random(0, 127)) end
    local e = Gfx.inst.MBlur; if not e then return end
    local cam = Workspace.CurrentCamera; if not cam then return end
    local look = cam.CFrame.LookVector
    local ang = Gfx.look and math.acos(math.clamp(look:Dot(Gfx.look), -1, 1)) or 0
    Gfx.look = look
    local target = math.clamp((ang / math.max(dt, 0.004) - 0.6) / 8, 0, 1) * Gfx.mblur / 100 * 24
    Gfx.blur += (target - Gfx.blur) * math.clamp(dt * 14, 0, 1)
    e.Size = Gfx.blur
end

-- every texture here ships with the Roblox client, nothing is downloaded
Px.tex = "rbxasset://textures/particles/"
Px.styleOrder = { "Sparks", "Flame", "Embers", "Smoke", "Frost", "Stars", "Rainbow" }
Px.styles = {
    Sparks   = { tex = "sparkles_main.dds",              s0 = 0.22, s1 = 0,    l0 = 0.25, l1 = 0.6,  v0 = 1.5, v1 = 4,   spread = 180, acc = Vector3.new(0, -8, 0),   le = 0.5,   rate = 26, rot = 180 },
    Flame    = { tex = "fire_main.dds",                  s0 = 0.5,  s1 = 0.1,  l0 = 0.3,  l1 = 0.55, v0 = 1,   v1 = 2.2, spread = 20,  acc = Vector3.new(0, 3, 0),    le = 0.6, rate = 30, rot = 90 },
    Embers   = { tex = "explosion01_implosion_main.dds", s0 = 0.09, s1 = 0.02, l0 = 0.6,  l1 = 1.2,  v0 = 0.6, v1 = 1.6, spread = 40,  acc = Vector3.new(0, 2.5, 0),  le = 0.6,   rate = 34 },
    Smoke    = { tex = "smoke_main.dds",                 s0 = 0.25, s1 = 0.9,  l0 = 0.7,  l1 = 1.3,  v0 = 0.4, v1 = 1.1, spread = 30,  acc = Vector3.new(0, 1.2, 0),  le = 0,   rate = 14, rot = 40 },
    Frost    = { tex = "explosion01_implosion_main.dds", s0 = 0.08, s1 = 0.03, l0 = 0.8,  l1 = 1.5,  v0 = 0.2, v1 = 0.7, spread = 180, acc = Vector3.new(0, -1.4, 0), le = 0.4, rate = 30 },
    Stars    = { tex = "sparkles_main.dds",              s0 = 0.05, s1 = 0.3,  l0 = 0.5,  l1 = 0.9,  v0 = 0,   v1 = 0.3, spread = 180, acc = Vector3.new(0, 0, 0),    le = 0.5,   rate = 14, rot = 60 },
    Rainbow  = { tex = "sparkles_main.dds",              s0 = 0.2,  s1 = 0.04, l0 = 0.4,  l1 = 0.8,  v0 = 1,   v1 = 3,   spread = 180, acc = Vector3.new(0, -3, 0),   le = 0.4,   rate = 30, rot = 180, rainbow = true },
    Confetti = { tex = "SquareParticle.png",             s0 = 0.22, s1 = 0.22, l0 = 1.2,  l1 = 2,    v0 = 14,  v1 = 26,  spread = 60,  acc = Vector3.new(0, -32, 0),  le = 0,   rate = 0,  rot = 400, rainbow = true, drag = 2 },
}
do
    local kp = {}
    for i = 0, 6 do table.insert(kp, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.85, 1))) end
    Px.rainbow = ColorSequence.new(kp)
end
function Px.emitter(st, color, parent, scale, rate, locked)
    return S.mk("ParticleEmitter", {
        Name = "__RushFx", Texture = Px.tex .. st.tex,
        Color = st.rainbow and Px.rainbow or ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color),
        Size = NumberSequence.new(st.s0 * scale, st.s1 * scale),
        Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0), NumberSequenceKeypoint.new(1, 1) }),
        Lifetime = NumberRange.new(st.l0, st.l1), Speed = NumberRange.new(st.v0 * scale, st.v1 * scale),
        SpreadAngle = Vector2.new(st.spread, st.spread), Acceleration = st.acc * scale, Drag = st.drag or 0,
        Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-(st.rot or 0), st.rot or 0),
        LightEmission = st.le, LightInfluence = 0, Rate = rate, Enabled = rate > 0, LockedToPart = locked,
    }, parent)
end
function Px.body(g)
    local b = Px.bodies[g]
    if b and b.Parent then return b end
    local vol = 0; b = nil
    for _, p in ipairs(g:GetDescendants()) do
        if paintable(p) then
            local v = p.Size.X * p.Size.Y * p.Size.Z
            if v > vol then b, vol = p, v end
        end
    end
    Px.bodies[g] = b
    return b
end
function Px.gun(g)
    for _, d in ipairs(g:GetDescendants()) do if d.Name == "__RushFx" then d:Destroy() end end
    local body = Px.body(g); if not body then return end
    if Px.auraOn then
        local st = Px.styles[Px.auraStyle] or Px.styles.Sparks
        Px.emitter(st, Px.auraColor, body, 1, st.rate * Px.auraAmt / 100, true)
    end
    if Px.glowOn then S.mk("PointLight", { Name = "__RushFx", Color = Px.glowColor, Brightness = 1.8, Range = 8, Shadows = false }, body) end
    if Px.outOn then
        S.mk("Highlight", { Name = "__RushFx", Adornee = g, FillColor = Px.outColor, OutlineColor = Px.outColor, FillTransparency = 1 - Px.outFill / 100, OutlineTransparency = 0, DepthMode = Enum.HighlightDepthMode.Occluded }, g)
    end
end

Px.wxOrder = { "None", "Snow", "Rain", "Embers", "Fireflies", "Dust", "Confetti" }
Px.weather = {
    Snow      = { tex = "explosion01_implosion_main.dds", y = 24, h = 1,  size = 0.32, l = 8,    v0 = 3.5, v1 = 6,   rate = 220, acc = Vector3.new(0.8, 0, 0.4), color = Color3.fromRGB(255, 255, 255), le = 0.5 },
    Rain      = { tex = "SquareParticle.png",             y = 26, h = 1,  size = 0.5,  l = 0.75, v0 = 55,  v1 = 70,  rate = 480, acc = Vector3.new(0, 0, 0),     color = Color3.fromRGB(190, 210, 235), le = 0.2, squash = 2.6, tr = 0.55 },
    Embers    = { tex = "explosion01_implosion_main.dds", y = -8, h = 1,  size = 0.22, l = 6,    v0 = 2,   v1 = 4.5, rate = 60,  acc = Vector3.new(0.5, 0.6, 0), color = Color3.fromRGB(255, 130, 40),  le = 1,   up = true },
    Fireflies = { tex = "explosion01_implosion_main.dds", y = 4,  h = 18, size = 0.3,  l = 5,    v0 = 0.3, v1 = 1.2, rate = 28,  acc = Vector3.new(0, 0, 0),     color = Color3.fromRGB(200, 255, 110), le = 1,   vol = true },
    Dust      = { tex = "explosion01_implosion_main.dds", y = 2,  h = 20, size = 0.12, l = 6,    v0 = 0.2, v1 = 0.8, rate = 70,  acc = Vector3.new(0.3, 0, 0.1), color = Color3.fromRGB(255, 244, 225), le = 0.3, vol = true, tr = 0.5 },
    Confetti  = { tex = "SquareParticle.png",             y = 22, h = 1,  size = 0.2,  l = 6,    v0 = 4,   v1 = 7,   rate = 120, acc = Vector3.new(0.6, 0, 0.3), le = 0,   rot = 300, rainbow = true },
}
function Px.setWeather(name)
    Px.wx = name
    if Px.wxPart then Px.wxPart:Destroy(); Px.wxPart, Px.wxEm = nil, nil end
    local w = Px.weather[name]
    local cam = Workspace.CurrentCamera
    if not w or not cam then return end
    local part = S.mk("Part", { Name = "__RushFx", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1, Size = Vector3.new(80, w.h, 80) }, cam)
    local tr, kp = w.tr or 0, NumberSequenceKeypoint.new
    Px.wxEm = S.mk("ParticleEmitter", {
        Name = "__RushFx", Texture = Px.tex .. w.tex, Color = w.rainbow and Px.rainbow or ColorSequence.new(w.color),
        Size = NumberSequence.new(w.size), Squash = NumberSequence.new(w.squash or 0),
        Transparency = w.vol and NumberSequence.new({ kp(0, 1), kp(0.25, tr), kp(0.75, tr), kp(1, 1) }) or NumberSequence.new({ kp(0, tr), kp(0.85, tr), kp(1, 1) }),
        Lifetime = NumberRange.new(w.l * 0.8, w.l), Speed = NumberRange.new(w.v0, w.v1), Acceleration = w.acc,
        EmissionDirection = w.up and Enum.NormalId.Top or Enum.NormalId.Bottom, SpreadAngle = w.vol and Vector2.new(180, 180) or Vector2.new(6, 6),
        Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
        Rotation = w.squash and NumberRange.new(0) or NumberRange.new(0, 360), RotSpeed = NumberRange.new(-(w.rot or 0), w.rot or 0),
        Orientation = w.squash and Enum.ParticleOrientation.FacingCameraWorldUp or Enum.ParticleOrientation.FacingCamera,
        LightEmission = w.le, LightInfluence = 0, Rate = w.rate * Px.wxAmt / 100,
    }, part)
    Px.wxPart, Px.wxY, Px.wxRoof, Px.roofT = part, w.y, not (w.vol or w.up), 0
end
function Px.step(now)
    local part = Px.wxPart; if not part then return end
    local cam = Workspace.CurrentCamera; if not cam then return end
    if part.Parent ~= cam then part.Parent = cam end
    local pos = cam.CFrame.Position
    part.CFrame = CFrame.new(pos + Vector3.new(0, Px.wxY, 0))
    if Px.wxRoof and now - Px.roofT > 0.3 then
        Px.roofT = now
        local rp = RaycastParams.new()
        rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { cam, LP.Character }
        Px.wxEm.Enabled = Workspace:Raycast(pos, Vector3.new(0, 60, 0), rp) == nil
    end
end

-- Terrain sits at the origin, so an attachment's Position there is a world position
function Px.burst(pos, st, color, n, scale)
    local a = S.mk("Attachment", { Name = "__RushFx", Position = pos }, Workspace.Terrain)
    Px.emitter(st, color, a, scale, 0, false):Emit(n)
    task.delay(st.l1 + 0.3, a.Destroy, a)
end
function Px.ring(pos, color, tex, size, flat)
    local a = S.mk("Attachment", { Name = "__RushFx", Position = pos }, Workspace.Terrain)
    S.mk("ParticleEmitter", {
        Name = "__RushFx", Texture = tex, Color = ColorSequence.new(color), Size = NumberSequence.new(1, size), Transparency = NumberSequence.new(0, 1),
        Lifetime = NumberRange.new(0.6), Speed = NumberRange.new(0.01), Brightness = 4, LightEmission = 1, LightInfluence = 0, Rate = 0, Enabled = false,
        Orientation = flat and Enum.ParticleOrientation.VelocityPerpendicular or Enum.ParticleOrientation.FacingCamera,
    }, a):Emit(3)
    task.delay(1, a.Destroy, a)
end
function Px.bolt(pos, color)
    local cam = Workspace.CurrentCamera; if not cam then return end
    local top = pos + Vector3.new(math.random(-6, 6), 70, math.random(-6, 6))
    local prev, segs = top, {}
    for i = 1, 9 do
        local nxt = top:Lerp(pos, i / 9)
        if i < 9 then nxt += Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 7 end
        table.insert(segs, S.mk("Part", {
            Name = "__RushFx", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
            Material = Enum.Material.Neon, Color = color:Lerp(Color3.new(1, 1, 1), 0.6),
            Size = Vector3.new(0.4, 0.4, (nxt - prev).Magnitude), CFrame = CFrame.lookAt((prev + nxt) / 2, nxt),
        }, cam))
        prev = nxt
    end
    S.mk("PointLight", { Color = color, Brightness = 8, Range = 34, Shadows = false }, segs[9])
    for _, seg in ipairs(segs) do
        svc("TweenService"):Create(seg, TweenInfo.new(0.28), { Transparency = 1 }):Play()
        task.delay(0.3, seg.Destroy, seg)
    end
end
Px.killOrder = { "None", "Burst", "Flames", "Shockwave", "Lightning", "Explosion", "Confetti", "Vortex" }
function Px.killAt(pos)
    local k, c = Px.killFx, Px.fxColor
    if k == "Burst" then
        Px.burst(pos, Px.styles.Sparks, c, 70, 6); Px.ring(pos, c, "rbxasset://textures/glow.png", 16)
    elseif k == "Flames" then
        Px.burst(pos, Px.styles.Flame, c, 45, 7); Px.burst(pos, Px.styles.Embers, c, 30, 7)
    elseif k == "Shockwave" then
        Px.ring(pos - Vector3.new(0, 2.6, 0), c, Px.tex .. "explosion01_shockwave_main.dds", 30, true); Px.burst(pos, Px.styles.Embers, c, 30, 6)
    elseif k == "Lightning" then
        Px.bolt(pos, c); Px.burst(pos, Px.styles.Sparks, c, 40, 5)
    elseif k == "Explosion" then
        S.mk("Explosion", { BlastPressure = 0, BlastRadius = 0, DestroyJointRadiusPercent = 0, ExplosionType = Enum.ExplosionType.NoCraters, Position = pos }, Workspace)
    elseif k == "Confetti" then
        Px.burst(pos + Vector3.new(0, 1, 0), Px.styles.Confetti, c, 90, 1)
    elseif k == "Vortex" then
        Px.ring(pos, c, Px.tex .. "forcefield_vortex_main.dds", 14); Px.burst(pos, Px.styles.Stars, c, 30, 6)
    end
end
Px.spree = { [3] = "KILLING SPREE", [5] = "RAMPAGE", [7] = "DOMINATING", [10] = "UNSTOPPABLE", [15] = "GODLIKE" }
function Px.screen(streak)
    local TS = svc("TweenService")
    if Px.pulse then
        if not Px.pulseFx or not Px.pulseFx.Parent then Px.pulseFx = S.mk("ColorCorrectionEffect", { Name = "__Rush_Pulse" }, Lighting) end
        Px.pulseFx.Saturation, Px.pulseFx.Contrast, Px.pulseFx.Brightness = 0.55, 0.22, 0.07
        TS:Create(Px.pulseFx, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Saturation = 0, Contrast = 0, Brightness = 0 }):Play()
    end
    local l, sc, st = Px.bannerLbl, Px.bannerScale, Px.bannerStroke
    if not Px.banner or not l then return end
    Px.bannerN = (Px.bannerN or 0) + 1
    local n = Px.bannerN
    l.Text = Px.spree[streak] or (streak > 1 and ("KILL  x" .. streak) or "KILL")
    l.TextColor3 = Px.spree[streak] and T.cur.accent or Color3.new(1, 1, 1)
    l.TextTransparency, st.Transparency, sc.Scale = 1, 1, 1.9
    TS:Create(sc, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
    TS:Create(l, TweenInfo.new(0.12), { TextTransparency = 0 }):Play()
    TS:Create(st, TweenInfo.new(0.12), { Transparency = 0.2 }):Play()
    task.delay(1.4, function()
        if Px.bannerN ~= n or not S.alive then return end
        S.id()
        TS:Create(l, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
        TS:Create(st, TweenInfo.new(0.35), { Transparency = 1 }):Play()
        TS:Create(sc, TweenInfo.new(0.35), { Scale = 0.85 }):Play()
    end)
end
function Px.onKill(userId, streak)
    Anim.killT = os.clock()
    if Px.killFx ~= "None" and type(userId) == "number" then
        local pl = Players:GetPlayerByUserId(userId)
        local ch = pl and pl.Character
        local hrp = ch and (ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart)
        if hrp then Px.killAt(hrp.Position) end
    end
    Px.screen(streak)
end
function Px.test()
    local cam = Workspace.CurrentCamera; if not cam then return end
    Anim.killT = os.clock()
    Px.killAt(cam.CFrame.Position + cam.CFrame.LookVector * 16)
    Px.screen(3)
end

-- returns an offset for the camera bone, plus a rotation that has to turn around the gun instead of the camera
function Anim.step(dt)
    local now = os.clock()
    local busy = Anim.sway > 0 or Anim.bob > 0 or Anim.tilt > 0 or Anim.breathe or Anim.land or Anim.inspect or Anim.insp > 0.002
        or (Anim.flourish ~= "None" and now - Anim.killT < 0.6) or (Anim.equip ~= "None" and now - Anim.equipT < 0.5)
    local cam = Workspace.CurrentCamera
    if not busy or not cam then Anim.last = nil; return nil, nil end
    dt = math.clamp(dt or 0.016, 0.002, 0.1)
    local k = math.clamp(dt * 12, 0, 1)
    local ch = LP.Character
    local hrp, hum = ch and ch:FindFirstChild("HumanoidRootPart"), ch and ch:FindFirstChildOfClass("Humanoid")
    local wv = hrp and hrp.AssemblyLinearVelocity or Vector3.zero
    local ground = hum ~= nil and hum.FloorMaterial ~= Enum.Material.Air
    local hs = Vector3.new(wv.X, 0, wv.Z).Magnitude

    local rx, ry = 0, 0
    if Anim.last then rx, ry = Anim.last:ToObjectSpace(cam.CFrame):ToOrientation() end
    Anim.last = cam.CFrame
    local sw = Anim.sway / 100
    Anim.sx += (math.clamp(-rx / dt * 0.012, -0.14, 0.14) * sw - Anim.sx) * k
    Anim.sy += (math.clamp(-ry / dt * 0.012, -0.14, 0.14) * sw - Anim.sy) * k
    Anim.roll += (math.clamp(-cam.CFrame.RightVector:Dot(wv) / 16, -1, 1) * 0.12 * Anim.tilt / 100 - Anim.roll) * k

    Anim.mv += ((ground and math.clamp(hs / 16, 0, 1.4) or 0) - Anim.mv) * k
    Anim.phase += dt * (5 + hs * 0.4)
    local bob = Anim.bob / 100 * Anim.mv
    local x, y, pitch = math.cos(Anim.phase) * 0.03 * bob, -math.abs(math.sin(Anim.phase)) * 0.04 * bob, 0
    if Anim.breathe then
        y += math.sin(now * 1.7) * 0.012
        pitch = math.sin(now * 1.7 + 1.2) * 0.008
    end
    if Anim.land then
        if Anim.air and ground then Anim.dipV -= math.clamp(-Anim.vy * 0.035, 0, 2.2) end
        Anim.air, Anim.vy = not ground, wv.Y
        Anim.dipV += (-90 * Anim.dip - 11 * Anim.dipV) * dt
        Anim.dip += Anim.dipV * dt
        y += Anim.dip + (ground and 0 or math.clamp(wv.Y * 0.0015, -0.05, 0.05))
        pitch += Anim.dip * 0.5
    end
    local off, spin = CFrame.new(x, y, 0) * CFrame.Angles(Anim.sx + pitch, Anim.sy, Anim.roll), nil

    Anim.insp += ((Anim.inspect and 1 or 0) - Anim.insp) * math.clamp(dt * 7, 0, 1)
    if Anim.insp > 0.002 then
        local e = Anim.insp * Anim.insp * (3 - 2 * Anim.insp)
        off = off * CFrame.new(-0.32 * e, 0.1 * e, 0.12 * e)
        spin = CFrame.Angles(math.rad(14) * e, (math.rad(58) + math.sin(now * 1.3) * 0.2) * e, math.rad(-16) * e)
    end
    local kp = (now - Anim.killT) / 0.55
    if kp < 1 and Anim.flourish ~= "None" then
        local e, f = kp * kp * (3 - 2 * kp), Anim.flourish
        local r = (f == "Roll" and CFrame.Angles(0, 0, -math.pi * 2 * e)) or (f == "Flip" and CFrame.Angles(-math.pi * 2 * e, 0, 0)) or (f == "Spin" and CFrame.Angles(0, math.pi * 2 * e, 0))
        if r then
            spin = (spin or CFrame.identity) * r
        else
            local s = math.sin(math.pi * kp)
            off = off * CFrame.new(0, 0, 0.18 * s) * CFrame.Angles(math.rad(14) * s, 0, 0)
        end
    end
    local ep = (now - Anim.equipT) / 0.42
    if ep < 1 and Anim.equip ~= "None" then
        local e, q = (1 - ep) ^ 3, Anim.equip
        if q == "Raise" then off = off * CFrame.new(0, -0.9 * e, 0.15 * e) * CFrame.Angles(math.rad(-35) * e, 0, 0)
        elseif q == "Drop" then off = off * CFrame.new(0, 0.9 * e, 0)
        elseif q == "Slide" then off = off * CFrame.new(1.1 * e, -0.15 * e, 0) * CFrame.Angles(0, 0, math.rad(-20) * e)
        else off = off * CFrame.new(0, -0.5 * e, 0); spin = (spin or CFrame.identity) * CFrame.Angles(0, 0, math.pi * 2 * e) end
    end
    return off, spin
end

local KB = { list = {}, byId = {}, refresh = function() end }
function KB.register(id, name, defKey, defMode, getEnabled, setEnabled)
    local entry = { id = id, name = name, key = defKey, mode = defMode or "Toggle", held = false, get = getEnabled, set = setEnabled, paintBtn = nil }
    table.insert(KB.list, entry); KB.byId[id] = entry; return entry
end
function KB.isActive(e)
    if e.mode == "Always" then return e.get() end
    if e.mode == "Hold" then return e.get() and e.held end
    return e.get()
end

local OPT = {}
local function opt(id, ctl) OPT[id] = ctl; return ctl end

local gui = S.mk("ScreenGui", { Name = "RushClient_UI", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, S.guiParent())
local overlay = S.mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 100 }, gui)
local blurFx = S.mk("BlurEffect", { Name = "__Rush_Blur", Size = 0, Enabled = false }, Lighting)

local function closePopup()
    if S.popup then pcall(function() S.popup:Destroy() end); S.popup = nil end
end
local function makeDraggable(handle, target)
    local drag, sm, sp = false, nil, nil
    S.track(handle.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then drag, sm, sp = true, i.Position, target.Position end end))
    S.track(UIS.InputChanged:Connect(function(i)
        if drag and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - sm
            target.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end))
    S.track(UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end end))
end

local notifStack = S.mk("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(260, 200), BackgroundTransparency = 1, ZIndex = 90 }, gui)
local notifLayout = S.mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, notifStack)
T.on(function()
    if T.notifPos == "Bottom Right" then
        notifStack.AnchorPoint, notifStack.Position = Vector2.new(1, 1), UDim2.new(1, -10, 1, -10)
        notifLayout.VerticalAlignment, notifLayout.HorizontalAlignment = Enum.VerticalAlignment.Bottom, Enum.HorizontalAlignment.Right
    else
        notifStack.AnchorPoint, notifStack.Position = Vector2.new(0, 0), UDim2.fromOffset(10, 10)
        notifLayout.VerticalAlignment, notifLayout.HorizontalAlignment = Enum.VerticalAlignment.Top, Enum.HorizontalAlignment.Left
    end
end)
local function notify(msg, force)
    if not force and not T.notifs then return end
    S.id()
    local f = S.mk("Frame", { Size = UDim2.new(0, 0, 0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = T.cur.main, BorderSizePixel = 0 }, notifStack)
    S.border(f, Color3.new(0, 0, 0))
    local bar = S.mk("Frame", { Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = T.cur.accent, BorderSizePixel = 0 }, f)
    local _ = bar
    S.mk("TextLabel", { Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 12, TextColor3 = T.cur.text, TextStrokeTransparency = 0.25, Text = msg .. "  " }, f)
    task.delay(2.6, function() if f and f.Parent then f:Destroy() end end)
end

local wm = S.mk("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BorderSizePixel = 0, Visible = false, ZIndex = 40 }, gui)
local wmOut = S.border(wm, T.cur.accent)
local wmTop = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 2), BorderSizePixel = 0 }, wm)
local wmLbl = S.mk("TextLabel", { Position = UDim2.fromOffset(8, 1), Size = UDim2.fromOffset(0, 21), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 12, TextStrokeTransparency = 0.2, Text = "rush client | -- fps | -- ms  " }, wm)
makeDraggable(wm, wm)
T.on(function(c) wm.BackgroundColor3 = c.bg; wmOut.Color = c.outline; wmTop.BackgroundColor3 = c.accent; wmLbl.TextColor3 = c.text; wm.Visible = T.watermark end)

local Fx = {
    ui = nil, snd = nil, ids = { Custom = { id = "", volume = 1 } }, names = {}, pick = { hit = "Default", headshot = "Default", kill = "Default" }, vol = 100,
    tracerOn = false, tracerColor = Color3.fromRGB(255, 70, 70), tracerRgb = false,
    kills = 0, deaths = 0, streak = 0, hudSpeed = false, hudKD = false, killNote = false, killFlash = false,
}
do
    local mod = RS:FindFirstChild("Modules")
    local audio, wp = mod and mod:FindFirstChild("Audio"), mod and mod:FindFirstChild("Weapons")
    Fx.ui = audio and S.req(audio:FindFirstChild("UISounds"))
    Fx.snd = audio and S.req(audio:FindFirstChild("Sound"))
    if type(Fx.ui) == "table" then
        for k, d in pairs(Fx.ui) do
            if type(k) == "string" and type(d) == "table" and type(d.id) == "string" and d.id ~= "" then
                Fx.ids[k] = { id = d.id, volume = tonumber(d.volume) or 1 }; table.insert(Fx.names, k)
            end
        end
        table.sort(Fx.names, function(a, b) return a:lower() < b:lower() end)
    end
    table.insert(Fx.names, 1, "None"); table.insert(Fx.names, 1, "Default"); table.insert(Fx.names, "Custom")

    local tc = wp and S.req(wp:FindFirstChild("TracerCone"))
    if type(tc) == "table" and type(tc.colorOf) == "function" then
        local orig = tc.colorOf
        tc.colorOf = function(...)
            if Fx.tracerOn then
                return ColorSequence.new(Fx.tracerRgb and Color3.fromHSV((os.clock() * 0.4) % 1, 0.9, 1) or Fx.tracerColor)
            end
            return orig(...)
        end
        table.insert(S.cleanups, function() tc.colorOf = orig end)
    end

    local ok, d = pcall(Http.JSONDecode, Http, FS.read(FS.root .. "/session.json"))
    if ok and type(d) == "table" and os.time() - (tonumber(d.t) or 0) < 1800 then
        Fx.kills, Fx.deaths, Fx.streak = tonumber(d.k) or 0, tonumber(d.d) or 0, tonumber(d.s) or 0
    end
end
function Fx.applySounds()
    if type(Fx.ui) ~= "table" then return end
    for slot, pick in pairs(Fx.pick) do
        local def, o = Fx.ui[slot], Fx.ids[slot]
        if type(def) == "table" and o then
            local s = Fx.ids[pick]
            if not s or s.id == "" then s = o end
            def.id, def.volume = s.id, (pick == "None") and 0 or s.volume * Fx.vol / 100
        end
    end
end
function Fx.saveStats()
    local ok, js = pcall(Http.JSONEncode, Http, { k = Fx.kills, d = Fx.deaths, s = Fx.streak, t = os.time() })
    if ok then FS.write(FS.root .. "/session.json", js) end
end

local hud = S.mk("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.62, 0), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BorderSizePixel = 0, Visible = false, ZIndex = 40 }, gui)
local hudOut = S.border(hud, T.cur.outline)
local hudLbl = S.mk("TextLabel", { Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 12, TextStrokeTransparency = 0.2, Text = "" }, hud)
local flash = S.mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2 }, gui)
makeDraggable(hud, hud)
T.on(function(c) hud.BackgroundColor3 = c.bg; hudOut.Color = c.outline; hudLbl.TextColor3 = c.text end)
function Fx.paintHud()
    hud.Visible = Fx.hudSpeed or Fx.hudKD
    if not hud.Visible then return end
    local parts = {}
    if Fx.hudSpeed then
        local ch = LP.Character; local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        local v = hrp and hrp.AssemblyLinearVelocity or Vector3.zero
        table.insert(parts, string.format("speed %d", math.round(Vector3.new(v.X, 0, v.Z).Magnitude)))
    end
    if Fx.hudKD then
        table.insert(parts, string.format("K %d  D %d  KD %.2f  streak %d", Fx.kills, Fx.deaths, Fx.kills / math.max(1, Fx.deaths), Fx.streak))
    end
    hudLbl.Text = table.concat(parts, "  |  ") .. "  "
end
do
    local rem = RS:FindFirstChild("Remotes"); local ev = rem and rem:FindFirstChild("EliminationFeed")
    if ev and ev:IsA("RemoteEvent") then
        S.track(ev.OnClientEvent:Connect(function(killer, victim)
            S.id()
            if victim == LP.UserId then
                Fx.deaths += 1; Fx.streak = 0
            elseif killer == LP.UserId then
                Fx.kills += 1; Fx.streak += 1
                Px.onKill(victim, Fx.streak)
                if Fx.killNote then notify("kill " .. Fx.kills .. (Fx.streak > 1 and ("  streak " .. Fx.streak) or ""), true) end
                if Fx.killFlash then
                    flash.BackgroundColor3, flash.BackgroundTransparency = T.cur.accent, 0.7
                    svc("TweenService"):Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
                end
            else
                return
            end
            Fx.saveStats(); Fx.paintHud()
        end))
    end
    local he = rem and rem:FindFirstChild("HitEffect")
    if he and he:IsA("RemoteEvent") then
        S.track(he.OnClientEvent:Connect(function(char, _, head)
            S.id()
            if not Px.hitOn or typeof(char) ~= "Instance" then return end
            local p = (char:IsA("BasePart") and char) or char:FindFirstChild(head == true and "Head" or "HumanoidRootPart") or (char:IsA("Model") and char.PrimaryPart)
            if p and p:IsA("BasePart") then Px.burst(p.Position, Px.styles.Sparks, head == true and Color3.fromRGB(255, 215, 80) or Px.fxColor, head == true and 26 or 12, 2.4) end
        end))
    end
end

Gfx.vigImg = S.mk("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 0 }, gui)
Gfx.grainImg = S.mk("ImageLabel", { Size = UDim2.new(1, 128, 1, 128), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(128, 128), Visible = false, ZIndex = 0 }, gui)
Gfx.barT = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 0 }, gui)
Gfx.barB = S.mk("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 0 }, gui)
Px.bannerLbl = S.mk("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(700, 60), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = 42, TextTransparency = 1, Text = "", ZIndex = 30 }, gui)
Px.bannerStroke = S.mk("UIStroke", { Thickness = 2.5, Color = Color3.new(0, 0, 0), Transparency = 1 }, Px.bannerLbl)
Px.bannerScale = S.mk("UIScale", { Scale = 1 }, Px.bannerLbl)

local kbWin = S.mk("Frame", { Position = UDim2.new(0, 12, 0.42, 0), Size = UDim2.fromOffset(195, 22), AutomaticSize = Enum.AutomaticSize.XY, BorderSizePixel = 0, ZIndex = 45 }, gui)
local kbStroke = S.border(kbWin, T.cur.accent)
local kbTop = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 2), BorderSizePixel = 0 }, kbWin)
local kbTitle = S.mk("TextLabel", { Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 13, TextStrokeTransparency = 0.15, Text = "Keybinds" }, kbWin)
local kbBody = S.mk("Frame", { Position = UDim2.fromOffset(0, 22), Size = UDim2.fromOffset(195, 0), AutomaticSize = Enum.AutomaticSize.XY, BackgroundTransparency = 1 }, kbWin)
S.mk("UIListLayout", { Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder }, kbBody)
S.mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 6) }, kbBody)
makeDraggable(kbWin, kbWin)

KB.refresh = function()
    S.id()
    for _, ch in ipairs(kbBody:GetChildren()) do if ch:IsA("TextLabel") then ch:Destroy() end end
    local shown = 0
    for i, e in ipairs(KB.list) do
        local act = KB.isActive(e)
        if T.kbMode == "All" or act then
            shown += 1
            local keyTxt = e.mode == "Always" and "..." or (e.key and S.keyLabel(e.key) or "None")
            local col = (e.mode == "Always" and act) and T.cur.accent:Lerp(T.cur.text, 0.25) or (act and T.cur.text or T.cur.muted)
            S.mk("TextLabel", {
                LayoutOrder = i, Size = UDim2.new(0, 0, 0, 16), AutomaticSize = Enum.AutomaticSize.X,
                BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
                TextStrokeTransparency = 0.15, TextColor3 = col,
                Text = string.format("[%s] %s (%s)", keyTxt, e.name, e.mode),
            }, kbBody)
        end
    end
    kbWin.Visible = T.kbMenu and (shown > 0 or S.open)
end
T.on(function(c) kbWin.BackgroundColor3 = c.bg; kbStroke.Color = c.accent; kbTop.BackgroundColor3 = c.accent; kbTitle.TextColor3 = c.text; KB.refresh() end)

local xhRoot = S.mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(64, 64), BackgroundTransparency = 1, Visible = false, ZIndex = 5 }, gui)
local XH_KEYS = { "top", "bot", "left", "right", "dot" }
local function mkXH(parent)
    local p = {}
    for _, k in ipairs(XH_KEYS) do
        local f = S.mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BorderSizePixel = 0 }, parent)
        p[k .. "S"] = S.border(f, Color3.new(0, 0, 0)); p[k] = f
    end
    local r = S.mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Visible = false }, parent)
    S.mk("UICorner", { CornerRadius = UDim.new(1, 0) }, r)
    p.rs = S.mk("UIStroke", { Thickness = 1 }, r); p.ring = r
    return p
end
local xhLive, xhPrev, xhPrevRoot = mkXH(xhRoot), nil, nil
local function tintXH(p, c)
    if not p then return end
    for _, k in ipairs(XH_KEYS) do p[k].BackgroundColor3 = c end
    p.rs.Color = c
end
local function paintXH(p)
    if not p then return end
    local s, th, g, st = M.xhSize, M.xhThick, M.xhGap, M.xhStyle
    local tr = 1 - M.xhAlpha / 100
    local ln = (st == "Cross" or st == "T")
    p.top.Visible = (st == "Cross"); p.bot.Visible, p.left.Visible, p.right.Visible = ln, ln, ln
    p.top.Size, p.bot.Size, p.left.Size, p.right.Size = UDim2.fromOffset(th, s), UDim2.fromOffset(th, s), UDim2.fromOffset(s, th), UDim2.fromOffset(s, th)
    local o = g + s * 0.5
    p.top.Position, p.bot.Position, p.left.Position, p.right.Position = UDim2.new(0.5, 0, 0.5, -o), UDim2.new(0.5, 0, 0.5, o), UDim2.new(0.5, -o, 0.5, 0), UDim2.new(0.5, o, 0.5, 0)
    p.dot.Visible = (st == "Dot" or st == "Ring" or M.xhDot); p.dot.Size = UDim2.fromOffset(M.xhDotSize, M.xhDotSize)
    p.ring.Visible = (st == "Ring"); p.ring.Size = UDim2.fromOffset((g + s) * 2, (g + s) * 2); p.rs.Thickness, p.rs.Transparency = th, tr
    for _, k in ipairs(XH_KEYS) do
        p[k].BackgroundTransparency = tr
        p[k .. "S"].Enabled, p[k .. "S"].Transparency = M.xhOutline, tr
    end
    tintXH(p, M.xhColor)
end
local function syncXH()
    xhRoot.Visible = M.xhOn; paintXH(xhLive); paintXH(xhPrev)
    xhRoot.Rotation = M.xhRot; if xhPrevRoot then xhPrevRoot.Rotation = M.xhRot end
    local pg = LP:FindFirstChild("PlayerGui"); local cg = pg and pg:FindFirstChild("CrosshairGui"); local cf = cg and cg:FindFirstChild("Crosshair")
    if cf and cf:IsA("GuiObject") then
        if M.xhOn and M.xhHideGame then if M.origGameXH == nil then M.origGameXH = cf.Visible end; cf.Visible = false
        elseif M.origGameXH ~= nil then cf.Visible = M.origGameXH; M.origGameXH = nil end
    end
end

local outer = S.mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(556, 560), BorderSizePixel = 0, Visible = not T.silentLoad }, gui)
S.open = not T.silentLoad
local winScale = S.mk("UIScale", { Scale = T.scale }, outer)
S.border(outer, Color3.new(0, 0, 0))
local inner = S.mk("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BorderSizePixel = 0 }, outer)
local innerBorder = S.border(inner, T.cur.outline)

local tBar = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1 }, inner)
local titleLbl = S.mk("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 13, TextStrokeTransparency = 0.2, Text = "Rush Enhancements  -  client only" }, tBar)
local gameLbl = S.mk("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(60, 26), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.2, Text = "RUSH" }, tBar)
makeDraggable(tBar, outer)

local shell = S.mk("Frame", { Position = UDim2.fromOffset(8, 28), Size = UDim2.new(1, -16, 1, -36), BorderSizePixel = 0 }, inner)
local shellOut = S.border(shell, T.cur.outline)
local tabStrip = S.mk("Frame", { Position = UDim2.fromOffset(6, 5), Size = UDim2.new(1, -12, 0, 24), BackgroundTransparency = 1 }, shell)
S.mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4) }, tabStrip)
local pageBox = S.mk("Frame", { Position = UDim2.fromOffset(6, 29), Size = UDim2.new(1, -12, 1, -35), BorderSizePixel = 0 }, shell)
local pageOut = S.border(pageBox, T.cur.outline)

T.on(function(c)
    local tr = T.winTrans()
    outer.BackgroundColor3, outer.BackgroundTransparency = c.bg, tr
    inner.BackgroundColor3, inner.BackgroundTransparency = c.bg, tr
    shell.BackgroundColor3, shell.BackgroundTransparency = c.main, tr
    pageBox.BackgroundColor3, pageBox.BackgroundTransparency = c.bg, tr
    innerBorder.Color, shellOut.Color, pageOut.Color = c.outline, c.outline, c.outline
    titleLbl.TextColor3, gameLbl.TextColor3 = c.text, c.accent
    winScale.Scale = T.scale
    blurFx.Enabled = S.open and T.blur; blurFx.Size = (S.open and T.blur) and 10 or 0
end)

local function setOpen(st)
    S.open = st; closePopup(); S.id()
    outer.Visible = st
    if st then
        winScale.Scale = T.scale * 0.93
        svc("TweenService"):Create(winScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = T.scale }):Play()
    end
    blurFx.Enabled = st and T.blur; blurFx.Size = (st and T.blur) and 10 or 0
    KB.refresh()
end

local pages, tabBtns, curTab = {}, {}, "skins"
local function selectTab(name)
    curTab = name; closePopup()
    for k, pg in pairs(pages) do pg.Visible = (k == name) end
    for k, d in pairs(tabBtns) do
        local a = (k == name)
        d.btn.BackgroundColor3 = a and T.cur.bg or T.cur.main
        d.btn.TextColor3 = a and T.cur.text or T.cur.muted
        d.cover.Visible = a; d.cover.BackgroundColor3 = T.cur.bg
        d.st.Color = T.cur.outline
    end
end
for _, tn in ipairs({ "skins", "visuals", "crosshair", "game", "fx", "misc", "settings" }) do
    local b = S.mk("TextButton", { Size = UDim2.fromOffset(70, 24), Font = Enum.Font.Code, TextSize = 12, Text = tn, TextStrokeTransparency = 0.2, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 3 }, tabStrip)
    local st = S.border(b, T.cur.outline, 3)
    local cov = S.mk("Frame", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 2), BorderSizePixel = 0, Visible = false, ZIndex = 5 }, b)
    tabBtns[tn] = { btn = b, st = st, cover = cov }
    local pg = S.mk("Frame", { Position = UDim2.fromOffset(7, 7), Size = UDim2.new(1, -14, 1, -14), BackgroundTransparency = 1, Visible = false }, pageBox)
    pages[tn] = pg
    S.track(b.MouseButton1Click:Connect(function() selectTab(tn) end))
end
T.on(function() selectTab(curTab) end)

local UI = {}
function UI.cols(pg)
    local l = S.mk("ScrollingFrame", { Size = UDim2.new(0.5, -4, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, pg)
    local r = S.mk("ScrollingFrame", { Position = UDim2.new(0.5, 4, 0, 0), Size = UDim2.new(0.5, -4, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, pg)
    for _, f in ipairs({ l, r }) do
        S.mk("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, f)
        S.mk("UIPadding", { PaddingTop = UDim.new(0, 1), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 1), PaddingRight = UDim.new(0, 2) }, f)
        T.on(function(c) f.ScrollBarImageColor3 = c.accent end)
    end
    return l, r
end
function UI.box(parent, title)
    local wrap = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0 }, parent)
    local st = S.border(wrap, T.cur.outline)
    local top = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 2), BorderSizePixel = 0 }, wrap)
    local tl = S.mk("TextLabel", { Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 0, 19), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 12, TextStrokeTransparency = 0.2, Text = title }, wrap)
    local cont = S.mk("Frame", { Position = UDim2.fromOffset(0, 23), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, wrap)
    S.mk("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, cont)
    S.mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingTop = UDim.new(0, 2) }, cont)
    T.on(function(c) wrap.BackgroundColor3 = c.main; wrap.BackgroundTransparency = T.winTrans(); st.Color = c.outline; top.BackgroundColor3 = c.accent; tl.TextColor3 = c.text end)
    return cont, wrap
end
function UI.tabBox(parent, names)
    local wrap = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0 }, parent)
    local st = S.border(wrap, T.cur.outline)
    local hRow = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 23), BackgroundTransparency = 1 }, wrap)
    S.mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal }, hRow)
    local sep = S.mk("Frame", { Position = UDim2.fromOffset(0, 23), Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0 }, wrap)
    local body, tabs, btns, active = S.mk("Frame", { Position = UDim2.fromOffset(0, 25), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, wrap), {}, {}, names[1]
    local function sel(n)
        active = n; closePopup()
        for k, f in pairs(tabs) do f.Visible = (k == n) end
        for k, d in pairs(btns) do
            local a = (k == n)
            d.top.Visible = a; d.top.BackgroundColor3 = T.cur.accent
            d.b.BackgroundColor3 = a and T.cur.main or T.cur.bg
            d.b.TextColor3 = a and T.cur.text or T.cur.muted
        end
    end
    for _, nm in ipairs(names) do
        local b = S.mk("TextButton", { Size = UDim2.new(1 / #names, 0, 1, 0), Font = Enum.Font.Code, TextSize = 12, Text = nm, TextStrokeTransparency = 0.2, AutoButtonColor = false, BorderSizePixel = 0 }, hRow)
        local top = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 2), BorderSizePixel = 0, Visible = false }, b)
        btns[nm] = { b = b, top = top }
        local f = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = false }, body)
        S.mk("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, f)
        S.mk("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingTop = UDim.new(0, 6) }, f)
        tabs[nm] = f
        S.track(b.MouseButton1Click:Connect(function() sel(nm) end))
    end
    T.on(function(c) wrap.BackgroundColor3 = c.main; wrap.BackgroundTransparency = T.winTrans(); st.Color = c.outline; sep.BackgroundColor3 = c.outline; sel(active) end)
    return tabs, sel, wrap
end
function UI.label(parent, text, muted)
    local l = S.mk("TextLabel", { Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 11.5, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.25, Text = text, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y }, parent)
    T.on(function(c) l.TextColor3 = muted and c.muted or c.text end)
    return l
end
function UI.openModePopup(anchor, entry)
    closePopup()
    local ap, as = anchor.AbsolutePosition, anchor.AbsoluteSize
    local pop = S.mk("Frame", { Position = UDim2.fromOffset(ap.X + as.X - 66, ap.Y + as.Y + 2), Size = UDim2.fromOffset(66, 54), BackgroundColor3 = T.cur.bg, BorderSizePixel = 0, ZIndex = 120 }, overlay)
    S.border(pop, T.cur.outline, 120)
    S.mk("UIListLayout", {}, pop)
    for _, md in ipairs({ "Toggle", "Hold", "Always" }) do
        local b = S.mk("TextButton", { Size = UDim2.new(1, 0, 0, 18), BackgroundColor3 = (entry.mode == md) and T.cur.main or T.cur.bg, Font = Enum.Font.Code, TextSize = 11, Text = md, TextColor3 = (entry.mode == md) and T.cur.accent or T.cur.text, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 121 }, pop)
        b.MouseButton1Click:Connect(function() entry.mode = md; entry.held = false; if entry.paintBtn then entry.paintBtn() end; KB.refresh(); closePopup() end)
    end
    S.popup = pop
end
function UI.toggle(parent, text, def, cb, bindSpec)
    local val = def
    local row = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1 }, parent)
    local hit = S.mk("TextButton", { Size = UDim2.new(1, bindSpec and -54 or 0, 1, 0), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, row)
    local sq = S.mk("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(12, 12), BorderSizePixel = 0 }, row)
    S.border(sq, Color3.new(0, 0, 0))
    local sqIn = S.mk("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BorderSizePixel = 0 }, sq)
    local lbl = S.mk("TextLabel", { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -18, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.25, Text = text, TextTruncate = Enum.TextTruncate.AtEnd }, hit)
    local function paint()
        sq.BackgroundColor3 = val and T.cur.accent or T.cur.outline
        sqIn.BackgroundColor3 = val and T.cur.accent or T.cur.bg
        lbl.TextColor3 = T.cur.text
    end
    local function set(v, fire)
        val = v == true; paint()
        if fire then pcall(cb, val); S.id() end
        KB.refresh()
    end
    T.on(paint)
    S.track(hit.MouseButton1Click:Connect(function() set(not val, true) end))
    local entry = nil
    if bindSpec then
        entry = KB.register(bindSpec.id, bindSpec.name or text:lower(), bindSpec.key, bindSpec.mode or "Toggle", function() return val end, function(v) set(v, true) end)
        local kb = S.mk("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(50, 15), Font = Enum.Font.Code, TextSize = 10.5, TextStrokeTransparency = 0.25, AutoButtonColor = false, BorderSizePixel = 0 }, row)
        local ks = S.border(kb, T.cur.outline)
        entry.paintBtn = function()
            kb.BackgroundColor3 = T.cur.bg; ks.Color = T.cur.outline
            if S.listeningBind == entry then kb.Text = "[...]"; kb.TextColor3 = T.cur.accent
            elseif entry.mode == "Always" then kb.Text = "[...]"; kb.TextColor3 = T.cur.accent
            else kb.Text = "[" .. S.keyLabel(entry.key) .. "]"; kb.TextColor3 = T.cur.muted end
        end
        T.on(entry.paintBtn)
        S.track(kb.MouseButton1Click:Connect(function() S.listeningBind = entry; entry.paintBtn() end))
        S.track(kb.MouseButton2Click:Connect(function() UI.openModePopup(kb, entry) end))
    end
    return { set = function(v) set(v, false) end, get = function() return val end, bind = entry, apply = function(v) set(v, true) end }
end
function UI.keybindRow(parent, text, defKey, onChange, allowNone)
    local cur = defKey
    local row = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1 }, parent)
    local lbl = S.mk("TextLabel", { Size = UDim2.new(0.65, 0, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.25, Text = text }, row)
    local btn = S.mk("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.35, 0, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.25, AutoButtonColor = false }, row)
    local tok = { custom = true }
    local function paint()
        lbl.TextColor3 = T.cur.text
        btn.Text = (S.listeningBind == tok) and "..." or S.keyLabel(cur)
        btn.TextColor3 = (S.listeningBind == tok) and T.cur.accent or T.cur.text
    end
    tok.setKey = function(k) if k or allowNone then cur = k; pcall(onChange, k) end; paint() end
    T.on(paint)
    S.track(btn.MouseButton1Click:Connect(function() S.listeningBind = tok; paint() end))
    return function(k) cur = k; paint() end
end
function UI.slider(parent, text, min, max, step, def, suffix, cb)
    local val = def
    local bar = S.mk("TextButton", { Size = UDim2.new(1, 0, 0, 16), Text = "", AutoButtonColor = false, BorderSizePixel = 0, ClipsDescendants = true }, parent)
    local st = S.border(bar, Color3.new(0, 0, 0))
    local fill = S.mk("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, bar)
    S.mk("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 190, 190)) }, fill)
    local lbl = S.mk("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 11.5, TextStrokeTransparency = 0.1, ZIndex = 3 }, bar)
    local function set(n, fire)
        val = math.clamp(math.round(n / step) * step, min, max)
        fill.Size = UDim2.fromScale((val - min) / math.max(0.0001, max - min), 1)
        local vs = step < 1 and string.format("%.2f", val) or tostring(math.round(val))
        lbl.Text = text .. ": " .. vs .. (suffix or "")
        if fire then pcall(cb, val); S.id() end
    end
    T.on(function(c) bar.BackgroundColor3 = c.bg; st.Color = Color3.new(0, 0, 0); fill.BackgroundColor3 = c.accent; lbl.TextColor3 = c.text end)
    set(def, false)
    local drag = false
    local function upd(x) set(min + (max - min) * math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1), true) end
    S.track(bar.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = true; upd(i.Position.X) end end))
    S.track(UIS.InputChanged:Connect(function(i) if drag and i.UserInputType == Enum.UserInputType.MouseMovement then upd(i.Position.X) end end))
    S.track(UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end end))
    return { set = function(v) set(v, false) end, get = function() return val end, apply = function(v) if type(v) == "number" then set(v, true) end end }
end
function UI.input(parent, labelText, placeholder)
    local wrap = S.mk("Frame", { Size = UDim2.new(1, 0, 0, labelText and 35 or 20), BackgroundTransparency = 1 }, parent)
    local ll = labelText and S.mk("TextLabel", { Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 11.5, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.25, Text = labelText }, wrap)
    local tb = S.mk("TextBox", { Position = UDim2.fromOffset(0, labelText and 15 or 0), Size = UDim2.new(1, 0, 0, 20), Font = Enum.Font.Code, TextSize = 11.5, Text = "", PlaceholderText = placeholder or "", ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0 }, wrap)
    S.mk("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, tb)
    local st = S.border(tb, T.cur.outline)
    T.on(function(c) if ll then ll.TextColor3 = c.text end; tb.BackgroundColor3 = c.bg; tb.TextColor3 = c.text; tb.PlaceholderColor3 = c.muted; st.Color = c.outline end)
    return tb
end
function UI.btn(parent, text, cb, risk)
    local b = S.mk("TextButton", { Size = UDim2.new(1, 0, 0, 20), Font = Enum.Font.Code, TextSize = 11.5, Text = text, TextStrokeTransparency = 0.2, AutoButtonColor = false, BorderSizePixel = 0 }, parent)
    local st = S.border(b, T.cur.outline)
    local function p(hov)
        b.BackgroundColor3 = hov and T.cur.main:Lerp(Color3.new(1, 1, 1), 0.06) or T.cur.bg
        b.TextColor3 = risk and T.cur.risk or T.cur.text; st.Color = T.cur.outline
    end
    T.on(function() p(false) end)
    S.track(b.MouseEnter:Connect(function() p(true) end))
    S.track(b.MouseLeave:Connect(function() p(false) end))
    S.track(b.MouseButton1Click:Connect(function() pcall(cb); S.id() end))
    return b
end
function UI.btnPair(parent, t1, cb1, t2, cb2, r2)
    local row = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1 }, parent)
    local b1, b2 = UI.btn(row, t1, cb1), UI.btn(row, t2, cb2, r2)
    b1.Size = UDim2.new(0.5, -2, 1, 0); b2.Size = UDim2.new(0.5, -2, 1, 0); b2.Position = UDim2.new(0.5, 2, 0, 0)
    return b1, b2
end
function UI.dropdown(parent, labelText, opts, def, cb)
    local list, cur = opts or {}, def
    local wrap = S.mk("Frame", { Size = UDim2.new(1, 0, 0, labelText and 35 or 20), BackgroundTransparency = 1 }, parent)
    local ll = labelText and S.mk("TextLabel", { Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 11.5, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.25, Text = labelText }, wrap)
    local box = S.mk("TextButton", { Position = UDim2.fromOffset(0, labelText and 15 or 0), Size = UDim2.new(1, 0, 0, 20), Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, wrap)
    local st = S.border(box, T.cur.outline)
    local vl = S.mk("TextLabel", { Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -22, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 11.5, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextStrokeTransparency = 0.25 }, box)
    local arr = S.mk("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 0), Size = UDim2.fromOffset(12, 20), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 11, Text = ">" }, box)
    local function paint()
        if ll then ll.TextColor3 = T.cur.text end
        box.BackgroundColor3, st.Color = T.cur.bg, T.cur.outline
        vl.Text = (cur and cur ~= "") and cur or "..."
        vl.TextColor3 = (cur and cur ~= "") and T.cur.text or T.cur.muted
        arr.TextColor3 = T.cur.muted
    end
    T.on(paint)
    S.track(box.MouseButton1Click:Connect(function()
        if S.popup and S.popup.Name == "DD_" .. tostring(box) then closePopup(); return end
        closePopup()
        local ap, as = box.AbsolutePosition, box.AbsoluteSize
        local h = math.min(math.max(1, #list) * 19, 152)
        local pop = S.mk("ScrollingFrame", {
            Name = "DD_" .. tostring(box), Position = UDim2.fromOffset(ap.X, ap.Y + as.Y + 1), Size = UDim2.fromOffset(as.X, h),
            BackgroundColor3 = T.cur.bg, BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = T.cur.accent,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 120,
        }, overlay)
        S.border(pop, T.cur.outline, 120)
        S.mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, pop)
        if #list == 0 then
            S.mk("TextLabel", { Size = UDim2.new(1, 0, 0, 19), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 11, Text = " (empty)", TextColor3 = T.cur.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 121 }, pop)
        else
            for i, it in ipairs(list) do
                local ob = S.mk("TextButton", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 19), BackgroundColor3 = (it == cur) and T.cur.main or T.cur.bg, Font = Enum.Font.Code, TextSize = 11.5, Text = " " .. it, TextColor3 = (it == cur) and T.cur.accent or T.cur.text, TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 121 }, pop)
                ob.MouseButton1Click:Connect(function() cur = it; paint(); closePopup(); pcall(cb, it); S.id() end)
            end
        end
        S.popup = pop
    end))
    return {
        set = function(v) cur = v; paint() end,
        get = function() return cur end,
        setOpts = function(o, keep) list = o or {}; if not keep and not table.find(list, cur) then cur = list[1] end; paint() end,
        apply = function(v) if table.find(list, v) then cur = v; paint(); pcall(cb, v); S.id() end end,
    }
end
function UI.colorRow(parent, labelText, getCol, setCol)
    local row = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1 }, parent)
    local ll = S.mk("TextLabel", { Size = UDim2.new(1, -34, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.25, Text = labelText }, row)
    local sw = S.mk("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(26, 12), Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, row)
    S.border(sw, Color3.new(0, 0, 0))
    local function paint() ll.TextColor3 = T.cur.text; sw.BackgroundColor3 = getCol() end
    T.on(paint)
    S.track(sw.MouseButton1Click:Connect(function()
        if S.popup and S.popup.Name == "CP_" .. labelText then closePopup(); return end
        closePopup()
        local ch, cs, cv = getCol():ToHSV()
        local ap, as = sw.AbsolutePosition, sw.AbsoluteSize
        local pop = S.mk("Frame", { Name = "CP_" .. labelText, Position = UDim2.fromOffset(math.max(8, ap.X + as.X - 156), ap.Y + as.Y + 3), Size = UDim2.fromOffset(156, 146), BackgroundColor3 = T.cur.main, BorderSizePixel = 0, ZIndex = 130 }, overlay)
        S.border(pop, T.cur.outline, 130)
        local sv = S.mk("TextButton", { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(122, 110), BackgroundColor3 = Color3.fromHSV(ch, 1, 1), Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 131 }, pop)
        S.border(sv, Color3.new(0, 0, 0), 131)
        local wOv = S.mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 132 }, sv)
        S.mk("UIGradient", { Transparency = NumberSequence.new(0, 1) }, wOv)
        local bOv = S.mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 133 }, sv)
        S.mk("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }, bOv)
        local curDot = S.mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(cs, 1 - cv), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 134 }, sv)
        S.border(curDot, Color3.new(0, 0, 0), 134)
        local hb = S.mk("TextButton", { Position = UDim2.fromOffset(134, 6), Size = UDim2.fromOffset(16, 110), BackgroundColor3 = Color3.new(1, 1, 1), Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 131 }, pop)
        S.border(hb, Color3.new(0, 0, 0), 131)
        S.mk("UIGradient", { Rotation = 90, Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)), ColorSequenceKeypoint.new(0.17, Color3.fromHSV(0.17, 1, 1)),
            ColorSequenceKeypoint.new(0.33, Color3.fromHSV(0.33, 1, 1)), ColorSequenceKeypoint.new(0.5, Color3.fromHSV(0.5, 1, 1)),
            ColorSequenceKeypoint.new(0.67, Color3.fromHSV(0.67, 1, 1)), ColorSequenceKeypoint.new(0.83, Color3.fromHSV(0.83, 1, 1)),
            ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)),
        }) }, hb)
        local hBar = S.mk("Frame", { Position = UDim2.new(0, -1, ch, -1), Size = UDim2.new(1, 2, 0, 2), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 132 }, hb)
        local hx = S.mk("TextBox", { Position = UDim2.fromOffset(6, 121), Size = UDim2.fromOffset(144, 19), BackgroundColor3 = T.cur.bg, Font = Enum.Font.Code, TextSize = 11, TextColor3 = T.cur.text, Text = S.cToHex(getCol()), ClearTextOnFocus = false, BorderSizePixel = 0, ZIndex = 131 }, pop)
        S.border(hx, T.cur.outline, 131)
        local function apply()
            local c = Color3.fromHSV(ch, cs, cv)
            sv.BackgroundColor3 = Color3.fromHSV(ch, 1, 1)
            curDot.Position = UDim2.fromScale(cs, 1 - cv)
            hBar.Position = UDim2.new(0, -1, ch, -1)
            hx.Text = S.cToHex(c); sw.BackgroundColor3 = c
            setCol(c)
        end
        local dSV, dH = false, false
        sv.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dSV = true; cs = math.clamp((i.Position.X - sv.AbsolutePosition.X) / sv.AbsoluteSize.X, 0, 1); cv = 1 - math.clamp((i.Position.Y - sv.AbsolutePosition.Y) / sv.AbsoluteSize.Y, 0, 1); apply() end end)
        hb.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dH = true; ch = math.clamp((i.Position.Y - hb.AbsolutePosition.Y) / hb.AbsoluteSize.Y, 0, 1); apply() end end)
        local c1 = UIS.InputChanged:Connect(function(i)
            if i.UserInputType ~= Enum.UserInputType.MouseMovement then return end
            if dSV then cs = math.clamp((i.Position.X - sv.AbsolutePosition.X) / sv.AbsoluteSize.X, 0, 1); cv = 1 - math.clamp((i.Position.Y - sv.AbsolutePosition.Y) / sv.AbsoluteSize.Y, 0, 1); apply()
            elseif dH then ch = math.clamp((i.Position.Y - hb.AbsolutePosition.Y) / hb.AbsoluteSize.Y, 0, 1); apply() end
        end)
        local c2 = UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dSV, dH = false, false end end)
        hx.FocusLost:Connect(function() local c = S.hexToC(hx.Text); if c then ch, cs, cv = c:ToHSV(); apply() end end)
        pop.Destroying:Connect(function() c1:Disconnect(); c2:Disconnect() end)
        S.popup = pop
    end))
    return paint
end
function UI.optColor(id, parent, labelText, getCol, setCol)
    local paint = UI.colorRow(parent, labelText, getCol, setCol)
    OPT[id] = {
        get = function() return S.cToArr(getCol()) end,
        apply = function(a) local c = S.arrToC(a); if c then setCol(c); paint() end end,
    }
end

local skinUI = {}
do
    local L, Rt = UI.cols(pages.skins)
    local pvBox = UI.box(L, "Preview (Client Only)")
    local vpWrap = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 195), BorderSizePixel = 0, ClipsDescendants = true }, pvBox)
    local vpSt = S.border(vpWrap, T.cur.outline)
    local vp = S.mk("ViewportFrame", { Size = UDim2.new(1, 0, 1, -16), BackgroundTransparency = 1, Ambient = Color3.fromRGB(185, 192, 210), LightColor = Color3.fromRGB(255, 252, 248), LightDirection = Vector3.new(-1, -1.2, -1) }, vpWrap)
    local vpWorld = S.mk("WorldModel", {}, vp)
    local vpCam = S.mk("Camera", { FieldOfView = 35 }, vp); vp.CurrentCamera = vpCam
    local vpNone = S.mk("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 11, Text = "no 3d preview", Visible = false }, vpWrap)
    local vpHint = S.mk("TextLabel", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, -2), Size = UDim2.new(1, -12, 0, 13), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 10, Text = "drag rotate | scroll zoom", TextXAlignment = Enum.TextXAlignment.Left }, vpWrap)
    T.on(function(c) vpWrap.BackgroundColor3 = c.bg; vpSt.Color = c.outline; vpNone.TextColor3 = c.muted; vpHint.TextColor3 = c.muted end)
    S.track(vpWrap.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then R.pv.drag, R.pv.lx, R.pv.ly = true, i.Position.X, i.Position.Y end end))
    S.track(vpWrap.InputChanged:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseWheel then
            R.pv.zoom = math.clamp(R.pv.zoom - i.Position.Z * 0.12, 0.45, 2.2)
        end
    end))
    S.track(UIS.InputChanged:Connect(function(i)
        if R.pv.drag and i.UserInputType == Enum.UserInputType.MouseMovement then
            R.pv.yaw -= (i.Position.X - R.pv.lx) * 0.012
            R.pv.pitch = math.clamp(R.pv.pitch + (i.Position.Y - R.pv.ly) * 0.01, -1.1, 1.1)
            R.pv.lx, R.pv.ly = i.Position.X, i.Position.Y
        end
    end))
    S.track(UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then R.pv.drag = false end end))

    local wInfo = UI.label(pvBox, "", true)
    local wBox = UI.box(L, "Weapon & Actions")
    local wNames = {}; for _, w in ipairs(R.weapons) do table.insert(wNames, w.name) end
    local function curW() return R.weapons[R.selW] or R.weapons[1] end

    local wDrop, invTog, rebuildPV, renderList
    wDrop = UI.dropdown(wBox, "Weapon", wNames, wNames[1], function(nm)
        for i, w in ipairs(R.weapons) do if w.name == nm then R.selW = i; break end end
        skinUI.refresh()
    end)
    UI.btnPair(wBox, "< Prev", function() R.selW = ((R.selW - 2) % #R.weapons) + 1; wDrop.set(curW().name); skinUI.refresh() end,
               "Next >", function() R.selW = (R.selW % #R.weapons) + 1; wDrop.set(curW().name); skinUI.refresh() end)
    invTog = UI.toggle(wBox, "Invert Wrap", false, function(v) R.setAttr(R.attr("inv", curW().key), v); rebuildPV() end)
    UI.btnPair(wBox, "Detect Equipped", function()
        local aw = R.activeGun()
        if not aw and R.mods.LO and type(R.mods.LO.equipped) == "function" then
            local ok, eq = S.safe(R.mods.LO.equipped, LP); if ok and type(eq) == "string" then aw = eq end
        end
        if aw then for i, w in ipairs(R.weapons) do if w.key == aw then R.selW = i; wDrop.set(w.name); skinUI.refresh(); notify("selected " .. w.name); return end end end
        notify("no active weapon (in lobby?)")
    end, "Wrap -> All", function()
        local w = curW(); local cw = R.custom[w.key]
        local wk = LP:GetAttribute(R.attr("wrap", w.key)) or "Default"
        local inv = LP:GetAttribute(R.attr("inv", w.key)) == true
        for _, it in ipairs(R.weapons) do
            if cw then R.custom[it.key] = cw; R.setAttr(R.attr("wrap", it.key), "Default")
            else R.custom[it.key] = nil; R.setAttr(R.attr("wrap", it.key), wk); R.setAttr(R.attr("inv", it.key), inv) end
        end
        if not cw then local _, g = R.activeGun(); if g then R.restoreModel(g) end end
        R.applyLiveCustom(true); notify("applied wrap to all weapons")
    end)
    local function randomize(w)
        local sl = R.skinsByW[w.key] or {}
        if #sl > 1 then R.setAttr(R.attr("skin", w.key), sl[math.random(#sl)].key) end
        local n = math.random(#R.wraps + #CUSTOM_WRAPS)
        if n <= #R.wraps then
            R.custom[w.key] = nil; R.setAttr(R.attr("wrap", w.key), R.wraps[n].key)
        else
            R.custom[w.key] = CUSTOM_WRAPS[n - #R.wraps]; R.setAttr(R.attr("wrap", w.key), "Default")
        end
        if #R.charms > 1 then R.setAttr(R.attr("charm", w.key), R.charms[math.random(#R.charms)].key) end
    end
    local function syncLive()
        local aw, g = R.activeGun()
        if g then R.restoreModel(g) end
        if aw then R.hotSwap(aw) end
        R.applyLiveCustom(true)
    end
    UI.btnPair(wBox, "Random Weapon", function()
        randomize(curW()); syncLive(); skinUI.refresh(); notify("randomized " .. curW().name)
    end, "Random All", function()
        for _, it in ipairs(R.weapons) do randomize(it) end
        syncLive(); skinUI.refresh(); notify("randomized all weapons")
    end)
    UI.btn(wBox, "Charm -> All", function()
        local ch = LP:GetAttribute(R.attr("charm", curW().key))
        for _, it in ipairs(R.weapons) do R.setAttr(R.attr("charm", it.key), ch) end
        local aw = R.activeGun(); if aw then R.hotSwap(aw) end
        notify("applied charm to all weapons")
    end)
    local followTog = opt("followEq", UI.toggle(wBox, "Follow Equipped", false, function() end))
    R.onEquip = function()
        local aw = R.activeGun()
        if not followTog.get() or not aw or aw == curW().key then return end
        for i, w in ipairs(R.weapons) do
            if w.key == aw then R.selW = i; wDrop.set(w.name); skinUI.refresh(); break end
        end
    end
    UI.btnPair(wBox, "Reset Weapon", function()
        local w = curW(); R.custom[w.key] = nil
        local aw, g = R.activeGun(); if aw == w.key and g then R.restoreModel(g) end
        for _, k in ipairs({ "skin", "wrap", "inv", "charm" }) do R.restoreAttr(R.attr(k, w.key)) end
        R.hotSwap(w.key); skinUI.refresh(); notify("reset " .. w.name)
    end, "Reset All", function()
        table.clear(R.custom)
        local aw, g = R.activeGun(); if g then R.restoreModel(g) end
        for k in pairs(table.clone(R.origAttrs)) do R.restoreAttr(k) end
        if aw then R.hotSwap(aw) end
        skinUI.refresh(); notify("restored all cosmetics")
    end, true)

    local subTabs, selSub = UI.tabBox(Rt, { "Skins", "Wraps", "Custom", "Charms", "Editor" })
    local listFrame = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 444), BackgroundTransparency = 1 }, subTabs.Skins)
    local sInput = UI.input(listFrame, nil, "name or rarity | rmb = favorite")
    local scroll = S.mk("ScrollingFrame", { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 1, -26), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, listFrame)
    S.mk("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
    T.on(function(c) scroll.ScrollBarImageColor3 = c.accent end)
    S.track(sInput:GetPropertyChangedSignal("Text"):Connect(function() R.search = sInput.Text:lower(); renderList() end))

    for _, sn in ipairs({ "Skins", "Wraps", "Custom", "Charms" }) do
        S.track(subTabs[sn]:GetPropertyChangedSignal("Visible"):Connect(function()
            if subTabs[sn].Visible then R.sub = sn; listFrame.Parent = subTabs[sn]; renderList() end
        end))
    end
    local _ = selSub

    do
        local E = subTabs.Editor
        local function edChanged()
            local now = os.clock()
            if R.pv.cw == EDITOR and R.pv.model then R.paintCustom(R.pv.model, EDITOR, now) end
            local wk, g = R.activeGun()
            if wk and g and R.custom[wk] == EDITOR then R.paintCustom(g, EDITOR, now) end
        end
        UI.optColor("edC1", E, "Wrap Primary", function() return EDITOR.c1 end, function(c) EDITOR.c1 = c; edChanged() end)
        UI.optColor("edC2", E, "Wrap Secondary", function() return EDITOR.c2 end, function(c) EDITOR.c2 = c; edChanged() end)
        UI.optColor("edC3", E, "Wrap Accent", function() return EDITOR.c3 end, function(c) EDITOR.c3 = c; edChanged() end)
        local matDD = opt("edMat", UI.dropdown(E, "Material", WRAP_MATS, EDITOR.mat.Name, function(v) EDITOR.mat = Enum.Material[v]; edChanged() end))
        local patDD = opt("edPat", UI.dropdown(E, "Pattern", VAR_NAMES, "None", function(v) EDITOR.variant = (v ~= "None") and v or nil; edChanged() end))
        local refS = opt("edRef", UI.slider(E, "Reflectance", 0, 1, 0.05, EDITOR.ref, "", function(v) EDITOR.ref = v; edChanged() end))
        local animDD = opt("edAnim", UI.dropdown(E, "Animation", { "None", "RGB", "Wave", "Pulse", "Shift" }, "None", function(v) EDITOR.anim = (v ~= "None") and v:lower() or nil; edChanged() end))
        local spdS = opt("edSpeed", UI.slider(E, "Anim Speed", 0.25, 4, 0.25, EDITOR.speed, "x", function(v) EDITOR.speed = v end))
        UI.btn(E, "Apply to weapon", function()
            local w = curW()
            R.custom[w.key] = EDITOR; R.setAttr(R.attr("wrap", w.key), "Default")
            R.applyLiveCustom(true); skinUI.refresh(); notify(w.name .. " wrap: editor")
        end)

        local function userNames()
            local o = {}
            for _, cw in ipairs(CUSTOM_WRAPS) do if cw.user then table.insert(o, cw.name) end end
            return o
        end
        local nameIn = UI.input(E, "Save as", "wrap name")
        local savedDD
        UI.btn(E, "Save wrap", function()
            local nm = FS.cleanName(nameIn.Text); if nm == "" then notify("enter a wrap name"); return end
            local d = wrapToData(EDITOR)
            local ok, js = pcall(Http.JSONEncode, Http, d); if not ok then return end
            FS.write(FS.wrapDir .. "/" .. nm .. ".json", js)
            local id = "user:" .. nm
            local fresh = wrapFromData(id, nm, d); fresh.user = true
            local old = CW_BY_ID[id]
            if old then
                for k, v in pairs(fresh) do old[k] = v end
                old.anim, old.variant = fresh.anim, fresh.variant
            else
                table.insert(CUSTOM_WRAPS, fresh); CW_BY_ID[id] = fresh
            end
            nameIn.Text = ""; savedDD.setOpts(userNames(), true); savedDD.set(nm)
            R.applyLiveCustom(false); skinUI.refresh(); notify("saved wrap: " .. nm)
        end)
        savedDD = UI.dropdown(E, "Saved wraps", userNames(), nil, function() end)
        UI.btnPair(E, "Load to editor", function()
            local cw = CW_BY_ID["user:" .. tostring(savedDD.get())]; if not cw then return end
            local d = wrapToData(cw)
            OPT.edC1.apply(d.c1); OPT.edC2.apply(d.c2); OPT.edC3.apply(d.c3)
            matDD.apply(d.mat); patDD.apply(d.variant or "None"); refS.apply(d.ref); spdS.apply(d.speed); animDD.apply(WRAP_ANIMS[d.anim] or "None")
            notify("editor loaded: " .. cw.name)
        end, "Delete", function()
            local nm = savedDD.get(); local id = "user:" .. tostring(nm); local cw = CW_BY_ID[id]; if not cw then return end
            FS.del(FS.wrapDir .. "/" .. nm .. ".json"); CW_BY_ID[id] = nil
            local i = table.find(CUSTOM_WRAPS, cw); if i then table.remove(CUSTOM_WRAPS, i) end
            for wk, v in pairs(R.custom) do if v == cw then R.custom[wk] = nil end end
            local _, g = R.activeGun(); if g then R.restoreModel(g) end
            R.applyLiveCustom(true); savedDD.setOpts(userNames()); skinUI.refresh(); notify("deleted wrap: " .. nm)
        end, true)
    end

    local PV_SKIP = {
        camerabone = true, campart = true, humanoidrootpart = true, aimpart = true, muzzle = true,
        hitbox = true, aura = true, rightupperarm = true, leftupperarm = true, sleever = true, sleevel = true,
        bullet = true, shell = true, casing = true, tracer = true, fakecamera = true,
    }
    local function visibleBounds(model)
        local parts, allParts, biggest, maxVol = {}, {}, nil, 0
        for _, d in ipairs(model:GetDescendants()) do
            if d:IsA("BasePart") and d.Size.Magnitude > 0.001 then
                table.insert(allParts, d)
                local nl = d.Name:lower()
                if d.Transparency < 0.98 and d:GetAttribute("VMAuthoredTransparency") ~= 1 and not PV_SKIP[nl] and not d:FindFirstAncestor("Charm") then
                    table.insert(parts, d)
                    local vol = d.Size.X * d.Size.Y * d.Size.Z
                    if vol > maxVol then maxVol, biggest = vol, d end
                end
            end
        end
        if #parts == 0 then parts = allParts end
        if #parts == 0 then return Vector3.zero, Vector3.one end
        local anchorPos = biggest and biggest.Position or parts[1].Position
        local maxReach = biggest and math.max(4, biggest.Size.Magnitude * 3.5) or math.huge
        local mnX, mnY, mnZ = math.huge, math.huge, math.huge
        local mxX, mxY, mxZ = -math.huge, -math.huge, -math.huge
        local used = 0
        for _, p in ipairs(parts) do
            local vol = p.Size.X * p.Size.Y * p.Size.Z
            local isOutlier = biggest and p ~= biggest and (p.Position - anchorPos).Magnitude > maxReach and vol < maxVol * 0.12
            if not isOutlier then
                local cf, h = p.CFrame, p.Size * 0.5
                local rx, uy, lz = cf.RightVector, cf.UpVector, cf.LookVector
                local ex = math.abs(rx.X) * h.X + math.abs(uy.X) * h.Y + math.abs(lz.X) * h.Z
                local ey = math.abs(rx.Y) * h.X + math.abs(uy.Y) * h.Y + math.abs(lz.Y) * h.Z
                local ez = math.abs(rx.Z) * h.X + math.abs(uy.Z) * h.Y + math.abs(lz.Z) * h.Z
                local pos = cf.Position
                if pos.X - ex < mnX then mnX = pos.X - ex end
                if pos.Y - ey < mnY then mnY = pos.Y - ey end
                if pos.Z - ez < mnZ then mnZ = pos.Z - ez end
                if pos.X + ex > mxX then mxX = pos.X + ex end
                if pos.Y + ey > mxY then mxY = pos.Y + ey end
                if pos.Z + ez > mxZ then mxZ = pos.Z + ez end
                used += 1
            end
        end
        if used == 0 then return anchorPos, (biggest and biggest.Size) or Vector3.one end
        return Vector3.new((mnX + mxX) * 0.5, (mnY + mxY) * 0.5, (mnZ + mxZ) * 0.5),
               Vector3.new(math.max(0.05, mxX - mnX), math.max(0.05, mxY - mnY), math.max(0.05, mxZ - mnZ))
    end

    rebuildPV = function()
        if R.pv.model then
            if R.mods.WA and R.mods.WA.Clear then S.safe(R.mods.WA.Clear, R.pv.model) end
            R.pv.model:Destroy(); R.pv.model = nil
        end
        R.pv.cw = nil
        local w = curW(); local sk = LP:GetAttribute(R.attr("skin", w.key))
        local tmpl = nil
        if R.mods.WT and type(R.mods.WT.of) == "function" then local ok, t = S.safe(R.mods.WT.of, w.key, sk); if ok and t then tmpl = t end end
        if not tmpl and sk and R.folders.WS then local wf = R.folders.WS:FindFirstChild(w.key); tmpl = wf and wf:FindFirstChild(sk) end
        if not tmpl and R.folders.VM then tmpl = R.folders.VM:FindFirstChild(w.vm) or R.folders.VM:FindFirstChild(w.key) end
        if not tmpl or not tmpl:IsA("Model") then vpNone.Visible = true; return end
        vpNone.Visible = false
        local okC, cl = pcall(tmpl.Clone, tmpl); if not okC or not cl then vpNone.Visible = true; return end
        for _, d in ipairs(cl:GetDescendants()) do
            if d:IsA("BasePart") then
                d.Anchored, d.CanCollide, d.LocalTransparencyModifier = true, false, 0
            elseif d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("Humanoid") or d:IsA("Animator")
                or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail")
                or d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
                d:Destroy()
            end
        end
        cl.Parent = vpWorld
        local cw = R.custom[w.key]
        if cw then R.pv.cw = cw; R.paintCustom(cl, cw, os.clock())
        else
            local wk = LP:GetAttribute(R.attr("wrap", w.key)); local inv = LP:GetAttribute(R.attr("inv", w.key)) == true
            if type(wk) == "string" and wk ~= "" and wk ~= "Default" and R.mods.WA and R.mods.WA.Apply then
                S.safe(R.mods.WA.Apply, cl, inv and (wk .. "!inv") or wk, false)
            end
        end
        if Stud.on then Stud.model(cl, true) end
        local ctr, sz = visibleBounds(cl)
        cl:PivotTo(cl:GetPivot() - ctr)
        local ctr2, sz2 = visibleBounds(cl)
        R.pv.model, R.pv.target, R.pv.size, R.pv.zoom = cl, ctr2, sz2, 1
        R.pv.yaw = (sz2.Z > sz2.X) and math.rad(68) or math.rad(22)
        R.pv.pitch = math.rad(10)
    end

    renderList = function()
        S.id()
        for _, ch in ipairs(scroll:GetChildren()) do if ch:IsA("GuiObject") then ch:Destroy() end end
        local w, q = curW(), R.search
        local cSk, cWr, cCh, cCW = LP:GetAttribute(R.attr("skin", w.key)), LP:GetAttribute(R.attr("wrap", w.key)) or "Default", LP:GetAttribute(R.attr("charm", w.key)), R.custom[w.key]
        local function hit(it)
            return q == "" or it.name:lower():find(q, 1, true) or (type(it.rarity) == "string" and it.rarity:lower():find(q, 1, true))
        end
        local function row(ord, name, tag, rc, c1, c2, act, click, fk)
            local fav = fk ~= nil and R.favs[fk] == true
            if fav then name = "* " .. name end
            local b = S.mk("TextButton", { LayoutOrder = (fav or not fk) and ord or ord + 1000, Size = UDim2.new(1, -2, 0, 22), BackgroundColor3 = act and T.cur.main or T.cur.bg, Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, scroll)
            S.border(b, act and T.cur.accent or T.cur.outline)
            local sw = S.mk("Frame", { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = c1 or rc, BorderSizePixel = 0 }, b)
            S.border(sw, Color3.new(0, 0, 0))
            if c2 then sw.BackgroundColor3 = Color3.new(1, 1, 1); S.mk("UIGradient", { Rotation = 45, Color = ColorSequence.new(c1, c2) }, sw) end
            S.mk("TextLabel", { Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -92, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 11.5, TextColor3 = act and T.cur.accent or T.cur.text, TextStrokeTransparency = 0.25, Text = name, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, b)
            S.mk("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 0), Size = UDim2.fromOffset(64, 22), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 10, TextColor3 = rc, TextStrokeTransparency = 0.25, Text = tag, TextXAlignment = Enum.TextXAlignment.Right }, b)
            b.MouseButton1Click:Connect(function() click(); S.id() end)
            if fk then b.MouseButton2Click:Connect(function() R.toggleFav(fk); renderList() end) end
        end
        local i = 0
        if R.sub == "Skins" then
            for _, it in ipairs(R.skinsByW[w.key] or {}) do
                if hit(it) then
                    i += 1; local rc = RARITY[it.rarity] or RARITY.Rare
                    row(i, it.name, it.rarity, rc, rc, nil, cSk == it.key or (it.key == nil and cSk == ""), function()
                        R.setAttr(R.attr("skin", w.key), it.key); R.hotSwap(w.key); R.applyLiveCustom(true); skinUI.refresh(); notify(w.name .. " skin: " .. it.name)
                    end, it.key and ("s:" .. w.key .. ":" .. it.key))
                end
            end
        elseif R.sub == "Wraps" then
            for _, it in ipairs(R.wraps) do
                if hit(it) then
                    i += 1; local rc = RARITY[it.rarity] or RARITY.Rare
                    row(i, it.name, it.rarity, rc, it.c1, it.c2, (cCW == nil and cWr == it.key), function()
                        R.custom[w.key] = nil; local aw, g = R.activeGun(); if aw == w.key and g then R.restoreModel(g) end
                        R.setAttr(R.attr("wrap", w.key), it.key); skinUI.refresh(); notify(w.name .. " wrap: " .. it.name)
                    end, it.key ~= "Default" and ("w:" .. it.key) or nil)
                end
            end
        elseif R.sub == "Custom" then
            for _, cw in ipairs(CUSTOM_WRAPS) do
                if q == "" or cw.name:lower():find(q, 1, true) then
                    i += 1
                    row(i, cw.name, cw.user and "Saved" or (cw.variant and "Pattern" or (cw.anim and "Anim" or "Finish")), RARITY.Custom, cw.c1, cw.c3, (cCW and cCW.id == cw.id), function()
                        R.custom[w.key] = cw; R.setAttr(R.attr("wrap", w.key), "Default"); R.applyLiveCustom(true); skinUI.refresh(); notify(w.name .. " wrap: " .. cw.name)
                    end, "c:" .. cw.id)
                end
            end
        else
            for _, it in ipairs(R.charms) do
                if hit(it) then
                    i += 1; local rc = RARITY[it.rarity] or RARITY.Rare
                    row(i, it.name, it.rarity, rc, rc, nil, cCh == it.key or (it.key == nil and cCh == ""), function()
                        R.setAttr(R.attr("charm", w.key), it.key); R.hotSwap(w.key); skinUI.refresh(); notify(w.name .. " charm: " .. it.name)
                    end, it.key and ("h:" .. it.key))
                end
            end
        end
    end
    skinUI.refresh = function()
        local w = curW()
        local sk = LP:GetAttribute(R.attr("skin", w.key)) or "Default"
        local wr = (R.custom[w.key] and R.custom[w.key].name) or LP:GetAttribute(R.attr("wrap", w.key)) or "Default"
        wInfo.Text = string.format("%s | %s | %s", w.name, sk, wr)
        invTog.set(LP:GetAttribute(R.attr("inv", w.key)) == true)
        rebuildPV(); renderList()
    end
    T.on(function() if renderList then renderList() end end)
    skinUI.refresh()
end

local modUI = {}
do
    local L, Rt = UI.cols(pages.visuals)
    local aBox = UI.box(L, "Atmosphere")
    modUI.lightOn = UI.toggle(aBox, "Custom Lighting", false, function(v) M.lightOn = v; M.applyLight() end, { id = "lighting", name = "lighting", mode = "Toggle" })
    modUI.lightPreset = UI.dropdown(aBox, "Lighting preset", LIGHT_ORDER, "Default", function(v) M.lightPreset = v; if M.lightOn then M.applyLight() end end)
    modUI.clock = UI.slider(aBox, "Time of Day", 0, 24, 0.5, M.clockTime, "h", function(v) M.clockTime = v; if M.lightOn then Lighting.ClockTime = v end end)
    opt("noFog", UI.toggle(aBox, "No Fog", false, function(v) M.applyNoFog(v) end, { id = "nofog", name = "no fog", mode = "Toggle" }))
    opt("dayCycle", UI.slider(aBox, "Time Flow", 0, 24, 1, 0, " h/min", function(v) M.cycle = v end))

    local gBox = UI.box(L, "Color Grading")
    opt("gradeOn", UI.toggle(gBox, "Enable Grading", false, function(v) M.gradeOn = v; M.applyGrade() end, { id = "grade", name = "grading", mode = "Toggle" }))
    opt("gradeSat", UI.slider(gBox, "Saturation", -1, 1, 0.05, 0, "", function(v) M.gradeSat = v; M.applyGrade() end))
    opt("gradeCon", UI.slider(gBox, "Contrast", -1, 1, 0.05, 0, "", function(v) M.gradeCon = v; M.applyGrade() end))
    opt("gradeBri", UI.slider(gBox, "Brightness", -0.5, 0.5, 0.05, 0, "", function(v) M.gradeBri = v; M.applyGrade() end))
    UI.optColor("gradeTint", gBox, "Grade Tint", function() return M.gradeTint end, function(c) M.gradeTint = c; M.applyGrade() end)

    local pBox = UI.box(L, "Performance")
    modUI.lowGfx = UI.toggle(pBox, "FPS Boost (Low GFX)", false, function(v) M.applyLowGfx(v) end, { id = "lowgfx", name = "low gfx", mode = "Toggle" })
    opt("noFx", UI.toggle(pBox, "No Bloom / SunRays / DoF", false, function(v) M.applyNoFx(v) end))
    modUI.fpsCap = UI.slider(pBox, "FPS Cap", 60, 500, 10, M.fpsCap, "", function(v) M.fpsCap = v; if type(setfpscap) == "function" then pcall(setfpscap, v) end end)
    UI.label(pBox, "skips viewmodels & characters", true)

    local xBox = UI.box(Rt, "Graphics")
    opt("gfxOn", UI.toggle(xBox, "Enhanced Graphics", false, function(v) Gfx.on = v; Gfx.apply() end, { id = "gfx", name = "graphics", mode = "Toggle" }))
    UI.dropdown(xBox, "Look", Gfx.order, nil, function(v)
        local look = Gfx.looks[v]; if not look then return end
        for id, val in pairs(look) do if OPT[id] then OPT[id].apply(val) end end
        if look.light then
            M.lightPreset, M.lightOn = look.light, true
            modUI.lightPreset.set(look.light); modUI.lightOn.set(true); M.applyLight()
        end
        OPT.gfxOn.apply(true)
    end)
    for _, s in ipairs({ { "gfxBloom", "Bloom", "bloom" }, { "gfxRays", "Sun Rays", "rays" }, { "gfxHaze", "Haze", "haze" }, { "gfxClouds", "Clouds", "clouds" }, { "gfxDof", "Depth of Field", "dof" }, { "gfxMblur", "Motion Blur", "mblur" }, { "gfxVig", "Vignette", "vig" }, { "gfxGrain", "Film Grain", "grain" } }) do
        opt(s[1], UI.slider(xBox, s[2], 0, 100, 5, Gfx[s[3]], "%", function(v) Gfx[s[3]] = v; Gfx.apply() end))
    end
    opt("gfxBars", UI.toggle(xBox, "Cinematic Bars", false, function(v) Gfx.bars = v; Gfx.apply() end))
    opt("gfxFuture", UI.toggle(xBox, "Future Lighting", false, function(v) Gfx.future = v; Gfx.apply() end))

    local cBox = UI.box(Rt, "Camera")
    modUI.fovOn = UI.toggle(cBox, "Custom FOV", false, function(v)
        M.fovOn = v
        if R.mods.GM then R.mods.GM.userFOV = v and M.fovVal or M.origFOV end
        if not v and Workspace.CurrentCamera then Workspace.CurrentCamera.FieldOfView = M.origFOV end
    end, { id = "fov", name = "custom fov", mode = "Always" })
    modUI.fovVal = UI.slider(cBox, "Field of View", 60, 120, 1, M.fovVal, "°", function(v) M.fovVal = v; if M.fovOn and R.mods.GM then R.mods.GM.userFOV = v end end)
    modUI.zoomOn = UI.toggle(cBox, "Smooth Zoom", true, function(v) M.zoomOn = v end, { id = "zoom", name = "smooth zoom", key = Enum.KeyCode.C, mode = "Hold" })
    modUI.zoomFov = UI.slider(cBox, "Zoom FOV", 15, 80, 1, M.zoomFov, "°", function(v) M.zoomFov = v end)
    opt("zoomSpeed", UI.slider(cBox, "Zoom Speed", 2, 30, 1, M.zoomSpeed, "", function(v) M.zoomSpeed = v end))

    local vBox = UI.box(Rt, "Viewmodel Offset")
    modUI.vmOn = UI.toggle(vBox, "Enable Offset", false, function(v) M.vmOn = v end, { id = "vmoff", name = "vm offset", mode = "Toggle" })
    modUI.vmX = UI.slider(vBox, "Offset X", -1.5, 1.5, 0.05, 0, "", function(v) M.vmX = v end)
    modUI.vmY = UI.slider(vBox, "Offset Y", -1.5, 1.5, 0.05, 0, "", function(v) M.vmY = v end)
    modUI.vmZ = UI.slider(vBox, "Offset Z", -1.5, 1.5, 0.05, 0, "", function(v) M.vmZ = v end)
    local rollS = opt("vmRoll", UI.slider(vBox, "Tilt", -45, 45, 1, 0, "°", function(v) M.vmRoll = v end))
    UI.btn(vBox, "Reset Offset", function() M.vmX, M.vmY, M.vmZ, M.vmRoll = 0, 0, 0, 0; modUI.vmX.set(0); modUI.vmY.set(0); modUI.vmZ.set(0); rollS.set(0) end)
end

do
    local L, Rt = UI.cols(pages.crosshair)
    local pBox = UI.box(L, "Live Preview")
    local area = S.mk("Frame", { Size = UDim2.new(1, 0, 0, 190), BorderSizePixel = 0 }, pBox)
    local aSt = S.border(area, T.cur.outline)
    xhPrevRoot = S.mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(64, 64), BackgroundTransparency = 1 }, area)
    xhPrev = mkXH(xhPrevRoot)
    T.on(function(c) area.BackgroundColor3 = c.bg; aSt.Color = c.outline end)

    local cBox = UI.box(Rt, "Crosshair")
    modUI.xhOn = UI.toggle(cBox, "Enable Crosshair", false, function(v) M.xhOn = v; syncXH() end, { id = "crosshair", name = "crosshair", mode = "Toggle" })
    modUI.xhHide = UI.toggle(cBox, "Hide Default Crosshair", true, function(v) M.xhHideGame = v; syncXH() end)
    modUI.xhStyle = UI.dropdown(cBox, "Style", { "Cross", "T", "Dot", "Ring" }, "Cross", function(v) M.xhStyle = v; syncXH() end)
    modUI.xhSize = UI.slider(cBox, "Size", 2, 24, 1, M.xhSize, "px", function(v) M.xhSize = v; syncXH() end)
    modUI.xhThick = UI.slider(cBox, "Thickness", 1, 6, 1, M.xhThick, "px", function(v) M.xhThick = v; syncXH() end)
    modUI.xhGap = UI.slider(cBox, "Gap", 0, 18, 1, M.xhGap, "px", function(v) M.xhGap = v; syncXH() end)
    modUI.xhColPaint = UI.colorRow(cBox, "Crosshair Color", function() return M.xhColor end, function(c) M.xhColor = c; syncXH() end)

    local xBox = UI.box(L, "Extras")
    opt("xhOutline", UI.toggle(xBox, "Outline", true, function(v) M.xhOutline = v; syncXH() end))
    opt("xhDot", UI.toggle(xBox, "Center Dot", false, function(v) M.xhDot = v; syncXH() end))
    opt("xhRgb", UI.toggle(xBox, "Rainbow Color", false, function(v) M.xhRgb = v; syncXH() end))
    opt("xhDotSize", UI.slider(xBox, "Dot Size", 1, 10, 1, M.xhDotSize, "px", function(v) M.xhDotSize = v; syncXH() end))
    opt("xhAlpha", UI.slider(xBox, "Opacity", 10, 100, 5, M.xhAlpha, "%", function(v) M.xhAlpha = v; syncXH() end))
    opt("xhRot", UI.slider(xBox, "Rotation", 0, 90, 5, M.xhRot, "°", function(v) M.xhRot = v; syncXH() end))
    opt("xhSpin", UI.slider(xBox, "Spin Speed", -360, 360, 15, M.xhSpin, "°/s", function(v) M.xhSpin = v; syncXH() end))
    syncXH()
end

do
    local L, Rt = UI.cols(pages.game)
    local function studChanged()
        R.liveExtras()
        if R.pv.model then Stud.model(R.pv.model, Stud.on) end
    end
    local sBox = UI.box(L, "Studs")
    opt("studOn", UI.toggle(sBox, "Stud Weapons", false, function(v) Stud.on = v; studChanged() end, { id = "studs", name = "studs", mode = "Toggle" }))
    opt("studArms", UI.toggle(sBox, "Stud Arms", false, function(v) Stud.arms = v; studChanged() end))
    opt("studWorld", UI.toggle(sBox, "Stud World", false, function(v) Stud.setWorld(v) end))
    opt("studSize", UI.slider(sBox, "Stud Size", 0.1, 1, 0.05, Stud.size, "", function(v) Stud.size = v; studChanged() end))
    opt("studAlpha", UI.slider(sBox, "Strength", 10, 100, 5, Stud.alpha, "%", function(v) Stud.alpha = v; studChanged() end))
    UI.label(sBox, "world studs show on parts and meshes only", true)

    local aBox = UI.box(L, "Arms")
    opt("armsOn", UI.toggle(aBox, "Custom Arms", false, function(v) Arms.on = v; Arms.apply() end, { id = "arms", name = "arms", mode = "Toggle" }))
    UI.optColor("armsColor", aBox, "Arm Color", function() return Arms.color end, function(c) Arms.color = c; Arms.apply() end)
    local armMats = table.clone(WRAP_MATS); table.insert(armMats, 1, "Original")
    opt("armsMat", UI.dropdown(aBox, "Material", armMats, "Original", function(v) Arms.mat = v; Arms.apply() end))
    opt("armsAlpha", UI.slider(aBox, "Transparency", 0, 100, 5, 0, "%", function(v) Arms.alpha = v; Arms.apply() end))
    opt("armsBare", UI.toggle(aBox, "Hide Sleeve Texture", false, function(v) Arms.bare = v; Arms.apply() end))
    local nBox = UI.box(Rt, "Sounds")
    for _, sl in ipairs({ { "hit", "Hit Sound" }, { "headshot", "Headshot Sound" }, { "kill", "Kill Sound" } }) do
        opt("snd_" .. sl[1], UI.dropdown(nBox, sl[2], Fx.names, "Default", function(v) Fx.pick[sl[1]] = v; Fx.applySounds() end))
    end
    opt("sndVol", UI.slider(nBox, "Volume", 0, 300, 10, 100, "%", function(v) Fx.vol = v; Fx.applySounds() end))
    local idIn = UI.input(nBox, "Custom sound id", "asset id, then pick Custom")
    local function setCustom(v)
        local n = tostring(v or ""):match("%d+")
        Fx.ids.Custom.id = n and ("rbxassetid://" .. n) or ""
        idIn.Text = n or ""; Fx.applySounds()
    end
    S.track(idIn.FocusLost:Connect(function() setCustom(idIn.Text) end))
    OPT.sndCustom = { get = function() return Fx.ids.Custom.id end, apply = setCustom }
    UI.btnPair(nBox, "Test Hit", function() if Fx.snd then S.safe(Fx.snd.playUI, "hit") end end,
               "Test Kill", function() if Fx.snd then S.safe(Fx.snd.playUI, "kill") end end)
    UI.label(nBox, "swaps the game's own hit, headshot and kill sounds", true)

    local tBox = UI.box(Rt, "Tracers")
    opt("tracerOn", UI.toggle(tBox, "Custom Tracers", false, function(v) Fx.tracerOn = v end, { id = "tracers", name = "tracers", mode = "Toggle" }))
    UI.optColor("tracerColor", tBox, "Tracer Color", function() return Fx.tracerColor end, function(c) Fx.tracerColor = c end)
    opt("tracerRgb", UI.toggle(tBox, "Rainbow", false, function(v) Fx.tracerRgb = v end))

    local hBox = UI.box(Rt, "HUD")
    opt("hudSpeed", UI.toggle(hBox, "Speed", false, function(v) Fx.hudSpeed = v; Fx.paintHud() end))
    opt("hudKD", UI.toggle(hBox, "Session K/D", false, function(v) Fx.hudKD = v; Fx.paintHud() end))
    opt("killNote", UI.toggle(hBox, "Kill Notifications", false, function(v) Fx.killNote = v end))
    opt("killFlash", UI.toggle(hBox, "Kill Flash", false, function(v) Fx.killFlash = v end))
    UI.btn(hBox, "Reset Stats", function() Fx.kills, Fx.deaths, Fx.streak = 0, 0, 0; Fx.saveStats(); Fx.paintHud() end)
end

do
    local L, Rt = UI.cols(pages.fx)
    local wBox = UI.box(L, "Weapon Effects")
    opt("auraOn", UI.toggle(wBox, "Weapon Particles", false, function(v) Px.auraOn = v; R.liveExtras() end, { id = "aura", name = "weapon particles", mode = "Toggle" }))
    opt("auraStyle", UI.dropdown(wBox, "Style", Px.styleOrder, Px.auraStyle, function(v) Px.auraStyle = v; R.liveExtras() end))
    UI.optColor("auraColor", wBox, "Particle Color", function() return Px.auraColor end, function(c) Px.auraColor = c; R.liveExtras() end)
    opt("auraAmt", UI.slider(wBox, "Amount", 20, 300, 10, Px.auraAmt, "%", function(v) Px.auraAmt = v; R.liveExtras() end))
    opt("glowOn", UI.toggle(wBox, "Weapon Light", false, function(v) Px.glowOn = v; R.liveExtras() end))
    UI.optColor("glowColor", wBox, "Light Color", function() return Px.glowColor end, function(c) Px.glowColor = c; R.liveExtras() end)
    opt("outOn", UI.toggle(wBox, "Weapon Outline", false, function(v) Px.outOn = v; R.liveExtras() end))
    UI.optColor("outColor", wBox, "Outline Color", function() return Px.outColor end, function(c) Px.outColor = c; R.liveExtras() end)
    opt("outFill", UI.slider(wBox, "Outline Fill", 0, 100, 5, Px.outFill, "%", function(v) Px.outFill = v; R.liveExtras() end))

    local xBox = UI.box(L, "Weather")
    opt("wx", UI.dropdown(xBox, "Weather", Px.wxOrder, "None", function(v) Px.setWeather(v) end))
    opt("wxAmt", UI.slider(xBox, "Amount", 10, 300, 10, Px.wxAmt, "%", function(v) Px.wxAmt = v; Px.setWeather(Px.wx) end))
    UI.label(xBox, "snow, rain and confetti pause under a roof", true)

    local kBox = UI.box(Rt, "Hit & Kill")
    opt("hitFx", UI.toggle(kBox, "Hit Sparks", false, function(v) Px.hitOn = v end))
    opt("killFx", UI.dropdown(kBox, "Kill Effect", Px.killOrder, "None", function(v) Px.killFx = v end))
    UI.optColor("fxColor", kBox, "Effect Color", function() return Px.fxColor end, function(c) Px.fxColor = c end)
    opt("killPulse", UI.toggle(kBox, "Kill Screen Pulse", false, function(v) Px.pulse = v end))
    opt("killBanner", UI.toggle(kBox, "Kill Banner", false, function(v) Px.banner = v end))
    UI.btn(kBox, "Test Kill Effects", function() Px.test() end)

    local aBox = UI.box(Rt, "Viewmodel Animation")
    opt("anSway", UI.slider(aBox, "Sway", 0, 100, 5, 0, "%", function(v) Anim.sway = v end))
    opt("anBob", UI.slider(aBox, "Walk Bob", 0, 100, 5, 0, "%", function(v) Anim.bob = v end))
    opt("anTilt", UI.slider(aBox, "Strafe Tilt", 0, 100, 5, 0, "%", function(v) Anim.tilt = v end))
    opt("anBreathe", UI.toggle(aBox, "Idle Breathing", false, function(v) Anim.breathe = v end))
    opt("anLand", UI.toggle(aBox, "Landing Kick", false, function(v) Anim.land = v end))
    UI.toggle(aBox, "Inspect Weapon", false, function(v) Anim.inspect = v end, { id = "inspect", name = "inspect", mode = "Hold" })
    opt("anFlourish", UI.dropdown(aBox, "Kill Flourish", { "None", "Roll", "Flip", "Spin", "Kick" }, "None", function(v) Anim.flourish = v end))
    opt("anEquip", UI.dropdown(aBox, "Equip Animation", { "None", "Raise", "Drop", "Slide", "Spin" }, "None", function(v) Anim.equip = v end))
    UI.btnPair(aBox, "Play Flourish", function() Anim.killT = os.clock() end, "Play Equip", function() Anim.equipT = os.clock() end)
    UI.label(aBox, "bind a key to Inspect and hold it. animations fade out while aiming", true)
end

do
    local L, Rt = UI.cols(pages.misc)
    local aBox = UI.box(L, "Auto Execute")
    UI.toggle(aBox, "Auto Execute", T.autoExec, function(v)
        T.autoExec = v; T.savePrefs(); armAutoExec()
        notify(v and "auto execute on" or "auto execute off", true)
    end)
    UI.label(aBox, type(queueTp) == "function" and "reloads itself after a teleport or rejoin" or "this executor has no queue_on_teleport", true)
    UI.label(aBox, "to load on every join, paste the loader below into a file in your executor's autoexec folder", true)
    UI.btn(aBox, "Copy loader script", function()
        if type(setclipboard) == "function" then setclipboard(LOADER); notify("loader copied", true) else notify("no clipboard access", true) end
    end)

    local sBox = UI.box(Rt, "Session")
    opt("antiAfk", UI.toggle(sBox, "Anti-AFK", false, function(v) M.antiAfk(v) end))
    UI.keybindRow(sBox, "Panic key (unload)", T.panicBind, function(k) T.panicBind = k; T.savePrefs() end, true)
    UI.btn(sBox, "Rejoin Server", function()
        local ts = svc("TeleportService")
        if #Players:GetPlayers() <= 1 then ts:Teleport(game.PlaceId, LP) else ts:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end
    end)

    local iBox = UI.box(Rt, "Info")
    local okE, exec = pcall(function() return identifyexecutor() end)
    UI.label(iBox, "version " .. VERSION, true)
    UI.label(iBox, "executor: " .. ((okE and type(exec) == "string") and exec or "unknown"), true)
    UI.label(iBox, "place " .. tostring(game.PlaceId), true)
end

local setUI = {}
local function captureConfig()
    local skins, wraps, invs, charms, cws, binds = {}, {}, {}, {}, {}, {}
    for _, w in ipairs(R.weapons) do
        local sk = LP:GetAttribute(R.attr("skin", w.key)); if sk then skins[w.key] = sk end
        local wr = LP:GetAttribute(R.attr("wrap", w.key)); if wr and wr ~= "Default" then wraps[w.key] = wr end
        if LP:GetAttribute(R.attr("inv", w.key)) == true then invs[w.key] = true end
        local ch = LP:GetAttribute(R.attr("charm", w.key)); if ch then charms[w.key] = ch end
        if R.custom[w.key] then cws[w.key] = R.custom[w.key].id end
    end
    for _, e in ipairs(KB.list) do binds[e.id] = { key = e.key and e.key.Name or "None", mode = e.mode } end
    local tc = {}; for k, c in pairs(T.cur) do tc[k] = S.cToArr(c) end
    local opts = {}; for id, c in pairs(OPT) do opts[id] = c.get() end
    return {
        skins = skins, wraps = wraps, invs = invs, charms = charms, customWraps = cws, binds = binds, opts = opts,
        lightOn = M.lightOn, lightPreset = M.lightPreset, clockTime = M.clockTime,
        fovOn = M.fovOn, fovVal = M.fovVal, zoomOn = M.zoomOn, zoomFov = M.zoomFov,
        vmOn = M.vmOn, vmX = M.vmX, vmY = M.vmY, vmZ = M.vmZ,
        lowGfx = M.lowGfx, fpsCap = M.fpsCap,
        xhOn = M.xhOn, xhHideGame = M.xhHideGame, xhStyle = M.xhStyle, xhSize = M.xhSize, xhThick = M.xhThick, xhGap = M.xhGap, xhColor = S.cToArr(M.xhColor),
        alphaPct = T.alphaPct, scale = T.scale, blur = T.blur, watermark = T.watermark,
        kbMenu = T.kbMenu, kbMode = T.kbMode, notifs = T.notifs, notifPos = T.notifPos,
        silentLoad = T.silentLoad, menuBind = T.menuBind and T.menuBind.Name or "Insert",
        theme = tc,
    }
end
local function applyConfig(d)
    if type(d) ~= "table" then return end
    table.clear(R.custom)
    local aw, g = R.activeGun(); if g then R.restoreModel(g) end
    for _, w in ipairs(R.weapons) do
        local sk = type(d.skins) == "table" and d.skins[w.key] or nil
        local cwId = type(d.customWraps) == "table" and d.customWraps[w.key] or nil
        local cw = cwId and CW_BY_ID[cwId] or nil
        local wr = (not cw and type(d.wraps) == "table" and d.wraps[w.key]) or "Default"
        local iv = type(d.invs) == "table" and d.invs[w.key] == true or false
        local ch = type(d.charms) == "table" and d.charms[w.key] or nil
        if sk ~= nil or R.origAttrs[R.attr("skin", w.key)] ~= nil then R.setAttr(R.attr("skin", w.key), sk) end
        if wr ~= "Default" or cw or R.origAttrs[R.attr("wrap", w.key)] ~= nil then R.setAttr(R.attr("wrap", w.key), wr) end
        if iv or R.origAttrs[R.attr("inv", w.key)] ~= nil then R.setAttr(R.attr("inv", w.key), iv) end
        if ch ~= nil or R.origAttrs[R.attr("charm", w.key)] ~= nil then R.setAttr(R.attr("charm", w.key), ch) end
        if cw then R.custom[w.key] = cw end
    end
    if aw then R.hotSwap(aw); R.applyLiveCustom(true) end
    skinUI.refresh()

    M.lightPreset = d.lightPreset or "Default"; M.clockTime = tonumber(d.clockTime) or M.origLight.ClockTime; M.lightOn = d.lightOn == true
    modUI.lightPreset.set(M.lightPreset); modUI.clock.set(M.clockTime); modUI.lightOn.set(M.lightOn); M.applyLight()
    M.fovVal = tonumber(d.fovVal) or 100; M.fovOn = d.fovOn == true
    modUI.fovVal.set(M.fovVal); modUI.fovOn.set(M.fovOn)
    if R.mods.GM then R.mods.GM.userFOV = M.fovOn and M.fovVal or M.origFOV end
    if not M.fovOn and Workspace.CurrentCamera then Workspace.CurrentCamera.FieldOfView = M.origFOV end
    M.zoomOn = (d.zoomOn ~= false); M.zoomFov = tonumber(d.zoomFov) or 45
    modUI.zoomOn.set(M.zoomOn); modUI.zoomFov.set(M.zoomFov)
    M.vmOn = d.vmOn == true; M.vmX, M.vmY, M.vmZ = tonumber(d.vmX) or 0, tonumber(d.vmY) or 0, tonumber(d.vmZ) or 0
    modUI.vmOn.set(M.vmOn); modUI.vmX.set(M.vmX); modUI.vmY.set(M.vmY); modUI.vmZ.set(M.vmZ)
    modUI.lowGfx.set(d.lowGfx == true); M.applyLowGfx(d.lowGfx == true)
    M.fpsCap = tonumber(d.fpsCap) or 240; modUI.fpsCap.set(M.fpsCap)
    if type(setfpscap) == "function" then pcall(setfpscap, M.fpsCap) end
    M.xhOn, M.xhHideGame, M.xhStyle = d.xhOn == true, (d.xhHideGame ~= false), d.xhStyle or "Cross"
    M.xhSize, M.xhThick, M.xhGap = tonumber(d.xhSize) or 8, tonumber(d.xhThick) or 2, tonumber(d.xhGap) or 4
    M.xhColor = S.arrToC(d.xhColor, Color3.new(1, 1, 1))
    modUI.xhOn.set(M.xhOn); modUI.xhHide.set(M.xhHideGame); modUI.xhStyle.set(M.xhStyle)
    modUI.xhSize.set(M.xhSize); modUI.xhThick.set(M.xhThick); modUI.xhGap.set(M.xhGap); modUI.xhColPaint(); syncXH()
    if type(d.opts) == "table" then
        for id, c in pairs(OPT) do
            if d.opts[id] ~= nil then pcall(c.apply, d.opts[id]); S.id() end
        end
    end

    if type(d.binds) == "table" then
        for id, bd in pairs(d.binds) do
            local e = KB.byId[id]
            if e and type(bd) == "table" then
                e.key = S.parseKey(bd.key); e.mode = (bd.mode == "Hold" or bd.mode == "Always") and bd.mode or "Toggle"; e.held = false
                if e.paintBtn then e.paintBtn() end
            end
        end
    end
    if type(d.alphaPct) == "number" then T.alphaPct = math.clamp(d.alphaPct, 30, 100); if setUI.alpha then setUI.alpha.set(T.alphaPct) end end
    if type(d.scale) == "number" then T.scale = math.clamp(d.scale, 0.75, 1.35); if setUI.scale then setUI.scale.set(T.scale) end end
    if type(d.blur) == "boolean" then T.blur = d.blur; if setUI.blur then setUI.blur.set(T.blur) end end
    if type(d.watermark) == "boolean" then T.watermark = d.watermark; if setUI.wm then setUI.wm.set(T.watermark) end end
    if type(d.kbMenu) == "boolean" then T.kbMenu = d.kbMenu; if setUI.kb then setUI.kb.set(T.kbMenu) end end
    if type(d.kbMode) == "string" then T.kbMode = d.kbMode; if setUI.kbm then setUI.kbm.set(T.kbMode) end end
    if type(d.notifs) == "boolean" then T.notifs = d.notifs; if setUI.notifs then setUI.notifs.set(T.notifs) end end
    if type(d.notifPos) == "string" then T.notifPos = d.notifPos; if setUI.npos then setUI.npos.set(T.notifPos) end end
    if type(d.silentLoad) == "boolean" then T.silentLoad = d.silentLoad; if setUI.silent then setUI.silent.set(T.silentLoad) end end
    local mb = S.parseKey(d.menuBind); if mb then T.menuBind = mb; if setUI.mbind then setUI.mbind(mb) end end
    if type(d.theme) == "table" then
        for k, fb in pairs(BUILTIN_THEMES.Default) do T.cur[k] = S.arrToC(d.theme[k], fb) end
    end
    T.refresh(); KB.refresh(); T.savePrefs()
end

do
    local L, Rt = UI.cols(pages.settings)

    local mTabs = UI.tabBox(L, { "Menu", "Notifications" })
    setUI.mbind = UI.keybindRow(mTabs.Menu, "Menu bind", T.menuBind, function(k) T.menuBind = k; T.savePrefs(); notify("menu bind: " .. S.keyLabel(k)) end)
    setUI.kb = UI.toggle(mTabs.Menu, "Keybind Menu", T.kbMenu, function(v) T.kbMenu = v; KB.refresh(); T.savePrefs() end)
    setUI.alpha = UI.slider(mTabs.Menu, "Menu Transparency", 30, 100, 1, T.alphaPct, "%", function(v) T.alphaPct = v; T.refresh(); T.savePrefs() end)
    setUI.kbm = UI.dropdown(mTabs.Menu, "Keybind Menu Mode", { "Toggled", "All" }, T.kbMode, function(v) T.kbMode = v; KB.refresh(); T.savePrefs() end)
    setUI.silent = UI.toggle(mTabs.Menu, "Silent Load", T.silentLoad, function(v) T.silentLoad = v; T.savePrefs(); notify(v and "silent load enabled" or "silent load disabled", true) end)

    setUI.notifs = UI.toggle(mTabs.Notifications, "Enable Notifications", T.notifs, function(v) T.notifs = v; T.savePrefs() end)
    setUI.npos = UI.dropdown(mTabs.Notifications, "Position", { "Top Left", "Bottom Right" }, T.notifPos, function(v) T.notifPos = v; T.refresh(); T.savePrefs() end)
    setUI.wm = UI.toggle(mTabs.Notifications, "Watermark", T.watermark, function(v) T.watermark = v; T.refresh(); T.savePrefs() end)
    UI.btn(mTabs.Notifications, "Test Notification", function() notify("rush client active (client only)", true) end)

    local tTabs = UI.tabBox(L, { "Themes", "Background" })
    UI.colorRow(tTabs.Themes, "Main Color",       function() return T.cur.main end,    function(c) T.cur.main = c; T.refresh() end)
    UI.colorRow(tTabs.Themes, "Accent Color",     function() return T.cur.accent end,  function(c) T.cur.accent = c; T.refresh() end)
    UI.colorRow(tTabs.Themes, "Background Color", function() return T.cur.bg end,      function(c) T.cur.bg = c; T.refresh() end)
    UI.colorRow(tTabs.Themes, "Outline Color",    function() return T.cur.outline end, function(c) T.cur.outline = c; T.refresh() end)
    UI.colorRow(tTabs.Themes, "Text Color",       function() return T.cur.text end,    function(c) T.cur.text = c; T.refresh() end)
    UI.colorRow(tTabs.Themes, "Risk Text Color",  function() return T.cur.risk end,    function(c) T.cur.risk = c; T.refresh() end)

    local builtDD = UI.dropdown(tTabs.Themes, "Theme list", THEME_ORDER, BUILTIN_THEMES[T.preset] and T.preset or "Default", function(nm)
        if BUILTIN_THEMES[nm] then T.cur = table.clone(BUILTIN_THEMES[nm]); T.preset = nm; T.refresh() end
    end)
    UI.btn(tTabs.Themes, "Set Default", function()
        local nm = builtDD.get() or "Default"; FS.write(FS.root .. "/default_theme.txt", nm); notify("default theme: " .. nm)
    end)
    local ctIn = UI.input(tTabs.Themes, "Custom theme name", "")
    local ctDD = UI.dropdown(tTabs.Themes, "Custom themes", FS.listJson(FS.thmDir), nil, function() end)
    local function saveTheme(nm)
        local d = {}; for k, c in pairs(T.cur) do d[k] = S.cToArr(c) end
        local ok, js = pcall(Http.JSONEncode, Http, d)
        if ok then FS.write(FS.thmDir .. "/" .. nm .. ".json", js); ctDD.setOpts(FS.listJson(FS.thmDir), true); ctDD.set(nm) end
    end
    UI.btn(tTabs.Themes, "Create theme", function()
        local nm = FS.cleanName(ctIn.Text); if nm == "" then notify("enter a theme name"); return end
        saveTheme(nm); ctIn.Text = ""; notify("created theme: " .. nm)
    end)
    UI.btn(tTabs.Themes, "Load theme", function()
        local nm = ctDD.get(); if not nm then return end
        local raw = FS.read(FS.thmDir .. "/" .. nm .. ".json")
        if raw then local ok, d = pcall(Http.JSONDecode, Http, raw); if ok and type(d) == "table" then for k, fb in pairs(BUILTIN_THEMES.Default) do T.cur[k] = S.arrToC(d[k], fb) end; T.preset = nm; T.refresh(); notify("loaded theme: " .. nm) end end
    end)
    UI.btnPair(tTabs.Themes, "Overwrite Theme", function() local nm = ctDD.get(); if nm then saveTheme(nm); notify("overwrote theme: " .. nm) end end,
               "Delete Theme", function() local nm = ctDD.get(); if nm then FS.del(FS.thmDir .. "/" .. nm .. ".json"); ctDD.setOpts(FS.listJson(FS.thmDir)); notify("deleted theme: " .. nm) end end, true)
    UI.btnPair(tTabs.Themes, "Set Default", function() local nm = ctDD.get(); if nm then FS.write(FS.root .. "/default_theme.txt", nm); notify("default theme: " .. nm) end end,
               "Reset Default", function() FS.del(FS.root .. "/default_theme.txt"); T.cur = table.clone(BUILTIN_THEMES.Default); T.refresh(); notify("reset default theme") end)
    UI.btn(tTabs.Themes, "Refresh", function() ctDD.setOpts(FS.listJson(FS.thmDir), true) end)

    setUI.scale = UI.slider(tTabs.Background, "UI Scale", 0.75, 1.35, 0.05, T.scale, "x", function(v) T.scale = v; T.refresh(); T.savePrefs() end)
    setUI.blur = UI.toggle(tTabs.Background, "Menu Blur", T.blur, function(v) T.blur = v; T.refresh(); T.savePrefs() end)
    UI.label(tTabs.Background, "shadows disabled (flat mode)", true)

    local cfgBox = UI.box(Rt, "Configuration")
    local cfgIn = UI.input(cfgBox, "Config name", "")
    local cfgDD = UI.dropdown(cfgBox, "Config list", FS.listJson(FS.cfgDir), nil, function() end)
    local autoLbl = nil
    local function getAutoload() return FS.cleanName(FS.read(FS.root .. "/autoload.txt") or "") end
    local function updAutoLbl()
        local a = getAutoload()
        autoLbl.Text = "Current autoload config:\n" .. (a ~= "" and a or "none")
    end
    local function writeCfg(nm)
        local ok, js = pcall(Http.JSONEncode, Http, captureConfig())
        if ok then FS.write(FS.cfgDir .. "/" .. nm .. ".json", js); cfgDD.setOpts(FS.listJson(FS.cfgDir), true); cfgDD.set(nm); return true end
        return false
    end
    local function loadCfgByName(nm, silent)
        local raw = FS.read(FS.cfgDir .. "/" .. nm .. ".json")
        if not raw then if not silent then notify("config not found: " .. nm) end; return false end
        local ok, d = pcall(Http.JSONDecode, Http, raw)
        if ok and type(d) == "table" then applyConfig(d); if not silent then notify("loaded config: " .. nm) end; return true end
        return false
    end
    UI.btnPair(cfgBox, "Create config", function()
        local nm = FS.cleanName(cfgIn.Text); if nm == "" then notify("enter a config name"); return end
        if writeCfg(nm) then cfgIn.Text = ""; notify("created config: " .. nm) end
    end, "Load config", function() local nm = cfgDD.get(); if nm then loadCfgByName(nm, false) end end)
    UI.btnPair(cfgBox, "Overwrite config", function() local nm = cfgDD.get(); if nm and writeCfg(nm) then notify("overwrote config: " .. nm) end end,
               "Delete config", function()
        local nm = cfgDD.get(); if not nm then return end
        FS.del(FS.cfgDir .. "/" .. nm .. ".json")
        if getAutoload() == nm then FS.del(FS.root .. "/autoload.txt"); updAutoLbl() end
        cfgDD.setOpts(FS.listJson(FS.cfgDir)); notify("deleted config: " .. nm)
    end, true)
    UI.btn(cfgBox, "Refresh list", function() cfgDD.setOpts(FS.listJson(FS.cfgDir), true); updAutoLbl() end)
    UI.btnPair(cfgBox, "Set autoload", function()
        local nm = cfgDD.get(); if not nm then notify("select a config first"); return end
        FS.write(FS.root .. "/autoload.txt", nm); updAutoLbl(); notify("autoload: " .. nm)
    end, "Remove autoload", function()
        FS.del(FS.root .. "/autoload.txt"); updAutoLbl(); notify("removed autoload")
    end)
    autoLbl = UI.label(cfgBox, "Current autoload config:\nnone", false)
    updAutoLbl()

    local sBox = UI.box(Rt, "Session")
    UI.label(sBox, FS.ok and "storage: rush_client/ (file)" or "storage: memory only", true)
    UI.label(sBox, "right-click any [bind] for mode", true)
    UI.label(sBox, "all skins/wraps are client only", true)
    UI.btn(sBox, "Unload & Restore All", function() if env.__RUSH_CLEANUP then env.__RUSH_CLEANUP() end end, true)

    local al = getAutoload()
    if al ~= "" then
        cfgDD.set(al)
        loadCfgByName(al, true)
        if env.RUSH_SILENT_LOAD == true then T.silentLoad = true; if setUI.silent then setUI.silent.set(true) end end
        if T.silentLoad then setOpen(false) end
    end
end

S.track(UIS.InputBegan:Connect(function(inp, gp)
    local kc = inp.KeyCode ~= Enum.KeyCode.Unknown and inp.KeyCode or nil
    local ut = (inp.UserInputType == Enum.UserInputType.MouseButton2 or inp.UserInputType == Enum.UserInputType.MouseButton3) and inp.UserInputType or nil
    local pressed = kc or ut

    if S.popup and inp.UserInputType == Enum.UserInputType.MouseButton1 then
        local ap, as, mp = S.popup.AbsolutePosition, S.popup.AbsoluteSize, inp.Position
        if mp.X < ap.X or mp.X > ap.X + as.X or mp.Y < ap.Y or mp.Y > ap.Y + as.Y then closePopup() end
    end

    if S.listeningBind and pressed then
        local target = S.listeningBind; S.listeningBind = nil
        if target.custom then
            target.setKey(kc ~= Enum.KeyCode.Escape and pressed or nil)
        else
            target.key = if (kc == Enum.KeyCode.Escape or kc == Enum.KeyCode.Backspace) then nil else pressed
            target.held = false
            if target.paintBtn then target.paintBtn() end
            KB.refresh()
        end
        return
    end

    if UIS:GetFocusedTextBox() then return end
    if pressed and pressed == T.panicBind then if env.__RUSH_CLEANUP then env.__RUSH_CLEANUP() end; return end
    if pressed and pressed == T.menuBind then setOpen(not S.open); return end
    if gp or not pressed then return end
    for _, e in ipairs(KB.list) do
        if e.key and e.key == pressed then
            if e.mode == "Toggle" then e.set(not e.get())
            elseif e.mode == "Hold" then
                e.held = true
                if e.id ~= "zoom" then e.set(true) end
                KB.refresh()
            end
        end
    end
end))
S.track(UIS.InputEnded:Connect(function(inp)
    local pressed = inp.KeyCode ~= Enum.KeyCode.Unknown and inp.KeyCode or inp.UserInputType
    for _, e in ipairs(KB.list) do
        if e.mode == "Hold" and e.held and e.key == pressed then
            e.held = false
            if e.id ~= "zoom" then e.set(false) end
            KB.refresh()
        end
    end
end))

S.bind("Rush_VM", Enum.RenderPriority.Camera.Value + 2, function(dt)
    local off, spin = Anim.step(dt)
    local vm = M.vmOn and not (M.vmX == 0 and M.vmY == 0 and M.vmZ == 0 and M.vmRoll == 0)
    if not (vm or off) or not R.mods.VC then return end
    local okR, rig = S.safe(R.mods.VC.rigInView)
    local okC, cb = S.safe(R.mods.VC.getCameraBone)
    if okR and rig and okC and cb and cb.Parent then
        local b = 1 - math.clamp(tonumber(R.mods.GM and R.mods.GM.adsRaiseAlpha) or 0, 0, 1)
        if b > 0.001 then
            local cf = cb.CFrame
            if vm then cf = cf * CFrame.new(M.vmX * b, M.vmY * b, M.vmZ * b) * CFrame.Angles(0, 0, math.rad(M.vmRoll * b)) end
            if off then
                local body = spin and Anim.gun and Px.body(Anim.gun)
                if body then
                    local pv = CFrame.new(cb.CFrame:PointToObjectSpace(body.Position))
                    off = off * pv * spin * pv:Inverse()
                end
                cf = cf * CFrame.identity:Lerp(off, b)
            end
            cb.CFrame = cf
        end
    end
end)
S.bind("Rush_FOV", Enum.RenderPriority.Camera.Value + 5, function(dt)
    local cam = Workspace.CurrentCamera; if not cam then return end
    local ze = KB.byId.zoom
    local zooming = ze and KB.isActive(ze) and not UIS:GetFocusedTextBox()
    M.zoomAlpha += ((zooming and 1 or 0) - M.zoomAlpha) * math.clamp(dt * M.zoomSpeed, 0, 1)
    local aiming = R.mods.GM and (R.mods.GM.isAiming or R.mods.GM.scopedActive)
    if M.fovOn and not aiming then cam.FieldOfView = M.fovVal end
    if M.zoomAlpha > 0.005 then
        local base = M.fovOn and M.fovVal or cam.FieldOfView
        cam.FieldOfView = base + (M.zoomFov - base) * M.zoomAlpha
    end
end)

local fpsN, fpsT, animT, hudT = 0, os.clock(), 0, 0
S.track(RunService.RenderStepped:Connect(function(dt)
    local now = os.clock()
    if S.open and curTab == "skins" and R.pv.model then
        if not R.pv.drag then R.pv.yaw += dt * 0.45 end
        local vpF = R.pv.model.Parent and R.pv.model.Parent.Parent
        local vpCam = vpF and vpF.CurrentCamera
        if vpCam then
            local sz = R.pv.size
            local tanY = math.tan(math.rad(vpCam.FieldOfView * 0.5))
            local aspect = (vpF.AbsoluteSize.X > 1 and vpF.AbsoluteSize.Y > 1) and (vpF.AbsoluteSize.X / vpF.AbsoluteSize.Y) or 1.25
            local hRad = math.sqrt(sz.X * sz.X + sz.Z * sz.Z) * 0.5
            local vHalf = sz.Y * 0.5
            local fit = math.max(hRad / math.max(0.05, tanY * aspect), vHalf / math.max(0.05, tanY))
            local dist = math.max(0.25, fit * 1.15 + hRad * 0.35) * (R.pv.zoom or 1)
            local rot = CFrame.Angles(0, R.pv.yaw, 0) * CFrame.Angles(-R.pv.pitch, 0, 0)
            local tgt = R.pv.target or Vector3.zero
            vpCam.CFrame = CFrame.lookAt(tgt - rot.LookVector * dist, tgt)
        end
    end
    if M.xhOn and M.xhSpin ~= 0 then
        local r = (xhRoot.Rotation + M.xhSpin * dt) % 360
        xhRoot.Rotation = r; if xhPrevRoot then xhPrevRoot.Rotation = r end
    end
    if now - animT > 0.033 then
        animT = now
        if M.xhOn and M.xhRgb then
            local c = Color3.fromHSV((now * 0.3) % 1, 0.9, 1)
            tintXH(xhLive, c); tintXH(xhPrev, c)
        end
        if R.pv.model and R.pv.cw and R.pv.cw.anim then R.paintCustom(R.pv.model, R.pv.cw, now) end
        if next(R.custom) ~= nil then
            local wk, g = R.activeGun()
            if wk and g and R.custom[wk] and R.custom[wk].anim then R.paintCustom(g, R.custom[wk], now) end
        end
    end
    if Fx.hudSpeed and now - hudT > 0.1 then hudT = now; Fx.paintHud() end
    if M.lightOn and M.cycle > 0 then Lighting.ClockTime = (Lighting.ClockTime + dt * M.cycle / 60) % 24 end
    Gfx.step(dt); Px.step(now)
    fpsN += 1
    if T.watermark and now - fpsT >= 0.5 then
        local ping = 0; pcall(function() ping = math.round(Stats.Network.ServerStatsItem["Data Ping"]:GetValue()) end)
        wmLbl.Text = string.format("rush client | %d fps | %d ms  ", math.round(fpsN / (now - fpsT)), ping)
        fpsN, fpsT = 0, now
    end
end))

env.__RUSH_CLEANUP = function()
    S.alive = false; closePopup(); S.id()
    S.unbind("Rush_VM"); S.unbind("Rush_FOV")
    for _, c in ipairs(S.conns) do pcall(c.Disconnect, c) end
    for _, f in ipairs(S.cleanups) do pcall(f) end
    local aw, g = R.activeGun(); if g then R.restoreModel(g) end
    for k in pairs(table.clone(R.origAttrs)) do R.restoreAttr(k) end
    if aw then R.hotSwap(aw) end
    if R.pv.model and R.mods.WA and R.mods.WA.Clear then S.safe(R.mods.WA.Clear, R.pv.model) end
    if M.lowGfx then M.applyLowGfx(false) end
    M.lightOn = false; M.applyLight()
    M.gradeOn = false; M.applyGrade(); M.applyNoFog(false); M.applyNoFx(false); M.antiAfk(false)
    Stud.on, Stud.arms, Arms.on = false, false, false
    Px.auraOn, Px.glowOn, Px.outOn = false, false, false
    Px.setWeather("None")
    if Px.pulseFx then Px.pulseFx:Destroy() end
    Gfx.on = false; Gfx.apply()
    for _, img in ipairs(Gfx.imgs) do pcall(img.Destroy, img) end
    R.liveExtras(); Stud.setWorld(false)
    if Stud.img then pcall(function() Stud.img:Destroy() end) end
    Fx.pick, Fx.vol = { hit = "Default", headshot = "Default", kill = "Default" }, 100
    Fx.applySounds()
    if R.mods.GM then R.mods.GM.userFOV = M.origFOV end
    if Workspace.CurrentCamera then Workspace.CurrentCamera.FieldOfView = M.origFOV end
    M.xhOn = false; syncXH()
    pcall(function() blurFx:Destroy() end)
    pcall(function() gui:Destroy() end)
end

selectTab("skins")
T.refresh()
KB.refresh()
if not T.silentLoad then
    notify("loaded, press " .. S.keyLabel(T.menuBind) .. " to toggle")
end
