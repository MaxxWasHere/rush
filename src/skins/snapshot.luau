-- Rush Client-Only Skin & Wrap Changer
-- Module: skins/snapshot.luau
-- Captures exact original visual state of client weapon/viewmodel instances before modification
-- and guarantees 100% clean restoration on Reset Weapon, Reset All, or Cleanup.
-- STRICTLY CLIENT-ONLY.

local Snapshot = {}

local RUSH_TAG_ATTR = "__RushSkinAsset"

-- Map: [Instance root] -> record
local records = {}

local function getOrCreateRecord(root)
	local rec = records[root]
	if not rec then
		rec = {
			root = root,
			parts = {},
			meshes = {},
			decals = {},
			surfaceAppearances = {},
			parkedChildren = {},
			parkedSet = {},
			createdInstances = {},
		}
		records[root] = rec
	end
	return rec
end

function Snapshot.IsRushAsset(inst)
	if not inst then
		return false
	end
	local ok, val = pcall(function()
		return inst:GetAttribute(RUSH_TAG_ATTR)
	end)
	return ok and val == true
end

function Snapshot.MarkRushAsset(inst)
	if not inst then
		return
	end
	pcall(function()
		inst:SetAttribute(RUSH_TAG_ATTR, true)
	end)
end

function Snapshot.HasSnapshot(root)
	return records[root] ~= nil
end

function Snapshot.CapturePart(root, part)
	if not root or not part or Snapshot.IsRushAsset(part) then
		return
	end
	local rec = getOrCreateRecord(root)
	if rec.parts[part] then
		return
	end

	local snap = {
		Color = part.Color,
		Material = part.Material,
		Reflectance = part.Reflectance,
		Transparency = part.Transparency,
		LocalTransparencyModifier = part.LocalTransparencyModifier,
		CastShadow = part.CastShadow,
		HasMaterialVariant = false,
		MaterialVariant = "",
		HasTextureID = false,
		TextureID = "",
	}

	local okMV, mv = pcall(function()
		return part.MaterialVariant
	end)
	if okMV and type(mv) == "string" then
		snap.HasMaterialVariant = true
		snap.MaterialVariant = mv
	end

	if part:IsA("MeshPart") then
		local okTex, tex = pcall(function()
			return part.TextureID
		end)
		if okTex and type(tex) == "string" then
			snap.HasTextureID = true
			snap.TextureID = tex
		end
	end

	rec.parts[part] = snap
end

function Snapshot.CaptureMesh(root, mesh)
	if not root or not mesh or Snapshot.IsRushAsset(mesh) then
		return
	end
	local rec = getOrCreateRecord(root)
	if rec.meshes[mesh] then
		return
	end

	local snap = {}
	pcall(function()
		snap.TextureId = mesh.TextureId
		snap.VertexColor = mesh.VertexColor
		snap.Scale = mesh.Scale
		snap.Offset = mesh.Offset
	end)
	rec.meshes[mesh] = snap
end

function Snapshot.CaptureDecal(root, decal)
	if not root or not decal or Snapshot.IsRushAsset(decal) then
		return
	end
	local rec = getOrCreateRecord(root)
	if rec.decals[decal] then
		return
	end

	local snap = {
		Transparency = decal.Transparency,
		Color3 = decal.Color3,
		Texture = decal.Texture,
	}
	if decal:IsA("Texture") then
		snap.StudsPerTileU = decal.StudsPerTileU
		snap.StudsPerTileV = decal.StudsPerTileV
	end
	rec.decals[decal] = snap
end

function Snapshot.CaptureSurfaceAppearance(root, sa)
	if not root or not sa or Snapshot.IsRushAsset(sa) then
		return
	end
	local rec = getOrCreateRecord(root)
	if rec.surfaceAppearances[sa] then
		return
	end

	local snap = {
		HasColor = false,
		Color = Color3.new(1, 1, 1),
	}
	local okColor, colorVal = pcall(function()
		return sa.Color
	end)
	if okColor and typeof(colorVal) == "Color3" then
		snap.HasColor = true
		snap.Color = colorVal
	end
	rec.surfaceAppearances[sa] = snap
end

-- Temporarily detaches an original child (e.g., SurfaceAppearance, Texture, Decal) so it does not
-- fight with an applied client wrap or skin, preserving all read-only maps for exact restoration.
function Snapshot.ParkChild(root, child)
	if not root or not child or Snapshot.IsRushAsset(child) then
		return
	end
	local originalParent = child.Parent
	if not originalParent then
		return
	end
	local rec = getOrCreateRecord(root)
	if rec.parkedSet[child] then
		return
	end
	rec.parkedSet[child] = true
	table.insert(rec.parkedChildren, {
		instance = child,
		parent = originalParent,
	})
	pcall(function()
		child.Parent = nil
	end)
