-- Rush Client-Only Skin & Wrap Changer
-- Module: skins/preview.luau
-- Live 3D ViewportFrame preview controller with interactive orbit, studio lighting,
-- live animated wrap rendering, and a stylized swatch fallback.
-- STRICTLY CLIENT-ONLY.

local requireModule = _G.__RUSH_REQUIRE

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Wraps = requireModule("skins/wraps")

local Preview = {}
Preview.__index = Preview

local ARM_EXCLUDE_PATTERNS = {
	"leftarm", "rightarm", "left arm", "right arm",
	"lefthand", "righthand", "left hand", "right hand",
	"leftlowerarm", "rightlowerarm", "leftupperarm", "rightupperarm",
	"glove", "sleeve", "arm_l", "arm_r", "hand_l", "hand_r",
	"humanoidrootpart", "camerabone", "fakecamera", "viewmodelrig",
	"leftleg", "rightleg", "shirt", "pants",
}

local EXACT_RIG_EXCLUDES = {
	torso = true,
	uppertorso = true,
	lowertorso = true,
	head = true,
	campart = true,
}

local function isArmOrRigJunk(inst)
	if not inst then
		return false
	end
	if inst:IsA("Humanoid") or inst:IsA("BaseScript") or inst:IsA("Sound")
		or inst:IsA("Animator") or inst:IsA("AnimationController")
		or inst:IsA("Shirt") or inst:IsA("Pants") or inst:IsA("BodyColors")
		or inst:IsA("BillboardGui") or inst:IsA("SurfaceGui")
		or inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") then
		return true
	end
	local lower = string.lower(inst.Name or "")
	if EXACT_RIG_EXCLUDES[lower] then
		return true
	end
	for _, pat in ipairs(ARM_EXCLUDE_PATTERNS) do
		if string.find(lower, pat, 1, true) then
			return true
		end
	end
	return false
end

local function safeCloneTemplate(template)
	if not template then
		return nil
	end
	local ok, clone = pcall(function()
		local wasArchivable = template.Archivable
		local changed = false
		if not wasArchivable then
			pcall(function()
				template.Archivable = true
				changed = true
			end)
		end
		local c = template:Clone()
		if changed then
			pcall(function()
				template.Archivable = wasArchivable
			end)
		end
		return c
	end)
	if ok and clone then
		return clone
	end
	return nil
end

local function isGuiVisible(guiObj)
	local cur = guiObj
	while cur do
		if cur:IsA("ScreenGui") then
			return cur.Enabled == true
		elseif cur:IsA("GuiObject") then
			if not cur.Visible then
				return false
			end
		end
		cur = cur.Parent
	end
	return false
end

local function collectBoundingBox(root)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local count = 0

	local function expandForPart(part)
		if part.Transparency >= 0.98 then
			return
		end
		local cf = part.CFrame
		local half = part.Size * 0.5
		-- Compute world-space AABB extents of oriented box
		local rx, ry, rz = cf.RightVector, cf.UpVector, cf.LookVector
		local ex = math.abs(rx.X) * half.X + math.abs(ry.X) * half.Y + math.abs(rz.X) * half.Z
		local ey = math.abs(rx.Y) * half.X + math.abs(ry.Y) * half.Y + math.abs(rz.Y) * half.Z
		local ez = math.abs(rx.Z) * half.X + math.abs(ry.Z) * half.Y + math.abs(rz.Z) * half.Z
		local pos = cf.Position
		if pos.X - ex < minX then minX = pos.X - ex end
		if pos.Y - ey < minY then minY = pos.Y - ey end
		if pos.Z - ez < minZ then minZ = pos.Z - ez end
		if pos.X + ex > maxX then maxX = pos.X + ex end
		if pos.Y + ey > maxY then maxY = pos.Y + ey end
		if pos.Z + ez > maxZ then maxZ = pos.Z + ez end
		count += 1
	end

	if root:IsA("BasePart") then
		expandForPart(root)
	end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			expandForPart(d)
		end
	end

	if count == 0 then
		return Vector3.new(0, 0, 0), Vector3.new(0, 0, 0), 0
	end

	local center = Vector3.new((minX + maxX) * 0.5, (minY + maxY) * 0.5, (minZ + maxZ) * 0.5)
	local size = Vector3.new(maxX - minX, maxY - minY, maxZ - minZ)
	return center, size, count
