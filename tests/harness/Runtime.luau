-- Lune-based Roblox emulation harness for MAFIA EMPIRE.
-- Mirrors the Rojo tree into a real Lune DataModel (property names / enums are validated
-- against Roblox's reflection database), loads ModuleScripts from disk, and mocks the
-- engine services, events and scheduler with a deterministic fake clock.
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")

local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local Runtime = {}

-- Fake clock & scheduler ---------------------------------------------------------
local clock = { t = 1_700_000_000, os = 0 }
Runtime.clock = clock

type Waiting = { co: thread, at: number, args: { any }? }
local waiting: { Waiting } = {}
local deferred: { { co: thread, args: { any } } } = {}

local function resume(co: thread, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		Runtime.errors = Runtime.errors or {}
		table.insert(Runtime.errors, tostring(err) .. "\n" .. debug.traceback(co))
		print("[harness] thread error: " .. tostring(err))
		print(debug.traceback(co))
	end
end

local fakeTask = {}
function fakeTask.spawn(fn: any, ...)
	local co = if type(fn) == "thread" then fn else coroutine.create(fn)
	resume(co, ...)
	return co
end
function fakeTask.defer(fn: any, ...)
	local co = if type(fn) == "thread" then fn else coroutine.create(fn)
	table.insert(deferred, { co = co, args = { ... } })
	return co
end
function fakeTask.delay(sec: number, fn: any, ...)
	local co = coroutine.create(fn)
	table.insert(waiting, { co = co, at = clock.os + (sec or 0), args = { ... } })
	return co
end
function fakeTask.wait(sec: number?)
	local co = coroutine.running()
	table.insert(waiting, { co = co, at = clock.os + (sec or 0.03) })
	return coroutine.yield()
end
function fakeTask.cancel(co: thread)
	for i = #waiting, 1, -1 do
		if waiting[i].co == co then
			table.remove(waiting, i)
		end
	end
	pcall(coroutine.close, co)
end
function fakeTask.synchronize() end
function fakeTask.desynchronize() end
Runtime.task = fakeTask

local function flushDeferred()
	local guard = 0
	while #deferred > 0 and guard < 1000 do
		guard += 1
		local d = table.remove(deferred, 1)
		if coroutine.status(d.co) == "suspended" then
			resume(d.co, table.unpack(d.args))
		end
	end
end

-- Fake signal ------------------------------------------------------------------
local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ handlers = {}, waiters = {} }, Signal)
end
function Signal:Connect(fn)
	local c = { Connected = true, fn = fn }
	function c.Disconnect()
		c.Connected = false
	end
	table.insert(self.handlers, c)
	return c
end
function Signal:Once(fn)
	local c
	c = self:Connect(function(...)
		c.Disconnect()
		fn(...)
	end)
	return c
end
function Signal:Wait()
	local co = coroutine.running()
	table.insert(self.waiters, co)
	return coroutine.yield()
end
function Signal:Fire(...)
	for _, c in ipairs(table.clone(self.handlers)) do
		if c.Connected then
			local co = coroutine.create(c.fn)
			resume(co, ...)
		end
	end
	local w = self.waiters
	self.waiters = {}
	for _, co in ipairs(w) do
		resume(co, ...)
	end
end
Runtime.Signal = Signal

-- Per-instance event properties
local events = setmetatable({}, { __mode = "k" })
local ProxyMT_ref: any = nil
local function eventOf(inst: any, name: string)
	if type(inst) == "table" and getmetatable(inst) == ProxyMT_ref then
		inst = Runtime.unwrap(inst)
	end
	local t = events[inst]
	if not t then
		t = {}
		events[inst] = t
	end
	local s = t[name]
	if not s then
		s = Signal.new()
		t[name] = s
	end
	return s
end
Runtime.eventOf = eventOf

local function implEvent(class: string, name: string)
	roblox.implementProperty(class, name, function(inst)
		return eventOf(inst, name)
	end)
end


-- Instance proxies --------------------------------------------------------------------
-- Lune locks Instance metatables and its database properties (Position, Health, ...)
-- cannot be overridden, so game code sees cached proxies that add runtime behaviour.
local proxyOf = setmetatable({}, { __mode = "k" })
local realOf = setmetatable({}, { __mode = "k" })
local ProxyMT: any = {}
local SPECIAL_GET: { [string]: (any) -> any } = {}
local SPECIAL_SET: { [string]: (any, any) -> () } = {}

local function wrap(v: any): any
	if typeof(v) == "Instance" then
		local p = proxyOf[v]
		if not p then
			p = setmetatable({}, ProxyMT)
			proxyOf[v] = p
			realOf[p] = v
		end
		return p
	end
	return v
end
local function unwrap(v: any): any
	if type(v) == "table" then
		local r = realOf[v]
		if r then
			return r
		end
	end
	return v
