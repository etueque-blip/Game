--!strict
-- "First Steps" guide for beginners. Every step has an arrow:
--   * screen arrows that bounce over the exact button to press (HUSTLE, UPGRADES, RANK)
--   * world steps get a glowing gold beam + marker and a compass arrow at the top
--     of the screen that always points the way, with the distance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Lib = require(script.Parent.Parent.UI.Lib)
local Theme = require(script.Parent.Parent.UI.Theme)
local Root = require(script.Parent.Parent.UI.Root)
local Store = require(script.Parent.Parent.Store)
local Sound = require(script.Parent.Sound)
local HUD = require(script.Parent.HUD)
local Clicker = require(script.Parent.Clicker)
local Panels = require(script.Parent.Panels)

local Guide = {}
local C = Theme.Colors
local F = Theme.Fonts

type Step = {
	text: string,
	hint: string?,
	done: () -> boolean,
	target: Vector3?,
	gui: (() -> GuiObject?)?,
}

local function stats(): { [string]: number }
	return Store.get("stats") or {}
end
local function ups(): { [string]: number }
	return Store.get("upgrades") or {}
end
local function nav(id: string): () -> GuiObject?
	return function()
		if Panels.isOpen(id) then
			return nil
		end
		return HUD.navButtons[id]
	end
end
local hustle = function(): GuiObject?
	return Clicker.button
end

local STEPS: { Step } = {
	{
		text = "Open the gold DAILY REWARD chest",
		hint = "Follow the gold beam and press E (or tap)",
		done = function()
			local d = Store.get("daily")
			return d ~= nil and d.last > 0
		end,
		target = Layout.Plaza.daily,
	},
	{
		text = "Tap HUSTLE 25 times to earn cash",
		hint = "The big gold $ button",
		done = function()
			return (stats().clicks or 0) >= 25
		end,
		gui = hustle,
	},
	{
		text = "Open UPGRADES and buy Money per Click",
		hint = "More cash on every hustle",
		done = function()
			return (ups().clickValue or 0) >= 1
		end,
		gui = nav("upgrades"),
	},
	{
		text = "Buy Street Network (passive income)",
		hint = "It fills your Stash while you play",
		done = function()
			return (ups().passive or 0) >= 1
		end,
		gui = nav("upgrades"),
	},
	{
		text = "Collect your STASH inside the Hideout",
		hint = "Walk to the green safe and press E",
		done = function()
			return (stats().collected or 0) > 0
		end,
		target = Layout.point("hideout", "stash"),
	},
	{
		text = "Deposit cash at the ATM",
		hint = "Bank money is safe from the police",
		done = function()
			return (Store.get("bank") or 0) > 0
		end,
		target = Layout.point("hideout", "atm"),
	},
	{
		text = "Take a TAXI anywhere in the city",
		hint = "Fast travel from any yellow TAXI sign",
		done = function()
			return (stats().taxis or 0) > 0
		end,
		target = Layout.TaxiStands[1].pos,
	},
	{
		text = "Reach Level 3 and PROMOTE in the Rank menu",
		hint = "Earn XP by hustling and collecting money",
		done = function()
			return (Store.get("rank") or 1) >= 2
		end,
		gui = function()
			local nextNeeded = 3
			if (Store.get("level") or 1) >= nextNeeded then
				return nav("rank")()
			end
			return Clicker.button
		end,
	},
}

local panel: Frame
local stepLabel: TextLabel
local counter: TextLabel
local hintLabel: TextLabel
local current = 0
local finished = false
local marker: Part?
local att0: Attachment?
local uiArrow: Frame
local compass: Frame
local compassArrow: TextLabel
local compassDist: TextLabel

local function clearWaypoint()
	if marker then
		marker:Destroy()
		marker = nil
	end
	if att0 then
		att0:Destroy()
		att0 = nil
	end
end

