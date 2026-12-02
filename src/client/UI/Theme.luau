--!strict
-- Premium mafia theme: black / dark grey / gold.
local Theme = {}

Theme.Colors = {
	bg = Color3.fromRGB(10, 10, 12),
	panel = Color3.fromRGB(20, 20, 23),
	panel2 = Color3.fromRGB(30, 30, 34),
	panel3 = Color3.fromRGB(42, 42, 47),
	line = Color3.fromRGB(60, 56, 46),
	gold = Color3.fromRGB(212, 175, 55),
	goldLight = Color3.fromRGB(245, 215, 120),
	goldDark = Color3.fromRGB(140, 108, 30),
	text = Color3.fromRGB(240, 236, 226),
	muted = Color3.fromRGB(150, 146, 138),
	green = Color3.fromRGB(70, 210, 120),
	greenDark = Color3.fromRGB(30, 120, 70),
	red = Color3.fromRGB(225, 70, 70),
	blue = Color3.fromRGB(90, 150, 255),
	purple = Color3.fromRGB(170, 110, 255),
	police = Color3.fromRGB(60, 110, 230),
}

Theme.Fonts = {
	title = Enum.Font.Garamond,
	heading = Enum.Font.GothamBlack,
	bold = Enum.Font.GothamBold,
	body = Enum.Font.GothamMedium,
	number = Enum.Font.GothamBlack,
}

Theme.Radius = 10

Theme.StyleColors = {
	info = Color3.fromRGB(200, 196, 186),
	success = Color3.fromRGB(70, 210, 120),
	error = Color3.fromRGB(225, 70, 70),
	money = Color3.fromRGB(90, 230, 130),
	police = Color3.fromRGB(90, 150, 255),
	gold = Color3.fromRGB(245, 215, 120),
	phone = Color3.fromRGB(170, 110, 255),
}

return Theme
