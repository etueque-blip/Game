-- Helpers for building models out of parts from code.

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

-- Simple date palm
function ModelKit.palm(parent, base: Vector3, height: number, rng: Random?)
	local r = rng or Random.new()
	local m = ModelKit.model("Palm", parent)
	local trunkColor = Color3.fromRGB(120, 90, 60)
	local lean = CFrame.Angles(r:NextNumber(-0.08, 0.08), 0, r:NextNumber(-0.08, 0.08))
	local trunkCF = CFrame.new(base) * lean * CFrame.new(0, height / 2, 0)
	ModelKit.vcyl(m, height, 2.2, trunkCF, trunkColor, Enum.Material.Wood, { CanCollide = true })
	local top = (trunkCF * CFrame.new(0, height / 2, 0)).Position
	local leafColor = Color3.fromRGB(60, 140, 60)
	for i = 1, 7 do
		local angle = (i / 7) * math.pi * 2 + r:NextNumber(-0.2, 0.2)
		local cf = CFrame.new(top)
			* CFrame.Angles(0, angle, 0)
			* CFrame.Angles(math.rad(-25), 0, 0)
			* CFrame.new(0, 0, -6)
		ModelKit.box(m, Vector3.new(2.4, 0.4, 12), cf, leafColor, Enum.Material.Grass, { CanCollide = false })
	end
	ModelKit.ball(m, 2.6, CFrame.new(top), Color3.fromRGB(90, 70, 40), Enum.Material.Wood, { CanCollide = false })
	return m
end

-- Street lamp; returns the lamp head part
function ModelKit.lamp(parent, base: Vector3, height: number, facing: Vector3?)
	local m = ModelKit.model("Lamp", parent)
	local poleColor = Color3.fromRGB(60, 60, 65)
	ModelKit.vcyl(m, height, 0.8, CFrame.new(base + Vector3.new(0, height / 2, 0)), poleColor, Enum.Material.Metal)
	local dir = facing or Vector3.new(1, 0, 0)
	local headPos = base + Vector3.new(0, height, 0) + dir * 3
	local armCenter = base + Vector3.new(0, height, 0) + dir * 1.5
	ModelKit.box(m, Vector3.new(0.6, 0.6, 3), CFrame.lookAt(armCenter, armCenter + dir), poleColor, Enum.Material.Metal, { CanCollide = false })
	local head = ModelKit.box(m, Vector3.new(2.2, 0.6, 2.2), CFrame.new(headPos), Color3.fromRGB(255, 236, 190), Enum.Material.Neon, { CanCollide = false })
	head.Name = "LampHead"
	ModelKit.light(head, Color3.fromRGB(255, 220, 170), 40, 1.2)
	return head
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
