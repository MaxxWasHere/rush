-- Rush Client Modules: Shared Utilities & Lifecycle Management
-- Strictly client-side helper library (zero network/remote interactions).

local requireModule = _G.__RUSH_REQUIRE

local Util = {}

local serviceCache = {}

-- Capture initial executor thread identity so calling game-compiled Luau never strips Plugin capabilities
local getIdentityFn = (type(getthreadidentity) == "function" and getthreadidentity)
	or (type(getidentity) == "function" and getidentity)
	or (type(syn) == "table" and type(syn.get_thread_identity) == "function" and syn.get_thread_identity)
	or nil

local setIdentityFn = (type(setthreadidentity) == "function" and setthreadidentity)
	or (type(setidentity) == "function" and setidentity)
	or (type(syn) == "table" and type(syn.set_thread_identity) == "function" and syn.set_thread_identity)
	or nil

local execIdentity = 8
if getIdentityFn then
	local okId, id = pcall(getIdentityFn)
	if okId and type(id) == "number" then
		execIdentity = id
	end
end

function Util.RestoreIdentity()
	if setIdentityFn then
		pcall(setIdentityFn, execIdentity)
	end
end

function Util.SafeGameCall(fn, ...)
	if type(fn) ~= "function" then
		return false, nil
	end
	local packed = table.pack(pcall(fn, ...))
	Util.RestoreIdentity()
	return table.unpack(packed, 1, packed.n)
end

function Util.SafeGameRequire(moduleScript)
	if typeof(moduleScript) ~= "Instance" or not moduleScript:IsA("ModuleScript") then
		return false, nil
	end
	local ok, mod = pcall(require, moduleScript)
	Util.RestoreIdentity()
	return ok, mod
end

function Util.GetService(name)
	if serviceCache[name] ~= nil then
		return serviceCache[name]
	end
	local ok, svc = pcall(function()
		return game:GetService(name)
	end)
	if not ok or not svc then
		return nil
	end
	if type(cloneref) == "function" then
		local cok, cloned = pcall(cloneref, svc)
		if cok and cloned then
			svc = cloned
		end
	end
	serviceCache[name] = svc
	return svc
end

function Util.GetGuiParent()
	Util.RestoreIdentity()
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and typeof(hui) == "Instance" then
			return hui
		end
	end
	local coreGui = Util.GetService("CoreGui")
	if coreGui then
		local ok = pcall(function()
			local probe = Instance.new("Folder")
			probe.Name = "__rush_gui_probe"
			probe.Parent = coreGui
			probe:Destroy()
		end)
		if ok then
			return coreGui
		end
	end
	local players = Util.GetService("Players")
	local lp = players and players.LocalPlayer
	if lp then
		return lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 5)
	end
	return nil
end

function Util.SafeGet(inst, prop)
	if not inst then
		return false, nil
	end
	return pcall(function()
		return inst[prop]
	end)
end

function Util.SafeSet(inst, prop, val)
	if not inst then
		return false
	end
	return pcall(function()
		inst[prop] = val
	end)
end

function Util.Clamp(val, minVal, maxVal)
	if val < minVal then
		return minVal
	elseif val > maxVal then
		return maxVal
	end
	return val
end

function Util.Lerp(a, b, t)
	return a + (b - a) * t
end

function Util.Round(val, step)
	step = step or 1
	if step <= 0 then
		return val
	end
	return math.floor(val / step + 0.5) * step
end

function Util.ColorToTable(c)
	if typeof(c) ~= "Color3" then
		return { 255, 255, 255 }
	end
	return {
		math.floor(c.R * 255 + 0.5),
		math.floor(c.G * 255 + 0.5),
		math.floor(c.B * 255 + 0.5),
	}
end

function Util.TableToColor(t, fallback)
	if typeof(t) == "Color3" then
		return t
	end
	if type(t) == "table" then
		local r = tonumber(t[1] or t.r or t.R)
		local g = tonumber(t[2] or t.g or t.G)
		local b = tonumber(t[3] or t.b or t.B)
		if r and g and b then
			if r <= 1 and g <= 1 and b <= 1 and (t.normalized or (r ~= math.floor(r) or g ~= math.floor(g) or b ~= math.floor(b))) then
				return Color3.new(Util.Clamp(r, 0, 1), Util.Clamp(g, 0, 1), Util.Clamp(b, 0, 1))
			end
			return Color3.fromRGB(Util.Clamp(r, 0, 255), Util.Clamp(g, 0, 255), Util.Clamp(b, 0, 255))
		end
	end
	return fallback or Color3.fromRGB(255, 255, 255)
