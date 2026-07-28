local RunService = game:GetService("RunService")

local Creator = require("../Utils/Creator")

-- A lightweight spinner for anything awaiting a network call or other async
-- work (e.g. ServerHop's server-list fetch) -- just a rotating glyph, no
-- image asset required.
return function(
	parent: Instance,
	config: {
		Flag: string,
		Title: string?,
		Speed: number?,
	},
	Mochi
)
	local Root = Creator:New("Frame", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundTransparency = 1,
			Parent = parent,
		},
	})

	-- "◐" is a plain Unicode symbol, not in Roblox's default fonts (renders
	-- as a missing-glyph box) -- drawn instead as a ring whose UIStroke fades
	-- most of the way around via a rotating UIGradient, reading as a spinner
	-- without needing a text glyph or an image asset.
	local Spinner = Creator:New("Frame", {
		Properties = {
			Name = "Spinner",
			Size = UDim2.fromOffset(18, 18),
			Position = UDim2.fromOffset(10, 7),
			BackgroundTransparency = 1,
			Parent = Root,
		},
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
		},
	})

	local SpinnerStroke = Creator:New("UIStroke", {
		Properties = { Thickness = 2, Parent = Spinner },
		Theme = { Color = "Accent" },
	})

	local SpinnerGradient = Creator:New("UIGradient", {
		Properties = {
			Color = ColorSequence.new(Color3.new(1, 1, 1)),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.85, 0.9),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = SpinnerStroke,
		},
	})

	if config.Title then
		Creator:New("TextLabel", {
			Properties = {
				Name = "Title",
				Size = UDim2.new(1, -36, 1, 0),
				Position = UDim2.fromOffset(34, 0),
				Text = config.Title,
				TextSize = 13,
				Parent = Root,
			},
			Theme = { TextColor3 = "SubText" },
		})
	end

	local Loading = { Instance = Root, Spinning = true }
	local speed = config.Speed or 220

	Creator:Connect(Root, RunService.RenderStepped, function(dt: number)
		if Loading.Spinning then
			SpinnerGradient.Rotation = (SpinnerGradient.Rotation + dt * speed) % 360
		end
	end)

	function Loading:SetSpinning(value: boolean)
		Loading.Spinning = value
	end

	Creator:ReTheme(Mochi.CurrentTheme)

	return Loading
end
