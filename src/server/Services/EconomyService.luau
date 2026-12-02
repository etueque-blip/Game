--!strict
-- Server-authoritative money. All cash / bank mutations go through here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Remote = require(script.Parent.Parent.Core.Remote)

local EconomyService = {}
EconomyService.CashEarned = Signal.new() -- (player, amount, reason)
EconomyService.CashSpent = Signal.new() -- (player, amount, reason)

local State: any

local MAX_MONEY = 1e15

EconomyService.ATMs = {
	Layout.point("hideout", "atm"),
	Layout.point("depot", "atm"),
	Layout.point("dealership", "atm"),
	Layout.point("bank", "atm1"),
	Layout.point("bank", "atm2"),
}

function EconomyService:Init(services: any)
	State = services.StateService
end

function EconomyService:Cash(player: Player): number
	local d = State:Data(player)
	return if d then d.cash else 0
end

function EconomyService:Total(player: Player): number
	local d = State:Data(player)
	return if d then d.cash + d.bank else 0
end

-- Adds earned cash to the wallet. `reason` is used for stats / signals.
function EconomyService:AddCash(player: Player, amount: number, reason: string?): number
	local d = State:Data(player)
	if not d or amount ~= amount or amount <= 0 then
		return 0
	end
	amount = math.floor(amount)
	d.cash = math.min(MAX_MONEY, d.cash + amount)
	d.stats.earned += amount
	State:Mark(player, "cash")
	EconomyService.CashEarned:Fire(player, amount, reason or "")
	return amount
end

function EconomyService:CanAfford(player: Player, amount: number, allowBank: boolean?): boolean
	local d = State:Data(player)
	if not d then
		return false
	end
	local pool = if allowBank then d.cash + d.bank else d.cash
	return pool >= amount
end

-- Spends from wallet first, then (optionally) the bank. Returns success.
function EconomyService:Spend(player: Player, amount: number, allowBank: boolean?, reason: string?): boolean
	local d = State:Data(player)
	if not d or amount ~= amount or amount < 0 then
		return false
	end
	amount = math.floor(amount)
	if not EconomyService:CanAfford(player, amount, allowBank) then
		return false
	end
	local fromCash = math.min(d.cash, amount)
	d.cash -= fromCash
	local rest = amount - fromCash
	if rest > 0 then
		d.bank -= rest
		State:Mark(player, "bank")
	end
	State:Mark(player, "cash")
	EconomyService.CashSpent:Fire(player, amount, reason or "")
	return true
end

-- Removes a share of wallet cash (arrests, robberies). Returns amount taken.
function EconomyService:Confiscate(player: Player, fraction: number): number
	local d = State:Data(player)
	if not d then
		return 0
	end
	local amount = math.floor(d.cash * math.clamp(fraction, 0, 1))
	d.cash -= amount
	State:Mark(player, "cash")
	return amount
end

function EconomyService:NearATM(player: Player): boolean
	for _, p in ipairs(EconomyService.ATMs) do
		if Remote.near(player, p, 14) then
			return true
		end
	end
	return false
end

function EconomyService:Start()
	Remote.on("Bank", function(player, payload)
		local p = Remote.V.table(payload)
		if not p then
			return false, "Invalid"
		end
		local op = Remote.V.oneOf(p.op, { deposit = true, withdraw = true })
		local amount = Remote.V.num(p.amount, 1, MAX_MONEY)
		if not op or not amount then
			return false, "Invalid amount"
		end
		amount = math.floor(amount)
		if not EconomyService:NearATM(player) then
			return false, "You need to be at an ATM."
		end
		local d = State:Data(player)
		if not d then
			return false, "Loading"
		end
		if op == "deposit" then
			amount = math.min(amount, d.cash)
			if amount <= 0 then
				return false, "No cash to deposit."
			end
			d.cash -= amount
			d.bank += amount
		else
			amount = math.min(amount, d.bank)
			if amount <= 0 then
				return false, "Your bank account is empty."
			end
			d.bank -= amount
			d.cash += amount
		end
		State:Mark(player, "cash")
		State:Mark(player, "bank")
		return true, (if op == "deposit" then "Deposited " else "Withdrew ") .. Format.money(amount)
	end, { rate = 3, burst = 6 })
end

return EconomyService
