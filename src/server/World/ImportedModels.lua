-- Lets models you import in Roblox Studio replace the procedural buildings,
-- with no code changes. See README → "Using your own building models".
--
-- In Studio, make a Folder named ImportedModels in ServerStorage:
--   ImportedModels/Towers/<any Models>   city towers (each tower takes one, in turn)
--   ImportedModels/SailHotel             the Sail Hotel on the Palm
--   ImportedModels/GoldenFrame           the Golden Frame landmark
--   ImportedModels/FutureMuseum          the ring-shaped museum
--
-- Each import is scaled to the size of the building it replaces, stood on the
-- same spot (keeping its own facing), anchored, and stripped of every script:
-- Toolbox models often hide backdoor scripts.

local ServerStorage = game:GetService("ServerStorage")

local ImportedModels = {}

local LANDMARKS = { "SailHotel", "GoldenFrame", "FutureMuseum" }

local function sanitize(model: Model): number
	local removed = 0
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
			removed += 1
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	return removed
end

-- Replace `target` with a copy of `source`, fitted to the same footprint and height
function ImportedModels.replace(target: Model, source: Model): boolean
	local cf, size = target:GetBoundingBox()
	local clone = source:Clone()
	sanitize(clone) -- apply() already cleaned the source; this covers direct callers
	local _, isize = clone:GetBoundingBox()
	if isize.Y <= 0.01 or isize.X <= 0.01 or isize.Z <= 0.01 then
		clone:Destroy()
		return false
	end
	-- fit the height, but never spill far outside the original footprint
	local byHeight = size.Y / isize.Y
	local byWidth = math.max(size.X, size.Z) * 1.1 / math.max(isize.X, isize.Z)
	clone:ScaleTo(clone:GetScale() * math.min(byHeight, byWidth))
	local ccf, csize = clone:GetBoundingBox()
	local bottom = cf.Position - Vector3.new(0, size.Y / 2, 0)
	local cbottom = ccf.Position - Vector3.new(0, csize.Y / 2, 0)
	clone:PivotTo(clone:GetPivot() + (bottom - cbottom))
	clone.Name = target.Name
	clone:SetAttribute("ImportedFrom", source.Name)
	clone.ModelStreamingMode = target.ModelStreamingMode
	clone.Parent = target.Parent
	target:Destroy()
	return true
end

function ImportedModels.apply(world: Instance)
	local folder = ServerStorage:FindFirstChild("ImportedModels")
	if not folder then
		return 0
	end
	-- strip scripts from every import once, and say so
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("Model") and d.Parent and (d.Parent == folder or d.Parent.Parent == folder) then
			local removed = sanitize(d)
			if removed > 0 then
				warn(string.format("[ImportedModels] removed %d script(s) from %s", removed, d.Name))
			end
		end
	end
	local count = 0
	-- landmarks
	for _, name in ipairs(LANDMARKS) do
		local source = folder:FindFirstChild(name)
		local target = world:FindFirstChild(name, true)
		if source and source:IsA("Model") and target and target:IsA("Model") then
			if ImportedModels.replace(target, source) then
				count += 1
			end
		end
	end
	-- generic towers: only free-standing ones (towers inside a landmark carry its signs and doors)
	local towersFolder = folder:FindFirstChild("Towers")
	if towersFolder then
		local sources = {}
		for _, child in ipairs(towersFolder:GetChildren()) do
			if child:IsA("Model") then
				table.insert(sources, child)
			end
		end
		table.sort(sources, function(a, b)
			return a.Name < b.Name
		end)
		if #sources > 0 then
			local n = 0
			for _, area in ipairs({ "City", "Marina" }) do
				local areaFolder = world:FindFirstChild(area)
				if areaFolder then
					for _, tower in ipairs(areaFolder:GetChildren()) do
						if tower:IsA("Model") and tower.Name == "Tower" then
							n += 1
							if ImportedModels.replace(tower, sources[(n - 1) % #sources + 1]) then
								count += 1
							end
						end
					end
				end
			end
		end
	end
	print(string.format("[ImportedModels] %d building(s) replaced with imported models", count))
	return count
end

return ImportedModels
