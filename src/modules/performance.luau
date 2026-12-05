-- Rush Client Modules: Performance & QoL Studio
-- Strictly client-side FPS optimization, FPS capper, ambient telemetry HUD,
-- subtle UI audio cues, and one-click visual restoration.

local requireModule = _G.__RUSH_REQUIRE
local Util = requireModule("modules/util")

local Performance = {}

local Workspace = Util.GetService("Workspace")
local Lighting = Util.GetService("Lighting")
local RunService = Util.GetService("RunService")
local Players = Util.GetService("Players")
local Stats = Util.GetService("Stats")
local SoundService = Util.GetService("SoundService")

local maid = Util.NewMaid()
local mounted = false
local windowRef = nil
local restoreAllCallback = nil
local isApplyingProgrammatically = false
local sessionStartTime = os.clock()

-- Detect executor setfpscap safely
local function getSetFpsCapFn()
	if type(setfpscap) == "function" then
		return setfpscap
	end
	if type(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok and type(env) == "table" and type(env.setfpscap) == "function" then
			return env.setfpscap
		end
	end
	return nil
end

-- Cached original states for 100% clean Low-GFX restoration
local lowGfxCache = {
	globalShadowsCaptured = false,
	globalShadowsOriginal = true,
	waterCaptured = false,
	waterOriginal = {},
	parts = {}, -- [BasePart] = { Material = ..., CastShadow = ... }
	effects = {}, -- [Instance] = originalEnabled
	postEffects = {}, -- [Instance] = originalEnabled
}
local lowGfxGeneration = 0

-- Ambient HUD UI references
local hudGui = nil
local hudCard = nil
local hudStroke = nil
local hudAccentBar = nil
local hudFpsValue = nil
local hudPingValue = nil
local hudSpeedValue = nil
local hudUptimeValue = nil
local hudSparkBars = {}
local hudSparkHistory = {}
local SPARK_BAR_COUNT = 22

-- Sound pool (cleanly destroyed on Cleanup)
local soundFolder = nil
local SOUND_IDS = {
	click = "rbxassetid://6895079853",
	toggle_on = "rbxassetid://6895079853",
	toggle_off = "rbxassetid://6895079853",
	preset = "rbxassetid://6895079853",
	notify = "rbxassetid://6895079853",
}
local SOUND_PITCHES = {
	click = 1.0,
	toggle_on = 1.18,
	toggle_off = 0.86,
	preset = 1.08,
	notify = 1.25,
}

local CORNER_OPTIONS = {
	"Bottom Left",
	"Bottom Right",
	"Top Left",
	"Top Right",
}

local state = {
	LowGfxEnabled = false,
	DisableShadows = true,
	DisableParticles = true,
	SimplifyMaterials = true,
	CalmWater = true,
	DisableExtraPostFx = true,
	FpsCapEnabled = false,
	FpsCap = 144,
	AmbientHudEnabled = false,
	AmbientHudCorner = "Bottom Left",
	UiSoundsEnabled = true,
	UiSoundVolume = 0.3,
}

local controls = {}

-- Subtle UI audio cue player
local function playUiCue(kind)
	if not state.UiSoundsEnabled then
		return
	end
	-- Prefer window:PlaySound if UI Core owns it, or supplement with gentle pitched SoundService cue
	if windowRef and type(windowRef.PlaySound) == "function" and (kind == "click" or kind == "notify") then
		pcall(windowRef.PlaySound, windowRef, kind)
		return
	end
	if not SoundService then
		return
	end
	pcall(function()
		if not soundFolder or not soundFolder.Parent then
			soundFolder = Instance.new("Folder")
			soundFolder.Name = "RushAudioCues"
			soundFolder:SetAttribute("RushOwned", true)
			soundFolder.Parent = SoundService
			maid:Add(soundFolder, "AudioFolder")
		end
		local s = Instance.new("Sound")
		s.SoundId = SOUND_IDS[kind] or SOUND_IDS.click
		s.Volume = Util.Clamp(state.UiSoundVolume, 0, 1) * 0.45
		s.PlaybackSpeed = SOUND_PITCHES[kind] or 1.0
		s.PlayOnRemove = false
		s.Parent = soundFolder
		s:Play()
		task.delay(0.8, function()
			if s and s.Parent then
				pcall(function()
					s:Destroy()
				end)
			end
		end)
	end)
end

-- Check if an instance belongs to characters, viewmodel, weapon displays, or Rush-owned visuals
local function shouldSkipPerformanceTouch(inst)
	if not inst then
		return true
	end
	if Util.IsRushOwned(inst) then
		return true
	end
	local cam = Workspace and Workspace.CurrentCamera
	if cam and inst:IsDescendantOf(cam) then
		return true
	end
	if Workspace then
		local weaponDisplay = Workspace:FindFirstChild("WeaponDisplay")
		if weaponDisplay and (inst == weaponDisplay or inst:IsDescendantOf(weaponDisplay)) then
			return true
		end
		local thirdPersonRigs = Workspace:FindFirstChild("ThirdPersonRigs")
		if thirdPersonRigs and (inst == thirdPersonRigs or inst:IsDescendantOf(thirdPersonRigs)) then
			return true
		end
	end
	-- Skip any character model containing a Humanoid (keeps all avatars & local skins sharp)
	local node = inst
	while node and node ~= Workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			return true
		end
		node = node.Parent
	end
	return false
end

local function isParticleLike(inst)
	return inst:IsA("ParticleEmitter")
		or inst:IsA("Trail")
		or inst:IsA("Beam")
		or inst:IsA("Fire")
		or inst:IsA("Smoke")
		or inst:IsA("Sparkles")
end

local function restoreLowGfxSync()
	lowGfxGeneration += 1
	maid:Remove("LowGfxDescendantAdded")

	if lowGfxCache.globalShadowsCaptured and Lighting then
		Util.SafeSet(Lighting, "GlobalShadows", lowGfxCache.globalShadowsOriginal)
		lowGfxCache.globalShadowsCaptured = false
	end

	if lowGfxCache.waterCaptured and Workspace then
		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			for prop, origVal in pairs(lowGfxCache.waterOriginal) do
				Util.SafeSet(terrain, prop, origVal)
			end
		end
		lowGfxCache.waterCaptured = false
		lowGfxCache.waterOriginal = {}
	end

	for inst, saved in pairs(lowGfxCache.parts) do
		if inst and inst.Parent then
			if saved.Material ~= nil then
				Util.SafeSet(inst, "Material", saved.Material)
			end
			if saved.CastShadow ~= nil then
				Util.SafeSet(inst, "CastShadow", saved.CastShadow)
			end
		end
		lowGfxCache.parts[inst] = nil
	end

	for inst, origEnabled in pairs(lowGfxCache.effects) do
		if inst and inst.Parent then
			Util.SafeSet(inst, "Enabled", origEnabled)
		end
		lowGfxCache.effects[inst] = nil
	end

	for inst, origEnabled in pairs(lowGfxCache.postEffects) do
		if inst and inst.Parent then
			Util.SafeSet(inst, "Enabled", origEnabled)
		end
		lowGfxCache.postEffects[inst] = nil
	end
end

local function processSingleDescendant(inst)
	if not state.LowGfxEnabled or shouldSkipPerformanceTouch(inst) then
		return
	end
	if state.DisableParticles and isParticleLike(inst) then
		if lowGfxCache.effects[inst] == nil then
			local ok, en = Util.SafeGet(inst, "Enabled")
			if ok then
				lowGfxCache.effects[inst] = en
			end
		end
		Util.SafeSet(inst, "Enabled", false)
	elseif state.SimplifyMaterials and inst:IsA("BasePart") and not inst:IsA("Terrain") then
		if lowGfxCache.parts[inst] == nil then
			local okM, mat = Util.SafeGet(inst, "Material")
			local okC, cast = Util.SafeGet(inst, "CastShadow")
			lowGfxCache.parts[inst] = {
				Material = okM and mat or nil,
				CastShadow = okC and cast or nil,
			}
		end
		Util.SafeSet(inst, "Material", Enum.Material.SmoothPlastic)
		if state.DisableShadows then
			Util.SafeSet(inst, "CastShadow", false)
		end
	end
end

local function applyLowGfxState()
	-- Restore cleanly first so toggled sub-options immediately take effect without stale overrides
	restoreLowGfxSync()

	if not state.LowGfxEnabled then
		if windowRef and type(windowRef.SetModuleActive) == "function" then
			pcall(windowRef.SetModuleActive, windowRef, "FPS Booster", false)
		end
		return
	end

	local myGen = lowGfxGeneration

	-- GlobalShadows
	if state.DisableShadows and Lighting then
		local ok, orig = Util.SafeGet(Lighting, "GlobalShadows")
		if ok then
			lowGfxCache.globalShadowsCaptured = true
			lowGfxCache.globalShadowsOriginal = orig
			Util.SafeSet(Lighting, "GlobalShadows", false)
		end
	end

	-- Extra Post-FX (SunRays / non-scope DepthOfField only — never touches ScopeDOF, __RecoverStreak_Blur, UI Blur, or Atmosphere FX)
	if state.DisableExtraPostFx and Lighting then
		for _, child in ipairs(Lighting:GetChildren()) do
			local cname = child.Name
			local isProtected = Util.IsRushOwned(child)
				or cname == "ScopeDOF"
				or cname == "__RecoverStreak_Blur"
				or cname == "__Menu_Shade"
				or (type(cname) == "string" and string.sub(cname, 1, 2) == "__")
			if not isProtected and (child:IsA("SunRaysEffect") or child:IsA("DepthOfFieldEffect")) then
				local ok, orig = Util.SafeGet(child, "Enabled")
				if ok then
					lowGfxCache.postEffects[child] = orig
					Util.SafeSet(child, "Enabled", false)
				end
			end
		end
	end

	-- Terrain Water calming
	if state.CalmWater and Workspace then
		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			local props = { "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance" }
			local captured = {}
			for _, prop in ipairs(props) do
				local ok, val = Util.SafeGet(terrain, prop)
				if ok then
					captured[prop] = val
					Util.SafeSet(terrain, prop, 0)
				end
			end
			lowGfxCache.waterOriginal = captured
			lowGfxCache.waterCaptured = true
		end
	end

	-- Scan Workspace descendants gracefully in chunks so huge maps never hitch
	if Workspace and (state.DisableParticles or state.SimplifyMaterials) then
		task.spawn(function()
			local descendants = Workspace:GetDescendants()
			for i = 1, #descendants do
				if myGen ~= lowGfxGeneration or not state.LowGfxEnabled then
					return
				end
				processSingleDescendant(descendants[i])
				if i % 1200 == 0 then
					task.wait()
				end
			end
		end)

		maid:Add(Workspace.DescendantAdded:Connect(function(inst)
			if myGen ~= lowGfxGeneration or not state.LowGfxEnabled then
				return
			end
			processSingleDescendant(inst)
		end), "LowGfxDescendantAdded")
	end

	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "FPS Booster", true, "Low-GFX")
	end
