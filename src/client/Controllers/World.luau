--!strict
-- Client-side world: prompt -> menu routing, live safe billboards + cash stacks,
-- blinking beacons, traffic lights, dance floor, club music and rain.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Lib = require(script.Parent.Parent.UI.Lib)
local Theme = require(script.Parent.Parent.UI.Theme)
local Store = require(script.Parent.Parent.Store)
local Panels = require(script.Parent.Panels)

local World = {}
local C = Theme.Colors
local F = Theme.Fonts

-- kind -> function(id) -> (amount, cap, isUnits) for the local player's billboards
World.collectGetters = {} :: { [string]: (string) -> (number?, number?, boolean?, string?) }

-- ui kind -> function(id, prompt)
World.uiHandlers = {} :: { [string]: (string, ProximityPrompt) -> () }

function World.registerUI(ui: string, fn: (string, ProximityPrompt) -> ())
	World.uiHandlers[ui] = fn
end

-- Safe billboards ---------------------------------------------------------------
type Board = { anchor: BasePart, label: TextLabel, sub: TextLabel, stacks: { BasePart }, pallet: BasePart? }
local boards: { [BasePart]: Board } = {}

local function makeBoard(anchor: Instance)
	if not anchor:IsA("BasePart") or boards[anchor] then
		return
	end
	local gui = Lib.new("BillboardGui", {
		Name = "SafeBoard",
		Size = UDim2.fromOffset(220, 64),
		StudsOffset = Vector3.new(0, 4.2, 0),
		MaxDistance = 70,
		LightInfluence = 0,
		AlwaysOnTop = false,
		Parent = anchor,
	})
	local label = Lib.label({ Text = "", Font = F.number, TextSize = 30, TextColor3 = C.green, TextStrokeTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 36), Parent = gui })
	local sub = Lib.label({ Text = "", Font = F.bold, TextSize = 14, TextColor3 = C.text, TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 20), Parent = gui })
	local pallet: BasePart? = nil
	local parent = anchor.Parent
	if parent then
		pallet = parent:FindFirstChild("CashPallet") :: BasePart?
	end
	boards[anchor] = { anchor = anchor, label = label, sub = sub, stacks = {}, pallet = pallet }
end

local function setStacks(b: Board, fill: number, units: boolean)
	local pallet = b.pallet
	if not pallet then
		return
	end
	local want = math.clamp(math.ceil(fill * 9), 0, 9)
	while #b.stacks < want do
		local i = #b.stacks
		local x, z, y = (i % 3) - 1, (math.floor(i / 3) % 3) - 1, 0
		local stack = Lib.new("Part", {
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			Size = Vector3.new(0.95, 0.5 + fill * 0.8, 0.5),
			Color = if units then C.purple else Color3.fromRGB(70, 150, 80),
			Material = if units then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			CFrame = pallet.CFrame * CFrame.new(x * 1.05, 0.45 + y, z * 1.05),
			Parent = pallet,
		})
		table.insert(b.stacks, stack)
	end
	while #b.stacks > want do
		local s = table.remove(b.stacks)
		if s then
			s:Destroy()
		end
	end
end

local function refreshBoards()
	for anchor, b in pairs(boards) do
		if not anchor.Parent then
			boards[anchor] = nil
			continue
		end
		local kind = anchor:GetAttribute("Kind")
		local id = anchor:GetAttribute("Id")
		local getter = if typeof(kind) == "string" then World.collectGetters[kind] else nil
		if not getter or typeof(id) ~= "string" then
			b.label.Text = ""
			b.sub.Text = ""
			continue
		end
		local amount, cap, units, text = getter(id)
		if text then
			b.label.Text = text
			b.label.TextColor3 = C.goldLight
			b.sub.Text = if typeof(anchor:GetAttribute("Label")) == "string" then string.upper(anchor:GetAttribute("Label")) else ""
			setStacks(b, 0, false)
			continue
		end
		if amount == nil then
			b.label.Text = ""
			b.sub.Text = if typeof(anchor:GetAttribute("Label")) == "string" then string.upper(anchor:GetAttribute("Label")) else ""
			setStacks(b, 0, false)
			continue
		end
		local full = cap ~= nil and cap > 0 and amount >= cap
		b.label.Text = if units then string.format("%d CRATES", math.floor(amount)) else Format.money(math.floor(amount))
		b.label.TextColor3 = if full then C.red elseif units then C.purple else C.green
		b.sub.Text = if full then "FULL - COLLECT NOW!" elseif cap then ("of " .. (if units then tostring(cap) else Format.money(cap))) else "READY TO COLLECT"
		setStacks(b, if cap and cap > 0 then amount / cap else (if amount > 0 then 0.4 else 0), units == true)
	end
end

