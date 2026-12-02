--!strict
-- Root ScreenGuis with responsive scaling for PC, tablet and phone.
-- Each layer is a full-screen Frame with its own UIScale. The frame is sized 1/scale so
-- that after scaling it exactly covers the screen; children are laid out in "design" pixels.
-- Layers are never Active, so touches / mouse drags on empty space still reach the
-- camera and the movement thumbstick.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local Lib = require(script.Parent.Lib)

local Root = {}

Root.layers = {} :: { [string]: Frame }
Root.isMobile = false
Root.scale = 1

type Layer = { frame: Frame, scale: UIScale }
local layers: { Layer } = {}

local function makeGui(name: string, order: number): ScreenGui
	local player = Players.LocalPlayer
	return Lib.new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = order,
		Parent = player:WaitForChild("PlayerGui"),
	})
end

function Root.init()
	Root.isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local main = makeGui("MafiaEmpireUI", 10)
	local top = makeGui("MafiaEmpireOverlay", 20)
	Root.gui = main

	local function layer(gui: ScreenGui, name: string, z: number)
		local f: Frame = Lib.new("Frame", {
			Name = name,
			Active = false,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = z,
			Parent = gui,
		})
		local s: UIScale = Lib.new("UIScale", { Parent = f })
		Root.layers[name] = f
		table.insert(layers, { frame = f, scale = s })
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
		local s = math.clamp(math.min(vp.Y / 720, vp.X / 1280), 0.6, 1.3)
		Root.scale = s
		for _, l in ipairs(layers) do
			l.scale.Scale = s
			l.frame.Size = UDim2.fromScale(1 / s, 1 / s)
		end
	end
	rescale()
	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
end

-- Size of a layer in design pixels (what children lay out against)
function Root.canvasSize(): Vector2
	local gui = (Root :: any).gui :: ScreenGui?
	if gui and gui.AbsoluteSize.X > 0 then
		return gui.AbsoluteSize / Root.scale
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	return vp / Root.scale
end

return Root