end

local function applyFpsCapState()
	local fn = getSetFpsCapFn()
	if not fn then
		if windowRef and type(windowRef.SetModuleActive) == "function" then
			pcall(windowRef.SetModuleActive, windowRef, "FPS Cap", false)
		end
		return
	end
	if state.FpsCapEnabled then
		local cap = math.floor(Util.Clamp(state.FpsCap, 0, 360) + 0.5)
		pcall(fn, cap)
		if windowRef and type(windowRef.SetModuleActive) == "function" then
			local label = cap == 0 and "Uncapped" or (tostring(cap) .. " FPS")
			pcall(windowRef.SetModuleActive, windowRef, "FPS Cap", true, label)
		end
	else
		if windowRef and type(windowRef.SetModuleActive) == "function" then
			pcall(windowRef.SetModuleActive, windowRef, "FPS Cap", false)
		end
	end
end

-- Ambient HUD Stats Overlay
local function applyHudTheme(theme)
	if not hudCard or not hudCard.Parent then
		return
	end
	local bg = (theme and theme.card) or Color3.fromRGB(16, 18, 28)
	local border = (theme and theme.border) or Color3.fromRGB(64, 72, 102)
	local accent = (theme and theme.primary) or Color3.fromRGB(139, 92, 246)
	local text = (theme and theme.text) or Color3.fromRGB(240, 244, 255)
	local cornerR = (theme and theme.cornerRadius) or 10

	hudCard.BackgroundColor3 = bg
	if hudStroke then
		hudStroke.Color = border
	end
	if hudAccentBar then
		hudAccentBar.BackgroundColor3 = accent
	end
	if hudSpeedValue then
		hudSpeedValue.TextColor3 = text
	end
	if hudUptimeValue then
		hudUptimeValue.TextColor3 = text
	end
	local corner = hudCard:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(0, math.clamp(cornerR, 6, 14))
	end
