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
