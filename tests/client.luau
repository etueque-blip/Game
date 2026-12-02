-- Client smoke test: boots server + client, builds the HUD, clicks HUSTLE, opens every panel.
local Runtime = require("./harness/Runtime")
local T = require("./harness/T")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local tree = Runtime.mountProject((process.cwd:gsub("/$", "")))
Runtime.runScript(tree.server.Main)
Runtime.advance(0.5)

local player = Runtime.addPlayer("Carla")
Runtime.localPlayer = player
Runtime.Players.LocalPlayer = player
local pg = roblox.Instance.new("Folder")
pg.Name = "PlayerGui"
player.PlayerGui = Runtime.wrap(pg)
local cam = roblox.Instance.new("Camera")
cam.Parent = Runtime.Workspace
Runtime.Workspace.CurrentCamera = cam

Runtime.runScript(tree.client.Main)
for _ = 1, 10 do
	Runtime.pumpClient()
	Runtime.advance(0.2)
end
Runtime.pumpClient()

local function find(root, name)
	for _, d in ipairs(root:GetDescendants()) do
		if d.Name == name then return d end
	end
end
T.section("hud")
T.check(find(pg, "Money") ~= nil, "money panel built")
T.check(find(pg, "Nav") ~= nil, "nav bar built")
local hustle = find(pg, "Hustle")
T.check(hustle ~= nil, "hustle button built")
T.check(find(pg, "Guide") ~= nil, "first steps guide built")
local hud = find(pg, "hud")
T.check(hud ~= nil and not hud.Active, "hud layer does not capture input")
T.check(Runtime.Workspace:FindFirstChild("GuideMarker") ~= nil, "guide waypoint to the daily chest")

local Panels
T.section("click via UI")
local State = Runtime.require(tree.server.Services.StateService)
local d = State:Data(player)
for _ = 1, 10 do
	Runtime.eventOf(hustle, "Activated"):Fire()
	Runtime.advance(0.15)
	Runtime.pumpClient()
end
T.check(d.cash > 0, "UI clicks reached the server: $" .. d.cash)
d.stats.clicks = 30
d.upgrades.clickValue = 1
d.upgrades.passive = 1
State:Mark(player, "stats")
State:Mark(player, "upgrades")
Runtime.advance(0.3)
Runtime.pumpClient()
Runtime.advance(0.3)
T.check(Runtime.Workspace:FindFirstChild("GuideMarker") ~= nil, "guide waypoint still shown")
T.check(find(pg, "GuideArrow") ~= nil and find(pg, "GuideCompass") ~= nil, "guide arrows built")
Panels = Runtime.require(tree.client.Controllers.Panels)
Panels.open("taxi", "plaza")
Runtime.advance(0.3)
T.check(find(pg, "Panel_taxi") ~= nil, "taxi panel opens")
Panels.close()

T.section("panels")
Panels = Runtime.require(tree.client.Controllers.Panels)
for _, id in ipairs({ "upgrades", "rank", "atm" }) do
	Panels.open(id)
	Runtime.advance(0.3)
	Runtime.pumpClient()
	T.check(find(pg, "Panel_" .. id) ~= nil, "panel opens: " .. id)
end
Panels.close()
Runtime.advance(0.3)

T.section("effects")
local Economy = Runtime.require(tree.server.Services.EconomyService)
local Progression = Runtime.require(tree.server.Services.ProgressionService)
Economy:AddCash(player, 1e6)
Progression:AddXp(player, 3000)
Runtime.pumpClient()
Runtime.advance(1)
Runtime.request(player, "Promote")
Runtime.pumpClient()
Runtime.advance(5)
Runtime.pumpClient()
T.check(d.rank == 2, "promoted during client test")

local ok = T.summary(Runtime)
process.exit(if ok then 0 else 1)
