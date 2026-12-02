--!nocheck
-- Boots server + client headlessly with a mid-game player, opens menus and
-- exports the live PlayerGui tree (positions, sizes, colours, text, layouts)
-- to JSON for tests/render/ui_render.js to draw in a browser.
-- Run from the repo root:  lune run tests/ui_dump > ui.json

local serde = require("@lune/serde")
local process = require("@lune/process")
local task = require("@lune/task")
local roblox = require("@lune/roblox")
local Runtime = require("./runtime")

local Vector2 = roblox.Vector2

local function color(c)
	return { c.R, c.G, c.B }
end

local function udim2(u)
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end

local TEXT_CLASSES = { TextLabel = true, TextButton = true, TextBox = true }

local models = {}

local function exportModel(vp, model)
	local key = model:GetAttribute("VehicleId") or model.Name
	if models[key] then
		return key
	end
	local cf, extents = model:GetBoundingBox()
	local parts = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.99 then
			local shape = "Block"
			if d:IsA("WedgePart") then
				shape = "Wedge"
			elseif d:IsA("Part") then
				shape = d.Shape.Name
			end
			local c = d.Color
			table.insert(parts, {
				cf = { d.CFrame:GetComponents() },
				size = { d.Size.X, d.Size.Y, d.Size.Z },
				shape = shape,
				color = { c.R, c.G, c.B },
				material = d.Material.Name,
				t = d.Transparency,
				refl = d.Reflectance,
				name = d.Name,
				path = d:GetFullName(),
			})
		end
	end
	models[key] = {
		center = { cf.Position.X, cf.Position.Y, cf.Position.Z },
		radius = math.max(extents.X, extents.Y, extents.Z) * 1.35,
		fov = 38,
		parts = parts,
	}
	_ = vp
	return key
end

local function serialize(inst)
	local node = { class = inst.ClassName, name = inst.Name, children = {} }
	local cls = inst.ClassName
	if inst:IsA("GuiObject") then
		node.visible = inst.Visible
		node.size = udim2(inst.Size)
		node.pos = udim2(inst.Position)
		node.anchor = { inst.AnchorPoint.X, inst.AnchorPoint.Y }
		node.bg = color(inst.BackgroundColor3)
		node.bgT = inst.BackgroundTransparency
		node.z = inst.ZIndex
		node.order = inst.LayoutOrder
		node.auto = inst.AutomaticSize.Name
		node.clip = inst.ClipsDescendants
		node.rot = inst.Rotation
		if TEXT_CLASSES[cls] then
			node.text = inst.Text
			node.textColor = color(inst.TextColor3)
			node.textSize = inst.TextSize
			node.font = inst:GetAttribute("__font") or "BuilderSansMedium"
			node.xAlign = inst.TextXAlignment.Name
			node.yAlign = inst.TextYAlignment.Name
			node.scaled = inst.TextScaled
			node.wrapped = inst.TextWrapped
			node.rich = inst.RichText
			node.textT = inst.TextTransparency
			node.strokeT = inst.TextStrokeTransparency
			node.truncate = inst.TextTruncate.Name
			if cls == "TextBox" then
				node.placeholder = inst.PlaceholderText
			end
		end
		if cls == "ViewportFrame" then
			local model = inst:FindFirstChildOfClass("Model")
			node.model = model and exportModel(inst, model) or nil
		end
	elseif cls == "ScreenGui" then
		node.enabled = inst.Enabled
		node.order = inst.DisplayOrder
		node.ignoreInset = inst.IgnoreGuiInset
	elseif cls == "UIListLayout" then
		node.dir = inst.FillDirection.Name
		node.padding = { inst.Padding.Scale, inst.Padding.Offset }
		node.hAlign = inst.HorizontalAlignment.Name
		node.vAlign = inst.VerticalAlignment.Name
	elseif cls == "UIGridLayout" then
		node.cell = udim2(inst.CellSize)
		node.cellPad = udim2(inst.CellPadding)
	elseif cls == "UIPadding" then
		node.pad = { inst.PaddingLeft.Offset, inst.PaddingTop.Offset, inst.PaddingRight.Offset, inst.PaddingBottom.Offset }
	elseif cls == "UICorner" then
		node.radius = inst.CornerRadius.Offset
	elseif cls == "UIStroke" then
		node.strokeColor = color(inst.Color)
		node.thickness = inst.Thickness
		node.transparency = inst.Transparency
		node.mode = inst.ApplyStrokeMode.Name
	elseif cls == "UIGradient" then
		node.enabled = inst.Enabled
		node.rotation = inst.Rotation
		local keys = {}
		for _, k in ipairs(inst.Color.Keypoints) do
			table.insert(keys, { k.Time, k.Value.R, k.Value.G, k.Value.B })
		end
		node.keys = keys
		local tkeys = {}
		for _, k in ipairs(inst.Transparency.Keypoints) do
			table.insert(tkeys, { k.Time, k.Value })
		end
		node.tkeys = tkeys
	elseif cls == "UIScale" then
		node.scale = inst.Scale
	elseif cls == "UITextSizeConstraint" then
		node.maxText = inst.MaxTextSize
	else
		return nil
	end
	for _, child in ipairs(inst:GetChildren()) do
		local c = serialize(child)
		if c then
			table.insert(node.children, c)
		end
	end
	return node
