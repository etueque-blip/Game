--!strict
-- Small building toolkit used by the CityBuilder. All helpers create anchored parts.
local CollectionService = game:GetService("CollectionService")

local Kit = {}

-- Materials are resolved defensively so a renamed enum item never breaks the build.
local materialCache: { [string]: Enum.Material } = {}
function Kit.mat(name: string): Enum.Material
	local cached = materialCache[name]
	if cached then
		return cached
	end
	local ok, m = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	local result = if ok and m then m else Enum.Material.SmoothPlastic
	materialCache[name] = result
	return result
end

Kit.C = {
	asphalt = Color3.fromRGB(38, 38, 42),
	sidewalk = Color3.fromRGB(150, 148, 142),
	kerb = Color3.fromRGB(120, 118, 112),
	concrete = Color3.fromRGB(176, 172, 165),
	darkConcrete = Color3.fromRGB(92, 92, 96),
	glassBlue = Color3.fromRGB(70, 110, 140),
	glassDark = Color3.fromRGB(30, 40, 52),
	glassTeal = Color3.fromRGB(60, 120, 120),
	gold = Color3.fromRGB(212, 175, 55),
	white = Color3.fromRGB(240, 238, 232),
	black = Color3.fromRGB(18, 18, 20),
	brick = Color3.fromRGB(140, 70, 55),
	brickDark = Color3.fromRGB(95, 52, 45),
	grass = Color3.fromRGB(78, 130, 62),
	leaf = Color3.fromRGB(58, 110, 50),
	wood = Color3.fromRGB(120, 85, 55),
	metal = Color3.fromRGB(130, 134, 140),
	yellow = Color3.fromRGB(235, 190, 40),
	red = Color3.fromRGB(190, 40, 40),
	warmLight = Color3.fromRGB(255, 214, 160),
}

export type PartProps = { [string]: any }

function Kit.part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, props: PartProps?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanTouch = false
	if props then
		for k, v in pairs(props) do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- Decorative part: no collision, no shadow, no queries (cheap).
function Kit.deco(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, props: PartProps?): Part
	local p = Kit.part(parent, size, cf, color, material, props)
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

