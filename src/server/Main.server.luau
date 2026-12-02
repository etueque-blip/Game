--!strict
-- MAFIA EMPIRE server bootstrap.
-- 1. remotes  2. city  3. services Init (wire dependencies)  4. services Start
-- StateService starts last so every system is listening before player data loads.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
Net.setupServer()

local Server = script.Parent
local CityBuilder = require(Server.World.CityBuilder)
local Remote = require(Server.Core.Remote)

local okCity, cityErr = pcall(CityBuilder.build)
if not okCity then
	warn("[Main] City build failed: " .. tostring(cityErr))
end

local ORDER = {
	"DataService",
	"StateService",
	"EconomyService",
	"ProgressionService",
	"ClickerService",
	"CollectService",
	"PromptService",
	"AppearanceService",
	"EnvironmentService",
	"NPCService",
	"PlazaService",
}

local services: { [string]: any } = {}
for _, name in ipairs(ORDER) do
	services[name] = require(Server.Services[name]) :: any
end

for _, name in ipairs(ORDER) do
	local s = services[name]
	if s.Init then
		s:Init(services)
	end
end

Remote.start()

for _, name in ipairs(ORDER) do
	if name ~= "StateService" then
		local s = services[name]
		if s.Start then
			local ok, err = pcall(s.Start, s)
			if not ok then
				warn(string.format("[Main] %s failed to start: %s", name, tostring(err)))
			end
		end
	end
end
services.StateService:Start()

print(string.format("[MafiaEmpire] server ready (%d services)", #ORDER))