end

local function positionHudCard()
	if not hudCard or not hudCard.Parent then
		return
	end
	local c = state.AmbientHudCorner
	if c == "Bottom Right" then
		hudCard.AnchorPoint = Vector2.new(1, 1)
		hudCard.Position = UDim2.new(1, -18, 1, -18)
	elseif c == "Top Left" then
		hudCard.AnchorPoint = Vector2.new(0, 0)
		hudCard.Position = UDim2.new(0, 18, 0, 56)
	elseif c == "Top Right" then
		hudCard.AnchorPoint = Vector2.new(1, 0)
		hudCard.Position = UDim2.new(1, -18, 0, 56)
	else
		-- Bottom Left (default)
		hudCard.AnchorPoint = Vector2.new(0, 1)
		hudCard.Position = UDim2.new(0, 18, 1, -18)
	end
end

local function createStatCell(parent, layoutOrder, titleText)
	local cell = Instance.new("Frame")
	cell.Name = titleText .. "Cell"
	cell.LayoutOrder = layoutOrder
	cell.Size = UDim2.new(0, 62, 1, 0)
	cell.BackgroundTransparency = 1
	cell.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Caption"
	lbl.Position = UDim2.fromOffset(0, 2)
	lbl.Size = UDim2.new(1, 0, 0, 12)
	lbl.BackgroundTransparency = 1
	lbl.Text = titleText
	lbl.TextColor3 = Color3.fromRGB(134, 146, 178)
	lbl.TextSize = 9
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	Util.ApplyFont(lbl, Enum.Font.GothamBold)
	lbl.Parent = cell

	local val = Instance.new("TextLabel")
	val.Name = "Value"
	val.Position = UDim2.fromOffset(0, 14)
	val.Size = UDim2.new(1, 0, 0, 18)
	val.BackgroundTransparency = 1
	val.Text = "--"
	val.TextColor3 = Color3.fromRGB(240, 244, 255)
	val.TextSize = 13
	val.TextXAlignment = Enum.TextXAlignment.Left
	Util.ApplyFont(val, Enum.Font.RobotoMono)
	val.Parent = cell

	return val