end

-- Tracks any Rush-created visual object (SurfaceAppearance, Texture, cloned mesh part, Weld)
-- so RestoreRoot/RestoreAll destroys it cleanly without leaving orphaned instances behind.
function Snapshot.TrackCreated(root, inst)
	if not root or not inst then
		return inst
	end
	Snapshot.MarkRushAsset(inst)
	local rec = getOrCreateRecord(root)
	table.insert(rec.createdInstances, inst)
	return inst
end

function Snapshot.RestoreRoot(root)
	local rec = records[root]
	if not rec then
		return false
	end
	records[root] = nil

	-- 1. Destroy every instance created by Rush under this root
	for i = #rec.createdInstances, 1, -1 do
		local created = rec.createdInstances[i]
		if created then
			pcall(function()
				created:Destroy()
			end)
		end
	end

	-- 2. Re-attach any parked original children (e.g. original SurfaceAppearances / Textures)
	for i = #rec.parkedChildren, 1, -1 do
		local entry = rec.parkedChildren[i]
		if entry and entry.instance and entry.parent then
			pcall(function()
				if entry.parent:IsDescendantOf(game) then
					entry.instance.Parent = entry.parent
				end
			end)
		end
	end

	-- 3. Restore SurfaceAppearance tint overrides
	for sa, snap in pairs(rec.surfaceAppearances) do
		if sa and snap.HasColor then
			pcall(function()
				sa.Color = snap.Color
			end)
		end
	end

	-- 4. Restore Texture / Decal properties
	for decal, snap in pairs(rec.decals) do
		if decal then
			pcall(function()
				decal.Transparency = snap.Transparency
				decal.Color3 = snap.Color3
				decal.Texture = snap.Texture
				if decal:IsA("Texture") then
					if snap.StudsPerTileU ~= nil then
						decal.StudsPerTileU = snap.StudsPerTileU
					end
					if snap.StudsPerTileV ~= nil then
						decal.StudsPerTileV = snap.StudsPerTileV
					end
				end
			end)
		end
	end

	-- 5. Restore SpecialMesh / DataModelMesh properties
	for mesh, snap in pairs(rec.meshes) do
		if mesh then
			pcall(function()
				if snap.TextureId ~= nil then
					mesh.TextureId = snap.TextureId
				end
				if snap.VertexColor ~= nil then
					mesh.VertexColor = snap.VertexColor
				end
				if snap.Scale ~= nil then
					mesh.Scale = snap.Scale
				end
				if snap.Offset ~= nil then
					mesh.Offset = snap.Offset
				end
			end)
		end
	end

	-- 6. Restore BasePart / MeshPart properties
	for part, snap in pairs(rec.parts) do
		if part then
			pcall(function()
				part.Color = snap.Color
				part.Material = snap.Material
				if snap.HasMaterialVariant then
					pcall(function()
						part.MaterialVariant = snap.MaterialVariant
					end)
				end
				part.Reflectance = snap.Reflectance
				part.Transparency = snap.Transparency
				part.LocalTransparencyModifier = snap.LocalTransparencyModifier
				part.CastShadow = snap.CastShadow
				if snap.HasTextureID and part:IsA("MeshPart") then
					pcall(function()
						part.TextureID = snap.TextureID
					end)
				end
			end)
		end
	end

	return true
end

function Snapshot.RestoreAll()
	local roots = {}
	for root in pairs(records) do
		table.insert(roots, root)
	end
	for _, root in ipairs(roots) do
		Snapshot.RestoreRoot(root)
	end
end

function Snapshot.PruneDestroyed()
	local toRemove = {}
	for root in pairs(records) do
		local alive = false
		if root then
			local ok, res = pcall(function()
				return root.Parent ~= nil and root:IsDescendantOf(game)
			end)
			alive = ok and res == true
		end
		if not alive then
			table.insert(toRemove, root)
		end
	end

	for _, root in ipairs(toRemove) do
		local rec = records[root]
		records[root] = nil
		if rec then
			for _, inst in ipairs(rec.createdInstances) do
				pcall(function()
					inst:Destroy()
				end)
			end
			for _, entry in ipairs(rec.parkedChildren) do
				pcall(function()
					if entry.instance and not entry.instance.Parent then
						entry.instance:Destroy()
					end
				end)
			end
		end
	end
end

function Snapshot.GetTrackedRootCount()
	local count = 0
	for _ in pairs(records) do
		count += 1
	end
	return count
end

return Snapshot
