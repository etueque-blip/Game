--!strict
-- Pure game-balance formulas shared by server (authoritative) and client (display).
-- Keep this module free of Roblox services so it can be unit tested with Lune.

local Formulas = {}

local floor = math.floor

-- Progression --------------------------------------------------------------
function Formulas.xpToNext(level: number): number
	return floor(80 * level ^ 1.6) + 20
end

function Formulas.levelUpReward(level: number): number
	return 50 * level
end

-- Upgrades -----------------------------------------------------------------
export type UpgradeLevels = { clickValue: number, clickPower: number, passive: number, xpMult: number }

function Formulas.upgradeCost(baseCost: number, growth: number, level: number): number
	return floor(baseCost * growth ^ level)
end

function Formulas.rankMultiplier(rank: number): number
	return 1 + 0.15 * (rank - 1)
end

function Formulas.clickBase(levels: UpgradeLevels): number
	local l = levels.clickValue
	return 1 + l + floor(l ^ 1.35 * 0.25)
end

function Formulas.clickMultiplier(levels: UpgradeLevels, rank: number): number
	return (1 + 0.12 * levels.clickPower) * Formulas.rankMultiplier(rank)
end

function Formulas.clickValue(levels: UpgradeLevels, rank: number): number
	return math.max(1, floor(Formulas.clickBase(levels) * Formulas.clickMultiplier(levels, rank)))
end

function Formulas.critChance(levels: UpgradeLevels): number
	return math.min(0.2, 0.02 + 0.0045 * levels.clickPower)
end

Formulas.CRIT_MULTIPLIER = 10

-- Combo: rapid clicking builds a streak that adds up to +100% value.
function Formulas.comboMultiplier(streak: number): number
	return 1 + math.min(1, streak / 60)
end

function Formulas.passivePerMinute(levels: UpgradeLevels, rank: number): number
	local l = levels.passive
	if l <= 0 then
		return 0
	end
	return floor(10 * l * 1.04 ^ l * (1 + 0.05 * (rank - 1)))
end

function Formulas.stashCap(levels: UpgradeLevels, rank: number): number
	return math.max(500, Formulas.passivePerMinute(levels, rank) * 30)
end

function Formulas.xpMultiplier(levels: UpgradeLevels): number
	return 1 + 0.1 * levels.xpMult
end

-- Businesses ---------------------------------------------------------------
function Formulas.businessIncome(baseIncome: number, level: number, employees: number, bonus: number): number
	return baseIncome * 1.4 ^ (level - 1) * (1 + 0.1 * employees) * (1 + bonus)
end

function Formulas.businessCap(baseIncome: number, capMinutes: number, level: number): number
	return floor(baseIncome * capMinutes * 1.35 ^ (level - 1))
end

function Formulas.businessUpgradeCost(price: number, level: number): number
	return floor(price * 0.6 * 1.7 ^ (level - 1))
end

function Formulas.maxEmployees(level: number): number
	return 2 + level
end

function Formulas.employeeCost(price: number, employees: number): number
	return floor(price * 0.08 * 1.35 ^ employees)
end

-- Accrual of a storage that fills at `ratePerMinute` up to `cap`.
function Formulas.accrue(stored: number, since: number, now: number, ratePerMinute: number, cap: number): number
	if stored >= cap then
		return stored
	end
	local dt = math.max(0, now - since)
	return math.min(cap, stored + ratePerMinute * dt / 60)
end

-- Jobs ---------------------------------------------------------------------
function Formulas.jobPay(base: number, rank: number, rankBonus: number): number
	return floor(base * (1 + 0.2 * (rank - 1)) * (1 + rankBonus))
end

function Formulas.collectXp(amount: number): number
	return floor(math.sqrt(math.max(0, amount)) * 0.6)
end

-- Police -------------------------------------------------------------------
function Formulas.fine(base: number, rank: number, discount: number): number
	return floor(base * (1 + 0.35 * (rank - 1)) * (1 - discount))
end

function Formulas.bail(rank: number, secondsLeft: number): number
	return floor((300 + 250 * rank) * (1 + secondsLeft / 60))
end

function Formulas.jailSeconds(heat: number): number
	return math.clamp(floor(40 + heat * 1.2), 40, 180)
end

-- Heat 0..100 -> wanted status
function Formulas.wantedStatus(heat: number): string
	if heat >= 75 then
		return "Most Wanted"
	elseif heat >= 40 then
		return "Wanted"
	elseif heat >= 15 then
		return "Suspect"
	end
	return "Clean"
end

return Formulas
