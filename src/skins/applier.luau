-- Rush Client-Only Skin & Wrap Changer
-- Module: skins/applier.luau
-- Bulletproof strictly client-only visual display engine for weapons & viewmodels.
-- Dual-layer engine:
--   1. Native RUSH client-only attribute + ViewmodelController hot-swap (79 skins, 51 wraps, 30 charms).
--   2. Snapshot-backed 3-zone WrapGroup (1/2/3) + MaterialVariant + Animated custom wrap engine.
-- STRICTLY CLIENT-ONLY: NEVER fires RemoteEvents or RemoteFunctions.

local requireModule = _G.__RUSH_REQUIRE

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Wraps = requireModule("skins/wraps")
local Snapshot = requireModule("skins/snapshot")
local Catalog = requireModule("skins/catalog")
local RushAdapter = requireModule("skins/rush_adapter")

local Applier = {}

-- Active client-only loadout state
-- [weaponId] = { skinId = string?, wrapId = string?, wrapInverted = boolean?, charmId = string? }
Applier._loadouts = {}
Applier._applyWrapToAll = false
Applier._globalWrapId = nil
Applier._globalWrapInverted = false
Applier._customStudioCfg = Wraps.GetDefaultCustomStudioConfig()

-- Runtime watchers & animation bindings
Applier._connections = {}
Applier._cameraConns = {}
Applier._charConns = {}
Applier._rootConns = {}
Applier._activeRoots = {}          -- [root] -> { weaponId = string, skinId = string?, wrapId = string? }
Applier._animatedBindings = {}     -- [root] -> { wrapDef, inverted, parts = { { part, group } }, textures = { Texture } }
Applier._applyingRoots = {}        -- re-entrancy guard
Applier._animConn = nil
Applier._animElapsed = 0
Applier._watching = false
Applier._onStateChanged = nil

local FACES = {
	Enum.NormalId.Top,
	Enum.NormalId.Bottom,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
	Enum.NormalId.Front,
	Enum.NormalId.Back,
}

local EXCLUDED_ARM_KEYWORDS = {
	"leftarm", "rightarm", "left arm", "right arm",
	"lefthand", "righthand", "left hand", "right hand",
	"leftlowerarm", "rightlowerarm", "leftupperarm", "rightupperarm",
	"glove", "sleeve", "arm_l", "arm_r", "hand_l", "hand_r",
	"l_arm", "r_arm", "l_hand", "r_hand", "larm", "rarm", "lhand", "rhand",
	"humanoidrootpart", "torso", "uppertorso", "lowertorso", "head",
	"leftleg", "rightleg", "leftfoot", "rightfoot", "viewmodelrig",
	"shirt", "pants", "wrist", "finger", "thumb", "palm", "forearm", "bicep", "shoulder",
}

local EXCLUDED_OPTIC_AND_UTIL_KEYWORDS = {
	"reticle", "crosshair", "opticglass", "scopeglass", "sightglass", "lens",
	"reddot", "holo", "eotech_glass", "glass_lens", "aimpart", "aimpoint",
	"muzzle", "flash", "camerabone", "fakecamera", "cam_bone", "viewmodelcam", "campart",
	"hitbox", "collider", "collision", "tracer", "laser", "beam",
	"shell", "casing", "eject", "bullet", "projectile", "smoke",
	"rootpart", "pivot", "anchor", "soundpart", "humroot", "ads neon",
}

local EXCLUDED_ANCESTOR_KEYWORDS = {
	"leftarm", "rightarm", "left arm", "right arm",
	"lefthand", "righthand", "left hand", "right hand",
	"arms", "hands", "gloves", "sleeves", "rig_arms", "characterarms",
	"reticle", "opticglass", "scopeglass", "lens", "muzzle", "charm",
}

local function matchesAnyKeyword(str, list)
	if not str or str == "" then
		return false
	end
	local lower = string.lower(str)
	for _, kw in ipairs(list) do
		if string.find(lower, kw, 1, true) then
			return true
		end
	end
	return false
end

local function isPartInExcludedAncestor(part, root)
	local cur = part.Parent
	while cur and cur ~= root and cur ~= game do
		if matchesAnyKeyword(cur.Name, EXCLUDED_ANCESTOR_KEYWORDS) then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function getPartWrapGroup(part)
	local ok, val = pcall(function()
		return part:GetAttribute("WrapGroup")
	end)
	if ok and type(val) == "number" then
		return val
	end
	return 1
end

-- Determines whether a BasePart belongs to visible weapon geometry (excluding arms/gloves/charms/sights/hitboxes).
function Applier.IsWeaponVisualPart(part, root, includeRushSkinParts)
	if not part or not part:IsA("BasePart") then
		return false
	end
	if not includeRushSkinParts and Snapshot.IsRushAsset(part) then
		return false
	end

	local okAttr, excluded = pcall(function()
		return part:GetAttribute("__RushExcludeSkin") == true
			or part:GetAttribute("__RushArmPart") == true
			or part:GetAttribute("VMAuthoredTransparency") == 1
			or part:GetAttribute("ArmSkinPiece") == true
	end)
	if okAttr and excluded then
		return false
	end

	if part.Transparency >= 0.96 then
		return false
	end

	if matchesAnyKeyword(part.Name, EXCLUDED_ARM_KEYWORDS) then
		return false
	end
	if isPartInExcludedAncestor(part, root) then
		return false
	end
	if matchesAnyKeyword(part.Name, EXCLUDED_OPTIC_AND_UTIL_KEYWORDS) then
		return false
	end

	local lowerName = string.lower(part.Name)
	if (string.find(lowerName, "sight", 1, true) or string.find(lowerName, "scope", 1, true) or string.find(lowerName, "optic", 1, true) or lowerName == "ads" or lowerName == "glass")
		and (part.Material == Enum.Material.Glass or part.Transparency > 0.25 or lowerName == "glass" or lowerName == "ads") then
		return false
	end

	local adapter = Catalog._adapter
	if adapter and type(adapter.IsWeaponVisualPart) == "function" then
		local ok, res = pcall(adapter.IsWeaponVisualPart, part, root)
		if ok and type(res) == "boolean" then
			return res
		end
	end

	return true
end

local function collectWeaponVisualParts(root, includeRushSkinParts)
	local list = {}
	if not root then
		return list
	end
	if root:IsA("BasePart") and Applier.IsWeaponVisualPart(root, root, includeRushSkinParts) then
		table.insert(list, root)
	end
	for _, desc in ipairs(root:GetDescendants()) do
		if desc:IsA("BasePart") and Applier.IsWeaponVisualPart(desc, root, includeRushSkinParts) then
			table.insert(list, desc)
		end
	end
	return list
