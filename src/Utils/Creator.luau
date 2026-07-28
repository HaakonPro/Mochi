local Creator = {}

Creator.ClassDefaults = {
	Frame = { BorderSizePixel = 0 },
	ScrollingFrame = { BorderSizePixel = 0, ScrollBarThickness = 4 },
	TextLabel = {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextColor3 = Color3.fromRGB(225, 225, 230),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
	},
	TextButton = {
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.fromRGB(255, 255, 255),
	},
	TextBox = {
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		Font = Enum.Font.GothamMedium,
		TextColor3 = Color3.fromRGB(225, 225, 230),
		TextSize = 14,
	},
	ImageLabel = { BackgroundTransparency = 1 },
	ImageButton = { BackgroundTransparency = 1, AutoButtonColor = false },
	UICorner = { CornerRadius = UDim.new(0, 6) },
	UIListLayout = { SortOrder = Enum.SortOrder.LayoutOrder },
}

Creator.Presets = {
	Panel = { BackgroundColor3 = Color3.fromRGB(26, 26, 30) },
	Card = { BackgroundColor3 = Color3.fromRGB(35, 35, 40) },
}

-- NOT weak: a weak key here lets Lua's GC drop entries for instances that are
-- still alive and parented in the UI (engine-side parent/child links aren't
-- Lua references), which silently stops ReTheme from repainting them --
-- this was the actual cause of "theme doesn't apply everywhere." Cleanup
-- instead happens deterministically via Destroying, same pattern as Connections.
Creator.ThemeRegistry = {}

-- NOT weak: a live RBXScriptConnection to a service-level signal
-- (UserInputService.InputBegan, etc.) must be disconnected deterministically,
-- not "whenever Lua's GC gets around to it." Cleanup instead happens via the
-- owner's own Destroying signal, wired up the first time it's used.
Creator.Connections = {}

function Creator:New(class: string, options: {
	Preset: string?,
	Properties: { [string]: any }?,
	Theme: { [string]: string }?,
	Children: { Instance }?,
}?): Instance
	options = options or {}
	local inst = Instance.new(class)

	local base = self.ClassDefaults[class]
	if base then
		for key, value in base do
			(inst :: any)[key] = value
		end
	end

	if options.Preset then
		local preset = self.Presets[options.Preset]
		assert(preset, `Creator | Unknown preset "{options.Preset}"`)
		for key, value in preset do
			(inst :: any)[key] = value
		end
	end

	if options.Properties then
		for key, value in options.Properties do
			(inst :: any)[key] = value
		end
	end

	if options.Theme then
		self.ThemeRegistry[inst] = options.Theme
		for property, roleName in options.Theme do
			inst:SetAttribute("Theme_" .. property, roleName)
		end
		inst.Destroying:Once(function()
			self.ThemeRegistry[inst] = nil
		end)
	end

	if options.Children then
		for _, child in options.Children do
			child.Parent = inst
		end
	end

	return inst
end

function Creator:ReTheme(palette: { [string]: Color3 })
	for inst, mapping in self.ThemeRegistry do
		for property, roleName in mapping do
			local color = palette[roleName]
			if color then
				(inst :: any)[property] = color
			end
		end
	end
end

function Creator:Connect(owner: Instance, signal: RBXScriptSignal, callback: (...any) -> ())
	if not self.Connections[owner] then
		self.Connections[owner] = {}
		owner.Destroying:Once(function()
			self:DisconnectAll(owner)
		end)
	end

	local connection = signal:Connect(callback)
	table.insert(self.Connections[owner], connection)

	return connection
end

function Creator:DisconnectAll(owner: Instance?)
	if owner then
		for _, connection in self.Connections[owner] or {} do
			connection:Disconnect()
		end
		self.Connections[owner] = nil
		return
	end

	for instanceOwner in self.Connections do
		self:DisconnectAll(instanceOwner)
	end
end

return Creator