end
local function wrapList(v: any): any
	if type(v) == "table" and realOf[v] == nil and getmetatable(v) == nil then
		local first = v[1]
		if typeof(first) == "Instance" then
			local out = table.create(#v)
			for i, x in ipairs(v) do
				out[i] = wrap(x)
			end
			return out
		end
	end
	return wrap(v)
end
Runtime.wrap = wrap
Runtime.unwrap = unwrap

local methodCache = setmetatable({}, { __mode = "k" })
ProxyMT.__index = function(p, k)
	local real = realOf[p]
	local special = SPECIAL_GET[k]
	if special then
		local ok, value = pcall(special, real)
		if ok and value ~= nil then
			return value
		end
	end
	local v = real[k]
	if type(v) == "function" then
		local cached = methodCache[v]
		if not cached then
			cached = function(self, ...)
				local n = select("#", ...)
				local args = { ... }
				for i = 1, n do
					args[i] = unwrap(args[i])
				end
				local res = table.pack(v(unwrap(self), table.unpack(args, 1, n)))
				for i = 1, res.n do
					res[i] = wrapList(res[i])
				end
				return table.unpack(res, 1, res.n)
			end
			methodCache[v] = cached
		end
		return cached
	end
	return wrap(v)
end
ProxyMT.__newindex = function(p, k, v)
	local real = realOf[p]
	local special = SPECIAL_SET[k]
	if special and special(real, unwrap(v)) ~= false then
		return
	end
	real[k] = unwrap(v)
end
ProxyMT.__tostring = function(p)
	return tostring(realOf[p])
end
ProxyMT.__type = "Instance"
ProxyMT_ref = ProxyMT

for _, e in ipairs({
	{ "ProximityPrompt", "Triggered" },
	{ "ProximityPrompt", "TriggerEnded" },
	{ "ProximityPrompt", "PromptShown" },
	{ "ProximityPrompt", "PromptHidden" },
	{ "RemoteEvent", "OnServerEvent" },
	{ "RemoteEvent", "OnClientEvent" },
	{ "UnreliableRemoteEvent", "OnServerEvent" },
	{ "Humanoid", "Died" },
	{ "Humanoid", "Seated" },
	{ "Humanoid", "MoveToFinished" },
	{ "Humanoid", "StateChanged" },
	{ "BasePart", "Touched" },
	{ "BasePart", "TouchEnded" },
	{ "Instance", "Destroying" },
	{ "Instance", "ChildAdded" },
	{ "Instance", "ChildRemoved" },
	{ "Instance", "DescendantAdded" },
	{ "Instance", "AncestryChanged" },
	{ "Instance", "AttributeChanged" },
	{ "Instance", "Changed" },
	{ "GuiButton", "Activated" },
	{ "GuiButton", "MouseButton1Click" },
	{ "GuiButton", "MouseButton1Down" },
	{ "GuiButton", "MouseButton1Up" },
	{ "TextBox", "Focused" },
	{ "GuiObject", "InputEnded" },
	{ "GuiObject", "MouseEnter" },
	{ "GuiObject", "MouseLeave" },
	{ "GuiObject", "InputBegan" },
	{ "TextBox", "FocusLost" },
	{ "Sound", "Ended" },
	{ "Animator", "AnimationPlayed" },
}) do
	implEvent(e[1], e[2])
end

roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(inst, prop)
	return eventOf(inst, "Changed:" .. prop)
end)
roblox.implementMethod("Instance", "GetAttributeChangedSignal", function(inst, attr)
	return eventOf(inst, "Attr:" .. attr)
end)
roblox.implementMethod("Instance", "WaitForChild", function(inst, name)
	local c = inst:FindFirstChild(name)
	if not c then
		error("WaitForChild would hang: " .. inst:GetFullName() .. "." .. tostring(name))
	end
	return c
end)

-- Derived / runtime properties (served through proxies) -------------------------------
local vel = setmetatable({}, { __mode = "k" })
SPECIAL_GET.Position = function(inst)
	if inst:IsA("BasePart") then
		return inst.CFrame.Position
	end
	return nil
end
SPECIAL_SET.Position = function(inst, v)
	if inst:IsA("BasePart") then
		local cf = inst.CFrame
		inst.CFrame = cf - cf.Position + v
		return true
	end
	return false
end
SPECIAL_GET.AssemblyLinearVelocity = function(inst)
	return vel[inst] or Vector3.zero
end
SPECIAL_SET.AssemblyLinearVelocity = function(inst, v)
	vel[inst] = v
	return true
end
SPECIAL_GET.AssemblyAngularVelocity = function()
	return Vector3.zero
end
SPECIAL_SET.AssemblyAngularVelocity = function()
	return true
end
SPECIAL_GET.AssemblyMass = function(inst)
	return inst.Size.X * inst.Size.Y * inst.Size.Z * 0.7
end
SPECIAL_GET.AssemblyRootPart = function(inst)
	return wrap(inst)
end
local humStore = setmetatable({}, { __mode = "k" })
local function hs(inst)
	local st = humStore[inst]
	if not st then
		st = { Health = 100, MaxHealth = 100, Sit = false, Jump = false }
		humStore[inst] = st
	end
	return st
