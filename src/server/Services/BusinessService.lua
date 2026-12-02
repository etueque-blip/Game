-- Business empire: buy and upgrade businesses that pay passive income.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Businesses = require(Shared.Config.Businesses)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local Registry = require(script.Parent.Parent.Registry)

local BusinessService = {}

local function ps()
	return Registry.PlayerState
end

local function registerActions()
	local Actions = Registry.Actions

	Actions.register("BuyBusiness", function(_player, profile, payload)
		local id = Actions.str(payload.id, 20)
		local def = id and Businesses.ById[id]
		if not def then
			return false, "Invalid business"
		end
		local data = profile.data
		if (data.businesses[id] or 0) > 0 then
			return false, "You already own this business"
		end
		if data.rank < def.rank then
			return false, "Requires rank " .. def.rank
		end
		if not ps().spend(profile, def.cost, "businesses", true) then
			return false, "Not enough cash (" .. Format.money(def.cost) .. ")"
		end
		data.businesses[id] = 1
		ps().progress(profile, "upgrades", 1)
		Registry.PlotService.refresh(profile)
		ps().notifyAll("🏢 " .. profile.player.DisplayName .. " acquired " .. def.name .. "!", "event")
		return true, "You now own " .. def.name .. "!"
	end)

	-- count: number of levels to buy (1, 10 or "max" = -1)
	Actions.register("UpgradeBusiness", function(_player, profile, payload)
		local id = Actions.str(payload.id, 20)
		local def = id and Businesses.ById[id]
		if not def then
			return false, "Invalid business"
		end
		local data = profile.data
		local level = data.businesses[id] or 0
		if level <= 0 then
			return false, "Buy the business first"
		end
		local count = Actions.int(payload.count, -1, 50) or 1
		if count == 0 then
			count = 1
		end
		local bought = 0
		local spent = 0
		while (count == -1 or bought < count) and level < Businesses.MAX_LEVEL do
			local cost = Formulas.businessUpgradeCost(id, level)
			if not ps().spend(profile, cost, "businesses", true) then
				break
			end
			spent += cost
			level += 1
			bought += 1
		end
		if bought == 0 then
			if level >= Businesses.MAX_LEVEL then
				return false, "Business is at max level"
			end
			return false, "Not enough cash (" .. Format.money(Formulas.businessUpgradeCost(id, level)) .. ")"
		end
		local milestonesBefore = Formulas.businessMilestones(data.businesses[id])
		data.businesses[id] = level
		ps().progress(profile, "upgrades", bought)
		local milestonesAfter = Formulas.businessMilestones(level)
		if milestonesAfter > milestonesBefore then
			local name = def.milestoneNames[milestonesAfter] or "Milestone"
			ps().notify(profile.player, "🌟 " .. def.name .. " milestone: " .. name .. "! Income doubled.", "success")
		end
		Registry.PlotService.refresh(profile)
		return true, string.format("%s upgraded to level %d (%s)", def.name, level, Format.money(spent))
	end)
end

function BusinessService.Start()
	registerActions()
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(1)
			local now = os.clock()
			local dt = math.min(5, now - last)
			last = now
			for _, profile in ipairs(Registry.PlayerState.all()) do
				local ok, err = pcall(function()
					local income = Formulas.totalBusinessIncome(profile.data, ps().mods(profile)) * dt
					if income > 0 then
						ps().addCash(profile, income, "businesses")
						ps().progress(profile, "bizincome", income)
					end
				end)
				if not ok then
					warn("[BusinessService] tick error:", err)
				end
			end
		end
	end)
end

return BusinessService
