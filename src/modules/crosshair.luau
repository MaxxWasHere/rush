-- Rush Client Modules: Custom Crosshair Studio
-- Dedicated client-only ScreenGui crosshair overlay + live embedded UI mini-preview.
-- Integrates cleanly with RUSH CrosshairGui.Crosshair (never hides Hitmarker).
-- Strictly cosmetic / client-side. Full cleanup & cursor/crosshair restoration on unload.

local requireModule = _G.__RUSH_REQUIRE
local Util = requireModule("modules/util")

local Crosshair = {}

local RunService = Util.GetService("RunService")
local UserInputService = Util.GetService("UserInputService")
local Players = Util.GetService("Players")

local maid = Util.NewMaid()
local mounted = false
local windowRef = nil
local isApplyingProgrammatically = false

local overlayGui = nil
local overlayRig = nil
local previewRig = nil
local previewMetaLabel = nil
local previewBadge = nil
local previewStroke = nil

local originalMouseIconEnabled = nil
local didOverrideMouseIcon = false

local gameCrosshairFrame = nil
local originalGameCrosshairVisible = nil
local didOverrideGameCrosshair = false

local currentSpinAngle = 0
local currentDynamicOffset = 0
local breatheClock = 0

local PRESET_NAMES = {
	"Classic Pro",
	"Precision Dot",
	"Cyber Ring",
	"T-Style",
	"Dynamic Pulse",
}

local STYLE_NAMES = {
	"Cross",
	"T-Shape",
	"Dot",
	"Circle+Cross",
}

local PRESETS = {
	["Classic Pro"] = {
		Style = "Cross",
		Color = Color3.fromRGB(64, 255, 196),
		Outline = true,
		AccentOutline = false,
		OutlineColor = Color3.fromRGB(10, 12, 18),
		Opacity = 0.95,
		Length = 9,
		Thickness = 2,
		Gap = 4,
		CenterDot = false,
		DotSize = 3,
		Rotation = 0,
		SpinSpeed = 0,
		DynamicSpread = false,
		SpreadIntensity = 1.0,
	},
	["Precision Dot"] = {
		Style = "Dot",
		Color = Color3.fromRGB(255, 255, 255),
		Outline = true,
		AccentOutline = false,
		OutlineColor = Color3.fromRGB(12, 14, 20),
		Opacity = 1.0,
		Length = 6,
		Thickness = 2,
		Gap = 4,
		CenterDot = true,
		DotSize = 4,
		Rotation = 0,
		SpinSpeed = 0,
		DynamicSpread = false,
		SpreadIntensity = 0.8,
	},
	["Cyber Ring"] = {
		Style = "Circle+Cross",
		Color = Color3.fromRGB(168, 124, 255),
		Outline = true,
		AccentOutline = true,
		OutlineColor = Color3.fromRGB(56, 224, 255),
		Opacity = 0.92,
		Length = 7,
		Thickness = 2,
		Gap = 8,
		CenterDot = true,
		DotSize = 2,
		Rotation = 45,
		SpinSpeed = 24,
		DynamicSpread = true,
		SpreadIntensity = 1.1,
	},
	["T-Style"] = {
		Style = "T-Shape",
		Color = Color3.fromRGB(120, 255, 138),
		Outline = true,
		AccentOutline = false,
		OutlineColor = Color3.fromRGB(8, 10, 14),
		Opacity = 0.96,
		Length = 10,
		Thickness = 2,
		Gap = 4,
		CenterDot = true,
		DotSize = 2,
		Rotation = 0,
		SpinSpeed = 0,
		DynamicSpread = false,
		SpreadIntensity = 1.0,
	},
	["Dynamic Pulse"] = {
		Style = "Circle+Cross",
		Color = Color3.fromRGB(92, 224, 255),
		Outline = true,
		AccentOutline = false,
		OutlineColor = Color3.fromRGB(10, 14, 24),
		Opacity = 0.94,
		Length = 8,
		Thickness = 2,
		Gap = 5,
		CenterDot = true,
		DotSize = 2,
		Rotation = 0,
		SpinSpeed = 0,
		DynamicSpread = true,
		SpreadIntensity = 1.35,
	},
}

local state = {
	Enabled = false,
	Preset = "Classic Pro",
	Style = "Cross",
	Color = Color3.fromRGB(64, 255, 196),
	Outline = true,
	AccentOutline = false,
	OutlineColor = Color3.fromRGB(10, 12, 18),
	Opacity = 0.95,
	Length = 9,
	Thickness = 2,
	Gap = 4,
	CenterDot = false,
	DotSize = 3,
	Rotation = 0,
	SpinSpeed = 0,
	DynamicSpread = false,
	SpreadIntensity = 1.0,
	HideGameCrosshair = true,
	HideCursor = false,
}

