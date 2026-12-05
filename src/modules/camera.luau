-- Rush Client Modules: Camera & Viewmodel Aesthetics
-- Strictly client-side Custom FOV, Smooth Cinematic Zoom, and Local Viewmodel
-- Arm/Glove visual customization tailored cleanly for RUSH (zero conflict with weapon skins/wraps).

local requireModule = _G.__RUSH_REQUIRE
local Util = requireModule("modules/util")

local CameraModule = {}

local Workspace = Util.GetService("Workspace")
local ReplicatedStorage = Util.GetService("ReplicatedStorage")
local RunService = Util.GetService("RunService")
local Players = Util.GetService("Players")

local maid = Util.NewMaid()
local mounted = false
local windowRef = nil
local sharedContext = nil
local isApplyingProgrammatically = false

-- Optional RUSH game module bindings (resolved safely via pcall for universal compatibility)
local GunModule = nil
local ViewmodelController = nil
local ViewmodelRebuiltBindable = nil
local gameModulesResolved = false

local function resolveGameModules()
	if gameModulesResolved then
		return
	end
	gameModulesResolved = true
	if not ReplicatedStorage then
		return
	end
	pcall(function()
		local modulesFolder = ReplicatedStorage:FindFirstChild("Modules")
		if modulesFolder then
			local weaponsFolder = modulesFolder:FindFirstChild("Weapons")
			local gunModInst = weaponsFolder and weaponsFolder:FindFirstChild("GunModule")
			if gunModInst and gunModInst:IsA("ModuleScript") then
				local ok, mod = Util.SafeGameRequire(gunModInst)
				if ok and type(mod) == "table" then
					GunModule = mod
				end
			end

			local vmFolder = modulesFolder:FindFirstChild("Viewmodel")
			local vmCtrlInst = vmFolder and vmFolder:FindFirstChild("ViewmodelController")
			if vmCtrlInst and vmCtrlInst:IsA("ModuleScript") then
				local ok, mod = Util.SafeGameRequire(vmCtrlInst)
				if ok and type(mod) == "table" then
					ViewmodelController = mod
				end
			end
		end

		local bindables = ReplicatedStorage:FindFirstChild("Bindables")
		local rebuilt = bindables and bindables:FindFirstChild("ViewmodelRebuilt")
		if rebuilt and rebuilt:IsA("BindableEvent") then
			ViewmodelRebuiltBindable = rebuilt
		end
	end)
end

-- Camera FOV state & snapshot
local originalCameraFov = nil
local originalGunUserFov = nil
local capturedGunUserFov = false
local currentCamera = nil
local isZoomHeld = false
local zoomAlpha = 0
local isFovGuardBound = false

-- Viewmodel arm styling snapshots:
-- [BasePart] = { Material, MaterialVariant, Color, Transparency, Reflectance, Decals = { [Decal] = origTransparency }, HiddenSurfaceAppearances = { sa... } }
local armPartSnapshots = {}
-- Drift-free generic fallback offset tracking (used only when RUSH ViewmodelController is absent)
local vmOffsetTracker = {}

local RUSH_ARM_NAMES = {
	RightUpperArm = true,
	LeftUpperArm = true,
	SleeveR = true,
	SleeveL = true,
}

local ARM_MATERIALS = {
	"Original",
	"SmoothPlastic",
	"ForceField",
	"Neon",
	"Glass",
	"Foil",
	"Metal",
	"Ice",
}

local MATERIAL_ENUM_MAP = {
	SmoothPlastic = Enum.Material.SmoothPlastic,
	ForceField = Enum.Material.ForceField,
	Neon = Enum.Material.Neon,
	Glass = Enum.Material.Glass,
	Foil = Enum.Material.Foil,
	Metal = Enum.Material.Metal,
	Ice = Enum.Material.Ice,
}

local state = {
	CustomFovEnabled = false,
	Fov = 95,
	ZoomEnabled = false,
	ZoomKey = Enum.KeyCode.C,
	ZoomFov = 34,
	ZoomSmoothness = 12,
	VmOffsetEnabled = false,
	VmOffsetX = 0,
	VmOffsetY = 0,
	VmOffsetZ = 0,
	ArmStyleEnabled = false,
	ArmMaterial = "Original",
	ArmTintEnabled = false,
	ArmTintColor = Color3.fromRGB(139, 92, 246),
	ArmTransparency = 0,
}

local controls = {}

local FOV_RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 5 -- 205 (strictly after RUSH ViewmodelScript at 201)
local VM_OFFSET_PRIORITY = Enum.RenderPriority.Camera.Value + 2 -- 202 (strictly after RUSH ViewmodelScript at 201)

local function getCamera()
	local cam = Workspace and Workspace.CurrentCamera
	if cam ~= currentCamera then
		currentCamera = cam
		if cam and originalCameraFov == nil then
			local ok, fov = Util.SafeGet(cam, "FieldOfView")
			if ok and type(fov) == "number" then
				originalCameraFov = fov
			end
		end
	end
	return cam
end

