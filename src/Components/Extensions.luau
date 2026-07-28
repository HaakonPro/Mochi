local Creator = require("../Utils/Creator")
local Utils = require("../Utils")
local Icons = require("../Utils/Icons")

-- A small "installable extensions" system, deliberately separate from the
-- normal AddTab sidebar tabs (those are for the *script*'s own content --
-- these are little floating utility panels that live on top of it). Pinned
-- above the Footer instead of living inside the scrollable TabList, same
-- reasoning as Footer itself: it should stay visible no matter which tab or
-- how far scrolled.
--
-- Scope note: Roblox has no webview/iframe, and Sound only plays
-- Roblox-hosted audio assets -- there's no supported way to pull audio from
-- YouTube or Spotify from inside the client. Radio Player here works off a
-- plain Roblox audio asset ID instead, which is the closest real equivalent.
return function(context: {
	Mochi: any,
	Root: Frame,
	Sidebar: Frame,
	TabList: Frame,
	ContentArea: Frame,
	wrapElementContainer: (Instance, { [any]: any }) -> { [any]: any },
})
	local Mochi = context.Mochi
	local Root = context.Root
	local Sidebar = context.Sidebar
	local TabList = context.TabList
	local ContentArea = context.ContentArea
	local wrapElementContainer = context.wrapElementContainer

	local BAR_HEIGHT = 44

	-- TabList already reserved exactly enough room for Footer (120px) --
	-- carve the new bar's height out of that same reserved strip instead of
	-- just overlapping it.
	TabList.Size = UDim2.new(1, 0, 1, -120 - BAR_HEIGHT)

	local Section = Creator:New("Frame", {
		Properties = {
			Name = "Extensions",
			Size = UDim2.new(1, -24, 0, BAR_HEIGHT - 6),
			Position = UDim2.new(0, 12, 1, -53 - (BAR_HEIGHT - 6) - 6),
			BackgroundTransparency = 1,
			Parent = Sidebar,
		},
	})

	-- Same small-header convention as AddTabSection's own section labels.
	Creator:New("TextLabel", {
		Properties = {
			Name = "Header",
			Size = UDim2.new(1, 0, 0, 14),
			Text = "Extensions",
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = Section,
		},
		Theme = { TextColor3 = "SubText" },
	})

	local IconRow = Creator:New("Frame", {
		Properties = {
			Name = "IconRow",
			Size = UDim2.new(1, 0, 0, 24),
			Position = UDim2.fromOffset(0, 16),
			BackgroundTransparency = 1,
			Parent = Section,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) },
			}),
		},
	})

	-- Always last regardless of how many extensions get installed.
	local AddButton = Creator:New("TextButton", {
		Properties = {
			Name = "Add",
			Size = UDim2.fromOffset(24, 24),
			LayoutOrder = 1000,
			Text = "+",
			Font = Enum.Font.GothamBold,
			TextSize = 16,
			Parent = IconRow,
		},
		Theme = { BackgroundColor3 = "Background", TextColor3 = "SubText" },
		Children = {
			Creator:New("UICorner"),
		},
	})
	Utils.Hoverable(AddButton)

	----------------------------------------------------------------------
	-- Extension registry
	----------------------------------------------------------------------

	type ExtensionDef = {
		Id: string,
		Name: string,
		Icon: string,
		Description: string,
		Build: (Frame, (Instance, { [any]: any }) -> { [any]: any }) -> (),
	}

	local EXTENSIONS: { [string]: ExtensionDef } = {}
	local extensionOrder: { string } = {}

	local function registerExtension(def: ExtensionDef)
		EXTENSIONS[def.Id] = def
		table.insert(extensionOrder, def.Id)
	end

	-- Each extension is its own module under src/Extensions/ (same one-file-
	-- per-thing convention as src/Elements) -- add a new one by dropping a
	-- file there and registering it here. (Custom-icon loading turned out to
	-- be a developer API, not something end users pick from this gallery --
	-- it's still there as Mochi:RegisterImage/GetImage, just not listed here.)
	registerExtension(require("../Extensions/Radio"))
	registerExtension(require("../Extensions/Video"))
	registerExtension(require("../Extensions/Notes"))

	----------------------------------------------------------------------
	-- Floating extension panels -- built once per id (Build registers Flags,
	-- which can't be re-registered), then just shown/hidden after that so
	-- state (Notes text, Radio volume, etc.) survives closing the panel.
	----------------------------------------------------------------------

	-- This ScreenGui uses ZIndexBehavior.Global (confirmed live), where
	-- ZIndex is compared flatly across the *entire* tree instead of being
	-- scoped per-parent -- a child left at the default ZIndex 1 can still
	-- lose to unrelated ZIndex-1 content elsewhere (e.g. Dashboard cards),
	-- even though its own container is ZIndex 100. Setting the container's
	-- ZIndex alone is therefore not enough; every descendant needs it too,
	-- same reason the History/Search panels stamp it on each of their own
	-- hand-built children rather than relying on the container.
	local function forceZIndex(instance: Instance, zIndex: number)
		if instance:IsA("GuiObject") then
			instance.ZIndex = zIndex
		end
		for _, child in instance:GetChildren() do
			forceZIndex(child, zIndex)
		end
	end

	local panels: { [string]: Frame } = {}
	local panelOpenId: string? = nil

	-- Declared here (not down with installed/galleryButtons below) so
	-- toggleExtensionPanel -- which needs it for the isInside fix -- can
	-- close over the real local instead of an unrelated nil global.
	local sidebarButtons: { [string]: TextButton } = {}

	local function closeExtensionPanel()
		if panelOpenId and panels[panelOpenId] then
			panels[panelOpenId].Visible = false
			Utils.ClosePopover(panels[panelOpenId])
		end
		panelOpenId = nil
	end

	local function ensurePanel(id: string): Frame
		if panels[id] then
			return panels[id]
		end

		local def = EXTENSIONS[id]

		-- A real, roomy window now, not a corner popover -- Radio/Video
		-- grew well past a dozen rows once the requested extras (saved
		-- tracks, seek, a video preview) went in, and cramming that into a
		-- 340px-wide sidebar-anchored panel just felt small. Parented to
		-- ContentArea (not Root) and centered *within* it, so it scales
		-- with the window instead of a fixed pixel size, and never covers
		-- the Sidebar -- every other extension icon, and every normal tab,
		-- stays reachable while a panel's open (this never blocks input
		-- like the Gallery's backdrop does, on purpose: Radio Player is
		-- meant to keep playing while you go use something else).
		local Panel = Creator:New("Frame", {
			Properties = {
				Name = def.Name,
				Size = UDim2.new(0.86, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Visible = false,
				ZIndex = 100,
				Parent = ContentArea,
			},
			Theme = { BackgroundColor3 = "Header" },
			Children = {
				Creator:New("UICorner"),
			},
		})

		Creator:New("TextLabel", {
			Properties = {
				Name = "Title",
				Size = UDim2.new(1, -50, 0, 24),
				Position = UDim2.fromOffset(16, 12),
				Text = def.Name,
				Font = Enum.Font.GothamBold,
				TextSize = 16,
				Parent = Panel,
			},
			Theme = { TextColor3 = "Text" },
		})

		local CloseButton = Creator:New("TextButton", {
			Properties = {
				Name = "Close",
				Size = UDim2.fromOffset(20, 20),
				Position = UDim2.new(1, -14, 0, 14),
				AnchorPoint = Vector2.new(1, 0),
				Text = "",
				BackgroundTransparency = 1,
				Parent = Panel,
			},
		})
		Icons.X(CloseButton, 12).Position = UDim2.new(0.5, -6, 0.5, -6)
		Utils.Hoverable(CloseButton)
		Creator:Connect(CloseButton, CloseButton.MouseButton1Click, closeExtensionPanel)

		local Body = Creator:New("ScrollingFrame", {
			Properties = {
				Name = "Body",
				Size = UDim2.new(1, -32, 0, 0),
				Position = UDim2.fromOffset(16, 48),
				BackgroundTransparency = 1,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
				Parent = Panel,
			},
			Children = {
				Creator:New("UIListLayout", {
					Properties = { Padding = UDim.new(0, 8) },
				}),
				Creator:New("UIPadding", {
					Properties = { PaddingBottom = UDim.new(0, 16) },
				}),
			},
		})

		def.Build(Body, wrapElementContainer)
		forceZIndex(Panel, 100)
		Creator:ReTheme(Mochi.CurrentTheme)

		-- Shrink-to-fit under the cap, scroll past it -- UIListLayout's own
		-- AbsoluteContentSize is already up to date synchronously here. The
		-- cap itself is relative to ContentArea's *current* height (70% of
		-- it) rather than a fixed pixel count, so it's still generous on a
		-- resized-down window instead of either overflowing or being
		-- needlessly tiny on a maximized one.
		local listLayout = Body:FindFirstChildOfClass("UIListLayout") :: UIListLayout
		local contentHeight = listLayout.AbsoluteContentSize.Y + 16
		local maxBodyHeight = math.max(200, ContentArea.AbsoluteSize.Y * 0.7 - 48)
		Body.Size = UDim2.new(1, -32, 0, math.min(contentHeight, maxBodyHeight))

		panels[id] = Panel
		return Panel
	end

	local function toggleExtensionPanel(id: string)
		if panelOpenId == id then
			closeExtensionPanel()
			return
		end
		closeExtensionPanel()

		local Panel = ensurePanel(id)
		panelOpenId = id
		Panel.Visible = true

		-- isInside must also cover the sidebar icon itself, not just the
		-- panel -- OpenPopover's outside-click listener fires on mouse DOWN
		-- (before this button's own MouseButton1Click on mouse UP), so a
		-- second click on the SAME icon was closing the panel first as an
		-- "outside" click, then this function's own toggle saw panelOpenId
		-- already nil'd out and reopened it. Same fix the Bell/History pair
		-- already uses (isInside checks BellButton too, not just the panel).
		local Button = sidebarButtons[id]
		Utils.OpenPopover(Panel, closeExtensionPanel, function(point: Vector2): boolean
			return Utils.PointInGui(Panel, point) or (Button ~= nil and Utils.PointInGui(Button, point))
		end)
	end

	----------------------------------------------------------------------
	-- Install/uninstall -- toggles the sidebar icon button and the
	-- gallery row's Add/Remove label. Session-only (not persisted).
	----------------------------------------------------------------------

	local installed: { [string]: boolean } = {}
	local galleryButtons: { [string]: TextButton } = {}

	local function addSidebarButton(id: string)
		local def = EXTENSIONS[id]
		local Button = Creator:New("TextButton", {
			Properties = {
				Name = id,
				Size = UDim2.fromOffset(24, 24),
				LayoutOrder = table.find(extensionOrder, id) or 0,
				Text = def.Icon,
				TextSize = 13,
				Parent = IconRow,
			},
			Theme = { BackgroundColor3 = "Background" },
			Children = {
				Creator:New("UICorner"),
			},
		})
		Utils.Hoverable(Button)
		Creator:Connect(Button, Button.MouseButton1Click, function()
			toggleExtensionPanel(id)
		end)
		Creator:ReTheme(Mochi.CurrentTheme)
		sidebarButtons[id] = Button
	end

	local function uninstallExtension(id: string)
		if not installed[id] then
			return
		end
		installed[id] = false

		if panelOpenId == id then
			closeExtensionPanel()
		end

		local Button = sidebarButtons[id]
		if Button then
			Button:Destroy()
			sidebarButtons[id] = nil
		end

		local GalleryButton = galleryButtons[id]
		if GalleryButton then
			GalleryButton.Text = "Add"
		end
	end

	local function installExtension(id: string)
		if installed[id] then
			return
		end
		installed[id] = true
		addSidebarButton(id)

		local GalleryButton = galleryButtons[id]
		if GalleryButton then
			GalleryButton.Text = "Remove"
		end
	end

	----------------------------------------------------------------------
	-- Gallery modal -- the "sub window" the + button opens, listing every
	-- registered extension with an Add/Remove toggle.
	----------------------------------------------------------------------

	local GalleryOverlay = Creator:New("Frame", {
		Properties = {
			Name = "ExtensionGallery",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 200,
			Parent = Root,
		},
	})

	-- Dims and blocks clicks to whatever's behind it (Active via being a
	-- GuiButton) -- without that, a click meant to dismiss the gallery would
	-- also land on and activate a sidebar tab underneath it.
	Creator:New("TextButton", {
		Properties = {
			Name = "Backdrop",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 200,
			Parent = GalleryOverlay,
		},
	})

	local GalleryCard = Creator:New("Frame", {
		Properties = {
			Name = "Card",
			Size = UDim2.fromOffset(320, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 201,
			Parent = GalleryOverlay,
		},
		Theme = { BackgroundColor3 = "Header" },
		Children = {
			Creator:New("UICorner"),
		},
	})

	Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(1, -40, 0, 20),
			Position = UDim2.fromOffset(14, 12),
			Text = "Extensions",
			Font = Enum.Font.GothamBold,
			TextSize = 15,
			ZIndex = 201,
			Parent = GalleryCard,
		},
		Theme = { TextColor3 = "Text" },
	})

	local GalleryClose = Creator:New("TextButton", {
		Properties = {
			Name = "Close",
			Size = UDim2.fromOffset(18, 18),
			Position = UDim2.new(1, -12, 0, 14),
			AnchorPoint = Vector2.new(1, 0),
			Text = "",
			BackgroundTransparency = 1,
			ZIndex = 201,
			Parent = GalleryCard,
		},
	})
	Icons.X(GalleryClose, 11).Position = UDim2.new(0.5, -5.5, 0.5, -5.5)
	Utils.Hoverable(GalleryClose)

	local GalleryList = Creator:New("Frame", {
		Properties = {
			Name = "List",
			Size = UDim2.new(1, -24, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.fromOffset(12, 40),
			BackgroundTransparency = 1,
			ZIndex = 201,
			Parent = GalleryCard,
		},
		Children = {
			Creator:New("UIListLayout", { Properties = { Padding = UDim.new(0, 6) } }),
			Creator:New("UIPadding", { Properties = { PaddingBottom = UDim.new(0, 12) } }),
		},
	})

	-- Same Surface-card language as every other row-of-things in the app
	-- (Friend rows, History entries, Search results).
	for _, id in extensionOrder do
		local def = EXTENSIONS[id]

		local Row = Creator:New("Frame", {
			Properties = {
				Name = id,
				Size = UDim2.new(1, 0, 0, 54),
				ZIndex = 201,
				Parent = GalleryList,
			},
			Theme = { BackgroundColor3 = "Surface" },
			Children = {
				Creator:New("UICorner"),
			},
		})

		Creator:New("TextLabel", {
			Properties = {
				Name = "Icon",
				Size = UDim2.fromOffset(20, 20),
				Position = UDim2.fromOffset(10, 8),
				Text = def.Icon,
				TextSize = 16,
				ZIndex = 201,
				Parent = Row,
			},
		})

		Creator:New("TextLabel", {
			Properties = {
				Name = "Name",
				Size = UDim2.new(1, -150, 0, 16),
				Position = UDim2.fromOffset(38, 6),
				Text = def.Name,
				Font = Enum.Font.GothamBold,
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 201,
				Parent = Row,
			},
			Theme = { TextColor3 = "Text" },
		})

		Creator:New("TextLabel", {
			Properties = {
				Name = "Description",
				Size = UDim2.new(1, -150, 0, 28),
				Position = UDim2.fromOffset(38, 22),
				Text = def.Description,
				TextSize = 10,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
				ZIndex = 201,
				Parent = Row,
			},
			Theme = { TextColor3 = "SubText" },
		})

		local ActionButton = Creator:New("TextButton", {
			Properties = {
				Name = "Action",
				Size = UDim2.fromOffset(64, 26),
				Position = UDim2.new(1, -10, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5),
				Text = "Add",
				Font = Enum.Font.GothamMedium,
				TextSize = 12,
				ZIndex = 201,
				Parent = Row,
			},
			Theme = { BackgroundColor3 = "Header", TextColor3 = "Text" },
			Children = {
				Creator:New("UICorner"),
			},
		})
		Utils.Hoverable(ActionButton, 0.85)
		galleryButtons[id] = ActionButton

		Creator:Connect(ActionButton, ActionButton.MouseButton1Click, function()
			if installed[id] then
				uninstallExtension(id)
			else
				installExtension(id)
			end
		end)
	end

	local function closeGallery()
		GalleryOverlay.Visible = false
		Utils.ClosePopover(GalleryOverlay)
	end

	Creator:Connect(GalleryClose, GalleryClose.MouseButton1Click, closeGallery)

	Creator:Connect(AddButton, AddButton.MouseButton1Click, function()
		closeExtensionPanel()
		GalleryOverlay.Visible = true
		Utils.OpenPopover(GalleryOverlay, closeGallery, function(point: Vector2): boolean
			return Utils.PointInGui(GalleryCard, point)
		end)
	end)

	Creator:ReTheme(Mochi.CurrentTheme)
end
