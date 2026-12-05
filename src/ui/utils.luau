-- src/ui/utils.luau
-- Core utilities: Maid janitor, safe services, GUI mounting, filesystem/JSON,
-- font handling, color math, drag controller, and subtle UI sound cues.

local Utils = {}

--------------------------------------------------------------------------------
-- Executor Thread Identity & Capability Defense-in-Depth
-- (Calling game-compiled Luau ModuleScripts on some executors like Potassium can
-- strip the thread's Plugin capability bitmask until setthreadidentity is re-applied.)
--------------------------------------------------------------------------------
local getIdentityFn = (type(getthreadidentity) == "function" and getthreadidentity)
	or (type(getidentity) == "function" and getidentity)
	or nil
local setIdentityFn = (type(setthreadidentity) == "function" and setthreadidentity)
	or (type(setidentity) == "function" and setidentity)
	or nil

local INITIAL_EXEC_IDENTITY = 8
if getIdentityFn then
	local ok, id = pcall(getIdentityFn)
	if ok and type(id) == "number" and id >= 2 then
		INITIAL_EXEC_IDENTITY = id
	end
end

function Utils.GetExecutorIdentity()
	return INITIAL_EXEC_IDENTITY
end

function Utils.RestoreIdentity()
	if setIdentityFn then
		pcall(setIdentityFn, INITIAL_EXEC_IDENTITY)
	end
end

--------------------------------------------------------------------------------
-- Safe Service Access (with cloneref support when available)
--------------------------------------------------------------------------------
local clonerefFn = (type(cloneref) == "function") and cloneref or nil

function Utils.GetService(name)
	local service = game:GetService(name)
	if clonerefFn then
		local ok, ref = pcall(clonerefFn, service)
		if ok and ref then
			return ref
		end
	end
	return service
end

Utils.Players = Utils.GetService("Players")
Utils.UserInputService = Utils.GetService("UserInputService")
Utils.TweenService = Utils.GetService("TweenService")
Utils.RunService = Utils.GetService("RunService")
Utils.HttpService = Utils.GetService("HttpService")
Utils.Lighting = Utils.GetService("Lighting")
Utils.CoreGui = Utils.GetService("CoreGui")
Utils.Stats = Utils.GetService("Stats")
Utils.SoundService = Utils.GetService("SoundService")
Utils.GuiService = Utils.GetService("GuiService")

--------------------------------------------------------------------------------
-- Maid (Zero-Leak Connection / Instance / Cleanup Janitor)
--------------------------------------------------------------------------------
local Maid = {}
Maid.__index = Maid

function Utils.NewMaid()
	return setmetatable({
		_tasks = {},
		_cleaned = false,
	}, Maid)
end

function Maid:Add(task, key)
	if task == nil then
		return nil
	end
	if self._cleaned then
		self:_cleanupTask(task)
		return nil
	end
	if key ~= nil then
		local prev = self._tasks[key]
		if prev ~= nil then
			self:_cleanupTask(prev)
		end
		self._tasks[key] = task
	else
		table.insert(self._tasks, task)
	end
	return task
end

function Maid:Connect(signal, callback, key)
	if not signal or type(callback) ~= "function" then
		return nil
	end
	local conn = signal:Connect(callback)
	return self:Add(conn, key)
end

function Maid:Remove(key)
	local task = self._tasks[key]
	if task ~= nil then
		self._tasks[key] = nil
		self:_cleanupTask(task)
	end
end

function Maid:_cleanupTask(task)
	Utils.RestoreIdentity()
	local t = typeof(task)
	if t == "RBXScriptConnection" then
		pcall(function()
			if task.Connected then
				task:Disconnect()
			end
		end)
	elseif t == "Instance" then
		pcall(function()
			task:Destroy()
		end)
	elseif t == "function" then
		pcall(task)
	elseif t == "table" then
		if type(task.Destroy) == "function" then
			pcall(function()
				task:Destroy()
			end)
		elseif type(task.Disconnect) == "function" then
			pcall(function()
				task:Disconnect()
			end)
		elseif type(task.Cancel) == "function" then
			pcall(function()
				task:Cancel()
			end)
		end
	end
end

function Maid:Destroy()
	if self._cleaned then
		return
	end
	self._cleaned = true
	Utils.RestoreIdentity()
	local tasks = self._tasks
	self._tasks = {}
	for k, task in pairs(tasks) do
		tasks[k] = nil
		self:_cleanupTask(task)
	end
end

--------------------------------------------------------------------------------
-- Protected Callback Execution
--------------------------------------------------------------------------------
function Utils.SafeCall(contextLabel, fn, ...)
	if type(fn) ~= "function" then
		return false
	end
	local args = table.pack(...)
	local ok, result = xpcall(function()
		return fn(table.unpack(args, 1, args.n))
	end, function(err)
		return debug.traceback(tostring(err), 2)
	end)
	-- Always restore executor thread capabilities in case callback invoked game ModuleScripts
	Utils.RestoreIdentity()
	if not ok then
		warn(string.format("[Rush UI] Error in %s:\n%s", tostring(contextLabel or "callback"), tostring(result)))
	end
	return ok, result
end

--------------------------------------------------------------------------------
-- Instance Factory Helper
--------------------------------------------------------------------------------
function Utils.Create(className, props, children)
	local okNew, inst = pcall(Instance.new, className)
	if not okNew or not inst then
		Utils.RestoreIdentity()
		inst = Instance.new(className)
	end
	local parent = nil
	if props then
		for k, v in pairs(props) do
			if k == "Parent" then
				parent = v
			else
				local setOk = pcall(function()
					inst[k] = v
				end)
				if not setOk then
					Utils.RestoreIdentity()
					pcall(function()
						inst[k] = v
					end)
				end
			end
		end
	end
	if children then
		for _, child in ipairs(children) do
			if typeof(child) == "Instance" then
				local cOk = pcall(function()
					child.Parent = inst
				end)
				if not cOk then
					Utils.RestoreIdentity()
					child.Parent = inst
				end
			end
		end
	end
	if parent ~= nil then
		local pOk = pcall(function()
			inst.Parent = parent
		end)
		if not pOk then
			Utils.RestoreIdentity()
			inst.Parent = parent
		end
	end
	return inst
end

--------------------------------------------------------------------------------
-- Safe GUI Mounting (gethui -> CoreGui -> PlayerGui)
--------------------------------------------------------------------------------
function Utils.MountGui(screenGui)
	Utils.RestoreIdentity()
	-- 1. Try executor gethui()
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and typeof(hui) == "Instance" then
			local setOk = pcall(function()
				screenGui.Parent = hui
			end)
			if setOk and screenGui.Parent == hui then
				return hui
			end
		end
	end

	-- 2. Try syn.protect_gui / CoreGui
	if type(syn) == "table" and type(syn.protect_gui) == "function" then
		pcall(syn.protect_gui, screenGui)
	end
	local coreOk = pcall(function()
		screenGui.Parent = Utils.CoreGui
	end)
	if coreOk and screenGui.Parent == Utils.CoreGui then
		return Utils.CoreGui
	end

	-- 3. Fallback to LocalPlayer.PlayerGui
	local lp = Utils.Players.LocalPlayer
	if lp then
		local pg = lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 5)
		if pg then
			screenGui.Parent = pg
			return pg
		end
	end
	return nil
