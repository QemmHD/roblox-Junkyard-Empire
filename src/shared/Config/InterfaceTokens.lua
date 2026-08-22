--!strict

local InterfaceTokens = {
	Colors = table.freeze({
		Canvas = Color3.fromRGB(17, 19, 20),
		Panel = Color3.fromRGB(28, 31, 32),
		PanelRaised = Color3.fromRGB(37, 41, 42),
		Steel = Color3.fromRGB(93, 101, 103),
		SteelDark = Color3.fromRGB(56, 62, 64),
		Paper = Color3.fromRGB(226, 222, 207),
		Muted = Color3.fromRGB(154, 158, 151),
		Orange = Color3.fromRGB(221, 105, 42),
		OrangePressed = Color3.fromRGB(177, 76, 30),
		Positive = Color3.fromRGB(91, 145, 105),
		Negative = Color3.fromRGB(162, 78, 68),
		Technical = Color3.fromRGB(81, 119, 143),
		Black = Color3.fromRGB(8, 9, 9),
		White = Color3.fromRGB(245, 242, 231),
	}),
	Spacing = table.freeze({ XS = 4, S = 8, M = 12, L = 18, XL = 26, XXL = 36 }),
	Radii = table.freeze({ Small = 2, Medium = 5, Large = 8 }),
	TextSizes = table.freeze({ Micro = 10, Caption = 12, Body = 14, Button = 15, Heading = 20, Display = 30 }),
	Timing = table.freeze({ Fast = 0.12, Standard = 0.22, Deliberate = 0.42 }),
	Fonts = table.freeze({
		Display = Enum.Font.GothamBlack,
		Heading = Enum.Font.GothamBold,
		Body = Enum.Font.GothamMedium,
		Technical = Enum.Font.RobotoMono,
	}),
}

return table.freeze(InterfaceTokens)
