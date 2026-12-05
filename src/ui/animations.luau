-- src/ui/animations.luau
-- Quint / Exponential TweenService micro-interaction engine with speed modes
-- and automatic tween conflict cancellation.

local requireModule = _G.__RUSH_REQUIRE
local Utils = requireModule("ui/utils")

local Animations = {}
Animations.__index = Animations

local SPEED_MULTIPLIERS = {
	Snappy = 0.65,
	Smooth = 1.0,
	Instant = 0.0,
}

function Animations.New(themeManager)
	return setmetatable({
		_theme = themeManager,
		_active = setmetatable({}, { __mode = "k" }),
	}, Animations)
end

function Animations:GetMultiplier()
	local speed = self._theme and self._theme:Get().animSpeed or "Smooth"
	return SPEED_MULTIPLIERS[speed] or 1.0
end

function Animations:Duration(baseSeconds)
	local mult = self:GetMultiplier()
	if mult <= 0 then
		return 0
	end
	return math.max(0.04, (baseSeconds or 0.22) * mult)
end

function Animations:Cancel(instance, group)
	local map = self._active[instance]
	if not map then
		return
	end
	local g = group or "__default"
	local prev = map[g]
	if prev then
		pcall(function()
			prev:Cancel()
		end)
		map[g] = nil
	end
end

function Animations:Tween(instance, props, baseDuration, style, direction, group)
	if not instance or not props then
		return nil
	end
	local dur = self:Duration(baseDuration or 0.22)
	self:Cancel(instance, group)

	if dur <= 0 then
		for k, v in pairs(props) do
			pcall(function()
				instance[k] = v
			end)
		end
		return nil
	end

	local info = TweenInfo.new(
		dur,
		style or Enum.EasingStyle.Quint,
		direction or Enum.EasingDirection.Out
	)
	local ok, tween = pcall(function()
		return Utils.TweenService:Create(instance, info, props)
	end)
	if not ok or not tween then
		for k, v in pairs(props) do
			pcall(function()
				instance[k] = v
			end)
		end
		return nil
	end

	local map = self._active[instance]
	if not map then
		map = {}
		self._active[instance] = map
	end
	local g = group or "__default"
	map[g] = tween
	tween:Play()
	return tween
end

function Animations:SpringToggleKnob(knob, targetPos)
	return self:Tween(
		knob,
		{ Position = targetPos },
		0.22,
		Enum.EasingStyle.Back,
		Enum.EasingDirection.Out,
		"knob"
	)
end

function Animations:PressBounce(uiScale, baseScale)
	if not uiScale then
		return
	end
	local b = baseScale or 1
	local dur = self:Duration(0.11)
	if dur <= 0 then
		return
	end
	local tDown = self:Tween(uiScale, { Scale = b * 0.96 }, 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, "press")
	if tDown then
		tDown.Completed:Once(function()
			self:Tween(uiScale, { Scale = b }, 0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "press")
		end)
	end
end

function Animations:AnimateWindowOpen(windowFrame, uiScale, targetScale, blurEffect, blurSize)
	windowFrame.Visible = true
	local dur = self:Duration(0.28)
	if dur <= 0 then
		uiScale.Scale = targetScale
		if blurEffect then
			blurEffect.Size = blurSize or 0
		end
		return
	end

	uiScale.Scale = targetScale * 0.93
	self:Tween(uiScale, { Scale = targetScale }, 0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "winOpen")
	if blurEffect then
		self:Tween(blurEffect, { Size = blurSize or 0 }, 0.30, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, "blur")
	end
end

function Animations:AnimateWindowClose(windowFrame, uiScale, targetScale, blurEffect, onFinished)
	local dur = self:Duration(0.20)
	if dur <= 0 then
		windowFrame.Visible = false
		if blurEffect then
			blurEffect.Size = 0
		end
		if onFinished then
			onFinished()
		end
		return
	end

	if blurEffect then
		self:Tween(blurEffect, { Size = 0 }, 0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, "blur")
	end
	local t = self:Tween(uiScale, { Scale = targetScale * 0.94 }, 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In, "winOpen")
	if t then
		t.Completed:Once(function(playbackState)
			if playbackState == Enum.PlaybackState.Completed then
				windowFrame.Visible = false
				if onFinished then
					onFinished()
				end
			end
		end)
	else
		windowFrame.Visible = false
		if onFinished then
			onFinished()
		end
	end
end

function Animations:Destroy()
	for _, map in pairs(self._active) do
		for _, tween in pairs(map) do
			pcall(function()
				tween:Cancel()
			end)
		end
	end
	self._active = {}
end

return Animations