local controls = {}

local function createArm(parent, name, anchorPoint)
	local outer = Instance.new("Frame")
	outer.Name = name
	outer.AnchorPoint = anchorPoint
	outer.BorderSizePixel = 0
	outer.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
	outer.ZIndex = 2
	outer.Parent = parent

	local inner = Instance.new("Frame")
	inner.Name = "Fill"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.BorderSizePixel = 0
	inner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	inner.ZIndex = 3
	inner.Parent = outer

	return { Outer = outer, Inner = inner }
end

local function createCrosshairRig(parent)
	local container = Instance.new("Frame")
	container.Name = "CrosshairRig"
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Position = UDim2.fromScale(0.5, 0.5)
	container.Size = UDim2.fromOffset(0, 0)
	container.BackgroundTransparency = 1
	container.BorderSizePixel = 0
	container.ZIndex = 5
	container.Parent = parent

	-- Rotatable holder for the 4 arms
	local armsHolder = Instance.new("Frame")
	armsHolder.Name = "ArmsHolder"
	armsHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	armsHolder.Position = UDim2.fromScale(0.5, 0.5)
	armsHolder.Size = UDim2.fromOffset(0, 0)
	armsHolder.BackgroundTransparency = 1
	armsHolder.BorderSizePixel = 0
	armsHolder.ZIndex = 5
	armsHolder.Parent = container

	local topArm = createArm(armsHolder, "Top", Vector2.new(0.5, 1))
	local bottomArm = createArm(armsHolder, "Bottom", Vector2.new(0.5, 0))
	local leftArm = createArm(armsHolder, "Left", Vector2.new(1, 0.5))
	local rightArm = createArm(armsHolder, "Right", Vector2.new(0, 0.5))

	-- Circle ring (outline + main ring)
	local ringOutline = Instance.new("Frame")
	ringOutline.Name = "RingOutline"
	ringOutline.AnchorPoint = Vector2.new(0.5, 0.5)
	ringOutline.Position = UDim2.fromScale(0.5, 0.5)
	ringOutline.BackgroundTransparency = 1
	ringOutline.BorderSizePixel = 0
	ringOutline.ZIndex = 3
	ringOutline.Parent = container

	local ringOutlineCorner = Instance.new("UICorner")
	ringOutlineCorner.CornerRadius = UDim.new(1, 0)
	ringOutlineCorner.Parent = ringOutline

	local ringOutlineStroke = Instance.new("UIStroke")
	ringOutlineStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ringOutlineStroke.Parent = ringOutline

	local ringMain = Instance.new("Frame")
	ringMain.Name = "RingMain"
	ringMain.AnchorPoint = Vector2.new(0.5, 0.5)
	ringMain.Position = UDim2.fromScale(0.5, 0.5)
	ringMain.BackgroundTransparency = 1
	ringMain.BorderSizePixel = 0
	ringMain.ZIndex = 4
	ringMain.Parent = container

	local ringMainCorner = Instance.new("UICorner")
	ringMainCorner.CornerRadius = UDim.new(1, 0)
	ringMainCorner.Parent = ringMain

	local ringMainStroke = Instance.new("UIStroke")
	ringMainStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ringMainStroke.Parent = ringMain

	-- Center dot
	local dotOuter = Instance.new("Frame")
	dotOuter.Name = "CenterDot"
	dotOuter.AnchorPoint = Vector2.new(0.5, 0.5)
	dotOuter.Position = UDim2.fromScale(0.5, 0.5)
	dotOuter.BorderSizePixel = 0
	dotOuter.ZIndex = 6
	dotOuter.Parent = container

	local dotOuterCorner = Instance.new("UICorner")
	dotOuterCorner.CornerRadius = UDim.new(1, 0)
	dotOuterCorner.Parent = dotOuter

	local dotInner = Instance.new("Frame")
	dotInner.Name = "Fill"
	dotInner.AnchorPoint = Vector2.new(0.5, 0.5)
	dotInner.Position = UDim2.fromScale(0.5, 0.5)
	dotInner.BorderSizePixel = 0
	dotInner.ZIndex = 7
	dotInner.Parent = dotOuter

	local dotInnerCorner = Instance.new("UICorner")
	dotInnerCorner.CornerRadius = UDim.new(1, 0)
	dotInnerCorner.Parent = dotInner

	return {
		Container = container,
		ArmsHolder = armsHolder,
		Top = topArm,
		Bottom = bottomArm,
		Left = leftArm,
		Right = rightArm,
		RingOutline = ringOutline,
		RingOutlineStroke = ringOutlineStroke,
		RingMain = ringMain,
		RingMainStroke = ringMainStroke,
		DotOuter = dotOuter,
		DotInner = dotInner,
	}
