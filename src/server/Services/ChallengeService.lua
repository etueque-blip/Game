-- Server-wide business challenges: timed competitions with live standings
-- and cash prizes for the top three.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Events = require(Shared.Config.Events)
local Format = require(Shared.Format)

local Registry = require(script.Parent.Parent.Registry)

local ChallengeService = {}

local current = nil -- { def, endsAt, scores = { [userId] = score } }
local nextAt = os.time() + 180

local function ps()
	return Registry.PlayerState
end

local function standings()
	if not current then
		return {}
	end
	local list = {}
	for userId, score in pairs(current.scores) do
		local player = Players:GetPlayerByUserId(userId)
		if player and score > 0 then
			table.insert(list, { userId = userId, name = player.DisplayName, score = score })
		end
	end
	table.sort(list, function(a, b)
		return a.score > b.score
	end)
	return list
end

local function publish()
	if not current then
		Registry.GlobalState.set("challenge", { active = false, nextAt = nextAt })
		return
	end
	local top = {}
	for i, s in ipairs(standings()) do
		if i > 5 then
			break
		end
		top[i] = { name = s.name, score = math.floor(s.score), userId = s.userId }
	end
	Registry.GlobalState.set("challenge", {
		active = true,
		id = current.def.id,
		name = current.def.name,
		desc = current.def.desc,
		unit = current.def.unit,
		endsAt = current.endsAt,
		top = top,
	})
end

local function start()
	local def = Events.Challenges[math.random(1, #Events.Challenges)]
	current = { def = def, endsAt = os.time() + Events.CHALLENGE_DURATION, scores = {} }
	ps().notifyAll("🏆 BUSINESS CHALLENGE: " .. def.name .. " - " .. def.desc .. " (" .. Format.time(Events.CHALLENGE_DURATION) .. ")", "event")
	publish()
end

local function finish()
	local c = current
	current = nil
	nextAt = os.time() + Events.CHALLENGE_GAP
	if not c then
		return
	end
	local results = {}
	local list = {}
	for userId, score in pairs(c.scores) do
		if score > 0 then
			table.insert(list, { userId = userId, score = score })
		end
	end
	table.sort(list, function(a, b)
		return a.score > b.score
	end)
	for i, entry in ipairs(list) do
		local player = Players:GetPlayerByUserId(entry.userId)
		local profile = player and ps().get(player)
		if profile then
			local minutes = Events.CHALLENGE_PRIZE_MINUTES[i] or Events.CHALLENGE_PARTICIPATION_MINUTES
			local prize = ps().incomeReward(profile, minutes, i <= 3 and 25_000 or 5_000)
			ps().addCash(profile, prize, "challenges", false)
			local place = i <= 3 and ({ "🥇 1st", "🥈 2nd", "🥉 3rd" })[i] or ("#" .. i)
			ps().notify(player, "🏆 " .. c.def.name .. " finished - you placed " .. place .. " and won " .. Format.money(prize) .. "!", "success")
			if i <= 3 then
				table.insert(results, place .. " " .. player.DisplayName)
			end
		end
	end
	if #results > 0 then
		ps().notifyAll("🏆 " .. c.def.name .. " results: " .. table.concat(results, "  "), "event")
	end
	publish()
end

local function onProgress(player: Player, _profile, stat: string, amount: number)
	if not current then
		return
	end
	local id = current.def.id
	if stat == id then
		current.scores[player.UserId] = (current.scores[player.UserId] or 0) + amount
	end
end

function ChallengeService.Start()
	Registry.PlayerState.StatProgress:Connect(onProgress)
	publish()
	task.spawn(function()
		while true do
			task.wait(5)
			local ok, err = pcall(function()
				local now = os.time()
				if current then
					if now >= current.endsAt then
						finish()
					else
						publish()
					end
				elseif now >= nextAt and #Players:GetPlayers() > 0 then
					start()
				end
			end)
			if not ok then
				warn("[ChallengeService] error:", err)
			end
		end
	end)
end

return ChallengeService
