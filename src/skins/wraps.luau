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
