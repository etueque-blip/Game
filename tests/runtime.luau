--!nocheck
-- Mock Roblox runtime for running the game's Luau code headlessly with Lune.
-- It loads the Rojo source tree into a Lune DataModel (real property
-- validation from Lune's reflection database) and patches in the engine
-- behaviour the game relies on: signals, services, DataStores, physics
-- helpers, terrain fills, remotes, etc.
--
-- Usage (from the repo root):  lune run tests/server_test

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local Vector2 = roblox.Vector2
local CFrame = roblox.CFrame

local Runtime = {}
Runtime.warnings = {}
Runtime.errors = {}
Runtime.clientEvents = {} -- remote name -> list of args fired to clients
Runtime.invokeHandlers = {} -- RemoteFunction name -> server handler

-- Signals -----------------------------------------------------------------------------
local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ handlers = {} }, Signal)
end
function Signal:Connect(fn)
	local entry = { fn = fn, connected = true }
	table.insert(self.handlers, entry)
	return {
		Connected = true,
		Disconnect = function()
			entry.connected = false
		end,
	}
end
function Signal:Once(fn)
	local conn
	conn = self:Connect(function(...)
		conn.Disconnect()
		fn(...)
	end)
	return conn
end
function Signal:Fire(...)
	for _, e in ipairs(table.clone(self.handlers)) do
		if e.connected then
			local args = table.pack(...)
			task.spawn(function()
				local ok, err = pcall(e.fn, table.unpack(args, 1, args.n))
				if not ok then
					table.insert(Runtime.errors, tostring(err))
					print("[signal handler error] " .. tostring(err))
				end
			end)
		end
	end
end
function Signal:Wait()
	local thread = coroutine.running()
	self:Once(function(...)
		task.spawn(thread, ...)
	end)
	return coroutine.yield()
end
Runtime.Signal = Signal

-- per-instance storage for patched properties. Lune may hand out different
-- userdata wrappers for the same Instance, so state is keyed by a stable id
-- stored as an attribute on the instance itself.
local store = {}
local nextMockId = 0
local function slot(inst)
	local id = inst:GetAttribute("__mockId")
	if not id then
		nextMockId += 1
		id = nextMockId
		inst:SetAttribute("__mockId", id)
	end
	local s = store[id]
	if not s then
		s = {}
		store[id] = s
	end
	return s
end

local function event(className, name)
	roblox.implementProperty(className, name, function(self)
		local s = slot(self)
		s["@" .. name] = s["@" .. name] or Signal.new()
		return s["@" .. name]
	end)
end
Runtime.signalOf = function(inst, name)
	local s = slot(inst)
	s["@" .. name] = s["@" .. name] or Signal.new()
	return s["@" .. name]
end

local function prop(className, name, default, onSet)
	roblox.implementProperty(className, name, function(self)
		local s = slot(self)
		if s[name] == nil then
			if type(default) == "function" then
				return default(self)
			end
			return default
		end
		return s[name]
	end, function(self, value)
		slot(self)[name] = value
		if onSet then
			onSet(self, value)
		end
	end)
end

-- Events used by the game
for _, e in ipairs({ "Changed", "DescendantAdded", "AncestryChanged", "ChildAdded" }) do
	event("Instance", e)
end
for _, e in ipairs({ "PlayerAdded", "PlayerRemoving" }) do
	event("Players", e)
end
event("Player", "CharacterAdded")
event("ProximityPrompt", "Triggered")
event("ProximityPromptService", "PromptTriggered")
event("RemoteEvent", "OnServerEvent")
event("RemoteEvent", "OnClientEvent")
event("Humanoid", "Seated")
event("Humanoid", "Died")
event("RunService", "Heartbeat")
event("RunService", "RenderStepped")
event("RunService", "Stepped")
for _, e in ipairs({ "Activated", "MouseEnter", "MouseLeave", "MouseButton1Click" }) do
	event("GuiButton", e)
end
event("Instance", "Destroying")
event("TextBox", "FocusLost")
event("MarketplaceService", "PromptGamePassPurchaseFinished")
event("UserInputService", "InputBegan")
event("UserInputService", "InputEnded")

