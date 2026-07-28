local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Mochi = require(ReplicatedStorage:WaitForChild("Mochi"))

Mochi:Initialise()

-- Debug: press T to cycle themes in-context (so the module-state singleton
-- matches whatever the running UI actually uses, unlike command-bar execute_luau).
local themeCycle = { "Default", "Midnight", "Crimson", "Forest" }
local themeIndex = 1
UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe or input.KeyCode ~= Enum.KeyCode.T then
		return
	end
	themeIndex = themeIndex % #themeCycle + 1
	Mochi:SetTheme(themeCycle[themeIndex])
	print("Mochi | Theme set to", themeCycle[themeIndex])
end)

-- Debug: press E to round-trip test ExportConfig/ImportConfig.
UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe or input.KeyCode ~= Enum.KeyCode.E then
		return
	end
	local exported = Mochi:ExportConfig()
	print("Mochi | Exported:", exported)
	if exported then
		local ok = Mochi:ImportConfig(exported)
		print("Mochi | Re-imported ok:", ok)
	end
end)

-- Debug: press N to spawn a test notification with an Icon set.
UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe or input.KeyCode ~= Enum.KeyCode.N then
		return
	end
	Mochi:Notification({
		Title = "Icon Test",
		Flag = `icon_test_notif_{math.random(1, 1e9)}`,
		Content = "Should show a small icon thumbnail and a close X.",
		Icon = "rbxasset://textures/face.png",
		Duration = 60,
	})
	print("Mochi | Test notification sent")
end)

-- Debug: press M to fire 5 notifications at once (tests the visible cap).
UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe or input.KeyCode ~= Enum.KeyCode.M then
		return
	end
	for i = 1, 5 do
		Mochi:Notification({
			Title = `Cap Test {i}`,
			Flag = `cap_test_{i}_{math.random(1, 1e9)}`,
			Content = `Notification number {i}`,
			Duration = 60,
		})
	end
	print("Mochi | Fired 5 cap-test notifications")
end)

local Window = Mochi:CreateWindow({ Title = "Mochi Test", Flag = "main_window" })
print("Mochi | Window created:", Window.Instance:GetFullName())

Window:CreateHomeTab({
	Flag = "home_tab",
	Version = "v1.0",
	DiscordInvite = "example",
	SupportedExecutors = { "Roblox Studio" },
	Changelog = {
		Title = "Example Update",
		Date = "19/03/2026",
		Content = "This is a test changelog entry to confirm the card renders.",
	},
})

local MainSection = Window:AddTabSection("Main")
local MainTab = MainSection:AddTab("Main", nil, nil, nil, 2)

local ExtrasSection = Window:AddTabSection("Extras")
ExtrasSection:AddTab("Settings")
ExtrasSection:AddTab("About")

local LeftBox = MainTab:AddGroupbox("General", 1)

LeftBox:AddButton({
	Title = "Click Me",
	Icon = "✓",
	Flag = "test_button",
	Callback = function()
		print("Mochi | Button clicked")
	end,
})

LeftBox:AddToggle({
	Title = "Test Toggle",
	Flag = "test_toggle",
	Default = false,
	Tooltip = "This is a tooltip. Hover the row to see it.",
	Callback = function(value)
		print("Mochi | Toggle set to", value)
	end,
})

LeftBox:AddInput({
	Title = "Sell Amount",
	Flag = "test_input",
	Placeholder = "ex 999, 243k, 3m",
	ClearOnClick = true,
	Callback = function(value)
		print("Mochi | Input set to", value)
	end,
})

LeftBox:AddSlider({
	Title = "Volume",
	Flag = "test_slider",
	Min = 0,
	Max = 100,
	Default = 50,
	Callback = function(value)
		print("Mochi | Slider set to", value)
	end,
})

local RightBox = MainTab:AddGroupbox("Misc", 2)

RightBox:AddSection({ Flag = "test_section", Title = "Toggles" })

