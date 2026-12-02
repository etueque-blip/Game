--!strict
-- Spawns the city's stationary NPCs at "NPCSpot" anchors and gives them outfits,
-- name plates and an idle animation. Other services can ask for an NPC by id
-- (e.g. to attach a "Talk" prompt to a police contact).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local NPCs = require(ReplicatedStorage.Shared.Config.NPCs)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Outfits = require(script.Parent.Parent.Core.Outfits)

local NPCService = {}
NPCService.Spawned = Signal.new() -- (npcId, model)

local IDLE_ANIM = "rbxassetid://507766388" -- R15Idle (Roblox)
local WALK_ANIM = "rbxassetid://507777826" -- R15Walk (Roblox)
NPCService.WALK_ANIM = WALK_ANIM
NPCService.IDLE_ANIM = IDLE_ANIM

local folder: Folder
local byId: { [string]: Model } = {}

local function describe(skin: Color3): HumanoidDescription
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = skin
	desc.TorsoColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.LeftLegColor = skin
	desc.RightLegColor = skin
	return desc
end

-- Builds an R15 character (falls back to a simple block rig if the engine call fails).
function NPCService:CreateRig(name: string, skin: Color3): Model
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(describe(skin), Enum.HumanoidRigType.R15)
	end)
	if ok and rig then
		rig.Name = name
		return rig
	end
	-- fallback block rig
	local m = Instance.new("Model")
	m.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Parent = m
	local function limb(n: string, size: Vector3, offset: Vector3)
		local p = Instance.new("Part")
		p.Name = n
		p.Size = size
		p.Color = skin
		p.CFrame = root.CFrame * CFrame.new(offset)
		p.CanCollide = false
		p.Parent = m
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
		return p
	end
	limb("UpperTorso", Vector3.new(2, 2, 1), Vector3.new(0, 0, 0))
	limb("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0))
	limb("LeftUpperArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0))
	limb("RightUpperArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0))
	limb("LeftUpperLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0))
	limb("RightUpperLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0))
	local hum = Instance.new("Humanoid")
	hum.Parent = m
	Instance.new("Animator").Parent = hum
	m.PrimaryPart = root
	return m
end

function NPCService:NamePlate(model: Model, name: string, title: string, color: Color3?)
	local head = model:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "NamePlate"
	gui.Size = UDim2.fromOffset(200, 50)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 0.42)
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.TextColor3 = color or Color3.fromRGB(212, 175, 55)
	t.TextStrokeTransparency = 0.4
	t.Text = string.upper(title)
	t.Parent = gui
	local n = Instance.new("TextLabel")
	n.BackgroundTransparency = 1
	n.Position = UDim2.fromScale(0, 0.42)
	n.Size = UDim2.fromScale(1, 0.58)
	n.Font = Enum.Font.GothamBlack
	n.TextScaled = true
	n.TextColor3 = Color3.fromRGB(245, 240, 230)
	n.TextStrokeTransparency = 0.3
	n.Text = name
	n.Parent = gui
	gui.Parent = head
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

function NPCService:PlayAnimation(model: Model, animId: string, looped: boolean): AnimationTrack?
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum then
		return nil
	end
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = animId
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(anim)
	end)
	if ok and track then
		track.Looped = looped
		track:Play()
		return track
	end
	return nil
end

local function spawnAt(spot: BasePart)
	local id = spot:GetAttribute("Npc")
	if typeof(id) ~= "string" then
		return
	end
	local def = NPCs[id]
	if not def then
		warn("[NPCService] no definition for " .. id)
		return
	end
	local rig = NPCService:CreateRig(def.name, def.skin)
	rig:SetAttribute("NpcId", id)
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
	end
	rig:PivotTo(spot.CFrame * CFrame.new(0, 0.6, 0))
	pcall(Outfits.apply, rig, def.outfit :: any, "NPCOutfit")
	NPCService:NamePlate(rig, def.name, def.title)
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	rig.Parent = folder
	NPCService:PlayAnimation(rig, IDLE_ANIM, true)
	if not byId[id] then
		byId[id] = rig
	end
	NPCService.Spawned:Fire(id, rig)
end

function NPCService:Get(id: string): Model?
	return byId[id]
end

-- Calls fn(model) now if the NPC exists, or as soon as it spawns.
function NPCService:OnNPC(id: string, fn: (Model) -> ())
	local existing = byId[id]
	if existing then
		task.spawn(fn, existing)
		return
	end
	local conn
	conn = NPCService.Spawned:Connect(function(spawnedId: string, model: Model)
		if spawnedId == id then
			conn:Disconnect()
			fn(model)
		end
	end)
end

function NPCService:Start()
	folder = Instance.new("Folder")
	folder.Name = "NPCs"
	folder.Parent = Workspace
	for _, spot in ipairs(CollectionService:GetTagged("NPCSpot")) do
		if spot:IsA("BasePart") then
			task.spawn(spawnAt, spot)
		end
	end
end

return NPCService