-- Property defaults the reflection database lacks
prop("BasePart", "AssemblyMass", function(self)
	local s = self.Size
	return math.max(1, s.X * s.Y * s.Z * 0.7)
end)
prop("BasePart", "AssemblyLinearVelocity", Vector3.zero)
prop("Humanoid", "Health", 100)
prop("Humanoid", "MaxHealth", 100)
prop("Humanoid", "WalkSpeed", 16)
prop("Humanoid", "SeatPart", nil)
prop("Humanoid", "Sit", false)
prop("Humanoid", "DisplayDistanceType", roblox.Enum.HumanoidDisplayDistanceType.Viewer)
prop("Humanoid", "BreakJointsOnDeath", true)
prop("Camera", "ViewportSize", Vector2.new(1280, 720))
prop("Camera", "CFrame", CFrame.new(0, 50, 0))
prop("Lighting", "ClockTime", 14)
prop("DataModel", "JobId", "test-job")
prop("Player", "Character", nil)
prop("Workspace", "CurrentCamera", nil)
prop("RemoteFunction", "OnServerInvoke", nil)
prop("RemoteFunction", "OnClientInvoke", nil)
prop("TextChatService", "OnIncomingMessage", nil)
prop("TextChatService", "ChatVersion", roblox.Enum.ChatVersion.TextChatService)
prop("ScrollingFrame", "AbsoluteCanvasSize", Vector2.new(0, 0))
prop("GuiObject", "AbsoluteSize", Vector2.new(100, 100))
prop("GuiObject", "AbsolutePosition", Vector2.new(0, 0))
prop("Terrain", "WaterColor", roblox.Color3.new(0, 0, 1))
prop("Terrain", "WaterTransparency", 0.5)
prop("Terrain", "WaterReflectance", 0.5)
prop("Terrain", "WaterWaveSize", 0.1)
prop("Terrain", "WaterWaveSpeed", 5)
prop("Seat", "Occupant", nil)
prop("VehicleSeat", "Occupant", nil)

-- Methods ---------------------------------------------------------------------------------
local function method(className, name, fn)
	roblox.implementMethod(className, name, fn)
end

method("Instance", "WaitForChild", function(self, name, timeout)
	local child = self:FindFirstChild(name)
	local waited = 0
	while not child and waited < (timeout or 5) do
		task.wait(0.05)
		waited += 0.05
		child = self:FindFirstChild(name)
	end
	if not child and not timeout then
		error("WaitForChild timed out: " .. self:GetFullName() .. "." .. name)
	end
	return child
end)
method("Instance", "GetPropertyChangedSignal", function(self, name)
	return Runtime.signalOf(self, "prop:" .. name)
end)
method("Instance", "GetAttributeChangedSignal", function(self, name)
	return Runtime.signalOf(self, "attr:" .. name)
end)

local function pivotOf(model)
	if model.PrimaryPart then
		return model.PrimaryPart.CFrame
	end
	local s = slot(model)
	if s.pivot then
		return s.pivot
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			return d.CFrame
		end
	end
	return CFrame.new()
