--!strict
-- Physical money collection. Every tagged "CollectPoint" (safes, payroll windows, the
-- hideout stash, tribute boxes) gets a COLLECT prompt. Systems register a handler per kind;
-- money only ever moves into the wallet when the player is standing at the point.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Remote = require(script.Parent.Parent.Core.Remote)

local CollectService = {}

-- collect(player, id) -> (amount, message?, options?)
-- options.units = true when the amount is not money (e.g. Glimmer crates)
-- options.noWallet = true when the handler already moved the value elsewhere
export type Handler = (player: Player, id: string, anchor: BasePart) -> (number, string?, { [string]: any }?)

local handlers: { [string]: Handler } = {}
local State: any
local Economy: any
local Progression: any
local busy: { [Player]: boolean } = {}
local Services: any

function CollectService:Init(services: any)
	Services = services
	State = services.StateService
	Economy = services.EconomyService
	Progression = services.ProgressionService
end

function CollectService:Register(kind: string, handler: Handler)
	handlers[kind] = handler
end

function CollectService:Collect(player: Player, anchor: BasePart)
	local kind = anchor:GetAttribute("Kind")
	local id = anchor:GetAttribute("Id")
	if typeof(kind) ~= "string" or typeof(id) ~= "string" then
		return
	end
	local handler = handlers[kind]
	if not handler or busy[player] then
		return
	end
	if not Remote.near(player, anchor.Position, 12) then
		return
	end
	local d = State:Data(player)
	if not d then
		return
	end
	busy[player] = true
	local ok, amount, message, opts = pcall(handler, player, id, anchor)
	busy[player] = nil
	if not ok then
		warn("[CollectService] handler failed: " .. tostring(amount))
		return
	end
	local options = opts or {}
	if typeof(amount) ~= "number" or amount <= 0 then
		Remote.notify(player, message or "Nothing to collect yet.", "info")
		return
	end
	if options.units then
		Remote.event(player, "collect", { pos = anchor.Position, amount = amount, kind = kind, id = id, units = true })
		Remote.notify(player, message or string.format("Collected %d units", amount), "success")
		return
	end
	if not options.noWallet then
		Economy:AddCash(player, amount, "collect:" .. kind)
	end
	d.stats.collected += amount
	State:Mark(player, "stats")
	Progression:AddXp(player, Formulas.collectXp(amount), "collect")
	Remote.event(player, "collect", { pos = anchor.Position, amount = amount, kind = kind, id = id })
	Remote.notify(player, message or ("Collected " .. Format.money(amount)), "money")
end

local function setupAnchor(anchor: Instance)
	if not anchor:IsA("BasePart") or anchor:FindFirstChild("CollectPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CollectPrompt"
	prompt.ActionText = "COLLECT"
	local label = anchor:GetAttribute("Label")
	prompt.ObjectText = if typeof(label) == "string" then label else "Safe"
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt:SetAttribute("Collect", true)
	prompt.Parent = anchor
	prompt.Triggered:Connect(function(player: Player)
		CollectService:Collect(player, anchor :: BasePart)
	end)
end

function CollectService:Start()
	for _, a in ipairs(CollectionService:GetTagged("CollectPoint")) do
		setupAnchor(a)
	end
	CollectionService:GetInstanceAddedSignal("CollectPoint"):Connect(setupAnchor)

	-- Hideout stash: passive income from the Street Network upgrade.
	CollectService:Register("stash", function(player)
		Services.ClickerService:SettleStash(player)
		local d = State:Data(player)
		local amount = math.floor(d.stash.stored)
		if amount <= 0 then
			if d.upgrades.passive <= 0 then
				return 0, "Buy the Street Network upgrade to earn passive income here."
			end
			return 0, "Your stash is empty. Come back later!"
		end
		d.stash.stored -= amount
		State:Mark(player, "stash")
		return amount, "Stash collected: " .. Format.money(amount)
	end)
end

return CollectService
