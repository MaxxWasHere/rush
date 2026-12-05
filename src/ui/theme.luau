-- src/ui/theme.luau
-- Reactive Theme Registry & 8 Curated Obsidian-Glass Luxury Presets.
-- Updates every bound component live in real time without rebuilding the UI.

local requireModule = _G.__RUSH_REQUIRE
local Utils = requireModule("ui/utils")

local Theme = {}
Theme.__index = Theme

--------------------------------------------------------------------------------
-- 8 Curated Luxury Presets
--------------------------------------------------------------------------------
Theme.PresetOrder = {
	"Obsidian Violet",
	"Midnight Cyan",
	"Crimson Carbon",
	"Emerald Aurora",
	"Rose Quartz",
	"Solar Amber",
	"Arctic Frost",
	"Monochrome Noir",
}

Theme.Presets = {
	["Obsidian Violet"] = {
		primary = Color3.fromRGB(139, 92, 246),
		secondary = Color3.fromRGB(192, 132, 252),
		background = Color3.fromRGB(10, 11, 16),
		surface = Color3.fromRGB(15, 17, 25),
		card = Color3.fromRGB(21, 24, 35),
		text = Color3.fromRGB(242, 244, 252),
	},
	["Midnight Cyan"] = {
		primary = Color3.fromRGB(6, 182, 212),
		secondary = Color3.fromRGB(56, 189, 248),
		background = Color3.fromRGB(8, 13, 20),
		surface = Color3.fromRGB(12, 19, 29),
		card = Color3.fromRGB(17, 27, 40),
		text = Color3.fromRGB(238, 247, 255),
	},
	["Crimson Carbon"] = {
		primary = Color3.fromRGB(244, 63, 94),
		secondary = Color3.fromRGB(251, 113, 133),
		background = Color3.fromRGB(13, 9, 11),
		surface = Color3.fromRGB(20, 14, 17),
		card = Color3.fromRGB(28, 20, 24),
		text = Color3.fromRGB(252, 242, 244),
	},
	["Emerald Aurora"] = {
		primary = Color3.fromRGB(16, 185, 129),
		secondary = Color3.fromRGB(52, 211, 153),
		background = Color3.fromRGB(8, 15, 13),
		surface = Color3.fromRGB(12, 22, 19),
		card = Color3.fromRGB(18, 32, 27),
		text = Color3.fromRGB(238, 252, 246),
	},
	["Rose Quartz"] = {
		primary = Color3.fromRGB(236, 72, 153),
		secondary = Color3.fromRGB(249, 168, 212),
		background = Color3.fromRGB(16, 10, 14),
		surface = Color3.fromRGB(24, 15, 22),
		card = Color3.fromRGB(34, 22, 31),
		text = Color3.fromRGB(253, 242, 248),
	},
	["Solar Amber"] = {
		primary = Color3.fromRGB(245, 158, 11),
		secondary = Color3.fromRGB(251, 191, 36),
		background = Color3.fromRGB(15, 12, 8),
		surface = Color3.fromRGB(23, 18, 12),
		card = Color3.fromRGB(32, 26, 18),
		text = Color3.fromRGB(254, 249, 238),
	},
	["Arctic Frost"] = {
		primary = Color3.fromRGB(125, 180, 252),
		secondary = Color3.fromRGB(214, 236, 255),
		background = Color3.fromRGB(11, 16, 23),
		surface = Color3.fromRGB(16, 24, 35),
		card = Color3.fromRGB(23, 34, 48),
		text = Color3.fromRGB(242, 248, 255),
	},
	["Monochrome Noir"] = {
		primary = Color3.fromRGB(228, 228, 231),
		secondary = Color3.fromRGB(161, 161, 170),
		background = Color3.fromRGB(9, 9, 11),
		surface = Color3.fromRGB(16, 16, 19),
		card = Color3.fromRGB(24, 24, 29),
		text = Color3.fromRGB(250, 250, 250),
	},
}

Theme.RarityColors = {
	common = Color3.fromRGB(148, 163, 184),
	uncommon = Color3.fromRGB(34, 197, 94),
	rare = Color3.fromRGB(59, 130, 246),
	epic = Color3.fromRGB(168, 85, 247),
	legendary = Color3.fromRGB(245, 158, 11),
	mythic = Color3.fromRGB(244, 63, 94),
	abyssal = Color3.fromRGB(124, 58, 237),
	limited = Color3.fromRGB(251, 146, 60),
	exotic = Color3.fromRGB(6, 182, 212),
}

Theme.DefaultSettings = {
	preset = "Obsidian Violet",
	accentGradient = true,
	opacity = 0.08, -- 0.0 = solid, 0.45 = very glassy
	cornerRadius = 12, -- 4..16 px
	uiScale = 1.0, -- 0.75..1.30
	fontFamily = "Gotham", -- Gotham | BuilderSans | Ubuntu | RobotoMono
	strokeIntensity = 0.72, -- 0.0..1.0
	blurEnabled = true,
	blurSize = 10, -- 0..24
	animSpeed = "Smooth", -- Snappy | Smooth | Instant
}

