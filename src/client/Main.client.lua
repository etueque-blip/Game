-- DUBAI SHEIKH TYCOON - client bootstrap.

local ProximityPromptService = game:GetService("ProximityPromptService")
local StarterGui = game:GetService("StarterGui")

local Client = script.Parent
local State = require(Client.State)
local Scale = require(Client.UI.Scale)
local Window = require(Client.UI.Window)
local HUD = require(Client.UI.HUD)
local Requests = require(Client.UI.Requests)
local VehicleController = require(Client.Controllers.VehicleController)
local Effects = require(Client.Controllers.Effects)
local Guide = require(Client.Controllers.Guide)
local Graphics = require(Client.Controllers.Graphics)
local AmbientLife = require(Client.Controllers.AmbientLife)
local VehicleFX = require(Client.Controllers.VehicleFX)
local ChatTags = require(Client.Controllers.ChatTags)

State.init()
Scale.init()
Graphics.init()
Window.init()
for _, panel in ipairs(Client.UI.Panels:GetChildren()) do
	if panel:IsA("ModuleScript") then
		local ok, result = pcall(require, panel)
		if ok then
			Window.register(result)
		else
			warn("[Client] panel failed to load:", panel.Name, result)
		end
	end
end
HUD.init()
Requests.init()
VehicleController.init()
Effects.init()
Guide.init()
AmbientLife.init()
VehicleFX.init()
pcall(ChatTags.init)

-- World prompts that open menus (shops, exchange, HQ ...)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local panel = prompt:GetAttribute("OpenPanel")
	if panel then
		Window.open(panel, prompt:GetAttribute("OpenTab"))
	end
end)

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)

print("[DubaiSheikhTycoon] Client ready")
