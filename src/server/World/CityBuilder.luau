--!strict
-- Builds the whole city procedurally (deterministic). If a "City" model already
-- exists in Workspace (e.g. you baked / edited it in Studio) it is reused as-is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.Props)
local Buildings = require(script.Parent.Buildings)

local CityBuilder = {}
local C = Kit.C
local M = Kit.mat
local rng = Props.rng

local LOT = Layout.LOT_Y
local RC = Layout.roadCoord

-- Roads ---------------------------------------------------------------------------
local function buildRoads(parent: Instance)
	local roads = Kit.folder(parent, "Roads")
	local marks = Kit.folder(parent, "RoadMarkings")
	local yellow = Color3.fromRGB(230, 190, 40)
	local white = Color3.fromRGB(230, 230, 225)
	local ext = Layout.HALF + 20
	for k = 0, 6 do
		local c = RC(k)
		-- east/west road: continuous
		Kit.part(roads, Vector3.new(ext * 2, 0.2, 40), CFrame.new(0, -0.05, c), C.asphalt, M("Asphalt"))
		-- north/south road: segments between intersections
		for l = 0, 5 do
			local z0, z1 = RC(l) + 20, RC(l + 1) - 20
			Kit.part(roads, Vector3.new(40, 0.2, z1 - z0), CFrame.new(c, -0.05, (z0 + z1) / 2), C.asphalt, M("Asphalt"))
		end
		-- markings on every segment between intersections
		for s = 0, 5 do
			local a0, a1 = RC(s) + 20, RC(s + 1) - 20
			local mid, len = (a0 + a1) / 2, a1 - a0
			-- E/W road (constant z = c)
			for _, off in ipairs({ -0.4, 0.4 }) do
				Kit.deco(marks, Vector3.new(len, 0.05, 0.25), CFrame.new(mid, 0.07, c + off), yellow, M("SmoothPlastic"))
				Kit.deco(marks, Vector3.new(0.25, 0.05, len), CFrame.new(c + off, 0.07, mid), yellow, M("SmoothPlastic"))
			end
			for _, lane in ipairs({ -10, 10 }) do
				for d = 0, math.floor(len / 16) - 1 do
					local p = a0 + 8 + d * 16
					Kit.deco(marks, Vector3.new(7, 0.05, 0.35), CFrame.new(p, 0.07, c + lane), white, M("SmoothPlastic"))
					Kit.deco(marks, Vector3.new(0.35, 0.05, 7), CFrame.new(c + lane, 0.07, p), white, M("SmoothPlastic"))
				end
			end
		end
	end
	-- crosswalks + stop lines at inner intersections
	for k = 1, 5 do
		for l = 1, 5 do
			local x, z = RC(k), RC(l)
			for _, dir in ipairs({ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }) do
				local side = Vector3.new(-dir.Z, 0, dir.X)
				local base = Vector3.new(x, 0.07, z) + dir * 23
				for i = -2, 3 do
					local p = base + side * (i * 6.6 - 3.3)
					local size = if dir.X ~= 0 then Vector3.new(4, 0.05, 3.2) else Vector3.new(3.2, 0.05, 4)
					Kit.deco(marks, size, CFrame.new(p), white, M("SmoothPlastic"))
				end
			end
		end
	end
end

-- Traffic lights (client animates them, NPC traffic obeys the same clock) -------------
local function trafficLight(parent: Instance, corner: Vector3, faceDir: Vector3, axis: string)
	local m = Kit.model(parent, "TrafficLight")
	local poleC = Color3.fromRGB(40, 42, 46)
	Kit.pillar(m, corner, 15, 0.6, poleC, M("Metal"))
	local headPos = corner + Vector3.new(0, 13, 0) - faceDir * 0.1
	local headCf = CFrame.lookAt(headPos, headPos + faceDir)
	Kit.deco(m, Vector3.new(1.4, 4, 1), headCf, Color3.fromRGB(25, 25, 25), M("Metal"))
	local names = { "Red", "Yellow", "Green" }
	for i, name in ipairs(names) do
		local lamp = Kit.deco(m, Vector3.new(0.9, 0.9, 0.2), headCf * CFrame.new(0, 1.3 - (i - 1) * 1.3, -0.55), Color3.fromRGB(40, 40, 40), Enum.Material.SmoothPlastic)
		lamp.Name = name
	end
	m:SetAttribute("Axis", axis)
	Kit.tag(m, "TrafficLight")
	return m
