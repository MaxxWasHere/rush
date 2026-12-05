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