end

--------------------------------------------------------------------------------
-- Safe Font Application (Font.fromEnum with Enum.Font fallback)
--------------------------------------------------------------------------------
local FONT_FAMILY_ENUMS = {
	Gotham = {
		Regular = "Gotham",
		Medium = "GothamMedium",
		SemiBold = "GothamMedium",
		Bold = "GothamBold",
	},
	BuilderSans = {
		Regular = "BuilderSans",
		Medium = "BuilderSansMedium",
		SemiBold = "BuilderSansBold",
		Bold = "BuilderSansExtraBold",
	},
	Ubuntu = {
		Regular = "Ubuntu",
		Medium = "Ubuntu",
		SemiBold = "Ubuntu",
		Bold = "Ubuntu",
	},
	RobotoMono = {
		Regular = "RobotoMono",
		Medium = "RobotoMono",
		SemiBold = "RobotoMono",
		Bold = "RobotoMono",
	},
}

local FALLBACK_SOURCE_SANS = {
	Regular = Enum.Font.SourceSans,
	Medium = Enum.Font.SourceSansSemibold,
	SemiBold = Enum.Font.SourceSansSemibold,
	Bold = Enum.Font.SourceSansBold,
}

local WEIGHT_ENUMS = {
	Regular = Enum.FontWeight.Regular,
	Medium = Enum.FontWeight.Medium,
	SemiBold = Enum.FontWeight.SemiBold,
	Bold = Enum.FontWeight.Bold,
}

local function resolveEnumFont(enumName, weight)
	local ok, val = pcall(function()
		return Enum.Font[enumName]
	end)
	if ok and val ~= nil then
		return val
	end
	return FALLBACK_SOURCE_SANS[weight] or Enum.Font.Gotham
