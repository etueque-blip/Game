--!strict
-- Sunset Plaza: the spawn showcase in front of the Hideout.
-- Gold arch, fountain, Don statue, string lights, red carpet, car showcase,
-- Daily Reward chest, live leaderboard, taxi stands, hot-dog vendor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.Props)
local Buildings = require(script.Parent.Buildings)

local SpawnPlaza = {}
local C = Kit.C
local M = Kit.mat
local LOT = Layout.LOT_Y
local GOLD = Color3.fromRGB(255, 200, 70)

local function glowSpot(parent: Instance, pos: Vector3, color: Color3, aimUp: boolean?)
	local fixture = Kit.deco(parent, Vector3.new(1.2, 0.6, 1.2), CFrame.new(pos + Vector3.new(0, 0.3, 0)), C.black, M("Metal"))
	Kit.spotLight(fixture, 40, 4, 40, if aimUp == false then Enum.NormalId.Bottom else Enum.NormalId.Top, color)
	return fixture
end

local function arch(parent: Instance)
	local p = Layout.Plaza.arch
	local m = Kit.model(parent, "MafiaArch")
	local stone = Color3.fromRGB(28, 26, 24)
	for _, x in ipairs({ -20, 20 }) do
		local base = Vector3.new(p.X + x, LOT, p.Z)
		Kit.part(m, Vector3.new(5, 22, 5), CFrame.new(base + Vector3.new(0, 11, 0)), stone, M("Marble"))
		Kit.part(m, Vector3.new(6, 1.2, 6), CFrame.new(base + Vector3.new(0, 0.6, 0)), C.gold, M("Metal"))
		Kit.part(m, Vector3.new(6, 1.2, 6), CFrame.new(base + Vector3.new(0, 21.6, 0)), C.gold, M("Metal"))
		local lampTop = Kit.ball(m, 2.4, base + Vector3.new(0, 23.6, 0), GOLD, Enum.Material.Neon, false)
		Kit.pointLight(lampTop, 26, 2, GOLD)
	end
	local beam = Kit.part(m, Vector3.new(46, 6, 3), CFrame.new(p.X, LOT + 25, p.Z), stone, M("Marble"))
	local _ = beam
	local sign = Kit.deco(m, Vector3.new(40, 4.4, 0.5), CFrame.new(p.X, LOT + 25, p.Z - 1.6), Color3.fromRGB(20, 16, 8), Enum.Material.SmoothPlastic)
	Kit.signText(sign, "MAFIA EMPIRE", GOLD, Enum.Font.Garamond)
	local back = Kit.deco(m, Vector3.new(40, 4.4, 0.5), CFrame.new(p.X, LOT + 25, p.Z + 1.6) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(20, 16, 8), Enum.Material.SmoothPlastic)
	Kit.signText(back, "WELCOME HOME", GOLD, Enum.Font.Garamond)
	for _, y in ipairs({ 22.2, 27.8 }) do
		local trim = Kit.deco(m, Vector3.new(46.2, 0.4, 3.2), CFrame.new(p.X, LOT + y, p.Z), GOLD, Enum.Material.Neon)
		local _2 = trim
	end
	glowSpot(m, Vector3.new(p.X - 10, LOT, p.Z + 4), GOLD)
	glowSpot(m, Vector3.new(p.X + 10, LOT, p.Z + 4), GOLD)
end

