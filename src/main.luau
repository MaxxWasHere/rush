-- ============================================================================
-- Rush Hub | Entry Point & Lifecycle Manager (src/main.luau)
-- Strict Client-Only: Visuals, UI Customization Studio & Client Skin/Wrap Display
-- ============================================================================

local requireModule = _G.__RUSH_REQUIRE
if type(requireModule) ~= "function" then
	error("[Rush] Bundle loader missing (_G.__RUSH_REQUIRE is not a function)")
end

local function formatTraceback(err)
	if debug and type(debug.traceback) == "function" then
		return debug.traceback(tostring(err), 2)
	end
	return tostring(err)
end

-- Capture executor thread identity so game ModuleScript calls that strip Potassium's
-- Plugin capability bitmask can always be restored cleanly.
local execIdentity = 8
if type(getthreadidentity) == "function" then
	local okId, curId = pcall(getthreadidentity)
	if okId and type(curId) == "number" then
		execIdentity = curId
	end
end

local function restoreExecutorIdentity()
	if type(setthreadidentity) == "function" then
		pcall(setthreadidentity, execIdentity)
	end
end

local function safeCall(label, fn, ...)
	restoreExecutorIdentity()
	local args = table.pack(...)
	local ok, r1, r2, r3 = xpcall(function()
		return fn(table.unpack(args, 1, args.n))
	end, formatTraceback)
	restoreExecutorIdentity()
	if not ok then
		warn(string.format("[Rush] %s failed:\n%s", tostring(label), tostring(r1)))
		return false, r1
	end
	return true, r1, r2, r3
end

-- Resolve persistent executor environment cleanly
local env = _G
if type(getgenv) == "function" then
	local okEnv, genv = pcall(getgenv)
	if okEnv and type(genv) == "table" then
		env = genv
	end
end

-- Re-injection safety guard: always tear down any previous Rush instance first
if type(env.__RUSH_CLEANUP) == "function" then
	safeCall("Previous instance cleanup", env.__RUSH_CLEANUP)
end

local window = nil
local UI = nil
local Skins = nil
local Modules = nil
local cleaned = false
local instance = nil

local function cleanup()
	if cleaned then
		return
	end
	cleaned = true

	if type(Skins) == "table" and type(Skins.Cleanup) == "function" then
		safeCall("Skins.Cleanup", Skins.Cleanup)
	end

	if type(Modules) == "table" and type(Modules.Cleanup) == "function" then
		safeCall("Modules.Cleanup", Modules.Cleanup)
	end

	if window ~= nil and type(window.Destroy) == "function" then
		safeCall("window:Destroy", window.Destroy, window)
	end

	if env.__RUSH_CLEANUP == cleanup then
		env.__RUSH_CLEANUP = nil
	end
	if env.__RUSH_INSTANCE == instance then
		env.__RUSH_INSTANCE = nil
	end
	if _G.__RUSH_REQUIRE == requireModule then
		_G.__RUSH_REQUIRE = nil
	end

	window = nil
	Skins = nil
	Modules = nil
	UI = nil
end

-- Register cleanup immediately so even partial boot errors can be cleanly recovered on re-run
env.__RUSH_CLEANUP = cleanup

-- 1. Boot UI Core
local okUI, uiMod = safeCall("require('ui')", requireModule, "ui")
if not okUI or type(uiMod) ~= "table" or type(uiMod.CreateWindow) ~= "function" then
	warn("[Rush] Fatal: UI core failed to load; aborting startup.")
	cleanup()
	return
end
UI = uiMod

local okWin, createdWindow = safeCall("UI.CreateWindow", UI.CreateWindow, {
	title = "RUSH",
	subtitle = "Client Visuals & Skin Studio",
	version = "v1.0",
	size = UDim2.fromOffset(880, 580),
	toggleKey = Enum.KeyCode.Insert,
	theme = "Obsidian Violet",
	startVisible = true,
	includeCustomizationTab = true,
	watermark = true,
	activeModulesHud = true,
	minimizeChip = true,
	configFolder = "RushHub",
	displayOrder = 1000,
})

if not okWin or type(createdWindow) ~= "table" then
	warn("[Rush] Fatal: UI.CreateWindow failed; aborting startup.")
	cleanup()
	return
end
window = createdWindow

local context = {
	version = "1.0.0",
	env = env,
	requireModule = requireModule,
	window = window,
	ui = UI,
	cleanup = cleanup,
	shared = {},
}

instance = {
	version = context.version,
	startedAt = os.clock(),
	window = window,
	ui = UI,
	skins = nil,
	modules = nil,
	context = context,
	cleanup = cleanup,
}
env.__RUSH_INSTANCE = instance

local mountFailures = {}

-- 2. Boot Client-Only Skins & Wraps
local okSkinsReq, skinsMod = safeCall("require('skins')", requireModule, "skins")
if okSkinsReq and type(skinsMod) == "table" then
	Skins = skinsMod
	instance.skins = Skins
	if type(Skins.Mount) == "function" then
		local okSkinsMount = safeCall("Skins.Mount", Skins.Mount, window, context)
		if not okSkinsMount then
			table.insert(mountFailures, "Skins")
		end
	end
else
	table.insert(mountFailures, "Skins")
end

-- 3. Boot Client-Side Visual & QoL Modules
local okModulesReq, modulesMod = safeCall("require('modules')", requireModule, "modules")
if okModulesReq and type(modulesMod) == "table" then
	Modules = modulesMod
	instance.modules = Modules
	if type(Modules.Mount) == "function" then
		local okModulesMount = safeCall("Modules.Mount", Modules.Mount, window, context)
		if not okModulesMount then
			table.insert(mountFailures, "Modules")
		end
	end
else
	table.insert(mountFailures, "Modules")
end

-- Select the first tab (preferring "skins" if registered)
if type(window.SelectTab) == "function" then
	local initialTabId = nil
	if type(window.GetTab) == "function" and window:GetTab("skins") ~= nil then
		initialTabId = "skins"
	elseif type(window.GetTabs) == "function" then
		local tabs = window:GetTabs()
		if type(tabs) == "table" and tabs[1] and tabs[1].id then
			initialTabId = tabs[1].id
		end
	end
	if initialTabId then
		safeCall("window:SelectTab", window.SelectTab, window, initialTabId)
	end
end

-- Startup notification
if type(window.Notify) == "function" then
	if #mountFailures == 0 then
		safeCall("window:Notify", window.Notify, window, {
			title = "Rush",
			message = "Rush loaded — Press Insert to toggle",
			kind = "success",
			duration = 4.5,
		})
	else
		safeCall("window:Notify", window.Notify, window, {
			title = "Rush (Partial Load)",
			message = "Loaded with warnings in: " .. table.concat(mountFailures, ", ") .. " — Check console",
			kind = "warning",
			duration = 6,
		})
	end
end
