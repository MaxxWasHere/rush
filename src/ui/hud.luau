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
