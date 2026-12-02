--!strict
-- Reusable street props and generic building generators.
local Kit = require(script.Parent.Kit)

local Props = {}
local C = Kit.C
local M = Kit.mat

local rng = Random.new(1337) -- deterministic city
Props.rng = rng

-- Trees ---------------------------------------------------------------------
function Props.tree(parent: Instance, pos: Vector3, scale: number?)
	local s = scale or 1
	local m = Kit.model(parent, "Tree")
	local h = 9 * s
	Kit.pillar(m, pos, h, 1.4 * s, C.wood, M("Wood"))
	local leaf = C.leaf:Lerp(Color3.fromRGB(90, 140, 60), rng:NextNumber())
	Kit.ball(m, 9 * s, pos + Vector3.new(0, h + 1.5 * s, 0), leaf, M("LeafyGrass"), false)
	Kit.ball(m, 7 * s, pos + Vector3.new(2 * s, h - 0.5 * s, 1.5 * s), leaf, M("LeafyGrass"), false)
	Kit.ball(m, 6.5 * s, pos + Vector3.new(-2 * s, h + 0.2 * s, -1.5 * s), leaf:Lerp(C.leaf, 0.5), M("LeafyGrass"), false)
	return m
end

function Props.palm(parent: Instance, pos: Vector3, scale: number?)
	local s = scale or 1
	local m = Kit.model(parent, "Palm")
	local segs = 5
	local top = pos
	local lean = rng:NextNumber(-0.12, 0.12)
	for i = 1, segs do
		local a = top
		local b = top + Vector3.new(lean * 3 * s, 3 * s, lean * 1.5 * s)
		local mid = (a + b) / 2
		Kit.part(m, Vector3.new(1.2 * s, (b - a).Magnitude + 0.2, 1.2 * s), CFrame.lookAt(mid, b) * CFrame.Angles(math.pi / 2, 0, 0), C.wood:Lerp(C.sidewalk, 0.3), M("Wood"), { CanCollide = i <= 2 })
		top = b
	end
	for i = 0, 6 do
		local ang = i / 7 * math.pi * 2
		Kit.deco(m, Vector3.new(1.6 * s, 0.25, 8 * s), CFrame.new(top) * CFrame.Angles(0, ang, 0) * CFrame.Angles(math.rad(25), 0, 0) * CFrame.new(0, 0, -3.5 * s), Color3.fromRGB(60, 130, 55), M("LeafyGrass"))
	end
	return m
end

function Props.bush(parent: Instance, pos: Vector3, size: number?)
	local s = size or 4
	return Kit.ball(parent, s, pos + Vector3.new(0, s * 0.35, 0), C.leaf:Lerp(Color3.fromRGB(40, 90, 40), rng:NextNumber()), M("LeafyGrass"), false)
end

function Props.hedge(parent: Instance, cf: CFrame, length: number, height: number?)
	local h = height or 4
	return Kit.part(parent, Vector3.new(length, h, 3), cf * CFrame.new(0, h / 2, 0), Color3.fromRGB(52, 98, 46), M("LeafyGrass"))
end

-- Street furniture -----------------------------------------------------------
-- `dir` points from the lamp toward the road.
function Props.streetLamp(parent: Instance, pos: Vector3, dir: Vector3, gold: boolean?)
	local m = Kit.model(parent, "StreetLamp")
	local poleColor = if gold then Color3.fromRGB(40, 36, 30) else Color3.fromRGB(55, 58, 62)
	Kit.pillar(m, pos, 16, 0.7, poleColor, M("Metal"))
	local armEnd = pos + Vector3.new(0, 16, 0) + dir * 4
	local armMid = pos + Vector3.new(0, 16, 0) + dir * 2
	Kit.deco(m, Vector3.new(0.4, 0.4, 4.2), CFrame.lookAt(armMid, armEnd), poleColor, M("Metal"))
	local head = Kit.deco(m, Vector3.new(2.2, 0.6, 1.2), CFrame.lookAt(armEnd, armEnd + dir), Color3.fromRGB(30, 30, 30), M("Metal"))
	local bulb = Kit.deco(m, Vector3.new(1.8, 0.2, 1), head.CFrame * CFrame.new(0, -0.35, 0), C.warmLight, Enum.Material.Neon)
	Kit.tag(bulb, "NightNeon")
	Kit.spotLight(bulb, 34, 2.2, 75, Enum.NormalId.Bottom, C.warmLight, true)
	if gold then
		Kit.deco(m, Vector3.new(1, 1, 1), CFrame.new(pos + Vector3.new(0, 16.4, 0)), C.gold, M("Metal"))
	end
	return m