local function deriveTokens(state)
	local bg = state.background
	local card = state.card
	local text = state.text
	local primary = state.primary
	local secondary = state.secondary

	state.surface = state.surface or Utils.LerpColor(bg, card, 0.5)
	state.elevated = Utils.Brighten(card, 0.065)
	state.inputBg = Utils.Darken(card, 0.16)
	state.hoverBg = Utils.Brighten(card, 0.10)
	state.textMuted = Utils.LerpColor(text, bg, 0.44)
	state.textDim = Utils.LerpColor(text, bg, 0.62)
	state.accentContrast = Utils.GetContrastText(primary)
	state.border = Utils.LerpColor(card, Color3.fromRGB(255, 255, 255), 0.14)
	state.borderAccent = Utils.LerpColor(primary, secondary, 0.35)
	state.accentSoft = Utils.LerpColor(card, primary, 0.18)

	-- Semantic status colors (harmonized with obsidian surfaces)
	state.success = Color3.fromRGB(16, 185, 129)
	state.warning = Color3.fromRGB(245, 158, 11)
	state.danger = Color3.fromRGB(244, 63, 94)
	state.info = primary

	return state
end

function Theme.New(initialPresetOrTable)
	local self = setmetatable({
		_state = {},
		_bindings = {},
		_listeners = {},
		_root = nil,
		_destroyed = false,
	}, Theme)

	-- Start with defaults
	for k, v in pairs(Theme.DefaultSettings) do
		self._state[k] = v
	end
	local defaultPreset = Theme.Presets["Obsidian Violet"]
	for k, v in pairs(defaultPreset) do
		self._state[k] = v
	end
	deriveTokens(self._state)

	if initialPresetOrTable ~= nil then
		self:Apply(initialPresetOrTable, true)
	end

	return self
end

function Theme:Get()
	return self._state
end

function Theme:GetRarityColor(rarityName)
	if type(rarityName) ~= "string" then
		return self._state.primary
	end
	local key = string.lower(rarityName)
	if key == "custom" then
		return self._state.primary
	end
	return Theme.RarityColors[key] or self._state.primary
end

function Theme:GetAccentSequence()
	local s = self._state
	if s.accentGradient then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, s.primary),
			ColorSequenceKeypoint.new(1, s.secondary),
		})
	end
	return ColorSequence.new(s.primary)
end

function Theme:GetBorderGradientSequence()
	local s = self._state
	local topColor = Utils.LerpColor(s.border, s.primary, 0.25 * s.strokeIntensity)
	local midColor = Utils.LerpColor(s.border, s.secondary, 0.12 * s.strokeIntensity)
	local botColor = Utils.Darken(s.border, 0.22)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor),
		ColorSequenceKeypoint.new(0.45, midColor),
		ColorSequenceKeypoint.new(1, botColor),
	})
end

function Theme:GetStrokeTransparency(baseAlpha)
	local base = baseAlpha or 0.72
	local intensity = Utils.Clamp(self._state.strokeIntensity, 0, 1)
	if intensity <= 0.01 then
		return 1
	end
	-- Higher intensity => lower transparency (more visible glow rim)
	local opacity = (1 - base) * (0.35 + intensity * 0.95)
	return Utils.Clamp(1 - opacity, 0.08, 0.98)
end

function Theme:GetSurfaceTransparency(layer)
	local op = Utils.Clamp(self._state.opacity, 0, 0.45)
	if layer == "window" then
		return op
	elseif layer == "sidebar" then
		return Utils.Clamp(op * 0.75 + 0.02, 0, 0.5)
	elseif layer == "card" then
		return Utils.Clamp(op * 0.65 + 0.04, 0, 0.55)
	elseif layer == "elevated" then
		return Utils.Clamp(op * 0.45 + 0.04, 0, 0.5)
	elseif layer == "hud" then
		return Utils.Clamp(op * 0.7 + 0.06, 0.04, 0.5)
	end
	return op
end

function Theme:GetCornerRadius(scale)
	local base = Utils.Clamp(self._state.cornerRadius or 12, 2, 20)
	local scaled = math.floor(base * (scale or 1) + 0.5)
	return UDim.new(0, math.max(2, scaled))
end

--------------------------------------------------------------------------------
-- Live Binding System
--------------------------------------------------------------------------------
function Theme:Bind(instance, updaterFn)
	if not instance or type(updaterFn) ~= "function" then
		return
	end
	local entry = {
		instance = instance,
		updater = updaterFn,
	}
	table.insert(self._bindings, entry)
	-- Apply immediately
	pcall(updaterFn, instance, self._state, self)
	return entry
end

function Theme:BindProps(instance, propTokenMap)
	return self:Bind(instance, function(inst, state)
		for prop, token in pairs(propTokenMap) do
			local val = state[token]
			if val ~= nil then
				inst[prop] = val
			end
		end
	end)
end

