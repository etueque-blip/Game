-- Computes a UI scale factor from the screen size so the interface fits
-- phones, tablets, PCs and TVs. Top-level elements attach a UIScale via
-- Scale.attach(guiObject).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)

local Scale = {
	value = 1,
	Changed = Util.Signal.new(),
}

local attached = {}

local function compute()
	local camera = workspace.CurrentCamera
	local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
	-- virtual design resolution ~ 1100 x 620
	local s = math.min(vp.X / 1100, vp.Y / 620)
	s = math.clamp(s, 0.6, 1.35)
	return s
end

function Scale.attach(obj: GuiObject, extra: number?)
	local ui = Instance.new("UIScale")
	ui.Scale = Scale.value * (extra or 1)
	ui.Parent = obj
	table.insert(attached, { ui = ui, extra = extra or 1 })
	return ui
end

function Scale.init()
	local function update()
		local s = compute()
		if math.abs(s - Scale.value) > 0.001 then
			Scale.value = s
			for _, a in ipairs(attached) do
				if a.ui.Parent then
					a.ui.Scale = s * a.extra
				end
			end
			Scale.Changed:Fire(s)
		end
	end
	Scale.value = compute()
	local camera = workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(update)
			update()
		end
	end)
end

return Scale
