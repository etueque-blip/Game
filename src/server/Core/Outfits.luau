--!strict
-- Part-built outfits & accessories (no external assets needed).
-- Used for rank outfits on players and for NPC uniforms.
local Outfits = {}

export type Outfit = {
	name: string,
	torso: Color3,
	arms: Color3,
	legs: Color3,
	shoes: Color3?,
	hat: string?, -- "fedora" | "flatcap" | "beanie" | "police" | "hardhat" | "chef"
	hatColor: Color3?,
	bandColor: Color3?,
	tie: Color3?,
	chain: boolean?,
	glasses: boolean?,
	aura: boolean?,
	badge: boolean?,
	vest: Color3?,
}

-- Rank outfit tiers (index = Ranks[i].outfit)
Outfits.Tiers = {
	{ name = "Street Hoodie", torso = Color3.fromRGB(120, 122, 128), arms = Color3.fromRGB(120, 122, 128), legs = Color3.fromRGB(58, 70, 98), shoes = Color3.fromRGB(230, 230, 230) },
	{ name = "Leather Jacket", torso = Color3.fromRGB(38, 32, 30), arms = Color3.fromRGB(38, 32, 30), legs = Color3.fromRGB(45, 52, 75), hat = "beanie", hatColor = Color3.fromRGB(110, 25, 30) },
	{ name = "Soldier Black", torso = Color3.fromRGB(26, 26, 30), arms = Color3.fromRGB(26, 26, 30), legs = Color3.fromRGB(72, 72, 78), hat = "flatcap", hatColor = Color3.fromRGB(70, 60, 50) },
	{ name = "Charcoal Suit", torso = Color3.fromRGB(58, 58, 68), arms = Color3.fromRGB(58, 58, 68), legs = Color3.fromRGB(58, 58, 68), hat = "fedora", hatColor = Color3.fromRGB(30, 30, 32), bandColor = Color3.fromRGB(90, 20, 20), tie = Color3.fromRGB(120, 20, 30), glasses = true },
	{ name = "Black Tie", torso = Color3.fromRGB(16, 16, 18), arms = Color3.fromRGB(16, 16, 18), legs = Color3.fromRGB(16, 16, 18), hat = "fedora", hatColor = Color3.fromRGB(14, 14, 16), bandColor = Color3.fromRGB(212, 175, 55), tie = Color3.fromRGB(212, 175, 55), chain = true, glasses = true },
	{ name = "Don's White Suit", torso = Color3.fromRGB(236, 230, 218), arms = Color3.fromRGB(236, 230, 218), legs = Color3.fromRGB(236, 230, 218), shoes = Color3.fromRGB(40, 25, 20), hat = "fedora", hatColor = Color3.fromRGB(240, 236, 226), bandColor = Color3.fromRGB(20, 20, 20), tie = Color3.fromRGB(20, 20, 22), chain = true, glasses = true },
} :: { Outfit }