function Kit.wedge(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.SmoothPlastic
	w.CanTouch = false
	w.Parent = parent
	return w
end

-- Cylinder whose axis is the CFrame's X axis.
function Kit.cyl(parent: Instance, length: number, diameter: number, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local p = Kit.part(parent, Vector3.new(length, diameter, diameter), cf, color, material, { Shape = Enum.PartType.Cylinder })
	if collide == false then
		p.CanCollide = false
		p.CastShadow = false
	end
	return p
end

-- Vertical cylinder standing on `base` (axis along world Y).
function Kit.pillar(parent: Instance, base: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material?): Part
	return Kit.cyl(parent, height, diameter, CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), color, material)
end

function Kit.ball(parent: Instance, diameter: number, pos: Vector3, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local p = Kit.part(parent, Vector3.new(diameter, diameter, diameter), CFrame.new(pos), color, material, { Shape = Enum.PartType.Ball })
	if collide == false then
		p.CanCollide = false
	end
	return p
end

function Kit.model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function Kit.folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

function Kit.tag(inst: Instance, tag: string)
	CollectionService:AddTag(inst, tag)
end

function Kit.pointLight(parent: Instance, range: number, brightness: number, color: Color3, nightOnly: boolean?): PointLight
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = false
	l.Parent = parent
	if nightOnly then
		Kit.tag(l, "NightLight")
	end
	return l
end

function Kit.spotLight(parent: Instance, range: number, brightness: number, angle: number, face: Enum.NormalId, color: Color3, nightOnly: boolean?): SpotLight
	local l = Instance.new("SpotLight")
	l.Range = range
	l.Brightness = brightness
	l.Angle = angle
	l.Face = face
	l.Color = color
	l.Shadows = false
	l.Parent = parent
	if nightOnly then
		Kit.tag(l, "NightLight")
	end
	return l
end

-- Text sign on the front (-Z) face of a part.
function Kit.signText(part: BasePart, text: string, textColor: Color3, font: Enum.Font?, face: Enum.NormalId?): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 600
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.Font = font or Enum.Font.GothamBold
	label.TextColor3 = textColor
	label.Parent = gui
	gui.Parent = part
	return gui
end

-- A sign board with glowing text.
function Kit.sign(parent: Instance, text: string, size: Vector3, cf: CFrame, bg: Color3, fg: Color3, font: Enum.Font?, neon: boolean?): Part
	local p = Kit.deco(parent, size, cf, bg, if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	Kit.signText(p, text, fg, font)
	return p
end

-- Wall (centre-bottom at cf) with an optional door opening in the middle.
-- The wall spans local X (width) and is `thick` deep along local Z.
function Kit.wall(parent: Instance, cf: CFrame, width: number, height: number, thick: number, color: Color3, material: Enum.Material?, doorWidth: number?, doorHeight: number?): { Part }
	local parts = {}
	if not doorWidth or doorWidth <= 0 then
		table.insert(parts, Kit.part(parent, Vector3.new(width, height, thick), cf * CFrame.new(0, height / 2, 0), color, material))
		return parts
	end
	local dh = math.min(doorHeight or 9, height - 0.5)
	local side = (width - doorWidth) / 2
	if side > 0.05 then
		table.insert(parts, Kit.part(parent, Vector3.new(side, height, thick), cf * CFrame.new(-(doorWidth / 2 + side / 2), height / 2, 0), color, material))
		table.insert(parts, Kit.part(parent, Vector3.new(side, height, thick), cf * CFrame.new(doorWidth / 2 + side / 2, height / 2, 0), color, material))
	end
	table.insert(parts, Kit.part(parent, Vector3.new(doorWidth, height - dh, thick), cf * CFrame.new(0, dh + (height - dh) / 2, 0), color, material))
	return parts
end

export type ShellOpts = {
	wallColor: Color3?,
	wallMat: Enum.Material?,
	floorColor: Color3?,
	floorMat: Enum.Material?,
	ceilColor: Color3?,
	doorWidth: number?,
	doorHeight: number?,
	thick: number?,
	roof: boolean?,
	lightColor: Color3?,
	lights: number?, -- ceiling light rows
}

-- Hollow enterable building box. cf = centre of the ground floor (y = floor bottom).
-- Front (door) is the local -Z face. Returns the model.
function Kit.shell(parent: Instance, name: string, cf: CFrame, size: Vector3, opts: ShellOpts?): Model
	local o: ShellOpts = opts or {}
	local m = Kit.model(parent, name)
	local W, H, D = size.X, size.Y, size.Z
	local t = o.thick or 1
	local wc = o.wallColor or Kit.C.concrete
	local wm = o.wallMat or Kit.mat("Concrete")
	-- floor
	Kit.part(m, Vector3.new(W, 0.4, D), cf * CFrame.new(0, 0.2, 0), o.floorColor or Color3.fromRGB(90, 86, 80), o.floorMat or Kit.mat("Marble"))
	-- walls
	Kit.wall(m, cf * CFrame.new(0, 0, -D / 2 + t / 2), W, H, t, wc, wm, o.doorWidth or 8, o.doorHeight or 9)
	Kit.wall(m, cf * CFrame.new(0, 0, D / 2 - t / 2), W, H, t, wc, wm)
	Kit.wall(m, cf * CFrame.new(-W / 2 + t / 2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), D - 2 * t, H, t, wc, wm)
	Kit.wall(m, cf * CFrame.new(W / 2 - t / 2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), D - 2 * t, H, t, wc, wm)
	-- ceiling / roof
	if o.roof ~= false then
		Kit.part(m, Vector3.new(W, 0.6, D), cf * CFrame.new(0, H + 0.3, 0), o.ceilColor or Color3.fromRGB(220, 218, 212), Kit.mat("SmoothPlastic"))
	end
	-- ceiling lights (always on, interiors are lit day and night)
	local rows = o.lights or 2
	local lc = o.lightColor or Kit.C.warmLight
	for i = 1, rows do
		local x = -W / 2 + W * (i - 0.5) / rows
		for _, z in ipairs({ -D / 4, D / 4 }) do
			local lamp = Kit.deco(m, Vector3.new(4, 0.2, 1.2), cf * CFrame.new(x, H - 0.15, z), lc, Enum.Material.Neon)
			Kit.pointLight(lamp, math.max(W, D) / 2.2, 1.1, lc)
		end
	end
	return m
end

-- Glass panes on a facade: `cols` columns of windows on each of `floors` floors.
function Kit.windows(parent: Instance, faceCf: CFrame, width: number, floors: number, floorHeight: number, startY: number, color: Color3, cols: number, frame: Color3?)
	local paneW = width / cols * 0.7
	for f = 0, floors - 1 do
		local y = startY + f * floorHeight + floorHeight * 0.5
		-- one long glass band per floor + mullions keeps part counts low
		Kit.deco(parent, Vector3.new(width * 0.92, floorHeight * 0.55, 0.3), faceCf * CFrame.new(0, y, -0.1), color, Enum.Material.Glass, { Reflectance = 0.25, Transparency = 0.05 })
		if frame then
			for c = 0, cols do
				local x = -width * 0.46 + width * 0.92 * c / cols
				Kit.deco(parent, Vector3.new(0.5, floorHeight * 0.6, 0.45), faceCf * CFrame.new(x, y, -0.15), frame, Enum.Material.Metal)
			end
		end
	end
	local _ = paneW
end

-- A ProximityPrompt-carrying anchor (invisible). Tags are used by services to find it.
function Kit.anchor(parent: Instance, name: string, pos: Vector3, tag: string, attrs: { [string]: any }?): Part
	local p = Kit.part(parent, Vector3.new(2, 4, 2), CFrame.new(pos + Vector3.new(0, 2.6, 0)), Kit.C.black, Enum.Material.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Name = name,
	})
	if attrs then
		for k, v in pairs(attrs) do
			p:SetAttribute(k, v)
		end
	end
	Kit.tag(p, tag)
	return p
end

return Kit
