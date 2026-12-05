-- ============================================================================
-- Rush Hub | Self-Contained Client-Only Luau Bundle
-- Built: 2026-12-04 23:39:06 UTC
-- Modules: 21 (+ src/main.luau entry)
-- Strict Client-Only: Visuals, UI Studio & Client-Only Skin/Wrap Display
-- ============================================================================

local __MODULES = {}
local __ALIASES = {}
local __CACHE = {}
local __LOADING = {}
local __NIL_SENTINEL = {}

local function __NORMALIZE(name)
	local key = tostring(name or "")
	key = string.gsub(key, "\\", "/")
	key = string.gsub(key, "^%./+", "")
	key = string.gsub(key, "%.luau$", "")
	key = string.gsub(key, "/+$", "")
	return key
end

local function __REQUIRE(name)
	local key = __NORMALIZE(name)
	local resolved = __ALIASES[key] or key
	if not __MODULES[resolved] and __MODULES[resolved .. "/init"] then
		resolved = resolved .. "/init"
	end

	local factory = __MODULES[resolved]
	if not factory then
		error(string.format("[Rush] Module not found: '%s' (resolved: '%s')", tostring(name), tostring(resolved)), 2)
	end

	local cached = __CACHE[resolved]
	if cached ~= nil then
		if cached == __NIL_SENTINEL then
			return nil
		end
		return cached
	end

	if __LOADING[resolved] then
		error(string.format("[Rush] Circular module dependency detected: '%s'", tostring(resolved)), 2)
	end

	__LOADING[resolved] = true
	local ok, result = xpcall(function()
		return factory(__REQUIRE)
	end, function(err)
		if debug and debug.traceback then
			return debug.traceback(tostring(err), 2)
		end
		return tostring(err)
	end)
	__LOADING[resolved] = nil

	if not ok then
		error(string.format("[Rush] Error loading module '%s':\n%s", tostring(resolved), tostring(result)), 2)
	end

	if result == nil then
		__CACHE[resolved] = __NIL_SENTINEL
	else
		__CACHE[resolved] = result
	end
	return result
end

_G.__RUSH_REQUIRE = __REQUIRE
-- [RUSH MODULE: modules/atmosphere]
__MODULES["modules/atmosphere"] = function(...)
-- Rush Client Modules: Visuals & Atmosphere Studio
-- Strictly client-side Lighting, Atmosphere, Post-Processing & Skybox studio.
-- Full original-state snapshot & 100% reversible restore on disable/reset/cleanup.

local requireModule = _G.__RUSH_REQUIRE
local Util = requireModule("modules/util")

local Atmosphere = {}

local Lighting = Util.GetService("Lighting")
local RunService = Util.GetService("RunService")

local maid = Util.NewMaid()
local mounted = false
local windowRef = nil
local isApplyingProgrammatically = false

-- Captured original Lighting state (snapshotted once before any modifications)
local snapshot = nil
local rushBloom = nil
local rushColorCorrection = nil
local rushAtmosphere = nil
local rushSky = nil

-- Curated World / Lighting Presets
local PRESET_NAMES = {
	"Default",
	"Cyberpunk Neon",
	"Golden Hour",
	"Midnight Obsidian",
	"Clean Competitive",
	"Pastel Dream",
	"Arctic Mist",
}

local SKYBOX_NAMES = {
	"Original",
	"Clean Day",
	"Sunset Horizon",
	"Midnight Starfield",
	"Cyber Dusk",
	"Arctic Clear",
	"Pastel Horizon",
	"Deep Space",
}

local SKYBOX_CONFIGS = {
	["Clean Day"] = {
		CelestialBodiesShown = true,
		StarCount = 1200,
		SunAngularSize = 14,
		MoonAngularSize = 11,
		UseDefaultTextures = true,
		AtmoDecay = Color3.fromRGB(106, 134, 178),
		AtmoGlare = 0.15,
	},
	["Sunset Horizon"] = {
		CelestialBodiesShown = true,
		StarCount = 1800,
		SunAngularSize = 24,
		MoonAngularSize = 12,
		UseDefaultTextures = true,
		AtmoDecay = Color3.fromRGB(168, 72, 48),
		AtmoGlare = 0.65,
	},
	["Midnight Starfield"] = {
		CelestialBodiesShown = true,
		StarCount = 5000,
		SunAngularSize = 10,
		MoonAngularSize = 18,
		UseDefaultTextures = true,
		AtmoDecay = Color3.fromRGB(18, 24, 48),
		AtmoGlare = 0.05,
	},
	["Cyber Dusk"] = {
		CelestialBodiesShown = true,
		StarCount = 4200,
		SunAngularSize = 18,
		MoonAngularSize = 20,
		UseDefaultTextures = true,
		AtmoDecay = Color3.fromRGB(118, 34, 168),
		AtmoGlare = 0.45,
	},
	["Arctic Clear"] = {
		CelestialBodiesShown = true,
		StarCount = 2400,
		SunAngularSize = 16,
		MoonAngularSize = 13,
		UseDefaultTextures = true,
		AtmoDecay = Color3.fromRGB(122, 168, 214),
		AtmoGlare = 0.25,
	},
	["Pastel Horizon"] = {
		CelestialBodiesShown = true,
		StarCount = 2800,
		SunAngularSize = 20,
		MoonAngularSize = 14,
		UseDefaultTextures = true,
		AtmoDecay = Color3.fromRGB(214, 146, 206),
		AtmoGlare = 0.4,
	},
	["Deep Space"] = {
		CelestialBodiesShown = true,
		StarCount = 5000,
		SunAngularSize = 6,
		MoonAngularSize = 22,
		UseDefaultTextures = false, -- Minimal dark void + dense crisp stars
		AtmoDecay = Color3.fromRGB(8, 10, 22),
		AtmoGlare = 0.0,
	},
}

local PRESETS = {
	["Cyberpunk Neon"] = {
		ClockTime = 21.4,
		TimeLock = true,
		Brightness = 2.2,
		ExposureCompensation = 0.15,
		Ambient = Color3.fromRGB(52, 24, 84),
		OutdoorAmbient = Color3.fromRGB(40, 56, 102),
		CCEnabled = true,
		CCSaturation = 0.34,
		CCContrast = 0.14,
		CCTint = Color3.fromRGB(238, 222, 255),
		BloomEnabled = true,
		BloomIntensity = 0.85,
		BloomThreshold = 1.08,
		BloomSize = 28,
		AtmoEnabled = true,
		ClearFog = false,
		AtmoDensity = 0.28,
		AtmoHaze = 2.4,
		FogColor = Color3.fromRGB(112, 54, 184),
		Skybox = "Cyber Dusk",
	},
	["Golden Hour"] = {
		ClockTime = 17.55,
		TimeLock = true,
		Brightness = 2.6,
		ExposureCompensation = 0.2,
		Ambient = Color3.fromRGB(118, 78, 52),
		OutdoorAmbient = Color3.fromRGB(156, 112, 76),
		CCEnabled = true,
		CCSaturation = 0.24,
		CCContrast = 0.08,
		CCTint = Color3.fromRGB(255, 238, 218),
		BloomEnabled = true,
		BloomIntensity = 0.65,
		BloomThreshold = 1.2,
		BloomSize = 32,
		AtmoEnabled = true,
		ClearFog = false,
		AtmoDensity = 0.25,
		AtmoHaze = 1.9,
		FogColor = Color3.fromRGB(248, 184, 126),
		Skybox = "Sunset Horizon",
	},
	["Midnight Obsidian"] = {
		ClockTime = 0.6,
		TimeLock = true,
		Brightness = 1.4,
		ExposureCompensation = 0.05,
		Ambient = Color3.fromRGB(26, 30, 48),
		OutdoorAmbient = Color3.fromRGB(36, 44, 68),
		CCEnabled = true,
		CCSaturation = -0.05,
		CCContrast = 0.15,
		CCTint = Color3.fromRGB(224, 234, 255),
		BloomEnabled = true,
		BloomIntensity = 0.5,
		BloomThreshold = 1.3,
		BloomSize = 24,
		AtmoEnabled = true,
		ClearFog = false,
		AtmoDensity = 0.3,
		AtmoHaze = 1.6,
		FogColor = Color3.fromRGB(24, 32, 56),
		Skybox = "Midnight Starfield",
	},
	["Clean Competitive"] = {
		ClockTime = 13.5,
		TimeLock = true,
		Brightness = 2.4,
		ExposureCompensation = 0.1,
		Ambient = Color3.fromRGB(132, 136, 144),
		OutdoorAmbient = Color3.fromRGB(148, 152, 160),
		CCEnabled = true,
		CCSaturation = 0.08,
		CCContrast = 0.06,
		CCTint = Color3.fromRGB(255, 255, 255),
		BloomEnabled = false,
		BloomIntensity = 0.2,
		BloomThreshold = 1.8,
		BloomSize = 18,
		AtmoEnabled = true,
		ClearFog = true,
		AtmoDensity = 0.0,
		AtmoHaze = 0.0,
		FogColor = Color3.fromRGB(210, 224, 240),
		Skybox = "Clean Day",
	},
	["Pastel Dream"] = {
		ClockTime = 16.4,
		TimeLock = true,
		Brightness = 2.5,
		ExposureCompensation = 0.22,
		Ambient = Color3.fromRGB(146, 124, 168),
		OutdoorAmbient = Color3.fromRGB(178, 148, 178),
		CCEnabled = true,
		CCSaturation = 0.2,
		CCContrast = -0.04,
		CCTint = Color3.fromRGB(255, 234, 248),
		BloomEnabled = true,
		BloomIntensity = 0.72,
		BloomThreshold = 1.15,
		BloomSize = 36,
		AtmoEnabled = true,
		ClearFog = false,
		AtmoDensity = 0.24,
		AtmoHaze = 2.2,
		FogColor = Color3.fromRGB(238, 198, 240),
		Skybox = "Pastel Horizon",
	},
	["Arctic Mist"] = {
		ClockTime = 9.8,
		TimeLock = true,
		Brightness = 2.3,
		ExposureCompensation = 0.12,
		Ambient = Color3.fromRGB(98, 128, 156),
		OutdoorAmbient = Color3.fromRGB(130, 162, 188),
		CCEnabled = true,
		CCSaturation = -0.08,
		CCContrast = 0.08,
		CCTint = Color3.fromRGB(228, 244, 255),
		BloomEnabled = true,
		BloomIntensity = 0.45,
		BloomThreshold = 1.38,
		BloomSize = 26,
		AtmoEnabled = true,
		ClearFog = false,
		AtmoDensity = 0.34,
		AtmoHaze = 2.6,
		FogColor = Color3.fromRGB(196, 226, 246),
		Skybox = "Arctic Clear",
	},
}

local DEFAULT_SKY_PROPS = nil
local function getDefaultSkyTextures()
	if DEFAULT_SKY_PROPS then
		return DEFAULT_SKY_PROPS
	end
	local temp = Instance.new("Sky")
	DEFAULT_SKY_PROPS = {
		SkyboxBk = temp.SkyboxBk,
		SkyboxDn = temp.SkyboxDn,
		SkyboxFt = temp.SkyboxFt,
		SkyboxLf = temp.SkyboxLf,
		SkyboxRt = temp.SkyboxRt,
		SkyboxUp = temp.SkyboxUp,
		SunTextureId = temp.SunTextureId,
		MoonTextureId = temp.MoonTextureId,
	}
	temp:Destroy()
	return DEFAULT_SKY_PROPS
end

local LIGHTING_PROPS = {
	"ClockTime",
	"Brightness",
	"ExposureCompensation",
	"Ambient",
	"OutdoorAmbient",
	"FogColor",
	"FogStart",
	"FogEnd",
	"ColorShift_Top",
	"ColorShift_Bottom",
	"EnvironmentDiffuseScale",
	"EnvironmentSpecularScale",
}

local SKY_PROPS = {
	"SkyboxBk",
	"SkyboxDn",
	"SkyboxFt",
	"SkyboxLf",
	"SkyboxRt",
	"SkyboxUp",
	"SunTextureId",
	"MoonTextureId",
	"StarCount",
	"CelestialBodiesShown",
	"SunAngularSize",
	"MoonAngularSize",
}

local ATMO_PROPS = {
	"Density",
	"Offset",
	"Color",
	"Decay",
	"Glare",
	"Haze",
}

-- Current module state
local state = {
	Enabled = false,
	Preset = "Default",
	ClockTime = 14,
	TimeLock = false,
	Brightness = 2,
	ExposureCompensation = 0,
	Ambient = Color3.fromRGB(128, 128, 128),
	OutdoorAmbient = Color3.fromRGB(128, 128, 128),
	CCEnabled = false,
	CCSaturation = 0,
	CCContrast = 0,
	CCTint = Color3.fromRGB(255, 255, 255),
	BloomEnabled = false,
	BloomIntensity = 0.5,
	BloomThreshold = 1.2,
	BloomSize = 24,
	AtmoEnabled = false,
	ClearFog = false,
	AtmoDensity = 0.25,
	AtmoHaze = 1.5,
	FogColor = Color3.fromRGB(192, 212, 232),
	Skybox = "Original",
}

local controls = {}

local PROTECTED_LIGHTING_NAMES = {
	__RecoverStreak_Blur = true,
	ScopeDOF = true,
	__Menu_Shade = true,
}

local function isProtectedLightingEffect(inst)
	if not inst then
		return true
	end
	if Util.IsRushOwned(inst) then
		return true
	end
	local name = inst.Name
	if PROTECTED_LIGHTING_NAMES[name] then
		return true
	end
	if type(name) == "string" and string.sub(name, 1, 2) == "__" then
		return true
	end
	return false
end

local function captureSnapshot()
	if snapshot or not Lighting then
		return
	end
	local s = {
		Lighting = {},
		Atmospheres = {},
		Skies = {},
		ColorCorrections = {},
		Blooms = {},
	}
	for _, prop in ipairs(LIGHTING_PROPS) do
		local ok, val = Util.SafeGet(Lighting, prop)
		if ok then
			s.Lighting[prop] = val
		end
	end

	for _, child in ipairs(Lighting:GetChildren()) do
		if not isProtectedLightingEffect(child) then
			if child:IsA("Atmosphere") then
				local props = {}
				for _, p in ipairs(ATMO_PROPS) do
					local ok, v = Util.SafeGet(child, p)
					if ok then
						props[p] = v
					end
				end
				table.insert(s.Atmospheres, { Instance = child, Props = props })
			elseif child:IsA("Sky") then
				local props = {}
				for _, p in ipairs(SKY_PROPS) do
					local ok, v = Util.SafeGet(child, p)
					if ok then
						props[p] = v
					end
				end
				table.insert(s.Skies, { Instance = child, Props = props })
			elseif child:IsA("ColorCorrectionEffect") then
				local ok, enabled = Util.SafeGet(child, "Enabled")
				table.insert(s.ColorCorrections, { Instance = child, Enabled = ok and enabled or false })
			elseif child:IsA("BloomEffect") then
				local ok, enabled = Util.SafeGet(child, "Enabled")
				table.insert(s.Blooms, { Instance = child, Enabled = ok and enabled or false })
			end
		end
	end

	snapshot = s

	-- Seed initial state from the live game's original Lighting so sliders start naturally
	if s.Lighting.ClockTime ~= nil then
		state.ClockTime = Util.Round(s.Lighting.ClockTime, 0.1)
	end
	if s.Lighting.Brightness ~= nil then
		state.Brightness = Util.Round(s.Lighting.Brightness, 0.05)
	end
	if s.Lighting.ExposureCompensation ~= nil then
		state.ExposureCompensation = Util.Round(s.Lighting.ExposureCompensation, 0.05)
	end
	if typeof(s.Lighting.Ambient) == "Color3" then
		state.Ambient = s.Lighting.Ambient
	end
	if typeof(s.Lighting.OutdoorAmbient) == "Color3" then
		state.OutdoorAmbient = s.Lighting.OutdoorAmbient
	end
	if typeof(s.Lighting.FogColor) == "Color3" then
		state.FogColor = s.Lighting.FogColor
	end
	if #s.Atmospheres > 0 then
		local first = s.Atmospheres[1].Props
		if first.Density ~= nil then
			state.AtmoDensity = Util.Round(first.Density, 0.01)
		end
		if first.Haze ~= nil then
			state.AtmoHaze = Util.Round(first.Haze, 0.1)
		end
		if typeof(first.Color) == "Color3" then
			state.FogColor = first.Color
		end
	end
end

local function destroyRushEffects()
	if rushBloom then
		pcall(function()
			rushBloom:Destroy()
		end)
		rushBloom = nil
	end
	if rushColorCorrection then
		pcall(function()
			rushColorCorrection:Destroy()
		end)
		rushColorCorrection = nil
	end
	if rushAtmosphere then
		pcall(function()
			rushAtmosphere:Destroy()
		end)
		rushAtmosphere = nil
	end
	if rushSky then
		pcall(function()
			rushSky:Destroy()
		end)
		rushSky = nil
	end
end

local function restoreOriginalSkies()
	if rushSky then
		pcall(function()
			rushSky:Destroy()
		end)
		rushSky = nil
	end
	if not snapshot then
		return
	end
	for _, entry in ipairs(snapshot.Skies) do
		local inst = entry.Instance
		if inst and inst.Parent then
			for prop, val in pairs(entry.Props) do
				Util.SafeSet(inst, prop, val)
			end
		end
	end
end

local function restoreOriginalAtmospheres()
	if rushAtmosphere then
		pcall(function()
			rushAtmosphere:Destroy()
		end)
		rushAtmosphere = nil
	end
	if not snapshot then
		return
	end
	for _, entry in ipairs(snapshot.Atmospheres) do
		local inst = entry.Instance
		if inst and inst.Parent then
			for prop, val in pairs(entry.Props) do
				Util.SafeSet(inst, prop, val)
			end
		end
	end
	if snapshot.Lighting.FogStart ~= nil then
		Util.SafeSet(Lighting, "FogStart", snapshot.Lighting.FogStart)
	end
	if snapshot.Lighting.FogEnd ~= nil then
		Util.SafeSet(Lighting, "FogEnd", snapshot.Lighting.FogEnd)
	end
	if snapshot.Lighting.FogColor ~= nil then
		Util.SafeSet(Lighting, "FogColor", snapshot.Lighting.FogColor)
	end
end

local function restoreOriginalPostEffects()
	if rushColorCorrection then
		Util.SafeSet(rushColorCorrection, "Enabled", false)
	end
	if rushBloom then
		Util.SafeSet(rushBloom, "Enabled", false)
	end
	if not snapshot then
		return
	end
	for _, entry in ipairs(snapshot.ColorCorrections) do
		if entry.Instance and entry.Instance.Parent then
			Util.SafeSet(entry.Instance, "Enabled", entry.Enabled)
		end
	end
	for _, entry in ipairs(snapshot.Blooms) do
		if entry.Instance and entry.Instance.Parent then
			Util.SafeSet(entry.Instance, "Enabled", entry.Enabled)
		end
	end
end

local function restoreAllLighting()
	if not Lighting or not snapshot then
		destroyRushEffects()
		return
	end
	for prop, val in pairs(snapshot.Lighting) do
		Util.SafeSet(Lighting, prop, val)
	end
	restoreOriginalAtmospheres()
	restoreOriginalSkies()
	restoreOriginalPostEffects()
	destroyRushEffects()
end

local function ensureRushColorCorrection()
	if not Lighting then
		return nil
	end
	if rushColorCorrection and rushColorCorrection.Parent == Lighting then
		return rushColorCorrection
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "__Rush_CC"
	pcall(function()
		cc:SetAttribute("RushOwned", true)
	end)
	cc.Parent = Lighting
	rushColorCorrection = cc
	return cc
end

local function ensureRushBloom()
	if not Lighting then
		return nil
	end
	if rushBloom and rushBloom.Parent == Lighting then
		return rushBloom
	end
	local b = Instance.new("BloomEffect")
	b.Name = "__Rush_Bloom"
	pcall(function()
		b:SetAttribute("RushOwned", true)
	end)
	b.Parent = Lighting
	rushBloom = b
	return b
end

local function getOrCreateAtmosphereTarget()
	if not Lighting then
		return nil
	end
	if snapshot and #snapshot.Atmospheres > 0 then
		local first = snapshot.Atmospheres[1].Instance
		if first and first.Parent == Lighting then
			return first
		end
	end
	if rushAtmosphere and rushAtmosphere.Parent == Lighting then
		return rushAtmosphere
	end
	local atmo = Instance.new("Atmosphere")
	atmo.Name = "__Rush_Atmo"
	pcall(function()
		atmo:SetAttribute("RushOwned", true)
	end)
	atmo.Parent = Lighting
	rushAtmosphere = atmo
	return atmo
end

local function getOrCreateSkyTarget()
	if not Lighting then
		return nil
	end
	if snapshot and #snapshot.Skies > 0 then
		local first = snapshot.Skies[1].Instance
		if first and first.Parent == Lighting then
			return first
		end
	end
	if rushSky and rushSky.Parent == Lighting then
		return rushSky
	end
	local sky = Instance.new("Sky")
	sky.Name = "__Rush_Sky"
	pcall(function()
		sky:SetAttribute("RushOwned", true)
	end)
	sky.Parent = Lighting
	rushSky = sky
	return sky
end

local function applyLightingState()
	if not Lighting then
		return
	end
	captureSnapshot()

	local active = state.Enabled or state.TimeLock or state.CCEnabled or state.BloomEnabled or state.AtmoEnabled or state.ClearFog or (state.Skybox ~= "Original")
	if windowRef and type(windowRef.SetModuleActive) == "function" then
		local detail = nil
		if active then
			if state.Preset ~= "Default" then
				detail = state.Preset
			elseif state.ClearFog then
				detail = "Clear Fog"
			elseif state.TimeLock then
				detail = string.format("%.1fh", state.ClockTime)
			else
				detail = "Custom"
			end
		end
		pcall(windowRef.SetModuleActive, windowRef, "Atmosphere Studio", active, detail)
	end

	-- Core Lighting properties when master Atmosphere override is enabled
	if state.Enabled then
		Util.SafeSet(Lighting, "ClockTime", state.ClockTime)
		Util.SafeSet(Lighting, "Brightness", state.Brightness)
		Util.SafeSet(Lighting, "ExposureCompensation", state.ExposureCompensation)
		Util.SafeSet(Lighting, "Ambient", state.Ambient)
		Util.SafeSet(Lighting, "OutdoorAmbient", state.OutdoorAmbient)
	else
		-- Restore base Lighting properties when master override is off (except ClockTime if TimeLock is on)
		if snapshot then
			for _, prop in ipairs({ "Brightness", "ExposureCompensation", "Ambient", "OutdoorAmbient" }) do
				if snapshot.Lighting[prop] ~= nil then
					Util.SafeSet(Lighting, prop, snapshot.Lighting[prop])
				end
			end
			if not state.TimeLock and snapshot.Lighting.ClockTime ~= nil then
				Util.SafeSet(Lighting, "ClockTime", snapshot.Lighting.ClockTime)
			end
		end
		if state.TimeLock then
			Util.SafeSet(Lighting, "ClockTime", state.ClockTime)
		end
	end

	-- ColorCorrection
	if state.CCEnabled then
		if snapshot then
			for _, entry in ipairs(snapshot.ColorCorrections) do
				if entry.Instance and entry.Instance.Parent then
					Util.SafeSet(entry.Instance, "Enabled", false)
				end
			end
		end
		local cc = ensureRushColorCorrection()
		if cc then
			Util.SafeSet(cc, "Enabled", true)
			Util.SafeSet(cc, "Saturation", state.CCSaturation)
			Util.SafeSet(cc, "Contrast", state.CCContrast)
			Util.SafeSet(cc, "TintColor", state.CCTint)
		end
	else
		if rushColorCorrection then
			Util.SafeSet(rushColorCorrection, "Enabled", false)
		end
		if snapshot then
			for _, entry in ipairs(snapshot.ColorCorrections) do
				if entry.Instance and entry.Instance.Parent then
					Util.SafeSet(entry.Instance, "Enabled", entry.Enabled)
				end
			end
		end
	end

	-- Bloom
	if state.BloomEnabled then
		if snapshot then
			for _, entry in ipairs(snapshot.Blooms) do
				if entry.Instance and entry.Instance.Parent then
					Util.SafeSet(entry.Instance, "Enabled", false)
				end
			end
		end
		local b = ensureRushBloom()
		if b then
			Util.SafeSet(b, "Enabled", true)
			Util.SafeSet(b, "Intensity", state.BloomIntensity)
			Util.SafeSet(b, "Threshold", state.BloomThreshold)
			Util.SafeSet(b, "Size", state.BloomSize)
		end
	else
		if rushBloom then
			Util.SafeSet(rushBloom, "Enabled", false)
		end
		if snapshot then
			for _, entry in ipairs(snapshot.Blooms) do
				if entry.Instance and entry.Instance.Parent then
					Util.SafeSet(entry.Instance, "Enabled", entry.Enabled)
				end
			end
		end
	end

	-- Skybox preset
	local skyCfg = SKYBOX_CONFIGS[state.Skybox]
	if state.Skybox ~= "Original" and skyCfg then
		local sky = getOrCreateSkyTarget()
		if sky then
			if skyCfg.UseDefaultTextures then
				local defTex = getDefaultSkyTextures()
				for _, prop in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SunTextureId", "MoonTextureId" }) do
					Util.SafeSet(sky, prop, defTex[prop])
				end
			else
				for _, prop in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }) do
					Util.SafeSet(sky, prop, "")
				end
			end
			Util.SafeSet(sky, "CelestialBodiesShown", skyCfg.CelestialBodiesShown)
			Util.SafeSet(sky, "StarCount", skyCfg.StarCount)
			Util.SafeSet(sky, "SunAngularSize", skyCfg.SunAngularSize)
			Util.SafeSet(sky, "MoonAngularSize", skyCfg.MoonAngularSize)
		end
	else
		restoreOriginalSkies()
	end

	-- Atmosphere & Fog
	if state.ClearFog then
		Util.SafeSet(Lighting, "FogStart", 100000)
		Util.SafeSet(Lighting, "FogEnd", 100000)
		local atmo = getOrCreateAtmosphereTarget()
		if atmo then
			Util.SafeSet(atmo, "Density", 0)
			Util.SafeSet(atmo, "Haze", 0)
			Util.SafeSet(atmo, "Glare", 0)
		end
	elseif state.AtmoEnabled then
		Util.SafeSet(Lighting, "FogColor", state.FogColor)
		local atmo = getOrCreateAtmosphereTarget()
		if atmo then
			Util.SafeSet(atmo, "Density", state.AtmoDensity)
			Util.SafeSet(atmo, "Haze", state.AtmoHaze)
			Util.SafeSet(atmo, "Color", state.FogColor)
			if skyCfg and skyCfg.AtmoDecay then
				Util.SafeSet(atmo, "Decay", skyCfg.AtmoDecay)
				Util.SafeSet(atmo, "Glare", skyCfg.AtmoGlare or 0.15)
			else
				Util.SafeSet(atmo, "Decay", state.FogColor)
			end
		end
	else
		restoreOriginalAtmospheres()
	end

	-- Watch Lighting.ChildAdded for RUSH arena LightingProfiles swaps while any Atmosphere feature is active
	if active and Lighting then
		if not maid._keyed.LightingChildWatch then
			maid:Add(Lighting.ChildAdded:Connect(function(child)
				if isProtectedLightingEffect(child) then
					return
				end
				if child:IsA("Atmosphere") or child:IsA("Sky") or child:IsA("ColorCorrectionEffect") or child:IsA("BloomEffect") then
					task.defer(function()
						if mounted then
							applyLightingState()
						end
					end)
				end
			end), "LightingChildWatch")
		end
	else
		maid:Remove("LightingChildWatch")
	end

	-- Enforcement loop: only run while TimeLock, Enabled, or ClearFog is active (persists across arena transitions)
	if (state.TimeLock or state.Enabled or state.ClearFog) and RunService then
		if not maid._keyed.EnforceLoop then
			local elapsed = 0
			maid:Add(RunService.Heartbeat:Connect(function(dt)
				elapsed += dt
				if elapsed < 0.25 then
					return
				end
				elapsed = 0
				if not Lighting then
					return
				end
				if state.TimeLock or state.Enabled then
					if math.abs(Lighting.ClockTime - state.ClockTime) > 0.02 then
						Util.SafeSet(Lighting, "ClockTime", state.ClockTime)
					end
				end
				if state.Enabled then
					if math.abs(Lighting.Brightness - state.Brightness) > 0.02 then
						Util.SafeSet(Lighting, "Brightness", state.Brightness)
					end
					if math.abs(Lighting.ExposureCompensation - state.ExposureCompensation) > 0.02 then
						Util.SafeSet(Lighting, "ExposureCompensation", state.ExposureCompensation)
					end
					if Lighting.Ambient ~= state.Ambient then
						Util.SafeSet(Lighting, "Ambient", state.Ambient)
					end
					if Lighting.OutdoorAmbient ~= state.OutdoorAmbient then
						Util.SafeSet(Lighting, "OutdoorAmbient", state.OutdoorAmbient)
					end
				end
				if state.ClearFog then
					if Lighting.FogEnd < 99000 then
						Util.SafeSet(Lighting, "FogStart", 100000)
						Util.SafeSet(Lighting, "FogEnd", 100000)
					end
					local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
					if atmo and atmo.Density > 0.001 then
						Util.SafeSet(atmo, "Density", 0)
						Util.SafeSet(atmo, "Haze", 0)
					end
				end
			end), "EnforceLoop")
		end
	else
		maid:Remove("EnforceLoop")
	end
end

local function syncControlsFromState()
	isApplyingProgrammatically = true
	local function setCtrl(key, val)
		local ctrl = controls[key]
		if ctrl and type(ctrl.Set) == "function" then
			pcall(ctrl.Set, ctrl, val, true)
		end
	end
	setCtrl("Enabled", state.Enabled)
	setCtrl("Preset", state.Preset)
	setCtrl("ClockTime", state.ClockTime)
	setCtrl("TimeLock", state.TimeLock)
	setCtrl("Brightness", state.Brightness)
	setCtrl("ExposureCompensation", state.ExposureCompensation)
	setCtrl("Ambient", state.Ambient)
	setCtrl("OutdoorAmbient", state.OutdoorAmbient)
	setCtrl("CCEnabled", state.CCEnabled)
	setCtrl("CCSaturation", state.CCSaturation)
	setCtrl("CCContrast", state.CCContrast)
	setCtrl("CCTint", state.CCTint)
	setCtrl("BloomEnabled", state.BloomEnabled)
	setCtrl("BloomIntensity", state.BloomIntensity)
	setCtrl("BloomThreshold", state.BloomThreshold)
	setCtrl("BloomSize", state.BloomSize)
	setCtrl("AtmoEnabled", state.AtmoEnabled)
	setCtrl("ClearFog", state.ClearFog)
	setCtrl("AtmoDensity", state.AtmoDensity)
	setCtrl("AtmoHaze", state.AtmoHaze)
	setCtrl("FogColor", state.FogColor)
	setCtrl("Skybox", state.Skybox)
	isApplyingProgrammatically = false
end

function Atmosphere.ResetToDefault(silent)
	captureSnapshot()
	state.Enabled = false
	state.Preset = "Default"
	state.TimeLock = false
	state.CCEnabled = false
	state.BloomEnabled = false
	state.AtmoEnabled = false
	state.ClearFog = false
	state.Skybox = "Original"

	if snapshot then
		if snapshot.Lighting.ClockTime ~= nil then
			state.ClockTime = Util.Round(snapshot.Lighting.ClockTime, 0.1)
		end
		if snapshot.Lighting.Brightness ~= nil then
			state.Brightness = Util.Round(snapshot.Lighting.Brightness, 0.05)
		end
		if snapshot.Lighting.ExposureCompensation ~= nil then
			state.ExposureCompensation = Util.Round(snapshot.Lighting.ExposureCompensation, 0.05)
		end
		if typeof(snapshot.Lighting.Ambient) == "Color3" then
			state.Ambient = snapshot.Lighting.Ambient
		end
		if typeof(snapshot.Lighting.OutdoorAmbient) == "Color3" then
			state.OutdoorAmbient = snapshot.Lighting.OutdoorAmbient
		end
		if typeof(snapshot.Lighting.FogColor) == "Color3" then
			state.FogColor = snapshot.Lighting.FogColor
		end
	end

	maid:Remove("EnforceLoop")
	maid:Remove("LightingChildWatch")
	restoreAllLighting()
	syncControlsFromState()
	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "Atmosphere Studio", false)
	end
	if not silent then
		Util.PlaySound("preset")
		if windowRef and type(windowRef.Notify) == "function" then
			pcall(windowRef.Notify, windowRef, {
				title = "Atmosphere Restored",
				message = "Restored the game's original lighting and skybox.",
				kind = "info",
				duration = 2.5,
			})
		end
	end
end

function Atmosphere.ApplyPreset(presetName, silent)
	captureSnapshot()
	if presetName == "Default" then
		Atmosphere.ResetToDefault(silent)
		return
	end
	local preset = PRESETS[presetName]
	if not preset then
		return
	end
	state.Enabled = true
	state.Preset = presetName
	for k, v in pairs(preset) do
		state[k] = v
	end
	syncControlsFromState()
	applyLightingState()
	if not silent then
		Util.PlaySound("preset")
		if windowRef and type(windowRef.Notify) == "function" then
			pcall(windowRef.Notify, windowRef, {
				title = "Atmosphere Preset",
				message = "Applied " .. presetName .. " lighting preset.",
				kind = "success",
				duration = 2.5,
			})
		end
	end
end

function Atmosphere.ExportConfig()
	return {
		Enabled = state.Enabled,
		Preset = state.Preset,
		ClockTime = state.ClockTime,
		TimeLock = state.TimeLock,
		Brightness = state.Brightness,
		ExposureCompensation = state.ExposureCompensation,
		Ambient = Util.ColorToTable(state.Ambient),
		OutdoorAmbient = Util.ColorToTable(state.OutdoorAmbient),
		CCEnabled = state.CCEnabled,
		CCSaturation = state.CCSaturation,
		CCContrast = state.CCContrast,
		CCTint = Util.ColorToTable(state.CCTint),
		BloomEnabled = state.BloomEnabled,
		BloomIntensity = state.BloomIntensity,
		BloomThreshold = state.BloomThreshold,
		BloomSize = state.BloomSize,
		AtmoEnabled = state.AtmoEnabled,
		ClearFog = state.ClearFog,
		AtmoDensity = state.AtmoDensity,
		AtmoHaze = state.AtmoHaze,
		FogColor = Util.ColorToTable(state.FogColor),
		Skybox = state.Skybox,
	}
end

function Atmosphere.ImportConfig(data)
	if type(data) ~= "table" then
		return
	end
	captureSnapshot()
	if type(data.Enabled) == "boolean" then state.Enabled = data.Enabled end
	if type(data.Preset) == "string" then state.Preset = data.Preset end
	if type(data.ClockTime) == "number" then state.ClockTime = Util.Clamp(data.ClockTime, 0, 24) end
	if type(data.TimeLock) == "boolean" then state.TimeLock = data.TimeLock end
	if type(data.Brightness) == "number" then state.Brightness = Util.Clamp(data.Brightness, 0, 6) end
	if type(data.ExposureCompensation) == "number" then state.ExposureCompensation = Util.Clamp(data.ExposureCompensation, -2, 2) end
	if data.Ambient then state.Ambient = Util.TableToColor(data.Ambient, state.Ambient) end
	if data.OutdoorAmbient then state.OutdoorAmbient = Util.TableToColor(data.OutdoorAmbient, state.OutdoorAmbient) end
	if type(data.CCEnabled) == "boolean" then state.CCEnabled = data.CCEnabled end
	if type(data.CCSaturation) == "number" then state.CCSaturation = Util.Clamp(data.CCSaturation, -1, 1) end
	if type(data.CCContrast) == "number" then state.CCContrast = Util.Clamp(data.CCContrast, -1, 1) end
	if data.CCTint then state.CCTint = Util.TableToColor(data.CCTint, state.CCTint) end
	if type(data.BloomEnabled) == "boolean" then state.BloomEnabled = data.BloomEnabled end
	if type(data.BloomIntensity) == "number" then state.BloomIntensity = Util.Clamp(data.BloomIntensity, 0, 3) end
	if type(data.BloomThreshold) == "number" then state.BloomThreshold = Util.Clamp(data.BloomThreshold, 0, 4) end
	if type(data.BloomSize) == "number" then state.BloomSize = Util.Clamp(data.BloomSize, 0, 56) end
	if type(data.AtmoEnabled) == "boolean" then state.AtmoEnabled = data.AtmoEnabled end
	if type(data.ClearFog) == "boolean" then state.ClearFog = data.ClearFog end
	if type(data.AtmoDensity) == "number" then state.AtmoDensity = Util.Clamp(data.AtmoDensity, 0, 1) end
	if type(data.AtmoHaze) == "number" then state.AtmoHaze = Util.Clamp(data.AtmoHaze, 0, 10) end
	if data.FogColor then state.FogColor = Util.TableToColor(data.FogColor, state.FogColor) end
	if type(data.Skybox) == "string" then state.Skybox = data.Skybox end

	syncControlsFromState()
	applyLightingState()
end

function Atmosphere.Mount(window, tab, _context)
	if mounted then
		return
	end
	mounted = true
	windowRef = window
	captureSnapshot()

	-- Left column: Presets, Time & Core Lighting
	local presetSec = tab:AddSection({
		title = "World Presets & Lighting",
		description = "Curated client lighting moods with instant original restoration",
		side = "left",
	})

	controls.Enabled = presetSec:AddToggle({
		id = "atmo_enabled",
		title = "Enable Lighting Override",
		description = "Apply custom time, brightness, exposure & ambient colors",
		default = state.Enabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Enabled = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyLightingState()
		end,
	})

	controls.Preset = presetSec:AddDropdown({
		id = "atmo_preset",
		title = "Atmosphere Preset",
		description = "One-click curated look (Default restores original game lighting)",
		options = PRESET_NAMES,
		default = state.Preset,
		searchable = false,
		callback = function(val)
			if isApplyingProgrammatically then return end
			Atmosphere.ApplyPreset(val, false)
		end,
	})

	controls.ClockTime = presetSec:AddSlider({
		id = "atmo_clocktime",
		title = "Time of Day",
		description = "Custom ClockTime (0 = Midnight, 12 = Noon, 18 = Sunset)",
		min = 0,
		max = 24,
		step = 0.1,
		suffix = "h",
		default = state.ClockTime,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ClockTime = val
			if not state.Enabled and not state.TimeLock then
				state.TimeLock = true
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	controls.TimeLock = presetSec:AddToggle({
		id = "atmo_timelock",
		title = "Time Lock",
		description = "Lock ClockTime against game day/night cycle changes",
		default = state.TimeLock,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.TimeLock = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyLightingState()
		end,
	})

	controls.Brightness = presetSec:AddSlider({
		id = "atmo_brightness",
		title = "Brightness",
		description = "Global light intensity",
		min = 0,
		max = 6,
		step = 0.05,
		suffix = "",
		default = state.Brightness,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Brightness = val
			if not state.Enabled then
				state.Enabled = true
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	controls.ExposureCompensation = presetSec:AddSlider({
		id = "atmo_exposure",
		title = "Exposure",
		description = "Camera exposure compensation",
		min = -2,
		max = 2,
		step = 0.05,
		suffix = " EV",
		default = state.ExposureCompensation,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ExposureCompensation = val
			if not state.Enabled then
				state.Enabled = true
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	controls.Ambient = presetSec:AddColorPicker({
		id = "atmo_ambient",
		title = "Ambient Color",
		description = "Indoor & shadow ambient tint",
		default = state.Ambient,
		callback = function(col)
			if isApplyingProgrammatically then return end
			state.Ambient = col
			if not state.Enabled then
				state.Enabled = true
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	controls.OutdoorAmbient = presetSec:AddColorPicker({
		id = "atmo_outdoor_ambient",
		title = "Outdoor Ambient",
		description = "Open-sky ambient fill color",
		default = state.OutdoorAmbient,
		callback = function(col)
			if isApplyingProgrammatically then return end
			state.OutdoorAmbient = col
			if not state.Enabled then
				state.Enabled = true
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	presetSec:AddButton({
		title = "Restore Original Lighting",
		description = "Revert every Lighting, Fog, Sky & Post-FX property to game defaults",
		variant = "secondary",
		callback = function()
			Atmosphere.ResetToDefault(false)
		end,
	})

	-- Right column: ColorCorrection, Bloom, Atmosphere/Fog & Skybox
	local fxSec = tab:AddSection({
		title = "Color Grading & Bloom",
		description = "Client-only post-processing polish",
		side = "right",
	})

	controls.CCEnabled = fxSec:AddToggle({
		id = "atmo_cc_enabled",
		title = "Color Correction",
		description = "Enable custom saturation, contrast & tint grading",
		default = state.CCEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.CCEnabled = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyLightingState()
		end,
	})

	controls.CCSaturation = fxSec:AddSlider({
		id = "atmo_cc_sat",
		title = "Saturation",
		min = -1,
		max = 1,
		step = 0.02,
		suffix = "",
		default = state.CCSaturation,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.CCSaturation = val
			if not state.CCEnabled then
				state.CCEnabled = true
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	controls.CCContrast = fxSec:AddSlider({
		id = "atmo_cc_contrast",
		title = "Contrast",
		min = -1,
		max = 1,
		step = 0.02,
		suffix = "",
		default = state.CCContrast,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.CCContrast = val
			if not state.CCEnabled then
				state.CCEnabled = true
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	controls.CCTint = fxSec:AddColorPicker({
		id = "atmo_cc_tint",
		title = "Tint Color",
		default = state.CCTint,
		callback = function(col)
			if isApplyingProgrammatically then return end
			state.CCTint = col
			if not state.CCEnabled then
				state.CCEnabled = true
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	controls.BloomEnabled = fxSec:AddToggle({
		id = "atmo_bloom_enabled",
		title = "Bloom Glow",
		description = "Soft highlight bloom on bright surfaces & neons",
		default = state.BloomEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.BloomEnabled = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyLightingState()
		end,
	})

	controls.BloomIntensity = fxSec:AddSlider({
		id = "atmo_bloom_intensity",
		title = "Bloom Intensity",
		min = 0,
		max = 3,
		step = 0.05,
		suffix = "",
		default = state.BloomIntensity,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.BloomIntensity = val
			if not state.BloomEnabled then
				state.BloomEnabled = true
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	controls.BloomThreshold = fxSec:AddSlider({
		id = "atmo_bloom_threshold",
		title = "Bloom Threshold",
		min = 0,
		max = 4,
		step = 0.05,
		suffix = "",
		default = state.BloomThreshold,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.BloomThreshold = val
			if not state.BloomEnabled then
				state.BloomEnabled = true
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	controls.BloomSize = fxSec:AddSlider({
		id = "atmo_bloom_size",
		title = "Bloom Size",
		min = 0,
		max = 56,
		step = 1,
		suffix = "px",
		default = state.BloomSize,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.BloomSize = val
			if not state.BloomEnabled then
				state.BloomEnabled = true
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	local skySec = tab:AddSection({
		title = "Atmosphere, Fog & Skybox",
		description = "Reversible haze, fog clearing & sky dome presets",
		side = "right",
	})

	controls.Skybox = skySec:AddDropdown({
		id = "atmo_skybox",
		title = "Skybox Preset",
		description = "Switch sky mood safely (Original restores game sky)",
		options = SKYBOX_NAMES,
		default = state.Skybox,
		searchable = false,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Skybox = val
			Util.PlaySound("preset")
			applyLightingState()
		end,
	})

	controls.ClearFog = skySec:AddToggle({
		id = "atmo_clear_fog",
		title = "Clear Fog",
		description = "Remove atmospheric haze and distance fog for crisp clarity",
		default = state.ClearFog,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ClearFog = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyLightingState()
		end,
	})

	controls.AtmoEnabled = skySec:AddToggle({
		id = "atmo_fog_enabled",
		title = "Custom Atmosphere / Fog",
		description = "Customize atmospheric density, haze and color",
		default = state.AtmoEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.AtmoEnabled = val
			if val and state.ClearFog then
				state.ClearFog = false
				syncControlsFromState()
			end
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyLightingState()
		end,
	})

	controls.AtmoDensity = skySec:AddSlider({
		id = "atmo_density",
		title = "Atmosphere Density",
		min = 0,
		max = 1,
		step = 0.01,
		suffix = "",
		default = state.AtmoDensity,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.AtmoDensity = val
			if not state.AtmoEnabled then
				state.AtmoEnabled = true
				state.ClearFog = false
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	controls.AtmoHaze = skySec:AddSlider({
		id = "atmo_haze",
		title = "Atmosphere Haze",
		min = 0,
		max = 10,
		step = 0.1,
		suffix = "",
		default = state.AtmoHaze,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.AtmoHaze = val
			if not state.AtmoEnabled then
				state.AtmoEnabled = true
				state.ClearFog = false
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	controls.FogColor = skySec:AddColorPicker({
		id = "atmo_fog_color",
		title = "Atmosphere / Fog Color",
		default = state.FogColor,
		callback = function(col)
			if isApplyingProgrammatically then return end
			state.FogColor = col
			if not state.AtmoEnabled then
				state.AtmoEnabled = true
				state.ClearFog = false
				syncControlsFromState()
			end
			applyLightingState()
		end,
	})

	if window and type(window.RegisterConfigKey) == "function" then
		pcall(window.RegisterConfigKey, window, "modules_atmosphere", Atmosphere.ExportConfig, Atmosphere.ImportConfig)
	end
end

function Atmosphere.Cleanup()
	maid:Clean()
	restoreAllLighting()
	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "Atmosphere Studio", false)
	end
	mounted = false
	windowRef = nil
	controls = {}
end

return Atmosphere
end

-- [RUSH MODULE: modules/camera]
__MODULES["modules/camera"] = function(...)
-- Rush Client Modules: Camera & Viewmodel Aesthetics
-- Strictly client-side Custom FOV, Smooth Cinematic Zoom, and Local Viewmodel
-- Arm/Glove visual customization tailored cleanly for RUSH (zero conflict with weapon skins/wraps).

local requireModule = _G.__RUSH_REQUIRE
local Util = requireModule("modules/util")

local CameraModule = {}

local Workspace = Util.GetService("Workspace")
local ReplicatedStorage = Util.GetService("ReplicatedStorage")
local RunService = Util.GetService("RunService")
local Players = Util.GetService("Players")

local maid = Util.NewMaid()
local mounted = false
local windowRef = nil
local sharedContext = nil
local isApplyingProgrammatically = false

-- Optional RUSH game module bindings (resolved safely via pcall for universal compatibility)
local GunModule = nil
local ViewmodelController = nil
local ViewmodelRebuiltBindable = nil
local gameModulesResolved = false

local function resolveGameModules()
	if gameModulesResolved then
		return
	end
	gameModulesResolved = true
	if not ReplicatedStorage then
		return
	end
	pcall(function()
		local modulesFolder = ReplicatedStorage:FindFirstChild("Modules")
		if modulesFolder then
			local weaponsFolder = modulesFolder:FindFirstChild("Weapons")
			local gunModInst = weaponsFolder and weaponsFolder:FindFirstChild("GunModule")
			if gunModInst and gunModInst:IsA("ModuleScript") then
				local ok, mod = Util.SafeGameRequire(gunModInst)
				if ok and type(mod) == "table" then
					GunModule = mod
				end
			end

			local vmFolder = modulesFolder:FindFirstChild("Viewmodel")
			local vmCtrlInst = vmFolder and vmFolder:FindFirstChild("ViewmodelController")
			if vmCtrlInst and vmCtrlInst:IsA("ModuleScript") then
				local ok, mod = Util.SafeGameRequire(vmCtrlInst)
				if ok and type(mod) == "table" then
					ViewmodelController = mod
				end
			end
		end

		local bindables = ReplicatedStorage:FindFirstChild("Bindables")
		local rebuilt = bindables and bindables:FindFirstChild("ViewmodelRebuilt")
		if rebuilt and rebuilt:IsA("BindableEvent") then
			ViewmodelRebuiltBindable = rebuilt
		end
	end)
end

-- Camera FOV state & snapshot
local originalCameraFov = nil
local originalGunUserFov = nil
local capturedGunUserFov = false
local currentCamera = nil
local isZoomHeld = false
local zoomAlpha = 0
local isFovGuardBound = false

-- Viewmodel arm styling snapshots:
-- [BasePart] = { Material, MaterialVariant, Color, Transparency, Reflectance, Decals = { [Decal] = origTransparency }, HiddenSurfaceAppearances = { sa... } }
local armPartSnapshots = {}
-- Drift-free generic fallback offset tracking (used only when RUSH ViewmodelController is absent)
local vmOffsetTracker = {}

local RUSH_ARM_NAMES = {
	RightUpperArm = true,
	LeftUpperArm = true,
	SleeveR = true,
	SleeveL = true,
}

local ARM_MATERIALS = {
	"Original",
	"SmoothPlastic",
	"ForceField",
	"Neon",
	"Glass",
	"Foil",
	"Metal",
	"Ice",
}

local MATERIAL_ENUM_MAP = {
	SmoothPlastic = Enum.Material.SmoothPlastic,
	ForceField = Enum.Material.ForceField,
	Neon = Enum.Material.Neon,
	Glass = Enum.Material.Glass,
	Foil = Enum.Material.Foil,
	Metal = Enum.Material.Metal,
	Ice = Enum.Material.Ice,
}

local state = {
	CustomFovEnabled = false,
	Fov = 95,
	ZoomEnabled = false,
	ZoomKey = Enum.KeyCode.C,
	ZoomFov = 34,
	ZoomSmoothness = 12,
	VmOffsetEnabled = false,
	VmOffsetX = 0,
	VmOffsetY = 0,
	VmOffsetZ = 0,
	ArmStyleEnabled = false,
	ArmMaterial = "Original",
	ArmTintEnabled = false,
	ArmTintColor = Color3.fromRGB(139, 92, 246),
	ArmTransparency = 0,
}

local controls = {}

local FOV_RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 5 -- 205 (strictly after RUSH ViewmodelScript at 201)
local VM_OFFSET_PRIORITY = Enum.RenderPriority.Camera.Value + 2 -- 202 (strictly after RUSH ViewmodelScript at 201)

local function getCamera()
	local cam = Workspace and Workspace.CurrentCamera
	if cam ~= currentCamera then
		currentCamera = cam
		if cam and originalCameraFov == nil then
			local ok, fov = Util.SafeGet(cam, "FieldOfView")
			if ok and type(fov) == "number" then
				originalCameraFov = fov
			end
		end
	end
	return cam
end

local function captureOriginalFov()
	resolveGameModules()
	local cam = getCamera()
	if cam and originalCameraFov == nil then
		local ok, fov = Util.SafeGet(cam, "FieldOfView")
		if ok and type(fov) == "number" then
			originalCameraFov = fov
		end
	end
	if GunModule and not capturedGunUserFov then
		capturedGunUserFov = true
		originalGunUserFov = GunModule.userFOV
		if type(originalGunUserFov) == "number" then
			state.Fov = Util.Clamp(math.floor(originalGunUserFov + 0.5), 60, 120)
		end
	end
end

local WEAPON_KEYWORDS = {
	"gun", "weapon", "rifle", "pistol", "sniper", "shotgun", "smg", "knife", "blade",
	"barrel", "mag", "magazine", "scope", "sight", "optic", "reticle", "reddot", "holo",
	"muzzle", "suppressor", "silencer", "receiver", "slide", "trigger", "stock", "grip",
	"foregrip", "rail", "bolt", "chamber", "bullet", "shell", "ammo", "charm", "wrap",
	"laser", "flashlight", "eject", "iron", "crosshair", "lens",
}

local ARM_KEYWORDS = {
	"arm", "hand", "glove", "sleeve", "wrist", "finger", "thumb", "forearm", "bicep",
	"shoulder", "cuff", "palm", "viewarm",
}

local function hasAnyKeyword(strLower, list)
	for i = 1, #list do
		if string.find(strLower, list[i], 1, true) then
			return true
		end
	end
	return false
end

local function isPartOwnedBySkinChanger(part)
	if not part then
		return false
	end
	local ok, owned = pcall(function()
		return part:GetAttribute("RushSkinOwned")
			or part:GetAttribute("RushWrapManaged")
			or part:GetAttribute("RushWeaponPart")
			or part:GetAttribute("ArmSkinPiece")
			or part:GetAttribute("__RushCustomWrap")
	end)
	if ok and owned then
		return true
	end
	if sharedContext and type(sharedContext.isSkinChangerPart) == "function" then
		local sok, res = pcall(sharedContext.isSkinChangerPart, part)
		if sok and res then
			return true
		end
	end
	return false
end

-- Yield arm styling when Fists is equipped with an active Fists skin or wrap (owned by @skin-changer)
local function shouldYieldArmsToFistsCosmetic()
	if not ViewmodelController or type(ViewmodelController.getActiveToolName) ~= "function" then
		return false
	end
	local okTool, toolName = Util.SafeGameCall(ViewmodelController.getActiveToolName)
	if not okTool or toolName ~= "Fists" then
		return false
	end
	local lp = Players and Players.LocalPlayer
	if not lp then
		return false
	end
	local okAttr, hasCosmetic = pcall(function()
		if lp:GetAttribute("__RushFistsWrapActive") == true then
			return true
		end
		local skin = lp:GetAttribute("SkinEquipped_Fists")
		local wrap = lp:GetAttribute("WrapEquipped_Fists")
		return (skin ~= nil and skin ~= "") or (wrap ~= nil and wrap ~= "" and wrap ~= "Default")
	end)
	if okAttr and hasCosmetic then
		return true
	end
	if sharedContext and type(sharedContext.hasCustomFistsWrap) == "function" then
		local sok, res = pcall(sharedContext.hasCustomFistsWrap)
		if sok and res then
			return true
		end
	end
	return false
end

local function getRushCameraBone()
	if ViewmodelController and type(ViewmodelController.getCameraBone) == "function" then
		local ok, cb = Util.SafeGameCall(ViewmodelController.getCameraBone)
		if ok and typeof(cb) == "Instance" and cb.Parent then
			return cb
		end
	end
	local cam = Workspace and Workspace.CurrentCamera
	if cam then
		local vm = cam:FindFirstChild("Viewmodel")
		if vm then
			local cb = vm:FindFirstChild("CameraBone")
			if cb then
				return cb
			end
		end
	end
	return nil
end

local function collectArmParts()
	local parts = {}
	local seen = {}

	-- Primary path: RUSH CameraBone direct children (RightUpperArm, LeftUpperArm, SleeveR, SleeveL)
	local cb = getRushCameraBone()
	if cb then
		if shouldYieldArmsToFistsCosmetic() then
			return parts
		end
		for _, child in ipairs(cb:GetChildren()) do
			if child:IsA("BasePart") and RUSH_ARM_NAMES[child.Name] and not isPartOwnedBySkinChanger(child) then
				seen[child] = true
				table.insert(parts, child)
			end
		end
		return parts
	end

	-- Generic fallback for non-RUSH games: scan models directly under CurrentCamera
	local cam = Workspace and Workspace.CurrentCamera
	if not cam then
		return parts
	end
	for _, vm in ipairs(cam:GetChildren()) do
		if vm:IsA("Model") and not Util.IsRushOwned(vm) then
			for _, desc in ipairs(vm:GetDescendants()) do
				if desc:IsA("BasePart") and not seen[desc] and not isPartOwnedBySkinChanger(desc) then
					if desc.Name ~= "HumanoidRootPart" and desc.Name ~= "CameraBone" and desc.Name ~= "RootPart" then
						local saved = armPartSnapshots[desc]
						local baseTrans = saved and saved.Transparency or desc.Transparency
						if baseTrans < 0.98 then
							local node = desc
							local matchedArm = false
							local matchedWeapon = false
							while node and node ~= vm and node ~= Workspace do
								local lname = string.lower(node.Name)
								if hasAnyKeyword(lname, WEAPON_KEYWORDS) then
									matchedWeapon = true
									break
								end
								if hasAnyKeyword(lname, ARM_KEYWORDS) then
									matchedArm = true
								end
								node = node.Parent
							end
							if matchedArm and not matchedWeapon then
								seen[desc] = true
								table.insert(parts, desc)
							end
						end
					end
				end
			end
		end
	end

	return parts
end

local function restoreArmPart(part)
	local saved = armPartSnapshots[part]
	if not saved then
		return
	end
	armPartSnapshots[part] = nil
	if not part or not part.Parent then
		return
	end
	Util.SafeSet(part, "Material", saved.Material)
	if saved.MaterialVariant ~= nil then
		Util.SafeSet(part, "MaterialVariant", saved.MaterialVariant)
	end
	Util.SafeSet(part, "Color", saved.Color)
	Util.SafeSet(part, "Transparency", saved.Transparency)
	Util.SafeSet(part, "Reflectance", saved.Reflectance)
	if saved.Decals then
		for decal, origTrans in pairs(saved.Decals) do
			if decal and decal.Parent then
				Util.SafeSet(decal, "Transparency", origTrans)
			end
		end
	end
	if saved.HiddenSurfaceAppearances then
		for _, sa in ipairs(saved.HiddenSurfaceAppearances) do
			if sa then
				pcall(function()
					sa.Parent = part
				end)
			end
		end
	end
	pcall(function()
		part:SetAttribute("RushArmStyled", nil)
		part:SetAttribute("__RushArmPart", nil)
	end)
end

local function restoreAllArmParts()
	local toRestore = {}
	for part in pairs(armPartSnapshots) do
		table.insert(toRestore, part)
	end
	for _, part in ipairs(toRestore) do
		restoreArmPart(part)
	end
end

local function applyStyleToArmPart(part)
	if not part or not part.Parent or isPartOwnedBySkinChanger(part) then
		return
	end

	local saved = armPartSnapshots[part]
	if not saved then
		local okM, mat = Util.SafeGet(part, "Material")
		local okMV, matVar = Util.SafeGet(part, "MaterialVariant")
		local okC, col = Util.SafeGet(part, "Color")
		local okT, tr = Util.SafeGet(part, "Transparency")
		local okR, rf = Util.SafeGet(part, "Reflectance")
		local decals = {}
		for _, child in ipairs(part:GetChildren()) do
			if child:IsA("Decal") or child:IsA("Texture") then
				local okDT, dTr = Util.SafeGet(child, "Transparency")
				if okDT then
					decals[child] = dTr
				end
			end
		end
		saved = {
			Material = okM and mat or Enum.Material.Plastic,
			MaterialVariant = okMV and matVar or "",
			Color = okC and col or Color3.fromRGB(255, 255, 255),
			Transparency = okT and tr or 0,
			Reflectance = okR and rf or 0,
			Decals = decals,
			HiddenSurfaceAppearances = {},
		}
		armPartSnapshots[part] = saved
	end

	local wantsMaterial = (state.ArmMaterial ~= "Original") and (MATERIAL_ENUM_MAP[state.ArmMaterial] ~= nil)
	local wantsTint = state.ArmTintEnabled
	local wantsTrans = state.ArmTransparency > 0.001

	-- Temporarily hide ShirtTexture / SleeveDecal when applying ForceField/Neon/Glass/Tint so custom look shows crisply
	local hideDecals = wantsMaterial or wantsTint or wantsTrans
	if saved.Decals then
		for decal, origTrans in pairs(saved.Decals) do
			if decal and decal.Parent then
				if hideDecals then
					Util.SafeSet(decal, "Transparency", 1)
				else
					Util.SafeSet(decal, "Transparency", origTrans)
				end
			end
		end
	end

	-- Temporarily detach SurfaceAppearance on MeshParts only when overriding material/color
	if (wantsMaterial or wantsTint) and part:IsA("MeshPart") then
		for _, child in ipairs(part:GetChildren()) do
			if child:IsA("SurfaceAppearance") then
				table.insert(saved.HiddenSurfaceAppearances, child)
				pcall(function()
					child.Parent = nil
				end)
			end
		end
	elseif not wantsMaterial and not wantsTint and saved.HiddenSurfaceAppearances and #saved.HiddenSurfaceAppearances > 0 then
		for _, sa in ipairs(saved.HiddenSurfaceAppearances) do
			pcall(function()
				sa.Parent = part
			end)
		end
		saved.HiddenSurfaceAppearances = {}
	end

	if wantsMaterial then
		Util.SafeSet(part, "MaterialVariant", "")
		Util.SafeSet(part, "Material", MATERIAL_ENUM_MAP[state.ArmMaterial])
	else
		Util.SafeSet(part, "Material", saved.Material)
		if saved.MaterialVariant ~= nil then
			Util.SafeSet(part, "MaterialVariant", saved.MaterialVariant)
		end
	end

	if wantsTint then
		Util.SafeSet(part, "Color", state.ArmTintColor)
	else
		Util.SafeSet(part, "Color", saved.Color)
	end

	if wantsTrans then
		Util.SafeSet(part, "Transparency", Util.Clamp(math.max(saved.Transparency, state.ArmTransparency), 0, 0.95))
	else
		Util.SafeSet(part, "Transparency", saved.Transparency)
	end

	pcall(function()
		part:SetAttribute("RushArmStyled", true)
		part:SetAttribute("__RushArmPart", true)
	end)
end

local function refreshArmStyling()
	for part in pairs(armPartSnapshots) do
		if not part or not part.Parent then
			armPartSnapshots[part] = nil
		end
	end

	if not state.ArmStyleEnabled or shouldYieldArmsToFistsCosmetic() then
		restoreAllArmParts()
		return
	end

	local targets = collectArmParts()
	local targetSet = {}
	for _, part in ipairs(targets) do
		targetSet[part] = true
		applyStyleToArmPart(part)
	end
	for part in pairs(armPartSnapshots) do
		if not targetSet[part] then
			restoreArmPart(part)
		end
	end
end

local function scheduleArmRefresh()
	if not mounted or not state.ArmStyleEnabled then
		return
	end
	task.defer(function()
		if mounted and state.ArmStyleEnabled then
			refreshArmStyling()
		end
	end)
	-- Also re-check after RUSH WrapViewmodelClient's 0.3s pass
	task.delay(0.38, function()
		if mounted and state.ArmStyleEnabled then
			refreshArmStyling()
		end
	end)
end

local function restoreViewmodelOffsets()
	for vm, track in pairs(vmOffsetTracker) do
		if vm and vm.Parent and track.lastAppliedOffset then
			pcall(function()
				local curPivot = vm:GetPivot()
				if track.lastAppliedPivot and (curPivot.Position - track.lastAppliedPivot.Position).Magnitude < 0.01 then
					vm:PivotTo(curPivot * track.lastAppliedOffset:Inverse())
				end
			end)
		end
		vmOffsetTracker[vm] = nil
	end
end

local function updateActiveBadges()
	if not windowRef or type(windowRef.SetModuleActive) ~= "function" then
		return
	end
	if state.CustomFovEnabled or (state.ZoomEnabled and isZoomHeld) then
		local detail = isZoomHeld and ("Zoom " .. tostring(math.floor(state.ZoomFov)) .. "°") or ("FOV " .. tostring(math.floor(state.Fov)) .. "°")
		pcall(windowRef.SetModuleActive, windowRef, "Custom Camera", true, detail)
	else
		pcall(windowRef.SetModuleActive, windowRef, "Custom Camera", false)
	end

	local vmActive = state.ArmStyleEnabled or state.VmOffsetEnabled
	local vmDetail = nil
	if state.ArmStyleEnabled and state.ArmMaterial ~= "Original" then
		vmDetail = state.ArmMaterial
	elseif state.ArmStyleEnabled then
		vmDetail = "Arms"
	elseif state.VmOffsetEnabled then
		vmDetail = "Offset"
	end
	pcall(windowRef.SetModuleActive, windowRef, "Viewmodel Studio", vmActive, vmDetail)
end

local function restoreFovToOriginal()
	if GunModule and capturedGunUserFov then
		pcall(function()
			GunModule.userFOV = originalGunUserFov
		end)
	end
	local cam = getCamera()
	if cam and originalCameraFov ~= nil then
		Util.SafeSet(cam, "FieldOfView", originalCameraFov)
	end
end

local function syncGunModuleUserFov()
	if not GunModule then
		return
	end
	if state.CustomFovEnabled then
		pcall(function()
			GunModule.userFOV = state.Fov
		end)
	elseif capturedGunUserFov then
		pcall(function()
			GunModule.userFOV = originalGunUserFov
		end)
	end
end

local function refreshCameraRenderLoop()
	resolveGameModules()
	syncGunModuleUserFov()

	local needsFovLoop = state.CustomFovEnabled or state.ZoomEnabled
	local needsVmLoop = state.VmOffsetEnabled

	if needsFovLoop and RunService then
		if not isFovGuardBound then
			captureOriginalFov()
			isFovGuardBound = true
			maid:BindRenderStep("RushCameraFOV", FOV_RENDER_PRIORITY, function(dt)
				local cam = getCamera()
				if not cam then
					return
				end
				dt = math.min(dt, 0.1)

				-- Keep RUSH GunModule.userFOV synchronized while Custom FOV is enabled
				if state.CustomFovEnabled and GunModule and GunModule.userFOV ~= state.Fov then
					pcall(function()
						GunModule.userFOV = state.Fov
					end)
				end

				-- Update smooth cinematic zoom alpha
				local targetZoomAlpha = (state.ZoomEnabled and isZoomHeld) and 1 or 0
				if state.ZoomEnabled then
					local blend = 1 - math.exp(-state.ZoomSmoothness * dt)
					zoomAlpha = Util.Lerp(zoomAlpha, targetZoomAlpha, blend)
					if math.abs(zoomAlpha - targetZoomAlpha) < 0.002 then
						zoomAlpha = targetZoomAlpha
					end
				else
					zoomAlpha = 0
				end

				-- Respect RUSH native ADS/scope zoom when player is aiming and NOT holding cinematic zoom
				local inNativeAds = false
				if GunModule then
					local okAds, aiming = pcall(function()
						return (GunModule.isAiming == true) or (GunModule.scopedActive == true)
					end)
					if okAds and aiming then
						inNativeAds = true
					end
				end

				if zoomAlpha > 0.002 then
					local baseFov = state.CustomFovEnabled and state.Fov or cam.FieldOfView
					if not state.CustomFovEnabled and not inNativeAds then
						baseFov = (GunModule and tonumber(GunModule.userFOV)) or originalCameraFov or 70
					end
					local blendedFov = Util.Lerp(baseFov, state.ZoomFov, zoomAlpha)
					Util.SafeSet(cam, "FieldOfView", blendedFov)
				elseif state.CustomFovEnabled and not inNativeAds then
					if math.abs(cam.FieldOfView - state.Fov) > 0.02 then
						Util.SafeSet(cam, "FieldOfView", state.Fov)
					end
				end
			end)
		end
	else
		if isFovGuardBound then
			maid:UnbindRenderStep("RushCameraFOV")
			isFovGuardBound = false
		end
		zoomAlpha = 0
		restoreFovToOriginal()
	end

	if needsVmLoop and RunService then
		if not maid._renderSteps["RushViewmodelOffset"] then
			maid:BindRenderStep("RushViewmodelOffset", VM_OFFSET_PRIORITY, function()
				local ox, oy, oz = state.VmOffsetX, state.VmOffsetY, state.VmOffsetZ
				if math.abs(ox) < 0.001 and math.abs(oy) < 0.001 and math.abs(oz) < 0.001 then
					return
				end

				-- RUSH native path: offset CameraBone cleanly after ViewmodelScript (201), fading out with 1 - adsRaiseAlpha
				if ViewmodelController and type(ViewmodelController.getCameraBone) == "function" then
					local okRig, rigInView = true, true
					if type(ViewmodelController.rigInView) == "function" then
						okRig, rigInView = Util.SafeGameCall(ViewmodelController.rigInView)
					end
					if okRig and rigInView then
						local okCb, cb = Util.SafeGameCall(ViewmodelController.getCameraBone)
						if okCb and cb and cb.Parent and cb:IsA("BasePart") then
							local adsAlpha = 0
							if GunModule then
								local okA, a = pcall(function()
									return GunModule.adsRaiseAlpha
								end)
								if okA and type(a) == "number" then
									adsAlpha = Util.Clamp(a, 0, 1)
								end
							end
							local adsBlend = 1 - adsAlpha
							if adsBlend > 0.001 then
								pcall(function()
									cb.CFrame = cb.CFrame * CFrame.new(ox * adsBlend, oy * adsBlend, oz * adsBlend)
								end)
							end
						end
					end
					return
				end

				-- Generic fallback for non-RUSH games (drift-proof)
				local cam = Workspace and Workspace.CurrentCamera
				if not cam then
					return
				end
				local offsetCf = CFrame.new(ox, oy, oz)
				local activeSet = {}
				for _, vm in ipairs(cam:GetChildren()) do
					if vm:IsA("Model") and not Util.IsRushOwned(vm) then
						activeSet[vm] = true
						pcall(function()
							local curPivot = vm:GetPivot()
							local track = vmOffsetTracker[vm]
							local basePivot = curPivot
							if track and track.lastAppliedPivot and track.lastAppliedOffset then
								if (curPivot.Position - track.lastAppliedPivot.Position).Magnitude < 0.002 then
									basePivot = curPivot * track.lastAppliedOffset:Inverse()
								end
							end
							local newPivot = basePivot * offsetCf
							vm:PivotTo(newPivot)
							vmOffsetTracker[vm] = {
								lastAppliedOffset = offsetCf,
								lastAppliedPivot = newPivot,
							}
						end)
					end
				end
				for vm in pairs(vmOffsetTracker) do
					if not activeSet[vm] then
						vmOffsetTracker[vm] = nil
					end
				end
			end)
		end
	else
		maid:UnbindRenderStep("RushViewmodelOffset")
		restoreViewmodelOffsets()
	end

	updateActiveBadges()
end

local function watchCameraChildren(cam)
	maid:Remove("CamChildAdded")
	maid:Remove("CamDescAdded")
	if not cam then
		return
	end
	maid:Add(cam.ChildAdded:Connect(function(child)
		if state.ArmStyleEnabled and child:IsA("Model") and not Util.IsRushOwned(child) then
			scheduleArmRefresh()
		end
	end), "CamChildAdded")

	maid:Add(cam.DescendantAdded:Connect(function(desc)
		if state.ArmStyleEnabled and desc:IsA("BasePart") and RUSH_ARM_NAMES[desc.Name] then
			scheduleArmRefresh()
		end
	end), "CamDescAdded")
end

local function syncControlsFromState()
	isApplyingProgrammatically = true
	local function setCtrl(key, val)
		local ctrl = controls[key]
		if ctrl and type(ctrl.Set) == "function" then
			pcall(ctrl.Set, ctrl, val, true)
		end
	end
	setCtrl("CustomFovEnabled", state.CustomFovEnabled)
	setCtrl("Fov", state.Fov)
	setCtrl("ZoomEnabled", state.ZoomEnabled)
	setCtrl("ZoomKey", state.ZoomKey)
	setCtrl("ZoomFov", state.ZoomFov)
	setCtrl("ZoomSmoothness", state.ZoomSmoothness)
	setCtrl("VmOffsetEnabled", state.VmOffsetEnabled)
	setCtrl("VmOffsetX", state.VmOffsetX)
	setCtrl("VmOffsetY", state.VmOffsetY)
	setCtrl("VmOffsetZ", state.VmOffsetZ)
	setCtrl("ArmStyleEnabled", state.ArmStyleEnabled)
	setCtrl("ArmMaterial", state.ArmMaterial)
	setCtrl("ArmTintEnabled", state.ArmTintEnabled)
	setCtrl("ArmTintColor", state.ArmTintColor)
	setCtrl("ArmTransparency", state.ArmTransparency)
	isApplyingProgrammatically = false
end

function CameraModule.ResetToDefault(silent)
	state.CustomFovEnabled = false
	state.ZoomEnabled = false
	isZoomHeld = false
	zoomAlpha = 0
	state.VmOffsetEnabled = false
	state.VmOffsetX = 0
	state.VmOffsetY = 0
	state.VmOffsetZ = 0
	state.ArmStyleEnabled = false
	state.ArmMaterial = "Original"
	state.ArmTintEnabled = false
	state.ArmTransparency = 0

	refreshCameraRenderLoop()
	restoreAllArmParts()
	restoreViewmodelOffsets()
	syncControlsFromState()
	updateActiveBadges()

	if not silent then
		Util.PlaySound("toggle_off")
	end
end

function CameraModule.ExportConfig()
	return {
		CustomFovEnabled = state.CustomFovEnabled,
		Fov = state.Fov,
		ZoomEnabled = state.ZoomEnabled,
		ZoomKey = Util.KeyToString(state.ZoomKey),
		ZoomFov = state.ZoomFov,
		ZoomSmoothness = state.ZoomSmoothness,
		VmOffsetEnabled = state.VmOffsetEnabled,
		VmOffsetX = state.VmOffsetX,
		VmOffsetY = state.VmOffsetY,
		VmOffsetZ = state.VmOffsetZ,
		ArmStyleEnabled = state.ArmStyleEnabled,
		ArmMaterial = state.ArmMaterial,
		ArmTintEnabled = state.ArmTintEnabled,
		ArmTintColor = Util.ColorToTable(state.ArmTintColor),
		ArmTransparency = state.ArmTransparency,
	}
end

function CameraModule.ImportConfig(data)
	if type(data) ~= "table" then
		return
	end
	if type(data.CustomFovEnabled) == "boolean" then state.CustomFovEnabled = data.CustomFovEnabled end
	if type(data.Fov) == "number" then state.Fov = Util.Clamp(data.Fov, 60, 120) end
	if type(data.ZoomEnabled) == "boolean" then state.ZoomEnabled = data.ZoomEnabled end
	if data.ZoomKey ~= nil then state.ZoomKey = Util.StringToKey(data.ZoomKey, Enum.KeyCode.C) end
	if type(data.ZoomFov) == "number" then state.ZoomFov = Util.Clamp(data.ZoomFov, 15, 65) end
	if type(data.ZoomSmoothness) == "number" then state.ZoomSmoothness = Util.Clamp(data.ZoomSmoothness, 4, 24) end
	if type(data.VmOffsetEnabled) == "boolean" then state.VmOffsetEnabled = data.VmOffsetEnabled end
	if type(data.VmOffsetX) == "number" then state.VmOffsetX = Util.Clamp(data.VmOffsetX, -1.5, 1.5) end
	if type(data.VmOffsetY) == "number" then state.VmOffsetY = Util.Clamp(data.VmOffsetY, -1.5, 1.5) end
	if type(data.VmOffsetZ) == "number" then state.VmOffsetZ = Util.Clamp(data.VmOffsetZ, -1.5, 1.5) end
	if type(data.ArmStyleEnabled) == "boolean" then state.ArmStyleEnabled = data.ArmStyleEnabled end
	if type(data.ArmMaterial) == "string" then state.ArmMaterial = data.ArmMaterial end
	if type(data.ArmTintEnabled) == "boolean" then state.ArmTintEnabled = data.ArmTintEnabled end
	if data.ArmTintColor then state.ArmTintColor = Util.TableToColor(data.ArmTintColor, state.ArmTintColor) end
	if type(data.ArmTransparency) == "number" then state.ArmTransparency = Util.Clamp(data.ArmTransparency, 0, 0.9) end

	syncControlsFromState()
	refreshCameraRenderLoop()
	refreshArmStyling()
	updateActiveBadges()
end

function CameraModule.Mount(window, tab, context)
	if mounted then
		return
	end
	mounted = true
	windowRef = window
	sharedContext = context and context.shared or nil

	resolveGameModules()
	captureOriginalFov()

	-- Publish arm-part predicate to shared context so @skin-changer stays 100% conflict-free
	if sharedContext then
		sharedContext.isArmStyledPart = function(part)
			return armPartSnapshots[part] ~= nil
		end
		sharedContext.refreshArmStyling = function()
			if mounted and state.ArmStyleEnabled then
				scheduleArmRefresh()
			end
		end
	end

	watchCameraChildren(Workspace and Workspace.CurrentCamera)

	if Workspace then
		maid:Add(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			local newCam = Workspace.CurrentCamera
			currentCamera = newCam
			watchCameraChildren(newCam)
			scheduleArmRefresh()
		end), "CameraChanged")
	end

	-- Subscribe to RUSH native viewmodel rebuild & weapon equip hooks
	if ViewmodelRebuiltBindable then
		local okConn, conn = pcall(function()
			return ViewmodelRebuiltBindable.Event:Connect(function()
				scheduleArmRefresh()
			end)
		end)
		if okConn and conn then
			maid:Add(conn, "VmRebuilt")
		end
	end

	if ViewmodelController and type(ViewmodelController.onEquipApplied) == "function" then
		local okUnsub, unsub = Util.SafeGameCall(ViewmodelController.onEquipApplied, function()
			Util.RestoreIdentity()
			scheduleArmRefresh()
		end)
		if okUnsub and unsub ~= nil then
			if type(unsub) == "function" then
				maid:Add(function()
					Util.SafeGameCall(unsub)
				end, "VmEquipApplied")
			elseif typeof(unsub) == "RBXScriptConnection" then
				maid:Add(unsub, "VmEquipApplied")
			elseif type(unsub) == "table" then
				maid:Add(function()
					if type(unsub.Disconnect) == "function" then
						Util.SafeGameCall(unsub.Disconnect, unsub)
					elseif type(unsub.Destroy) == "function" then
						Util.SafeGameCall(unsub.Destroy, unsub)
					end
				end, "VmEquipApplied")
			end
		end
	end

	-- React immediately if @skin-changer toggles a Fists wrap or skin
	local lp = Players and Players.LocalPlayer
	if lp then
		for _, attrName in ipairs({ "__RushFistsWrapActive", "WrapEquipped_Fists", "SkinEquipped_Fists" }) do
			local okSig, conn = pcall(function()
				return lp:GetAttributeChangedSignal(attrName):Connect(function()
					if mounted and state.ArmStyleEnabled then
						refreshArmStyling()
					end
				end)
			end)
			if okSig and conn then
				maid:Add(conn, "FistsAttr_" .. attrName)
			end
		end
	end

	-- Left Column: Custom FOV & Smooth Cinematic Zoom
	local fovSec = tab:AddSection({
		title = "Field of View & Cinematic Zoom",
		description = "RenderStepped FOV guard (priority 205) & smooth hold-to-zoom",
		side = "left",
	})

	controls.CustomFovEnabled = fovSec:AddToggle({
		id = "cam_fov_enabled",
		title = "Custom Field of View",
		description = "Overrides base FOV smoothly while respecting native sniper ADS/scope",
		default = state.CustomFovEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.CustomFovEnabled = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			refreshCameraRenderLoop()
		end,
	})

	controls.Fov = fovSec:AddSlider({
		id = "cam_fov_value",
		title = "Field of View",
		min = 60,
		max = 120,
		step = 1,
		suffix = "°",
		default = state.Fov,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Fov = val
			syncGunModuleUserFov()
			if state.CustomFovEnabled then
				updateActiveBadges()
			end
		end,
	})

	fovSec:AddDivider()

	controls.ZoomEnabled = fovSec:AddToggle({
		id = "cam_zoom_enabled",
		title = "Smooth Cinematic Zoom",
		description = "Hold the zoom key below to smoothly focus camera FOV",
		default = state.ZoomEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ZoomEnabled = val
			if not val then
				isZoomHeld = false
			end
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			refreshCameraRenderLoop()
		end,
	})

	controls.ZoomKey = fovSec:AddKeybind({
		id = "cam_zoom_key",
		title = "Zoom Keybind (Hold)",
		description = "Default: C — ignores input while typing in chat or search",
		default = state.ZoomKey,
		mode = "hold",
		callback = function(isDown)
			if not state.ZoomEnabled then
				isZoomHeld = false
				return
			end
			isZoomHeld = isDown == true
			updateActiveBadges()
		end,
		onChanged = function(newKey)
			if isApplyingProgrammatically then return end
			state.ZoomKey = newKey
		end,
	})

	controls.ZoomFov = fovSec:AddSlider({
		id = "cam_zoom_fov",
		title = "Zoom Target FOV",
		min = 15,
		max = 65,
		step = 1,
		suffix = "°",
		default = state.ZoomFov,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ZoomFov = val
		end,
	})

	controls.ZoomSmoothness = fovSec:AddSlider({
		id = "cam_zoom_smooth",
		title = "Zoom Smoothness",
		description = "Higher values snap faster, lower values glide cinematically",
		min = 4,
		max = 24,
		step = 1,
		suffix = "",
		default = state.ZoomSmoothness,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ZoomSmoothness = val
		end,
	})

	-- Right Column: First-Person Viewmodel Aesthetics (Arms & Offset)
	local vmSec = tab:AddSection({
		title = "Viewmodel Arm Aesthetics",
		description = "Client-only styling for RightUpperArm, LeftUpperArm & Sleeves",
		side = "right",
	})

	vmSec:AddLabel({
		text = "Targets local first-person arms & sleeves only — weapon skins & wraps stay 100% untouched.",
		kind = "info",
		badge = "SKIN SAFE",
	})

	controls.ArmStyleEnabled = vmSec:AddToggle({
		id = "cam_arm_style",
		title = "Enable Arm / Glove Styling",
		description = "Apply custom material, tint or transparency to local viewmodel arms",
		default = state.ArmStyleEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ArmStyleEnabled = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			refreshArmStyling()
			updateActiveBadges()
		end,
	})

	controls.ArmMaterial = vmSec:AddDropdown({
		id = "cam_arm_material",
		title = "Arm Material",
		options = ARM_MATERIALS,
		default = state.ArmMaterial,
		searchable = false,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ArmMaterial = val
			if val ~= "Original" and not state.ArmStyleEnabled then
				state.ArmStyleEnabled = true
				syncControlsFromState()
			end
			Util.PlaySound("click")
			refreshArmStyling()
			updateActiveBadges()
		end,
	})

	controls.ArmTintEnabled = vmSec:AddToggle({
		id = "cam_arm_tint_enabled",
		title = "Arm / Glove Color Tint",
		default = state.ArmTintEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ArmTintEnabled = val
			if val and not state.ArmStyleEnabled then
				state.ArmStyleEnabled = true
				syncControlsFromState()
			end
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			refreshArmStyling()
			updateActiveBadges()
		end,
	})

	controls.ArmTintColor = vmSec:AddColorPicker({
		id = "cam_arm_tint_color",
		title = "Arm Tint Color",
		default = state.ArmTintColor,
		callback = function(col)
			if isApplyingProgrammatically then return end
			state.ArmTintColor = col
			if state.ArmStyleEnabled and state.ArmTintEnabled then
				refreshArmStyling()
			end
		end,
	})

	controls.ArmTransparency = vmSec:AddSlider({
		id = "cam_arm_trans",
		title = "Arm Transparency",
		min = 0,
		max = 0.9,
		step = 0.05,
		suffix = "",
		default = state.ArmTransparency,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ArmTransparency = val
			if val > 0.001 and not state.ArmStyleEnabled then
				state.ArmStyleEnabled = true
				syncControlsFromState()
			end
			refreshArmStyling()
			updateActiveBadges()
		end,
	})

	local offsetSec = tab:AddSection({
		title = "Viewmodel Offset",
		description = "ADS-aware hipfire positioning (fades cleanly to 0 when aiming)",
		side = "right",
	})

	controls.VmOffsetEnabled = offsetSec:AddToggle({
		id = "cam_vm_offset_enabled",
		title = "Enable Viewmodel Offset",
		description = "Offsets CameraBone gently on hipfire while keeping ADS sights aligned",
		default = state.VmOffsetEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.VmOffsetEnabled = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			refreshCameraRenderLoop()
		end,
	})

	controls.VmOffsetX = offsetSec:AddSlider({
		id = "cam_vm_ox",
		title = "Offset X (Left / Right)",
		min = -1.5,
		max = 1.5,
		step = 0.05,
		suffix = " st",
		default = state.VmOffsetX,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.VmOffsetX = val
		end,
	})

	controls.VmOffsetY = offsetSec:AddSlider({
		id = "cam_vm_oy",
		title = "Offset Y (Down / Up)",
		min = -1.5,
		max = 1.5,
		step = 0.05,
		suffix = " st",
		default = state.VmOffsetY,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.VmOffsetY = val
		end,
	})

	controls.VmOffsetZ = offsetSec:AddSlider({
		id = "cam_vm_oz",
		title = "Offset Z (Forward / Back)",
		min = -1.5,
		max = 1.5,
		step = 0.05,
		suffix = " st",
		default = state.VmOffsetZ,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.VmOffsetZ = val
		end,
	})

	offsetSec:AddButton({
		title = "Reset Camera & Viewmodel",
		variant = "secondary",
		callback = function()
			CameraModule.ResetToDefault(false)
			if windowRef and type(windowRef.Notify) == "function" then
				pcall(windowRef.Notify, windowRef, {
					title = "Camera Reset",
					message = "Restored original FOV, viewmodel offset & arm materials.",
					kind = "info",
					duration = 2.5,
				})
			end
		end,
	})

	if window and type(window.RegisterConfigKey) == "function" then
		pcall(window.RegisterConfigKey, window, "modules_camera", CameraModule.ExportConfig, CameraModule.ImportConfig)
	end
end

function CameraModule.Cleanup()
	state.CustomFovEnabled = false
	state.ZoomEnabled = false
	state.VmOffsetEnabled = false
	state.ArmStyleEnabled = false
	isZoomHeld = false
	zoomAlpha = 0
	isFovGuardBound = false

	maid:Clean()
	restoreAllArmParts()
	restoreViewmodelOffsets()
	restoreFovToOriginal()

	if sharedContext then
		sharedContext.isArmStyledPart = nil
		sharedContext.refreshArmStyling = nil
	end

	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "Custom Camera", false)
		pcall(windowRef.SetModuleActive, windowRef, "Viewmodel Studio", false)
	end

	mounted = false
	windowRef = nil
	sharedContext = nil
	controls = {}
	Util.RestoreIdentity()
end

return CameraModule
end

-- [RUSH MODULE: modules/crosshair]
__MODULES["modules/crosshair"] = function(...)
-- Rush Client Modules: Custom Crosshair Studio
-- Dedicated client-only ScreenGui crosshair overlay + live embedded UI mini-preview.
-- Integrates cleanly with RUSH CrosshairGui.Crosshair (never hides Hitmarker).
-- Strictly cosmetic / client-side. Full cleanup & cursor/crosshair restoration on unload.

local requireModule = _G.__RUSH_REQUIRE
local Util = requireModule("modules/util")

local Crosshair = {}

local RunService = Util.GetService("RunService")
local UserInputService = Util.GetService("UserInputService")
local Players = Util.GetService("Players")

local maid = Util.NewMaid()
local mounted = false
local windowRef = nil
local isApplyingProgrammatically = false

local overlayGui = nil
local overlayRig = nil
local previewRig = nil
local previewMetaLabel = nil
local previewBadge = nil
local previewStroke = nil

local originalMouseIconEnabled = nil
local didOverrideMouseIcon = false

local gameCrosshairFrame = nil
local originalGameCrosshairVisible = nil
local didOverrideGameCrosshair = false

local currentSpinAngle = 0
local currentDynamicOffset = 0
local breatheClock = 0

local PRESET_NAMES = {
	"Classic Pro",
	"Precision Dot",
	"Cyber Ring",
	"T-Style",
	"Dynamic Pulse",
}

local STYLE_NAMES = {
	"Cross",
	"T-Shape",
	"Dot",
	"Circle+Cross",
}

local PRESETS = {
	["Classic Pro"] = {
		Style = "Cross",
		Color = Color3.fromRGB(64, 255, 196),
		Outline = true,
		AccentOutline = false,
		OutlineColor = Color3.fromRGB(10, 12, 18),
		Opacity = 0.95,
		Length = 9,
		Thickness = 2,
		Gap = 4,
		CenterDot = false,
		DotSize = 3,
		Rotation = 0,
		SpinSpeed = 0,
		DynamicSpread = false,
		SpreadIntensity = 1.0,
	},
	["Precision Dot"] = {
		Style = "Dot",
		Color = Color3.fromRGB(255, 255, 255),
		Outline = true,
		AccentOutline = false,
		OutlineColor = Color3.fromRGB(12, 14, 20),
		Opacity = 1.0,
		Length = 6,
		Thickness = 2,
		Gap = 4,
		CenterDot = true,
		DotSize = 4,
		Rotation = 0,
		SpinSpeed = 0,
		DynamicSpread = false,
		SpreadIntensity = 0.8,
	},
	["Cyber Ring"] = {
		Style = "Circle+Cross",
		Color = Color3.fromRGB(168, 124, 255),
		Outline = true,
		AccentOutline = true,
		OutlineColor = Color3.fromRGB(56, 224, 255),
		Opacity = 0.92,
		Length = 7,
		Thickness = 2,
		Gap = 8,
		CenterDot = true,
		DotSize = 2,
		Rotation = 45,
		SpinSpeed = 24,
		DynamicSpread = true,
		SpreadIntensity = 1.1,
	},
	["T-Style"] = {
		Style = "T-Shape",
		Color = Color3.fromRGB(120, 255, 138),
		Outline = true,
		AccentOutline = false,
		OutlineColor = Color3.fromRGB(8, 10, 14),
		Opacity = 0.96,
		Length = 10,
		Thickness = 2,
		Gap = 4,
		CenterDot = true,
		DotSize = 2,
		Rotation = 0,
		SpinSpeed = 0,
		DynamicSpread = false,
		SpreadIntensity = 1.0,
	},
	["Dynamic Pulse"] = {
		Style = "Circle+Cross",
		Color = Color3.fromRGB(92, 224, 255),
		Outline = true,
		AccentOutline = false,
		OutlineColor = Color3.fromRGB(10, 14, 24),
		Opacity = 0.94,
		Length = 8,
		Thickness = 2,
		Gap = 5,
		CenterDot = true,
		DotSize = 2,
		Rotation = 0,
		SpinSpeed = 0,
		DynamicSpread = true,
		SpreadIntensity = 1.35,
	},
}

local state = {
	Enabled = false,
	Preset = "Classic Pro",
	Style = "Cross",
	Color = Color3.fromRGB(64, 255, 196),
	Outline = true,
	AccentOutline = false,
	OutlineColor = Color3.fromRGB(10, 12, 18),
	Opacity = 0.95,
	Length = 9,
	Thickness = 2,
	Gap = 4,
	CenterDot = false,
	DotSize = 3,
	Rotation = 0,
	SpinSpeed = 0,
	DynamicSpread = false,
	SpreadIntensity = 1.0,
	HideGameCrosshair = true,
	HideCursor = false,
}

local controls = {}

local function createArm(parent, name, anchorPoint)
	local outer = Instance.new("Frame")
	outer.Name = name
	outer.AnchorPoint = anchorPoint
	outer.BorderSizePixel = 0
	outer.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
	outer.ZIndex = 2
	outer.Parent = parent

	local inner = Instance.new("Frame")
	inner.Name = "Fill"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.BorderSizePixel = 0
	inner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	inner.ZIndex = 3
	inner.Parent = outer

	return { Outer = outer, Inner = inner }
end

local function createCrosshairRig(parent)
	local container = Instance.new("Frame")
	container.Name = "CrosshairRig"
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Position = UDim2.fromScale(0.5, 0.5)
	container.Size = UDim2.fromOffset(0, 0)
	container.BackgroundTransparency = 1
	container.BorderSizePixel = 0
	container.ZIndex = 5
	container.Parent = parent

	-- Rotatable holder for the 4 arms
	local armsHolder = Instance.new("Frame")
	armsHolder.Name = "ArmsHolder"
	armsHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	armsHolder.Position = UDim2.fromScale(0.5, 0.5)
	armsHolder.Size = UDim2.fromOffset(0, 0)
	armsHolder.BackgroundTransparency = 1
	armsHolder.BorderSizePixel = 0
	armsHolder.ZIndex = 5
	armsHolder.Parent = container

	local topArm = createArm(armsHolder, "Top", Vector2.new(0.5, 1))
	local bottomArm = createArm(armsHolder, "Bottom", Vector2.new(0.5, 0))
	local leftArm = createArm(armsHolder, "Left", Vector2.new(1, 0.5))
	local rightArm = createArm(armsHolder, "Right", Vector2.new(0, 0.5))

	-- Circle ring (outline + main ring)
	local ringOutline = Instance.new("Frame")
	ringOutline.Name = "RingOutline"
	ringOutline.AnchorPoint = Vector2.new(0.5, 0.5)
	ringOutline.Position = UDim2.fromScale(0.5, 0.5)
	ringOutline.BackgroundTransparency = 1
	ringOutline.BorderSizePixel = 0
	ringOutline.ZIndex = 3
	ringOutline.Parent = container

	local ringOutlineCorner = Instance.new("UICorner")
	ringOutlineCorner.CornerRadius = UDim.new(1, 0)
	ringOutlineCorner.Parent = ringOutline

	local ringOutlineStroke = Instance.new("UIStroke")
	ringOutlineStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ringOutlineStroke.Parent = ringOutline

	local ringMain = Instance.new("Frame")
	ringMain.Name = "RingMain"
	ringMain.AnchorPoint = Vector2.new(0.5, 0.5)
	ringMain.Position = UDim2.fromScale(0.5, 0.5)
	ringMain.BackgroundTransparency = 1
	ringMain.BorderSizePixel = 0
	ringMain.ZIndex = 4
	ringMain.Parent = container

	local ringMainCorner = Instance.new("UICorner")
	ringMainCorner.CornerRadius = UDim.new(1, 0)
	ringMainCorner.Parent = ringMain

	local ringMainStroke = Instance.new("UIStroke")
	ringMainStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ringMainStroke.Parent = ringMain

	-- Center dot
	local dotOuter = Instance.new("Frame")
	dotOuter.Name = "CenterDot"
	dotOuter.AnchorPoint = Vector2.new(0.5, 0.5)
	dotOuter.Position = UDim2.fromScale(0.5, 0.5)
	dotOuter.BorderSizePixel = 0
	dotOuter.ZIndex = 6
	dotOuter.Parent = container

	local dotOuterCorner = Instance.new("UICorner")
	dotOuterCorner.CornerRadius = UDim.new(1, 0)
	dotOuterCorner.Parent = dotOuter

	local dotInner = Instance.new("Frame")
	dotInner.Name = "Fill"
	dotInner.AnchorPoint = Vector2.new(0.5, 0.5)
	dotInner.Position = UDim2.fromScale(0.5, 0.5)
	dotInner.BorderSizePixel = 0
	dotInner.ZIndex = 7
	dotInner.Parent = dotOuter

	local dotInnerCorner = Instance.new("UICorner")
	dotInnerCorner.CornerRadius = UDim.new(1, 0)
	dotInnerCorner.Parent = dotInner

	return {
		Container = container,
		ArmsHolder = armsHolder,
		Top = topArm,
		Bottom = bottomArm,
		Left = leftArm,
		Right = rightArm,
		RingOutline = ringOutline,
		RingOutlineStroke = ringOutlineStroke,
		RingMain = ringMain,
		RingMainStroke = ringMainStroke,
		DotOuter = dotOuter,
		DotInner = dotInner,
	}
end

local function updateRig(rig, dynamicExtra, spinAngle)
	if not rig or not rig.Container or not rig.Container.Parent then
		return
	end

	local style = state.Style
	local showCross = (style == "Cross" or style == "Circle+Cross")
	local showT = (style == "T-Shape")
	local showDotStyle = (style == "Dot")
	local showRing = (style == "Circle+Cross")

	local mainColor = state.Color
	local outlineOn = state.Outline
	local outlineColor = state.AccentOutline and state.OutlineColor or Color3.fromRGB(10, 12, 18)
	local opacity = Util.Clamp(state.Opacity, 0.05, 1)
	local fillTrans = 1 - opacity
	local outlineTrans = outlineOn and (1 - opacity * (state.AccentOutline and 0.72 or 0.88)) or 1
	local pad = outlineOn and 1 or 0

	local L = math.max(1, math.floor(state.Length + 0.5))
	local T = math.max(1, math.floor(state.Thickness + 0.5))
	local G = math.max(0, math.floor(state.Gap + (dynamicExtra or 0) + 0.5))
	local D = math.max(1, math.floor(state.DotSize + 0.5))

	rig.ArmsHolder.Rotation = (state.Rotation + (spinAngle or 0)) % 360

	local function applyArm(arm, visible, posX, posY, width, height)
		arm.Outer.Visible = visible
		if not visible then
			return
		end
		arm.Outer.Position = UDim2.fromOffset(posX, posY)
		arm.Outer.Size = UDim2.fromOffset(width + pad * 2, height + pad * 2)
		arm.Outer.BackgroundColor3 = outlineColor
		arm.Outer.BackgroundTransparency = outlineTrans

		arm.Inner.Size = UDim2.fromOffset(width, height)
		arm.Inner.BackgroundColor3 = mainColor
		arm.Inner.BackgroundTransparency = fillTrans
	end

	applyArm(rig.Top, showCross, 0, -G, T, L)
	applyArm(rig.Bottom, showCross or showT, 0, G, T, L)
	applyArm(rig.Left, showCross or showT, -G, 0, L, T)
	applyArm(rig.Right, showCross or showT, G, 0, L, T)

	-- Center Dot (always visible in Dot style, otherwise toggled by CenterDot)
	local dotVisible = showDotStyle or state.CenterDot
	rig.DotOuter.Visible = dotVisible
	if dotVisible then
		local dotDim = showDotStyle and math.max(2, D) or D
		rig.DotOuter.Size = UDim2.fromOffset(dotDim + pad * 2, dotDim + pad * 2)
		rig.DotOuter.BackgroundColor3 = outlineColor
		rig.DotOuter.BackgroundTransparency = outlineTrans

		rig.DotInner.Size = UDim2.fromOffset(dotDim, dotDim)
		rig.DotInner.BackgroundColor3 = mainColor
		rig.DotInner.BackgroundTransparency = fillTrans
	end

	-- Circle Ring
	rig.RingMain.Visible = showRing
	rig.RingOutline.Visible = showRing and outlineOn
	if showRing then
		local ringDiameter = math.max(12, math.floor((G + 3) * 2))
		local ringThickness = math.max(1, math.floor(T * 0.8 + 0.5))
		rig.RingMain.Size = UDim2.fromOffset(ringDiameter, ringDiameter)
		rig.RingMainStroke.Color = mainColor
		rig.RingMainStroke.Thickness = ringThickness
		rig.RingMainStroke.Transparency = fillTrans

		if outlineOn then
			rig.RingOutline.Size = UDim2.fromOffset(ringDiameter, ringDiameter)
			rig.RingOutlineStroke.Color = outlineColor
			rig.RingOutlineStroke.Thickness = ringThickness + 2
			rig.RingOutlineStroke.Transparency = outlineTrans
		end
	end
end

local function findGameCrosshairFrame()
	local lp = Players and Players.LocalPlayer
	if not lp then
		return nil
	end
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local cg = pg:FindFirstChild("CrosshairGui")
	if not cg then
		return nil
	end
	-- Strictly target CrosshairGui.Crosshair (NEVER CrosshairGui.Enabled, preserving Hitmarker!)
	local frame = cg:FindFirstChild("Crosshair")
	if frame and frame:IsA("GuiObject") then
		return frame
	end
	return nil
end

local function restoreGameCrosshair()
	maid:Remove("GameCrosshairVisGuard")
	if didOverrideGameCrosshair and gameCrosshairFrame and gameCrosshairFrame.Parent then
		Util.SafeSet(gameCrosshairFrame, "Visible", originalGameCrosshairVisible ~= false)
	end
	didOverrideGameCrosshair = false
	originalGameCrosshairVisible = nil
	gameCrosshairFrame = nil
end

local function updateGameCrosshairState()
	local shouldHide = state.Enabled and state.HideGameCrosshair
	if shouldHide then
		local frame = findGameCrosshairFrame()
		if frame then
			if gameCrosshairFrame ~= frame then
				restoreGameCrosshair()
				gameCrosshairFrame = frame
				local ok, orig = Util.SafeGet(frame, "Visible")
				originalGameCrosshairVisible = ok and orig or true
				didOverrideGameCrosshair = true
			end
			Util.SafeSet(frame, "Visible", false)
			if not maid._keyed.GameCrosshairVisGuard then
				maid:Add(frame:GetPropertyChangedSignal("Visible"):Connect(function()
					if state.Enabled and state.HideGameCrosshair and frame.Visible then
						Util.SafeSet(frame, "Visible", false)
					end
				end), "GameCrosshairVisGuard")
			end
		end
	else
		restoreGameCrosshair()
	end
end

local function updateMouseIconState()
	if not UserInputService then
		return
	end
	local shouldHide = state.Enabled and state.HideCursor
	if shouldHide then
		if not didOverrideMouseIcon then
			local ok, orig = Util.SafeGet(UserInputService, "MouseIconEnabled")
			if ok then
				originalMouseIconEnabled = orig
			else
				originalMouseIconEnabled = true
			end
			didOverrideMouseIcon = true
		end
		Util.SafeSet(UserInputService, "MouseIconEnabled", false)
	else
		if didOverrideMouseIcon then
			Util.SafeSet(UserInputService, "MouseIconEnabled", originalMouseIconEnabled ~= false)
			didOverrideMouseIcon = false
			originalMouseIconEnabled = nil
		end
	end
end

local function ensureOverlayGui()
	if overlayGui and overlayGui.Parent then
		return overlayGui
	end
	local guiParent = Util.GetGuiParent()
	if not guiParent then
		return nil
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "RushCrosshairOverlay"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 45 -- Strictly below Rush menu (DisplayOrder 1000)
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function()
		sg:SetAttribute("RushOwned", true)
	end)
	sg.Parent = guiParent
	overlayGui = sg
	overlayRig = createCrosshairRig(sg)
	maid:Add(sg, "OverlayGui")
	return sg
end

local function refreshLoopState()
	local needsLoop = (state.SpinSpeed > 0.01) or state.DynamicSpread
	if needsLoop and RunService then
		if not maid._keyed.AnimateLoop then
			maid:Add(RunService.RenderStepped:Connect(function(dt)
				dt = math.min(dt, 0.1)
				if state.SpinSpeed > 0.01 then
					currentSpinAngle = (currentSpinAngle + state.SpinSpeed * dt) % 360
				else
					currentSpinAngle = 0
				end

				local targetSpread = 0
				if state.DynamicSpread then
					breatheClock += dt
					local idlePulse = (math.sin(breatheClock * 2.4) * 0.5 + 0.5) * 1.6

					local moveFactor = 0
					local lp = Players and Players.LocalPlayer
					local char = lp and lp.Character
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					if hum then
						local okMove, md = Util.SafeGet(hum, "MoveDirection")
						if okMove and typeof(md) == "Vector3" then
							moveFactor = Util.Clamp(md.Magnitude, 0, 1) * 5.0
						end
						local okState, st = pcall(function()
							return hum:GetState()
						end)
						if okState and (st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping) then
							moveFactor += 4.0
						end
					end

					local mouseFactor = 0
					if UserInputService then
						local okDelta, delta = pcall(function()
							return UserInputService:GetMouseDelta()
						end)
						if okDelta and typeof(delta) == "Vector2" then
							mouseFactor = Util.Clamp(delta.Magnitude * 0.12, 0, 4.0)
						end
					end

					targetSpread = (idlePulse + moveFactor + mouseFactor) * state.SpreadIntensity
				end

				local alpha = 1 - math.exp(-12 * dt)
				currentDynamicOffset = Util.Lerp(currentDynamicOffset, targetSpread, alpha)

				local overlayActive = (overlayGui ~= nil and overlayGui.Enabled and overlayRig ~= nil)
				local previewVisible = (previewRig ~= nil and previewRig.Container ~= nil and previewRig.Container.Parent ~= nil)
				if previewVisible and windowRef and type(windowRef.IsVisible) == "function" then
					local okVis, vis = pcall(windowRef.IsVisible, windowRef)
					if okVis and not vis then
						previewVisible = false
					end
				end
				if not overlayActive and not previewVisible then
					return
				end

				if overlayActive then
					updateRig(overlayRig, currentDynamicOffset, currentSpinAngle)
				end
				if previewVisible then
					local previewExtra = state.DynamicSpread and (currentDynamicOffset > 0.05 and currentDynamicOffset or ((math.sin(breatheClock * 2.4) * 0.5 + 0.5) * 2.2 * state.SpreadIntensity)) or 0
					updateRig(previewRig, previewExtra, currentSpinAngle)
				end
			end), "AnimateLoop")
		end
	else
		maid:Remove("AnimateLoop")
		currentSpinAngle = 0
		currentDynamicOffset = 0
	end
end

local function applyCrosshairState()
	if state.Enabled then
		local gui = ensureOverlayGui()
		if gui then
			gui.Enabled = true
		end
	elseif overlayGui then
		overlayGui.Enabled = false
	end

	updateMouseIconState()
	updateGameCrosshairState()
	refreshLoopState()

	if overlayRig then
		updateRig(overlayRig, currentDynamicOffset, currentSpinAngle)
	end
	if previewRig then
		updateRig(previewRig, currentDynamicOffset, currentSpinAngle)
	end
	if previewMetaLabel and previewMetaLabel.Parent then
		previewMetaLabel.Text = string.format("%s  •  %dpx  •  %d%%", state.Style, math.floor(state.Length + 0.5), math.floor(state.Opacity * 100 + 0.5))
	end

	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "Custom Crosshair", state.Enabled, state.Enabled and state.Style or nil)
	end
end

local function syncControlsFromState()
	isApplyingProgrammatically = true
	local function setCtrl(key, val)
		local ctrl = controls[key]
		if ctrl and type(ctrl.Set) == "function" then
			pcall(ctrl.Set, ctrl, val, true)
		end
	end
	setCtrl("Enabled", state.Enabled)
	setCtrl("Preset", state.Preset)
	setCtrl("Style", state.Style)
	setCtrl("Color", state.Color)
	setCtrl("Outline", state.Outline)
	setCtrl("AccentOutline", state.AccentOutline)
	setCtrl("OutlineColor", state.OutlineColor)
	setCtrl("Opacity", state.Opacity)
	setCtrl("Length", state.Length)
	setCtrl("Thickness", state.Thickness)
	setCtrl("Gap", state.Gap)
	setCtrl("CenterDot", state.CenterDot)
	setCtrl("DotSize", state.DotSize)
	setCtrl("Rotation", state.Rotation)
	setCtrl("SpinSpeed", state.SpinSpeed)
	setCtrl("DynamicSpread", state.DynamicSpread)
	setCtrl("SpreadIntensity", state.SpreadIntensity)
	setCtrl("HideGameCrosshair", state.HideGameCrosshair)
	setCtrl("HideCursor", state.HideCursor)
	isApplyingProgrammatically = false
end

function Crosshair.ApplyPreset(presetName, silent)
	local p = PRESETS[presetName]
	if not p then
		return
	end
	state.Preset = presetName
	for k, v in pairs(p) do
		state[k] = v
	end
	syncControlsFromState()
	applyCrosshairState()
	if not silent then
		Util.PlaySound("preset")
		if windowRef and type(windowRef.Notify) == "function" then
			pcall(windowRef.Notify, windowRef, {
				title = "Crosshair Preset",
				message = "Loaded " .. presetName .. " crosshair.",
				kind = "success",
				duration = 2.0,
			})
		end
	end
end

function Crosshair.ResetToDefault(silent)
	state.Enabled = false
	state.HideCursor = false
	state.HideGameCrosshair = true
	Crosshair.ApplyPreset("Classic Pro", true)
	if not silent then
		Util.PlaySound("toggle_off")
	end
end

function Crosshair.ExportConfig()
	return {
		Enabled = state.Enabled,
		Preset = state.Preset,
		Style = state.Style,
		Color = Util.ColorToTable(state.Color),
		Outline = state.Outline,
		AccentOutline = state.AccentOutline,
		OutlineColor = Util.ColorToTable(state.OutlineColor),
		Opacity = state.Opacity,
		Length = state.Length,
		Thickness = state.Thickness,
		Gap = state.Gap,
		CenterDot = state.CenterDot,
		DotSize = state.DotSize,
		Rotation = state.Rotation,
		SpinSpeed = state.SpinSpeed,
		DynamicSpread = state.DynamicSpread,
		SpreadIntensity = state.SpreadIntensity,
		HideGameCrosshair = state.HideGameCrosshair,
		HideCursor = state.HideCursor,
	}
end

function Crosshair.ImportConfig(data)
	if type(data) ~= "table" then
		return
	end
	if type(data.Enabled) == "boolean" then state.Enabled = data.Enabled end
	if type(data.Preset) == "string" then state.Preset = data.Preset end
	if type(data.Style) == "string" then state.Style = data.Style end
	if data.Color then state.Color = Util.TableToColor(data.Color, state.Color) end
	if type(data.Outline) == "boolean" then state.Outline = data.Outline end
	if type(data.AccentOutline) == "boolean" then state.AccentOutline = data.AccentOutline end
	if data.OutlineColor then state.OutlineColor = Util.TableToColor(data.OutlineColor, state.OutlineColor) end
	if type(data.Opacity) == "number" then state.Opacity = Util.Clamp(data.Opacity, 0.1, 1) end
	if type(data.Length) == "number" then state.Length = Util.Clamp(data.Length, 2, 32) end
	if type(data.Thickness) == "number" then state.Thickness = Util.Clamp(data.Thickness, 1, 8) end
	if type(data.Gap) == "number" then state.Gap = Util.Clamp(data.Gap, 0, 24) end
	if type(data.CenterDot) == "boolean" then state.CenterDot = data.CenterDot end
	if type(data.DotSize) == "number" then state.DotSize = Util.Clamp(data.DotSize, 1, 10) end
	if type(data.Rotation) == "number" then state.Rotation = Util.Clamp(data.Rotation, 0, 360) end
	if type(data.SpinSpeed) == "number" then state.SpinSpeed = Util.Clamp(data.SpinSpeed, 0, 360) end
	if type(data.DynamicSpread) == "boolean" then state.DynamicSpread = data.DynamicSpread end
	if type(data.SpreadIntensity) == "number" then state.SpreadIntensity = Util.Clamp(data.SpreadIntensity, 0.2, 2.5) end
	if type(data.HideGameCrosshair) == "boolean" then state.HideGameCrosshair = data.HideGameCrosshair end
	if type(data.HideCursor) == "boolean" then state.HideCursor = data.HideCursor end

	syncControlsFromState()
	applyCrosshairState()
end

local function buildPreviewCanvas(container)
	if not container then
		return
	end
	local canvas = Instance.new("Frame")
	canvas.Name = "CrosshairPreviewCanvas"
	canvas.Size = UDim2.new(1, 0, 1, 0)
	canvas.BackgroundColor3 = Color3.fromRGB(11, 13, 20)
	canvas.BorderSizePixel = 0
	canvas.ClipsDescendants = true
	canvas.Parent = container

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = canvas

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(72, 82, 112)
	stroke.Transparency = 0.65
	stroke.Thickness = 1
	stroke.Parent = canvas
	previewStroke = stroke

	local grad = Instance.new("UIGradient")
	grad.Rotation = 135
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 26, 40)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(13, 15, 24)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(19, 22, 36)),
	})
	grad.Parent = canvas

	-- Subtle center alignment hairlines so user can verify pixel symmetry
	local hGuide = Instance.new("Frame")
	hGuide.Name = "HGuide"
	hGuide.AnchorPoint = Vector2.new(0.5, 0.5)
	hGuide.Position = UDim2.fromScale(0.5, 0.5)
	hGuide.Size = UDim2.new(0.86, 0, 0, 1)
	hGuide.BackgroundColor3 = Color3.fromRGB(180, 195, 230)
	hGuide.BackgroundTransparency = 0.92
	hGuide.BorderSizePixel = 0
	hGuide.ZIndex = 1
	hGuide.Parent = canvas

	local vGuide = Instance.new("Frame")
	vGuide.Name = "VGuide"
	vGuide.AnchorPoint = Vector2.new(0.5, 0.5)
	vGuide.Position = UDim2.fromScale(0.5, 0.5)
	vGuide.Size = UDim2.new(0, 1, 0.82, 0)
	vGuide.BackgroundColor3 = Color3.fromRGB(180, 195, 230)
	vGuide.BackgroundTransparency = 0.92
	vGuide.BorderSizePixel = 0
	vGuide.ZIndex = 1
	vGuide.Parent = canvas

	local badge = Instance.new("TextLabel")
	badge.Name = "LiveBadge"
	badge.Position = UDim2.fromOffset(10, 8)
	badge.Size = UDim2.fromOffset(92, 18)
	badge.BackgroundColor3 = Color3.fromRGB(24, 28, 44)
	badge.BackgroundTransparency = 0.25
	badge.BorderSizePixel = 0
	badge.Text = "LIVE PREVIEW"
	badge.TextColor3 = Color3.fromRGB(172, 186, 220)
	badge.TextSize = 10
	badge.ZIndex = 8
	Util.ApplyFont(badge, Enum.Font.GothamBold)
	badge.Parent = canvas

	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UDim.new(0, 5)
	badgeCorner.Parent = badge
	previewBadge = badge

	local meta = Instance.new("TextLabel")
	meta.Name = "MetaLabel"
	meta.AnchorPoint = Vector2.new(1, 1)
	meta.Position = UDim2.new(1, -10, 1, -8)
	meta.Size = UDim2.fromOffset(180, 16)
	meta.BackgroundTransparency = 1
	meta.TextXAlignment = Enum.TextXAlignment.Right
	meta.TextColor3 = Color3.fromRGB(140, 152, 182)
	meta.TextSize = 11
	meta.ZIndex = 8
	Util.ApplyFont(meta, Enum.Font.RobotoMono)
	meta.Parent = canvas
	previewMetaLabel = meta

	previewRig = createCrosshairRig(canvas)
end

function Crosshair.Mount(window, tab, _context)
	if mounted then
		return
	end
	mounted = true
	windowRef = window

	-- Left Column: Live Preview + Master Controls + Style & Color
	local previewSec = tab:AddSection({
		title = "Crosshair Preview & Presets",
		description = "Real-time WYSIWYG crosshair preview with centered overlay",
		side = "left",
	})

	local previewContainer = previewSec:AddCustomFrame({
		height = 152,
		padding = 0,
		transparent = true,
	})
	buildPreviewCanvas(previewContainer)

	local function applyPreviewTheme(theme)
		if type(theme) ~= "table" then
			return
		end
		if previewStroke and previewStroke.Parent and theme.border then
			previewStroke.Color = theme.border
		end
		if previewBadge and previewBadge.Parent and theme.primary then
			previewBadge.TextColor3 = theme.primary
		end
	end
	if window and type(window.GetTheme) == "function" then
		local okT, curTheme = pcall(window.GetTheme, window)
		if okT and curTheme then
			applyPreviewTheme(curTheme)
		end
	end
	if window and type(window.OnThemeChanged) == "function" then
		local okU, unsub = pcall(window.OnThemeChanged, window, applyPreviewTheme)
		if okU and type(unsub) == "function" then
			maid:Add(unsub, "PreviewThemeUnsub")
		end
	end

	controls.Enabled = previewSec:AddToggle({
		id = "xhair_enabled",
		title = "Enable Custom Crosshair",
		description = "Render crisp pixel-centered crosshair overlay on screen",
		default = state.Enabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Enabled = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.Preset = previewSec:AddDropdown({
		id = "xhair_preset",
		title = "Crosshair Preset",
		description = "Quickly load a curated pro or stylized reticle",
		options = PRESET_NAMES,
		default = state.Preset,
		searchable = false,
		callback = function(val)
			if isApplyingProgrammatically then return end
			Crosshair.ApplyPreset(val, false)
		end,
	})

	controls.Style = previewSec:AddSegmented({
		id = "xhair_style",
		title = "Reticle Style",
		options = STYLE_NAMES,
		default = state.Style,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Style = val
			Util.PlaySound("click")
			applyCrosshairState()
		end,
	})

	controls.Color = previewSec:AddColorPicker({
		id = "xhair_color",
		title = "Primary Color",
		default = state.Color,
		callback = function(col)
			if isApplyingProgrammatically then return end
			state.Color = col
			applyCrosshairState()
		end,
	})

	controls.Outline = previewSec:AddToggle({
		id = "xhair_outline",
		title = "Crisp Outline",
		description = "1px high-contrast border for clarity over bright surfaces",
		default = state.Outline,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Outline = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.AccentOutline = previewSec:AddToggle({
		id = "xhair_accent_outline",
		title = "Accent Outline Tint",
		description = "Use custom Outline Color instead of dark obsidian border",
		default = state.AccentOutline,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.AccentOutline = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.OutlineColor = previewSec:AddColorPicker({
		id = "xhair_outline_color",
		title = "Outline Color",
		default = state.OutlineColor,
		callback = function(col)
			if isApplyingProgrammatically then return end
			state.OutlineColor = col
			applyCrosshairState()
		end,
	})

	controls.HideGameCrosshair = previewSec:AddToggle({
		id = "xhair_hide_game",
		title = "Hide Built-In Crosshair",
		description = "Hides RUSH default Crosshair frame while keeping Hitmarkers visible",
		default = state.HideGameCrosshair,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.HideGameCrosshair = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.HideCursor = previewSec:AddToggle({
		id = "xhair_hide_cursor",
		title = "Hide System Cursor",
		description = "Optional MouseIconEnabled override while crosshair is active",
		default = state.HideCursor,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.HideCursor = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	-- Right Column: Geometry, Center Dot, Rotation & Dynamic Spread
	local geoSec = tab:AddSection({
		title = "Geometry & Dynamics",
		description = "Fine-tune dimensions, rotation, spin & movement breathing",
		side = "right",
	})

	controls.Opacity = geoSec:AddSlider({
		id = "xhair_opacity",
		title = "Opacity",
		min = 0.1,
		max = 1.0,
		step = 0.05,
		suffix = "",
		default = state.Opacity,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Opacity = val
			applyCrosshairState()
		end,
	})

	controls.Length = geoSec:AddSlider({
		id = "xhair_length",
		title = "Line Length",
		min = 2,
		max = 32,
		step = 1,
		suffix = "px",
		default = state.Length,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Length = val
			applyCrosshairState()
		end,
	})

	controls.Thickness = geoSec:AddSlider({
		id = "xhair_thickness",
		title = "Line Thickness",
		min = 1,
		max = 8,
		step = 1,
		suffix = "px",
		default = state.Thickness,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Thickness = val
			applyCrosshairState()
		end,
	})

	controls.Gap = geoSec:AddSlider({
		id = "xhair_gap",
		title = "Center Gap",
		min = 0,
		max = 24,
		step = 1,
		suffix = "px",
		default = state.Gap,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Gap = val
			applyCrosshairState()
		end,
	})

	controls.CenterDot = geoSec:AddToggle({
		id = "xhair_center_dot",
		title = "Center Dot",
		description = "Display a centered precision dot",
		default = state.CenterDot,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.CenterDot = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.DotSize = geoSec:AddSlider({
		id = "xhair_dot_size",
		title = "Dot Size",
		min = 1,
		max = 10,
		step = 1,
		suffix = "px",
		default = state.DotSize,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.DotSize = val
			applyCrosshairState()
		end,
	})

	controls.Rotation = geoSec:AddSlider({
		id = "xhair_rotation",
		title = "Rotation Angle",
		min = 0,
		max = 360,
		step = 1,
		suffix = "°",
		default = state.Rotation,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Rotation = val
			applyCrosshairState()
		end,
	})

	controls.SpinSpeed = geoSec:AddSlider({
		id = "xhair_spin",
		title = "Smooth Spin Speed",
		description = "0 = static, >0 rotates reticle smoothly every frame",
		min = 0,
		max = 360,
		step = 5,
		suffix = "°/s",
		default = state.SpinSpeed,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.SpinSpeed = val
			applyCrosshairState()
		end,
	})

	controls.DynamicSpread = geoSec:AddToggle({
		id = "xhair_dynamic",
		title = "Dynamic Breathing / Spread",
		description = "Subtle idle pulse + smooth expansion on movement & look",
		default = state.DynamicSpread,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.DynamicSpread = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.SpreadIntensity = geoSec:AddSlider({
		id = "xhair_spread_intensity",
		title = "Spread Sensitivity",
		min = 0.2,
		max = 2.5,
		step = 0.05,
		suffix = "x",
		default = state.SpreadIntensity,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.SpreadIntensity = val
			applyCrosshairState()
		end,
	})

	-- Watch PlayerGui for CrosshairGui respawns
	local lp = Players and Players.LocalPlayer
	local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
	if pg then
		maid:Add(pg.ChildAdded:Connect(function(child)
			if child.Name == "CrosshairGui" and state.Enabled and state.HideGameCrosshair then
				task.defer(updateGameCrosshairState)
			end
		end), "PlayerGuiCrosshairWatch")
	end

	applyCrosshairState()

	if window and type(window.RegisterConfigKey) == "function" then
		pcall(window.RegisterConfigKey, window, "modules_crosshair", Crosshair.ExportConfig, Crosshair.ImportConfig)
	end
end

function Crosshair.Cleanup()
	state.Enabled = false
	state.HideCursor = false
	updateMouseIconState()
	restoreGameCrosshair()
	maid:Clean()
	overlayGui = nil
	overlayRig = nil
	previewRig = nil
	previewMetaLabel = nil
	previewBadge = nil
	previewStroke = nil
	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "Custom Crosshair", false)
	end
	mounted = false
	windowRef = nil
	controls = {}
end

return Crosshair
end

-- [RUSH MODULE: modules/init]
__MODULES["modules/init"] = function(...)
-- Rush Client Modules Entry Point (src/modules/init.luau)
-- Registers strictly client-side Visuals, Crosshair, Camera/Viewmodel & Performance studios.

local requireModule = _G.__RUSH_REQUIRE

local Util = requireModule("modules/util")
local Atmosphere = requireModule("modules/atmosphere")
local Crosshair = requireModule("modules/crosshair")
local CameraModule = requireModule("modules/camera")
local Performance = requireModule("modules/performance")

local Modules = {
	Atmosphere = Atmosphere,
	Crosshair = Crosshair,
	Camera = CameraModule,
	Performance = Performance,
}

local mounted = false

local CLIENT_BADGE_COLOR = Color3.fromRGB(16, 185, 129)

function Modules.RestoreAllVisuals(silent)
	pcall(Atmosphere.ResetToDefault, true)
	pcall(Crosshair.ResetToDefault, true)
	pcall(CameraModule.ResetToDefault, true)
	pcall(Performance.ResetToDefault, true)
	if not silent then
		pcall(Performance.PlaySound, "notify")
	end
end

function Modules.Mount(window, context)
	if mounted then
		return
	end
	mounted = true

	local modContext = {
		shared = (context and context.shared) or {},
		env = context and context.env or nil,
		window = window,
		restoreAllVisuals = function()
			Modules.RestoreAllVisuals(true)
		end,
	}

	-- Tab 1: Visuals & Atmosphere Studio (order = 20)
	local visualsTab = window:AddTab({
		id = "visuals",
		title = "Visuals",
		subtitle = "Atmosphere presets, lighting, color grading, bloom & skybox",
		icon = "✦",
		order = 20,
		badge = "CLIENT ONLY",
		badgeColor = CLIENT_BADGE_COLOR,
	})
	Atmosphere.Mount(window, visualsTab, modContext)

	-- Tab 2: Custom Crosshair Studio (order = 30)
	local crosshairTab = window:AddTab({
		id = "crosshair",
		title = "Crosshair",
		subtitle = "Pixel-centered reticle overlay with live WYSIWYG preview",
		icon = "◎",
		order = 30,
		badge = "CLIENT ONLY",
		badgeColor = CLIENT_BADGE_COLOR,
	})
	Crosshair.Mount(window, crosshairTab, modContext)

	-- Tab 3: Camera & Viewmodel Aesthetics (order = 40)
	local cameraTab = window:AddTab({
		id = "camera",
		title = "Camera",
		subtitle = "Custom FOV guard, smooth cinematic zoom & local arm aesthetics",
		icon = "◈",
		order = 40,
		badge = "CLIENT ONLY",
		badgeColor = CLIENT_BADGE_COLOR,
	})
	CameraModule.Mount(window, cameraTab, modContext)

	-- Tab 4: Performance & QoL Studio (order = 50)
	local perfTab = window:AddTab({
		id = "performance",
		title = "Performance",
		subtitle = "Reversible FPS booster, capper, ambient stats HUD & audio cues",
		icon = "⚡",
		order = 50,
		badge = "CLIENT ONLY",
		badgeColor = CLIENT_BADGE_COLOR,
	})
	Performance.Mount(window, perfTab, modContext)
	Util.RestoreIdentity()
end

function Modules.Cleanup()
	if not mounted then
		-- Still run cleanups defensively in case of partial mount
		pcall(Performance.Cleanup)
		pcall(CameraModule.Cleanup)
		pcall(Crosshair.Cleanup)
		pcall(Atmosphere.Cleanup)
		Util.RestoreIdentity()
		return
	end
	mounted = false

	pcall(Performance.Cleanup)
	pcall(CameraModule.Cleanup)
	pcall(Crosshair.Cleanup)
	pcall(Atmosphere.Cleanup)
	Util.RestoreIdentity()
end

return Modules
end
__ALIASES["modules"] = "modules/init"

-- [RUSH MODULE: modules/performance]
__MODULES["modules/performance"] = function(...)
-- Rush Client Modules: Performance & QoL Studio
-- Strictly client-side FPS optimization, FPS capper, ambient telemetry HUD,
-- subtle UI audio cues, and one-click visual restoration.

local requireModule = _G.__RUSH_REQUIRE
local Util = requireModule("modules/util")

local Performance = {}

local Workspace = Util.GetService("Workspace")
local Lighting = Util.GetService("Lighting")
local RunService = Util.GetService("RunService")
local Players = Util.GetService("Players")
local Stats = Util.GetService("Stats")
local SoundService = Util.GetService("SoundService")

local maid = Util.NewMaid()
local mounted = false
local windowRef = nil
local restoreAllCallback = nil
local isApplyingProgrammatically = false
local sessionStartTime = os.clock()

-- Detect executor setfpscap safely
local function getSetFpsCapFn()
	if type(setfpscap) == "function" then
		return setfpscap
	end
	if type(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok and type(env) == "table" and type(env.setfpscap) == "function" then
			return env.setfpscap
		end
	end
	return nil
end

-- Cached original states for 100% clean Low-GFX restoration
local lowGfxCache = {
	globalShadowsCaptured = false,
	globalShadowsOriginal = true,
	waterCaptured = false,
	waterOriginal = {},
	parts = {}, -- [BasePart] = { Material = ..., CastShadow = ... }
	effects = {}, -- [Instance] = originalEnabled
	postEffects = {}, -- [Instance] = originalEnabled
}
local lowGfxGeneration = 0

-- Ambient HUD UI references
local hudGui = nil
local hudCard = nil
local hudStroke = nil
local hudAccentBar = nil
local hudFpsValue = nil
local hudPingValue = nil
local hudSpeedValue = nil
local hudUptimeValue = nil
local hudSparkBars = {}
local hudSparkHistory = {}
local SPARK_BAR_COUNT = 22

-- Sound pool (cleanly destroyed on Cleanup)
local soundFolder = nil
local SOUND_IDS = {
	click = "rbxassetid://6895079853",
	toggle_on = "rbxassetid://6895079853",
	toggle_off = "rbxassetid://6895079853",
	preset = "rbxassetid://6895079853",
	notify = "rbxassetid://6895079853",
}
local SOUND_PITCHES = {
	click = 1.0,
	toggle_on = 1.18,
	toggle_off = 0.86,
	preset = 1.08,
	notify = 1.25,
}

local CORNER_OPTIONS = {
	"Bottom Left",
	"Bottom Right",
	"Top Left",
	"Top Right",
}

local state = {
	LowGfxEnabled = false,
	DisableShadows = true,
	DisableParticles = true,
	SimplifyMaterials = true,
	CalmWater = true,
	DisableExtraPostFx = true,
	FpsCapEnabled = false,
	FpsCap = 144,
	AmbientHudEnabled = false,
	AmbientHudCorner = "Bottom Left",
	UiSoundsEnabled = true,
	UiSoundVolume = 0.3,
}

local controls = {}

-- Subtle UI audio cue player
local function playUiCue(kind)
	if not state.UiSoundsEnabled then
		return
	end
	-- Prefer window:PlaySound if UI Core owns it, or supplement with gentle pitched SoundService cue
	if windowRef and type(windowRef.PlaySound) == "function" and (kind == "click" or kind == "notify") then
		pcall(windowRef.PlaySound, windowRef, kind)
		return
	end
	if not SoundService then
		return
	end
	pcall(function()
		if not soundFolder or not soundFolder.Parent then
			soundFolder = Instance.new("Folder")
			soundFolder.Name = "RushAudioCues"
			soundFolder:SetAttribute("RushOwned", true)
			soundFolder.Parent = SoundService
			maid:Add(soundFolder, "AudioFolder")
		end
		local s = Instance.new("Sound")
		s.SoundId = SOUND_IDS[kind] or SOUND_IDS.click
		s.Volume = Util.Clamp(state.UiSoundVolume, 0, 1) * 0.45
		s.PlaybackSpeed = SOUND_PITCHES[kind] or 1.0
		s.PlayOnRemove = false
		s.Parent = soundFolder
		s:Play()
		task.delay(0.8, function()
			if s and s.Parent then
				pcall(function()
					s:Destroy()
				end)
			end
		end)
	end)
end

-- Check if an instance belongs to characters, viewmodel, weapon displays, or Rush-owned visuals
local function shouldSkipPerformanceTouch(inst)
	if not inst then
		return true
	end
	if Util.IsRushOwned(inst) then
		return true
	end
	local cam = Workspace and Workspace.CurrentCamera
	if cam and inst:IsDescendantOf(cam) then
		return true
	end
	if Workspace then
		local weaponDisplay = Workspace:FindFirstChild("WeaponDisplay")
		if weaponDisplay and (inst == weaponDisplay or inst:IsDescendantOf(weaponDisplay)) then
			return true
		end
		local thirdPersonRigs = Workspace:FindFirstChild("ThirdPersonRigs")
		if thirdPersonRigs and (inst == thirdPersonRigs or inst:IsDescendantOf(thirdPersonRigs)) then
			return true
		end
	end
	-- Skip any character model containing a Humanoid (keeps all avatars & local skins sharp)
	local node = inst
	while node and node ~= Workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			return true
		end
		node = node.Parent
	end
	return false
end

local function isParticleLike(inst)
	return inst:IsA("ParticleEmitter")
		or inst:IsA("Trail")
		or inst:IsA("Beam")
		or inst:IsA("Fire")
		or inst:IsA("Smoke")
		or inst:IsA("Sparkles")
end

local function restoreLowGfxSync()
	lowGfxGeneration += 1
	maid:Remove("LowGfxDescendantAdded")

	if lowGfxCache.globalShadowsCaptured and Lighting then
		Util.SafeSet(Lighting, "GlobalShadows", lowGfxCache.globalShadowsOriginal)
		lowGfxCache.globalShadowsCaptured = false
	end

	if lowGfxCache.waterCaptured and Workspace then
		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			for prop, origVal in pairs(lowGfxCache.waterOriginal) do
				Util.SafeSet(terrain, prop, origVal)
			end
		end
		lowGfxCache.waterCaptured = false
		lowGfxCache.waterOriginal = {}
	end

	for inst, saved in pairs(lowGfxCache.parts) do
		if inst and inst.Parent then
			if saved.Material ~= nil then
				Util.SafeSet(inst, "Material", saved.Material)
			end
			if saved.CastShadow ~= nil then
				Util.SafeSet(inst, "CastShadow", saved.CastShadow)
			end
		end
		lowGfxCache.parts[inst] = nil
	end

	for inst, origEnabled in pairs(lowGfxCache.effects) do
		if inst and inst.Parent then
			Util.SafeSet(inst, "Enabled", origEnabled)
		end
		lowGfxCache.effects[inst] = nil
	end

	for inst, origEnabled in pairs(lowGfxCache.postEffects) do
		if inst and inst.Parent then
			Util.SafeSet(inst, "Enabled", origEnabled)
		end
		lowGfxCache.postEffects[inst] = nil
	end
end

local function processSingleDescendant(inst)
	if not state.LowGfxEnabled or shouldSkipPerformanceTouch(inst) then
		return
	end
	if state.DisableParticles and isParticleLike(inst) then
		if lowGfxCache.effects[inst] == nil then
			local ok, en = Util.SafeGet(inst, "Enabled")
			if ok then
				lowGfxCache.effects[inst] = en
			end
		end
		Util.SafeSet(inst, "Enabled", false)
	elseif state.SimplifyMaterials and inst:IsA("BasePart") and not inst:IsA("Terrain") then
		if lowGfxCache.parts[inst] == nil then
			local okM, mat = Util.SafeGet(inst, "Material")
			local okC, cast = Util.SafeGet(inst, "CastShadow")
			lowGfxCache.parts[inst] = {
				Material = okM and mat or nil,
				CastShadow = okC and cast or nil,
			}
		end
		Util.SafeSet(inst, "Material", Enum.Material.SmoothPlastic)
		if state.DisableShadows then
			Util.SafeSet(inst, "CastShadow", false)
		end
	end
end

local function applyLowGfxState()
	-- Restore cleanly first so toggled sub-options immediately take effect without stale overrides
	restoreLowGfxSync()

	if not state.LowGfxEnabled then
		if windowRef and type(windowRef.SetModuleActive) == "function" then
			pcall(windowRef.SetModuleActive, windowRef, "FPS Booster", false)
		end
		return
	end

	local myGen = lowGfxGeneration

	-- GlobalShadows
	if state.DisableShadows and Lighting then
		local ok, orig = Util.SafeGet(Lighting, "GlobalShadows")
		if ok then
			lowGfxCache.globalShadowsCaptured = true
			lowGfxCache.globalShadowsOriginal = orig
			Util.SafeSet(Lighting, "GlobalShadows", false)
		end
	end

	-- Extra Post-FX (SunRays / non-scope DepthOfField only — never touches ScopeDOF, __RecoverStreak_Blur, UI Blur, or Atmosphere FX)
	if state.DisableExtraPostFx and Lighting then
		for _, child in ipairs(Lighting:GetChildren()) do
			local cname = child.Name
			local isProtected = Util.IsRushOwned(child)
				or cname == "ScopeDOF"
				or cname == "__RecoverStreak_Blur"
				or cname == "__Menu_Shade"
				or (type(cname) == "string" and string.sub(cname, 1, 2) == "__")
			if not isProtected and (child:IsA("SunRaysEffect") or child:IsA("DepthOfFieldEffect")) then
				local ok, orig = Util.SafeGet(child, "Enabled")
				if ok then
					lowGfxCache.postEffects[child] = orig
					Util.SafeSet(child, "Enabled", false)
				end
			end
		end
	end

	-- Terrain Water calming
	if state.CalmWater and Workspace then
		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			local props = { "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance" }
			local captured = {}
			for _, prop in ipairs(props) do
				local ok, val = Util.SafeGet(terrain, prop)
				if ok then
					captured[prop] = val
					Util.SafeSet(terrain, prop, 0)
				end
			end
			lowGfxCache.waterOriginal = captured
			lowGfxCache.waterCaptured = true
		end
	end

	-- Scan Workspace descendants gracefully in chunks so huge maps never hitch
	if Workspace and (state.DisableParticles or state.SimplifyMaterials) then
		task.spawn(function()
			local descendants = Workspace:GetDescendants()
			for i = 1, #descendants do
				if myGen ~= lowGfxGeneration or not state.LowGfxEnabled then
					return
				end
				processSingleDescendant(descendants[i])
				if i % 1200 == 0 then
					task.wait()
				end
			end
		end)

		maid:Add(Workspace.DescendantAdded:Connect(function(inst)
			if myGen ~= lowGfxGeneration or not state.LowGfxEnabled then
				return
			end
			processSingleDescendant(inst)
		end), "LowGfxDescendantAdded")
	end

	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "FPS Booster", true, "Low-GFX")
	end
end

local function applyFpsCapState()
	local fn = getSetFpsCapFn()
	if not fn then
		if windowRef and type(windowRef.SetModuleActive) == "function" then
			pcall(windowRef.SetModuleActive, windowRef, "FPS Cap", false)
		end
		return
	end
	if state.FpsCapEnabled then
		local cap = math.floor(Util.Clamp(state.FpsCap, 0, 360) + 0.5)
		pcall(fn, cap)
		if windowRef and type(windowRef.SetModuleActive) == "function" then
			local label = cap == 0 and "Uncapped" or (tostring(cap) .. " FPS")
			pcall(windowRef.SetModuleActive, windowRef, "FPS Cap", true, label)
		end
	else
		if windowRef and type(windowRef.SetModuleActive) == "function" then
			pcall(windowRef.SetModuleActive, windowRef, "FPS Cap", false)
		end
	end
end

-- Ambient HUD Stats Overlay
local function applyHudTheme(theme)
	if not hudCard or not hudCard.Parent then
		return
	end
	local bg = (theme and theme.card) or Color3.fromRGB(16, 18, 28)
	local border = (theme and theme.border) or Color3.fromRGB(64, 72, 102)
	local accent = (theme and theme.primary) or Color3.fromRGB(139, 92, 246)
	local text = (theme and theme.text) or Color3.fromRGB(240, 244, 255)
	local cornerR = (theme and theme.cornerRadius) or 10

	hudCard.BackgroundColor3 = bg
	if hudStroke then
		hudStroke.Color = border
	end
	if hudAccentBar then
		hudAccentBar.BackgroundColor3 = accent
	end
	if hudSpeedValue then
		hudSpeedValue.TextColor3 = text
	end
	if hudUptimeValue then
		hudUptimeValue.TextColor3 = text
	end
	local corner = hudCard:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(0, math.clamp(cornerR, 6, 14))
	end
end

local function positionHudCard()
	if not hudCard or not hudCard.Parent then
		return
	end
	local c = state.AmbientHudCorner
	if c == "Bottom Right" then
		hudCard.AnchorPoint = Vector2.new(1, 1)
		hudCard.Position = UDim2.new(1, -18, 1, -18)
	elseif c == "Top Left" then
		hudCard.AnchorPoint = Vector2.new(0, 0)
		hudCard.Position = UDim2.new(0, 18, 0, 56)
	elseif c == "Top Right" then
		hudCard.AnchorPoint = Vector2.new(1, 0)
		hudCard.Position = UDim2.new(1, -18, 0, 56)
	else
		-- Bottom Left (default)
		hudCard.AnchorPoint = Vector2.new(0, 1)
		hudCard.Position = UDim2.new(0, 18, 1, -18)
	end
end

local function createStatCell(parent, layoutOrder, titleText)
	local cell = Instance.new("Frame")
	cell.Name = titleText .. "Cell"
	cell.LayoutOrder = layoutOrder
	cell.Size = UDim2.new(0, 62, 1, 0)
	cell.BackgroundTransparency = 1
	cell.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Caption"
	lbl.Position = UDim2.fromOffset(0, 2)
	lbl.Size = UDim2.new(1, 0, 0, 12)
	lbl.BackgroundTransparency = 1
	lbl.Text = titleText
	lbl.TextColor3 = Color3.fromRGB(134, 146, 178)
	lbl.TextSize = 9
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	Util.ApplyFont(lbl, Enum.Font.GothamBold)
	lbl.Parent = cell

	local val = Instance.new("TextLabel")
	val.Name = "Value"
	val.Position = UDim2.fromOffset(0, 14)
	val.Size = UDim2.new(1, 0, 0, 18)
	val.BackgroundTransparency = 1
	val.Text = "--"
	val.TextColor3 = Color3.fromRGB(240, 244, 255)
	val.TextSize = 13
	val.TextXAlignment = Enum.TextXAlignment.Left
	Util.ApplyFont(val, Enum.Font.RobotoMono)
	val.Parent = cell

	return val
end

local function ensureAmbientHud()
	if hudGui and hudGui.Parent then
		return hudGui
	end
	local guiParent = Util.GetGuiParent()
	if not guiParent then
		return nil
	end

	local sg = Instance.new("ScreenGui")
	sg.Name = "RushAmbientStatsHUD"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 55
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function()
		sg:SetAttribute("RushOwned", true)
	end)
	sg.Parent = guiParent
	hudGui = sg
	maid:Add(sg, "AmbientHudGui")

	local card = Instance.new("Frame")
	card.Name = "StatsCard"
	card.Size = UDim2.fromOffset(338, 52)
	card.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = sg
	hudCard = card

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(72, 80, 112)
	stroke.Transparency = 0.55
	stroke.Thickness = 1
	stroke.Parent = card
	hudStroke = stroke

	local accentBar = Instance.new("Frame")
	accentBar.Name = "AccentBar"
	accentBar.Position = UDim2.fromOffset(0, 8)
	accentBar.Size = UDim2.new(0, 3, 1, -16)
	accentBar.BackgroundColor3 = Color3.fromRGB(139, 92, 246)
	accentBar.BorderSizePixel = 0
	accentBar.Parent = card
	hudAccentBar = accentBar

	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = accentBar

	-- Mini FPS Sparkline container on the left
	local sparkBox = Instance.new("Frame")
	sparkBox.Name = "Sparkline"
	sparkBox.Position = UDim2.fromOffset(12, 10)
	sparkBox.Size = UDim2.fromOffset(66, 32)
	sparkBox.BackgroundColor3 = Color3.fromRGB(10, 12, 20)
	sparkBox.BackgroundTransparency = 0.35
	sparkBox.BorderSizePixel = 0
	sparkBox.ClipsDescendants = true
	sparkBox.Parent = card

	local sparkCorner = Instance.new("UICorner")
	sparkCorner.CornerRadius = UDim.new(0, 6)
	sparkCorner.Parent = sparkBox

	hudSparkBars = {}
	hudSparkHistory = {}
	for i = 1, SPARK_BAR_COUNT do
		hudSparkHistory[i] = 60
		local bar = Instance.new("Frame")
		bar.Name = "Bar" .. i
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.new(0, (i - 1) * 3 + 1, 1, -2)
		bar.Size = UDim2.fromOffset(2, 14)
		bar.BackgroundColor3 = Color3.fromRGB(52, 211, 153)
		bar.BorderSizePixel = 0
		bar.Parent = sparkBox
		hudSparkBars[i] = bar
	end

	-- Metrics row
	local row = Instance.new("Frame")
	row.Name = "Metrics"
	row.Position = UDim2.fromOffset(86, 8)
	row.Size = UDim2.new(1, -94, 1, -16)
	row.BackgroundTransparency = 1
	row.Parent = card

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 2)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	hudFpsValue = createStatCell(row, 1, "FPS")
	hudPingValue = createStatCell(row, 2, "PING")
	hudSpeedValue = createStatCell(row, 3, "SPEED")
	hudUptimeValue = createStatCell(row, 4, "UPTIME")

	positionHudCard()
	if windowRef and type(windowRef.GetTheme) == "function" then
		local ok, theme = pcall(windowRef.GetTheme, windowRef)
		if ok and theme then
			applyHudTheme(theme)
		end
	end

	return sg
end

local function readClientPingMs()
	if Stats then
		local ok, val = pcall(function()
			local net = Stats:FindFirstChild("Network")
			local items = net and net:FindFirstChild("ServerStatsItem")
			local dataPing = items and items:FindFirstChild("Data Ping")
			if dataPing then
				return dataPing:GetValue()
			end
			return nil
		end)
		if ok and type(val) == "number" then
			return math.max(0, math.floor(val + 0.5))
		end
	end
	local lp = Players and Players.LocalPlayer
	if lp then
		local ok, p = pcall(function()
			return lp:GetNetworkPing() * 1000
		end)
		if ok and type(p) == "number" then
			return math.max(0, math.floor(p + 0.5))
		end
	end
	return 0
end

local function readLocalHorizontalSpeed()
	local lp = Players and Players.LocalPlayer
	local char = lp and lp.Character
	if not char then
		return 0
	end
	local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
	if not root or not root:IsA("BasePart") then
		return 0
	end
	local ok, vel = Util.SafeGet(root, "AssemblyLinearVelocity")
	if ok and typeof(vel) == "Vector3" then
		return math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
	end
	return 0
end

local function formatUptime(sec)
	sec = math.max(0, math.floor(sec))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%02d:%02d", m, s)
end

local function fpsToHealthColor(fps)
	if fps >= 90 then
		return Color3.fromRGB(52, 211, 153) -- Emerald
	elseif fps >= 55 then
		return Color3.fromRGB(96, 165, 250) -- Cool blue
	elseif fps >= 35 then
		return Color3.fromRGB(251, 191, 36) -- Amber
	else
		return Color3.fromRGB(248, 113, 113) -- Rose red
	end
end

local function applyAmbientHudState()
	if state.AmbientHudEnabled then
		local sg = ensureAmbientHud()
		if sg then
			sg.Enabled = true
			positionHudCard()
		end
		if RunService and not maid._keyed.AmbientHudLoop then
			local frameCount = 0
			local accumTime = 0
			local smoothFps = 60
			maid:Add(RunService.RenderStepped:Connect(function(dt)
				frameCount += 1
				accumTime += dt
				if accumTime < 0.2 then
					return
				end
				local instantFps = frameCount / math.max(accumTime, 0.001)
				smoothFps = Util.Lerp(smoothFps, instantFps, 0.45)
				frameCount = 0
				accumTime = 0

				local fpsRounded = math.floor(smoothFps + 0.5)
				local pingMs = readClientPingMs()
				local speedVal = readLocalHorizontalSpeed()
				local uptime = os.clock() - sessionStartTime

				if hudFpsValue and hudFpsValue.Parent then
					hudFpsValue.Text = tostring(fpsRounded)
					hudFpsValue.TextColor3 = fpsToHealthColor(fpsRounded)
				end
				if hudPingValue and hudPingValue.Parent then
					hudPingValue.Text = tostring(pingMs) .. "ms"
					if pingMs <= 75 then
						hudPingValue.TextColor3 = Color3.fromRGB(52, 211, 153)
					elseif pingMs <= 140 then
						hudPingValue.TextColor3 = Color3.fromRGB(251, 191, 36)
					else
						hudPingValue.TextColor3 = Color3.fromRGB(248, 113, 113)
					end
				end
				if hudSpeedValue and hudSpeedValue.Parent then
					hudSpeedValue.Text = string.format("%.1f", speedVal)
				end
				if hudUptimeValue and hudUptimeValue.Parent then
					hudUptimeValue.Text = formatUptime(uptime)
				end

				-- Shift sparkline history and update vertical bars
				table.remove(hudSparkHistory, 1)
				table.insert(hudSparkHistory, fpsRounded)
				local maxScale = 144
				for i = 1, SPARK_BAR_COUNT do
					if hudSparkHistory[i] > maxScale then
						maxScale = hudSparkHistory[i]
					end
				end
				for i = 1, SPARK_BAR_COUNT do
					local bar = hudSparkBars[i]
					if bar and bar.Parent then
						local sample = hudSparkHistory[i]
						local h = math.clamp(math.floor((sample / maxScale) * 26 + 0.5), 3, 28)
						bar.Size = UDim2.fromOffset(2, h)
						bar.BackgroundColor3 = fpsToHealthColor(sample)
					end
				end
			end), "AmbientHudLoop")
		end
	else
		maid:Remove("AmbientHudLoop")
		if hudGui then
			hudGui.Enabled = false
		end
	end

	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "Ambient Stats", state.AmbientHudEnabled, state.AmbientHudCorner)
	end
end

local function applySoundsState()
	if windowRef and type(windowRef.SetSoundsEnabled) == "function" then
		pcall(windowRef.SetSoundsEnabled, windowRef, state.UiSoundsEnabled)
	end
end

local function syncControlsFromState()
	isApplyingProgrammatically = true
	local function setCtrl(key, val)
		local ctrl = controls[key]
		if ctrl and type(ctrl.Set) == "function" then
			pcall(ctrl.Set, ctrl, val, true)
		end
	end
	setCtrl("LowGfxEnabled", state.LowGfxEnabled)
	setCtrl("DisableShadows", state.DisableShadows)
	setCtrl("DisableParticles", state.DisableParticles)
	setCtrl("SimplifyMaterials", state.SimplifyMaterials)
	setCtrl("CalmWater", state.CalmWater)
	setCtrl("DisableExtraPostFx", state.DisableExtraPostFx)
	setCtrl("FpsCapEnabled", state.FpsCapEnabled)
	setCtrl("FpsCap", state.FpsCap)
	setCtrl("AmbientHudEnabled", state.AmbientHudEnabled)
	setCtrl("AmbientHudCorner", state.AmbientHudCorner)
	setCtrl("UiSoundsEnabled", state.UiSoundsEnabled)
	setCtrl("UiSoundVolume", state.UiSoundVolume)
	isApplyingProgrammatically = false
end

function Performance.ResetToDefault(silent)
	state.LowGfxEnabled = false
	state.AmbientHudEnabled = false
	state.FpsCapEnabled = false
	applyLowGfxState()
	applyAmbientHudState()
	applyFpsCapState()
	syncControlsFromState()
	if not silent then
		Util.PlaySound("toggle_off")
	end
end

function Performance.ExportConfig()
	return {
		LowGfxEnabled = state.LowGfxEnabled,
		DisableShadows = state.DisableShadows,
		DisableParticles = state.DisableParticles,
		SimplifyMaterials = state.SimplifyMaterials,
		CalmWater = state.CalmWater,
		DisableExtraPostFx = state.DisableExtraPostFx,
		FpsCapEnabled = state.FpsCapEnabled,
		FpsCap = state.FpsCap,
		AmbientHudEnabled = state.AmbientHudEnabled,
		AmbientHudCorner = state.AmbientHudCorner,
		UiSoundsEnabled = state.UiSoundsEnabled,
		UiSoundVolume = state.UiSoundVolume,
	}
end

function Performance.ImportConfig(data)
	if type(data) ~= "table" then
		return
	end
	if type(data.LowGfxEnabled) == "boolean" then state.LowGfxEnabled = data.LowGfxEnabled end
	if type(data.DisableShadows) == "boolean" then state.DisableShadows = data.DisableShadows end
	if type(data.DisableParticles) == "boolean" then state.DisableParticles = data.DisableParticles end
	if type(data.SimplifyMaterials) == "boolean" then state.SimplifyMaterials = data.SimplifyMaterials end
	if type(data.CalmWater) == "boolean" then state.CalmWater = data.CalmWater end
	if type(data.DisableExtraPostFx) == "boolean" then state.DisableExtraPostFx = data.DisableExtraPostFx end
	if type(data.FpsCapEnabled) == "boolean" then state.FpsCapEnabled = data.FpsCapEnabled end
	if type(data.FpsCap) == "number" then state.FpsCap = Util.Clamp(data.FpsCap, 0, 360) end
	if type(data.AmbientHudEnabled) == "boolean" then state.AmbientHudEnabled = data.AmbientHudEnabled end
	if type(data.AmbientHudCorner) == "string" then state.AmbientHudCorner = data.AmbientHudCorner end
	if type(data.UiSoundsEnabled) == "boolean" then state.UiSoundsEnabled = data.UiSoundsEnabled end
	if type(data.UiSoundVolume) == "number" then state.UiSoundVolume = Util.Clamp(data.UiSoundVolume, 0, 1) end

	syncControlsFromState()
	applyLowGfxState()
	applyFpsCapState()
	applyAmbientHudState()
	applySoundsState()
end

function Performance.PlaySound(kind)
	playUiCue(kind)
end

function Performance.Mount(window, tab, context)
	if mounted then
		return
	end
	mounted = true
	windowRef = window
	sessionStartTime = os.clock()
	restoreAllCallback = context and context.restoreAllVisuals or nil

	-- Hook shared Util.PlaySound
	Util.PlaySound = playUiCue

	if window and type(window.OnThemeChanged) == "function" then
		local ok, unsub = pcall(window.OnThemeChanged, window, function(theme)
			applyHudTheme(theme)
		end)
		if ok and type(unsub) == "function" then
			maid:Add(unsub, "ThemeUnsub")
		end
	end

	-- Left Column: FPS Booster & FPS Cap
	local boostSec = tab:AddSection({
		title = "FPS Booster / Low-GFX",
		description = "Reversible world graphics simplification (preserves your skins & viewmodel)",
		side = "left",
	})

	controls.LowGfxEnabled = boostSec:AddToggle({
		id = "perf_lowgfx",
		title = "Enable Low-GFX Mode",
		description = "Applies selected optimizations below and caches originals for full restore",
		default = state.LowGfxEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.LowGfxEnabled = val
			playUiCue(val and "toggle_on" or "toggle_off")
			applyLowGfxState()
		end,
	})

	controls.DisableShadows = boostSec:AddToggle({
		id = "perf_shadows",
		title = "Disable Global Shadows",
		description = "Turns off Lighting.GlobalShadows & world part CastShadow",
		default = state.DisableShadows,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.DisableShadows = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if state.LowGfxEnabled then applyLowGfxState() end
		end,
	})

	controls.DisableParticles = boostSec:AddToggle({
		id = "perf_particles",
		title = "Disable World Particles & Trails",
		description = "Temporarily hides ParticleEmitters, Trails, Beams, Fire & Smoke",
		default = state.DisableParticles,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.DisableParticles = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if state.LowGfxEnabled then applyLowGfxState() end
		end,
	})

	controls.SimplifyMaterials = boostSec:AddToggle({
		id = "perf_materials",
		title = "Simplify World Materials",
		description = "Switches map BaseParts to SmoothPlastic (skips your character & weapon)",
		default = state.SimplifyMaterials,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.SimplifyMaterials = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if state.LowGfxEnabled then applyLowGfxState() end
		end,
	})

	controls.CalmWater = boostSec:AddToggle({
		id = "perf_water",
		title = "Calm Terrain Water",
		description = "Zeroes WaterWaveSize, WaveSpeed & WaterReflectance",
		default = state.CalmWater,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.CalmWater = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if state.LowGfxEnabled then applyLowGfxState() end
		end,
	})

	controls.DisableExtraPostFx = boostSec:AddToggle({
		id = "perf_postfx",
		title = "Disable SunRays & DepthOfField",
		description = "Disables heavy game post-effects while keeping Atmosphere Studio intact",
		default = state.DisableExtraPostFx,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.DisableExtraPostFx = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if state.LowGfxEnabled then applyLowGfxState() end
		end,
	})

	local capSec = tab:AddSection({
		title = "Frame Rate Limiter",
		description = "Optional client FPS target using executor setfpscap",
		side = "left",
	})

	local hasFpsCap = getSetFpsCapFn() ~= nil
	capSec:AddLabel({
		text = hasFpsCap and "setfpscap detected and ready on this executor." or "setfpscap is unavailable on this executor (controls safely disabled).",
		kind = hasFpsCap and "success" or "warning",
		badge = hasFpsCap and "SUPPORTED" or "UNAVAILABLE",
	})

	controls.FpsCapEnabled = capSec:AddToggle({
		id = "perf_fpscap_enabled",
		title = "Enable Custom FPS Cap",
		description = "Applies your target frame rate (set to 0 for uncapped)",
		default = state.FpsCapEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.FpsCapEnabled = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if val and not getSetFpsCapFn() then
				if windowRef and type(windowRef.Notify) == "function" then
					pcall(windowRef.Notify, windowRef, {
						title = "FPS Cap Unavailable",
						message = "Your executor does not expose setfpscap().",
						kind = "warning",
						duration = 3,
					})
				end
				return
			end
			applyFpsCapState()
		end,
	})

	controls.FpsCap = capSec:AddSlider({
		id = "perf_fpscap_val",
		title = "Target FPS Cap",
		description = "0 = Unlimited, or pick a smooth refresh-aligned cap",
		min = 0,
		max = 360,
		step = 5,
		suffix = " FPS",
		default = state.FpsCap,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.FpsCap = val
			if state.FpsCapEnabled then
				applyFpsCapState()
			end
		end,
	})

	-- Right Column: Ambient Telemetry HUD, UI Audio Cues & Master Restore
	local hudSec = tab:AddSection({
		title = "Ambient Telemetry HUD",
		description = "Compact corner overlay with live FPS sparkline, ping, speed & uptime",
		side = "right",
	})

	controls.AmbientHudEnabled = hudSec:AddToggle({
		id = "perf_hud_enabled",
		title = "Show Ambient Stats HUD",
		description = "Lightweight client-side telemetry card pinned to a screen corner",
		default = state.AmbientHudEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.AmbientHudEnabled = val
			playUiCue(val and "toggle_on" or "toggle_off")
			applyAmbientHudState()
		end,
	})

	controls.AmbientHudCorner = hudSec:AddDropdown({
		id = "perf_hud_corner",
		title = "HUD Corner Position",
		options = CORNER_OPTIONS,
		default = state.AmbientHudCorner,
		searchable = false,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.AmbientHudCorner = val
			playUiCue("click")
			positionHudCard()
			applyAmbientHudState()
		end,
	})

	local qolSec = tab:AddSection({
		title = "Audio Feedback & Recovery",
		description = "Subtle UI click cues and instant visual reset",
		side = "right",
	})

	controls.UiSoundsEnabled = qolSec:AddToggle({
		id = "perf_sounds",
		title = "UI Click & Notification Audio",
		description = "Play subtle acoustic cues on clicks, toggles and alerts",
		default = state.UiSoundsEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.UiSoundsEnabled = val
			applySoundsState()
			if val then
				playUiCue("toggle_on")
			end
		end,
	})

	controls.UiSoundVolume = qolSec:AddSlider({
		id = "perf_sound_vol",
		title = "Cue Volume",
		min = 0.05,
		max = 1.0,
		step = 0.05,
		suffix = "",
		default = state.UiSoundVolume,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.UiSoundVolume = val
		end,
	})

	qolSec:AddDivider()

	qolSec:AddButton({
		title = "Restore All Visuals",
		description = "Cleanly revert Lighting, Skybox, Crosshair, Camera/Viewmodel & Low-GFX",
		variant = "danger",
		callback = function()
			if type(restoreAllCallback) == "function" then
				restoreAllCallback()
			else
				Performance.ResetToDefault(false)
			end
			playUiCue("notify")
			if windowRef and type(windowRef.Notify) == "function" then
				pcall(windowRef.Notify, windowRef, {
					title = "All Visuals Restored",
					message = "Lighting, Camera, Crosshair, Viewmodel & Low-GFX reverted cleanly.",
					kind = "success",
					duration = 3,
				})
			end
		end,
	})

	applySoundsState()

	if window and type(window.RegisterConfigKey) == "function" then
		pcall(window.RegisterConfigKey, window, "modules_performance", Performance.ExportConfig, Performance.ImportConfig)
	end
end

function Performance.Cleanup()
	state.LowGfxEnabled = false
	state.AmbientHudEnabled = false
	restoreLowGfxSync()
	maid:Clean()
	hudGui = nil
	hudCard = nil
	hudStroke = nil
	hudAccentBar = nil
	hudFpsValue = nil
	hudPingValue = nil
	hudSpeedValue = nil
	hudUptimeValue = nil
	hudSparkBars = {}
	soundFolder = nil
	Util.PlaySound = function(_kind) end
	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "FPS Booster", false)
		pcall(windowRef.SetModuleActive, windowRef, "FPS Cap", false)
		pcall(windowRef.SetModuleActive, windowRef, "Ambient Stats", false)
	end
	mounted = false
	windowRef = nil
	controls = {}
end

return Performance
end

-- [RUSH MODULE: modules/util]
__MODULES["modules/util"] = function(...)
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
end

-- [RUSH MODULE: skins/applier]
__MODULES["skins/applier"] = function(...)
-- Rush Client-Only Skin & Wrap Changer
-- Module: skins/applier.luau
-- Bulletproof strictly client-only visual display engine for weapons & viewmodels.
-- Dual-layer engine:
--   1. Native RUSH client-only attribute + ViewmodelController hot-swap (79 skins, 51 wraps, 30 charms).
--   2. Snapshot-backed 3-zone WrapGroup (1/2/3) + MaterialVariant + Animated custom wrap engine.
-- STRICTLY CLIENT-ONLY: NEVER fires RemoteEvents or RemoteFunctions.

local requireModule = _G.__RUSH_REQUIRE

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Wraps = requireModule("skins/wraps")
local Snapshot = requireModule("skins/snapshot")
local Catalog = requireModule("skins/catalog")
local RushAdapter = requireModule("skins/rush_adapter")

local Applier = {}

-- Active client-only loadout state
-- [weaponId] = { skinId = string?, wrapId = string?, wrapInverted = boolean?, charmId = string? }
Applier._loadouts = {}
Applier._applyWrapToAll = false
Applier._globalWrapId = nil
Applier._globalWrapInverted = false
Applier._customStudioCfg = Wraps.GetDefaultCustomStudioConfig()

-- Runtime watchers & animation bindings
Applier._connections = {}
Applier._cameraConns = {}
Applier._charConns = {}
Applier._rootConns = {}
Applier._activeRoots = {}          -- [root] -> { weaponId = string, skinId = string?, wrapId = string? }
Applier._animatedBindings = {}     -- [root] -> { wrapDef, inverted, parts = { { part, group } }, textures = { Texture } }
Applier._applyingRoots = {}        -- re-entrancy guard
Applier._animConn = nil
Applier._animElapsed = 0
Applier._watching = false
Applier._onStateChanged = nil

local FACES = {
	Enum.NormalId.Top,
	Enum.NormalId.Bottom,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
	Enum.NormalId.Front,
	Enum.NormalId.Back,
}

local EXCLUDED_ARM_KEYWORDS = {
	"leftarm", "rightarm", "left arm", "right arm",
	"lefthand", "righthand", "left hand", "right hand",
	"leftlowerarm", "rightlowerarm", "leftupperarm", "rightupperarm",
	"glove", "sleeve", "arm_l", "arm_r", "hand_l", "hand_r",
	"l_arm", "r_arm", "l_hand", "r_hand", "larm", "rarm", "lhand", "rhand",
	"humanoidrootpart", "torso", "uppertorso", "lowertorso", "head",
	"leftleg", "rightleg", "leftfoot", "rightfoot", "viewmodelrig",
	"shirt", "pants", "wrist", "finger", "thumb", "palm", "forearm", "bicep", "shoulder",
}

local EXCLUDED_OPTIC_AND_UTIL_KEYWORDS = {
	"reticle", "crosshair", "opticglass", "scopeglass", "sightglass", "lens",
	"reddot", "holo", "eotech_glass", "glass_lens", "aimpart", "aimpoint",
	"muzzle", "flash", "camerabone", "fakecamera", "cam_bone", "viewmodelcam", "campart",
	"hitbox", "collider", "collision", "tracer", "laser", "beam",
	"shell", "casing", "eject", "bullet", "projectile", "smoke",
	"rootpart", "pivot", "anchor", "soundpart", "humroot", "ads neon",
}

local EXCLUDED_ANCESTOR_KEYWORDS = {
	"leftarm", "rightarm", "left arm", "right arm",
	"lefthand", "righthand", "left hand", "right hand",
	"arms", "hands", "gloves", "sleeves", "rig_arms", "characterarms",
	"reticle", "opticglass", "scopeglass", "lens", "muzzle", "charm",
}

local function matchesAnyKeyword(str, list)
	if not str or str == "" then
		return false
	end
	local lower = string.lower(str)
	for _, kw in ipairs(list) do
		if string.find(lower, kw, 1, true) then
			return true
		end
	end
	return false
end

local function isPartInExcludedAncestor(part, root)
	local cur = part.Parent
	while cur and cur ~= root and cur ~= game do
		if matchesAnyKeyword(cur.Name, EXCLUDED_ANCESTOR_KEYWORDS) then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function getPartWrapGroup(part)
	local ok, val = pcall(function()
		return part:GetAttribute("WrapGroup")
	end)
	if ok and type(val) == "number" then
		return val
	end
	return 1
end

-- Determines whether a BasePart belongs to visible weapon geometry (excluding arms/gloves/charms/sights/hitboxes).
function Applier.IsWeaponVisualPart(part, root, includeRushSkinParts)
	if not part or not part:IsA("BasePart") then
		return false
	end
	if not includeRushSkinParts and Snapshot.IsRushAsset(part) then
		return false
	end

	local okAttr, excluded = pcall(function()
		return part:GetAttribute("__RushExcludeSkin") == true
			or part:GetAttribute("__RushArmPart") == true
			or part:GetAttribute("VMAuthoredTransparency") == 1
			or part:GetAttribute("ArmSkinPiece") == true
	end)
	if okAttr and excluded then
		return false
	end

	if part.Transparency >= 0.96 then
		return false
	end

	if matchesAnyKeyword(part.Name, EXCLUDED_ARM_KEYWORDS) then
		return false
	end
	if isPartInExcludedAncestor(part, root) then
		return false
	end
	if matchesAnyKeyword(part.Name, EXCLUDED_OPTIC_AND_UTIL_KEYWORDS) then
		return false
	end

	local lowerName = string.lower(part.Name)
	if (string.find(lowerName, "sight", 1, true) or string.find(lowerName, "scope", 1, true) or string.find(lowerName, "optic", 1, true) or lowerName == "ads" or lowerName == "glass")
		and (part.Material == Enum.Material.Glass or part.Transparency > 0.25 or lowerName == "glass" or lowerName == "ads") then
		return false
	end

	local adapter = Catalog._adapter
	if adapter and type(adapter.IsWeaponVisualPart) == "function" then
		local ok, res = pcall(adapter.IsWeaponVisualPart, part, root)
		if ok and type(res) == "boolean" then
			return res
		end
	end

	return true
end

local function collectWeaponVisualParts(root, includeRushSkinParts)
	local list = {}
	if not root then
		return list
	end
	if root:IsA("BasePart") and Applier.IsWeaponVisualPart(root, root, includeRushSkinParts) then
		table.insert(list, root)
	end
	for _, desc in ipairs(root:GetDescendants()) do
		if desc:IsA("BasePart") and Applier.IsWeaponVisualPart(desc, root, includeRushSkinParts) then
			table.insert(list, desc)
		end
	end
	return list
end

local function findAnchorPart(root, parts)
	if not root then
		return nil
	end
	if root:IsA("Model") and root.PrimaryPart and root.PrimaryPart:IsA("BasePart") then
		if not matchesAnyKeyword(root.PrimaryPart.Name, EXCLUDED_ARM_KEYWORDS) then
			return root.PrimaryPart
		end
	end
	local preferredNames = { "Handle", "Body", "Main", "Receiver", "Frame", "WeaponRoot", "GunRoot", "Base", "Grip" }
	for _, pref in ipairs(preferredNames) do
		local found = root:FindFirstChild(pref, true)
		if found and found:IsA("BasePart") and not matchesAnyKeyword(found.Name, EXCLUDED_ARM_KEYWORDS) then
			return found
		end
	end
	local bestPart = nil
	local bestVol = -1
	for _, p in ipairs(parts or {}) do
		local s = p.Size
		local vol = s.X * s.Y * s.Z
		if vol > bestVol then
			bestVol = vol
			bestPart = p
		end
	end
	return bestPart
end

local function clearLivePartSurfaceForOverride(root, part, useSnapshot)
	for _, child in ipairs(part:GetChildren()) do
		if Snapshot.IsRushAsset(child) then
			pcall(function()
				child:Destroy()
			end)
		elseif child:IsA("SurfaceAppearance") or child:IsA("Texture") or child:IsA("Decal") then
			if useSnapshot then
				Snapshot.ParkChild(root, child)
			else
				pcall(function()
					child:Destroy()
				end)
			end
		end
	end
end

local function applyStyleFromTemplatePart(root, targetPart, srcPart, useSnapshot)
	if useSnapshot then
		Snapshot.CapturePart(root, targetPart)
	end
	clearLivePartSurfaceForOverride(root, targetPart, useSnapshot)

	pcall(function()
		targetPart.Color = srcPart.Color
		targetPart.Material = srcPart.Material
		targetPart.Reflectance = srcPart.Reflectance
	end)
	pcall(function()
		targetPart.MaterialVariant = srcPart.MaterialVariant
	end)

	if targetPart:IsA("MeshPart") and srcPart:IsA("MeshPart") then
		pcall(function()
			targetPart.TextureID = srcPart.TextureID
		end)
	end

	local srcSA = srcPart:FindFirstChildOfClass("SurfaceAppearance")
	if srcSA and targetPart:IsA("MeshPart") then
		local ok, cloneSA = pcall(function()
			return srcSA:Clone()
		end)
		if ok and cloneSA then
			if useSnapshot then
				Snapshot.TrackCreated(root, cloneSA)
			else
				Snapshot.MarkRushAsset(cloneSA)
			end
			cloneSA.Parent = targetPart
		end
	end

	for _, child in ipairs(srcPart:GetChildren()) do
		if child:IsA("Texture") or child:IsA("Decal") then
			local ok, cloned = pcall(function()
				return child:Clone()
			end)
			if ok and cloned then
				if useSnapshot then
					Snapshot.TrackCreated(root, cloned)
				else
					Snapshot.MarkRushAsset(cloned)
				end
				cloned.Parent = targetPart
			end
		end
	end

	local targetMesh = targetPart:FindFirstChildOfClass("SpecialMesh")
	local srcMesh = srcPart:FindFirstChildOfClass("SpecialMesh")
	if targetMesh and srcMesh then
		if useSnapshot then
			Snapshot.CaptureMesh(root, targetMesh)
		end
		pcall(function()
			targetMesh.TextureId = srcMesh.TextureId
			targetMesh.VertexColor = srcMesh.VertexColor
		end)
	end
end

-- Generic non-RUSH visual skin swap (for RUSH weapons, native SkinEquipped_* + ViewmodelController handles swaps!)
local function applyGenericSkinToRoot(root, skinDef, useSnapshot)
	local originalParts = collectWeaponVisualParts(root, false)
	if not skinDef or skinDef.isDefault then
		return originalParts
	end

	-- If this is a RUSH skin and we're applying to a live RUSH weapon, RushAdapter already swapped the actual
	-- WeaponTemplate model natively via ViewmodelController.setActiveGun; nothing extra to weld!
	if useSnapshot and skinDef.meta and skinDef.meta.isRushSkin and Catalog.IsRushNative() then
		return originalParts
	end

	if skinDef.modelTemplate then
		local srcParts = collectWeaponVisualParts(skinDef.modelTemplate, false)
		if #srcParts > 0 then
			local liveByName = {}
			for _, lp in ipairs(originalParts) do
				if not liveByName[lp.Name] then
					liveByName[lp.Name] = lp
				end
			end

			local matchedCount = 0
			local exactMeshMatches = 0
			for _, sp in ipairs(srcParts) do
				local lp = liveByName[sp.Name]
				if lp then
					matchedCount += 1
					if lp:IsA("MeshPart") and sp:IsA("MeshPart") and lp.MeshId == sp.MeshId then
						exactMeshMatches += 1
					elseif not lp:IsA("MeshPart") and not sp:IsA("MeshPart") and (lp.Size - sp.Size).Magnitude < 0.08 then
						exactMeshMatches += 1
					end
				end
			end

			if matchedCount > 0 and exactMeshMatches >= math.max(1, math.floor(#srcParts * 0.7)) then
				for _, sp in ipairs(srcParts) do
					local lp = liveByName[sp.Name]
					if lp then
						applyStyleFromTemplatePart(root, lp, sp, useSnapshot)
					end
				end
				return originalParts
			else
				local liveAnchor = findAnchorPart(root, originalParts)
				local srcAnchor = findAnchorPart(skinDef.modelTemplate, srcParts)
				if liveAnchor and srcAnchor then
					for _, lp in ipairs(originalParts) do
						if useSnapshot then
							Snapshot.CapturePart(root, lp)
						end
						pcall(function()
							lp.Transparency = 1
							lp.LocalTransparencyModifier = 1
							lp.CastShadow = false
						end)
					end

					local overlayFolder = Instance.new("Folder")
					overlayFolder.Name = "__RushSkinVisual"
					if useSnapshot then
						Snapshot.TrackCreated(root, overlayFolder)
					else
						Snapshot.MarkRushAsset(overlayFolder)
					end
					overlayFolder.Parent = root

					local newVisualParts = {}
					local srcAnchorInv = srcAnchor.CFrame:Inverse()

					for _, sp in ipairs(srcParts) do
						local okClone, clonedPart = pcall(function()
							local wasArch = sp.Archivable
							if not wasArch then
								pcall(function() sp.Archivable = true end)
							end
							local c = sp:Clone()
							if not wasArch then
								pcall(function() sp.Archivable = wasArch end)
							end
							return c
						end)

						if okClone and clonedPart and clonedPart:IsA("BasePart") then
							for _, child in ipairs(clonedPart:GetDescendants()) do
								if child:IsA("BaseScript") or child:IsA("JointInstance") or child:IsA("WeldConstraint")
									or child:IsA("Sound") or child:IsA("Attachment") then
									pcall(function() child:Destroy() end)
								end
							end

							clonedPart.Anchored = not useSnapshot
							clonedPart.CanCollide = false
							clonedPart.Massless = true
							pcall(function()
								clonedPart.CanQuery = false
								clonedPart.CanTouch = false
								clonedPart.LocalTransparencyModifier = 0
							end)

							local attachTarget = liveByName[sp.Name] or liveAnchor
							local relCF = srcAnchorInv * sp.CFrame
							if attachTarget == liveAnchor then
								clonedPart.CFrame = liveAnchor.CFrame * relCF
							else
								clonedPart.CFrame = attachTarget.CFrame
							end

							if useSnapshot then
								Snapshot.TrackCreated(root, clonedPart)
							else
								Snapshot.MarkRushAsset(clonedPart)
							end
							clonedPart.Parent = overlayFolder

							if useSnapshot then
								local weld = Instance.new("WeldConstraint")
								weld.Name = "__RushSkinWeld"
								weld.Part0 = attachTarget
								weld.Part1 = clonedPart
								Snapshot.TrackCreated(root, weld)
								weld.Parent = clonedPart
							end

							table.insert(newVisualParts, clonedPart)
						end
					end

					if #newVisualParts > 0 then
						return newVisualParts
					end
				end
			end
		end
	end

	return originalParts
end

-- Applies a Curated / Custom / Generic WrapDef onto the specified BaseParts using RUSH WrapGroup (1/2/3) zones!
local function applyCustomWrapToParts(root, parts, wrapDef, useSnapshot, isInverted)
	if not wrapDef or #parts == 0 then
		return nil
	end

	-- Resolve optional MaterialService MaterialVariant (auto-matches BaseMaterial so it renders cleanly!)
	local resolvedMat = Wraps.ResolveMaterial(wrapDef.material)
	local resolvedVariant = ""
	if type(wrapDef.materialVariant) == "string" and wrapDef.materialVariant ~= "" and wrapDef.materialVariant ~= "None" then
		local mvInfo = Catalog.ResolveMaterialVariant(wrapDef.materialVariant)
		if mvInfo then
			resolvedMat = mvInfo.baseMaterial
			resolvedVariant = mvInfo.name
		else
			resolvedVariant = wrapDef.materialVariant
		end
	end

	local animPartEntries = {}
	local animTextures = {}

	for idx, part in ipairs(parts) do
		if part and part.Parent then
			if useSnapshot then
				Snapshot.CapturePart(root, part)
			end
			clearLivePartSurfaceForOverride(root, part, useSnapshot)

			local group = getPartWrapGroup(part)
			local col, refl, addTrans = Wraps.EvaluateGroup(wrapDef, Applier._animElapsed, idx, group, isInverted)

			if wrapDef.surfaceAppearance and part:IsA("MeshPart") then
				local ok, cloneSA = pcall(function()
					return wrapDef.surfaceAppearance:Clone()
				end)
				if ok and cloneSA then
					if useSnapshot then Snapshot.TrackCreated(root, cloneSA) else Snapshot.MarkRushAsset(cloneSA) end
					pcall(function() cloneSA.Color = col end)
					cloneSA.Parent = part
				end
				pcall(function()
					part.Color = col
					part.Reflectance = refl
				end)
			else
				-- Give Group 3 accent trim subtle metallic/neon polish on non-variant custom wraps
				local partMat = resolvedMat
				if resolvedVariant == "" and group == 3 and wrapDef.animated then
					partMat = Enum.Material.Neon
				end

				pcall(function()
					part.Material = partMat
				end)
				pcall(function()
					part.MaterialVariant = resolvedVariant
				end)
				pcall(function()
					part.Color = col
					part.Reflectance = refl
					if addTrans and addTrans > 0 then
						part.Transparency = math.clamp(math.max(part.Transparency, addTrans), 0, 0.88)
					end
				end)

				local normalizedTex = Wraps.NormalizeAssetId(wrapDef.textureId or "")
				if part:IsA("MeshPart") then
					pcall(function()
						part.TextureID = normalizedTex
					end)
				end

				local sm = part:FindFirstChildOfClass("SpecialMesh")
				if sm then
					if useSnapshot then
						Snapshot.CaptureMesh(root, sm)
					end
					pcall(function()
						sm.TextureId = normalizedTex
						sm.VertexColor = Vector3.new(col.R, col.G, col.B)
					end)
				end

				if wrapDef.textureTemplate then
					for _, face in ipairs(FACES) do
						local ok, tex = pcall(function()
							return wrapDef.textureTemplate:Clone()
						end)
						if ok and tex then
							pcall(function() tex.Face = face end)
							if useSnapshot then Snapshot.TrackCreated(root, tex) else Snapshot.MarkRushAsset(tex) end
							tex.Parent = part
							if tex:IsA("Texture") or tex:IsA("Decal") then
								table.insert(animTextures, tex)
							end
						end
					end
				elseif normalizedTex ~= "" then
					local tile = wrapDef.studsPerTile or 2.0
					for _, face in ipairs(FACES) do
						local tex = Instance.new("Texture")
						tex.Name = "__RushWrapTex_" .. face.Name
						tex.Face = face
						tex.Texture = normalizedTex
						tex.Color3 = col
						tex.StudsPerTileU = tile
						tex.StudsPerTileV = tile
						tex.Transparency = 0.08
						pcall(function()
							tex:SetAttribute("__RushCustomWrap", true)
						end)
						if useSnapshot then Snapshot.TrackCreated(root, tex) else Snapshot.MarkRushAsset(tex) end
						tex.Parent = part
						table.insert(animTextures, tex)
					end
				end
			end

			table.insert(animPartEntries, {
				part = part,
				group = group,
			})
		end
	end

	return {
		wrapDef = wrapDef,
		inverted = isInverted == true,
		parts = animPartEntries,
		textures = animTextures,
	}
end

-- Helper to statically pose a 3D Charm model on the ViewportFrame preview's CharmAttachment
local function attachPreviewCharm(wrapper, charmDef)
	if not wrapper or not charmDef or not charmDef.modelTemplate then
		return
	end
	local charmAtt = wrapper:FindFirstChild("CharmAttachment", true)
	if not charmAtt or not charmAtt:IsA("Attachment") then
		return
	end
	local ok, clone = pcall(function()
		return charmDef.modelTemplate:Clone()
	end)
	if not ok or not clone then
		return
	end

	local charmFolder = Instance.new("Folder")
	charmFolder.Name = "Charm"
	Snapshot.MarkRushAsset(charmFolder)

	local parts = {}
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("Sound") then
			pcall(function() d:Destroy() end)
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			pcall(function()
				d.CanQuery = false
				d.CanTouch = false
			end)
			table.insert(parts, d)
		end
	end

	if #parts == 0 then
		pcall(function() clone:Destroy() end)
		charmFolder:Destroy()
		return
	end

	local pivotCF = (clone:IsA("Model") and clone:GetPivot()) or parts[1].CFrame
	local targetCF = charmAtt.WorldCFrame * CFrame.new(0, -0.18, 0)
	local delta = targetCF * pivotCF:Inverse()
	for _, p in ipairs(parts) do
		p.CFrame = delta * p.CFrame
	end

	clone.Parent = charmFolder
	charmFolder.Parent = wrapper
end

-- Preview cleanup callback (stops native RUSH WrapApplier FrameLoop before ViewportFrame destroys preview clone!)
function Applier.BeforeClearPreviewModel(wrapper)
	if wrapper and Catalog.IsRushNative() then
		RushAdapter.ClearNativeWrapOnModel(wrapper)
	end
end

-- Applies Skin + Wrap + Optional 3D Charm onto a ViewportFrame preview model.
-- Returns { { part = BasePart, group = number } } for animated custom wrap updates (or {} if handled natively).
function Applier.ApplyToPreviewModel(wrapper, skinDef, wrapDef, opts)
	if not wrapper then
		return {}
	end
	opts = opts or {}
	local isInverted = opts.wrapInverted == true

	if Catalog.IsRushNative() then
		RushAdapter.ClearNativeWrapOnModel(wrapper)
	end

	-- Note: for RUSH skins, Preview already cloned skinDef.modelTemplate directly!
	local visualParts
	if skinDef and skinDef.meta and skinDef.meta.isRushSkin then
		visualParts = collectWeaponVisualParts(wrapper, false)
	else
		visualParts = applyGenericSkinToRoot(wrapper, skinDef, false)
	end

	-- Attach 3D charm preview if selected (before wrap so Charm folder is cleanly excluded)
	if opts.charmDef then
		pcall(attachPreviewCharm, wrapper, opts.charmDef)
	end

	if wrapDef then
		-- Native RUSH Game Wrap -> render using RUSH's exact WrapApplier engine!
		if wrapDef.meta and wrapDef.meta.isRushWrap and Catalog.IsRushNative() then
			-- Find actual weapon Model inside wrapper (Preview wraps clone inside wrapper)
			local targetModel = wrapper:FindFirstChildOfClass("Model") or wrapper
			RushAdapter.ApplyNativeWrapToPreview(targetModel, wrapDef, isInverted)
			return {}
		else
			local binding = applyCustomWrapToParts(wrapper, visualParts, wrapDef, false, isInverted)
			return (binding and binding.parts) or {}
		end
	end

	return {}
end

-- Resolves effective skinId, wrapId, wrapInverted, charmId for a weaponId
function Applier.ResolveLoadout(weaponId)
	local entry = weaponId and Applier._loadouts[weaponId]
	local skinId = (entry and entry.skinId) or nil
	local wrapId = (entry and entry.wrapId) or nil
	local wrapInverted = (entry and entry.wrapInverted == true) or false
	local charmId = (entry and entry.charmId) or nil

	if (not wrapId or wrapId == "" or wrapId == "none") and Applier._applyWrapToAll then
		wrapId = Applier._globalWrapId
		wrapInverted = Applier._globalWrapInverted
	end
	if skinId == "default" or skinId == "" then
		skinId = nil
	end
	if wrapId == "none" or wrapId == "" then
		wrapId = nil
	end
	if charmId == "none" or charmId == "" then
		charmId = nil
	end

	return skinId, wrapId, wrapInverted, charmId
end

function Applier.HasAnyActiveCosmetics()
	if Applier._applyWrapToAll and Applier._globalWrapId and Applier._globalWrapId ~= "" and Applier._globalWrapId ~= "none" then
		return true
	end
	for _, entry in pairs(Applier._loadouts) do
		if (entry.skinId and entry.skinId ~= "" and entry.skinId ~= "default")
			or (entry.wrapId and entry.wrapId ~= "" and entry.wrapId ~= "none")
			or (entry.charmId and entry.charmId ~= "" and entry.charmId ~= "none") then
			return true
		end
	end
	return false
end

function Applier.GetActiveSummaryText()
	if Applier._applyWrapToAll and Applier._globalWrapId then
		local w = Catalog.GetWrapById(Applier._globalWrapId)
		return "All: " .. (w and w.name or Applier._globalWrapId)
	end
	local count = 0
	for _, entry in pairs(Applier._loadouts) do
		if (entry.skinId and entry.skinId ~= "default")
			or (entry.wrapId and entry.wrapId ~= "none")
			or (entry.charmId and entry.charmId ~= "none") then
			count += 1
		end
	end
	if count > 0 then
		return string.format("%d Weapon%s", count, count == 1 and "" or "s")
	end
	return nil
end

function Applier._notifyChanged()
	if type(Applier._onStateChanged) == "function" then
		pcall(Applier._onStateChanged)
	end
end

function Applier._syncFistsCoordinationAttr()
	local lp = Players.LocalPlayer
	if not lp then
		return
	end
	local _, fistsWrapId = Applier.ResolveLoadout("Fists")
	local fistsWrapDef = fistsWrapId and Catalog.GetWrapById(fistsWrapId) or nil
	local hasCustomFistsWrap = fistsWrapDef ~= nil and not (fistsWrapDef.meta and fistsWrapDef.meta.isRushWrap)
	pcall(function()
		lp:SetAttribute("__RushFistsWrapActive", hasCustomFistsWrap and true or nil)
	end)
	RushAdapter.RestoreIdentity()
end

-- Pushes native RUSH attributes for a weapon (Skin, Wrap, Invert, Charm) strictly client-only!
function Applier._syncRushAttributesForWeapon(weaponId)
	if not Catalog.IsRushNative() or not weaponId then
		return
	end
	local entry = Applier._loadouts[weaponId]
	local skinId, wrapId, wrapInverted, charmId = Applier.ResolveLoadout(weaponId)

	-- Only modify attributes when this weapon has an explicit Rush setting or global wrap
	local hasAny = (skinId ~= nil) or (wrapId ~= nil) or (charmId ~= nil) or (entry ~= nil)
	if not hasAny then
		return
	end

	local skinDef = skinId and Catalog.GetSkinById(weaponId, skinId) or nil
	local wrapDef = wrapId and Catalog.GetWrapById(wrapId) or nil
	local charmDef = charmId and Catalog.GetCharmById(charmId) or nil

	if entry and entry._skinTouched then
		RushAdapter.ApplyNativeSkin(weaponId, skinDef)
	end
	if entry and entry._charmTouched then
		RushAdapter.ApplyNativeCharm(weaponId, charmDef)
	end
	if (entry and entry._wrapTouched) or Applier._applyWrapToAll then
		RushAdapter.ApplyNativeWrap(weaponId, wrapDef, wrapInverted)
	end
end

function Applier._ensureAnimationLoop()
	local hasAnimated = false
	for _ in pairs(Applier._animatedBindings) do
		hasAnimated = true
		break
	end

	if hasAnimated and not Applier._animConn then
		Applier._animConn = RunService.RenderStepped:Connect(function(dt)
			Applier._animElapsed += dt
			local deadRoots = nil

			for root, binding in pairs(Applier._animatedBindings) do
				if not root or not root.Parent or not root:IsDescendantOf(game) then
					deadRoots = deadRoots or {}
					table.insert(deadRoots, root)
				else
					local wrapDef = binding.wrapDef
					local inv = binding.inverted
					for idx, item in ipairs(binding.parts) do
						local part = item.part
						if part and part.Parent then
							local col, refl = Wraps.EvaluateGroup(wrapDef, Applier._animElapsed, idx, item.group, inv)
							part.Color = col
							part.Reflectance = refl
							local sm = part:FindFirstChildOfClass("SpecialMesh")
							if sm then
								sm.VertexColor = Vector3.new(col.R, col.G, col.B)
							end
						end
					end
					if #binding.textures > 0 then
						local col = Wraps.EvaluateGroup(wrapDef, Applier._animElapsed, 1, 1, inv)
						for _, tex in ipairs(binding.textures) do
							if tex and tex.Parent then
								tex.Color3 = col
							end
						end
					end
				end
			end

			if deadRoots then
				for _, r in ipairs(deadRoots) do
					Applier._animatedBindings[r] = nil
					Applier._activeRoots[r] = nil
					Applier._disconnectRoot(r)
				end
				Snapshot.PruneDestroyed()
				Applier._ensureAnimationLoop()
			end
		end)
	elseif not hasAnimated and Applier._animConn then
		pcall(function()
			Applier._animConn:Disconnect()
		end)
		Applier._animConn = nil
	end
end

function Applier._disconnectRoot(root)
	local conns = Applier._rootConns[root]
	if conns then
		for _, c in ipairs(conns) do
			pcall(function() c:Disconnect() end)
		end
		Applier._rootConns[root] = nil
	end
end

function Applier._identifyWeaponRoot(root)
	if not root then
		return nil
	end
	local adapter = Catalog._adapter
	if adapter and type(adapter.IdentifyRoot) == "function" then
		local ok, weaponId = pcall(adapter.IdentifyRoot, root, Catalog)
		if ok and weaponId then
			return weaponId
		end
	end

	local attrName = nil
	pcall(function()
		attrName = root:GetAttribute("WeaponName") or root:GetAttribute("ItemName") or root:GetAttribute("Weapon") or root:GetAttribute("GunName")
	end)
	local rawName = (type(attrName) == "string" and attrName ~= "") and attrName or root.Name
	local cleaned = tostring(rawName):gsub("[Vv]iew[Mm]odel", ""):gsub("^[%s_%-]+", ""):gsub("[%s_%-]+$", "")
	if cleaned == "" then
		return nil
	end
	local normalized = Catalog.NormalizeId(cleaned)
	if Catalog.GetWeaponById(normalized) then
		return normalized
	end
	for _, w in ipairs(Catalog.GetWeapons()) do
		local nw = Catalog.NormalizeId(w.id)
		if nw ~= "equipped_current" and (string.find(normalized, nw, 1, true) or string.find(nw, normalized, 1, true)) then
			return w.id
		end
	end
	return normalized
end

-- Applies custom/curated wraps (and generic skin swaps) onto a live weapon/viewmodel root.
-- For native RUSH skins/wraps/charms, native LocalPlayer attributes + WrapViewmodelClient handle rendering!
function Applier.ApplyToLiveRoot(root, weaponId)
	if not root or not root.Parent or not root:IsDescendantOf(game) then
		return false
	end
	if Applier._applyingRoots[root] then
		return false
	end

	weaponId = weaponId or Applier._identifyWeaponRoot(root)
	if not weaponId then
		return false
	end

	local skinId, wrapId, wrapInverted = Applier.ResolveLoadout(weaponId)
	if not skinId and not wrapId then
		local fbSkin, fbWrap, fbInv = Applier.ResolveLoadout("equipped_current")
		skinId = fbSkin
		wrapId = fbWrap
		wrapInverted = fbInv
	end

	local skinDef = skinId and Catalog.GetSkinById(weaponId, skinId) or nil
	local wrapDef = wrapId and Catalog.GetWrapById(wrapId) or nil

	local needsGenericSkin = skinDef ~= nil and not (skinDef.meta and skinDef.meta.isRushSkin and Catalog.IsRushNative())
	local needsCustomWrap = wrapDef ~= nil and not (wrapDef.meta and wrapDef.meta.isRushWrap and Catalog.IsRushNative())

	Applier._applyingRoots[root] = true

	-- Always restore any previous Rush custom snapshot on this root first
	Applier._animatedBindings[root] = nil
	if Snapshot.HasSnapshot(root) then
		Snapshot.RestoreRoot(root)
	end

	if not needsGenericSkin and not needsCustomWrap then
		Applier._activeRoots[root] = nil
		Applier._disconnectRoot(root)
		Applier._applyingRoots[root] = nil
		Applier._ensureAnimationLoop()
		return false
	end

	-- Clear any lingering RUSH native WrapApplier animations before painting our custom wrap
	if needsCustomWrap and Catalog.IsRushNative() then
		RushAdapter.ClearNativeWrapOnModel(root)
	end

	local ok, err = pcall(function()
		local targetParts = needsGenericSkin and applyGenericSkinToRoot(root, skinDef, true) or collectWeaponVisualParts(root, false)
		if needsCustomWrap and #targetParts > 0 then
			local binding = applyCustomWrapToParts(root, targetParts, wrapDef, true, wrapInverted)
			if binding and wrapDef.animated and #binding.parts > 0 then
				Applier._animatedBindings[root] = binding
			end
		end
	end)

	if not ok then
		warn("[Rush Skins] ApplyToLiveRoot error:", err)
	end

	Applier._activeRoots[root] = {
		weaponId = weaponId,
		skinId = skinId,
		wrapId = wrapId,
	}

	if not Applier._rootConns[root] then
		local conns = {}
		table.insert(conns, root.AncestryChanged:Connect(function(_, newParent)
			if not newParent then
				Applier._animatedBindings[root] = nil
				Applier._activeRoots[root] = nil
				Applier._disconnectRoot(root)
				Snapshot.PruneDestroyed()
				Applier._ensureAnimationLoop()
			end
		end))
		Applier._rootConns[root] = conns
	end

	Applier._applyingRoots[root] = nil
	Applier._ensureAnimationLoop()
	return ok
end

function Applier.ReapplyAllLive()
	Snapshot.PruneDestroyed()

	local candidates = {}
	local seen = {}
	local function addCandidate(inst, forcedWeaponId)
		if not inst or seen[inst] or Snapshot.IsRushAsset(inst) then
			return
		end
		seen[inst] = true
		table.insert(candidates, { root = inst, weaponId = forcedWeaponId })
	end

	local adapter = Catalog._adapter
	if adapter and type(adapter.GetLiveWeaponRoots) == "function" then
		local ok, list = pcall(adapter.GetLiveWeaponRoots, Catalog)
		if ok and type(list) == "table" then
			for _, item in ipairs(list) do
				if typeof(item) == "Instance" then
					addCandidate(item, nil)
				elseif type(item) == "table" and item.root then
					addCandidate(item.root, item.weaponId)
				end
			end
		end
	end

	if not Catalog.IsRushNative() then
		local cam = Workspace.CurrentCamera
		if cam then
			for _, child in ipairs(cam:GetChildren()) do
				if child:IsA("Model") or child:IsA("Folder") then
					addCandidate(child, nil)
				end
			end
		end

		local lp = Players.LocalPlayer
		local char = lp and lp.Character
		if char then
			for _, child in ipairs(char:GetChildren()) do
				if child:IsA("Tool") then
					addCandidate(child, nil)
				elseif child:IsA("Model") and not matchesAnyKeyword(child.Name, EXCLUDED_ARM_KEYWORDS) then
					if child:FindFirstChildOfClass("BasePart") or child:FindFirstChildOfClass("MeshPart") then
						addCandidate(child, nil)
					end
				end
			end
		end
	end

	local appliedCount = 0
	for _, entry in ipairs(candidates) do
		if Applier.ApplyToLiveRoot(entry.root, entry.weaponId) then
			appliedCount += 1
		end
	end

	return appliedCount
end

-- Public Loadout Setters
function Applier.SetWeaponSkin(weaponId, skinId)
	if not weaponId then
		return
	end
	Applier._loadouts[weaponId] = Applier._loadouts[weaponId] or {}
	local entry = Applier._loadouts[weaponId]
	entry.skinId = (skinId and skinId ~= "default" and skinId ~= "") and skinId or nil
	entry._skinTouched = true

	if Catalog.IsRushNative() then
		local skinDef = entry.skinId and Catalog.GetSkinById(weaponId, entry.skinId) or nil
		RushAdapter.ApplyNativeSkin(weaponId, skinDef)
		-- Follow-up custom wrap reapply if this weapon has a custom/curated wrap
		task.delay(0.36, function()
			if Applier._watching then
				Applier.ReapplyAllLive()
			end
		end)
	end
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.SetWeaponWrap(weaponId, wrapId, wrapInverted)
	if not weaponId then
		return
	end
	Applier._loadouts[weaponId] = Applier._loadouts[weaponId] or {}
	local entry = Applier._loadouts[weaponId]
	entry.wrapId = (wrapId and wrapId ~= "none" and wrapId ~= "") and wrapId or nil
	if wrapInverted ~= nil then
		entry.wrapInverted = wrapInverted == true
	end
	entry._wrapTouched = true

	if Catalog.IsRushNative() then
		local wrapDef = entry.wrapId and Catalog.GetWrapById(entry.wrapId) or nil
		-- Clear any previous custom wrap first if switching to a RUSH native wrap
		if wrapDef and wrapDef.meta and wrapDef.meta.isRushWrap then
			for root, info in pairs(Applier._activeRoots) do
				if info.weaponId == weaponId then
					Applier._animatedBindings[root] = nil
					Snapshot.RestoreRoot(root)
					Applier._activeRoots[root] = nil
				end
			end
		end
		RushAdapter.ApplyNativeWrap(weaponId, wrapDef, entry.wrapInverted == true)
	end
	Applier._syncFistsCoordinationAttr()
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.SetWeaponWrapInverted(weaponId, isInverted)
	if not weaponId then
		return
	end
	if Applier._applyWrapToAll then
		Applier._globalWrapInverted = isInverted == true
		if Catalog.IsRushNative() and Applier._globalWrapId then
			local wrapDef = Catalog.GetWrapById(Applier._globalWrapId)
			for _, w in ipairs(Catalog.GetWeapons()) do
				RushAdapter.ApplyNativeWrap(w.id, wrapDef, Applier._globalWrapInverted)
			end
		end
		Applier.ReapplyAllLive()
		Applier._notifyChanged()
		return
	end

	Applier._loadouts[weaponId] = Applier._loadouts[weaponId] or {}
	local entry = Applier._loadouts[weaponId]
	entry.wrapInverted = isInverted == true
	entry._wrapTouched = true

	if Catalog.IsRushNative() then
		local _, wrapId = Applier.ResolveLoadout(weaponId)
		local wrapDef = wrapId and Catalog.GetWrapById(wrapId) or nil
		RushAdapter.ApplyNativeWrap(weaponId, wrapDef, entry.wrapInverted)
	end
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.SetWeaponCharm(weaponId, charmId)
	if not weaponId then
		return
	end
	Applier._loadouts[weaponId] = Applier._loadouts[weaponId] or {}
	local entry = Applier._loadouts[weaponId]
	entry.charmId = (charmId and charmId ~= "none" and charmId ~= "") and charmId or nil
	entry._charmTouched = true

	if Catalog.IsRushNative() then
		local charmDef = entry.charmId and Catalog.GetCharmById(entry.charmId) or nil
		RushAdapter.ApplyNativeCharm(weaponId, charmDef)
		task.delay(0.36, function()
			if Applier._watching then
				Applier.ReapplyAllLive()
			end
		end)
	end
	Applier._notifyChanged()
end

function Applier.SetWeaponLoadout(weaponId, skinId, wrapId, wrapInverted, charmId)
	if not weaponId then
		return
	end
	Applier._loadouts[weaponId] = {
		skinId = (skinId and skinId ~= "default" and skinId ~= "") and skinId or nil,
		wrapId = (wrapId and wrapId ~= "none" and wrapId ~= "") and wrapId or nil,
		wrapInverted = wrapInverted == true,
		charmId = (charmId and charmId ~= "none" and charmId ~= "") and charmId or nil,
		_skinTouched = true,
		_wrapTouched = true,
		_charmTouched = (charmId ~= nil),
	}
	if Catalog.IsRushNative() then
		Applier._syncRushAttributesForWeapon(weaponId)
		task.delay(0.36, function()
			if Applier._watching then
				Applier.ReapplyAllLive()
			end
		end)
	end
	Applier._syncFistsCoordinationAttr()
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.SetGlobalWrap(wrapId, enabled, wrapInverted)
	if enabled == nil then
		enabled = (wrapId ~= nil and wrapId ~= "" and wrapId ~= "none")
	end
	Applier._applyWrapToAll = enabled == true
	Applier._globalWrapId = (wrapId and wrapId ~= "" and wrapId ~= "none") and wrapId or nil
	if wrapInverted ~= nil then
		Applier._globalWrapInverted = wrapInverted == true
	end

	if Applier._applyWrapToAll and Applier._globalWrapId then
		for _, entry in pairs(Applier._loadouts) do
			entry.wrapId = nil
		end
		if Catalog.IsRushNative() then
			local wrapDef = Catalog.GetWrapById(Applier._globalWrapId)
			if wrapDef and wrapDef.meta and wrapDef.meta.isRushWrap then
				-- Switching to a native game wrap globally -> restore custom snapshots first
				table.clear(Applier._animatedBindings)
				Snapshot.RestoreAll()
				table.clear(Applier._activeRoots)
			end
			for _, w in ipairs(Catalog.GetWeapons()) do
				RushAdapter.ApplyNativeWrap(w.id, wrapDef, Applier._globalWrapInverted)
			end
		end
	elseif not Applier._applyWrapToAll and Catalog.IsRushNative() then
		-- Turning off Global Wrap: re-sync per-weapon wraps or restore untouched weapons
		for _, w in ipairs(Catalog.GetWeapons()) do
			local entry = Applier._loadouts[w.id]
			if entry and entry.wrapId then
				RushAdapter.ApplyNativeWrap(w.id, Catalog.GetWrapById(entry.wrapId), entry.wrapInverted == true)
			else
				RushAdapter._restoreAttr(RushAdapter._getAttrName("wrap", w.id))
				RushAdapter._restoreAttr(RushAdapter._getAttrName("invert", w.id))
			end
		end
	end

	Applier._syncFistsCoordinationAttr()
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.UpdateCustomStudioConfig(cfg)
	Applier._customStudioCfg = Wraps.DeserializeCustomStudioConfig(cfg)
	Catalog.SetCustomStudioWrap(Applier._customStudioCfg)
	local usesCustom = (Applier._applyWrapToAll and Applier._globalWrapId == "custom_studio")
	if not usesCustom then
		for _, entry in pairs(Applier._loadouts) do
			if entry.wrapId == "custom_studio" then
				usesCustom = true
				break
			end
		end
	end
	if usesCustom then
		Applier.ReapplyAllLive()
	end
end

function Applier.GetCustomStudioConfig()
	return Applier._customStudioCfg
end

function Applier.GetLoadoutForWeapon(weaponId)
	local entry = weaponId and Applier._loadouts[weaponId]
	return {
		skinId = (entry and entry.skinId) or "default",
		wrapId = (entry and entry.wrapId) or "none",
		wrapInverted = (entry and entry.wrapInverted == true) or false,
		charmId = (entry and entry.charmId) or "none",
	}
end

function Applier.GetAllLoadouts()
	return Applier._loadouts, Applier._applyWrapToAll, Applier._globalWrapId, Applier._globalWrapInverted
end

function Applier.ResetWeapon(weaponId)
	if not weaponId then
		return
	end
	Applier._loadouts[weaponId] = nil

	for root, info in pairs(Applier._activeRoots) do
		if info.weaponId == weaponId then
			Applier._animatedBindings[root] = nil
			Snapshot.RestoreRoot(root)
			Applier._activeRoots[root] = nil
			Applier._disconnectRoot(root)
		end
	end

	if Catalog.IsRushNative() then
		RushAdapter.RestoreWeaponAttributes(weaponId)
		if Applier._applyWrapToAll and Applier._globalWrapId then
			local gDef = Catalog.GetWrapById(Applier._globalWrapId)
			RushAdapter.ApplyNativeWrap(weaponId, gDef, Applier._globalWrapInverted)
		end
	end

	if Applier._applyWrapToAll and Applier._globalWrapId then
		Applier.ReapplyAllLive()
	end

	Applier._syncFistsCoordinationAttr()
	Applier._ensureAnimationLoop()
	Applier._notifyChanged()
end

function Applier.ResetAll()
	table.clear(Applier._loadouts)
	Applier._applyWrapToAll = false
	Applier._globalWrapId = nil
	Applier._globalWrapInverted = false
	table.clear(Applier._animatedBindings)
	table.clear(Applier._activeRoots)

	for root in pairs(Applier._rootConns) do
		Applier._disconnectRoot(root)
	end

	Snapshot.RestoreAll()
	if Catalog.IsRushNative() then
		RushAdapter.RestoreAllAttributes()
	end

	Applier._syncFistsCoordinationAttr()
	Applier._ensureAnimationLoop()
	Applier._notifyChanged()
end

-- Live Viewmodel / Character / RUSH Event Watchers
function Applier._bindCamera(cam)
	for _, c in ipairs(Applier._cameraConns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(Applier._cameraConns)

	if not cam then
		return
	end

	table.insert(Applier._cameraConns, cam.ChildAdded:Connect(function(child)
		if Snapshot.IsRushAsset(child) then
			return
		end
		if child:IsA("Model") or child:IsA("Folder") then
			task.defer(function()
				if Applier._watching and child and child.Parent == cam then
					Applier.ReapplyAllLive()
				end
			end)
			task.delay(0.36, function()
				if Applier._watching and Applier.HasAnyActiveCosmetics() then
					Applier.ReapplyAllLive()
				end
			end)
		end
	end))

	table.insert(Applier._cameraConns, cam.ChildRemoved:Connect(function(child)
		if Applier._activeRoots[child] then
			Applier._animatedBindings[child] = nil
			Applier._activeRoots[child] = nil
			Applier._disconnectRoot(child)
			Snapshot.PruneDestroyed()
			Applier._ensureAnimationLoop()
		end
	end))
end

function Applier._bindCharacter(char)
	for _, c in ipairs(Applier._charConns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(Applier._charConns)

	if not char then
		return
	end

	table.insert(Applier._charConns, char.ChildAdded:Connect(function(child)
		if Snapshot.IsRushAsset(child) then
			return
		end
		if child:IsA("Tool") or child:IsA("Model") then
			task.defer(function()
				if Applier._watching and child and child.Parent == char then
					Applier.ReapplyAllLive()
				end
			end)
		end
	end))

	table.insert(Applier._charConns, char.ChildRemoved:Connect(function(child)
		if Applier._activeRoots[child] then
			Applier._animatedBindings[child] = nil
			Applier._activeRoots[child] = nil
			Applier._disconnectRoot(child)
			Snapshot.PruneDestroyed()
			Applier._ensureAnimationLoop()
		end
	end))
end

function Applier.StartWatching()
	if Applier._watching then
		return
	end
	Applier._watching = true

	Applier._bindCamera(Workspace.CurrentCamera)
	table.insert(Applier._connections, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		Applier._bindCamera(Workspace.CurrentCamera)
		task.defer(function()
			if Applier._watching then
				Applier.ReapplyAllLive()
			end
		end)
	end))

	local lp = Players.LocalPlayer
	if lp then
		if lp.Character then
			Applier._bindCharacter(lp.Character)
		end
		table.insert(Applier._connections, lp.CharacterAdded:Connect(function(newChar)
			Applier._bindCharacter(newChar)
			task.delay(0.35, function()
				if Applier._watching then
					Applier.ReapplyAllLive()
				end
			end)
		end))
	end

	local adapter = Catalog._adapter
	if adapter and type(adapter.StartWatch) == "function" then
		local ok, extraConns = pcall(adapter.StartWatch, Applier, Catalog)
		if ok and type(extraConns) == "table" then
			for _, conn in ipairs(extraConns) do
				table.insert(Applier._connections, conn)
			end
		end
	end
end

function Applier.StopWatching()
	Applier._watching = false
	for _, c in ipairs(Applier._connections) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(Applier._connections)

	for _, c in ipairs(Applier._cameraConns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(Applier._cameraConns)

	for _, c in ipairs(Applier._charConns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(Applier._charConns)

	for root in pairs(Applier._rootConns) do
		Applier._disconnectRoot(root)
	end

	if Applier._animConn then
		pcall(function() Applier._animConn:Disconnect() end)
		Applier._animConn = nil
	end
	RushAdapter.RestoreIdentity()
end

-- Config Serialization for window:RegisterConfigKey
function Applier.ExportConfig()
	local serializedLoadouts = {}
	for wId, entry in pairs(Applier._loadouts) do
		if entry.skinId or entry.wrapId or entry.charmId or entry.wrapInverted then
			serializedLoadouts[wId] = {
				skinId = entry.skinId,
				wrapId = entry.wrapId,
				wrapInverted = entry.wrapInverted == true,
				charmId = entry.charmId,
			}
		end
	end
	return {
		loadouts = serializedLoadouts,
		applyWrapToAll = Applier._applyWrapToAll,
		globalWrapId = Applier._globalWrapId,
		globalWrapInverted = Applier._globalWrapInverted,
		customStudio = Wraps.SerializeCustomStudioConfig(Applier._customStudioCfg),
	}
end

function Applier.ImportConfig(data)
	if type(data) ~= "table" then
		return
	end
	if type(data.customStudio) == "table" then
		Applier._customStudioCfg = Wraps.DeserializeCustomStudioConfig(data.customStudio)
		Catalog.SetCustomStudioWrap(Applier._customStudioCfg)
	end

	table.clear(Applier._loadouts)
	if type(data.loadouts) == "table" then
		for wId, entry in pairs(data.loadouts) do
			if type(wId) == "string" and type(entry) == "table" then
				Applier._loadouts[wId] = {
					skinId = type(entry.skinId) == "string" and entry.skinId or nil,
					wrapId = type(entry.wrapId) == "string" and entry.wrapId or nil,
					wrapInverted = entry.wrapInverted == true,
					charmId = type(entry.charmId) == "string" and entry.charmId or nil,
					_skinTouched = entry.skinId ~= nil,
					_wrapTouched = entry.wrapId ~= nil or entry.wrapInverted == true,
					_charmTouched = entry.charmId ~= nil,
				}
			end
		end
	end

	Applier._applyWrapToAll = data.applyWrapToAll == true
	Applier._globalWrapId = type(data.globalWrapId) == "string" and data.globalWrapId or nil
	Applier._globalWrapInverted = data.globalWrapInverted == true

	if Catalog.IsRushNative() then
		for wId in pairs(Applier._loadouts) do
			Applier._syncRushAttributesForWeapon(wId)
		end
		if Applier._applyWrapToAll and Applier._globalWrapId then
			local gDef = Catalog.GetWrapById(Applier._globalWrapId)
			for _, w in ipairs(Catalog.GetWeapons()) do
				RushAdapter.ApplyNativeWrap(w.id, gDef, Applier._globalWrapInverted)
			end
		end
	end

	Applier._syncFistsCoordinationAttr()
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.Cleanup()
	Applier.StopWatching()
	Applier.ResetAll()
	Applier._onStateChanged = nil
end

return Applier
end

-- [RUSH MODULE: skins/catalog]
__MODULES["skins/catalog"] = function(...)
-- Rush Client-Only Skin & Wrap Changer
-- Module: skins/catalog.luau
-- Discovers live game weapons, game-native skins, and game-native wraps purely client-side,
-- and merges them with Rush's curated static/animated wrap library.
-- STRICTLY CLIENT-ONLY: read-only asset inspection, zero remotes.

local requireModule = _G.__RUSH_REQUIRE

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Wraps = requireModule("skins/wraps")
local RushAdapter = requireModule("skins/rush_adapter")

local Catalog = {}

local CATEGORY_SORT = {
	Primary = 1,
	Secondary = 2,
	Melee = 3,
	Utility = 4,
}

local RARITY_SORT = {
	Limited = 1,
	Abyssal = 2,
	Mythic = 3,
	Legendary = 4,
	Epic = 5,
	Rare = 6,
	Uncommon = 7,
	Common = 8,
	Default = 9,
}

Catalog._weapons = {}        -- array of WeaponDef
Catalog._weaponsById = {}    -- [weaponId] -> WeaponDef
Catalog._skinsByWeapon = {}  -- [weaponId] -> { SkinDef }
Catalog._allGameSkins = {}   -- array of SkinDef
Catalog._skinsById = {}      -- [skinId] -> SkinDef
Catalog._gameWraps = {}      -- array of WrapDef
Catalog._gameWrapsById = {}  -- [wrapId] -> WrapDef
Catalog._gameName = "Generic"
Catalog._customStudioWrap = Wraps.BuildCustomWrapDef(Wraps.GetDefaultCustomStudioConfig())

-- Game-specific adapter slot (configured dynamically once game layout is identified)
Catalog._adapter = nil

local function normalizeId(str)
	if type(str) ~= "string" then
		return "unknown"
	end
	local s = string.lower(str)
	s = s:gsub("[^%w]+", "_")
	s = s:gsub("^_+", ""):gsub("_+$", "")
	return s ~= "" and s or "unknown"
end

local function prettifyName(raw)
	if type(raw) ~= "string" or raw == "" then
		return "Unknown"
	end
	local clean = raw:gsub("_", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	return clean
end

local function hasVisibleGeometry(inst)
	if not inst then
		return false
	end
	if inst:IsA("BasePart") then
		return inst.Transparency < 0.98
	end
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.98 then
			return true
		end
	end
	return false
end

local function extractPrimaryVisualSample(inst)
	local color = Color3.fromRGB(118, 128, 152)
	local secondary = nil
	local material = "SmoothPlastic"
	local image = ""
	local sa = nil
	local tex = nil

	if not inst then
		return color, secondary, material, image, sa, tex
	end

	if inst:IsA("SurfaceAppearance") then
		sa = inst
		pcall(function()
			if inst.ColorMap and inst.ColorMap ~= "" then
				image = inst.ColorMap
			end
		end)
		pcall(function()
			if typeof(inst.Color) == "Color3" then
				color = inst.Color
			end
		end)
		return color, secondary, material, image, sa, tex
	end

	if inst:IsA("Texture") or inst:IsA("Decal") then
		tex = inst
		image = inst.Texture or ""
		color = inst.Color3 or color
		return color, secondary, material, image, sa, tex
	end

	local largestVol = -1
	local secondVol = -1
	local function inspectPart(part)
		if part.Transparency >= 0.95 then
			return
		end
		local lower = string.lower(part.Name)
		if string.find(lower, "arm", 1, true) or string.find(lower, "hand", 1, true) or string.find(lower, "glove", 1, true) then
			return
		end
		local s = part.Size
		local vol = s.X * s.Y * s.Z
		if vol > largestVol then
			secondVol = largestVol
			secondary = color
			largestVol = vol
			color = part.Color
			material = part.Material.Name
			local foundSA = part:FindFirstChildOfClass("SurfaceAppearance")
			if foundSA then
				sa = foundSA
				pcall(function()
					if foundSA.ColorMap and foundSA.ColorMap ~= "" then
						image = foundSA.ColorMap
					end
				end)
			elseif part:IsA("MeshPart") then
				pcall(function()
					if part.TextureID and part.TextureID ~= "" then
						image = part.TextureID
					end
				end)
			end
			if not tex then
				local foundTex = part:FindFirstChildOfClass("Texture")
				if foundTex then
					tex = foundTex
					if image == "" then
						image = foundTex.Texture or ""
					end
				end
			end
		elseif vol > secondVol and part.Color ~= color then
			secondVol = vol
			secondary = part.Color
		end
	end

	if inst:IsA("BasePart") then
		inspectPart(inst)
	else
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("BasePart") then
				inspectPart(d)
			end
		end
	end

	return color, secondary or color:Lerp(Color3.fromRGB(22, 24, 34), 0.45), material, image, sa, tex
end

function Catalog.NormalizeId(str)
	return normalizeId(str)
end

function Catalog.ExtractVisualSample(inst)
	return extractPrimaryVisualSample(inst)
end

function Catalog.SetGameAdapter(adapter)
	Catalog._adapter = adapter
end

function Catalog.RegisterWeapon(def)
	if type(def) ~= "table" or not def.name then
		return nil
	end
	local id = def.id or normalizeId(def.name)
	local existing = Catalog._weaponsById[id]
	if existing then
		if not existing.modelTemplate and def.modelTemplate then
			existing.modelTemplate = def.modelTemplate
		end
		if not existing.liveInstance and def.liveInstance then
			existing.liveInstance = def.liveInstance
		end
		if def.category and existing.category == "Weapon" then
			existing.category = def.category
		end
		if def.meta then
			existing.meta = existing.meta or {}
			for k, v in pairs(def.meta) do
				existing.meta[k] = v
			end
		end
		return existing
	end

	local entry = {
		id = id,
		name = def.name,
		category = def.category or "Weapon",
		modelTemplate = def.modelTemplate,
		liveInstance = def.liveInstance,
		rarity = def.rarity or "Default",
		meta = def.meta or {},
	}
	Catalog._weaponsById[id] = entry
	table.insert(Catalog._weapons, entry)
	if not Catalog._skinsByWeapon[id] then
		Catalog._skinsByWeapon[id] = {}
	end
	return entry
end

function Catalog.RegisterGameSkin(def)
	if type(def) ~= "table" or not def.name then
		return nil
	end
	local weaponId = def.weaponId
	if weaponId and not def.preserveIds then
		weaponId = normalizeId(weaponId)
	end
	local id = def.id or ("skin_" .. (weaponId or "any") .. "_" .. normalizeId(def.name))
	if Catalog._skinsById[id] then
		return Catalog._skinsById[id]
	end

	local col, sec, mat, img, sa, tex = extractPrimaryVisualSample(def.modelTemplate or def.surfaceAppearance or def.textureTemplate)
	local entry = {
		id = id,
		weaponId = weaponId,
		name = def.name,
		subtitle = def.subtitle or (weaponId and "Game Skin" or "Universal Skin"),
		category = def.category or "Game Skin",
		rarity = def.rarity or "Rare",
		rarityColor = def.rarityColor or Wraps.GetRarityColor(def.rarity or "Rare"),
		previewColor = def.previewColor or col,
		previewSecondary = def.previewSecondary or sec,
		previewImage = (def.previewImage and def.previewImage ~= "") and def.previewImage or img,
		modelTemplate = def.modelTemplate,
		partStyles = def.partStyles,
		surfaceAppearance = def.surfaceAppearance or sa,
		textureTemplate = def.textureTemplate or tex,
		textureId = def.textureId or "",
		color = def.color,
		material = def.material or mat,
		isDefault = def.isDefault == true,
		meta = def.meta or {},
	}

	Catalog._skinsById[id] = entry
	table.insert(Catalog._allGameSkins, entry)
	if weaponId then
		if not Catalog._skinsByWeapon[weaponId] then
			Catalog._skinsByWeapon[weaponId] = {}
		end
		table.insert(Catalog._skinsByWeapon[weaponId], entry)
	end
	return entry
end

function Catalog.RegisterGameWrap(def)
	if type(def) ~= "table" or not def.name then
		return nil
	end
	local id = def.id or ("game_wrap_" .. normalizeId(def.name))
	if Catalog._gameWrapsById[id] then
		return Catalog._gameWrapsById[id]
	end

	local col, sec, mat, img, sa, tex = extractPrimaryVisualSample(def.surfaceAppearance or def.textureTemplate or def.modelTemplate)
	local entry = {
		id = id,
		name = def.name,
		subtitle = def.subtitle or "Game Wrap",
		category = def.category or "Game Wrap",
		rarity = def.rarity or "Epic",
		rarityColor = def.rarityColor or Wraps.GetRarityColor(def.rarity or "Epic"),
		source = "game",
		color = def.color or col,
		secondaryColor = def.secondaryColor or sec,
		material = def.material or mat,
		materialVariant = def.materialVariant,
		reflectance = def.reflectance or 0.15,
		transparency = def.transparency or 0,
		animated = def.animated == true,
		animMode = def.animMode,
		animSpeed = def.animSpeed,
		textureId = def.textureId or (tex and tex.Texture) or "",
		studsPerTile = def.studsPerTile or 2,
		surfaceAppearance = def.surfaceAppearance or sa,
		textureTemplate = def.textureTemplate or tex,
		previewImage = (def.previewImage and def.previewImage ~= "") and def.previewImage or img,
		meta = def.meta or {},
	}

	Catalog._gameWrapsById[id] = entry
	table.insert(Catalog._gameWraps, entry)
	return entry
end

local function scanGenericAssets()
	-- 1. Scan LocalPlayer's currently held tools / backpack / camera viewmodels
	local lp = Players.LocalPlayer
	if lp then
		local backpack = lp:FindFirstChildOfClass("Backpack")
		if backpack then
			for _, child in ipairs(backpack:GetChildren()) do
				if child:IsA("Tool") and hasVisibleGeometry(child) then
					Catalog.RegisterWeapon({
						name = prettifyName(child.Name),
						id = normalizeId(child.Name),
						category = "Equipped / Backpack",
						modelTemplate = child,
						liveInstance = child,
					})
				end
			end
		end

		local char = lp.Character
		if char then
			for _, child in ipairs(char:GetChildren()) do
				if child:IsA("Tool") and hasVisibleGeometry(child) then
					Catalog.RegisterWeapon({
						name = prettifyName(child.Name),
						id = normalizeId(child.Name),
						category = "Equipped / Backpack",
						modelTemplate = child,
						liveInstance = child,
					})
				end
			end
		end
	end

	local cam = Workspace.CurrentCamera
	if cam then
		for _, child in ipairs(cam:GetChildren()) do
			if (child:IsA("Model") or child:IsA("Folder")) and hasVisibleGeometry(child) then
				local clean = prettifyName(child.Name:gsub("[Vv]iew[Mm]odel", ""):gsub("^[%s_%-]+", ""))
				if clean ~= "" then
					Catalog.RegisterWeapon({
						name = clean,
						id = normalizeId(clean),
						category = "ViewModel",
						modelTemplate = child,
						liveInstance = child,
					})
				end
			end
		end
	end

	-- 2. Heuristic scan of ReplicatedStorage folders for Weapons / ViewModels / Skins / Wraps
	local weaponContainerNames = { "Weapons", "Guns", "ViewModels", "Viewmodels", "Tools", "WeaponModels", "ItemModels" }
	local skinContainerNames = { "Skins", "WeaponSkins", "GunSkins", "SkinModels" }
	local wrapContainerNames = { "Wraps", "Camos", "Materials", "WeaponWraps", "Textures", "Finishes" }

	local function findContainers(root, nameList, depth, out)
		if depth <= 0 or not root then
			return
		end
		for _, child in ipairs(root:GetChildren()) do
			local lower = string.lower(child.Name)
			local matched = false
			for _, target in ipairs(nameList) do
				if lower == string.lower(target) then
					table.insert(out, child)
					matched = true
					break
				end
			end
			if not matched and (child:IsA("Folder") or child:IsA("Configuration")) then
				findContainers(child, nameList, depth - 1, out)
			end
		end
	end

	local weaponFolders = {}
	findContainers(ReplicatedStorage, weaponContainerNames, 3, weaponFolders)
	for _, folder in ipairs(weaponFolders) do
		for _, item in ipairs(folder:GetChildren()) do
			if (item:IsA("Model") or item:IsA("Tool") or item:IsA("BasePart")) and hasVisibleGeometry(item) then
				Catalog.RegisterWeapon({
					name = prettifyName(item.Name),
					id = normalizeId(item.Name),
					category = prettifyName(folder.Name),
					modelTemplate = item,
				})
			elseif item:IsA("Folder") then
				-- Sometimes folder/<WeaponName>/<SkinName>
				local firstModel = item:FindFirstChildOfClass("Model") or item:FindFirstChildOfClass("Tool")
				if firstModel and hasVisibleGeometry(firstModel) then
					local w = Catalog.RegisterWeapon({
						name = prettifyName(item.Name),
						id = normalizeId(item.Name),
						category = prettifyName(folder.Name),
						modelTemplate = firstModel,
					})
					for _, sub in ipairs(item:GetChildren()) do
						if (sub:IsA("Model") or sub:IsA("Tool")) and hasVisibleGeometry(sub) then
							Catalog.RegisterGameSkin({
								weaponId = w.id,
								name = prettifyName(sub.Name),
								modelTemplate = sub,
								rarity = "Rare",
							})
						end
					end
				end
			end
		end
	end

	local skinFolders = {}
	findContainers(ReplicatedStorage, skinContainerNames, 3, skinFolders)
	for _, folder in ipairs(skinFolders) do
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Folder") then
				local wId = normalizeId(child.Name)
				for _, skinObj in ipairs(child:GetChildren()) do
					if skinObj:IsA("Model") or skinObj:IsA("Tool") or skinObj:IsA("SurfaceAppearance") or skinObj:IsA("Texture") then
						Catalog.RegisterGameSkin({
							weaponId = wId,
							name = prettifyName(skinObj.Name),
							modelTemplate = (skinObj:IsA("Model") or skinObj:IsA("Tool")) and skinObj or nil,
							surfaceAppearance = skinObj:IsA("SurfaceAppearance") and skinObj or nil,
							textureTemplate = (skinObj:IsA("Texture") or skinObj:IsA("Decal")) and skinObj or nil,
							rarity = "Epic",
						})
					end
				end
			elseif child:IsA("Model") or child:IsA("Tool") then
				Catalog.RegisterGameSkin({
					name = prettifyName(child.Name),
					modelTemplate = child,
					rarity = "Epic",
				})
			end
		end
	end

	local wrapFolders = {}
	findContainers(ReplicatedStorage, wrapContainerNames, 3, wrapFolders)
	for _, folder in ipairs(wrapFolders) do
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("SurfaceAppearance") or child:IsA("Texture") or child:IsA("Decal") or child:IsA("BasePart") or child:IsA("Model") then
				Catalog.RegisterGameWrap({
					name = prettifyName(child.Name),
					surfaceAppearance = child:IsA("SurfaceAppearance") and child or nil,
					textureTemplate = (child:IsA("Texture") or child:IsA("Decal")) and child or nil,
					modelTemplate = (child:IsA("Model") or child:IsA("BasePart")) and child or nil,
					rarity = "Epic",
				})
			elseif child:IsA("Folder") then
				local sa = child:FindFirstChildOfClass("SurfaceAppearance")
				local tex = child:FindFirstChildOfClass("Texture") or child:FindFirstChildOfClass("Decal")
				local part = child:FindFirstChildOfClass("BasePart")
				if sa or tex or part then
					Catalog.RegisterGameWrap({
						name = prettifyName(child.Name),
						surfaceAppearance = sa,
						textureTemplate = tex,
						modelTemplate = part,
						rarity = "Epic",
					})
				end
			end
		end
	end
end

function Catalog.Refresh()
	table.clear(Catalog._weapons)
	table.clear(Catalog._weaponsById)
	table.clear(Catalog._skinsByWeapon)
	table.clear(Catalog._allGameSkins)
	table.clear(Catalog._skinsById)
	table.clear(Catalog._gameWraps)
	table.clear(Catalog._gameWrapsById)

	-- Auto-activate RUSH native adapter when running inside RUSH
	if not Catalog._adapter and RushAdapter and RushAdapter.Init() then
		Catalog._adapter = RushAdapter
		Catalog._gameName = "RUSH"
	end

	local handledByAdapter = false
	if Catalog._adapter and type(Catalog._adapter.Scan) == "function" then
		local ok, err = pcall(Catalog._adapter.Scan, Catalog)
		if ok then
			handledByAdapter = true
		else
			warn("[Rush Skins] Game adapter scan warning:", err)
		end
	end

	if not handledByAdapter or #Catalog._weapons == 0 then
		pcall(scanGenericAssets)
	end

	-- Ensure there is always at least one selectable entry ("Currently Equipped")
	if #Catalog._weapons == 0 then
		Catalog.RegisterWeapon({
			id = "equipped_current",
			name = "Currently Equipped Weapon",
			category = "Active",
			rarity = "Default",
		})
	end

	table.sort(Catalog._weapons, function(a, b)
		local ca = CATEGORY_SORT[a.category] or 99
		local cb = CATEGORY_SORT[b.category] or 99
		if ca ~= cb then
			return ca < cb
		end
		return string.lower(a.name) < string.lower(b.name)
	end)
	table.sort(Catalog._gameWraps, function(a, b)
		local ra = RARITY_SORT[a.rarity] or 99
		local rb = RARITY_SORT[b.rarity] or 99
		if ra ~= rb then
			return ra < rb
		end
		return string.lower(a.name) < string.lower(b.name)
	end)
	for _, list in pairs(Catalog._skinsByWeapon) do
		table.sort(list, function(a, b)
			local ra = RARITY_SORT[a.rarity] or 99
			local rb = RARITY_SORT[b.rarity] or 99
			if ra ~= rb then
				return ra < rb
			end
			return string.lower(a.name) < string.lower(b.name)
		end)
	end

	local charmsCount = (Catalog._adapter and type(Catalog._adapter.GetCharms) == "function")
		and #Catalog._adapter.GetCharms() or 0

	return {
		weapons = #Catalog._weapons,
		skins = #Catalog._allGameSkins,
		gameWraps = #Catalog._gameWraps,
		customWraps = #Wraps.ALL_CURATED,
		charms = charmsCount,
		gameName = Catalog._gameName,
	}
end

function Catalog.IsRushNative()
	return Catalog._adapter == RushAdapter and RushAdapter.IsAvailable()
end

function Catalog.GetCharms()
	if Catalog._adapter and type(Catalog._adapter.GetCharms) == "function" then
		return Catalog._adapter.GetCharms()
	end
	return {}
end

function Catalog.GetCharmById(charmId)
	if not charmId or charmId == "" or charmId == "none" then
		return nil
	end
	if Catalog._adapter and type(Catalog._adapter.GetCharmById) == "function" then
		return Catalog._adapter.GetCharmById(charmId)
	end
	return nil
end

function Catalog.GetMaterialVariants()
	if Catalog._adapter and type(Catalog._adapter.GetMaterialVariants) == "function" then
		return Catalog._adapter.GetMaterialVariants()
	end
	return {}
end

function Catalog.ResolveMaterialVariant(name)
	if Catalog._adapter and type(Catalog._adapter.ResolveMaterialVariant) == "function" then
		return Catalog._adapter.ResolveMaterialVariant(name)
	end
	return nil
end

function Catalog.GetWeapons()
	return Catalog._weapons
end

function Catalog.GetWeaponById(weaponId)
	return Catalog._weaponsById[weaponId]
end

function Catalog.GetSkinsForWeapon(weaponId)
	local result = {
		{
			id = "default",
			weaponId = weaponId,
			name = "Original / Default",
			subtitle = "Weapon's original appearance",
			category = "Default",
			rarity = "Default",
			rarityColor = Wraps.RARITY_COLORS.Default,
			previewColor = Color3.fromRGB(76, 84, 102),
			previewSecondary = Color3.fromRGB(36, 40, 52),
			isDefault = true,
		},
	}

	local specific = weaponId and Catalog._skinsByWeapon[weaponId]
	if specific then
		for _, skin in ipairs(specific) do
			table.insert(result, skin)
		end
	end

	-- Append universal game skins (weaponId == nil)
	for _, skin in ipairs(Catalog._allGameSkins) do
		if skin.weaponId == nil then
			table.insert(result, skin)
		end
	end

	return result
end

function Catalog.GetSkinById(weaponId, skinId)
	if not skinId or skinId == "default" then
		return nil
	end
	if Catalog._skinsById[skinId] then
		return Catalog._skinsById[skinId]
	end
	local list = Catalog.GetSkinsForWeapon(weaponId)
	for _, skin in ipairs(list) do
		if skin.id == skinId then
			return skin
		end
	end
	return nil
end

function Catalog.GetGameWraps()
	return Catalog._gameWraps
end

function Catalog.GetCuratedWraps()
	return Wraps.ALL_CURATED
end

function Catalog.SetCustomStudioWrap(studioCfg)
	Catalog._customStudioWrap = Wraps.BuildCustomWrapDef(studioCfg)
	return Catalog._customStudioWrap
end

function Catalog.GetCustomStudioWrap()
	return Catalog._customStudioWrap
end

function Catalog.GetWrapById(wrapId)
	if not wrapId or wrapId == "" or wrapId == "none" then
		return nil
	end
	if wrapId == "custom_studio" then
		return Catalog._customStudioWrap
	end
	if Catalog._gameWrapsById[wrapId] then
		return Catalog._gameWrapsById[wrapId]
	end
	return Wraps.GetCuratedById(wrapId)
end

-- Detects the LocalPlayer's currently equipped weapon (viewmodel / character tool / game adapter).
-- Returns: weaponId (string?), displayName (string?), liveRoot (Instance?)
function Catalog.DetectEquippedWeapon()
	if Catalog._adapter and type(Catalog._adapter.DetectEquipped) == "function" then
		local ok, wId, wName, liveRoot = pcall(Catalog._adapter.DetectEquipped, Catalog)
		if ok and (wId or liveRoot) then
			if wId and not Catalog._weaponsById[wId] and wName then
				Catalog.RegisterWeapon({
					id = wId,
					name = wName,
					category = "Equipped",
					modelTemplate = liveRoot,
					liveInstance = liveRoot,
				})
			end
			return wId, wName, liveRoot
		end
	end

	-- Generic fallback detection: check Camera viewmodel first, then Character Tool
	local cam = Workspace.CurrentCamera
	if cam then
		for _, child in ipairs(cam:GetChildren()) do
			if (child:IsA("Model") or child:IsA("Folder")) and hasVisibleGeometry(child) then
				local rawName = child:GetAttribute("WeaponName") or child:GetAttribute("ItemName") or child.Name
				local clean = prettifyName(tostring(rawName):gsub("[Vv]iew[Mm]odel", ""):gsub("^[%s_%-]+", ""))
				if clean ~= "" then
					local id = normalizeId(clean)
					if not Catalog._weaponsById[id] then
						Catalog.RegisterWeapon({
							id = id,
							name = clean,
							category = "ViewModel",
							modelTemplate = child,
							liveInstance = child,
						})
					else
						Catalog._weaponsById[id].liveInstance = child
					end
					return id, clean, child
				end
			end
		end
	end

	local lp = Players.LocalPlayer
	local char = lp and lp.Character
	if char then
		for _, child in ipairs(char:GetChildren()) do
			if child:IsA("Tool") and hasVisibleGeometry(child) then
				local clean = prettifyName(child.Name)
				local id = normalizeId(clean)
				if not Catalog._weaponsById[id] then
					Catalog.RegisterWeapon({
						id = id,
						name = clean,
						category = "Equipped",
						modelTemplate = child,
						liveInstance = child,
					})
				else
					Catalog._weaponsById[id].liveInstance = child
				end
				return id, clean, child
			end
		end
	end

	return nil, nil, nil
end

return Catalog
end

-- [RUSH MODULE: skins/init]
__MODULES["skins/init"] = function(...)
-- Rush Client-Only Skin & Wrap Changer
-- Entry Module: skins/init.luau
-- Strictly client-only visual cosmetics suite for RUSH (and generic Roblox weapons).
-- NEVER fires RemoteEvents or RemoteFunctions; 100% snapshot-backed & reversible.

local requireModule = _G.__RUSH_REQUIRE

local Wraps = requireModule("skins/wraps")
local Snapshot = requireModule("skins/snapshot")
local RushAdapter = requireModule("skins/rush_adapter")
local Catalog = requireModule("skins/catalog")
local Applier = requireModule("skins/applier")
local Preview = requireModule("skins/preview")
local UIPanel = requireModule("skins/ui_panel")

local Skins = {}

Skins.Wraps = Wraps
Skins.Snapshot = Snapshot
Skins.RushAdapter = RushAdapter
Skins.Catalog = Catalog
Skins.Applier = Applier
Skins.Preview = Preview

Skins._mounted = false

function Skins.Mount(window, context)
	if Skins._mounted then
		Skins.Cleanup()
	end
	Skins._mounted = true

	if type(context) == "table" and type(context.shared) == "table" then
		context.shared.skins = Skins
	end

	return UIPanel.Mount(window, context)
end

function Skins.ApplySkin(weaponId, skinId)
	return Applier.SetWeaponSkin(weaponId, skinId)
end

function Skins.ApplyWrap(weaponId, wrapId, inverted)
	return Applier.SetWeaponWrap(weaponId, wrapId, inverted)
end

function Skins.ApplyCharm(weaponId, charmId)
	return Applier.SetWeaponCharm(weaponId, charmId)
end

function Skins.ApplyGlobalWrap(wrapId, enabled, inverted)
	return Applier.SetGlobalWrap(wrapId, enabled, inverted)
end

function Skins.ResetWeapon(weaponId)
	return Applier.ResetWeapon(weaponId)
end

function Skins.ResetAll()
	return Applier.ResetAll()
end

function Skins.GetCatalogSummary()
	return {
		isRushNative = Catalog.IsRushNative(),
		weapons = #Catalog.GetWeapons(),
		gameSkins = #Catalog._allGameSkins,
		gameWraps = #Catalog.GetGameWraps(),
		curatedWraps = #Catalog.GetCuratedWraps(),
		charms = #Catalog.GetCharms(),
		materialVariants = #Catalog.GetMaterialVariants(),
	}
end

function Skins.Cleanup()
	Skins._mounted = false
	pcall(UIPanel.Cleanup)
	pcall(Applier.Cleanup)
end

return Skins
end
__ALIASES["skins"] = "skins/init"

-- [RUSH MODULE: skins/preview]
__MODULES["skins/preview"] = function(...)
-- Rush Client-Only Skin & Wrap Changer
-- Module: skins/preview.luau
-- Live 3D ViewportFrame preview controller with interactive orbit, studio lighting,
-- live animated wrap rendering, and a stylized swatch fallback.
-- STRICTLY CLIENT-ONLY.

local requireModule = _G.__RUSH_REQUIRE

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Wraps = requireModule("skins/wraps")

local Preview = {}
Preview.__index = Preview

local ARM_EXCLUDE_PATTERNS = {
	"leftarm", "rightarm", "left arm", "right arm",
	"lefthand", "righthand", "left hand", "right hand",
	"leftlowerarm", "rightlowerarm", "leftupperarm", "rightupperarm",
	"glove", "sleeve", "arm_l", "arm_r", "hand_l", "hand_r",
	"humanoidrootpart", "camerabone", "fakecamera", "viewmodelrig",
	"leftleg", "rightleg", "shirt", "pants",
}

local EXACT_RIG_EXCLUDES = {
	torso = true,
	uppertorso = true,
	lowertorso = true,
	head = true,
	campart = true,
}

local function isArmOrRigJunk(inst)
	if not inst then
		return false
	end
	if inst:IsA("Humanoid") or inst:IsA("BaseScript") or inst:IsA("Sound")
		or inst:IsA("Animator") or inst:IsA("AnimationController")
		or inst:IsA("Shirt") or inst:IsA("Pants") or inst:IsA("BodyColors")
		or inst:IsA("BillboardGui") or inst:IsA("SurfaceGui")
		or inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") then
		return true
	end
	local lower = string.lower(inst.Name or "")
	if EXACT_RIG_EXCLUDES[lower] then
		return true
	end
	for _, pat in ipairs(ARM_EXCLUDE_PATTERNS) do
		if string.find(lower, pat, 1, true) then
			return true
		end
	end
	return false
end

local function safeCloneTemplate(template)
	if not template then
		return nil
	end
	local ok, clone = pcall(function()
		local wasArchivable = template.Archivable
		local changed = false
		if not wasArchivable then
			pcall(function()
				template.Archivable = true
				changed = true
			end)
		end
		local c = template:Clone()
		if changed then
			pcall(function()
				template.Archivable = wasArchivable
			end)
		end
		return c
	end)
	if ok and clone then
		return clone
	end
	return nil
end

local function isGuiVisible(guiObj)
	local cur = guiObj
	while cur do
		if cur:IsA("ScreenGui") then
			return cur.Enabled == true
		elseif cur:IsA("GuiObject") then
			if not cur.Visible then
				return false
			end
		end
		cur = cur.Parent
	end
	return false
end

local function collectBoundingBox(root)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local count = 0

	local function expandForPart(part)
		if part.Transparency >= 0.98 then
			return
		end
		local cf = part.CFrame
		local half = part.Size * 0.5
		-- Compute world-space AABB extents of oriented box
		local rx, ry, rz = cf.RightVector, cf.UpVector, cf.LookVector
		local ex = math.abs(rx.X) * half.X + math.abs(ry.X) * half.Y + math.abs(rz.X) * half.Z
		local ey = math.abs(rx.Y) * half.X + math.abs(ry.Y) * half.Y + math.abs(rz.Y) * half.Z
		local ez = math.abs(rx.Z) * half.X + math.abs(ry.Z) * half.Y + math.abs(rz.Z) * half.Z
		local pos = cf.Position
		if pos.X - ex < minX then minX = pos.X - ex end
		if pos.Y - ey < minY then minY = pos.Y - ey end
		if pos.Z - ez < minZ then minZ = pos.Z - ez end
		if pos.X + ex > maxX then maxX = pos.X + ex end
		if pos.Y + ey > maxY then maxY = pos.Y + ey end
		if pos.Z + ez > maxZ then maxZ = pos.Z + ez end
		count += 1
	end

	if root:IsA("BasePart") then
		expandForPart(root)
	end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			expandForPart(d)
		end
	end

	if count == 0 then
		return Vector3.new(0, 0, 0), Vector3.new(0, 0, 0), 0
	end

	local center = Vector3.new((minX + maxX) * 0.5, (minY + maxY) * 0.5, (minZ + maxZ) * 0.5)
	local size = Vector3.new(maxX - minX, maxY - minY, maxZ - minZ)
	return center, size, count
end

function Preview.new(container, opts)
	opts = opts or {}
	local self = setmetatable({}, Preview)

	self._container = container
	self._applyVisuals = opts.applyVisuals
	self._beforeClearModel = opts.beforeClearModel
	self._connections = {}
	self._destroyed = false
	self._yaw = math.rad(35)
	self._pitch = math.rad(12)
	self._zoom = 1.0
	self._dragging = false
	self._lastMousePos = nil
	self._baseDistance = 5.5
	self._elapsed = 0
	self._activeWrapDef = nil
	self._wrapInverted = false
	self._animatedParts = {}
	self._modelWrapper = nil
	self._has3DModel = false

	self:_buildUI()
	self:_bindEvents()

	return self
end

function Preview:_buildUI()
	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "RushSkinPreviewCard"
	rootFrame.Size = UDim2.new(1, 0, 1, 0)
	rootFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	rootFrame.BorderSizePixel = 0
	rootFrame.ClipsDescendants = true
	rootFrame.Parent = self._container
	self._rootFrame = rootFrame

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = rootFrame

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.fromRGB(122, 92, 255)
	stroke.Transparency = 0.58
	stroke.Parent = rootFrame
	self._stroke = stroke

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Rotation = 135
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 24, 42)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(14, 16, 24)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 22, 34)),
	})
	bgGrad.Parent = rootFrame
	self._bgGrad = bgGrad

	-- 3D ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "WeaponViewport"
	vp.Size = UDim2.new(1, 0, 1, 0)
	vp.BackgroundTransparency = 1
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(178, 186, 208)
	vp.LightColor = Color3.fromRGB(255, 250, 244)
	vp.LightDirection = Vector3.new(-0.7, -1.1, -0.8)
	vp.ZIndex = 2
	vp.Parent = rootFrame
	self._viewport = vp

	local worldModel = Instance.new("WorldModel")
	worldModel.Name = "PreviewWorld"
	worldModel.Parent = vp
	self._worldModel = worldModel

	local cam = Instance.new("Camera")
	cam.Name = "PreviewCamera"
	cam.FieldOfView = 36
	cam.Parent = vp
	vp.CurrentCamera = cam
	self._camera = cam

	-- Stylized Swatch Fallback Panel (shown gracefully when no 3D weapon model is cloneable)
	local fallback = Instance.new("Frame")
	fallback.Name = "SwatchFallback"
	fallback.Size = UDim2.new(1, -28, 1, -68)
	fallback.Position = UDim2.new(0, 14, 0, 34)
	fallback.BackgroundColor3 = Color3.fromRGB(32, 36, 52)
	fallback.BorderSizePixel = 0
	fallback.Visible = false
	fallback.ZIndex = 2
	fallback.Parent = rootFrame
	self._fallback = fallback

	local fbCorner = Instance.new("UICorner")
	fbCorner.CornerRadius = UDim.new(0, 8)
	fbCorner.Parent = fallback

	local fbStroke = Instance.new("UIStroke")
	fbStroke.Thickness = 1
	fbStroke.Color = Color3.fromRGB(255, 255, 255)
	fbStroke.Transparency = 0.78
	fbStroke.Parent = fallback

	local fbGrad = Instance.new("UIGradient")
	fbGrad.Rotation = 35
	fbGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(122, 84, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(48, 212, 255)),
	})
	fbGrad.Parent = fallback
	self._fallbackGradient = fbGrad

	local fbCenterTitle = Instance.new("TextLabel")
	fbCenterTitle.Name = "SwatchTitle"
	fbCenterTitle.Size = UDim2.new(1, -24, 0, 28)
	fbCenterTitle.Position = UDim2.new(0, 12, 0.5, -22)
	fbCenterTitle.BackgroundTransparency = 1
	fbCenterTitle.Font = Enum.Font.GothamBold
	fbCenterTitle.TextSize = 18
	fbCenterTitle.TextColor3 = Color3.fromRGB(246, 248, 255)
	fbCenterTitle.TextStrokeTransparency = 0.65
	fbCenterTitle.Text = "Studio Wrap Preview"
	fbCenterTitle.ZIndex = 3
	fbCenterTitle.Parent = fallback
	self._fallbackTitle = fbCenterTitle

	local fbCenterSub = Instance.new("TextLabel")
	fbCenterSub.Name = "SwatchSub"
	fbCenterSub.Size = UDim2.new(1, -24, 0, 18)
	fbCenterSub.Position = UDim2.new(0, 12, 0.5, 6)
	fbCenterSub.BackgroundTransparency = 1
	fbCenterSub.Font = Enum.Font.GothamMedium
	fbCenterSub.TextSize = 12
	fbCenterSub.TextColor3 = Color3.fromRGB(224, 232, 248)
	fbCenterSub.TextStrokeTransparency = 0.72
	fbCenterSub.Text = "Equip a weapon to preview live 3D geometry"
	fbCenterSub.ZIndex = 3
	fbCenterSub.Parent = fallback
	self._fallbackSub = fbCenterSub

	-- Top overlay badges
	local topLeftBadge = Instance.new("TextLabel")
	topLeftBadge.Name = "ModeBadge"
	topLeftBadge.AutomaticSize = Enum.AutomaticSize.X
	topLeftBadge.Size = UDim2.new(0, 0, 0, 20)
	topLeftBadge.Position = UDim2.new(0, 10, 0, 8)
	topLeftBadge.BackgroundColor3 = Color3.fromRGB(24, 28, 42)
	topLeftBadge.BackgroundTransparency = 0.18
	topLeftBadge.Font = Enum.Font.GothamBold
	topLeftBadge.TextSize = 10
	topLeftBadge.TextColor3 = Color3.fromRGB(196, 206, 232)
	topLeftBadge.Text = "LIVE 3D PREVIEW"
	topLeftBadge.ZIndex = 5
	topLeftBadge.Parent = rootFrame
	self._modeBadge = topLeftBadge

	local tlPad = Instance.new("UIPadding")
	tlPad.PaddingLeft = UDim.new(0, 8)
	tlPad.PaddingRight = UDim.new(0, 8)
	tlPad.Parent = topLeftBadge
	local tlCorner = Instance.new("UICorner")
	tlCorner.CornerRadius = UDim.new(1, 0)
	tlCorner.Parent = topLeftBadge

	local topRightBadge = Instance.new("TextLabel")
	topRightBadge.Name = "ClientOnlyPill"
	topRightBadge.AutomaticSize = Enum.AutomaticSize.X
	topRightBadge.Size = UDim2.new(0, 0, 0, 20)
	topRightBadge.AnchorPoint = Vector2.new(1, 0)
	topRightBadge.Position = UDim2.new(1, -10, 0, 8)
	topRightBadge.BackgroundColor3 = Color3.fromRGB(36, 98, 72)
	topRightBadge.BackgroundTransparency = 0.2
	topRightBadge.Font = Enum.Font.GothamBold
	topRightBadge.TextSize = 10
	topRightBadge.TextColor3 = Color3.fromRGB(142, 255, 202)
	topRightBadge.Text = "CLIENT ONLY"
	topRightBadge.ZIndex = 5
	topRightBadge.Parent = rootFrame

	local trPad = Instance.new("UIPadding")
	trPad.PaddingLeft = UDim.new(0, 8)
	trPad.PaddingRight = UDim.new(0, 8)
	trPad.Parent = topRightBadge
	local trCorner = Instance.new("UICorner")
	trCorner.CornerRadius = UDim.new(1, 0)
	trCorner.Parent = topRightBadge
	local trStroke = Instance.new("UIStroke")
	trStroke.Color = Color3.fromRGB(78, 224, 152)
	trStroke.Transparency = 0.55
	trStroke.Thickness = 1
	trStroke.Parent = topRightBadge

	-- Bottom info bar
	local infoBar = Instance.new("Frame")
	infoBar.Name = "InfoBar"
	infoBar.Size = UDim2.new(1, 0, 0, 34)
	infoBar.AnchorPoint = Vector2.new(0, 1)
	infoBar.Position = UDim2.new(0, 0, 1, 0)
	infoBar.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
	infoBar.BackgroundTransparency = 0.28
	infoBar.BorderSizePixel = 0
	infoBar.ZIndex = 5
	infoBar.Parent = rootFrame

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "WeaponTitle"
	titleLabel.Size = UDim2.new(0.66, -12, 1, 0)
	titleLabel.Position = UDim2.new(0, 12, 0, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextSize = 12
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	titleLabel.TextColor3 = Color3.fromRGB(238, 242, 252)
	titleLabel.Text = "Select a Weapon & Wrap"
	titleLabel.ZIndex = 6
	titleLabel.Parent = infoBar
	self._titleLabel = titleLabel

	local hintLabel = Instance.new("TextLabel")
	hintLabel.Name = "HintLabel"
	hintLabel.Size = UDim2.new(0.34, -12, 1, 0)
	hintLabel.AnchorPoint = Vector2.new(1, 0)
	hintLabel.Position = UDim2.new(1, -12, 0, 0)
	hintLabel.BackgroundTransparency = 1
	hintLabel.Font = Enum.Font.Gotham
	hintLabel.TextSize = 10
	hintLabel.TextXAlignment = Enum.TextXAlignment.Right
	hintLabel.TextColor3 = Color3.fromRGB(154, 164, 188)
	hintLabel.Text = "Drag to orbit"
	hintLabel.ZIndex = 6
	hintLabel.Parent = infoBar
	self._hintLabel = hintLabel
end

function Preview:_bindEvents()
	-- Drag to rotate & wheel to zoom
	table.insert(self._connections, self._viewport.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			self._dragging = true
			self._lastMousePos = input.Position
		end
	end))

	table.insert(self._connections, self._viewport.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			local delta = input.Position.Z
			self._zoom = math.clamp(self._zoom - delta * 0.12, 0.55, 1.9)
		end
	end))

	table.insert(self._connections, UserInputService.InputChanged:Connect(function(input)
		if self._dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			if self._lastMousePos then
				local delta = input.Position - self._lastMousePos
				self._yaw -= delta.X * 0.012
				self._pitch = math.clamp(self._pitch + delta.Y * 0.01, math.rad(-48), math.rad(48))
			end
			self._lastMousePos = input.Position
		end
	end))

	table.insert(self._connections, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			self._dragging = false
			self._lastMousePos = nil
		end
	end))

	-- Lightweight RenderStepped loop (completely idle when hidden)
	table.insert(self._connections, RunService.RenderStepped:Connect(function(dt)
		if self._destroyed or not self._rootFrame or not self._rootFrame.Parent then
			return
		end
		if not isGuiVisible(self._rootFrame) then
			return
		end

		self._elapsed += dt

		if self._has3DModel then
			if not self._dragging then
				self._yaw += dt * 0.55
			end
			self:_updateCamera()

			-- Live animated wrap preview on 3D geometry (supports 3-zone WrapGroup + WrapInverted)
			local wrapDef = self._activeWrapDef
			if wrapDef and wrapDef.animated and #self._animatedParts > 0 then
				for idx, entry in ipairs(self._animatedParts) do
					local part = (type(entry) == "table") and entry.part or entry
					local group = (type(entry) == "table") and entry.group or 1
					if part and part.Parent then
						local col, refl = Wraps.EvaluateGroup(wrapDef, self._elapsed, idx, group, self._wrapInverted)
						part.Color = col
						part.Reflectance = refl
					end
				end
			end
		else
			-- Live animated swatch gradient fallback
			local wrapDef = self._activeWrapDef
			if wrapDef and wrapDef.animated and self._fallbackGradient then
				local c1 = Wraps.Evaluate(wrapDef, self._elapsed, 1)
				local c2 = Wraps.Evaluate(wrapDef, self._elapsed, 4)
				self._fallbackGradient.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, c1),
					ColorSequenceKeypoint.new(1, c2),
				})
				self._fallbackGradient.Rotation = (35 + self._elapsed * 22) % 360
			end
		end
	end))
end

function Preview:_updateCamera()
	if not self._camera then
		return
	end
	local dist = self._baseDistance * self._zoom
	local rot = CFrame.Angles(0, self._yaw, 0) * CFrame.Angles(self._pitch, 0, 0)
	local camPos = rot:PointToWorldSpace(Vector3.new(0, 0, dist))
	self._camera.CFrame = CFrame.lookAt(camPos, Vector3.new(0, 0, 0))
end

function Preview:_clearModel()
	self._animatedParts = {}
	self._has3DModel = false
	if self._modelWrapper then
		if type(self._beforeClearModel) == "function" then
			pcall(self._beforeClearModel, self._modelWrapper)
			for _, child in ipairs(self._modelWrapper:GetChildren()) do
				pcall(self._beforeClearModel, child)
			end
		end
		pcall(function()
			self._modelWrapper:Destroy()
		end)
		self._modelWrapper = nil
	end
end

function Preview:_showFallback(weaponName, skinName, wrapDef)
	self:_clearModel()
	self._viewport.Visible = false
	self._fallback.Visible = true
	self._modeBadge.Text = "LIVE SWATCH PREVIEW"
	self._hintLabel.Text = "Material & Finish"

	local primary = (wrapDef and wrapDef.color) or Color3.fromRGB(78, 86, 118)
	local secondary = (wrapDef and wrapDef.secondaryColor) or primary:Lerp(Color3.fromRGB(20, 24, 38), 0.55)
	self._fallbackGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, primary),
		ColorSequenceKeypoint.new(1, secondary),
	})

	local displayWrap = (wrapDef and wrapDef.name) or "Default Finish"
	local displayMat = (wrapDef and wrapDef.material) or "Original"
	self._fallbackTitle.Text = displayWrap
	self._fallbackSub.Text = string.format("%s • %s • Material: %s", weaponName or "Weapon", skinName or "Default Skin", tostring(displayMat))
end

function Preview:SetTarget(weaponDef, skinDef, wrapDef, fallbackLiveInstance, opts)
	if self._destroyed then
		return
	end

	opts = opts or {}
	self._activeWrapDef = wrapDef
	self._wrapInverted = opts.wrapInverted == true

	local weaponName = (weaponDef and weaponDef.name) or "Current Weapon"
	local skinName = (skinDef and skinDef.name) or "Original Skin"
	local wrapName = (wrapDef and wrapDef.name) or "No Wrap"
	if wrapDef and self._wrapInverted then
		wrapName = wrapName .. " (Inverted)"
	end
	if opts.charmDef and opts.charmDef.name then
		self._titleLabel.Text = string.format("%s  •  %s  •  %s  •  %s", weaponName, skinName, wrapName, opts.charmDef.name)
	else
		self._titleLabel.Text = string.format("%s  •  %s  •  %s", weaponName, skinName, wrapName)
	end

	-- Pick best 3D geometry template
	local template = nil
	if skinDef and skinDef.modelTemplate then
		template = skinDef.modelTemplate
	elseif weaponDef and weaponDef.modelTemplate then
		template = weaponDef.modelTemplate
	elseif fallbackLiveInstance then
		template = fallbackLiveInstance
	end

	self:_clearModel()

	local clone = safeCloneTemplate(template)
	if not clone then
		self:_showFallback(weaponName, skinName, wrapDef)
		return
	end

	-- Wrap inside a clean container Model
	local wrapper = Instance.new("Model")
	wrapper.Name = "PreviewWeapon"

	-- Sanitize clone: remove scripts, joints, arms, sounds, particles, rigs
	-- (Removing joints prevents assembly double-offsetting when centering anchored preview parts)
	local toDestroy = {}
	for _, desc in ipairs(clone:GetDescendants()) do
		if desc:IsA("JointInstance") or desc:IsA("WeldConstraint") or isArmOrRigJunk(desc) then
			table.insert(toDestroy, desc)
		end
	end
	for _, inst in ipairs(toDestroy) do
		pcall(function()
			inst:Destroy()
		end)
	end

	-- Move parts into wrapper (if clone is Folder/Tool/Model/BasePart)
	clone.Parent = wrapper

	local allParts = {}
	for _, desc in ipairs(wrapper:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			pcall(function()
				desc.CanQuery = false
				desc.CanTouch = false
				desc.LocalTransparencyModifier = 0
			end)
			table.insert(allParts, desc)
		end
	end

	local center, size, visibleCount = collectBoundingBox(wrapper)
	if visibleCount == 0 or size.Magnitude < 0.05 then
		pcall(function()
			wrapper:Destroy()
		end)
		self:_showFallback(weaponName, skinName, wrapDef)
		return
	end

	-- Center all parts cleanly around origin (0, 0, 0)
	local offset = -center
	for _, part in ipairs(allParts) do
		part.CFrame = part.CFrame + offset
	end

	-- Orient long axis horizontally along X for a clean side-profile showcase
	if size.Z > size.X and size.Z > size.Y then
		local rotY90 = CFrame.Angles(0, math.rad(90), 0)
		for _, part in ipairs(allParts) do
			part.CFrame = rotY90 * part.CFrame
		end
		size = Vector3.new(size.Z, size.Y, size.X)
	end

	wrapper.Parent = self._worldModel
	self._modelWrapper = wrapper

	-- Apply skin + wrap (+ optional charm) visuals using Applier's preview helper
	local affectedParts = nil
	if type(self._applyVisuals) == "function" then
		local ok, parts = pcall(self._applyVisuals, wrapper, skinDef, wrapDef, opts)
		if ok and type(parts) == "table" then
			affectedParts = parts
		end
	end

	self._animatedParts = affectedParts or {}

	-- Frame camera tightly to bounding box
	local radius = math.max(size.Magnitude * 0.5, 0.4)
	local halfFov = math.rad(self._camera.FieldOfView * 0.5)
	self._baseDistance = (radius / math.sin(halfFov)) * 1.12
	self._has3DModel = true
	self._viewport.Visible = true
	self._fallback.Visible = false
	self._modeBadge.Text = "LIVE 3D PREVIEW"
	self._hintLabel.Text = "Drag to orbit • Scroll zoom"

	self:_updateCamera()
end

function Preview:SetTheme(theme)
	if self._destroyed or type(theme) ~= "table" then
		return
	end
	if self._stroke and typeof(theme.primary) == "Color3" then
		self._stroke.Color = theme.primary
	end
	if self._bgGrad and typeof(theme.primary) == "Color3" and typeof(theme.background) == "Color3" then
		local bg = theme.background
		local tint = bg:Lerp(theme.primary, 0.14)
		local sec = typeof(theme.secondary) == "Color3" and bg:Lerp(theme.secondary, 0.1) or bg
		self._bgGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, tint),
			ColorSequenceKeypoint.new(0.55, bg),
			ColorSequenceKeypoint.new(1, sec),
		})
	end
end

function Preview:Destroy()
	self._destroyed = true
	for _, conn in ipairs(self._connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(self._connections)
	self:_clearModel()
	if self._rootFrame then
		pcall(function()
			self._rootFrame:Destroy()
		end)
		self._rootFrame = nil
	end
end

return Preview
end

-- [RUSH MODULE: skins/rush_adapter]
__MODULES["skins/rush_adapter"] = function(...)
-- Rush Client-Only Skin & Wrap Changer
-- Module: skins/rush_adapter.luau
-- Native strictly client-only integration for RUSH [PlaceId 89677538378128].
-- Reads ReplicatedStorage.Configs.* & Modules.* read-only via pcall(require) and drives
-- local-only LocalPlayer attributes + ViewmodelController hot-swap.
-- STRICTLY CLIENT-ONLY: ZERO RemoteEvents, ZERO RemoteFunctions, ZERO server writes.

local requireModule = _G.__RUSH_REQUIRE

local MaterialService = game:GetService("MaterialService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Wraps = requireModule("skins/wraps")

local RushAdapter = {}

local NIL_SENTINEL = newproxy(false)

-- Executor identity/capability guard:
-- On Potassium, invoking any game-compiled Luau function strips the calling thread's Plugin
-- capability bitmask even though getthreadidentity() still reads 8. Restoring setthreadidentity(execId)
-- immediately after every game-module require/call/attribute-signal keeps UI/CoreGui access intact.
local _getIdentity = (type(getthreadidentity) == "function" and getthreadidentity)
	or (type(getidentity) == "function" and getidentity)
	or (syn and type(syn.get_thread_identity) == "function" and syn.get_thread_identity)
	or nil
local _setIdentity = (type(setthreadidentity) == "function" and setthreadidentity)
	or (type(setidentity) == "function" and setidentity)
	or (syn and type(syn.set_thread_identity) == "function" and syn.set_thread_identity)
	or nil

local EXEC_IDENTITY = 8
if _getIdentity then
	local okId, curId = pcall(_getIdentity)
	if okId and type(curId) == "number" and curId >= 2 then
		EXEC_IDENTITY = curId
	end
end

local function restoreIdentity()
	if _setIdentity then
		pcall(_setIdentity, EXEC_IDENTITY)
	end
end

local function safeGameCall(fn, ...)
	if type(fn) ~= "function" then
		return false, "not a function"
	end
	local res = table.pack(pcall(fn, ...))
	restoreIdentity()
	return table.unpack(res, 1, res.n)
end

RushAdapter.RestoreIdentity = restoreIdentity
RushAdapter.SafeGameCall = safeGameCall

RushAdapter._initialized = false
RushAdapter._available = false
RushAdapter._mods = {}
RushAdapter._folders = {}
RushAdapter._originalAttrs = {}      -- [attrName] = origValue or NIL_SENTINEL
RushAdapter._materialVariants = {}   -- array of { name = string, baseMaterial = Enum.Material }
RushAdapter._materialVariantByName = {}
RushAdapter._weaponKeys = {}
RushAdapter._viewmodelGunToKey = {}  -- [viewmodelGunName] -> weaponKey
RushAdapter._charms = {}             -- array of CharmDef
RushAdapter._charmsById = {}         -- [charmId] -> CharmDef

local EXCLUDED_RUSH_PARTS = {
	"camerabone", "campart", "humanoidrootpart",
	"rightupperarm", "leftupperarm", "sleever", "sleevel",
	"aimpart", "muzzle", "glass", "ads", "ads neon",
	"scope", "reticle", "lens", "crosshair", "aura",
}

local function safeRequire(inst)
	if not inst or not inst:IsA("ModuleScript") then
		return nil
	end
	local ok, res = safeGameCall(require, inst)
	if ok then
		return res
	end
	return nil
end

local function isNonEmptyString(v)
	return type(v) == "string" and v ~= ""
end

local function extractIconString(tbl)
	if type(tbl) ~= "table" then
		return ""
	end
	if isNonEmptyString(tbl.Icon) then
		return tbl.Icon
	end
	if isNonEmptyString(tbl.ShowIcon) then
		return tbl.ShowIcon
	end
	if isNonEmptyString(tbl.Image) then
		return tbl.Image
	end
	return ""
end

local function extractDisplayName(tbl, fallback)
	if type(tbl) == "table" then
		if isNonEmptyString(tbl.Name) then
			return tbl.Name
		end
		if isNonEmptyString(tbl.DisplayName) then
			return tbl.DisplayName
		end
		if type(tbl.Display) == "table" and isNonEmptyString(tbl.Display.Name) then
			return tbl.Display.Name
		end
	end
	return fallback
end

function RushAdapter.Init()
	if RushAdapter._initialized then
		return RushAdapter._available
	end
	RushAdapter._initialized = true

	local configs = ReplicatedStorage:FindFirstChild("Configs")
	local modules = ReplicatedStorage:FindFirstChild("Modules")
	if not configs or not modules then
		RushAdapter._available = false
		return false
	end

	local weaponConfigs = safeRequire(configs:FindFirstChild("WeaponConfigs"))
	local skinDefs = safeRequire(configs:FindFirstChild("SkinDefinitions"))
	local wrapDefs = safeRequire(configs:FindFirstChild("WrapDefinitions"))
	if not weaponConfigs and not skinDefs and not wrapDefs then
		RushAdapter._available = false
		return false
	end

	local cosmetics = modules:FindFirstChild("Cosmetics")
	local vmFolder = modules:FindFirstChild("Viewmodel")

	RushAdapter._mods = {
		WeaponConfigs = weaponConfigs,
		SkinDefinitions = skinDefs,
		WrapDefinitions = wrapDefs,
		CharmDefinitions = safeRequire(configs:FindFirstChild("CharmDefinitions")),
		Rarities = safeRequire(configs:FindFirstChild("Rarities")),
		WrapApplier = cosmetics and safeRequire(cosmetics:FindFirstChild("WrapApplier")) or nil,
		ArmSkin = cosmetics and safeRequire(cosmetics:FindFirstChild("ArmSkin")) or nil,
		GunCharm = cosmetics and safeRequire(cosmetics:FindFirstChild("GunCharm")) or nil,
		ViewmodelController = vmFolder and safeRequire(vmFolder:FindFirstChild("ViewmodelController")) or nil,
		WeaponTemplate = vmFolder and safeRequire(vmFolder:FindFirstChild("WeaponTemplate")) or nil,
		Loadout = safeRequire(modules:FindFirstChild("Loadout")),
	}

	RushAdapter._folders = {
		Weapons = ReplicatedStorage:FindFirstChild("Weapons"),
		ViewmodelWeapons = ReplicatedStorage:FindFirstChild("ViewmodelWeapons"),
		WeaponSkins = ReplicatedStorage:FindFirstChild("WeaponSkins"),
		Charms = ReplicatedStorage:FindFirstChild("Charms"),
		Bindables = ReplicatedStorage:FindFirstChild("Bindables"),
	}

	-- Discover real MaterialService MaterialVariants (Rush Diamond, Rush Gold, Rush Carbon, etc.)
	table.clear(RushAdapter._materialVariants)
	table.clear(RushAdapter._materialVariantByName)
	pcall(function()
		for _, desc in ipairs(MaterialService:GetDescendants()) do
			if desc:IsA("MaterialVariant") and not RushAdapter._materialVariantByName[desc.Name] then
				local entry = {
					name = desc.Name,
					baseMaterial = desc.BaseMaterial,
				}
				RushAdapter._materialVariantByName[desc.Name] = entry
				table.insert(RushAdapter._materialVariants, entry)
			end
		end
	end)
	table.sort(RushAdapter._materialVariants, function(a, b)
		return string.lower(a.name) < string.lower(b.name)
	end)

	RushAdapter._available = true
	restoreIdentity()
	return true
end

function RushAdapter.IsAvailable()
	if not RushAdapter._initialized then
		RushAdapter.Init()
	end
	return RushAdapter._available
end

function RushAdapter.GetMaterialVariants()
	return RushAdapter._materialVariants
end

function RushAdapter.ResolveMaterialVariant(variantName)
	if not isNonEmptyString(variantName) or variantName == "None" then
		return nil
	end
	return RushAdapter._materialVariantByName[variantName]
end

function RushAdapter.GetRarityColor(rarity)
	local rarities = RushAdapter._mods.Rarities
	if rarities and type(rarities.color) == "function" and rarity then
		local ok, col = safeGameCall(rarities.color, rarity)
		if ok and typeof(col) == "Color3" then
			return col
		end
	end
	return Wraps.GetRarityColor(rarity)
end

-- Snapshots a LocalPlayer attribute BEFORE Rush ever touches it (idempotent).
function RushAdapter._snapshotAttr(attrName)
	if RushAdapter._originalAttrs[attrName] ~= nil then
		return
	end
	local lp = Players.LocalPlayer
	if not lp then
		return
	end
	local val = lp:GetAttribute(attrName)
	if val == nil then
		RushAdapter._originalAttrs[attrName] = NIL_SENTINEL
	else
		RushAdapter._originalAttrs[attrName] = val
	end
end

function RushAdapter._setLocalAttr(attrName, value)
	local lp = Players.LocalPlayer
	if not lp then
		return
	end
	RushAdapter._snapshotAttr(attrName)
	pcall(function()
		lp:SetAttribute(attrName, value)
	end)
	restoreIdentity()
end

function RushAdapter._restoreAttr(attrName)
	local lp = Players.LocalPlayer
	local orig = RushAdapter._originalAttrs[attrName]
	if not lp or orig == nil then
		return
	end
	pcall(function()
		if orig == NIL_SENTINEL then
			lp:SetAttribute(attrName, nil)
		else
			lp:SetAttribute(attrName, orig)
		end
	end)
	restoreIdentity()
	RushAdapter._originalAttrs[attrName] = nil
end

function RushAdapter._getAttrName(kind, weaponKey)
	local mods = RushAdapter._mods
	if kind == "skin" then
		if mods.SkinDefinitions and type(mods.SkinDefinitions.equippedAttr) == "function" then
			local ok, name = safeGameCall(mods.SkinDefinitions.equippedAttr, weaponKey)
			if ok and isNonEmptyString(name) then
				return name
			end
		end
		return "SkinEquipped_" .. weaponKey
	elseif kind == "wrap" then
		if mods.WrapDefinitions and type(mods.WrapDefinitions.equippedAttr) == "function" then
			local ok, name = safeGameCall(mods.WrapDefinitions.equippedAttr, weaponKey)
			if ok and isNonEmptyString(name) then
				return name
			end
		end
		return "WrapEquipped_" .. weaponKey
	elseif kind == "invert" then
		if mods.WrapDefinitions and type(mods.WrapDefinitions.invertedAttr) == "function" then
			local ok, name = safeGameCall(mods.WrapDefinitions.invertedAttr, weaponKey)
			if ok and isNonEmptyString(name) then
				return name
			end
		end
		return "WrapInverted_" .. weaponKey
	elseif kind == "charm" then
		if mods.CharmDefinitions and type(mods.CharmDefinitions.equippedAttr) == "function" then
			local ok, name = safeGameCall(mods.CharmDefinitions.equippedAttr, weaponKey)
			if ok and isNonEmptyString(name) then
				return name
			end
		end
		return "CharmEquipped_" .. weaponKey
	end
	return nil
end

-- Snapshots all 4 cosmetic attributes for every weapon key upfront
function RushAdapter.SnapshotAllOriginalAttributes()
	for _, weaponKey in ipairs(RushAdapter._weaponKeys) do
		RushAdapter._snapshotAttr(RushAdapter._getAttrName("skin", weaponKey))
		RushAdapter._snapshotAttr(RushAdapter._getAttrName("wrap", weaponKey))
		RushAdapter._snapshotAttr(RushAdapter._getAttrName("invert", weaponKey))
		RushAdapter._snapshotAttr(RushAdapter._getAttrName("charm", weaponKey))
	end
end

function RushAdapter.Scan(Catalog)
	if not RushAdapter.Init() then
		return false
	end

	local mods = RushAdapter._mods
	local folders = RushAdapter._folders

	-- Sync RUSH's 7 official rarity colors into Wraps.RARITY_COLORS
	if mods.Rarities and type(mods.Rarities.ORDER) == "table" then
		for _, rName in ipairs(mods.Rarities.ORDER) do
			local col = RushAdapter.GetRarityColor(rName)
			if col then
				Wraps.RARITY_COLORS[rName] = col
			end
		end
	end

	-- 1. Map weapon categories from ReplicatedStorage.Weapons/{Primary,Secondary,Melee,Utility}
	local categoryByKey = {}
	local orderedKeys = {}
	local seenKey = {}

	if folders.Weapons then
		local catOrder = { "Primary", "Secondary", "Melee", "Utility" }
		for _, catName in ipairs(catOrder) do
			local catFolder = folders.Weapons:FindFirstChild(catName)
			if catFolder then
				for _, child in ipairs(catFolder:GetChildren()) do
					categoryByKey[child.Name] = catName
					if not seenKey[child.Name] then
						seenKey[child.Name] = true
						table.insert(orderedKeys, child.Name)
					end
				end
			end
		end
	end

	if type(mods.WeaponConfigs) == "table" then
		for weaponKey, cfg in pairs(mods.WeaponConfigs) do
			if type(weaponKey) == "string" and not seenKey[weaponKey] and type(cfg) == "table" then
				local isRealWeapon = (cfg.Display ~= nil)
					or (cfg.ViewmodelGun ~= nil)
					or (folders.WeaponSkins and folders.WeaponSkins:FindFirstChild(weaponKey) ~= nil)
				if isRealWeapon then
					seenKey[weaponKey] = true
					table.insert(orderedKeys, weaponKey)
				end
			end
		end
	end

	table.clear(RushAdapter._weaponKeys)
	table.clear(RushAdapter._viewmodelGunToKey)

	-- 2. Register all 20 RUSH Weapons (preserving exact PascalCase keys like "AssaultRifle", "Granade")
	for _, weaponKey in ipairs(orderedKeys) do
		local cfg = type(mods.WeaponConfigs) == "table" and mods.WeaponConfigs[weaponKey] or nil
		local displayName = extractDisplayName(cfg, weaponKey)
		local vmGunName = (type(cfg) == "table" and isNonEmptyString(cfg.ViewmodelGun)) and cfg.ViewmodelGun or weaponKey

		local modelTemplate = nil
		if mods.WeaponTemplate and type(mods.WeaponTemplate.of) == "function" then
			local ok, tmpl = safeGameCall(mods.WeaponTemplate.of, weaponKey, nil)
			if ok and tmpl then
				modelTemplate = tmpl
			end
		end
		if not modelTemplate and folders.ViewmodelWeapons then
			modelTemplate = folders.ViewmodelWeapons:FindFirstChild(vmGunName)
				or folders.ViewmodelWeapons:FindFirstChild(weaponKey)
		end

		table.insert(RushAdapter._weaponKeys, weaponKey)
		RushAdapter._viewmodelGunToKey[vmGunName] = weaponKey
		RushAdapter._viewmodelGunToKey[weaponKey] = weaponKey

		Catalog.RegisterWeapon({
			id = weaponKey,
			name = displayName,
			category = categoryByKey[weaponKey] or "Weapon",
			modelTemplate = modelTemplate,
			meta = {
				isRushWeapon = true,
				weaponKey = weaponKey,
				viewmodelGun = vmGunName,
				isFists = (weaponKey == "Fists"),
			},
		})
	end

	RushAdapter.SnapshotAllOriginalAttributes()

	-- 3. Register all 79 real RUSH Skins (Configs.SkinDefinitions.Skins + WeaponSkins folder)
	local skinsTable = mods.SkinDefinitions and mods.SkinDefinitions.Skins
	if type(skinsTable) == "table" then
		for weaponKey, weaponSkins in pairs(skinsTable) do
			if type(weaponSkins) == "table" then
				local wEntry = Catalog.GetWeaponById(weaponKey)
				local wDisplay = (wEntry and wEntry.name) or weaponKey
				for skinKey, skinCfg in pairs(weaponSkins) do
					if type(skinKey) == "string" then
						local skinModel = nil
						if mods.WeaponTemplate and type(mods.WeaponTemplate.skinModel) == "function" then
							local ok, m = safeGameCall(mods.WeaponTemplate.skinModel, weaponKey, skinKey)
							if ok and m then
								skinModel = m
							end
						end
						if not skinModel and folders.WeaponSkins then
							local wf = folders.WeaponSkins:FindFirstChild(weaponKey)
							if wf then
								skinModel = wf:FindFirstChild(skinKey)
							end
						end

						local rarity = (type(skinCfg) == "table" and isNonEmptyString(skinCfg.Rarity)) and skinCfg.Rarity or "Rare"
						local rCol = RushAdapter.GetRarityColor(rarity)
						local displayName = extractDisplayName(skinCfg, skinKey)
						local icon = extractIconString(skinCfg)

						Catalog.RegisterGameSkin({
							id = "rush_skin:" .. weaponKey .. ":" .. skinKey,
							weaponId = weaponKey,
							preserveIds = true,
							name = displayName,
							subtitle = string.format("%s • %s", wDisplay, rarity),
							category = rarity,
							rarity = rarity,
							rarityColor = rCol,
							previewImage = icon,
							modelTemplate = skinModel,
							meta = {
								isRushSkin = true,
								weaponKey = weaponKey,
								skinKey = skinKey,
							},
						})
					end
				end
			end
		end
	end

	-- 4. Register all 51 real RUSH Wraps (Configs.WrapDefinitions.WrapKeys)
	local wrapKeys = mods.WrapDefinitions and mods.WrapDefinitions.WrapKeys
	if type(wrapKeys) == "table" then
		for wrapKey, wrapCfg in pairs(wrapKeys) do
			if type(wrapKey) == "string" and wrapKey ~= "Default" and wrapKey ~= "Random" and type(wrapCfg) == "table" then
				local groups = wrapCfg.Groups
				local g1 = type(groups) == "table" and groups[1] or nil
				local g2 = type(groups) == "table" and groups[2] or nil
				local g3 = type(groups) == "table" and groups[3] or nil

				local pCol = (type(g1) == "table" and typeof(g1.Color) == "Color3" and g1.Color)
					or (type(g1) == "table" and typeof(g1.EffectColor) == "Color3" and g1.EffectColor)
					or Color3.fromRGB(132, 146, 178)
				local sCol = (type(g2) == "table" and typeof(g2.Color) == "Color3" and g2.Color)
					or (type(g3) == "table" and typeof(g3.Color) == "Color3" and g3.Color)
					or (type(g1) == "table" and typeof(g1.EffectColor) == "Color3" and g1.EffectColor)
					or pCol:Lerp(Color3.fromRGB(18, 22, 34), 0.45)

				local isAnim = (type(g1) == "table" and (g1.Motion ~= nil or g1.Over ~= nil))
					or (type(g2) == "table" and (g2.Motion ~= nil or g2.Over ~= nil))
					or (type(g3) == "table" and (g3.Motion ~= nil or g3.Over ~= nil))

				local rarity = isNonEmptyString(wrapCfg.Rarity) and wrapCfg.Rarity or "Rare"
				local rCol = RushAdapter.GetRarityColor(rarity)
				local displayName = extractDisplayName(wrapCfg, wrapKey)
				local icon = extractIconString(wrapCfg)

				Catalog.RegisterGameWrap({
					id = "rush_wrap:" .. wrapKey,
					name = displayName,
					subtitle = (isAnim and "RUSH Animated • " or "RUSH Wrap • ") .. rarity,
					category = "Game Wrap",
					rarity = rarity,
					rarityColor = rCol,
					color = pCol,
					secondaryColor = sCol,
					animated = isAnim == true,
					previewImage = icon,
					meta = {
						isRushWrap = true,
						wrapKey = wrapKey,
					},
				})
			end
		end
	end

	-- 5. Register all 30 real RUSH 3D Charms (Configs.CharmDefinitions.CharmKeys + Charms folder)
	table.clear(RushAdapter._charms)
	table.clear(RushAdapter._charmsById)

	local charmKeys = mods.CharmDefinitions and mods.CharmDefinitions.CharmKeys
	if type(charmKeys) == "table" then
		for charmKey, charmCfg in pairs(charmKeys) do
			if type(charmKey) == "string" and not string.find(charmKey, "^_") then
				local model = folders.Charms and folders.Charms:FindFirstChild(charmKey) or nil
				local rarity = (type(charmCfg) == "table" and isNonEmptyString(charmCfg.Rarity)) and charmCfg.Rarity or "Rare"
				local rCol = RushAdapter.GetRarityColor(rarity)
				local displayName = extractDisplayName(charmCfg, charmKey)
				local icon = extractIconString(charmCfg)
				local col, sec = Catalog.ExtractVisualSample(model)

				local entry = {
					id = "rush_charm:" .. charmKey,
					charmKey = charmKey,
					name = displayName,
					subtitle = "3D Charm • " .. rarity,
					category = rarity,
					rarity = rarity,
					rarityColor = rCol,
					previewColor = col,
					previewSecondary = sec,
					previewImage = icon,
					modelTemplate = model,
				}
				RushAdapter._charmsById[entry.id] = entry
				table.insert(RushAdapter._charms, entry)
			end
		end
	end

	table.sort(RushAdapter._charms, function(a, b)
		return string.lower(a.name) < string.lower(b.name)
	end)

	restoreIdentity()
	return true
end

function RushAdapter.GetCharms()
	return RushAdapter._charms
end

function RushAdapter.GetCharmById(charmId)
	return charmId and RushAdapter._charmsById[charmId] or nil
end

function RushAdapter.DetectEquipped(Catalog)
	local mods = RushAdapter._mods
	local weaponKey = nil
	local liveGun = nil

	if mods.ViewmodelController then
		if type(mods.ViewmodelController.getActiveToolName) == "function" then
			local ok, name = safeGameCall(mods.ViewmodelController.getActiveToolName)
			if ok then
				weaponKey = name
			end
		end
		if type(mods.ViewmodelController.getActiveGun) == "function" then
			local ok, gun = safeGameCall(mods.ViewmodelController.getActiveGun)
			if ok then
				liveGun = gun
			end
		end
	end

	if not weaponKey and mods.Loadout and type(mods.Loadout.equipped) == "function" then
		local ok, eq = safeGameCall(mods.Loadout.equipped, Players.LocalPlayer)
		if ok then
			weaponKey = eq
		end
	end

	if isNonEmptyString(weaponKey) then
		local entry = Catalog.GetWeaponById(weaponKey)
		return weaponKey, (entry and entry.name) or weaponKey, liveGun
	end

	return nil, nil, nil
end

function RushAdapter.IdentifyRoot(root, Catalog)
	if not root then
		return nil
	end
	-- Direct ViewmodelGun name match (e.g. "Sniper Default" -> "Sniper", "Assault Rifle" -> "AssaultRifle")
	local mapped = RushAdapter._viewmodelGunToKey[root.Name]
	if mapped then
		return mapped
	end
	-- Check ViewmodelController active weapon if root is active gun
	local mods = RushAdapter._mods
	if mods.ViewmodelController then
		local activeGun, activeName = nil, nil
		if type(mods.ViewmodelController.getActiveGun) == "function" then
			local okG, g = safeGameCall(mods.ViewmodelController.getActiveGun)
			if okG then activeGun = g end
		end
		if type(mods.ViewmodelController.getActiveToolName) == "function" then
			local okN, n = safeGameCall(mods.ViewmodelController.getActiveToolName)
			if okN then activeName = n end
		end
		if activeGun == root and isNonEmptyString(activeName) then
			return activeName
		end
	end
	return nil
end

function RushAdapter.GetLiveWeaponRoots()
	local roots = {}
	local mods = RushAdapter._mods

	if mods.ViewmodelController then
		local activeGun, activeKey, cb = nil, nil, nil
		if type(mods.ViewmodelController.getActiveGun) == "function" then
			local ok, g = safeGameCall(mods.ViewmodelController.getActiveGun)
			if ok then activeGun = g end
		end
		if type(mods.ViewmodelController.getActiveToolName) == "function" then
			local ok, k = safeGameCall(mods.ViewmodelController.getActiveToolName)
			if ok then activeKey = k end
		end
		if activeGun and activeGun.Parent then
			table.insert(roots, {
				root = activeGun,
				weaponId = activeKey,
			})
		end
		if type(mods.ViewmodelController.getCameraBone) == "function" then
			local ok, bone = safeGameCall(mods.ViewmodelController.getCameraBone)
			if ok then cb = bone end
		end
		if cb then
			for _, child in ipairs(cb:GetChildren()) do
				if child:IsA("Model") and child ~= activeGun then
					local wk = RushAdapter._viewmodelGunToKey[child.Name]
					if wk then
						table.insert(roots, {
							root = child,
							weaponId = wk,
						})
					end
				end
			end
		end
	end

	return roots
end

-- Strict RUSH part exclusion rules (docs/game_research.md §3.3 & §5.2):
-- Never paints Charms, CameraBone/CamPart/HRP, Arms/Sleeves, Sight/ADS/Glass lenses, or invisible authored parts.
function RushAdapter.IsWeaponVisualPart(part, root)
	if not part or not part:IsA("BasePart") then
		return false
	end
	if part:FindFirstAncestor("Charm") then
		return false
	end
	local okMeta, skipAttr = pcall(function()
		return part:GetAttribute("VMAuthoredTransparency") == 1
			or part:GetAttribute("ArmSkinPiece") == true
			or part:GetAttribute("__RushArmPart") == true
			or part:GetAttribute("__RushExcludeSkin") == true
	end)
	if okMeta and skipAttr then
		return false
	end
	if part.Transparency >= 0.99 then
		return false
	end

	local lower = string.lower(part.Name)
	for _, bad in ipairs(EXCLUDED_RUSH_PARTS) do
		if lower == bad or string.find(lower, bad, 1, true) then
			return false
		end
	end

	return true
end

-- Hot-swaps the active first-person viewmodel weapon model cleanly (100% client-only, zero remotes).
function RushAdapter.HotSwapIfActive(weaponKey)
	local mods = RushAdapter._mods
	if not mods.ViewmodelController or not isNonEmptyString(weaponKey) then
		return false
	end
	local rig = nil
	if type(mods.ViewmodelController.rigInView) == "function" then
		local okR, r = safeGameCall(mods.ViewmodelController.rigInView)
		if okR then rig = r end
	end
	local active = nil
	if type(mods.ViewmodelController.getActiveToolName) == "function" then
		local okA, a = safeGameCall(mods.ViewmodelController.getActiveToolName)
		if okA then active = a end
	end
	if rig and active == weaponKey and type(mods.ViewmodelController.setActiveGun) == "function" then
		local okSwap = safeGameCall(mods.ViewmodelController.setActiveGun, weaponKey)
		return okSwap == true
	end
	return false
end

-- Applies a native RUSH Skin (or restores to original if skinDef == nil) strictly via client LocalPlayer attribute.
function RushAdapter.ApplyNativeSkin(weaponKey, skinDef)
	if not RushAdapter.IsAvailable() or not isNonEmptyString(weaponKey) then
		return false
	end
	local attrName = RushAdapter._getAttrName("skin", weaponKey)
	if skinDef and skinDef.meta and skinDef.meta.isRushSkin and isNonEmptyString(skinDef.meta.skinKey) then
		RushAdapter._setLocalAttr(attrName, skinDef.meta.skinKey)
	else
		-- Revert to default (or nil)
		RushAdapter._setLocalAttr(attrName, nil)
	end
	RushAdapter.HotSwapIfActive(weaponKey)
	return true
end

-- Applies a native RUSH Charm (or clears it) strictly via client LocalPlayer attribute.
function RushAdapter.ApplyNativeCharm(weaponKey, charmDef)
	if not RushAdapter.IsAvailable() or not isNonEmptyString(weaponKey) then
		return false
	end
	local attrName = RushAdapter._getAttrName("charm", weaponKey)
	if charmDef and isNonEmptyString(charmDef.charmKey) then
		RushAdapter._setLocalAttr(attrName, charmDef.charmKey)
	else
		RushAdapter._setLocalAttr(attrName, nil)
	end
	RushAdapter.HotSwapIfActive(weaponKey)
	return true
end

-- Applies a native RUSH Wrap (51 game wraps + WrapInverted toggle) via client LocalPlayer attributes.
-- Returns true if handled natively by RUSH's WrapViewmodelClient; false if Rush's custom wrap engine should paint it.
function RushAdapter.ApplyNativeWrap(weaponKey, wrapDef, isInverted)
	if not RushAdapter.IsAvailable() or not isNonEmptyString(weaponKey) then
		return false
	end
	local wrapAttr = RushAdapter._getAttrName("wrap", weaponKey)
	local invAttr = RushAdapter._getAttrName("invert", weaponKey)

	if wrapDef and wrapDef.meta and wrapDef.meta.isRushWrap and isNonEmptyString(wrapDef.meta.wrapKey) then
		RushAdapter._setLocalAttr(wrapAttr, wrapDef.meta.wrapKey)
		RushAdapter._setLocalAttr(invAttr, isInverted == true)
		return true
	elseif wrapDef ~= nil then
		-- Custom or curated Rush wrap: set RUSH's WrapEquipped attribute to "Default" so
		-- WrapViewmodelClient does not overwrite our custom wrap with a native game wrap!
		RushAdapter._setLocalAttr(wrapAttr, "Default")
		RushAdapter._setLocalAttr(invAttr, false)
		return false
	else
		-- No wrap selected -> set Default
		RushAdapter._setLocalAttr(wrapAttr, "Default")
		RushAdapter._setLocalAttr(invAttr, false)
		return true
	end
end

-- Clears native WrapApplier state on a live or preview weapon model (safe before custom wrap or preview destroy).
function RushAdapter.ClearNativeWrapOnModel(model)
	local mods = RushAdapter._mods
	if model and mods.WrapApplier and type(mods.WrapApplier.Clear) == "function" then
		safeGameCall(mods.WrapApplier.Clear, model)
	end
end

-- Applies a native RUSH Wrap directly onto a 3D ViewportFrame preview clone!
function RushAdapter.ApplyNativeWrapToPreview(previewModel, wrapDef, isInverted)
	local mods = RushAdapter._mods
	if not previewModel or not wrapDef or not wrapDef.meta or not wrapDef.meta.isRushWrap then
		return false
	end
	if not mods.WrapApplier or type(mods.WrapApplier.Apply) ~= "function" then
		return false
	end
	local lookKey = wrapDef.meta.wrapKey
	if isInverted then
		lookKey = lookKey .. "!inv"
	end
	local ok = safeGameCall(mods.WrapApplier.Apply, previewModel, lookKey, true)
	return ok
end

-- Restores exact original LocalPlayer cosmetic attributes for one weapon.
function RushAdapter.RestoreWeaponAttributes(weaponKey)
	if not RushAdapter.IsAvailable() or not isNonEmptyString(weaponKey) then
		return
	end
	RushAdapter._restoreAttr(RushAdapter._getAttrName("skin", weaponKey))
	RushAdapter._restoreAttr(RushAdapter._getAttrName("wrap", weaponKey))
	RushAdapter._restoreAttr(RushAdapter._getAttrName("invert", weaponKey))
	RushAdapter._restoreAttr(RushAdapter._getAttrName("charm", weaponKey))
	RushAdapter.HotSwapIfActive(weaponKey)
end

-- Restores ALL snapshotted LocalPlayer cosmetic attributes back to their exact pre-Rush state.
function RushAdapter.RestoreAllAttributes()
	if not RushAdapter.IsAvailable() then
		return
	end
	local keys = {}
	for attrName in pairs(RushAdapter._originalAttrs) do
		table.insert(keys, attrName)
	end
	for _, attrName in ipairs(keys) do
		RushAdapter._restoreAttr(attrName)
	end
	-- Clear Fists coordination attribute if set
	local lp = Players.LocalPlayer
	if lp then
		pcall(function()
			lp:SetAttribute("__RushFistsWrapActive", nil)
		end)
		restoreIdentity()
	end
	-- Hot-swap active weapon if currently holding one
	local mods = RushAdapter._mods
	if mods.ViewmodelController and type(mods.ViewmodelController.getActiveToolName) == "function" then
		local ok, active = safeGameCall(mods.ViewmodelController.getActiveToolName)
		if ok and isNonEmptyString(active) then
			RushAdapter.HotSwapIfActive(active)
		end
	end
end

-- Wires RUSH-specific viewmodel rebuild & equip listeners with 0.35s timing guard
-- so Rush's custom/curated wraps reliably paint right after WrapViewmodelClient's 0.3s pass!
function RushAdapter.StartWatch(Applier, Catalog)
	local conns = {}
	if not RushAdapter.IsAvailable() then
		return conns
	end

	local mods = RushAdapter._mods
	local folders = RushAdapter._folders

	local function scheduleReapply()
		restoreIdentity()
		if not Applier._watching then
			return
		end
		task.defer(function()
			restoreIdentity()
			if Applier._watching then
				Applier.ReapplyAllLive()
			end
		end)
		-- Timing guard: WrapViewmodelClient runs a task.delay(0.3, ...) re-apply pass!
		task.delay(0.36, function()
			restoreIdentity()
			if Applier._watching then
				Applier.ReapplyAllLive()
			end
		end)
	end

	-- 1. ViewmodelController.onEquipApplied
	if mods.ViewmodelController and type(mods.ViewmodelController.onEquipApplied) == "function" then
		local ok, connOrUnsub = safeGameCall(mods.ViewmodelController.onEquipApplied, function()
			scheduleReapply()
		end)
		if ok and connOrUnsub then
			if typeof(connOrUnsub) == "RBXScriptConnection" then
				table.insert(conns, connOrUnsub)
			elseif type(connOrUnsub) == "function" then
				table.insert(conns, {
					Disconnect = function()
						safeGameCall(connOrUnsub)
					end,
				})
			end
		end
	end

	-- 2. ReplicatedStorage.Bindables.ViewmodelRebuilt / WeaponEquipped
	if folders.Bindables then
		local vmRebuilt = folders.Bindables:FindFirstChild("ViewmodelRebuilt")
		if vmRebuilt and vmRebuilt:IsA("BindableEvent") then
			table.insert(conns, vmRebuilt.Event:Connect(function()
				scheduleReapply()
			end))
		end
		local wEquipped = folders.Bindables:FindFirstChild("WeaponEquipped")
		if wEquipped and wEquipped:IsA("BindableEvent") then
			table.insert(conns, wEquipped.Event:Connect(function()
				scheduleReapply()
			end))
		end
	end

	-- 3. Watch CameraBone.ChildAdded whenever Viewmodel spawns inside CurrentCamera
	local cbConn = nil
	local function hookCameraBone()
		if cbConn then
			pcall(function() cbConn:Disconnect() end)
			cbConn = nil
		end
		local cb = nil
		if mods.ViewmodelController and type(mods.ViewmodelController.getCameraBone) == "function" then
			local ok, bone = safeGameCall(mods.ViewmodelController.getCameraBone)
			if ok then cb = bone end
		end
		if not cb then
			local cam = Workspace.CurrentCamera
			local vm = cam and cam:FindFirstChild("Viewmodel")
			cb = vm and vm:FindFirstChild("CameraBone")
		end
		if cb then
			cbConn = cb.ChildAdded:Connect(function(child)
				if child:IsA("Model") then
					scheduleReapply()
				end
			end)
		end
	end

	hookCameraBone()
	local cam = Workspace.CurrentCamera
	if cam then
		table.insert(conns, cam.ChildAdded:Connect(function(child)
			if child.Name == "Viewmodel" or child:FindFirstChild("CameraBone") then
				task.defer(function()
					if Applier._watching then
						hookCameraBone()
						scheduleReapply()
					end
				end)
			end
		end))
	end

	-- Wrap cbConn disconnect into conns so StopWatching always disconnects it cleanly
	table.insert(conns, {
		Disconnect = function()
			if cbConn then
				pcall(function() cbConn:Disconnect() end)
				cbConn = nil
			end
		end,
	})

	return conns
end

return RushAdapter
end

-- [RUSH MODULE: skins/snapshot]
__MODULES["skins/snapshot"] = function(...)
-- Rush Client-Only Skin & Wrap Changer
-- Module: skins/snapshot.luau
-- Captures exact original visual state of client weapon/viewmodel instances before modification
-- and guarantees 100% clean restoration on Reset Weapon, Reset All, or Cleanup.
-- STRICTLY CLIENT-ONLY.

local Snapshot = {}

local RUSH_TAG_ATTR = "__RushSkinAsset"

-- Map: [Instance root] -> record
local records = {}

local function getOrCreateRecord(root)
	local rec = records[root]
	if not rec then
		rec = {
			root = root,
			parts = {},
			meshes = {},
			decals = {},
			surfaceAppearances = {},
			parkedChildren = {},
			parkedSet = {},
			createdInstances = {},
		}
		records[root] = rec
	end
	return rec
end

function Snapshot.IsRushAsset(inst)
	if not inst then
		return false
	end
	local ok, val = pcall(function()
		return inst:GetAttribute(RUSH_TAG_ATTR)
	end)
	return ok and val == true
end

function Snapshot.MarkRushAsset(inst)
	if not inst then
		return
	end
	pcall(function()
		inst:SetAttribute(RUSH_TAG_ATTR, true)
	end)
end

function Snapshot.HasSnapshot(root)
	return records[root] ~= nil
end

function Snapshot.CapturePart(root, part)
	if not root or not part or Snapshot.IsRushAsset(part) then
		return
	end
	local rec = getOrCreateRecord(root)
	if rec.parts[part] then
		return
	end

	local snap = {
		Color = part.Color,
		Material = part.Material,
		Reflectance = part.Reflectance,
		Transparency = part.Transparency,
		LocalTransparencyModifier = part.LocalTransparencyModifier,
		CastShadow = part.CastShadow,
		HasMaterialVariant = false,
		MaterialVariant = "",
		HasTextureID = false,
		TextureID = "",
	}

	local okMV, mv = pcall(function()
		return part.MaterialVariant
	end)
	if okMV and type(mv) == "string" then
		snap.HasMaterialVariant = true
		snap.MaterialVariant = mv
	end

	if part:IsA("MeshPart") then
		local okTex, tex = pcall(function()
			return part.TextureID
		end)
		if okTex and type(tex) == "string" then
			snap.HasTextureID = true
			snap.TextureID = tex
		end
	end

	rec.parts[part] = snap
end

function Snapshot.CaptureMesh(root, mesh)
	if not root or not mesh or Snapshot.IsRushAsset(mesh) then
		return
	end
	local rec = getOrCreateRecord(root)
	if rec.meshes[mesh] then
		return
	end

	local snap = {}
	pcall(function()
		snap.TextureId = mesh.TextureId
		snap.VertexColor = mesh.VertexColor
		snap.Scale = mesh.Scale
		snap.Offset = mesh.Offset
	end)
	rec.meshes[mesh] = snap
end

function Snapshot.CaptureDecal(root, decal)
	if not root or not decal or Snapshot.IsRushAsset(decal) then
		return
	end
	local rec = getOrCreateRecord(root)
	if rec.decals[decal] then
		return
	end

	local snap = {
		Transparency = decal.Transparency,
		Color3 = decal.Color3,
		Texture = decal.Texture,
	}
	if decal:IsA("Texture") then
		snap.StudsPerTileU = decal.StudsPerTileU
		snap.StudsPerTileV = decal.StudsPerTileV
	end
	rec.decals[decal] = snap
end

function Snapshot.CaptureSurfaceAppearance(root, sa)
	if not root or not sa or Snapshot.IsRushAsset(sa) then
		return
	end
	local rec = getOrCreateRecord(root)
	if rec.surfaceAppearances[sa] then
		return
	end

	local snap = {
		HasColor = false,
		Color = Color3.new(1, 1, 1),
	}
	local okColor, colorVal = pcall(function()
		return sa.Color
	end)
	if okColor and typeof(colorVal) == "Color3" then
		snap.HasColor = true
		snap.Color = colorVal
	end
	rec.surfaceAppearances[sa] = snap
end

-- Temporarily detaches an original child (e.g., SurfaceAppearance, Texture, Decal) so it does not
-- fight with an applied client wrap or skin, preserving all read-only maps for exact restoration.
function Snapshot.ParkChild(root, child)
	if not root or not child or Snapshot.IsRushAsset(child) then
		return
	end
	local originalParent = child.Parent
	if not originalParent then
		return
	end
	local rec = getOrCreateRecord(root)
	if rec.parkedSet[child] then
		return
	end
	rec.parkedSet[child] = true
	table.insert(rec.parkedChildren, {
		instance = child,
		parent = originalParent,
	})
	pcall(function()
		child.Parent = nil
	end)
end

-- Tracks any Rush-created visual object (SurfaceAppearance, Texture, cloned mesh part, Weld)
-- so RestoreRoot/RestoreAll destroys it cleanly without leaving orphaned instances behind.
function Snapshot.TrackCreated(root, inst)
	if not root or not inst then
		return inst
	end
	Snapshot.MarkRushAsset(inst)
	local rec = getOrCreateRecord(root)
	table.insert(rec.createdInstances, inst)
	return inst
end

function Snapshot.RestoreRoot(root)
	local rec = records[root]
	if not rec then
		return false
	end
	records[root] = nil

	-- 1. Destroy every instance created by Rush under this root
	for i = #rec.createdInstances, 1, -1 do
		local created = rec.createdInstances[i]
		if created then
			pcall(function()
				created:Destroy()
			end)
		end
	end

	-- 2. Re-attach any parked original children (e.g. original SurfaceAppearances / Textures)
	for i = #rec.parkedChildren, 1, -1 do
		local entry = rec.parkedChildren[i]
		if entry and entry.instance and entry.parent then
			pcall(function()
				if entry.parent:IsDescendantOf(game) then
					entry.instance.Parent = entry.parent
				end
			end)
		end
	end

	-- 3. Restore SurfaceAppearance tint overrides
	for sa, snap in pairs(rec.surfaceAppearances) do
		if sa and snap.HasColor then
			pcall(function()
				sa.Color = snap.Color
			end)
		end
	end

	-- 4. Restore Texture / Decal properties
	for decal, snap in pairs(rec.decals) do
		if decal then
			pcall(function()
				decal.Transparency = snap.Transparency
				decal.Color3 = snap.Color3
				decal.Texture = snap.Texture
				if decal:IsA("Texture") then
					if snap.StudsPerTileU ~= nil then
						decal.StudsPerTileU = snap.StudsPerTileU
					end
					if snap.StudsPerTileV ~= nil then
						decal.StudsPerTileV = snap.StudsPerTileV
					end
				end
			end)
		end
	end

	-- 5. Restore SpecialMesh / DataModelMesh properties
	for mesh, snap in pairs(rec.meshes) do
		if mesh then
			pcall(function()
				if snap.TextureId ~= nil then
					mesh.TextureId = snap.TextureId
				end
				if snap.VertexColor ~= nil then
					mesh.VertexColor = snap.VertexColor
				end
				if snap.Scale ~= nil then
					mesh.Scale = snap.Scale
				end
				if snap.Offset ~= nil then
					mesh.Offset = snap.Offset
				end
			end)
		end
	end

	-- 6. Restore BasePart / MeshPart properties
	for part, snap in pairs(rec.parts) do
		if part then
			pcall(function()
				part.Color = snap.Color
				part.Material = snap.Material
				if snap.HasMaterialVariant then
					pcall(function()
						part.MaterialVariant = snap.MaterialVariant
					end)
				end
				part.Reflectance = snap.Reflectance
				part.Transparency = snap.Transparency
				part.LocalTransparencyModifier = snap.LocalTransparencyModifier
				part.CastShadow = snap.CastShadow
				if snap.HasTextureID and part:IsA("MeshPart") then
					pcall(function()
						part.TextureID = snap.TextureID
					end)
				end
			end)
		end
	end

	return true
end

function Snapshot.RestoreAll()
	local roots = {}
	for root in pairs(records) do
		table.insert(roots, root)
	end
	for _, root in ipairs(roots) do
		Snapshot.RestoreRoot(root)
	end
end

function Snapshot.PruneDestroyed()
	local toRemove = {}
	for root in pairs(records) do
		local alive = false
		if root then
			local ok, res = pcall(function()
				return root.Parent ~= nil and root:IsDescendantOf(game)
			end)
			alive = ok and res == true
		end
		if not alive then
			table.insert(toRemove, root)
		end
	end

	for _, root in ipairs(toRemove) do
		local rec = records[root]
		records[root] = nil
		if rec then
			for _, inst in ipairs(rec.createdInstances) do
				pcall(function()
					inst:Destroy()
				end)
			end
			for _, entry in ipairs(rec.parkedChildren) do
				pcall(function()
					if entry.instance and not entry.instance.Parent then
						entry.instance:Destroy()
					end
				end)
			end
		end
	end
end

function Snapshot.GetTrackedRootCount()
	local count = 0
	for _ in pairs(records) do
		count += 1
	end
	return count
end

return Snapshot
end

-- [RUSH MODULE: skins/ui_panel]
__MODULES["skins/ui_panel"] = function(...)
-- Rush Client-Only Skin & Wrap Changer
-- Module: skins/ui_panel.luau
-- Builds the "Skins & Wraps" tab using the Rush UI Core API (docs/ui_api.md).
-- STRICTLY CLIENT-ONLY.

local requireModule = _G.__RUSH_REQUIRE

local Wraps = requireModule("skins/wraps")
local Catalog = requireModule("skins/catalog")
local Applier = requireModule("skins/applier")
local Preview = requireModule("skins/preview")

local UIPanel = {}

UIPanel._preview = nil
UIPanel._themeUnsub = nil
UIPanel._window = nil
UIPanel._state = nil

local CLIENT_BADGE_COLOR = Color3.fromRGB(16, 185, 129)

local function buildWeaponDropdownOptions()
	local weapons = Catalog.GetWeapons()
	local opts = {}
	for _, w in ipairs(weapons) do
		local loadout = Applier.GetLoadoutForWeapon(w.id)
		local hasCosmetic = (loadout.skinId ~= "default") or (loadout.wrapId ~= "none") or (loadout.charmId ~= "none")
		table.insert(opts, {
			id = w.id,
			label = w.name,
			subtitle = w.category,
			badge = hasCosmetic and "ACTIVE" or nil,
			badgeColor = hasCosmetic and CLIENT_BADGE_COLOR or nil,
		})
	end
	return opts
end

local function buildCharmDropdownOptions()
	local opts = {
		{
			id = "none",
			label = "None (No Charm)",
			subtitle = "Default",
		},
	}
	for _, ch in ipairs(Catalog.GetCharms()) do
		table.insert(opts, {
			id = ch.id,
			label = ch.name,
			subtitle = ch.rarity,
			badge = string.upper(ch.rarity or "CHARM"),
			badgeColor = ch.rarityColor or Wraps.GetRarityColor(ch.rarity),
		})
	end
	return opts
end

local function buildMaterialVariantOptions()
	local opts = { "None" }
	for _, mv in ipairs(Catalog.GetMaterialVariants()) do
		table.insert(opts, mv.name)
	end
	return opts
end

local function buildSkinCardItems(weaponId, activeSkinId)
	local skins = Catalog.GetSkinsForWeapon(weaponId)
	local items = {}
	for _, skin in ipairs(skins) do
		local isActive = (activeSkinId == skin.id) or (skin.isDefault and (not activeSkinId or activeSkinId == "default"))
		table.insert(items, {
			id = skin.id,
			title = skin.name,
			subtitle = skin.subtitle or "Game Skin",
			badge = skin.isDefault and "ORIGINAL" or (skin.rarity and string.upper(skin.rarity) or "SKIN"),
			badgeColor = skin.rarityColor or Wraps.GetRarityColor(skin.rarity),
			previewColor = skin.previewColor,
			previewSecondary = skin.previewSecondary,
			previewImage = (skin.previewImage and skin.previewImage ~= "") and skin.previewImage or nil,
			category = skin.category or "Game Skin",
			rarity = skin.rarity or "Rare",
			rarityColor = skin.rarityColor or Wraps.GetRarityColor(skin.rarity),
			active = isActive,
			meta = skin,
		})
	end
	return items
end

local function buildWrapCardItems(activeWrapId)
	local items = {
		{
			id = "none",
			title = "No Wrap (Original)",
			subtitle = "Keep base weapon finish",
			badge = "DEFAULT",
			badgeColor = Wraps.RARITY_COLORS.Default,
			previewColor = Color3.fromRGB(72, 78, 94),
			previewSecondary = Color3.fromRGB(34, 38, 48),
			category = "Material",
			rarity = "Common",
			rarityColor = Wraps.RARITY_COLORS.Default,
			active = (not activeWrapId or activeWrapId == "none"),
			meta = nil,
		},
	}

	-- 1. Live Game-Native Wraps first (if discovered in game)
	for _, gw in ipairs(Catalog.GetGameWraps()) do
		table.insert(items, {
			id = gw.id,
			title = gw.name,
			subtitle = gw.subtitle or "Live Game Wrap",
			badge = "GAME WRAP",
			badgeColor = gw.rarityColor or Wraps.GetRarityColor(gw.rarity),
			previewColor = gw.color,
			previewSecondary = gw.secondaryColor,
			previewImage = (gw.previewImage and gw.previewImage ~= "") and gw.previewImage or nil,
			category = "Game Wrap",
			rarity = gw.rarity or "Epic",
			rarityColor = gw.rarityColor or Wraps.GetRarityColor(gw.rarity),
			active = (activeWrapId == gw.id),
			meta = gw,
		})
	end

	-- 2. Rush Curated Static & Animated Wraps
	for _, cw in ipairs(Catalog.GetCuratedWraps()) do
		table.insert(items, {
			id = cw.id,
			title = cw.name,
			subtitle = cw.subtitle,
			badge = cw.animated and "ANIMATED" or string.upper(cw.material or "WRAP"),
			badgeColor = cw.animated and Wraps.RARITY_COLORS.Animated or Wraps.GetRarityColor(cw.rarity),
			previewColor = cw.color,
			previewSecondary = cw.secondaryColor,
			category = cw.category or "Material",
			rarity = cw.rarity or "Epic",
			rarityColor = Wraps.GetRarityColor(cw.rarity),
			active = (activeWrapId == cw.id),
			meta = cw,
		})
	end

	-- 3. Active Custom Studio Wrap entry
	local customWrap = Catalog.GetCustomStudioWrap()
	if customWrap then
		table.insert(items, {
			id = "custom_studio",
			title = customWrap.name,
			subtitle = customWrap.subtitle,
			badge = "CUSTOM",
			badgeColor = Wraps.RARITY_COLORS.Custom,
			previewColor = customWrap.color,
			previewSecondary = customWrap.secondaryColor,
			category = "Custom",
			rarity = "Custom",
			rarityColor = Wraps.RARITY_COLORS.Custom,
			active = (activeWrapId == "custom_studio"),
			meta = customWrap,
		})
	end

	return items
end

local function buildLoadoutCardItems()
	local loadouts, applyAll, globalWrapId, globalWrapInverted = Applier.GetAllLoadouts()
	local items = {}

	if applyAll and globalWrapId then
		local gw = Catalog.GetWrapById(globalWrapId)
		local gwName = (gw and gw.name or globalWrapId) .. (globalWrapInverted and " (Inverted)" or "")
		table.insert(items, {
			id = "__global__",
			title = "Global Wrap (All Weapons)",
			subtitle = gwName,
			badge = "GLOBAL",
			badgeColor = CLIENT_BADGE_COLOR,
			previewColor = (gw and gw.color) or CLIENT_BADGE_COLOR,
			previewSecondary = (gw and gw.secondaryColor) or Color3.fromRGB(24, 38, 42),
			category = "Global",
			rarity = (gw and gw.rarity) or "Exotic",
			active = true,
			meta = { isGlobal = true },
		})
	end

	for weaponId, entry in pairs(loadouts) do
		local hasSkin = entry.skinId and entry.skinId ~= "" and entry.skinId ~= "default"
		local hasWrap = entry.wrapId and entry.wrapId ~= "" and entry.wrapId ~= "none"
		local hasCharm = entry.charmId and entry.charmId ~= "" and entry.charmId ~= "none"
		if hasSkin or hasWrap or hasCharm then
			local wDef = Catalog.GetWeaponById(weaponId)
			local sDef = hasSkin and Catalog.GetSkinById(weaponId, entry.skinId) or nil
			local wrDef = hasWrap and Catalog.GetWrapById(entry.wrapId) or nil
			local chDef = hasCharm and Catalog.GetCharmById(entry.charmId) or nil
			local descParts = {}
			if sDef then
				table.insert(descParts, "Skin: " .. sDef.name)
			end
			if wrDef then
				table.insert(descParts, "Wrap: " .. wrDef.name .. (entry.wrapInverted and " (Inv)" or ""))
			end
			if chDef then
				table.insert(descParts, "Charm: " .. chDef.name)
			end
			table.insert(items, {
				id = weaponId,
				title = (wDef and wDef.name) or weaponId,
				subtitle = table.concat(descParts, " • "),
				badge = "ACTIVE",
				badgeColor = CLIENT_BADGE_COLOR,
				previewColor = (wrDef and wrDef.color) or (sDef and sDef.previewColor) or (chDef and chDef.previewColor) or Color3.fromRGB(112, 86, 255),
				previewSecondary = (wrDef and wrDef.secondaryColor) or (sDef and sDef.previewSecondary) or Color3.fromRGB(34, 42, 68),
				previewImage = (wrDef and wrDef.previewImage ~= "" and wrDef.previewImage) or (sDef and sDef.previewImage ~= "" and sDef.previewImage) or (chDef and chDef.previewImage ~= "" and chDef.previewImage) or nil,
				category = "Weapon",
				rarity = (wrDef and wrDef.rarity) or (sDef and sDef.rarity) or (chDef and chDef.rarity) or "Epic",
				active = true,
				meta = { weaponId = weaponId },
			})
		end
	end

	return items
end

function UIPanel.Mount(window, context)
	UIPanel._window = window

	local stats = Catalog.Refresh()
	local weapons = Catalog.GetWeapons()
	local detectedId, _, detectedRoot = Catalog.DetectEquippedWeapon()
	local initialWeaponId = detectedId or (weapons[1] and weapons[1].id) or "equipped_current"

	local state = {
		selectedWeaponId = initialWeaponId,
		selectedSkinId = "default",
		selectedWrapId = "none",
		selectedWrapInverted = false,
		selectedCharmId = "none",
		activeMode = "Game Skins",
		instantApply = true,
		liveRootFallback = detectedRoot,
	}
	UIPanel._state = state

	-- Register "Skins & Wraps" tab (order = 10 per docs/ui_api.md)
	local tab = window:AddTab({
		id = "skins",
		title = "Skins & Wraps",
		subtitle = "Strictly client-only weapon skins, game wraps & custom animated finishes",
		icon = "◈",
		order = 10,
		badge = "CLIENT ONLY",
		badgeColor = CLIENT_BADGE_COLOR,
	})

	-- ========================================================================
	-- TOP ROW: Left = Live 3D Preview, Right = Weapon Selector & Quick Actions
	-- ========================================================================
	local previewSection = tab:AddSection({
		title = "Live 3D Preview",
		description = "Interactive rotating local weapon preview",
		side = "left",
		badge = "CLIENT ONLY",
		badgeColor = CLIENT_BADGE_COLOR,
	})

	local previewContainer = previewSection:AddCustomFrame({
		height = 228,
		padding = 0,
		transparent = true,
	})

	local preview = Preview.new(previewContainer, {
		applyVisuals = Applier.ApplyToPreviewModel,
		beforeClearModel = Applier.BeforeClearPreviewModel,
	})
	UIPanel._preview = preview

	if type(window.GetTheme) == "function" then
		pcall(function()
			preview:SetTheme(window:GetTheme())
		end)
	end
	if type(window.OnThemeChanged) == "function" then
		UIPanel._themeUnsub = window:OnThemeChanged(function(theme)
			if UIPanel._preview then
				UIPanel._preview:SetTheme(theme)
			end
		end)
	end

	local selectionStatusLabel = previewSection:AddLabel({
		badge = "PREVIEW",
		text = "Weapon: Ready • Skin: Original • Wrap: None",
		kind = "muted",
	})

	local controlSection = tab:AddSection({
		title = "Weapon & Actions",
		description = "Purely visual on your client — zero server interaction",
		side = "right",
		badge = "LOCAL VISUALS",
		badgeColor = CLIENT_BADGE_COLOR,
	})

	controlSection:AddLabel({
		badge = "CLIENT ONLY",
		text = "Visuals apply locally to your viewmodel & weapon only. Never fires remotes.",
		kind = "success",
	})

	local weaponDropdown
	local charmDropdown
	local studioVariantDropdown
	local invertWrapToggle
	local applyAllToggle
	local skinGrid
	local wrapGrid
	local loadoutGrid
	local loadoutSummaryLabel
	local studioControls = {}

	local function updateActiveHud()
		local isActive = Applier.HasAnyActiveCosmetics()
		local detail = Applier.GetActiveSummaryText()
		if type(window.SetModuleActive) == "function" then
			window:SetModuleActive("Skin Changer", isActive, detail)
		end
	end

	local function refreshPreview()
		local wDef = Catalog.GetWeaponById(state.selectedWeaponId)
		local sDef = (state.selectedSkinId ~= "default") and Catalog.GetSkinById(state.selectedWeaponId, state.selectedSkinId) or nil
		local wrDef = (state.selectedWrapId ~= "none") and Catalog.GetWrapById(state.selectedWrapId) or nil
		local chDef = (state.selectedCharmId ~= "none") and Catalog.GetCharmById(state.selectedCharmId) or nil
		local fallbackInst = (wDef and wDef.liveInstance) or state.liveRootFallback

		if UIPanel._preview then
			UIPanel._preview:SetTarget(wDef, sDef, wrDef, fallbackInst, {
				wrapInverted = state.selectedWrapInverted,
				charmDef = chDef,
			})
		end

		local wName = (wDef and wDef.name) or state.selectedWeaponId
		local sName = (sDef and sDef.name) or "Original"
		local wrName = (wrDef and wrDef.name) or "None"
		if wrDef and state.selectedWrapInverted then
			wrName = wrName .. " (Inv)"
		end
		if chDef then
			selectionStatusLabel:Set(string.format("%s  |  Skin: %s  |  Wrap: %s  |  Charm: %s", wName, sName, wrName, chDef.name), "muted")
		else
			selectionStatusLabel:Set(string.format("%s  |  Skin: %s  |  Wrap: %s", wName, sName, wrName), "muted")
		end
	end

	local function refreshGridsAndSummary()
		local loadout = Applier.GetLoadoutForWeapon(state.selectedWeaponId)
		local _, applyAll, globalWrapId = Applier.GetAllLoadouts()
		local effectiveWrap = (loadout.wrapId ~= "none") and loadout.wrapId or (applyAll and globalWrapId or "none")

		if skinGrid then
			skinGrid:SetItems(buildSkinCardItems(state.selectedWeaponId, loadout.skinId))
			skinGrid:SetSelected(state.selectedSkinId, true)
		end
		if wrapGrid then
			wrapGrid:SetItems(buildWrapCardItems(effectiveWrap))
			wrapGrid:SetSelected(state.selectedWrapId, true)
		end
		if loadoutGrid then
			loadoutGrid:SetItems(buildLoadoutCardItems())
		end
		if loadoutSummaryLabel then
			local curStats = {
				weapons = #Catalog.GetWeapons(),
				skins = #Catalog._allGameSkins,
				gameWraps = #Catalog.GetGameWraps(),
				curatedWraps = #Catalog.GetCuratedWraps(),
				charms = #Catalog.GetCharms(),
			}
			local globalTxt = (applyAll and globalWrapId) and ("Global Wrap: " .. ((Catalog.GetWrapById(globalWrapId) and Catalog.GetWrapById(globalWrapId).name) or globalWrapId)) or "Global Wrap: Off"
			loadoutSummaryLabel:Set(
				string.format("%s  •  Catalog: %d weapons, %d game skins, %d game wraps, %d curated wraps, %d charms",
					globalTxt, curStats.weapons, curStats.skins, curStats.gameWraps, curStats.curatedWraps, curStats.charms),
				"info"
			)
		end
		if weaponDropdown then
			weaponDropdown:SetOptions(buildWeaponDropdownOptions(), true)
		end
		updateActiveHud()
	end

	local function syncSelectionFromWeapon(weaponId)
		state.selectedWeaponId = weaponId
		local loadout = Applier.GetLoadoutForWeapon(weaponId)
		local _, applyAll, globalWrapId, globalWrapInverted = Applier.GetAllLoadouts()
		state.selectedSkinId = loadout.skinId or "default"
		state.selectedWrapId = (loadout.wrapId ~= "none") and loadout.wrapId or (applyAll and globalWrapId or "none")
		state.selectedWrapInverted = (loadout.wrapId ~= "none") and loadout.wrapInverted or (applyAll and globalWrapInverted or loadout.wrapInverted)
		state.selectedCharmId = loadout.charmId or "none"
		if invertWrapToggle then
			invertWrapToggle:Set(state.selectedWrapInverted, true)
		end
		if charmDropdown then
			charmDropdown:Set(state.selectedCharmId, true)
		end
		refreshGridsAndSummary()
		refreshPreview()
	end

	weaponDropdown = controlSection:AddDropdown({
		id = "skins_target_weapon",
		title = "Target Weapon",
		options = buildWeaponDropdownOptions(),
		default = initialWeaponId,
		searchable = true,
		placeholder = "Select weapon...",
		callback = function(val)
			if val then
				syncSelectionFromWeapon(val)
			end
		end,
	})

	controlSection:AddButtonRow({
		buttons = {
			{
				title = "Detect Equipped",
				variant = "secondary",
				callback = function()
					local wId, wName, liveRoot = Catalog.DetectEquippedWeapon()
					if wId then
						state.liveRootFallback = liveRoot
						weaponDropdown:SetOptions(buildWeaponDropdownOptions(), false)
						weaponDropdown:Set(wId, true)
						syncSelectionFromWeapon(wId)
						window:Notify({
							title = "Equipped Detected",
							message = "Selected live weapon: " .. tostring(wName or wId),
							kind = "info",
							duration = 3,
						})
					else
						window:Notify({
							title = "No Equipped Weapon",
							message = "Equip a weapon in-game and press Detect Equipped again.",
							kind = "warning",
							duration = 3.5,
						})
					end
				end,
			},
			{
				title = "Refresh Catalog",
				variant = "ghost",
				callback = function()
					local s = Catalog.Refresh()
					weaponDropdown:SetOptions(buildWeaponDropdownOptions(), true)
					if charmDropdown then
						charmDropdown:SetOptions(buildCharmDropdownOptions(), true)
					end
					if studioVariantDropdown then
						studioVariantDropdown:SetOptions(buildMaterialVariantOptions(), true)
					end
					refreshGridsAndSummary()
					refreshPreview()
					window:Notify({
						title = "Catalog Refreshed",
						message = string.format("Found %d weapons, %d game skins, %d game wraps (+%d curated), %d charms.",
							s.weapons, s.skins, s.gameWraps, s.customWraps, s.charms or 0),
						kind = "info",
						duration = 3.5,
					})
				end,
			},
		},
	})

	if #Catalog.GetCharms() > 0 then
		charmDropdown = controlSection:AddDropdown({
			id = "skins_weapon_charm",
			title = "3D Weapon Charm",
			options = buildCharmDropdownOptions(),
			default = "none",
			searchable = true,
			placeholder = "Select charm...",
			callback = function(val)
				state.selectedCharmId = val or "none"
				if state.instantApply then
					Applier.SetWeaponCharm(state.selectedWeaponId, state.selectedCharmId)
					local ch = Catalog.GetCharmById(state.selectedCharmId)
					window:Notify({
						title = "Charm Updated (Client)",
						message = ch and ("Equipped " .. ch.name .. " charm locally.") or "Removed weapon charm.",
						kind = "success",
						duration = 2.5,
					})
					refreshGridsAndSummary()
				end
				refreshPreview()
			end,
		})
	end

	invertWrapToggle = controlSection:AddToggle({
		id = "skins_invert_wrap",
		title = "Invert Wrap Colors",
		description = "Swaps primary & secondary wrap color groups",
		default = false,
		callback = function(val)
			state.selectedWrapInverted = val
			if state.instantApply then
				Applier.SetWeaponWrapInverted(state.selectedWeaponId, val)
				refreshGridsAndSummary()
			end
			refreshPreview()
		end,
	})

	controlSection:AddToggle({
		id = "skins_instant_apply",
		title = "Instant Apply on Card Click",
		description = "Apply cosmetics live immediately when selecting cards",
		default = true,
		callback = function(val)
			state.instantApply = val
		end,
	})

	applyAllToggle = controlSection:AddToggle({
		id = "skins_apply_wrap_all",
		title = "Apply Wrap to All Weapons",
		description = "Automatically coat every weapon you equip",
		default = false,
		callback = function(val)
			if val then
				local wrapId = (state.selectedWrapId ~= "none") and state.selectedWrapId or "wrap_anim_prismatic_rgb"
				state.selectedWrapId = wrapId
				Applier.SetGlobalWrap(wrapId, true, state.selectedWrapInverted)
				local wDef = Catalog.GetWrapById(wrapId)
				window:Notify({
					title = "Global Wrap Active",
					message = "Applying " .. (wDef and wDef.name or wrapId) .. " to all weapons (Client Only).",
					kind = "success",
					duration = 3,
				})
			else
				Applier.SetGlobalWrap(nil, false, false)
				window:Notify({
					title = "Global Wrap Disabled",
					message = "Switched back to per-weapon wrap loadouts.",
					kind = "info",
					duration = 2.5,
				})
			end
			refreshGridsAndSummary()
			refreshPreview()
		end,
	})

	controlSection:AddButtonRow({
		buttons = {
			{
				title = "Apply to Client",
				variant = "primary",
				callback = function()
					Applier.SetWeaponLoadout(
						state.selectedWeaponId,
						state.selectedSkinId,
						state.selectedWrapId,
						state.selectedWrapInverted,
						state.selectedCharmId
					)
					local wDef = Catalog.GetWeaponById(state.selectedWeaponId)
					window:Notify({
						title = "Applied (Client Only)",
						message = "Updated local visuals for " .. ((wDef and wDef.name) or state.selectedWeaponId) .. ".",
						kind = "success",
						duration = 3,
					})
					refreshGridsAndSummary()
				end,
			},
			{
				title = "Apply Wrap to All",
				variant = "secondary",
				callback = function()
					local wrapId = (state.selectedWrapId ~= "none") and state.selectedWrapId or nil
					if not wrapId then
						window:Notify({
							title = "Select a Wrap First",
							message = "Pick a wrap from Game Wraps or Custom Wrap Studio first.",
							kind = "warning",
							duration = 3,
						})
						return
					end
					applyAllToggle:Set(true, true)
					Applier.SetGlobalWrap(wrapId, true, state.selectedWrapInverted)
					local wrDef = Catalog.GetWrapById(wrapId)
					window:Notify({
						title = "Applied to All Weapons",
						message = (wrDef and wrDef.name or wrapId) .. " is now active across all weapons (Client Only).",
						kind = "success",
						duration = 3.5,
					})
					refreshGridsAndSummary()
				end,
			},
		},
	})

	controlSection:AddButtonRow({
		buttons = {
			{
				title = "Reset Current Weapon",
				variant = "danger",
				callback = function()
					Applier.ResetWeapon(state.selectedWeaponId)
					state.selectedSkinId = "default"
					state.selectedWrapId = "none"
					state.selectedWrapInverted = false
					state.selectedCharmId = "none"
					if invertWrapToggle then
						invertWrapToggle:Set(false, true)
					end
					if charmDropdown then
						charmDropdown:Set("none", true)
					end
					refreshGridsAndSummary()
					refreshPreview()
					window:Notify({
						title = "Weapon Restored",
						message = "Restored original client appearance for selected weapon.",
						kind = "info",
						duration = 3,
					})
				end,
			},
			{
				title = "Reset All",
				variant = "danger",
				callback = function()
					Applier.ResetAll()
					applyAllToggle:Set(false, true)
					if invertWrapToggle then
						invertWrapToggle:Set(false, true)
					end
					if charmDropdown then
						charmDropdown:Set("none", true)
					end
					state.selectedSkinId = "default"
					state.selectedWrapId = "none"
					state.selectedWrapInverted = false
					state.selectedCharmId = "none"
					refreshGridsAndSummary()
					refreshPreview()
					window:Notify({
						title = "All Cosmetics Reset",
						message = "Restored every modified weapon & viewmodel to original state.",
						kind = "info",
						duration = 3,
					})
				end,
			},
		},
	})

	-- ========================================================================
	-- FULL-WIDTH STUDIO SECTION: Game Skins | Game Wraps | Custom Wrap Studio | Loadout Summary
	-- ========================================================================
	local browserSection = tab:AddFullWidthSection({
		title = "Cosmetic Studio",
		description = "Switch modes below to browse game skins, game & animated wraps, design custom finishes, or inspect active loadouts",
		badge = string.format("%d SKINS • %d WRAPS", stats.skins, stats.gameWraps + stats.customWraps),
		badgeColor = Color3.fromRGB(139, 92, 246),
	})

	local function setModeVisibility(modeName)
		state.activeMode = modeName
		if skinGrid then
			skinGrid:SetVisible(modeName == "Game Skins")
		end
		if wrapGrid then
			wrapGrid:SetVisible(modeName == "Game Wraps")
		end
		local showStudio = (modeName == "Custom Wrap Studio")
		for _, handle in ipairs(studioControls) do
			if handle and type(handle.SetVisible) == "function" then
				handle:SetVisible(showStudio)
			end
		end
		local showLoadout = (modeName == "Loadout Summary")
		if loadoutSummaryLabel then
			loadoutSummaryLabel:SetVisible(showLoadout)
		end
		if loadoutGrid then
			loadoutGrid:SetVisible(showLoadout)
		end
		if showStudio then
			state.selectedWrapId = "custom_studio"
			refreshPreview()
		end
	end

	browserSection:AddSegmented({
		id = "skins_studio_mode",
		options = { "Game Skins", "Game Wraps", "Custom Wrap Studio", "Loadout Summary" },
		default = "Game Skins",
		callback = function(val)
			setModeVisibility(val)
		end,
	})

	-- 1. Game Skins Card Grid
	skinGrid = browserSection:AddCardGrid({
		items = buildSkinCardItems(state.selectedWeaponId, state.selectedSkinId),
		columns = 4,
		cardHeight = 132,
		maxHeight = 320,
		searchable = true,
		searchPlaceholder = "Search game skins...",
		filterTabs = { "All", "Default", "Limited", "Abyssal", "Mythic", "Legendary", "Epic", "Rare", "Common" },
		selectedId = state.selectedSkinId,
		emptyText = "No game skins found for this weapon. Try Game Wraps or Custom Wrap Studio!",
		onSelect = function(item)
			state.selectedSkinId = item.id
			if state.instantApply then
				Applier.SetWeaponSkin(state.selectedWeaponId, item.id)
				window:Notify({
					title = "Skin Applied (Client)",
					message = string.format("%s set on %s.", item.title, (Catalog.GetWeaponById(state.selectedWeaponId) and Catalog.GetWeaponById(state.selectedWeaponId).name) or state.selectedWeaponId),
					kind = "success",
					duration = 2.5,
				})
				refreshGridsAndSummary()
			end
			refreshPreview()
		end,
	})

	-- 2. Game & Curated Wraps Card Grid
	wrapGrid = browserSection:AddCardGrid({
		items = buildWrapCardItems(state.selectedWrapId),
		columns = 4,
		cardHeight = 132,
		maxHeight = 320,
		searchable = true,
		searchPlaceholder = "Search game wraps, animated finishes, materials...",
		filterTabs = { "All", "Game Wrap", "Animated", "Mythic", "Legendary", "Limited", "Metallic", "Material", "Crystal", "Exotic", "Custom" },
		selectedId = state.selectedWrapId,
		emptyText = "No wraps match your filter.",
		onSelect = function(item)
			state.selectedWrapId = item.id
			if state.instantApply then
				if applyAllToggle:Get() then
					Applier.SetGlobalWrap(item.id, item.id ~= "none", state.selectedWrapInverted)
				else
					Applier.SetWeaponWrap(state.selectedWeaponId, item.id, state.selectedWrapInverted)
				end
				window:Notify({
					title = "Wrap Applied (Client)",
					message = item.title .. (applyAllToggle:Get() and " applied to all weapons." or " applied to current weapon."),
					kind = "success",
					duration = 2.5,
				})
				refreshGridsAndSummary()
			end
			refreshPreview()
		end,
	})

	-- 3. Custom Wrap Studio Controls
	local studioCfg = Applier.GetCustomStudioConfig()
	local studioNameInput, studioPrimaryPicker, studioSecondaryPicker, studioMatDropdown
	local studioReflSlider, studioTransSlider, studioAnimModeSeg, studioAnimSpeedSlider
	local studioTexInput, studioTileSlider, studioActionsRow

	local function pushStudioUpdate()
		Applier.UpdateCustomStudioConfig(studioCfg)
		state.selectedWrapId = "custom_studio"
		refreshPreview()
		refreshGridsAndSummary()
	end

	studioNameInput = browserSection:AddInput({
		id = "skins_custom_name",
		title = "Custom Wrap Name",
		placeholder = "My Custom Wrap",
		default = studioCfg.name,
		callback = function(txt)
			studioCfg.name = (txt ~= "" and txt) or "Custom Studio Wrap"
			pushStudioUpdate()
		end,
	})
	table.insert(studioControls, studioNameInput)

	studioPrimaryPicker = browserSection:AddColorPicker({
		id = "skins_custom_primary",
		title = "Primary Color",
		description = "Base surface color of your custom wrap",
		default = studioCfg.primaryColor,
		callback = function(col)
			studioCfg.primaryColor = col
			pushStudioUpdate()
		end,
	})
	table.insert(studioControls, studioPrimaryPicker)

	studioSecondaryPicker = browserSection:AddColorPicker({
		id = "skins_custom_secondary",
		title = "Secondary / Glow Color",
		description = "Blend target color used by Pulse & Breathe animations",
		default = studioCfg.secondaryColor,
		callback = function(col)
			studioCfg.secondaryColor = col
			pushStudioUpdate()
		end,
	})
	table.insert(studioControls, studioSecondaryPicker)

	studioMatDropdown = browserSection:AddDropdown({
		id = "skins_custom_material",
		title = "Material Finish",
		options = Wraps.MATERIAL_OPTIONS,
		default = studioCfg.material,
		searchable = true,
		callback = function(val)
			if val then
				studioCfg.material = val
				pushStudioUpdate()
			end
		end,
	})
	table.insert(studioControls, studioMatDropdown)

	studioVariantDropdown = browserSection:AddDropdown({
		id = "skins_custom_variant",
		title = "Game Material Variant",
		description = "Optional in-game MaterialService finish (e.g. Rush Diamond, Rush Gold, Rush Carbon)",
		options = buildMaterialVariantOptions(),
		default = studioCfg.materialVariant or "None",
		searchable = true,
		callback = function(val)
			studioCfg.materialVariant = val or "None"
			pushStudioUpdate()
		end,
	})
	table.insert(studioControls, studioVariantDropdown)

	studioReflSlider = browserSection:AddSlider({
		id = "skins_custom_reflectance",
		title = "Reflectance",
		description = "Metallic mirror sheen intensity",
		min = 0,
		max = 1,
		step = 0.05,
		default = studioCfg.reflectance,
		callback = function(val)
			studioCfg.reflectance = val
			pushStudioUpdate()
		end,
	})
	table.insert(studioControls, studioReflSlider)

	studioTransSlider = browserSection:AddSlider({
		id = "skins_custom_transparency",
		title = "Transparency",
		description = "Crystal / phantom translucency overlay",
		min = 0,
		max = 0.8,
		step = 0.05,
		default = studioCfg.transparency,
		callback = function(val)
			studioCfg.transparency = val
			pushStudioUpdate()
		end,
	})
	table.insert(studioControls, studioTransSlider)

	studioAnimModeSeg = browserSection:AddSegmented({
		id = "skins_custom_anim_mode",
		title = "Animated Mode",
		options = Wraps.ANIMATION_MODES,
		default = studioCfg.animMode,
		callback = function(val)
			studioCfg.animMode = val
			pushStudioUpdate()
		end,
	})
	table.insert(studioControls, studioAnimModeSeg)

	studioAnimSpeedSlider = browserSection:AddSlider({
		id = "skins_custom_anim_speed",
		title = "Animation Speed",
		min = 0.2,
		max = 4.0,
		step = 0.1,
		suffix = "x",
		default = studioCfg.animSpeed,
		callback = function(val)
			studioCfg.animSpeed = val
			pushStudioUpdate()
		end,
	})
	table.insert(studioControls, studioAnimSpeedSlider)

	studioTexInput = browserSection:AddInput({
		id = "skins_custom_texture",
		title = "Custom Texture / Asset ID",
		description = "Optional image ID (e.g. rbxassetid://123456789 or numeric ID)",
		placeholder = "rbxassetid://...",
		default = studioCfg.textureId,
		callback = function(txt)
			studioCfg.textureId = Wraps.NormalizeAssetId(txt)
			pushStudioUpdate()
		end,
	})
	table.insert(studioControls, studioTexInput)

	studioTileSlider = browserSection:AddSlider({
		id = "skins_custom_tile",
		title = "Texture Tile Scale",
		min = 0.5,
		max = 10,
		step = 0.5,
		suffix = " studs",
		default = studioCfg.studsPerTile,
		callback = function(val)
			studioCfg.studsPerTile = val
			pushStudioUpdate()
		end,
	})
	table.insert(studioControls, studioTileSlider)

	studioActionsRow = browserSection:AddButtonRow({
		buttons = {
			{
				title = "Apply Custom to Weapon",
				variant = "primary",
				callback = function()
					Applier.UpdateCustomStudioConfig(studioCfg)
					state.selectedWrapId = "custom_studio"
					Applier.SetWeaponWrap(state.selectedWeaponId, "custom_studio", state.selectedWrapInverted)
					window:Notify({
						title = "Custom Wrap Applied",
						message = studioCfg.name .. " applied locally to selected weapon.",
						kind = "success",
						duration = 3,
					})
					refreshGridsAndSummary()
				end,
			},
			{
				title = "Apply Custom to All",
				variant = "secondary",
				callback = function()
					Applier.UpdateCustomStudioConfig(studioCfg)
					state.selectedWrapId = "custom_studio"
					applyAllToggle:Set(true, true)
					Applier.SetGlobalWrap("custom_studio", true, state.selectedWrapInverted)
					window:Notify({
						title = "Custom Wrap Global",
						message = studioCfg.name .. " applied across all weapons (Client Only).",
						kind = "success",
						duration = 3,
					})
					refreshGridsAndSummary()
				end,
			},
			{
				title = "Reset Studio",
				variant = "ghost",
				callback = function()
					studioCfg = Wraps.GetDefaultCustomStudioConfig()
					studioNameInput:Set(studioCfg.name, true)
					studioPrimaryPicker:Set(studioCfg.primaryColor, true)
					studioSecondaryPicker:Set(studioCfg.secondaryColor, true)
					studioMatDropdown:Set(studioCfg.material, true)
					studioVariantDropdown:Set(studioCfg.materialVariant, true)
					studioReflSlider:Set(studioCfg.reflectance, true)
					studioTransSlider:Set(studioCfg.transparency, true)
					studioAnimModeSeg:Set(studioCfg.animMode, true)
					studioAnimSpeedSlider:Set(studioCfg.animSpeed, true)
					studioTexInput:Set(studioCfg.textureId, true)
					studioTileSlider:Set(studioCfg.studsPerTile, true)
					pushStudioUpdate()
				end,
			},
		},
	})
	table.insert(studioControls, studioActionsRow)

	-- 4. Loadout Summary Panel
	loadoutSummaryLabel = browserSection:AddLabel({
		badge = "SUMMARY",
		text = "Global Wrap: Off",
		kind = "info",
	})

	loadoutGrid = browserSection:AddCardGrid({
		items = buildLoadoutCardItems(),
		columns = 3,
		cardHeight = 112,
		maxHeight = 280,
		searchable = false,
		emptyText = "No active client cosmetics yet. Pick a Skin or Wrap to see your loadout here!",
		onSelect = function(item)
			if item.meta and item.meta.weaponId then
				weaponDropdown:Set(item.meta.weaponId, true)
				syncSelectionFromWeapon(item.meta.weaponId)
				window:Notify({
					title = "Weapon Selected",
					message = "Inspecting " .. item.title .. " in 3D preview.",
					kind = "info",
					duration = 2,
				})
			end
		end,
	})

	-- Hook applier change notification & config persistence
	Applier._onStateChanged = function()
		updateActiveHud()
	end

	if type(window.RegisterConfigKey) == "function" then
		window:RegisterConfigKey("skins_loadouts", function()
			return Applier.ExportConfig()
		end, function(data)
			Applier.ImportConfig(data)
			studioCfg = Applier.GetCustomStudioConfig()
			studioNameInput:Set(studioCfg.name, true)
			studioPrimaryPicker:Set(studioCfg.primaryColor, true)
			studioSecondaryPicker:Set(studioCfg.secondaryColor, true)
			studioMatDropdown:Set(studioCfg.material, true)
			studioVariantDropdown:Set(studioCfg.materialVariant or "None", true)
			studioReflSlider:Set(studioCfg.reflectance, true)
			studioTransSlider:Set(studioCfg.transparency, true)
			studioAnimModeSeg:Set(studioCfg.animMode, true)
			studioAnimSpeedSlider:Set(studioCfg.animSpeed, true)
			studioTexInput:Set(studioCfg.textureId, true)
			studioTileSlider:Set(studioCfg.studsPerTile, true)
			local _, applyAll = Applier.GetAllLoadouts()
			applyAllToggle:Set(applyAll, true)
			syncSelectionFromWeapon(state.selectedWeaponId)
		end)
	end

	-- Initialize initial mode & live preview
	setModeVisibility("Game Skins")
	refreshGridsAndSummary()
	refreshPreview()

	-- Start live client watchers
	Applier.StartWatching()
	Applier.ReapplyAllLive()

	return tab
end

function UIPanel.Cleanup()
	if UIPanel._themeUnsub then
		pcall(UIPanel._themeUnsub)
		UIPanel._themeUnsub = nil
	end
	if UIPanel._preview then
		pcall(function()
			UIPanel._preview:Destroy()
		end)
		UIPanel._preview = nil
	end
	if UIPanel._window and type(UIPanel._window.SetModuleActive) == "function" then
		pcall(function()
			UIPanel._window:SetModuleActive("Skin Changer", false)
		end)
	end
	UIPanel._window = nil
	UIPanel._state = nil
end

return UIPanel
end

-- [RUSH MODULE: skins/wraps]
__MODULES["skins/wraps"] = function(...)
-- Rush Client-Only Skin & Wrap Changer
-- Module: skins/wraps.luau
-- Curated static & animated wrap library, custom wrap studio builder, and serialization helpers.
-- STRICTLY CLIENT-ONLY: pure visual definitions, zero networking.

local Wraps = {}

Wraps.RARITY_COLORS = {
	Common = Color3.fromRGB(166, 172, 186),
	Uncommon = Color3.fromRGB(78, 204, 128),
	Rare = Color3.fromRGB(84, 190, 255),
	Epic = Color3.fromRGB(200, 132, 255),
	Legendary = Color3.fromRGB(255, 186, 92),
	Mythic = Color3.fromRGB(255, 92, 120),
	Abyssal = Color3.fromRGB(127, 96, 204),
	Limited = Color3.fromRGB(255, 161, 223),
	Animated = Color3.fromRGB(72, 232, 255),
	Custom = Color3.fromRGB(238, 126, 255),
	Default = Color3.fromRGB(132, 140, 156),
}

Wraps.MATERIAL_OPTIONS = {
	"SmoothPlastic",
	"Metal",
	"Foil",
	"Glass",
	"Ice",
	"ForceField",
	"Neon",
	"Granite",
	"Slate",
	"DiamondPlate",
	"Marble",
	"Plastic",
	"CorrodedMetal",
	"Fabric",
	"Wood",
	"Pebble",
}

Wraps.ANIMATION_MODES = {
	"None",
	"Rainbow",
	"Pulse",
	"Dual-Color Breathe",
}

function Wraps.ResolveMaterial(materialName)
	if typeof(materialName) == "EnumItem" and materialName.EnumType == Enum.Material then
		return materialName
	end
	if type(materialName) == "string" then
		local ok, mat = pcall(function()
			return Enum.Material[materialName]
		end)
		if ok and mat then
			return mat
		end
	end
	return Enum.Material.SmoothPlastic
end

function Wraps.NormalizeAssetId(raw)
	if type(raw) ~= "string" then
		return ""
	end
	local trimmed = raw:gsub("^%s+", ""):gsub("%s+$", "")
	if trimmed == "" then
		return ""
	end
	if trimmed:match("^%d+$") then
		return "rbxassetid://" .. trimmed
	end
	if trimmed:match("^rbxassetid://%d+$") then
		return trimmed
	end
	if trimmed:match("^https?://") or trimmed:match("^rbxasset://") then
		return trimmed
	end
	local digits = trimmed:match("id=(%d+)") or trimmed:match("(%d+)")
	if digits and #digits >= 5 then
		return "rbxassetid://" .. digits
	end
	return trimmed
end

function Wraps.GetRarityColor(rarity)
	return Wraps.RARITY_COLORS[rarity] or Wraps.RARITY_COLORS.Common
end

function Wraps.SerializeColor(color)
	if typeof(color) ~= "Color3" then
		return { 255, 255, 255 }
	end
	return {
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5),
	}
end

function Wraps.DeserializeColor(tbl, fallback)
	if typeof(tbl) == "Color3" then
		return tbl
	end
	if type(tbl) == "table" and type(tbl[1]) == "number" and type(tbl[2]) == "number" and type(tbl[3]) == "number" then
		return Color3.fromRGB(
			math.clamp(math.floor(tbl[1] + 0.5), 0, 255),
			math.clamp(math.floor(tbl[2] + 0.5), 0, 255),
			math.clamp(math.floor(tbl[3] + 0.5), 0, 255)
		)
	end
	return fallback or Color3.fromRGB(130, 90, 255)
end

-- Curated Static Material & Finish Wraps (12 finishes)
Wraps.STATIC_WRAPS = {
	{
		id = "wrap_obsidian_carbon",
		name = "Obsidian Carbon",
		subtitle = "Forged dark carbon alloy",
		category = "Material",
		rarity = "Epic",
		source = "curated",
		color = Color3.fromRGB(24, 26, 33),
		secondaryColor = Color3.fromRGB(64, 72, 92),
		material = "DiamondPlate",
		reflectance = 0.22,
		transparency = 0,
		animated = false,
	},
	{
		id = "wrap_matte_stealth",
		name = "Matte Stealth",
		subtitle = "Zero-glare tactical obsidian",
		category = "Material",
		rarity = "Rare",
		source = "curated",
		color = Color3.fromRGB(26, 28, 32),
		secondaryColor = Color3.fromRGB(52, 56, 64),
		material = "SmoothPlastic",
		reflectance = 0,
		transparency = 0,
		animated = false,
	},
	{
		id = "wrap_liquid_chrome",
		name = "Liquid Chrome",
		subtitle = "Mirror-polished silver finish",
		category = "Metallic",
		rarity = "Legendary",
		source = "curated",
		color = Color3.fromRGB(228, 234, 246),
		secondaryColor = Color3.fromRGB(154, 170, 198),
		material = "SmoothPlastic",
		reflectance = 0.92,
		transparency = 0,
		animated = false,
	},
	{
		id = "wrap_brushed_gold",
		name = "Brushed Gold",
		subtitle = "24K luxury brushed bullion",
		category = "Metallic",
		rarity = "Legendary",
		source = "curated",
		color = Color3.fromRGB(238, 190, 68),
		secondaryColor = Color3.fromRGB(164, 118, 24),
		material = "Metal",
		reflectance = 0.4,
		transparency = 0,
		animated = false,
	},
	{
		id = "wrap_crimson_anodized",
		name = "Crimson Anodized",
		subtitle = "Metallic anodized ruby coat",
		category = "Metallic",
		rarity = "Epic",
		source = "curated",
		color = Color3.fromRGB(188, 28, 48),
		secondaryColor = Color3.fromRGB(102, 14, 28),
		material = "Foil",
		reflectance = 0.34,
		transparency = 0,
		animated = false,
	},
	{
		id = "wrap_sapphire_crystal",
		name = "Sapphire Crystal",
		subtitle = "Faceted deep cobalt glass",
		category = "Crystal",
		rarity = "Epic",
		source = "curated",
		color = Color3.fromRGB(38, 112, 248),
		secondaryColor = Color3.fromRGB(118, 200, 255),
		material = "Glass",
		reflectance = 0.48,
		transparency = 0.12,
		animated = false,
	},
	{
		id = "wrap_holographic_forcefield",
		name = "Holographic ForceField",
		subtitle = "Translucent holo-energy shell",
		category = "Exotic",
		rarity = "Mythic",
		source = "curated",
		color = Color3.fromRGB(92, 212, 255),
		secondaryColor = Color3.fromRGB(174, 104, 255),
		material = "ForceField",
		reflectance = 0.25,
		transparency = 0,
		animated = false,
	},
	{
		id = "wrap_cyber_neon",
		name = "Cyber Neon",
		subtitle = "High-voltage neon glow",
		category = "Exotic",
		rarity = "Epic",
		source = "curated",
		color = Color3.fromRGB(242, 48, 168),
		secondaryColor = Color3.fromRGB(48, 232, 255),
		material = "Neon",
		reflectance = 0,
		transparency = 0,
		animated = false,
	},
	{
		id = "wrap_emerald_glass",
		name = "Emerald Glass",
		subtitle = "Lustrous jewel emerald finish",
		category = "Crystal",
		rarity = "Rare",
		source = "curated",
		color = Color3.fromRGB(26, 202, 122),
		secondaryColor = Color3.fromRGB(122, 255, 198),
		material = "Glass",
		reflectance = 0.42,
		transparency = 0.14,
		animated = false,
	},
	{
		id = "wrap_damascus_slate",
		name = "Damascus Slate",
		subtitle = "Pattern-welded steel slate",
		category = "Material",
		rarity = "Rare",
		source = "curated",
		color = Color3.fromRGB(88, 96, 114),
		secondaryColor = Color3.fromRGB(156, 168, 190),
		material = "Granite",
		reflectance = 0.24,
		transparency = 0,
		animated = false,
	},
	{
		id = "wrap_arctic_pearl",
		name = "Arctic Pearl",
		subtitle = "Luminous polar frost coat",
		category = "Crystal",
		rarity = "Epic",
		source = "curated",
		color = Color3.fromRGB(224, 240, 255),
		secondaryColor = Color3.fromRGB(148, 204, 248),
		material = "Ice",
		reflectance = 0.36,
		transparency = 0,
		animated = false,
	},
	{
		id = "wrap_rose_gold",
		name = "Rose Gold",
		subtitle = "Warm satin copper-gold",
		category = "Metallic",
		rarity = "Legendary",
		source = "curated",
		color = Color3.fromRGB(234, 162, 152),
		secondaryColor = Color3.fromRGB(178, 102, 102),
		material = "Foil",
		reflectance = 0.38,
		transparency = 0,
		animated = false,
	},
}

-- Curated Animated Client Wraps (6 reactive wraps driven smoothly on RenderStepped)
Wraps.ANIMATED_WRAPS = {
	{
		id = "wrap_anim_prismatic_rgb",
		name = "Prismatic RGB Flow",
		subtitle = "Cascading full-spectrum metallic flow",
		category = "Animated",
		rarity = "Animated",
		source = "curated",
		color = Color3.fromRGB(255, 72, 164),
		secondaryColor = Color3.fromRGB(64, 224, 255),
		material = "Foil",
		reflectance = 0.38,
		transparency = 0,
		animated = true,
		animMode = "Rainbow",
		animSpeed = 0.45,
		phaseSpread = 0.055,
	},
	{
		id = "wrap_anim_plasma_pulse",
		name = "Plasma Pulse",
		subtitle = "Electric magenta-cyan plasma surge",
		category = "Animated",
		rarity = "Animated",
		source = "curated",
		color = Color3.fromRGB(240, 46, 178),
		secondaryColor = Color3.fromRGB(36, 226, 255),
		material = "Neon",
		reflectance = 0.1,
		transparency = 0,
		animated = true,
		animMode = "Pulse",
		animSpeed = 1.6,
		phaseSpread = 0.12,
	},
	{
		id = "wrap_anim_violet_nebula",
		name = "Violet Nebula Shift",
		subtitle = "Deep cosmic indigo & orchid drift",
		category = "Animated",
		rarity = "Animated",
		source = "curated",
		color = Color3.fromRGB(84, 48, 224),
		secondaryColor = Color3.fromRGB(204, 96, 255),
		tertiaryColor = Color3.fromRGB(38, 146, 255),
		material = "ForceField",
		reflectance = 0.2,
		transparency = 0,
		animated = true,
		animMode = "Nebula",
		animSpeed = 0.85,
		phaseSpread = 0.08,
	},
	{
		id = "wrap_anim_matrix_shimmer",
		name = "Matrix Shimmer",
		subtitle = "Emerald digital energy cascade",
		category = "Animated",
		rarity = "Animated",
		source = "curated",
		color = Color3.fromRGB(16, 128, 58),
		secondaryColor = Color3.fromRGB(78, 255, 142),
		material = "ForceField",
		reflectance = 0.15,
		transparency = 0,
		animated = true,
		animMode = "Pulse",
		animSpeed = 2.1,
		phaseSpread = 0.16,
	},
	{
		id = "wrap_anim_sunset_wave",
		name = "Sunset Wave",
		subtitle = "Molten coral, amber & rose tide",
		category = "Animated",
		rarity = "Animated",
		source = "curated",
		color = Color3.fromRGB(255, 92, 74),
		secondaryColor = Color3.fromRGB(255, 198, 64),
		tertiaryColor = Color3.fromRGB(224, 56, 138),
		material = "Foil",
		reflectance = 0.36,
		transparency = 0,
		animated = true,
		animMode = "Nebula",
		animSpeed = 0.95,
		phaseSpread = 0.09,
	},
	{
		id = "wrap_anim_glacial_breath",
		name = "Glacial Breath",
		subtitle = "Crystalline frost-to-sapphire shimmer",
		category = "Animated",
		rarity = "Animated",
		source = "curated",
		color = Color3.fromRGB(218, 244, 255),
		secondaryColor = Color3.fromRGB(48, 166, 255),
		material = "Ice",
		reflectance = 0.42,
		transparency = 0,
		animated = true,
		animMode = "Dual-Color Breathe",
		animSpeed = 1.0,
		phaseSpread = 0.07,
	},
}

-- Build fast lookup dictionary for curated wraps
Wraps._byId = {}
Wraps.ALL_CURATED = {}

for _, wrap in ipairs(Wraps.STATIC_WRAPS) do
	Wraps._byId[wrap.id] = wrap
	table.insert(Wraps.ALL_CURATED, wrap)
end

for _, wrap in ipairs(Wraps.ANIMATED_WRAPS) do
	Wraps._byId[wrap.id] = wrap
	table.insert(Wraps.ALL_CURATED, wrap)
end

function Wraps.GetCuratedById(id)
	return Wraps._byId[id]
end

function Wraps.GetDefaultCustomStudioConfig()
	return {
		name = "Custom Studio Wrap",
		primaryColor = Color3.fromRGB(132, 86, 255),
		secondaryColor = Color3.fromRGB(58, 224, 255),
		material = "Foil",
		materialVariant = "None",
		reflectance = 0.32,
		transparency = 0,
		animMode = "None",
		animSpeed = 1.0,
		textureId = "",
		studsPerTile = 2.0,
	}
end

function Wraps.BuildCustomWrapDef(studioCfg)
	local cfg = studioCfg or Wraps.GetDefaultCustomStudioConfig()
	local primary = Wraps.DeserializeColor(cfg.primaryColor, Color3.fromRGB(132, 86, 255))
	local secondary = Wraps.DeserializeColor(cfg.secondaryColor, Color3.fromRGB(58, 224, 255))
	local animMode = cfg.animMode or "None"
	local isAnimated = animMode ~= "None" and animMode ~= ""
	local normalizedTex = Wraps.NormalizeAssetId(cfg.textureId or "")
	local matVariant = (type(cfg.materialVariant) == "string" and cfg.materialVariant ~= "None") and cfg.materialVariant or ""

	return {
		id = "custom_studio",
		name = (type(cfg.name) == "string" and cfg.name ~= "") and cfg.name or "Custom Studio Wrap",
		subtitle = isAnimated and ("Custom • " .. animMode) or ("Custom • " .. (matVariant ~= "" and matVariant or tostring(cfg.material or "SmoothPlastic"))),
		category = "Custom",
		rarity = isAnimated and "Animated" or "Custom",
		source = "custom_studio",
		color = primary,
		secondaryColor = secondary,
		material = cfg.material or "SmoothPlastic",
		materialVariant = matVariant,
		reflectance = math.clamp(tonumber(cfg.reflectance) or 0, 0, 1),
		transparency = math.clamp(tonumber(cfg.transparency) or 0, 0, 0.85),
		animated = isAnimated,
		animMode = animMode,
		animSpeed = math.clamp(tonumber(cfg.animSpeed) or 1.0, 0.1, 5.0),
		phaseSpread = 0.08,
		textureId = normalizedTex,
		studsPerTile = math.clamp(tonumber(cfg.studsPerTile) or 2.0, 0.25, 16),
	}
end

function Wraps.SerializeCustomStudioConfig(cfg)
	local c = cfg or Wraps.GetDefaultCustomStudioConfig()
	return {
		name = c.name or "Custom Studio Wrap",
		primaryColor = Wraps.SerializeColor(c.primaryColor),
		secondaryColor = Wraps.SerializeColor(c.secondaryColor),
		material = c.material or "Foil",
		materialVariant = c.materialVariant or "None",
		reflectance = tonumber(c.reflectance) or 0.32,
		transparency = tonumber(c.transparency) or 0,
		animMode = c.animMode or "None",
		animSpeed = tonumber(c.animSpeed) or 1.0,
		textureId = tostring(c.textureId or ""),
		studsPerTile = tonumber(c.studsPerTile) or 2.0,
	}
end

function Wraps.DeserializeCustomStudioConfig(data)
	local def = Wraps.GetDefaultCustomStudioConfig()
	if type(data) ~= "table" then
		return def
	end
	def.name = (type(data.name) == "string" and data.name ~= "") and data.name or def.name
	def.primaryColor = Wraps.DeserializeColor(data.primaryColor, def.primaryColor)
	def.secondaryColor = Wraps.DeserializeColor(data.secondaryColor, def.secondaryColor)
	def.material = type(data.material) == "string" and data.material or def.material
	def.materialVariant = type(data.materialVariant) == "string" and data.materialVariant or def.materialVariant
	def.reflectance = math.clamp(tonumber(data.reflectance) or def.reflectance, 0, 1)
	def.transparency = math.clamp(tonumber(data.transparency) or def.transparency, 0, 0.85)
	def.animMode = type(data.animMode) == "string" and data.animMode or def.animMode
	def.animSpeed = math.clamp(tonumber(data.animSpeed) or def.animSpeed, 0.1, 5.0)
	def.textureId = type(data.textureId) == "string" and data.textureId or def.textureId
	def.studsPerTile = math.clamp(tonumber(data.studsPerTile) or def.studsPerTile, 0.25, 16)
	return def
end

-- Evaluates dynamic color & reflectance for an animated (or static) wrap at elapsedTime.
-- partIndex allows smooth cascading gradients across multi-part weapon meshes.
function Wraps.Evaluate(wrapDef, elapsedTime, partIndex)
	if not wrapDef then
		return Color3.fromRGB(255, 255, 255), 0, 0
	end

	local baseColor = wrapDef.color or Color3.fromRGB(255, 255, 255)
	local secColor = wrapDef.secondaryColor or baseColor
	local baseRefl = wrapDef.reflectance or 0
	local baseTrans = wrapDef.transparency or 0

	if not wrapDef.animated then
		return baseColor, baseRefl, baseTrans
	end

	local t = (elapsedTime or 0) * (wrapDef.animSpeed or 1.0)
	local phase = ((partIndex or 1) - 1) * (wrapDef.phaseSpread or 0.08)
	local mode = wrapDef.animMode or "Pulse"

	if mode == "Rainbow" then
		local hue = (t * 0.22 + phase) % 1
		local color = Color3.fromHSV(hue, 0.88, 1.0)
		local refl = math.clamp(baseRefl + math.sin(t * 2 + phase * 6) * 0.08, 0, 1)
		return color, refl, baseTrans
	elseif mode == "Pulse" then
		local wave = 0.5 + 0.5 * math.sin(t * 2.6 + phase * 6.283185)
		-- Sharpen pulse slightly for crisp plasma/matrix energy
		local alpha = wave * wave * (3 - 2 * wave)
		local color = baseColor:Lerp(secColor, alpha)
		local refl = math.clamp(baseRefl + alpha * 0.14, 0, 1)
		return color, refl, baseTrans
	elseif mode == "Dual-Color Breathe" then
		local wave = 0.5 + 0.5 * math.cos(t * 1.8 + phase * 3.14159)
		local color = baseColor:Lerp(secColor, wave)
		local refl = math.clamp(baseRefl + (0.5 - math.abs(wave - 0.5)) * 0.18, 0, 1)
		return color, refl, baseTrans
	elseif mode == "Nebula" then
		local tri = wrapDef.tertiaryColor or secColor
		local cycle = (t * 0.45 + phase) % 3
		local color
		if cycle < 1 then
			color = baseColor:Lerp(secColor, cycle)
		elseif cycle < 2 then
			color = secColor:Lerp(tri, cycle - 1)
		else
			color = tri:Lerp(baseColor, cycle - 2)
		end
		local refl = math.clamp(baseRefl + math.sin(t * 1.5 + phase * 4) * 0.08, 0, 1)
		return color, refl, baseTrans
	end

	return baseColor, baseRefl, baseTrans
end

-- Pro 3-Zone WrapGroup evaluator (Group 1 = Primary, Group 2 = Secondary/Contrast, Group 3 = Accent/Trim)
-- Supports WrapInverted (swaps Group 1 <-> Group 2) for both static and animated wraps!
function Wraps.EvaluateGroup(wrapDef, elapsedTime, partIndex, wrapGroup, inverted)
	local group = tonumber(wrapGroup) or 1
	if inverted then
		if group == 1 then
			group = 2
		elseif group == 2 then
			group = 1
		end
	end

	if not wrapDef then
		return Color3.fromRGB(255, 255, 255), 0, 0
	end

	if not wrapDef.animated then
		local primary = wrapDef.color or Color3.fromRGB(255, 255, 255)
		local secondary = wrapDef.secondaryColor or primary:Lerp(Color3.fromRGB(20, 22, 30), 0.45)
		local baseRefl = wrapDef.reflectance or 0
		local baseTrans = wrapDef.transparency or 0

		if group == 2 then
			return secondary, math.clamp(baseRefl * 0.75, 0, 1), baseTrans
		elseif group == 3 then
			local accent = secondary:Lerp(Color3.fromRGB(255, 255, 255), 0.22)
			return accent, math.clamp(baseRefl + 0.15, 0, 1), baseTrans
		end
		return primary, baseRefl, baseTrans
	end

	-- Animated multi-zone offset so receivers, mags & accent bolts pulse in harmony
	local groupOffset = (group == 2 and 3.5) or (group == 3 and 7.0) or 0
	local col, refl, trans = Wraps.Evaluate(wrapDef, elapsedTime, (partIndex or 1) + groupOffset)
	if group == 2 then
		col = col:Lerp(Color3.fromRGB(18, 20, 28), 0.28)
	elseif group == 3 then
		col = col:Lerp(Color3.fromRGB(255, 255, 255), 0.18)
	end
	return col, refl, trans
end

return Wraps
end

-- [RUSH MODULE: ui/animations]
__MODULES["ui/animations"] = function(...)
-- src/ui/animations.luau
-- Quint / Exponential TweenService micro-interaction engine with speed modes
-- and automatic tween conflict cancellation.

local requireModule = _G.__RUSH_REQUIRE
local Utils = requireModule("ui/utils")

local Animations = {}
Animations.__index = Animations

local SPEED_MULTIPLIERS = {
	Snappy = 0.65,
	Smooth = 1.0,
	Instant = 0.0,
}

function Animations.New(themeManager)
	return setmetatable({
		_theme = themeManager,
		_active = setmetatable({}, { __mode = "k" }),
	}, Animations)
end

function Animations:GetMultiplier()
	local speed = self._theme and self._theme:Get().animSpeed or "Smooth"
	return SPEED_MULTIPLIERS[speed] or 1.0
end

function Animations:Duration(baseSeconds)
	local mult = self:GetMultiplier()
	if mult <= 0 then
		return 0
	end
	return math.max(0.04, (baseSeconds or 0.22) * mult)
end

function Animations:Cancel(instance, group)
	local map = self._active[instance]
	if not map then
		return
	end
	local g = group or "__default"
	local prev = map[g]
	if prev then
		pcall(function()
			prev:Cancel()
		end)
		map[g] = nil
	end
end

function Animations:Tween(instance, props, baseDuration, style, direction, group)
	if not instance or not props then
		return nil
	end
	local dur = self:Duration(baseDuration or 0.22)
	self:Cancel(instance, group)

	if dur <= 0 then
		for k, v in pairs(props) do
			pcall(function()
				instance[k] = v
			end)
		end
		return nil
	end

	local info = TweenInfo.new(
		dur,
		style or Enum.EasingStyle.Quint,
		direction or Enum.EasingDirection.Out
	)
	local ok, tween = pcall(function()
		return Utils.TweenService:Create(instance, info, props)
	end)
	if not ok or not tween then
		for k, v in pairs(props) do
			pcall(function()
				instance[k] = v
			end)
		end
		return nil
	end

	local map = self._active[instance]
	if not map then
		map = {}
		self._active[instance] = map
	end
	local g = group or "__default"
	map[g] = tween
	tween:Play()
	return tween
end

function Animations:SpringToggleKnob(knob, targetPos)
	return self:Tween(
		knob,
		{ Position = targetPos },
		0.22,
		Enum.EasingStyle.Back,
		Enum.EasingDirection.Out,
		"knob"
	)
end

function Animations:PressBounce(uiScale, baseScale)
	if not uiScale then
		return
	end
	local b = baseScale or 1
	local dur = self:Duration(0.11)
	if dur <= 0 then
		return
	end
	local tDown = self:Tween(uiScale, { Scale = b * 0.96 }, 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, "press")
	if tDown then
		tDown.Completed:Once(function()
			self:Tween(uiScale, { Scale = b }, 0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "press")
		end)
	end
end

function Animations:AnimateWindowOpen(windowFrame, uiScale, targetScale, blurEffect, blurSize)
	windowFrame.Visible = true
	local dur = self:Duration(0.28)
	if dur <= 0 then
		uiScale.Scale = targetScale
		if blurEffect then
			blurEffect.Size = blurSize or 0
		end
		return
	end

	uiScale.Scale = targetScale * 0.93
	self:Tween(uiScale, { Scale = targetScale }, 0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "winOpen")
	if blurEffect then
		self:Tween(blurEffect, { Size = blurSize or 0 }, 0.30, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "blur")
	end
end

function Animations:AnimateWindowClose(windowFrame, uiScale, targetScale, blurEffect, onFinished)
	local dur = self:Duration(0.20)
	if dur <= 0 then
		windowFrame.Visible = false
		if blurEffect then
			blurEffect.Size = 0
		end
		if onFinished then
			onFinished()
		end
		return
	end

	if blurEffect then
		self:Tween(blurEffect, { Size = 0 }, 0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, "blur")
	end
	local t = self:Tween(uiScale, { Scale = targetScale * 0.94 }, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In, "winOpen")
	if t then
		t.Completed:Once(function(playbackState)
			if playbackState == Enum.PlaybackState.Completed then
				windowFrame.Visible = false
				if onFinished then
					onFinished()
				end
			end
		end)
	else
		windowFrame.Visible = false
		if onFinished then
			onFinished()
		end
	end
end

function Animations:Destroy()
	for _, map in pairs(self._active) do
		for _, tween in pairs(map) do
			pcall(function()
				tween:Cancel()
			end)
		end
	end
	self._active = {}
end

return Animations
end

-- [RUSH MODULE: ui/components]
__MODULES["ui/components"] = function(...)
-- src/ui/components.luau
-- Complete luxury obsidian-glass component library:
-- Section, Toggle, Slider, Dropdown (overlay portal), ColorPicker (HSV studio overlay),
-- Keybind (press & hold modes), Button, ButtonRow, Input, Label, Divider,
-- Segmented (animated sliding pill), CustomFrame, and CardGrid (search + filter + 3D/image/swatch cards).

local requireModule = _G.__RUSH_REQUIRE
local Utils = requireModule("ui/utils")

local Components = {}

--------------------------------------------------------------------------------
-- Shared Helpers
--------------------------------------------------------------------------------
local function normalizeOption(opt)
	if type(opt) == "table" then
		local id = tostring(opt.id or opt.label or opt.value or "")
		return {
			id = id,
			label = tostring(opt.label or opt.id or ""),
			subtitle = opt.subtitle and tostring(opt.subtitle) or nil,
			badge = opt.badge and tostring(opt.badge) or nil,
			badgeColor = opt.badgeColor,
			raw = opt,
		}
	end
	local s = tostring(opt)
	return {
		id = s,
		label = s,
		subtitle = nil,
		badge = nil,
		badgeColor = nil,
		raw = opt,
	}
end

local function createPillBadge(parent, text, color, theme, zIndex)
	local badge = Utils.Create("Frame", {
		Name = "Badge",
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 18),
		BackgroundColor3 = color or theme:Get().primary,
		BackgroundTransparency = 0.84,
		ZIndex = zIndex or 12,
		Parent = parent,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = badge })
	local stroke = Utils.Create("UIStroke", {
		Color = color or theme:Get().primary,
		Thickness = 1,
		Transparency = 0.55,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = badge,
	})
	Utils.Create("UIPadding", {
		PaddingLeft = UDim.new(0, 7),
		PaddingRight = UDim.new(0, 7),
		Parent = badge,
	})
	local lbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 18),
		Text = tostring(text),
		TextColor3 = color or theme:Get().primary,
		TextSize = 10,
		ZIndex = (zIndex or 12) + 1,
		Parent = badge,
	})
	theme:Bind(lbl, function(l, s)
		Utils.ApplyFont(l, s.fontFamily, "Bold")
		if not color then
			l.TextColor3 = s.primary
			badge.BackgroundColor3 = s.primary
			stroke.Color = s.primary
		end
	end)
	return badge, lbl, stroke
end

local function mountPreviewModel(parent, modelOrFn, zIndex)
	local ok, vp = pcall(function()
		local source = nil
		if type(modelOrFn) == "function" then
			source = modelOrFn()
		elseif typeof(modelOrFn) == "Instance" then
			source = modelOrFn:Clone()
		end
		if typeof(source) ~= "Instance" then
			return nil
		end

		-- Strip scripts/sounds from cloned preview safely
		for _, desc in ipairs(source:GetDescendants()) do
			if desc:IsA("BaseScript") or desc:IsA("Sound") then
				desc:Destroy()
			end
		end

		local viewport = Utils.Create("ViewportFrame", {
			Name = "ModelPreview",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Ambient = Color3.fromRGB(165, 175, 200),
			LightColor = Color3.fromRGB(255, 255, 255),
			LightDirection = Vector3.new(-1, -1.3, -1),
			ZIndex = zIndex or 14,
			Parent = parent,
		})

		local world = Instance.new("WorldModel")
		world.Parent = viewport
		source.Parent = world

		local center = Vector3.new(0, 0, 0)
		local size = Vector3.new(2, 2, 2)
		if source:IsA("Model") then
			local cf, bbSize = source:GetBoundingBox()
			center = cf.Position
			size = bbSize
		elseif source:IsA("BasePart") then
			center = source.Position
			size = source.Size
		else
			local part = source:FindFirstChildWhichIsA("BasePart", true)
			if part then
				center = part.Position
				size = part.Size
			end
		end

		local maxDim = math.max(size.X, size.Y, size.Z, 0.5)
		local dist = maxDim * 1.48
		local cam = Instance.new("Camera")
		cam.FieldOfView = 38
		cam.CFrame = CFrame.lookAt(center + Vector3.new(dist * 0.72, dist * 0.34, dist * 0.72), center)
		cam.Parent = viewport
		viewport.CurrentCamera = cam

		return viewport
	end)
	if ok and vp then
		return vp
	end
	return nil
end

--------------------------------------------------------------------------------
-- Section Builder
--------------------------------------------------------------------------------
local Section = {}
Section.__index = Section

function Components.CreateSection(window, parentContainer, opts)
	opts = opts or {}
	local theme = window._theme
	local anim = window._anim
	local maid = window._maid

	local card = Utils.Create("Frame", {
		Name = "Section_" .. tostring(opts.title or "Group"),
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		ClipsDescendants = false,
		ZIndex = 10,
		Parent = parentContainer,
	})

	local corner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.95), Parent = card })
	theme:BindCorner(corner, 0.95)

	local stroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = card,
	})
	theme:BindStroke(stroke, "default", 0.68)
	local strokeGrad = Utils.Create("UIGradient", { Rotation = 45, Parent = stroke })
	theme:Bind(strokeGrad, function(g, _, tm)
		g.Color = tm:GetBorderGradientSequence()
	end)

	theme:Bind(card, function(f, s, tm)
		f.BackgroundColor3 = s.card
		f.BackgroundTransparency = tm:GetSurfaceTransparency("card")
	end)

	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 0),
		Parent = card,
	})

	-- Section Header
	local collapsible = opts.collapsible == true
	local isCollapsed = opts.collapsed == true

	local headerBtn = Utils.Create(collapsible and "TextButton" or "Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 1,
		ZIndex = 11,
		Parent = card,
	})
	if collapsible then
		headerBtn.Text = ""
		headerBtn.AutoButtonColor = false
	end

	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		Parent = headerBtn,
	})

	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 3),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = headerBtn,
	})

	local topRow = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = 1,
		ZIndex = 12,
		Parent = headerBtn,
	})

	-- Accent indicator bar beside title
	local accentPill = Utils.Create("Frame", {
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(3, 14),
		Position = UDim2.new(0, 0, 0.5, -7),
		ZIndex = 13,
		Parent = topRow,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = accentPill })
	local accentGrad = Utils.Create("UIGradient", { Rotation = 90, Parent = accentPill })
	theme:Bind(accentPill, function(f, s)
		f.BackgroundColor3 = s.accentGradient and Color3.new(1, 1, 1) or s.primary
	end)
	theme:BindAccentGradient(accentGrad)

	local rightGroup = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		ZIndex = 12,
		Parent = topRow,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = rightGroup,
	})

	if opts.badge and tostring(opts.badge) ~= "" then
		local b = createPillBadge(rightGroup, opts.badge, opts.badgeColor, theme, 13)
		b.LayoutOrder = 1
	end

	local chevronLbl = nil
	if collapsible then
		chevronLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(18, 18),
			Text = isCollapsed and "▸" or "▾",
			TextSize = 13,
			LayoutOrder = 2,
			ZIndex = 13,
			Parent = rightGroup,
		})
		theme:BindText(chevronLbl, "textMuted", "Bold")
	end

	local titleLbl = Utils.Create("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -90, 1, 0),
		Text = tostring(opts.title or "Section"),
		TextSize = 13.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 13,
		Parent = topRow,
	})
	theme:BindText(titleLbl, "text", "SemiBold")

	if opts.description and tostring(opts.description) ~= "" then
		local descLbl = Utils.Create("TextLabel", {
			Name = "Description",
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.description),
			TextSize = 11.5,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 2,
			ZIndex = 12,
			Parent = headerBtn,
		})
		theme:BindText(descLbl, "textMuted", "Regular")
	end

	-- Hairline divider between header & body
	local sepWrap = Utils.Create("Frame", {
		Name = "HeaderDivider",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 1),
		LayoutOrder = 2,
		Visible = not isCollapsed,
		ZIndex = 11,
		Parent = card,
	})
	local sepLine = Utils.Create("Frame", {
		BorderSizePixel = 0,
		BackgroundTransparency = 0.65,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -28, 1, 0),
		ZIndex = 12,
		Parent = sepWrap,
	})
	theme:BindProps(sepLine, { BackgroundColor3 = "border" })

	-- Body stack
	local body = Utils.Create("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 3,
		Visible = not isCollapsed,
		ZIndex = 11,
		Parent = card,
	})
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 13),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		Parent = body,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 9),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = body,
	})

	if collapsible then
		maid:Connect(headerBtn.MouseButton1Click, function()
			window:PlaySound("click")
			isCollapsed = not isCollapsed
			body.Visible = not isCollapsed
			sepWrap.Visible = not isCollapsed
			if chevronLbl then
				chevronLbl.Text = isCollapsed and "▸" or "▾"
			end
		end)
	end

	local self = setmetatable({
		_window = window,
		_theme = theme,
		_anim = anim,
		_maid = maid,
		_card = card,
		_body = body,
		_order = 0,
	}, Section)

	return self
end

function Section:_nextOrder()
	self._order = self._order + 1
	return self._order
end

function Section:SetVisible(visible)
	self._card.Visible = visible == true
end

function Section:Destroy()
	self._card:Destroy()
end

--------------------------------------------------------------------------------
-- 1. AddToggle
--------------------------------------------------------------------------------
function Section:AddToggle(opts)
	opts = opts or {}
	local theme = self._theme
	local anim = self._anim
	local maid = self._maid
	local value = opts.default == true

	local row = Utils.Create("TextButton", {
		Name = "Toggle_" .. tostring(opts.id or opts.title or "Item"),
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	local rowCorner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.6), Parent = row })
	theme:BindCorner(rowCorner, 0.6)
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		Parent = row,
	})

	local textStack = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -56, 0, 0),
		ZIndex = 13,
		Parent = row,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = textStack,
	})

	local titleLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Text = tostring(opts.title or "Toggle"),
		TextSize = 12.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		LayoutOrder = 1,
		ZIndex = 13,
		Parent = textStack,
	})
	theme:BindText(titleLbl, "text", "Medium")

	if opts.description and tostring(opts.description) ~= "" then
		local descLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.description),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 2,
			ZIndex = 13,
			Parent = textStack,
		})
		theme:BindText(descLbl, "textMuted", "Regular")
	end

	-- Pill Switch Track
	local track = Utils.Create("Frame", {
		Name = "Track",
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(42, 22),
		ZIndex = 13,
		Parent = row,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = track })
	local trackStroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = track,
	})
	local trackGrad = Utils.Create("UIGradient", {
		Rotation = 15,
		Enabled = false,
		Parent = track,
	})

	local knob = Utils.Create("Frame", {
		Name = "Knob",
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(16, 16),
		Position = UDim2.fromOffset(3, 3),
		BackgroundColor3 = Color3.fromRGB(245, 247, 255),
		ZIndex = 14,
		Parent = track,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = knob })

	local function renderVisual(animate)
		local s = theme:Get()
		local targetKnobPos = value and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
		local targetBg = value and (s.accentGradient and Color3.new(1, 1, 1) or s.primary) or s.inputBg
		local targetStroke = value and s.primary or s.border
		local targetStrokeAlpha = value and 0.25 or theme:GetStrokeTransparency(0.65)
		local targetKnobColor = value and Color3.fromRGB(255, 255, 255) or s.textMuted

		trackGrad.Enabled = value and s.accentGradient == true
		trackGrad.Color = theme:GetAccentSequence()

		if animate then
			anim:SpringToggleKnob(knob, targetKnobPos)
			anim:Tween(track, { BackgroundColor3 = targetBg }, 0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "bg")
			anim:Tween(trackStroke, { Color = targetStroke, Transparency = targetStrokeAlpha }, 0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "st")
			anim:Tween(knob, { BackgroundColor3 = targetKnobColor }, 0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "kc")
		else
			knob.Position = targetKnobPos
			track.BackgroundColor3 = targetBg
			trackStroke.Color = targetStroke
			trackStroke.Transparency = targetStrokeAlpha
			knob.BackgroundColor3 = targetKnobColor
		end
	end

	theme:Bind(track, function()
		renderVisual(false)
	end)

	local function setValue(newVal, silent)
		local boolVal = newVal == true
		if boolVal == value and silent then
			renderVisual(false)
			return
		end
		value = boolVal
		renderVisual(true)
		if not silent and type(opts.callback) == "function" then
			Utils.SafeCall("Toggle:" .. tostring(opts.title), opts.callback, value)
		end
	end

	maid:Connect(row.MouseEnter, function()
		row.BackgroundColor3 = theme:Get().hoverBg
		anim:Tween(row, { BackgroundTransparency = 0.72 }, 0.14)
	end)
	maid:Connect(row.MouseLeave, function()
		anim:Tween(row, { BackgroundTransparency = 1 }, 0.16)
	end)
	maid:Connect(row.MouseButton1Click, function()
		self._window:PlaySound("toggle")
		setValue(not value, false)
	end)

	renderVisual(false)

	return {
		Frame = row,
		Set = function(_, v, silent)
			setValue(v, silent)
		end,
		Get = function()
			return value
		end,
		SetVisible = function(_, vis)
			row.Visible = vis == true
		end,
		Destroy = function()
			row:Destroy()
		end,
	}
end

--------------------------------------------------------------------------------
-- 2. AddSlider
--------------------------------------------------------------------------------
function Section:AddSlider(opts)
	opts = opts or {}
	local theme = self._theme
	local anim = self._anim
	local maid = self._maid

	local minVal = tonumber(opts.min) or 0
	local maxVal = tonumber(opts.max) or 100
	if maxVal <= minVal then
		maxVal = minVal + 1
	end
	local step = tonumber(opts.step) or 1
	local decimals = opts.decimals ~= nil and tonumber(opts.decimals) or Utils.InferDecimals(step)
	local suffix = opts.suffix or ""
	local value = Utils.RoundStep(tonumber(opts.default) or minVal, step, minVal, maxVal)

	local container = Utils.Create("Frame", {
		Name = "Slider_" .. tostring(opts.id or opts.title or "Item"),
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		Parent = container,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = container,
	})

	local header = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 1,
		ZIndex = 13,
		Parent = container,
	})

	local titleLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -82, 0, 0),
		Text = tostring(opts.title or "Slider"),
		TextSize = 12.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		ZIndex = 13,
		Parent = header,
	})
	theme:BindText(titleLbl, "text", "Medium")

	local valPill = Utils.Create("Frame", {
		Name = "ValuePill",
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, -1),
		ZIndex = 13,
		Parent = header,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = valPill })
	local valStroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = valPill,
	})
	theme:BindStroke(valStroke, "subtle", 0.72)
	theme:BindProps(valPill, { BackgroundColor3 = "inputBg" })
	Utils.Create("UIPadding", {
		PaddingLeft = UDim.new(0, 7),
		PaddingRight = UDim.new(0, 7),
		Parent = valPill,
	})

	local valLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		Text = Utils.FormatNumber(value, decimals, suffix),
		TextSize = 11,
		ZIndex = 14,
		Parent = valPill,
	})
	theme:BindText(valLbl, "primary", "Medium", true)

	if opts.description and tostring(opts.description) ~= "" then
		local descLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.description),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 2,
			ZIndex = 13,
			Parent = container,
		})
		theme:BindText(descLbl, "textMuted", "Regular")
	end

	-- Interactive Hitbox Track
	local hitArea = Utils.Create("TextButton", {
		Name = "HitArea",
		AutoButtonColor = false,
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = 3,
		ZIndex = 13,
		Parent = container,
	})

	local rail = Utils.Create("Frame", {
		Name = "Rail",
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 6),
		ZIndex = 14,
		Parent = hitArea,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = rail })
	local railStroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = rail,
	})
	theme:BindProps(rail, { BackgroundColor3 = "inputBg" })
	theme:BindStroke(railStroke, "subtle", 0.72)

	local fill = Utils.Create("Frame", {
		Name = "Fill",
		BorderSizePixel = 0,
		Size = UDim2.new(0, 0, 1, 0),
		ZIndex = 15,
		Parent = rail,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = fill })
	local fillGrad = Utils.Create("UIGradient", { Rotation = 0, Parent = fill })
	theme:Bind(fill, function(f, s)
		f.BackgroundColor3 = s.accentGradient and Color3.new(1, 1, 1) or s.primary
	end)
	theme:BindAccentGradient(fillGrad)

	local thumb = Utils.Create("Frame", {
		Name = "Thumb",
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		ZIndex = 16,
		Parent = rail,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = thumb })
	local thumbStroke = Utils.Create("UIStroke", {
		Thickness = 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = thumb,
	})
	theme:BindProps(thumbStroke, { Color = "primary" })

	local function updateVisual(animate)
		local ratio = Utils.Clamp((value - minVal) / (maxVal - minVal), 0, 1)
		valLbl.Text = Utils.FormatNumber(value, decimals, suffix)
		if animate then
			anim:Tween(fill, { Size = UDim2.new(ratio, 0, 1, 0) }, 0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "fill")
			anim:Tween(thumb, { Position = UDim2.new(ratio, 0, 0.5, 0) }, 0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "thumb")
		else
			fill.Size = UDim2.new(ratio, 0, 1, 0)
			thumb.Position = UDim2.new(ratio, 0, 0.5, 0)
		end
	end

	local function setValue(newVal, silent, animate)
		local snapped = Utils.RoundStep(tonumber(newVal) or minVal, step, minVal, maxVal)
		local changed = snapped ~= value
		value = snapped
		updateVisual(animate)
		if changed and not silent and type(opts.callback) == "function" then
			Utils.SafeCall("Slider:" .. tostring(opts.title), opts.callback, value)
		end
	end

	local dragging = false
	local function setFromX(inputX)
		local w = rail.AbsoluteSize.X
		if w <= 1 then
			return
		end
		local rel = Utils.Clamp((inputX - rail.AbsolutePosition.X) / w, 0, 1)
		local raw = minVal + rel * (maxVal - minVal)
		setValue(raw, false, false)
	end

	maid:Connect(hitArea.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			anim:Tween(thumb, { Size = UDim2.fromOffset(17, 17) }, 0.12)
			setFromX(input.Position.X)
		end
	end)

	maid:Connect(hitArea.MouseEnter, function()
		if not dragging then
			anim:Tween(thumb, { Size = UDim2.fromOffset(16, 16) }, 0.12)
		end
	end)
	maid:Connect(hitArea.MouseLeave, function()
		if not dragging then
			anim:Tween(thumb, { Size = UDim2.fromOffset(14, 14) }, 0.12)
		end
	end)

	maid:Connect(Utils.UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			setFromX(input.Position.X)
		end
	end)

	maid:Connect(Utils.UserInputService.InputEnded, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			anim:Tween(thumb, { Size = UDim2.fromOffset(14, 14) }, 0.14)
		end
	end)

	updateVisual(false)

	return {
		Frame = container,
		Set = function(_, v, silent)
			setValue(v, silent, true)
		end,
		Get = function()
			return value
		end,
		SetRange = function(_, newMin, newMax)
			minVal = tonumber(newMin) or minVal
			maxVal = tonumber(newMax) or maxVal
			if maxVal <= minVal then
				maxVal = minVal + 1
			end
			value = Utils.RoundStep(value, step, minVal, maxVal)
			updateVisual(false)
		end,
		SetVisible = function(_, vis)
			container.Visible = vis == true
		end,
		Destroy = function()
			container:Destroy()
		end,
	}
end

--------------------------------------------------------------------------------
-- 3. AddDropdown (Overlay Portal — Zero Clipping Inside ScrollFrames)
--------------------------------------------------------------------------------
function Section:AddDropdown(opts)
	opts = opts or {}
	local theme = self._theme
	local anim = self._anim
	local maid = self._maid
	local window = self._window

	local normalized = {}
	local selectedId = nil
	local selectedOpt = nil

	local function loadOptions(rawList, keepSelection)
		normalized = {}
		if type(rawList) == "table" then
			for _, item in ipairs(rawList) do
				table.insert(normalized, normalizeOption(item))
			end
		end
		if keepSelection and selectedId ~= nil then
			local found = nil
			for _, n in ipairs(normalized) do
				if n.id == selectedId then
					found = n
					break
				end
			end
			if found then
				selectedOpt = found
				return
			end
		end
		selectedOpt = nil
		selectedId = nil
	end

	loadOptions(opts.options or {}, false)
	if opts.default ~= nil then
		local want = tostring(opts.default)
		for _, n in ipairs(normalized) do
			if n.id == want or n.label == want then
				selectedId = n.id
				selectedOpt = n
				break
			end
		end
	end

	local container = Utils.Create("Frame", {
		Name = "Dropdown_" .. tostring(opts.id or opts.title or "Item"),
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 3),
		PaddingBottom = UDim.new(0, 3),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		Parent = container,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 5),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = container,
	})

	if opts.title and tostring(opts.title) ~= "" then
		local titleLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.title),
			TextSize = 12.5,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 1,
			ZIndex = 13,
			Parent = container,
		})
		theme:BindText(titleLbl, "text", "Medium")
	end

	if opts.description and tostring(opts.description) ~= "" then
		local descLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.description),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 2,
			ZIndex = 13,
			Parent = container,
		})
		theme:BindText(descLbl, "textMuted", "Regular")
	end

	local trigger = Utils.Create("TextButton", {
		Name = "Trigger",
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = 3,
		ZIndex = 13,
		Parent = container,
	})
	local trigCorner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.68), Parent = trigger })
	theme:BindCorner(trigCorner, 0.68)
	local trigStroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = trigger,
	})
	theme:BindStroke(trigStroke, "subtle", 0.64)
	theme:BindProps(trigger, { BackgroundColor3 = "inputBg" })

	local selectedLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(11, 0),
		Size = UDim2.new(1, -36, 1, 0),
		Text = "",
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 14,
		Parent = trigger,
	})
	local chevron = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		Text = "▾",
		TextSize = 12,
		ZIndex = 14,
		Parent = trigger,
	})
	theme:BindText(chevron, "textMuted", "Bold")

	local placeholder = tostring(opts.placeholder or "Select...")

	local function refreshTriggerText()
		local s = theme:Get()
		if selectedOpt then
			selectedLbl.Text = selectedOpt.label
			selectedLbl.TextColor3 = s.text
			Utils.ApplyFont(selectedLbl, s.fontFamily, "Medium")
		else
			selectedLbl.Text = placeholder
			selectedLbl.TextColor3 = s.textMuted
			Utils.ApplyFont(selectedLbl, s.fontFamily, "Regular")
		end
	end
	theme:Bind(selectedLbl, refreshTriggerText)

	local function selectOption(optObj, silent)
		if optObj == nil then
			selectedId = nil
			selectedOpt = nil
		else
			selectedId = optObj.id
			selectedOpt = optObj
		end
		refreshTriggerText()
		if not silent and selectedOpt and type(opts.callback) == "function" then
			Utils.SafeCall("Dropdown:" .. tostring(opts.title), opts.callback, selectedOpt.id, selectedOpt.raw)
		end
	end

	local function openPopover()
		local s = theme:Get()
		local searchable = opts.searchable
		if searchable == nil then
			searchable = #normalized > 7
		end

		local popWidth = math.max(180, trigger.AbsoluteSize.X)
		local rowH = 30
		local listH = math.min(210, math.max(38, #normalized * (rowH + 3) + 8))
		local totalH = listH + (searchable and 44 or 8)

		local popup = Utils.Create("Frame", {
			Name = "DropdownPopover",
			BorderSizePixel = 0,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(popWidth, totalH),
			ZIndex = 520,
		})
		Utils.AttachSoftShadow(popup, 10)

		local panel = Utils.Create("Frame", {
			Name = "Panel",
			BorderSizePixel = 0,
			BackgroundColor3 = s.surface,
			BackgroundTransparency = 0.02,
			Size = UDim2.fromScale(1, 1),
			ClipsDescendants = true,
			ZIndex = 520,
			Parent = popup,
		})
		local pc = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.75), Parent = panel })
		theme:BindCorner(pc, 0.75)
		local ps = Utils.Create("UIStroke", {
			Color = s.primary,
			Thickness = 1,
			Transparency = 0.45,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = panel,
		})

		Utils.Create("UIPadding", {
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 6),
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
			Parent = panel,
		})

		local searchBox = nil
		if searchable then
			local searchWrap = Utils.Create("Frame", {
				BorderSizePixel = 0,
				BackgroundColor3 = s.inputBg,
				Size = UDim2.new(1, 0, 0, 30),
				ZIndex = 522,
				Parent = panel,
			})
			Utils.Create("UICorner", { CornerRadius = UDim.new(0, 7), Parent = searchWrap })
			Utils.Create("UIStroke", {
				Color = s.border,
				Thickness = 1,
				Transparency = 0.65,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Parent = searchWrap,
			})
			searchBox = Utils.Create("TextBox", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(10, 0),
				Size = UDim2.new(1, -20, 1, 0),
				PlaceholderText = "Search options...",
				PlaceholderColor3 = s.textDim,
				Text = "",
				TextColor3 = s.text,
				TextSize = 11.5,
				TextXAlignment = Enum.TextXAlignment.Left,
				ClearTextOnFocus = false,
				ZIndex = 523,
				Parent = searchWrap,
			})
			Utils.ApplyFont(searchBox, s.fontFamily, "Regular")
		end

		local scroll = Utils.Create("ScrollingFrame", {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, searchable and 36 or 0),
			Size = UDim2.new(1, 0, 1, searchable and -36 or 0),
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = s.primary,
			ScrollBarImageTransparency = 0.35,
			ZIndex = 522,
			Parent = panel,
		})
		Utils.Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 3),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = scroll,
		})

		local function populate(filterStr)
			for _, child in ipairs(scroll:GetChildren()) do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			local q = string.lower(tostring(filterStr or ""))
			local matched = 0
			for i, item in ipairs(normalized) do
				local hay = string.lower(item.label .. " " .. item.id .. " " .. tostring(item.subtitle or ""))
				if q == "" or string.find(hay, q, 1, true) then
					matched = matched + 1
					local isSel = (selectedId == item.id)
					local btn = Utils.Create("TextButton", {
						Name = "Opt_" .. tostring(i),
						AutoButtonColor = false,
						Text = "",
						BorderSizePixel = 0,
						Size = UDim2.new(1, -4, 0, rowH),
						BackgroundColor3 = isSel and s.accentSoft or s.card,
						BackgroundTransparency = isSel and 0.15 or 1,
						LayoutOrder = i,
						ZIndex = 523,
						Parent = scroll,
					})
					Utils.Create("UICorner", { CornerRadius = UDim.new(0, 7), Parent = btn })

					local lbl = Utils.Create("TextLabel", {
						BackgroundTransparency = 1,
						Position = UDim2.fromOffset(10, 0),
						Size = UDim2.new(1, -34, 1, 0),
						Text = item.label,
						TextColor3 = isSel and s.primary or s.text,
						TextSize = 12,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
						ZIndex = 524,
						Parent = btn,
					})
					Utils.ApplyFont(lbl, s.fontFamily, isSel and "SemiBold" or "Regular")

					if isSel then
						local chk = Utils.Create("TextLabel", {
							BackgroundTransparency = 1,
							AnchorPoint = Vector2.new(1, 0.5),
							Position = UDim2.new(1, -8, 0.5, 0),
							Size = UDim2.fromOffset(16, 16),
							Text = "✓",
							TextColor3 = s.primary,
							TextSize = 12,
							ZIndex = 524,
							Parent = btn,
						})
						Utils.ApplyFont(chk, s.fontFamily, "Bold")
					elseif item.badge then
						local b = createPillBadge(btn, item.badge, item.badgeColor, theme, 524)
						b.AnchorPoint = Vector2.new(1, 0.5)
						b.Position = UDim2.new(1, -8, 0.5, 0)
					end

					btn.MouseEnter:Connect(function()
						if not isSel then
							anim:Tween(btn, { BackgroundColor3 = s.hoverBg, BackgroundTransparency = 0.25 }, 0.12)
						end
					end)
					btn.MouseLeave:Connect(function()
						if not isSel then
							anim:Tween(btn, { BackgroundTransparency = 1 }, 0.14)
						end
					end)
					btn.MouseButton1Click:Connect(function()
						window:PlaySound("click")
						selectOption(item, false)
						window:_closePopover()
					end)
				end
			end

			if matched == 0 then
				local empty = Utils.Create("TextLabel", {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 30),
					Text = "No matching options",
					TextColor3 = s.textMuted,
					TextSize = 11.5,
					ZIndex = 523,
					Parent = scroll,
				})
				Utils.ApplyFont(empty, s.fontFamily, "Regular")
			end
		end

		populate("")
		if searchBox then
			searchBox:GetPropertyChangedSignal("Text"):Connect(function()
				populate(searchBox.Text)
			end)
		end

		chevron.Text = "▴"
		ps.Transparency = 0.45
		window:_openPopover(trigger, popup, function()
			chevron.Text = "▾"
		end)
	end

	maid:Connect(trigger.MouseEnter, function()
		anim:Tween(trigStroke, { Color = theme:Get().primary, Transparency = 0.45 }, 0.14)
	end)
	maid:Connect(trigger.MouseLeave, function()
		anim:Tween(trigStroke, { Color = theme:Get().border, Transparency = theme:GetStrokeTransparency(0.64) }, 0.16)
	end)
	maid:Connect(trigger.MouseButton1Click, function()
		window:PlaySound("click")
		openPopover()
	end)

	return {
		Frame = container,
		Set = function(_, val, silent)
			if val == nil then
				selectOption(nil, silent)
				return
			end
			local want = tostring(val)
			for _, n in ipairs(normalized) do
				if n.id == want or n.label == want then
					selectOption(n, silent)
					return
				end
			end
		end,
		Get = function()
			return selectedId
		end,
		SetOptions = function(_, newOpts, keepSelection)
			loadOptions(newOpts or {}, keepSelection ~= false)
			refreshTriggerText()
		end,
		SetVisible = function(_, vis)
			container.Visible = vis == true
		end,
		Destroy = function()
			container:Destroy()
		end,
	}
end

--------------------------------------------------------------------------------
-- 4. AddColorPicker (Interactive HSV Studio Popover)
--------------------------------------------------------------------------------
local QUICK_SWATCHES = {
	Color3.fromRGB(139, 92, 246),
	Color3.fromRGB(6, 182, 212),
	Color3.fromRGB(244, 63, 94),
	Color3.fromRGB(16, 185, 129),
	Color3.fromRGB(245, 158, 11),
	Color3.fromRGB(59, 130, 246),
	Color3.fromRGB(236, 72, 153),
	Color3.fromRGB(244, 244, 248),
}

function Section:AddColorPicker(opts)
	opts = opts or {}
	local theme = self._theme
	local anim = self._anim
	local maid = self._maid
	local window = self._window

	local color = (typeof(opts.default) == "Color3") and opts.default or Color3.fromRGB(139, 92, 246)
	local hue, sat, val = Color3.toHSV(color)

	local row = Utils.Create("TextButton", {
		Name = "ColorPicker_" .. tostring(opts.id or opts.title or "Item"),
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	local rc = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.6), Parent = row })
	theme:BindCorner(rc, 0.6)
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		Parent = row,
	})

	local textStack = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -118, 0, 0),
		ZIndex = 13,
		Parent = row,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = textStack,
	})

	local titleLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Text = tostring(opts.title or "Color"),
		TextSize = 12.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		LayoutOrder = 1,
		ZIndex = 13,
		Parent = textStack,
	})
	theme:BindText(titleLbl, "text", "Medium")

	if opts.description and tostring(opts.description) ~= "" then
		local descLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.description),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 2,
			ZIndex = 13,
			Parent = textStack,
		})
		theme:BindText(descLbl, "textMuted", "Regular")
	end

	local rightControls = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(108, 24),
		ZIndex = 13,
		Parent = row,
	})

	local hexLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(64, 24),
		Text = Utils.ColorToHex(color),
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 14,
		Parent = rightControls,
	})
	theme:BindText(hexLbl, "textMuted", "Medium", true)

	local swatch = Utils.Create("Frame", {
		Name = "Swatch",
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(36, 22),
		BackgroundColor3 = color,
		ZIndex = 14,
		Parent = rightControls,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = swatch })
	Utils.Create("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Thickness = 1,
		Transparency = 0.72,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = swatch,
	})

	local syncPopoverFn = nil

	local function applyColor(newColor, silent, skipHsv)
		if typeof(newColor) ~= "Color3" then
			return
		end
		color = newColor
		if not skipHsv then
			hue, sat, val = Color3.toHSV(color)
		end
		swatch.BackgroundColor3 = color
		hexLbl.Text = Utils.ColorToHex(color)
		if syncPopoverFn then
			syncPopoverFn()
		end
		if not silent and type(opts.callback) == "function" then
			Utils.SafeCall("ColorPicker:" .. tostring(opts.title), opts.callback, color)
		end
	end

	local function openStudio()
		local s = theme:Get()
		local popMaid = Utils.NewMaid()

		local popup = Utils.Create("Frame", {
			Name = "ColorStudioPopover",
			BorderSizePixel = 0,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(252, 248),
			ZIndex = 520,
		})
		Utils.AttachSoftShadow(popup, 12)

		local panel = Utils.Create("Frame", {
			Name = "Panel",
			BorderSizePixel = 0,
			BackgroundColor3 = s.surface,
			BackgroundTransparency = 0.02,
			Size = UDim2.fromScale(1, 1),
			ClipsDescendants = true,
			ZIndex = 520,
			Parent = popup,
		})
		local pc = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.85), Parent = panel })
		theme:BindCorner(pc, 0.85)
		Utils.Create("UIStroke", {
			Color = s.primary,
			Thickness = 1,
			Transparency = 0.45,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = panel,
		})
		Utils.Create("UIPadding", {
			PaddingTop = UDim.new(0, 12),
			PaddingBottom = UDim.new(0, 12),
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
			Parent = panel,
		})

		-- 2D Saturation / Value Pad
		local svPad = Utils.Create("TextButton", {
			Name = "SVPad",
			AutoButtonColor = false,
			Text = "",
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 128),
			BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
			ClipsDescendants = true,
			ZIndex = 522,
			Parent = panel,
		})
		Utils.Create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = svPad })

		-- White -> Transparent horizontal layer (Saturation)
		local satLayer = Utils.Create("Frame", {
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = 523,
			Parent = svPad,
		})
		Utils.Create("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Rotation = 0,
			Parent = satLayer,
		})

		-- Transparent -> Black vertical layer (Value)
		local valLayer = Utils.Create("Frame", {
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			ZIndex = 524,
			Parent = svPad,
		})
		Utils.Create("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Rotation = 90,
			Parent = valLayer,
		})

		local cursor = Utils.Create("Frame", {
			Name = "Cursor",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(sat, 1 - val),
			Size = UDim2.fromOffset(14, 14),
			BackgroundTransparency = 1,
			ZIndex = 526,
			Parent = svPad,
		})
		Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = cursor })
		Utils.Create("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2, Parent = cursor })

		-- Hue Rainbow Slider
		local hueBar = Utils.Create("TextButton", {
			Name = "HueBar",
			AutoButtonColor = false,
			Text = "",
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 138),
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = 522,
			Parent = panel,
		})
		Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = hueBar })
		Utils.Create("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.000, Color3.fromRGB(255, 0, 0)),
				ColorSequenceKeypoint.new(0.167, Color3.fromRGB(255, 255, 0)),
				ColorSequenceKeypoint.new(0.333, Color3.fromRGB(0, 255, 0)),
				ColorSequenceKeypoint.new(0.500, Color3.fromRGB(0, 255, 255)),
				ColorSequenceKeypoint.new(0.667, Color3.fromRGB(0, 0, 255)),
				ColorSequenceKeypoint.new(0.833, Color3.fromRGB(255, 0, 255)),
				ColorSequenceKeypoint.new(1.000, Color3.fromRGB(255, 0, 0)),
			}),
			Parent = hueBar,
		})

		local hueThumb = Utils.Create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(hue, 0, 0.5, 0),
			Size = UDim2.fromOffset(10, 18),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 525,
			Parent = hueBar,
		})
		Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = hueThumb })
		Utils.Create("UIStroke", { Color = Color3.fromRGB(15, 17, 24), Thickness = 1.5, Parent = hueThumb })

		-- Preview + Hex Input Row
		local hexRow = Utils.Create("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 164),
			Size = UDim2.new(1, 0, 0, 28),
			ZIndex = 522,
			Parent = panel,
		})
		local liveSwatch = Utils.Create("Frame", {
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(36, 28),
			BackgroundColor3 = color,
			ZIndex = 523,
			Parent = hexRow,
		})
		Utils.Create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = liveSwatch })
		Utils.Create("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1, Transparency = 0.72, Parent = liveSwatch })

		local hexBoxWrap = Utils.Create("Frame", {
			BorderSizePixel = 0,
			BackgroundColor3 = s.inputBg,
			Position = UDim2.fromOffset(44, 0),
			Size = UDim2.new(1, -44, 1, 0),
			ZIndex = 523,
			Parent = hexRow,
		})
		Utils.Create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = hexBoxWrap })
		Utils.Create("UIStroke", { Color = s.border, Thickness = 1, Transparency = 0.65, Parent = hexBoxWrap })

		local hexBox = Utils.Create("TextBox", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(1, -20, 1, 0),
			Text = Utils.ColorToHex(color),
			PlaceholderText = "#RRGGBB",
			PlaceholderColor3 = s.textDim,
			TextColor3 = s.text,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			ZIndex = 524,
			Parent = hexBoxWrap,
		})
		Utils.ApplyFont(hexBox, "RobotoMono", "Medium")

		-- Quick Swatches Row
		local quickRow = Utils.Create("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 202),
			Size = UDim2.new(1, 0, 0, 22),
			ZIndex = 522,
			Parent = panel,
		})
		Utils.Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
			Parent = quickRow,
		})
		for _, qc in ipairs(QUICK_SWATCHES) do
			local qb = Utils.Create("TextButton", {
				AutoButtonColor = false,
				Text = "",
				BorderSizePixel = 0,
				Size = UDim2.fromOffset(22, 22),
				BackgroundColor3 = qc,
				ZIndex = 523,
				Parent = quickRow,
			})
			Utils.Create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = qb })
			Utils.Create("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1, Transparency = 0.78, Parent = qb })
			popMaid:Connect(qb.MouseButton1Click, function()
				window:PlaySound("click")
				applyColor(qc, false, false)
			end)
		end

		syncPopoverFn = function()
			svPad.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
			cursor.Position = UDim2.fromScale(sat, 1 - val)
			hueThumb.Position = UDim2.new(hue, 0, 0.5, 0)
			liveSwatch.BackgroundColor3 = color
			if not hexBox:IsFocused() then
				hexBox.Text = Utils.ColorToHex(color)
			end
		end

		local dragSV = false
		local dragHue = false

		local function updateSV(pos)
			local absSize = svPad.AbsoluteSize
			if absSize.X <= 1 or absSize.Y <= 1 then
				return
			end
			sat = Utils.Clamp((pos.X - svPad.AbsolutePosition.X) / absSize.X, 0, 1)
			val = 1 - Utils.Clamp((pos.Y - svPad.AbsolutePosition.Y) / absSize.Y, 0, 1)
			applyColor(Color3.fromHSV(hue, sat, val), false, true)
		end

		local function updateHue(pos)
			local w = hueBar.AbsoluteSize.X
			if w <= 1 then
				return
			end
			hue = Utils.Clamp((pos.X - hueBar.AbsolutePosition.X) / w, 0, 0.999)
			applyColor(Color3.fromHSV(hue, sat, val), false, true)
		end

		popMaid:Connect(svPad.InputBegan, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragSV = true
				updateSV(input.Position)
			end
		end)
		popMaid:Connect(hueBar.InputBegan, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragHue = true
				updateHue(input.Position)
			end
		end)
		popMaid:Connect(Utils.UserInputService.InputChanged, function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
				if dragSV then
					updateSV(input.Position)
				elseif dragHue then
					updateHue(input.Position)
				end
			end
		end)
		popMaid:Connect(Utils.UserInputService.InputEnded, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragSV = false
				dragHue = false
			end
		end)

		popMaid:Connect(hexBox.FocusLost, function()
			local parsed = Utils.HexToColor(hexBox.Text)
			if parsed then
				applyColor(parsed, false, false)
			else
				hexBox.Text = Utils.ColorToHex(color)
			end
		end)

		window:_openPopover(swatch, popup, function()
			syncPopoverFn = nil
			popMaid:Destroy()
		end)
	end

	maid:Connect(row.MouseEnter, function()
		row.BackgroundColor3 = theme:Get().hoverBg
		anim:Tween(row, { BackgroundTransparency = 0.72 }, 0.14)
	end)
	maid:Connect(row.MouseLeave, function()
		anim:Tween(row, { BackgroundTransparency = 1 }, 0.16)
	end)
	maid:Connect(row.MouseButton1Click, function()
		window:PlaySound("click")
		openStudio()
	end)

	return {
		Frame = row,
		Set = function(_, newColor, silent)
			applyColor(newColor, silent, false)
		end,
		Get = function()
			return color
		end,
		SetVisible = function(_, vis)
			row.Visible = vis == true
		end,
		Destroy = function()
			row:Destroy()
		end,
	}
end

--------------------------------------------------------------------------------
-- 5. AddKeybind (Press & Hold Modes, TextBox-Safe)
--------------------------------------------------------------------------------
function Section:AddKeybind(opts)
	opts = opts or {}
	local theme = self._theme
	local anim = self._anim
	local maid = self._maid
	local window = self._window

	local boundKey = (typeof(opts.default) == "EnumItem" and opts.default.EnumType == Enum.KeyCode)
		and opts.default
		or Enum.KeyCode.Unknown
	local mode = (opts.mode == "hold") and "hold" or "press"
	local allowNone = opts.allowNone ~= false
	local recording = false
	local isDown = false
	local destroyed = false

	local row = Utils.Create("Frame", {
		Name = "Keybind_" .. tostring(opts.id or opts.title or "Item"),
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 5),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		Parent = row,
	})

	local textStack = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -86, 0, 0),
		ZIndex = 13,
		Parent = row,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = textStack,
	})

	local titleLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Text = tostring(opts.title or "Keybind"),
		TextSize = 12.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		LayoutOrder = 1,
		ZIndex = 13,
		Parent = textStack,
	})
	theme:BindText(titleLbl, "text", "Medium")

	if opts.description and tostring(opts.description) ~= "" then
		local descLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.description),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 2,
			ZIndex = 13,
			Parent = textStack,
		})
		theme:BindText(descLbl, "textMuted", "Regular")
	end

	local keycap = Utils.Create("TextButton", {
		Name = "Keycap",
		AutoButtonColor = false,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(56, 26),
		Text = Utils.KeyCodeDisplayName(boundKey),
		TextSize = 11,
		ZIndex = 14,
		Parent = row,
	})
	Utils.Create("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		Parent = keycap,
	})
	local kcCorner = Utils.Create("UICorner", { CornerRadius = UDim.new(0, 7), Parent = keycap })
	theme:BindCorner(kcCorner, 0.55)
	local kcStroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = keycap,
	})

	local function refreshKeycap()
		local s = theme:Get()
		if recording then
			keycap.Text = "..."
			keycap.BackgroundColor3 = s.accentSoft
			keycap.TextColor3 = s.primary
			kcStroke.Color = s.primary
			kcStroke.Transparency = 0.15
		else
			keycap.Text = Utils.KeyCodeDisplayName(boundKey)
			keycap.BackgroundColor3 = s.inputBg
			keycap.TextColor3 = (boundKey == Enum.KeyCode.Unknown) and s.textMuted or s.text
			kcStroke.Color = s.border
			kcStroke.Transparency = theme:GetStrokeTransparency(0.6)
		end
		Utils.ApplyFont(keycap, "RobotoMono", "Medium")
	end
	theme:Bind(keycap, refreshKeycap)

	local function setKey(newKey, silent)
		if typeof(newKey) ~= "EnumItem" or newKey.EnumType ~= Enum.KeyCode then
			newKey = Enum.KeyCode.Unknown
		end
		boundKey = newKey
		recording = false
		window._isRecordingKeybind = false
		refreshKeycap()
		if not silent and type(opts.onChanged) == "function" then
			Utils.SafeCall("Keybind:onChanged:" .. tostring(opts.title), opts.onChanged, boundKey)
		end
	end

	maid:Connect(keycap.MouseButton1Click, function()
		window:PlaySound("click")
		recording = not recording
		window._isRecordingKeybind = recording
		refreshKeycap()
	end)

	maid:Connect(keycap.MouseEnter, function()
		if not recording then
			anim:Tween(kcStroke, { Color = theme:Get().primary, Transparency = 0.42 }, 0.14)
		end
	end)
	maid:Connect(keycap.MouseLeave, function()
		if not recording then
			anim:Tween(kcStroke, { Color = theme:Get().border, Transparency = theme:GetStrokeTransparency(0.6) }, 0.14)
		end
	end)

	local connBegan = maid:Connect(Utils.UserInputService.InputBegan, function(input, gameProcessed)
		if destroyed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end

		if recording then
			if allowNone and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.Backspace) then
				setKey(Enum.KeyCode.Unknown, false)
			elseif input.KeyCode ~= Enum.KeyCode.Unknown then
				setKey(input.KeyCode, false)
			end
			return
		end

		if gameProcessed or Utils.UserInputService:GetFocusedTextBox() ~= nil or window._isRecordingKeybind then
			return
		end
		if boundKey ~= Enum.KeyCode.Unknown and input.KeyCode == boundKey then
			isDown = true
			if type(opts.callback) == "function" then
				if mode == "hold" then
					Utils.SafeCall("Keybind:" .. tostring(opts.title), opts.callback, true, boundKey)
				else
					Utils.SafeCall("Keybind:" .. tostring(opts.title), opts.callback, boundKey)
				end
			end
		end
	end)

	local connEnded = maid:Connect(Utils.UserInputService.InputEnded, function(input)
		if destroyed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if isDown and boundKey ~= Enum.KeyCode.Unknown and input.KeyCode == boundKey then
			isDown = false
			if mode == "hold" and type(opts.callback) == "function" then
				Utils.SafeCall("Keybind:" .. tostring(opts.title), opts.callback, false, boundKey)
			end
		end
	end)

	return {
		Frame = row,
		Set = function(_, k, silent)
			setKey(k, silent)
		end,
		Get = function()
			return boundKey
		end,
		IsDown = function()
			return isDown
		end,
		SetVisible = function(_, vis)
			row.Visible = vis == true
		end,
		Destroy = function()
			destroyed = true
			if connBegan then
				pcall(function()
					connBegan:Disconnect()
				end)
			end
			if connEnded then
				pcall(function()
					connEnded:Disconnect()
				end)
			end
			row:Destroy()
		end,
	}
end

--------------------------------------------------------------------------------
-- 6. AddButton & AddButtonRow
--------------------------------------------------------------------------------
local function buildButton(window, parent, opts, sizeUDim, layoutOrder)
	opts = opts or {}
	local theme = window._theme
	local anim = window._anim
	local maid = window._maid

	local variant = opts.variant or "secondary"
	local disabled = opts.disabled == true

	local btn = Utils.Create("TextButton", {
		Name = "Btn_" .. tostring(opts.title or "Action"),
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		Size = sizeUDim or UDim2.new(1, 0, 0, opts.description and 46 or 34),
		LayoutOrder = layoutOrder or 1,
		ZIndex = 13,
		Parent = parent,
	})
	local corner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.68), Parent = btn })
	theme:BindCorner(corner, 0.68)

	local stroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = btn,
	})
	local grad = Utils.Create("UIGradient", {
		Rotation = 15,
		Enabled = false,
		Parent = btn,
	})
	local scale = Utils.Create("UIScale", { Scale = 1, Parent = btn })

	local labelStack = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -20, 1, 0),
		Position = UDim2.fromOffset(10, 0),
		ZIndex = 14,
		Parent = btn,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 1),
		Parent = labelStack,
	})

	local displayText = opts.icon and (tostring(opts.icon) .. "  " .. tostring(opts.title or "Button")) or tostring(opts.title or "Button")
	local titleLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Text = displayText,
		TextSize = 12.5,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 15,
		Parent = labelStack,
	})

	local descLbl = nil
	if opts.description and tostring(opts.description) ~= "" then
		descLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.description),
			TextSize = 10.5,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 15,
			Parent = labelStack,
		})
	end

	local hovered = false
	local function renderStyle()
		local s = theme:Get()
		if variant == "primary" then
			grad.Enabled = s.accentGradient == true
			grad.Color = theme:GetAccentSequence()
			btn.BackgroundColor3 = s.accentGradient and Color3.new(1, 1, 1) or (hovered and Utils.Brighten(s.primary, 0.1) or s.primary)
			btn.BackgroundTransparency = disabled and 0.55 or (hovered and 0.0 or 0.08)
			stroke.Color = Utils.Brighten(s.primary, 0.25)
			stroke.Transparency = 0.45
			titleLbl.TextColor3 = s.accentContrast
			if descLbl then
				descLbl.TextColor3 = Utils.LerpColor(s.accentContrast, s.primary, 0.25)
			end
		elseif variant == "danger" then
			grad.Enabled = false
			btn.BackgroundColor3 = hovered and Utils.LerpColor(s.card, s.danger, 0.34) or Utils.LerpColor(s.card, s.danger, 0.18)
			btn.BackgroundTransparency = disabled and 0.55 or 0.06
			stroke.Color = s.danger
			stroke.Transparency = hovered and 0.2 or 0.48
			titleLbl.TextColor3 = Utils.Brighten(s.danger, 0.35)
			if descLbl then
				descLbl.TextColor3 = s.textMuted
			end
		elseif variant == "ghost" then
			grad.Enabled = false
			btn.BackgroundColor3 = s.hoverBg
			btn.BackgroundTransparency = hovered and 0.45 or 0.92
			stroke.Color = s.border
			stroke.Transparency = hovered and 0.6 or 0.88
			titleLbl.TextColor3 = s.text
			if descLbl then
				descLbl.TextColor3 = s.textMuted
			end
		else -- secondary
			grad.Enabled = false
			btn.BackgroundColor3 = hovered and s.hoverBg or s.elevated
			btn.BackgroundTransparency = disabled and 0.55 or 0.06
			stroke.Color = hovered and s.primary or s.border
			stroke.Transparency = hovered and 0.45 or theme:GetStrokeTransparency(0.65)
			titleLbl.TextColor3 = s.text
			if descLbl then
				descLbl.TextColor3 = s.textMuted
			end
		end
		Utils.ApplyFont(titleLbl, s.fontFamily, "SemiBold")
		if descLbl then
			Utils.ApplyFont(descLbl, s.fontFamily, "Regular")
		end
	end

	theme:Bind(btn, renderStyle)

	maid:Connect(btn.MouseEnter, function()
		if disabled then
			return
		end
		hovered = true
		renderStyle()
	end)
	maid:Connect(btn.MouseLeave, function()
		hovered = false
		renderStyle()
	end)
	maid:Connect(btn.MouseButton1Click, function()
		if disabled then
			return
		end
		window:PlaySound("click")
		anim:PressBounce(scale, 1)
		if type(opts.callback) == "function" then
			Utils.SafeCall("Button:" .. tostring(opts.title), opts.callback)
		end
	end)

	return {
		Frame = btn,
		SetTitle = function(_, newTitle)
			opts.title = tostring(newTitle)
			titleLbl.Text = opts.icon and (tostring(opts.icon) .. "  " .. opts.title) or opts.title
		end,
		SetDisabled = function(_, isDis)
			disabled = isDis == true
			renderStyle()
		end,
		SetVisible = function(_, vis)
			btn.Visible = vis == true
		end,
		Destroy = function()
			btn:Destroy()
		end,
	}
end

function Section:AddButton(opts)
	return buildButton(self._window, self._body, opts, nil, self:_nextOrder())
end

function Section:AddButtonRow(opts)
	opts = opts or {}
	local list = opts.buttons or {}
	local count = math.max(1, #list)
	local gap = 8

	local row = Utils.Create("Frame", {
		Name = "ButtonRow",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = row,
	})

	local handles = {}
	local widthScale = 1 / count
	local widthOff = -math.floor(gap * (count - 1) / count + 0.5)
	for i, btnOpts in ipairs(list) do
		local h = buildButton(self._window, row, btnOpts, UDim2.new(widthScale, widthOff, 1, 0), i)
		handles[i] = h
	end

	return {
		Frame = row,
		GetButton = function(_, idx)
			return handles[idx]
		end,
		SetVisible = function(_, vis)
			row.Visible = vis == true
		end,
		Destroy = function()
			row:Destroy()
		end,
	}
end

--------------------------------------------------------------------------------
-- 7. AddInput
--------------------------------------------------------------------------------
function Section:AddInput(opts)
	opts = opts or {}
	local theme = self._theme
	local anim = self._anim
	local maid = self._maid

	local value = tostring(opts.default or "")

	local container = Utils.Create("Frame", {
		Name = "Input_" .. tostring(opts.id or opts.title or "Item"),
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 3),
		PaddingBottom = UDim.new(0, 3),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		Parent = container,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 5),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = container,
	})

	if opts.title and tostring(opts.title) ~= "" then
		local titleLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.title),
			TextSize = 12.5,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 1,
			ZIndex = 13,
			Parent = container,
		})
		theme:BindText(titleLbl, "text", "Medium")
	end

	if opts.description and tostring(opts.description) ~= "" then
		local descLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.description),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 2,
			ZIndex = 13,
			Parent = container,
		})
		theme:BindText(descLbl, "textMuted", "Regular")
	end

	local boxFrame = Utils.Create("Frame", {
		Name = "Box",
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = 3,
		ZIndex = 13,
		Parent = container,
	})
	local corner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.68), Parent = boxFrame })
	theme:BindCorner(corner, 0.68)
	local stroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = boxFrame,
	})
	theme:BindStroke(stroke, "subtle", 0.64)
	theme:BindProps(boxFrame, { BackgroundColor3 = "inputBg" })

	local textBox = Utils.Create("TextBox", {
		Name = "TextBox",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(11, 0),
		Size = UDim2.new(1, -22, 1, 0),
		Text = value,
		PlaceholderText = tostring(opts.placeholder or "Enter text..."),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = opts.clearOnFocus == true,
		ClipsDescendants = true,
		ZIndex = 14,
		Parent = boxFrame,
	})
	theme:Bind(textBox, function(tb, s)
		tb.TextColor3 = s.text
		tb.PlaceholderColor3 = s.textDim
		Utils.ApplyFont(tb, s.fontFamily, "Regular")
	end)

	maid:Connect(textBox.Focused, function()
		anim:Tween(stroke, { Color = theme:Get().primary, Transparency = 0.25 }, 0.15)
	end)
	maid:Connect(textBox.FocusLost, function(enterPressed)
		anim:Tween(stroke, { Color = theme:Get().border, Transparency = theme:GetStrokeTransparency(0.64) }, 0.16)
		value = textBox.Text
		if opts.submitOnEnter and not enterPressed then
			return
		end
		if type(opts.callback) == "function" then
			Utils.SafeCall("Input:" .. tostring(opts.title), opts.callback, value, enterPressed)
		end
	end)

	return {
		Frame = container,
		TextBox = textBox,
		Set = function(_, newText, silent)
			value = tostring(newText or "")
			textBox.Text = value
			if not silent and type(opts.callback) == "function" then
				Utils.SafeCall("Input:" .. tostring(opts.title), opts.callback, value, false)
			end
		end,
		Get = function()
			return textBox.Text
		end,
		SetVisible = function(_, vis)
			container.Visible = vis == true
		end,
		Destroy = function()
			container:Destroy()
		end,
	}
end

--------------------------------------------------------------------------------
-- 8. AddLabel
--------------------------------------------------------------------------------
function Section:AddLabel(opts)
	opts = opts or {}
	local theme = self._theme
	local kind = opts.kind or "default"
	local badgeText = opts.badge

	local isCallout = (kind == "info" or kind == "success" or kind == "warning" or kind == "error")

	local frame = Utils.Create("Frame", {
		Name = "Label",
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = isCallout and 0.88 or 1,
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	local corner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.65), Parent = frame })
	theme:BindCorner(corner, 0.65)
	local stroke = Utils.Create("UIStroke", {
		Thickness = 1,
		Transparency = isCallout and 0.65 or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = frame,
	})

	local pad = Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, isCallout and 8 or 2),
		PaddingBottom = UDim.new(0, isCallout and 8 or 2),
		PaddingLeft = UDim.new(0, isCallout and 11 or 6),
		PaddingRight = UDim.new(0, isCallout and 11 or 6),
		Parent = frame,
	})
	local _ = pad

	local content = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		ZIndex = 13,
		Parent = frame,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = content,
	})

	local badgeFrame, badgeLbl, badgeStroke = nil, nil, nil
	if badgeText and tostring(badgeText) ~= "" then
		badgeFrame, badgeLbl, badgeStroke = createPillBadge(content, badgeText, nil, theme, 14)
		badgeFrame.LayoutOrder = 1
	end

	local lbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Text = tostring(opts.text or ""),
		TextSize = 11.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		LayoutOrder = 2,
		ZIndex = 14,
		Parent = content,
	})

	local function resolveKindColor(s, k)
		if k == "muted" then
			return s.textMuted
		elseif k == "accent" or k == "info" then
			return s.primary
		elseif k == "success" then
			return s.success
		elseif k == "warning" then
			return s.warning
		elseif k == "error" then
			return s.danger
		end
		return s.text
	end

	local function renderStyle()
		local s = theme:Get()
		local kColor = resolveKindColor(s, kind)
		local callout = (kind == "info" or kind == "success" or kind == "warning" or kind == "error")
		frame.BackgroundTransparency = callout and 0.88 or 1
		frame.BackgroundColor3 = kColor
		stroke.Color = kColor
		stroke.Transparency = callout and 0.62 or 1
		lbl.TextColor3 = callout and Utils.LerpColor(s.text, kColor, 0.22) or kColor
		Utils.ApplyFont(lbl, s.fontFamily, (kind == "accent" or callout) and "Medium" or "Regular")
		if badgeFrame and badgeLbl and badgeStroke then
			badgeFrame.BackgroundColor3 = kColor
			badgeLbl.TextColor3 = kColor
			badgeStroke.Color = kColor
		end
	end
	theme:Bind(frame, renderStyle)

	return {
		Frame = frame,
		Set = function(_, newText, newKind)
			lbl.Text = tostring(newText or "")
			if newKind ~= nil then
				kind = newKind
				renderStyle()
			end
		end,
		SetBadge = function(_, newBadge)
			if newBadge and tostring(newBadge) ~= "" then
				if not badgeFrame then
					badgeFrame, badgeLbl, badgeStroke = createPillBadge(content, newBadge, nil, theme, 14)
					badgeFrame.LayoutOrder = 1
					renderStyle()
				else
					badgeFrame.Visible = true
					badgeLbl.Text = tostring(newBadge)
				end
			elseif badgeFrame then
				badgeFrame.Visible = false
			end
		end,
		SetVisible = function(_, vis)
			frame.Visible = vis == true
		end,
		Destroy = function()
			frame:Destroy()
		end,
	}
end

--------------------------------------------------------------------------------
-- 9. AddDivider
--------------------------------------------------------------------------------
function Section:AddDivider()
	local theme = self._theme
	local wrap = Utils.Create("Frame", {
		Name = "Divider",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 8),
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	local line = Utils.Create("Frame", {
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundTransparency = 0.55,
		ZIndex = 13,
		Parent = wrap,
	})
	theme:BindProps(line, { BackgroundColor3 = "border" })
	Utils.Create("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(0.15, 0.1),
			NumberSequenceKeypoint.new(0.85, 0.1),
			NumberSequenceKeypoint.new(1, 0.9),
		}),
		Parent = line,
	})
	return {
		Frame = wrap,
		SetVisible = function(_, vis)
			wrap.Visible = vis == true
		end,
		Destroy = function()
			wrap:Destroy()
		end,
	}
end

--------------------------------------------------------------------------------
-- 10. AddSegmented (Animated Sliding Pill)
--------------------------------------------------------------------------------
function Section:AddSegmented(opts)
	opts = opts or {}
	local theme = self._theme
	local anim = self._anim
	local maid = self._maid
	local window = self._window

	local options = {}
	for _, o in ipairs(opts.options or { "Option 1", "Option 2" }) do
		table.insert(options, tostring(o))
	end
	local selectedIdx = 1
	if opts.default ~= nil then
		local want = tostring(opts.default)
		for i, o in ipairs(options) do
			if o == want then
				selectedIdx = i
				break
			end
		end
	end

	local container = Utils.Create("Frame", {
		Name = "Segmented_" .. tostring(opts.id or opts.title or "Item"),
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 3),
		PaddingBottom = UDim.new(0, 3),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		Parent = container,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = container,
	})

	if opts.title and tostring(opts.title) ~= "" then
		local titleLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.title),
			TextSize = 12.5,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 1,
			ZIndex = 13,
			Parent = container,
		})
		theme:BindText(titleLbl, "text", "Medium")
	end

	if opts.description and tostring(opts.description) ~= "" then
		local descLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = tostring(opts.description),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 2,
			ZIndex = 13,
			Parent = container,
		})
		theme:BindText(descLbl, "textMuted", "Regular")
	end

	local track = Utils.Create("Frame", {
		Name = "Track",
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = 3,
		ZIndex = 13,
		Parent = container,
	})
	local tc = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.72), Parent = track })
	theme:BindCorner(tc, 0.72)
	local ts = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = track,
	})
	theme:BindStroke(ts, "subtle", 0.70)
	theme:BindProps(track, { BackgroundColor3 = "inputBg" })

	local inner = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 1, -6),
		ZIndex = 14,
		Parent = track,
	})

	local pill = Utils.Create("Frame", {
		Name = "ActivePill",
		BorderSizePixel = 0,
		Size = UDim2.new(1 / math.max(1, #options), 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		ZIndex = 15,
		Parent = inner,
	})
	local pc = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.58), Parent = pill })
	theme:BindCorner(pc, 0.58)
	local pillGrad = Utils.Create("UIGradient", { Rotation = 15, Parent = pill })
	theme:Bind(pill, function(p, s)
		p.BackgroundColor3 = s.accentGradient and Color3.new(1, 1, 1) or s.primary
	end)
	theme:BindAccentGradient(pillGrad)

	local btnHolder = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 16,
		Parent = inner,
	})

	local buttons = {}

	local function refreshVisual(animate)
		local s = theme:Get()
		local count = math.max(1, #options)
		local w = 1 / count
		local targetSize = UDim2.new(w, 0, 1, 0)
		local targetPos = UDim2.new((selectedIdx - 1) * w, 0, 0, 0)

		if animate then
			anim:Tween(pill, { Position = targetPos, Size = targetSize }, 0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "seg")
		else
			pill.Position = targetPos
			pill.Size = targetSize
		end

		for i, btn in ipairs(buttons) do
			local active = (i == selectedIdx)
			btn.TextColor3 = active and s.accentContrast or s.textMuted
			Utils.ApplyFont(btn, s.fontFamily, active and "SemiBold" or "Medium")
		end
	end

	local function rebuildButtons()
		for _, child in ipairs(btnHolder:GetChildren()) do
			child:Destroy()
		end
		buttons = {}
		local count = math.max(1, #options)
		local w = 1 / count
		for i, optText in ipairs(options) do
			local b = Utils.Create("TextButton", {
				Name = "Seg_" .. tostring(i),
				AutoButtonColor = false,
				BackgroundTransparency = 1,
				Position = UDim2.new((i - 1) * w, 0, 0, 0),
				Size = UDim2.new(w, 0, 1, 0),
				Text = optText,
				TextSize = 11.5,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 17,
				Parent = btnHolder,
			})
			buttons[i] = b
			maid:Connect(b.MouseButton1Click, function()
				if selectedIdx == i then
					return
				end
				window:PlaySound("click")
				selectedIdx = i
				refreshVisual(true)
				if type(opts.callback) == "function" then
					Utils.SafeCall("Segmented:" .. tostring(opts.title), opts.callback, options[selectedIdx], selectedIdx)
				end
			end)
		end
		refreshVisual(false)
	end

	theme:Bind(track, function()
		refreshVisual(false)
	end)
	rebuildButtons()

	return {
		Frame = container,
		Set = function(_, val, silent)
			local want = tostring(val)
			for i, o in ipairs(options) do
				if o == want then
					selectedIdx = i
					refreshVisual(true)
					if not silent and type(opts.callback) == "function" then
						Utils.SafeCall("Segmented:" .. tostring(opts.title), opts.callback, options[selectedIdx], selectedIdx)
					end
					return
				end
			end
		end,
		Get = function()
			return options[selectedIdx]
		end,
		SetOptions = function(_, newOpts, newDefault)
			options = {}
			for _, o in ipairs(newOpts or {}) do
				table.insert(options, tostring(o))
			end
			if #options == 0 then
				options = { "-" }
			end
			selectedIdx = 1
			if newDefault ~= nil then
				for i, o in ipairs(options) do
					if o == tostring(newDefault) then
						selectedIdx = i
						break
					end
				end
			end
			rebuildButtons()
		end,
		SetVisible = function(_, vis)
			container.Visible = vis == true
		end,
		Destroy = function()
			container:Destroy()
		end,
	}
end

--------------------------------------------------------------------------------
-- 11. AddCustomFrame (Themed Glass Container for 3D Previews / Crosshair / etc.)
--------------------------------------------------------------------------------
function Section:AddCustomFrame(heightOrOpts)
	local opts = {}
	if type(heightOrOpts) == "number" then
		opts.height = heightOrOpts
	elseif type(heightOrOpts) == "table" then
		opts = heightOrOpts
	end

	local theme = self._theme
	local height = tonumber(opts.height) or 160
	local padPx = tonumber(opts.padding) or 0
	local hasTitle = opts.title and tostring(opts.title) ~= ""

	local outer = Utils.Create("Frame", {
		Name = "CustomFrame_" .. tostring(opts.title or "Viewport"),
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, height + (hasTitle and 26 or 0)),
		ClipsDescendants = true,
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	local corner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.78), Parent = outer })
	theme:BindCorner(corner, 0.78)
	local stroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = outer,
	})
	theme:BindStroke(stroke, "subtle", 0.65)
	theme:Bind(outer, function(f, s)
		f.BackgroundColor3 = s.inputBg
		f.BackgroundTransparency = opts.transparent and 1 or 0.08
	end)

	if hasTitle then
		local topLabel = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(10, 4),
			Size = UDim2.new(1, -20, 0, 18),
			Text = tostring(opts.title),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 14,
			Parent = outer,
		})
		theme:BindText(topLabel, "textMuted", "SemiBold")
	end

	local content = Utils.Create("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(padPx, (hasTitle and 24 or 0) + padPx),
		Size = UDim2.new(1, -padPx * 2, 1, -(hasTitle and 24 or 0) - padPx * 2),
		ClipsDescendants = true,
		ZIndex = 13,
		Parent = outer,
	})

	local handle = {
		Frame = outer,
		Content = content,
		SetHeight = function(_, newH)
			height = tonumber(newH) or height
			outer.Size = UDim2.new(1, 0, 0, height + (hasTitle and 26 or 0))
		end,
		SetVisible = function(_, vis)
			outer.Visible = vis == true
		end,
		Destroy = function()
			outer:Destroy()
		end,
	}

	return content, handle
end

--------------------------------------------------------------------------------
-- 12. AddCardGrid (Visual Gallery with Search, Filter Pills, Swatch/Image/3D Cards)
--------------------------------------------------------------------------------
function Section:AddCardGrid(opts)
	opts = opts or {}
	local theme = self._theme
	local anim = self._anim
	local maid = self._maid
	local window = self._window

	local items = opts.items or {}
	local columns = math.max(1, math.floor(tonumber(opts.columns) or 4))
	local cardHeight = math.max(84, math.floor(tonumber(opts.cardHeight) or 132))
	local maxHeight = (opts.maxHeight ~= nil) and tonumber(opts.maxHeight) or 340
	local searchable = opts.searchable ~= false
	local filterTabs = opts.filterTabs or {}
	local activeFilter = (#filterTabs > 0) and tostring(filterTabs[1]) or "All"
	local searchQuery = ""
	local selectedId = opts.selectedId
	local emptyText = tostring(opts.emptyText or "No matching items found.")

	local container = Utils.Create("Frame", {
		Name = "CardGrid",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = self:_nextOrder(),
		ZIndex = 12,
		Parent = self._body,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = container,
	})

	-- Search Bar
	local searchBox = nil
	local clearBtn = nil
	if searchable then
		local searchWrap = Utils.Create("Frame", {
			Name = "SearchBar",
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 34),
			LayoutOrder = 1,
			ZIndex = 13,
			Parent = container,
		})
		local sc = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.68), Parent = searchWrap })
		theme:BindCorner(sc, 0.68)
		local ss = Utils.Create("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = searchWrap,
		})
		theme:BindStroke(ss, "subtle", 0.65)
		theme:BindProps(searchWrap, { BackgroundColor3 = "inputBg" })

		local icon = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.fromOffset(18, 34),
			Text = "⌕",
			TextSize = 15,
			ZIndex = 14,
			Parent = searchWrap,
		})
		theme:BindText(icon, "textMuted", "Bold")

		searchBox = Utils.Create("TextBox", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(32, 0),
			Size = UDim2.new(1, -62, 1, 0),
			Text = "",
			PlaceholderText = tostring(opts.searchPlaceholder or "Search skins, wraps, rarities..."),
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			ZIndex = 14,
			Parent = searchWrap,
		})
		theme:Bind(searchBox, function(tb, s)
			tb.TextColor3 = s.text
			tb.PlaceholderColor3 = s.textDim
			Utils.ApplyFont(tb, s.fontFamily, "Regular")
		end)

		clearBtn = Utils.Create("TextButton", {
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(22, 22),
			Text = "✕",
			TextSize = 11,
			Visible = false,
			ZIndex = 15,
			Parent = searchWrap,
		})
		theme:BindText(clearBtn, "textMuted", "Bold")

		maid:Connect(searchBox.Focused, function()
			anim:Tween(ss, { Color = theme:Get().primary, Transparency = 0.25 }, 0.14)
		end)
		maid:Connect(searchBox.FocusLost, function()
			anim:Tween(ss, { Color = theme:Get().border, Transparency = theme:GetStrokeTransparency(0.65) }, 0.16)
		end)
	end

	-- Filter Pills Row
	local filterBar = Utils.Create("ScrollingFrame", {
		Name = "FilterBar",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 30),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
		Visible = #filterTabs > 0,
		LayoutOrder = 2,
		ZIndex = 13,
		Parent = container,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = filterBar,
	})

	-- Grid Host (ScrollingFrame when maxHeight > 0, else auto-expanding Frame)
	local gridHost
	if maxHeight > 0 then
		gridHost = Utils.Create("ScrollingFrame", {
			Name = "GridScroll",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, maxHeight),
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 3,
			ScrollBarImageTransparency = 0.35,
			LayoutOrder = 3,
			ZIndex = 13,
			Parent = container,
		})
		theme:BindProps(gridHost, { ScrollBarImageColor3 = "primary" })
	else
		gridHost = Utils.Create("Frame", {
			Name = "GridContainer",
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			LayoutOrder = 3,
			ZIndex = 13,
			Parent = container,
		})
	end

	local gridInner = Utils.Create("Frame", {
		Name = "Cards",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, maxHeight > 0 and -8 or 0, 0, cardHeight + 12),
		ZIndex = 13,
		Parent = gridHost,
	})
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 2),
		Parent = gridInner,
	})

	local cellGap = 10
	local gridLayout = Utils.Create("UIGridLayout", {
		CellPadding = UDim2.fromOffset(cellGap, cellGap),
		CellSize = UDim2.fromOffset(145, cardHeight),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = gridInner,
	})

	local function syncGridHeight()
		local contentY = gridLayout.AbsoluteContentSize.Y
		gridInner.Size = UDim2.new(1, maxHeight > 0 and -8 or 0, 0, math.max(0, contentY + 10))
	end
	maid:Connect(gridLayout:GetPropertyChangedSignal("AbsoluteContentSize"), syncGridHeight)

	local emptyLabel = Utils.Create("TextLabel", {
		Name = "EmptyState",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 64),
		Text = emptyText,
		TextSize = 12,
		Visible = false,
		LayoutOrder = 4,
		ZIndex = 14,
		Parent = container,
	})
	theme:BindText(emptyLabel, "textMuted", "Medium")

	local function updateCellSize()
		local availW = gridInner.AbsoluteSize.X - 4
		if availW < 120 then
			availW = 580
		end
		local effCols = columns
		while effCols > 1 and ((availW - cellGap * (effCols - 1)) / effCols) < 112 do
			effCols = effCols - 1
		end
		local cellW = math.floor((availW - cellGap * (effCols - 1)) / effCols)
		gridLayout.CellSize = UDim2.fromOffset(math.max(96, cellW), cardHeight)
	end

	maid:Connect(gridInner:GetPropertyChangedSignal("AbsoluteSize"), updateCellSize)

	local renderCards
	local function renderFilters()
		Utils.RestoreIdentity()
		for _, child in ipairs(filterBar:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		filterBar.Visible = #filterTabs > 0
		if #filterTabs == 0 then
			return
		end
		local s = theme:Get()
		for i, tabName in ipairs(filterTabs) do
			local nameStr = tostring(tabName)
			local isAct = string.lower(activeFilter) == string.lower(nameStr)
			local pill = Utils.Create("TextButton", {
				Name = "Filter_" .. nameStr,
				AutoButtonColor = false,
				BorderSizePixel = 0,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 26),
				Text = nameStr,
				TextSize = 11.5,
				BackgroundColor3 = isAct and s.primary or s.inputBg,
				BackgroundTransparency = isAct and 0.1 or 0.05,
				TextColor3 = isAct and s.accentContrast or s.textMuted,
				LayoutOrder = i,
				ZIndex = 14,
				Parent = filterBar,
			})
			Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = pill })
			Utils.Create("UIPadding", {
				PaddingLeft = UDim.new(0, 12),
				PaddingRight = UDim.new(0, 12),
				Parent = pill,
			})
			Utils.Create("UIStroke", {
				Color = isAct and s.primary or s.border,
				Thickness = 1,
				Transparency = isAct and 0.35 or 0.68,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Parent = pill,
			})
			Utils.ApplyFont(pill, s.fontFamily, isAct and "SemiBold" or "Medium")

			pill.MouseButton1Click:Connect(function()
				window:PlaySound("click")
				activeFilter = nameStr
				renderFilters()
				renderCards()
			end)
		end
	end

	renderCards = function()
		Utils.RestoreIdentity()
		for _, child in ipairs(gridInner:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end

		updateCellSize()
		local s = theme:Get()
		local q = string.lower(searchQuery)
		local fLower = string.lower(activeFilter or "all")
		local shownCount = 0

		for idx, item in ipairs(items) do
			local catMatch = (fLower == "" or fLower == "all")
				or (item.category and string.lower(tostring(item.category)) == fLower)
				or (item.rarity and string.lower(tostring(item.rarity)) == fLower)

			local searchMatch = true
			if q ~= "" then
				local hay = string.lower(
					tostring(item.title or "")
						.. " " .. tostring(item.subtitle or "")
						.. " " .. tostring(item.category or "")
						.. " " .. tostring(item.rarity or "")
						.. " " .. tostring(item.badge or "")
						.. " " .. tostring(item.id or "")
				)
				searchMatch = string.find(hay, q, 1, true) ~= nil
			end

			if catMatch and searchMatch then
				shownCount = shownCount + 1
				local itemId = tostring(item.id or idx)
				local isSelected = (selectedId ~= nil and tostring(selectedId) == itemId)
				local isActive = item.active == true
				local rarityCol = item.rarityColor
					or (item.rarity and theme:GetRarityColor(item.rarity))
					or s.primary

				local card = Utils.Create("TextButton", {
					Name = "Card_" .. itemId,
					AutoButtonColor = false,
					Text = "",
					BorderSizePixel = 0,
					BackgroundColor3 = isSelected and Utils.LerpColor(s.elevated, rarityCol, 0.14) or s.elevated,
					BackgroundTransparency = 0.04,
					ClipsDescendants = true,
					LayoutOrder = shownCount,
					ZIndex = 14,
					Parent = gridInner,
				})
				local cc = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.75), Parent = card })
				theme:BindCorner(cc, 0.75)

				local cStroke = Utils.Create("UIStroke", {
					Color = isSelected and rarityCol or s.border,
					Thickness = isSelected and 1.6 or 1,
					Transparency = isSelected and 0.12 or theme:GetStrokeTransparency(0.68),
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Parent = card,
				})

				-- Preview Container (Top 58%)
				local previewH = math.floor(cardHeight * 0.56)
				local preview = Utils.Create("Frame", {
					Name = "Preview",
					BorderSizePixel = 0,
					Size = UDim2.new(1, 0, 0, previewH),
					BackgroundColor3 = s.inputBg,
					ClipsDescendants = true,
					ZIndex = 15,
					Parent = card,
				})

				local usedModel = false
				if item.previewModel ~= nil then
					local vp = mountPreviewModel(preview, item.previewModel, 16)
					if vp then
						usedModel = true
					end
				end

				if not usedModel and item.previewImage and tostring(item.previewImage) ~= "" then
					Utils.Create("ImageLabel", {
						BackgroundTransparency = 1,
						Size = UDim2.new(1, -12, 1, -10),
						Position = UDim2.fromOffset(6, 5),
						Image = tostring(item.previewImage),
						ScaleType = Enum.ScaleType.Fit,
						ZIndex = 16,
						Parent = preview,
					})
				elseif not usedModel then
					local c1 = (typeof(item.previewColor) == "Color3") and item.previewColor or rarityCol
					local c2 = (typeof(item.previewSecondary) == "Color3") and item.previewSecondary or Utils.Darken(c1, 0.45)
					preview.BackgroundColor3 = Color3.new(1, 1, 1)
					Utils.Create("UIGradient", {
						Rotation = 135,
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, c1),
							ColorSequenceKeypoint.new(1, c2),
						}),
						Parent = preview,
					})
					-- Subtle luxury sheen overlay
					local sheen = Utils.Create("Frame", {
						BorderSizePixel = 0,
						BackgroundColor3 = Color3.new(1, 1, 1),
						BackgroundTransparency = 0.86,
						Size = UDim2.fromScale(1, 1),
						ZIndex = 16,
						Parent = preview,
					})
					Utils.Create("UIGradient", {
						Rotation = 120,
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.55),
							NumberSequenceKeypoint.new(0.42, 0.96),
							NumberSequenceKeypoint.new(1, 1),
						}),
						Parent = sheen,
					})
				end

				-- Top-left Badge
				if item.badge and tostring(item.badge) ~= "" then
					local bCol = item.badgeColor or rarityCol
					local pill = Utils.Create("Frame", {
						BorderSizePixel = 0,
						AutomaticSize = Enum.AutomaticSize.X,
						Position = UDim2.fromOffset(6, 6),
						Size = UDim2.fromOffset(0, 17),
						BackgroundColor3 = Color3.fromRGB(10, 12, 18),
						BackgroundTransparency = 0.24,
						ZIndex = 18,
						Parent = preview,
					})
					Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = pill })
					Utils.Create("UIStroke", { Color = bCol, Thickness = 1, Transparency = 0.45, Parent = pill })
					Utils.Create("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = pill })
					local bl = Utils.Create("TextLabel", {
						BackgroundTransparency = 1,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, 17),
						Text = tostring(item.badge),
						TextColor3 = Utils.Brighten(bCol, 0.22),
						TextSize = 9.5,
						ZIndex = 19,
						Parent = pill,
					})
					Utils.ApplyFont(bl, s.fontFamily, "Bold")
				end

				-- Top-right Selected / Active Checkmark
				if isSelected or isActive then
					local chkBg = Utils.Create("Frame", {
						BorderSizePixel = 0,
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, -6, 0, 6),
						Size = UDim2.fromOffset(18, 18),
						BackgroundColor3 = isActive and s.success or rarityCol,
						ZIndex = 18,
						Parent = preview,
					})
					Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = chkBg })
					local chk = Utils.Create("TextLabel", {
						BackgroundTransparency = 1,
						Size = UDim2.fromScale(1, 1),
						Text = "✓",
						TextColor3 = Color3.new(1, 1, 1),
						TextSize = 11,
						ZIndex = 19,
						Parent = chkBg,
					})
					Utils.ApplyFont(chk, s.fontFamily, "Bold")
				end

				-- Rarity Accent Edge Line
				Utils.Create("Frame", {
					BorderSizePixel = 0,
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.new(0, 0, 1, 0),
					Size = UDim2.new(1, 0, 0, 2),
					BackgroundColor3 = rarityCol,
					ZIndex = 18,
					Parent = preview,
				})

				-- Card Metadata Footer
				local meta = Utils.Create("Frame", {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(0, previewH),
					Size = UDim2.new(1, 0, 1, -previewH),
					ZIndex = 15,
					Parent = card,
				})
				Utils.Create("UIPadding", {
					PaddingTop = UDim.new(0, 7),
					PaddingBottom = UDim.new(0, 6),
					PaddingLeft = UDim.new(0, 8),
					PaddingRight = UDim.new(0, 8),
					Parent = meta,
				})

				local tLbl = Utils.Create("TextLabel", {
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, 16),
					Text = tostring(item.title or itemId),
					TextColor3 = s.text,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 16,
					Parent = meta,
				})
				Utils.ApplyFont(tLbl, s.fontFamily, "SemiBold")

				local subText = item.subtitle or item.rarity or item.category or ""
				local subLbl = Utils.Create("TextLabel", {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(0, 18),
					Size = UDim2.new(1, 0, 0, 14),
					Text = tostring(subText),
					TextColor3 = item.rarity and Utils.LerpColor(s.textMuted, rarityCol, 0.55) or s.textMuted,
					TextSize = 10.5,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 16,
					Parent = meta,
				})
				Utils.ApplyFont(subLbl, s.fontFamily, "Medium")

				card.MouseEnter:Connect(function()
					anim:Tween(cStroke, { Color = rarityCol, Transparency = 0.18 }, 0.14)
					if not isSelected then
						anim:Tween(card, { BackgroundColor3 = s.hoverBg }, 0.14)
					end
				end)
				card.MouseLeave:Connect(function()
					if not isSelected then
						anim:Tween(cStroke, { Color = s.border, Transparency = theme:GetStrokeTransparency(0.68) }, 0.16)
						anim:Tween(card, { BackgroundColor3 = s.elevated }, 0.16)
					end
				end)
				card.MouseButton1Click:Connect(function()
					window:PlaySound("click")
					selectedId = itemId
					renderCards()
					if type(opts.onSelect) == "function" then
						Utils.SafeCall("CardGrid:onSelect", opts.onSelect, item)
					end
				end)
			end
		end

		emptyLabel.Visible = (shownCount == 0)
		gridHost.Visible = (shownCount > 0)
		syncGridHeight()
	end

	if searchBox then
		maid:Connect(searchBox:GetPropertyChangedSignal("Text"), function()
			searchQuery = searchBox.Text
			if clearBtn then
				clearBtn.Visible = searchQuery ~= ""
			end
			renderCards()
		end)
		if clearBtn then
			maid:Connect(clearBtn.MouseButton1Click, function()
				searchBox.Text = ""
			end)
		end
	end

	-- Re-render grid cards cleanly when theme changes so colors update live
	local unsubTheme = theme:OnChange(function()
		if container.Parent ~= nil then
			renderFilters()
			renderCards()
		end
	end)
	maid:Add(unsubTheme)

	renderFilters()
	renderCards()

	return {
		Frame = container,
		SetItems = function(_, newItems)
			items = type(newItems) == "table" and newItems or {}
			renderCards()
		end,
		SetSelected = function(_, id, silent)
			selectedId = id and tostring(id) or nil
			renderCards()
			if not silent and selectedId ~= nil and type(opts.onSelect) == "function" then
				for _, it in ipairs(items) do
					if tostring(it.id) == selectedId then
						Utils.SafeCall("CardGrid:onSelect", opts.onSelect, it)
						break
					end
				end
			end
		end,
		GetSelected = function()
			return selectedId
		end,
		SetFilterTabs = function(_, tabs)
			filterTabs = type(tabs) == "table" and tabs or {}
			activeFilter = (#filterTabs > 0) and tostring(filterTabs[1]) or "All"
			renderFilters()
			renderCards()
		end,
		SetFilter = function(_, tabName)
			activeFilter = tostring(tabName or "All")
			renderFilters()
			renderCards()
		end,
		SetSearch = function(_, query)
			searchQuery = tostring(query or "")
			if searchBox then
				searchBox.Text = searchQuery
			end
			renderCards()
		end,
		Refresh = function()
			renderFilters()
			renderCards()
		end,
		SetVisible = function(_, vis)
			container.Visible = vis == true
		end,
		Destroy = function()
			unsubTheme()
			container:Destroy()
		end,
	}
end

return Components
end

-- [RUSH MODULE: ui/customization]
__MODULES["ui/customization"] = function(...)
-- src/ui/customization.luau
-- Built-in UI Customization Studio Tab:
-- 8 curated one-click theme preset gallery, live color pickers, glass opacity,
-- corner radius, UI scale, font family, stroke/glow intensity, menu blur,
-- animation speed, custom title/subtitle, toggle keybind, HUD widgets,
-- and unified Save/Load/Export/Import config persistence.

local requireModule = _G.__RUSH_REQUIRE
local Utils = requireModule("ui/utils")
local Theme = requireModule("ui/theme")

local Customization = {}

function Customization.Mount(window, opts)
	opts = opts or {}
	local theme = window._theme
	local anim = window._anim
	local maid = window._maid

	local tab = window:AddTab({
		id = opts.id or "customization",
		title = opts.title or "UI Studio",
		subtitle = opts.subtitle or "Live glassmorphic theme engine, HUD widgets, keybinds & config profiles",
		icon = opts.icon or "◈",
		order = opts.order or 900,
		badge = "LIVE THEME",
	})

	local controls = {}
	local syncing = false

	----------------------------------------------------------------------------
	-- 1. Full-Width Curated Theme Preset Gallery (8 Presets)
	----------------------------------------------------------------------------
	local gallerySec = tab:AddFullWidthSection({
		title = "Curated Theme Presets",
		description = "One-click luxury palettes — every surface, border, and control updates live.",
		badge = "8 PRESETS",
	})

	local galleryFrame = gallerySec:AddCustomFrame({
		height = 166,
		padding = 8,
		transparent = true,
	})

	local presetCards = {}
	local gridLayout = Utils.Create("UIGridLayout", {
		CellPadding = UDim2.fromOffset(8, 8),
		CellSize = UDim2.new(0.25, -6, 0, 70),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = galleryFrame,
	})
	local _ = gridLayout

	local function refreshPresetSelection()
		local activePreset = theme:Get().preset
		for name, info in pairs(presetCards) do
			local isAct = (name == activePreset)
			info.check.Visible = isAct
			info.stroke.Color = isAct and info.preset.primary or theme:Get().border
			info.stroke.Thickness = isAct and 1.6 or 1
			info.stroke.Transparency = isAct and 0.12 or 0.62
		end
	end

	for idx, presetName in ipairs(Theme.PresetOrder) do
		local p = Theme.Presets[presetName]
		local card = Utils.Create("TextButton", {
			Name = "Preset_" .. presetName,
			AutoButtonColor = false,
			Text = "",
			BorderSizePixel = 0,
			BackgroundColor3 = p.surface,
			ClipsDescendants = true,
			LayoutOrder = idx,
			ZIndex = 14,
			Parent = galleryFrame,
		})
		local cc = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.72), Parent = card })
		theme:BindCorner(cc, 0.72)

		local cStroke = Utils.Create("UIStroke", {
			Color = p.primary,
			Thickness = 1,
			Transparency = 0.62,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = card,
		})

		-- Top visual gradient swatch strip
		local swatchStrip = Utils.Create("Frame", {
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = 15,
			Parent = card,
		})
		Utils.Create("UIGradient", {
			Rotation = 15,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, p.primary),
				ColorSequenceKeypoint.new(1, p.secondary),
			}),
			Parent = swatchStrip,
		})

		-- Mini glass sheen on swatch
		local sheen = Utils.Create("Frame", {
			BorderSizePixel = 0,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.85,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 16,
			Parent = swatchStrip,
		})
		Utils.Create("UIGradient", {
			Rotation = 115,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.45),
				NumberSequenceKeypoint.new(0.45, 0.95),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = sheen,
		})

		-- Active checkmark badge
		local check = Utils.Create("Frame", {
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -5, 0, 4),
			Size = UDim2.fromOffset(17, 17),
			BackgroundColor3 = p.background,
			BackgroundTransparency = 0.12,
			Visible = false,
			ZIndex = 18,
			Parent = swatchStrip,
		})
		Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = check })
		local checkLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Text = "✓",
			TextColor3 = p.primary,
			TextSize = 11,
			ZIndex = 19,
			Parent = check,
		})
		Utils.ApplyFont(checkLbl, "Gotham", "Bold")

		-- Mini palette dots + title footer
		local footer = Utils.Create("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 26),
			Size = UDim2.new(1, 0, 1, -26),
			ZIndex = 15,
			Parent = card,
		})
		Utils.Create("UIPadding", {
			PaddingTop = UDim.new(0, 5),
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
			Parent = footer,
		})

		local nameLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 16),
			Text = presetName,
			TextColor3 = p.text,
			TextSize = 11.5,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 16,
			Parent = footer,
		})
		theme:Bind(nameLbl, function(l, s)
			Utils.ApplyFont(l, s.fontFamily, "SemiBold")
		end)

		local dotsRow = Utils.Create("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 20),
			Size = UDim2.new(1, 0, 0, 12),
			ZIndex = 16,
			Parent = footer,
		})
		Utils.Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 4),
			Parent = dotsRow,
		})
		for _, dotColor in ipairs({ p.background, p.card, p.primary, p.secondary }) do
			local d = Utils.Create("Frame", {
				BorderSizePixel = 0,
				Size = UDim2.fromOffset(9, 9),
				BackgroundColor3 = dotColor,
				ZIndex = 17,
				Parent = dotsRow,
			})
			Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = d })
			Utils.Create("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1, Transparency = 0.78, Parent = d })
		end

		presetCards[presetName] = {
			card = card,
			stroke = cStroke,
			check = check,
			preset = p,
		}

		maid:Connect(card.MouseEnter, function()
			anim:Tween(cStroke, { Color = p.primary, Transparency = 0.15 }, 0.14)
		end)
		maid:Connect(card.MouseLeave, function()
			refreshPresetSelection()
		end)
		maid:Connect(card.MouseButton1Click, function()
			window:PlaySound("click")
			window:SetTheme(presetName)
		end)
	end

	----------------------------------------------------------------------------
	-- 2. Left Column: Live Color Palette Editor
	----------------------------------------------------------------------------
	local colorSec = tab:AddSection({
		title = "Live Color Palette",
		description = "Fine-tune individual accent and glass surface tokens.",
		side = "left",
	})

	local s0 = theme:Get()

	controls.primary = colorSec:AddColorPicker({
		id = "ui_primary",
		title = "Primary Accent",
		description = "Active tabs, sliders, toggles, and focus glows",
		default = s0.primary,
		callback = function(c)
			if not syncing then
				theme:SetProperty("primary", c)
			end
		end,
	})

	controls.secondary = colorSec:AddColorPicker({
		id = "ui_secondary",
		title = "Secondary Accent",
		description = "Gradient sheen endpoint and highlight accents",
		default = s0.secondary,
		callback = function(c)
			if not syncing then
				theme:SetProperty("secondary", c)
			end
		end,
	})

	controls.background = colorSec:AddColorPicker({
		id = "ui_background",
		title = "Window Background",
		description = "Base obsidian canvas backdrop",
		default = s0.background,
		callback = function(c)
			if not syncing then
				theme:SetProperty("background", c)
			end
		end,
	})

	controls.card = colorSec:AddColorPicker({
		id = "ui_card",
		title = "Card Surface",
		description = "Elevated section panels and interactive surfaces",
		default = s0.card,
		callback = function(c)
			if not syncing then
				theme:SetProperty("card", c)
			end
		end,
	})

	controls.text = colorSec:AddColorPicker({
		id = "ui_text",
		title = "Text Color",
		description = "Primary typography (muted text auto-harmonizes)",
		default = s0.text,
		callback = function(c)
			if not syncing then
				theme:SetProperty("text", c)
			end
		end,
	})

	controls.accentGradient = colorSec:AddToggle({
		id = "ui_accent_gradient",
		title = "Accent Gradient Sheen",
		description = "Applies angled Primary -> Secondary gradients on active bars & pills",
		default = s0.accentGradient,
		callback = function(val)
			if not syncing then
				theme:SetProperty("accentGradient", val)
			end
		end,
	})

	----------------------------------------------------------------------------
	-- 3. Right Column: Glass, Geometry & Typography
	----------------------------------------------------------------------------
	local geoSec = tab:AddSection({
		title = "Glass, Geometry & Typography",
		description = "Customize translucency, rounding, scale, and fonts live.",
		side = "right",
	})

	controls.opacity = geoSec:AddSlider({
		id = "ui_opacity",
		title = "Glass Transparency",
		description = "Window & surface see-through glass intensity",
		min = 0,
		max = 45,
		step = 1,
		suffix = "%",
		default = math.floor((s0.opacity or 0.08) * 100 + 0.5),
		callback = function(v)
			if not syncing then
				theme:SetProperty("opacity", v / 100)
			end
		end,
	})

	controls.cornerRadius = geoSec:AddSlider({
		id = "ui_corner_radius",
		title = "Corner Radius",
		description = "Sharp studio geometry (4px) to ultra-rounded (16px)",
		min = 4,
		max = 16,
		step = 1,
		suffix = "px",
		default = s0.cornerRadius or 12,
		callback = function(v)
			if not syncing then
				theme:SetProperty("cornerRadius", v)
			end
		end,
	})

	controls.uiScale = geoSec:AddSlider({
		id = "ui_scale",
		title = "UI Scale",
		description = "Scales the main window smoothly for any resolution",
		min = 0.75,
		max = 1.30,
		step = 0.05,
		suffix = "x",
		default = s0.uiScale or 1.0,
		callback = function(v)
			if not syncing then
				theme:SetProperty("uiScale", v)
			end
		end,
	})

	controls.strokeIntensity = geoSec:AddSlider({
		id = "ui_stroke_intensity",
		title = "Stroke / Glow Intensity",
		description = "Controls 1px inner-glow border rim visibility",
		min = 0,
		max = 100,
		step = 5,
		suffix = "%",
		default = math.floor((s0.strokeIntensity or 0.72) * 100 + 0.5),
		callback = function(v)
			if not syncing then
				theme:SetProperty("strokeIntensity", v / 100)
			end
		end,
	})

	controls.fontFamily = geoSec:AddDropdown({
		id = "ui_font_family",
		title = "Font Family",
		options = { "Gotham", "BuilderSans", "Ubuntu", "RobotoMono" },
		default = s0.fontFamily or "Gotham",
		callback = function(val)
			if not syncing then
				theme:SetProperty("fontFamily", val)
			end
		end,
	})

	controls.animSpeed = geoSec:AddSegmented({
		id = "ui_anim_speed",
		title = "Animation Speed",
		options = { "Snappy", "Smooth", "Instant" },
		default = s0.animSpeed or "Smooth",
		callback = function(val)
			if not syncing then
				theme:SetProperty("animSpeed", val)
			end
		end,
	})

	----------------------------------------------------------------------------
	-- 4. Left Column: Effects, Window Identity & Keybinds
	----------------------------------------------------------------------------
	local fxSec = tab:AddSection({
		title = "Effects, Identity & Controls",
		description = "Background blur, custom branding, and toggle shortcut.",
		side = "left",
	})

	controls.blurEnabled = fxSec:AddToggle({
		id = "ui_blur_enabled",
		title = "Menu Background Blur",
		description = "Adds smooth Lighting BlurEffect while menu is open",
		default = s0.blurEnabled,
		callback = function(val)
			if not syncing then
				theme:SetProperty("blurEnabled", val)
				window:_syncBlur()
			end
		end,
	})

	controls.blurSize = fxSec:AddSlider({
		id = "ui_blur_size",
		title = "Blur Strength",
		min = 0,
		max = 24,
		step = 1,
		suffix = "px",
		default = s0.blurSize or 10,
		callback = function(v)
			if not syncing then
				theme:SetProperty("blurSize", v)
				window:_syncBlur()
			end
		end,
	})

	controls.toggleKey = fxSec:AddKeybind({
		id = "ui_toggle_key",
		title = "Menu Toggle Key",
		description = "Default: Insert (works anytime outside text inputs)",
		default = window:GetToggleKey(),
		allowNone = false,
		onChanged = function(newKey)
			if not syncing then
				window:SetToggleKey(newKey)
			end
		end,
	})

	controls.minimizeChip = fxSec:AddToggle({
		id = "ui_minimize_chip",
		title = "Floating Re-Open Chip",
		description = "Shows a compact pill to reopen Rush while minimized",
		default = window._hud and window._hud._minimizeChipEnabled ~= false,
		callback = function(val)
			if not syncing and window._hud then
				window._hud:SetMinimizeChipEnabled(val)
			end
		end,
	})

	controls.menuTitle = fxSec:AddInput({
		id = "ui_menu_title",
		title = "Menu Title",
		placeholder = "RUSH",
		default = window._title or "RUSH",
		callback = function(txt)
			if not syncing then
				local clean = (txt and txt ~= "") and txt or "RUSH"
				window:SetTitle(clean, window._subtitle)
			end
		end,
	})

	controls.menuSubtitle = fxSec:AddInput({
		id = "ui_menu_subtitle",
		title = "Menu Subtitle",
		placeholder = "Client Visuals & Skin Studio",
		default = window._subtitle or "",
		callback = function(txt)
			if not syncing then
				window:SetTitle(window._title, txt or "")
			end
		end,
	})

	----------------------------------------------------------------------------
	-- 5. Right Column: HUD Overlays & Config Persistence Studio
	----------------------------------------------------------------------------
	local hudSec = tab:AddSection({
		title = "HUD Widgets & Config Profiles",
		description = "Toggle floating HUD pills and save/load all Rush settings.",
		side = "right",
	})

	controls.watermark = hudSec:AddToggle({
		id = "ui_watermark",
		title = "Watermark HUD",
		description = "Floating glass pill with live FPS, Ping, and Local Time",
		default = window._hud and window._hud._watermarkVisible ~= false,
		callback = function(val)
			if not syncing then
				window:SetWatermarkVisible(val)
			end
		end,
	})

	controls.watermarkPos = hudSec:AddSegmented({
		id = "ui_watermark_pos",
		title = "Watermark Corner",
		options = { "Top Left", "Top Right" },
		default = window._hud and window._hud._watermarkPosition or "Top Right",
		callback = function(val)
			if not syncing and window._hud then
				window._hud:SetWatermarkPosition(val)
			end
		end,
	})

	controls.activeModules = hudSec:AddToggle({
		id = "ui_active_modules",
		title = "Active Modules HUD",
		description = "Floating draggable pill listing active visual modules",
		default = window._hud and window._hud._activeModulesVisible ~= false,
		callback = function(val)
			if not syncing then
				window:SetActiveModulesVisible(val)
			end
		end,
	})

	hudSec:AddDivider()

	local profileInput = hudSec:AddInput({
		id = "ui_profile_name",
		title = "Profile Name",
		placeholder = "default",
		default = "default",
	})

	hudSec:AddButtonRow({
		buttons = {
			{
				title = "Save Config",
				variant = "primary",
				callback = function()
					local name = profileInput:Get()
					if not name or name == "" then
						name = "default"
					end
					local ok, msg = window:SaveConfig(name)
					window:Notify({
						title = ok and "Config Saved" or "Save Failed",
						message = ok and ("Profile '" .. name .. "' saved cleanly.") or tostring(msg),
						kind = ok and "success" or "error",
						duration = 3.5,
					})
				end,
			},
			{
				title = "Load Config",
				variant = "secondary",
				callback = function()
					local name = profileInput:Get()
					if not name or name == "" then
						name = "default"
					end
					local ok, msg = window:LoadConfig(name)
					window:Notify({
						title = ok and "Config Loaded" or "Load Failed",
						message = ok and ("Profile '" .. name .. "' applied.") or tostring(msg),
						kind = ok and "success" or "warning",
						duration = 3.5,
					})
				end,
			},
		},
	})

	hudSec:AddButton({
		title = "Reset UI Defaults",
		variant = "danger",
		callback = function()
			window:ResetConfig()
			window:Notify({
				title = "Defaults Restored",
				message = "Theme, glass, and HUD settings restored to Obsidian Violet.",
				kind = "info",
				duration = 3.5,
			})
		end,
	})

	hudSec:AddDivider()

	local jsonInput = hudSec:AddInput({
		id = "ui_config_json",
		title = "JSON Export / Import",
		placeholder = "Click Export or paste profile JSON here...",
		default = "",
	})

	hudSec:AddButtonRow({
		buttons = {
			{
				title = "Export JSON",
				variant = "secondary",
				callback = function()
					local jsonStr = window:ExportConfig()
					jsonInput:Set(jsonStr or "", true)
					local copied = jsonStr and Utils.SetClipboard(jsonStr) or false
					window:Notify({
						title = "Profile Exported",
						message = copied and "JSON placed in input box & copied to clipboard." or "JSON placed in input box.",
						kind = "success",
						duration = 3.5,
					})
				end,
			},
			{
				title = "Import JSON",
				variant = "primary",
				callback = function()
					local raw = jsonInput:Get()
					local ok, msg = window:ImportConfig(raw)
					window:Notify({
						title = ok and "Profile Imported" or "Import Failed",
						message = ok and "All settings restored from JSON." or tostring(msg),
						kind = ok and "success" or "error",
						duration = 3.5,
					})
				end,
			},
		},
	})

	hudSec:AddLabel({
		text = Utils.HasFileSystem()
			and ("Filesystem storage active: " .. tostring(window._configFolder or "RushHub") .. "/*.json")
			or "Filesystem unavailable — using in-memory JSON Export / Import.",
		kind = Utils.HasFileSystem() and "success" or "warning",
		badge = Utils.HasFileSystem() and "STORAGE OK" or "JSON MODE",
	})

	----------------------------------------------------------------------------
	-- Reactive Sync (Theme -> Customization Controls)
	----------------------------------------------------------------------------
	local function syncControlsFromState()
		syncing = true
		local s = theme:Get()
		controls.primary:Set(s.primary, true)
		controls.secondary:Set(s.secondary, true)
		controls.background:Set(s.background, true)
		controls.card:Set(s.card, true)
		controls.text:Set(s.text, true)
		controls.accentGradient:Set(s.accentGradient == true, true)
		controls.opacity:Set(math.floor((s.opacity or 0.08) * 100 + 0.5), true)
		controls.cornerRadius:Set(s.cornerRadius or 12, true)
		controls.uiScale:Set(s.uiScale or 1.0, true)
		controls.strokeIntensity:Set(math.floor((s.strokeIntensity or 0.72) * 100 + 0.5), true)
		controls.fontFamily:Set(s.fontFamily or "Gotham", true)
		controls.animSpeed:Set(s.animSpeed or "Smooth", true)
		controls.blurEnabled:Set(s.blurEnabled == true, true)
		controls.blurSize:Set(s.blurSize or 10, true)
		controls.toggleKey:Set(window:GetToggleKey(), true)
		controls.menuTitle:Set(window._title or "RUSH", true)
		controls.menuSubtitle:Set(window._subtitle or "", true)
		if window._hud then
			controls.watermark:Set(window._hud._watermarkVisible == true, true)
			controls.watermarkPos:Set(window._hud._watermarkPosition or "Top Right", true)
			controls.activeModules:Set(window._hud._activeModulesVisible == true, true)
			controls.minimizeChip:Set(window._hud._minimizeChipEnabled == true, true)
		end
		refreshPresetSelection()
		syncing = false
	end

	local unsubTheme = window:OnThemeChanged(function()
		syncControlsFromState()
	end)
	maid:Add(unsubTheme)

	-- Register unified UI config key
	window:RegisterConfigKey("ui_customization", function()
		return {
			theme = theme:ExportState(),
			title = window._title,
			subtitle = window._subtitle,
			toggleKey = window:GetToggleKey(),
			watermark = window._hud and window._hud._watermarkVisible or false,
			watermarkPos = window._hud and window._hud._watermarkPosition or "Top Right",
			activeModules = window._hud and window._hud._activeModulesVisible or false,
			minimizeChip = window._hud and window._hud._minimizeChipEnabled or true,
			soundsEnabled = window:GetSoundsEnabled(),
		}
	end, function(data)
		if type(data) ~= "table" then
			return
		end
		if type(data.theme) == "table" then
			window:SetTheme(data.theme)
		end
		if type(data.title) == "string" then
			window:SetTitle(data.title, type(data.subtitle) == "string" and data.subtitle or window._subtitle)
		end
		if typeof(data.toggleKey) == "EnumItem" and data.toggleKey.EnumType == Enum.KeyCode then
			window:SetToggleKey(data.toggleKey)
		end
		if type(data.watermark) == "boolean" then
			window:SetWatermarkVisible(data.watermark)
		end
		if type(data.watermarkPos) == "string" and window._hud then
			window._hud:SetWatermarkPosition(data.watermarkPos)
		end
		if type(data.activeModules) == "boolean" then
			window:SetActiveModulesVisible(data.activeModules)
		end
		if type(data.minimizeChip) == "boolean" and window._hud then
			window._hud:SetMinimizeChipEnabled(data.minimizeChip)
		end
		if type(data.soundsEnabled) == "boolean" then
			window:SetSoundsEnabled(data.soundsEnabled)
		end
		syncControlsFromState()
	end)

	syncControlsFromState()
	return tab
end

return Customization
end

-- [RUSH MODULE: ui/hud]
__MODULES["ui/hud"] = function(...)
-- src/ui/hud.luau
-- Floating obsidian-glass HUD widgets & notification toast stack:
-- 1) Watermark Pill (Title, smoothed FPS, live Ping, Local Time)
-- 2) Active Modules Pill Card (registered via window:SetModuleActive)
-- 3) Compact Floating Re-Open Chip (shown when minimized/hidden if enabled)
-- 4) Notification Toast Stack (info / success / warning / error + progress bar)

local requireModule = _G.__RUSH_REQUIRE
local Utils = requireModule("ui/utils")

local HUD = {}
HUD.__index = HUD

function HUD.New(window)
	local self = setmetatable({
		_window = window,
		_theme = window._theme,
		_anim = window._anim,
		_maid = window._maid,
		_root = window._screenGui,

		_watermarkVisible = true,
		_watermarkPosition = "Top Right",
		_activeModulesVisible = true,
		_minimizeChipEnabled = true,

		_modules = {}, -- [name] = { name, detail, order, row }
		_moduleCounter = 0,
		_toasts = {},
	}, HUD)

	self:_buildWatermark()
	self:_buildActiveModules()
	self:_buildMinimizeChip()
	self:_buildToastStack()
	self:_startTelemetryLoop()

	return self
end

--------------------------------------------------------------------------------
-- 1. Watermark Pill
--------------------------------------------------------------------------------
function HUD:_buildWatermark()
	local theme = self._theme

	local frame = Utils.Create("Frame", {
		Name = "RushWatermark",
		BackgroundTransparency = theme:GetSurfaceTransparency("hud"),
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 34),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 16),
		ZIndex = 40,
		Visible = self._watermarkVisible,
		Parent = self._root,
	})
	self._watermarkFrame = frame

	local corner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.75), Parent = frame })
	theme:BindCorner(corner, 0.75)

	local stroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = frame,
	})
	theme:BindStroke(stroke, "default", 0.58)
	local strokeGrad = Utils.Create("UIGradient", { Rotation = 35, Parent = stroke })
	theme:Bind(strokeGrad, function(g, _, tm)
		g.Color = tm:GetBorderGradientSequence()
	end)

	theme:Bind(frame, function(f, s, tm)
		f.BackgroundColor3 = s.surface
		f.BackgroundTransparency = tm:GetSurfaceTransparency("hud")
	end)

	-- Glowing top accent edge
	local accentBar = Utils.Create("Frame", {
		Name = "AccentLine",
		BorderSizePixel = 0,
		Size = UDim2.new(1, -20, 0, 2),
		Position = UDim2.new(0.5, 0, 0, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		ZIndex = 42,
		Parent = frame,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = accentBar })
	local accentGrad = Utils.Create("UIGradient", { Rotation = 0, Parent = accentBar })
	theme:Bind(accentBar, function(f, s)
		f.BackgroundColor3 = s.accentGradient and Color3.new(1, 1, 1) or s.primary
	end)
	theme:BindAccentGradient(accentGrad)

	local inner = Utils.Create("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 34),
		ZIndex = 41,
		Parent = frame,
	})
	Utils.Create("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 14),
		Parent = inner,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = inner,
	})

	-- Glowing brand dot
	local dot = Utils.Create("Frame", {
		Name = "Dot",
		Size = UDim2.fromOffset(8, 8),
		BorderSizePixel = 0,
		LayoutOrder = 1,
		ZIndex = 42,
		Parent = inner,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = dot })
	theme:BindProps(dot, { BackgroundColor3 = "primary" })

	local titleLbl = Utils.Create("TextLabel", {
		Name = "BrandTitle",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		Text = self._window._title or "RUSH",
		TextSize = 13,
		LayoutOrder = 2,
		ZIndex = 42,
		Parent = inner,
	})
	theme:BindText(titleLbl, "text", "Bold")
	self._watermarkTitle = titleLbl

	local function makeSep(order)
		local sep = Utils.Create("Frame", {
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(1, 12),
			LayoutOrder = order,
			ZIndex = 42,
			Parent = inner,
		})
		theme:BindProps(sep, { BackgroundColor3 = "border" })
		return sep
	end

	makeSep(3)

	local fpsLbl = Utils.Create("TextLabel", {
		Name = "FPS",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		Text = "60 FPS",
		TextSize = 11.5,
		LayoutOrder = 4,
		ZIndex = 42,
		Parent = inner,
	})
	theme:BindText(fpsLbl, "textMuted", "Medium", true)
	self._fpsLabel = fpsLbl

	makeSep(5)

	local pingLbl = Utils.Create("TextLabel", {
		Name = "Ping",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		Text = "-- ms",
		TextSize = 11.5,
		LayoutOrder = 6,
		ZIndex = 42,
		Parent = inner,
	})
	theme:BindText(pingLbl, "textMuted", "Medium", true)
	self._pingLabel = pingLbl

	makeSep(7)

	local clockLbl = Utils.Create("TextLabel", {
		Name = "Clock",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		Text = os.date("%H:%M:%S"),
		TextSize = 11.5,
		LayoutOrder = 8,
		ZIndex = 42,
		Parent = inner,
	})
	theme:BindText(clockLbl, "primary", "Medium", true)
	self._clockLabel = clockLbl

	Utils.MakeDraggable(frame, frame, self._maid)
end

function HUD:SetWatermarkVisible(visible)
	self._watermarkVisible = visible == true
	if self._watermarkFrame then
		self._watermarkFrame.Visible = self._watermarkVisible
	end
end

function HUD:SetWatermarkPosition(posName)
	self._watermarkPosition = posName or "Top Right"
	if not self._watermarkFrame then
		return
	end
	if self._watermarkPosition == "Top Left" then
		self._watermarkFrame.AnchorPoint = Vector2.new(0, 0)
		self._watermarkFrame.Position = UDim2.new(0, 18, 0, 16)
	else
		self._watermarkFrame.AnchorPoint = Vector2.new(1, 0)
		self._watermarkFrame.Position = UDim2.new(1, -18, 0, 16)
	end
end

function HUD:SetTitle(title)
	if self._watermarkTitle then
		self._watermarkTitle.Text = tostring(title or "RUSH")
	end
	if self._chipLabel then
		self._chipLabel.Text = string.format("%s  •  %s", tostring(title or "RUSH"), Utils.KeyCodeDisplayName(self._window:GetToggleKey()))
	end
end

--------------------------------------------------------------------------------
-- 2. Active Modules Floating Card
--------------------------------------------------------------------------------
function HUD:_buildActiveModules()
	local theme = self._theme

	local frame = Utils.Create("Frame", {
		Name = "RushActiveModules",
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromOffset(206, 0),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 62),
		ZIndex = 38,
		Visible = false,
		Parent = self._root,
	})
	self._modulesFrame = frame

	local corner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.8), Parent = frame })
	theme:BindCorner(corner, 0.8)

	local stroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = frame,
	})
	theme:BindStroke(stroke, "default", 0.62)
	theme:Bind(frame, function(f, s, tm)
		f.BackgroundColor3 = s.surface
		f.BackgroundTransparency = tm:GetSurfaceTransparency("hud")
	end)

	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 9),
		PaddingBottom = UDim.new(0, 9),
		PaddingLeft = UDim.new(0, 11),
		PaddingRight = UDim.new(0, 11),
		Parent = frame,
	})

	local layout = Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 5),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = frame,
	})
	self._modulesLayout = layout

	-- Header row
	local header = Utils.Create("Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		LayoutOrder = 0,
		ZIndex = 39,
		Parent = frame,
	})
	local headerTitle = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -30, 1, 0),
		Text = "ACTIVE MODULES",
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 40,
		Parent = header,
	})
	theme:BindText(headerTitle, "textMuted", "Bold")

	local countPill = Utils.Create("TextLabel", {
		Name = "Count",
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(22, 16),
		Position = UDim2.new(1, -22, 0.5, -8),
		Text = "0",
		TextSize = 10,
		ZIndex = 40,
		Parent = header,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = countPill })
	theme:Bind(countPill, function(lbl, s)
		lbl.BackgroundColor3 = s.accentSoft
		lbl.TextColor3 = s.primary
		Utils.ApplyFont(lbl, "RobotoMono", "Bold")
	end)
	self._modulesCountPill = countPill

	local divider = Utils.Create("Frame", {
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundTransparency = 0.65,
		LayoutOrder = 1,
		ZIndex = 39,
		Parent = frame,
	})
	theme:BindProps(divider, { BackgroundColor3 = "border" })

	local listHolder = Utils.Create("Frame", {
		Name = "List",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 2,
		ZIndex = 39,
		Parent = frame,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = listHolder,
	})
	self._modulesList = listHolder

	Utils.MakeDraggable(frame, frame, self._maid)
end

function HUD:_refreshModulesVisibility()
	local count = 0
	for _ in pairs(self._modules) do
		count = count + 1
	end
	if self._modulesCountPill then
		self._modulesCountPill.Text = tostring(count)
	end
	if self._modulesFrame then
		self._modulesFrame.Visible = self._activeModulesVisible and count > 0
	end
end

function HUD:SetActiveModulesVisible(visible)
	self._activeModulesVisible = visible == true
	self:_refreshModulesVisibility()
end

function HUD:SetModuleActive(name, isActive, detail)
	Utils.RestoreIdentity()
	if type(name) ~= "string" or name == "" then
		return
	end
	local existing = self._modules[name]
	if isActive then
		if existing then
			existing.detail = detail
			if existing.detailLabel then
				local hasDetail = detail ~= nil and tostring(detail) ~= ""
				existing.detailLabel.Visible = hasDetail
				existing.detailLabel.Text = hasDetail and tostring(detail) or ""
			end
		else
			self._moduleCounter = self._moduleCounter + 1
			local theme = self._theme
			local row = Utils.Create("Frame", {
				Name = "Mod_" .. name,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 24),
				LayoutOrder = self._moduleCounter,
				ZIndex = 40,
				Parent = self._modulesList,
			})
			local rc = Utils.Create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = row })
			theme:BindCorner(rc, 0.5)
			theme:Bind(row, function(f, s)
				f.BackgroundColor3 = s.card
				f.BackgroundTransparency = 0.25
			end)

			local bar = Utils.Create("Frame", {
				BorderSizePixel = 0,
				Size = UDim2.new(0, 2, 0, 12),
				Position = UDim2.new(0, 4, 0.5, -6),
				ZIndex = 41,
				Parent = row,
			})
			Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = bar })
			theme:BindProps(bar, { BackgroundColor3 = "primary" })

			local nameLbl = Utils.Create("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(1, -76, 1, 0),
				Text = name,
				TextSize = 11.5,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 41,
				Parent = row,
			})
			theme:BindText(nameLbl, "text", "Medium")

			local hasDetail = detail ~= nil and tostring(detail) ~= ""
			local detailLbl = Utils.Create("TextLabel", {
				BackgroundTransparency = 1,
				Position = UDim2.new(1, -64, 0, 0),
				Size = UDim2.new(0, 58, 1, 0),
				Text = hasDetail and tostring(detail) or "",
				TextSize = 10.5,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Visible = hasDetail,
				ZIndex = 41,
				Parent = row,
			})
			theme:BindText(detailLbl, "primary", "Medium", true)

			self._modules[name] = {
				name = name,
				detail = detail,
				row = row,
				detailLabel = detailLbl,
			}
		end
	else
		if existing then
			self._modules[name] = nil
			if existing.row then
				existing.row:Destroy()
			end
		end
	end
	self:_refreshModulesVisibility()
end

--------------------------------------------------------------------------------
-- 3. Floating Minimized Re-Open Chip
--------------------------------------------------------------------------------
function HUD:_buildMinimizeChip()
	local theme = self._theme

	local chip = Utils.Create("TextButton", {
		Name = "RushMinimizeChip",
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 34),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		ZIndex = 45,
		Visible = false,
		Parent = self._root,
	})
	self._minimizeChip = chip

	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = chip })
	local stroke = Utils.Create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = chip,
	})
	theme:BindStroke(stroke, "accent", 0.35)
	theme:Bind(chip, function(f, s, tm)
		f.BackgroundColor3 = s.surface
		f.BackgroundTransparency = tm:GetSurfaceTransparency("hud")
	end)

	Utils.Create("UIPadding", {
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 16),
		Parent = chip,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 8),
		Parent = chip,
	})

	local glyph = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(14, 14),
		Text = "◈",
		TextSize = 14,
		ZIndex = 46,
		Parent = chip,
	})
	theme:BindText(glyph, "primary", "Bold")

	local label = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 18),
		Text = string.format("%s  •  %s", self._window._title or "RUSH", Utils.KeyCodeDisplayName(self._window:GetToggleKey())),
		TextSize = 12,
		ZIndex = 46,
		Parent = chip,
	})
	theme:BindText(label, "text", "SemiBold")
	self._chipLabel = label

	self._maid:Connect(chip.MouseEnter, function()
		self._anim:Tween(chip, { BackgroundColor3 = theme:Get().card }, 0.16)
	end)
	self._maid:Connect(chip.MouseLeave, function()
		self._anim:Tween(chip, { BackgroundColor3 = theme:Get().surface }, 0.16)
	end)
	self._maid:Connect(chip.MouseButton1Click, function()
		self._window:PlaySound("click")
		self._window:Toggle(true)
	end)
end

function HUD:SetMinimizeChipEnabled(enabled)
	self._minimizeChipEnabled = enabled == true
	self:UpdateMinimizeChipVisibility()
end

function HUD:UpdateMinimizeChipVisibility()
	if not self._minimizeChip then
		return
	end
	local shouldShow = self._minimizeChipEnabled and (not self._window:IsVisible())
	self._minimizeChip.Visible = shouldShow
	if self._chipLabel then
		self._chipLabel.Text = string.format(
			"%s  •  %s",
			tostring(self._window._title or "RUSH"),
			Utils.KeyCodeDisplayName(self._window:GetToggleKey())
		)
	end
end

--------------------------------------------------------------------------------
-- 4. Notification Toast Stack
--------------------------------------------------------------------------------
function HUD:_buildToastStack()
	local stack = Utils.Create("Frame", {
		Name = "RushToastStack",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -20),
		Size = UDim2.fromOffset(320, 420),
		ZIndex = 900,
		Parent = self._root,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = stack,
	})
	self._toastStack = stack
	self._toastSeq = 0
end

local KIND_ICONS = {
	info = "i",
	success = "✓",
	warning = "!",
	error = "✕",
}

function HUD:Notify(opts)
	Utils.RestoreIdentity()
	opts = opts or {}
	local title = tostring(opts.title or "Notice")
	local message = tostring(opts.message or "")
	local kind = opts.kind or "info"
	local duration = tonumber(opts.duration) or 4
	local theme = self._theme
	local state = theme:Get()

	local accentColor = state.info
	if kind == "success" then
		accentColor = state.success
	elseif kind == "warning" then
		accentColor = state.warning
	elseif kind == "error" then
		accentColor = state.danger
	end

	self._window:PlaySound(kind == "error" and "error" or "notify")

	self._toastSeq = self._toastSeq + 1
	local wrapper = Utils.Create("Frame", {
		Name = "ToastWrap_" .. tostring(self._toastSeq),
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = self._toastSeq,
		ClipsDescendants = false,
		ZIndex = 901,
		Parent = self._toastStack,
	})

	local card = Utils.Create("TextButton", {
		Name = "ToastCard",
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Position = UDim2.fromOffset(340, 0),
		BackgroundColor3 = state.surface,
		BackgroundTransparency = 0.04,
		ClipsDescendants = true,
		ZIndex = 902,
		Parent = wrapper,
	})
	local corner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.85), Parent = card })
	theme:BindCorner(corner, 0.85)
	local stroke = Utils.Create("UIStroke", {
		Color = accentColor,
		Thickness = 1,
		Transparency = 0.55,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = card,
	})
	theme:Bind(card, function(f, s)
		f.BackgroundColor3 = s.surface
	end)

	-- Left accent strip
	Utils.Create("Frame", {
		Name = "Strip",
		BorderSizePixel = 0,
		BackgroundColor3 = accentColor,
		Size = UDim2.new(0, 3, 1, -14),
		Position = UDim2.new(0, 0, 0, 7),
		ZIndex = 904,
		Parent = card,
	})

	local body = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		ZIndex = 903,
		Parent = card,
	})
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 11),
		PaddingBottom = UDim.new(0, 13),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		Parent = body,
	})

	-- Icon badge
	local iconBg = Utils.Create("Frame", {
		BorderSizePixel = 0,
		BackgroundColor3 = accentColor,
		BackgroundTransparency = 0.82,
		Size = UDim2.fromOffset(24, 24),
		Position = UDim2.fromOffset(0, 2),
		ZIndex = 904,
		Parent = body,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = iconBg })
	local iconLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = KIND_ICONS[kind] or "i",
		TextColor3 = accentColor,
		TextSize = 12,
		ZIndex = 905,
		Parent = iconBg,
	})
	Utils.ApplyFont(iconLbl, state.fontFamily, "Bold")

	local textCol = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.fromOffset(34, 0),
		Size = UDim2.new(1, -34, 0, 0),
		ZIndex = 904,
		Parent = body,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 3),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = textCol,
	})

	local titleLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Text = title,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		LayoutOrder = 1,
		ZIndex = 905,
		Parent = textCol,
	})
	theme:BindText(titleLbl, "text", "SemiBold")

	if message ~= "" then
		local msgLbl = Utils.Create("TextLabel", {
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Text = message,
			TextSize = 11.5,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			LayoutOrder = 2,
			ZIndex = 905,
			Parent = textCol,
		})
		theme:BindText(msgLbl, "textMuted", "Regular")
	end

	-- Bottom progress bar
	local progTrack = Utils.Create("Frame", {
		BorderSizePixel = 0,
		BackgroundColor3 = state.border,
		BackgroundTransparency = 0.85,
		Size = UDim2.new(1, 0, 0, 2),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		ZIndex = 905,
		Parent = card,
	})
	local progFill = Utils.Create("Frame", {
		BorderSizePixel = 0,
		BackgroundColor3 = accentColor,
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 906,
		Parent = progTrack,
	})

	-- Slide in
	self._anim:Tween(card, { Position = UDim2.fromOffset(0, 0) }, 0.30, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "toastIn")

	local dismissed = false
	local function dismiss()
		if dismissed then
			return
		end
		dismissed = true
		local t = self._anim:Tween(
			card,
			{ Position = UDim2.fromOffset(350, 0), BackgroundTransparency = 1 },
			0.22,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In,
			"toastOut"
		)
		self._anim:Tween(stroke, { Transparency = 1 }, 0.20)
		if t then
			t.Completed:Once(function()
				pcall(function()
					wrapper:Destroy()
				end)
			end)
		else
			pcall(function()
				wrapper:Destroy()
			end)
		end
	end

	self._maid:Connect(card.MouseButton1Click, dismiss)

	-- Drain progress bar linearly
	if duration > 0 then
		pcall(function()
			local tween = Utils.TweenService:Create(
				progFill,
				TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
				{ Size = UDim2.new(0, 0, 1, 0) }
			)
			tween:Play()
		end)
		task.delay(duration, dismiss)
	end
end

--------------------------------------------------------------------------------
-- 5. Live Telemetry Loop (Smoothed FPS, Ping, Local Clock)
--------------------------------------------------------------------------------
function HUD:_startTelemetryLoop()
	local smoothedFps = 60
	local elapsed = 0

	self._maid:Connect(Utils.RunService.RenderStepped, function(dt)
		if dt > 0 and dt < 1 then
			local instant = 1 / dt
			smoothedFps = smoothedFps * 0.9 + instant * 0.1
		end
		elapsed = elapsed + dt
		if elapsed < 0.25 then
			return
		end
		elapsed = 0

		if not self._watermarkVisible then
			return
		end

		if self._fpsLabel then
			self._fpsLabel.Text = string.format("%d FPS", math.floor(smoothedFps + 0.5))
		end

		if self._pingLabel then
			local pingMs = nil
			pcall(function()
				local net = Utils.Stats:FindFirstChild("Network")
				local srv = net and net:FindFirstChild("ServerStatsItem")
				local item = srv and srv:FindFirstChild("Data Ping")
				if item then
					pingMs = math.floor(item:GetValue() + 0.5)
				end
			end)
			if pingMs ~= nil then
				self._pingLabel.Text = string.format("%d ms", pingMs)
			else
				self._pingLabel.Text = "-- ms"
			end
		end

		if self._clockLabel then
			self._clockLabel.Text = os.date("%H:%M:%S")
		end
	end, "hud_telemetry")
end

return HUD
end

-- [RUSH MODULE: ui/init]
__MODULES["ui/init"] = function(...)
-- src/ui/init.luau
-- Rush UI Core Entry Module:
-- Obsidian-glass dark-luxury ScreenGui Window, Tab Navigation, 2-Column + Full-Width Layout,
-- Overlay Popover Portal, Menu Blur (__RushHub_MenuBlur), Insert Key Toggle,
-- Config Registry, HUD Integration, and Built-in UI Customization Studio.

local requireModule = _G.__RUSH_REQUIRE
local Utils = requireModule("ui/utils")
local Theme = requireModule("ui/theme")
local Animations = requireModule("ui/animations")
local Components = requireModule("ui/components")
local HUD = requireModule("ui/hud")
local Customization = requireModule("ui/customization")

local UI = {}
UI.Version = "1.0.0"
UI.Presets = Theme.PresetOrder
UI.Theme = Theme

local BLUR_NAME = "__RushHub_MenuBlur"

--------------------------------------------------------------------------------
-- Window Class
--------------------------------------------------------------------------------
local Window = {}
Window.__index = Window

local function buildWindow(opts)
	opts = opts or {}

	local maid = Utils.NewMaid()
	local theme = Theme.New(opts.theme or "Obsidian Violet")
	local anim = Animations.New(theme)

	local screenGui = Utils.Create("ScreenGui", {
		Name = "RushHub_UI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = tonumber(opts.displayOrder) or 1000,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	Utils.MountGui(screenGui)
	theme:SetRoot(screenGui)
	maid:Add(screenGui)

	local self = setmetatable({
		_maid = maid,
		_theme = theme,
		_anim = anim,
		_screenGui = screenGui,
		_destroyed = false,

		_title = tostring(opts.title or "RUSH"),
		_subtitle = tostring(opts.subtitle or "Client Studio"),
		_version = tostring(opts.version or "v1.0"),
		_configFolder = tostring(opts.configFolder or "RushHub"),
		_toggleKey = (typeof(opts.toggleKey) == "EnumItem" and opts.toggleKey.EnumType == Enum.KeyCode)
			and opts.toggleKey
			or Enum.KeyCode.Insert,

		_visible = opts.startVisible ~= false,
		_soundsEnabled = false,
		_isRecordingKeybind = false,
		_hasShownHideHint = false,

		_tabs = {},
		_tabsById = {},
		_activeTabId = nil,
		_configRegistry = {},
		_activePopover = nil,
		_blurEffect = nil,
	}, Window)

	-- Clean any stale blur left from an interrupted previous run (never touches game effects!)
	pcall(function()
		local stale = Utils.Lighting:FindFirstChild(BLUR_NAME)
		if stale and stale:IsA("BlurEffect") then
			stale:Destroy()
		end
	end)

	self:_buildOverlayLayer()
	self:_buildMainShell(opts.size)
	self:_setupInputHandlers()

	-- Mount HUD overlays
	self._hud = HUD.New(self)
	if opts.watermark ~= nil then
		self._hud:SetWatermarkVisible(opts.watermark == true)
	end
	if opts.activeModulesHud ~= nil then
		self._hud:SetActiveModulesVisible(opts.activeModulesHud == true)
	end
	if opts.minimizeChip ~= nil then
		self._hud:SetMinimizeChipEnabled(opts.minimizeChip == true)
	end

	-- React to theme UI scale / blur changes live
	local unsubTheme = theme:OnChange(function(state)
		if self._uiScale and self._visible then
			self._anim:Tween(self._uiScale, { Scale = state.uiScale or 1.0 }, 0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "uiScale")
		end
		if self._shadow then
			self._shadow:SetRadius(state.cornerRadius or 12)
		end
		if self._presetBadgeText then
			self._presetBadgeText.Text = tostring(state.preset or "Custom")
		end
		self:_syncBlur()
	end)
	maid:Add(unsubTheme)

	-- Auto-mount built-in UI Customization Studio tab
	if opts.includeCustomizationTab ~= false then
		Customization.Mount(self)
	end

	-- Apply initial visibility & blur cleanly
	if self._visible then
		self._windowHolder.Visible = true
		self:_syncBlur()
		local targetScale = theme:Get().uiScale or 1.0
		self._anim:AnimateWindowOpen(
			self._windowHolder,
			self._uiScale,
			targetScale,
			self._blurEffect,
			theme:Get().blurEnabled and (theme:Get().blurSize or 10) or 0
		)
	else
		self._windowHolder.Visible = false
		self._hud:UpdateMinimizeChipVisibility()
	end

	return self
end

--------------------------------------------------------------------------------
-- Overlay Portal Layer (for Dropdown & ColorPicker Popovers)
--------------------------------------------------------------------------------
function Window:_buildOverlayLayer()
	local layer = Utils.Create("Frame", {
		Name = "OverlayLayer",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 500,
		Parent = self._screenGui,
	})
	self._overlayLayer = layer

	local backdrop = Utils.Create("TextButton", {
		Name = "Backdrop",
		AutoButtonColor = false,
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 501,
		Parent = layer,
	})
	self._maid:Connect(backdrop.MouseButton1Click, function()
		self:_closePopover()
	end)
	self._maid:Connect(backdrop.MouseButton2Click, function()
		self:_closePopover()
	end)
end

function Window:_closePopover()
	Utils.RestoreIdentity()
	local pop = self._activePopover
	if not pop then
		return
	end
	self._activePopover = nil
	if type(pop.onClose) == "function" then
		pcall(pop.onClose)
	end
	if pop.frame then
		pcall(function()
			pop.frame:Destroy()
		end)
	end
	self._overlayLayer.Visible = false
end

function Window:_openPopover(anchorGui, popupFrame, onClose)
	Utils.RestoreIdentity()
	self:_closePopover()
	self._overlayLayer.Visible = true
	popupFrame.Parent = self._overlayLayer

	-- Position relative to OverlayLayer (immune to IgnoreGuiInset / UIScale offsets!)
	local layerPos = self._overlayLayer.AbsolutePosition
	local layerSize = self._overlayLayer.AbsoluteSize
	local trigPos = anchorGui.AbsolutePosition - layerPos
	local trigSize = anchorGui.AbsoluteSize
	local popSize = popupFrame.Size
	local popW = popSize.X.Offset
	local popH = popSize.Y.Offset

	local x = trigPos.X
	if x + popW > layerSize.X - 12 then
		x = math.max(12, trigPos.X + trigSize.X - popW)
	end
	x = Utils.Clamp(x, 12, math.max(12, layerSize.X - popW - 12))

	local y = trigPos.Y + trigSize.Y + 6
	if y + popH > layerSize.Y - 12 then
		-- Flip cleanly above the trigger if near bottom of screen
		y = trigPos.Y - popH - 6
	end
	y = Utils.Clamp(y, 12, math.max(12, layerSize.Y - popH - 12))

	popupFrame.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))

	local popScale = Utils.Create("UIScale", { Scale = 0.94, Parent = popupFrame })
	self._anim:Tween(popScale, { Scale = 1 }, 0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "pop")

	self._activePopover = {
		frame = popupFrame,
		onClose = onClose,
	}
end

--------------------------------------------------------------------------------
-- Main Obsidian-Glass Window Shell
--------------------------------------------------------------------------------
function Window:_buildMainShell(customSize)
	local theme = self._theme
	local anim = self._anim
	local maid = self._maid

	local targetW = 880
	local targetH = 580
	if typeof(customSize) == "UDim2" then
		if customSize.X.Offset > 400 then
			targetW = customSize.X.Offset
		end
		if customSize.Y.Offset > 320 then
			targetH = customSize.Y.Offset
		end
	end

	-- Clamp cleanly to current viewport size
	local cam = workspace.CurrentCamera
	if cam then
		local vp = cam.ViewportSize
		if vp.X > 100 and vp.Y > 100 then
			targetW = math.min(targetW, math.max(620, math.floor(vp.X - 60)))
			targetH = math.min(targetH, math.max(420, math.floor(vp.Y - 80)))
		end
	end

	local holder = Utils.Create("Frame", {
		Name = "MainWindow",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(targetW, targetH),
		ZIndex = 10,
		Parent = self._screenGui,
	})
	self._windowHolder = holder

	local uiScale = Utils.Create("UIScale", {
		Scale = theme:Get().uiScale or 1.0,
		Parent = holder,
	})
	self._uiScale = uiScale

	-- Soft multi-layered ambient drop shadow behind window
	self._shadow = Utils.AttachSoftShadow(holder, theme:Get().cornerRadius or 12)

	-- Clipped glass shell
	local shell = Utils.Create("Frame", {
		Name = "Shell",
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		ZIndex = 10,
		Parent = holder,
	})
	self._shell = shell

	local shellCorner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(1), Parent = shell })
	theme:BindCorner(shellCorner, 1)

	local shellStroke = Utils.Create("UIStroke", {
		Thickness = 1.2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = shell,
	})
	theme:BindStroke(shellStroke, "default", 0.52)
	local shellStrokeGrad = Utils.Create("UIGradient", { Rotation = 35, Parent = shellStroke })
	theme:Bind(shellStrokeGrad, function(g, _, tm)
		g.Color = tm:GetBorderGradientSequence()
	end)

	theme:Bind(shell, function(f, s, tm)
		f.BackgroundColor3 = s.background
		f.BackgroundTransparency = tm:GetSurfaceTransparency("window")
	end)

	-- Subtle diagonal glass sheen across main canvas
	local glassSheen = Utils.Create("Frame", {
		Name = "GlassSheen",
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.955,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		Parent = shell,
	})
	Utils.Create("UIGradient", {
		Rotation = 135,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.42, 0.92),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = glassSheen,
	})

	-- Glowing 2px Top Accent Rim
	local topAccent = Utils.Create("Frame", {
		Name = "TopAccentLine",
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 2),
		Position = UDim2.fromOffset(0, 0),
		ZIndex = 20,
		Parent = shell,
	})
	local topAccentGrad = Utils.Create("UIGradient", { Rotation = 0, Parent = topAccent })
	theme:Bind(topAccent, function(f, s)
		f.BackgroundColor3 = s.accentGradient and Color3.new(1, 1, 1) or s.primary
	end)
	theme:BindAccentGradient(topAccentGrad)

	----------------------------------------------------------------------------
	-- Top Header Bar (56px, Draggable)
	----------------------------------------------------------------------------
	local header = Utils.Create("Frame", {
		Name = "Header",
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, 0, 0, 54),
		ZIndex = 12,
		Parent = shell,
	})
	theme:Bind(header, function(f, s, tm)
		f.BackgroundColor3 = s.surface
		f.BackgroundTransparency = tm:GetSurfaceTransparency("sidebar")
	end)

	-- Header bottom hairline
	local headerDiv = Utils.Create("Frame", {
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundTransparency = 0.62,
		ZIndex = 13,
		Parent = header,
	})
	theme:BindProps(headerDiv, { BackgroundColor3 = "border" })

	-- Brand Emblem
	local emblem = Utils.Create("Frame", {
		Name = "Emblem",
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, 0),
		Size = UDim2.fromOffset(32, 32),
		ZIndex = 14,
		Parent = header,
	})
	local embCorner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.68), Parent = emblem })
	theme:BindCorner(embCorner, 0.68)
	local embGrad = Utils.Create("UIGradient", { Rotation = 135, Parent = emblem })
	theme:Bind(emblem, function(f, s)
		f.BackgroundColor3 = s.accentGradient and Color3.new(1, 1, 1) or s.primary
	end)
	theme:BindAccentGradient(embGrad)

	local embGlyph = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "◈",
		TextSize = 16,
		ZIndex = 15,
		Parent = emblem,
	})
	theme:BindText(embGlyph, "accentContrast", "Bold")

	-- Title + Version + Subtitle
	local brandMeta = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(58, 8),
		Size = UDim2.new(0.52, -60, 1, -16),
		ZIndex = 14,
		Parent = header,
	})

	local titleRow = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 20),
		ZIndex = 14,
		Parent = brandMeta,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = titleRow,
	})

	local titleLbl = Utils.Create("TextLabel", {
		Name = "WindowTitle",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		Text = self._title,
		TextSize = 15.5,
		LayoutOrder = 1,
		ZIndex = 15,
		Parent = titleRow,
	})
	theme:BindText(titleLbl, "text", "Bold")
	self._headerTitle = titleLbl

	local verPill = Utils.Create("Frame", {
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 17),
		BackgroundTransparency = 0.82,
		LayoutOrder = 2,
		ZIndex = 15,
		Parent = titleRow,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = verPill })
	local verStroke = Utils.Create("UIStroke", { Thickness = 1, Transparency = 0.55, Parent = verPill })
	Utils.Create("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7), Parent = verPill })
	local verLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 17),
		Text = self._version,
		TextSize = 10,
		ZIndex = 16,
		Parent = verPill,
	})
	theme:Bind(verPill, function(p, s)
		p.BackgroundColor3 = s.primary
		verStroke.Color = s.primary
		verLbl.TextColor3 = s.primary
		Utils.ApplyFont(verLbl, "RobotoMono", "Bold")
	end)

	local subLbl = Utils.Create("TextLabel", {
		Name = "WindowSubtitle",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 21),
		Size = UDim2.new(1, 0, 0, 15),
		Text = self._subtitle,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 15,
		Parent = brandMeta,
	})
	theme:BindText(subLbl, "textMuted", "Regular")
	self._headerSubtitle = subLbl

	-- Header Right Controls (Theme Pill + Minimize + Hide)
	local headerRight = Utils.Create("Frame", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(0, 30),
		ZIndex = 14,
		Parent = header,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = headerRight,
	})

	-- Quick Theme Pill (jumps to UI Studio tab)
	local presetPill = Utils.Create("TextButton", {
		Name = "PresetPill",
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		LayoutOrder = 1,
		ZIndex = 15,
		Parent = headerRight,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = presetPill })
	local presetStroke = Utils.Create("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = presetPill })
	theme:BindStroke(presetStroke, "subtle", 0.68)
	theme:BindProps(presetPill, { BackgroundColor3 = "card" })
	Utils.Create("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 10), Parent = presetPill })
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
		Parent = presetPill,
	})

	local presetDot = Utils.Create("Frame", {
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(7, 7),
		ZIndex = 16,
		Parent = presetPill,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = presetDot })
	theme:BindProps(presetDot, { BackgroundColor3 = "primary" })

	local presetText = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 18),
		Text = tostring(theme:Get().preset or "Obsidian Violet"),
		TextSize = 11,
		ZIndex = 16,
		Parent = presetPill,
	})
	theme:BindText(presetText, "textMuted", "Medium")
	self._presetBadgeText = presetText

	maid:Connect(presetPill.MouseButton1Click, function()
		self:PlaySound("click")
		if self._tabsById["customization"] then
			self:SelectTab("customization")
		end
	end)

	local function makeHeaderIconBtn(glyph, order, isDanger, onClick)
		local b = Utils.Create("TextButton", {
			AutoButtonColor = false,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(28, 28),
			Text = glyph,
			TextSize = 14,
			LayoutOrder = order,
			ZIndex = 15,
			Parent = headerRight,
		})
		local bc = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.58), Parent = b })
		theme:BindCorner(bc, 0.58)
		local bs = Utils.Create("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b })
		theme:BindStroke(bs, "subtle", 0.72)
		theme:Bind(b, function(btn, s)
			btn.BackgroundColor3 = s.card
			btn.TextColor3 = s.textMuted
			Utils.ApplyFont(btn, s.fontFamily, "Bold")
		end)

		maid:Connect(b.MouseEnter, function()
			local s = theme:Get()
			anim:Tween(b, {
				BackgroundColor3 = isDanger and Utils.LerpColor(s.card, s.danger, 0.25) or s.hoverBg,
				TextColor3 = isDanger and s.danger or s.text,
			}, 0.14)
		end)
		maid:Connect(b.MouseLeave, function()
			local s = theme:Get()
			anim:Tween(b, { BackgroundColor3 = s.card, TextColor3 = s.textMuted }, 0.14)
		end)
		maid:Connect(b.MouseButton1Click, function()
			self:PlaySound("click")
			onClick()
		end)
		return b
	end

	makeHeaderIconBtn("–", 2, false, function()
		self:Toggle(false)
	end)
	makeHeaderIconBtn("×", 3, true, function()
		self:Toggle(false)
		if not self._hasShownHideHint then
			self._hasShownHideHint = true
			self:Notify({
				title = self._title .. " Hidden",
				message = "Press " .. Utils.KeyCodeDisplayName(self._toggleKey) .. " anytime to reopen.",
				kind = "info",
				duration = 3,
			})
		end
	end)

	Utils.MakeDraggable(header, holder, maid)

	----------------------------------------------------------------------------
	-- Body Container (Sidebar + Main Canvas)
	----------------------------------------------------------------------------
	local body = Utils.Create("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 56),
		Size = UDim2.new(1, 0, 1, -56),
		ZIndex = 10,
		Parent = shell,
	})

	-- Left Sidebar (212px)
	local sidebarW = 212
	local sidebar = Utils.Create("Frame", {
		Name = "Sidebar",
		BorderSizePixel = 0,
		Size = UDim2.new(0, sidebarW, 1, 0),
		ZIndex = 11,
		Parent = body,
	})
	theme:Bind(sidebar, function(f, s, tm)
		f.BackgroundColor3 = s.surface
		f.BackgroundTransparency = tm:GetSurfaceTransparency("sidebar")
	end)

	local sideDiv = Utils.Create("Frame", {
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BackgroundTransparency = 0.65,
		ZIndex = 12,
		Parent = sidebar,
	})
	theme:BindProps(sideDiv, { BackgroundColor3 = "border" })

	local navScroll = Utils.Create("ScrollingFrame", {
		Name = "TabNav",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -1, 1, -50),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 2,
		ScrollBarImageTransparency = 0.45,
		ZIndex = 12,
		Parent = sidebar,
	})
	theme:BindProps(navScroll, { ScrollBarImageColor3 = "primary" })
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		Parent = navScroll,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 5),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = navScroll,
	})
	self._navList = navScroll

	-- Sidebar Footer (Toggle Keybind Reminder)
	local sideFooter = Utils.Create("Frame", {
		Name = "SidebarFooter",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, -1, 0, 50),
		ZIndex = 12,
		Parent = sidebar,
	})
	local sfDiv = Utils.Create("Frame", {
		BorderSizePixel = 0,
		Size = UDim2.new(1, -20, 0, 1),
		Position = UDim2.fromOffset(10, 0),
		BackgroundTransparency = 0.7,
		ZIndex = 12,
		Parent = sideFooter,
	})
	theme:BindProps(sfDiv, { BackgroundColor3 = "border" })

	local sfHint = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -86, 1, 0),
		Text = "Toggle Menu",
		TextSize = 11.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 13,
		Parent = sideFooter,
	})
	theme:BindText(sfHint, "textMuted", "Medium")

	local keyBadge = Utils.Create("TextLabel", {
		Name = "ToggleKeyPill",
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(42, 22),
		Text = Utils.KeyCodeDisplayName(self._toggleKey),
		TextSize = 10.5,
		ZIndex = 13,
		Parent = sideFooter,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = keyBadge })
	Utils.Create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = keyBadge })
	local kbStroke = Utils.Create("UIStroke", { Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = keyBadge })
	theme:BindStroke(kbStroke, "subtle", 0.65)
	theme:Bind(keyBadge, function(lbl, s)
		lbl.BackgroundColor3 = s.card
		lbl.TextColor3 = s.primary
		Utils.ApplyFont(lbl, "RobotoMono", "Bold")
	end)
	self._footerKeyPill = keyBadge

	----------------------------------------------------------------------------
	-- Right Main Content Canvas
	----------------------------------------------------------------------------
	local canvas = Utils.Create("Frame", {
		Name = "ContentCanvas",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(sidebarW, 0),
		Size = UDim2.new(1, -sidebarW, 1, 0),
		ZIndex = 10,
		Parent = body,
	})

	-- Content Tab Header (62px)
	local tabHeader = Utils.Create("Frame", {
		Name = "TabHeader",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 62),
		ZIndex = 11,
		Parent = canvas,
	})

	local tabTitleLbl = Utils.Create("TextLabel", {
		Name = "ActiveTabTitle",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(20, 12),
		Size = UDim2.new(1, -180, 0, 22),
		Text = "",
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 12,
		Parent = tabHeader,
	})
	theme:BindText(tabTitleLbl, "text", "Bold")
	self._activeTabTitle = tabTitleLbl

	local tabSubLbl = Utils.Create("TextLabel", {
		Name = "ActiveTabSubtitle",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(20, 36),
		Size = UDim2.new(1, -180, 0, 16),
		Text = "",
		TextSize = 11.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 12,
		Parent = tabHeader,
	})
	theme:BindText(tabSubLbl, "textMuted", "Regular")
	self._activeTabSubtitle = tabSubLbl

	-- Right-aligned Tab Pill Badge (e.g., "CLIENT ONLY")
	local tabBadge = Utils.Create("Frame", {
		Name = "TabBadge",
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -20, 0.5, 0),
		Size = UDim2.fromOffset(0, 24),
		BackgroundTransparency = 0.84,
		Visible = false,
		ZIndex = 12,
		Parent = tabHeader,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = tabBadge })
	local tabBadgeStroke = Utils.Create("UIStroke", { Thickness = 1, Transparency = 0.45, Parent = tabBadge })
	Utils.Create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 11), Parent = tabBadge })
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 6),
		Parent = tabBadge,
	})
	local tabBadgeDot = Utils.Create("Frame", {
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(6, 6),
		ZIndex = 13,
		Parent = tabBadge,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = tabBadgeDot })
	local tabBadgeText = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 18),
		Text = "",
		TextSize = 10.5,
		ZIndex = 13,
		Parent = tabBadge,
	})
	theme:Bind(tabBadgeText, function(l, s)
		Utils.ApplyFont(l, s.fontFamily, "Bold")
	end)
	self._tabBadge = {
		frame = tabBadge,
		stroke = tabBadgeStroke,
		dot = tabBadgeDot,
		label = tabBadgeText,
	}

	-- Tab Header Hairline Divider
	local thDiv = Utils.Create("Frame", {
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, 0),
		Size = UDim2.new(1, -40, 0, 1),
		BackgroundTransparency = 0.65,
		ZIndex = 12,
		Parent = tabHeader,
	})
	theme:BindProps(thDiv, { BackgroundColor3 = "border" })

	-- Pages Container
	local pages = Utils.Create("Frame", {
		Name = "Pages",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 62),
		Size = UDim2.new(1, 0, 1, -62),
		ClipsDescendants = true,
		ZIndex = 10,
		Parent = canvas,
	})
	self._pagesHost = pages
end

--------------------------------------------------------------------------------
-- Input Handling (Insert Toggle Key + Escape Popover Dismiss)
--------------------------------------------------------------------------------
function Window:_setupInputHandlers()
	self._maid:Connect(Utils.UserInputService.InputBegan, function(input)
		if self._destroyed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape and self._activePopover then
			self:_closePopover()
			return
		end
		if self._isRecordingKeybind or Utils.UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if self._toggleKey ~= Enum.KeyCode.Unknown and input.KeyCode == self._toggleKey then
			self:Toggle()
		end
	end)
end

--------------------------------------------------------------------------------
-- Menu Background Blur Management (Isolated: __RushHub_MenuBlur)
--------------------------------------------------------------------------------
function Window:_syncBlur()
	if self._destroyed then
		return
	end
	local s = self._theme:Get()
	local shouldBlur = self._visible and s.blurEnabled == true and (s.blurSize or 0) > 0

	if shouldBlur then
		if not self._blurEffect or self._blurEffect.Parent == nil then
			local ok, b = pcall(function()
				local eff = Instance.new("BlurEffect")
				eff.Name = BLUR_NAME
				eff.Size = 0
				eff.Enabled = true
				eff.Parent = Utils.Lighting
				return eff
			end)
			if ok and b then
				self._blurEffect = b
			end
		end
		if self._blurEffect then
			self._blurEffect.Enabled = true
			self._anim:Tween(self._blurEffect, { Size = s.blurSize or 10 }, 0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "blur")
		end
	else
		if self._blurEffect and self._blurEffect.Parent ~= nil then
			local eff = self._blurEffect
			self._anim:Tween(eff, { Size = 0 }, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, "blur")
		end
	end
end

--------------------------------------------------------------------------------
-- Tabs & Two-Column + Full-Width Layout Engine
--------------------------------------------------------------------------------
function Window:_renderTabHeader(tab)
	if not tab then
		return
	end
	self._activeTabTitle.Text = tab.title
	self._activeTabSubtitle.Text = tab.subtitle or ""

	local b = self._tabBadge
	if tab.badge and tostring(tab.badge) ~= "" then
		local col = tab.badgeColor or self._theme:Get().primary
		b.frame.Visible = true
		b.frame.BackgroundColor3 = col
		b.stroke.Color = col
		b.dot.BackgroundColor3 = col
		b.label.Text = tostring(tab.badge)
		b.label.TextColor3 = Utils.Brighten(col, 0.22)
	else
		b.frame.Visible = false
	end
end

function Window:AddTab(opts)
	Utils.RestoreIdentity()
	opts = opts or {}
	local id = tostring(opts.id or opts.title or ("tab_" .. tostring(#self._tabs + 1)))
	if self._tabsById[id] then
		return self._tabsById[id]
	end

	local theme = self._theme
	local anim = self._anim
	local maid = self._maid

	local order = tonumber(opts.order) or (#self._tabs + 1) * 10
	local title = tostring(opts.title or id)
	local subtitle = tostring(opts.subtitle or "")
	local icon = tostring(opts.icon or "•")

	-- Sidebar Nav Button
	local navBtn = Utils.Create("TextButton", {
		Name = "Nav_" .. id,
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		ZIndex = 13,
		Parent = self._navList,
	})
	local navCorner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.7), Parent = navBtn })
	theme:BindCorner(navCorner, 0.7)
	local navStroke = Utils.Create("UIStroke", {
		Thickness = 1,
		Transparency = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = navBtn,
	})

	-- Left Active Pill Indicator
	local indicator = Utils.Create("Frame", {
		Name = "Indicator",
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(3, 0),
		ZIndex = 15,
		Parent = navBtn,
	})
	Utils.Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = indicator })
	local indGrad = Utils.Create("UIGradient", { Rotation = 90, Parent = indicator })
	theme:Bind(indicator, function(f, s)
		f.BackgroundColor3 = s.accentGradient and Color3.new(1, 1, 1) or s.primary
	end)
	theme:BindAccentGradient(indGrad)

	-- Icon Container
	local iconBox = Utils.Create("Frame", {
		Name = "IconBox",
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(26, 26),
		ZIndex = 14,
		Parent = navBtn,
	})
	local ibCorner = Utils.Create("UICorner", { CornerRadius = theme:GetCornerRadius(0.55), Parent = iconBox })
	theme:BindCorner(ibCorner, 0.55)

	local iconLbl = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = icon,
		TextSize = 13,
		ZIndex = 15,
		Parent = iconBox,
	})

	local navTitle = Utils.Create("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(46, 0),
		Size = UDim2.new(1, -54, 1, 0),
		Text = title,
		TextSize = 12.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 14,
		Parent = navBtn,
	})

	-- Tab Scrollable Page
	local page = Utils.Create("ScrollingFrame", {
		Name = "Page_" .. id,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageTransparency = 0.35,
		Visible = false,
		ZIndex = 10,
		Parent = self._pagesHost,
	})
	theme:BindProps(page, { ScrollBarImageColor3 = "primary" })
	Utils.Create("UIPadding", {
		PaddingTop = UDim.new(0, 14),
		PaddingBottom = UDim.new(0, 18),
		PaddingLeft = UDim.new(0, 18),
		PaddingRight = UDim.new(0, 18),
		Parent = page,
	})
	Utils.Create("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = page,
	})

	local tabObj = {
		id = id,
		title = title,
		subtitle = subtitle,
		icon = icon,
		order = order,
		badge = opts.badge,
		badgeColor = opts.badgeColor,

		_window = self,
		_navBtn = navBtn,
		_navStroke = navStroke,
		_indicator = indicator,
		_iconBox = iconBox,
		_iconLbl = iconLbl,
		_navTitle = navTitle,
		_page = page,
		_hovered = false,
		_rowSeq = 0,
		_activeRow = nil, -- { container, leftCol, rightCol, leftCount, rightCount }
	}

	local function updateNavStyle(animate)
		local s = theme:Get()
		local isAct = (self._activeTabId == id)
		local targetBg = isAct and s.accentSoft or (tabObj._hovered and s.hoverBg or s.card)
		local targetBgAlpha = isAct and 0.14 or (tabObj._hovered and 0.55 or 1)
		local targetStrokeAlpha = isAct and 0.45 or 1
		local targetIndSize = isAct and UDim2.fromOffset(3, 18) or UDim2.fromOffset(3, 0)
		local targetIconBg = isAct and s.primary or s.card
		local targetIconBgAlpha = isAct and 0.78 or 0.3
		local targetIconCol = isAct and s.primary or s.textMuted
		local targetTextCol = isAct and s.text or (tabObj._hovered and s.text or s.textMuted)

		navStroke.Color = s.primary
		Utils.ApplyFont(iconLbl, s.fontFamily, "Bold")
		Utils.ApplyFont(navTitle, s.fontFamily, isAct and "SemiBold" or "Medium")

		if animate then
			anim:Tween(navBtn, { BackgroundColor3 = targetBg, BackgroundTransparency = targetBgAlpha }, 0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "nbg")
			anim:Tween(navStroke, { Transparency = targetStrokeAlpha }, 0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "nst")
			anim:Tween(indicator, { Size = targetIndSize }, 0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "ind")
			anim:Tween(iconBox, { BackgroundColor3 = targetIconBg, BackgroundTransparency = targetIconBgAlpha }, 0.18)
			anim:Tween(iconLbl, { TextColor3 = targetIconCol }, 0.18)
			anim:Tween(navTitle, { TextColor3 = targetTextCol }, 0.16)
		else
			navBtn.BackgroundColor3 = targetBg
			navBtn.BackgroundTransparency = targetBgAlpha
			navStroke.Transparency = targetStrokeAlpha
			indicator.Size = targetIndSize
			iconBox.BackgroundColor3 = targetIconBg
			iconBox.BackgroundTransparency = targetIconBgAlpha
			iconLbl.TextColor3 = targetIconCol
			navTitle.TextColor3 = targetTextCol
		end
	end
	tabObj._updateNavStyle = updateNavStyle

	theme:Bind(navBtn, function()
		updateNavStyle(false)
		if self._activeTabId == id then
			self:_renderTabHeader(tabObj)
		end
	end)

	maid:Connect(navBtn.MouseEnter, function()
		tabObj._hovered = true
		updateNavStyle(true)
	end)
	maid:Connect(navBtn.MouseLeave, function()
		tabObj._hovered = false
		updateNavStyle(true)
	end)
	maid:Connect(navBtn.MouseButton1Click, function()
		self:PlaySound("click")
		self:SelectTab(id)
	end)

	local function ensureTwoColRow()
		if tabObj._activeRow then
			return tabObj._activeRow
		end
		tabObj._rowSeq = tabObj._rowSeq + 1
		local row = Utils.Create("Frame", {
			Name = "TwoColRow_" .. tostring(tabObj._rowSeq),
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			LayoutOrder = tabObj._rowSeq,
			ZIndex = 10,
			Parent = page,
		})

		local leftCol = Utils.Create("Frame", {
			Name = "LeftColumn",
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.new(0, 0, 0, 0),
			Size = UDim2.new(0.5, -6, 0, 0),
			ZIndex = 10,
			Parent = row,
		})
		Utils.Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = leftCol,
		})

		local rightCol = Utils.Create("Frame", {
			Name = "RightColumn",
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.new(0.5, 6, 0, 0),
			Size = UDim2.new(0.5, -6, 0, 0),
			ZIndex = 10,
			Parent = row,
		})
		Utils.Create("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = rightCol,
		})

		tabObj._activeRow = {
			container = row,
			leftCol = leftCol,
			rightCol = rightCol,
			leftCount = 0,
			rightCount = 0,
		}
		return tabObj._activeRow
	end

	function tabObj:AddSection(secOpts)
		secOpts = secOpts or {}
		local row = ensureTwoColRow()
		local side = secOpts.side and string.lower(tostring(secOpts.side)) or "auto"
		local targetCol
		if side == "left" then
			targetCol = row.leftCol
			row.leftCount = row.leftCount + 1
		elseif side == "right" then
			targetCol = row.rightCol
			row.rightCount = row.rightCount + 1
		else
			if row.leftCount <= row.rightCount then
				targetCol = row.leftCol
				row.leftCount = row.leftCount + 1
			else
				targetCol = row.rightCol
				row.rightCount = row.rightCount + 1
			end
		end
		local sec = Components.CreateSection(self._window, targetCol, secOpts)
		sec._card.LayoutOrder = (targetCol == row.leftCol) and row.leftCount or row.rightCount
		return sec
	end

	function tabObj:AddFullWidthSection(secOpts)
		secOpts = secOpts or {}
		-- Close current 2-column row so subsequent sections flow cleanly below
		tabObj._activeRow = nil
		tabObj._rowSeq = tabObj._rowSeq + 1
		local sec = Components.CreateSection(self._window, page, secOpts)
		sec._card.LayoutOrder = tabObj._rowSeq
		return sec
	end

	function tabObj:SetBadge(text, color)
		tabObj.badge = text
		tabObj.badgeColor = color
		if self._window._activeTabId == id then
			self._window:_renderTabHeader(tabObj)
		end
	end

	function tabObj:SetSubtitle(newSub)
		tabObj.subtitle = tostring(newSub or "")
		if self._window._activeTabId == id then
			self._window:_renderTabHeader(tabObj)
		end
	end

	table.insert(self._tabs, tabObj)
	table.sort(self._tabs, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.id < b.id
	end)
	self._tabsById[id] = tabObj

	-- Select first non-customization tab automatically, or first tab overall
	if self._activeTabId == nil or (self._activeTabId == "customization" and id ~= "customization") then
		self:SelectTab(id)
	else
		updateNavStyle(false)
	end

	return tabObj
end

function Window:SelectTab(id)
	Utils.RestoreIdentity()
	local tab = self._tabsById[tostring(id)]
	if not tab then
		return
	end
	self:_closePopover()
	self._activeTabId = tab.id
	for _, t in ipairs(self._tabs) do
		t._page.Visible = (t.id == tab.id)
		t._updateNavStyle(true)
	end
	self:_renderTabHeader(tab)
end

function Window:GetTab(id)
	return self._tabsById[tostring(id)]
end

function Window:GetTabs()
	local copy = {}
	for i, t in ipairs(self._tabs) do
		copy[i] = t
	end
	return copy
end

--------------------------------------------------------------------------------
-- Public Window API
--------------------------------------------------------------------------------
function Window:Notify(opts)
	if self._destroyed or not self._hud then
		return
	end
	self._hud:Notify(opts)
end

function Window:SetModuleActive(name, isActive, detail)
	if self._destroyed or not self._hud then
		return
	end
	self._hud:SetModuleActive(name, isActive, detail)
end

function Window:SetWatermarkVisible(visible)
	if self._hud then
		self._hud:SetWatermarkVisible(visible)
	end
end

function Window:SetActiveModulesVisible(visible)
	if self._hud then
		self._hud:SetActiveModulesVisible(visible)
	end
end

function Window:SetTheme(presetNameOrTable)
	if self._destroyed then
		return
	end
	Utils.RestoreIdentity()
	self._theme:Apply(presetNameOrTable, false)
end

function Window:GetTheme()
	return self._theme:Get()
end

function Window:OnThemeChanged(callback)
	local unsub = self._theme:OnChange(callback)
	self._maid:Add(unsub)
	return unsub
end

function Window:SetTitle(title, subtitle)
	self._title = tostring(title or "RUSH")
	if subtitle ~= nil then
		self._subtitle = tostring(subtitle)
	end
	if self._headerTitle then
		self._headerTitle.Text = self._title
	end
	if self._headerSubtitle then
		self._headerSubtitle.Text = self._subtitle
	end
	if self._hud then
		self._hud:SetTitle(self._title)
	end
end

function Window:SetToggleKey(keyCode)
	if typeof(keyCode) == "EnumItem" and keyCode.EnumType == Enum.KeyCode and keyCode ~= Enum.KeyCode.Unknown then
		self._toggleKey = keyCode
		if self._footerKeyPill then
			self._footerKeyPill.Text = Utils.KeyCodeDisplayName(self._toggleKey)
		end
		if self._hud then
			self._hud:UpdateMinimizeChipVisibility()
		end
	end
end

function Window:GetToggleKey()
	return self._toggleKey
end

function Window:Toggle(forceState)
	if self._destroyed then
		return false
	end
	Utils.RestoreIdentity()
	local target = (forceState ~= nil) and (forceState == true) or (not self._visible)
	self._visible = target
	self:_closePopover()

	local state = self._theme:Get()
	local targetScale = state.uiScale or 1.0

	if target then
		self:_syncBlur()
		self._anim:AnimateWindowOpen(
			self._windowHolder,
			self._uiScale,
			targetScale,
			self._blurEffect,
			state.blurEnabled and (state.blurSize or 10) or 0
		)
	else
		self._anim:AnimateWindowClose(
			self._windowHolder,
			self._uiScale,
			targetScale,
			self._blurEffect
		)
	end

	if self._hud then
		self._hud:UpdateMinimizeChipVisibility()
	end
	return self._visible
end

function Window:IsVisible()
	return self._visible == true
end

function Window:SetSoundsEnabled(enabled)
	self._soundsEnabled = enabled == true
end

function Window:GetSoundsEnabled()
	return self._soundsEnabled == true
end

function Window:PlaySound(kind)
	if self._soundsEnabled then
		Utils.PlayUISound(kind)
	end
end

function Window:GetScreenGui()
	return self._screenGui
end

function Window:GetThemeManager()
	return self._theme
end

function Window:GetMaid()
	return self._maid
end

--------------------------------------------------------------------------------
-- Unified Config Persistence Registry
--------------------------------------------------------------------------------
function Window:RegisterConfigKey(key, getter, setter)
	if type(key) ~= "string" or key == "" then
		return
	end
	if type(getter) ~= "function" or type(setter) ~= "function" then
		return
	end
	self._configRegistry[key] = {
		getter = getter,
		setter = setter,
	}
end

function Window:ExportConfig()
	local payload = {}
	for key, entry in pairs(self._configRegistry) do
		local ok, val = Utils.SafeCall("ConfigGetter:" .. key, entry.getter)
		if ok and val ~= nil then
			payload[key] = val
		end
	end
	local jsonStr, err = Utils.JSONEncode(payload)
	if not jsonStr then
		warn("[Rush UI] ExportConfig failed:", tostring(err))
		return "{}"
	end
	return jsonStr
end

function Window:ImportConfig(jsonStr)
	local decoded, err = Utils.JSONDecode(jsonStr)
	if not decoded then
		return false, tostring(err or "Invalid JSON")
	end
	for key, entry in pairs(self._configRegistry) do
		local val = decoded[key]
		if val ~= nil then
			Utils.SafeCall("ConfigSetter:" .. key, entry.setter, val)
		end
	end
	return true, "Imported"
end

function Window:SaveConfig(profileName)
	local safeName = tostring(profileName or "default"):gsub("[^%w_%-]", "_")
	if safeName == "" then
		safeName = "default"
	end
	local jsonStr = self:ExportConfig()
	if not Utils.HasFileSystem() then
		return false, "Executor filesystem unavailable (use JSON Export)"
	end
	Utils.EnsureFolder(self._configFolder)
	local path = self._configFolder .. "/" .. safeName .. ".json"
	return Utils.WriteFile(path, jsonStr)
end

function Window:LoadConfig(profileName)
	local safeName = tostring(profileName or "default"):gsub("[^%w_%-]", "_")
	if safeName == "" then
		safeName = "default"
	end
	if not Utils.HasFileSystem() then
		return false, "Executor filesystem unavailable (use JSON Import)"
	end
	local path = self._configFolder .. "/" .. safeName .. ".json"
	local raw, err = Utils.ReadFile(path)
	if not raw then
		return false, tostring(err or "Could not read profile")
	end
	return self:ImportConfig(raw)
end

function Window:ResetConfig()
	if self._destroyed then
		return
	end
	self._theme:ResetDefaults()
	self:SetToggleKey(Enum.KeyCode.Insert)
	if self._hud then
		self._hud:SetWatermarkVisible(true)
		self._hud:SetWatermarkPosition("Top Right")
		self._hud:SetActiveModulesVisible(true)
		self._hud:SetMinimizeChipEnabled(true)
	end
end

--------------------------------------------------------------------------------
-- Complete Zero-Leak Cleanup
--------------------------------------------------------------------------------
function Window:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	Utils.RestoreIdentity()

	self:_closePopover()

	if self._blurEffect then
		pcall(function()
			self._blurEffect:Destroy()
		end)
		self._blurEffect = nil
	end
	-- Safety sweep for our uniquely named blur only
	pcall(function()
		local leftover = Utils.Lighting:FindFirstChild(BLUR_NAME)
		if leftover and leftover:IsA("BlurEffect") then
			leftover:Destroy()
		end
	end)

	self._anim:Destroy()
	self._theme:Destroy()
	self._maid:Destroy()

	self._tabs = {}
	self._tabsById = {}
	self._configRegistry = {}
	self._hud = nil
end

--------------------------------------------------------------------------------
-- Top-Level Constructors
--------------------------------------------------------------------------------
function UI.CreateWindow(opts)
	return buildWindow(opts)
end

function UI.MountCustomizationTab(window, opts)
	return Customization.Mount(window, opts)
end

return UI
end
__ALIASES["ui"] = "ui/init"

-- [RUSH MODULE: ui/theme]
__MODULES["ui/theme"] = function(...)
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
end

-- [RUSH MODULE: ui/utils]
__MODULES["ui/utils"] = function(...)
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
end

-- [RUSH ENTRY: main]
do
-- ============================================================================
-- Rush Hub | Entry Point & Lifecycle Manager (src/main.luau)
-- Strict Client-Only: Visuals, UI Customization Studio & Client Skin/Wrap Display
-- ============================================================================

local requireModule = _G.__RUSH_REQUIRE
if type(requireModule) ~= "function" then
	error("[Rush] Bundle loader missing (_G.__RUSH_REQUIRE is not a function)")
end

local function formatTraceback(err)
	if debug and type(debug.traceback) == "function" then
		return debug.traceback(tostring(err), 2)
	end
	return tostring(err)
end

-- Capture executor thread identity so game ModuleScript calls that strip Potassium's
-- Plugin capability bitmask can always be restored cleanly.
local execIdentity = 8
if type(getthreadidentity) == "function" then
	local okId, curId = pcall(getthreadidentity)
	if okId and type(curId) == "number" then
		execIdentity = curId
	end
end

local function restoreExecutorIdentity()
	if type(setthreadidentity) == "function" then
		pcall(setthreadidentity, execIdentity)
	end
end

local function safeCall(label, fn, ...)
	restoreExecutorIdentity()
	local args = table.pack(...)
	local ok, r1, r2, r3 = xpcall(function()
		return fn(table.unpack(args, 1, args.n))
	end, formatTraceback)
	restoreExecutorIdentity()
	if not ok then
		warn(string.format("[Rush] %s failed:\n%s", tostring(label), tostring(r1)))
		return false, r1
	end
	return true, r1, r2, r3
end

-- Resolve persistent executor environment cleanly
local env = _G
if type(getgenv) == "function" then
	local okEnv, genv = pcall(getgenv)
	if okEnv and type(genv) == "table" then
		env = genv
	end
end

-- Re-injection safety guard: always tear down any previous Rush instance first
if type(env.__RUSH_CLEANUP) == "function" then
	safeCall("Previous instance cleanup", env.__RUSH_CLEANUP)
end

local window = nil
local UI = nil
local Skins = nil
local Modules = nil
local cleaned = false
local instance = nil

local function cleanup()
	if cleaned then
		return
	end
	cleaned = true

	if type(Skins) == "table" and type(Skins.Cleanup) == "function" then
		safeCall("Skins.Cleanup", Skins.Cleanup)
	end

	if type(Modules) == "table" and type(Modules.Cleanup) == "function" then
		safeCall("Modules.Cleanup", Modules.Cleanup)
	end

	if window ~= nil and type(window.Destroy) == "function" then
		safeCall("window:Destroy", window.Destroy, window)
	end

	if env.__RUSH_CLEANUP == cleanup then
		env.__RUSH_CLEANUP = nil
	end
	if env.__RUSH_INSTANCE == instance then
		env.__RUSH_INSTANCE = nil
	end
	if _G.__RUSH_REQUIRE == requireModule then
		_G.__RUSH_REQUIRE = nil
	end

	window = nil
	Skins = nil
	Modules = nil
	UI = nil
end

-- Register cleanup immediately so even partial boot errors can be cleanly recovered on re-run
env.__RUSH_CLEANUP = cleanup

-- 1. Boot UI Core
local okUI, uiMod = safeCall("require('ui')", requireModule, "ui")
if not okUI or type(uiMod) ~= "table" or type(uiMod.CreateWindow) ~= "function" then
	warn("[Rush] Fatal: UI core failed to load; aborting startup.")
	cleanup()
	return
end
UI = uiMod

local okWin, createdWindow = safeCall("UI.CreateWindow", UI.CreateWindow, {
	title = "RUSH",
	subtitle = "Client Visuals & Skin Studio",
	version = "v1.0",
	size = UDim2.fromOffset(880, 580),
	toggleKey = Enum.KeyCode.Insert,
	theme = "Obsidian Violet",
	startVisible = true,
	includeCustomizationTab = true,
	watermark = true,
	activeModulesHud = true,
	minimizeChip = true,
	configFolder = "RushHub",
	displayOrder = 1000,
})

if not okWin or type(createdWindow) ~= "table" then
	warn("[Rush] Fatal: UI.CreateWindow failed; aborting startup.")
	cleanup()
	return
end
window = createdWindow

local context = {
	version = "1.0.0",
	env = env,
	requireModule = requireModule,
	window = window,
	ui = UI,
	cleanup = cleanup,
	shared = {},
}

instance = {
	version = context.version,
	startedAt = os.clock(),
	window = window,
	ui = UI,
	skins = nil,
	modules = nil,
	context = context,
	cleanup = cleanup,
}
env.__RUSH_INSTANCE = instance

local mountFailures = {}

-- 2. Boot Client-Only Skins & Wraps
local okSkinsReq, skinsMod = safeCall("require('skins')", requireModule, "skins")
if okSkinsReq and type(skinsMod) == "table" then
	Skins = skinsMod
	instance.skins = Skins
	if type(Skins.Mount) == "function" then
		local okSkinsMount = safeCall("Skins.Mount", Skins.Mount, window, context)
		if not okSkinsMount then
			table.insert(mountFailures, "Skins")
		end
	end
else
	table.insert(mountFailures, "Skins")
end

-- 3. Boot Client-Side Visual & QoL Modules
local okModulesReq, modulesMod = safeCall("require('modules')", requireModule, "modules")
if okModulesReq and type(modulesMod) == "table" then
	Modules = modulesMod
	instance.modules = Modules
	if type(Modules.Mount) == "function" then
		local okModulesMount = safeCall("Modules.Mount", Modules.Mount, window, context)
		if not okModulesMount then
			table.insert(mountFailures, "Modules")
		end
	end
else
	table.insert(mountFailures, "Modules")
end

-- Select the first tab (preferring "skins" if registered)
if type(window.SelectTab) == "function" then
	local initialTabId = nil
	if type(window.GetTab) == "function" and window:GetTab("skins") ~= nil then
		initialTabId = "skins"
	elseif type(window.GetTabs) == "function" then
		local tabs = window:GetTabs()
		if type(tabs) == "table" and tabs[1] and tabs[1].id then
			initialTabId = tabs[1].id
		end
	end
	if initialTabId then
		safeCall("window:SelectTab", window.SelectTab, window, initialTabId)
	end
end

-- Startup notification
if type(window.Notify) == "function" then
	if #mountFailures == 0 then
		safeCall("window:Notify", window.Notify, window, {
			title = "Rush",
			message = "Rush loaded — Press Insert to toggle",
			kind = "success",
			duration = 4.5,
		})
	else
		safeCall("window:Notify", window.Notify, window, {
			title = "Rush (Partial Load)",
			message = "Loaded with warnings in: " .. table.concat(mountFailures, ", ") .. " — Check console",
			kind = "warning",
			duration = 6,
		})
	end
end
end
