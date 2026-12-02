--!strict
-- The HUSTLE button: tap/click for cash, build combos, land Big Scores.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Lib = require(script.Parent.Parent.UI.Lib)
local Theme = require(script.Parent.Parent.UI.Theme)
local Root = require(script.Parent.Parent.UI.Root)
local Store = require(script.Parent.Parent.Store)
local Effects = require(script.Parent.Effects)
local Sound = require(script.Parent.Sound)

local Clicker = {}
local C = Theme.Colors
local F = Theme.Fonts
local rng = Random.new()

local COMBO_WINDOW = 0.6
local streak = 0
local lastClick = 0
local button: TextButton
local holder: Frame

local function centerOf(gui: GuiObject): UDim2
	local p = (gui.AbsolutePosition + gui.AbsoluteSize / 2) / Root.scale
	return UDim2.fromOffset(p.X, p.Y)
end

function Clicker.init()
	local clickRemote = Net.event("Click")
	holder = Lib.new("Frame", {
		Name = "Clicker",
		AnchorPoint = Vector2.new(1, 1),
		Position = if Root.isMobile then UDim2.new(1, -24, 1, -230) else UDim2.new(1, -28, 1, -110),
		Size = UDim2.fromOffset(170, 210),
		BackgroundTransparency = 1,
		Parent = Root.layers.hud,
	})
	-- pulse ring
	local ring = Lib.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(85, 85),
		Size = UDim2.fromOffset(150, 150),
		BackgroundTransparency = 1,
		Parent = holder,
	}, { Lib.corner(80), Lib.stroke(C.gold, 3, 1) })
	local ringStroke = ring:FindFirstChildOfClass("UIStroke") :: UIStroke

	button = Lib.new("TextButton", {
		Name = "Hustle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(85, 85),
		Size = UDim2.fromOffset(150, 150),
		BackgroundColor3 = C.gold,
		AutoButtonColor = false,
		Text = "",
		Parent = holder,
	}, { Lib.corner(75), Lib.goldGradient(135), Lib.stroke(C.goldLight, 3, 0.1) })
	local inner = Lib.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(122, 122),
		BackgroundColor3 = Color3.fromRGB(16, 15, 13),
		Parent = button,
	}, { Lib.corner(61), Lib.stroke(C.goldDark, 2, 0) })
	local dollar = Lib.label({
		Text = "$",
		Font = F.title,
		TextSize = 72,
		TextColor3 = C.goldLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 80),
		Position = UDim2.fromOffset(0, 8),
		Parent = inner,
	})
	Lib.goldGradient().Parent = dollar
	Lib.label({
		Text = "HUSTLE",
		Font = F.heading,
		TextSize = 15,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 84),
		Parent = inner,
	})
	local scale = Lib.new("UIScale", { Parent = button })
	Clicker.button = button

	local valueLabel = Lib.label({
		Text = "+$1 per click",
		Font = F.bold,
		TextSize = 14,
		TextColor3 = C.green,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.5,
		Position = UDim2.fromOffset(0, 168),
		Size = UDim2.new(1, 0, 0, 18),
		Parent = holder,
	})
	local comboLabel = Lib.label({
		Text = "",
		Font = F.heading,
		TextSize = 14,
		TextColor3 = C.goldLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.4,
		Position = UDim2.fromOffset(0, 188),
		Size = UDim2.new(1, 0, 0, 18),
		Parent = holder,
	})
	local comboBar, setCombo = Lib.bar({ Position = UDim2.fromOffset(25, 206), Size = UDim2.fromOffset(120, 5), Parent = holder })
	local _ = comboBar

	local function clickValue(): number
		local up = Store.get("upgrades")
		if not up then
			return 1
		end
		return Formulas.clickValue(up, Store.get("rank") or 1)
	end
	local function refreshValue()
		valueLabel.Text = "+" .. Format.money(clickValue()) .. " per click"
	end
	Store.watch("upgrades", refreshValue)
	Store.watch("rank", refreshValue)

	button.Activated:Connect(function()
		if Store.get("jailed") then
			return
		end
		clickRemote:FireServer()
		local now = os.clock()
		if now - lastClick <= COMBO_WINDOW then
			streak += 1
		else
			streak = 0
		end
		lastClick = now
		local mult = Formulas.comboMultiplier(streak)
		local value = math.floor(clickValue() * mult)
		local pos = centerOf(button) + UDim2.fromOffset(rng:NextInteger(-40, 40), -40)
		Effects.floatText(pos, "+" .. Format.money(value), C.green, 22 + math.min(10, streak / 6))
		Sound.play("Click", 1 + math.min(0.35, streak * 0.006))
		scale.Scale = 0.9
		Lib.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
		ring.Size = UDim2.fromOffset(150, 150)
		ringStroke.Transparency = 0.1
		Lib.tween(ring, 0.45, { Size = UDim2.fromOffset(200, 200) })
		Lib.tween(ringStroke, 0.45, { Transparency = 1 })
		if streak > 2 then
			comboLabel.Text = string.format("COMBO x%.2f", mult)
		end
	end)

	Store.on("crit", function(d)
		local pos = centerOf(button) + UDim2.fromOffset(0, -110)
		Effects.floatText(pos, "BIG SCORE! +" .. Format.money(d.amount), C.goldLight, 34, 120)
		Sound.play("Coin")
	end)

	local shownStreak = -1
	RunService.RenderStepped:Connect(function()
		local since = os.clock() - lastClick
		if since > COMBO_WINDOW and streak > 0 then
			streak = 0
			comboLabel.Text = ""
		end
		if streak ~= shownStreak then
			shownStreak = streak
			setCombo(math.min(1, streak / 60))
		end
	end)

	-- hide while driving to keep the screen clean
	local function hookCharacter(char: Model)
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		if not hum then
			return
		end
		hum.Seated:Connect(function(active: boolean, seat: Instance?)
			holder.Visible = not (active and seat ~= nil and seat:IsA("VehicleSeat"))
		end)
	end
	local player = Players.LocalPlayer
	if player.Character then
		task.spawn(hookCharacter, player.Character)
	end
	player.CharacterAdded:Connect(function(char)
		holder.Visible = true
		hookCharacter(char)
	end)
end

return Clicker
