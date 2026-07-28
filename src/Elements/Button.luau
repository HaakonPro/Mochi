local Creator = require("../Utils/Creator")
local Utils = require("../Utils")

return function(
	parent: Instance,
	config: {
		Title: string,
		Flag: string,
		Icon: string?,
		Tooltip: string?,
		Callback: (() -> ())?,
	},
	Mochi
)
	assert(config.Title, "Mochi | AddButton requires a Title")

	local hasIcon = config.Icon ~= nil

	local Root = Creator:New("TextButton", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, 32),
			Text = "",
			AutoButtonColor = false,
			Parent = parent,
		},
		Theme = { BackgroundColor3 = "Surface" },
		Children = {
			Creator:New("UICorner"),
			Creator:New("UIStroke", {
				Properties = { Thickness = 1, Transparency = 0.7 },
				Theme = { Color = "SubText" },
			}),
		},
	})

	Creator:Connect(Root, Root.MouseEnter, function()
		Root.BackgroundColor3 = Mochi.CurrentTheme.Accent
	end)
	Creator:Connect(Root, Root.MouseLeave, function()
		Root.BackgroundColor3 = Mochi.CurrentTheme.Surface
	end)

	if hasIcon then
		Creator:New("TextLabel", {
			Properties = {
				Name = "Icon",
				Size = UDim2.fromOffset(20, 32),
				Position = UDim2.fromOffset(10, 0),
				Text = config.Icon,
				TextSize = 14,
				Parent = Root,
			},
			Theme = { TextColor3 = "Text" },
		})
	end

	local TitleLabel = Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(1, hasIcon and -40 or -20, 1, 0),
			Position = UDim2.fromOffset(hasIcon and 34 or 10, 0),
			Text = config.Tooltip and `{config.Title}  ⓘ` or config.Title,
			TextSize = 14,
			Font = Enum.Font.GothamMedium,
			Parent = Root,
		},
		Theme = { TextColor3 = "Text" },
	})

	if config.Tooltip then
		Utils.SetupTooltip(TitleLabel, config.Tooltip, Mochi.Instance)
	end

	local Button = { Instance = Root }

	Creator:Connect(Root, Root.MouseButton1Click, function()
		if config.Callback then
			config.Callback()
		end
	end)

	Creator:ReTheme(Mochi.CurrentTheme)

	return Button
end
