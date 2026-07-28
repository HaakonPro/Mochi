local Creator = require("../Utils/Creator")
local Utils = require("../Utils")

-- Compact alternative to Dropdown for a small, fixed set of options (2-4) --
-- every choice is visible and one click away instead of hidden behind an
-- open/close interaction, which is worth the extra horizontal space when
-- there's few enough options for it to fit.
return function(
	parent: Instance,
	config: {
		Title: string,
		Flag: string,
		Options: { string },
		Default: string?,
		Tooltip: string?,
		Callback: ((string) -> ())?,
	},
	Mochi
)
	assert(config.Title, "Mochi | AddSegmented requires a Title")
	assert(config.Options and #config.Options > 0, "Mochi | AddSegmented requires Options")

	local Root = Creator:New("Frame", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundTransparency = 1,
			Parent = parent,
		},
	})

	local TitleLabel = Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(1, 0, 0, 16),
			Text = config.Tooltip and `{config.Title}  ⓘ` or config.Title,
			TextSize = 13,
			Parent = Root,
		},
		Theme = { TextColor3 = "Text" },
	})

	if config.Tooltip then
		Utils.SetupTooltip(TitleLabel, config.Tooltip, Mochi.Instance)
	end

	local Row = Creator:New("Frame", {
		Properties = {
			Name = "Row",
			Size = UDim2.new(1, 0, 0, 26),
			Position = UDim2.fromOffset(0, 22),
			Parent = Root,
		},
		Theme = { BackgroundColor3 = "Surface" },
		Children = {
			Creator:New("UICorner"),
			Creator:New("UIPadding", {
				Properties = {
					PaddingLeft = UDim.new(0, 2),
					PaddingRight = UDim.new(0, 2),
					PaddingTop = UDim.new(0, 2),
					PaddingBottom = UDim.new(0, 2),
				},
			}),
			Creator:New("UIListLayout", {
				Properties = {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, 2),
				},
			}),
		},
	})

	local Segmented = { Instance = Root, Value = config.Default or config.Options[1] }
	local buttons: { [string]: TextButton } = {}

	-- Selected segment's color depends on Value, not just the palette, so
	-- (like Toggle) it needs its own :Repaint() rather than relying solely
	-- on Creator's static ThemeRegistry.
	local function paint()
		for name, button in buttons do
			local selected = name == Segmented.Value
			button.BackgroundColor3 = Mochi.CurrentTheme[selected and "Accent" or "Surface"]
			button.TextColor3 = Mochi.CurrentTheme[selected and "Text" or "SubText"]
		end
	end

	function Segmented:Set(value: string)
		if not table.find(config.Options, value) then
			return
		end
		Segmented.Value = value
		paint()
		if config.Callback then
			config.Callback(value)
		end
	end

	function Segmented:Repaint()
		paint()
	end

	-- Row has 2px edge padding on both sides plus 2px between each button --
	-- pure Scale-based button widths would ignore that and overflow the
	-- Row's right edge, so each button's width is shrunk by its even share
	-- of the total padding instead.
	local segmentWidth = 1 / #config.Options
	local totalPaddingPx = 4 + (#config.Options - 1) * 2
	local shrinkPerButton = totalPaddingPx / #config.Options
	for _, name in config.Options do
		local Button = Creator:New("TextButton", {
			Properties = {
				Name = name,
				Size = UDim2.new(segmentWidth, -shrinkPerButton, 1, 0),
				Text = name,
				TextSize = 12,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Font = Enum.Font.GothamMedium,
				Parent = Row,
			},
			Children = {
				Creator:New("UICorner"),
			},
		})
		buttons[name] = Button

		Creator:Connect(Button, Button.MouseButton1Click, function()
			Segmented:Set(name)
		end)
	end

	paint()

	Creator:ReTheme(Mochi.CurrentTheme)

	return Segmented
end
