--!strict
-- Juice: floating numbers, level-up banner, rank-up ceremony, cash bursts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Lib = require(script.Parent.Parent.UI.Lib)
local Theme = require(script.Parent.Parent.UI.Theme)
local Root = require(script.Parent.Parent.UI.Root)
local Store = require(script.Parent.Parent.Store)
local Sound = require(script.Parent.Sound)

local Effects = {}
Effects.MoneyPulse = Signal.new() -- (amount)
local C = Theme.Colors
local F = Theme.Fonts
local rng = Random.new()

local fxFolder: Folder

-- Screen-space floating text (position in design pixels of the scaled canvas)
function Effects.floatText(pos: UDim2, text: string, color: Color3, size: number?, rise: number?)
	local label = Lib.label({
		Text = text,
		Font = F.number,
		TextSize = size or 26,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos,
		Size = UDim2.fromOffset(260, 40),
		TextStrokeTransparency = 0.35,
		TextStrokeColor3 = Color3.new(0, 0, 0),
		ZIndex = 20,
		Parent = Root.layers.effects,
	})
	local scale = Lib.new("UIScale", { Scale = 0.4, Parent = label })
	Lib.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	local target = pos + UDim2.fromOffset(rng:NextInteger(-30, 30), -(rise or 90))
	Lib.tween(label, 0.9, { Position = target }, Enum.EasingStyle.Quad)
	task.delay(0.45, function()
		Lib.tween(label, 0.45, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	task.delay(0.95, function()
		label:Destroy()
	end)
end

-- World-space floating text
function Effects.worldText(pos: Vector3, text: string, color: Color3, size: number?)
	local anchor = Lib.new("Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = CFrame.new(pos),
		Parent = fxFolder,
	})
	local gui = Lib.new("BillboardGui", {
		Size = UDim2.fromOffset(300, 60),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Adornee = anchor,
		Parent = anchor,
	})
	local label = Lib.label({
		Text = text,
		Font = F.number,
		TextSize = size or 34,
		TextColor3 = color,
		TextStrokeTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	Lib.tween(gui, 1.6, { StudsOffset = Vector3.new(0, 6, 0) }, Enum.EasingStyle.Quad)
	task.delay(0.9, function()
		Lib.tween(label, 0.7, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	task.delay(1.7, function()
		anchor:Destroy()
	end)
end

local function confetti(count: number, colors: { Color3 })
	local canvas = Root.canvasSize()
	for _ = 1, count do
		local s = rng:NextInteger(6, 14)
		local f = Lib.new("Frame", {
			BackgroundColor3 = colors[rng:NextInteger(1, #colors)],
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(s, s * 0.6),
			Position = UDim2.fromOffset(canvas.X / 2 + rng:NextInteger(-40, 40), canvas.Y * 0.38),
			Rotation = rng:NextInteger(0, 360),
			ZIndex = 30,
			Parent = Root.layers.effects,
		})
		local tx = canvas.X / 2 + rng:NextInteger(-math.floor(canvas.X * 0.45), math.floor(canvas.X * 0.45))
		local ty = canvas.Y * 0.38 + rng:NextInteger(-260, 320)
		Lib.tween(f, rng:NextNumber(0.9, 1.6), { Position = UDim2.fromOffset(tx, ty), Rotation = rng:NextInteger(-720, 720), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		task.delay(1.7, function()
			f:Destroy()
		end)
	end
end

local function characterBurst(color: Color3, amount: number)
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local att = Lib.new("Attachment", { Parent = root })
	local p = Lib.new("ParticleEmitter", {
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Size = NumberSequence.new(0.5, 0),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(8, 16),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 0,
		Acceleration = Vector3.new(0, 6, 0),
		Parent = att,
	})
	p:Emit(amount)
	local light = Lib.new("PointLight", { Color = color, Range = 16, Brightness = 3, Parent = att })
	Lib.tween(light, 1.2, { Brightness = 0 })
	task.delay(2, function()
		att:Destroy()
	end)
end

function Effects.levelUp(level: number, reward: number)
	Sound.play("LevelUp")
	local canvas = Root.canvasSize()
	local banner = Lib.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(canvas.X / 2, canvas.Y * 0.32),
		Size = UDim2.fromOffset(460, 150),
		BackgroundTransparency = 1,
		ZIndex = 40,
		Parent = Root.layers.effects,
	})
	-- light rays
	local rays = Lib.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		ZIndex = 39,
		Parent = banner,
	})
	for i = 0, 7 do
		local ray = Lib.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(520, 18),
			Rotation = i * 22.5,
			BackgroundColor3 = C.gold,
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
			ZIndex = 39,
			Parent = rays,
		})
		Lib.new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = ray,
		})
	end
	Lib.tween(rays, 2.4, { Rotation = 90 }, Enum.EasingStyle.Linear)
	local title = Lib.label({
		Text = "LEVEL UP",
		Font = F.title,
		TextSize = 64,
		TextColor3 = C.goldLight,
		TextStrokeTransparency = 0.3,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 70),
		ZIndex = 41,
		Parent = banner,
	})
	Lib.goldGradient().Parent = title
	Lib.label({
		Text = string.format("LEVEL %d   •   +%s", level, Format.money(reward)),
		Font = F.heading,
		TextSize = 26,
		TextColor3 = C.text,
		TextStrokeTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 78),
		Size = UDim2.new(1, 0, 0, 34),
		ZIndex = 41,
		Parent = banner,
	})
	local scale = Lib.new("UIScale", { Scale = 0.2, Parent = banner })
	Lib.tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	confetti(40, { C.gold, C.goldLight, C.text })
	characterBurst(C.gold, 60)
	task.delay(2.2, function()
		Lib.tween(scale, 0.35, { Scale = 0.01 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.wait(0.4)
		banner:Destroy()
	end)
end

function Effects.rankUp(rankId: number)
	local rank = Ranks[rankId]
	if not rank then
		return
	end
	Sound.play("RankUp")
	task.delay(0.35, function()
		Sound.play("LevelUp", 0.8)
	end)
	local overlay = Lib.new("Frame", {
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		Parent = Root.layers.effects,
	})
	Lib.tween(overlay, 0.4, { BackgroundTransparency = 0.25 })
	local box = Lib.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(640, 320),
		BackgroundTransparency = 1,
		ZIndex = 51,
		Parent = overlay,
	})
	Lib.label({
		Text = "YOU HAVE BEEN PROMOTED",
		Font = F.heading,
		TextSize = 22,
		TextColor3 = C.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 30),
		ZIndex = 52,
		Parent = box,
	})
	local name = Lib.label({
		Text = string.upper(rank.name),
		Font = F.title,
		TextSize = 92,
		TextColor3 = C.goldLight,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 0, 110),
		ZIndex = 52,
		Parent = box,
	})
	Lib.goldGradient().Parent = name
	Lib.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.fromOffset(0, 2),
		BackgroundColor3 = C.gold,
		BorderSizePixel = 0,
		ZIndex = 52,
		Parent = box,
	})
	local line = box:FindFirstChildOfClass("Frame") :: Frame
	if line then
		Lib.tween(line, 0.8, { Size = UDim2.fromOffset(420, 2) })
	end
	Lib.label({
		Text = "Unlocked: " .. table.concat(rank.perks, "  •  "),
		Font = F.bold,
		TextSize = 18,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 166),
		Size = UDim2.new(1, 0, 0, 60),
		ZIndex = 52,
		Parent = box,
	})
	local scale = Lib.new("UIScale", { Scale = 1.6, Parent = box })
	Lib.tween(scale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
	confetti(90, { C.gold, C.goldLight, rank.color, C.text })
	characterBurst(rank.color, 120)
	local cam = Workspace.CurrentCamera
	if cam then
		local fov = cam.FieldOfView
		Lib.tween(cam, 0.25, { FieldOfView = fov + 8 })
		task.delay(0.3, function()
			Lib.tween(cam, 0.8, { FieldOfView = fov })
		end)
	end
	task.delay(4, function()
		Lib.tween(overlay, 0.5, { BackgroundTransparency = 1 })
		Lib.tween(scale, 0.5, { Scale = 0.01 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.wait(0.55)
		overlay:Destroy()
	end)
end

-- Money collected at a safe: burst of bills, flying cash and a floating number.
function Effects.collect(pos: Vector3, amount: number, units: boolean?)
	Sound.play("Cash")
	task.delay(0.15, function()
		Sound.play("CashCount")
	end)
	local text = if units then string.format("+%d CRATES", amount) else "+" .. Format.money(amount)
	Effects.worldText(pos + Vector3.new(0, 2, 0), text, if units then C.purple else C.green, 38)
	local anchor = Lib.new("Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(pos),
		Parent = fxFolder,
	})
	local bills = Lib.new("ParticleEmitter", {
		Color = ColorSequence.new(if units then C.purple else Color3.fromRGB(80, 190, 100)),
		Size = NumberSequence.new(0.6, 0.4),
		Lifetime = NumberRange.new(1, 1.6),
		Speed = NumberRange.new(10, 18),
		SpreadAngle = Vector2.new(50, 50),
		Acceleration = Vector3.new(0, -25, 0),
		RotSpeed = NumberRange.new(-200, 200),
		Rotation = NumberRange.new(0, 360),
		EmissionDirection = Enum.NormalId.Top,
		Rate = 0,
		Parent = anchor,
	})
	bills:Emit(math.clamp(math.floor(math.log10(math.max(amount, 1)) * 8), 8, 50))
	-- cash bricks fly into the player
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		for i = 1, 6 do
			local brick = Lib.new("Part", {
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				Size = Vector3.new(0.9, 0.35, 0.5),
				Color = if units then C.purple else Color3.fromRGB(60, 160, 80),
				Material = Enum.Material.SmoothPlastic,
				CFrame = CFrame.new(pos + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0, 2), rng:NextNumber(-1, 1))),
				Parent = fxFolder,
			})
			task.delay(i * 0.05, function()
				Lib.tween(brick, 0.45, { CFrame = root.CFrame, Size = Vector3.new(0.2, 0.1, 0.1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.wait(0.46)
				brick:Destroy()
			end)
		end
	end
	task.delay(2, function()
		anchor:Destroy()
	end)
	if not units then
		Effects.MoneyPulse:Fire(amount)
	end
end

function Effects.init()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "ClientFX"
	fxFolder.Parent = Workspace

	Store.on("levelup", function(d)
		Effects.levelUp(d.level, d.reward)
	end)
	Store.on("rankup", function(d)
		Effects.rankUp(d.rank)
	end)
	Store.on("collect", function(d)
		Effects.collect(d.pos, d.amount, d.units)
	end)
end

return Effects