end

local function updateRig(rig, dynamicExtra, spinAngle)
	if not rig or not rig.Container or not rig.Container.Parent then
		return
	end

	local style = state.Style
	local showCross = (style == "Cross" or style == "Circle+Cross")
	local showT = (style == "T-Shape")
	local showDotStyle = (style == "Dot")
	local showRing = (style == "Circle+Cross")

	local mainColor = state.Color
	local outlineOn = state.Outline
	local outlineColor = state.AccentOutline and state.OutlineColor or Color3.fromRGB(10, 12, 18)
	local opacity = Util.Clamp(state.Opacity, 0.05, 1)
	local fillTrans = 1 - opacity
	local outlineTrans = outlineOn and (1 - opacity * (state.AccentOutline and 0.72 or 0.88)) or 1
	local pad = outlineOn and 1 or 0

	local L = math.max(1, math.floor(state.Length + 0.5))
	local T = math.max(1, math.floor(state.Thickness + 0.5))
	local G = math.max(0, math.floor(state.Gap + (dynamicExtra or 0) + 0.5))
	local D = math.max(1, math.floor(state.DotSize + 0.5))

	rig.ArmsHolder.Rotation = (state.Rotation + (spinAngle or 0)) % 360

	local function applyArm(arm, visible, posX, posY, width, height)
		arm.Outer.Visible = visible
		if not visible then
			return
		end
		arm.Outer.Position = UDim2.fromOffset(posX, posY)
		arm.Outer.Size = UDim2.fromOffset(width + pad * 2, height + pad * 2)
		arm.Outer.BackgroundColor3 = outlineColor
		arm.Outer.BackgroundTransparency = outlineTrans

		arm.Inner.Size = UDim2.fromOffset(width, height)
		arm.Inner.BackgroundColor3 = mainColor
		arm.Inner.BackgroundTransparency = fillTrans
	end

	applyArm(rig.Top, showCross, 0, -G, T, L)
	applyArm(rig.Bottom, showCross or showT, 0, G, T, L)
	applyArm(rig.Left, showCross or showT, -G, 0, L, T)
	applyArm(rig.Right, showCross or showT, G, 0, L, T)

	-- Center Dot (always visible in Dot style, otherwise toggled by CenterDot)
	local dotVisible = showDotStyle or state.CenterDot
	rig.DotOuter.Visible = dotVisible
	if dotVisible then
		local dotDim = showDotStyle and math.max(2, D) or D
		rig.DotOuter.Size = UDim2.fromOffset(dotDim + pad * 2, dotDim + pad * 2)
		rig.DotOuter.BackgroundColor3 = outlineColor
		rig.DotOuter.BackgroundTransparency = outlineTrans

		rig.DotInner.Size = UDim2.fromOffset(dotDim, dotDim)
		rig.DotInner.BackgroundColor3 = mainColor
		rig.DotInner.BackgroundTransparency = fillTrans
	end

	-- Circle Ring
	rig.RingMain.Visible = showRing
	rig.RingOutline.Visible = showRing and outlineOn
	if showRing then
		local ringDiameter = math.max(12, math.floor((G + 3) * 2))
		local ringThickness = math.max(1, math.floor(T * 0.8 + 0.5))
		rig.RingMain.Size = UDim2.fromOffset(ringDiameter, ringDiameter)
		rig.RingMainStroke.Color = mainColor
		rig.RingMainStroke.Thickness = ringThickness
		rig.RingMainStroke.Transparency = fillTrans

		if outlineOn then
			rig.RingOutline.Size = UDim2.fromOffset(ringDiameter, ringDiameter)
			rig.RingOutlineStroke.Color = outlineColor
			rig.RingOutlineStroke.Thickness = ringThickness + 2
			rig.RingOutlineStroke.Transparency = outlineTrans
		end
	end
end

local function findGameCrosshairFrame()
	local lp = Players and Players.LocalPlayer
	if not lp then
		return nil
	end
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local cg = pg:FindFirstChild("CrosshairGui")
	if not cg then
		return nil
	end
	-- Strictly target CrosshairGui.Crosshair (NEVER CrosshairGui.Enabled, preserving Hitmarker!)
	local frame = cg:FindFirstChild("Crosshair")
	if frame and frame:IsA("GuiObject") then
		return frame
	end
	return nil
