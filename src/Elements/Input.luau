local Creator = require("../Utils/Creator")
local Utils = require("../Utils")

return function(
	parent: Instance,
	config: {
		Title: string,
		Flag: string,
		Placeholder: string?,
		Default: string?,
		ClearOnClick: boolean?,
		Tooltip: string?,
		Callback: ((string) -> ())?,
	},
	Mochi
)
	assert(config.Title, "Mochi | AddInput requires a Title")

	local Root = Creator:New("Frame", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundTransparency = 1,
			Parent = parent,
		},
	})

	local TitleLabel = Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(0.5, -16, 1, 0),
			Position = UDim2.fromOffset(10, 0),
			Text = config.Tooltip and `{config.Title}  ⓘ` or config.Title,
			TextSize = 13,
			Parent = Root,
		},
		Theme = { TextColor3 = "Text" },
	})

	if config.Tooltip then
		Utils.SetupTooltip(TitleLabel, config.Tooltip, Mochi.Instance)
	end

	local Field = Creator:New("Frame", {
		Properties = {
			Name = "Field",
			Size = UDim2.new(0.5, -16, 0, 22),
			Position = UDim2.new(1, -10, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Parent = Root,
		},
		Theme = { BackgroundColor3 = "Surface" },
		Children = {
			Creator:New("UICorner"),
		},
	})

	local Box = Creator:New("TextBox", {
		Properties = {
			Name = "Box",
			Size = UDim2.new(1, -16, 1, 0),
			Position = UDim2.fromOffset(8, 0),
			Text = config.Default or "",
			PlaceholderText = config.Placeholder or "",
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Right,
			ClearTextOnFocus = config.ClearOnClick or false,
			Parent = Field,
		},
		Theme = { TextColor3 = "Text", PlaceholderColor3 = "SubText" },
	})

	local Input = { Instance = Root, Value = config.Default or "" }

	function Input:Set(value: string)
		Input.Value = value
		Box.Text = value
	end

	Creator:Connect(Box, Box.FocusLost, function()
		Input.Value = Box.Text
		if config.Callback then
			config.Callback(Box.Text)
		end
	end)

	Creator:ReTheme(Mochi.CurrentTheme)

	return Input
end
