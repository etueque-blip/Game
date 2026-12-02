--!strict
-- Remote definitions. The server creates them, clients wait for them.
--   Request (RemoteFunction)  client -> server request/response: (action, payload) -> (ok, message, data)
--   Click   (RemoteEvent)     client -> server hustle clicks (batched count)
--   Sync    (RemoteEvent)     server -> client state patches { key = value }
--   Event   (RemoteEvent)     server -> client one-off events (kind, data)
--   World   (RemoteEvent)     server -> all clients shared world state patches

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

local EVENTS = { "Click", "Sync", "Event", "World" }
local FUNCTIONS = { "Request" }

local folder: Folder? = nil

function Net.setupServer()
	assert(RunService:IsServer(), "Net.setupServer is server only")
	local f = ReplicatedStorage:FindFirstChild("Remotes")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Remotes"
		f.Parent = ReplicatedStorage
	end
	for _, name in ipairs(EVENTS) do
		if not f:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = f
		end
	end
	for _, name in ipairs(FUNCTIONS) do
		if not f:FindFirstChild(name) then
			local r = Instance.new("RemoteFunction")
			r.Name = name
			r.Parent = f
		end
	end
	folder = f :: Folder
end

local function getFolder(): Folder
	if folder then
		return folder
	end
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
	return folder :: Folder
end

function Net.event(name: string): RemoteEvent
	return getFolder():WaitForChild(name) :: RemoteEvent
end

function Net.func(name: string): RemoteFunction
	return getFolder():WaitForChild(name) :: RemoteFunction
end

return Net