end

local function restoreGameCrosshair()
	maid:Remove("GameCrosshairVisGuard")
	if didOverrideGameCrosshair and gameCrosshairFrame and gameCrosshairFrame.Parent then
		Util.SafeSet(gameCrosshairFrame, "Visible", originalGameCrosshairVisible ~= false)
	end
	didOverrideGameCrosshair = false
	originalGameCrosshairVisible = nil
	gameCrosshairFrame = nil
end

local function updateGameCrosshairState()
	local shouldHide = state.Enabled and state.HideGameCrosshair
	if shouldHide then
		local frame = findGameCrosshairFrame()
		if frame then
			if gameCrosshairFrame ~= frame then
				restoreGameCrosshair()
				gameCrosshairFrame = frame
				local ok, orig = Util.SafeGet(frame, "Visible")
				originalGameCrosshairVisible = ok and orig or true
				didOverrideGameCrosshair = true
			end
			Util.SafeSet(frame, "Visible", false)
			if not maid._keyed.GameCrosshairVisGuard then
				maid:Add(frame:GetPropertyChangedSignal("Visible"):Connect(function()
					if state.Enabled and state.HideGameCrosshair and frame.Visible then
						Util.SafeSet(frame, "Visible", false)
					end
				end), "GameCrosshairVisGuard")
			end
		end
	else
		restoreGameCrosshair()
	end
end

local function updateMouseIconState()
	if not UserInputService then
		return
	end
	local shouldHide = state.Enabled and state.HideCursor
	if shouldHide then
		if not didOverrideMouseIcon then
			local ok, orig = Util.SafeGet(UserInputService, "MouseIconEnabled")
			if ok then
				originalMouseIconEnabled = orig
			else
				originalMouseIconEnabled = true
			end
			didOverrideMouseIcon = true
		end
		Util.SafeSet(UserInputService, "MouseIconEnabled", false)
	else
		if didOverrideMouseIcon then
			Util.SafeSet(UserInputService, "MouseIconEnabled", originalMouseIconEnabled ~= false)
			didOverrideMouseIcon = false
			originalMouseIconEnabled = nil
		end
	end
end

local function ensureOverlayGui()
	if overlayGui and overlayGui.Parent then
		return overlayGui
	end
	local guiParent = Util.GetGuiParent()
	if not guiParent then
		return nil
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "RushCrosshairOverlay"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 45 -- Strictly below Rush menu (DisplayOrder 1000)
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function()
		sg:SetAttribute("RushOwned", true)
	end)
	sg.Parent = guiParent
	overlayGui = sg
	overlayRig = createCrosshairRig(sg)
	maid:Add(sg, "OverlayGui")
	return sg
end

local function refreshLoopState()
	local needsLoop = (state.SpinSpeed > 0.01) or state.DynamicSpread
	if needsLoop and RunService then
		if not maid._keyed.AnimateLoop then
			maid:Add(RunService.RenderStepped:Connect(function(dt)
				dt = math.min(dt, 0.1)
				if state.SpinSpeed > 0.01 then
					currentSpinAngle = (currentSpinAngle + state.SpinSpeed * dt) % 360
				else
					currentSpinAngle = 0
				end

				local targetSpread = 0
				if state.DynamicSpread then
					breatheClock += dt
					local idlePulse = (math.sin(breatheClock * 2.4) * 0.5 + 0.5) * 1.6

					local moveFactor = 0
					local lp = Players and Players.LocalPlayer
					local char = lp and lp.Character
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					if hum then
						local okMove, md = Util.SafeGet(hum, "MoveDirection")
						if okMove and typeof(md) == "Vector3" then
							moveFactor = Util.Clamp(md.Magnitude, 0, 1) * 5.0
						end
						local okState, st = pcall(function()
							return hum:GetState()
						end)
						if okState and (st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping) then
							moveFactor += 4.0
						end
					end

					local mouseFactor = 0
					if UserInputService then
						local okDelta, delta = pcall(function()
							return UserInputService:GetMouseDelta()
						end)
						if okDelta and typeof(delta) == "Vector2" then
							mouseFactor = Util.Clamp(delta.Magnitude * 0.12, 0, 4.0)
						end
					end

					targetSpread = (idlePulse + moveFactor + mouseFactor) * state.SpreadIntensity
				end

				local alpha = 1 - math.exp(-12 * dt)
				currentDynamicOffset = Util.Lerp(currentDynamicOffset, targetSpread, alpha)

				local overlayActive = (overlayGui ~= nil and overlayGui.Enabled and overlayRig ~= nil)
				local previewVisible = (previewRig ~= nil and previewRig.Container ~= nil and previewRig.Container.Parent ~= nil)
				if previewVisible and windowRef and type(windowRef.IsVisible) == "function" then
					local okVis, vis = pcall(windowRef.IsVisible, windowRef)
					if okVis and not vis then
						previewVisible = false
					end
				end
				if not overlayActive and not previewVisible then
					return
				end

				if overlayActive then
					updateRig(overlayRig, currentDynamicOffset, currentSpinAngle)
				end
				if previewVisible then
					local previewExtra = state.DynamicSpread and (currentDynamicOffset > 0.05 and currentDynamicOffset or ((math.sin(breatheClock * 2.4) * 0.5 + 0.5) * 2.2 * state.SpreadIntensity)) or 0
					updateRig(previewRig, previewExtra, currentSpinAngle)
				end
			end), "AnimateLoop")
		end
	else
		maid:Remove("AnimateLoop")
		currentSpinAngle = 0
		currentDynamicOffset = 0
	end