local function captureOriginalFov()
	resolveGameModules()
	local cam = getCamera()
	if cam and originalCameraFov == nil then
		local ok, fov = Util.SafeGet(cam, "FieldOfView")
		if ok and type(fov) == "number" then
			originalCameraFov = fov
		end
	end
	if GunModule and not capturedGunUserFov then
		capturedGunUserFov = true
		originalGunUserFov = GunModule.userFOV
		if type(originalGunUserFov) == "number" then
			state.Fov = Util.Clamp(math.floor(originalGunUserFov + 0.5), 60, 120)
		end
	end
end

local WEAPON_KEYWORDS = {
	"gun", "weapon", "rifle", "pistol", "sniper", "shotgun", "smg", "knife", "blade",
	"barrel", "mag", "magazine", "scope", "sight", "optic", "reticle", "reddot", "holo",
	"muzzle", "suppressor", "silencer", "receiver", "slide", "trigger", "stock", "grip",
	"foregrip", "rail", "bolt", "chamber", "bullet", "shell", "ammo", "charm", "wrap",
	"laser", "flashlight", "eject", "iron", "crosshair", "lens",
}

local ARM_KEYWORDS = {
	"arm", "hand", "glove", "sleeve", "wrist", "finger", "thumb", "forearm", "bicep",
	"shoulder", "cuff", "palm", "viewarm",
}

local function hasAnyKeyword(strLower, list)
	for i = 1, #list do
		if string.find(strLower, list[i], 1, true) then
			return true
		end
	end
	return false
end

local function isPartOwnedBySkinChanger(part)
	if not part then
		return false
	end
	local ok, owned = pcall(function()
		return part:GetAttribute("RushSkinOwned")
			or part:GetAttribute("RushWrapManaged")
			or part:GetAttribute("RushWeaponPart")
			or part:GetAttribute("ArmSkinPiece")
			or part:GetAttribute("__RushCustomWrap")
	end)
	if ok and owned then
		return true
	end
	if sharedContext and type(sharedContext.isSkinChangerPart) == "function" then
		local sok, res = pcall(sharedContext.isSkinChangerPart, part)
		if sok and res then
			return true
		end
	end
	return false
end

-- Yield arm styling when Fists is equipped with an active Fists skin or wrap (owned by @skin-changer)
local function shouldYieldArmsToFistsCosmetic()
	if not ViewmodelController or type(ViewmodelController.getActiveToolName) ~= "function" then
		return false
	end
	local okTool, toolName = Util.SafeGameCall(ViewmodelController.getActiveToolName)
	if not okTool or toolName ~= "Fists" then
		return false
	end
	local lp = Players and Players.LocalPlayer
	if not lp then
		return false
	end
	local okAttr, hasCosmetic = pcall(function()
		if lp:GetAttribute("__RushFistsWrapActive") == true then
			return true
		end
		local skin = lp:GetAttribute("SkinEquipped_Fists")
		local wrap = lp:GetAttribute("WrapEquipped_Fists")
		return (skin ~= nil and skin ~= "") or (wrap ~= nil and wrap ~= "" and wrap ~= "Default")
	end)
	if okAttr and hasCosmetic then
		return true
	end
	if sharedContext and type(sharedContext.hasCustomFistsWrap) == "function" then
		local sok, res = pcall(sharedContext.hasCustomFistsWrap)
		if sok and res then
			return true
		end
	end
	return false
end

local function getRushCameraBone()
	if ViewmodelController and type(ViewmodelController.getCameraBone) == "function" then
		local ok, cb = Util.SafeGameCall(ViewmodelController.getCameraBone)
		if ok and typeof(cb) == "Instance" and cb.Parent then
			return cb
		end
	end
	local cam = Workspace and Workspace.CurrentCamera
	if cam then
		local vm = cam:FindFirstChild("Viewmodel")
		if vm then
			local cb = vm:FindFirstChild("CameraBone")
			if cb then
				return cb
			end
		end
	end
	return nil
end

local function collectArmParts()
	local parts = {}
	local seen = {}

	-- Primary path: RUSH CameraBone direct children (RightUpperArm, LeftUpperArm, SleeveR, SleeveL)
	local cb = getRushCameraBone()
	if cb then
		if shouldYieldArmsToFistsCosmetic() then
			return parts
		end
		for _, child in ipairs(cb:GetChildren()) do
			if child:IsA("BasePart") and RUSH_ARM_NAMES[child.Name] and not isPartOwnedBySkinChanger(child) then
				seen[child] = true
				table.insert(parts, child)
			end
		end
		return parts
	end

	-- Generic fallback for non-RUSH games: scan models directly under CurrentCamera
	local cam = Workspace and Workspace.CurrentCamera
	if not cam then
		return parts
	end
	for _, vm in ipairs(cam:GetChildren()) do
		if vm:IsA("Model") and not Util.IsRushOwned(vm) then
			for _, desc in ipairs(vm:GetDescendants()) do
				if desc:IsA("BasePart") and not seen[desc] and not isPartOwnedBySkinChanger(desc) then
					if desc.Name ~= "HumanoidRootPart" and desc.Name ~= "CameraBone" and desc.Name ~= "RootPart" then
						local saved = armPartSnapshots[desc]
						local baseTrans = saved and saved.Transparency or desc.Transparency
						if baseTrans < 0.98 then
							local node = desc
							local matchedArm = false
							local matchedWeapon = false
							while node and node ~= vm and node ~= Workspace do
								local lname = string.lower(node.Name)
								if hasAnyKeyword(lname, WEAPON_KEYWORDS) then
									matchedWeapon = true
									break
								end
								if hasAnyKeyword(lname, ARM_KEYWORDS) then
									matchedArm = true
								end
								node = node.Parent
							end
							if matchedArm and not matchedWeapon then
								seen[desc] = true
								table.insert(parts, desc)
							end
						end
					end
				end
			end
		end
	end

	return parts
