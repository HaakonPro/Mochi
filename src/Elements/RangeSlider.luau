local UserInputService = game:GetService("UserInputService")

local Creator = require("../Utils/Creator")
local Utils = require("../Utils")

-- Two-handle variant of Slider -- picks a [Low, High] range instead of a
-- single value. Deliberately not editable by typing (unlike Slider's value
-- box): with two numbers it's ambiguous which one a typed value would apply
-- to, so dragging the two handles is the only input here.
return function(
	parent: Instance,
	config: {
		Title: string,
		Flag: string,
		Min: number,
		Max: number,
		Default: { number }?,
		Rounding: number?,
		Tooltip: string?,
		Callback: ((number, number) -> ())?,
	},
	Mochi
)
	assert(config.Title, "Mochi | AddRangeSlider requires a Title")
	assert(config.Min, "Mochi | AddRangeSlider requires Min")
	assert(config.Max, "Mochi | AddRangeSlider requires Max")
	assert(config.Max > config.Min, "Mochi | AddRangeSlider Max must be greater than Min")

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
			Size = UDim2.new(1, -80, 0, 16),
			Text = config.Tooltip and `{config.Title}  ⓘ` or config.Title,
			TextSize = 13,
			Parent = Root,
		},
		Theme = { TextColor3 = "Text" },
	})

	if config.Tooltip then
		Utils.SetupTooltip(TitleLabel, config.Tooltip, Mochi.Instance)
	end

	local ValueLabel = Creator:New("TextLabel", {
		Properties = {
			Name = "Value",
			Size = UDim2.new(0, 80, 0, 16),
			Position = UDim2.new(1, -80, 0, 0),
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Right,
			Parent = Root,
		},
		Theme = { TextColor3 = "SubText" },
	})

	local Track = Creator:New("Frame", {
		Properties = {
			Name = "Track",
			Size = UDim2.new(1, 0, 0, 6),
			Position = UDim2.fromOffset(0, 26),
			ClipsDescendants = false,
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

	local function makeKnob(name: string): Frame
		return Creator:New("Frame", {
			Properties = {
				Name = name,
				Size = UDim2.fromOffset(14, 14),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, 0, 0.5, 0),
				ZIndex = 2,
				Parent = Track,
			},
			Theme = { BackgroundColor3 = "Text" },
			Children = {
				Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
				Creator:New("UIStroke", { Properties = { Thickness = 1.5 }, Theme = { Color = "Accent" } }),
			},
		})
	end

	local LowKnob = makeKnob("LowKnob")
	local HighKnob = makeKnob("HighKnob")

	local RangeSlider = {
		Instance = Root,
		Low = (config.Default and config.Default[1]) or config.Min,
		High = (config.Default and config.Default[2]) or config.Max,
	}

	local function round(value: number): number
		if rounding <= 0 then
			return math.floor(value + 0.5)
		end
		local mult = 10 ^ rounding
		return math.floor(value * mult + 0.5) / mult
	end

	local function paint()
		local lowAlpha = (RangeSlider.Low - config.Min) / (config.Max - config.Min)
		local highAlpha = (RangeSlider.High - config.Min) / (config.Max - config.Min)
		LowKnob.Position = UDim2.new(lowAlpha, 0, 0.5, 0)
		HighKnob.Position = UDim2.new(highAlpha, 0, 0.5, 0)
		Fill.Position = UDim2.new(lowAlpha, 0, 0, 0)
		Fill.Size = UDim2.new(highAlpha - lowAlpha, 0, 1, 0)
		ValueLabel.Text = `{RangeSlider.Low} - {RangeSlider.High}`
	end

	function RangeSlider:Set(low: number, high: number)
		low = round(math.clamp(low, config.Min, config.Max))
		high = round(math.clamp(high, config.Min, config.Max))
		if low > high then
			low, high = high, low
		end
		local changed = low ~= RangeSlider.Low or high ~= RangeSlider.High
		RangeSlider.Low = low
		RangeSlider.High = high
		paint()
		if changed and config.Callback then
			config.Callback(low, high)
		end
	end

	-- Shared by both knobs: `getOther` returns the other handle's current
	-- value so this one can be clamped to never cross it (Low can't exceed
	-- High and vice versa).
	local function makeKnobDraggable(knob: Frame, isLow: boolean)
		-- A plain Frame with Active == false (the default) never receives
		-- InputBegan at all -- must be set before any input can arrive, not
		-- from inside the InputBegan handler itself (which would never fire).
		knob.Active = true
		local dragging = false

		local function updateFromInput(input: InputObject)
			local alpha = (input.Position.X - Track.AbsolutePosition.X) / Track.AbsoluteSize.X
			local value = config.Min + (config.Max - config.Min) * math.clamp(alpha, 0, 1)
			if isLow then
				RangeSlider:Set(math.min(value, RangeSlider.High), RangeSlider.High)
			else
				RangeSlider:Set(RangeSlider.Low, math.max(value, RangeSlider.Low))
			end
		end

		Creator:Connect(knob, knob.InputBegan, function(input: InputObject)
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

		Creator:Connect(knob, UserInputService.InputChanged, function(input: InputObject)
			if not dragging then
				return
			end
			if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			updateFromInput(input)
		end)
	end

	makeKnobDraggable(LowKnob, true)
	makeKnobDraggable(HighKnob, false)

	paint()

	Creator:ReTheme(Mochi.CurrentTheme)

	return RangeSlider
end