end

local function buildTrafficLights(parent: Instance)
	local folder = Kit.folder(parent, "TrafficLights")
	for _, node in ipairs(Layout.TrafficLightNodes) do
		local x, z = RC(node[1]), RC(node[2])
		local o = 22
		-- one light per approach, on the far-right corner, facing incoming traffic
		trafficLight(folder, Vector3.new(x + o, LOT, z + o), Vector3.new(0, 0, 1), "z") -- seen by north-bound traffic
		trafficLight(folder, Vector3.new(x - o, LOT, z - o), Vector3.new(0, 0, -1), "z") -- south-bound
		trafficLight(folder, Vector3.new(x - o, LOT, z + o), Vector3.new(-1, 0, 0), "x") -- east-bound
		trafficLight(folder, Vector3.new(x + o, LOT, z - o), Vector3.new(1, 0, 0), "x") -- west-bound
	end
end

-- Blocks ------------------------------------------------------------------------------
local LOT_STYLE: { [string]: { color: Color3, mat: string } } = {
	grass = { color = C.grass, mat = "Grass" },
	plaza = { color = Color3.fromRGB(170, 165, 158), mat = "Slate" },
	concrete = { color = Color3.fromRGB(110, 108, 104), mat = "Concrete" },
	luxury = { color = Color3.fromRGB(88, 140, 70), mat = "Grass" },
	dirt = { color = Color3.fromRGB(120, 100, 75), mat = "Ground" },
}

local function blockBase(parent: Instance, i: number, j: number, lotStyle: string): Model
	local c = Layout.blockCenter(i, j)
	local m = Kit.model(parent, string.format("Block_%d_%d", i, j))
	-- sidewalk slab (kerb edge is the slab edge)
	Kit.part(m, Vector3.new(160, LOT, 160), CFrame.new(c.X, LOT / 2, c.Z), C.sidewalk, M("Pavement"))
	-- kerb trim
	for _, s in ipairs({ { 0, -79.6, 160, 0.8 }, { 0, 79.6, 160, 0.8 }, { -79.6, 0, 0.8, 160 }, { 79.6, 0, 0.8, 160 } }) do
		Kit.deco(m, Vector3.new(s[3], 0.06, s[4]), CFrame.new(c.X + s[1], LOT + 0.03, c.Z + s[2]), C.kerb, M("Concrete"))
	end
	local style = LOT_STYLE[lotStyle]
	if style then
		Kit.part(m, Vector3.new(140, 0.1, 140), CFrame.new(c.X, LOT + 0.05, c.Z), style.color, M(style.mat))
	end
	-- street lamps (2 per side) + trees between them in green districts
	local district = Layout.blockDistrict(i, j)
	local gold = district == "Luxury"
	for _, side in ipairs({ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }) do
		local along = Vector3.new(-side.Z, 0, side.X)
		for _, t in ipairs({ -40, 40 }) do
			local p = Vector3.new(c.X, LOT, c.Z) + side * 76 + along * t
			Props.streetLamp(m, p, side, gold)
		end
		if district == "Residential" or district == "Luxury" then
			local p = Vector3.new(c.X, LOT, c.Z) + side * 75 + along * 0
			if gold then
				Props.palm(m, p, 0.9)
			else
				Props.tree(m, p, 0.85)
			end
		end
		if rng:NextNumber() < 0.5 then
			Props.hydrant(m, Vector3.new(c.X, LOT, c.Z) + side * 77 + along * 60)
		end
	end
	return m
end