local function setWaypoint(pos: Vector3)
	clearWaypoint()
	local m: Part = Lib.new("Part", {
		Name = "GuideMarker",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Size = Vector3.new(0.3, 7, 7),
		Shape = Enum.PartType.Cylinder,
		Color = C.gold,
		Material = Enum.Material.Neon,
		Transparency = 0.45,
		CFrame = CFrame.new(pos + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Parent = Workspace,
	})
	local top = Lib.new("Attachment", { Parent = m })
	local gui = Lib.new("BillboardGui", {
		Size = UDim2.fromOffset(100, 100),
		StudsOffsetWorldSpace = Vector3.new(0, 8, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Parent = m,
	})
	local arrow = Lib.label({ Text = "▼", Font = F.heading, TextSize = 70, TextColor3 = C.goldLight, TextStrokeTransparency = 0.2, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = gui })
	local _ = arrow
	Lib.new("PointLight", { Color = C.gold, Range = 16, Brightness = 2.5, Parent = m })
	marker = m
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local a = Lib.new("Attachment", { Name = "GuideAttachment", Position = Vector3.new(0, -2.5, 0), Parent = root })
		att0 = a
		Lib.new("Beam", {
			Attachment0 = a,
			Attachment1 = top,
			Color = ColorSequence.new(C.goldLight),
			LightEmission = 1,
			LightInfluence = 0,
			Width0 = 0.7,
			Width1 = 0.7,
			FaceCamera = true,
			Segments = 12,
			Transparency = NumberSequence.new(0.3),
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			TextureSpeed = 2,
			TextureLength = 4,
			Parent = m,
		})
	end
end

local function refresh()
	if finished then
		return
	end
	local nextStep = 0
	for i, step in ipairs(STEPS) do
		if not step.done() then
			nextStep = i
			break
		end
	end
	if nextStep == 0 then
		finished = true
		Sound.play("LevelUp")
		stepLabel.Text = "Basics complete! You're on your way to Godfather."
		hintLabel.Text = "Keep hustling, upgrading and ranking up."
		counter.Text = string.format("FIRST STEPS  %d/%d  ✓", #STEPS, #STEPS)
		clearWaypoint()
		uiArrow.Visible = false
		compass.Visible = false
		task.delay(8, function()
			Lib.tween(panel, 0.5, { BackgroundTransparency = 1 })
			task.wait(0.5)
			panel.Visible = false
		end)
		return
	end
	if nextStep ~= current then
		if current ~= 0 then
			Sound.play("Sparkle")
		end
		current = nextStep
		local step = STEPS[nextStep]
		stepLabel.Text = step.text
		hintLabel.Text = step.hint or ""
		counter.Text = string.format("FIRST STEPS  %d/%d", nextStep - 1, #STEPS)
		local scale = panel:FindFirstChildOfClass("UIScale")
		if scale then
			scale.Scale = 1.08
			Lib.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		if step.target then
			setWaypoint(step.target)
		else
			clearWaypoint()
		end
	end
end

function Guide.init()
	panel = Lib.new("Frame", {
		Name = "Guide",
		Position = UDim2.fromOffset(16, 154),
		Size = UDim2.fromOffset(300, 86),
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0.1,
		Parent = Root.layers.hud,
	}, { Lib.corner(12), Lib.stroke(C.gold, 1.4, 0.3), Lib.padding(12, 8), Lib.new("UIScale", {}) })
	counter = Lib.label({ Font = F.heading, TextSize = 12, TextColor3 = C.gold, Size = UDim2.new(1, 0, 0, 14), Parent = panel })
	stepLabel = Lib.label({ Font = F.bold, TextSize = 16, TextColor3 = C.text, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 40), Parent = panel })
	hintLabel = Lib.label({ Font = F.body, TextSize = 12, TextColor3 = C.muted, Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 16), Parent = panel })

	-- bouncing arrow that hovers over the button to press
	uiArrow = Lib.new("Frame", { Name = "GuideArrow", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(120, 70), BackgroundTransparency = 1, Visible = false, ZIndex = 45, Parent = Root.layers.effects })
	Lib.label({ Text = "TAP HERE", Font = F.heading, TextSize = 15, TextColor3 = C.goldLight, TextStrokeTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 18), ZIndex = 45, Parent = uiArrow })
	Lib.label({ Text = "▼", Font = F.heading, TextSize = 46, TextColor3 = C.gold, TextStrokeTransparency = 0.2, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 50), ZIndex = 45, Parent = uiArrow })

	-- compass for world targets
	compass = Lib.new("Frame", { Name = "GuideCompass", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58), Size = UDim2.fromOffset(120, 84), BackgroundTransparency = 1, Visible = false, Parent = Root.layers.hud })
	compassArrow = Lib.label({ Text = "▲", Font = F.heading, TextSize = 54, TextColor3 = C.goldLight, TextStrokeTransparency = 0.2, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(60, 30), Size = UDim2.fromOffset(60, 60), Parent = compass })
	compassDist = Lib.label({ Font = F.heading, TextSize = 15, TextColor3 = C.text, TextStrokeTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 18), Parent = compass })

	for _, key in ipairs({ "stats", "upgrades", "bank", "rank", "level", "daily" }) do
		Store.watch(key, function()
			refresh()
		end)
	end
	refresh()

	Players.LocalPlayer.CharacterAdded:Connect(function()
		task.wait(1)
		local step = STEPS[current]
		if step and step.target and not finished then
			setWaypoint(step.target)
		end
	end)

	local t = 0
	RunService.RenderStepped:Connect(function(dt)
		t += dt
		local step = STEPS[current]
		if finished or not step then
			return
		end
		-- screen arrow over the button
		local target = if step.gui then step.gui() else nil
		if target and target.Visible and target.AbsoluteSize.X > 0 then
			local p = (target.AbsolutePosition + Vector2.new(target.AbsoluteSize.X / 2, 0)) / Root.scale
			uiArrow.Position = UDim2.fromOffset(p.X, p.Y - 4 - math.abs(math.sin(t * 4)) * 14)
			uiArrow.Visible = true
		else
			uiArrow.Visible = false
		end
		-- compass toward world targets
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cam = Workspace.CurrentCamera
		if step.target and root and cam then
			local to = step.target - root.Position
			local flat = Vector3.new(to.X, 0, to.Z)
			local dist = flat.Magnitude
			if dist > 12 then
				local look = cam.CFrame.LookVector
				local fwd = Vector3.new(look.X, 0, look.Z)
				if fwd.Magnitude > 1e-3 and dist > 1e-3 then
					fwd = fwd.Unit
					local dir = flat.Unit
					local angle = math.atan2(fwd.X * dir.Z - fwd.Z * dir.X, fwd.X * dir.X + fwd.Z * dir.Z)
					compassArrow.Rotation = math.deg(angle)
				end
				compassDist.Text = Format.distance(dist)
				compass.Visible = true
			else
				compass.Visible = false
			end
		else
			compass.Visible = false
		end
	end)
end

return Guide