end

local function ensureAmbientHud()
	if hudGui and hudGui.Parent then
		return hudGui
	end
	local guiParent = Util.GetGuiParent()
	if not guiParent then
		return nil
	end

	local sg = Instance.new("ScreenGui")
	sg.Name = "RushAmbientStatsHUD"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 55
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function()
		sg:SetAttribute("RushOwned", true)
	end)
	sg.Parent = guiParent
	hudGui = sg
	maid:Add(sg, "AmbientHudGui")

	local card = Instance.new("Frame")
	card.Name = "StatsCard"
	card.Size = UDim2.fromOffset(338, 52)
	card.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = sg
	hudCard = card

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(72, 80, 112)
	stroke.Transparency = 0.55
	stroke.Thickness = 1
	stroke.Parent = card
	hudStroke = stroke

	local accentBar = Instance.new("Frame")
	accentBar.Name = "AccentBar"
	accentBar.Position = UDim2.fromOffset(0, 8)
	accentBar.Size = UDim2.new(0, 3, 1, -16)
	accentBar.BackgroundColor3 = Color3.fromRGB(139, 92, 246)
	accentBar.BorderSizePixel = 0
	accentBar.Parent = card
	hudAccentBar = accentBar

	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = accentBar

	-- Mini FPS Sparkline container on the left
	local sparkBox = Instance.new("Frame")
	sparkBox.Name = "Sparkline"
	sparkBox.Position = UDim2.fromOffset(12, 10)
	sparkBox.Size = UDim2.fromOffset(66, 32)
	sparkBox.BackgroundColor3 = Color3.fromRGB(10, 12, 20)
	sparkBox.BackgroundTransparency = 0.35
	sparkBox.BorderSizePixel = 0
	sparkBox.ClipsDescendants = true
	sparkBox.Parent = card

	local sparkCorner = Instance.new("UICorner")
	sparkCorner.CornerRadius = UDim.new(0, 6)
	sparkCorner.Parent = sparkBox

	hudSparkBars = {}
	hudSparkHistory = {}
	for i = 1, SPARK_BAR_COUNT do
		hudSparkHistory[i] = 60
		local bar = Instance.new("Frame")
		bar.Name = "Bar" .. i
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.new(0, (i - 1) * 3 + 1, 1, -2)
		bar.Size = UDim2.fromOffset(2, 14)
		bar.BackgroundColor3 = Color3.fromRGB(52, 211, 153)
		bar.BorderSizePixel = 0
		bar.Parent = sparkBox
		hudSparkBars[i] = bar
	end

	-- Metrics row
	local row = Instance.new("Frame")
	row.Name = "Metrics"
	row.Position = UDim2.fromOffset(86, 8)
	row.Size = UDim2.new(1, -94, 1, -16)
	row.BackgroundTransparency = 1
	row.Parent = card

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 2)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	hudFpsValue = createStatCell(row, 1, "FPS")
	hudPingValue = createStatCell(row, 2, "PING")
	hudSpeedValue = createStatCell(row, 3, "SPEED")
	hudUptimeValue = createStatCell(row, 4, "UPTIME")

	positionHudCard()
	if windowRef and type(windowRef.GetTheme) == "function" then
		local ok, theme = pcall(windowRef.GetTheme, windowRef)
		if ok and theme then
			applyHudTheme(theme)
		end
	end

	return sg
