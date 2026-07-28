local Creator = require("../Utils/Creator")

-- Purely visual, like Divider -- a small uppercased sub-heading for breaking
-- a long groupbox into labeled parts without needing a whole separate
-- Groupbox (and its own card chrome/padding) just to say "these go together".
return function(parent: Instance, config: { Flag: string, Title: string }, Mochi)
	assert(config.Title, "Mochi | AddSection requires a Title")

	local Root = Creator:New("Frame", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, 18),
			BackgroundTransparency = 1,
			Parent = parent,
		},
	})

	Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(1, 0, 1, 0),
			Text = string.upper(config.Title),
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = Root,
		},
		Theme = { TextColor3 = "SubText" },
	})

	Creator:ReTheme(Mochi.CurrentTheme)

	return { Instance = Root }
end