end

local function restoreArmPart(part)
	local saved = armPartSnapshots[part]
	if not saved then
		return
	end
	armPartSnapshots[part] = nil
	if not part or not part.Parent then
		return
	end
	Util.SafeSet(part, "Material", saved.Material)
	if saved.MaterialVariant ~= nil then
		Util.SafeSet(part, "MaterialVariant", saved.MaterialVariant)
	end
	Util.SafeSet(part, "Color", saved.Color)
	Util.SafeSet(part, "Transparency", saved.Transparency)
	Util.SafeSet(part, "Reflectance", saved.Reflectance)
	if saved.Decals then
		for decal, origTrans in pairs(saved.Decals) do
			if decal and decal.Parent then
				Util.SafeSet(decal, "Transparency", origTrans)
			end
		end
	end
	if saved.HiddenSurfaceAppearances then
		for _, sa in ipairs(saved.HiddenSurfaceAppearances) do
			if sa then
				pcall(function()
					sa.Parent = part
				end)
			end
		end
	end
	pcall(function()
		part:SetAttribute("RushArmStyled", nil)
		part:SetAttribute("__RushArmPart", nil)
	end)
end

local function restoreAllArmParts()
	local toRestore = {}
	for part in pairs(armPartSnapshots) do
		table.insert(toRestore, part)
	end
	for _, part in ipairs(toRestore) do
		restoreArmPart(part)
	end
end

local function applyStyleToArmPart(part)
	if not part or not part.Parent or isPartOwnedBySkinChanger(part) then
		return
	end

	local saved = armPartSnapshots[part]
	if not saved then
		local okM, mat = Util.SafeGet(part, "Material")
		local okMV, matVar = Util.SafeGet(part, "MaterialVariant")
		local okC, col = Util.SafeGet(part, "Color")
		local okT, tr = Util.SafeGet(part, "Transparency")
		local okR, rf = Util.SafeGet(part, "Reflectance")
		local decals = {}
		for _, child in ipairs(part:GetChildren()) do
			if child:IsA("Decal") or child:IsA("Texture") then
				local okDT, dTr = Util.SafeGet(child, "Transparency")
				if okDT then
					decals[child] = dTr
				end
			end
		end
		saved = {
			Material = okM and mat or Enum.Material.Plastic,
			MaterialVariant = okMV and matVar or "",
			Color = okC and col or Color3.fromRGB(255, 255, 255),
			Transparency = okT and tr or 0,
			Reflectance = okR and rf or 0,
			Decals = decals,
			HiddenSurfaceAppearances = {},
		}
		armPartSnapshots[part] = saved
	end

	local wantsMaterial = (state.ArmMaterial ~= "Original") and (MATERIAL_ENUM_MAP[state.ArmMaterial] ~= nil)
	local wantsTint = state.ArmTintEnabled
	local wantsTrans = state.ArmTransparency > 0.001

	-- Temporarily hide ShirtTexture / SleeveDecal when applying ForceField/Neon/Glass/Tint so custom look shows crisply
	local hideDecals = wantsMaterial or wantsTint or wantsTrans
	if saved.Decals then
		for decal, origTrans in pairs(saved.Decals) do
			if decal and decal.Parent then
				if hideDecals then
					Util.SafeSet(decal, "Transparency", 1)
				else
					Util.SafeSet(decal, "Transparency", origTrans)
				end
			end
		end
	end

	-- Temporarily detach SurfaceAppearance on MeshParts only when overriding material/color
	if (wantsMaterial or wantsTint) and part:IsA("MeshPart") then
		for _, child in ipairs(part:GetChildren()) do
			if child:IsA("SurfaceAppearance") then
				table.insert(saved.HiddenSurfaceAppearances, child)
				pcall(function()
					child.Parent = nil
				end)
			end
		end
	elseif not wantsMaterial and not wantsTint and saved.HiddenSurfaceAppearances and #saved.HiddenSurfaceAppearances > 0 then
		for _, sa in ipairs(saved.HiddenSurfaceAppearances) do
			pcall(function()
				sa.Parent = part
			end)
		end
		saved.HiddenSurfaceAppearances = {}
	end

	if wantsMaterial then
		Util.SafeSet(part, "MaterialVariant", "")
		Util.SafeSet(part, "Material", MATERIAL_ENUM_MAP[state.ArmMaterial])
	else
		Util.SafeSet(part, "Material", saved.Material)
		if saved.MaterialVariant ~= nil then
			Util.SafeSet(part, "MaterialVariant", saved.MaterialVariant)
		end
	end

	if wantsTint then
		Util.SafeSet(part, "Color", state.ArmTintColor)
	else
		Util.SafeSet(part, "Color", saved.Color)
	end

	if wantsTrans then
		Util.SafeSet(part, "Transparency", Util.Clamp(math.max(saved.Transparency, state.ArmTransparency), 0, 0.95))
	else
		Util.SafeSet(part, "Transparency", saved.Transparency)
	end

	pcall(function()
		part:SetAttribute("RushArmStyled", true)
		part:SetAttribute("__RushArmPart", true)
	end)
