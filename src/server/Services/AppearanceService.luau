--!strict
-- Rank-based outfits + an overhead name tag (rank title, name, family tag).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local Outfits = require(script.Parent.Parent.Core.Outfits)
local Remote = require(script.Parent.Parent.Core.Remote)

local AppearanceService = {}

local State: any
local Progression: any

function AppearanceService:Init(services: any)
	State = services.StateService
	Progression = services.ProgressionService
end

local function nameTag(player: Player, character: Model, rankId: number)
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local old = head:FindFirstChild("MafiaTag")
	if old then
		old:Destroy()
	end
	local rank = Ranks[rankId]
	local gui = Instance.new("BillboardGui")
	gui.Name = "MafiaTag"
	gui.Size = UDim2.fromOffset(220, 58)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 90
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false

	local family = player:GetAttribute("FamilyTag")
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0.4, 0)
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = rank.color
	title.TextStrokeTransparency = 0.4
	title.Text = string.upper(rank.name) .. (if typeof(family) == "string" and family ~= "" then "  [" .. family .. "]" else "")
	title.Parent = gui

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Position = UDim2.fromScale(0, 0.4)
	nameLabel.Size = UDim2.new(1, 0, 0.6, 0)
	nameLabel.Font = Enum.Font.GothamBlack
	nameLabel.TextScaled = true
	nameLabel.TextColor3 = Color3.fromRGB(245, 240, 230)
	nameLabel.TextStrokeTransparency = 0.3
	nameLabel.Text = player.DisplayName
	nameLabel.Parent = gui
	gui.Parent = head

	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

function AppearanceService:Refresh(player: Player)
	local d = State:Data(player)
	local character = player.Character
	if not d or not character then
		return
	end
	local rank = Ranks[d.rank]
	if d.settings.outfit then
		local outfit = table.clone(Outfits.Tiers[rank.outfit])
		outfit.aura = d.rank >= 12
		pcall(Outfits.apply, character, outfit)
	else
		local old = character:FindFirstChild("RankOutfit")
		if old then
			old:Destroy()
		end
	end
	nameTag(player, character, d.rank)
end

local function hook(player: Player)
	player.CharacterAppearanceLoaded:Connect(function()
		task.wait(0.1)
		AppearanceService:Refresh(player)
	end)
	if player.Character then
		AppearanceService:Refresh(player)
	end
end

function AppearanceService:Start()
	State.PlayerReady:Connect(hook)
	Progression.RankChanged:Connect(function(player)
		self:Refresh(player)
	end)
	Remote.on("SetOutfit", function(player, payload)
		local on = Remote.V.bool(payload)
		local d = State:Data(player)
		if on == nil or not d then
			return false, "Invalid"
		end
		d.settings.outfit = on
		State:Mark(player, "settings")
		self:Refresh(player)
		return true, if on then "Rank outfit enabled" else "Using your own avatar"
	end, { rate = 1, burst = 3 })
end

return AppearanceService