-- Ambient world FX ----------------------------------------------------------------
local function animateWorld(t: number)
	local blinkOn = (t % 1.6) < 0.8
	for _, p in ipairs(CollectionService:GetTagged("Blink")) do
		if p:IsA("BasePart") then
			p.Transparency = if blinkOn then 0 else 0.8
		end
	end
	local server = Workspace:GetServerTimeNow()
	for _, m in ipairs(CollectionService:GetTagged("TrafficLight")) do
		local axis = m:GetAttribute("Axis")
		if typeof(axis) == "string" then
			local state = Layout.trafficState(axis, server)
			local red, yellow, green = m:FindFirstChild("Red") :: BasePart?, m:FindFirstChild("Yellow") :: BasePart?, m:FindFirstChild("Green") :: BasePart?
			if red and yellow and green then
				red.Color = if state == "red" then Color3.fromRGB(255, 40, 40) else Color3.fromRGB(50, 20, 20)
				red.Material = if state == "red" then Enum.Material.Neon else Enum.Material.SmoothPlastic
				yellow.Color = if state == "yellow" then Color3.fromRGB(255, 200, 40) else Color3.fromRGB(50, 40, 15)
				yellow.Material = if state == "yellow" then Enum.Material.Neon else Enum.Material.SmoothPlastic
				green.Color = if state == "green" then Color3.fromRGB(60, 255, 120) else Color3.fromRGB(15, 45, 25)
				green.Material = if state == "green" then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
	local palette = { Color3.fromRGB(255, 60, 170), Color3.fromRGB(150, 70, 255), Color3.fromRGB(60, 200, 255), Color3.fromRGB(255, 200, 60) }
	for i, p in ipairs(CollectionService:GetTagged("DanceTile")) do
		if p:IsA("BasePart") then
			p.Color = palette[(math.floor(t * 2) + i) % #palette + 1]
		end
	end
end

local rainPart: Part
local rainEmitter: ParticleEmitter
local rainSound: Sound?

local function setupRain()
	rainPart = Lib.new("Part", {
		Name = "RainEmitter",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.new(120, 1, 120),
		Parent = Workspace,
	})
	rainEmitter = Lib.new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(190, 205, 230)),
		Size = NumberSequence.new(0.12),
		Transparency = NumberSequence.new(0.35),
		Lifetime = NumberRange.new(0.9, 1.2),
		Speed = NumberRange.new(80, 95),
		EmissionDirection = Enum.NormalId.Bottom,
		Rate = 0,
		LightInfluence = 0.6,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new(3),
		Parent = rainPart,
	})
	if Sounds.Rain ~= "" then
		rainSound = Lib.new("Sound", { SoundId = Sounds.Rain, Looped = true, Volume = 0, Parent = rainPart })
	end
	local function apply()
		local raining = Workspace:GetAttribute("Weather") == "rain"
		rainEmitter.Rate = if raining then 1400 else 0
		local s = rainSound
		if s then
			if raining and not s.IsPlaying then
				s:Play()
			end
			Lib.tween(s, 2, { Volume = if raining then 0.5 else 0 })
		end
	end
	Workspace:GetAttributeChangedSignal("Weather"):Connect(apply)
	apply()
end

local function setupClubMusic()
	if Sounds.ClubMusic == "" then
		return
	end
	local function attach(p: Instance)
		if p:IsA("BasePart") and not p:FindFirstChild("Music") then
			Lib.new("Sound", {
				Name = "Music",
				SoundId = Sounds.ClubMusic,
				Looped = true,
				Volume = 0.6,
				RollOffMode = Enum.RollOffMode.InverseTapered,
				RollOffMinDistance = 12,
				RollOffMaxDistance = 55,
				Playing = true,
				Parent = p,
			})
		end
	end
	for _, p in ipairs(CollectionService:GetTagged("ClubSpeaker")) do
		attach(p)
	end
	CollectionService:GetInstanceAddedSignal("ClubSpeaker"):Connect(attach)
end

function World.init()
	-- route prompts that open menus
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if player ~= Players.LocalPlayer then
			return
		end
		local ui = prompt:GetAttribute("UI")
		local id = prompt:GetAttribute("Id")
		if typeof(ui) == "string" then
			local handler = World.uiHandlers[ui]
			if handler then
				handler(if typeof(id) == "string" then id else "", prompt)
			end
		end
	end)
	World.registerUI("atm", function()
		Panels.open("atm")
	end)
	World.registerUI("taxi", function(id)
		Panels.open("taxi", id)
	end)

	-- collect billboards (streaming-safe: boards are created as anchors stream in)
	for _, a in ipairs(CollectionService:GetTagged("CollectPoint")) do
		makeBoard(a)
	end
	CollectionService:GetInstanceAddedSignal("CollectPoint"):Connect(makeBoard)
	World.collectGetters.stash = function()
		local up = Store.get("upgrades")
		local stash = Store.get("stash")
		if not up or not stash then
			return nil
		end
		if up.passive <= 0 then
			return nil
		end
		local rank = Store.get("rank") or 1
		local rate = Formulas.passivePerMinute(up, rank)
		local cap = Formulas.stashCap(up, rank)
		return Formulas.accrue(stash.stored, stash.t, Store.now(), rate, cap), cap, false
	end

	World.collectGetters.daily = function()
		local daily = Store.get("daily")
		if not daily then
			return nil
		end
		local wait = daily.last + 20 * 3600 - Store.now()
		if daily.last > 0 and wait > 0 then
			return nil, nil, nil, "NEXT IN " .. Format.time(wait)
		end
		local streak = if daily.last > 0 and Store.now() - daily.last < 48 * 3600 then math.min(7, daily.streak + 1) else 1
		local level = Store.get("level") or 1
		return math.floor((300 + 120 * level) * (1 + 0.25 * (streak - 1))), nil, false
	end

	setupRain()
	setupClubMusic()

	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		acc += dt
		local cam = Workspace.CurrentCamera
		if cam and rainPart then
			rainPart.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 45, 0))
		end
		if acc >= 0.25 then
			acc = 0
			refreshBoards()
			animateWorld(os.clock())
		end
	end)
end

return World
