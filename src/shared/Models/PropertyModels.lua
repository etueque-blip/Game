-- Luxury property models: Palm mansions (4 tiers), island estates (2 tiers),
-- penthouse interiors (2 tiers) and garage display bays.
-- Every builder takes the lot CFrame at ground level; LookVector = entrance.

local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Kit = require(Shared.Models.ModelKit)

local PropertyModels = {}

local WHITE = Color3.fromRGB(245, 243, 238)
local CREAM = Color3.fromRGB(236, 226, 205)
local GLASS = Color3.fromRGB(140, 190, 215)
local GOLD = Color3.fromRGB(212, 175, 55)
local DARK = Color3.fromRGB(40, 40, 46)
local WOOD = Color3.fromRGB(150, 110, 75)
local POOL = Color3.fromRGB(40, 170, 220)
local GRASS = Color3.fromRGB(90, 160, 80)

local function at(cf: CFrame, x: number, y: number, z: number): CFrame
	return cf * CFrame.new(x, y, z)
end

-- Hollow room: floor, 4 walls (door gap in the front wall, -Z) and glass strip.
local function room(m, cf: CFrame, w: number, d: number, h: number, wallColor: Color3, doorWidth: number?)
	local t = 1
	Kit.box(m, Vector3.new(w, 0.6, d), at(cf, 0, 0.3, 0), Color3.fromRGB(230, 225, 215), Enum.Material.Marble)
	Kit.box(m, Vector3.new(w, h, t), at(cf, 0, h / 2, d / 2), wallColor, Enum.Material.SmoothPlastic)
	Kit.box(m, Vector3.new(t, h, d), at(cf, w / 2, h / 2, 0), wallColor, Enum.Material.SmoothPlastic)
	Kit.box(m, Vector3.new(t, h, d), at(cf, -w / 2, h / 2, 0), wallColor, Enum.Material.SmoothPlastic)
	local door = doorWidth or 8
	local side = (w - door) / 2
	Kit.box(m, Vector3.new(side, h, t), at(cf, -(door / 2 + side / 2), h / 2, -d / 2), GLASS, Enum.Material.Glass, { Transparency = 0.45 })
	Kit.box(m, Vector3.new(side, h, t), at(cf, door / 2 + side / 2, h / 2, -d / 2), GLASS, Enum.Material.Glass, { Transparency = 0.45 })
	Kit.box(m, Vector3.new(door, 2, t), at(cf, 0, h - 1, -d / 2), wallColor, Enum.Material.SmoothPlastic)
	-- ceiling / upper floor slab
	Kit.box(m, Vector3.new(w + 1, 1, d + 1), at(cf, 0, h + 0.5, 0), WHITE, Enum.Material.SmoothPlastic)
end

local function sofa(m, cf: CFrame, color: Color3)
	Kit.box(m, Vector3.new(8, 1.6, 3), at(cf, 0, 1.4, 0), color, Enum.Material.Fabric, { CanCollide = true })
	Kit.box(m, Vector3.new(8, 2.4, 0.8), at(cf, 0, 2.4, 1.2), color, Enum.Material.Fabric)
	Kit.box(m, Vector3.new(0.8, 2, 3), at(cf, -4, 1.8, 0), color, Enum.Material.Fabric)
	Kit.box(m, Vector3.new(0.8, 2, 3), at(cf, 4, 1.8, 0), color, Enum.Material.Fabric)
end

local function furniture(m, cf: CFrame, w: number, d: number, luxury: boolean, ceilingHeight: number?)
	local accent = luxury and GOLD or Color3.fromRGB(70, 70, 80)
	sofa(m, at(cf, -w * 0.2, 0.6, d * 0.15), luxury and Color3.fromRGB(110, 20, 40) or Color3.fromRGB(220, 215, 205))
	Kit.box(m, Vector3.new(5, 1, 3), at(cf, -w * 0.2, 1.1, d * 0.15 - 4.5), accent, Enum.Material.Marble)
	-- TV on a media console
	Kit.box(m, Vector3.new(11, 2.2, 1.6), at(cf, -w * 0.2, 1.7, -d * 0.1), Color3.fromRGB(40, 32, 26), Enum.Material.Wood)
	Kit.box(m, Vector3.new(10, 5, 0.4), at(cf, -w * 0.2, 5.3, -d * 0.1), Color3.fromRGB(10, 10, 12), Enum.Material.Glass)
	-- dining table
	Kit.box(m, Vector3.new(8, 0.5, 4), at(cf, w * 0.22, 3, d * 0.1), Color3.fromRGB(230, 230, 230), Enum.Material.Marble)
	Kit.box(m, Vector3.new(1, 2.4, 1), at(cf, w * 0.22, 1.6, d * 0.1), accent, Enum.Material.Metal)
	-- rug & plants
	Kit.box(m, Vector3.new(12, 0.1, 8), at(cf, -w * 0.2, 0.65, d * 0.05), luxury and Color3.fromRGB(120, 30, 40) or Color3.fromRGB(200, 190, 170), Enum.Material.Fabric, { CanCollide = false })
	for _, x in ipairs({ -w / 2 + 3, w / 2 - 3 }) do
		Kit.vcyl(m, 2, 2, at(cf, x, 1.6, d / 2 - 3), Color3.fromRGB(200, 200, 200), Enum.Material.Marble)
		Kit.ball(m, 3, at(cf, x, 3.6, d / 2 - 3), GRASS, Enum.Material.Grass, { CanCollide = false })
	end
	if luxury then
		local ceiling = ceilingHeight or 10
		local chandelier = Kit.ball(m, 2.4, at(cf, 0, ceiling - 3, 0), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, { CanCollide = false })
		Kit.light(chandelier, Color3.fromRGB(255, 230, 180), 30, 1.2)
		Kit.vcyl(m, 2.2, 0.2, at(cf, 0, ceiling - 1.1, 0), GOLD, Enum.Material.Metal, { CanCollide = false })
	end