end

function Util.KeyToString(keyCode)
	if typeof(keyCode) == "EnumItem" then
		return keyCode.Name
	elseif type(keyCode) == "string" then
		return keyCode
	end
	return "C"
end

function Util.StringToKey(str, fallback)
	if typeof(str) == "EnumItem" and str.EnumType == Enum.KeyCode then
		return str
	end
	if type(str) == "string" and #str > 0 then
		local ok, item = pcall(function()
			return Enum.KeyCode[str]
		end)
		if ok and item then
			return item
		end
	end
	return fallback or Enum.KeyCode.C
end

-- Safe Font helper compatible across Roblox versions
function Util.MakeFont(fontEnum, weight, style)
	local ok, f = pcall(function()
		return Font.fromEnum(fontEnum)
	end)
	if ok and f then
		if weight then
			f.Weight = weight
		end
		if style then
			f.Style = style
		end
		return f
	end
	return nil
end

function Util.ApplyFont(label, fontEnum, weight)
	local f = Util.MakeFont(fontEnum, weight)
	if f then
		local ok = pcall(function()
			label.FontFace = f
		end)
		if ok then
			return
		end
	end
	pcall(function()
		label.Font = fontEnum
	end)
end

-- Cleanup / Maid tracker
local Maid = {}
Maid.__index = Maid

function Util.NewMaid()
	return setmetatable({
		_list = {},
		_keyed = {},
		_renderSteps = {},
	}, Maid)
end

local function disposeTask(task)
	if task == nil then
		return
	end
	local t = typeof(task)
	if t == "RBXScriptConnection" then
		pcall(function()
			if task.Connected then
				task:Disconnect()
			end
		end)
	elseif t == "Instance" then
		pcall(function()
			if task.Parent ~= nil then
				task:Destroy()
			else
				task:Destroy()
			end
		end)
	elseif t == "function" then
		pcall(task)
	elseif t == "table" then
		if type(task.Destroy) == "function" then
			pcall(task.Destroy, task)
		elseif type(task.Disconnect) == "function" then
			pcall(task.Disconnect, task)
		elseif type(task.Clean) == "function" then
			pcall(task.Clean, task)
		end
	end
end

function Maid:Add(task, key)
	if task == nil then
		return nil
	end
	if key ~= nil then
		if self._keyed[key] ~= nil then
			disposeTask(self._keyed[key])
		end
		self._keyed[key] = task
	else
		table.insert(self._list, task)
	end
	return task
end

function Maid:Remove(key)
	if key ~= nil and self._keyed[key] ~= nil then
		local existing = self._keyed[key]
		self._keyed[key] = nil
		disposeTask(existing)
	end
end

function Maid:BindRenderStep(name, priority, fn)
	local runService = Util.GetService("RunService")
	if not runService then
		return
	end
	if self._renderSteps[name] then
		pcall(function()
			runService:UnbindFromRenderStep(name)
		end)
	end
	local ok = pcall(function()
		runService:BindToRenderStep(name, priority, fn)
	end)
	if ok then
		self._renderSteps[name] = true
	end
end

function Maid:UnbindRenderStep(name)
	if not self._renderSteps[name] then
		return
	end
	self._renderSteps[name] = nil
	local runService = Util.GetService("RunService")
	if runService then
		pcall(function()
			runService:UnbindFromRenderStep(name)
		end)
	end
end

function Maid:Clean()
	local runService = Util.GetService("RunService")
	for name in pairs(self._renderSteps) do
		self._renderSteps[name] = nil
		if runService then
			pcall(function()
				runService:UnbindFromRenderStep(name)
			end)
		end
	end
	for key, task in pairs(self._keyed) do
		self._keyed[key] = nil
		disposeTask(task)
	end
	for i = #self._list, 1, -1 do
		local task = self._list[i]
		self._list[i] = nil
		disposeTask(task)
	end
end

-- Check whether an Instance is owned by Rush UI / Skin Changer so modules never clash
function Util.IsRushOwned(inst)
	if typeof(inst) ~= "Instance" then
		return false
	end
	local ok, attr = pcall(function()
		return inst:GetAttribute("RushOwned") or inst:GetAttribute("RushSkinOwned") or inst:GetAttribute("RushWrapManaged")
	end)
	if ok and attr then
		return true
	end
	local name = inst.Name
	if type(name) == "string" and string.sub(name, 1, 4) == "Rush" then
		return true
	end
	return false
end

-- Shared subtle audio cue hook populated by performance.luau
Util.PlaySound = function(_kind) end

return Util
