-- Builds the world at server start and keeps live world displays updated
-- (oil exchange ticker, showroom vehicles).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Format = require(Shared.Format)

local WorldBuilder = require(script.Parent.Parent.World.WorldBuilder)
local Registry = require(script.Parent.Parent.Registry)

local WorldService = {}
WorldService.refs = {}

function WorldService.Init()
	local start = os.clock()
	WorldService.refs = WorldBuilder.build()
	print(string.format("[WorldService] Dubai built in %.2fs", os.clock() - start))
end

local function placeDisplays()
	local refs = WorldService.refs
	local folder = Instance.new("Folder")
	folder.Name = "Showrooms"
	folder.Parent = refs.world
	local VS = Registry.VehicleService
	local dealer = { "veloce", "tempesta", "phantom" }
	for i, cf in ipairs(refs.dealerDisplays or {}) do
		pcall(VS.placeDisplay, dealer[i], cf - Vector3.new(0, 3, 0), folder, nil, "full")
	end
	local marina = { "cruiser42", "azure88" }
	for i, cf in ipairs(refs.marinaDisplays or {}) do
		pcall(VS.placeDisplay, marina[i], cf - Vector3.new(0, 1, 0), folder)
	end
	if refs.airportDisplay then
		pcall(VS.placeDisplay, "gulffalcon", refs.airportDisplay - Vector3.new(0, 6, 0), folder)
	end
end

function WorldService.Start()
	placeDisplays()
	task.spawn(function()
		local last = nil
		while true do
			task.wait(5)
			local label = WorldService.refs.exchangeLabel
			local market = Registry.MarketService
			if label and market then
				local crude = market.crude()
				local arrow = (last and crude < last) and "▼" or "▲"
				last = crude
				local event = market.event()
				label.Text = string.format(
					"CRUDE %s %s  ·  REFINED %s%s",
					Format.price(crude),
					arrow,
					Format.price(market.refined()),
					event and ("  ·  " .. string.upper(event.name)) or ""
				)
				label.TextColor3 = arrow == "▲" and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 90, 90)
			end
		end
	end)
end

return WorldService