local GLASS_STYLES = {
	{ glass = Color3.fromRGB(60, 100, 135), frame = Color3.fromRGB(200, 200, 205), slab = Color3.fromRGB(180, 180, 185) },
	{ glass = Color3.fromRGB(35, 45, 60), frame = Color3.fromRGB(30, 30, 34), slab = Color3.fromRGB(60, 60, 66) },
	{ glass = Color3.fromRGB(70, 130, 130), frame = Color3.fromRGB(220, 220, 215), slab = Color3.fromRGB(200, 200, 195) },
	{ glass = Color3.fromRGB(110, 90, 70), frame = Color3.fromRGB(60, 50, 40), slab = Color3.fromRGB(90, 80, 70), crown = Color3.fromRGB(255, 200, 120) },
	{ glass = Color3.fromRGB(80, 90, 120), frame = Color3.fromRGB(170, 175, 190), slab = Color3.fromRGB(150, 155, 170), crown = Color3.fromRGB(120, 180, 255) },
}

local function skyscrapers(m: Model, i: number, j: number, count: number)
	local c = Layout.blockCenter(i, j)
	local spots = if count >= 4
		then { { -36, -36 }, { 36, -36 }, { -36, 36 }, { 36, 36 } }
		elseif count == 2 then { { -32, 0 }, { 36, 0 } }
		else { { 0, 0 } }
	for n = 1, count do
		local s = spots[n]
		local W = rng:NextInteger(46, 60)
		local D = rng:NextInteger(46, 60)
		local H = rng:NextInteger(9, 22) * 12
		local style = GLASS_STYLES[rng:NextInteger(1, #GLASS_STYLES)]
		local facing = if s[2] < 0 then 0 else math.pi
		local cf = CFrame.new(c.X + s[1], LOT, c.Z + s[2]) * CFrame.Angles(0, facing, 0)
		Props.tower(m, "Tower", cf, W, H, D, style :: any)
		-- setback crown on very tall towers
		if H > 200 then
			Props.tower(m, "TowerTop", cf * CFrame.new(0, H + 1, 0), W * 0.6, 36, D * 0.6, style :: any)
		end
	end
end

local function houses(m: Model, i: number, j: number)
	for _, h in ipairs(Layout.Houses) do
		local c = Layout.blockCenter(i, j)
		if math.abs(h.cf.Position.X - c.X) < 80 and math.abs(h.cf.Position.Z - c.Z) < 80 then
			if h.villa then
				Props.villa(m, h.cf, h.size.X, h.size.Y, h.size.Z, h.address)
			else
				Props.house(m, h.cf, h.size.X, h.size.Y, h.size.Z, h.address)
			end
		end
	end
	-- backyard trees & fences between rows
	local c = Layout.blockCenter(i, j)
	for _, x in ipairs({ -60, -22, 22, 60 }) do
		Props.tree(m, Vector3.new(c.X + x, LOT, c.Z + rng:NextNumber(-6, 6)), rng:NextNumber(0.8, 1.15))
	end
	Kit.part(m, Vector3.new(130, 4, 0.4), CFrame.new(c.X, LOT + 2, c.Z), Color3.fromRGB(140, 110, 80), M("WoodPlanks"))
end

local function park(m: Model, i: number, j: number, name: string)
	local c = Layout.blockCenter(i, j)
	-- paths
	Kit.part(m, Vector3.new(140, 0.12, 8), CFrame.new(c.X, LOT + 0.12, c.Z), C.sidewalk, M("Cobblestone"))
	Kit.part(m, Vector3.new(8, 0.12, 140), CFrame.new(c.X, LOT + 0.12, c.Z), C.sidewalk, M("Cobblestone"))
	for _, q in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		for t = 1, 3 do
			local p = Vector3.new(c.X + q[1] * (18 + t * 14), LOT, c.Z + q[2] * (20 + rng:NextNumber(0, 40)))
			if i >= 3 and j >= 3 then
				Props.palm(m, p, rng:NextNumber(0.9, 1.2))
			else
				Props.tree(m, p, rng:NextNumber(0.9, 1.3))
			end
		end
		Props.bench(m, CFrame.new(c.X + q[1] * 14, LOT, c.Z + q[2] * 8) * CFrame.Angles(0, if q[2] < 0 then 0 else math.pi, 0))
	end
	local sign = Kit.sign(m, name, Vector3.new(16, 3, 0.6), CFrame.new(c.X, LOT + 3, c.Z - 72), Color3.fromRGB(40, 60, 40), C.white, Enum.Font.Garamond, false)
	local _ = sign
end

local function turfPoint(parent: Instance, district: string)
	local pos = Layout.Turf[district]
	local m = Kit.model(parent, "Turf_" .. district)
	local r = Layout.TURF_RADIUS
	Kit.part(m, Vector3.new(0.3, r * 2, r * 2), CFrame.new(pos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(60, 60, 64), M("Slate"), { Shape = Enum.PartType.Cylinder })
	local ring = Kit.deco(m, Vector3.new(0.35, r * 2 + 1, r * 2 + 1), CFrame.new(pos + Vector3.new(0, 0.24, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(200, 200, 200), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 0.5, Name = "Ring" })
	local _ = ring
	Kit.pillar(m, pos, 28, 0.8, C.metal, M("Metal"))
	local flag = Kit.deco(m, Vector3.new(0.2, 6, 10), CFrame.new(pos + Vector3.new(0, 24, 5)), Color3.fromRGB(200, 200, 200), M("Fabric"), { Name = "Flag" })
	Kit.signText(flag, "UNCLAIMED", C.black, Enum.Font.GothamBlack, Enum.NormalId.Right)
	Kit.signText(flag, "UNCLAIMED", C.black, Enum.Font.GothamBlack, Enum.NormalId.Left)
	m:SetAttribute("District", district)
	Kit.tag(m, "TurfPoint")
	Buildings.collectPoint(m, CFrame.new(pos + Vector3.new(8, 0, -8)), "tribute", district, district .. " Tribute", "box")
	return m
end

-- District fillers ---------------------------------------------------------------------
local function residentialFill(m: Model, i: number, j: number)
	local c = Layout.blockCenter(i, j)
	if i == 1 and j == 0 then
		Props.apartment(m, "Apartments", CFrame.new(c.X - 34, LOT, c.Z - 30), 56, 50, 40, Color3.fromRGB(150, 90, 70))
		Props.apartment(m, "Apartments", CFrame.new(c.X + 36, LOT, c.Z + 30) * CFrame.Angles(0, math.pi, 0), 52, 60, 40, Color3.fromRGB(170, 160, 140))
		Props.apartment(m, "Apartments", CFrame.new(c.X - 34, LOT, c.Z + 40) * CFrame.Angles(0, math.pi, 0), 50, 40, 36, Color3.fromRGB(120, 80, 70))
	elseif i == 1 and j == 1 then
		-- Sunset Apartments block: parking lot + playground
		for n = 0, 5 do
			Kit.deco(m, Vector3.new(0.4, 0.06, 16), CFrame.new(c.X + 44 + (n % 3) * 10, LOT + 0.12, c.Z - 50 + math.floor(n / 3) * 22), C.white, M("SmoothPlastic"))
		end
		Props.car(m, CFrame.new(c.X + 49, LOT, c.Z - 50), Color3.fromRGB(130, 30, 30))
		Props.car(m, CFrame.new(c.X + 59, LOT, c.Z - 28), Color3.fromRGB(40, 60, 110))
		Props.apartment(m, "Apartments", CFrame.new(c.X, LOT, c.Z + 56) * CFrame.Angles(0, math.pi, 0), 110, 30, 24, Color3.fromRGB(165, 150, 130))
	elseif i == 2 and j == 1 then
		Buildings.storefront(m, CFrame.new(c.X - 5, LOT, c.Z - 45), 30, 28, 14, "Lucky Wash", Color3.fromRGB(110, 70, 60), Color3.fromRGB(40, 120, 180))
		Buildings.storefront(m, CFrame.new(c.X + 35, LOT, c.Z - 45), 30, 28, 14, "Tony's Pizzeria", Color3.fromRGB(150, 90, 60), Color3.fromRGB(180, 40, 40))
		Props.apartment(m, "Apartments", CFrame.new(c.X, LOT, c.Z + 34) * CFrame.Angles(0, math.pi, 0), 120, 36, 40, Color3.fromRGB(140, 110, 90))
	elseif i == 2 and j == 2 then
		Props.apartment(m, "Apartments", CFrame.new(c.X - 30, LOT, c.Z - 28), 60, 70, 44, Color3.fromRGB(180, 170, 150))
		-- basketball court
		local court = CFrame.new(c.X + 32, LOT + 0.15, c.Z + 30)
		Kit.part(m, Vector3.new(40, 0.1, 60), court, Color3.fromRGB(180, 90, 50), M("Rubber"))
		for _, z in ipairs({ -28, 28 }) do
			Kit.pillar(m, (court * CFrame.new(0, 0, z)).Position, 12, 0.6, C.metal, M("Metal"))
			Kit.part(m, Vector3.new(6, 4, 0.3), court * CFrame.new(0, 11, z - math.sign(z) * 0.5), C.white, M("SmoothPlastic"))
		end
		Props.tree(m, Vector3.new(c.X - 50, LOT, c.Z + 40), 1.1)
	end
end

local function downtownFill(m: Model, i: number, j: number)
	local c = Layout.blockCenter(i, j)
	if j == 0 or (i == 5 and j == 1) then
		skyscrapers(m, i, j, if i == 4 then 2 else 4)
	elseif i == 3 and j == 2 then
		-- boulevard boutiques next to Velvet
		Buildings.storefront(m, CFrame.new(c.X + 45, LOT, c.Z - 48), 34, 26, 16, "Boulevard Watches", Color3.fromRGB(40, 40, 46), C.gold)
		Props.tower(m, "Tower", CFrame.new(c.X + 30, LOT, c.Z + 38) * CFrame.Angles(0, math.pi, 0), 56, 132, 44, GLASS_STYLES[1] :: any)
	elseif i == 4 and j == 2 then
		Props.planter(m, Vector3.new(c.X - 10, LOT, c.Z - 60))
		Props.planter(m, Vector3.new(c.X + 60, LOT, c.Z - 60))
		Props.tower(m, "Tower", CFrame.new(c.X - 40, LOT, c.Z + 40) * CFrame.Angles(0, math.pi, 0), 50, 96, 50, GLASS_STYLES[2] :: any)
	elseif i == 3 and j == 1 then
		Props.tower(m, "Tower", CFrame.new(c.X, LOT, c.Z + 62) * CFrame.Angles(0, math.pi, 0), 120, 48, 26, GLASS_STYLES[3] :: any)
	elseif i == 5 and j == 2 then
		park(m, i, j, "LIBERTY PLAZA")
	end
end

local function industrialFill(m: Model, i: number, j: number)
	local c = Layout.blockCenter(i, j)
	if i == 0 and j == 3 then
		Props.shed(m, "Shed", CFrame.new(c.X - 30, LOT, c.Z - 25), 70, 22, 50, Color3.fromRGB(80, 110, 130))
		for n = 0, 3 do
			Props.containerStack(m, CFrame.new(c.X - 55 + n * 12, LOT, c.Z + 45), rng:NextInteger(1, 3))
		end
		Props.containerStack(m, CFrame.new(c.X + 50, LOT, c.Z + 20) * CFrame.Angles(0, math.pi / 2, 0), 2)
	elseif i == 1 and j == 5 then
		for n = 0, 5 do
			Props.containerStack(m, CFrame.new(c.X - 60 + n * 12, LOT, c.Z + 50), rng:NextInteger(1, 4))
			Props.containerStack(m, CFrame.new(c.X - 60 + n * 12, LOT, c.Z - 50), rng:NextInteger(1, 3))
		end
		Props.crane(m, Vector3.new(c.X + 55, LOT, c.Z + 55), 60, Vector3.new(0, 0, 1))
	elseif i == 2 and j == 5 then
		Props.factory(m, CFrame.new(c.X + 20, LOT, c.Z + 30) * CFrame.Angles(0, math.pi, 0))
		-- rival hangout (garage + barrels)
		local h = Layout.RivalHangout
		Props.shed(m, "RossiGarage", CFrame.new(h.X - 10, LOT, h.Z - 14), 30, 14, 20, Color3.fromRGB(110, 60, 50))
		for n = 0, 2 do
			local barrel = Kit.pillar(m, h + Vector3.new(6 + n * 2.4, 0, 6), 3.4, 2.2, Color3.fromRGB(60, 80, 60), M("Metal"))
			local _ = barrel
		end
		local fire = Kit.part(m, Vector3.new(2, 2, 2), CFrame.new(h + Vector3.new(10, 1, 10)), Color3.fromRGB(70, 70, 70), M("Metal"))
		local f = Instance.new("Fire")
		f.Size = 4
		f.Parent = fire
		Kit.pointLight(fire, 18, 1.4, Color3.fromRGB(255, 150, 60))
	elseif i == 1 and j == 4 then
		Props.containerStack(m, CFrame.new(c.X - 55, LOT, c.Z + 50), 2)
	elseif i == 2 and j == 4 then
		Props.shed(m, "Shed", CFrame.new(c.X, LOT, c.Z + 50) * CFrame.Angles(0, math.pi, 0), 100, 18, 30, Color3.fromRGB(140, 120, 90))
	elseif i == 2 and j == 3 then
		Props.containerStack(m, CFrame.new(c.X + 55, LOT, c.Z + 60), 2)
	elseif i == 0 and j == 4 then
		Props.containerStack(m, CFrame.new(c.X - 50, LOT, c.Z + 60), 3)
		Props.containerStack(m, CFrame.new(c.X + 50, LOT, c.Z + 60), 2)
	end
end

local function luxuryFill(m: Model, i: number, j: number)
	local c = Layout.blockCenter(i, j)
	if i == 4 and j == 3 then
		Buildings.storefront(m, CFrame.new(c.X + 25, LOT, c.Z - 40), 34, 30, 16, "Maison Or", Color3.fromRGB(240, 236, 228), Color3.fromRGB(20, 20, 20))
		Props.tower(m, "Tower", CFrame.new(c.X, LOT, c.Z + 40) * CFrame.Angles(0, math.pi, 0), 100, 84, 40, GLASS_STYLES[4] :: any)
	elseif i == 3 and j == 3 then
		Props.palm(m, Vector3.new(c.X - 60, LOT, c.Z - 60), 1.1)
		Props.palm(m, Vector3.new(c.X + 60, LOT, c.Z - 60), 1.1)
	end
end

-- Coast, docks and boundaries -------------------------------------------------------------
local function buildCoast(parent: Instance)
	local f = Kit.folder(parent, "Coast")
	local edge = Layout.HALF + 20 -- outer kerb of the ring road
	-- promenade along the south shore
	Kit.part(f, Vector3.new(edge * 2 + 160, LOT, 22), CFrame.new(0, LOT / 2, edge + 11), C.sidewalk, M("Pavement"))
	Kit.part(f, Vector3.new(edge * 2 + 160, 14, 3), CFrame.new(0, -6.4, edge + 23.5), C.darkConcrete, M("Concrete"))
	for x = -edge + 10, edge - 10, 20 do
		Kit.deco(f, Vector3.new(0.4, 3, 0.4), CFrame.new(x, LOT + 1.5, edge + 21.5), C.metal, M("Metal"))
	end
	Kit.deco(f, Vector3.new(edge * 2, 0.3, 0.3), CFrame.new(0, LOT + 3, edge + 21.5), C.metal, M("Metal"))
	-- industrial piers with bollards
	for _, x in ipairs({ -540, -460, -380 }) do
		Kit.part(f, Vector3.new(24, 1.4, 70), CFrame.new(x, -0.1, edge + 58), Color3.fromRGB(110, 100, 90), M("WoodPlanks"))
		for z = edge + 30, edge + 90, 15 do
			Kit.pillar(f, Vector3.new(x - 10, 0.6, z), 1.5, 1.4, C.black, M("Metal"))
		end
	end
	-- container ship
	local ship = CFrame.new(-460, 0, edge + 130)
	Kit.part(f, Vector3.new(160, 14, 34), ship * CFrame.new(0, 2, 0), Color3.fromRGB(150, 40, 40), M("Metal"))
	Kit.part(f, Vector3.new(160, 2, 34), ship * CFrame.new(0, 10, 0), Color3.fromRGB(60, 60, 64), M("Metal"))
	Kit.part(f, Vector3.new(22, 22, 30), ship * CFrame.new(64, 20, 0), C.white, M("Metal"))
	for n = 0, 7 do
		Props.containerStack(f, ship * CFrame.new(-60 + n * 14, 11, 0) * CFrame.Angles(0, math.pi / 2, 0), 2)
	end
	-- marina with yachts (luxury side)
	for n = 0, 3 do
		local x = 120 + n * 90
		Kit.part(f, Vector3.new(8, 1, 60), CFrame.new(x, 0, edge + 52), Color3.fromRGB(150, 120, 90), M("WoodPlanks"))
		local y = CFrame.new(x + 16, 0, edge + 62)
		Kit.part(f, Vector3.new(12, 4, 34), y * CFrame.new(0, 1, 0), C.white, M("SmoothPlastic"))
		Kit.wedge(f, Vector3.new(12, 4, 8), y * CFrame.new(0, 1, -21) * CFrame.Angles(0, math.pi, 0), C.white, M("SmoothPlastic"))
		Kit.part(f, Vector3.new(9, 4, 14), y * CFrame.new(0, 5, 4), Color3.fromRGB(30, 40, 55), M("Glass"), { Reflectance = 0.3 })
	end
	-- water (terrain if available, otherwise a glass sea plane)
	local okTerrain = pcall(function()
		Workspace.Terrain:FillBlock(CFrame.new(0, -7, edge + 420), Vector3.new(3200, 12, 800), Enum.Material.Water)
		Workspace.Terrain:FillBlock(CFrame.new(0, -16, edge + 420), Vector3.new(3200, 6, 800), Enum.Material.Sand)
	end)
	if not okTerrain then
		Kit.part(f, Vector3.new(3200, 1, 800), CFrame.new(0, -1.5, edge + 420), Color3.fromRGB(40, 90, 120), M("Glass"), { Transparency = 0.2, CanCollide = false })
	end
end

local function buildOutskirts(parent: Instance)
	local f = Kit.folder(parent, "Outskirts")
	local edge = Layout.HALF + 20
	-- ground
	local zMin, zMax = -1000, edge + 22
	Kit.part(f, Vector3.new(2000, 4, zMax - zMin), CFrame.new(0, -2, (zMin + zMax) / 2), C.grass, M("Grass"))
	-- tree belts + hills on north/east/west
	for t = -edge, edge, 34 do
		for _, side in ipairs({ { t, -edge - 30 }, { -edge - 30, t }, { edge + 30, t } }) do
			Props.tree(f, Vector3.new(side[1] + rng:NextNumber(-8, 8), 0, side[2] + rng:NextNumber(-8, 8)), rng:NextNumber(1.1, 1.6))
		end
	end
	for n = 0, 10 do
		local a = n / 10
		local x = -edge - 120 + a * (edge * 2 + 240)
		Kit.part(f, Vector3.new(160, rng:NextInteger(40, 90), 120), CFrame.new(x, 10, -edge - 140) * CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), math.rad(rng:NextNumber(0, 40)), 0), Color3.fromRGB(80, 110, 70), M("Grass"))
	end
	for _, xSide in ipairs({ -1, 1 }) do
		for n = 0, 8 do
			local z = -edge - 80 + n * ((edge * 2 + 60) / 8)
			Kit.part(f, Vector3.new(120, rng:NextInteger(40, 80), 160), CFrame.new(xSide * (edge + 150), 10, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 40)), math.rad(rng:NextNumber(-8, 8))), Color3.fromRGB(85, 115, 72), M("Grass"))
		end
	end
	-- invisible world boundary
	local L = Layout.WORLD_LIMIT
	for _, w in ipairs({ { 0, -L, L * 2, 2 }, { 0, L + 120, L * 2, 2 }, { -L, 60, 2, L * 2 + 120 }, { L, 60, 2, L * 2 + 120 } }) do
		Kit.part(f, Vector3.new(w[3], 400, w[4]), CFrame.new(w[1], 200, w[2]), C.black, M("SmoothPlastic"), { Transparency = 1, CastShadow = false, Name = "Boundary" })
	end
