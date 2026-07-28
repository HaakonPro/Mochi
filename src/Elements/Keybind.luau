local UserInputService = game:GetService("UserInputService")

local Creator = require("../Utils/Creator")
local Utils = require("../Utils")

return function(
	parent: Instance,
	config: {
		Title: string,
		Flag: string,
		Default: Enum.KeyCode?,
		Tooltip: string?,
		Callback: ((Enum.KeyCode) -> ())?,
	},
	Mochi
)
	assert(config.Title, "Mochi | AddKeybind requires a Title")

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
			Size = UDim2.new(1, -90, 1, 0),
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

	local KeyButton = Creator:New("TextButton", {
		Properties = {
			Name = "Key",
			Size = UDim2.new(0, 80, 0, 22),
			Position = UDim2.new(1, -10, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Text = config.Default and config.Default.Name or "None",
			TextSize = 12,
			Parent = Root,
		},
		Theme = { BackgroundColor3 = "Surface", TextColor3 = "Text" },
		Children = {
			Creator:New("UICorner"),
		},
	})

	local Keybind = { Instance = Root, Value = config.Default }
	local listening = false

	function Keybind:Set(key: Enum.KeyCode?)
		Keybind.Value = key
		KeyButton.Text = key and key.Name or "None"
	end

	-- Click to rebind: swallow the very next key pressed (Escape clears
	-- instead of binding to itself) rather than requiring a separate "listen"
	-- toggle.
	Creator:Connect(KeyButton, KeyButton.MouseButton1Click, function()
		if listening then
			return
		end
		listening = true
		KeyButton.Text = "..."

		local rebindConnection: RBXScriptConnection
		rebindConnection = UserInputService.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end

			rebindConnection:Disconnect()
			listening = false

			if input.KeyCode == Enum.KeyCode.Escape then
				Keybind:Set(nil)
			else
				Keybind:Set(input.KeyCode)
			end
		end)
	end)

	Creator:Connect(Root, UserInputService.InputBegan, function(input: InputObject, gameProcessed: boolean)
		if listening or gameProcessed then
			return
		end
		if Keybind.Value and input.KeyCode == Keybind.Value then
			if config.Callback then
				config.Callback(Keybind.Value)
			end
		end
	end)

	Creator:ReTheme(Mochi.CurrentTheme)

	return Keybind
end
