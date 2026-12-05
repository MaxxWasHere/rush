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