end

-- Build ----------------------------------------------------------------------------------
local BLOCK_TYPES: { [string]: { lot: string, kind: string } } = {
	["0_0"] = { lot = "grass", kind = "houses" },
	["1_0"] = { lot = "grass", kind = "residential" },
	["2_0"] = { lot = "grass", kind = "park" },
	["0_1"] = { lot = "grass", kind = "houses" },
	["1_1"] = { lot = "plaza", kind = "residential" },
	["2_1"] = { lot = "plaza", kind = "residential" },
	["0_2"] = { lot = "grass", kind = "houses" },
	["1_2"] = { lot = "grass", kind = "houses" },
	["2_2"] = { lot = "plaza", kind = "residential" },
	["3_0"] = { lot = "plaza", kind = "downtown" },
	["4_0"] = { lot = "plaza", kind = "downtown" },
	["5_0"] = { lot = "plaza", kind = "downtown" },
	["3_1"] = { lot = "plaza", kind = "downtown" },
	["4_1"] = { lot = "plaza", kind = "downtown" },
	["5_1"] = { lot = "plaza", kind = "downtown" },
	["3_2"] = { lot = "plaza", kind = "downtown" },
	["4_2"] = { lot = "plaza", kind = "downtown" },
	["5_2"] = { lot = "plaza", kind = "downtown" },
	["0_3"] = { lot = "concrete", kind = "industrial" },
	["1_3"] = { lot = "none", kind = "industrial" },
	["2_3"] = { lot = "concrete", kind = "industrial" },
	["0_4"] = { lot = "concrete", kind = "industrial" },
	["1_4"] = { lot = "concrete", kind = "industrial" },
	["2_4"] = { lot = "concrete", kind = "industrial" },
	["0_5"] = { lot = "concrete", kind = "industrial" },
	["1_5"] = { lot = "concrete", kind = "industrial" },
	["2_5"] = { lot = "dirt", kind = "industrial" },
	["3_3"] = { lot = "luxury", kind = "luxury" },
	["4_3"] = { lot = "luxury", kind = "luxury" },
	["5_3"] = { lot = "luxury", kind = "luxury" },
	["3_4"] = { lot = "luxury", kind = "houses" },
	["4_4"] = { lot = "luxury", kind = "luxury" },
	["5_4"] = { lot = "luxury", kind = "houses" },
	["3_5"] = { lot = "luxury", kind = "park" },
	["4_5"] = { lot = "luxury", kind = "houses" },
	["5_5"] = { lot = "luxury", kind = "houses" },
}

