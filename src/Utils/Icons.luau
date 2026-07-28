local Creator = require("./Creator")

-- Small vector icons drawn from plain Frames/UIStroke instead of text glyphs.
-- Two independent reasons for that, not one: (1) emoji render via the
-- platform's full-color emoji font, ignoring TextColor3 entirely, which
-- looks inconsistent/clashing against a themed palette; (2) most plain
-- Unicode symbols (⋮ ✕ ▾ ◐ etc.) simply aren't in Roblox's default fonts and
-- render as a missing-glyph tofu box. These are BackgroundColor3/Theme-driven
-- Frames, so ReTheme repaints them like anything else, and they're guaranteed
-- to render regardless of font/emoji support.
local Icons = {}

function Icons.Search(parent: Instance, size: number): Frame
	local Icon = Creator:New("Frame", {
		Properties = { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent },
	})
	Creator:New("Frame", {
		Properties = {
			Name = "Ring",
			Size = UDim2.fromOffset(size * 0.62, size * 0.62),
			Position = UDim2.fromOffset(0, 0),
			BackgroundTransparency = 1,
			Parent = Icon,
		},
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
			Creator:New("UIStroke", { Properties = { Thickness = 1.5 }, Theme = { Color = "SubText" } }),
		},
	})
	Creator:New("Frame", {
		Properties = {
			Name = "Handle",
			Size = UDim2.fromOffset(size * 0.42, 1.5),
			Position = UDim2.fromOffset(size * 0.5, size * 0.56),
			Rotation = 45,
			BorderSizePixel = 0,
			Parent = Icon,
		},
		Theme = { BackgroundColor3 = "SubText" },
	})
	return Icon
end

function Icons.X(parent: Instance, size: number): Frame
	local Icon = Creator:New("Frame", {
		Properties = { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent },
	})
	for _, rotation in { 45, -45 } do
		Creator:New("Frame", {
			Properties = {
				Size = UDim2.fromOffset(size * 0.9, 1.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Rotation = rotation,
				BorderSizePixel = 0,
				Parent = Icon,
			},
			Theme = { BackgroundColor3 = "SubText" },
		})
	end
	return Icon
end

function Icons.Kebab(parent: Instance, size: number): Frame
	local Icon = Creator:New("Frame", {
		Properties = { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent },
	})
	local dotSize = math.max(2, size * 0.14)
	for i = 0, 2 do
		Creator:New("Frame", {
			Properties = {
				Name = `Dot{i}`,
				Size = UDim2.fromOffset(dotSize, dotSize),
				Position = UDim2.new(0.5, 0, 0.5, (i - 1) * dotSize * 2.4),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BorderSizePixel = 0,
				Parent = Icon,
			},
			Theme = { BackgroundColor3 = "SubText" },
			Children = {
				Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
			},
		})
	end
	return Icon
end

function Icons.Bell(parent: Instance, size: number): Frame
	local Icon = Creator:New("Frame", {
		Properties = { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent },
	})
	Creator:New("Frame", {
		Properties = {
			Name = "Dome",
			Size = UDim2.fromOffset(size * 0.6, size * 0.55),
			Position = UDim2.fromOffset(size * 0.5, size * 0.42),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			Parent = Icon,
		},
		Theme = { BackgroundColor3 = "SubText" },
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(0, 4) } }),
		},
	})
	Creator:New("Frame", {
		Properties = {
			Name = "Clapper",
			Size = UDim2.fromOffset(size * 0.22, size * 0.22),
			Position = UDim2.fromOffset(size * 0.5, size * 0.82),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			Parent = Icon,
		},
		Theme = { BackgroundColor3 = "SubText" },
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
		},
	})
	return Icon
end

-- Classic 3-diagonal-dot resize grip (bottom-right corner affordance) --
-- dots increasing in distance from the corner, same convention as
-- OS-native resize handles.
function Icons.ResizeGrip(parent: Instance, size: number): Frame
	local Icon = Creator:New("Frame", {
		Properties = { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent },
	})
	local dotSize = math.max(2, size * 0.14)
	for i = 1, 3 do
		for j = 1, i do
			Creator:New("Frame", {
				Properties = {
					Size = UDim2.fromOffset(dotSize, dotSize),
					Position = UDim2.new(1, -(j - 1) * dotSize * 2.4 - dotSize, 1, -(i - j) * dotSize * 2.4 - dotSize),
					BorderSizePixel = 0,
					Parent = Icon,
				},
				Theme = { BackgroundColor3 = "SubText" },
				Children = {
					Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
				},
			})
		end
	end
	return Icon
end

return Icons