end

function Utils.ApplyFont(textObject, familyName, weightName)
	if not textObject then
		return
	end
	local weight = weightName or "Regular"
	local fam = FONT_FAMILY_ENUMS[familyName] or FONT_FAMILY_ENUMS.Gotham
	local enumName = fam[weight] or fam.Regular
	local enumFont = resolveEnumFont(enumName, weight)

	local fontFaceApplied = false
	if Font and type(Font.fromEnum) == "function" then
		local ok, face = pcall(function()
			local baseEnum = resolveEnumFont(fam.Regular, "Regular")
			local f = Font.fromEnum(baseEnum)
			local w = WEIGHT_ENUMS[weight]
			if w then
				f.Weight = w
			end
			return f
		end)
		if ok and face then
			local setOk = pcall(function()
				textObject.FontFace = face
			end)
			fontFaceApplied = setOk
		end
	end

	if not fontFaceApplied then
		pcall(function()
			textObject.Font = enumFont
		end)
	end
end

--------------------------------------------------------------------------------
-- Color Math & Formatting
--------------------------------------------------------------------------------
function Utils.Clamp(n, minVal, maxVal)
	if n < minVal then
		return minVal
	elseif n > maxVal then
		return maxVal
	end
	return n
end

function Utils.RoundStep(value, step, minVal, maxVal)
	local s = (step and step > 0) and step or 1
	local snapped = math.floor(((value - minVal) / s) + 0.5) * s + minVal
	snapped = Utils.Clamp(snapped, minVal, maxVal)
	-- Remove floating-point noise
	local mult = 10000
	snapped = math.floor(snapped * mult + 0.5) / mult
	return snapped
end

