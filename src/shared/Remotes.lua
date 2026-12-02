-- Creates (server) or fetches (client) the game's remote objects.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local EVENTS = {
	"State", -- server -> client: full player state snapshot
	"Global", -- server -> client: market, events, leaderboard, challenge
	"Notify", -- server -> client: toast notification
	"Request", -- server -> client: incoming partner / trade / company invites
	"OpenPanel", -- server -> client: open a UI panel
	"Effect", -- server -> client: visual effects (cash popups, discoveries)
}
local CLIENT_EVENTS = {
	"Click", -- client -> server: one EXTRACT OIL click (rate limited on the server)
}
local FUNCTIONS = {
	"Action", -- client -> server: every gameplay action
}

local folder: Folder

if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing then
		folder = existing :: Folder
	else
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in ipairs(EVENTS) do
		if not folder:FindFirstChild(name) then
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = folder
		end
	end
	for _, name in ipairs(CLIENT_EVENTS) do
		if not folder:FindFirstChild(name) then
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = folder
		end
	end
	for _, name in ipairs(FUNCTIONS) do
		if not folder:FindFirstChild(name) then
			local f = Instance.new("RemoteFunction")
			f.Name = name
			f.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Remotes.event(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

function Remotes.func(name: string): RemoteFunction
	return folder:WaitForChild(name) :: RemoteFunction
end

return Remotes