end

local function main()
	local tree = Runtime.mountProject(".")
	local game = Runtime.game
	Runtime.run(tree.server.Main)
	task.wait(1)
	local Registry = Runtime.requireModule(tree.server.Registry)
	local player = Runtime.addPlayer(7007, "DubaiSheikh")
	Runtime.localPlayer = player
	task.wait(2.5)
	local profile = Registry.PlayerState.get(player)
	-- a convincing mid-game empire
	profile.data.cash = 48_600_000
	task.wait(2)
	local act = function(name, payload)
		task.wait(0.09)
		return Runtime.invokeHandlers.Action(player, name, payload or {})
	end
	for slot = 2, 5 do
		act("SurveySlot", { slot = slot })
	end
	for _ = 1, 4 do
		act("BuyTank")
	end
	act("BuyRefinery")
	act("BuyRefinery")
	act("BuyPortTerminal")
	act("BuyFleet", { id = "xl" })
	act("BuyFleet", { id = "coastal" })
	for _, id in ipairs({ "realestate", "hotels", "malls" }) do
		act("BuyBusiness", { id = id })
		act("UpgradeBusiness", { id = id, count = 10 })
	end
	for _, id in ipairs({ "basic", "basic", "advanced", "industrial", "mega" }) do
		act("BuyExtractor", { id = id })
	end
	act("ClickUpgrade")
	act("ClickUpgrade")
	act("ClickUpgrade")
	act("BuyProperty", { id = "villa" })
	act("BuyVehicle", { id = "falcon" })
	act("BuyVehicle", { id = "tempesta" })
	act("BuyBoost", { id = "x2" })
	act("ActivateBoost", { id = "x2" })
	for _, role in ipairs({ "workers", "workers", "workers", "engineers", "security" }) do
		act("Hire", { role = role })
	end
	task.wait(13)
	for slot = 1, 5 do
		act("BuildRig", { slot = slot })
		act("UpgradeRig", { slot = slot })
		act("UpgradeRig", { slot = slot })
		act("BuildPipeline", { slot = slot })
	end
	act("AcceptContract", { id = profile.data.contracts.offers[1].id })
	profile.data.cash = 31_250_000
	task.wait(3)

	local remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")
	Runtime.clientBridge = function(name, ...)
		local remote = remotes:FindFirstChild(name)
		if remote then
			remote.OnClientEvent:Fire(...)
		end
	end
	Runtime.isServer = false
	local camera = Runtime.workspace.CurrentCamera
	camera.ViewportSize = Vector2.new(1280, 720)
	Runtime.run(tree.client.Main)
	task.wait(0.5)
	Registry.PlayerState.flush(profile)
	remotes.Global.OnClientEvent:Fire({
		market = Registry.GlobalState.get("market"),
		events = Registry.GlobalState.get("events"),
		challenge = Registry.GlobalState.get("challenge"),
		leaderboard = Registry.GlobalState.get("leaderboard"),
		social = Registry.GlobalState.get("social"),
	}, true)
	task.wait(1.5)
	local Window = Runtime.requireModule(tree.client.UI.Window)
	local out = {}
	local RunService = game:GetService("RunService")
	local function capture(name)
		Window.refresh()
		task.wait(0.3)
		-- advance per-frame UI (rolling money counter, previews)
		for _ = 1, 3 do
			Runtime.signalOf(RunService, "RenderStepped"):Fire(1)
		end
		local guis = {}
		for _, g in ipairs(player.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") then
				table.insert(guis, serialize(g))
			end
		end
		out[name] = { viewport = { camera.ViewportSize.X, camera.ViewportSize.Y }, guis = guis }
	end
	remotes.Notify.OnClientEvent:Fire("🛢️ GUSHER! Site 2 is producing 3x oil for 60 seconds!", "success")
	remotes.Notify.OnClientEvent:Fire("💸 DOUBLE MONEY RUSH! x2 click & pump income for 3m 00s - start clicking!", "rare")
	capture("hud")
	local shots = {
		{ "panel_oil", "oil", "fields" },
		{ "panel_shop_cars", "shop", "car" },
		{ "panel_shop_properties", "shop", "properties" },
		{ "panel_business", "business", "list" },
		{ "panel_clicker", "clicker", "extractors" },
		{ "panel_market", "market", "trade" },
		{ "panel_dashboard", "dashboard", "overview" },
		{ "panel_settings", "settings", "graphics" },
		{ "panel_goals", "goals", "missions" },
	}
	for _, s in ipairs(shots) do
		Window.open(s[2], s[3])
		task.wait(0.4)
		capture(s[1])
	end
	Window.close()
	-- phone landscape layout
	camera.ViewportSize = Vector2.new(844, 390)
	Runtime.signalOf(camera, "prop:ViewportSize"):Fire()
	task.wait(0.5)
	capture("hud_phone")
	Window.open("clicker", "power")
	task.wait(0.4)
	capture("panel_phone")
	out.models = models
	print("@@UI@@" .. serde.encode("json", out))
	process.exit(0)
end

local ok, err = pcall(main)
if not ok then
	print("UI DUMP FAILED: " .. tostring(err))
	process.exit(1)
end
