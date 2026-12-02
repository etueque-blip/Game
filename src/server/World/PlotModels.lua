-- Models for oil field plots: rigs of every tier, survey markers, storage
-- tanks, refineries, the corporate HQ and staff figures.
-- All builders take a CFrame at ground level (y = top of the plot pad).

local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Kit = require(Shared.Models.ModelKit)

local PlotModels = {}

local STEEL = Color3.fromRGB(110, 110, 118)
local DARK = Color3.fromRGB(45, 45, 50)
local WHITE = Color3.fromRGB(240, 240, 240)
local GOLD = Color3.fromRGB(212, 175, 55)

local function rel(cf: CFrame, x: number, y: number, z: number): CFrame
	return cf * CFrame.new(x, y, z)
end

-- Tag a part for client-side pumpjack animation (nodding around a pivot).
local function animated(part: BasePart, pivot: CFrame, speed: number, phase: number)
	part:SetAttribute("Pivot", pivot)
	part:SetAttribute("Offset", pivot:ToObjectSpace(part.CFrame))
	part:SetAttribute("Speed", speed)
	part:SetAttribute("Phase", phase)
	part.CanQuery = false
	CollectionService:AddTag(part, "Pumpjack")
end

local function wellhead(m, cf: CFrame)
	Kit.vcyl(m, 3, 2.2, rel(cf, 0, 1.5, 0), DARK, Enum.Material.Metal)
	Kit.cyl(m, 3, 1, rel(cf, 0, 2.6, 0), Color3.fromRGB(200, 40, 40), Enum.Material.Metal, { CanCollide = false })
end

local function pumpjack(m, cf: CFrame, scale: number, color: Color3, speed: number)
	local s = scale
	Kit.box(m, Vector3.new(6 * s, 1, 22 * s), rel(cf, 0, 0.5, 2 * s), Color3.fromRGB(150, 145, 140), Enum.Material.Concrete)
	-- A-frame (Samson post)
	for _, x in ipairs({ -1.6 * s, 1.6 * s }) do
		Kit.box(m, Vector3.new(0.8 * s, 11 * s, 0.8 * s), rel(cf, x, 6 * s, 3 * s) * CFrame.Angles(math.rad(-8), 0, 0), color, Enum.Material.Metal)
		Kit.box(m, Vector3.new(0.6 * s, 11 * s, 0.6 * s), rel(cf, x, 6 * s, 6 * s) * CFrame.Angles(math.rad(14), 0, 0), color, Enum.Material.Metal)
	end
	local pivot = rel(cf, 0, 11.8 * s, 4 * s)
	local phase = math.random() * math.pi * 2
	-- walking beam + horsehead + counterweight (animated on clients)
	local beam = Kit.box(m, Vector3.new(1.2 * s, 1.2 * s, 18 * s), pivot * CFrame.new(0, 0.6 * s, -1 * s), color, Enum.Material.Metal, { CanCollide = false })
	animated(beam, pivot, speed, phase)
	local head = Kit.box(m, Vector3.new(1.6 * s, 4 * s, 1.6 * s), pivot * CFrame.new(0, -0.6 * s, -10.4 * s), color, Enum.Material.Metal, { CanCollide = false })
	animated(head, pivot, speed, phase)
	local weight = Kit.box(m, Vector3.new(2.4 * s, 3 * s, 2.4 * s), pivot * CFrame.new(0, -1 * s, 8 * s), DARK, Enum.Material.Metal, { CanCollide = false })
	animated(weight, pivot, speed, phase)
	-- gearbox & motor
	Kit.box(m, Vector3.new(3 * s, 3 * s, 3 * s), rel(cf, 0, 2.5 * s, 10 * s), DARK, Enum.Material.Metal)
	Kit.box(m, Vector3.new(2 * s, 2 * s, 3 * s), rel(cf, 0, 2 * s, 13 * s), Color3.fromRGB(40, 90, 160), Enum.Material.Metal)
	wellhead(m, rel(cf, 0, 0, -6.4 * s))
	Kit.vcyl(m, 6 * s, 0.4, rel(cf, 0, 4 * s, -6.4 * s), STEEL, Enum.Material.Metal, { CanCollide = false })
end

