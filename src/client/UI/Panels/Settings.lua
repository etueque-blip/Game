-- Settings: graphics quality, sound, spawn point and controls.

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Kit = require(UI.Kit)
local State = require(UI.Parent.State)
local Graphics = require(UI.Parent.Controllers.Graphics)

local QUALITY = {
	{ id = "auto", label = "Auto", desc = "Picks the best level for your device." },
	{ id = "low", label = "Low", desc = "Max FPS for older phones: no shadows, minimal effects and traffic." },
	{ id = "medium", label = "Medium", desc = "Balanced for most phones and tablets." },
	{ id = "high", label = "High", desc = "Shadows, bloom, city lights and busy traffic." },
	{ id = "ultra", label = "Ultra", desc = "Everything maxed, for gaming PCs. Not recommended on mobile." },
}

local function buildGraphics(container)
	local scroll = Kit.scroll(container)
	local current = Kit.item(scroll, { order = 0, icon = "🖥️", title = "", buttons = 0, height = 76 })
	local cards = {}
	for i, q in ipairs(QUALITY) do
		cards[q.id] = Kit.item(scroll, {
			order = i,
			icon = q.id == "ultra" and "💎" or "🎚️",
			title = q.label,
			desc = q.desc,
			button = "Select",
			height = 76,
			onClick = function()
				State.act("SetSetting", { key = "graphics", value = q.id }, true)
				Graphics.setPreference(q.id)
			end,
		})
	end
	Kit.text(scroll, "Tip: Roblox's own graphics slider (Esc → Settings) also affects detail and draw distance.", 13, Theme.muted, Theme.font, { LayoutOrder = 20 })
	return function()
		local pref = Graphics.preference()
		local level = Graphics.level()
		current.title.Text = "Graphics quality: " .. string.upper(level)
		current.desc.Text = pref == "auto" and ("Auto-detected for this " .. Graphics.deviceName()) or "Manually selected"
		current.info.Text = Graphics.isMobile() and "📱 Mobile device: Auto never chooses Ultra" or ""
		for _, q in ipairs(QUALITY) do
			local selected = pref == q.id
			Kit.setButton(cards[q.id].button, selected and "✓ Selected" or "Select", not selected)
			cards[q.id].info.Text = (q.id == "ultra" and Graphics.isMobile()) and "⚠️ May overheat or lag on phones" or ""
			cards[q.id].info.TextColor3 = Theme.orange
		end
	end
end

local function buildGeneral(container)
	local scroll = Kit.scroll(container)
	local sfx = Kit.item(scroll, {
		order = 1,
		icon = "🔊",
		title = "Sound effects",
		desc = "Clicks, cash, engines and notifications.",
		button = "Toggle",
		onClick = function()
			State.act("SetSetting", { key = "sfx", value = not State.data.settings.sfx }, true)
		end,
	})
	local spawn = Kit.item(scroll, {
		order = 2,
		icon = "📍",
		title = "Spawn location",
		desc = "Where you appear when you join or respawn.",
		button = "Change",
		onClick = function()
			local order = { "plot", "mansion", "city" }
			local i = table.find(order, State.data.settings.spawnAt) or 1
			State.act("SetSetting", { key = "spawnAt", value = order[(i % #order) + 1] }, true)
		end,
	})
	Kit.header(scroll, "🎮 Controls", 3)
	Kit.text(scroll, table.concat({
		"<b>PC</b>: WASD walk/drive · E interact · C extract oil · 1-9, 0, -, = open menus · E/Q climb & descend in aircraft · Space exits vehicles",
		"<b>Mobile & tablet</b>: thumbstick to move/drive · tap EXTRACT OIL · tap prompts · on-screen ▲▼ buttons in aircraft",
		"<b>Console</b>: left stick · RT/LT throttle · R2 extract oil on foot · Y focuses the menu · B closes windows · R1/L1 climb/descend",
	}, "\n"), 14, Theme.text, Theme.font, { LayoutOrder = 4, AutomaticSize = Enum.AutomaticSize.Y })
	return function()
		local data = State.data
		if not data then
			return
		end
		sfx.info.Text = data.settings.sfx and "On" or "Off"
		Kit.setButton(sfx.button, data.settings.sfx and "Turn off" or "Turn on", true)
		local names = { plot = "My oil field", mansion = "My mansion (if owned)", city = "Downtown Dubai" }
		spawn.info.Text = names[data.settings.spawnAt] or data.settings.spawnAt
	end
end

return {
	id = "settings",
	title = "Settings",
	icon = "⚙️",
	tabs = {
		{ id = "graphics", label = "Graphics", build = buildGraphics },
		{ id = "general", label = "Sound & Controls", build = buildGeneral },
	},
}
