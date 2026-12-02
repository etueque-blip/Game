-- Helpers for building models out of parts from code.

local CollectionService = game:GetService("CollectionService")

local ModelKit = {}

local DEFAULTS = {
	Anchored = true,
	CanCollide = true,
	CanTouch = false,
	TopSurface = Enum.SurfaceType.Smooth,
	BottomSurface = Enum.SurfaceType.Smooth,
	Material = Enum.Material.SmoothPlastic,
}

function ModelKit.model(name: string, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function ModelKit.folder(name: string, parent: Instance?): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Generic part constructor. props may contain any Part property plus:
--   shape = "Ball" | "Cylinder" | "Block" ; className = "WedgePart" | "CornerWedgePart"
function ModelKit.part(parent: Instance?, props)
	local className = props.className or "Part"
	local p = Instance.new(className)
	for k, v in pairs(DEFAULTS) do
		(p :: any)[k] = v
	end
	if props.shape and className == "Part" then
		(p :: Part).Shape = Enum.PartType[props.shape]
	end
	for k, v in pairs(props) do
		if k ~= "className" and k ~= "shape" and k ~= "parent" then
			(p :: any)[k] = v
		end
	end
	if props.Size and props.Size.Magnitude < 8 and props.CastShadow == nil then
		p.CastShadow = false
	end
	p.Parent = parent
	return p
end

function ModelKit.box(parent, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, extra)
	local props = { Size = size, CFrame = cf, Color = color, Material = material or Enum.Material.SmoothPlastic }
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return ModelKit.part(parent, props)
end

-- Horizontal cylinder (axis along the CFrame's X axis)
function ModelKit.cyl(parent, length: number, diameter: number, cf: CFrame, color: Color3, material: Enum.Material?, extra)
	local props = {
		shape = "Cylinder",
		Size = Vector3.new(length, diameter, diameter),
		CFrame = cf,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	}
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return ModelKit.part(parent, props)
end

-- Vertical cylinder centred at `center`
function ModelKit.vcyl(parent, height: number, diameter: number, center: CFrame, color: Color3, material: Enum.Material?, extra)
	return ModelKit.cyl(parent, height, diameter, center * CFrame.Angles(0, 0, math.pi / 2), color, material, extra)
end

function ModelKit.ball(parent, diameter: number, cf: CFrame, color: Color3, material: Enum.Material?, extra)
	local props = {
		shape = "Ball",
		Size = Vector3.new(diameter, diameter, diameter),
		CFrame = cf,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	}
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return ModelKit.part(parent, props)
end

function ModelKit.wedge(parent, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, extra)
	local props = {
		className = "WedgePart",
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	}
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return ModelKit.part(parent, props)
end

-- Text on a part face
function ModelKit.sign(part: BasePart, face: Enum.NormalId, text: string, opts)
	opts = opts or {}
	local gui = Instance.new("SurfaceGui")
	gui.Name = opts.name or "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = opts.pps or 20
	gui.LightInfluence = opts.lightInfluence or 0
	gui.Brightness = opts.brightness or 1.5
	gui.MaxDistance = opts.maxDistance or 600
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = opts.bg and 0 or 1
	label.BackgroundColor3 = opts.bg or Color3.new(0, 0, 0)
	label.TextColor3 = opts.color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = opts.stroke == false and 1 or 0.6
	label.Font = opts.font or Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = text
	label.RichText = true
	label.Parent = gui
	return gui, label
end

function ModelKit.billboard(adornee: Instance, text: string, opts)
	opts = opts or {}
	local gui = Instance.new("BillboardGui")
	gui.Name = opts.name or "Billboard"
	gui.Size = opts.size or UDim2.fromOffset(220, 60)
	gui.StudsOffset = opts.offset or Vector3.new(0, 6, 0)
	gui.AlwaysOnTop = opts.alwaysOnTop == true
	gui.MaxDistance = opts.maxDistance or 140
	gui.LightInfluence = 0
	gui.Adornee = adornee :: any
	gui.Parent = adornee
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = opts.color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Font = opts.font or Enum.Font.GothamBold
	label.TextScaled = true
	label.RichText = true
	label.Text = text
	label.Parent = gui
	return gui, label
end

function ModelKit.light(part: BasePart, color: Color3, range: number, brightness: number?)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness or 1
	l.Shadows = false
	l.Parent = part
	return l
end

-- Date palm: tapered, slightly curved trunk, drooping two-part fronds and
-- a coconut cluster.
function ModelKit.palm(parent, base: Vector3, height: number, rng: Random?)
	local r = rng or Random.new()
	local m = ModelKit.model("Palm", parent)
	local trunkColor = Color3.fromRGB(126, 96, 64)
	local lean = r:NextNumber(-0.12, 0.12)
	local yaw = r:NextNumber(0, math.pi * 2)
	local segments = 3
	local pos = base
	local dir = (CFrame.Angles(0, yaw, 0) * CFrame.Angles(lean, 0, 0)).UpVector
	for i = 1, segments do
		local len = height / segments
		local center = pos + dir * (len / 2)
		local d = 2.6 - i * 0.35
		ModelKit.part(m, {
			shape = "Cylinder",
			Size = Vector3.new(len + 0.3, d, d),
			CFrame = CFrame.lookAt(center, center + dir) * CFrame.Angles(0, math.pi / 2, 0),
			Color = trunkColor:Lerp(Color3.fromRGB(150, 118, 80), i / segments),
			Material = Enum.Material.Wood,
			CanCollide = i == 1,
			CanQuery = i == 1,
		})
		pos += dir * len
		dir = (dir + CFrame.Angles(0, yaw, 0).LookVector * lean * 0.4).Unit
	end
	local top = pos
	local leafA = Color3.fromRGB(58, 132, 58)
	local leafB = Color3.fromRGB(86, 160, 70)
	for i = 1, 8 do
		local angle = (i / 8) * math.pi * 2 + r:NextNumber(-0.25, 0.25)
		local frondYaw = CFrame.new(top) * CFrame.Angles(0, angle, 0)
		local inner = frondYaw * CFrame.Angles(math.rad(18), 0, 0) * CFrame.new(0, 0, -3.5)
		ModelKit.box(m, Vector3.new(2.6, 0.25, 7), inner, leafA, Enum.Material.Grass, { CanCollide = false, CanQuery = false })
		local outer = frondYaw * CFrame.new(0, 1.1, -6.6) * CFrame.Angles(math.rad(-28), 0, 0) * CFrame.new(0, 0, -3)
		ModelKit.box(m, Vector3.new(2, 0.2, 6), outer, leafB, Enum.Material.Grass, { CanCollide = false, CanQuery = false })
	end
	for i = 1, 3 do
		local a = i * 2.1
		ModelKit.ball(m, 1, CFrame.new(top + Vector3.new(math.cos(a) * 0.8, -0.8, math.sin(a) * 0.8)), Color3.fromRGB(90, 66, 34), Enum.Material.Wood, {
			CanCollide = false,
			CanQuery = false,
		})
	end
	ModelKit.ball(m, 2.2, CFrame.new(top), Color3.fromRGB(96, 74, 44), Enum.Material.Wood, { CanCollide = false, CanQuery = false })
	return m
end

-- Street lamp (lights are switched on at night by the client); returns the head
function ModelKit.lamp(parent, base: Vector3, height: number, facing: Vector3?)
	local m = ModelKit.model("Lamp", parent)
	local poleColor = Color3.fromRGB(52, 52, 58)
	ModelKit.vcyl(m, 1, 1.6, CFrame.new(base + Vector3.new(0, 0.5, 0)), poleColor, Enum.Material.Metal)
	ModelKit.vcyl(m, height, 0.7, CFrame.new(base + Vector3.new(0, height / 2, 0)), poleColor, Enum.Material.Metal)
	local dir = facing or Vector3.new(1, 0, 0)
	local headPos = base + Vector3.new(0, height, 0) + dir * 3.2
	local armCenter = base + Vector3.new(0, height, 0) + dir * 1.6
	ModelKit.box(m, Vector3.new(0.5, 0.5, 3.4), CFrame.lookAt(armCenter, armCenter + dir), poleColor, Enum.Material.Metal, { CanCollide = false })
	ModelKit.box(m, Vector3.new(2.6, 0.5, 1.6), CFrame.lookAt(headPos, headPos + dir), poleColor, Enum.Material.Metal, { CanCollide = false })
	local head = ModelKit.box(m, Vector3.new(2.2, 0.2, 1.2), CFrame.lookAt(headPos - Vector3.new(0, 0.32, 0), headPos - Vector3.new(0, 0.32, 0) + dir), Color3.fromRGB(255, 236, 196), Enum.Material.SmoothPlastic, {
		CanCollide = false,
		CanQuery = false,
	})
	head.Name = "LampHead"
	local light = ModelKit.light(head, Color3.fromRGB(255, 214, 160), 46, 1.4)
	light.Enabled = false
	CollectionService:AddTag(head, "StreetLight")
	return head
end

-- Trimmed hedge
function ModelKit.hedge(parent, cf: CFrame, size: Vector3)
	return ModelKit.box(parent, size, cf * CFrame.new(0, size.Y / 2, 0), Color3.fromRGB(54, 110, 52), Enum.Material.Grass, {})
end

-- Raised flower bed with colourful blooms
function ModelKit.flowerBed(parent, cf: CFrame, w: number, d: number, rng: Random?)
	local r = rng or Random.new()
	local m = ModelKit.model("FlowerBed", parent)
	ModelKit.box(m, Vector3.new(w, 1, d), cf * CFrame.new(0, 0.5, 0), Color3.fromRGB(225, 215, 195), Enum.Material.Limestone)
	ModelKit.box(m, Vector3.new(w - 0.8, 0.3, d - 0.8), cf * CFrame.new(0, 1.05, 0), Color3.fromRGB(70, 52, 36), Enum.Material.Ground, { CanCollide = false })
	local colors = { Color3.fromRGB(230, 60, 110), Color3.fromRGB(255, 200, 60), Color3.fromRGB(250, 250, 250), Color3.fromRGB(170, 70, 220) }
	local n = math.clamp(math.floor(w * d / 6), 3, 12)
	for _ = 1, n do
		local x = r:NextNumber(-w / 2 + 0.8, w / 2 - 0.8)
		local z = r:NextNumber(-d / 2 + 0.8, d / 2 - 0.8)
		ModelKit.ball(m, r:NextNumber(0.8, 1.3), cf * CFrame.new(x, 1.5, z), colors[r:NextInteger(1, #colors)], Enum.Material.SmoothPlastic, {
			CanCollide = false,
			CanQuery = false,
		})
	end
	return m
end

function ModelKit.bench(parent, cf: CFrame)
	local m = ModelKit.model("Bench", parent)
	local wood = Color3.fromRGB(150, 105, 65)
	local metal = Color3.fromRGB(45, 45, 50)
	ModelKit.box(m, Vector3.new(6, 0.3, 1.8), cf * CFrame.new(0, 1.8, 0), wood, Enum.Material.WoodPlanks)
	ModelKit.box(m, Vector3.new(6, 1.4, 0.3), cf * CFrame.new(0, 2.7, 0.8), wood, Enum.Material.WoodPlanks, { CanCollide = false })
	for _, x in ipairs({ -2.6, 2.6 }) do
		ModelKit.box(m, Vector3.new(0.3, 1.8, 1.8), cf * CFrame.new(x, 0.9, 0), metal, Enum.Material.Metal)
	end
	return m
end

-- Welds every BasePart in `model` to `root` (for unanchored assemblies)
function ModelKit.weldAll(model: Instance, root: BasePart)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= root then
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = d
			w.Parent = d
		end
	end
end

function ModelKit.prompt(parent: Instance, action: string, object: string, opts)
	opts = opts or {}
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = opts.hold or 0
	p.MaxActivationDistance = opts.distance or 14
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = opts.key or Enum.KeyCode.E
	p.Style = Enum.ProximityPromptStyle.Default
	if opts.attributes then
		for k, v in pairs(opts.attributes) do
			p:SetAttribute(k, v)
		end
	end
	p.Parent = parent
	return p
end

return ModelKit