end

local function applyCrosshairState()
	if state.Enabled then
		local gui = ensureOverlayGui()
		if gui then
			gui.Enabled = true
		end
	elseif overlayGui then
		overlayGui.Enabled = false
	end

	updateMouseIconState()
	updateGameCrosshairState()
	refreshLoopState()

	if overlayRig then
		updateRig(overlayRig, currentDynamicOffset, currentSpinAngle)
	end
	if previewRig then
		updateRig(previewRig, currentDynamicOffset, currentSpinAngle)
	end
	if previewMetaLabel and previewMetaLabel.Parent then
		previewMetaLabel.Text = string.format("%s  •  %dpx  •  %d%%", state.Style, math.floor(state.Length + 0.5), math.floor(state.Opacity * 100 + 0.5))
	end

	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "Custom Crosshair", state.Enabled, state.Enabled and state.Style or nil)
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
	setCtrl("Style", state.Style)
	setCtrl("Color", state.Color)
	setCtrl("Outline", state.Outline)
	setCtrl("AccentOutline", state.AccentOutline)
	setCtrl("OutlineColor", state.OutlineColor)
	setCtrl("Opacity", state.Opacity)
	setCtrl("Length", state.Length)
	setCtrl("Thickness", state.Thickness)
	setCtrl("Gap", state.Gap)
	setCtrl("CenterDot", state.CenterDot)
	setCtrl("DotSize", state.DotSize)
	setCtrl("Rotation", state.Rotation)
	setCtrl("SpinSpeed", state.SpinSpeed)
	setCtrl("DynamicSpread", state.DynamicSpread)
	setCtrl("SpreadIntensity", state.SpreadIntensity)
	setCtrl("HideGameCrosshair", state.HideGameCrosshair)
	setCtrl("HideCursor", state.HideCursor)
	isApplyingProgrammatically = false
end

function Crosshair.ApplyPreset(presetName, silent)
	local p = PRESETS[presetName]
	if not p then
		return
	end
	state.Preset = presetName
	for k, v in pairs(p) do
		state[k] = v
	end
	syncControlsFromState()
	applyCrosshairState()
	if not silent then
		Util.PlaySound("preset")
		if windowRef and type(windowRef.Notify) == "function" then
			pcall(windowRef.Notify, windowRef, {
				title = "Crosshair Preset",
				message = "Loaded " .. presetName .. " crosshair.",
				kind = "success",
				duration = 2.0,
			})
		end
	end
end

function Crosshair.ResetToDefault(silent)
	state.Enabled = false
	state.HideCursor = false
	state.HideGameCrosshair = true
	Crosshair.ApplyPreset("Classic Pro", true)
	if not silent then
		Util.PlaySound("toggle_off")
	end
end

function Crosshair.ExportConfig()
	return {
		Enabled = state.Enabled,
		Preset = state.Preset,
		Style = state.Style,
		Color = Util.ColorToTable(state.Color),
		Outline = state.Outline,
		AccentOutline = state.AccentOutline,
		OutlineColor = Util.ColorToTable(state.OutlineColor),
		Opacity = state.Opacity,
		Length = state.Length,
		Thickness = state.Thickness,
		Gap = state.Gap,
		CenterDot = state.CenterDot,
		DotSize = state.DotSize,
		Rotation = state.Rotation,
		SpinSpeed = state.SpinSpeed,
		DynamicSpread = state.DynamicSpread,
		SpreadIntensity = state.SpreadIntensity,
		HideGameCrosshair = state.HideGameCrosshair,
		HideCursor = state.HideCursor,
	}