end

local function refreshArmStyling()
	for part in pairs(armPartSnapshots) do
		if not part or not part.Parent then
			armPartSnapshots[part] = nil
		end
	end

	if not state.ArmStyleEnabled or shouldYieldArmsToFistsCosmetic() then
		restoreAllArmParts()
		return
	end

	local targets = collectArmParts()
	local targetSet = {}
	for _, part in ipairs(targets) do
		targetSet[part] = true
		applyStyleToArmPart(part)
	end
	for part in pairs(armPartSnapshots) do
		if not targetSet[part] then
			restoreArmPart(part)
		end
	end
end

local function scheduleArmRefresh()
	if not mounted or not state.ArmStyleEnabled then
		return
	end
	task.defer(function()
		if mounted and state.ArmStyleEnabled then
			refreshArmStyling()
		end
	end)
	-- Also re-check after RUSH WrapViewmodelClient's 0.3s pass
	task.delay(0.38, function()
		if mounted and state.ArmStyleEnabled then
			refreshArmStyling()
		end
	end)
end

local function restoreViewmodelOffsets()
	for vm, track in pairs(vmOffsetTracker) do
		if vm and vm.Parent and track.lastAppliedOffset then
			pcall(function()
				local curPivot = vm:GetPivot()
				if track.lastAppliedPivot and (curPivot.Position - track.lastAppliedPivot.Position).Magnitude < 0.01 then
					vm:PivotTo(curPivot * track.lastAppliedOffset:Inverse())
				end
			end)
		end
		vmOffsetTracker[vm] = nil
	end
end

local function updateActiveBadges()
	if not windowRef or type(windowRef.SetModuleActive) ~= "function" then
		return
	end
	if state.CustomFovEnabled or (state.ZoomEnabled and isZoomHeld) then
		local detail = isZoomHeld and ("Zoom " .. tostring(math.floor(state.ZoomFov)) .. "°") or ("FOV " .. tostring(math.floor(state.Fov)) .. "°")
		pcall(windowRef.SetModuleActive, windowRef, "Custom Camera", true, detail)
	else
		pcall(windowRef.SetModuleActive, windowRef, "Custom Camera", false)
	end

	local vmActive = state.ArmStyleEnabled or state.VmOffsetEnabled
	local vmDetail = nil
	if state.ArmStyleEnabled and state.ArmMaterial ~= "Original" then
		vmDetail = state.ArmMaterial
	elseif state.ArmStyleEnabled then
		vmDetail = "Arms"
	elseif state.VmOffsetEnabled then
		vmDetail = "Offset"
	end
	pcall(windowRef.SetModuleActive, windowRef, "Viewmodel Studio", vmActive, vmDetail)
end

local function restoreFovToOriginal()
	if GunModule and capturedGunUserFov then
		pcall(function()
			GunModule.userFOV = originalGunUserFov
		end)
	end
	local cam = getCamera()
	if cam and originalCameraFov ~= nil then
		Util.SafeSet(cam, "FieldOfView", originalCameraFov)
	end
end

local function syncGunModuleUserFov()
	if not GunModule then
		return
	end
	if state.CustomFovEnabled then
		pcall(function()
			GunModule.userFOV = state.Fov
		end)
	elseif capturedGunUserFov then
		pcall(function()
			GunModule.userFOV = originalGunUserFov
		end)
	end
end

