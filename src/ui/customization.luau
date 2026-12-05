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
