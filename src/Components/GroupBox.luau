local Creator = require("../Utils/Creator")

return function(parent: Instance, title: string): { Instance: Frame, Body: Frame }
	local Box = Creator:New("Frame", {
		Preset = "Card",
		Properties = {
			Name = title,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Parent = parent,
		},
		Theme = { BackgroundColor3 = "Header" },
		Children = {
			Creator:New("UICorner"),
		},
	})

	Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(1, -20, 0, 20),
			Position = UDim2.fromOffset(10, 8),
			Text = title,
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			Parent = Box,
		},
		Theme = { TextColor3 = "Text" },
	})

	local Body = Creator:New("Frame", {
		Properties = {
			Name = "Body",
			Size = UDim2.new(1, -20, 0, 0),
			Position = UDim2.fromOffset(10, 32),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = Box,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = { Padding = UDim.new(0, 6) },
			}),
			Creator:New("UIPadding", {
				Properties = { PaddingBottom = UDim.new(0, 10) },
			}),
		},
	})

	return { Instance = Box, Body = Body }
end