end

local function readClientPingMs()
	if Stats then
		local ok, val = pcall(function()
			local net = Stats:FindFirstChild("Network")
			local items = net and net:FindFirstChild("ServerStatsItem")
			local dataPing = items and items:FindFirstChild("Data Ping")
			if dataPing then
				return dataPing:GetValue()
			end
			return nil
		end)
		if ok and type(val) == "number" then
			return math.max(0, math.floor(val + 0.5))
		end
	end
	local lp = Players and Players.LocalPlayer
	if lp then
		local ok, p = pcall(function()
			return lp:GetNetworkPing() * 1000
		end)
		if ok and type(p) == "number" then
			return math.max(0, math.floor(p + 0.5))
		end
	end
	return 0
end

local function readLocalHorizontalSpeed()
	local lp = Players and Players.LocalPlayer
	local char = lp and lp.Character
	if not char then
		return 0
	end
	local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
	if not root or not root:IsA("BasePart") then
		return 0
	end
	local ok, vel = Util.SafeGet(root, "AssemblyLinearVelocity")
	if ok and typeof(vel) == "Vector3" then
		return math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
	end
	return 0
end

local function formatUptime(sec)
	sec = math.max(0, math.floor(sec))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%02d:%02d", m, s)
end

local function fpsToHealthColor(fps)
	if fps >= 90 then
		return Color3.fromRGB(52, 211, 153) -- Emerald
	elseif fps >= 55 then
		return Color3.fromRGB(96, 165, 250) -- Cool blue
	elseif fps >= 35 then
		return Color3.fromRGB(251, 191, 36) -- Amber
	else
		return Color3.fromRGB(248, 113, 113) -- Rose red
	end
end

local function applyAmbientHudState()
	if state.AmbientHudEnabled then
		local sg = ensureAmbientHud()
		if sg then
			sg.Enabled = true
			positionHudCard()
		end
		if RunService and not maid._keyed.AmbientHudLoop then
			local frameCount = 0
			local accumTime = 0
			local smoothFps = 60
			maid:Add(RunService.RenderStepped:Connect(function(dt)
				frameCount += 1
				accumTime += dt
				if accumTime < 0.2 then
					return
				end
				local instantFps = frameCount / math.max(accumTime, 0.001)
				smoothFps = Util.Lerp(smoothFps, instantFps, 0.45)
				frameCount = 0
				accumTime = 0

				local fpsRounded = math.floor(smoothFps + 0.5)
				local pingMs = readClientPingMs()
				local speedVal = readLocalHorizontalSpeed()
				local uptime = os.clock() - sessionStartTime

				if hudFpsValue and hudFpsValue.Parent then
					hudFpsValue.Text = tostring(fpsRounded)
					hudFpsValue.TextColor3 = fpsToHealthColor(fpsRounded)
				end
				if hudPingValue and hudPingValue.Parent then
					hudPingValue.Text = tostring(pingMs) .. "ms"
					if pingMs <= 75 then
						hudPingValue.TextColor3 = Color3.fromRGB(52, 211, 153)
					elseif pingMs <= 140 then
						hudPingValue.TextColor3 = Color3.fromRGB(251, 191, 36)
					else
						hudPingValue.TextColor3 = Color3.fromRGB(248, 113, 113)
					end
				end
				if hudSpeedValue and hudSpeedValue.Parent then
					hudSpeedValue.Text = string.format("%.1f", speedVal)
				end
				if hudUptimeValue and hudUptimeValue.Parent then
					hudUptimeValue.Text = formatUptime(uptime)
				end

				-- Shift sparkline history and update vertical bars
				table.remove(hudSparkHistory, 1)
				table.insert(hudSparkHistory, fpsRounded)
				local maxScale = 144
				for i = 1, SPARK_BAR_COUNT do
					if hudSparkHistory[i] > maxScale then
						maxScale = hudSparkHistory[i]
					end
				end
				for i = 1, SPARK_BAR_COUNT do
					local bar = hudSparkBars[i]
					if bar and bar.Parent then
						local sample = hudSparkHistory[i]
						local h = math.clamp(math.floor((sample / maxScale) * 26 + 0.5), 3, 28)
						bar.Size = UDim2.fromOffset(2, h)
						bar.BackgroundColor3 = fpsToHealthColor(sample)
					end
				end
			end), "AmbientHudLoop")
		end
	else
		maid:Remove("AmbientHudLoop")
		if hudGui then
			hudGui.Enabled = false
		end
	end

	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "Ambient Stats", state.AmbientHudEnabled, state.AmbientHudCorner)
	end