end

function Preview.new(container, opts)
	opts = opts or {}
	local self = setmetatable({}, Preview)

	self._container = container
	self._applyVisuals = opts.applyVisuals
	self._beforeClearModel = opts.beforeClearModel
	self._connections = {}
	self._destroyed = false
	self._yaw = math.rad(35)
	self._pitch = math.rad(12)
	self._zoom = 1.0
	self._dragging = false
	self._lastMousePos = nil
	self._baseDistance = 5.5
	self._elapsed = 0
	self._activeWrapDef = nil
	self._wrapInverted = false
	self._animatedParts = {}
	self._modelWrapper = nil
	self._has3DModel = false

	self:_buildUI()
	self:_bindEvents()

	return self
end

function Preview:_buildUI()
	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "RushSkinPreviewCard"
	rootFrame.Size = UDim2.new(1, 0, 1, 0)
	rootFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	rootFrame.BorderSizePixel = 0
	rootFrame.ClipsDescendants = true
	rootFrame.Parent = self._container
	self._rootFrame = rootFrame

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = rootFrame

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.fromRGB(122, 92, 255)
	stroke.Transparency = 0.58
	stroke.Parent = rootFrame
	self._stroke = stroke

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Rotation = 135
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 24, 42)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(14, 16, 24)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 22, 34)),
	})
	bgGrad.Parent = rootFrame
	self._bgGrad = bgGrad

	-- 3D ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "WeaponViewport"
	vp.Size = UDim2.new(1, 0, 1, 0)
	vp.BackgroundTransparency = 1
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(178, 186, 208)
	vp.LightColor = Color3.fromRGB(255, 250, 244)
	vp.LightDirection = Vector3.new(-0.7, -1.1, -0.8)
	vp.ZIndex = 2
	vp.Parent = rootFrame
	self._viewport = vp

	local worldModel = Instance.new("WorldModel")
	worldModel.Name = "PreviewWorld"
	worldModel.Parent = vp
	self._worldModel = worldModel

	local cam = Instance.new("Camera")
	cam.Name = "PreviewCamera"
	cam.FieldOfView = 36
	cam.Parent = vp
	vp.CurrentCamera = cam
	self._camera = cam

	-- Stylized Swatch Fallback Panel (shown gracefully when no 3D weapon model is cloneable)
	local fallback = Instance.new("Frame")
	fallback.Name = "SwatchFallback"
	fallback.Size = UDim2.new(1, -28, 1, -68)
	fallback.Position = UDim2.new(0, 14, 0, 34)
	fallback.BackgroundColor3 = Color3.fromRGB(32, 36, 52)
	fallback.BorderSizePixel = 0
	fallback.Visible = false
	fallback.ZIndex = 2
	fallback.Parent = rootFrame
	self._fallback = fallback

	local fbCorner = Instance.new("UICorner")
	fbCorner.CornerRadius = UDim.new(0, 8)
	fbCorner.Parent = fallback

	local fbStroke = Instance.new("UIStroke")
	fbStroke.Thickness = 1
	fbStroke.Color = Color3.fromRGB(255, 255, 255)
	fbStroke.Transparency = 0.78
	fbStroke.Parent = fallback

	local fbGrad = Instance.new("UIGradient")
	fbGrad.Rotation = 35
	fbGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(122, 84, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(48, 212, 255)),
	})
	fbGrad.Parent = fallback
	self._fallbackGradient = fbGrad

	local fbCenterTitle = Instance.new("TextLabel")
	fbCenterTitle.Name = "SwatchTitle"
	fbCenterTitle.Size = UDim2.new(1, -24, 0, 28)
	fbCenterTitle.Position = UDim2.new(0, 12, 0.5, -22)
	fbCenterTitle.BackgroundTransparency = 1
	fbCenterTitle.Font = Enum.Font.GothamBold
	fbCenterTitle.TextSize = 18
	fbCenterTitle.TextColor3 = Color3.fromRGB(246, 248, 255)
	fbCenterTitle.TextStrokeTransparency = 0.65
	fbCenterTitle.Text = "Studio Wrap Preview"
	fbCenterTitle.ZIndex = 3
	fbCenterTitle.Parent = fallback
	self._fallbackTitle = fbCenterTitle

	local fbCenterSub = Instance.new("TextLabel")
	fbCenterSub.Name = "SwatchSub"
	fbCenterSub.Size = UDim2.new(1, -24, 0, 18)
	fbCenterSub.Position = UDim2.new(0, 12, 0.5, 6)
	fbCenterSub.BackgroundTransparency = 1
	fbCenterSub.Font = Enum.Font.GothamMedium
	fbCenterSub.TextSize = 12
	fbCenterSub.TextColor3 = Color3.fromRGB(224, 232, 248)
	fbCenterSub.TextStrokeTransparency = 0.72
	fbCenterSub.Text = "Equip a weapon to preview live 3D geometry"
	fbCenterSub.ZIndex = 3
	fbCenterSub.Parent = fallback
	self._fallbackSub = fbCenterSub

	-- Top overlay badges
	local topLeftBadge = Instance.new("TextLabel")
	topLeftBadge.Name = "ModeBadge"
	topLeftBadge.AutomaticSize = Enum.AutomaticSize.X
	topLeftBadge.Size = UDim2.new(0, 0, 0, 20)
	topLeftBadge.Position = UDim2.new(0, 10, 0, 8)
	topLeftBadge.BackgroundColor3 = Color3.fromRGB(24, 28, 42)
	topLeftBadge.BackgroundTransparency = 0.18
	topLeftBadge.Font = Enum.Font.GothamBold
	topLeftBadge.TextSize = 10
	topLeftBadge.TextColor3 = Color3.fromRGB(196, 206, 232)
	topLeftBadge.Text = "LIVE 3D PREVIEW"
	topLeftBadge.ZIndex = 5
	topLeftBadge.Parent = rootFrame
	self._modeBadge = topLeftBadge

	local tlPad = Instance.new("UIPadding")
	tlPad.PaddingLeft = UDim.new(0, 8)
	tlPad.PaddingRight = UDim.new(0, 8)
	tlPad.Parent = topLeftBadge
	local tlCorner = Instance.new("UICorner")
	tlCorner.CornerRadius = UDim.new(1, 0)
	tlCorner.Parent = topLeftBadge

	local topRightBadge = Instance.new("TextLabel")
	topRightBadge.Name = "ClientOnlyPill"
	topRightBadge.AutomaticSize = Enum.AutomaticSize.X
	topRightBadge.Size = UDim2.new(0, 0, 0, 20)
	topRightBadge.AnchorPoint = Vector2.new(1, 0)
	topRightBadge.Position = UDim2.new(1, -10, 0, 8)
	topRightBadge.BackgroundColor3 = Color3.fromRGB(36, 98, 72)
	topRightBadge.BackgroundTransparency = 0.2
	topRightBadge.Font = Enum.Font.GothamBold
	topRightBadge.TextSize = 10
	topRightBadge.TextColor3 = Color3.fromRGB(142, 255, 202)
	topRightBadge.Text = "CLIENT ONLY"
	topRightBadge.ZIndex = 5
	topRightBadge.Parent = rootFrame

	local trPad = Instance.new("UIPadding")
	trPad.PaddingLeft = UDim.new(0, 8)
	trPad.PaddingRight = UDim.new(0, 8)
	trPad.Parent = topRightBadge
	local trCorner = Instance.new("UICorner")
	trCorner.CornerRadius = UDim.new(1, 0)
	trCorner.Parent = topRightBadge
	local trStroke = Instance.new("UIStroke")
	trStroke.Color = Color3.fromRGB(78, 224, 152)
	trStroke.Transparency = 0.55
	trStroke.Thickness = 1
	trStroke.Parent = topRightBadge

	-- Bottom info bar
	local infoBar = Instance.new("Frame")
	infoBar.Name = "InfoBar"
	infoBar.Size = UDim2.new(1, 0, 0, 34)
	infoBar.AnchorPoint = Vector2.new(0, 1)
	infoBar.Position = UDim2.new(0, 0, 1, 0)
	infoBar.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
	infoBar.BackgroundTransparency = 0.28
	infoBar.BorderSizePixel = 0
	infoBar.ZIndex = 5
	infoBar.Parent = rootFrame

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "WeaponTitle"
	titleLabel.Size = UDim2.new(0.66, -12, 1, 0)
	titleLabel.Position = UDim2.new(0, 12, 0, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextSize = 12
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	titleLabel.TextColor3 = Color3.fromRGB(238, 242, 252)
	titleLabel.Text = "Select a Weapon & Wrap"
	titleLabel.ZIndex = 6
	titleLabel.Parent = infoBar
	self._titleLabel = titleLabel

	local hintLabel = Instance.new("TextLabel")
	hintLabel.Name = "HintLabel"
	hintLabel.Size = UDim2.new(0.34, -12, 1, 0)
	hintLabel.AnchorPoint = Vector2.new(1, 0)
	hintLabel.Position = UDim2.new(1, -12, 0, 0)
	hintLabel.BackgroundTransparency = 1
	hintLabel.Font = Enum.Font.Gotham
	hintLabel.TextSize = 10
	hintLabel.TextXAlignment = Enum.TextXAlignment.Right
	hintLabel.TextColor3 = Color3.fromRGB(154, 164, 188)
	hintLabel.Text = "Drag to orbit"
	hintLabel.ZIndex = 6
	hintLabel.Parent = infoBar
	self._hintLabel = hintLabel
end

function Preview:_bindEvents()
	-- Drag to rotate & wheel to zoom
	table.insert(self._connections, self._viewport.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			self._dragging = true
			self._lastMousePos = input.Position
		end
	end))

	table.insert(self._connections, self._viewport.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			local delta = input.Position.Z
			self._zoom = math.clamp(self._zoom - delta * 0.12, 0.55, 1.9)
		end
	end))

	table.insert(self._connections, UserInputService.InputChanged:Connect(function(input)
		if self._dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			if self._lastMousePos then
				local delta = input.Position - self._lastMousePos
				self._yaw -= delta.X * 0.012
				self._pitch = math.clamp(self._pitch + delta.Y * 0.01, math.rad(-48), math.rad(48))
			end
			self._lastMousePos = input.Position
		end
	end))

	table.insert(self._connections, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			self._dragging = false
			self._lastMousePos = nil
		end
	end))

	-- Lightweight RenderStepped loop (completely idle when hidden)
	table.insert(self._connections, RunService.RenderStepped:Connect(function(dt)
		if self._destroyed or not self._rootFrame or not self._rootFrame.Parent then
			return
		end
		if not isGuiVisible(self._rootFrame) then
			return
		end

		self._elapsed += dt

		if self._has3DModel then
			if not self._dragging then
				self._yaw += dt * 0.55
			end
			self:_updateCamera()

			-- Live animated wrap preview on 3D geometry (supports 3-zone WrapGroup + WrapInverted)
			local wrapDef = self._activeWrapDef
			if wrapDef and wrapDef.animated and #self._animatedParts > 0 then
				for idx, entry in ipairs(self._animatedParts) do
					local part = (type(entry) == "table") and entry.part or entry
					local group = (type(entry) == "table") and entry.group or 1
					if part and part.Parent then
						local col, refl = Wraps.EvaluateGroup(wrapDef, self._elapsed, idx, group, self._wrapInverted)
						part.Color = col
						part.Reflectance = refl
					end
				end
			end
		else
			-- Live animated swatch gradient fallback
			local wrapDef = self._activeWrapDef
			if wrapDef and wrapDef.animated and self._fallbackGradient then
				local c1 = Wraps.Evaluate(wrapDef, self._elapsed, 1)
				local c2 = Wraps.Evaluate(wrapDef, self._elapsed, 4)
				self._fallbackGradient.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, c1),
					ColorSequenceKeypoint.new(1, c2),
				})
				self._fallbackGradient.Rotation = (35 + self._elapsed * 22) % 360
			end
		end
	end))