function CityBuilder.build(): Model
	local existing = Workspace:FindFirstChild("City")
	if existing and existing:IsA("Model") then
		return existing
	end
	local city = Instance.new("Model")
	city.Name = "City"

	buildOutskirts(city)
	buildRoads(city)
	buildTrafficLights(city)
	buildCoast(city)

	local blocks = Kit.folder(city, "Blocks")
	for i = 0, 5 do
		for j = 0, 5 do
			local info = BLOCK_TYPES[i .. "_" .. j]
			local m = blockBase(blocks, i, j, info.lot)
			if info.kind == "houses" then
				houses(m, i, j)
			elseif info.kind == "park" then
				park(m, i, j, if i == 2 then "OAK PARK" else "MARINA PARK")
			elseif info.kind == "residential" then
				residentialFill(m, i, j)
			elseif info.kind == "downtown" then
				downtownFill(m, i, j)
			elseif info.kind == "industrial" then
				industrialFill(m, i, j)
			elseif info.kind == "luxury" then
				luxuryFill(m, i, j)
			end
		end
	end

	local key = Kit.folder(city, "Landmarks")
	for _, name in ipairs({ "hideout", "shop", "police", "cityhall", "nightclub", "bank", "security", "construction", "depot", "warehouse", "casino", "chopshop", "lab", "exchange", "dealership", "lounge", "hotel", "hq" }) do
		local fn = (Buildings :: any)[name]
		fn(key)
	end

	local turf = Kit.folder(city, "Turf")
	for _, d in ipairs(Layout.DistrictOrder) do
		turfPoint(turf, d)
	end

	city.Parent = Workspace
	return city
end

return CityBuilder