end

local function findAnchorPart(root, parts)
	if not root then
		return nil
	end
	if root:IsA("Model") and root.PrimaryPart and root.PrimaryPart:IsA("BasePart") then
		if not matchesAnyKeyword(root.PrimaryPart.Name, EXCLUDED_ARM_KEYWORDS) then
			return root.PrimaryPart
		end
	end
	local preferredNames = { "Handle", "Body", "Main", "Receiver", "Frame", "WeaponRoot", "GunRoot", "Base", "Grip" }
	for _, pref in ipairs(preferredNames) do
		local found = root:FindFirstChild(pref, true)
		if found and found:IsA("BasePart") and not matchesAnyKeyword(found.Name, EXCLUDED_ARM_KEYWORDS) then
			return found
		end
	end
	local bestPart = nil
	local bestVol = -1
	for _, p in ipairs(parts or {}) do
		local s = p.Size
		local vol = s.X * s.Y * s.Z
		if vol > bestVol then
			bestVol = vol
			bestPart = p
		end
	end
	return bestPart
end

local function clearLivePartSurfaceForOverride(root, part, useSnapshot)
	for _, child in ipairs(part:GetChildren()) do
		if Snapshot.IsRushAsset(child) then
			pcall(function()
				child:Destroy()
			end)
		elseif child:IsA("SurfaceAppearance") or child:IsA("Texture") or child:IsA("Decal") then
			if useSnapshot then
				Snapshot.ParkChild(root, child)
			else
				pcall(function()
					child:Destroy()
				end)
			end
		end
	end
end

local function applyStyleFromTemplatePart(root, targetPart, srcPart, useSnapshot)
	if useSnapshot then
		Snapshot.CapturePart(root, targetPart)
	end
	clearLivePartSurfaceForOverride(root, targetPart, useSnapshot)

	pcall(function()
		targetPart.Color = srcPart.Color
		targetPart.Material = srcPart.Material
		targetPart.Reflectance = srcPart.Reflectance
	end)
	pcall(function()
		targetPart.MaterialVariant = srcPart.MaterialVariant
	end)

	if targetPart:IsA("MeshPart") and srcPart:IsA("MeshPart") then
		pcall(function()
			targetPart.TextureID = srcPart.TextureID
		end)
	end

	local srcSA = srcPart:FindFirstChildOfClass("SurfaceAppearance")
	if srcSA and targetPart:IsA("MeshPart") then
		local ok, cloneSA = pcall(function()
			return srcSA:Clone()
		end)
		if ok and cloneSA then
			if useSnapshot then
				Snapshot.TrackCreated(root, cloneSA)
			else
				Snapshot.MarkRushAsset(cloneSA)
			end
			cloneSA.Parent = targetPart
		end
	end

	for _, child in ipairs(srcPart:GetChildren()) do
		if child:IsA("Texture") or child:IsA("Decal") then
			local ok, cloned = pcall(function()
				return child:Clone()
			end)
			if ok and cloned then
				if useSnapshot then
					Snapshot.TrackCreated(root, cloned)
				else
					Snapshot.MarkRushAsset(cloned)
				end
				cloned.Parent = targetPart
			end
		end
	end

	local targetMesh = targetPart:FindFirstChildOfClass("SpecialMesh")
	local srcMesh = srcPart:FindFirstChildOfClass("SpecialMesh")
	if targetMesh and srcMesh then
		if useSnapshot then
			Snapshot.CaptureMesh(root, targetMesh)
		end
		pcall(function()
			targetMesh.TextureId = srcMesh.TextureId
			targetMesh.VertexColor = srcMesh.VertexColor
		end)
	end
end