local function refreshCameraRenderLoop()
	resolveGameModules()
	syncGunModuleUserFov()

	local needsFovLoop = state.CustomFovEnabled or state.ZoomEnabled
	local needsVmLoop = state.VmOffsetEnabled

	if needsFovLoop and RunService then
		if not isFovGuardBound then
			captureOriginalFov()
			isFovGuardBound = true
			maid:BindRenderStep("RushCameraFOV", FOV_RENDER_PRIORITY, function(dt)
				local cam = getCamera()
				if not cam then
					return
				end
				dt = math.min(dt, 0.1)

				-- Keep RUSH GunModule.userFOV synchronized while Custom FOV is enabled
				if state.CustomFovEnabled and GunModule and GunModule.userFOV ~= state.Fov then
					pcall(function()
						GunModule.userFOV = state.Fov
					end)
				end

				-- Update smooth cinematic zoom alpha
				local targetZoomAlpha = (state.ZoomEnabled and isZoomHeld) and 1 or 0
				if state.ZoomEnabled then
					local blend = 1 - math.exp(-state.ZoomSmoothness * dt)
					zoomAlpha = Util.Lerp(zoomAlpha, targetZoomAlpha, blend)
					if math.abs(zoomAlpha - targetZoomAlpha) < 0.002 then
						zoomAlpha = targetZoomAlpha
					end
				else
					zoomAlpha = 0
				end

				-- Respect RUSH native ADS/scope zoom when player is aiming and NOT holding cinematic zoom
				local inNativeAds = false
				if GunModule then
					local okAds, aiming = pcall(function()
						return (GunModule.isAiming == true) or (GunModule.scopedActive == true)
					end)
					if okAds and aiming then
						inNativeAds = true
					end
				end

				if zoomAlpha > 0.002 then
					local baseFov = state.CustomFovEnabled and state.Fov or cam.FieldOfView
					if not state.CustomFovEnabled and not inNativeAds then
						baseFov = (GunModule and tonumber(GunModule.userFOV)) or originalCameraFov or 70
					end
					local blendedFov = Util.Lerp(baseFov, state.ZoomFov, zoomAlpha)
					Util.SafeSet(cam, "FieldOfView", blendedFov)
				elseif state.CustomFovEnabled and not inNativeAds then
					if math.abs(cam.FieldOfView - state.Fov) > 0.02 then
						Util.SafeSet(cam, "FieldOfView", state.Fov)
					end
				end
			end)
		end
	else
		if isFovGuardBound then
			maid:UnbindRenderStep("RushCameraFOV")
			isFovGuardBound = false
		end
		zoomAlpha = 0
		restoreFovToOriginal()
	end

	if needsVmLoop and RunService then
		if not maid._renderSteps["RushViewmodelOffset"] then
			maid:BindRenderStep("RushViewmodelOffset", VM_OFFSET_PRIORITY, function()
				local ox, oy, oz = state.VmOffsetX, state.VmOffsetY, state.VmOffsetZ
				if math.abs(ox) < 0.001 and math.abs(oy) < 0.001 and math.abs(oz) < 0.001 then
					return
				end

				-- RUSH native path: offset CameraBone cleanly after ViewmodelScript (201), fading out with 1 - adsRaiseAlpha
				if ViewmodelController and type(ViewmodelController.getCameraBone) == "function" then
					local okRig, rigInView = true, true
					if type(ViewmodelController.rigInView) == "function" then
						okRig, rigInView = Util.SafeGameCall(ViewmodelController.rigInView)
					end
					if okRig and rigInView then
						local okCb, cb = Util.SafeGameCall(ViewmodelController.getCameraBone)
						if okCb and cb and cb.Parent and cb:IsA("BasePart") then
							local adsAlpha = 0
							if GunModule then
								local okA, a = pcall(function()
									return GunModule.adsRaiseAlpha
								end)
								if okA and type(a) == "number" then
									adsAlpha = Util.Clamp(a, 0, 1)
								end
							end
							local adsBlend = 1 - adsAlpha
							if adsBlend > 0.001 then
								pcall(function()
									cb.CFrame = cb.CFrame * CFrame.new(ox * adsBlend, oy * adsBlend, oz * adsBlend)
								end)
							end
						end
					end
					return
				end

				-- Generic fallback for non-RUSH games (drift-proof)
				local cam = Workspace and Workspace.CurrentCamera
				if not cam then
					return
				end
				local offsetCf = CFrame.new(ox, oy, oz)
				local activeSet = {}
				for _, vm in ipairs(cam:GetChildren()) do
					if vm:IsA("Model") and not Util.IsRushOwned(vm) then
						activeSet[vm] = true
						pcall(function()
							local curPivot = vm:GetPivot()
							local track = vmOffsetTracker[vm]
							local basePivot = curPivot
							if track and track.lastAppliedPivot and track.lastAppliedOffset then
								if (curPivot.Position - track.lastAppliedPivot.Position).Magnitude < 0.002 then
									basePivot = curPivot * track.lastAppliedOffset:Inverse()
								end
							end
							local newPivot = basePivot * offsetCf
							vm:PivotTo(newPivot)
							vmOffsetTracker[vm] = {
								lastAppliedOffset = offsetCf,
								lastAppliedPivot = newPivot,
							}
						end)
					end
				end
				for vm in pairs(vmOffsetTracker) do
					if not activeSet[vm] then
						vmOffsetTracker[vm] = nil
					end
				end
			end)
		end
	else
		maid:UnbindRenderStep("RushViewmodelOffset")
		restoreViewmodelOffsets()
	end

	updateActiveBadges()
end

local function watchCameraChildren(cam)
	maid:Remove("CamChildAdded")
	maid:Remove("CamDescAdded")
	if not cam then
		return
	end
	maid:Add(cam.ChildAdded:Connect(function(child)
		if state.ArmStyleEnabled and child:IsA("Model") and not Util.IsRushOwned(child) then
			scheduleArmRefresh()
		end
	end), "CamChildAdded")

	maid:Add(cam.DescendantAdded:Connect(function(desc)
		if state.ArmStyleEnabled and desc:IsA("BasePart") and RUSH_ARM_NAMES[desc.Name] then
			scheduleArmRefresh()
		end
	end), "CamDescAdded")
end

