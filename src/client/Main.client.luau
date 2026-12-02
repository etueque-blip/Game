--!strict
-- MAFIA EMPIRE client bootstrap.
local Store = require(script.Parent.Store)
local Root = require(script.Parent.UI.Root)
local Lib = require(script.Parent.UI.Lib)
local Sound = require(script.Parent.Controllers.Sound)
local Notify = require(script.Parent.Controllers.Notify)
local Effects = require(script.Parent.Controllers.Effects)
local HUD = require(script.Parent.Controllers.HUD)
local Clicker = require(script.Parent.Controllers.Clicker)
local Panels = require(script.Parent.Controllers.Panels)
local World = require(script.Parent.Controllers.World)
local Guide = require(script.Parent.Controllers.Guide)

Sound.init()
Lib.setSoundHook(Sound.play)
Root.init()
Store.init()
Notify.init()
Effects.init()
Panels.init()

Panels.register("upgrades", require(script.Parent.Panels.Upgrades) :: any)
Panels.register("rank", require(script.Parent.Panels.Rank) :: any)
Panels.register("atm", require(script.Parent.Panels.ATM) :: any)
Panels.register("taxi", require(script.Parent.Panels.Taxi) :: any)

local function start()
	HUD.init()
	Clicker.init()
	World.init()
	Guide.init()
	HUD.setNavHandler(function(id)
		Panels.toggle(id)
	end)
	HUD.addNav({ id = "upgrades", label = "Upgrades", icon = "$" }, 1)
	HUD.addNav({ id = "rank", label = "Rank", icon = "★" }, 2)
	Notify.show("Welcome to Mafia Empire! Hit HUSTLE to earn your first dollars.", "gold")
	if Root.isMobile then
		Notify.show("Move with the left thumbstick. Drag anywhere else to look around.", "info")
	else
		Notify.show("Move with WASD. Hold RIGHT mouse button to look around, scroll to zoom. Shift = mouse lock.", "info")
	end
end

if Store.isReady then
	start()
else
	Store.Ready:Once(start)
end