end

-- Pools on the ground use real (animated, reflective) terrain water. The
-- builder records each basin so PropertyService can carve and later refill it.
PropertyModels.pendingPools = {}

local function pool(m, cf: CFrame, w: number, d: number)
	local rim = Color3.fromRGB(240, 238, 232)
	for _, side in ipairs({ { 0, -d / 2 - 0.75, w + 3, 1.5 }, { 0, d / 2 + 0.75, w + 3, 1.5 }, { -w / 2 - 0.75, 0, 1.5, d }, { w / 2 + 0.75, 0, 1.5, d } }) do
		Kit.box(m, Vector3.new(side[3], 0.9, side[4]), at(cf, side[1], 0.45, side[2]), rim, Enum.Material.Marble)
	end
	-- pool lights glow under the water at night
	local glow = Kit.box(m, Vector3.new(w - 1, 0.2, 0.4), at(cf, 0, -2.6, d / 2 - 0.4), Color3.fromRGB(120, 220, 255), Enum.Material.Neon, {
		CanCollide = false,
		CanQuery = false,
	})
	CollectionService:AddTag(glow, "NightGlow")
	table.insert(PropertyModels.pendingPools, { cf = cf, size = Vector3.new(w, 4, d) })
end

local function sign(m, cf: CFrame, text: string)
	local post = Kit.box(m, Vector3.new(10, 3, 0.6), at(cf, 0, 2.5, 0), DARK, Enum.Material.SmoothPlastic)
	post.Name = "LotSign"
	for _, x in ipairs({ -4, 4 }) do
		Kit.box(m, Vector3.new(0.5, 1.2, 0.5), at(cf, x, 0.5, 0), GOLD, Enum.Material.Metal)
	end
	local _, label = Kit.sign(post, Enum.NormalId.Front, text, { pps = 14, color = GOLD })
	return post, label
end