function Theme:BindCorner(uiCorner, scale)
	return self:Bind(uiCorner, function(corner, _, tm)
		corner.CornerRadius = tm:GetCornerRadius(scale or 1)
	end)
end

function Theme:BindStroke(uiStroke, mode, baseAlpha)
	return self:Bind(uiStroke, function(stroke, state, tm)
		if mode == "accent" then
			stroke.Color = state.primary
			stroke.Transparency = tm:GetStrokeTransparency(baseAlpha or 0.42)
		elseif mode == "subtle" then
			stroke.Color = state.border
			stroke.Transparency = tm:GetStrokeTransparency(baseAlpha or 0.78)
		else
			stroke.Color = state.border
			stroke.Transparency = tm:GetStrokeTransparency(baseAlpha or 0.68)
		end
	end)
end

function Theme:BindAccentGradient(uiGradient)
	return self:Bind(uiGradient, function(grad, _, tm)
		grad.Color = tm:GetAccentSequence()
	end)
end

function Theme:BindText(textObj, colorToken, weightName, forceMono)
	return self:Bind(textObj, function(obj, state)
		local col = state[colorToken or "text"]
		if col then
			obj.TextColor3 = col
		end
		Utils.ApplyFont(obj, forceMono and "RobotoMono" or state.fontFamily, weightName or "Regular")
	end)
end

function Theme:OnChange(callback)
	if type(callback) ~= "function" then
		return function() end
	end
	table.insert(self._listeners, callback)
	return function()
		for i = #self._listeners, 1, -1 do
			if self._listeners[i] == callback then
				table.remove(self._listeners, i)
				break
			end
		end
	end
end

--------------------------------------------------------------------------------
-- State Mutation & Live Broadcast
--------------------------------------------------------------------------------
function Theme:Apply(presetNameOrTable, silent)
	if self._destroyed then
		return
	end
	if type(presetNameOrTable) == "string" then
		local preset = Theme.Presets[presetNameOrTable]
		if preset then
			self._state.preset = presetNameOrTable
			for k, v in pairs(preset) do
				self._state[k] = v
			end
		end
	elseif type(presetNameOrTable) == "table" then
		if type(presetNameOrTable.preset) == "string" and Theme.Presets[presetNameOrTable.preset] then
			self._state.preset = presetNameOrTable.preset
			for k, v in pairs(Theme.Presets[presetNameOrTable.preset]) do
				self._state[k] = v
			end
		end
		for k, v in pairs(presetNameOrTable) do
			if v ~= nil then
				self._state[k] = v
			end
		end
		-- Auto-adjust surface if background & card changed without explicit surface
		if presetNameOrTable.background ~= nil or presetNameOrTable.card ~= nil then
			if presetNameOrTable.surface == nil then
				self._state.surface = Utils.LerpColor(self._state.background, self._state.card, 0.48)
			end
		end
	end

	deriveTokens(self._state)
	if not silent then
		self:Refresh()
	end
end

function Theme:SetProperty(key, value)
	if self._destroyed then
		return
	end
	self._state[key] = value
	if key == "background" or key == "card" then
		self._state.surface = Utils.LerpColor(self._state.background, self._state.card, 0.48)
	end
	deriveTokens(self._state)
	self:Refresh()
end

function Theme:ResetDefaults()
	for k, v in pairs(Theme.DefaultSettings) do
		self._state[k] = v
	end
	for k, v in pairs(Theme.Presets["Obsidian Violet"]) do
		self._state[k] = v
	end
	deriveTokens(self._state)
	self:Refresh()
end

function Theme:ExportState()
	local s = self._state
	return {
		preset = s.preset,
		primary = s.primary,
		secondary = s.secondary,
		background = s.background,
		surface = s.surface,
		card = s.card,
		text = s.text,
		accentGradient = s.accentGradient,
		opacity = s.opacity,
		cornerRadius = s.cornerRadius,
		uiScale = s.uiScale,
		fontFamily = s.fontFamily,
		strokeIntensity = s.strokeIntensity,
		blurEnabled = s.blurEnabled,
		blurSize = s.blurSize,
		animSpeed = s.animSpeed,
	}
end

function Theme:SetRoot(rootInstance)
	self._root = rootInstance
end

function Theme:Refresh()
	if self._destroyed then
		return
	end
	Utils.RestoreIdentity()
	local root = self._root
	local alive = {}
	for _, entry in ipairs(self._bindings) do
		local inst = entry.instance
		local isAlive = false
		if inst ~= nil then
			if root ~= nil then
				isAlive = inst:IsDescendantOf(root) or inst == root
			else
				isAlive = inst.Parent ~= nil
			end
		end
		if isAlive then
			pcall(entry.updater, inst, self._state, self)
			table.insert(alive, entry)
		end
	end
	self._bindings = alive

	for _, fn in ipairs(self._listeners) do
		Utils.SafeCall("Theme:OnChange", fn, self._state)
	end
end

function Theme:Destroy()
	self._destroyed = true
	self._bindings = {}
	self._listeners = {}
end

return Theme
