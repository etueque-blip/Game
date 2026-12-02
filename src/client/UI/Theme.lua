-- Visual theme: black lacquer with Dubai gold accents.

local Theme = {
	bg = Color3.fromRGB(8, 8, 10),
	panel = Color3.fromRGB(15, 14, 13),
	card = Color3.fromRGB(26, 24, 21),
	cardHover = Color3.fromRGB(42, 38, 31),
	stroke = Color3.fromRGB(78, 66, 42),
	gold = Color3.fromRGB(232, 190, 92),
	goldBright = Color3.fromRGB(255, 222, 140),
	goldDark = Color3.fromRGB(150, 108, 38),
	green = Color3.fromRGB(80, 215, 130),
	red = Color3.fromRGB(232, 86, 80),
	blue = Color3.fromRGB(96, 170, 255),
	purple = Color3.fromRGB(180, 125, 255),
	orange = Color3.fromRGB(255, 156, 60),
	text = Color3.fromRGB(246, 241, 230),
	muted = Color3.fromRGB(170, 160, 142),
	dim = Color3.fromRGB(105, 98, 86),
	disabled = Color3.fromRGB(46, 44, 40),

	font = Enum.Font.BuilderSansMedium,
	bold = Enum.Font.BuilderSansBold,
	black = Enum.Font.BuilderSansExtraBold,
	luxury = Enum.Font.Bodoni, -- titles
	numbers = Enum.Font.Michroma, -- money counters

	corner = 10,
}

Theme.kindColors = {
	info = Theme.blue,
	success = Theme.green,
	error = Theme.red,
	warning = Theme.orange,
	event = Theme.purple,
	market = Theme.gold,
	rare = Color3.fromRGB(255, 96, 200),
	rank = Theme.gold,
}

-- Gold sheen used on primary buttons and highlights
Theme.goldSequence = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 160)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(236, 192, 96)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 126, 44)),
})

-- Subtle dark panel gradient
Theme.panelSequence = ColorSequence.new(Color3.fromRGB(30, 27, 22), Color3.fromRGB(10, 10, 11))

return Theme