end

function Crosshair.ImportConfig(data)
	if type(data) ~= "table" then
		return
	end
	if type(data.Enabled) == "boolean" then state.Enabled = data.Enabled end
	if type(data.Preset) == "string" then state.Preset = data.Preset end
	if type(data.Style) == "string" then state.Style = data.Style end
	if data.Color then state.Color = Util.TableToColor(data.Color, state.Color) end
	if type(data.Outline) == "boolean" then state.Outline = data.Outline end
	if type(data.AccentOutline) == "boolean" then state.AccentOutline = data.AccentOutline end
	if data.OutlineColor then state.OutlineColor = Util.TableToColor(data.OutlineColor, state.OutlineColor) end
	if type(data.Opacity) == "number" then state.Opacity = Util.Clamp(data.Opacity, 0.1, 1) end
	if type(data.Length) == "number" then state.Length = Util.Clamp(data.Length, 2, 32) end
	if type(data.Thickness) == "number" then state.Thickness = Util.Clamp(data.Thickness, 1, 8) end
	if type(data.Gap) == "number" then state.Gap = Util.Clamp(data.Gap, 0, 24) end
	if type(data.CenterDot) == "boolean" then state.CenterDot = data.CenterDot end
	if type(data.DotSize) == "number" then state.DotSize = Util.Clamp(data.DotSize, 1, 10) end
	if type(data.Rotation) == "number" then state.Rotation = Util.Clamp(data.Rotation, 0, 360) end
	if type(data.SpinSpeed) == "number" then state.SpinSpeed = Util.Clamp(data.SpinSpeed, 0, 360) end
	if type(data.DynamicSpread) == "boolean" then state.DynamicSpread = data.DynamicSpread end
	if type(data.SpreadIntensity) == "number" then state.SpreadIntensity = Util.Clamp(data.SpreadIntensity, 0.2, 2.5) end
	if type(data.HideGameCrosshair) == "boolean" then state.HideGameCrosshair = data.HideGameCrosshair end
	if type(data.HideCursor) == "boolean" then state.HideCursor = data.HideCursor end

	syncControlsFromState()
	applyCrosshairState()
end

local function buildPreviewCanvas(container)
	if not container then
		return
	end
	local canvas = Instance.new("Frame")
	canvas.Name = "CrosshairPreviewCanvas"
	canvas.Size = UDim2.new(1, 0, 1, 0)
	canvas.BackgroundColor3 = Color3.fromRGB(11, 13, 20)
	canvas.BorderSizePixel = 0
	canvas.ClipsDescendants = true
	canvas.Parent = container

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = canvas

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(72, 82, 112)
	stroke.Transparency = 0.65
	stroke.Thickness = 1
	stroke.Parent = canvas
	previewStroke = stroke

	local grad = Instance.new("UIGradient")
	grad.Rotation = 135
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 26, 40)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(13, 15, 24)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(19, 22, 36)),
	})
	grad.Parent = canvas

	-- Subtle center alignment hairlines so user can verify pixel symmetry
	local hGuide = Instance.new("Frame")
	hGuide.Name = "HGuide"
	hGuide.AnchorPoint = Vector2.new(0.5, 0.5)
	hGuide.Position = UDim2.fromScale(0.5, 0.5)
	hGuide.Size = UDim2.new(0.86, 0, 0, 1)
	hGuide.BackgroundColor3 = Color3.fromRGB(180, 195, 230)
	hGuide.BackgroundTransparency = 0.92
	hGuide.BorderSizePixel = 0
	hGuide.ZIndex = 1
	hGuide.Parent = canvas

	local vGuide = Instance.new("Frame")
	vGuide.Name = "VGuide"
	vGuide.AnchorPoint = Vector2.new(0.5, 0.5)
	vGuide.Position = UDim2.fromScale(0.5, 0.5)
	vGuide.Size = UDim2.new(0, 1, 0.82, 0)
	vGuide.BackgroundColor3 = Color3.fromRGB(180, 195, 230)
	vGuide.BackgroundTransparency = 0.92
	vGuide.BorderSizePixel = 0
	vGuide.ZIndex = 1
	vGuide.Parent = canvas

	local badge = Instance.new("TextLabel")
	badge.Name = "LiveBadge"
	badge.Position = UDim2.fromOffset(10, 8)
	badge.Size = UDim2.fromOffset(92, 18)
	badge.BackgroundColor3 = Color3.fromRGB(24, 28, 44)
	badge.BackgroundTransparency = 0.25
	badge.BorderSizePixel = 0
	badge.Text = "LIVE PREVIEW"
	badge.TextColor3 = Color3.fromRGB(172, 186, 220)
	badge.TextSize = 10
	badge.ZIndex = 8
	Util.ApplyFont(badge, Enum.Font.GothamBold)
	badge.Parent = canvas

	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UDim.new(0, 5)
	badgeCorner.Parent = badge
	previewBadge = badge

	local meta = Instance.new("TextLabel")
	meta.Name = "MetaLabel"
	meta.AnchorPoint = Vector2.new(1, 1)
	meta.Position = UDim2.new(1, -10, 1, -8)
	meta.Size = UDim2.fromOffset(180, 16)
	meta.BackgroundTransparency = 1
	meta.TextXAlignment = Enum.TextXAlignment.Right
	meta.TextColor3 = Color3.fromRGB(140, 152, 182)
	meta.TextSize = 11
	meta.ZIndex = 8
	Util.ApplyFont(meta, Enum.Font.RobotoMono)
	meta.Parent = canvas
	previewMetaLabel = meta

	previewRig = createCrosshairRig(canvas)