end
Runtime.humanoidState = hs
for _, prop in ipairs({ "Health", "MaxHealth", "Sit", "Jump", "SeatPart", "MoveDirection", "FloorMaterial", "RootPart", "Occupant" }) do
	SPECIAL_GET[prop] = function(inst)
		if prop == "Occupant" then
			if inst:IsA("Seat") or inst:IsA("VehicleSeat") then
				return hs(inst).Occupant
			end
			return nil
		end
		if not inst:IsA("Humanoid") then
			return nil
		end
		local v = hs(inst)[prop]
		if v == nil and prop == "MoveDirection" then
			return Vector3.zero
		end
		if v == nil and prop == "RootPart" then
			local char = inst.Parent
			return char and wrap(char:FindFirstChild("HumanoidRootPart"))
		end
		return v
	end
	SPECIAL_SET[prop] = function(inst, v)
		if prop == "Occupant" then
			if inst:IsA("Seat") or inst:IsA("VehicleSeat") then
				hs(inst).Occupant = v
				return true
			end
			return false
		end
		if not inst:IsA("Humanoid") then
			return false
		end
		hs(inst)[prop] = v
		return true
	end
end
SPECIAL_GET.ThrottleFloat = function(inst)
	return if inst:IsA("VehicleSeat") then (hs(inst).ThrottleFloat or 0) else nil
end
SPECIAL_GET.SteerFloat = function(inst)
	return if inst:IsA("VehicleSeat") then (hs(inst).SteerFloat or 0) else nil
end
SPECIAL_GET.IsPlaying = function(inst)
	return if inst:IsA("Sound") then false else nil
end
SPECIAL_GET.IsLoaded = function(inst)
	return if inst:IsA("Sound") then true else nil
end
SPECIAL_GET.AbsoluteSize = function(inst)
	return if inst:IsA("GuiBase2d") then roblox.Vector2.new(800, 600) else nil
end
SPECIAL_GET.AbsolutePosition = function(inst)
	return if inst:IsA("GuiBase2d") then roblox.Vector2.new(0, 0) else nil
end
SPECIAL_GET.TextBounds = function(inst)
	return if inst:IsA("GuiObject") then roblox.Vector2.new(100, 20) else nil
end
SPECIAL_GET.ViewportSize = function(inst)
	return if inst:IsA("Camera") then roblox.Vector2.new(1280, 720) else nil
end

roblox.implementMethod("Humanoid", "MoveTo", function(inst, pos)
	local root = inst.Parent and inst.Parent:FindFirstChild("HumanoidRootPart")
	if root then
		root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
	end
	fakeTask.defer(function()
		eventOf(inst, "MoveToFinished"):Fire(true)
	end)
end)
roblox.implementMethod("Humanoid", "ChangeState", function() end)
roblox.implementMethod("Humanoid", "GetState", function()
	return roblox.Enum.HumanoidStateType.Running
end)
roblox.implementMethod("Humanoid", "SetStateEnabled", function() end)
roblox.implementMethod("Humanoid", "TakeDamage", function(inst, d)
	hs(inst).Health -= d
end)
roblox.implementMethod("Humanoid", "UnequipTools", function() end)
roblox.implementMethod("Humanoid", "GetAppliedDescription", function()
	return Instance.new("HumanoidDescription")
end)
roblox.implementMethod("Humanoid", "ApplyDescription", function() end)
local function fakeTrack()
	return {
		Play = function() end,
		Stop = function() end,
		AdjustSpeed = function() end,
		Looped = false,
		IsPlaying = false,
		Length = 1,
		Priority = nil,
		Stopped = Signal.new(),
	}
end
roblox.implementMethod("Animator", "LoadAnimation", function()
	return fakeTrack()
end)
roblox.implementMethod("Humanoid", "LoadAnimation", function()
	return fakeTrack()
end)
roblox.implementMethod("Sound", "Play", function() end)
roblox.implementMethod("ParticleEmitter", "Emit", function() end)
roblox.implementMethod("ParticleEmitter", "Clear", function() end)
roblox.implementMethod("Sound", "Stop", function() end)
roblox.implementMethod("Sound", "Pause", function() end)
roblox.implementMethod("Sound", "Resume", function() end)
roblox.implementMethod("BasePart", "SetNetworkOwner", function() end)
roblox.implementMethod("BasePart", "SetNetworkOwnershipAuto", function() end)
roblox.implementMethod("BasePart", "GetNetworkOwner", function()
	return nil
end)
roblox.implementMethod("BasePart", "ApplyImpulse", function() end)
roblox.implementMethod("BasePart", "GetMass", function(inst)
	return inst.Size.X * inst.Size.Y * inst.Size.Z * 0.7
end)
roblox.implementMethod("BasePart", "CanSetNetworkOwnership", function()
	return true
end)
roblox.implementMethod("Terrain", "FillBlock", function() end)
roblox.implementMethod("Terrain", "FillBall", function() end)
roblox.implementMethod("Terrain", "Clear", function() end)

