local TweenService = game:GetService("TweenService")

local Creator = require("../Utils/Creator")
local Utils = require("../Utils")

local EXPAND_TWEEN_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local CHEVRON_TWEEN_INFO = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

return function(
	parent: Instance,
	config: {
		Title: string,
		Flag: string,
		Options: { string },
		Default: (string | { string })?,
		Multi: boolean?,
		Tooltip: string?,
		Callback: ((string | { string }) -> ())?,
	},
	Mochi
)
	assert(config.Title, "Mochi | AddDropdown requires a Title")
	assert(config.Options, "Mochi | AddDropdown requires Options")

	local multi = config.Multi or false

	-- Deliberately NOT AutomaticSize -- Roblox computes that from the full
	-- descendant bounding box regardless of ClipsDescendants on ListClip
	-- further down, so it would size Root as if the list were always open.
	-- Root's height is instead driven explicitly, in lockstep with ListClip,
	-- by setOpen below.
	local Root = Creator:New("Frame", {
		Properties = {
			Name = config.Flag,
			Size = UDim2.new(1, 0, 0, 32),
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
			Size = UDim2.new(0.5, -16, 1, 0),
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

	local Field = Creator:New("TextButton", {
		Properties = {
			Name = "Field",
			Size = UDim2.new(0.5, -16, 0, 22),
			Position = UDim2.new(1, -10, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Text = "",
			Parent = Header,
		},
		Theme = { BackgroundColor3 = "Surface" },
		Children = {
			Creator:New("UICorner"),
		},
	})
	Utils.Hoverable(Field, 0.7)

	local FieldLabel = Creator:New("TextLabel", {
		Properties = {
			Name = "SelectedLabel",
			Size = UDim2.new(1, -26, 1, 0),
			Position = UDim2.fromOffset(8, 0),
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = Field,
		},
		Theme = { TextColor3 = "Text" },
	})

	-- "▾" is a plain Unicode symbol, not in Roblox's default fonts (renders as
	-- a missing-glyph box) -- drawn from 2 rotated bars instead. The whole
	-- Frame gets rotated 180 on open/close, same as the old TextLabel was.
	local Chevron = Creator:New("Frame", {
		Properties = {
			Name = "Chevron",
			Size = UDim2.fromOffset(16, 22),
			Position = UDim2.fromOffset(4, 0),
			BackgroundTransparency = 1,
			Parent = Field,
		},
	})
	for _, side in { -1, 1 } do
		Creator:New("Frame", {
			Properties = {
				Size = UDim2.fromOffset(6, 1.5),
				Position = UDim2.new(0.5, side * 3, 0.5, -1),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Rotation = side * 40,
				BorderSizePixel = 0,
				Parent = Chevron,
			},
			Theme = { BackgroundColor3 = "SubText" },
		})
	end

	-- ListClip's height is what actually animates (clipped, starts at 0);
	-- List itself keeps AutomaticSize so its true content height is always
	-- known (even while visually clipped to nothing) as the tween target.
	local ListClip = Creator:New("Frame", {
		Properties = {
			Name = "ListClip",
			Size = UDim2.new(1, 0, 0, 0),
			Position = UDim2.fromOffset(0, 36),
			ClipsDescendants = true,
			BackgroundTransparency = 1,
			Parent = Root,
		},
	})

	local List = Creator:New("Frame", {
		Properties = {
			Name = "List",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = ListClip,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder },
			}),
		},
	})

	-- Type-to-filter -- always first in the list (LayoutOrder 0, options
	-- start at 1) rather than gated behind an option-count threshold, so
	-- every dropdown behaves the same way regardless of how long its list is.
	local SearchBox = Creator:New("TextBox", {
		Properties = {
			Name = "Search",
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 24),
			Text = "",
			PlaceholderText = "Search...",
			TextSize = 12,
			ClearTextOnFocus = false,
			Parent = List,
		},
		Theme = { TextColor3 = "Text", PlaceholderColor3 = "SubText", BackgroundColor3 = "Surface" },
		Children = {
			Creator:New("UICorner"),
			Creator:New("UIPadding", { Properties = { PaddingLeft = UDim.new(0, 8) } }),
		},
	})

	local Dropdown = { Instance = Root }
	local optionButtons: { [string]: TextButton } = {}
	local options = config.Options
	local open = false

	local selected: { [string]: boolean } = {}
	if multi and typeof(config.Default) == "table" then
		for _, name in config.Default :: { string } do
			selected[name] = true
		end
	elseif not multi and typeof(config.Default) == "string" then
		selected[config.Default :: string] = true
	end

	local function currentValue(): string | { string }
		if multi then
			local list = {}
			for _, name in options do
				if selected[name] then
					table.insert(list, name)
				end
			end
			return list
		end
		for _, name in options do
			if selected[name] then
				return name
			end
		end
		return ""
	end

	local function paintField()
		if multi then
			local list = currentValue() :: { string }
			FieldLabel.Text = #list == 0 and "None" or table.concat(list, ", ")
		else
			local value = currentValue() :: string
			FieldLabel.Text = value ~= "" and value or "Select..."
		end
	end

	local function paintOptions()
		for name, button in optionButtons do
			local idleTransparency = selected[name] and 0 or 1
			button:SetAttribute("HoverIdleTransparency", idleTransparency)
			button.BackgroundTransparency = idleTransparency
			local check = button:FindFirstChild("Check") :: TextLabel?
			if check then
				check.Text = selected[name] and "✓" or ""
			end
		end
	end

	local function setOpen(value: boolean)
		if value == open then
			return
		end
		open = value

		TweenService:Create(Chevron, CHEVRON_TWEEN_INFO, { Rotation = open and 180 or 0 }):Play()

		if open then
			-- List's own AutomaticSize already reflects its true content
			-- height even while ListClip is clipping it to nothing, so this
			-- is available as a tween target without ever showing it unclipped.
			local listHeight = List.AbsoluteSize.Y
			TweenService:Create(ListClip, EXPAND_TWEEN_INFO, { Size = UDim2.new(1, 0, 0, listHeight) }):Play()
			TweenService:Create(Root, EXPAND_TWEEN_INFO, { Size = UDim2.new(1, 0, 0, 36 + listHeight) }):Play()

			Utils.OpenPopover(Dropdown, function()
				setOpen(false)
			end, function(point: Vector2): boolean
				return Utils.PointInGui(Field, point) or Utils.PointInGui(ListClip, point)
			end)

			task.defer(function()
				SearchBox:CaptureFocus()
			end)
		else
			TweenService:Create(ListClip, EXPAND_TWEEN_INFO, { Size = UDim2.new(1, 0, 0, 0) }):Play()
			TweenService:Create(Root, EXPAND_TWEEN_INFO, { Size = UDim2.new(1, 0, 0, 32) }):Play()

			Utils.ClosePopover(Dropdown)
			SearchBox:ReleaseFocus()
			SearchBox.Text = ""
		end
	end

	function Dropdown:Set(value: string | { string })
		table.clear(selected)
		if multi then
			for _, name in value :: { string } do
				selected[name] = true
			end
		elseif value ~= "" then
			selected[value :: string] = true
		end
		Dropdown.Value = currentValue()
		paintField()
		paintOptions()
		if config.Callback then
			config.Callback(Dropdown.Value)
		end
	end

	local function buildOptions()
		for _, button in optionButtons do
			button:Destroy()
		end
		table.clear(optionButtons)

		for i, name in options do
			local OptionButton = Creator:New("TextButton", {
				Properties = {
					Name = name,
					LayoutOrder = i,
					Size = UDim2.new(1, 0, 0, 26),
					Text = "",
					BackgroundTransparency = 1,
					Parent = List,
				},
				Theme = { BackgroundColor3 = "Surface" },
				Children = {
					Creator:New("UICorner"),
					Creator:New("TextLabel", {
						Properties = {
							Name = "Label",
							Size = UDim2.new(1, -30, 1, 0),
							Position = UDim2.fromOffset(10, 0),
							Text = name,
							TextSize = 12,
						},
						Theme = { TextColor3 = "Text" },
					}),
					Creator:New("TextLabel", {
						Properties = {
							Name = "Check",
							Size = UDim2.fromOffset(20, 26),
							Position = UDim2.new(1, -24, 0, 0),
							TextSize = 12,
						},
						Theme = { TextColor3 = "Accent" },
					}),
				},
			})
			Utils.Hoverable(OptionButton, 0.85)
			optionButtons[name] = OptionButton

			Creator:Connect(OptionButton, OptionButton.MouseButton1Click, function()
				if multi then
					selected[name] = not selected[name] or nil
					Dropdown:Set(currentValue())
				else
					Dropdown:Set(name)
					setOpen(false)
				end
			end)
		end

		Creator:ReTheme(Mochi.CurrentTheme)
	end

	-- Snaps (doesn't tween) ListClip/Root to the list's current content
	-- height -- shared by SetOptions and the search filter, neither of which
	-- is a user-driven open/close so the height just needs to stay accurate,
	-- not animate.
	local function snapListHeight()
		if not open then
			return
		end
		local listHeight = List.AbsoluteSize.Y
		ListClip.Size = UDim2.new(1, 0, 0, listHeight)
		Root.Size = UDim2.new(1, 0, 0, 36 + listHeight)
	end

	-- Replaces the option list entirely (e.g. a "refresh saved configs"
	-- button); drops any current selection that's no longer a valid option.
	function Dropdown:SetOptions(newOptions: { string })
		options = newOptions

		for name in table.clone(selected) do
			if not table.find(options, name) then
				selected[name] = nil
			end
		end

		buildOptions()
		paintField()
		paintOptions()
		snapListHeight()
	end

	Creator:Connect(SearchBox, SearchBox:GetPropertyChangedSignal("Text"), function()
		local query = SearchBox.Text:lower()
		for name, button in optionButtons do
			button.Visible = query == "" or name:lower():find(query, 1, true) ~= nil
		end
		snapListHeight()
	end)

	buildOptions()

	Creator:Connect(Field, Field.MouseButton1Click, function()
		setOpen(not open)
	end)

	paintField()
	paintOptions()

	Creator:ReTheme(Mochi.CurrentTheme)

	return Dropdown
end
