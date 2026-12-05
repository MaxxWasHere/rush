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