end

function Crosshair.Mount(window, tab, _context)
	if mounted then
		return
	end
	mounted = true
	windowRef = window

	-- Left Column: Live Preview + Master Controls + Style & Color
	local previewSec = tab:AddSection({
		title = "Crosshair Preview & Presets",
		description = "Real-time WYSIWYG crosshair preview with centered overlay",
		side = "left",
	})

	local previewContainer = previewSec:AddCustomFrame({
		height = 152,
		padding = 0,
		transparent = true,
	})
	buildPreviewCanvas(previewContainer)

	local function applyPreviewTheme(theme)
		if type(theme) ~= "table" then
			return
		end
		if previewStroke and previewStroke.Parent and theme.border then
			previewStroke.Color = theme.border
		end
		if previewBadge and previewBadge.Parent and theme.primary then
			previewBadge.TextColor3 = theme.primary
		end
	end
	if window and type(window.GetTheme) == "function" then
		local okT, curTheme = pcall(window.GetTheme, window)
		if okT and curTheme then
			applyPreviewTheme(curTheme)
		end
	end
	if window and type(window.OnThemeChanged) == "function" then
		local okU, unsub = pcall(window.OnThemeChanged, window, applyPreviewTheme)
		if okU and type(unsub) == "function" then
			maid:Add(unsub, "PreviewThemeUnsub")
		end
	end

	controls.Enabled = previewSec:AddToggle({
		id = "xhair_enabled",
		title = "Enable Custom Crosshair",
		description = "Render crisp pixel-centered crosshair overlay on screen",
		default = state.Enabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Enabled = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.Preset = previewSec:AddDropdown({
		id = "xhair_preset",
		title = "Crosshair Preset",
		description = "Quickly load a curated pro or stylized reticle",
		options = PRESET_NAMES,
		default = state.Preset,
		searchable = false,
		callback = function(val)
			if isApplyingProgrammatically then return end
			Crosshair.ApplyPreset(val, false)
		end,
	})

	controls.Style = previewSec:AddSegmented({
		id = "xhair_style",
		title = "Reticle Style",
		options = STYLE_NAMES,
		default = state.Style,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Style = val
			Util.PlaySound("click")
			applyCrosshairState()
		end,
	})

	controls.Color = previewSec:AddColorPicker({
		id = "xhair_color",
		title = "Primary Color",
		default = state.Color,
		callback = function(col)
			if isApplyingProgrammatically then return end
			state.Color = col
			applyCrosshairState()
		end,
	})

	controls.Outline = previewSec:AddToggle({
		id = "xhair_outline",
		title = "Crisp Outline",
		description = "1px high-contrast border for clarity over bright surfaces",
		default = state.Outline,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Outline = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.AccentOutline = previewSec:AddToggle({
		id = "xhair_accent_outline",
		title = "Accent Outline Tint",
		description = "Use custom Outline Color instead of dark obsidian border",
		default = state.AccentOutline,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.AccentOutline = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.OutlineColor = previewSec:AddColorPicker({
		id = "xhair_outline_color",
		title = "Outline Color",
		default = state.OutlineColor,
		callback = function(col)
			if isApplyingProgrammatically then return end
			state.OutlineColor = col
			applyCrosshairState()
		end,
	})

	controls.HideGameCrosshair = previewSec:AddToggle({
		id = "xhair_hide_game",
		title = "Hide Built-In Crosshair",
		description = "Hides RUSH default Crosshair frame while keeping Hitmarkers visible",
		default = state.HideGameCrosshair,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.HideGameCrosshair = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.HideCursor = previewSec:AddToggle({
		id = "xhair_hide_cursor",
		title = "Hide System Cursor",
		description = "Optional MouseIconEnabled override while crosshair is active",
		default = state.HideCursor,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.HideCursor = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	-- Right Column: Geometry, Center Dot, Rotation & Dynamic Spread
	local geoSec = tab:AddSection({
		title = "Geometry & Dynamics",
		description = "Fine-tune dimensions, rotation, spin & movement breathing",
		side = "right",
	})

	controls.Opacity = geoSec:AddSlider({
		id = "xhair_opacity",
		title = "Opacity",
		min = 0.1,
		max = 1.0,
		step = 0.05,
		suffix = "",
		default = state.Opacity,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Opacity = val
			applyCrosshairState()
		end,
	})

	controls.Length = geoSec:AddSlider({
		id = "xhair_length",
		title = "Line Length",
		min = 2,
		max = 32,
		step = 1,
		suffix = "px",
		default = state.Length,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Length = val
			applyCrosshairState()
		end,
	})

	controls.Thickness = geoSec:AddSlider({
		id = "xhair_thickness",
		title = "Line Thickness",
		min = 1,
		max = 8,
		step = 1,
		suffix = "px",
		default = state.Thickness,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Thickness = val
			applyCrosshairState()
		end,
	})

	controls.Gap = geoSec:AddSlider({
		id = "xhair_gap",
		title = "Center Gap",
		min = 0,
		max = 24,
		step = 1,
		suffix = "px",
		default = state.Gap,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Gap = val
			applyCrosshairState()
		end,
	})

	controls.CenterDot = geoSec:AddToggle({
		id = "xhair_center_dot",
		title = "Center Dot",
		description = "Display a centered precision dot",
		default = state.CenterDot,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.CenterDot = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.DotSize = geoSec:AddSlider({
		id = "xhair_dot_size",
		title = "Dot Size",
		min = 1,
		max = 10,
		step = 1,
		suffix = "px",
		default = state.DotSize,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.DotSize = val
			applyCrosshairState()
		end,
	})

	controls.Rotation = geoSec:AddSlider({
		id = "xhair_rotation",
		title = "Rotation Angle",
		min = 0,
		max = 360,
		step = 1,
		suffix = "°",
		default = state.Rotation,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Rotation = val
			applyCrosshairState()
		end,
	})

	controls.SpinSpeed = geoSec:AddSlider({
		id = "xhair_spin",
		title = "Smooth Spin Speed",
		description = "0 = static, >0 rotates reticle smoothly every frame",
		min = 0,
		max = 360,
		step = 5,
		suffix = "°/s",
		default = state.SpinSpeed,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.SpinSpeed = val
			applyCrosshairState()
		end,
	})

	controls.DynamicSpread = geoSec:AddToggle({
		id = "xhair_dynamic",
		title = "Dynamic Breathing / Spread",
		description = "Subtle idle pulse + smooth expansion on movement & look",
		default = state.DynamicSpread,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.DynamicSpread = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			applyCrosshairState()
		end,
	})

	controls.SpreadIntensity = geoSec:AddSlider({
		id = "xhair_spread_intensity",
		title = "Spread Sensitivity",
		min = 0.2,
		max = 2.5,
		step = 0.05,
		suffix = "x",
		default = state.SpreadIntensity,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.SpreadIntensity = val
			applyCrosshairState()
		end,
	})

	-- Watch PlayerGui for CrosshairGui respawns
	local lp = Players and Players.LocalPlayer
	local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
	if pg then
		maid:Add(pg.ChildAdded:Connect(function(child)
			if child.Name == "CrosshairGui" and state.Enabled and state.HideGameCrosshair then
				task.defer(updateGameCrosshairState)
			end
		end), "PlayerGuiCrosshairWatch")
	end

	applyCrosshairState()

	if window and type(window.RegisterConfigKey) == "function" then
		pcall(window.RegisterConfigKey, window, "modules_crosshair", Crosshair.ExportConfig, Crosshair.ImportConfig)
	end
end

function Crosshair.Cleanup()
	state.Enabled = false
	state.HideCursor = false
	updateMouseIconState()
	restoreGameCrosshair()
	maid:Clean()
	overlayGui = nil
	overlayRig = nil
	previewRig = nil
	previewMetaLabel = nil
	previewBadge = nil
	previewStroke = nil
	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "Custom Crosshair", false)
	end
	mounted = false
	windowRef = nil
	controls = {}
end

return Crosshair
