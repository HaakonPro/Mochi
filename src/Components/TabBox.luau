local Creator = require("../Utils/Creator")

-- A titled card holding a row of pill tab-buttons and a Content area where
-- only the active tab's Page is Visible. Pure layout primitive -- callers
-- decide what goes inside each Page (see Tab:AddTabbox in MainWindow.luau).
return function(parent: Instance, title: string?): { [string]: any }
	local Box = Creator:New("Frame", {
		Preset = "Card",
		Properties = {
			Name = title or "Tabbox",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Parent = parent,
		},
		Theme = { BackgroundColor3 = "Header" },
		Children = {
			Creator:New("UICorner"),
		},
	})

	local Selector = Creator:New("Frame", {
		Properties = {
			Name = "Selector",
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, -20, 0, 0),
			Position = UDim2.fromOffset(10, 10),
			BackgroundTransparency = 1,
			Parent = Box,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) },
			}),
		},
	})

	local Content = Creator:New("Frame", {
		Properties = {
			Name = "Content",
			Size = UDim2.new(1, -20, 0, 0),
			Position = UDim2.fromOffset(10, 44),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = Box,
		},
		Children = {
			Creator:New("UIPadding", { Properties = { PaddingBottom = UDim.new(0, 10) } }),
		},
	})

	local TabBox = { Instance = Box, Pages = {} :: { [string]: Frame }, Buttons = {} :: { [string]: TextButton } }

	local function setActive(name: string)
		TabBox.Active = name
		for pageName, page in TabBox.Pages do
			page.Visible = pageName == name
		end
		for buttonName, button in TabBox.Buttons do
			button.BackgroundTransparency = buttonName == name and 0 or 1
		end
	end

	function TabBox:AddTab(name: string): Frame
		local TabButton = Creator:New("TextButton", {
			Properties = {
				Name = name,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.new(0, 0, 0, 24),
				Text = name,
				TextSize = 12,
				Font = Enum.Font.GothamMedium,
				BackgroundTransparency = 1,
				Parent = Selector,
			},
			Theme = { TextColor3 = "SubText", BackgroundColor3 = "Background" },
			Children = {
				Creator:New("UICorner"),
				Creator:New("UIPadding", {
					Properties = { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) },
				}),
			},
		})

		local Page = Creator:New("Frame", {
			Properties = {
				Name = name,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Visible = false,
				Parent = Content,
			},
			Children = {
				Creator:New("UIListLayout", { Properties = { Padding = UDim.new(0, 6) } }),
			},
		})

		self.Pages[name] = Page
		self.Buttons[name] = TabButton

		Creator:Connect(TabButton, TabButton.MouseButton1Click, function()
			setActive(name)
		end)

		if not self.Active then
			setActive(name)
		end

		return Page
	end

	return TabBox
end