-- Mansions ---------------------------------------------------------------------------
function PropertyModels.mansion(parent: Instance, lot: CFrame, tier: number, palm): Model
	local m = Kit.model("Mansion_T" .. tier, parent)
	if tier == 1 then
		room(m, at(lot, 0, 0.4, 6), 34, 24, 10, WHITE)
		furniture(m, at(lot, 0, 0.4, 6), 34, 24, false)
		Kit.box(m, Vector3.new(26, 9, 20), at(lot, 4, 15.9, 8), CREAM, Enum.Material.SmoothPlastic)
		Kit.box(m, Vector3.new(26.2, 2.5, 20.2), at(lot, 4, 15, 8), GLASS, Enum.Material.Glass, { Transparency = 0.3 })
		pool(m, at(lot, -6, 0.4, -18), 18, 8)
		Kit.box(m, Vector3.new(6, 0.4, 3), at(lot, -16, 1.2, -18), WOOD, Enum.Material.WoodPlanks)
	elseif tier == 2 then
		room(m, at(lot, 0, 0.4, 8), 42, 28, 11, Color3.fromRGB(230, 230, 230))
		furniture(m, at(lot, 0, 0.4, 8), 42, 28, false)
		-- cantilevered glass upper floor
		Kit.box(m, Vector3.new(46, 10, 22), at(lot, 4, 17, 4), GLASS, Enum.Material.Glass, { Transparency = 0.25, Reflectance = 0.2 })
		Kit.box(m, Vector3.new(47, 1, 23), at(lot, 4, 22.5, 4), WHITE, Enum.Material.SmoothPlastic)
		Kit.box(m, Vector3.new(47, 1, 23), at(lot, 4, 11.8, 4), DARK, Enum.Material.SmoothPlastic)
		Kit.vcyl(m, 0.5, 16, at(lot, 4, 23.2, 4), DARK, Enum.Material.Concrete)
		pool(m, at(lot, 0, 0.4, -18), 36, 8)
	elseif tier == 3 then
		room(m, at(lot, 0, 0.4, 6), 50, 32, 12, CREAM)
		furniture(m, at(lot, 0, 0.4, 6), 50, 32, true, 12)
		Kit.box(m, Vector3.new(44, 11, 28), at(lot, 0, 18.5, 8), WHITE, Enum.Material.SmoothPlastic)
		Kit.box(m, Vector3.new(44.2, 3, 28.2), at(lot, 0, 18, 8), GLASS, Enum.Material.Glass, { Transparency = 0.3 })
		Kit.box(m, Vector3.new(30, 9, 20), at(lot, 0, 28.5, 10), CREAM, Enum.Material.SmoothPlastic)
		Kit.box(m, Vector3.new(46, 0.8, 30), at(lot, 0, 24.4, 8), GOLD, Enum.Material.Foil)
		pool(m, at(lot, -8, 0.4, -20), 30, 10)
		for _, x in ipairs({ 18, 24 }) do
			Kit.box(m, Vector3.new(3, 4, 3), at(lot, x, 2.4, -20), GOLD, Enum.Material.Foil)
		end
	else
		-- Royal Palace
		room(m, at(lot, 0, 0.4, 6), 54, 36, 14, Color3.fromRGB(245, 235, 210))
		furniture(m, at(lot, 0, 0.4, 6), 54, 36, true, 14)
		-- throne
		Kit.box(m, Vector3.new(5, 7, 3), at(lot, 0, 4.4, 21), GOLD, Enum.Material.Foil)
		Kit.box(m, Vector3.new(4, 1.5, 4), at(lot, 0, 1.6, 19.5), Color3.fromRGB(140, 20, 40), Enum.Material.Fabric)
		Kit.box(m, Vector3.new(50, 12, 30), at(lot, 0, 21, 8), Color3.fromRGB(245, 235, 210), Enum.Material.Limestone)
		Kit.ball(m, 22, at(lot, 0, 30, 8), GOLD, Enum.Material.Foil, { Reflectance = 0.2 })
		for _, p in ipairs({ { -26, -10 }, { 26, -10 }, { -26, 24 }, { 26, 24 } }) do
			Kit.vcyl(m, 34, 6, at(lot, p[1], 17.4, p[2]), Color3.fromRGB(245, 235, 210), Enum.Material.Limestone)
			Kit.ball(m, 7, at(lot, p[1], 35, p[2]), GOLD, Enum.Material.Foil)
		end
		-- fountain garden
		Kit.vcyl(m, 1.2, 14, at(lot, 0, 1, -20), WHITE, Enum.Material.Marble)
		Kit.vcyl(m, 0.4, 12, at(lot, 0, 1.6, -20), POOL, Enum.Material.Glass, { Transparency = 0.2, CanCollide = false })
		Kit.vcyl(m, 6, 1.4, at(lot, 0, 4, -20), GOLD, Enum.Material.Foil)
		for _, x in ipairs({ -18, 18 }) do
			Kit.box(m, Vector3.new(10, 1, 14), at(lot, x, 0.9, -20), GRASS, Enum.Material.Grass)
		end
	end
	-- palms at the corners
	if palm then
		for _, p in ipairs({ { -27, -27 }, { 27, -27 } }) do
			Kit.palm(m, at(lot, p[1], 0, p[2]).Position, 14)
		end
	end
	return m
end

function PropertyModels.lotSign(parent: Instance, lot: CFrame, text: string)
	return sign(parent, at(lot, 20, 0.2, -28), text)
end

-- Garage display bays beside the mansion (up to 6 cars)
function PropertyModels.garageBays(parent: Instance, lot: CFrame, count: number)
	local m = Kit.model("GarageBays", parent)
	Kit.box(m, Vector3.new(58, 0.5, 12), at(lot, 0, 0.45, 34), Color3.fromRGB(60, 60, 66), Enum.Material.Concrete)
	Kit.box(m, Vector3.new(58, 0.6, 14), at(lot, 0, 9, 34), WHITE, Enum.Material.SmoothPlastic)
	local spots = {}
	for i = 1, count do
		local x = -24 + (i - 1) * 9.6
		table.insert(spots, at(lot, x, 0.7, 34) * CFrame.Angles(0, math.pi / 2, 0))
	end
	return m, spots
end