function Utils.InferDecimals(step)
	if not step or step >= 1 then
		return 0
	end
	local str = tostring(step)
	local dot = string.find(str, "%.")
	if not dot then
		return 0
	end
	return Utils.Clamp(#str - dot, 0, 4)
end

function Utils.FormatNumber(value, decimals, suffix)
	local d = decimals or 0
	local formatted
	if d <= 0 then
		formatted = string.format("%d", math.floor(value + 0.5))
	else
		formatted = string.format("%." .. tostring(d) .. "f", value)
	end
	if suffix and suffix ~= "" then
		return formatted .. suffix
	end
	return formatted
end

function Utils.ColorToHex(c)
	if typeof(c) ~= "Color3" then
		return "#FFFFFF"
	end
	local r = Utils.Clamp(math.floor(c.R * 255 + 0.5), 0, 255)
	local g = Utils.Clamp(math.floor(c.G * 255 + 0.5), 0, 255)
	local b = Utils.Clamp(math.floor(c.B * 255 + 0.5), 0, 255)
	return string.format("#%02X%02X%02X", r, g, b)
end

function Utils.HexToColor(hex)
	if type(hex) ~= "string" then
		return nil
	end
	local cleaned = hex:gsub("#", ""):gsub("%s+", "")
	if #cleaned == 3 then
		local r = cleaned:sub(1, 1)
		local g = cleaned:sub(2, 2)
		local b = cleaned:sub(3, 3)
		cleaned = r .. r .. g .. g .. b .. b
	end
	if #cleaned ~= 6 then
		return nil
	end
	local r = tonumber(cleaned:sub(1, 2), 16)
	local g = tonumber(cleaned:sub(3, 4), 16)
	local b = tonumber(cleaned:sub(5, 6), 16)
	if not (r and g and b) then
		return nil
	end
	return Color3.fromRGB(r, g, b)
end

function Utils.LerpColor(a, b, t)
	return a:Lerp(b, Utils.Clamp(t, 0, 1))
end

function Utils.Brighten(c, amount)
	return c:Lerp(Color3.new(1, 1, 1), Utils.Clamp(amount, 0, 1))
end

function Utils.Darken(c, amount)
	return c:Lerp(Color3.new(0, 0, 0), Utils.Clamp(amount, 0, 1))
end

function Utils.GetContrastText(bgColor)
	local lum = 0.2126 * bgColor.R + 0.7152 * bgColor.G + 0.0722 * bgColor.B
	if lum > 0.62 then
		return Color3.fromRGB(15, 17, 23)
	end
	return Color3.fromRGB(248, 250, 252)
end

function Utils.KeyCodeDisplayName(keyCode)
	if typeof(keyCode) ~= "EnumItem" or keyCode == Enum.KeyCode.Unknown then
		return "None"
	end
	local aliases = {
		Insert = "INS",
		Delete = "DEL",
		RightShift = "RShift",
		LeftShift = "LShift",
		RightControl = "RCtrl",
		LeftControl = "LCtrl",
		RightAlt = "RAlt",
		LeftAlt = "LAlt",
		PageUp = "PgUp",
		PageDown = "PgDn",
		BackSlash = "\\",
		Minus = "-",
		Equals = "=",
		LeftBracket = "[",
		RightBracket = "]",
		Semicolon = ";",
		Quote = "'",
		Comma = ",",
		Period = ".",
		Slash = "/",
		Backquote = "`",
		Space = "Space",
		Return = "Enter",
		Tab = "Tab",
	}
	return aliases[keyCode.Name] or keyCode.Name
end

--------------------------------------------------------------------------------
-- Serialization (JSON-safe Color3 & Enum.KeyCode)
--------------------------------------------------------------------------------
function Utils.SerializeValue(val)
	local t = typeof(val)
	if t == "Color3" then
		return {
			__rushType = "Color3",
			r = math.floor(val.R * 255 + 0.5),
			g = math.floor(val.G * 255 + 0.5),
			b = math.floor(val.B * 255 + 0.5),
		}
	elseif t == "EnumItem" then
		if val.EnumType == Enum.KeyCode then
			return {
				__rushType = "KeyCode",
				name = val.Name,
			}
		end
		return tostring(val.Name)
	elseif t == "table" then
		local out = {}
		for k, v in pairs(val) do
			if type(k) == "string" or type(k) == "number" then
				out[k] = Utils.SerializeValue(v)
			end
		end
		return out
	elseif t == "boolean" or t == "number" or t == "string" then
		return val
	end
	return nil
end

function Utils.DeserializeValue(val)
	if type(val) ~= "table" then
		return val
	end
	if val.__rushType == "Color3" then
		return Color3.fromRGB(
			tonumber(val.r) or 255,
			tonumber(val.g) or 255,
			tonumber(val.b) or 255
		)
	elseif val.__rushType == "KeyCode" then
		local ok, kc = pcall(function()
			return Enum.KeyCode[tostring(val.name)]
		end)
		if ok and kc then
			return kc
		end
		return Enum.KeyCode.Unknown
	end
	local out = {}
	for k, v in pairs(val) do
		out[k] = Utils.DeserializeValue(v)
	end
	return out
end

function Utils.JSONEncode(tbl)
	local ok, res = pcall(function()
		return Utils.HttpService:JSONEncode(Utils.SerializeValue(tbl))
	end)
	if ok then
		return res
	end
	return nil, res
end

function Utils.JSONDecode(str)
	if type(str) ~= "string" or str == "" then
		return nil, "Empty JSON string"
	end
	local ok, res = pcall(function()
		return Utils.HttpService:JSONDecode(str)
	end)
	if ok and type(res) == "table" then
		return Utils.DeserializeValue(res)
	end
	return nil, res
end

--------------------------------------------------------------------------------
-- Safe Executor Filesystem Helpers
--------------------------------------------------------------------------------
function Utils.HasFileSystem()
	return type(writefile) == "function" and type(readfile) == "function"
end

function Utils.EnsureFolder(folderPath)
	if type(isfolder) == "function" and type(makefolder) == "function" then
		local ok, exists = pcall(isfolder, folderPath)
		if ok and not exists then
			pcall(makefolder, folderPath)
		end
	elseif type(makefolder) == "function" then
		pcall(makefolder, folderPath)
	end
end

function Utils.WriteFile(path, content)
	if type(writefile) ~= "function" then
		return false, "Executor filesystem unavailable"
	end
	local ok, err = pcall(writefile, path, content)
	if not ok then
		return false, tostring(err)
	end
	return true, "Saved"
end

function Utils.ReadFile(path)
	if type(readfile) ~= "function" then
		return nil, "Executor filesystem unavailable"
	end
	if type(isfile) == "function" then
		local existsOk, exists = pcall(isfile, path)
		if existsOk and not exists then
			return nil, "Config file not found"
		end
	end
	local ok, data = pcall(readfile, path)
	if not ok then
		return nil, tostring(data)
	end
	return data, nil
end

function Utils.SetClipboard(text)
	local fn = setclipboard or toclipboard or (syn and syn.write_clipboard)
	if type(fn) == "function" then
		local ok = pcall(fn, tostring(text))
		return ok
	end
	return false
end

--------------------------------------------------------------------------------
-- Viewport-Clamped Smooth Dragging
--------------------------------------------------------------------------------
function Utils.MakeDraggable(handle, target, maid, onDragEnd)
	local dragging = false
	local moved = false
	local dragStart = nil
	local startPos = nil

	local function getViewport()
		local cam = workspace.CurrentCamera
		if cam then
			return cam.ViewportSize
		end
		return Vector2.new(1920, 1080)
	end

	maid:Connect(handle.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			dragStart = input.Position
			startPos = target.Position
		end
	end)

	maid:Connect(Utils.UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local delta = input.Position - dragStart
			if not moved then
				if math.abs(delta.X) < 3 and math.abs(delta.Y) < 3 then
					return
				end
				moved = true
			end
			local vp = getViewport()
			local absSize = target.AbsoluteSize
			local anchor = target.AnchorPoint

			local baseX = startPos.X.Scale * vp.X + startPos.X.Offset + delta.X
			local baseY = startPos.Y.Scale * vp.Y + startPos.Y.Offset + delta.Y

			local minX = anchor.X * absSize.X + 8
			local maxX = math.max(minX, vp.X - (1 - anchor.X) * absSize.X - 8)
			local minY = anchor.Y * absSize.Y + 8
			local maxY = math.max(minY, vp.Y - (1 - anchor.Y) * absSize.Y - 8)

			local clampedX = Utils.Clamp(baseX, minX, maxX)
			local clampedY = Utils.Clamp(baseY, minY, maxY)
			target.Position = UDim2.fromOffset(math.floor(clampedX + 0.5), math.floor(clampedY + 0.5))
		end
	end)

	maid:Connect(Utils.UserInputService.InputEnded, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if moved and onDragEnd then
				onDragEnd(target.Position)
			end
		end
	end)
end

--------------------------------------------------------------------------------
-- Subtle UI Sound Cues (optional, off by default unless enabled)
--------------------------------------------------------------------------------
local SOUND_PROFILES = {
	click = { id = "rbxassetid://6895079853", volume = 0.22, speed = 1.15 },
	toggle = { id = "rbxassetid://6895079853", volume = 0.25, speed = 1.35 },
	notify = { id = "rbxassetid://4590662766", volume = 0.25, speed = 1.05 },
	error = { id = "rbxassetid://4590657391", volume = 0.24, speed = 0.95 },
}

function Utils.PlayUISound(kind)
	local profile = SOUND_PROFILES[kind or "click"] or SOUND_PROFILES.click
	pcall(function()
		local s = Instance.new("Sound")
		s.SoundId = profile.id
		s.Volume = profile.volume
		s.PlaybackSpeed = profile.speed
		s.Parent = Utils.SoundService
		s:Play()
		task.delay(1.5, function()
			pcall(function()
				s:Destroy()
			end)
		end)
	end)
end

--------------------------------------------------------------------------------
-- Layered Ambient Drop Shadow (Zero External Image Dependencies)
--------------------------------------------------------------------------------
function Utils.AttachSoftShadow(parentFrame, radius)
	local r = radius or 14
	local container = Utils.Create("Frame", {
		Name = "SoftShadow",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = math.max(0, (parentFrame.ZIndex or 1) - 1),
		Parent = parentFrame,
	})

	local layers = {
		{ pad = 6, yOff = 2, alpha = 0.70 },
		{ pad = 14, yOff = 5, alpha = 0.82 },
		{ pad = 24, yOff = 9, alpha = 0.91 },
	}

	local created = {}
	for i, cfg in ipairs(layers) do
		local f = Utils.Create("Frame", {
			Name = "Shadow_" .. tostring(i),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = cfg.alpha,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, cfg.yOff),
			Size = UDim2.new(1, cfg.pad * 2, 1, cfg.pad * 2),
			ZIndex = container.ZIndex,
			Parent = container,
		})
		local c = Utils.Create("UICorner", {
			CornerRadius = UDim.new(0, r + math.floor(cfg.pad * 0.5)),
			Parent = f,
		})
		table.insert(created, { frame = f, corner = c, pad = cfg.pad, baseAlpha = cfg.alpha })
	end

	return {
		container = container,
		layers = created,
		SetRadius = function(_, newR)
			for _, l in ipairs(created) do
				l.corner.CornerRadius = UDim.new(0, math.max(2, math.floor(newR + l.pad * 0.5)))
			end
		end,
		SetIntensity = function(_, mult)
			local m = Utils.Clamp(mult, 0, 1.5)
			for _, l in ipairs(created) do
				local opacity = (1 - l.baseAlpha) * m
				l.frame.BackgroundTransparency = Utils.Clamp(1 - opacity, 0.2, 1)
			end
		end,
	}
end

return Utils
