--!strict
-- Local UI / feedback sounds (only the local player hears them).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)

local Sound = {}

local folder: Folder
local pool: { [string]: { Sound } } = {}
local nextIndex: { [string]: number } = {}
local VOLUMES: { [string]: number } = {
	Click = 0.35,
	Button = 0.4,
	Hover = 0.15,
	Swipe = 0.4,
	Purchase = 0.55,
	Notify = 0.45,
	NotifyLow = 0.4,
	Error = 0.4,
	CallAccept = 0.5,
	LevelUp = 0.65,
	RankUp = 0.75,
	Sparkle = 0.5,
	Coin = 0.5,
	Cash = 0.55,
	CashCount = 0.6,
	Door = 0.5,
}

function Sound.init()
	folder = Instance.new("Folder")
	folder.Name = "UISounds"
	folder.Parent = SoundService
end

local function get(name: string): Sound?
	local id = (Sounds :: any)[name]
	if typeof(id) ~= "string" or id == "" then
		return nil
	end
	local list = pool[name]
	if not list then
		list = {}
		for i = 1, 4 do
			local s = Instance.new("Sound")
			s.Name = name .. i
			s.SoundId = id
			s.Volume = VOLUMES[name] or 0.5
			s.Parent = folder
			list[i] = s
		end
		pool[name] = list
		nextIndex[name] = 1
	end
	local i = nextIndex[name]
	nextIndex[name] = i % #list + 1
	return list[i]
end

function Sound.play(name: string, pitch: number?, volumeMul: number?)
	local s = get(name)
	if not s then
		return
	end
	s.PlaybackSpeed = pitch or 1
	s.Volume = (VOLUMES[name] or 0.5) * (volumeMul or 1)
	s.TimePosition = 0
	s:Play()
end

return Sound