local function syncControlsFromState()
	isApplyingProgrammatically = true
	local function setCtrl(key, val)
		local ctrl = controls[key]
		if ctrl and type(ctrl.Set) == "function" then
			pcall(ctrl.Set, ctrl, val, true)
		end
	end
	setCtrl("CustomFovEnabled", state.CustomFovEnabled)
	setCtrl("Fov", state.Fov)
	setCtrl("ZoomEnabled", state.ZoomEnabled)
	setCtrl("ZoomKey", state.ZoomKey)
	setCtrl("ZoomFov", state.ZoomFov)
	setCtrl("ZoomSmoothness", state.ZoomSmoothness)
	setCtrl("VmOffsetEnabled", state.VmOffsetEnabled)
	setCtrl("VmOffsetX", state.VmOffsetX)
	setCtrl("VmOffsetY", state.VmOffsetY)
	setCtrl("VmOffsetZ", state.VmOffsetZ)
	setCtrl("ArmStyleEnabled", state.ArmStyleEnabled)
	setCtrl("ArmMaterial", state.ArmMaterial)
	setCtrl("ArmTintEnabled", state.ArmTintEnabled)
	setCtrl("ArmTintColor", state.ArmTintColor)
	setCtrl("ArmTransparency", state.ArmTransparency)
	isApplyingProgrammatically = false
end

function CameraModule.ResetToDefault(silent)
	state.CustomFovEnabled = false
	state.ZoomEnabled = false
	isZoomHeld = false
	zoomAlpha = 0
	state.VmOffsetEnabled = false
	state.VmOffsetX = 0
	state.VmOffsetY = 0
	state.VmOffsetZ = 0
	state.ArmStyleEnabled = false
	state.ArmMaterial = "Original"
	state.ArmTintEnabled = false
	state.ArmTransparency = 0

	refreshCameraRenderLoop()
	restoreAllArmParts()
	restoreViewmodelOffsets()
	syncControlsFromState()
	updateActiveBadges()

	if not silent then
		Util.PlaySound("toggle_off")
	end
end

function CameraModule.ExportConfig()
	return {
		CustomFovEnabled = state.CustomFovEnabled,
		Fov = state.Fov,
		ZoomEnabled = state.ZoomEnabled,
		ZoomKey = Util.KeyToString(state.ZoomKey),
		ZoomFov = state.ZoomFov,
		ZoomSmoothness = state.ZoomSmoothness,
		VmOffsetEnabled = state.VmOffsetEnabled,
		VmOffsetX = state.VmOffsetX,
		VmOffsetY = state.VmOffsetY,
		VmOffsetZ = state.VmOffsetZ,
		ArmStyleEnabled = state.ArmStyleEnabled,
		ArmMaterial = state.ArmMaterial,
		ArmTintEnabled = state.ArmTintEnabled,
		ArmTintColor = Util.ColorToTable(state.ArmTintColor),
		ArmTransparency = state.ArmTransparency,
	}
end

function CameraModule.ImportConfig(data)
	if type(data) ~= "table" then
		return
	end
	if type(data.CustomFovEnabled) == "boolean" then state.CustomFovEnabled = data.CustomFovEnabled end
	if type(data.Fov) == "number" then state.Fov = Util.Clamp(data.Fov, 60, 120) end
	if type(data.ZoomEnabled) == "boolean" then state.ZoomEnabled = data.ZoomEnabled end
	if data.ZoomKey ~= nil then state.ZoomKey = Util.StringToKey(data.ZoomKey, Enum.KeyCode.C) end
	if type(data.ZoomFov) == "number" then state.ZoomFov = Util.Clamp(data.ZoomFov, 15, 65) end
	if type(data.ZoomSmoothness) == "number" then state.ZoomSmoothness = Util.Clamp(data.ZoomSmoothness, 4, 24) end
	if type(data.VmOffsetEnabled) == "boolean" then state.VmOffsetEnabled = data.VmOffsetEnabled end
	if type(data.VmOffsetX) == "number" then state.VmOffsetX = Util.Clamp(data.VmOffsetX, -1.5, 1.5) end
	if type(data.VmOffsetY) == "number" then state.VmOffsetY = Util.Clamp(data.VmOffsetY, -1.5, 1.5) end
	if type(data.VmOffsetZ) == "number" then state.VmOffsetZ = Util.Clamp(data.VmOffsetZ, -1.5, 1.5) end
	if type(data.ArmStyleEnabled) == "boolean" then state.ArmStyleEnabled = data.ArmStyleEnabled end
	if type(data.ArmMaterial) == "string" then state.ArmMaterial = data.ArmMaterial end
	if type(data.ArmTintEnabled) == "boolean" then state.ArmTintEnabled = data.ArmTintEnabled end
	if data.ArmTintColor then state.ArmTintColor = Util.TableToColor(data.ArmTintColor, state.ArmTintColor) end
	if type(data.ArmTransparency) == "number" then state.ArmTransparency = Util.Clamp(data.ArmTransparency, 0, 0.9) end

	syncControlsFromState()
	refreshCameraRenderLoop()
	refreshArmStyling()
	updateActiveBadges()
end

