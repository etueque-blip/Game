--!strict
-- Root ScreenGuis with responsive scaling for PC, tablet and phone.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local Lib = require(script.Parent.Lib)

local Root = {}

Root.layers = {} :: { [string]: Frame }
Root.isMobile = false
Root.scale = 1

local function makeGui(name: string, order: number): ScreenGui
	local player = Players.LocalPlayer
	local gui = Lib.new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = order,
		Parent = player:WaitForChild("PlayerGui"),
	})
	return gui
end

function Root.init()
	Root.isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local main = makeGui("MafiaEmpireUI", 10)
	local top = makeGui("MafiaEmpireOverlay", 20)
	local scaleMain = Lib.new("UIScale", { Parent = main })
	local scaleTop = Lib.new("UIScale", { Parent = top })

	local function layer(gui: ScreenGui, name: string, z: number): Frame
		local f = Lib.new("Frame", {
			Name = name,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = z,
			Parent = gui,
		})
		Root.layers[name] = f
		return f
	end
	layer(main, "world", 1)
	layer(main, "hud", 2)
	layer(main, "panels", 3)
	layer(main, "dialogs", 4)
	layer(top, "effects", 5)
	layer(top, "toasts", 6)

	local function rescale()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize
		local s = math.clamp(math.min(vp.Y / 760, vp.X / 1280), 0.55, 1.25)
		Root.scale = s
		scaleMain.Scale = s
		scaleTop.Scale = s
	end
	rescale()
	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
end

-- Size of the scaled canvas in "design" pixels
function Root.canvasSize(): Vector2
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	return vp / Root.scale
end

return Root