-- Generic non-RUSH visual skin swap (for RUSH weapons, native SkinEquipped_* + ViewmodelController handles swaps!)
local function applyGenericSkinToRoot(root, skinDef, useSnapshot)
	local originalParts = collectWeaponVisualParts(root, false)
	if not skinDef or skinDef.isDefault then
		return originalParts
	end

	-- If this is a RUSH skin and we're applying to a live RUSH weapon, RushAdapter already swapped the actual
	-- WeaponTemplate model natively via ViewmodelController.setActiveGun; nothing extra to weld!
	if useSnapshot and skinDef.meta and skinDef.meta.isRushSkin and Catalog.IsRushNative() then
		return originalParts
	end

	if skinDef.modelTemplate then
		local srcParts = collectWeaponVisualParts(skinDef.modelTemplate, false)
		if #srcParts > 0 then
			local liveByName = {}
			for _, lp in ipairs(originalParts) do
				if not liveByName[lp.Name] then
					liveByName[lp.Name] = lp
				end
			end

			local matchedCount = 0
			local exactMeshMatches = 0
			for _, sp in ipairs(srcParts) do
				local lp = liveByName[sp.Name]
				if lp then
					matchedCount += 1
					if lp:IsA("MeshPart") and sp:IsA("MeshPart") and lp.MeshId == sp.MeshId then
						exactMeshMatches += 1
					elseif not lp:IsA("MeshPart") and not sp:IsA("MeshPart") and (lp.Size - sp.Size).Magnitude < 0.08 then
						exactMeshMatches += 1
					end
				end
			end

			if matchedCount > 0 and exactMeshMatches >= math.max(1, math.floor(#srcParts * 0.7)) then
				for _, sp in ipairs(srcParts) do
					local lp = liveByName[sp.Name]
					if lp then
						applyStyleFromTemplatePart(root, lp, sp, useSnapshot)
					end
				end
				return originalParts
			else
				local liveAnchor = findAnchorPart(root, originalParts)
				local srcAnchor = findAnchorPart(skinDef.modelTemplate, srcParts)
				if liveAnchor and srcAnchor then
					for _, lp in ipairs(originalParts) do
						if useSnapshot then
							Snapshot.CapturePart(root, lp)
						end
						pcall(function()
							lp.Transparency = 1
							lp.LocalTransparencyModifier = 1
							lp.CastShadow = false
						end)
					end

					local overlayFolder = Instance.new("Folder")
					overlayFolder.Name = "__RushSkinVisual"
					if useSnapshot then
						Snapshot.TrackCreated(root, overlayFolder)
					else
						Snapshot.MarkRushAsset(overlayFolder)
					end
					overlayFolder.Parent = root

					local newVisualParts = {}
					local srcAnchorInv = srcAnchor.CFrame:Inverse()

					for _, sp in ipairs(srcParts) do
						local okClone, clonedPart = pcall(function()
							local wasArch = sp.Archivable
							if not wasArch then
								pcall(function() sp.Archivable = true end)
							end
							local c = sp:Clone()
							if not wasArch then
								pcall(function() sp.Archivable = wasArch end)
							end
							return c
						end)

						if okClone and clonedPart and clonedPart:IsA("BasePart") then
							for _, child in ipairs(clonedPart:GetDescendants()) do
								if child:IsA("BaseScript") or child:IsA("JointInstance") or child:IsA("WeldConstraint")
									or child:IsA("Sound") or child:IsA("Attachment") then
									pcall(function() child:Destroy() end)
								end
							end

							clonedPart.Anchored = not useSnapshot
							clonedPart.CanCollide = false
							clonedPart.Massless = true
							pcall(function()
								clonedPart.CanQuery = false
								clonedPart.CanTouch = false
								clonedPart.LocalTransparencyModifier = 0
							end)

							local attachTarget = liveByName[sp.Name] or liveAnchor
							local relCF = srcAnchorInv * sp.CFrame
							if attachTarget == liveAnchor then
								clonedPart.CFrame = liveAnchor.CFrame * relCF
							else
								clonedPart.CFrame = attachTarget.CFrame
							end

							if useSnapshot then
								Snapshot.TrackCreated(root, clonedPart)
							else
								Snapshot.MarkRushAsset(clonedPart)
							end
							clonedPart.Parent = overlayFolder

							if useSnapshot then
								local weld = Instance.new("WeldConstraint")
								weld.Name = "__RushSkinWeld"
								weld.Part0 = attachTarget
								weld.Part1 = clonedPart
								Snapshot.TrackCreated(root, weld)
								weld.Parent = clonedPart
							end

							table.insert(newVisualParts, clonedPart)
						end
					end

					if #newVisualParts > 0 then
						return newVisualParts
					end
				end
			end
		end
	end

	return originalParts
end

-- Applies a Curated / Custom / Generic WrapDef onto the specified BaseParts using RUSH WrapGroup (1/2/3) zones!
local function applyCustomWrapToParts(root, parts, wrapDef, useSnapshot, isInverted)
	if not wrapDef or #parts == 0 then
		return nil
	end

	-- Resolve optional MaterialService MaterialVariant (auto-matches BaseMaterial so it renders cleanly!)
	local resolvedMat = Wraps.ResolveMaterial(wrapDef.material)
	local resolvedVariant = ""
	if type(wrapDef.materialVariant) == "string" and wrapDef.materialVariant ~= "" and wrapDef.materialVariant ~= "None" then
		local mvInfo = Catalog.ResolveMaterialVariant(wrapDef.materialVariant)
		if mvInfo then
			resolvedMat = mvInfo.baseMaterial
			resolvedVariant = mvInfo.name
		else
			resolvedVariant = wrapDef.materialVariant
		end
	end

	local animPartEntries = {}
	local animTextures = {}

	for idx, part in ipairs(parts) do
		if part and part.Parent then
			if useSnapshot then
				Snapshot.CapturePart(root, part)
			end
			clearLivePartSurfaceForOverride(root, part, useSnapshot)

			local group = getPartWrapGroup(part)
			local col, refl, addTrans = Wraps.EvaluateGroup(wrapDef, Applier._animElapsed, idx, group, isInverted)

			if wrapDef.surfaceAppearance and part:IsA("MeshPart") then
				local ok, cloneSA = pcall(function()
					return wrapDef.surfaceAppearance:Clone()
				end)
				if ok and cloneSA then
					if useSnapshot then Snapshot.TrackCreated(root, cloneSA) else Snapshot.MarkRushAsset(cloneSA) end
					pcall(function() cloneSA.Color = col end)
					cloneSA.Parent = part
				end
				pcall(function()
					part.Color = col
					part.Reflectance = refl
				end)
			else
				-- Give Group 3 accent trim subtle metallic/neon polish on non-variant custom wraps
				local partMat = resolvedMat
				if resolvedVariant == "" and group == 3 and wrapDef.animated then
					partMat = Enum.Material.Neon
				end

				pcall(function()
					part.Material = partMat
				end)
				pcall(function()
					part.MaterialVariant = resolvedVariant
				end)
				pcall(function()
					part.Color = col
					part.Reflectance = refl
					if addTrans and addTrans > 0 then
						part.Transparency = math.clamp(math.max(part.Transparency, addTrans), 0, 0.88)
					end
				end)

				local normalizedTex = Wraps.NormalizeAssetId(wrapDef.textureId or "")
				if part:IsA("MeshPart") then
					pcall(function()
						part.TextureID = normalizedTex
					end)
				end

				local sm = part:FindFirstChildOfClass("SpecialMesh")
				if sm then
					if useSnapshot then
						Snapshot.CaptureMesh(root, sm)
					end
					pcall(function()
						sm.TextureId = normalizedTex
						sm.VertexColor = Vector3.new(col.R, col.G, col.B)
					end)
				end

				if wrapDef.textureTemplate then
					for _, face in ipairs(FACES) do
						local ok, tex = pcall(function()
							return wrapDef.textureTemplate:Clone()
						end)
						if ok and tex then
							pcall(function() tex.Face = face end)
							if useSnapshot then Snapshot.TrackCreated(root, tex) else Snapshot.MarkRushAsset(tex) end
							tex.Parent = part
							if tex:IsA("Texture") or tex:IsA("Decal") then
								table.insert(animTextures, tex)
							end
						end
					end
				elseif normalizedTex ~= "" then
					local tile = wrapDef.studsPerTile or 2.0
					for _, face in ipairs(FACES) do
						local tex = Instance.new("Texture")
						tex.Name = "__RushWrapTex_" .. face.Name
						tex.Face = face
						tex.Texture = normalizedTex
						tex.Color3 = col
						tex.StudsPerTileU = tile
						tex.StudsPerTileV = tile
						tex.Transparency = 0.08
						pcall(function()
							tex:SetAttribute("__RushCustomWrap", true)
						end)
						if useSnapshot then Snapshot.TrackCreated(root, tex) else Snapshot.MarkRushAsset(tex) end
						tex.Parent = part
						table.insert(animTextures, tex)
					end
				end
			end

			table.insert(animPartEntries, {
				part = part,
				group = group,
			})
		end
	end

	return {
		wrapDef = wrapDef,
		inverted = isInverted == true,
		parts = animPartEntries,
		textures = animTextures,
	}
end

-- Helper to statically pose a 3D Charm model on the ViewportFrame preview's CharmAttachment
local function attachPreviewCharm(wrapper, charmDef)
	if not wrapper or not charmDef or not charmDef.modelTemplate then
		return
	end
	local charmAtt = wrapper:FindFirstChild("CharmAttachment", true)
	if not charmAtt or not charmAtt:IsA("Attachment") then
		return
	end
	local ok, clone = pcall(function()
		return charmDef.modelTemplate:Clone()
	end)
	if not ok or not clone then
		return
	end

	local charmFolder = Instance.new("Folder")
	charmFolder.Name = "Charm"
	Snapshot.MarkRushAsset(charmFolder)

	local parts = {}
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("Sound") then
			pcall(function() d:Destroy() end)
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			pcall(function()
				d.CanQuery = false
				d.CanTouch = false
			end)
			table.insert(parts, d)
		end
	end

	if #parts == 0 then
		pcall(function() clone:Destroy() end)
		charmFolder:Destroy()
		return
	end

	local pivotCF = (clone:IsA("Model") and clone:GetPivot()) or parts[1].CFrame
	local targetCF = charmAtt.WorldCFrame * CFrame.new(0, -0.18, 0)
	local delta = targetCF * pivotCF:Inverse()
	for _, p in ipairs(parts) do
		p.CFrame = delta * p.CFrame
	end

	clone.Parent = charmFolder
	charmFolder.Parent = wrapper
end

-- Preview cleanup callback (stops native RUSH WrapApplier FrameLoop before ViewportFrame destroys preview clone!)
function Applier.BeforeClearPreviewModel(wrapper)
	if wrapper and Catalog.IsRushNative() then
		RushAdapter.ClearNativeWrapOnModel(wrapper)
	end
end

-- Applies Skin + Wrap + Optional 3D Charm onto a ViewportFrame preview model.
-- Returns { { part = BasePart, group = number } } for animated custom wrap updates (or {} if handled natively).
function Applier.ApplyToPreviewModel(wrapper, skinDef, wrapDef, opts)
	if not wrapper then
		return {}
	end
	opts = opts or {}
	local isInverted = opts.wrapInverted == true

	if Catalog.IsRushNative() then
		RushAdapter.ClearNativeWrapOnModel(wrapper)
	end

	-- Note: for RUSH skins, Preview already cloned skinDef.modelTemplate directly!
	local visualParts
	if skinDef and skinDef.meta and skinDef.meta.isRushSkin then
		visualParts = collectWeaponVisualParts(wrapper, false)
	else
		visualParts = applyGenericSkinToRoot(wrapper, skinDef, false)
	end

	-- Attach 3D charm preview if selected (before wrap so Charm folder is cleanly excluded)
	if opts.charmDef then
		pcall(attachPreviewCharm, wrapper, opts.charmDef)
	end

	if wrapDef then
		-- Native RUSH Game Wrap -> render using RUSH's exact WrapApplier engine!
		if wrapDef.meta and wrapDef.meta.isRushWrap and Catalog.IsRushNative() then
			-- Find actual weapon Model inside wrapper (Preview wraps clone inside wrapper)
			local targetModel = wrapper:FindFirstChildOfClass("Model") or wrapper
			RushAdapter.ApplyNativeWrapToPreview(targetModel, wrapDef, isInverted)
			return {}
		else
			local binding = applyCustomWrapToParts(wrapper, visualParts, wrapDef, false, isInverted)
			return (binding and binding.parts) or {}
		end
	end

	return {}
end

-- Resolves effective skinId, wrapId, wrapInverted, charmId for a weaponId
function Applier.ResolveLoadout(weaponId)
	local entry = weaponId and Applier._loadouts[weaponId]
	local skinId = (entry and entry.skinId) or nil
	local wrapId = (entry and entry.wrapId) or nil
	local wrapInverted = (entry and entry.wrapInverted == true) or false
	local charmId = (entry and entry.charmId) or nil

	if (not wrapId or wrapId == "" or wrapId == "none") and Applier._applyWrapToAll then
		wrapId = Applier._globalWrapId
		wrapInverted = Applier._globalWrapInverted
	end
	if skinId == "default" or skinId == "" then
		skinId = nil
	end
	if wrapId == "none" or wrapId == "" then
		wrapId = nil
	end
	if charmId == "none" or charmId == "" then
		charmId = nil
	end

	return skinId, wrapId, wrapInverted, charmId
end

function Applier.HasAnyActiveCosmetics()
	if Applier._applyWrapToAll and Applier._globalWrapId and Applier._globalWrapId ~= "" and Applier._globalWrapId ~= "none" then
		return true
	end
	for _, entry in pairs(Applier._loadouts) do
		if (entry.skinId and entry.skinId ~= "" and entry.skinId ~= "default")
			or (entry.wrapId and entry.wrapId ~= "" and entry.wrapId ~= "none")
			or (entry.charmId and entry.charmId ~= "" and entry.charmId ~= "none") then
			return true
		end
	end
	return false
end

function Applier.GetActiveSummaryText()
	if Applier._applyWrapToAll and Applier._globalWrapId then
		local w = Catalog.GetWrapById(Applier._globalWrapId)
		return "All: " .. (w and w.name or Applier._globalWrapId)
	end
	local count = 0
	for _, entry in pairs(Applier._loadouts) do
		if (entry.skinId and entry.skinId ~= "default")
			or (entry.wrapId and entry.wrapId ~= "none")
			or (entry.charmId and entry.charmId ~= "none") then
			count += 1
		end
	end
	if count > 0 then
		return string.format("%d Weapon%s", count, count == 1 and "" or "s")
	end
	return nil
end

function Applier._notifyChanged()
	if type(Applier._onStateChanged) == "function" then
		pcall(Applier._onStateChanged)
	end
end

function Applier._syncFistsCoordinationAttr()
	local lp = Players.LocalPlayer
	if not lp then
		return
	end
	local _, fistsWrapId = Applier.ResolveLoadout("Fists")
	local fistsWrapDef = fistsWrapId and Catalog.GetWrapById(fistsWrapId) or nil
	local hasCustomFistsWrap = fistsWrapDef ~= nil and not (fistsWrapDef.meta and fistsWrapDef.meta.isRushWrap)
	pcall(function()
		lp:SetAttribute("__RushFistsWrapActive", hasCustomFistsWrap and true or nil)
	end)
	RushAdapter.RestoreIdentity()
end

-- Pushes native RUSH attributes for a weapon (Skin, Wrap, Invert, Charm) strictly client-only!
function Applier._syncRushAttributesForWeapon(weaponId)
	if not Catalog.IsRushNative() or not weaponId then
		return
	end
	local entry = Applier._loadouts[weaponId]
	local skinId, wrapId, wrapInverted, charmId = Applier.ResolveLoadout(weaponId)

	-- Only modify attributes when this weapon has an explicit Rush setting or global wrap
	local hasAny = (skinId ~= nil) or (wrapId ~= nil) or (charmId ~= nil) or (entry ~= nil)
	if not hasAny then
		return
	end

	local skinDef = skinId and Catalog.GetSkinById(weaponId, skinId) or nil
	local wrapDef = wrapId and Catalog.GetWrapById(wrapId) or nil
	local charmDef = charmId and Catalog.GetCharmById(charmId) or nil

	if entry and entry._skinTouched then
		RushAdapter.ApplyNativeSkin(weaponId, skinDef)
	end
	if entry and entry._charmTouched then
		RushAdapter.ApplyNativeCharm(weaponId, charmDef)
	end
	if (entry and entry._wrapTouched) or Applier._applyWrapToAll then
		RushAdapter.ApplyNativeWrap(weaponId, wrapDef, wrapInverted)
	end
end

function Applier._ensureAnimationLoop()
	local hasAnimated = false
	for _ in pairs(Applier._animatedBindings) do
		hasAnimated = true
		break
	end

	if hasAnimated and not Applier._animConn then
		Applier._animConn = RunService.RenderStepped:Connect(function(dt)
			Applier._animElapsed += dt
			local deadRoots = nil

			for root, binding in pairs(Applier._animatedBindings) do
				if not root or not root.Parent or not root:IsDescendantOf(game) then
					deadRoots = deadRoots or {}
					table.insert(deadRoots, root)
				else
					local wrapDef = binding.wrapDef
					local inv = binding.inverted
					for idx, item in ipairs(binding.parts) do
						local part = item.part
						if part and part.Parent then
							local col, refl = Wraps.EvaluateGroup(wrapDef, Applier._animElapsed, idx, item.group, inv)
							part.Color = col
							part.Reflectance = refl
							local sm = part:FindFirstChildOfClass("SpecialMesh")
							if sm then
								sm.VertexColor = Vector3.new(col.R, col.G, col.B)
							end
						end
					end
					if #binding.textures > 0 then
						local col = Wraps.EvaluateGroup(wrapDef, Applier._animElapsed, 1, 1, inv)
						for _, tex in ipairs(binding.textures) do
							if tex and tex.Parent then
								tex.Color3 = col
							end
						end
					end
				end
			end

			if deadRoots then
				for _, r in ipairs(deadRoots) do
					Applier._animatedBindings[r] = nil
					Applier._activeRoots[r] = nil
					Applier._disconnectRoot(r)
				end
				Snapshot.PruneDestroyed()
				Applier._ensureAnimationLoop()
			end
		end)
	elseif not hasAnimated and Applier._animConn then
		pcall(function()
			Applier._animConn:Disconnect()
		end)
		Applier._animConn = nil
	end
end

function Applier._disconnectRoot(root)
	local conns = Applier._rootConns[root]
	if conns then
		for _, c in ipairs(conns) do
			pcall(function() c:Disconnect() end)
		end
		Applier._rootConns[root] = nil
	end
end

function Applier._identifyWeaponRoot(root)
	if not root then
		return nil
	end
	local adapter = Catalog._adapter
	if adapter and type(adapter.IdentifyRoot) == "function" then
		local ok, weaponId = pcall(adapter.IdentifyRoot, root, Catalog)
		if ok and weaponId then
			return weaponId
		end
	end

	local attrName = nil
	pcall(function()
		attrName = root:GetAttribute("WeaponName") or root:GetAttribute("ItemName") or root:GetAttribute("Weapon") or root:GetAttribute("GunName")
	end)
	local rawName = (type(attrName) == "string" and attrName ~= "") and attrName or root.Name
	local cleaned = tostring(rawName):gsub("[Vv]iew[Mm]odel", ""):gsub("^[%s_%-]+", ""):gsub("[%s_%-]+$", "")
	if cleaned == "" then
		return nil
	end
	local normalized = Catalog.NormalizeId(cleaned)
	if Catalog.GetWeaponById(normalized) then
		return normalized
	end
	for _, w in ipairs(Catalog.GetWeapons()) do
		local nw = Catalog.NormalizeId(w.id)
		if nw ~= "equipped_current" and (string.find(normalized, nw, 1, true) or string.find(nw, normalized, 1, true)) then
			return w.id
		end
	end
	return normalized
end

-- Applies custom/curated wraps (and generic skin swaps) onto a live weapon/viewmodel root.
-- For native RUSH skins/wraps/charms, native LocalPlayer attributes + WrapViewmodelClient handle rendering!
function Applier.ApplyToLiveRoot(root, weaponId)
	if not root or not root.Parent or not root:IsDescendantOf(game) then
		return false
	end
	if Applier._applyingRoots[root] then
		return false
	end

	weaponId = weaponId or Applier._identifyWeaponRoot(root)
	if not weaponId then
		return false
	end

	local skinId, wrapId, wrapInverted = Applier.ResolveLoadout(weaponId)
	if not skinId and not wrapId then
		local fbSkin, fbWrap, fbInv = Applier.ResolveLoadout("equipped_current")
		skinId = fbSkin
		wrapId = fbWrap
		wrapInverted = fbInv
	end

	local skinDef = skinId and Catalog.GetSkinById(weaponId, skinId) or nil
	local wrapDef = wrapId and Catalog.GetWrapById(wrapId) or nil

	local needsGenericSkin = skinDef ~= nil and not (skinDef.meta and skinDef.meta.isRushSkin and Catalog.IsRushNative())
	local needsCustomWrap = wrapDef ~= nil and not (wrapDef.meta and wrapDef.meta.isRushWrap and Catalog.IsRushNative())

	Applier._applyingRoots[root] = true

	-- Always restore any previous Rush custom snapshot on this root first
	Applier._animatedBindings[root] = nil
	if Snapshot.HasSnapshot(root) then
		Snapshot.RestoreRoot(root)
	end

	if not needsGenericSkin and not needsCustomWrap then
		Applier._activeRoots[root] = nil
		Applier._disconnectRoot(root)
		Applier._applyingRoots[root] = nil
		Applier._ensureAnimationLoop()
		return false
	end

	-- Clear any lingering RUSH native WrapApplier animations before painting our custom wrap
	if needsCustomWrap and Catalog.IsRushNative() then
		RushAdapter.ClearNativeWrapOnModel(root)
	end

	local ok, err = pcall(function()
		local targetParts = needsGenericSkin and applyGenericSkinToRoot(root, skinDef, true) or collectWeaponVisualParts(root, false)
		if needsCustomWrap and #targetParts > 0 then
			local binding = applyCustomWrapToParts(root, targetParts, wrapDef, true, wrapInverted)
			if binding and wrapDef.animated and #binding.parts > 0 then
				Applier._animatedBindings[root] = binding
			end
		end
	end)

	if not ok then
		warn("[Rush Skins] ApplyToLiveRoot error:", err)
	end

	Applier._activeRoots[root] = {
		weaponId = weaponId,
		skinId = skinId,
		wrapId = wrapId,
	}

	if not Applier._rootConns[root] then
		local conns = {}
		table.insert(conns, root.AncestryChanged:Connect(function(_, newParent)
			if not newParent then
				Applier._animatedBindings[root] = nil
				Applier._activeRoots[root] = nil
				Applier._disconnectRoot(root)
				Snapshot.PruneDestroyed()
				Applier._ensureAnimationLoop()
			end
		end))
		Applier._rootConns[root] = conns
	end

	Applier._applyingRoots[root] = nil
	Applier._ensureAnimationLoop()
	return ok
end

function Applier.ReapplyAllLive()
	Snapshot.PruneDestroyed()

	local candidates = {}
	local seen = {}
	local function addCandidate(inst, forcedWeaponId)
		if not inst or seen[inst] or Snapshot.IsRushAsset(inst) then
			return
		end
		seen[inst] = true
		table.insert(candidates, { root = inst, weaponId = forcedWeaponId })
	end

	local adapter = Catalog._adapter
	if adapter and type(adapter.GetLiveWeaponRoots) == "function" then
		local ok, list = pcall(adapter.GetLiveWeaponRoots, Catalog)
		if ok and type(list) == "table" then
			for _, item in ipairs(list) do
				if typeof(item) == "Instance" then
					addCandidate(item, nil)
				elseif type(item) == "table" and item.root then
					addCandidate(item.root, item.weaponId)
				end
			end
		end
	end

	if not Catalog.IsRushNative() then
		local cam = Workspace.CurrentCamera
		if cam then
			for _, child in ipairs(cam:GetChildren()) do
				if child:IsA("Model") or child:IsA("Folder") then
					addCandidate(child, nil)
				end
			end
		end

		local lp = Players.LocalPlayer
		local char = lp and lp.Character
		if char then
			for _, child in ipairs(char:GetChildren()) do
				if child:IsA("Tool") then
					addCandidate(child, nil)
				elseif child:IsA("Model") and not matchesAnyKeyword(child.Name, EXCLUDED_ARM_KEYWORDS) then
					if child:FindFirstChildOfClass("BasePart") or child:FindFirstChildOfClass("MeshPart") then
						addCandidate(child, nil)
					end
				end
			end
		end
	end

	local appliedCount = 0
	for _, entry in ipairs(candidates) do
		if Applier.ApplyToLiveRoot(entry.root, entry.weaponId) then
			appliedCount += 1
		end
	end

	return appliedCount
end

-- Public Loadout Setters
function Applier.SetWeaponSkin(weaponId, skinId)
	if not weaponId then
		return
	end
	Applier._loadouts[weaponId] = Applier._loadouts[weaponId] or {}
	local entry = Applier._loadouts[weaponId]
	entry.skinId = (skinId and skinId ~= "default" and skinId ~= "") and skinId or nil
	entry._skinTouched = true

	if Catalog.IsRushNative() then
		local skinDef = entry.skinId and Catalog.GetSkinById(weaponId, entry.skinId) or nil
		RushAdapter.ApplyNativeSkin(weaponId, skinDef)
		-- Follow-up custom wrap reapply if this weapon has a custom/curated wrap
		task.delay(0.36, function()
			if Applier._watching then
				Applier.ReapplyAllLive()
			end
		end)
	end
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.SetWeaponWrap(weaponId, wrapId, wrapInverted)
	if not weaponId then
		return
	end
	Applier._loadouts[weaponId] = Applier._loadouts[weaponId] or {}
	local entry = Applier._loadouts[weaponId]
	entry.wrapId = (wrapId and wrapId ~= "none" and wrapId ~= "") and wrapId or nil
	if wrapInverted ~= nil then
		entry.wrapInverted = wrapInverted == true
	end
	entry._wrapTouched = true

	if Catalog.IsRushNative() then
		local wrapDef = entry.wrapId and Catalog.GetWrapById(entry.wrapId) or nil
		-- Clear any previous custom wrap first if switching to a RUSH native wrap
		if wrapDef and wrapDef.meta and wrapDef.meta.isRushWrap then
			for root, info in pairs(Applier._activeRoots) do
				if info.weaponId == weaponId then
					Applier._animatedBindings[root] = nil
					Snapshot.RestoreRoot(root)
					Applier._activeRoots[root] = nil
				end
			end
		end
		RushAdapter.ApplyNativeWrap(weaponId, wrapDef, entry.wrapInverted == true)
	end
	Applier._syncFistsCoordinationAttr()
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.SetWeaponWrapInverted(weaponId, isInverted)
	if not weaponId then
		return
	end
	if Applier._applyWrapToAll then
		Applier._globalWrapInverted = isInverted == true
		if Catalog.IsRushNative() and Applier._globalWrapId then
			local wrapDef = Catalog.GetWrapById(Applier._globalWrapId)
			for _, w in ipairs(Catalog.GetWeapons()) do
				RushAdapter.ApplyNativeWrap(w.id, wrapDef, Applier._globalWrapInverted)
			end
		end
		Applier.ReapplyAllLive()
		Applier._notifyChanged()
		return
	end

	Applier._loadouts[weaponId] = Applier._loadouts[weaponId] or {}
	local entry = Applier._loadouts[weaponId]
	entry.wrapInverted = isInverted == true
	entry._wrapTouched = true

	if Catalog.IsRushNative() then
		local _, wrapId = Applier.ResolveLoadout(weaponId)
		local wrapDef = wrapId and Catalog.GetWrapById(wrapId) or nil
		RushAdapter.ApplyNativeWrap(weaponId, wrapDef, entry.wrapInverted)
	end
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.SetWeaponCharm(weaponId, charmId)
	if not weaponId then
		return
	end
	Applier._loadouts[weaponId] = Applier._loadouts[weaponId] or {}
	local entry = Applier._loadouts[weaponId]
	entry.charmId = (charmId and charmId ~= "none" and charmId ~= "") and charmId or nil
	entry._charmTouched = true

	if Catalog.IsRushNative() then
		local charmDef = entry.charmId and Catalog.GetCharmById(entry.charmId) or nil
		RushAdapter.ApplyNativeCharm(weaponId, charmDef)
		task.delay(0.36, function()
			if Applier._watching then
				Applier.ReapplyAllLive()
			end
		end)
	end
	Applier._notifyChanged()
end

function Applier.SetWeaponLoadout(weaponId, skinId, wrapId, wrapInverted, charmId)
	if not weaponId then
		return
	end
	Applier._loadouts[weaponId] = {
		skinId = (skinId and skinId ~= "default" and skinId ~= "") and skinId or nil,
		wrapId = (wrapId and wrapId ~= "none" and wrapId ~= "") and wrapId or nil,
		wrapInverted = wrapInverted == true,
		charmId = (charmId and charmId ~= "none" and charmId ~= "") and charmId or nil,
		_skinTouched = true,
		_wrapTouched = true,
		_charmTouched = (charmId ~= nil),
	}
	if Catalog.IsRushNative() then
		Applier._syncRushAttributesForWeapon(weaponId)
		task.delay(0.36, function()
			if Applier._watching then
				Applier.ReapplyAllLive()
			end
		end)
	end
	Applier._syncFistsCoordinationAttr()
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.SetGlobalWrap(wrapId, enabled, wrapInverted)
	if enabled == nil then
		enabled = (wrapId ~= nil and wrapId ~= "" and wrapId ~= "none")
	end
	Applier._applyWrapToAll = enabled == true
	Applier._globalWrapId = (wrapId and wrapId ~= "" and wrapId ~= "none") and wrapId or nil
	if wrapInverted ~= nil then
		Applier._globalWrapInverted = wrapInverted == true
	end

	if Applier._applyWrapToAll and Applier._globalWrapId then
		for _, entry in pairs(Applier._loadouts) do
			entry.wrapId = nil
		end
		if Catalog.IsRushNative() then
			local wrapDef = Catalog.GetWrapById(Applier._globalWrapId)
			if wrapDef and wrapDef.meta and wrapDef.meta.isRushWrap then
				-- Switching to a native game wrap globally -> restore custom snapshots first
				table.clear(Applier._animatedBindings)
				Snapshot.RestoreAll()
				table.clear(Applier._activeRoots)
			end
			for _, w in ipairs(Catalog.GetWeapons()) do
				RushAdapter.ApplyNativeWrap(w.id, wrapDef, Applier._globalWrapInverted)
			end
		end
	elseif not Applier._applyWrapToAll and Catalog.IsRushNative() then
		-- Turning off Global Wrap: re-sync per-weapon wraps or restore untouched weapons
		for _, w in ipairs(Catalog.GetWeapons()) do
			local entry = Applier._loadouts[w.id]
			if entry and entry.wrapId then
				RushAdapter.ApplyNativeWrap(w.id, Catalog.GetWrapById(entry.wrapId), entry.wrapInverted == true)
			else
				RushAdapter._restoreAttr(RushAdapter._getAttrName("wrap", w.id))
				RushAdapter._restoreAttr(RushAdapter._getAttrName("invert", w.id))
			end
		end
	end

	Applier._syncFistsCoordinationAttr()
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.UpdateCustomStudioConfig(cfg)
	Applier._customStudioCfg = Wraps.DeserializeCustomStudioConfig(cfg)
	Catalog.SetCustomStudioWrap(Applier._customStudioCfg)
	local usesCustom = (Applier._applyWrapToAll and Applier._globalWrapId == "custom_studio")
	if not usesCustom then
		for _, entry in pairs(Applier._loadouts) do
			if entry.wrapId == "custom_studio" then
				usesCustom = true
				break
			end
		end
	end
	if usesCustom then
		Applier.ReapplyAllLive()
	end
end

function Applier.GetCustomStudioConfig()
	return Applier._customStudioCfg
end

function Applier.GetLoadoutForWeapon(weaponId)
	local entry = weaponId and Applier._loadouts[weaponId]
	return {
		skinId = (entry and entry.skinId) or "default",
		wrapId = (entry and entry.wrapId) or "none",
		wrapInverted = (entry and entry.wrapInverted == true) or false,
		charmId = (entry and entry.charmId) or "none",
	}
end

function Applier.GetAllLoadouts()
	return Applier._loadouts, Applier._applyWrapToAll, Applier._globalWrapId, Applier._globalWrapInverted
end

function Applier.ResetWeapon(weaponId)
	if not weaponId then
		return
	end
	Applier._loadouts[weaponId] = nil

	for root, info in pairs(Applier._activeRoots) do
		if info.weaponId == weaponId then
			Applier._animatedBindings[root] = nil
			Snapshot.RestoreRoot(root)
			Applier._activeRoots[root] = nil
			Applier._disconnectRoot(root)
		end
	end

	if Catalog.IsRushNative() then
		RushAdapter.RestoreWeaponAttributes(weaponId)
		if Applier._applyWrapToAll and Applier._globalWrapId then
			local gDef = Catalog.GetWrapById(Applier._globalWrapId)
			RushAdapter.ApplyNativeWrap(weaponId, gDef, Applier._globalWrapInverted)
		end
	end

	if Applier._applyWrapToAll and Applier._globalWrapId then
		Applier.ReapplyAllLive()
	end

	Applier._syncFistsCoordinationAttr()
	Applier._ensureAnimationLoop()
	Applier._notifyChanged()
end

function Applier.ResetAll()
	table.clear(Applier._loadouts)
	Applier._applyWrapToAll = false
	Applier._globalWrapId = nil
	Applier._globalWrapInverted = false
	table.clear(Applier._animatedBindings)
	table.clear(Applier._activeRoots)

	for root in pairs(Applier._rootConns) do
		Applier._disconnectRoot(root)
	end

	Snapshot.RestoreAll()
	if Catalog.IsRushNative() then
		RushAdapter.RestoreAllAttributes()
	end

	Applier._syncFistsCoordinationAttr()
	Applier._ensureAnimationLoop()
	Applier._notifyChanged()
end

-- Live Viewmodel / Character / RUSH Event Watchers
function Applier._bindCamera(cam)
	for _, c in ipairs(Applier._cameraConns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(Applier._cameraConns)

	if not cam then
		return
	end

	table.insert(Applier._cameraConns, cam.ChildAdded:Connect(function(child)
		if Snapshot.IsRushAsset(child) then
			return
		end
		if child:IsA("Model") or child:IsA("Folder") then
			task.defer(function()
				if Applier._watching and child and child.Parent == cam then
					Applier.ReapplyAllLive()
				end
			end)
			task.delay(0.36, function()
				if Applier._watching and Applier.HasAnyActiveCosmetics() then
					Applier.ReapplyAllLive()
				end
			end)
		end
	end))

	table.insert(Applier._cameraConns, cam.ChildRemoved:Connect(function(child)
		if Applier._activeRoots[child] then
			Applier._animatedBindings[child] = nil
			Applier._activeRoots[child] = nil
			Applier._disconnectRoot(child)
			Snapshot.PruneDestroyed()
			Applier._ensureAnimationLoop()
		end
	end))
end

function Applier._bindCharacter(char)
	for _, c in ipairs(Applier._charConns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(Applier._charConns)

	if not char then
		return
	end

	table.insert(Applier._charConns, char.ChildAdded:Connect(function(child)
		if Snapshot.IsRushAsset(child) then
			return
		end
		if child:IsA("Tool") or child:IsA("Model") then
			task.defer(function()
				if Applier._watching and child and child.Parent == char then
					Applier.ReapplyAllLive()
				end
			end)
		end
	end))

	table.insert(Applier._charConns, char.ChildRemoved:Connect(function(child)
		if Applier._activeRoots[child] then
			Applier._animatedBindings[child] = nil
			Applier._activeRoots[child] = nil
			Applier._disconnectRoot(child)
			Snapshot.PruneDestroyed()
			Applier._ensureAnimationLoop()
		end
	end))
end

function Applier.StartWatching()
	if Applier._watching then
		return
	end
	Applier._watching = true

	Applier._bindCamera(Workspace.CurrentCamera)
	table.insert(Applier._connections, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		Applier._bindCamera(Workspace.CurrentCamera)
		task.defer(function()
			if Applier._watching then
				Applier.ReapplyAllLive()
			end
		end)
	end))

	local lp = Players.LocalPlayer
	if lp then
		if lp.Character then
			Applier._bindCharacter(lp.Character)
		end
		table.insert(Applier._connections, lp.CharacterAdded:Connect(function(newChar)
			Applier._bindCharacter(newChar)
			task.delay(0.35, function()
				if Applier._watching then
					Applier.ReapplyAllLive()
				end
			end)
		end))
	end

	local adapter = Catalog._adapter
	if adapter and type(adapter.StartWatch) == "function" then
		local ok, extraConns = pcall(adapter.StartWatch, Applier, Catalog)
		if ok and type(extraConns) == "table" then
			for _, conn in ipairs(extraConns) do
				table.insert(Applier._connections, conn)
			end
		end
	end
end

function Applier.StopWatching()
	Applier._watching = false
	for _, c in ipairs(Applier._connections) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(Applier._connections)

	for _, c in ipairs(Applier._cameraConns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(Applier._cameraConns)

	for _, c in ipairs(Applier._charConns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(Applier._charConns)

	for root in pairs(Applier._rootConns) do
		Applier._disconnectRoot(root)
	end

	if Applier._animConn then
		pcall(function() Applier._animConn:Disconnect() end)
		Applier._animConn = nil
	end
	RushAdapter.RestoreIdentity()
end

-- Config Serialization for window:RegisterConfigKey
function Applier.ExportConfig()
	local serializedLoadouts = {}
	for wId, entry in pairs(Applier._loadouts) do
		if entry.skinId or entry.wrapId or entry.charmId or entry.wrapInverted then
			serializedLoadouts[wId] = {
				skinId = entry.skinId,
				wrapId = entry.wrapId,
				wrapInverted = entry.wrapInverted == true,
				charmId = entry.charmId,
			}
		end
	end
	return {
		loadouts = serializedLoadouts,
		applyWrapToAll = Applier._applyWrapToAll,
		globalWrapId = Applier._globalWrapId,
		globalWrapInverted = Applier._globalWrapInverted,
		customStudio = Wraps.SerializeCustomStudioConfig(Applier._customStudioCfg),
	}
end

function Applier.ImportConfig(data)
	if type(data) ~= "table" then
		return
	end
	if type(data.customStudio) == "table" then
		Applier._customStudioCfg = Wraps.DeserializeCustomStudioConfig(data.customStudio)
		Catalog.SetCustomStudioWrap(Applier._customStudioCfg)
	end

	table.clear(Applier._loadouts)
	if type(data.loadouts) == "table" then
		for wId, entry in pairs(data.loadouts) do
			if type(wId) == "string" and type(entry) == "table" then
				Applier._loadouts[wId] = {
					skinId = type(entry.skinId) == "string" and entry.skinId or nil,
					wrapId = type(entry.wrapId) == "string" and entry.wrapId or nil,
					wrapInverted = entry.wrapInverted == true,
					charmId = type(entry.charmId) == "string" and entry.charmId or nil,
					_skinTouched = entry.skinId ~= nil,
					_wrapTouched = entry.wrapId ~= nil or entry.wrapInverted == true,
					_charmTouched = entry.charmId ~= nil,
				}
			end
		end
	end

	Applier._applyWrapToAll = data.applyWrapToAll == true
	Applier._globalWrapId = type(data.globalWrapId) == "string" and data.globalWrapId or nil
	Applier._globalWrapInverted = data.globalWrapInverted == true

	if Catalog.IsRushNative() then
		for wId in pairs(Applier._loadouts) do
			Applier._syncRushAttributesForWeapon(wId)
		end
		if Applier._applyWrapToAll and Applier._globalWrapId then
			local gDef = Catalog.GetWrapById(Applier._globalWrapId)
			for _, w in ipairs(Catalog.GetWeapons()) do
				RushAdapter.ApplyNativeWrap(w.id, gDef, Applier._globalWrapInverted)
			end
		end
	end

	Applier._syncFistsCoordinationAttr()
	Applier.ReapplyAllLive()
	Applier._notifyChanged()
end

function Applier.Cleanup()
	Applier.StopWatching()
	Applier.ResetAll()
	Applier._onStateChanged = nil
end

return Applier