end
method("Model", "GetPivot", pivotOf)
method("Model", "GetBoundingBox", function(self)
	local minV, maxV = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, d in ipairs(self:GetDescendants()) do
		if d:IsA("BasePart") then
			local p, h = d.CFrame.Position, d.Size / 2
			minV = minV:Min(p - h)
			maxV = maxV:Max(p + h)
		end
	end
	if minV.X == math.huge then
		return CFrame.new(), Vector3.zero
	end
	return CFrame.new((minV + maxV) / 2), maxV - minV
end)
method("Model", "PivotTo", function(self, target)
	local current = pivotOf(self)
	local delta = target * current:Inverse()
	for _, d in ipairs(self:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CFrame = delta * d.CFrame
			d.Position = d.CFrame.Position
		end
	end
	slot(self).pivot = target
end)
method("Model", "GetScale", function(self)
	return slot(self).scale or 1
end)
method("Model", "ScaleTo", function(self, scale)
	local s = slot(self)
	local factor = scale / (s.scale or 1)
	local pivot = pivotOf(self).Position
	for _, d in ipairs(self:GetDescendants()) do
		if d:IsA("BasePart") then
			local p = pivot + (d.CFrame.Position - pivot) * factor
			d.Size = d.Size * factor
			d.CFrame = d.CFrame - d.CFrame.Position + p
			d.Position = p
		end
	end
	s.scale = scale
end)
method("BasePart", "SetNetworkOwner", function() end)
method("BasePart", "GetMass", function(self)
	return self.AssemblyMass
end)
method("Seat", "Sit", function(self, humanoid)
	self.Occupant = humanoid
	humanoid.SeatPart = self
	Runtime.signalOf(self, "prop:Occupant"):Fire()
	humanoid.Seated:Fire(true, self)
end)
method("VehicleSeat", "Sit", function(self, humanoid)
	self.Occupant = humanoid
	humanoid.SeatPart = self
	Runtime.signalOf(self, "prop:Occupant"):Fire()
	humanoid.Seated:Fire(true, self)
end)
method("Humanoid", "MoveTo", function() end)
method("Player", "Kick", function(self, msg)
	print("[KICK] " .. self.Name .. ": " .. tostring(msg))
	table.insert(Runtime.errors, "kicked: " .. tostring(msg))
end)
method("RemoteEvent", "FireClient", function(self, player, ...)
	Runtime.clientEvents[self.Name] = Runtime.clientEvents[self.Name] or {}
	table.insert(Runtime.clientEvents[self.Name], table.pack(...))
	if Runtime.clientBridge then
		Runtime.clientBridge(self.Name, ...)
	end
end)
method("RemoteEvent", "FireAllClients", function(self, ...)
	Runtime.clientEvents[self.Name] = Runtime.clientEvents[self.Name] or {}
	table.insert(Runtime.clientEvents[self.Name], table.pack(...))
	if Runtime.clientBridge then
		Runtime.clientBridge(self.Name, ...)
	end
end)
method("RemoteEvent", "FireServer", function(self, ...)
	Runtime.signalOf(self, "OnServerEvent"):Fire(Runtime.localPlayer, ...)
end)
method("RemoteFunction", "InvokeServer", function(self, ...)
	local handler = Runtime.invokeHandlers[self.Name]
	return handler(Runtime.localPlayer, ...)
end)
method("ParticleEmitter", "Emit", function() end)
method("Sound", "Play", function() end)
method("Sound", "Stop", function() end)
method("DataModel", "BindToClose", function(self, fn)
	Runtime.closeHandlers = Runtime.closeHandlers or {}
	table.insert(Runtime.closeHandlers, fn)
end)

-- Services -----------------------------------------------------------------------------------
local game = Instance.new("DataModel")
Runtime.game = game
local workspace = game:GetService("Workspace")
Runtime.workspace = workspace
game.JobId = "test-job"
pcall(function()
	local uis = game:GetService("UserInputService")
	uis.TouchEnabled = false
	uis.KeyboardEnabled = true
	uis.GamepadEnabled = false
end)
game:GetService("Lighting").ClockTime = 14
local camera = Instance.new("Camera")
camera.Parent = workspace
camera.ViewportSize = Vector2.new(1280, 720)
camera.CFrame = CFrame.new(0, 50, 0)
workspace.CurrentCamera = camera
pcall(function()
	game:GetService("TextChatService").ChatVersion = roblox.Enum.ChatVersion.TextChatService
end)
local terrain = Instance.new("Terrain")
terrain.Parent = workspace
Runtime.terrainFills = 0
Runtime.terrainLog = {}
for _, m in ipairs({ "FillBlock", "FillBall", "FillCylinder", "FillWedge" }) do
	method("Terrain", m, function(self, ...)
		Runtime.terrainFills += 1
		table.insert(Runtime.terrainLog, { kind = m, args = table.pack(...) })
	end)
end
method("Terrain", "SetMaterialColor", function() end)
local serverStart = os.clock()
method("Workspace", "GetServerTimeNow", function()
	return os.time() + (os.clock() - serverStart) % 1
end)
method("Workspace", "Raycast", function(self, origin, direction, params)
	-- flat ground at y = 4 everywhere on land (x > -900), water elsewhere
	local target = origin + direction
	if direction.Y < 0 and origin.Y >= 4 and target.Y <= 4 then
		local pos = Vector3.new(origin.X, 4, origin.Z)
		return {
			Position = pos,
			Normal = Vector3.yAxis,
			Material = origin.X > -900 and roblox.Enum.Material.Sand or roblox.Enum.Material.Water,
			Instance = terrain,
			Distance = origin.Y - 4,
		}
	end
	return nil
end)

local Players = game:GetService("Players")
method("Players", "GetPlayers", function(self)
	local list = {}
	for _, c in ipairs(self:GetChildren()) do
		if c:IsA("Player") then
			table.insert(list, c)
		end
	end
	return list
end)
method("Players", "GetPlayerByUserId", function(self, userId)
	for _, c in ipairs(self:GetChildren()) do
		if c:IsA("Player") and c.UserId == userId then
			return c
		end
	end
	return nil
end)
method("Players", "GetPlayerFromCharacter", function(self, character)
	for _, c in ipairs(self:GetChildren()) do
		if c:IsA("Player") and c.Character == character then
			return c
		end
	end
	return nil
end)
method("Players", "GetNameFromUserIdAsync", function(_, id)
	return "Player" .. id
end)
local function makeCharacter(name)
	local m = Instance.new("Model")
	m.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.CFrame = CFrame.new(0, 10, 0)
	root.Position = Vector3.new(0, 10, 0)
	root.Parent = m
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1, 1, 1)
	head.CFrame = CFrame.new(0, 12, 0)
	head.Position = Vector3.new(0, 12, 0)
	head.Parent = m
	local h = Instance.new("Humanoid")
	h.Health = 100
	h.MaxHealth = 100
	h.WalkSpeed = 16
	h.Sit = false
	h.Parent = m
	m.PrimaryPart = root
	return m