local function modelParts(m)
	local parts = {}
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	return parts
end
roblox.implementMethod("PVInstance", "GetPivot", function(inst)
	if inst:IsA("BasePart") then
		return inst.CFrame
	end
	local pp = inst.PrimaryPart
	if pp then
		return pp.CFrame
	end
	local parts = modelParts(inst)
	return if parts[1] then parts[1].CFrame else CFrame.new()
end)
roblox.implementMethod("PVInstance", "PivotTo", function(inst, target)
	if inst:IsA("BasePart") then
		inst.CFrame = target
		return
	end
	local current = inst:GetPivot()
	local delta = target * current:Inverse()
	for _, p in ipairs(modelParts(inst)) do
		p.CFrame = delta * p.CFrame
	end
end)
roblox.implementMethod("Model", "GetBoundingBox", function(inst)
	return inst:GetPivot(), Vector3.new(8, 6, 16)
end)
roblox.implementMethod("Model", "GetExtentsSize", function()
	return Vector3.new(8, 6, 16)
end)
roblox.implementMethod("Model", "AddPersistentPlayer", function() end)
roblox.implementMethod("Model", "RemovePersistentPlayer", function() end)
roblox.implementMethod("Model", "ScaleTo", function() end)
roblox.implementMethod("WorldRoot", "Raycast", function()
	return nil
end)
roblox.implementMethod("WorldRoot", "GetPartBoundsInRadius", function()
	return {}
end)
roblox.implementMethod("WorldRoot", "GetPartBoundsInBox", function()
	return {}
end)
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return clock.t
end)
roblox.implementMethod("Workspace", "GetRealPhysicsFPS", function()
	return 60
end)

-- Remotes: capture outbound traffic --------------------------------------------------
Runtime.outbox = {} :: { any }
local invokeHandlers = setmetatable({}, { __mode = "k" })
roblox.implementMethod("RemoteEvent", "FireClient", function(inst, player, ...)
	table.insert(Runtime.outbox, { remote = inst.Name, player = player, args = { ... } })
end)
roblox.implementMethod("RemoteEvent", "FireAllClients", function(inst, ...)
	table.insert(Runtime.outbox, { remote = inst.Name, player = "all", args = { ... } })
end)
roblox.implementMethod("RemoteEvent", "FireServer", function(inst, ...)
	local args = table.pack(...)
	fakeTask.defer(function()
		eventOf(inst, "OnServerEvent"):Fire(Runtime.localPlayer, table.unpack(args, 1, args.n))
	end)
end)
roblox.implementMethod("UnreliableRemoteEvent", "FireClient", function(inst, player, ...)
	table.insert(Runtime.outbox, { remote = inst.Name, player = player, args = { ... } })
end)
roblox.implementMethod("UnreliableRemoteEvent", "FireAllClients", function(inst, ...)
	table.insert(Runtime.outbox, { remote = inst.Name, player = "all", args = { ... } })
end)
roblox.implementProperty("RemoteFunction", "OnServerInvoke", function(inst)
	return invokeHandlers[inst]
end, function(inst, fn)
	invokeHandlers[inst] = fn
end)
roblox.implementProperty("RemoteFunction", "OnClientInvoke", function(inst)
	return invokeHandlers[inst]
end, function(inst, fn)
	invokeHandlers[inst] = fn
end)
roblox.implementMethod("RemoteFunction", "InvokeServer", function(inst, ...)
	local fn = invokeHandlers[inst]
	return fn(Runtime.localPlayer, ...)
end)
Runtime.invokeHandlers = invokeHandlers

-- Deterministic Random ------------------------------------------------------------
local RandomClass = {}
RandomClass.__index = RandomClass
function RandomClass.new(seed: number?)
	return setmetatable({ s = (seed or 12345) % 2147483647 }, RandomClass)
end
function RandomClass:_next()
	self.s = (self.s * 48271) % 2147483647
	return self.s / 2147483647
end
function RandomClass:NextNumber(a: number?, b: number?)
	local r = self:_next()
	if a and b then
		return a + (b - a) * r
	end
	return r
end
function RandomClass:NextInteger(a: number, b: number)
	return math.floor(a + (b - a + 1) * self:_next())
end
function RandomClass:Shuffle(t)
	for i = #t, 2, -1 do
		local j = self:NextInteger(1, i)
		t[i], t[j] = t[j], t[i]
	end
end

-- Services ----------------------------------------------------------------------------
local dm = Instance.new("DataModel")
Runtime.dm = dm
local Workspace = dm:GetService("Workspace")
local ReplicatedStorage = dm:GetService("ReplicatedStorage")
local ServerScriptService = dm:GetService("ServerScriptService")
local StarterPlayer = dm:GetService("StarterPlayer")
local Lighting = dm:GetService("Lighting")

local function scanTagged(tag: string)
	local out = {}
	for _, d in ipairs(dm:GetDescendants()) do
		if d:HasTag(tag) then
			table.insert(out, d)
		end
	end
	return out
end

