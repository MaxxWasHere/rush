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
