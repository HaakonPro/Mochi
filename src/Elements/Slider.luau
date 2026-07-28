local UserInputService = game:GetService("UserInputService")
local TextService = game:GetService("TextService")

local Creator = require("../Utils/Creator")
local Utils = require("../Utils")

local VALUE_BOX_FONT = Enum.Font.GothamMedium
local VALUE_BOX_TEXT_SIZE = 12
local VALUE_BOX_PADDING = 6
local VALUE_BOX_MIN_WIDTH = 24

return function(
	parent: Instance,
	config: {
		Title: string,
		Flag: string,
		Min: number,
		Max: number,
		Default: number?,
		Rounding: number?,
		ValueBoxWidth: number?,
		Tooltip: string?,
		Callback: ((number) -> ())?,
	},
	Mochi
)
	assert(config.Title, "Mochi | AddSlider requires a Title")
	assert(config.Min, "Mochi | AddSlider requires Min")
	assert(config.Max, "Mochi | AddSlider requires Max")
	assert(config.Max > config.Min, "Mochi | AddSlider Max must be greater than Min")

	local rounding = config.Rounding or 0

	local Root = Creator:New("Frame", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundTransparency = 1,
			Parent = parent,
		},
	})

	local TitleLabel = Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(1, -60, 0, 16),
			Text = config.Tooltip and `{config.Title}  ⓘ` or config.Title,
			TextSize = 13,
			Parent = Root,
		},
		Theme = { TextColor3 = "Text" },
	})

	if config.Tooltip then
		Utils.SetupTooltip(TitleLabel, config.Tooltip, Mochi.Instance)
	end

	-- A visible pill (matching Input's field style) so this reads as an
	-- editable control, not just floating text -- doubles as a click-to-type
	-- field for entering an exact value instead of dragging the track.
	local ValueField = Creator:New("Frame", {
		Properties = {
			Name = "ValueField",
			Size = UDim2.new(0, 60, 0, 20),
			Position = UDim2.new(1, -60, 0, -2),
			Parent = Root,
		},
		Theme = { BackgroundColor3 = "Surface" },
		Children = {
			Creator:New("UICorner"),
		},
	})

	local ValueBox = Creator:New("TextBox", {
		Properties = {
			Name = "Value",
			Size = UDim2.new(1, -14, 1, 0),
			Position = UDim2.fromOffset(7, 0),
			TextSize = VALUE_BOX_TEXT_SIZE,
			Font = VALUE_BOX_FONT,
			TextXAlignment = Enum.TextXAlignment.Right,
			ClearTextOnFocus = true,
			Parent = ValueField,
		},
		Theme = { TextColor3 = "Text", PlaceholderColor3 = "SubText" },
	})

	-- Sized to fit whatever it's currently showing (typed text takes
	-- priority over the placeholder while editing), unless the caller pinned
	-- an explicit width. Title's own width shrinks to match so they never
	-- overlap.
	local function resizeValueBox()
		local width = config.ValueBoxWidth
		if not width then
			local shownText = ValueBox.Text ~= "" and ValueBox.Text or ValueBox.PlaceholderText
			local bounds = TextService:GetTextSize(shownText, VALUE_BOX_TEXT_SIZE, VALUE_BOX_FONT, Vector2.new(1000, 20))
			width = math.max(VALUE_BOX_MIN_WIDTH, bounds.X + VALUE_BOX_PADDING) + 14
		end

		ValueField.Size = UDim2.new(0, width, 0, 20)
		ValueField.Position = UDim2.new(1, -width, 0, -2)
		TitleLabel.Size = UDim2.new(1, -width - 6, 0, 16)
	end

	local Track = Creator:New("Frame", {
		Properties = {
			Name = "Track",
			Size = UDim2.new(1, 0, 0, 6),
			Position = UDim2.fromOffset(0, 26),
			ClipsDescendants = true,
			Parent = Root,
		},
		Theme = { BackgroundColor3 = "Surface" },
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
		},
	})

	local Fill = Creator:New("Frame", {
		Properties = {
			Name = "Fill",
			Size = UDim2.new(0, 0, 1, 0),
			Parent = Track,
		},
		Theme = { BackgroundColor3 = "Accent" },
	})

	-- Taller than the visible track so it's actually easy to grab/click.
	local Click = Creator:New("TextButton", {
		Properties = {
			Name = "Click",
			Size = UDim2.new(1, 0, 1, 12),
			Position = UDim2.fromOffset(0, -6),
			BackgroundTransparency = 1,
			Text = "",
			Parent = Track,
		},
	})

	local Slider = { Instance = Root, Value = config.Default or config.Min }

	local function round(value: number): number
		if rounding <= 0 then
			return math.floor(value + 0.5)
		end
		local mult = 10 ^ rounding
		return math.floor(value * mult + 0.5) / mult
	end

	local function paint()
		local alpha = (Slider.Value - config.Min) / (config.Max - config.Min)
		Fill.Size = UDim2.new(alpha, 0, 1, 0)
		ValueBox.Text = tostring(Slider.Value)
		-- Shown as a ghost hint once ClearTextOnFocus empties the box for
		-- editing, so clicking in doesn't just look blank.
		ValueBox.PlaceholderText = tostring(Slider.Value)
		resizeValueBox()
	end

	function Slider:Set(value: number)
		value = round(math.clamp(value, config.Min, config.Max))
		-- Always repaint, even if the clamped value didn't change -- e.g.
		-- typing a wildly out-of-range number can clamp right back to the
		-- current value, and the display still needs to snap back to it
		-- instead of showing the invalid text that was typed. Only the
		-- callback is skipped when nothing actually changed.
		local changed = value ~= Slider.Value
		Slider.Value = value
		paint()
		if changed and config.Callback then
			config.Callback(value)
		end
	end

	local dragging = false

	local function updateFromInput(input: InputObject)
		local alpha = (input.Position.X - Track.AbsolutePosition.X) / Track.AbsoluteSize.X
		Slider:Set(config.Min + (config.Max - config.Min) * math.clamp(alpha, 0, 1))
	end

	Creator:Connect(Click, Click.InputBegan, function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end

		dragging = true
		updateFromInput(input)

		local endConnection: RBXScriptConnection
		endConnection = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
				endConnection:Disconnect()
			end
		end)
	end)

	Creator:Connect(Click, UserInputService.InputChanged, function(input: InputObject)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		updateFromInput(input)
	end)

	-- Typed values still go through Set's own clamp/round, so an out-of-range
	-- or malformed entry just snaps back to the last valid value on display.
	Creator:Connect(ValueBox, ValueBox.FocusLost, function()
		local typed = tonumber(ValueBox.Text)
		if typed then
			Slider:Set(typed)
		else
			paint()
		end
	end)

	-- Grows/shrinks live as the user types, not just once editing ends.
	Creator:Connect(ValueBox, ValueBox:GetPropertyChangedSignal("Text"), resizeValueBox)

	paint()

	Creator:ReTheme(Mochi.CurrentTheme)

	return Slider
end
