--!strict
-- Creates ProximityPrompts on "UIPrompt" anchors (ATMs, dealership, markets, ...).
-- Triggering one opens a client menu; every action inside that menu is validated
-- on the server again (including the player's distance to the spot).
local CollectionService = game:GetService("CollectionService")

local PromptService = {}

-- Only menus that are fully implemented get prompts.
PromptService.Enabled = {
	atm = true,
	taxi = true,
} :: { [string]: boolean }

local function setup(anchor: Instance)
	if not anchor:IsA("BasePart") or anchor:FindFirstChild("UIPrompt") then
		return
	end
	local ui = anchor:GetAttribute("UI")
	if typeof(ui) ~= "string" or not PromptService.Enabled[ui] then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "UIPrompt"
	local action = anchor:GetAttribute("Action")
	local object = anchor:GetAttribute("Object")
	local radius = anchor:GetAttribute("Radius")
	prompt.ActionText = if typeof(action) == "string" then action else "Open"
	prompt.ObjectText = if typeof(object) == "string" then object else ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = if typeof(radius) == "number" then radius else 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt:SetAttribute("UI", ui)
	prompt:SetAttribute("Id", anchor:GetAttribute("Id"))
	prompt.Parent = anchor
end

function PromptService:Enable(ui: string)
	PromptService.Enabled[ui] = true
	for _, a in ipairs(CollectionService:GetTagged("UIPrompt")) do
		setup(a)
	end
end

-- Attach a UI prompt to an arbitrary part (e.g. an NPC's root part).
function PromptService:Attach(part: BasePart, ui: string, id: string, action: string, object: string, radius: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "UIPrompt"
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = radius or 9
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt:SetAttribute("UI", ui)
	prompt:SetAttribute("Id", id)
	prompt.Parent = part
	return prompt
end

function PromptService:Start()
	for _, a in ipairs(CollectionService:GetTagged("UIPrompt")) do
		setup(a)
	end
	CollectionService:GetInstanceAddedSignal("UIPrompt"):Connect(setup)
end

return PromptService
