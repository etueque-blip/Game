-- UI building blocks used by the HUD and every panel.

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

local Kit = {}

function Kit.new(className: string, props, children)
	local inst = Instance.new(className)
	if props then
		for k, v in pairs(props) do
			if k ~= "Parent" then
				(inst :: any)[k] = v
			end
		end
	end
	if children then
		for _, child in ipairs(children) do
			child.Parent = inst
		end
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function Kit.corner(inst: Instance, radius: number?)
	return Kit.new("UICorner", { CornerRadius = UDim.new(0, radius or Theme.corner), Parent = inst })
end

function Kit.stroke(inst: Instance, color: Color3?, thickness: number?, transparency: number?)
	return Kit.new("UIStroke", {
		Color = color or Theme.stroke,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = inst,
	})
end

function Kit.pad(inst: Instance, all: number, top: number?, right: number?, bottom: number?)
	return Kit.new("UIPadding", {
		PaddingLeft = UDim.new(0, all),
		PaddingTop = UDim.new(0, top or all),
		PaddingRight = UDim.new(0, right or all),
		PaddingBottom = UDim.new(0, bottom or top or all),
		Parent = inst,
	})
end

function Kit.list(inst: Instance, padding: number?, horizontal: boolean?, align)
	return Kit.new("UIListLayout", {
		Padding = UDim.new(0, padding or 6),
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		VerticalAlignment = horizontal and Enum.VerticalAlignment.Center or Enum.VerticalAlignment.Top,
		Parent = inst,
	})
end

function Kit.frame(parent: Instance?, props)
	local f = Kit.new("Frame", {
		BackgroundColor3 = Theme.card,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	})
	if props then
		for k, v in pairs(props) do
			(f :: any)[k] = v
		end
	end
	f.Parent = parent
	return f
end

function Kit.text(parent: Instance?, text: string, size: number?, color: Color3?, font: Enum.Font?, props)
	local l = Kit.new("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size or 16,
		TextColor3 = color or Theme.text,
		Font = font or Theme.font,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = true,
		RichText = true,
		Size = UDim2.new(1, 0, 0, (size or 16) + 6),
	})
	if props then
		for k, v in pairs(props) do
			(l :: any)[k] = v
		end
	end
	l.Parent = parent
	return l
end

local selectionImage = nil
local function getSelectionImage()
	if not selectionImage then
		selectionImage = Kit.new("Frame", {
			Name = "Selection",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
		})
		Kit.corner(selectionImage, Theme.corner)
		Kit.stroke(selectionImage, Theme.gold, 3)
	end
	return selectionImage
end

-- Applies the visual state of a button (gold sheen, dark lacquer or disabled)
local function styleButton(b: TextButton)
	local color = b:GetAttribute("BaseColor") :: Color3
	local enabled = b:GetAttribute("Enabled")
	local sheen = b:FindFirstChild("Sheen") :: UIGradient?
	local edge = b:FindFirstChild("Edge") :: UIStroke?
	if not enabled then
		b.BackgroundColor3 = Theme.disabled
		b.TextColor3 = Theme.muted
		if sheen then
			sheen.Enabled = false
		end
		if edge then
			edge.Color = Theme.stroke
			edge.Transparency = 0.5
		end
	elseif color == Theme.gold then
		b.BackgroundColor3 = Color3.new(1, 1, 1)
		b.TextColor3 = Color3.fromRGB(30, 22, 6)
		if sheen then
			sheen.Enabled = true
		end
		if edge then
			edge.Color = Theme.goldBright
			edge.Transparency = 0.2
		end
	else
		b.BackgroundColor3 = color
		b.TextColor3 = Theme.text
		if sheen then
			sheen.Enabled = false
		end
		if edge then
			edge.Color = Theme.gold
			edge.Transparency = 0.65
		end
	end
end

