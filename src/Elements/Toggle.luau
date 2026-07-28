local Creator = require("../Utils/Creator")
local Utils = require("../Utils")

return function(
	parent: Instance,
	config: {
		Title: string,
		Flag: string,
		Default: boolean?,
		Tooltip: string?,
		Callback: ((boolean) -> ())?,
	},
	Mochi
)
	assert(config.Title, "Mochi | AddToggle requires a Title")

	local Root = Creator:New("Frame", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundTransparency = 1,
			Parent = parent,
		},
	})

	Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(1, -50, 1, 0),
			Position = UDim2.fromOffset(10, 0),
			Text = config.Tooltip and `{config.Title}  ⓘ` or config.Title,
			TextSize = 14,
			Parent = Root,
		},
		Theme = { TextColor3 = "Text" },
	})

	local Switch = Creator:New("Frame", {
		Properties = {
			Name = "Switch",
			Size = UDim2.fromOffset(36, 20),
			Position = UDim2.new(1, -46, 0.5, -10),
			Parent = Root,
		},
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
		},
	})

	local Knob = Creator:New("Frame", {
		Properties = {
			Name = "Knob",
			Size = UDim2.fromOffset(16, 16),
			Position = UDim2.fromOffset(2, 2),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			Parent = Switch,
		},
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
		},
	})

	local Click = Creator:New("TextButton", {
		Properties = {
			Name = "Click",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			Parent = Root,
		},
	})

	if config.Tooltip then
		-- Click covers the whole row (including the Title text underneath
		-- it), so it's the one that actually receives hover -- attaching the
		-- tooltip to Title directly would never see MouseEnter/MouseLeave.
		Utils.SetupTooltip(Click, config.Tooltip, Mochi.Instance)
	end

	local Toggle = {
		Instance = Root,
		Value = config.Default or false,
	}

	local function paint()
		Switch.BackgroundColor3 = Mochi.CurrentTheme[Toggle.Value and "Accent" or "Surface"]
		local TweenService = game:GetService("TweenService")
		TweenService:Create(Knob, TweenInfo.new(0.15), {
			Position = Toggle.Value and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2),
		}):Play()
	end

	function Toggle:Set(value: boolean)
		Toggle.Value = value
		paint()
		if config.Callback then
			config.Callback(value)
		end
	end

	-- Switch's on-color is set directly (not via Creator's Theme registry,
	-- since it depends on Toggle.Value, not just the palette), so a theme
	-- swap wouldn't otherwise repaint it until next flipped. Mochi:SetTheme
	-- calls this on every element that has it.
	function Toggle:Repaint()
		paint()
	end

	Creator:Connect(Click, Click.MouseButton1Click, function()
		Toggle:Set(not Toggle.Value)
	end)

	Creator:ReTheme(Mochi.CurrentTheme)
	paint()

	return Toggle
end