end

function Preview:_updateCamera()
	if not self._camera then
		return
	end
	local dist = self._baseDistance * self._zoom
	local rot = CFrame.Angles(0, self._yaw, 0) * CFrame.Angles(self._pitch, 0, 0)
	local camPos = rot:PointToWorldSpace(Vector3.new(0, 0, dist))
	self._camera.CFrame = CFrame.lookAt(camPos, Vector3.new(0, 0, 0))
end

function Preview:_clearModel()
	self._animatedParts = {}
	self._has3DModel = false
	if self._modelWrapper then
		if type(self._beforeClearModel) == "function" then
			pcall(self._beforeClearModel, self._modelWrapper)
			for _, child in ipairs(self._modelWrapper:GetChildren()) do
				pcall(self._beforeClearModel, child)
			end
		end
		pcall(function()
			self._modelWrapper:Destroy()
		end)
		self._modelWrapper = nil
	end
end

function Preview:_showFallback(weaponName, skinName, wrapDef)
	self:_clearModel()
	self._viewport.Visible = false
	self._fallback.Visible = true
	self._modeBadge.Text = "LIVE SWATCH PREVIEW"
	self._hintLabel.Text = "Material & Finish"

	local primary = (wrapDef and wrapDef.color) or Color3.fromRGB(78, 86, 118)
	local secondary = (wrapDef and wrapDef.secondaryColor) or primary:Lerp(Color3.fromRGB(20, 24, 38), 0.55)
	self._fallbackGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, primary),
		ColorSequenceKeypoint.new(1, secondary),
	})

	local displayWrap = (wrapDef and wrapDef.name) or "Default Finish"
	local displayMat = (wrapDef and wrapDef.material) or "Original"
	self._fallbackTitle.Text = displayWrap
	self._fallbackSub.Text = string.format("%s • %s • Material: %s", weaponName or "Weapon", skinName or "Default Skin", tostring(displayMat))
