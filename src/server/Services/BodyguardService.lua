-- Personal security: bodyguard NPCs that escort their employer.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Properties = require(Shared.Config.Properties)

local Registry = require(script.Parent.Parent.Registry)

local BodyguardService = {}

local guards = {} -- [Player] = { models }
local folder

local SUIT = Color3.fromRGB(22, 22, 26)
local SKIN = {
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(175, 125, 90),
	Color3.fromRGB(120, 80, 55),
	Color3.fromRGB(205, 160, 120),
}

local function makeGuard(index: number): Model?
	local desc = Instance.new("HumanoidDescription")
	local skin = SKIN[((index - 1) % #SKIN) + 1]
	desc.HeadColor = skin
	desc.LeftArmColor = SUIT
	desc.RightArmColor = SUIT
	desc.TorsoColor = SUIT
	desc.LeftLegColor = SUIT
	desc.RightLegColor = SUIT
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		return nil
	end
	model.Name = "Bodyguard"
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.WalkSpeed = 26
		humanoid.MaxHealth = 1e9
		humanoid.Health = 1e9
		humanoid.BreakJointsOnDeath = false
	end
	-- sunglasses
	local head = model:FindFirstChild("Head") :: BasePart?
	if head then
		local glasses = Instance.new("Part")
		glasses.Name = "Sunglasses"
		glasses.Size = Vector3.new(1.1, 0.25, 0.1)
		glasses.Color = Color3.fromRGB(5, 5, 5)
		glasses.Material = Enum.Material.Glass
		glasses.CanCollide = false
		glasses.Massless = true
		glasses.CFrame = head.CFrame * CFrame.new(0, 0.15, -0.6)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = glasses
		weld.Parent = glasses
		glasses.Parent = model
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CollisionGroup = "NPC"
		end
	end
	return model
end

local function clear(player: Player)
	local list = guards[player]
	if list then
		for _, m in ipairs(list) do
			m:Destroy()
		end
	end
	guards[player] = nil
end

function BodyguardService.refresh(profile)
	local player = profile.player
	local def = Properties.best(profile.data.properties, "security")
	local wanted = (def and profile.data.bodyguards) and def.guards or 0
	player:SetAttribute("VIP", def ~= nil)
	local list = guards[player] or {}
	if #list == wanted then
		return
	end
	clear(player)
	if wanted == 0 then
		return
	end
	list = {}
	for i = 1, wanted do
		local guard = makeGuard(i)
		if guard then
			guard.Parent = folder
			table.insert(list, guard)
		end
	end
	guards[player] = list
end

local OFFSETS = {
	Vector3.new(-5, 0, 5),
	Vector3.new(5, 0, 5),
	Vector3.new(-7, 0, -2),
	Vector3.new(7, 0, -2),
}

local function follow()
	for player, list in pairs(guards) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid then
			local inVehicle = humanoid.SeatPart ~= nil
			for i, guard in ipairs(list) do
				local gRoot = guard:FindFirstChild("HumanoidRootPart") :: BasePart?
				local gHum = guard:FindFirstChildOfClass("Humanoid")
				if gRoot and gHum then
					local target = (root.CFrame * CFrame.new(OFFSETS[((i - 1) % #OFFSETS) + 1])).Position
					local dist = (gRoot.Position - target).Magnitude
					if inVehicle then
						-- wait out of sight while the boss drives; rejoin on exit
						if guard.Parent ~= nil then
							guard.Parent = nil
						end
					else
						if guard.Parent == nil then
							guard.Parent = folder
							guard:PivotTo(CFrame.new(target + Vector3.new(0, 3, 0)))
						elseif dist > 70 then
							guard:PivotTo(CFrame.new(target + Vector3.new(0, 3, 0)) * root.CFrame.Rotation)
						elseif dist > 3 then
							gHum:MoveTo(target)
						end
					end
				end
			end
		end
	end
end

function BodyguardService.Start()
	folder = Instance.new("Folder")
	folder.Name = "Bodyguards"
	folder.Parent = Workspace
	Registry.PlayerState.ProfileLoaded:Connect(function(player, profile)
		BodyguardService.refresh(profile)
		player.CharacterAdded:Connect(function()
			task.wait(1)
			if guards[player] then
				for _, g in ipairs(guards[player]) do
					g.Parent = nil
				end
			end
		end)
	end)
	Players.PlayerRemoving:Connect(clear)
	task.spawn(function()
		while true do
			task.wait(0.4)
			local ok, err = pcall(follow)
			if not ok then
				warn("[BodyguardService] follow error:", err)
			end
		end
	end)
end

return BodyguardService
