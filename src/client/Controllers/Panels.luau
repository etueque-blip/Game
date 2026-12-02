--!strict
-- Window manager for the main menus (one panel open at a time).
local UserInputService = game:GetService("UserInputService")

local Lib = require(script.Parent.Parent.UI.Lib)
local Theme = require(script.Parent.Parent.UI.Theme)
local Root = require(script.Parent.Parent.UI.Root)
local Sound = require(script.Parent.Sound)

local Panels = {}
local C = Theme.Colors
local F = Theme.Fonts

export type Api = {
	track: (conn: any) -> (),
	rebuild: () -> (),
	close: () -> (),
	setSubtitle: (text: string) -> (),
	context: any,
}
export type PanelDef = {
	title: string,
	subtitle: string?,
	width: number?,
	height: number?,
	build: (body: ScrollingFrame, api: Api) -> (),
}

local registry: { [string]: PanelDef } = {}
local currentId: string? = nil
local currentWindow: Frame? = nil
local connections: { any } = {}

function Panels.register(id: string, def: PanelDef)
	registry[id] = def
end

local function cleanup()
	for _, c in ipairs(connections) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(connections)
end

function Panels.close()
	cleanup()
	local w = currentWindow
	currentWindow = nil
	currentId = nil
	if w then
		local scale = w:FindFirstChildOfClass("UIScale")
		if scale then
			Lib.tween(scale, 0.15, { Scale = 0.85 })
		end
		Lib.tween(w, 0.15, { BackgroundTransparency = 1 })
		task.delay(0.16, function()
			w:Destroy()
		end)
	end
end

function Panels.isOpen(id: string): boolean
	return currentId == id
end

function Panels.current(): string?
	return currentId
end

function Panels.open(id: string, context: any?)
	local def = registry[id]
	if not def then
		return
	end
	if currentWindow then
		cleanup()
		currentWindow:Destroy()
		currentWindow = nil
	end
	currentId = id
	Sound.play("Swipe")
	local canvas = Root.canvasSize()
	local w = math.min(def.width or 640, canvas.X - 40)
	local h = math.min(def.height or 500, canvas.Y - 140)
	local window = Lib.new("Frame", {
		Name = "Panel_" .. id,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -20),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = C.panel,
		Active = true,
		Parent = Root.layers.panels,
	}, { Lib.corner(16), Lib.stroke(C.gold, 1.5, 0.25) })
	Lib.new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(28, 27, 25), Color3.fromRGB(12, 12, 14)),
		Rotation = 90,
		Parent = window,
	})
	local scale = Lib.new("UIScale", { Scale = 0.88, Parent = window })
	Lib.tween(scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	currentWindow = window

	-- header
	local title = Lib.label({
		Text = string.upper(def.title),
		Font = F.title,
		TextSize = 34,
		TextColor3 = C.goldLight,
		Position = UDim2.fromOffset(22, 12),
		Size = UDim2.new(1, -90, 0, 38),
		Parent = window,
	})
	Lib.goldGradient().Parent = title
	local subtitle = Lib.label({
		Text = def.subtitle or "",
		Font = F.body,
		TextSize = 14,
		TextColor3 = C.muted,
		Position = UDim2.fromOffset(22, 48),
		Size = UDim2.new(1, -90, 0, 18),
		Parent = window,
	})
	Lib.new("Frame", {
		BackgroundColor3 = C.gold,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 72),
		Size = UDim2.new(1, -40, 0, 1),
		Parent = window,
	})
	Lib.button({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(40, 40),
		Text = "X",
		Font = F.heading,
		TextSize = 18,
		Parent = window,
	}, "ghost", function()
		Panels.close()
	end)

	local body = Lib.scroll({
		Position = UDim2.fromOffset(16, 82),
		Size = UDim2.new(1, -32, 1, -96),
		Parent = window,
	})
	Lib.list(Enum.FillDirection.Vertical, 10).Parent = body
	Lib.padding(4, 4).Parent = body

	local api: Api
	api = {
		track = function(conn: any)
			table.insert(connections, conn)
		end,
		rebuild = function()
			if currentId ~= id then
				return
			end
			cleanup()
			Lib.clear(body)
			def.build(body, api)
		end,
		close = Panels.close,
		setSubtitle = function(text: string)
			subtitle.Text = text
		end,
		context = context,
	}
	def.build(body, api)
end

function Panels.toggle(id: string, context: any?)
	if currentId == id then
		Panels.close()
	else
		Panels.open(id, context)
	end
end

function Panels.init()
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			if currentId then
				Panels.close()
			end
		end
	end)
end

return Panels