end

function Preview:SetTarget(weaponDef, skinDef, wrapDef, fallbackLiveInstance, opts)
	if self._destroyed then
		return
	end

	opts = opts or {}
	self._activeWrapDef = wrapDef
	self._wrapInverted = opts.wrapInverted == true

	local weaponName = (weaponDef and weaponDef.name) or "Current Weapon"
	local skinName = (skinDef and skinDef.name) or "Original Skin"
	local wrapName = (wrapDef and wrapDef.name) or "No Wrap"
	if wrapDef and self._wrapInverted then
		wrapName = wrapName .. " (Inverted)"
	end
	if opts.charmDef and opts.charmDef.name then
		self._titleLabel.Text = string.format("%s  •  %s  •  %s  •  %s", weaponName, skinName, wrapName, opts.charmDef.name)
	else
		self._titleLabel.Text = string.format("%s  •  %s  •  %s", weaponName, skinName, wrapName)
	end

	-- Pick best 3D geometry template
	local template = nil
	if skinDef and skinDef.modelTemplate then
		template = skinDef.modelTemplate
	elseif weaponDef and weaponDef.modelTemplate then
		template = weaponDef.modelTemplate
	elseif fallbackLiveInstance then
		template = fallbackLiveInstance
	end

	self:_clearModel()

	local clone = safeCloneTemplate(template)
	if not clone then
		self:_showFallback(weaponName, skinName, wrapDef)
		return
	end

	-- Wrap inside a clean container Model
	local wrapper = Instance.new("Model")
	wrapper.Name = "PreviewWeapon"

	-- Sanitize clone: remove scripts, joints, arms, sounds, particles, rigs
	-- (Removing joints prevents assembly double-offsetting when centering anchored preview parts)
	local toDestroy = {}
	for _, desc in ipairs(clone:GetDescendants()) do
		if desc:IsA("JointInstance") or desc:IsA("WeldConstraint") or isArmOrRigJunk(desc) then
			table.insert(toDestroy, desc)
		end
	end
	for _, inst in ipairs(toDestroy) do
		pcall(function()
			inst:Destroy()
		end)
	end

	-- Move parts into wrapper (if clone is Folder/Tool/Model/BasePart)
	clone.Parent = wrapper

	local allParts = {}
	for _, desc in ipairs(wrapper:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			pcall(function()
				desc.CanQuery = false
				desc.CanTouch = false
				desc.LocalTransparencyModifier = 0
			end)
			table.insert(allParts, desc)
		end
	end

	local center, size, visibleCount = collectBoundingBox(wrapper)
	if visibleCount == 0 or size.Magnitude < 0.05 then
		pcall(function()
			wrapper:Destroy()
		end)
		self:_showFallback(weaponName, skinName, wrapDef)
		return
	end

	-- Center all parts cleanly around origin (0, 0, 0)
	local offset = -center
	for _, part in ipairs(allParts) do
		part.CFrame = part.CFrame + offset
	end

	-- Orient long axis horizontally along X for a clean side-profile showcase
	if size.Z > size.X and size.Z > size.Y then
		local rotY90 = CFrame.Angles(0, math.rad(90), 0)
		for _, part in ipairs(allParts) do
			part.CFrame = rotY90 * part.CFrame
		end
		size = Vector3.new(size.Z, size.Y, size.X)
	end

	wrapper.Parent = self._worldModel
	self._modelWrapper = wrapper

	-- Apply skin + wrap (+ optional charm) visuals using Applier's preview helper
	local affectedParts = nil
	if type(self._applyVisuals) == "function" then
		local ok, parts = pcall(self._applyVisuals, wrapper, skinDef, wrapDef, opts)
		if ok and type(parts) == "table" then
			affectedParts = parts
		end
	end

	self._animatedParts = affectedParts or {}

	-- Frame camera tightly to bounding box
	local radius = math.max(size.Magnitude * 0.5, 0.4)
	local halfFov = math.rad(self._camera.FieldOfView * 0.5)
	self._baseDistance = (radius / math.sin(halfFov)) * 1.12
	self._has3DModel = true
	self._viewport.Visible = true
	self._fallback.Visible = false
	self._modeBadge.Text = "LIVE 3D PREVIEW"
	self._hintLabel.Text = "Drag to orbit • Scroll zoom"

	self:_updateCamera()
end

function Preview:SetTheme(theme)
	if self._destroyed or type(theme) ~= "table" then
		return
	end
	if self._stroke and typeof(theme.primary) == "Color3" then
		self._stroke.Color = theme.primary
	end
	if self._bgGrad and typeof(theme.primary) == "Color3" and typeof(theme.background) == "Color3" then
		local bg = theme.background
		local tint = bg:Lerp(theme.primary, 0.14)
		local sec = typeof(theme.secondary) == "Color3" and bg:Lerp(theme.secondary, 0.1) or bg
		self._bgGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, tint),
			ColorSequenceKeypoint.new(0.55, bg),
			ColorSequenceKeypoint.new(1, sec),
		})
	end
end

function Preview:Destroy()
	self._destroyed = true
	for _, conn in ipairs(self._connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(self._connections)
	self:_clearModel()
	if self._rootFrame then
		pcall(function()
			self._rootFrame:Destroy()
		end)
		self._rootFrame = nil
	end
end

return Preview
