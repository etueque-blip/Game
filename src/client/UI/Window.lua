-- Modal window manager: one panel open at a time, with tabs. Panels are
-- modules returning { id, title, icon, tabs = { { id, label, build } } }.
-- build(container) returns an update() function called on state changes.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Theme)
local Kit = require(script.Parent.Kit)
local Scale = require(script.Parent.Scale)
local State = require(script.Parent.Parent.State)

local Window = {}

local panels = {}
local gui, dim, frame, titleLabel, tabsBar, content
local current = nil -- { panel, tabId, update, container }
Window.Opened = nil

local function usingGamepad(): boolean
	local last = UserInputService:GetLastInputType()
	return last.Name:sub(1, 7) == "Gamepad"
end

local function firstSelectable(root: Instance)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("GuiButton") and d.Visible and d.Selectable then
			return d
		end
	end
	return nil
end

function Window.register(panel)
	panels[panel.id] = panel
end

function Window.isOpen(id: string?): boolean
	if not current then
		return false
	end
	return id == nil or current.panel.id == id
end

function Window.close()
	if not current then
		return
	end
	current = nil
	content:ClearAllChildren()
	gui.Enabled = false
	ContextActionService:UnbindAction("DSTCloseWindow")
	GuiService.SelectedObject = nil
end

local function selectTab(tabId: string)
	local panel = current.panel
	local tab = nil
	for _, t in ipairs(panel.tabs) do
		if t.id == tabId then
			tab = t
		end
	end
	tab = tab or panel.tabs[1]
	current.tabId = tab.id
	content:ClearAllChildren()
	for _, b in ipairs(tabsBar:GetChildren()) do
		if b:IsA("TextButton") then
			local active = b.Name == tab.id
			Kit.setButton(b :: TextButton, nil, true, active and Theme.gold or Theme.card)
		end
	end
	local container = Kit.frame(content, { BackgroundTransparency = 1, Name = "Tab_" .. tab.id })
	local ok, update = pcall(tab.build, container)
	if not ok then
		warn("[Window] tab build failed:", update)
		update = nil
	end
	current.update = update
	current.container = container
	if update and State.ready() then
		pcall(update)
	end
	if usingGamepad() then
		task.defer(function()
			GuiService.SelectedObject = firstSelectable(container) or firstSelectable(tabsBar)
		end)
	end
end

function Window.open(id: string, tabId: string?)
	local panel = panels[id]
	if not panel then
		return
	end
	if current and current.panel.id == id and not tabId then
		Window.close()
		return
	end
	current = { panel = panel }
	titleLabel.Text = panel.icon .. "  " .. panel.title
	for _, child in ipairs(tabsBar:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	for i, tab in ipairs(panel.tabs) do
		local b = Kit.button(tabsBar, tab.label, {
			name = tab.id,
			color = Theme.card,
			size = UDim2.fromOffset(math.max(96, #tab.label * 9 + 28), 34),
			layoutOrder = i,
			textSize = 15,
			onClick = function()
				selectTab(tab.id)
			end,
		})
		b.Name = tab.id
	end
	tabsBar.Visible = #panel.tabs > 1
	content.Position = UDim2.new(0, 14, 0, #panel.tabs > 1 and 104 or 62)
	content.Size = UDim2.new(1, -28, 1, #panel.tabs > 1 and -118 or -76)
	gui.Enabled = true
	Window.fit()
	local scale = frame:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = Scale.value * 0.92
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = Scale.value }):Play()
	selectTab(tabId or panel.tabs[1].id)
	ContextActionService:BindActionAtPriority("DSTCloseWindow", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			Window.close()
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.ButtonB)
	if Window.Opened then
		Window.Opened(id)
	end
end

function Window.refresh()
	if current and current.update then
		local ok, err = pcall(current.update)
		if not ok then
			warn("[Window] update failed:", err)
		end
	end
end

-- Rebuild the current tab (used when list contents change shape)
function Window.rebuild()
	if current then
		selectTab(current.tabId)
	end
end

function Window.init()
	local player = Players.LocalPlayer
	gui = Kit.new("ScreenGui", {
		Name = "DSTWindow",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 10,
		Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	dim = Kit.new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(1, 1),
		Selectable = false,
		Parent = gui,
	})
	dim.Activated:Connect(Window.close)
	frame = Kit.frame(gui, {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(880, 520),
		BackgroundColor3 = Theme.panel,
	})
	Kit.corner(frame, 16)
	Kit.stroke(frame, Theme.gold, 2, 0.3)
	Scale.attach(frame)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	Kit.new("UIGradient", { Rotation = 90, Color = Theme.panelSequence, Parent = frame })
	-- thin gold rule under the title
	local rule = Kit.frame(frame, { Position = UDim2.fromOffset(18, 52), Size = UDim2.new(1, -36, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1) })
	Kit.new("UIGradient", {
		Color = Theme.goldSequence,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.9) }),
		Parent = rule,
	})
	titleLabel = Kit.text(frame, "", 28, Theme.gold, Theme.luxury, {
		Position = UDim2.fromOffset(18, 10),
		Size = UDim2.new(1, -90, 0, 40),
	})
	local close = Kit.button(frame, "✕", {
		color = Theme.red,
		size = UDim2.fromOffset(40, 40),
		textSize = 20,
		onClick = function()
			Window.close()
		end,
	})
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -12, 0, 10)
	tabsBar = Kit.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 58),
		Size = UDim2.new(1, -28, 0, 40),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
		Selectable = false,
		Parent = frame,
	})
	Kit.list(tabsBar, 6, true)
	content = Kit.frame(frame, {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 104),
		Size = UDim2.new(1, -28, 1, -118),
		ClipsDescendants = true,
	})

	-- fit the window inside small screens
	local function fit()
		local camera = workspace.CurrentCamera
		local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
		local s = Scale.value
		local w = math.min(880, (vp.X - 16) / s)
		local h = math.min(520, (vp.Y - 60) / s)
		frame.Size = UDim2.fromOffset(w, h)
	end
	Scale.Changed:Connect(fit)
	fit()
	Window.fit = fit

	State.Changed:Connect(Window.refresh)
	State.GlobalChanged:Connect(Window.refresh)
	task.spawn(function()
		while true do
			task.wait(1)
			Window.refresh()
		end
	end)
end

return Window