end

function Props.bench(parent: Instance, cf: CFrame)
	local m = Kit.model(parent, "Bench")
	Kit.part(m, Vector3.new(6, 0.4, 2), cf * CFrame.new(0, 1.6, 0), C.wood, M("WoodPlanks"))
	Kit.deco(m, Vector3.new(6, 1.6, 0.3), cf * CFrame.new(0, 2.6, 0.9), C.wood, M("WoodPlanks"))
	for _, x in ipairs({ -2.6, 2.6 }) do
		Kit.deco(m, Vector3.new(0.3, 1.5, 1.8), cf * CFrame.new(x, 0.75, 0), C.black, M("Metal"))
	end
	return m
end

function Props.hydrant(parent: Instance, pos: Vector3)
	local m = Kit.model(parent, "Hydrant")
	Kit.pillar(m, pos, 2.2, 1, C.red, M("Metal"))
	Kit.ball(m, 1.1, pos + Vector3.new(0, 2.3, 0), C.red, M("Metal"), false)
	return m
end

function Props.trashCan(parent: Instance, pos: Vector3)
	return Kit.pillar(parent, pos, 3, 2, Color3.fromRGB(45, 60, 50), M("Metal"))
end

function Props.planter(parent: Instance, pos: Vector3)
	local m = Kit.model(parent, "Planter")
	Kit.part(m, Vector3.new(4, 2, 4), CFrame.new(pos + Vector3.new(0, 1, 0)), C.darkConcrete, M("Concrete"))
	Props.bush(m, pos + Vector3.new(0, 2, 0), 4)
	return m
end

function Props.car(parent: Instance, cf: CFrame, color: Color3)
	-- static parked-car prop (not drivable), used for decoration only
	local m = Kit.model(parent, "ParkedProp")
	Kit.part(m, Vector3.new(7, 2.2, 15), cf * CFrame.new(0, 1.9, 0), color, M("SmoothPlastic"), { Reflectance = 0.15 })
	Kit.part(m, Vector3.new(6.4, 2, 7.5), cf * CFrame.new(0, 3.9, 0.5), Color3.fromRGB(25, 30, 38), M("Glass"), { Reflectance = 0.3 })
	for _, x in ipairs({ -3.2, 3.2 }) do
		for _, z in ipairs({ -4.8, 4.8 }) do
			Kit.cyl(m, 1.2, 2.6, cf * CFrame.new(x, 1.3, z), C.black, M("Rubber"), false)
		end
	end
	return m
end

-- Generic buildings ---------------------------------------------------------
export type TowerStyle = {
	glass: Color3,
	frame: Color3,
	slab: Color3,
	litChance: number?,
	crown: Color3?,
	antenna: boolean?,
}

