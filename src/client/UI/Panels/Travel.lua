-- Fast travel around Dubai.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Locations = require(Shared.Locations)
local Ranks = require(Shared.Config.Ranks)
local Properties = require(Shared.Config.Properties)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local Window = require(UI.Window)
local State = require(UI.Parent.State)

local DESCRIPTIONS = {
	plot = "Your desert oil field, rigs and corporate HQ.",
	downtown = "The Sky Tower, dancing fountains and the global leaderboard.",
	skydeck = "The observation deck at the top of the tallest tower on Earth.",
	mall = "Luxury boutiques and limited-time items.",
	dealer = "Supercars from Emirates Motors.",
	exchange = "Trade oil and follow the markets.",
	business = "Invest in hotels, malls, banks and more.",
	carmeet = "Show off your cars at car meets.",
	marina = "Yacht club, canal towers and the Marina Sky Tower penthouses.",
	palm = "The Palm islands - mansion lots for every tycoon.",
	sailhotel = "The iconic sail-shaped seven-star hotel.",
	port = "Jebel Port - contracts, cranes and supertankers.",
	airport = "Private aviation terminal and runway for jets.",
	oilfields = "The desert highway lined with oil fields.",
	mansion = "Your mansion on the Palm.",
	penthouse = "Your private floor in the Marina Sky Tower.",
	island = "Your private island in the World Islands.",
}

local function buildList(container)
	local scroll = Kit.scroll(container)
	local cards = {}
	for i, poi in ipairs(Locations.POIs) do
		local id = poi.id
		cards[id] = Kit.item(scroll, {
			order = i,
			icon = poi.icon,
			title = poi.name,
			desc = DESCRIPTIONS[id] or "",
			button = "Go",
			height = 76,
			onClick = function()
				local result = State.call("Travel", { id = id })
				if result.ok then
					Window.close()
				end
			end,
		})
	end
	return function()
		local data = State.data
		if not data then
			return
		end
		for _, poi in ipairs(Locations.POIs) do
			local c = cards[poi.id]
			local enabled = true
			local info = ""
			if poi.rank and data.rank < poi.rank then
				enabled = false
				info = "Unlocks at " .. Ranks.get(poi.rank).name
			end
			if poi.id == "mansion" or poi.id == "penthouse" or poi.id == "island" then
				local best = Properties.best(data.properties, poi.id)
				if not best then
					enabled = false
					info = "Buy one in the Luxury Shop"
				else
					info = best.name
				end
			end
			c.info.Text = info
			c.info.TextColor3 = enabled and Theme.gold or Theme.muted
			Kit.setButton(c.button, "Go", enabled)
		end
	end
end

return {
	id = "travel",
	title = "Travel Dubai",
	icon = "🗺️",
	tabs = {
		{ id = "places", label = "Destinations", build = buildList },
	},
}
