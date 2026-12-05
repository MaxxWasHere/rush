-- Rush Client Modules Entry Point (src/modules/init.luau)
-- Registers strictly client-side Visuals, Crosshair, Camera/Viewmodel & Performance studios.

local requireModule = _G.__RUSH_REQUIRE

local Util = requireModule("modules/util")
local Atmosphere = requireModule("modules/atmosphere")
local Crosshair = requireModule("modules/crosshair")
local CameraModule = requireModule("modules/camera")
local Performance = requireModule("modules/performance")

local Modules = {
	Atmosphere = Atmosphere,
	Crosshair = Crosshair,
	Camera = CameraModule,
	Performance = Performance,
}

local mounted = false

local CLIENT_BADGE_COLOR = Color3.fromRGB(16, 185, 129)

function Modules.RestoreAllVisuals(silent)
	pcall(Atmosphere.ResetToDefault, true)
	pcall(Crosshair.ResetToDefault, true)
	pcall(CameraModule.ResetToDefault, true)
	pcall(Performance.ResetToDefault, true)
	if not silent then
		pcall(Performance.PlaySound, "notify")
	end
end

function Modules.Mount(window, context)
	if mounted then
		return
	end
	mounted = true

	local modContext = {
		shared = (context and context.shared) or {},
		env = context and context.env or nil,
		window = window,
		restoreAllVisuals = function()
			Modules.RestoreAllVisuals(true)
		end,
	}

	-- Tab 1: Visuals & Atmosphere Studio (order = 20)
	local visualsTab = window:AddTab({
		id = "visuals",
		title = "Visuals",
		subtitle = "Atmosphere presets, lighting, color grading, bloom & skybox",
		icon = "✦",
		order = 20,
		badge = "CLIENT ONLY",
		badgeColor = CLIENT_BADGE_COLOR,
	})
	Atmosphere.Mount(window, visualsTab, modContext)

	-- Tab 2: Custom Crosshair Studio (order = 30)
	local crosshairTab = window:AddTab({
		id = "crosshair",
		title = "Crosshair",
		subtitle = "Pixel-centered reticle overlay with live WYSIWYG preview",
		icon = "◎",
		order = 30,
		badge = "CLIENT ONLY",
		badgeColor = CLIENT_BADGE_COLOR,
	})
	Crosshair.Mount(window, crosshairTab, modContext)

	-- Tab 3: Camera & Viewmodel Aesthetics (order = 40)
	local cameraTab = window:AddTab({
		id = "camera",
		title = "Camera",
		subtitle = "Custom FOV guard, smooth cinematic zoom & local arm aesthetics",
		icon = "◈",
		order = 40,
		badge = "CLIENT ONLY",
		badgeColor = CLIENT_BADGE_COLOR,
	})
	CameraModule.Mount(window, cameraTab, modContext)

	-- Tab 4: Performance & QoL Studio (order = 50)
	local perfTab = window:AddTab({
		id = "performance",
		title = "Performance",
		subtitle = "Reversible FPS booster, capper, ambient stats HUD & audio cues",
		icon = "⚡",
		order = 50,
		badge = "CLIENT ONLY",
		badgeColor = CLIENT_BADGE_COLOR,
	})
	Performance.Mount(window, perfTab, modContext)
	Util.RestoreIdentity()
end

function Modules.Cleanup()
	if not mounted then
		-- Still run cleanups defensively in case of partial mount
		pcall(Performance.Cleanup)
		pcall(CameraModule.Cleanup)
		pcall(Crosshair.Cleanup)
		pcall(Atmosphere.Cleanup)
		Util.RestoreIdentity()
		return
	end
	mounted = false

	pcall(Performance.Cleanup)
	pcall(CameraModule.Cleanup)
	pcall(Crosshair.Cleanup)
	pcall(Atmosphere.Cleanup)
	Util.RestoreIdentity()
end

return Modules