function CameraModule.Mount(window, tab, context)
	if mounted then
		return
	end
	mounted = true
	windowRef = window
	sharedContext = context and context.shared or nil

	resolveGameModules()
	captureOriginalFov()

	-- Publish arm-part predicate to shared context so @skin-changer stays 100% conflict-free
	if sharedContext then
		sharedContext.isArmStyledPart = function(part)
			return armPartSnapshots[part] ~= nil
		end
		sharedContext.refreshArmStyling = function()
			if mounted and state.ArmStyleEnabled then
				scheduleArmRefresh()
			end
		end
	end

	watchCameraChildren(Workspace and Workspace.CurrentCamera)

	if Workspace then
		maid:Add(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			local newCam = Workspace.CurrentCamera
			currentCamera = newCam
			watchCameraChildren(newCam)
			scheduleArmRefresh()
		end), "CameraChanged")
	end

	-- Subscribe to RUSH native viewmodel rebuild & weapon equip hooks
	if ViewmodelRebuiltBindable then
		local okConn, conn = pcall(function()
			return ViewmodelRebuiltBindable.Event:Connect(function()
				scheduleArmRefresh()
			end)
		end)
		if okConn and conn then
			maid:Add(conn, "VmRebuilt")
		end
	end

	if ViewmodelController and type(ViewmodelController.onEquipApplied) == "function" then
		local okUnsub, unsub = Util.SafeGameCall(ViewmodelController.onEquipApplied, function()
			Util.RestoreIdentity()
			scheduleArmRefresh()
		end)
		if okUnsub and unsub ~= nil then
			if type(unsub) == "function" then
				maid:Add(function()
					Util.SafeGameCall(unsub)
				end, "VmEquipApplied")
			elseif typeof(unsub) == "RBXScriptConnection" then
				maid:Add(unsub, "VmEquipApplied")
			elseif type(unsub) == "table" then
				maid:Add(function()
					if type(unsub.Disconnect) == "function" then
						Util.SafeGameCall(unsub.Disconnect, unsub)
					elseif type(unsub.Destroy) == "function" then
						Util.SafeGameCall(unsub.Destroy, unsub)
					end
				end, "VmEquipApplied")
			end
		end
	end

	-- React immediately if @skin-changer toggles a Fists wrap or skin
	local lp = Players and Players.LocalPlayer
	if lp then
		for _, attrName in ipairs({ "__RushFistsWrapActive", "WrapEquipped_Fists", "SkinEquipped_Fists" }) do
			local okSig, conn = pcall(function()
				return lp:GetAttributeChangedSignal(attrName):Connect(function()
					if mounted and state.ArmStyleEnabled then
						refreshArmStyling()
					end
				end)
			end)
			if okSig and conn then
				maid:Add(conn, "FistsAttr_" .. attrName)
			end
		end
	end

	-- Left Column: Custom FOV & Smooth Cinematic Zoom
	local fovSec = tab:AddSection({
		title = "Field of View & Cinematic Zoom",
		description = "RenderStepped FOV guard (priority 205) & smooth hold-to-zoom",
		side = "left",
	})

	controls.CustomFovEnabled = fovSec:AddToggle({
		id = "cam_fov_enabled",
		title = "Custom Field of View",
		description = "Overrides base FOV smoothly while respecting native sniper ADS/scope",
		default = state.CustomFovEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.CustomFovEnabled = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			refreshCameraRenderLoop()
		end,
	})

	controls.Fov = fovSec:AddSlider({
		id = "cam_fov_value",
		title = "Field of View",
		min = 60,
		max = 120,
		step = 1,
		suffix = "°",
		default = state.Fov,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.Fov = val
			syncGunModuleUserFov()
			if state.CustomFovEnabled then
				updateActiveBadges()
			end
		end,
	})

	fovSec:AddDivider()

	controls.ZoomEnabled = fovSec:AddToggle({
		id = "cam_zoom_enabled",
		title = "Smooth Cinematic Zoom",
		description = "Hold the zoom key below to smoothly focus camera FOV",
		default = state.ZoomEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ZoomEnabled = val
			if not val then
				isZoomHeld = false
			end
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			refreshCameraRenderLoop()
		end,
	})

	controls.ZoomKey = fovSec:AddKeybind({
		id = "cam_zoom_key",
		title = "Zoom Keybind (Hold)",
		description = "Default: C — ignores input while typing in chat or search",
		default = state.ZoomKey,
		mode = "hold",
		callback = function(isDown)
			if not state.ZoomEnabled then
				isZoomHeld = false
				return
			end
			isZoomHeld = isDown == true
			updateActiveBadges()
		end,
		onChanged = function(newKey)
			if isApplyingProgrammatically then return end
			state.ZoomKey = newKey
		end,
	})

	controls.ZoomFov = fovSec:AddSlider({
		id = "cam_zoom_fov",
		title = "Zoom Target FOV",
		min = 15,
		max = 65,
		step = 1,
		suffix = "°",
		default = state.ZoomFov,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ZoomFov = val
		end,
	})

	controls.ZoomSmoothness = fovSec:AddSlider({
		id = "cam_zoom_smooth",
		title = "Zoom Smoothness",
		description = "Higher values snap faster, lower values glide cinematically",
		min = 4,
		max = 24,
		step = 1,
		suffix = "",
		default = state.ZoomSmoothness,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ZoomSmoothness = val
		end,
	})

	-- Right Column: First-Person Viewmodel Aesthetics (Arms & Offset)
	local vmSec = tab:AddSection({
		title = "Viewmodel Arm Aesthetics",
		description = "Client-only styling for RightUpperArm, LeftUpperArm & Sleeves",
		side = "right",
	})

	vmSec:AddLabel({
		text = "Targets local first-person arms & sleeves only — weapon skins & wraps stay 100% untouched.",
		kind = "info",
		badge = "SKIN SAFE",
	})

	controls.ArmStyleEnabled = vmSec:AddToggle({
		id = "cam_arm_style",
		title = "Enable Arm / Glove Styling",
		description = "Apply custom material, tint or transparency to local viewmodel arms",
		default = state.ArmStyleEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ArmStyleEnabled = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			refreshArmStyling()
			updateActiveBadges()
		end,
	})

	controls.ArmMaterial = vmSec:AddDropdown({
		id = "cam_arm_material",
		title = "Arm Material",
		options = ARM_MATERIALS,
		default = state.ArmMaterial,
		searchable = false,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ArmMaterial = val
			if val ~= "Original" and not state.ArmStyleEnabled then
				state.ArmStyleEnabled = true
				syncControlsFromState()
			end
			Util.PlaySound("click")
			refreshArmStyling()
			updateActiveBadges()
		end,
	})

	controls.ArmTintEnabled = vmSec:AddToggle({
		id = "cam_arm_tint_enabled",
		title = "Arm / Glove Color Tint",
		default = state.ArmTintEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ArmTintEnabled = val
			if val and not state.ArmStyleEnabled then
				state.ArmStyleEnabled = true
				syncControlsFromState()
			end
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			refreshArmStyling()
			updateActiveBadges()
		end,
	})

	controls.ArmTintColor = vmSec:AddColorPicker({
		id = "cam_arm_tint_color",
		title = "Arm Tint Color",
		default = state.ArmTintColor,
		callback = function(col)
			if isApplyingProgrammatically then return end
			state.ArmTintColor = col
			if state.ArmStyleEnabled and state.ArmTintEnabled then
				refreshArmStyling()
			end
		end,
	})

	controls.ArmTransparency = vmSec:AddSlider({
		id = "cam_arm_trans",
		title = "Arm Transparency",
		min = 0,
		max = 0.9,
		step = 0.05,
		suffix = "",
		default = state.ArmTransparency,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.ArmTransparency = val
			if val > 0.001 and not state.ArmStyleEnabled then
				state.ArmStyleEnabled = true
				syncControlsFromState()
			end
			refreshArmStyling()
			updateActiveBadges()
		end,
	})

	local offsetSec = tab:AddSection({
		title = "Viewmodel Offset",
		description = "ADS-aware hipfire positioning (fades cleanly to 0 when aiming)",
		side = "right",
	})

	controls.VmOffsetEnabled = offsetSec:AddToggle({
		id = "cam_vm_offset_enabled",
		title = "Enable Viewmodel Offset",
		description = "Offsets CameraBone gently on hipfire while keeping ADS sights aligned",
		default = state.VmOffsetEnabled,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.VmOffsetEnabled = val
			Util.PlaySound(val and "toggle_on" or "toggle_off")
			refreshCameraRenderLoop()
		end,
	})

	controls.VmOffsetX = offsetSec:AddSlider({
		id = "cam_vm_ox",
		title = "Offset X (Left / Right)",
		min = -1.5,
		max = 1.5,
		step = 0.05,
		suffix = " st",
		default = state.VmOffsetX,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.VmOffsetX = val
		end,
	})

	controls.VmOffsetY = offsetSec:AddSlider({
		id = "cam_vm_oy",
		title = "Offset Y (Down / Up)",
		min = -1.5,
		max = 1.5,
		step = 0.05,
		suffix = " st",
		default = state.VmOffsetY,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.VmOffsetY = val
		end,
	})

	controls.VmOffsetZ = offsetSec:AddSlider({
		id = "cam_vm_oz",
		title = "Offset Z (Forward / Back)",
		min = -1.5,
		max = 1.5,
		step = 0.05,
		suffix = " st",
		default = state.VmOffsetZ,
		callback = function(val)
			if isApplyingProgrammatically then return end
			state.VmOffsetZ = val
		end,
	})

	offsetSec:AddButton({
		title = "Reset Camera & Viewmodel",
		variant = "secondary",
		callback = function()
			CameraModule.ResetToDefault(false)
			if windowRef and type(windowRef.Notify) == "function" then
				pcall(windowRef.Notify, windowRef, {
					title = "Camera Reset",
					message = "Restored original FOV, viewmodel offset & arm materials.",
					kind = "info",
					duration = 2.5,
				})
			end
		end,
	})

	if window and type(window.RegisterConfigKey) == "function" then
		pcall(window.RegisterConfigKey, window, "modules_camera", CameraModule.ExportConfig, CameraModule.ImportConfig)
	end
end

function CameraModule.Cleanup()
	state.CustomFovEnabled = false
	state.ZoomEnabled = false
	state.VmOffsetEnabled = false
	state.ArmStyleEnabled = false
	isZoomHeld = false
	zoomAlpha = 0
	isFovGuardBound = false

	maid:Clean()
	restoreAllArmParts()
	restoreViewmodelOffsets()
	restoreFovToOriginal()

	if sharedContext then
		sharedContext.isArmStyledPart = nil
		sharedContext.refreshArmStyling = nil
	end

	if windowRef and type(windowRef.SetModuleActive) == "function" then
		pcall(windowRef.SetModuleActive, windowRef, "Custom Camera", false)
		pcall(windowRef.SetModuleActive, windowRef, "Viewmodel Studio", false)
	end

	mounted = false
	windowRef = nil
	sharedContext = nil
	controls = {}
	Util.RestoreIdentity()
end

return CameraModule
