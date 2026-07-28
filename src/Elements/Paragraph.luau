local Creator = require("../Utils/Creator")

return function(
	parent: Instance,
	config: {
		Flag: string,
		Title: string,
		Content: string,
	},
	Mochi
)
	assert(config.Title, "Mochi | AddParagraph requires a Title")

	local Root = Creator:New("Frame", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = parent,
		},
	})

	Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(1, 0, 0, 16),
			Text = config.Title,
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			Parent = Root,
		},
		Theme = { TextColor3 = "Text" },
	})

	local ContentLabel = Creator:New("TextLabel", {
		Properties = {
			Name = "Content",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.fromOffset(0, 18),
			Text = config.Content or "",
			TextWrapped = true,
			TextSize = 12,
			Parent = Root,
		},
		Theme = { TextColor3 = "SubText" },
	})

	Creator:ReTheme(Mochi.CurrentTheme)

	local Paragraph = { Instance = Root, Value = config.Content or "" }

	function Paragraph:Set(content: string)
		Paragraph.Value = content
		ContentLabel.Text = content
	end

	return Paragraph
end
