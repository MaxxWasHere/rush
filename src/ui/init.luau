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