RightBox:AddToggle({
	Title = "Another Toggle",
	Flag = "test_toggle_2",
	Default = true,
	Callback = function(value)
		print("Mochi | Second toggle set to", value)
	end,
})

RightBox:AddSection({ Flag = "test_section_2", Title = "Mode" })

RightBox:AddSegmented({
	Title = "Farming Mode",
	Flag = "test_segmented",
	Options = { "Off", "Auto", "Manual" },
	Default = "Auto",
	Callback = function(value)
		print("Mochi | Segmented set to", value)
	end,
})

RightBox:AddRangeSlider({
	Title = "Level Range",
	Flag = "test_range_slider",
	Min = 1,
	Max = 100,
	Default = { 20, 60 },
	Callback = function(low, high)
		print("Mochi | Range set to", low, "-", high)
	end,
})

local Tabbox = MainTab:AddTabbox("Settings")

local GeneralSubTab = Tabbox:AddTab("General")
GeneralSubTab:AddToggle({
	Title = "Tabbox Toggle",
	Flag = "tabbox_toggle",
	Default = false,
	Callback = function(value)
		print("Mochi | Tabbox toggle set to", value)
	end,
})

local AdvancedSubTab = Tabbox:AddTab("Advanced")
AdvancedSubTab:AddButton({
	Title = "Advanced Button",
	Flag = "tabbox_button",
	Callback = function()
		print("Mochi | Tabbox button clicked")
	end,
})

local NewElementsBox = MainTab:AddGroupbox("New Elements")

NewElementsBox:AddParagraph({
	Flag = "test_paragraph",
	Title = "About",
	Content = "This groupbox demonstrates the new element types: Dropdown, ColorPicker, Image, and Viewport.",
})

NewElementsBox:AddDivider({ Flag = "test_divider" })

NewElementsBox:AddDropdown({
	Title = "Region",
	Flag = "test_dropdown",
	Options = { "NA", "EU", "ASIA", "OCE" },
	Default = "NA",
	Callback = function(value)
		print("Mochi | Dropdown set to", value)
	end,
})

NewElementsBox:AddDropdown({
	Title = "Modules",
	Flag = "test_dropdown_multi",
	Options = { "Combat", "Mining", "Trading" },
	Multi = true,
	Default = { "Combat" },
	Callback = function(value)
		print("Mochi | Multi-dropdown set to", table.concat(value, ", "))
	end,
})

NewElementsBox:AddLoading({
	Flag = "test_loading",
	Title = "Fetching data...",
})

NewElementsBox:AddColorPicker({
	Title = "Accent Color",
	Flag = "test_colorpicker",
	Default = Color3.fromRGB(120, 90, 230),
	Callback = function(color)
		print("Mochi | Color set to", color)
	end,
})

NewElementsBox:AddImage({
	Flag = "test_image",
	Image = "rbxasset://textures/face.png",
	Height = 80,
})

local ViewportModel = Instance.new("Part")
ViewportModel.Size = Vector3.new(4, 4, 4)
ViewportModel.Color = Color3.fromRGB(120, 90, 230)
ViewportModel.Material = Enum.Material.Neon

NewElementsBox:AddViewport({
	Flag = "test_viewport",
	Model = ViewportModel,
	Height = 140,
})

local start = os.clock()
local Notif = Mochi:Notification({
	Title = "Welcome",
	Flag = "welcome_notif",
	Content = "This is a test notification.",
	Duration = 5,
})
print("Mochi | Notification created:", Notif.Instance:GetFullName())

Notif.Instance:GetPropertyChangedSignal("Parent"):Connect(function()
	if Notif.Instance.Parent == nil then
		print(`Mochi | Notification removed after {os.clock() - start} seconds`)
	end
end)

Mochi:Notification({
	Title = "Second",
	Flag = "second_notif",
	Content = "This should stack below/on top of the first.",
	Duration = 10,
})

Mochi:Notification({
	Title = "Third",
	Flag = "third_notif",
	Content = "This should end up at the very bottom.",
	Duration = 10,
})
