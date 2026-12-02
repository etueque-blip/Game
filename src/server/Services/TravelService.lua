-- Fast travel, visiting other players' properties, elevator teleports,
-- spawn placement and player settings.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Locations = require(Shared.Locations)

local Registry = require(script.Parent.Parent.Registry)

local TravelService = {}

local TRAVEL_COOLDOWN = 3

local function ps()
	return Registry.PlayerState
end

function TravelService.teleport(player: Player, cf: CFrame)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return false
	end
	if humanoid.SeatPart then
		humanoid.Sit = false
		local weld = humanoid.SeatPart:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		task.wait(0.05)
	end
	-- stream the destination in first so players never land in empty space
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 5)
	end)
	character:PivotTo(cf + Vector3.new(0, 2, 0))
	return true
end

local function destination(profile, id: string): (CFrame?, string?)
	local poi = Locations.POIById[id]
	if not poi then
		return nil, "Unknown destination"
	end
	if poi.rank and profile.data.rank < poi.rank then
		return nil, "Reach rank " .. poi.rank .. " to go there"
	end
	if id == "plot" then
		local cf = Registry.PlotService.spawnCFrame(profile)
		return cf, cf == nil and "You don't have an oil field on this server" or nil
	elseif id == "mansion" or id == "penthouse" or id == "island" then
		local cf = Registry.PropertyService.spawnFor(profile, id)
		if not cf then
			return nil, "Buy one in the Luxury Shop first"
		end
		return cf, nil
	elseif id == "skydeck" then
		local refs = Registry.WorldService.refs
		return refs.skyDeckSpawn, nil
	end
	return CFrame.new(poi.pos + Vector3.new(0, 3, 0)), nil
end

local function registerActions()
	local Actions = Registry.Actions

	Actions.register("Travel", function(player, profile, payload)
		local id = Actions.str(payload.id, 20)
		if not id then
			return false, "Invalid destination"
		end
		local rt = profile.rt
		if rt.lastTravel and os.clock() - rt.lastTravel < TRAVEL_COOLDOWN then
			return false, "Travel is cooling down..."
		end
		local cf, err = destination(profile, id)
		if not cf then
			return false, err
		end
		rt.lastTravel = os.clock()
		TravelService.teleport(player, cf)
		return true, "Welcome to " .. Locations.POIById[id].name
	end)

	Actions.register("VisitPlayer", function(player, profile, payload)
		local userId = Actions.int(payload.userId, 1, 2 ^ 53)
		local kind = payload.kind
		if kind ~= "mansion" and kind ~= "island" and kind ~= "penthouse" and kind ~= "plot" then
			return false, "Invalid visit"
		end
		local target = userId and Players:GetPlayerByUserId(userId)
		local targetProfile = target and ps().get(target)
		if not targetProfile then
			return false, "That player isn't on this server"
		end
		local rt = profile.rt
		if rt.lastTravel and os.clock() - rt.lastTravel < TRAVEL_COOLDOWN then
			return false, "Travel is cooling down..."
		end
		local cf
		if kind == "plot" then
			cf = Registry.PlotService.spawnCFrame(targetProfile)
		else
			cf = Registry.PropertyService.spawnFor(targetProfile, kind)
		end
		if not cf then
			return false, target.DisplayName .. " doesn't own one yet"
		end
		rt.lastTravel = os.clock()
		TravelService.teleport(player, cf)
		ps().notify(target, "👋 " .. player.DisplayName .. " is visiting your " .. kind .. "!", "info")
		return true, "Visiting " .. target.DisplayName .. "'s " .. kind
	end)

	Actions.register("SetSetting", function(_player, profile, payload)
		local key = payload.key
		local value = payload.value
		local settings = profile.data.settings
		if key == "sfx" or key == "music" then
			settings[key] = value == true
		elseif key == "spawnAt" and (value == "plot" or value == "mansion" or value == "city") then
			settings.spawnAt = value
		elseif key == "graphics" and table.find({ "auto", "low", "medium", "high", "ultra" }, value) then
			settings.graphics = value
		else
			return false, "Invalid setting"
		end
		return true
	end)
end

local function setCollisionGroup(character: Model)
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CollisionGroup = "Players"
		end
	end
	character.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			d.CollisionGroup = "Players"
		end
	end)
end

local function onCharacter(player: Player, character: Model)
	setCollisionGroup(character)
	task.wait(0.3)
	local profile = ps().get(player)
	if not profile or not character.Parent then
		return
	end
	local spawnAt = profile.data.settings.spawnAt
	local cf
	if spawnAt == "mansion" then
		cf = Registry.PropertyService.spawnFor(profile, "mansion")
	end
	if not cf and spawnAt ~= "city" then
		cf = Registry.PlotService.spawnCFrame(profile)
	end
	if cf then
		character:PivotTo(cf + Vector3.new(0, 2, 0))
	end
end

local function onPrompt(prompt: ProximityPrompt, player: Player)
	local target = prompt:GetAttribute("Teleport")
	if not target then
		return
	end
	local profile = ps().get(player)
	if not profile then
		return
	end
	local refs = Registry.WorldService.refs
	if target == "skydeck_up" then
		TravelService.teleport(player, refs.skyDeckSpawn)
		ps().notify(player, "🗼 Welcome to the Sky Deck - the highest view in Dubai!", "info")
	elseif target == "skydeck_down" then
		TravelService.teleport(player, refs.skyDeckGround)
	elseif target == "penthouse" then
		local cf = Registry.PropertyService.spawnFor(profile, "penthouse")
		if cf then
			TravelService.teleport(player, cf)
		else
			ps().notify(player, "You don't own a penthouse yet - buy one in the Luxury Shop (Millionaire rank).", "error")
		end
	elseif target == "penthouse_down" then
		TravelService.teleport(player, refs.penthouseLobby)
	end
end

function TravelService.Start()
	registerActions()
	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		local ok, err = pcall(onPrompt, prompt, player)
		if not ok then
			warn("[TravelService] prompt error:", err)
		end
	end)
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
	-- first spawn happens before data loads: move the player once loaded
	Registry.PlayerState.ProfileLoaded:Connect(function(player, profile)
		task.wait(0.5)
		local character = player.Character
		if character then
			local cf = Registry.PlotService.spawnCFrame(profile)
			if profile.data.settings.spawnAt == "mansion" then
				cf = Registry.PropertyService.spawnFor(profile, "mansion") or cf
			elseif profile.data.settings.spawnAt == "city" then
				cf = nil
			end
			if cf then
				character:PivotTo(cf + Vector3.new(0, 2, 0))
			end
		end
	end)
end

return TravelService
