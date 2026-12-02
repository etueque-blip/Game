-- Step-by-step objective guide for new tycoons with a beam pointing to the
-- next physical goal. Steps are derived from the player's live state.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ranks = require(Shared.Config.Ranks)
local Locations = require(Shared.Locations)
local Format = require(Shared.Format)

local UI = script.Parent.Parent.UI
local HUD = require(UI.HUD)
local State = require(script.Parent.Parent.State)

local Guide = {}

local player = Players.LocalPlayer
local beam, targetPart, targetAttachment

local function rigPosition(slot: number): Vector3?
	local plotIndex = State.calc and State.calc.plotIndex
	if not plotIndex then
		return nil
	end
	return (Locations.plotCFrame(plotIndex) * CFrame.new(Locations.PlotLayout.rigs[slot])).Position
end

-- Returns title, body, world target (optional)
local function currentStep()
	local data, calc = State.data, State.calc
	if not data then
		return nil
	end
	local rigs = data.rigs
	local anyPipeline = false
	for _, rig in ipairs(rigs) do
		if rig.pipeline then
			anyPipeline = true
		end
	end
	if not anyPipeline and data.stats.collect == 0 then
		return "Step 1 · Collect your oil", "Walk to your Starter Pumpjack at Site 1 and press E (or tap the prompt) to move its oil into storage.", rigPosition(1)
	end
	if not anyPipeline then
		return "Step 2 · Automate with a pipeline", "Open 🛢️ Oil → Oil Fields and build a pipeline for Site 1. Oil then flows into storage automatically.", nil
	end
	if rigs[2].rarity == "" then
		return "Step 3 · Discover new oil", "Survey Site 2 (Oil → Oil Fields, or walk to the orange flag). Rare fields produce much more!", rigPosition(2)
	end
	if rigs[2].tier == 0 then
		return "Step 4 · Build a second rig", "Build a Starter Pumpjack on Site 2 to double your production.", rigPosition(2)
	end
	if data.refineries == 0 then
		return "Step 5 · Refine your crude", "Build a refinery (Oil → Facilities). Refined fuel sells for 65% more than crude.", nil
	end
	local trucks = 0
	for _, n in pairs(data.fleet) do
		trucks += n
	end
	if trucks < 2 then
		return "Step 6 · Expand your fleet", "Buy another truck (Oil → Fleet) so your oil reaches buyers faster.", nil
	end
	if calc.daily and calc.daily.canClaim then
		return "Daily reward ready!", "Open 🎯 Goals and claim your daily login reward.", nil
	end
	if #data.contracts.active == 0 and data.stats.contracts == 0 then
		return "Step 7 · Sign a contract", "Open 📈 Market → Contracts and accept an offer. Contracts pay premium prices!", nil
	end
	local nextRank = Ranks.List[data.rank + 1]
	if data.rank == 1 and nextRank then
		return "Goal · " .. nextRank.name, string.format("Reach %s net worth (%s now). Keep upgrading rigs, tanks and technology!", Format.money(nextRank.netWorth), Format.money(calc.netWorth)), nil
	end
	local ownsBusiness = false
	for _, level in pairs(data.businesses) do
		if level > 0 then
			ownsBusiness = true
		end
	end
	if not ownsBusiness then
		return "Goal · Diversify", "Buy Dubai Real Estate Group in the 🏢 Business menu for passive income.", nil
	end
	local ownsMansion = false
	for id in pairs(data.properties) do
		if id == "villa" or id == "hills" or id == "palmsig" or id == "palace" then
			ownsMansion = true
		end
	end
	if not ownsMansion then
		return "Goal · Live like a Sheikh", "Buy your first mansion on the Palm (💎 Shop → Properties), then visit it from 🗺️ Travel.", nil
	end
	if nextRank then
		return "Goal · " .. nextRank.name, string.format("Reach %s net worth. Now: %s", Format.money(nextRank.netWorth), Format.money(calc.netWorth)), nil
	end
	return nil
end

local function setBeam(target: Vector3?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not target or not root then
		beam.Enabled = false
		return
	end
	local rootAttachment = root:FindFirstChild("GuideAttachment")
	if not rootAttachment then
		rootAttachment = Instance.new("Attachment")
		rootAttachment.Name = "GuideAttachment"
		rootAttachment.Parent = root
	end
	beam.Attachment0 = rootAttachment :: Attachment
	targetPart.CFrame = CFrame.new(target + Vector3.new(0, 4, 0))
	beam.Enabled = (root.Position - target).Magnitude > 25
end

function Guide.init()
	targetPart = Instance.new("Part")
	targetPart.Name = "GuideTarget"
	targetPart.Anchored = true
	targetPart.CanCollide = false
	targetPart.CanQuery = false
	targetPart.Transparency = 1
	targetPart.Size = Vector3.new(1, 1, 1)
	targetPart.Parent = Workspace
	targetAttachment = Instance.new("Attachment")
	targetAttachment.Parent = targetPart
	beam = Instance.new("Beam")
	beam.Attachment1 = targetAttachment
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 210, 80))
	beam.Width0 = 0.8
	beam.Width1 = 0.8
	beam.LightEmission = 1
	beam.FaceCamera = true
	beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureSpeed = 2
	beam.Enabled = false
	beam.Parent = targetPart

	HUD.guideUpdate = function(widget)
		local title, body, target = currentStep()
		if not title then
			widget.frame.Visible = false
			setBeam(nil)
			return
		end
		widget.frame.Visible = true
		widget.title.Text = "🧭 " .. title
		widget.body.Text = body
		setBeam(target)
	end
end

return Guide
