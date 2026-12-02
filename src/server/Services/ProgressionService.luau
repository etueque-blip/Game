--!strict
-- XP, levels and the 12-rank mafia ladder (server-authoritative).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Remote = require(script.Parent.Parent.Core.Remote)

local ProgressionService = {}
ProgressionService.LevelUp = Signal.new() -- (player, newLevel)
ProgressionService.RankChanged = Signal.new() -- (player, newRank)

local State: any
local Economy: any

local MAX_LEVEL = 100

function ProgressionService:Init(services: any)
	State = services.StateService
	Economy = services.EconomyService
end

function ProgressionService:Rank(player: Player): number
	local d = State:Data(player)
	return if d then d.rank else 1
end

function ProgressionService:RankInfo(player: Player)
	return Ranks[self:Rank(player)]
end

-- Numeric privilege granted by the player's rank (e.g. "jobPayBonus").
function ProgressionService:Privilege(player: Player, key: string): number
	local info = Ranks[self:Rank(player)]
	local v = (info.privileges :: any)[key]
	return if typeof(v) == "number" then v else 0
end

function ProgressionService:XpMultiplier(player: Player): number
	local d = State:Data(player)
	if not d then
		return 1
	end
	return Formulas.xpMultiplier(d.upgrades)
end

-- Grants XP (multiplied by Reputation). Handles any number of level-ups.
function ProgressionService:AddXp(player: Player, amount: number, _source: string?): number
	local d = State:Data(player)
	if not d or amount ~= amount or amount <= 0 then
		return 0
	end
	local gained = math.max(1, math.floor(amount * self:XpMultiplier(player)))
	d.xp += gained
	local levels = 0
	while d.level < MAX_LEVEL and d.xp >= Formulas.xpToNext(d.level) do
		d.xp -= Formulas.xpToNext(d.level)
		d.level += 1
		levels += 1
		local reward = Formulas.levelUpReward(d.level)
		Economy:AddCash(player, reward, "levelup")
		Remote.event(player, "levelup", { level = d.level, reward = reward })
		ProgressionService.LevelUp:Fire(player, d.level)
	end
	if d.level >= MAX_LEVEL then
		d.xp = math.min(d.xp, Formulas.xpToNext(d.level))
	end
	State:Mark(player, "xp")
	if levels > 0 then
		State:Mark(player, "level")
		local nextRank = Ranks[d.rank + 1]
		if nextRank and d.level >= nextRank.level then
			Remote.notify(
				player,
				string.format("Promotion to %s available! Open the Rank menu (%s).", nextRank.name, Format.money(nextRank.fee)),
				"gold"
			)
		end
	end
	return gained
end

function ProgressionService:CanPromote(player: Player): (boolean, string?)
	local d = State:Data(player)
	if not d then
		return false, "Loading"
	end
	local nextRank = Ranks[d.rank + 1]
	if not nextRank then
		return false, "You are already the Godfather."
	end
	if d.level < nextRank.level then
		return false, string.format("Reach level %d first.", nextRank.level)
	end
	if not Economy:CanAfford(player, nextRank.fee, true) then
		return false, "You need " .. Format.money(nextRank.fee) .. " (cash + bank)."
	end
	return true
end

function ProgressionService:Promote(player: Player): (boolean, string?)
	local ok, why = self:CanPromote(player)
	if not ok then
		return false, why
	end
	local d = State:Data(player)
	local nextRank = Ranks[d.rank + 1]
	if not Economy:Spend(player, nextRank.fee, true, "promotion") then
		return false, "Not enough money."
	end
	d.rank = nextRank.id
	State:Mark(player, "rank")
	Remote.event(player, "rankup", { rank = d.rank })
	Remote.notifyAll(string.format("%s is now a %s!", player.DisplayName, nextRank.name), "gold")
	ProgressionService.RankChanged:Fire(player, d.rank)
	return true, "Welcome to the rank of " .. nextRank.name
end

function ProgressionService:Start()
	Remote.on("Promote", function(player)
		return self:Promote(player)
	end, { rate = 1, burst = 3 })
end

return ProgressionService