end
Runtime.makeCharacter = makeCharacter
method("Players", "CreateHumanoidModelFromDescription", function(_, desc, rig)
	return makeCharacter("NPC")
end)

local RunService = game:GetService("RunService")
Runtime.isServer = true
method("RunService", "IsServer", function()
	return Runtime.isServer
end)
method("RunService", "IsClient", function()
	return not Runtime.isServer
end)
method("RunService", "IsStudio", function()
	return true
end)

local physicsGroups = {}
method("PhysicsService", "RegisterCollisionGroup", function(_, name)
	physicsGroups[name] = true
end)
method("PhysicsService", "CollisionGroupSetCollidable", function(_, a, b, v)
	assert(physicsGroups[a] or a == "Default", "unknown collision group " .. a)
	assert(physicsGroups[b] or b == "Default", "unknown collision group " .. b)
end)

local tags = {}
method("CollectionService", "GetInstanceAddedSignal", function(_, tag)
	return Signal.new()
end)
method("CollectionService", "AddTag", function(_, inst, tag)
	tags[tag] = tags[tag] or setmetatable({}, { __mode = "k" })
	tags[tag][inst] = true
end)
method("CollectionService", "GetTagged", function(_, tag)
	local list = {}
	for inst in pairs(tags[tag] or {}) do
		if inst.Parent then
			table.insert(list, inst)
		end
	end
	return list
end)
method("TextService", "FilterStringAsync", function(_, text, userId)
	return {
		GetNonChatStringForBroadcastAsync = function()
			return text
		end,
	}
end)
method("MessagingService", "PublishAsync", function() end)
method("MessagingService", "SubscribeAsync", function()
	return { Disconnect = function() end }
end)
local guid = 0
method("HttpService", "GenerateGUID", function()
	guid += 1
	return "guid-" .. guid
end)
method("TweenService", "Create", function(_, inst, info, goals)
	return {
		Play = function()
			for k, v in pairs(goals) do
				pcall(function()
					inst[k] = v
				end)
			end
		end,
		Cancel = function() end,
		Completed = Signal.new(),
	}
end)
method("SoundService", "PlayLocalSound", function() end)
method("UserInputService", "GetLastInputType", function()
	return roblox.Enum.UserInputType.MouseButton1
end)
method("UserInputService", "GetFocusedTextBox", function()
	return nil
end)
method("ContextActionService", "BindAction", function() end)
method("ContextActionService", "BindActionAtPriority", function() end)
method("ContextActionService", "UnbindAction", function() end)
method("ContextActionService", "SetTitle", function() end)
method("ContextActionService", "SetPosition", function() end)
method("StarterGui", "SetCoreGuiEnabled", function() end)
method("GuiService", "IsTenFootInterface", function()
	return false
end)
method("MarketplaceService", "UserOwnsGamePassAsync", function()
	return false
end)
method("MarketplaceService", "PromptGamePassPurchase", function() end)
method("Player", "RequestStreamAroundAsync", function() end)
prop("GuiService", "SelectedObject", nil)

