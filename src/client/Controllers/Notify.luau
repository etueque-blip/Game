--!strict
-- Toast notifications (top-right stack).
local Lib = require(script.Parent.Parent.UI.Lib)
local Theme = require(script.Parent.Parent.UI.Theme)
local Root = require(script.Parent.Parent.UI.Root)
local Store = require(script.Parent.Parent.Store)
local Sound = require(script.Parent.Sound)

local Notify = {}
local C = Theme.Colors
local holder: Frame
local MAX = 5

function Notify.init()
	holder = Lib.new("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 12),
		Size = UDim2.fromOffset(340, 400),
		BackgroundTransparency = 1,
		Parent = Root.layers.toasts,
	}, { Lib.list(Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Right) })

	Store.on("notify", function(d)
		if typeof(d) == "table" and typeof(d.text) == "string" then
			Notify.show(d.text, d.style)
		end
	end)
end

function Notify.show(text: string, style: string?)
	local color = Theme.StyleColors[style or "info"] or Theme.StyleColors.info
	local count = 0
	for _, c in ipairs(holder:GetChildren()) do
		if c:IsA("Frame") then
			count += 1
		end
	end
	if count >= MAX then
		for _, c in ipairs(holder:GetChildren()) do
			if c:IsA("Frame") then
				c:Destroy()
				break
			end
		end
	end
	local toast = Lib.new("Frame", {
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0.08,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = false,
		Parent = holder,
	}, {
		Lib.corner(10),
		Lib.stroke(color, 1.5, 0.2),
		Lib.padding(12, 10),
	})
	Lib.new("Frame", {
		BackgroundColor3 = color,
		Size = UDim2.new(0, 4, 1, 0),
		Position = UDim2.fromOffset(-12, 0),
		BorderSizePixel = 0,
		Parent = toast,
	}, { Lib.corner(2) })
	local label = Lib.label({
		Text = text,
		TextSize = 16,
		Font = Theme.Fonts.bold,
		TextColor3 = C.text,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = toast,
	})
	local scale = Lib.new("UIScale", { Scale = 0.6, Parent = toast })
	Lib.tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	if style == "error" then
		Sound.play("Error")
	elseif style == "gold" then
		Sound.play("Sparkle")
	elseif style ~= "money" then
		Sound.play("NotifyLow", 1, 0.6)
	end
	task.delay(4.5, function()
		if toast.Parent then
			Lib.tween(toast, 0.3, { BackgroundTransparency = 1 })
			Lib.tween(label, 0.3, { TextTransparency = 1 })
			task.wait(0.32)
			toast:Destroy()
		end
	end)
end

return Notify
