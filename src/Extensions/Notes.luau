local Creator = require("../Utils/Creator")

return {
	Id = "notes",
	Name = "Notes",
	Icon = "📝",
	Description = "A quick multi-line scratchpad for the session.",
	Build = function(Body: Frame)
		Creator:New("TextBox", {
			Properties = {
				Name = "NotesBox",
				Size = UDim2.new(1, 0, 0, 120),
				Text = "",
				PlaceholderText = "Type anything...",
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextWrapped = true,
				MultiLine = true,
				ClearTextOnFocus = false,
				TextSize = 12,
				Parent = Body,
			},
			Theme = { BackgroundColor3 = "Surface", TextColor3 = "Text", PlaceholderColor3 = "SubText" },
			Children = {
				Creator:New("UICorner"),
				Creator:New("UIPadding", {
					Properties = {
						PaddingLeft = UDim.new(0, 8),
						PaddingRight = UDim.new(0, 8),
						PaddingTop = UDim.new(0, 6),
						PaddingBottom = UDim.new(0, 6),
					},
				}),
			},
		})
	end,
}