-- Button with hover/press feedback. opts: color, textColor, size, textSize,
-- font, onClick, layoutOrder, name
function Kit.button(parent: Instance?, text: string, opts)
	opts = opts or {}
	local color = opts.color or Theme.gold
	local b = Kit.new("TextButton", {
		Name = opts.name or "Button",
		Text = text,
		AutoButtonColor = false,
		BackgroundColor3 = color,
		TextColor3 = opts.textColor or Theme.text,
		Font = opts.font or Theme.bold,
		TextSize = opts.textSize or 16,
		TextWrapped = true,
		RichText = true,
		Size = opts.size or UDim2.fromOffset(140, 38),
		LayoutOrder = opts.layoutOrder or 0,
		BorderSizePixel = 0,
		SelectionImageObject = getSelectionImage(),
	})
	Kit.corner(b, 8)
	local sheen = Kit.new("UIGradient", { Name = "Sheen", Color = Theme.goldSequence, Rotation = 90, Parent = b })
	sheen.Enabled = false
	local edge = Kit.stroke(b, Theme.gold, 1, 0.6)
	edge.Name = "Edge"
	b:SetAttribute("BaseColor", color)
	b:SetAttribute("Enabled", true)
	styleButton(b)
	if opts.textColor then
		b.TextColor3 = opts.textColor
	end
	local scale = Kit.new("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		if b:GetAttribute("Enabled") then
			TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.04 }):Play()
		end
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end)
	local busy = false
	b.Activated:Connect(function()
		if not b:GetAttribute("Enabled") or busy or not opts.onClick then
			return
		end
		busy = true
		scale.Scale = 0.93
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		if Kit.clickSound then
			Kit.clickSound()
		end
		task.spawn(function()
			opts.onClick(b)
			task.wait(0.2)
			busy = false
		end)
	end)
	b.Parent = parent
	return b
end

function Kit.setButton(b: TextButton, text: string?, enabled: boolean?, color: Color3?)
	if text then
		b.Text = text
	end
	if color then
		b:SetAttribute("BaseColor", color)
	end
	if enabled ~= nil then
		b:SetAttribute("Enabled", enabled)
	end
	styleButton(b)
end

function Kit.card(parent: Instance?, height: number?, props)
	local c = Kit.frame(parent, {
		Size = UDim2.new(1, 0, 0, height or 80),
		BackgroundColor3 = Theme.card,
	})
	if props then
		for k, v in pairs(props) do
			(c :: any)[k] = v
		end
	end
	Kit.corner(c)
	Kit.stroke(c, Theme.stroke, 1, 0.35)
	Kit.new("UIGradient", { Color = Theme.panelSequence, Rotation = 90, Parent = c })
	c.BackgroundColor3 = Color3.new(1, 1, 1)
	return c
end

-- Progress bar. Returns frame and setter(fraction, color?)
function Kit.bar(parent: Instance?, size: UDim2, color: Color3?)
	local back = Kit.frame(parent, { Size = size, BackgroundColor3 = Color3.fromRGB(10, 12, 18) })
	Kit.corner(back, 6)
	local fill = Kit.frame(back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = color or Theme.gold, Name = "Fill" })
	Kit.corner(fill, 6)
	local function set(fraction: number, newColor: Color3?)
		fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		if newColor then
			fill.BackgroundColor3 = newColor
		end
	end
	return back, set
end

function Kit.scroll(parent: Instance?, props)
	local s = Kit.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Theme.gold,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Selectable = false,
	})
	if props then
		for k, v in pairs(props) do
			(s :: any)[k] = v
		end
	end
	Kit.list(s, 8)
	Kit.pad(s, 2, 2, 10, 8)
	s.Parent = parent
	return s
end