-- Modern glass tower. cf = centre of the base, front = local -Z.
function Props.tower(parent: Instance, name: string, cf: CFrame, W: number, H: number, D: number, style: TowerStyle)
	local m = Kit.model(parent, name)
	local floorH = 12
	-- glass core
	Kit.part(m, Vector3.new(W - 1, H, D - 1), cf * CFrame.new(0, H / 2, 0), style.glass, M("Glass"), { Reflectance = 0.32, Transparency = 0.18 })
	-- night-lit floors (inside the glass)
	local floors = math.floor(H / floorH)
	for f = 1, floors - 1 do
		if rng:NextNumber() < (style.litChance or 0.35) then
			local win = Kit.deco(m, Vector3.new(W - 2.6, floorH * 0.45, D - 2.6), cf * CFrame.new(0, f * floorH + floorH * 0.45, 0), C.warmLight, Enum.Material.Neon, { Transparency = 1 })
			Kit.tag(win, "NightWindow")
		end
	end
	-- floor slabs
	for f = 1, floors do
		local y = f * floorH
		if y < H - 1 then
			Kit.deco(m, Vector3.new(W + 0.4, 0.8, D + 0.4), cf * CFrame.new(0, y, 0), style.slab, M("Concrete"))
		end
	end
	-- corner pillars and mid mullions
	for _, x in ipairs({ -W / 2, W / 2 }) do
		for _, z in ipairs({ -D / 2, D / 2 }) do
			Kit.part(m, Vector3.new(2, H, 2), cf * CFrame.new(x, H / 2, z), style.frame, M("Concrete"))
		end
	end
	for _, x in ipairs({ -W / 6, W / 6 }) do
		Kit.deco(m, Vector3.new(0.8, H, 0.8), cf * CFrame.new(x, H / 2, -D / 2 - 0.1), style.frame, M("Metal"))
		Kit.deco(m, Vector3.new(0.8, H, 0.8), cf * CFrame.new(x, H / 2, D / 2 + 0.1), style.frame, M("Metal"))
	end
	-- roof
	Kit.part(m, Vector3.new(W + 1, 1, D + 1), cf * CFrame.new(0, H + 0.5, 0), style.slab, M("Concrete"))
	for _, s in ipairs({ { 0, -D / 2 }, { 0, D / 2 } }) do
		Kit.deco(m, Vector3.new(W + 1, 3, 0.8), cf * CFrame.new(s[1], H + 2, s[2]), style.frame, M("Concrete"))
	end
	for _, s in ipairs({ -W / 2, W / 2 }) do
		Kit.deco(m, Vector3.new(0.8, 3, D + 1), cf * CFrame.new(s, H + 2, 0), style.frame, M("Concrete"))
	end
	Kit.deco(m, Vector3.new(8, 4, 6), cf * CFrame.new(-W / 4, H + 3, D / 6), C.metal, M("DiamondPlate"))
	Kit.deco(m, Vector3.new(5, 3, 5), cf * CFrame.new(W / 4, H + 2.5, -D / 6), C.metal, M("Metal"))
	if style.crown then
		local crown = Kit.deco(m, Vector3.new(W * 0.6, 6, D * 0.6), cf * CFrame.new(0, H + 4, 0), style.crown, Enum.Material.Neon, { Transparency = 0.2 })
		Kit.tag(crown, "NightNeon")
	end
	if style.antenna ~= false and H > 90 then
		Kit.pillar(m, (cf * CFrame.new(0, H + 1, 0)).Position, 24, 0.8, C.metal, M("Metal"))
		local blink = Kit.ball(m, 1.4, (cf * CFrame.new(0, H + 25.5, 0)).Position, Color3.fromRGB(255, 40, 40), Enum.Material.Neon, false)
		Kit.tag(blink, "Blink")
	end
	-- entrance canopy
	Kit.deco(m, Vector3.new(16, 0.8, 8), cf * CFrame.new(0, 11, -D / 2 - 4), style.frame, M("Metal"))
	Kit.deco(m, Vector3.new(10, 9, 0.4), cf * CFrame.new(0, 4.5, -D / 2 - 0.4), Color3.fromRGB(20, 26, 32), M("Glass"), { Reflectance = 0.4 })
	return m
end

