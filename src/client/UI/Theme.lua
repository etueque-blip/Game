-- Visual theme: dark navy glass with Dubai gold accents.

local Theme = {
	bg = Color3.fromRGB(12, 14, 22),
	panel = Color3.fromRGB(18, 21, 32),
	card = Color3.fromRGB(27, 31, 46),
	cardHover = Color3.fromRGB(36, 41, 60),
	stroke = Color3.fromRGB(60, 66, 92),
	gold = Color3.fromRGB(238, 196, 84),
	goldDark = Color3.fromRGB(160, 120, 40),
	green = Color3.fromRGB(70, 205, 120),
	red = Color3.fromRGB(232, 82, 82),
	blue = Color3.fromRGB(80, 160, 255),
	purple = Color3.fromRGB(170, 110, 255),
	orange = Color3.fromRGB(255, 150, 50),
	text = Color3.fromRGB(242, 242, 247),
	muted = Color3.fromRGB(150, 156, 176),
	dim = Color3.fromRGB(95, 100, 120),
	disabled = Color3.fromRGB(58, 62, 78),

	font = Enum.Font.GothamMedium,
	bold = Enum.Font.GothamBold,
	black = Enum.Font.GothamBlack,

	corner = 10,
}

Theme.kindColors = {
	info = Theme.blue,
	success = Theme.green,
	error = Theme.red,
	warning = Theme.orange,
	event = Theme.purple,
	market = Theme.gold,
	rare = Color3.fromRGB(255, 90, 200),
	rank = Theme.gold,
}

return Theme