-- Standard item card: icon + title + description + info line + up to two
-- buttons on the right. Returns a table of the parts for live updates.
function Kit.item(parent: Instance?, opts)
	local height = opts.height or 92
	local c = Kit.card(parent, height, { LayoutOrder = opts.order or 0 })
	Kit.pad(c, 10)
	local buttonsWidth = opts.buttons == 0 and 0 or 150
	local left = Kit.frame(c, {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -(buttonsWidth + 8), 1, 0),
	})
	local icon = nil
	local textX = 0
	if opts.preview then
		-- live 3D model preview instead of an emoji icon (white base: UIGradient multiplies it)
		local backdrop = Kit.frame(left, { Size = UDim2.new(0, 132, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1) })
		Kit.corner(backdrop, 8)
		Kit.new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(60, 52, 38), Color3.fromRGB(10, 10, 11)), Rotation = 90, Parent = backdrop })
		require(script.Parent.Preview).attach(backdrop, opts.preview, UDim2.fromScale(1, 1))
		textX = 142
	elseif opts.icon then
		icon = Kit.text(left, opts.icon, 30, Theme.text, Theme.bold, {
			Size = UDim2.fromOffset(42, 42),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		textX = 50
	end
	local title = Kit.text(left, opts.title or "", 18, opts.titleColor or Theme.text, Theme.bold, {
		Position = UDim2.fromOffset(textX, 0),
		Size = UDim2.new(1, -textX, 0, 22),
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextWrapped = false,
	})
	local desc = Kit.text(left, opts.desc or "", 14, Theme.muted, Theme.font, {
		Position = UDim2.fromOffset(textX, 23),
		Size = UDim2.new(1, -textX, 0, 34),
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local info = Kit.text(left, opts.info or "", 14, Theme.gold, Theme.bold, {
		Position = UDim2.new(0, textX, 1, -18),
		Size = UDim2.new(1, -textX, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextWrapped = false,
	})
	local right = Kit.frame(c, {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, buttonsWidth, 1, 0),
	})
	Kit.new("UIListLayout", {
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Parent = right,
	})
	local result = { frame = c, title = title, desc = desc, info = info, icon = icon, right = right }
	if opts.button then
		result.button = Kit.button(right, opts.button, {
			size = UDim2.new(1, 0, 0, opts.button2 and 34 or 40),
			onClick = opts.onClick,
			color = opts.buttonColor,
			layoutOrder = 1,
			textSize = 15,
		})
	end
	if opts.button2 then
		result.button2 = Kit.button(right, opts.button2, {
			size = UDim2.new(1, 0, 0, 30),
			onClick = opts.onClick2,
			color = opts.button2Color or Theme.cardHover,
			layoutOrder = 2,
			textSize = 14,
		})
	end
	return result
end

-- Section heading inside a scroll list
function Kit.header(parent: Instance?, text: string, order: number?)
	return Kit.text(parent, text, 19, Theme.gold, Theme.black, {
		LayoutOrder = order or 0,
		Size = UDim2.new(1, 0, 0, 28),
	})
end

-- Row of small stat chips. Returns the labels.
function Kit.stats(parent: Instance?, count: number, order: number?)
	local row = Kit.frame(parent, {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 58),
		LayoutOrder = order or 0,
	})
	Kit.new("UIGridLayout", {
		CellSize = UDim2.new(1 / count, -6, 1, 0),
		CellPadding = UDim2.fromOffset(6, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = row,
	})
	local labels = {}
	for i = 1, count do
		local chip = Kit.frame(row, { BackgroundColor3 = Theme.card, LayoutOrder = i })
		Kit.corner(chip, 8)
		Kit.pad(chip, 8, 4)
		local caption = Kit.text(chip, "", 12, Theme.muted, Theme.bold, { Size = UDim2.new(1, 0, 0, 16) })
		local value = Kit.text(chip, "", 18, Theme.text, Theme.black, {
			Position = UDim2.fromOffset(0, 18),
			Size = UDim2.new(1, 0, 0, 26),
			TextScaled = true,
		})
		Kit.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 10, Parent = value })
		labels[i] = { caption = caption, value = value }
	end
	return labels
end

return Kit