-- Brick apartment block with balconies. Not enterable.
function Props.apartment(parent: Instance, name: string, cf: CFrame, W: number, H: number, D: number, color: Color3)
	local m = Kit.model(parent, name)
	local floorH = 10
	Kit.part(m, Vector3.new(W, H, D), cf * CFrame.new(0, H / 2, 0), color, M("Brick"))
	local floors = math.floor(H / floorH)
	for _, side in ipairs({ -1, 1 }) do
		local face = cf * CFrame.new(0, 0, side * (D / 2 + 0.15)) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0)
		Kit.windows(m, face, W - 4, floors, floorH, 0, Color3.fromRGB(40, 55, 70), math.max(3, math.floor(W / 10)), C.white)
	end
	-- balconies on the front
	for f = 1, floors - 1, 2 do
		for _, x in ipairs({ -W / 4, W / 4 }) do
			local bcf = cf * CFrame.new(x, f * floorH, -D / 2 - 2)
			Kit.part(m, Vector3.new(10, 0.5, 4), bcf, C.concrete, M("Concrete"))
			Kit.deco(m, Vector3.new(10, 2.5, 0.3), bcf * CFrame.new(0, 1.4, -1.9), Color3.fromRGB(40, 40, 44), M("Metal"))
		end
	end
	-- roof
	Kit.part(m, Vector3.new(W + 1, 1.2, D + 1), cf * CFrame.new(0, H + 0.6, 0), C.darkConcrete, M("Concrete"))
	local tank = (cf * CFrame.new(W / 4, H + 1.2, 0)).Position
	for _, o in ipairs({ Vector3.new(-1.5, 0, -1.5), Vector3.new(1.5, 0, 1.5), Vector3.new(-1.5, 0, 1.5), Vector3.new(1.5, 0, -1.5) }) do
		Kit.pillar(m, tank + o, 4, 0.5, C.wood, M("Wood"))
	end
	Kit.pillar(m, tank + Vector3.new(0, 4, 0), 6, 6, C.wood, M("WoodPlanks"))
	-- entrance
	Kit.deco(m, Vector3.new(10, 0.6, 5), cf * CFrame.new(0, 9.5, -D / 2 - 2.5), C.black, M("Metal"))
	Kit.deco(m, Vector3.new(6, 8, 0.4), cf * CFrame.new(0, 4, -D / 2 - 0.3), C.wood, M("Wood"))
	return m
end