-- DataStores (in-memory)
local datastores = {}
local function makeStore(name)
	local data = {}
	datastores[name] = data
	return {
		GetAsync = function(_, key)
			return data[key]
		end,
		SetAsync = function(_, key, value)
			data[key] = value
		end,
		RemoveAsync = function(_, key)
			data[key] = nil
		end,
		UpdateAsync = function(_, key, transform)
			local result = transform(data[key])
			if result ~= nil then
				data[key] = result
			end
			return result
		end,
		GetSortedAsync = function(_, ascending, size)
			local list = {}
			for k, v in pairs(data) do
				table.insert(list, { key = k, value = v })
			end
			table.sort(list, function(a, b)
				return a.value > b.value
			end)
			return {
				GetCurrentPage = function()
					return list
				end,
			}
		end,
	}
end
Runtime.datastores = datastores
method("DataStoreService", "GetDataStore", function(_, name)
	return makeStore(name)
end)
method("DataStoreService", "GetOrderedDataStore", function(_, name)
	return makeStore(name)
end)

function Runtime.tagsOf(inst)
	local id = inst:GetAttribute("__mockId")
	local out = {}
	if id then
		for tag, members in pairs(tags) do
			if members[id] then
				table.insert(out, tag)
			end
		end
	end
	return out
end

-- Datatype shims ---------------------------------------------------------------------------
local RandomClass = {}
RandomClass.__index = RandomClass
function RandomClass.new(seed)
	local self = setmetatable({}, RandomClass)
	self.state = math.floor(math.abs(seed or (os.clock() * 1e6))) % 2147483647 + 1
	return self
end
function RandomClass:_next()
	self.state = (self.state * 48271) % 2147483647
	return self.state / 2147483647
end
function RandomClass:NextNumber(a, b)
	local r = self:_next()
	if a then
		return a + (b - a) * r
	end
	return r
end
function RandomClass:NextInteger(a, b)
	return math.floor(a + (b - a + 1) * self:_next())
end

local function RaycastParamsNew()
	return { FilterType = nil, FilterDescendantsInstances = {}, IgnoreWater = false }
end

local function TweenInfoNew(...)
	return { args = { ... } }
end

-- Globals visible to game code --------------------------------------------------------------
local globals = {
	game = game,
	workspace = workspace,
	Instance = Instance,
	Vector3 = Vector3,
	Vector2 = Vector2,
	CFrame = CFrame,
	Color3 = roblox.Color3,
	UDim = roblox.UDim,
	UDim2 = roblox.UDim2,
	Enum = roblox.Enum,
	PhysicalProperties = roblox.PhysicalProperties,
	ColorSequence = roblox.ColorSequence,
	ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
	NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	NumberRange = roblox.NumberRange,
	Random = RandomClass,
	RaycastParams = { new = RaycastParamsNew },
	TweenInfo = { new = TweenInfoNew },
	task = task,
	__setCF = function(obj, cf)
		obj.CFrame = cf
		if typeof(obj) == "Instance" and obj:IsA("BasePart") then
			obj.Position = cf.Position
		end
	end,
	__localPlayer = function()
		return Runtime.localPlayer
	end,
	__mass = function(part)
		local total = 0
		local model = part:FindFirstAncestorOfClass("Model")
		for _, d in ipairs(model and model:GetDescendants() or { part }) do
			if d:IsA("BasePart") then
				total += d.Size.X * d.Size.Y * d.Size.Z * 0.7
			end
		end
		return math.max(1, total)
	end,
	__zeroVelocity = function()
		return Vector3.zero
	end,
	__CS_AddTag = function(inst, tag)
		tags[tag] = tags[tag] or {}
		slot(inst)
		tags[tag][inst:GetAttribute("__mockId")] = inst
	end,
	__CS_GetTagged = function(tag)
		local list = {}
		for id, inst in pairs(tags[tag] or {}) do
			local ok, parent = pcall(function()
				return inst.Parent
			end)
			if ok and parent then
				table.insert(list, inst)
			elseif not ok then
				tags[tag][id] = nil -- destroyed
			end
		end
		return list
	end,
	__setInvoke = function(remote, fn)
		Runtime.invokeHandlers[remote.Name] = fn
	end,
	__set = function(obj, k, v)
		obj[k] = v
		if k == "CFrame" and typeof(obj) == "Instance" and obj:IsA("BasePart") then
			obj.Position = v.Position
		elseif k == "Font" and typeof(obj) == "Instance" and typeof(v) == "EnumItem" then
			-- Lune cannot read Font back; keep the name for UI exports
			obj:SetAttribute("__font", v.Name)
		end
	end,
	warn = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			table.insert(parts, tostring((select(i, ...))))
		end
		local msg = table.concat(parts, " ")
		table.insert(Runtime.warnings, msg)
		print("[warn] " .. msg)
	end,
}
Runtime.globals = globals

