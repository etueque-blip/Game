-- Builds vehicle models from parts. Drivable models are unanchored and
-- welded to a "Chassis" root; display models are anchored statues.
-- Local frame: forward = -Z, ground = y 0.

local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Vehicles = require(Shared.Config.Vehicles)
local Paints = require(Shared.Config.Paints)

local Kit = require(script.Parent.ModelKit)

local VehicleModels = {}

local BLACK = Color3.fromRGB(20, 20, 22)
local RIM = Color3.fromRGB(200, 200, 205)
local GLASS = Color3.fromRGB(30, 40, 52)
local WHITE = Color3.fromRGB(245, 245, 245)
local CHROME = Color3.fromRGB(220, 220, 225)
local C_GOLD = Color3.fromRGB(212, 175, 55)

local CAR_STYLES = {
	pickup = { L = 18, W = 8, D = 3.6, bodyH = 3.0, cabinH = 3.0, cabinLen = 0.34, cabinZ = -0.12, bed = true },
	buggy = { L = 13, W = 7.6, D = 3.8, bodyH = 1.6, cage = true },
	coupe = { L = 17, W = 7.6, D = 3.0, bodyH = 2.2, cabinH = 2.0, cabinLen = 0.4, cabinZ = 0.05, nose = true },
	suv = { L = 17, W = 8.2, D = 3.6, bodyH = 3.4, cabinH = 3.6, cabinLen = 0.6, cabinZ = 0.1, spare = true },
	gt = { L = 17, W = 8, D = 3.0, bodyH = 2.0, cabinH = 1.8, cabinLen = 0.34, cabinZ = 0.02, nose = true, lip = true },
	supercar = { L = 17.5, W = 8.4, D = 3.0, bodyH = 1.8, cabinH = 1.7, cabinLen = 0.3, cabinZ = -0.02, nose = true, wing = true },
	sedan = { L = 20, W = 8.4, D = 3.4, bodyH = 3.0, cabinH = 2.8, cabinLen = 0.45, cabinZ = 0.1, grille = true },
	hyper = { L = 17.5, W = 8.4, D = 3.1, bodyH = 1.9, cabinH = 1.7, cabinLen = 0.32, cabinZ = 0, nose = true, wing = true, twoTone = true },
	limo = { L = 30, W = 8.6, D = 3.4, bodyH = 3.0, cabinH = 2.8, cabinLen = 0.62, cabinZ = 0.05, grille = true },
}

VehicleModels.CAR_STYLES = CAR_STYLES

local function paintPart(part: BasePart)
	part:SetAttribute("Paint", true)
	return part
end

local function seat(parent, isDriver: boolean, cf: CFrame, anchored: boolean)
	if anchored then
		return nil
	end
	local s = Instance.new(isDriver and "VehicleSeat" or "Seat")
	s.Name = isDriver and "DriveSeat" or "Passenger"
	s.Size = Vector3.new(2, 0.4, 2)
	s.CFrame = cf
	s.Transparency = 1
	s.CanCollide = false
	s.Anchored = false
	s.Massless = true
	if isDriver then
		local vs = s :: VehicleSeat
		vs.MaxSpeed = 0
		vs.Torque = 0
		vs.TurnSpeed = 0
		vs.HeadsUpDisplay = false
	end
	s.Parent = parent
	return s
end

-- Cars ------------------------------------------------------------------------------
local LEATHER = { Color3.fromRGB(150, 30, 30), Color3.fromRGB(230, 220, 200), Color3.fromRGB(25, 25, 28), Color3.fromRGB(120, 80, 50) }

-- One wheel: tyre on a joint (animated by clients), rim, spokes and caliper
local function wheel(m, name: string, pos: Vector3, D: number, width: number, outward: number, lite: boolean)
	local tyre = Kit.cyl(m, width, D, CFrame.new(pos), BLACK, Enum.Material.SmoothPlastic, { CanCollide = false, Name = name })
	tyre:SetAttribute("Joint", "wheel")
	local function attach(part)
		part:SetAttribute("AttachTo", name)
		part.CanCollide = false
		part.CanQuery = false
		return part
	end
	attach(Kit.cyl(m, width + 0.1, D * 0.64, CFrame.new(pos), RIM, Enum.Material.Metal, { Reflectance = 0.45 }))
	attach(Kit.cyl(m, width + 0.16, D * 0.16, CFrame.new(pos), Color3.fromRGB(40, 40, 44), Enum.Material.Metal))
	if not lite then
		for k = 0, 4 do
			local a = k * math.pi * 2 / 5
			attach(Kit.box(m, Vector3.new(width + 0.14, D * 0.26, 0.32), CFrame.new(pos) * CFrame.Angles(a, 0, 0) * CFrame.new(0, D * 0.15, 0), CHROME, Enum.Material.Metal, {
				Reflectance = 0.5,
			}))
		end
		-- brake caliper (does not spin, sits inside the rim)
		Kit.box(m, Vector3.new(0.5, D * 0.28, D * 0.2), CFrame.new(pos + Vector3.new(-outward * (width / 2 - 0.25), D * 0.12, -D * 0.12)), Color3.fromRGB(200, 30, 30), Enum.Material.SmoothPlastic, {
			CanCollide = false,
			CanQuery = false,
		})
	end
	return tyre