-- Suburban house (gable roof). door faces local -Z.
function Props.house(parent: Instance, cf: CFrame, W: number, H: number, D: number, address: string)
	local m = Kit.model(parent, "House")
	local palette = {
		Color3.fromRGB(225, 215, 195),
		Color3.fromRGB(190, 205, 215),
		Color3.fromRGB(215, 190, 170),
		Color3.fromRGB(200, 210, 185),
		Color3.fromRGB(235, 228, 220),
	}
	local wall = palette[rng:NextInteger(1, #palette)]
	local roofC = if rng:NextNumber() < 0.5 then Color3.fromRGB(90, 60, 50) else Color3.fromRGB(60, 64, 72)
	local wallH = H * 0.65
	Kit.part(m, Vector3.new(W, wallH, D), cf * CFrame.new(0, wallH / 2, 0), wall, M("Plaster"))
	-- gable roof: two wedges
	local roofH = H - wallH
	Kit.wedge(m, Vector3.new(W + 2, roofH, D / 2 + 1), cf * CFrame.new(0, wallH + roofH / 2, -D / 4 - 0.5), roofC, M("RoofShingles"))
	Kit.wedge(m, Vector3.new(W + 2, roofH, D / 2 + 1), cf * CFrame.new(0, wallH + roofH / 2, D / 4 + 0.5) * CFrame.Angles(0, math.pi, 0), roofC, M("RoofShingles"))
	-- chimney
	Kit.part(m, Vector3.new(2.5, roofH + 2, 2.5), cf * CFrame.new(W / 3, wallH + roofH / 2 + 1, D / 6), C.brick, M("Brick"))
	-- door, windows, garage
	Kit.deco(m, Vector3.new(4, 7, 0.4), cf * CFrame.new(-W / 6, 3.5, -D / 2 - 0.2), Color3.fromRGB(110, 70, 45), M("Wood"))
	Kit.deco(m, Vector3.new(0.5, 0.5, 0.3), cf * CFrame.new(-W / 6 + 1.4, 3.5, -D / 2 - 0.45), C.gold, M("Metal"))
	for _, x in ipairs({ -W / 3 - 1, 0 }) do
		Kit.deco(m, Vector3.new(4, 3.5, 0.3), cf * CFrame.new(x + 0.5, wallH * 0.6, -D / 2 - 0.15), Color3.fromRGB(40, 60, 80), M("Glass"), { Reflectance = 0.3 })
	end
	Kit.deco(m, Vector3.new(W * 0.34, 6.5, 0.4), cf * CFrame.new(W / 4, 3.25, -D / 2 - 0.2), C.white, M("CorrugatedSteel"))
	-- porch light
	local porch = Kit.deco(m, Vector3.new(0.6, 0.8, 0.6), cf * CFrame.new(-W / 6 - 3, 6.5, -D / 2 - 0.5), C.warmLight, Enum.Material.Neon)
	Kit.pointLight(porch, 14, 0.8, C.warmLight, true)
	-- driveway & path
	Kit.deco(m, Vector3.new(W * 0.34, 0.12, 12), cf * CFrame.new(W / 4, 0.06, -D / 2 - 6), C.darkConcrete, M("Concrete"))
	Kit.deco(m, Vector3.new(3, 0.12, 12), cf * CFrame.new(-W / 6, 0.06, -D / 2 - 6), C.sidewalk, M("Cobblestone"))
	-- mailbox with house number (delivery address)
	local mb = (cf * CFrame.new(-W / 6 - 4, 0, -D / 2 - 11)).Position
	Kit.pillar(m, mb, 3.5, 0.4, C.wood, M("Wood"))
	local box = Kit.part(m, Vector3.new(1.4, 1.2, 2), CFrame.new(mb + Vector3.new(0, 4, 0)) * (cf - cf.Position), Color3.fromRGB(40, 60, 110), M("Metal"), { CanCollide = false })
	local plate = Kit.deco(m, Vector3.new(4, 1.2, 0.2), cf * CFrame.new(-W / 6, 8, -D / 2 - 0.45), C.white, M("SmoothPlastic"))
	Kit.signText(plate, address, C.black, Enum.Font.GothamBold)
	local _ = box
	-- lawn bushes
	Props.bush(m, (cf * CFrame.new(-W / 2 + 2, 0, -D / 2 - 2)).Position, 3.5)
	Props.bush(m, (cf * CFrame.new(-W / 3, 0, -D / 2 - 2)).Position, 3)
	return m
end

-- Modern luxury villa with pool. door faces local -Z.
function Props.villa(parent: Instance, cf: CFrame, W: number, H: number, D: number, address: string)
	local m = Kit.model(parent, "Villa")
	local white = Color3.fromRGB(242, 240, 235)
	Kit.part(m, Vector3.new(W, H * 0.5, D), cf * CFrame.new(0, H * 0.25, 0), white, M("Plaster"))
	Kit.part(m, Vector3.new(W * 0.65, H * 0.45, D * 0.8), cf * CFrame.new(-W * 0.12, H * 0.5 + H * 0.225, D * 0.05), white, M("Plaster"))
	Kit.part(m, Vector3.new(W * 0.72, 0.8, D * 0.9), cf * CFrame.new(-W * 0.12, H * 0.95 + 0.4, D * 0.05), C.darkConcrete, M("Concrete"))
	Kit.part(m, Vector3.new(W + 2, 0.8, D + 2), cf * CFrame.new(0, H * 0.5 + 0.4, 0), C.darkConcrete, M("Concrete"))
	-- glass walls
	Kit.deco(m, Vector3.new(W * 0.8, H * 0.38, 0.4), cf * CFrame.new(0, H * 0.22, -D / 2 - 0.2), Color3.fromRGB(30, 45, 60), M("Glass"), { Reflectance = 0.35 })
	Kit.deco(m, Vector3.new(W * 0.55, H * 0.32, 0.4), cf * CFrame.new(-W * 0.12, H * 0.72, -D * 0.35 - 0.2), Color3.fromRGB(30, 45, 60), M("Glass"), { Reflectance = 0.35 })
	-- warm interior glow at night
	local glow = Kit.deco(m, Vector3.new(W * 0.75, H * 0.3, 0.2), cf * CFrame.new(0, H * 0.22, -D / 2 + 0.4), C.warmLight, Enum.Material.Neon, { Transparency = 1 })
	Kit.tag(glow, "NightWindow")
	-- gold trim + door
	Kit.deco(m, Vector3.new(W + 2.2, 0.3, 0.3), cf * CFrame.new(0, H * 0.5 + 0.8, -D / 2 - 1.1), C.gold, M("Metal"))
	Kit.deco(m, Vector3.new(5, 8, 0.5), cf * CFrame.new(W * 0.3, 4, -D / 2 - 0.35), Color3.fromRGB(60, 40, 30), M("Wood"))
	-- pool behind the house
	local poolCf = cf * CFrame.new(W * 0.15, 0, D / 2 + 9)
	Kit.part(m, Vector3.new(W * 0.6, 0.6, 14), poolCf * CFrame.new(0, 0.3, 0), C.white, M("Marble"))
	local water = Kit.deco(m, Vector3.new(W * 0.55, 0.3, 12), poolCf * CFrame.new(0, 0.55, 0), Color3.fromRGB(40, 170, 220), M("Glass"), { Transparency = 0.25, Reflectance = 0.2 })
	Kit.pointLight(water, 16, 1, Color3.fromRGB(80, 200, 255), true)
	-- garden
	Props.palm(m, (cf * CFrame.new(-W / 2 - 4, 0, -D / 2 - 6)).Position, 1)
	Props.palm(m, (cf * CFrame.new(W / 2 + 4, 0, -D / 2 - 6)).Position, 1.1)
	Props.hedge(m, cf * CFrame.new(-W / 2 + 6, 0, -D / 2 - 13), 14, 3)
	local plate = Kit.deco(m, Vector3.new(6, 1.4, 0.3), cf * CFrame.new(W * 0.3, 9, -D / 2 - 0.6), C.black, M("Metal"))
	Kit.signText(plate, address, C.gold, Enum.Font.Garamond)
	return m
end

-- Corrugated steel warehouse shed (not enterable).
function Props.shed(parent: Instance, name: string, cf: CFrame, W: number, H: number, D: number, color: Color3)
	local m = Kit.model(parent, name)
	Kit.part(m, Vector3.new(W, H, D), cf * CFrame.new(0, H / 2, 0), color, M("CorrugatedSteel"))
	local roofH = 5
	Kit.wedge(m, Vector3.new(D + 1, roofH, W / 2 + 0.5), cf * CFrame.new(-W / 4, H + roofH / 2, 0) * CFrame.Angles(0, math.pi / 2, 0), C.metal, M("CorrugatedSteel"))
	Kit.wedge(m, Vector3.new(D + 1, roofH, W / 2 + 0.5), cf * CFrame.new(W / 4, H + roofH / 2, 0) * CFrame.Angles(0, -math.pi / 2, 0), C.metal, M("CorrugatedSteel"))
	for _, x in ipairs({ -W / 4, W / 4 }) do
		Kit.deco(m, Vector3.new(14, 13, 0.5), cf * CFrame.new(x, 6.5, -D / 2 - 0.25), Color3.fromRGB(70, 74, 80), M("CorrugatedSteel"))
		Kit.deco(m, Vector3.new(16, 0.6, 3), cf * CFrame.new(x, 13.6, -D / 2 - 1.4), C.yellow, M("Metal"))
	end
	local lamp = Kit.deco(m, Vector3.new(1.5, 0.6, 1), cf * CFrame.new(0, H - 2, -D / 2 - 0.6), C.warmLight, Enum.Material.Neon)
	Kit.spotLight(lamp, 30, 1.8, 90, Enum.NormalId.Bottom, C.warmLight, true)
	return m
end

function Props.container(parent: Instance, cf: CFrame, color: Color3)
	local p = Kit.part(parent, Vector3.new(8, 8.5, 20), cf * CFrame.new(0, 4.25, 0), color, M("CorrugatedSteel"))
	Kit.deco(parent, Vector3.new(7.6, 8, 0.3), cf * CFrame.new(0, 4.25, -10.1), color:Lerp(C.black, 0.25), M("Metal"))
	return p
end

function Props.containerStack(parent: Instance, cf: CFrame, levels: number)
	local colors = {
		Color3.fromRGB(180, 60, 40),
		Color3.fromRGB(40, 90, 150),
		Color3.fromRGB(50, 130, 80),
		Color3.fromRGB(200, 150, 40),
		Color3.fromRGB(120, 120, 125),
		Color3.fromRGB(150, 40, 90),
	}
	for l = 0, levels - 1 do
		Props.container(parent, cf * CFrame.new(0, l * 8.6, 0), colors[rng:NextInteger(1, #colors)])
	end
end

function Props.crate(parent: Instance, cf: CFrame, size: number?, color: Color3?)
	local s = size or 4
	return Kit.part(parent, Vector3.new(s, s, s), cf * CFrame.new(0, s / 2, 0), color or C.wood, M("WoodPlanks"))
end

function Props.factory(parent: Instance, cf: CFrame)
	local m = Kit.model(parent, "Factory")
	Kit.part(m, Vector3.new(70, 26, 50), cf * CFrame.new(0, 13, 0), Color3.fromRGB(120, 100, 85), M("Brick"))
	Kit.windows(m, cf * CFrame.new(0, 0, -25.2), 64, 2, 11, 2, Color3.fromRGB(50, 60, 60), 8, C.darkConcrete)
	for i, x in ipairs({ -22, -8 }) do
		local base = (cf * CFrame.new(x, 26, 10)).Position
		Kit.pillar(m, base, 24 + i * 4, 6, Color3.fromRGB(130, 80, 60), M("Brick"))
		Kit.pillar(m, base + Vector3.new(0, 24 + i * 4, 0), 1.5, 6.6, C.darkConcrete, M("Concrete"))
		local smokePart = Kit.deco(m, Vector3.new(1, 1, 1), CFrame.new(base + Vector3.new(0, 26 + i * 4, 0)), C.black, M("SmoothPlastic"), { Transparency = 1 })
		local smoke = Instance.new("ParticleEmitter")
		smoke.Rate = 3
		smoke.Lifetime = NumberRange.new(6, 9)
		smoke.Speed = NumberRange.new(3, 5)
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 14) })
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		smoke.Color = ColorSequence.new(Color3.fromRGB(150, 150, 150))
		smoke.Acceleration = Vector3.new(2, 1, 0)
		smoke.Parent = smokePart
	end
	Kit.part(m, Vector3.new(72, 1, 52), cf * CFrame.new(0, 26.5, 0), C.darkConcrete, M("Concrete"))
	return m
end

function Props.crane(parent: Instance, base: Vector3, height: number, jibDir: Vector3)
	local m = Kit.model(parent, "Crane")
	local yellow = Color3.fromRGB(230, 180, 30)
	Kit.part(m, Vector3.new(4, height, 4), CFrame.new(base + Vector3.new(0, height / 2, 0)), yellow, M("DiamondPlate"))
	local top = base + Vector3.new(0, height, 0)
	local jibLen = 70
	local jibCf = CFrame.lookAt(top + jibDir * (jibLen / 2 - 12), top + jibDir * jibLen)
	Kit.part(m, Vector3.new(3, 3, jibLen), jibCf * CFrame.new(0, 1.5, 0), yellow, M("DiamondPlate"))
	Kit.part(m, Vector3.new(6, 6, 6), CFrame.new(top + Vector3.new(0, 4, 0)), Color3.fromRGB(60, 60, 60), M("Metal"))
	Kit.part(m, Vector3.new(6, 5, 8), CFrame.new(top - jibDir * 14 + Vector3.new(0, 1, 0)), C.darkConcrete, M("Concrete"))
	local hookTop = top + jibDir * 40
	Kit.deco(m, Vector3.new(0.3, height * 0.5, 0.3), CFrame.new(hookTop - Vector3.new(0, height * 0.25, 0)), C.black, M("Metal"))
	Kit.deco(m, Vector3.new(1.5, 1.5, 1.5), CFrame.new(hookTop - Vector3.new(0, height * 0.5, 0)), C.red, M("Metal"))
	local beacon = Kit.ball(m, 1.2, top + Vector3.new(0, 7.5, 0), Color3.fromRGB(255, 40, 40), Enum.Material.Neon, false)
	Kit.tag(beacon, "Blink")
	return m
end

return Props