end

local function applySoundsState()
	if windowRef and type(windowRef.SetSoundsEnabled) == "function" then
		pcall(windowRef.SetSoundsEnabled, windowRef, state.UiSoundsEnabled)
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
	setCtrl("LowGfxEnabled", state.LowGfxEnabled)
	setCtrl("DisableShadows", state.DisableShadows)
	setCtrl("DisableParticles", state.DisableParticles)
	setCtrl("SimplifyMaterials", state.SimplifyMaterials)
	setCtrl("CalmWater", state.CalmWater)
	setCtrl("DisableExtraPostFx", state.DisableExtraPostFx)
	setCtrl("FpsCapEnabled", state.FpsCapEnabled)
	setCtrl("FpsCap", state.FpsCap)
	setCtrl("AmbientHudEnabled", state.AmbientHudEnabled)
	setCtrl("AmbientHudCorner", state.AmbientHudCorner)
	setCtrl("UiSoundsEnabled", state.UiSoundsEnabled)
	setCtrl("UiSoundVolume", state.UiSoundVolume)
	isApplyingProgrammatically = false
end

function Performance.ResetToDefault(silent)
	state.LowGfxEnabled = false
	state.AmbientHudEnabled = false
	state.FpsCapEnabled = false
	applyLowGfxState()
	applyAmbientHudState()
	applyFpsCapState()
	syncControlsFromState()
	if not silent then
		Util.PlaySound("toggle_off")
	end
end

function Performance.ExportConfig()
	return {
		LowGfxEnabled = state.LowGfxEnabled,
		DisableShadows = state.DisableShadows,
		DisableParticles = state.DisableParticles,
		SimplifyMaterials = state.SimplifyMaterials,
		CalmWater = state.CalmWater,
		DisableExtraPostFx = state.DisableExtraPostFx,
		FpsCapEnabled = state.FpsCapEnabled,
		FpsCap = state.FpsCap,
		AmbientHudEnabled = state.AmbientHudEnabled,
		AmbientHudCorner = state.AmbientHudCorner,
		UiSoundsEnabled = state.UiSoundsEnabled,
		UiSoundVolume = state.UiSoundVolume,
	}
end

function Performance.ImportConfig(data)
	if type(data) ~= "table" then
		return
	end
	if type(data.LowGfxEnabled) == "boolean" then state.LowGfxEnabled = data.LowGfxEnabled end
	if type(data.DisableShadows) == "boolean" then state.DisableShadows = data.DisableShadows end
	if type(data.DisableParticles) == "boolean" then state.DisableParticles = data.DisableParticles end
	if type(data.SimplifyMaterials) == "boolean" then state.SimplifyMaterials = data.SimplifyMaterials end
	if type(data.CalmWater) == "boolean" then state.CalmWater = data.CalmWater end
	if type(data.DisableExtraPostFx) == "boolean" then state.DisableExtraPostFx = data.DisableExtraPostFx end
	if type(data.FpsCapEnabled) == "boolean" then state.FpsCapEnabled = data.FpsCapEnabled end
	if type(data.FpsCap) == "number" then state.FpsCap = Util.Clamp(data.FpsCap, 0, 360) end
	if type(data.AmbientHudEnabled) == "boolean" then state.AmbientHudEnabled = data.AmbientHudEnabled end
	if type(data.AmbientHudCorner) == "string" then state.AmbientHudCorner = data.AmbientHudCorner end
	if type(data.UiSoundsEnabled) == "boolean" then state.UiSoundsEnabled = data.UiSoundsEnabled end
	if type(data.UiSoundVolume) == "number" then state.UiSoundVolume = Util.Clamp(data.UiSoundVolume, 0, 1) end

	syncControlsFromState()
	applyLowGfxState()
	applyFpsCapState()
	applyAmbientHudState()
	applySoundsState()