local tagAdded: { [string]: any } = {}
local tagRemoved: { [string]: any } = {}
local CollectionService = {
	AddTag = function(_, inst, tag)
		inst = unwrap(inst)
		inst:AddTag(tag)
		if tagAdded[tag] then
			tagAdded[tag]:Fire(wrap(inst))
		end
	end,
	RemoveTag = function(_, inst, tag)
		inst = unwrap(inst)
		inst:RemoveTag(tag)
		if tagRemoved[tag] then
			tagRemoved[tag]:Fire(wrap(inst))
		end
	end,
	HasTag = function(_, inst, tag)
		return unwrap(inst):HasTag(tag)
	end,
	GetTagged = function(_, tag)
		local out = scanTagged(tag)
		for i, v in ipairs(out) do
			out[i] = wrap(v)
		end
		return out
	end,
	GetInstanceAddedSignal = function(_, tag)
		tagAdded[tag] = tagAdded[tag] or Signal.new()
		return tagAdded[tag]
	end,
	GetInstanceRemovedSignal = function(_, tag)
		tagRemoved[tag] = tagRemoved[tag] or Signal.new()
		return tagRemoved[tag]
	end,
	GetTags = function(_, inst)
		return unwrap(inst):GetTags()
	end,
}

local RunService = {
	Heartbeat = Signal.new(),
	Stepped = Signal.new(),
	RenderStepped = Signal.new(),
	PreSimulation = Signal.new(),
	PostSimulation = Signal.new(),
	isServer = true,
}
function RunService:IsServer()
	return self.isServer
end
function RunService:IsClient()
	return not self.isServer
end
function RunService:IsStudio()
	return false
end
function RunService:BindToRenderStep() end
function RunService:UnbindFromRenderStep() end

local Players = {
	PlayerAdded = Signal.new(),
	PlayerRemoving = Signal.new(),
	list = {},
	LocalPlayer = nil,
	Name = "Players",
}
function Players:GetPlayers()
	return table.clone(self.list)
end
function Players:GetPlayerFromCharacter(char)
	for _, p in ipairs(self.list) do
		if p.Character == char then
			return p
		end
	end
	return nil
end
function Players:GetPlayerByUserId(id)
	for _, p in ipairs(self.list) do
		if p.UserId == id then
			return p
		end
	end
	return nil
end
function Players:GetNameFromUserIdAsync(id)
	return "User" .. tostring(id)
end

local function makeRig(name: string)
	local m = Instance.new("Model")
	m.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.CFrame = CFrame.new(0, 5, 0)
	root.Parent = m
	for _, partName in ipairs({ "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" }) do
		local p = Instance.new("MeshPart")
		p.Name = partName
		p.Size = Vector3.new(1, 1, 1)
		p.CFrame = CFrame.new(0, 5, 0)
		p.Parent = m
	end
	local hum = Instance.new("Humanoid")
	hum.Parent = m
	local animator = Instance.new("Animator")
	animator.Parent = hum
	m.PrimaryPart = root
	return m
end
Runtime.makeRig = makeRig

function Players:CreateHumanoidModelFromDescription(_desc, _rigType)
	return wrap(makeRig("NPC"))
end

local stores: { [string]: { [string]: any } } = {}
Runtime.stores = stores
local function deepCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local o = {}
	for k, x in pairs(v) do
		o[k] = deepCopy(x)
	end
	return o
end
local DataStoreService = {}
function DataStoreService:GetDataStore(name)
	stores[name] = stores[name] or {}
	local data = stores[name]
	local ds = {}
	function ds:GetAsync(key)
		return deepCopy(data[key])
	end
	function ds:SetAsync(key, value)
		data[key] = deepCopy(value)
	end
	function ds:UpdateAsync(key, fn)
		local result = fn(deepCopy(data[key]))
		if result ~= nil then
			data[key] = deepCopy(result)
		end
		return deepCopy(result)
	end
	function ds:RemoveAsync(key)
		local v = data[key]
		data[key] = nil
		return v
	end
	function ds:IncrementAsync(key, delta)
		data[key] = (data[key] or 0) + delta
		return data[key]
	end
	return ds
end
function DataStoreService:GetOrderedDataStore(name)
	return DataStoreService:GetDataStore("ordered_" .. name)
end

local TweenService = {}
function TweenService:Create(inst, _info, goal)
	local t = { Completed = Signal.new() }
	function t.Play()
		for k, v in pairs(goal) do
			pcall(function()
				inst[k] = v
			end)
		end
		fakeTask.defer(function()
			t.Completed:Fire(roblox.Enum.PlaybackState.Completed)
		end)
	end
	function t.Cancel() end
	function t.Pause() end
	return t
end
function TweenService:GetValue(alpha)
	return alpha
end

local guid = 0
local HttpService = {}
function HttpService:GenerateGUID(braces)
	guid += 1
	local s = string.format("00000000-0000-0000-0000-%012d", guid)
	return if braces == false then s else "{" .. s .. "}"
end
function HttpService:JSONEncode(v)
	return serde.encode("json", v)
end
function HttpService:JSONDecode(s)
	return serde.decode("json", s)
end