end

local function light(m, size: Vector3, cf: CFrame, color: Color3, tag: string?)
	local p = Kit.box(m, size, cf, color, Enum.Material.Neon, { CanCollide = false, CanQuery = false })
	if tag then
		CollectionService:AddTag(p, tag)
		p.Name = tag
	end
	return p
end

local function buildCar(m: Model, def, color: Color3, anchored: boolean, lite: boolean)
	local s = CAR_STYLES[def.style] or CAR_STYLES.coupe
	local L, W, D = s.L, s.W, s.D
	local frontZ = -(L / 2 - D * 0.95)
	local rearZ = L / 2 - D * 0.95
	local trim = Color3.fromRGB(16, 16, 18)

	local root = Kit.box(m, Vector3.new(W - 1.2, 1, L - 4), CFrame.new(0, D / 2 + 0.6, 0), color, nil, {
		Transparency = 1,
		CanCollide = false,
		Name = "Chassis",
	})
	for _, z in ipairs({ frontZ, rearZ }) do
		local col = Kit.cyl(m, W - 0.8, D, CFrame.new(0, D / 2, z), BLACK, nil, { Transparency = 1, Name = "Collider" })
		col.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 100)
	end

	local bottom = D * 0.38
	local top = bottom + s.bodyH
	-- lower body, shoulder line and side skirts
	paintPart(Kit.box(m, Vector3.new(W, s.bodyH * 0.62, L), CFrame.new(0, bottom + s.bodyH * 0.31, 0), color, nil, { CanCollide = false, Name = "Body" }))
	paintPart(Kit.box(m, Vector3.new(W - 0.3, s.bodyH * 0.4, L - 0.6), CFrame.new(0, bottom + s.bodyH * 0.8, 0.1), color, nil, { CanCollide = false }))
	for _, x in ipairs({ -W / 2 + 0.05, W / 2 - 0.05 }) do
		Kit.box(m, Vector3.new(0.3, 0.45, L * 0.5), CFrame.new(x, bottom + 0.2, 0), trim, nil, { CanCollide = false })
	end
	-- wheel arches
	for _, z in ipairs({ frontZ, rearZ }) do
		for _, x in ipairs({ -W / 2, W / 2 }) do
			paintPart(Kit.box(m, Vector3.new(0.6, 0.7, D * 1.15), CFrame.new(x, D * 0.98, z), color, nil, { CanCollide = false }))
		end
	end
	-- bumpers, grille, diffuser
	Kit.box(m, Vector3.new(W - 0.2, 1.1, 0.9), CFrame.new(0, bottom + 0.45, -L / 2 - 0.25), trim, nil, { CanCollide = false })
	Kit.box(m, Vector3.new(W - 0.2, 1.1, 0.9), CFrame.new(0, bottom + 0.45, L / 2 + 0.25), trim, nil, { CanCollide = false })
	Kit.box(m, Vector3.new(W * 0.55, s.bodyH * 0.32, 0.3), CFrame.new(0, bottom + s.bodyH * 0.42, -L / 2 - 0.1), Color3.fromRGB(10, 10, 12), Enum.Material.DiamondPlate, { CanCollide = false })

	if s.nose then
		local noseLen = L * 0.32
		paintPart(Kit.wedge(m, Vector3.new(W - 0.3, s.bodyH * 0.5, noseLen), CFrame.new(0, top + s.bodyH * 0.25, -L / 2 + noseLen / 2 + 0.4), color, nil, {
			CanCollide = false,
		}))
	end
	if s.twoTone then
		Kit.box(m, Vector3.new(W + 0.05, s.bodyH * 0.42, L * 0.55), CFrame.new(0, bottom + s.bodyH * 0.22, L * 0.12), BLACK, nil, { CanCollide = false, Reflectance = 0.25 })
	end
	if s.lip then
		Kit.box(m, Vector3.new(W, 0.25, 1), CFrame.new(0, top + 0.1, L / 2 - 0.5), BLACK, nil, { CanCollide = false })
	end

	-- cabin: glass greenhouse with pillars and roof
	local cabinZ = L * (s.cabinZ or 0)
	local cabinLen = L * (s.cabinLen or 0.4)
	if not s.cage then
		Kit.box(m, Vector3.new(W * 0.8, s.cabinH, cabinLen), CFrame.new(0, top + s.cabinH / 2, cabinZ), GLASS, Enum.Material.Glass, {
			Transparency = 0.55,
			Reflectance = 0.25,
			CanCollide = false,
			CanQuery = false,
		})
		paintPart(Kit.box(m, Vector3.new(W * 0.82, 0.3, cabinLen * 0.92), CFrame.new(0, top + s.cabinH + 0.15, cabinZ), color, nil, { CanCollide = false }))
		for _, x in ipairs({ -W * 0.4, W * 0.4 }) do
			for _, z in ipairs({ cabinZ - cabinLen / 2 + 0.2, cabinZ + cabinLen / 2 - 0.2 }) do
				paintPart(Kit.box(m, Vector3.new(0.3, s.cabinH, 0.35), CFrame.new(x, top + s.cabinH / 2, z), color, nil, { CanCollide = false }))
			end
		end
		if s.nose then
			Kit.wedge(m, Vector3.new(W * 0.8, s.cabinH, s.cabinH * 1.3), CFrame.new(0, top + s.cabinH / 2, cabinZ - cabinLen / 2 - s.cabinH * 0.65), GLASS, Enum.Material.Glass, {
				Transparency = 0.55,
				CanCollide = false,
				CanQuery = false,
			})
		end
		-- mirrors
		if not lite then
			for _, x in ipairs({ -W / 2 - 0.5, W / 2 + 0.5 }) do
				paintPart(Kit.box(m, Vector3.new(0.9, 0.5, 0.35), CFrame.new(x, top + 0.4, cabinZ - cabinLen / 2 + 0.4), color, nil, { CanCollide = false }))
			end
		end
	else
		-- roll cage
		for _, x in ipairs({ -W * 0.4, W * 0.4 }) do
			for _, z in ipairs({ -L * 0.12, L * 0.22 }) do
				Kit.box(m, Vector3.new(0.4, 3.4, 0.4), CFrame.new(x, top + 1.7, z), BLACK, Enum.Material.Metal, { CanCollide = false })
			end
			Kit.box(m, Vector3.new(0.4, 0.4, L * 0.34 + 0.4), CFrame.new(x, top + 3.4, L * 0.05), BLACK, Enum.Material.Metal, { CanCollide = false })
		end
		Kit.box(m, Vector3.new(W * 0.8, 0.4, 0.4), CFrame.new(0, top + 3.4, -L * 0.12), BLACK, Enum.Material.Metal, { CanCollide = false })
		Kit.box(m, Vector3.new(W * 0.8, 0.4, 0.4), CFrame.new(0, top + 3.4, L * 0.22), BLACK, Enum.Material.Metal, { CanCollide = false })
	end

	-- interior: seats, dashboard, steering wheel, centre console
	local seatY = math.max(bottom + 0.9, top - 1.4)
	if not lite then
		local leather = LEATHER[(#def.id % #LEATHER) + 1]
		local rows = (def.style == "limo" or def.style == "sedan" or def.style == "suv") and 2 or 1
		for row = 1, rows do
			local z = cabinZ + (row == 1 and 0 or cabinLen * 0.35)
			for _, x in ipairs({ -W * 0.2, W * 0.2 }) do
				Kit.box(m, Vector3.new(1.8, 0.5, 1.8), CFrame.new(x, seatY - 0.25, z), leather, Enum.Material.Fabric, { CanCollide = false, CanQuery = false })
				Kit.box(m, Vector3.new(1.8, 2, 0.5), CFrame.new(x, seatY + 0.8, z + 1.05) * CFrame.Angles(math.rad(-12), 0, 0), leather, Enum.Material.Fabric, {
					CanCollide = false,
					CanQuery = false,
				})
			end
		end
		local dashZ = cabinZ - cabinLen / 2 - (s.cage and 0 or 0.2) + 0.8
		Kit.box(m, Vector3.new(W * 0.74, 0.9, 1.2), CFrame.new(0, top - 0.1, dashZ), Color3.fromRGB(30, 30, 34), Enum.Material.SmoothPlastic, { CanCollide = false, CanQuery = false })
		Kit.box(m, Vector3.new(1.4, 0.6, 0.1), CFrame.new(-W * 0.2, top + 0.2, dashZ + 0.55), Color3.fromRGB(90, 200, 255), Enum.Material.Neon, { CanCollide = false, CanQuery = false })
		local wheelCF = CFrame.new(-W * 0.2, top - 0.05, dashZ + 1) * CFrame.Angles(math.rad(65), 0, 0)
		Kit.cyl(m, 0.25, 1.5, wheelCF * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(20, 20, 22), Enum.Material.SmoothPlastic, { CanCollide = false, CanQuery = false })
		Kit.cyl(m, 0.3, 0.5, wheelCF * CFrame.Angles(0, 0, math.pi / 2), C_GOLD, Enum.Material.Metal, { CanCollide = false, CanQuery = false })
		Kit.box(m, Vector3.new(0.9, 0.6, cabinLen * 0.6), CFrame.new(0, seatY - 0.2, cabinZ + 0.2), Color3.fromRGB(26, 26, 30), Enum.Material.SmoothPlastic, { CanCollide = false, CanQuery = false })
	end

	-- doors (hinged at the front edge; opened by clients when DoorsOpen is set)
	if not s.cage then
		for _, side in ipairs({ -1, 1 }) do
			local doorLen = math.min(cabinLen * 0.9, L * 0.32)
			local dz = cabinZ + 0.3
			local door = paintPart(Kit.box(m, Vector3.new(0.25, s.bodyH * 0.9, doorLen), CFrame.new(side * (W / 2 + 0.13), bottom + s.bodyH * 0.5, dz), color, nil, {
				CanCollide = false,
				CanQuery = false,
				Name = side < 0 and "DoorL" or "DoorR",
			}))
			door:SetAttribute("Joint", "door")
			door:SetAttribute("Side", side)
			door:SetAttribute("Hinge", CFrame.new(side * (W / 2 + 0.13), bottom + s.bodyH * 0.5, dz - doorLen / 2))
			Kit.box(m, Vector3.new(0.12, 0.25, 1), CFrame.new(side * (W / 2 + 0.3), bottom + s.bodyH * 0.7, dz + doorLen * 0.2), CHROME, Enum.Material.Metal, {
				CanCollide = false,
				CanQuery = false,
			}):SetAttribute("AttachTo", door.Name)
		end
	end

	if s.bed then
		for _, x in ipairs({ -W / 2 + 0.3, W / 2 - 0.3 }) do
			paintPart(Kit.box(m, Vector3.new(0.6, 1.2, L * 0.4), CFrame.new(x, top + 0.6, L * 0.27), color, nil, { CanCollide = false }))
		end
	end
	if s.spare then
		Kit.cyl(m, 1, 3.2, CFrame.new(0, top - 0.8, L / 2 + 0.6) * CFrame.Angles(0, math.pi / 2, 0), BLACK, nil, { CanCollide = false })
	end
	if s.grille then
		Kit.box(m, Vector3.new(W * 0.3, s.bodyH * 0.7, 0.4), CFrame.new(0, bottom + s.bodyH * 0.45, -L / 2 - 0.15), CHROME, Enum.Material.Metal, {
			CanCollide = false,
			Reflectance = 0.5,
		})
		Kit.box(m, Vector3.new(0.3, 0.8, 0.6), CFrame.new(0, top + 0.4, -L / 2 + 0.6), CHROME, Enum.Material.Metal, { CanCollide = false })
	end
	if s.wing then
		for _, x in ipairs({ -W * 0.3, W * 0.3 }) do
			Kit.box(m, Vector3.new(0.3, 1.2, 0.5), CFrame.new(x, top + 0.6, L / 2 - 1.2), BLACK, nil, { CanCollide = false })
		end
		paintPart(Kit.box(m, Vector3.new(W, 0.25, 1.6), CFrame.new(0, top + 1.3, L / 2 - 1.2), color, nil, { CanCollide = false }))
	end
	-- exhaust tips
	for _, x in ipairs({ -W * 0.28, W * 0.28 }) do
		Kit.cyl(m, 0.8, 0.7, CFrame.new(x, bottom + 0.35, L / 2 + 0.6) * CFrame.Angles(0, math.pi / 2, 0), CHROME, Enum.Material.Metal, { CanCollide = false, CanQuery = false })
	end

	-- wheels
	local width = def.style == "suv" and 1.6 or 1.4
	wheel(m, "WheelFL", Vector3.new(-W / 2 + 0.6, D / 2, frontZ), D, width, -1, lite)
	wheel(m, "WheelFR", Vector3.new(W / 2 - 0.6, D / 2, frontZ), D, width, 1, lite)
	wheel(m, "WheelRL", Vector3.new(-W / 2 + 0.6, D / 2, rearZ), D, width, -1, lite)
	wheel(m, "WheelRR", Vector3.new(W / 2 - 0.6, D / 2, rearZ), D, width, 1, lite)
	for _, n in ipairs({ "WheelFL", "WheelFR" }) do
		(m:FindFirstChild(n) :: BasePart):SetAttribute("Front", true)
	end

	-- lights: headlights (with real spotlights), DRLs, tail/brake lights, indicators
	for _, side in ipairs({ -1, 1 }) do
		local x = side * W * 0.34
		local head = light(m, Vector3.new(1.5, 0.5, 0.3), CFrame.new(x, top - 0.55, -L / 2 - 0.05), Color3.fromRGB(255, 250, 232))
		head.Name = "Headlight"
		if not lite then
			local spot = Instance.new("SpotLight")
			spot.Face = Enum.NormalId.Front
			spot.Angle = 55
			spot.Range = 60
			spot.Brightness = 3
			spot.Color = Color3.fromRGB(255, 244, 220)
			spot.Shadows = false
			spot.Enabled = false
			spot.Parent = head
			CollectionService:AddTag(spot, "Headlight")
		end
		light(m, Vector3.new(1.6, 0.18, 0.2), CFrame.new(x, top - 0.18, -L / 2 + 0.05), Color3.fromRGB(220, 240, 255))
		local tail = light(m, Vector3.new(1.6, 0.5, 0.3), CFrame.new(x, top - 0.55, L / 2 + 0.05), Color3.fromRGB(150, 10, 10), "BrakeLight")
		tail.Name = "TailLight"
		local tagName = side < 0 and "IndicatorL" or "IndicatorR"
		light(m, Vector3.new(0.5, 0.35, 0.25), CFrame.new(side * (W / 2 - 0.4), top - 0.9, -L / 2 - 0.05), Color3.fromRGB(80, 50, 10), tagName)
		light(m, Vector3.new(0.5, 0.35, 0.25), CFrame.new(side * (W / 2 - 0.4), top - 0.9, L / 2 + 0.05), Color3.fromRGB(80, 50, 10), tagName)
	end

	-- seats players sit in (left-hand drive)
	seat(m, true, CFrame.new(-W * 0.2, seatY, cabinZ + (s.cage and 0.5 or 0)), anchored)
	seat(m, false, CFrame.new(W * 0.2, seatY, cabinZ + (s.cage and 0.5 or 0)), anchored)
	if def.style == "limo" or def.style == "sedan" or def.style == "suv" then
		seat(m, false, CFrame.new(-W * 0.2, seatY, cabinZ + cabinLen * 0.35), anchored)
		seat(m, false, CFrame.new(W * 0.2, seatY, cabinZ + cabinLen * 0.35), anchored)
	end
	return root
end

-- Helicopters -------------------------------------------------------------------------
local function buildHeli(m: Model, def, color: Color3, anchored: boolean)
	local k = def.style == "heli_large" and 1.35 or 1
	local root = Kit.box(m, Vector3.new(5 * k, 3 * k, 10 * k), CFrame.new(0, 4.5 * k, 0), color, nil, {
		Transparency = 1,
		CanCollide = false,
		Name = "Chassis",
	})
	for _, x in ipairs({ -3 * k, 3 * k }) do
		Kit.box(m, Vector3.new(0.7, 0.7, 13 * k), CFrame.new(x, 0.35, 0), BLACK, Enum.Material.Metal, { Name = "Collider" })
		for _, z in ipairs({ -3 * k, 3 * k }) do
			Kit.box(m, Vector3.new(0.4, 2.2 * k, 0.4), CFrame.new(x * 0.8, 1.4 * k, z), BLACK, Enum.Material.Metal, { CanCollide = false })
		end
	end
	paintPart(Kit.box(m, Vector3.new(6.4 * k, 5 * k, 10 * k), CFrame.new(0, 5 * k, 1 * k), color, nil, { CanCollide = false, Reflectance = 0.1 }))
	Kit.ball(m, 6.6 * k, CFrame.new(0, 5 * k, -4.5 * k), GLASS, Enum.Material.Glass, { CanCollide = false, Transparency = 0.2 })
	paintPart(Kit.cyl(m, 14 * k, 1.8 * k, CFrame.new(0, 5.8 * k, 12 * k) * CFrame.Angles(0, math.pi / 2, 0), color, nil, { CanCollide = false }))
	paintPart(Kit.box(m, Vector3.new(0.5, 4 * k, 2.4 * k), CFrame.new(0, 7.5 * k, 18.5 * k), color, nil, { CanCollide = false }))
	Kit.box(m, Vector3.new(1.2 * k, 1 * k, 1.2 * k), CFrame.new(0, 8.1 * k, 0), BLACK, Enum.Material.Metal, { CanCollide = false, Name = "RotorHub" })
	local hub = m:FindFirstChild("RotorHub") :: BasePart

	-- visual rotors spun on clients
	local function rotor(size: Vector3, offset: CFrame, axis: string)
		local r = Kit.box(m, size, CFrame.new(0, 8.8 * k, 0) * offset, Color3.fromRGB(40, 40, 45), Enum.Material.Metal, {
			CanCollide = false,
			CanQuery = false,
			Name = "Rotor",
			Anchored = true,
		})
		r:SetAttribute("Axis", axis)
		local hubRef = Instance.new("ObjectValue")
		hubRef.Name = "Hub"
		hubRef.Value = hub
		hubRef.Parent = r
		r:SetAttribute("Offset", hub.CFrame:ToObjectSpace(r.CFrame))
		CollectionService:AddTag(r, "Rotor")
		return r
	end
	rotor(Vector3.new(34 * k, 0.25, 1.4), CFrame.new(), "Y")
	rotor(Vector3.new(1.4, 0.25, 34 * k), CFrame.new(), "Y")

	seat(m, true, CFrame.new(-1.3 * k, 3.6 * k, -2 * k), anchored)
	seat(m, false, CFrame.new(1.3 * k, 3.6 * k, -2 * k), anchored)
	seat(m, false, CFrame.new(-1.3 * k, 3.6 * k, 1.5 * k), anchored)
	seat(m, false, CFrame.new(1.3 * k, 3.6 * k, 1.5 * k), anchored)
	return root
end

-- Jets ----------------------------------------------------------------------------------
local function buildJet(m: Model, def, color: Color3, anchored: boolean)
	local k = def.style == "jumbo" and 1.8 or 1
	local length = 52 * k
	local dia = 7 * k
	local y = 4 + dia / 2
	local root = Kit.box(m, Vector3.new(dia * 0.7, dia * 0.6, length * 0.6), CFrame.new(0, y, 0), color, nil, {
		Transparency = 1,
		CanCollide = false,
		Name = "Chassis",
	})
	-- landing gear colliders
	Kit.box(m, Vector3.new(1.2, 4, 1.2), CFrame.new(0, 2, -length * 0.36), BLACK, Enum.Material.Metal, { Name = "Collider" })
	for _, x in ipairs({ -dia * 0.6, dia * 0.6 }) do
		Kit.box(m, Vector3.new(1.6, 4, 2.4), CFrame.new(x, 2, length * 0.08), BLACK, Enum.Material.Metal, { Name = "Collider" })
	end
	paintPart(Kit.cyl(m, length, dia, CFrame.new(0, y, 0) * CFrame.Angles(0, math.pi / 2, 0), color, nil, { CanCollide = false, Reflectance = 0.1 }))
	paintPart(Kit.ball(m, dia, CFrame.new(0, y, -length / 2), color, nil, { CanCollide = false }))
	Kit.cyl(m, dia * 0.9, dia * 0.6, CFrame.new(0, y + dia * 0.12, -length / 2 - dia * 0.1) * CFrame.Angles(0, math.pi / 2, 0), GLASS, Enum.Material.Glass, { CanCollide = false })
	paintPart(Kit.cyl(m, dia * 1.4, dia * 0.7, CFrame.new(0, y + dia * 0.1, length / 2 + dia * 0.5) * CFrame.Angles(0, math.pi / 2, 0), color, nil, { CanCollide = false }))
	if def.style == "jumbo" then
		paintPart(Kit.cyl(m, length * 0.35, dia * 0.8, CFrame.new(0, y + dia * 0.35, -length * 0.25) * CFrame.Angles(0, math.pi / 2, 0), color, nil, { CanCollide = false }))
	end
	-- window strip
	for _, x in ipairs({ -dia / 2 + 0.05, dia / 2 - 0.05 }) do
		Kit.box(m, Vector3.new(0.3, 0.8 * k, length * 0.7), CFrame.new(x, y + dia * 0.15, -length * 0.05), Color3.fromRGB(255, 230, 170), Enum.Material.Neon, { CanCollide = false, Transparency = 0.2 })
	end
	-- wings (swept)
	local span = 24 * k
	for _, side in ipairs({ -1, 1 }) do
		local cf = CFrame.new(side * span / 2, y - dia * 0.2, length * 0.06) * CFrame.Angles(0, side * math.rad(-22), 0)
		Kit.box(m, Vector3.new(span, 0.7 * k, 10 * k), cf, WHITE, nil, { CanCollide = false })
		-- engines
		local enginePos = CFrame.new(side * span * 0.42, y - dia * 0.45, length * 0.02)
		-- engine pylon
		Kit.box(m, Vector3.new(0.6, dia * 0.3, 4 * k), CFrame.new(side * span * 0.42, y - dia * 0.28, length * 0.02), WHITE, nil, { CanCollide = false })
		Kit.cyl(m, 9 * k, 3.4 * k, enginePos * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(180, 180, 185), Enum.Material.Metal, { CanCollide = false })
		if def.style == "jumbo" then
			Kit.cyl(m, 9 * k, 3.4 * k, CFrame.new(side * span * 0.8, y - dia * 0.45, length * 0.12) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(180, 180, 185), Enum.Material.Metal, { CanCollide = false })
		end
		-- stabilisers
		Kit.box(m, Vector3.new(10 * k, 0.5, 5 * k), CFrame.new(side * 5 * k, y + dia * 0.2, length / 2 + dia * 0.4) * CFrame.Angles(0, side * math.rad(-20), 0), WHITE, nil, { CanCollide = false })
	end
	paintPart(Kit.box(m, Vector3.new(0.6, 10 * k, 7 * k), CFrame.new(0, y + dia / 2 + 5 * k, length / 2 + dia * 0.2), color, nil, { CanCollide = false }))

	seat(m, true, CFrame.new(-1.2 * k, y - dia * 0.25, -length * 0.4), anchored)
	seat(m, false, CFrame.new(1.2 * k, y - dia * 0.25, -length * 0.4), anchored)
	for i = 0, 2 do
		seat(m, false, CFrame.new(-1.5 * k, y - dia * 0.25, -length * 0.2 + i * 5), anchored)
		seat(m, false, CFrame.new(1.5 * k, y - dia * 0.25, -length * 0.2 + i * 5), anchored)
	end
	return root
end

-- Yachts -------------------------------------------------------------------------------
local YACHT_SIZES = {
	yacht_small = { L = 40, W = 12, decks = 1 },
	yacht = { L = 80, W = 20, decks = 2 },
	yacht_mega = { L = 140, W = 30, decks = 3 },
}

local function buildYacht(m: Model, def, color: Color3, anchored: boolean)
	local s = YACHT_SIZES[def.style] or YACHT_SIZES.yacht
	local L, W = s.L, s.W
	local hullH = 7 + s.decks
	local deckY = 3 + s.decks -- top of the hull above the water plane
	-- collider resting on the boat water plane (local y 0..1)
	local root = Kit.box(m, Vector3.new(W - 2, 1, L * 0.8), CFrame.new(0, 0.5, 0), color, nil, {
		Transparency = 1,
		Name = "Chassis",
	})
	root.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 100)
	-- hull (extends below the water line)
	local hullBottom = deckY - hullH
	local mainLen = L * 0.72
	paintPart(Kit.box(m, Vector3.new(W, hullH, mainLen), CFrame.new(0, (deckY + hullBottom) / 2, L * 0.14), color, nil, { CanCollide = false, Reflectance = 0.1 }))
	paintPart(Kit.wedge(m, Vector3.new(W, hullH, L * 0.28), CFrame.new(0, (deckY + hullBottom) / 2, -L * 0.36) * CFrame.Angles(0, 0, math.pi), color, nil, {
		CanCollide = false,
	}))
	-- walkable deck
	Kit.box(m, Vector3.new(W - 1, 0.6, mainLen), CFrame.new(0, deckY + 0.3, L * 0.14), Color3.fromRGB(190, 150, 100), Enum.Material.WoodPlanks, { Name = "Deck" })
	Kit.wedge(m, Vector3.new(W - 1, 0.6, L * 0.26), CFrame.new(0, deckY + 0.3, -L * 0.35) * CFrame.Angles(0, 0, math.pi), Color3.fromRGB(190, 150, 100), Enum.Material.WoodPlanks, { CanCollide = false })
	-- waterline stripe
	Kit.box(m, Vector3.new(W + 0.1, 0.8, mainLen), CFrame.new(0, deckY - hullH * 0.45, L * 0.14), Color3.fromRGB(20, 60, 120), nil, { CanCollide = false })
	-- superstructure
	local y = deckY + 0.6
	local levelLen = L * 0.45
	for d = 1, s.decks do
		local h = 6
		local w = W * (0.8 - d * 0.08)
		local len = levelLen * (1 - (d - 1) * 0.22)
		local z = L * 0.05 + (d - 1) * L * 0.03
		Kit.box(m, Vector3.new(w, h, len), CFrame.new(0, y + h / 2, z), WHITE, nil, { Name = "Cabin" })
		Kit.box(m, Vector3.new(w + 0.1, 1.8, len * 0.9), CFrame.new(0, y + h * 0.55, z), GLASS, Enum.Material.Glass, { CanCollide = false, Reflectance = 0.3 })
		y += h
		Kit.box(m, Vector3.new(w + 1, 0.4, len + 1), CFrame.new(0, y + 0.2, z), WHITE, nil, {})
		y += 0.4
	end
	-- mast & radar
	Kit.box(m, Vector3.new(0.8, 8, 0.8), CFrame.new(0, y + 4, L * 0.12), WHITE, Enum.Material.Metal, { CanCollide = false })
	Kit.box(m, Vector3.new(5, 0.4, 0.8), CFrame.new(0, y + 7, L * 0.12), BLACK, Enum.Material.Metal, { CanCollide = false })
	-- rails
	for _, x in ipairs({ -W / 2 + 0.3, W / 2 - 0.3 }) do
		Kit.box(m, Vector3.new(0.2, 1.4, mainLen), CFrame.new(x, deckY + 1.3, L * 0.14), CHROME, Enum.Material.Metal, { Transparency = 0.2 })
	end
	if def.style == "yacht_mega" then
		Kit.vcyl(m, 0.4, W * 0.7, CFrame.new(0, deckY + 0.8, L * 0.4), Color3.fromRGB(60, 60, 66), Enum.Material.Concrete)
		Kit.vcyl(m, 1.2, 8, CFrame.new(W * 0.25, deckY + 1.2, -L * 0.15), Color3.fromRGB(80, 200, 255), Enum.Material.Glass, { CanCollide = false })
	end

	local helmY = deckY + 0.6 + 6 * s.decks + 0.4 * s.decks + 0.5
	seat(m, true, CFrame.new(0, helmY, L * 0.05 - levelLen * 0.3), anchored)
	seat(m, false, CFrame.new(-W * 0.25, deckY + 1.2, L * 0.38), anchored)
	seat(m, false, CFrame.new(W * 0.25, deckY + 1.2, L * 0.38), anchored)
	seat(m, false, CFrame.new(-W * 0.25, deckY + 1.2, -L * 0.2), anchored)
	seat(m, false, CFrame.new(W * 0.25, deckY + 1.2, -L * 0.2), anchored)

	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CollisionGroup = "Boats"
		end
	end
	return root
end

-- Public -------------------------------------------------------------------------------
function VehicleModels.colorFor(def, paintId: string?)
	local paint = paintId and Paints.ById[paintId]
	if paint and paint.color then
		return paint.color, paint
	end
	return def.color, nil
end

function VehicleModels.applyPaint(model: Model, def, paintId: string?)
	local color, paint = VehicleModels.colorFor(def, paintId)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("Paint") then
			d.Color = color
			if paint and paint.material then
				d.Material = Enum.Material[paint.material]
			else
				d.Material = Enum.Material.SmoothPlastic
			end
			d.Reflectance = (paint and paint.reflect) or 0.12
		end
	end
end

-- Builds a vehicle. anchored = true gives a static display model.
-- detail = "lite" skips interiors and small trim (garage & distant displays).
function VehicleModels.build(vehicleId: string, paintId: string?, anchored: boolean, detail: string?): Model
	local def = Vehicles.ById[vehicleId]
	assert(def, "unknown vehicle " .. tostring(vehicleId))
	local m = Instance.new("Model")
	m.Name = def.name
	local color = def.color
	local root
	if def.class == "car" then
		root = buildCar(m, def, color, anchored, detail == "lite")
	elseif def.class == "heli" then
		root = buildHeli(m, def, color, anchored)
	elseif def.class == "jet" then
		root = buildJet(m, def, color, anchored)
	else
		root = buildYacht(m, def, color, anchored)
	end
	m.PrimaryPart = root
	VehicleModels.applyPaint(m, def, paintId)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			if d.Name ~= "Rotor" then
				d.Anchored = anchored
			end
			if d ~= root and not anchored then
				d.Massless = true
			end
		end
	end
	if not anchored then
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and d ~= root and d.Name ~= "Rotor" then
				local joint = d:GetAttribute("Joint")
				local attachTo = d:GetAttribute("AttachTo")
				if joint then
					-- wheels & doors hang on Motor6D joints so clients can animate them
					local m6 = Instance.new("Motor6D")
					m6.Name = "Joint"
					m6.Part0 = root
					m6.Part1 = d
					if joint == "door" then
						local hinge = d:GetAttribute("Hinge") :: CFrame
						m6.C0 = root.CFrame:ToObjectSpace(hinge)
						m6.C1 = d.CFrame:ToObjectSpace(hinge)
					else
						m6.C0 = root.CFrame:ToObjectSpace(d.CFrame)
					end
					m6.Parent = d
				else
					local target = attachTo and m:FindFirstChild(attachTo) or root
					local w = Instance.new("WeldConstraint")
					w.Part0 = target :: BasePart
					w.Part1 = d
					w.Parent = d
				end
			end
		end
		root.CustomPhysicalProperties = PhysicalProperties.new(2, 0, 0, 100, 100)
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and d.Name == "Collider" then
				d.Massless = false
				d.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0, 0, 100, 100)
			end
		end
	end
	m:SetAttribute("VehicleId", vehicleId)
	m:SetAttribute("Class", def.class)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return m
