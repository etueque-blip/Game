-- Vehicle paint finishes. "free" paints are available to everyone; the rest
-- are unlocked by rank rewards.

local Paints = {}

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Paints.List = {
	{ id = "factory", name = "Factory Colour", free = true },
	{ id = "white", name = "Arctic White", free = true, color = c(245, 245, 245) },
	{ id = "black", name = "Midnight Black", free = true, color = c(18, 18, 22) },
	{ id = "red", name = "Racing Red", free = true, color = c(200, 20, 25) },
	{ id = "blue", name = "Gulf Blue", free = true, color = c(25, 90, 200) },
	{ id = "sand", name = "Desert Sand", free = true, color = c(215, 190, 140) },
	{ id = "green", name = "Emerald", free = true, color = c(10, 140, 80) },
	{ id = "purple", name = "Royal Purple", free = true, color = c(110, 40, 160) },
	{ id = "pearl", name = "Pearl White", color = c(250, 245, 235), reflect = 0.25 },
	{ id = "gold", name = "Gold", color = c(212, 175, 55), material = "Foil", reflect = 0.3 },
	{ id = "chrome", name = "Chrome", color = c(205, 210, 220), material = "Foil", reflect = 0.6 },
	{ id = "diamond", name = "Diamond Ice", color = c(185, 235, 255), material = "Glass", reflect = 0.5 },
	{ id = "royalgold", name = "Royal Gold", color = c(255, 196, 40), material = "Neon" },
	{ id = "royalcrown", name = "Royal Crown", color = c(120, 20, 160), material = "Foil", reflect = 0.4 },
}

Paints.ById = {}
for i, p in ipairs(Paints.List) do
	p.order = i
	Paints.ById[p.id] = p
end

return Paints