Runtime.filterBlocked = {} :: { [string]: boolean }
local TextService = {}
function TextService:FilterStringAsync(text)
	return {
		GetNonChatStringForBroadcastAsync = function()
			if Runtime.filterBlocked[text] then
				return string.rep("#", #text)
			end
			return text
		end,
		GetNonChatStringForUserAsync = function()
			return text
		end,
	}
end
function TextService:GetTextSize()
	return roblox.Vector2.new(100, 20)
end

local subs: { [string]: { any } } = {}
local MessagingService = {}
function MessagingService:PublishAsync(topic, message)
	for _, fn in ipairs(subs[topic] or {}) do
		fakeTask.spawn(fn, { Data = message, Sent = clock.t })
	end
end
function MessagingService:SubscribeAsync(topic, fn)
	subs[topic] = subs[topic] or {}
	table.insert(subs[topic], fn)
	return { Disconnect = function() end }
end

local ProximityPromptService = { PromptTriggered = Signal.new(), PromptShown = Signal.new(), PromptHidden = Signal.new(), PromptButtonHoldBegan = Signal.new() }

local UserInputService = {
	InputBegan = Signal.new(),
	InputEnded = Signal.new(),
	InputChanged = Signal.new(),
	TouchEnabled = false,
	KeyboardEnabled = true,
	GamepadEnabled = false,
	MouseEnabled = true,
}
function UserInputService:IsKeyDown()
	return false
end
function UserInputService:GetLastInputType()
	return roblox.Enum.UserInputType.Keyboard
end

local ContextActionService = {}
function ContextActionService:BindAction() end
function ContextActionService:UnbindAction() end
function ContextActionService:SetTitle() end

local SoundService = dm:GetService("SoundService")
local StarterGui = { SetCoreGuiEnabled = function() end, SetCore = function() end, Name = "StarterGui" }
local GuiService = { MenuOpened = Signal.new(), MenuClosed = Signal.new() }
function GuiService:GetGuiInset()
	return roblox.Vector2.new(0, 36), roblox.Vector2.new(0, 0)
end
local Debris = { AddItem = function(_, inst, t)
	fakeTask.delay(t or 10, function()
		pcall(function()
			inst:Destroy()
		end)
	end)
end }
local BadgeService = {}
local MarketplaceService = {}
local PhysicsService = { RegisterCollisionGroup = function() end, CollisionGroupSetCollidable = function() end }
local TeleportService = {}
local LocalizationService = {}
local AnalyticsService = { LogCustomEvent = function() end }

local services: { [string]: any } = {
	Players = Players,
	RunService = RunService,
	DataStoreService = DataStoreService,
	CollectionService = CollectionService,
	TweenService = TweenService,
	HttpService = HttpService,
	TextService = TextService,
	MessagingService = MessagingService,
	ProximityPromptService = ProximityPromptService,
	UserInputService = UserInputService,
	ContextActionService = ContextActionService,
	StarterGui = StarterGui,
	GuiService = GuiService,
	Debris = Debris,
	BadgeService = BadgeService,
	MarketplaceService = MarketplaceService,
	PhysicsService = PhysicsService,
	TeleportService = TeleportService,
	LocalizationService = LocalizationService,
	AnalyticsService = AnalyticsService,
}
Runtime.services = services

local closeFns = {}
Runtime.closeFns = closeFns
local game = setmetatable({}, {
	__index = function(_, k)
		if k == "GetService" then
			return function(_, name)
				return services[name] or wrap(dm:GetService(name))
			end
		elseif k == "JobId" then
			return "harness-job"
		elseif k == "PlaceId" then
			return 1
		elseif k == "BindToClose" then
			return function(_, fn)
				table.insert(closeFns, fn)
			end
		elseif k == "Workspace" then
			return Workspace
		elseif k == "Players" then
			return Players
		end
		return wrap((dm :: any)[k])
	end,
})
Runtime.game = game

-- Fake players -----------------------------------------------------------------------
local nextUserId = 1000
function Runtime.addPlayer(name: string)
	nextUserId += 1
	local p = {
		Name = name,
		DisplayName = name,
		UserId = nextUserId,
		Parent = Players,
		Character = nil,
		Team = nil,
		kicked = nil,
		CharacterAdded = Signal.new(),
		CharacterAppearanceLoaded = Signal.new(),
		CharacterRemoving = Signal.new(),
		attrs = {},
	}
	function p:Kick(msg)
		self.kicked = msg or "kicked"
	end
	function p:LoadCharacter()
		local char = wrap(makeRig(self.Name))
		char.Parent = Workspace
		self.Character = char
		self.CharacterAdded:Fire(char)
		self.CharacterAppearanceLoaded:Fire(char)
	end
	function p:GetAttribute(k)
		return self.attrs[k]
	end
	function p:SetAttribute(k, v)
		self.attrs[k] = v
	end
	function p:IsA(c)
		return c == "Player" or c == "Instance"
	end
	function p:GetFullName()
		return "Players." .. self.Name
	end
	function p:FindFirstChild(n)
		return self[n]
	end
	function p:GetMouse()
		return {}
	end
	function p:WaitForChild(n)
		return self[n]
	end
	table.insert(Players.list, p)
	Players.PlayerAdded:Fire(p)
	Runtime.flush()
	p:LoadCharacter()
	Runtime.flush()
	return p
end

function Runtime.removePlayer(p)
	local idx = table.find(Players.list, p)
	if idx then
		table.remove(Players.list, idx)
	end
	Players.PlayerRemoving:Fire(p)
	p.Parent = nil
	Runtime.flush()
end

-- Module loading (Rojo layout) ----------------------------------------------------------
local sources: { [any]: string } = {}
local sourceText: { [any]: string } = {}
local cache: { [any]: any } = {}
local loading: { [any]: boolean } = {}
Runtime.sources = sources

local function classFor(fileName: string): (string, string)
	local base = fileName:gsub("%.luau$", ""):gsub("%.lua$", "")
	if base:match("%.server$") then
		return "Script", (base:gsub("%.server$", ""))
	elseif base:match("%.client$") then
		return "LocalScript", (base:gsub("%.client$", ""))
	end
	return "ModuleScript", base
end

local function mount(dir: string, parent: any)
	for _, name in ipairs(fs.readDir(dir)) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			local init = path .. "/init.luau"
			local inst
			if fs.isFile(init) then
				inst = Instance.new("ModuleScript")
				sources[inst] = init
				sourceText[inst] = fs.readFile(init)
			else
				inst = Instance.new("Folder")
			end
			inst.Name = name
			inst.Parent = parent
			mount(path, inst)
		elseif name:match("%.luau$") and name ~= "init.luau" then
			local className, instName = classFor(name)
			local inst = Instance.new(className)
			inst.Name = instName
			inst.Parent = parent
			sources[inst] = path
			sourceText[inst] = fs.readFile(path)
		end
	end
end

local env: { [string]: any }
local function requireModule(target: any)
	target = unwrap(target)
	if cache[target] ~= nil then
		return cache[target]
	end
	local path = sources[target]
	if not path then
		error("require: not a mounted ModuleScript: " .. tostring(target))
	end
	if loading[target] then
		error("Cyclic require: " .. path .. "\n" .. debug.traceback())
	end
	loading[target] = true
	local chunkEnv = setmetatable({ script = wrap(target) }, { __index = env })
	local fn = luau.load(sourceText[target], { debugName = path, environment = chunkEnv, injectGlobals = false })
	local result = fn()
	loading[target] = nil
	cache[target] = result
	return result
end

function Runtime.runScript(inst: any)
	local path = sources[inst]
	local chunkEnv = setmetatable({ script = wrap(inst) }, { __index = env })
	local fn = luau.load(sourceText[inst], { debugName = path, environment = chunkEnv, injectGlobals = false })
	local co = coroutine.create(fn)
	resume(co)
	Runtime.flush()
end

local fakeOs = setmetatable({
	time = function(t)
		if t then
			return os.time(t)
		end
		return math.floor(clock.t)
	end,
	clock = function()
		return clock.os
	end,
}, { __index = os })

env = {
	math = math,
	string = string,
	table = table,
	coroutine = coroutine,
	utf8 = utf8,
	bit32 = bit32,
	buffer = buffer,
	debug = debug,
	pairs = pairs,
	ipairs = ipairs,
	next = next,
	select = select,
	type = type,
	tostring = tostring,
	tonumber = tonumber,
	pcall = pcall,
	xpcall = xpcall,
	error = error,
	assert = assert,
	setmetatable = setmetatable,
	getmetatable = getmetatable,
	rawget = rawget,
	rawset = rawset,
	rawequal = rawequal,
	rawlen = rawlen,
	unpack = table.unpack,
	newproxy = newproxy,
	gcinfo = gcinfo,
	_VERSION = _VERSION,
	game = game,
	workspace = wrap(Workspace),
	Enum = roblox.Enum,
	Instance = { new = function(className, parent)
		local r = Instance.new(className)
		if parent then
			r.Parent = unwrap(parent)
		end
		return wrap(r)
	end },
	Vector3 = Vector3,
	Vector2 = roblox.Vector2,
	CFrame = CFrame,
	Color3 = roblox.Color3,
	BrickColor = roblox.BrickColor,
	UDim = roblox.UDim,
	UDim2 = roblox.UDim2,
	Rect = roblox.Rect,
	Ray = roblox.Ray,
	Font = roblox.Font,
	NumberRange = roblox.NumberRange,
	NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	ColorSequence = roblox.ColorSequence,
	ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
	PhysicalProperties = roblox.PhysicalProperties,
	Region3 = roblox.Region3,
	Faces = roblox.Faces,
	Axes = roblox.Axes,
	TweenInfo = { new = function(...)
		return { ... }
	end },
	DateTime = { now = function()
		return { UnixTimestamp = clock.t, UnixTimestampMillis = clock.t * 1000 }
	end },
	RaycastParams = { new = function()
		return { FilterDescendantsInstances = {}, FilterType = nil, IgnoreWater = false }
	end },
	OverlapParams = { new = function()
		return { FilterDescendantsInstances = {}, FilterType = nil }
	end },
	Random = RandomClass,
	task = fakeTask,
	require = requireModule,
	tick = function()
		return clock.t
	end,
	time = function()
		return clock.os
	end,
	os = fakeOs,
	wait = fakeTask.wait,
	delay = fakeTask.delay,
	spawn = fakeTask.spawn,
	typeof = function(v)
		if type(v) == "table" and (realOf[v] ~= nil or (v.UserId and v.Kick)) then
			return "Instance"
		end
		return typeof(v)
	end,
	warn = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = tostring((select(i, ...)))
		end
		local msg = table.concat(parts, " ")
		Runtime.warnings = Runtime.warnings or {}
		table.insert(Runtime.warnings, msg)
		if Runtime.verbose then
			print("[warn] " .. msg)
		end
	end,
	print = function(...)
		if Runtime.verbose then
			print(...)
		end
	end,
}

function Runtime.mountProject(root: string)
	local shared = Instance.new("Folder")
	shared.Name = "Shared"
	shared.Parent = ReplicatedStorage
	mount(root .. "/src/shared", shared)
	local server = Instance.new("Folder")
	server.Name = "Server"
	server.Parent = ServerScriptService
	mount(root .. "/src/server", server)
	local sps = StarterPlayer:FindFirstChild("StarterPlayerScripts") or Instance.new("StarterPlayerScripts")
	sps.Parent = StarterPlayer
	local client = Instance.new("Folder")
	client.Name = "Client"
	client.Parent = sps
	mount(root .. "/src/client", client)
	return { shared = shared, server = server, client = client }
end

Runtime.require = requireModule
Runtime.ReplicatedStorage = ReplicatedStorage
Runtime.ServerScriptService = ServerScriptService
Runtime.Workspace = Workspace
Runtime.Lighting = Lighting
Runtime.Players = Players
Runtime.RunService = RunService
Runtime.CollectionService = CollectionService
Runtime.ProximityPromptService = ProximityPromptService
Runtime.UserInputService = UserInputService
Runtime.SoundService = SoundService

-- Advance the fake clock, firing Heartbeat and resuming sleeping threads.
function Runtime.flush()
	flushDeferred()
end

function Runtime.advance(seconds: number, step: number?)
	local dt = step or 0.1
	local elapsed = 0
	while elapsed < seconds - 1e-9 do
		clock.t += dt
		clock.os += dt
		elapsed += dt
		RunService.Heartbeat:Fire(dt)
		RunService.Stepped:Fire(clock.os, dt)
		if not RunService.isServer then
			RunService.RenderStepped:Fire(dt)
		end
		local due = {}
		for i = #waiting, 1, -1 do
			if waiting[i].at <= clock.os + 1e-9 then
				table.insert(due, table.remove(waiting, i))
			end
		end
		table.sort(due, function(a, b)
			return a.at < b.at
		end)
		for _, w in ipairs(due) do
			if coroutine.status(w.co) == "suspended" then
				if w.args then
					resume(w.co, table.unpack(w.args))
				else
					resume(w.co, dt)
				end
			end
		end
		flushDeferred()
	end
end

-- Deliver queued server->client messages for the local player to OnClientEvent.
function Runtime.pumpClient()
	local lp = Runtime.localPlayer
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not lp or not remotes then
		return
	end
	local pending = Runtime.outbox
	Runtime.outbox = {}
	for _, m in ipairs(pending) do
		if m.player == lp or m.player == "all" then
			local r = remotes:FindFirstChild(m.remote)
			if r then
				eventOf(r, "OnClientEvent"):Fire(table.unpack(m.args))
			end
		end
	end
	flushDeferred()
end

-- Client <-> server helpers -------------------------------------------------------------
function Runtime.request(player, action: string, payload: any?)
	local fn = invokeHandlers[ReplicatedStorage.Remotes.Request]
	assert(fn, "Request handler not bound")
	local co = coroutine.create(fn)
	local ok, a, b, c = coroutine.resume(co, player, action, payload)
	if not ok then
		error("Request " .. action .. " errored: " .. tostring(a))
	end
	Runtime.flush()
	return a, b, c
end

function Runtime.fireServer(remoteName: string, player, ...)
	local remote = ReplicatedStorage.Remotes:FindFirstChild(remoteName)
	eventOf(remote, "OnServerEvent"):Fire(player, ...)
	Runtime.flush()
end

function Runtime.sent(player, remoteName: string, kind: string?)
	local out = {}
	for _, m in ipairs(Runtime.outbox) do
		if (m.player == player or m.player == "all") and m.remote == remoteName then
			if kind == nil or m.args[1] == kind then
				table.insert(out, m.args)
			end
		end
	end
	return out
end

function Runtime.clearOutbox()
	table.clear(Runtime.outbox)
end

function Runtime.triggerPrompt(prompt, player)
	eventOf(unwrap(prompt), "Triggered"):Fire(player)
	ProximityPromptService.PromptTriggered:Fire(wrap(unwrap(prompt)), player)
	Runtime.flush()
end

function Runtime.teleport(player, pos)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
	end
end

return Runtime