end

-- Height of the root above the lowest collidable point (call right after
-- build, while the model is still axis-aligned at the origin).
function VehicleModels.bottomOffset(model: Model): number
	local root = model.PrimaryPart :: BasePart
	local minY = math.huge
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.CanCollide and not d:IsA("Seat") and not d:IsA("VehicleSeat") then
			minY = math.min(minY, d.Position.Y - d.Size.Y / 2)
		end
	end
	if minY == math.huge then
		return 0
	end
	return root.Position.Y - minY
end

-- Places a freshly built model so its lowest collider rests on groundCF.
function VehicleModels.placeOn(model: Model, groundCF: CFrame)
	local offset = VehicleModels.bottomOffset(model)
	model:PivotTo(groundCF * CFrame.new(0, offset, 0))
	return offset
end

-- Oil tanker truck used for fleet animations (anchored)
function VehicleModels.truck(color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "FleetTruck"
	local root = Kit.box(m, Vector3.new(7, 1, 26), CFrame.new(0, 2.2, 0), BLACK, Enum.Material.Metal, { CanCollide = false })
	Kit.box(m, Vector3.new(7.4, 6, 6), CFrame.new(0, 5, -10), color, nil, { CanCollide = false })
	Kit.box(m, Vector3.new(6.6, 2, 0.3), CFrame.new(0, 6.5, -13.05), GLASS, Enum.Material.Glass, { CanCollide = false })
	Kit.cyl(m, 18, 7, CFrame.new(0, 6.3, 3) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(225, 225, 230), Enum.Material.Metal, {
		CanCollide = false,
		Reflectance = 0.3,
	})
	for _, z in ipairs({ -10, 4, 10 }) do
		for _, x in ipairs({ -3.3, 3.3 }) do
			Kit.cyl(m, 1.2, 3.4, CFrame.new(x, 1.7, z), BLACK, nil, { CanCollide = false })
		end
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanQuery = false
			d.CastShadow = false
		end
	end
	m.PrimaryPart = root
	return m
end

return VehicleModels
