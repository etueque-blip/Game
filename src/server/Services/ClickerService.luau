--!strict
-- Hustle clicker + clicker upgrades. Clicks are rate limited and valued on the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Remote = require(script.Parent.Parent.Core.Remote)

local ClickerService = {}

local State: any
local Economy: any
local Progression: any

local MAX_CLICKS_PER_SECOND = 12
local COMBO_WINDOW = 0.6
local CLICKS_PER_XP = 4

type ClickState = { streak: number, last: number, xpAcc: number }
local clickState: { [Player]: ClickState } = {}

function ClickerService:Init(services: any)
	State = services.StateService
	Economy = services.EconomyService
	Progression = services.ProgressionService
end

local function handleClick(player: Player)
	local d = State:Data(player)
	if not d then
		return
	end
	if not Remote.allowCustom(player, "click", MAX_CLICKS_PER_SECOND, MAX_CLICKS_PER_SECOND + 3) then
		return
	end
	local session = State:Session(player)
	if session and session.jailed then
		return -- no hustling from a cell
	end
	local cs = clickState[player]
	if not cs then
		cs = { streak = 0, last = 0, xpAcc = 0 }
		clickState[player] = cs
	end
	local now = os.clock()
	if now - cs.last <= COMBO_WINDOW then
		cs.streak += 1
	else
		cs.streak = 0
	end
	cs.last = now

	local value = Formulas.clickValue(d.upgrades, d.rank) * Formulas.comboMultiplier(cs.streak)
	local crit = math.random() < Formulas.critChance(d.upgrades)
	if crit then
		value *= Formulas.CRIT_MULTIPLIER
	end
	value = math.floor(value)
	Economy:AddCash(player, value, "click")
	d.stats.clicks += 1
	State:Mark(player, "stats")
	if crit then
		Remote.event(player, "crit", { amount = value })
	end

	cs.xpAcc += 1
	if cs.xpAcc >= CLICKS_PER_XP then
		cs.xpAcc = 0
		Progression:AddXp(player, 1, "click")
	end
end

local function buyUpgrade(player: Player, payload: any): (boolean, string?)
	local p = Remote.V.table(payload)
	if not p then
		return false, "Invalid"
	end
	local id = Remote.V.oneOf(p.id, Upgrades)
	local count = Remote.V.int(p.count, 1, 100) or 1
	if not id then
		return false, "Unknown upgrade"
	end
	local def = Upgrades[id]
	local d = State:Data(player)
	if not d then
		return false, "Loading"
	end
	local bought = 0
	local spent = 0
	for _ = 1, count do
		local level = d.upgrades[id]
		if level >= def.maxLevel then
			break
		end
		local cost = Formulas.upgradeCost(def.baseCost, def.growth, level)
		if not Economy:Spend(player, cost, false, "upgrade") then
			break
		end
		d.upgrades[id] = level + 1
		bought += 1
		spent += cost
	end
	if bought == 0 then
		if d.upgrades[id] >= def.maxLevel then
			return false, def.name .. " is maxed out."
		end
		return false, "Not enough cash."
	end
	if id == "passive" then
		-- settle the stash at the old rate before the new rate applies
		ClickerService:SettleStash(player, d.upgrades.passive - bought)
	end
	State:Mark(player, "upgrades")
	return true, string.format("%s -> Lv %d (%s)", def.name, d.upgrades[id], Format.money(spent))
end

-- Passive income stash (collected physically at the Hideout) ---------------------
function ClickerService:StashRate(player: Player, overrideLevel: number?): number
	local d = State:Data(player)
	if not d then
		return 0
	end
	local levels = d.upgrades
	if overrideLevel then
		levels = table.clone(d.upgrades)
		levels.passive = overrideLevel
	end
	return Formulas.passivePerMinute(levels, d.rank)
end

function ClickerService:StashCap(player: Player): number
	local d = State:Data(player)
	if not d then
		return 0
	end
	return Formulas.stashCap(d.upgrades, d.rank)
end

-- Bakes accrued passive money into stash.stored and resets the timestamp.
function ClickerService:SettleStash(player: Player, rateLevel: number?)
	local d = State:Data(player)
	if not d then
		return
	end
	local now = os.time()
	local stash = d.stash
	if stash.t == 0 then
		stash.t = now
	end
	local rate = self:StashRate(player, rateLevel)
	stash.stored = Formulas.accrue(stash.stored, stash.t, now, rate, self:StashCap(player))
	stash.t = now
	State:Mark(player, "stash")
end

function ClickerService:Start()
	Net.event("Click").OnServerEvent:Connect(handleClick)
	Remote.on("BuyUpgrade", buyUpgrade, { rate = 6, burst = 10 })
	State.PlayerReady:Connect(function(player)
		self:SettleStash(player)
	end)
	State.PlayerLeaving:Connect(function(player)
		clickState[player] = nil
	end)
end

return ClickerService
