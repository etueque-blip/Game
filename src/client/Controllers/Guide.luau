--!strict
-- "First Steps" guide: a short checklist that teaches the core loop, with a 3D
-- waypoint (glowing beam + marker) that leads the player to the next place to go.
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

local Guide = {}
local C = Theme.Colors
local F = Theme.Fonts

type Step = { text: string, done: () -> boolean, target: Vector3? }

local STEPS: { Step } = {
	{
		text = "Tap HUSTLE 25 times to earn cash",
		done = function()
			local s = Store.get("stats")
			return s ~= nil and s.clicks >= 25
		end,
	},
	{
		text = "Open UPGRADES and buy Money per Click",
		done = function()
			local u = Store.get("upgrades")
			return u ~= nil and u.clickValue >= 1
		end,
	},
	{
		text = "Buy Street Network (passive income)",
		done = function()
			local u = Store.get("upgrades")
			return u ~= nil and u.passive >= 1
		end,
	},
	{
		text = "Walk to your Hideout STASH and collect it",
		done = function()
			local s = Store.get("stats")
			return s ~= nil and s.collected > 0
		end,
		target = Layout.point("hideout", "stash"),
	},
	{
		text = "Put money in the bank at the ATM",
		done = function()
			return (Store.get("bank") or 0) > 0
		end,
		target = Layout.point("hideout", "atm"),
	},
	{
		text = "Reach Level 3, then PROMOTE in the Rank menu",
		done = function()
			return (Store.get("rank") or 1) >= 2
		end,
	},
}

local panel: Frame
local stepLabel: TextLabel
local counter: TextLabel
local distLabel: TextLabel
local current = 0
local marker: Part?
local beam: Beam?
local att0: Attachment?

local function clearWaypoint()
	if marker then
		marker:Destroy()
		marker = nil
	end
	if att0 then
		att0:Destroy()
		att0 = nil
	end
	beam = nil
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
		CFrame = CFrame.new(pos + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Parent = Workspace,
	})
	local top = Lib.new("Attachment", { Position = Vector3.new(0, 0, 0), Parent = m })
	local gui = Lib.new("BillboardGui", {
		Size = UDim2.fromOffset(90, 90),
		StudsOffsetWorldSpace = Vector3.new(0, 7, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Parent = m,
	})
	Lib.label({ Text = "▼", Font = F.heading, TextSize = 60, TextColor3 = C.goldLight, TextStrokeTransparency = 0.2, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = gui })
	Lib.new("PointLight", { Color = C.gold, Range = 14, Brightness = 2, Parent = m })
	marker = m
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local a = Lib.new("Attachment", { Name = "GuideAttachment", Position = Vector3.new(0, -2.5, 0), Parent = root })
		att0 = a
		beam = Lib.new("Beam", {
			Attachment0 = a,
			Attachment1 = top,
			Color = ColorSequence.new(C.goldLight),
			LightEmission = 1,
			LightInfluence = 0,
			Width0 = 0.6,
			Width1 = 0.6,
			FaceCamera = true,
			Segments = 12,
			CurveSize0 = 0,
			CurveSize1 = 0,
			Transparency = NumberSequence.new(0.35),
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			TextureSpeed = 2,
			TextureLength = 4,
			Parent = m,
		})
	end
end

local function refresh()
	local next = 0
	for i, step in ipairs(STEPS) do
		if not step.done() then
			next = i
			break
		end
	end
	if next == 0 then
		if panel.Visible then
			Sound.play("Sparkle")
			stepLabel.Text = "Basics complete! You're on your way up."
			counter.Text = "FIRST STEPS  6/6"
			clearWaypoint()
			task.delay(6, function()
				panel.Visible = false
			end)
		end
		current = 0
		return
	end
	if next ~= current then
		if current ~= 0 then
			Sound.play("Sparkle")
		end
		current = next
		local step = STEPS[next]
		stepLabel.Text = step.text
		counter.Text = string.format("FIRST STEPS  %d/%d", next - 1, #STEPS)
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
		Size = UDim2.fromOffset(300, 74),
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0.12,
		Parent = Root.layers.hud,
	}, { Lib.corner(12), Lib.stroke(C.gold, 1, 0.45), Lib.padding(12, 8) })
	counter = Lib.label({ Font = F.heading, TextSize = 12, TextColor3 = C.gold, Size = UDim2.new(1, 0, 0, 14), Parent = panel })
	stepLabel = Lib.label({ Font = F.bold, TextSize = 15, TextColor3 = C.text, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 36), Parent = panel })
	distLabel = Lib.label({ Font = F.body, TextSize = 12, TextColor3 = C.muted, Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 14), Parent = panel })

	for _, key in ipairs({ "stats", "upgrades", "bank", "rank" }) do
		Store.watch(key, function()
			refresh()
		end)
	end
	refresh()

	-- re-attach the beam after respawning
	Players.LocalPlayer.CharacterAdded:Connect(function()
		task.wait(1)
		local step = STEPS[current]
		if step and step.target then
			setWaypoint(step.target)
		end
	end)

	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		acc += dt
		if acc < 0.3 then
			return
		end
		acc = 0
		local step = STEPS[current]
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if step and step.target and root then
			distLabel.Text = "Follow the gold beam  •  " .. Format.distance((root.Position - step.target).Magnitude)
		else
			distLabel.Text = if Root.isMobile then "Drag the screen to look around" else "Hold right mouse button to look around"
		end
	end)
end

return Guide