end

function Performance.PlaySound(kind)
	playUiCue(kind)
end

function Performance.Mount(window, tab, context)
	if mounted then
		return
	end
	mounted = true
	windowRef = window
	sessionStartTime = os.clock()
	restoreAllCallback = context and context.restoreAllVisuals or nil

	-- Hook shared Util.PlaySound
	Util.PlaySound = playUiCue

	if window and type(window.OnThemeChanged) == "function" then
		local ok, unsub = pcall(window.OnThemeChanged, window, function(theme)
			applyHudTheme(theme)
		end)
		if ok and type(unsub) == "function" then
			maid:Add(unsub, "ThemeUnsub")
		end
	end

	-- Left Column: FPS Booster & FPS Cap
	local boostSec = tab:AddSection({
		title = "FPS Booster / Low-GFX",
		description = "Reversible world graphics simplification (preserves your skins & viewmodel)",
		side = "left",
	})

	controls.LowGfxEnabled = boostSec:AddToggle({
		id = "perf_lowgfx",
		title = "Enable Low-GFX Mode",
		description = "Applies selected optimizations below and caches originals for full restore",
		default = state.LowGfxEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.LowGfxEnabled = val
			playUiCue(val and "toggle_on" or "toggle_off")
			applyLowGfxState()
		end,
	})

	controls.DisableShadows = boostSec:AddToggle({
		id = "perf_shadows",
		title = "Disable Global Shadows",
		description = "Turns off Lighting.GlobalShadows & world part CastShadow",
		default = state.DisableShadows,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.DisableShadows = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if state.LowGfxEnabled then applyLowGfxState() end
		end,
	})

	controls.DisableParticles = boostSec:AddToggle({
		id = "perf_particles",
		title = "Disable World Particles & Trails",
		description = "Temporarily hides ParticleEmitters, Trails, Beams, Fire & Smoke",
		default = state.DisableParticles,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.DisableParticles = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if state.LowGfxEnabled then applyLowGfxState() end
		end,
	})

	controls.SimplifyMaterials = boostSec:AddToggle({
		id = "perf_materials",
		title = "Simplify World Materials",
		description = "Switches map BaseParts to SmoothPlastic (skips your character & weapon)",
		default = state.SimplifyMaterials,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.SimplifyMaterials = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if state.LowGfxEnabled then applyLowGfxState() end
		end,
	})

	controls.CalmWater = boostSec:AddToggle({
		id = "perf_water",
		title = "Calm Terrain Water",
		description = "Zeroes WaterWaveSize, WaveSpeed & WaterReflectance",
		default = state.CalmWater,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.CalmWater = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if state.LowGfxEnabled then applyLowGfxState() end
		end,
	})

	controls.DisableExtraPostFx = boostSec:AddToggle({
		id = "perf_postfx",
		title = "Disable SunRays & DepthOfField",
		description = "Disables heavy game post-effects while keeping Atmosphere Studio intact",
		default = state.DisableExtraPostFx,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.DisableExtraPostFx = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if state.LowGfxEnabled then applyLowGfxState() end
		end,
	})

	local capSec = tab:AddSection({
		title = "Frame Rate Limiter",
		description = "Optional client FPS target using executor setfpscap",
		side = "left",
	})

	local hasFpsCap = getSetFpsCapFn() ~= nil
	capSec:AddLabel({
		text = hasFpsCap and "setfpscap detected and ready on this executor." or "setfpscap is unavailable on this executor (controls safely disabled).",
		kind = hasFpsCap and "success" or "warning",
		badge = hasFpsCap and "SUPPORTED" or "UNAVAILABLE",
	})

	controls.FpsCapEnabled = capSec:AddToggle({
		id = "perf_fpscap_enabled",
		title = "Enable Custom FPS Cap",
		description = "Applies your target frame rate (set to 0 for uncapped)",
		default = state.FpsCapEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.FpsCapEnabled = val
			playUiCue(val and "toggle_on" or "toggle_off")
			if val and not getSetFpsCapFn() then
				if windowRef and type(windowRef.Notify) == "function" then
					pcall(windowRef.Notify, windowRef, {
						title = "FPS Cap Unavailable",
						message = "Your executor does not expose setfpscap().",
						kind = "warning",
						duration = 3,
					})
				end
				return
			end
			applyFpsCapState()
		end,
	})

	controls.FpsCap = capSec:AddSlider({
		id = "perf_fpscap_val",
		title = "Target FPS Cap",
		description = "0 = Unlimited, or pick a smooth refresh-aligned cap",
		min = 0,
		max = 360,
		step = 5,
		suffix = " FPS",
		default = state.FpsCap,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.FpsCap = val
			if state.FpsCapEnabled then
				applyFpsCapState()
			end
		end,
	})

	-- Right Column: Ambient Telemetry HUD, UI Audio Cues & Master Restore
	local hudSec = tab:AddSection({
		title = "Ambient Telemetry HUD",
		description = "Compact corner overlay with live FPS sparkline, ping, speed & uptime",
		side = "right",
	})

	controls.AmbientHudEnabled = hudSec:AddToggle({
		id = "perf_hud_enabled",
		title = "Show Ambient Stats HUD",
		description = "Lightweight client-side telemetry card pinned to a screen corner",
		default = state.AmbientHudEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.AmbientHudEnabled = val
			playUiCue(val and "toggle_on" or "toggle_off")
			applyAmbientHudState()
		end,
	})

	controls.AmbientHudCorner = hudSec:AddDropdown({
		id = "perf_hud_corner",
		title = "HUD Corner Position",
		options = CORNER_OPTIONS,
		default = state.AmbientHudCorner,
		searchable = false,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.AmbientHudCorner = val
			playUiCue("click")
			positionHudCard()
			applyAmbientHudState()
		end,
	})

	local qolSec = tab:AddSection({
		title = "Audio Feedback & Recovery",
		description = "Subtle UI click cues and instant visual reset",
		side = "right",
	})

	controls.UiSoundsEnabled = qolSec:AddToggle({
		id = "perf_sounds",
		title = "UI Click & Notification Audio",
		description = "Play subtle acoustic cues on clicks, toggles and alerts",
		default = state.UiSoundsEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.UiSoundsEnabled = val
			applySoundsState()
			if val then
				playUiCue("toggle_on")
			end
		end,
	})

	controls.UiSoundVolume = qolSec:AddSlider({
		id = "perf_sound_vol",
		title = "Cue Volume",
		min = 0.05,
		max = 1.0,
		step = 0.05,
		suffix = "",
		default = state.UiSoundVolume,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.UiSoundVolume = val
		end,
	})

	qolSec:AddDivider()

	qolSec:AddButton({
		title = "Restore All Visuals",
		description = "Cleanly revert Lighting, Skybox, Crosshair, Camera/Viewmodel & Low-GFX",
		variant = "danger",
		callback = function()
			if type(restoreAllCallback) == "function" then
				restoreAllCallback()
			else
				Performance.ResetToDefault(false)
			end
			playUiCue("notify")
			if windowRef and type(windowRef.Notify) == "function" then
				pcall(windowRef.Notify, windowRef, {
					title = "All Visuals Restored",
					message = "Lighting, Camera, Crosshair, Viewmodel & Low-GFX reverted cleanly.",
					kind = "success",
					duration = 3,
				})
			end
		end,
	})

	applySoundsState()

	if window and type(window.RegisterConfigKey) == "function" then
		pcall(window.RegisterConfigKey, window, "modules_performance", Performance.ExportConfig, Performance.ImportConfig)
	end
end

function Performance.Cleanup()
	state.LowGfxEnabled = false
	state.AmbientHudEnabled = false
	restoreLowGfxSync()
	maid:Clean()
	hudGui = nil
	hudCard = nil
	hudStroke = nil
	hudAccentBar = nil
	hudFpsValue = nil
	hudPingValue = nil
	hudSpeedValue = nil
	hudUptimeValue = nil
	hudSparkBars = {}
	soundFolder = nil
	Util.PlaySound = function(_kind) end
	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "FPS Booster", false)
		pcall(windowRef.SetModuleActive, windowRef, "FPS Cap", false)
		pcall(windowRef.SetModuleActive, windowRef, "Ambient Stats", false)
	end
	mounted = false
	windowRef = nil
	controls = {}
end

return Performance