-- Lattice derrick tower
local function derrick(m, cf: CFrame, height: number, width: number, color: Color3)
	local half = width / 2
	local topHalf = width * 0.18
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local bottom = rel(cf, sx * half, 0, sz * half).Position
			local top = rel(cf, sx * topHalf, height, sz * topHalf).Position
			local mid = (bottom + top) / 2
			local len = (top - bottom).Magnitude
			Kit.box(m, Vector3.new(0.9, 0.9, len), CFrame.lookAt(mid, top), color, Enum.Material.Metal)
		end
	end
	-- horizontal braces
	for i = 1, 4 do
		local t = i / 5
		local y = height * t
		local w = half + (topHalf - half) * t
		for _, side in ipairs({ { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }) do
			local size = side[1] == 0 and Vector3.new(w * 2, 0.5, 0.5) or Vector3.new(0.5, 0.5, w * 2)
			Kit.box(m, size, rel(cf, side[1] * w, y, side[2] * w), color, Enum.Material.Metal, { CanCollide = false })
		end
	end
	Kit.box(m, Vector3.new(topHalf * 2 + 2, 2, topHalf * 2 + 2), rel(cf, 0, height + 1, 0), DARK, Enum.Material.Metal)
	Kit.vcyl(m, height * 0.9, 0.7, rel(cf, 0, height * 0.45, 0), STEEL, Enum.Material.Metal, { CanCollide = false })
	local beacon = Kit.ball(m, 1.4, rel(cf, 0, height + 2.6, 0), Color3.fromRGB(255, 50, 40), Enum.Material.Neon, { CanCollide = false })
	return beacon
end

local function flare(m, cf: CFrame, height: number)
	Kit.vcyl(m, height, 1.6, rel(cf, 0, height / 2, 0), STEEL, Enum.Material.Metal)
	local tip = Kit.box(m, Vector3.new(1, 1, 1), rel(cf, 0, height + 1, 0), STEEL, Enum.Material.Metal, { Transparency = 1, CanCollide = false })
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 12
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 80)
	fire.Parent = tip
	return tip
end

local RIG_COLORS = {
	Color3.fromRGB(230, 170, 40),
	Color3.fromRGB(40, 120, 200),
	Color3.fromRGB(200, 60, 50),
	Color3.fromRGB(230, 120, 30),
	Color3.fromRGB(60, 60, 70),
	GOLD,
}

