-- DUBAI SHEIKH TYCOON - server bootstrap.
-- Loads every service, runs Init (in order) then Start (in order).

local Registry = require(script.Parent.Registry)
local Services = script.Parent.Services

local ORDER = {
	"DataService",
	"GlobalState",
	"PlayerState",
	"Actions",
	"WorldService",
	"MarketService",
	"EventService",
	"VehicleService",
	"ShopService",
	"PlotService",
	"PropertyService",
	"BodyguardService",
	"OilService",
	"ContractService",
	"BusinessService",
	"ClickerService",
	"RankService",
	"DailyService",
	"SocialService",
	"CompanyService",
	"ChallengeService",
	"LeaderboardService",
	"TravelService",
}

for _, name in ipairs(ORDER) do
	Registry[name] = require(Services:WaitForChild(name))
end

for _, name in ipairs(ORDER) do
	local service = Registry[name]
	if service.Init then
		local ok, err = pcall(service.Init)
		if not ok then
			warn("[Main] " .. name .. ".Init failed: " .. tostring(err))
		end
	end
end

-- PlayerState.Start connects PlayerAdded; every other service must be ready
-- before the first profile loads, so it starts last.
local deferred = { PlayerState = true }
for _, name in ipairs(ORDER) do
	local service = Registry[name]
	if service.Start and not deferred[name] then
		local ok, err = pcall(service.Start)
		if not ok then
			warn("[Main] " .. name .. ".Start failed: " .. tostring(err))
		end
	end
end
Registry.PlayerState.Start()

print("[DubaiSheikhTycoon] Server ready - " .. #ORDER .. " services running.")