-- Module loading --------------------------------------------------------------------------------
local cache = {}

local function makeEnv(scriptInstance)
	-- Lune copies the environment table, so globals are copied in directly;
	-- built-in libraries come from Lune's default environment.
	local env = { script = scriptInstance }
	for k, v in pairs(globals) do
		env[k] = v
	end
	env.require = function(target)
		if type(target) == "string" then
			error("string require not supported in game code: " .. target)
		end
		if cache[target] ~= nil then
			return cache[target].value
		end
		local source = Runtime.transform(target.Source)
		local fn, err = luau.load(source, { debugName = target:GetFullName(), environment = makeEnv(target) })
		if not fn then
			error(err)
		end
		cache[target] = { value = nil }
		local value = fn()
		cache[target] = { value = value }
		return value
	end
	return env
end

-- Lune cannot derive BasePart.Position from CFrame, so CFrame writes in game
-- code are rewritten to also store Position (test harness only).
function Runtime.transform(source)
	source = string.gsub(source, "\n(%s*)([%w_%.]+)%.CFrame = ([^\n]+)", function(indent, target, expr)
		return "\n" .. indent .. "__setCF(" .. target .. ", " .. expr .. ")"
	end)
	source = string.gsub(source, "%(([%w_]+) :: any%)%[k%] = v", "__set(%1, k, v)")
	source = string.gsub(source, "Players%.LocalPlayer", "__localPlayer()")
	-- physics-derived properties Lune cannot compute
	source = string.gsub(source, "([%w_%.]+)%.AssemblyMass", "__mass(%1)")
	source = string.gsub(source, "([%w_%.]+)%.AssemblyLinearVelocity", "__zeroVelocity(%1)")
	-- native Instance methods shadow these service mocks in Lune
	source = string.gsub(source, "CollectionService:AddTag%(", "__CS_AddTag(")
	source = string.gsub(source, "CollectionService:GetTagged%(", "__CS_GetTagged(")
	source = string.gsub(source, "([%w_%.]+%b())%.OnServerInvoke = ([%w_]+)", "__setInvoke(%1, %2)")
	return source
end

function Runtime.run(scriptInstance)
	local fn = luau.load(Runtime.transform(scriptInstance.Source), { debugName = scriptInstance:GetFullName(), environment = makeEnv(scriptInstance) })
	return fn()
end

function Runtime.requireModule(moduleScript)
	return makeEnv(moduleScript).require(moduleScript)
end

-- Mount a source folder (Rojo semantics) under parent
local function mount(path, parent, name)
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	for _, entry in ipairs(fs.readDir(path)) do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			mount(full, folder, entry)
		else
			local className, objName
			if entry:match("%.server%.lua$") then
				className, objName = "Script", entry:gsub("%.server%.lua$", "")
			elseif entry:match("%.client%.lua$") then
				className, objName = "LocalScript", entry:gsub("%.client%.lua$", "")
			elseif entry:match("%.lua$") then
				className, objName = "ModuleScript", entry:gsub("%.lua$", "")
			end
			if className then
				local s = Instance.new(className)
				s.Name = objName
				s.Source = fs.readFile(full)
				s.Parent = folder
			end
		end
	end
	return folder
end

function Runtime.mountProject(root)
	local rs = game:GetService("ReplicatedStorage")
	local sss = game:GetService("ServerScriptService")
	local sp = game:GetService("StarterPlayer")
	local sps = Instance.new("StarterPlayerScripts")
	sps.Parent = sp
	return {
		shared = mount(root .. "/src/shared", rs, "Shared"),
		server = mount(root .. "/src/server", sss, "Server"),
		client = mount(root .. "/src/client", sps, "Client"),
	}
end

-- Players --------------------------------------------------------------------------------------
function Runtime.addPlayer(userId, name)
	local player = Instance.new("Player")
	player.Name = name
	player.DisplayName = name
	player.UserId = userId
	player.Parent = Players
	local gui = Instance.new("PlayerGui")
	gui.Parent = player
	Players.PlayerAdded:Fire(player)
	local character = makeCharacter(name)
	character.Parent = workspace
	player.Character = character
	player.CharacterAdded:Fire(character)
	return player
end

function Runtime.removePlayer(player)
	Players.PlayerRemoving:Fire(player)
	task.wait(0.2)
	player.Parent = nil
end

return Runtime
