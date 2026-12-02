-- Sound ids used by the game. The defaults are sounds that ship with every
-- Roblox client (rbxasset://), so nothing breaks if no audio is uploaded.
-- To use licensed engine recordings, upload them to Roblox and paste the
-- rbxassetid:// ids here - every vehicle picks them up automatically.

local Audio = {}

-- Looping engine / turbine layer per vehicle class. Pitch and volume follow
-- speed and throttle on every client.
Audio.Engine = {
	car = { id = "rbxasset://sounds/action_falling.mp3", basePitch = 0.55, maxPitch = 1.35, volume = 0.35 },
	heli = { id = "rbxasset://sounds/action_falling.mp3", basePitch = 0.35, maxPitch = 0.7, volume = 0.55 },
	jet = { id = "rbxasset://sounds/action_falling.mp3", basePitch = 0.7, maxPitch = 1.5, volume = 0.5 },
	yacht = { id = "rbxasset://sounds/action_swim.mp3", basePitch = 0.6, maxPitch = 1.0, volume = 0.4 },
}
Audio.HEAR_DISTANCE = 160

return Audio
