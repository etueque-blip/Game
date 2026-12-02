--!strict
-- Tiny declarative UI helpers + themed widgets with smooth animations.
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Lib = {}
local C = Theme.Colors
local F = Theme.Fonts

export type Props = { [string]: any }

-- new("Frame", { Size = ..., Parent = ... }, { children... })
function Lib.new(className: string, props: Props?, children: { Instance }?): any
	local inst = Instance.new(className)
	local parent = nil
	if props then
		for k, v in pairs(props) do
			if k == "Parent" then
				parent = v
			else
				(inst :: any)[k] = v
			end
		end
	end
	if children then
		for _, c in ipairs(children) do
			c.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
local new = Lib.new

function Lib.corner(radius: number?): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0, radius or Theme.Radius) })
end

function Lib.stroke(color: Color3?, thickness: number?, transparency: number?): UIStroke
	return new("UIStroke", {
		Color = color or C.line,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Lib.padding(px: number, py: number?): UIPadding
	local y = py or px
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
	})
end

function Lib.list(dir: Enum.FillDirection?, gap: number?, align: Enum.HorizontalAlignment?, valign: Enum.VerticalAlignment?): UIListLayout
	return new("UIListLayout", {
		FillDirection = dir or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 6),
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

function Lib.goldGradient(rotation: number?): UIGradient
	return new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C.goldLight),
			ColorSequenceKeypoint.new(0.5, C.gold),
			ColorSequenceKeypoint.new(1, C.goldDark),
		}),
		Rotation = rotation or 90,
	})
end

function Lib.darkGradient(): UIGradient
	return new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(34, 34, 38), Color3.fromRGB(16, 16, 18)),
		Rotation = 90,
	})
end

function Lib.tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

function Lib.label(props: Props): TextLabel
	local p: Props = {
		BackgroundTransparency = 1,
		Font = F.body,
		TextColor3 = C.text,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
	}
	for k, v in pairs(props) do
		p[k] = v
	end
	return new("TextLabel", p)
end

local clickSound: ((string) -> ())? = nil
function Lib.setSoundHook(fn: (string) -> ())
	clickSound = fn
end

export type ButtonStyle = "gold" | "dark" | "green" | "red" | "ghost"

-- Themed button with hover / press animation. onClick runs on Activated.
function Lib.button(props: Props, style: ButtonStyle?, onClick: (() -> ())?): TextButton
	local s = style or "dark"
	local bg = if s == "gold" then C.gold elseif s == "green" then C.greenDark elseif s == "red" then Color3.fromRGB(140, 40, 40) elseif s == "ghost" then C.panel2 else C.panel3
	local fg = if s == "gold" then Color3.fromRGB(25, 20, 10) else C.text
	local p: Props = {
		BackgroundColor3 = bg,
		AutoButtonColor = false,
		Font = F.bold,
		TextColor3 = fg,
		TextSize = 16,
		Text = "",
		Size = UDim2.fromOffset(120, 40),
	}
	for k, v in pairs(props) do
		p[k] = v
	end
	local b: TextButton = new("TextButton", p)
	Lib.corner(8).Parent = b
	if s == "gold" then
		Lib.goldGradient().Parent = b
	elseif s ~= "ghost" then
		Lib.stroke(if s == "dark" then C.line else bg:Lerp(Color3.new(1, 1, 1), 0.2), 1).Parent = b
	end
	local scale = new("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		Lib.tween(scale, 0.15, { Scale = 1.04 })
	end)
	b.MouseLeave:Connect(function()
		Lib.tween(scale, 0.15, { Scale = 1 })
	end)
	b.MouseButton1Down:Connect(function()
		Lib.tween(scale, 0.08, { Scale = 0.95 })
	end)
	b.MouseButton1Up:Connect(function()
		Lib.tween(scale, 0.12, { Scale = 1 })
	end)
	if onClick then
		b.Activated:Connect(function()
			if b:GetAttribute("Disabled") then
				return
			end
			if clickSound then
				clickSound("Button")
			end
			onClick()
		end)
	end
	return b
end

function Lib.setEnabled(b: GuiButton, enabled: boolean)
	b:SetAttribute("Disabled", not enabled)
	b.BackgroundTransparency = if enabled then 0 else 0.45
	local t = (b :: any) :: TextButton
	if t:IsA("TextButton") then
		t.TextTransparency = if enabled then 0 else 0.4
	end
end

-- Progress bar; returns frame and a setter (0..1).
function Lib.bar(props: Props, fillColor: Color3?): (Frame, (number) -> ())
	local p: Props = { BackgroundColor3 = Color3.fromRGB(12, 12, 14), Size = UDim2.new(1, 0, 0, 8), BorderSizePixel = 0 }
	for k, v in pairs(props) do
		p[k] = v
	end
	local frame: Frame = new("Frame", p)
	Lib.corner(6).Parent = frame
	local fill: Frame = new("Frame", {
		BackgroundColor3 = fillColor or C.gold,
		Size = UDim2.fromScale(0, 1),
		BorderSizePixel = 0,
		Parent = frame,
	})
	Lib.corner(6).Parent = fill
	if not fillColor then
		Lib.goldGradient(0).Parent = fill
	end
	local function set(alpha: number)
		Lib.tween(fill, 0.35, { Size = UDim2.fromScale(math.clamp(alpha, 0, 1), 1) })
	end
	return frame, set
end

-- Card container
function Lib.card(props: Props): Frame
	local p: Props = { BackgroundColor3 = C.panel2, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 80) }
	for k, v in pairs(props) do
		p[k] = v
	end
	local f: Frame = new("Frame", p)
	Lib.corner(10).Parent = f
	Lib.stroke(C.line, 1, 0.3).Parent = f
	return f
end

function Lib.scroll(props: Props): ScrollingFrame
	local p: Props = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.gold,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Size = UDim2.fromScale(1, 1),
	}
	for k, v in pairs(props) do
		p[k] = v
	end
	return new("ScrollingFrame", p)
end

function Lib.clear(container: Instance)
	for _, c in ipairs(container:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") and not c:IsA("UIGridLayout") then
			c:Destroy()
		end
	end
end

return Lib