local function weldTo(part: BasePart, target: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = target
	w.Part1 = part
	w.Parent = part
end

local function piece(folder: Instance, target: BasePart, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.Anchored = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	weldTo(p, target)
	return p
end

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- cylinder axis X -> Y

function Outfits.hat(folder: Instance, head: BasePart, kind: string, color: Color3, band: Color3?)
	local s = head.Size
	local top = head.CFrame * CFrame.new(0, s.Y / 2, 0)
	if kind == "fedora" then
		piece(folder, head, Vector3.new(0.12, s.X * 1.9, s.X * 1.9), top * CFrame.new(0, 0.02, 0) * VERTICAL, color, Enum.Material.Fabric, Enum.PartType.Cylinder)
		piece(folder, head, Vector3.new(s.Y * 0.62, s.X * 1.08, s.X * 1.08), top * CFrame.new(0, s.Y * 0.31, 0) * VERTICAL, color, Enum.Material.Fabric, Enum.PartType.Cylinder)
		piece(folder, head, Vector3.new(0.16, s.X * 1.12, s.X * 1.12), top * CFrame.new(0, 0.12, 0) * VERTICAL, band or Color3.new(0, 0, 0), Enum.Material.Fabric, Enum.PartType.Cylinder)
	elseif kind == "flatcap" then
		piece(folder, head, Vector3.new(s.X * 1.12, s.Y * 0.32, s.Z * 1.2), top * CFrame.new(0, 0.05, 0.05), color, Enum.Material.Fabric)
		piece(folder, head, Vector3.new(s.X * 0.9, 0.1, 0.5), top * CFrame.new(0, -0.05, -s.Z * 0.65), color, Enum.Material.Fabric)
	elseif kind == "beanie" then
		piece(folder, head, Vector3.new(s.X * 1.12, s.Y * 0.7, s.Z * 1.12), top * CFrame.new(0, -0.02, 0), color, Enum.Material.Fabric, Enum.PartType.Ball)
	elseif kind == "police" then
		piece(folder, head, Vector3.new(s.Y * 0.45, s.X * 1.15, s.X * 1.15), top * CFrame.new(0, s.Y * 0.15, 0) * VERTICAL, color, Enum.Material.Fabric, Enum.PartType.Cylinder)
		piece(folder, head, Vector3.new(s.X * 0.9, 0.08, 0.5), top * CFrame.new(0, -0.02, -s.Z * 0.6), Color3.new(0.05, 0.05, 0.05), Enum.Material.SmoothPlastic)
		piece(folder, head, Vector3.new(0.3, 0.3, 0.05), top * CFrame.new(0, s.Y * 0.18, -s.Z * 0.58), Color3.fromRGB(212, 175, 55), Enum.Material.Metal)
	elseif kind == "hardhat" then
		piece(folder, head, Vector3.new(s.X * 1.2, s.Y * 0.55, s.Z * 1.25), top * CFrame.new(0, 0.05, 0), color, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
end

function Outfits.apply(character: Model, outfit: Outfit, folderName: string?)
	local name = folderName or "RankOutfit"
	local old = character:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local oldAura = rootPart and rootPart:FindFirstChild("AuraAttachment")
	if oldAura then
		oldAura:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = character

	local head = character:FindFirstChild("Head") :: BasePart?
	local skin = if head then head.Color else Color3.fromRGB(230, 190, 160)
	for _, c in ipairs(character:GetChildren()) do
		if c:IsA("Shirt") or c:IsA("Pants") or c:IsA("ShirtGraphic") or c:IsA("BodyColors") then
			c:Destroy()
		end
	end
	for _, part in ipairs(character:GetChildren()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Name ~= "Head" then
			local n = part.Name
			if n:find("Torso") then
				part.Color = outfit.torso
			elseif n:find("Hand") then
				part.Color = skin
			elseif n:find("Arm") then
				part.Color = outfit.arms
			elseif n:find("Foot") then
				part.Color = outfit.shoes or Color3.fromRGB(25, 22, 20)
			elseif n:find("Leg") then
				part.Color = outfit.legs
			end
		end
	end

	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	if head and outfit.hat then
		-- remove hat accessories so they do not clip through ours
		for _, acc in ipairs(character:GetChildren()) do
			if acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hat then
				acc:Destroy()
			end
		end
		Outfits.hat(folder, head, outfit.hat, outfit.hatColor or Color3.new(0.1, 0.1, 0.1), outfit.bandColor)
	end
	if head and outfit.glasses then
		local s = head.Size
		piece(folder, head, Vector3.new(s.X * 0.82, s.Y * 0.18, 0.08), head.CFrame * CFrame.new(0, s.Y * 0.1, -s.Z / 2 - 0.04), Color3.fromRGB(10, 10, 12), Enum.Material.Glass)
	end
	if torso then
		local ts = torso.Size
		local front = torso.CFrame * CFrame.new(0, 0, -ts.Z / 2 - 0.03)
		if outfit.tie then
			piece(folder, torso, Vector3.new(ts.X * 0.3, ts.Y * 0.6, 0.06), front * CFrame.new(0, ts.Y * 0.18, 0), Color3.fromRGB(240, 240, 240), Enum.Material.Fabric)
			piece(folder, torso, Vector3.new(ts.X * 0.12, ts.Y * 0.55, 0.08), front * CFrame.new(0, ts.Y * 0.16, -0.02), outfit.tie, Enum.Material.Fabric)
		end
		if outfit.vest then
			piece(folder, torso, Vector3.new(ts.X * 1.04, ts.Y * 0.95, ts.Z * 1.1), torso.CFrame, outfit.vest, Enum.Material.Fabric)
		end
		if outfit.badge then
			piece(folder, torso, Vector3.new(0.35, 0.4, 0.06), front * CFrame.new(ts.X * 0.25, ts.Y * 0.2, -0.03), Color3.fromRGB(212, 175, 55), Enum.Material.Metal)
		end
		if outfit.chain then
			for i = -3, 3 do
				local a = i / 3
				piece(folder, torso, Vector3.new(0.14, 0.14, 0.14), front * CFrame.new(a * ts.X * 0.28, ts.Y * 0.42 - (1 - a * a) * ts.Y * 0.28, -0.05), Color3.fromRGB(230, 190, 60), Enum.Material.Metal, Enum.PartType.Ball)
			end
		end
	end
	if outfit.aura then
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then
			local emitter = Instance.new("ParticleEmitter")
			emitter.Name = "GodfatherAura"
			emitter.Rate = 6
			emitter.Lifetime = NumberRange.new(1.2, 2)
			emitter.Speed = NumberRange.new(0.5, 1.5)
			emitter.SpreadAngle = Vector2.new(180, 180)
			emitter.Size = NumberSequence.new(0.25, 0)
			emitter.LightEmission = 1
			emitter.Color = ColorSequence.new(Color3.fromRGB(255, 215, 90))
			emitter.Transparency = NumberSequence.new(0.2, 1)
			local holder = Instance.new("Attachment")
			holder.Name = "AuraAttachment"
			holder.Parent = root
			emitter.Parent = holder
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 215, 90)
			light.Range = 8
			light.Brightness = 0.6
			light.Parent = holder
		end
	end
	return folder
end

return Outfits