local function fountain(parent: Instance)
	local p = Layout.Plaza.fountain
	local m = Kit.model(parent, "PlazaFountain")
	local marble = Color3.fromRGB(235, 230, 220)
	Kit.pillar(m, p, 1.4, 20, marble, M("Marble"))
	local water = Kit.cyl(m, 0.3, 18.4, CFrame.new(p + Vector3.new(0, 1.3, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(50, 150, 210), M("Glass"), false)
	water.Transparency = 0.25
	water.Reflectance = 0.3
	Kit.pointLight(water, 18, 1.5, Color3.fromRGB(80, 180, 255))
	Kit.pillar(m, p + Vector3.new(0, 1.4, 0), 4, 3, marble, M("Marble"))
	Kit.pillar(m, p + Vector3.new(0, 5.4, 0), 0.6, 8, marble, M("Marble"))
	Kit.pillar(m, p + Vector3.new(0, 6, 0), 2.5, 1.6, C.gold, M("Metal"))
	local nozzle = Kit.deco(m, Vector3.new(1, 1, 1), CFrame.new(p + Vector3.new(0, 9, 0)), C.white, M("SmoothPlastic"), { Transparency = 1 })
	local spray = Instance.new("ParticleEmitter")
	spray.Rate = 60
	spray.Lifetime = NumberRange.new(1.1, 1.5)
	spray.Speed = NumberRange.new(12, 16)
	spray.SpreadAngle = Vector2.new(14, 14)
	spray.Acceleration = Vector3.new(0, -32, 0)
	spray.Size = NumberSequence.new(0.6, 0.25)
	spray.Color = ColorSequence.new(Color3.fromRGB(210, 235, 255))
	spray.Transparency = NumberSequence.new(0.25, 0.9)
	spray.LightEmission = 0.3
	spray.Parent = nozzle
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		glowSpot(m, p + Vector3.new(math.cos(a) * 8.5, 1.1, math.sin(a) * 8.5), Color3.fromRGB(120, 200, 255))
	end
end

local function statue(parent: Instance)
	local p = Layout.Plaza.statue
	local m = Kit.model(parent, "DonStatue")
	local gold = Color3.fromRGB(205, 165, 60)
	Kit.part(m, Vector3.new(9, 5, 9), CFrame.new(p + Vector3.new(0, 2.5, 0)), Color3.fromRGB(30, 28, 26), M("Marble"))
	local plaque = Kit.deco(m, Vector3.new(7, 2, 0.2), CFrame.new(p + Vector3.new(0, 2.6, -4.6)), C.gold, M("Metal"))
	Kit.signText(plaque, "EVERY DON STARTED AS A NOBODY", Color3.fromRGB(30, 22, 8), Enum.Font.Garamond)
	local base = p + Vector3.new(0, 5, 0)
	local cf = CFrame.new(base) * CFrame.Angles(0, math.pi, 0)
	local function g(size: Vector3, off: Vector3, shape: Enum.PartType?)
		local part = Kit.part(m, size, cf * CFrame.new(off), gold, M("Foil"), { Reflectance = 0.25 })
		if shape then
			part.Shape = shape
		end
		return part
	end
	g(Vector3.new(1.6, 5, 1.6), Vector3.new(-1, 2.5, 0))
	g(Vector3.new(1.6, 5, 1.6), Vector3.new(1, 2.5, 0))
	g(Vector3.new(4.4, 5, 2.4), Vector3.new(0, 7.5, 0))
	g(Vector3.new(1.4, 4.6, 1.4), Vector3.new(-2.9, 7.6, 0))
	g(Vector3.new(1.4, 4.6, 1.4), Vector3.new(2.9, 7.6, -0.8))
	g(Vector3.new(2.4, 2.4, 2.4), Vector3.new(0, 11.3, 0), Enum.PartType.Ball)
	g(Vector3.new(0.3, 5, 5), Vector3.new(0, 12.4, 0), Enum.PartType.Cylinder).CFrame = cf * CFrame.new(0, 12.4, 0) * CFrame.Angles(0, 0, math.pi / 2)
	g(Vector3.new(1.4, 2.8, 2.8), Vector3.new(0, 13.2, 0), Enum.PartType.Cylinder).CFrame = cf * CFrame.new(0, 13.2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	glowSpot(m, p + Vector3.new(0, 0, -7), GOLD)
	glowSpot(m, p + Vector3.new(6, 0, 4), GOLD)
end

local function stringLights(parent: Instance)
	local c = Layout.Plaza.center
	local m = Kit.model(parent, "StringLights")
	local corners = {
		Vector3.new(c.X - 66, LOT, c.Z - 32),
		Vector3.new(c.X + 66, LOT, c.Z - 32),
		Vector3.new(c.X + 66, LOT, c.Z + 22),
		Vector3.new(c.X - 66, LOT, c.Z + 22),
	}
	for _, p in ipairs(corners) do
		Kit.pillar(m, p, 14, 0.5, Color3.fromRGB(30, 30, 30), M("Metal"))
	end
	local colors = { GOLD, Color3.fromRGB(255, 120, 80), Color3.fromRGB(255, 230, 160) }
	for i = 1, 4 do
		local a = corners[i] + Vector3.new(0, 13.6, 0)
		local b = corners[i % 4 + 1] + Vector3.new(0, 13.6, 0)
		local n = math.floor((b - a).Magnitude / 6)
		for k = 0, n do
			local t = k / n
			local sag = math.sin(t * math.pi) * 2.2
			local pos = a:Lerp(b, t) - Vector3.new(0, sag, 0)
			local bulb = Kit.ball(m, 0.7, pos, colors[k % #colors + 1], Enum.Material.Neon, false)
			if k % 4 == 2 then
				Kit.pointLight(bulb, 12, 0.9, colors[k % #colors + 1])
			end
		end
	end
end

local function carShow(parent: Instance)
	local p = Layout.Plaza.carShow
	local m = Kit.model(parent, "CarShowcase")
	Kit.cyl(m, 0.8, 20, CFrame.new(p + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(20, 20, 22), M("Marble"))
	local ring = Kit.cyl(m, 0.82, 20.6, CFrame.new(p + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2), GOLD, Enum.Material.Neon, false)
	ring.Transparency = 0.5
	Props.car(m, CFrame.new(p + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, math.rad(35), 0), Color3.fromRGB(15, 15, 18))
	local sign = Kit.sign(m, "THE DON'S RIDE  •  EARN IT", Vector3.new(14, 2, 0.4), CFrame.new(p + Vector3.new(0, 1.6, -10.6)), Color3.fromRGB(15, 12, 8), GOLD, Enum.Font.GothamBold, false)
	local _ = sign
	glowSpot(m, p + Vector3.new(-9, 0.8, -9), Color3.fromRGB(255, 250, 235))
	glowSpot(m, p + Vector3.new(9, 0.8, 9), Color3.fromRGB(255, 250, 235))
end

local function dailyChest(parent: Instance)
	local p = Layout.Plaza.daily
	local m = Kit.model(parent, "DailyReward")
	Kit.part(m, Vector3.new(7, 1.6, 7), CFrame.new(p + Vector3.new(0, 0.8, 0)), Color3.fromRGB(30, 26, 22), M("Marble"))
	local wood = Color3.fromRGB(110, 60, 30)
	Kit.part(m, Vector3.new(5, 2.6, 3.4), CFrame.new(p + Vector3.new(0, 2.9, 0)), wood, M("WoodPlanks"))
	Kit.cyl(m, 5, 3.4, CFrame.new(p + Vector3.new(0, 4.2, 0)), wood, M("WoodPlanks"))
	for _, x in ipairs({ -2.2, 0, 2.2 }) do
		Kit.deco(m, Vector3.new(0.4, 4.2, 3.6), CFrame.new(p + Vector3.new(x, 3.6, 0)), C.gold, M("Metal"))
	end
	local lock = Kit.deco(m, Vector3.new(0.9, 1.1, 0.3), CFrame.new(p + Vector3.new(0, 3.6, -1.85)), GOLD, Enum.Material.Neon)
	Kit.pointLight(lock, 16, 1.8, GOLD)
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Rate = 8
	sparkle.Lifetime = NumberRange.new(1, 2)
	sparkle.Speed = NumberRange.new(1, 3)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Size = NumberSequence.new(0.35, 0)
	sparkle.LightEmission = 1
	sparkle.Color = ColorSequence.new(GOLD)
	sparkle.Parent = lock
	local a = Buildings.collectPoint(m, CFrame.new(p + Vector3.new(0, 0, -5)) * CFrame.Angles(0, 0, 0), "daily", "daily", "Daily Reward", "box")
	-- hide the generic safe model parts that collectPoint adds; the chest replaces them
	local safeModel = a.Parent
	if safeModel then
		for _, ch in ipairs(safeModel:GetChildren()) do
			if ch:IsA("BasePart") and ch ~= a and ch.Name ~= "CashPallet" then
				ch:Destroy()
			end
		end
		local pallet = safeModel:FindFirstChild("CashPallet")
		if pallet then
			pallet:Destroy()
		end
	end
end

local function leaderboard(parent: Instance)
	local p = Layout.Plaza.board
	local m = Kit.model(parent, "Leaderboard")
	local cf = CFrame.new(p + Vector3.new(0, 0, 0)) * CFrame.Angles(0, -math.pi / 2, 0)
	for _, x in ipairs({ -7, 7 }) do
		Kit.part(m, Vector3.new(0.8, 18, 0.8), cf * CFrame.new(x, 9, 0.6), Color3.fromRGB(25, 25, 25), M("Metal"))
	end
	local board = Kit.part(m, Vector3.new(16, 12, 0.6), cf * CFrame.new(0, 11, 0), Color3.fromRGB(12, 11, 10), M("SmoothPlastic"), { Name = "LeaderboardScreen" })
	Kit.deco(m, Vector3.new(16.6, 12.6, 0.4), cf * CFrame.new(0, 11, 0.2), C.gold, M("Metal"))
	Kit.tag(board, "Leaderboard")
	glowSpot(m, (cf * CFrame.new(0, 0, -5)).Position, Color3.fromRGB(255, 240, 210))
end

local function vendor(parent: Instance)
	local p = Layout.Plaza.vendor
	local m = Kit.model(parent, "HotDogStand")
	Kit.part(m, Vector3.new(8, 4, 4), CFrame.new(p + Vector3.new(0, 2, 0)), Color3.fromRGB(200, 40, 40), M("Metal"))
	Kit.deco(m, Vector3.new(9, 0.4, 6), CFrame.new(p + Vector3.new(0, 8.4, 0)), Color3.fromRGB(240, 200, 40), M("Fabric"))
	for _, x in ipairs({ -4, 4 }) do
		Kit.deco(m, Vector3.new(0.3, 4.4, 0.3), CFrame.new(p + Vector3.new(x, 6.2, 0)), C.metal, M("Metal"))
	end
	local s = Kit.sign(m, "HOT DOGS", Vector3.new(6, 1.4, 0.3), CFrame.new(p + Vector3.new(0, 3, -2.2)), Color3.fromRGB(240, 200, 40), Color3.fromRGB(150, 20, 20), Enum.Font.FredokaOne, false)
	local _ = s
	local bulb = Kit.deco(m, Vector3.new(6, 0.3, 0.3), CFrame.new(p + Vector3.new(0, 8, -2.8)), GOLD, Enum.Material.Neon)
	Kit.pointLight(bulb, 14, 1, GOLD)
	Buildings.npcSpot(m, CFrame.new(p + Vector3.new(0, 0, 3.2)) * CFrame.Angles(0, math.pi, 0), "vendor")
end

function SpawnPlaza.taxiStand(parent: Instance, stand: any)
	local m = Kit.model(parent, "Taxi_" .. stand.id)
	local p = stand.pos
	Kit.pillar(m, p, 10, 0.4, Color3.fromRGB(30, 30, 30), M("Metal"))
	local sign = Kit.sign(m, "TAXI", Vector3.new(4, 2, 0.4), CFrame.new(p + Vector3.new(0, 9.4, 0)), Color3.fromRGB(240, 200, 30), Color3.fromRGB(20, 20, 20), Enum.Font.GothamBlack, false)
	local _ = sign
	local back = Kit.deco(m, Vector3.new(4, 2, 0.1), CFrame.new(p + Vector3.new(0, 9.4, 0.25)) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(240, 200, 30), M("SmoothPlastic"))
	Kit.signText(back, "TAXI", Color3.fromRGB(20, 20, 20), Enum.Font.GothamBlack)
	local glow = Kit.deco(m, Vector3.new(4.2, 0.2, 0.6), CFrame.new(p + Vector3.new(0, 8.2, 0)), Color3.fromRGB(255, 220, 60), Enum.Material.Neon)
	Kit.pointLight(glow, 12, 1, Color3.fromRGB(255, 220, 60))
	Props.bench(m, CFrame.new(p + Vector3.new(4, 0, 0.5)))
	-- parked yellow cab (decoration; the ride itself is instant travel)
	local cab = Props.car(m, stand.kerb * CFrame.new(0, -2.15, 0) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(240, 190, 30))
	local roof = Kit.sign(cab, "TAXI", Vector3.new(2.6, 0.8, 1.2), stand.kerb * CFrame.new(0, 3, 0), Color3.fromRGB(250, 250, 240), Color3.fromRGB(20, 20, 20), Enum.Font.GothamBlack, true)
	local _2 = roof
	Buildings.uiPrompt(m, p, "taxi", stand.id, "Call a Taxi", stand.name .. " Taxi Stand", 10)
end

function SpawnPlaza.build(parent: Instance)
	local f = Kit.folder(parent, "SunsetPlaza")
	local c = Layout.Plaza.center
	-- marble plaza floor + red carpet to the Hideout door
	Kit.part(f, Vector3.new(136, 0.1, 58), CFrame.new(c.X, LOT + 0.1, c.Z - 4), Color3.fromRGB(205, 198, 186), M("Marble"))
	Kit.deco(f, Vector3.new(8, 0.06, 40), CFrame.new(c.X, LOT + 0.18, c.Z + 6), Color3.fromRGB(140, 15, 25), M("Fabric"))
	for _, x in ipairs({ -4.2, 4.2 }) do
		Kit.deco(f, Vector3.new(0.4, 0.07, 40), CFrame.new(c.X + x, LOT + 0.19, c.Z + 6), C.gold, M("Metal"))
	end
	for i = 0, 3 do
		local z = c.Z - 8 + i * 9
		for _, x in ipairs({ -7, 7 }) do
			Kit.pillar(f, Vector3.new(c.X + x, LOT, z), 3.2, 0.5, C.gold, M("Metal"))
		end
	end
	arch(f)
	fountain(f)
	statue(f)
	stringLights(f)
	carShow(f)
	dailyChest(f)
	leaderboard(f)
	vendor(f)
	for _, stand in ipairs(Layout.TaxiStands) do
		SpawnPlaza.taxiStand(f, stand)
	end
	for _, o in ipairs({ { -40, 14 }, { 40, 14 }, { -22, -24 }, { 22, -24 } }) do
		Props.planter(f, Vector3.new(c.X + o[1], LOT, c.Z + o[2]))
	end
	return f
end

return SpawnPlaza
