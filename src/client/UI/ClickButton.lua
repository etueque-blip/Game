-- The big EXTRACT OIL button: every click is sent to the server, which
-- credits the money (rate-limited). The client shows instant feedback:
-- floating "+$10" text, a drill animation, oil splashes and a sound.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Clicker = require(Shared.Config.Clicker)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local Theme = require(script.Parent.Theme)
local Kit = require(script.Parent.Kit)
local Scale = require(script.Parent.Scale)
local Window = require(script.Parent.Window)
local State = require(script.Parent.Parent.State)

local ClickButton = {}

local player = Players.LocalPlayer
local ClickEvent = Remotes.event("Click")

local root, button, valueLabel, badgeLabel, drill, buttonScale, popups
local tokens = Clicker.BURST
local lastTokenAt = os.clock()

local function popup(text: string, color: Color3, size: number)
	local label = Kit.text(popups, text, size, color, Theme.black, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5 + (math.random() - 0.5) * 0.5, 0, 0.55, 0),
		Size = UDim2.fromOffset(200, size + 6),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.35,
		ZIndex = 5,
	})
	TweenService:Create(label, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = label.Position - UDim2.fromOffset(0, 90),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(0.95, function()
		label:Destroy()
	end)
end

local function splash()
	for _ = 1, 6 do
		local drop = Kit.frame(popups, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.55),
			Size = UDim2.fromOffset(9, 9),
			BackgroundColor3 = Color3.fromRGB(30, 20, 12),
			ZIndex = 4,
		})
		Kit.corner(drop, 5)
		local angle = math.random() * math.pi - math.pi
		local dist = math.random(40, 80)
		TweenService:Create(drop, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {
			Position = UDim2.new(0.5, math.cos(angle) * dist, 0.55, math.sin(angle) * dist),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(4, 4),
		}):Play()
		task.delay(0.55, function()
			drop:Destroy()
		end)
	end
end

local function drillAnimation()
	drill.Position = UDim2.new(0, 34, 0.5, 6)
	TweenService:Create(drill, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Position = UDim2.new(0, 34, 0.5, 0) }):Play()
	drill.Rotation = math.random(-12, 12)
end

function ClickButton.click()
	if not State.ready() then
		return
	end
	-- mirror the server's rate limit so we never show money that isn't credited
	local now = os.clock()
	tokens = math.min(Clicker.BURST, tokens + (now - lastTokenAt) * Clicker.MAX_CPS)
	lastTokenAt = now
	if tokens < 1 then
		return
	end
	tokens -= 1
	ClickEvent:FireServer()
	local value = State.calc.clicker and State.calc.clicker.value or 10
	popup("+" .. Format.money(value), Theme.green, 24)
	splash()
	drillAnimation()
	buttonScale.Scale = 0.92
	TweenService:Create(buttonScale, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	if Kit.clickSound then
		Kit.clickSound()
	end
end

function ClickButton.pumpPayout(amount: number)
	if popups then
		popup("⛽ +" .. Format.money(amount), Theme.gold, 18)
	end
end

local function update()
	local calc = State.calc
	if not calc or not calc.clicker then
		return
	end
	local c = calc.clicker
	valueLabel.Text = "+" .. Format.money(c.value) .. " per click" .. (c.mult > 1 and string.format("  (x%g)", math.floor(c.mult * 10) / 10) or "")
	local parts = {}
	local data = State.data
	local active = data.clicker.active
	if active.id ~= "" and active.endsAt > State.now() then
		local def = Clicker.BoostById[active.id]
		table.insert(parts, "⚡ " .. def.name .. " " .. Format.time(active.endsAt - State.now()))
	end
	if c.event then
		table.insert(parts, "💸 DOUBLE MONEY")
	end
	if c.vip then
		table.insert(parts, "👑 VIP")
	end
	badgeLabel.Text = table.concat(parts, "   ")
	badgeLabel.Visible = #parts > 0
end

function ClickButton.init(parentGui: ScreenGui)
	root = Kit.frame(parentGui, {
		Name = "ExtractOil",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(330, 112),
		BackgroundTransparency = 1,
	})
	Scale.attach(root)
	popups = Kit.frame(root, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), ZIndex = 4 })

	badgeLabel = Kit.text(root, "", 14, Theme.goldBright, Theme.black, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -2),
		Size = UDim2.new(1, 0, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.4,
		Visible = false,
	})

	button = Kit.new("TextButton", {
		Name = "ExtractButton",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.new(1, -66, 1, -16),
		Position = UDim2.fromOffset(0, 8),
		Parent = root,
	})
	Kit.corner(button, 18)
	Kit.new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(44, 38, 28), Color3.fromRGB(8, 8, 9)),
		Rotation = 90,
		Parent = button,
	})
	local edge = Kit.stroke(button, Theme.gold, 2.5, 0)
	Kit.new("UIGradient", { Color = Theme.goldSequence, Rotation = 30, Parent = edge })
	buttonScale = Kit.new("UIScale", { Parent = button })

	drill = Kit.text(button, "🛢️", 34, Theme.text, Theme.bold, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 34, 0.5, 0),
		Size = UDim2.fromOffset(50, 50),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local title = Kit.text(button, "EXTRACT OIL", 26, Theme.gold, Theme.black, {
		Position = UDim2.new(0, 66, 0, 10),
		Size = UDim2.new(1, -74, 0, 32),
	})
	Kit.new("UIGradient", { Color = Theme.goldSequence, Rotation = 90, Parent = title })
	valueLabel = Kit.text(button, "+$10 per click", 15, Theme.green, Theme.bold, {
		Position = UDim2.new(0, 66, 0, 44),
		Size = UDim2.new(1, -74, 0, 20),
	})
	Kit.text(button, "Tap fast · C / R2", 11, Theme.dim, Theme.bold, {
		Position = UDim2.new(0, 66, 1, -22),
		Size = UDim2.new(1, -74, 0, 16),
	})
	button.Activated:Connect(ClickButton.click)

	local upgrades = Kit.button(root, "⬆\nUpgrades", {
		size = UDim2.new(0, 58, 1, -16),
		textSize = 13,
		onClick = function()
			Window.open("clicker")
		end,
	})
	upgrades.AnchorPoint = Vector2.new(1, 0)
	upgrades.Position = UDim2.new(1, 0, 0, 8)

	-- keyboard (C) and gamepad (R2) clicking when on foot
	ContextActionService:BindAction("DSTExtractOil", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and root.Visible and not Window.isOpen() then
			ClickButton.click()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.C, Enum.KeyCode.ButtonR2)

	-- hide while driving (the vehicle HUD uses this space)
	local function watchCharacter(character: Model)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Seated:Connect(function(active)
			root.Visible = not active
		end)
		root.Visible = true
	end
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
	player.CharacterAdded:Connect(watchCharacter)

	State.Changed:Connect(update)
	task.spawn(function()
		while true do
			task.wait(1)
			update()
		end
	end)
end

return ClickButton
