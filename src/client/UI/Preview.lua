-- Rotating 3D previews of real game models inside UI cards (dealership,
-- property shop). Cameras orbit instead of moving the models, so previews
-- are cheap even on phones.

local RunService = game:GetService("RunService")

local Preview = {}

local entries = {}

function Preview.attach(parent: Instance, build: () -> Model, size: UDim2, position: UDim2?)
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Preview"
	vp.Size = size
	vp.Position = position or UDim2.new()
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(140, 132, 120)
	vp.LightColor = Color3.fromRGB(255, 244, 226)
	vp.LightDirection = Vector3.new(-1, -1.2, -0.6)
	vp.Parent = parent
	local ok, model = pcall(build)
	if not ok or not model then
		return vp
	end
	model.Parent = vp
	local cf, extents = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 38
	camera.Parent = vp
	vp.CurrentCamera = camera
	local entry = {
		vp = vp,
		camera = camera,
		center = cf.Position,
		radius = math.max(extents.X, extents.Y, extents.Z) * 1.35,
		angle = math.random() * math.pi * 2,
	}
	entries[vp] = entry
	vp.AncestryChanged:Connect(function()
		if not vp:IsDescendantOf(game) then
			entries[vp] = nil
		end
	end)
	Preview.update(entry, 0)
	return vp
end

function Preview.update(entry, dt: number)
	entry.angle += dt * 0.45
	local r = entry.radius
	local eye = entry.center + Vector3.new(math.cos(entry.angle) * r, r * 0.38, math.sin(entry.angle) * r)
	entry.camera.CFrame = CFrame.lookAt(eye, entry.center)
end

RunService.RenderStepped:Connect(function(dt)
	for vp, entry in pairs(entries) do
		if vp.Parent and vp.Visible then
			Preview.update(entry, dt)
		end
	end
end)

return Preview
