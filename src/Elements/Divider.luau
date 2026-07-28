local Creator = require("../Utils/Creator")

-- Purely visual -- a thin separator line for breaking up a long list of
-- elements inside one groupbox without needing a whole new groupbox.
return function(parent: Instance, config: { Flag: string }, Mochi)
	local Root = Creator:New("Frame", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, 9),
			BackgroundTransparency = 1,
			Parent = parent,
		},
	})

	Creator:New("Frame", {
		Properties = {
			Name = "Line",
			Size = UDim2.new(1, 0, 0, 1),
			Position = UDim2.fromOffset(0, 4),
			BackgroundTransparency = 0.85,
			Parent = Root,
		},
		Theme = { BackgroundColor3 = "SubText" },
	})

	Creator:ReTheme(Mochi.CurrentTheme)

	return { Instance = Root }
end
