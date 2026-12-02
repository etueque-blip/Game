-- Server-wide state shared with every client (market, events, challenge,
-- leaderboards, social events). Changed keys are broadcast in batches.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local GlobalState = {}

local state = {}
local dirtyKeys = {}
local GlobalEvent = Remotes.event("Global")

function GlobalState.set(key: string, value)
	state[key] = value
	dirtyKeys[key] = true
end

function GlobalState.get(key: string)
	return state[key]
end

function GlobalState.Start()
	Players.PlayerAdded:Connect(function(player)
		task.delay(2, function()
			if player.Parent then
				GlobalEvent:FireClient(player, state, true)
			end
		end)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if next(dirtyKeys) then
				local partial = {}
				for key in pairs(dirtyKeys) do
					partial[key] = state[key] == nil and false or state[key]
				end
				dirtyKeys = {}
				GlobalEvent:FireAllClients(partial, false)
			end
		end
	end)
end

return GlobalState