-- Builds a rig of the given tier at cf. Returns the model.
function PlotModels.rig(parent: Instance, cf: CFrame, tier: number): Model
	local m = Kit.model("Rig_T" .. tier, parent)
	local color = RIG_COLORS[tier] or STEEL
	if tier == 1 then
		pumpjack(m, cf, 1, color, 1.4)
	elseif tier == 2 then
		pumpjack(m, cf, 1.35, color, 1.9)
		Kit.box(m, Vector3.new(4, 3, 4), rel(cf, 7, 1.5, 12), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	elseif tier == 3 then
		Kit.box(m, Vector3.new(20, 1, 20), rel(cf, 0, 0.5, 0), Color3.fromRGB(150, 145, 140), Enum.Material.Concrete)
		derrick(m, rel(cf, 0, 1, 0), 42, 12, color)
		Kit.box(m, Vector3.new(6, 4, 10), rel(cf, 12, 2, 4), DARK, Enum.Material.Metal)
		wellhead(m, cf)
	elseif tier == 4 then
		Kit.box(m, Vector3.new(26, 6, 26), rel(cf, 0, 3, 0), DARK, Enum.Material.DiamondPlate)
		derrick(m, rel(cf, 0, 6, 0), 58, 14, color)
		for i = 0, 3 do
			Kit.cyl(m, 18, 1, rel(cf, -16, 1 + i * 1.1, -6 + i * 0.1), STEEL, Enum.Material.Metal)
		end
		Kit.box(m, Vector3.new(8, 6, 12), rel(cf, 16, 3, 6), Color3.fromRGB(60, 120, 70), Enum.Material.Metal)
		Kit.box(m, Vector3.new(6, 5, 6), rel(cf, 16, 2.5, -8), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
	elseif tier == 5 then
		for _, x in ipairs({ -13, 13 }) do
			for _, z in ipairs({ -13, 13 }) do
				Kit.vcyl(m, 10, 3, rel(cf, x, 5, z), Color3.fromRGB(230, 200, 40), Enum.Material.Metal)
			end
		end
		Kit.box(m, Vector3.new(34, 3, 34), rel(cf, 0, 11.5, 0), DARK, Enum.Material.DiamondPlate)
		derrick(m, rel(cf, 0, 13, 0), 72, 16, color)
		Kit.box(m, Vector3.new(12, 8, 10), rel(cf, -10, 17, 10), WHITE, Enum.Material.Metal)
		flare(m, rel(cf, 18, 0, -16), 34)
		wellhead(m, cf)
	else
		-- Sovereign Super Rig: futuristic gold tower with neon rings
		Kit.vcyl(m, 4, 36, rel(cf, 0, 2, 0), DARK, Enum.Material.Metal)
		Kit.vcyl(m, 80, 8, rel(cf, 0, 44, 0), GOLD, Enum.Material.Foil, { Reflectance = 0.3 })
		for i = 1, 5 do
			Kit.cyl(m, 1, 18 - i * 2, rel(cf, 0, 10 + i * 13, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(255, 210, 90), Enum.Material.Neon, {
				CanCollide = false,
				Transparency = 0.2,
			})
		end
		local core = Kit.ball(m, 10, rel(cf, 0, 88, 0), Color3.fromRGB(255, 200, 80), Enum.Material.Neon, { CanCollide = false })
		Kit.light(core, Color3.fromRGB(255, 200, 80), 60, 3)
		for a = 0, 2 do
			local ang = a * math.pi * 2 / 3
			local p = rel(cf, math.cos(ang) * 14, 0, math.sin(ang) * 14)
			Kit.box(m, Vector3.new(2, 40, 2), p * CFrame.new(0, 20, 0) * CFrame.Angles(0, -ang, math.rad(-12)), DARK, Enum.Material.Metal)
		end
		flare(m, rel(cf, 20, 0, -18), 40)
	end
	return m
end

-- Unsurveyed site marker
function PlotModels.surveySite(parent: Instance, cf: CFrame): Model
	local m = Kit.model("SurveySite", parent)
	Kit.ball(m, 12, rel(cf, 0, -4.5, 0), Color3.fromRGB(205, 175, 120), Enum.Material.Sand, { CanCollide = false })
	Kit.vcyl(m, 10, 0.3, rel(cf, 0, 5, 0), Color3.fromRGB(230, 230, 230), Enum.Material.Metal, { CanCollide = false })
	Kit.box(m, Vector3.new(0.1, 2.2, 3.4), rel(cf, 0, 8.8, 1.7), Color3.fromRGB(255, 120, 20), Enum.Material.Fabric, { CanCollide = false })
	for i = 0, 3 do
		local a = i * math.pi / 2
		Kit.box(m, Vector3.new(0.4, 1.4, 0.4), rel(cf, math.cos(a) * 9, 0.7, math.sin(a) * 9), Color3.fromRGB(255, 140, 30), Enum.Material.Neon, { CanCollide = false })
	end
	return m
end

-- Ring marking the rarity of a discovered reserve
function PlotModels.rarityRing(parent: Instance, cf: CFrame, color: Color3, radius: number)
	local ring = Kit.cyl(parent, 0.3, radius * 2, rel(cf, 0, 0.2, 0) * CFrame.Angles(0, 0, math.pi / 2), color, Enum.Material.Neon, {
		CanCollide = false,
		CanQuery = false,
		Transparency = 0.55,
	})
	ring.Name = "RarityRing"
	return ring
end

function PlotModels.pipe(parent: Instance, a: Vector3, b: Vector3)
	local length = (b - a).Magnitude
	if length < 0.5 then
		return
	end
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, b) * CFrame.Angles(0, math.pi / 2, 0)
	Kit.cyl(parent, length + 1.2, 1.3, cf, Color3.fromRGB(70, 70, 76), Enum.Material.Metal, { CanCollide = false })
end

function PlotModels.tank(parent: Instance, cf: CFrame, index: number): Model
	local m = Kit.model("Tank" .. index, parent)
	Kit.vcyl(m, 1, 20, rel(cf, 0, 0.5, 0), Color3.fromRGB(150, 145, 140), Enum.Material.Concrete)
	Kit.vcyl(m, 16, 17, rel(cf, 0, 9, 0), WHITE, Enum.Material.Metal, { Reflectance = 0.2 })
	Kit.ball(m, 17, rel(cf, 0, 17, 0), WHITE, Enum.Material.Metal, { Reflectance = 0.2 })
	Kit.box(m, Vector3.new(1.2, 18, 0.4), rel(cf, 0, 9, -8.6), DARK, Enum.Material.Metal, { CanCollide = false })
	Kit.cyl(m, 0.6, 17.2, rel(cf, 0, 12, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(200, 40, 40), Enum.Material.SmoothPlastic, { CanCollide = false })
	return m
end

function PlotModels.refinery(parent: Instance, cf: CFrame, index: number): Model
	local m = Kit.model("Refinery" .. index, parent)
	Kit.box(m, Vector3.new(40, 1, 44), rel(cf, 0, 0.5, 0), Color3.fromRGB(140, 135, 130), Enum.Material.Concrete)
	local heights = { 34, 26, 40, 22 }
	for i, h in ipairs(heights) do
		local x = -12 + (i - 1) * 8
		Kit.vcyl(m, h, 5, rel(cf, x, h / 2 + 1, -8), Color3.fromRGB(200, 200, 205), Enum.Material.Metal, { Reflectance = 0.2 })
		Kit.vcyl(m, 1, 5.6, rel(cf, x, h * 0.6, -8), DARK, Enum.Material.Metal, { CanCollide = false })
	end
	Kit.cyl(m, 30, 1.2, rel(cf, 0, 14, -8), STEEL, Enum.Material.Metal, { CanCollide = false })
	Kit.vcyl(m, 10, 12, rel(cf, -10, 6, 10), WHITE, Enum.Material.Metal)
	Kit.box(m, Vector3.new(14, 8, 10), rel(cf, 10, 4, 10), Color3.fromRGB(70, 120, 160), Enum.Material.Metal)
	for i = 0, 2 do
		Kit.cyl(m, 22, 1, rel(cf, 0, 3 + i * 1.4, 3) * CFrame.Angles(0, math.pi / 2, 0), STEEL, Enum.Material.Metal, { CanCollide = false })
	end
	-- pipe rack supports
	for _, z in ipairs({ -4, 3, 10 }) do
		Kit.box(m, Vector3.new(1.4, 6.6, 0.6), rel(cf, 0, 3.8, z), DARK, Enum.Material.Metal)
	end
	for _, x in ipairs({ -8, 0, 8 }) do
		Kit.box(m, Vector3.new(0.6, 14, 0.6), rel(cf, x, 7.5, -8), DARK, Enum.Material.Metal, { CanCollide = false })
	end
	local tip = flare(m, rel(cf, 16, 0, -18), 30)
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(120, 120, 120)
	smoke.Opacity = 0.15
	smoke.RiseVelocity = 6
	smoke.Size = 6
	smoke.Parent = tip
	return m
end

-- Corporate HQ that grows with the player's empire
function PlotModels.hq(parent: Instance, cf: CFrame, floors: number, title: string, helipad: boolean): Model
	local m = Kit.model("CorporateHQ", parent)
	local floorH = 8
	local w = 30
	Kit.box(m, Vector3.new(w + 8, 1, w + 8), rel(cf, 0, 0.5, 0), Color3.fromRGB(225, 215, 195), Enum.Material.Marble)
	for f = 0, floors - 1 do
		local shrink = math.min(10, math.floor(f / 4) * 2)
		local fw = w - shrink
		Kit.box(m, Vector3.new(fw, floorH - 0.6, fw), rel(cf, 0, 1 + f * floorH + (floorH - 0.6) / 2, 0), Color3.fromRGB(100, 160, 200), Enum.Material.Glass, {
			Reflectance = 0.25,
		})
		Kit.box(m, Vector3.new(fw + 0.6, 0.6, fw + 0.6), rel(cf, 0, 1 + (f + 1) * floorH - 0.3, 0), Color3.fromRGB(230, 230, 235), Enum.Material.Concrete)
	end
	local top = 1 + floors * floorH
	local sign = Kit.box(m, Vector3.new(26, 5, 1), rel(cf, 0, top + 2.5, -10), Color3.fromRGB(15, 15, 20), Enum.Material.SmoothPlastic)
	Kit.sign(sign, Enum.NormalId.Front, title, { pps = 10, color = GOLD })
	Kit.sign(sign, Enum.NormalId.Back, title, { pps = 10, color = GOLD })
	if helipad then
		Kit.vcyl(m, 0.6, 18, rel(cf, 0, top + 0.3, 2), DARK, Enum.Material.Concrete)
	end
	local door = Kit.box(m, Vector3.new(10, 7, 1), rel(cf, 0, 4.5, -w / 2 - 0.6), GOLD, Enum.Material.Glass, { Transparency = 0.2 })
	door.Name = "HQDoor"
	return m, door
end

-- Compact automatic extractor models (Oil Rush), placed along the back fence
local EXTRACTOR_COLORS = {
	basic = Color3.fromRGB(230, 170, 40),
	advanced = Color3.fromRGB(40, 120, 200),
	industrial = Color3.fromRGB(200, 60, 50),
	mega = Color3.fromRGB(60, 60, 70),
	super = GOLD,
}
function PlotModels.extractor(parent: Instance, cf: CFrame, id: string): Model
	local m = Kit.model("Extractor_" .. id, parent)
	local color = EXTRACTOR_COLORS[id] or STEEL
	Kit.box(m, Vector3.new(9, 0.6, 9), rel(cf, 0, 0.3, 0), Color3.fromRGB(150, 145, 140), Enum.Material.Concrete)
	if id == "basic" or id == "advanced" then
		pumpjack(m, cf, id == "basic" and 0.45 or 0.6, color, id == "basic" and 2 or 2.4)
	elseif id == "industrial" then
		derrick(m, rel(cf, 0, 0.6, 0), 20, 6, color)
	elseif id == "mega" then
		derrick(m, rel(cf, 0, 0.6, 0), 28, 7, color)
		flare(m, rel(cf, 4, 0, 4), 14)
	else
		for i = 0, 2 do
			Kit.vcyl(m, 14 + i * 4, 3, rel(cf, -2.5 + i * 2.5, 7 + i * 2, 0), Color3.fromRGB(230, 230, 235), Enum.Material.Metal, { Reflectance = 0.25 })
		end
		local glow = Kit.ball(m, 2.4, rel(cf, 0, 22, 0), GOLD, Enum.Material.Neon, { CanCollide = false })
		Kit.light(glow, GOLD, 18, 1.5)
	end
	return m
end

-- Simple blocky staff figure. kind: "worker" | "engineer" | "security"
function PlotModels.figure(parent: Instance, cf: CFrame, kind: string): Model
	local m = Kit.model("Staff", parent)
	local shirt = ({
		worker = Color3.fromRGB(255, 140, 30),
		engineer = Color3.fromRGB(40, 110, 200),
		security = Color3.fromRGB(25, 25, 30),
	})[kind] or WHITE
	local hat = ({
		worker = Color3.fromRGB(255, 220, 40),
		engineer = WHITE,
		security = Color3.fromRGB(25, 25, 30),
	})[kind] or WHITE
	local skin = Color3.fromRGB(200, 160, 120)
	Kit.box(m, Vector3.new(0.9, 2, 0.9), rel(cf, -0.5, 1, 0), Color3.fromRGB(50, 50, 60), nil, { CanCollide = false })
	Kit.box(m, Vector3.new(0.9, 2, 0.9), rel(cf, 0.5, 1, 0), Color3.fromRGB(50, 50, 60), nil, { CanCollide = false })
	Kit.box(m, Vector3.new(2, 2, 1), rel(cf, 0, 3, 0), shirt, nil, { CanCollide = false })
	Kit.box(m, Vector3.new(1.2, 1.2, 1.2), rel(cf, 0, 4.6, 0), skin, nil, { CanCollide = false })
	Kit.box(m, Vector3.new(1.5, 0.45, 1.5), rel(cf, 0, 5.4, 0), hat, nil, { CanCollide = false })
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CastShadow = false
			d.CanQuery = false
		end
	end
	return m
end

return PlotModels
