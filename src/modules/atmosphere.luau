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