-- Island estates ----------------------------------------------------------------------
function PropertyModels.islandEstate(parent: Instance, center: CFrame, tier: number): Model
	local m = Kit.model("IslandEstate_T" .. tier, parent)
	if tier == 1 then
		room(m, at(center, 0, 0, 0), 30, 22, 10, WHITE)
		furniture(m, at(center, 0, 0, 0), 30, 22, false)
		Kit.wedge(m, Vector3.new(32, 5, 12), at(center, 0, 13, -6), WOOD, Enum.Material.WoodPlanks)
		Kit.wedge(m, Vector3.new(32, 5, 12), at(center, 0, 13, 6) * CFrame.Angles(0, math.pi, 0), WOOD, Enum.Material.WoodPlanks)
		pool(m, at(center, 0, 0, -24), 16, 8)
	else
		room(m, at(center, 0, 0, 0), 48, 34, 13, Color3.fromRGB(245, 235, 210))
		furniture(m, at(center, 0, 0, 0), 48, 34, true, 13)
		Kit.box(m, Vector3.new(44, 10, 30), at(center, 0, 19, 2), Color3.fromRGB(245, 235, 210), Enum.Material.Limestone)
		Kit.ball(m, 18, at(center, 0, 26, 2), GOLD, Enum.Material.Foil)
		for _, p in ipairs({ { -22, -16 }, { 22, -16 } }) do
			Kit.vcyl(m, 28, 5, at(center, p[1], 14, p[2]), Color3.fromRGB(245, 235, 210), Enum.Material.Limestone)
			Kit.ball(m, 6, at(center, p[1], 29, p[2]), GOLD, Enum.Material.Foil)
		end
		pool(m, at(center, 0, 0, -30), 36, 10)
		-- private airstrip & helipad
		Kit.box(m, Vector3.new(14, 0.4, 70), at(center, -42, 0.2, 0), Color3.fromRGB(60, 60, 66), Enum.Material.Asphalt)
		Kit.vcyl(m, 0.5, 18, at(center, 40, 0.3, 26), DARK, Enum.Material.Concrete)
	end
	return m
end

-- Penthouse interiors -------------------------------------------------------------------
function PropertyModels.penthouse(parent: Instance, floor: CFrame, tier: number, size: number): Model
	local m = Kit.model("Penthouse_T" .. tier, parent)
	local luxury = tier >= 2
	Kit.box(m, Vector3.new(size - 1, 0.2, size - 1), at(floor, 0, 0.1, 0), luxury and Color3.fromRGB(240, 235, 225) or Color3.fromRGB(205, 190, 165), luxury and Enum.Material.Marble or Enum.Material.WoodPlanks)
	furniture(m, at(floor, 0, 0, 4), size * 0.8, size * 0.6, luxury, 26)
	-- bedroom
	Kit.box(m, Vector3.new(10, 2, 12), at(floor, size * 0.3, 1.2, -size * 0.3), Color3.fromRGB(240, 240, 245), Enum.Material.Fabric)
	Kit.box(m, Vector3.new(10, 4, 1), at(floor, size * 0.3, 2.5, -size * 0.3 + 6.5), luxury and GOLD or WOOD, Enum.Material.SmoothPlastic)
	-- kitchen island
	Kit.box(m, Vector3.new(12, 3.4, 4), at(floor, -size * 0.25, 1.8, -size * 0.3), Color3.fromRGB(30, 30, 34), Enum.Material.Marble)
	-- piano
	Kit.box(m, Vector3.new(5, 3, 6), at(floor, size * 0.3, 1.6, size * 0.3), Color3.fromRGB(10, 10, 12), Enum.Material.SmoothPlastic, { Reflectance = 0.3 })
	if luxury then
		-- glass-floor pool & gold trims
		Kit.box(m, Vector3.new(16, 0.4, 8), at(floor, 0, 0.3, -size * 0.32), POOL, Enum.Material.Glass, { Transparency = 0.2, CanCollide = false })
		Kit.box(m, Vector3.new(size - 1, 0.4, 0.4), at(floor, 0, 0.4, size / 2 - 1), GOLD, Enum.Material.Foil, { CanCollide = false })
		Kit.box(m, Vector3.new(size - 1, 0.4, 0.4), at(floor, 0, 0.4, -size / 2 + 1), GOLD, Enum.Material.Foil, { CanCollide = false })
	end
	local lift = Kit.box(m, Vector3.new(6, 9, 1), at(floor, -size / 2 + 4, 4.5, size / 2 - 2), GOLD, Enum.Material.Foil)
	lift.Name = "PenthouseElevator"
	Kit.prompt(lift, "Ride down", "Private Elevator", { attributes = { Teleport = "penthouse_down" } })
	return m
end

return PropertyModels
