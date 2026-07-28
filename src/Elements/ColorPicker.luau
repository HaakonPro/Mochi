local UserInputService = game:GetService("UserInputService")

local Creator = require("../Utils/Creator")
local Utils = require("../Utils")

return function(
	parent: Instance,
	config: {
		Title: string,
		Flag: string,
		Default: Color3?,
		Tooltip: string?,
		Callback: ((Color3) -> ())?,
	},
	Mochi
)
	assert(config.Title, "Mochi | AddColorPicker requires a Title")

	local Root = Creator:New("Frame", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = parent,
		},
	})

	local Header = Creator:New("Frame", {
		Properties = {
			Name = "Header",
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundTransparency = 1,
			Parent = Root,
		},
	})

	local TitleLabel = Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(1, -40, 1, 0),
			Position = UDim2.fromOffset(10, 0),
			Text = config.Tooltip and `{config.Title}  ⓘ` or config.Title,
			TextSize = 13,
			Parent = Header,
		},
		Theme = { TextColor3 = "Text" },
	})

	if config.Tooltip then
		Utils.SetupTooltip(TitleLabel, config.Tooltip, Mochi.Instance)
	end

	local Swatch = Creator:New("TextButton", {
		Properties = {
			Name = "Swatch",
			Size = UDim2.fromOffset(24, 24),
			Position = UDim2.new(1, -10, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Text = "",
			BackgroundColor3 = config.Default or Color3.new(1, 1, 1),
			Parent = Header,
		},
		Children = {
			Creator:New("UICorner"),
			Creator:New("UIStroke", {
				Properties = { Thickness = 1, Transparency = 0.5 },
				Theme = { Color = "SubText" },
			}),
		},
	})

	local Panel = Creator:New("Frame", {
		Properties = {
			Name = "Panel",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.fromOffset(0, 36),
			Visible = false,
			BackgroundTransparency = 1,
			Parent = Root,
		},
	})

	-- Saturation/Value square: a solid hue-colored backdrop, a white-to-clear
	-- horizontal gradient over it, and a black-to-clear vertical gradient
	-- over that -- stacking the three gives every SV combination at once.
	local SVSquare = Creator:New("Frame", {
		Properties = {
			Name = "SVSquare",
			Size = UDim2.new(1, 0, 0, 100),
			BackgroundColor3 = Color3.fromHSV(0, 1, 1),
			Parent = Panel,
		},
		Children = {
			Creator:New("UICorner"),
			Creator:New("Frame", {
				Properties = { Name = "SaturationOverlay", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 },
				Children = {
					Creator:New("UIGradient", {
						Properties = {
							Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(1, 1, 1)),
							Transparency = NumberSequence.new({
								NumberSequenceKeypoint.new(0, 0),
								NumberSequenceKeypoint.new(1, 1),
							}),
						},
					}),
					Creator:New("UICorner"),
				},
			}),
			Creator:New("Frame", {
				Properties = { Name = "ValueOverlay", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BorderSizePixel = 0 },
				Children = {
					Creator:New("UIGradient", {
						Properties = {
							Rotation = 90,
							Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.new(0, 0, 0)),
							Transparency = NumberSequence.new({
								NumberSequenceKeypoint.new(0, 1),
								NumberSequenceKeypoint.new(1, 0),
							}),
						},
					}),
					Creator:New("UICorner"),
				},
			}),
		},
	})
	SVSquare.SaturationOverlay.BackgroundColor3 = Color3.new(1, 1, 1)
	SVSquare.ValueOverlay.BackgroundColor3 = Color3.new(0, 0, 0)

	local SVKnob = Creator:New("Frame", {
		Properties = {
			Name = "Knob",
			Size = UDim2.fromOffset(10, 10),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = 2,
			Parent = SVSquare,
		},
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
			Creator:New("UIStroke", { Properties = { Thickness = 1.5, Color = Color3.new(0, 0, 0) } }),
		},
	})

	local HueBar = Creator:New("Frame", {
		Properties = {
			Name = "HueBar",
			Size = UDim2.new(1, 0, 0, 14),
			Position = UDim2.fromOffset(0, 108),
			Parent = Panel,
		},
		Children = {
			Creator:New("UICorner"),
			Creator:New("UIGradient", {
				Properties = {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
						ColorSequenceKeypoint.new(1 / 6, Color3.fromHSV(1 / 6, 1, 1)),
						ColorSequenceKeypoint.new(2 / 6, Color3.fromHSV(2 / 6, 1, 1)),
						ColorSequenceKeypoint.new(3 / 6, Color3.fromHSV(3 / 6, 1, 1)),
						ColorSequenceKeypoint.new(4 / 6, Color3.fromHSV(4 / 6, 1, 1)),
						ColorSequenceKeypoint.new(5 / 6, Color3.fromHSV(5 / 6, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)),
					}),
				},
			}),
		},
	})

	local HueKnob = Creator:New("Frame", {
		Properties = {
			Name = "Knob",
			Size = UDim2.fromOffset(4, 18),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			Parent = HueBar,
		},
		Children = {
			Creator:New("UICorner"),
			Creator:New("UIStroke", { Properties = { Thickness = 1.5, Color = Color3.new(0, 0, 0) } }),
		},
	})

	local ColorPicker = { Instance = Root }
	local h, s, v = Color3.toHSV(config.Default or Color3.new(1, 1, 1))
	local open = false

	local function paint()
		ColorPicker.Value = Color3.fromHSV(h, s, v)
		Swatch.BackgroundColor3 = ColorPicker.Value
		SVSquare.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		SVKnob.Position = UDim2.new(s, 0, 1 - v, 0)
		HueKnob.Position = UDim2.new(h, 0, 0.5, 0)
	end

	function ColorPicker:Set(color: Color3)
		h, s, v = Color3.toHSV(color)
		paint()
		if config.Callback then
			config.Callback(ColorPicker.Value)
		end
	end

	-- Shared drag helper: `onInput` receives the raw InputObject and decides
	-- what to do with it (SV square and hue bar each interpret position
	-- differently), so the InputBegan/InputChanged plumbing isn't repeated.
	local function makeDraggableArea(area: GuiObject, onInput: (InputObject) -> ())
		local dragging = false

		Creator:Connect(area, area.InputBegan, function(input: InputObject)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			dragging = true
			onInput(input)

			local endConnection: RBXScriptConnection
			endConnection = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					endConnection:Disconnect()
				end
			end)
		end)

		Creator:Connect(area, UserInputService.InputChanged, function(input: InputObject)
			if not dragging then
				return
			end
			if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			onInput(input)
		end)
	end

	makeDraggableArea(SVSquare, function(input: InputObject)
		local relX = (input.Position.X - SVSquare.AbsolutePosition.X) / SVSquare.AbsoluteSize.X
		local relY = (input.Position.Y - SVSquare.AbsolutePosition.Y) / SVSquare.AbsoluteSize.Y
		s = math.clamp(relX, 0, 1)
		v = 1 - math.clamp(relY, 0, 1)
		paint()
		if config.Callback then
			config.Callback(ColorPicker.Value)
		end
	end)

	makeDraggableArea(HueBar, function(input: InputObject)
		local relX = (input.Position.X - HueBar.AbsolutePosition.X) / HueBar.AbsoluteSize.X
		h = math.clamp(relX, 0, 1)
		paint()
		if config.Callback then
			config.Callback(ColorPicker.Value)
		end
	end)

	local function setOpen(value: boolean)
		if value == open then
			return
		end
		open = value
		Panel.Visible = open

		if open then
			Utils.OpenPopover(ColorPicker, function()
				setOpen(false)
			end, function(point: Vector2): boolean
				return Utils.PointInGui(Swatch, point) or Utils.PointInGui(Panel, point)
			end)
		else
			Utils.ClosePopover(ColorPicker)
		end
	end

	Creator:Connect(Swatch, Swatch.MouseButton1Click, function()
		setOpen(not open)
	end)

	paint()

	Creator:ReTheme(Mochi.CurrentTheme)

	return ColorPicker
end
