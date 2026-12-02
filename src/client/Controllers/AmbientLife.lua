-- Client-side ambient life: road traffic, an airliner landing and taking off,
-- a helicopter circling the Sky Tower and boats cruising past the Palm.
-- Purely visual (non-collidable), distance-culled and scaled by quality.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Locations = require(Shared.Locations)

local Graphics = require(script.Parent.Graphics)

local AmbientLife = {}

local folder
local actors = {}
local rng = Random.new(77)
local LAND = Locations.LAND_Y

-- Model helpers --------------------------------------------------------------------------------
local function part(model, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

local CAR_COLORS = {
	Color3.fromRGB(240, 240, 240),
	Color3.fromRGB(20, 20, 24),
	Color3.fromRGB(180, 184, 190),
	Color3.fromRGB(150, 20, 30),
	Color3.fromRGB(25, 60, 130),
	Color3.fromRGB(90, 90, 96),
}

local function trafficCar(isTaxi: boolean): Model
	local m = Instance.new("Model")
	m.Name = "Traffic"
	local body = isTaxi and Color3.fromRGB(236, 222, 186) or CAR_COLORS[rng:NextInteger(1, #CAR_COLORS)]
	local shell = part(m, Vector3.new(7, 2.4, 16), CFrame.new(0, 2.2, 0), body, Enum.Material.SmoothPlastic)
	shell.Reflectance = 0.1
	part(m, Vector3.new(6.2, 2, 8), CFrame.new(0, 4.3, 1), Color3.fromRGB(30, 38, 50), Enum.Material.Glass)
	part(m, Vector3.new(6.4, 0.3, 7.4), CFrame.new(0, 5.4, 1), isTaxi and Color3.fromRGB(200, 30, 40) or body)
	for _, z in ipairs({ -5.2, 5.2 }) do
		for _, x in ipairs({ -3.3, 3.3 }) do
			part(m, Vector3.new(1, 2.6, 2.6), CFrame.new(x, 1.3, z), Color3.fromRGB(18, 18, 20), nil, Enum.PartType.Cylinder)
		end
	end
	part(m, Vector3.new(5.6, 0.5, 0.2), CFrame.new(0, 2.8, -8.05), Color3.fromRGB(255, 250, 225), Enum.Material.Neon)
	part(m, Vector3.new(5.6, 0.5, 0.2), CFrame.new(0, 2.8, 8.05), Color3.fromRGB(255, 30, 30), Enum.Material.Neon)
	m.WorldPivot = CFrame.new() -- pivot at road level
	return m
end

local function airliner(): Model
	local m = Instance.new("Model")
	m.Name = "Airliner"
	local white = Color3.fromRGB(245, 245, 248)
	part(m, Vector3.new(60, 8, 8), CFrame.new(0, 6.2, 0) * CFrame.Angles(0, math.pi / 2, 0), white, nil, Enum.PartType.Cylinder)
	part(m, Vector3.new(8, 8, 8), CFrame.new(0, 6.2, -30), white, nil, Enum.PartType.Ball)
	for _, side in ipairs({ -1, 1 }) do
		part(m, Vector3.new(30, 0.8, 9), CFrame.new(side * 16, 5, 2) * CFrame.Angles(0, side * math.rad(-20), 0), white)
		part(m, Vector3.new(4, 4, 7), CFrame.new(side * 12, 2.6, -1) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(170, 170, 176), Enum.Material.Metal, Enum.PartType.Cylinder)
		part(m, Vector3.new(11, 0.6, 5), CFrame.new(side * 6, 7, 29), white)
	end
	part(m, Vector3.new(0.8, 11, 8), CFrame.new(0, 14, 29), Color3.fromRGB(190, 30, 40))
	part(m, Vector3.new(0.3, 1, 44), CFrame.new(4.05, 7.5, 0), Color3.fromRGB(40, 60, 90), Enum.Material.Glass)
	part(m, Vector3.new(0.3, 1, 44), CFrame.new(-4.05, 7.5, 0), Color3.fromRGB(40, 60, 90), Enum.Material.Glass)
	local strobe = part(m, Vector3.new(1, 1, 1), CFrame.new(0, 10.5, 0), Color3.fromRGB(255, 40, 40), Enum.Material.Neon)
	strobe.Name = "Strobe"
	-- landing gear (pivot = ground contact)
	for _, gear in ipairs({ { 0, -22 }, { -4, 3 }, { 4, 3 } }) do
		part(m, Vector3.new(0.8, 2.2, 0.8), CFrame.new(gear[1], 1.1, gear[2]), Color3.fromRGB(60, 60, 64), Enum.Material.Metal)
	end
	m.WorldPivot = CFrame.new()
	return m
end

local function helicopter(): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "NewsHeli"
	local root = part(m, Vector3.new(6, 5, 10), CFrame.new(0, 0, 0), Color3.fromRGB(30, 60, 120))
	part(m, Vector3.new(6.2, 6.2, 6.2), CFrame.new(0, 0, -4.5), Color3.fromRGB(30, 40, 55), Enum.Material.Glass, Enum.PartType.Ball)
	part(m, Vector3.new(14, 1.6, 1.6), CFrame.new(0, 0.8, 12) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(30, 60, 120), nil, Enum.PartType.Cylinder)
	local rotor = part(m, Vector3.new(32, 0.2, 1.3), CFrame.new(0, 3.4, 0), Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
	m.PrimaryPart = root
	return m, rotor
end

local function boat(): Model
	local m = Instance.new("Model")
	m.Name = "Boat"
	part(m, Vector3.new(10, 3, 26), CFrame.new(0, 0.5, 0), Color3.fromRGB(245, 245, 245))
	local bow = Instance.new("WedgePart")
	bow.Anchored, bow.CanCollide, bow.CanQuery, bow.CastShadow = true, false, false, false
	bow.Size = Vector3.new(10, 3, 8)
	bow.CFrame = CFrame.new(0, 0.5, -17) * CFrame.Angles(0, 0, math.pi)
	bow.Color = Color3.fromRGB(245, 245, 245)
	bow.Parent = m
	part(m, Vector3.new(7, 3, 10), CFrame.new(0, 3.5, 2), Color3.fromRGB(235, 235, 238))
	part(m, Vector3.new(7.2, 1.2, 9), CFrame.new(0, 4, 2), Color3.fromRGB(30, 40, 55), Enum.Material.Glass)
	local wake = part(m, Vector3.new(9, 0.2, 16), CFrame.new(0, -0.6, 20), Color3.fromRGB(235, 245, 255), Enum.Material.SmoothPlastic)
	wake.Transparency = 0.45
	m.WorldPivot = CFrame.new()
	return m
end

-- Paths ---------------------------------------------------------------------------------------
local function polyline(points)
	local lengths, total = {}, 0
	for i = 1, #points do
		local a, b = points[i], points[(i % #points) + 1]
		lengths[i] = (b - a).Magnitude
		total += lengths[i]
	end
	return { points = points, lengths = lengths, total = total }
end

local function sample(path, s: number): (Vector3, Vector3)
	s = s % path.total
	for i, len in ipairs(path.lengths) do
		if s <= len then
			local a = path.points[i]
			local b = path.points[(i % #path.points) + 1]
			return a:Lerp(b, s / math.max(len, 0.001)), (b - a).Unit
		end
		s -= len
	end
	return path.points[1], Vector3.new(0, 0, -1)
end

local function v(x, z, y)
	return Vector3.new(x, y or LAND, z)
end

local ROADS = {
	polyline({ v(-140, 11), v(1760, 11), v(1760, -11), v(-140, -11) }), -- desert highway
	polyline({ v(-833, -413), v(-167, -413), v(-167, 413), v(-833, 413) }), -- downtown ring
	polyline({ v(-693, -413), v(-407, -413), v(-407, -147), v(-693, -147) }), -- business district
	polyline({ v(-67, 33), v(-67, 633), v(513, 633), v(513, 647), v(-53, 647), v(-53, 33) }), -- airport road
}

local FLIGHT = polyline({
	v(-2600, 820, 300),
	v(-700, 820, 46),
	v(-330, 820, LAND + 0.1),
	v(450, 820, LAND + 0.1),
	v(900, 820, 50),
	v(2600, 820, 460),
	v(2600, -1600, 560),
	v(-2600, -1600, 560),
})

local SEA = {
	polyline((function()
		local pts = {}
		for i = 0, 23 do
			local a = math.rad(90 + i * 7.5)
			table.insert(pts, Vector3.new(-1300 + math.cos(a) * 680, -0.6, math.sin(a) * 680))
		end
		for i = 23, 0, -1 do
			local a = math.rad(90 + i * 7.5)
			table.insert(pts, Vector3.new(-1300 + math.cos(a) * 720, -0.6, math.sin(a) * 720))
		end
		return pts
	end)()),
	polyline({ Vector3.new(-1950, -0.6, -520), Vector3.new(-2800, -0.6, -520), Vector3.new(-2800, -0.6, 520), Vector3.new(-1950, -0.6, 520) }),
	polyline({ Vector3.new(-1050, -0.6, -700), Vector3.new(-1700, -0.6, -900), Vector3.new(-1500, -0.6, -1250), Vector3.new(-1000, -0.6, -1000) }),
	polyline({ Vector3.new(-1080, -0.6, 560), Vector3.new(-1600, -0.6, 900), Vector3.new(-2300, -0.6, 1000), Vector3.new(-1200, -0.6, 1150) }),
}

-- Actors -----------------------------------------------------------------------------------------
local function clear()
	for _, a in ipairs(actors) do
		a.model:Destroy()
	end
	actors = {}
end

local function spawnAll()
	clear()
	local cfg = Graphics.config()
	-- traffic spread over roads by length
	local totalLength = 0
	for _, r in ipairs(ROADS) do
		totalLength += r.total
	end
	for i = 1, cfg.traffic do
		local roll = rng:NextNumber() * totalLength
		local road = ROADS[1]
		for _, r in ipairs(ROADS) do
			if roll <= r.total then
				road = r
				break
			end
			roll -= r.total
		end
		local model = trafficCar(i % 3 == 0)
		model.Parent = folder
		table.insert(actors, { model = model, path = road, s = rng:NextNumber() * road.total, speed = rng:NextNumber(38, 62), kind = "car" })
	end
	if cfg.ambientAir then
		local plane = airliner()
		plane.Parent = folder
		table.insert(actors, { model = plane, path = FLIGHT, s = rng:NextNumber() * FLIGHT.total, speed = 150, kind = "plane" })
		local heli, rotor = helicopter()
		heli.Parent = folder
		table.insert(actors, { model = heli, rotor = rotor, angle = 0, kind = "heli" })
	end
	for i = 1, cfg.boats do
		local b = boat()
		b.Parent = folder
		local path = SEA[((i - 1) % #SEA) + 1]
		table.insert(actors, { model = b, path = path, s = rng:NextNumber() * path.total, speed = rng:NextNumber(24, 36), kind = "boat" })
	end
end

local accumulator = 0
local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local camPos = camera.CFrame.Position
	local cfg = Graphics.config()
	accumulator += dt
	local farTick = accumulator >= 0.5
	if farTick then
		accumulator = 0
	end
	local t = os.clock()
	for _, a in ipairs(actors) do
		if a.kind == "heli" then
			a.angle += dt * 0.12
			local center = Locations.BURJ
			local pos = Vector3.new(center.X + math.cos(a.angle) * 280, 330 + math.sin(a.angle * 3) * 10, center.Z + math.sin(a.angle) * 280)
			local tangent = Vector3.new(-math.sin(a.angle), 0, math.cos(a.angle))
			a.model:PivotTo(CFrame.lookAt(pos, pos + tangent) * CFrame.Angles(-0.12, 0, 0.18))
			a.rotor.CFrame = a.model.PrimaryPart.CFrame * CFrame.new(0, 3.4, 0) * CFrame.Angles(0, t * 22, 0)
		else
			a.s += a.speed * dt
			local pos, dir = sample(a.path, a.s)
			local near = (pos - camPos).Magnitude < cfg.effectDistance + 300
			if near or farTick then
				local look = Vector3.new(dir.X, a.kind == "plane" and dir.Y or 0, dir.Z)
				if look.Magnitude < 0.01 then
					look = Vector3.new(0, 0, -1)
				end
				local cf = CFrame.lookAt(pos, pos + look)
				if a.kind == "boat" then
					cf *= CFrame.Angles(math.sin(t * 1.4 + a.s) * 0.03, 0, math.sin(t + a.s) * 0.03)
				end
				a.model:PivotTo(cf)
				if a.kind == "plane" then
					local strobe = a.model:FindFirstChild("Strobe")
					if strobe then
						strobe.Transparency = (t % 1.2) < 0.1 and 0 or 1
					end
				end
			end
		end
	end
end

function AmbientLife.init()
	folder = Instance.new("Folder")
	folder.Name = "AmbientLife"
	folder.Parent = Workspace
	spawnAll()
	Graphics.Changed:Connect(spawnAll)
	RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[AmbientLife]", err)
		end
	end)
end

return AmbientLife
