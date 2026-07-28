local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Creator = require("../Utils/Creator")
local Utils = require("../Utils")
local Assets = require("../Utils/Assets")
local Icons = require("../Utils/Icons")
local Types = require("../types")
local GroupBoxBuilder = require("./GroupBox")
local TabBoxBuilder = require("./TabBox")
local NotificationComponent = require("./Notification")
local DashboardDetails = require("./DashboardDetails")
local Settings = require("./Settings")
local Extensions = require("./Extensions")

return function(config: Types.WindowConfig, Mochi)
	local Window = {
		Tabs = {},
		Config = config,
		HomeTabCreated = false,
	}

	local WINDOW_CORNER_RADIUS = UDim.new(0, 6)

	local Root = Creator:New("Frame", {
		Preset = "Panel",
		Properties = {
			Name = "MainWindow",
			Size = UDim2.fromOffset(800, 500),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Parent = Mochi.Instance,
		},
		Theme = { BackgroundColor3 = "Background" },
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = WINDOW_CORNER_RADIUS } }),
		},
	})

	-- Spans the full width of the window across the top -- like a normal
	-- desktop titlebar, dragging works anywhere up there, not just over the
	-- "Mochi Test" text. Sits behind the topbar icons/search/dots (ZIndex 0
	-- vs. their default 1) so those stay clickable; only empty top-strip
	-- background actually drags.
	local DragBar = Creator:New("Frame", {
		Properties = {
			Name = "DragBar",
			Size = UDim2.new(1, 0, 0, 56),
			ZIndex = 0,
			BackgroundTransparency = 1,
			Parent = Root,
		},
	})

	Utils.MakeDraggable(Root, DragBar)

	-- Drag-to-resize from the bottom-right corner -- previously the only way
	-- to change the window's size at all was the global Interface Scale
	-- slider buried in Settings, which scales everything (text included)
	-- rather than just giving the window more room.
	local ResizeHandle = Creator:New("TextButton", {
		Properties = {
			Name = "ResizeHandle",
			Size = UDim2.fromOffset(16, 16),
			Position = UDim2.new(1, 0, 1, 0),
			AnchorPoint = Vector2.new(1, 1),
			Text = "",
			BackgroundTransparency = 1,
			ZIndex = 10,
			Parent = Root,
		},
	})
	Icons.ResizeGrip(ResizeHandle, 12).Position = UDim2.new(0.5, -6, 0.5, -6)

	Utils.MakeResizable(Root, ResizeHandle, Vector2.new(600, 400), function(): Vector2
		local viewport = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1920, 1080)
		return viewport * 0.9
	end)

	-- Restores last session's Position/Size/Scale, if any was saved (see
	-- scheduleSaveGeometry below) -- keeps the Scale convention drag/resize
	-- already use: AnchorPoint (0.5, 0.5) with only the Offset ever changing.
	do
		local geometry = Mochi:LoadWindowGeometry()
		if geometry then
			Root.Position = UDim2.new(0.5, geometry.X, 0.5, geometry.Y)
			Root.Size = UDim2.fromOffset(geometry.Width, geometry.Height)
			Mochi.InterfaceScale = geometry.Scale
		end
	end

	-- Debounced (not one write per drag-frame) auto-save whenever the window
	-- moves, resizes, or its Interface Scale changes -- no explicit "save
	-- layout" action needed, it just persists across sessions on its own.
	local geometrySavePending = false
	local function scheduleSaveGeometry()
		if geometrySavePending then
			return
		end
		geometrySavePending = true
		task.delay(1, function()
			geometrySavePending = false
			Mochi:SaveWindowGeometry()
		end)
	end

	Creator:Connect(Root, Root:GetPropertyChangedSignal("Position"), scheduleSaveGeometry)
	Creator:Connect(Root, Root:GetPropertyChangedSignal("Size"), scheduleSaveGeometry)

	--// Sidebar: window title, scrollable tab list, pinned profile footer
	--
	-- ClipsDescendants + UICorner does NOT clip children to the rounded
	-- shape in Roblox -- that's a common misconception (verified directly:
	-- exaggerating Root's radius showed the right side rounding only because
	-- ContentArea is transparent and Root's own corner shows through it, while
	-- Sidebar -- opaque, flush against the left edge -- stayed perfectly
	-- square regardless). The actual fix: give Sidebar its own matching
	-- UICorner, then square its two RIGHT corners back off with small patches,
	-- since that edge is flush against ContentArea with no gap -- rounding it
	-- would reveal Root's differently-colored background through a notch.
	local Sidebar = Creator:New("Frame", {
		Properties = {
			Name = "Sidebar",
			Size = UDim2.new(0, 210, 1, 0),
			Parent = Root,
		},
		Theme = { BackgroundColor3 = "Header" },
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = WINDOW_CORNER_RADIUS } }),
		},
	})

	for _, anchor in { Vector2.new(1, 0), Vector2.new(1, 1) } do
		Creator:New("Frame", {
			Properties = {
				Size = UDim2.new(0, WINDOW_CORNER_RADIUS.Offset, 0, WINDOW_CORNER_RADIUS.Offset),
				Position = UDim2.new(1, 0, anchor.Y, 0),
				AnchorPoint = anchor,
				BorderSizePixel = 0,
				Parent = Sidebar,
			},
			Theme = { BackgroundColor3 = "Header" },
		})
	end

	local TitleRow = Creator:New("Frame", {
		Properties = {
			Name = "TitleRow",
			Size = UDim2.new(1, -24, 0, 44),
			Position = UDim2.fromOffset(16, 12),
			BackgroundTransparency = 1,
			Parent = Sidebar,
		},
	})

	local hasExtra = config.SubTitle ~= nil or config.Tags ~= nil

	Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = hasExtra and UDim2.new(1, 0, 0, 20) or UDim2.new(1, 0, 1, 0),
			Text = config.Title,
			TextSize = 16,
			Font = Enum.Font.GothamBold,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = hasExtra and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
			Parent = TitleRow,
		},
		Theme = { TextColor3 = "Text" },
	})

	if config.SubTitle then
		Creator:New("TextLabel", {
			Properties = {
				Name = "SubTitle",
				Size = UDim2.new(1, 0, 0, 14),
				Position = UDim2.fromOffset(0, 22),
				Text = config.SubTitle,
				TextSize = 11,
				Parent = TitleRow,
			},
			Theme = { TextColor3 = "SubText" },
		})
	end

	if config.Tags then
		local TagHolder = Creator:New("Frame", {
			Properties = {
				Name = "Tags",
				AutomaticSize = Enum.AutomaticSize.Y,
				Size = UDim2.new(1, 0, 0, 0),
				Position = UDim2.fromOffset(0, 22),
				BackgroundTransparency = 1,
				Parent = TitleRow,
			},
			Children = {
				Creator:New("UIListLayout", {
					Properties = {
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, 6),
					},
				}),
			},
		})

		for _, tag in config.Tags do
			Creator:New("TextLabel", {
				Properties = {
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.new(0, 0, 0, 20),
					Text = `  {tag.Title}  `,
					TextColor3 = tag.Color,
					TextSize = 11,
					Font = Enum.Font.GothamBold,
					Parent = TagHolder,
				},
				Children = {
					Creator:New("UICorner"),
				},
			})
		end
	end

	local TabList = Creator:New("Frame", {
		Properties = {
			Name = "TabList",
			Size = UDim2.new(1, 0, 1, -120),
			Position = UDim2.fromOffset(0, 64),
			BackgroundTransparency = 1,
			Parent = Sidebar,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = { Padding = UDim.new(0, 4) },
			}),
			Creator:New("UIPadding", {
				Properties = {
					PaddingLeft = UDim.new(0, 12),
					PaddingRight = UDim.new(0, 12),
				},
			}),
		},
	})

	-- Separates the pinned player footer from the tab list above it, same
	-- treatment as the Dashboard/tabs divider.
	Creator:New("Frame", {
		Properties = {
			Name = "FooterDivider",
			Size = UDim2.new(1, -24, 0, 2),
			Position = UDim2.new(0, 12, 1, -53),
			BackgroundTransparency = 0,
			Parent = Sidebar,
		},
		Theme = { BackgroundColor3 = "Text" },
	})

	local Footer = Creator:New("Frame", {
		Properties = {
			Name = "Footer",
			Size = UDim2.new(1, 0, 0, 52),
			Position = UDim2.new(0, 0, 1, -52),
			BackgroundTransparency = 1,
			Parent = Sidebar,
		},
	})

	-- Wraps the avatar + name so hovering anywhere across that row highlights
	-- it as one unit, not just the empty gaps between the labels/image.
	local ProfileButton = Creator:New("TextButton", {
		Properties = {
			Name = "Profile",
			Size = UDim2.new(1, -40, 1, 0),
			Text = "",
			BackgroundTransparency = 1,
			Parent = Footer,
		},
		Theme = { BackgroundColor3 = "Background" },
		Children = {
			Creator:New("UICorner"),
		},
	})
	Utils.Hoverable(ProfileButton)

	local Avatar = Creator:New("ImageLabel", {
		Properties = {
			Name = "Avatar",
			Size = UDim2.fromOffset(34, 34),
			Position = UDim2.fromOffset(16, 4),
			Parent = ProfileButton,
		},
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
		},
	})

	Creator:New("TextLabel", {
		Properties = {
			Name = "DisplayName",
			Size = UDim2.new(1, -66, 0, 16),
			Position = UDim2.fromOffset(58, 8),
			Text = Players.LocalPlayer.DisplayName,
			TextSize = 13,
			Font = Enum.Font.GothamBold,
			Parent = ProfileButton,
		},
		Theme = { TextColor3 = "Text" },
	})

	Creator:New("TextLabel", {
		Properties = {
			Name = "Username",
			Size = UDim2.new(1, -66, 0, 14),
			Position = UDim2.fromOffset(58, 25),
			Text = "@" .. Players.LocalPlayer.Name,
			TextSize = 11,
			Parent = ProfileButton,
		},
		Theme = { TextColor3 = "SubText" },
	})

	local SettingsButton = Creator:New("TextButton", {
		Properties = {
			Name = "Settings",
			Size = UDim2.fromOffset(24, 24),
			Position = UDim2.new(1, -16, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Text = "⚙️",
			TextSize = 15,
			BackgroundTransparency = 1,
			Parent = Footer,
		},
		Theme = { BackgroundColor3 = "Background", TextColor3 = "SubText" },
		Children = {
			Creator:New("UICorner"),
		},
	})
	Utils.Hoverable(SettingsButton)

	Assets.GetPlayerThumbnail(
		Players.LocalPlayer.UserId,
		Enum.ThumbnailType.HeadShot,
		Enum.ThumbnailSize.Size100x100,
		function(content)
			Avatar.Image = content
		end
	)

	--// Content area: a thin top bar + the tab pages beneath it
	local ContentArea = Creator:New("Frame", {
		Properties = {
			Name = "ContentArea",
			Size = UDim2.new(1, -210, 1, 0),
			Position = UDim2.fromOffset(210, 0),
			BackgroundTransparency = 1,
			Parent = Root,
		},
	})

	local TopBar = Creator:New("Frame", {
		Properties = {
			Name = "TopBar",
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundTransparency = 1,
			Parent = ContentArea,
		},
	})

	Creator:New("TextLabel", {
		Properties = {
			Name = "Version",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			Position = UDim2.fromOffset(16, 0),
			Text = config.Version or "v1.0",
			TextSize = 12,
			Parent = TopBar,
		},
		Theme = { TextColor3 = "SubText" },
	})

	local TopBarIcons = Creator:New("Frame", {
		Properties = {
			Name = "Icons",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			Position = UDim2.new(1, -16, 0, 0),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 1,
			Parent = TopBar,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = {
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 12),
				},
			}),
		},
	})

	local SearchButton = Creator:New("TextButton", {
		Properties = {
			Name = "SearchButton",
			LayoutOrder = 0,
			Size = UDim2.fromOffset(20, 20),
			Text = "",
			BackgroundTransparency = 1,
			Parent = TopBarIcons,
		},
	})
	Icons.Search(SearchButton, 16).Position = UDim2.new(0.5, -8, 0.5, -8)

	-- Grows from 0 width as a sibling inside the same right-anchored,
	-- horizontally-listed Icons row -- expanding it naturally reflows the
	-- bell/dots further right while the row's own right edge stays pinned,
	-- which reads as the search field pushing everything else out of the way.
	local SearchFieldClip = Creator:New("Frame", {
		Properties = {
			Name = "SearchFieldClip",
			LayoutOrder = 1,
			Size = UDim2.new(0, 0, 1, 0),
			ClipsDescendants = true,
			BackgroundTransparency = 1,
			Parent = TopBarIcons,
		},
	})

	local SearchBox = Creator:New("TextBox", {
		Properties = {
			Name = "SearchBox",
			Text = "",
			Size = UDim2.fromOffset(160, 22),
			Position = UDim2.new(0, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			PlaceholderText = "Search this tab...",
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			Parent = SearchFieldClip,
		},
		Theme = { TextColor3 = "Text", PlaceholderColor3 = "SubText", BackgroundColor3 = "Surface" },
		Children = {
			Creator:New("UICorner"),
			Creator:New("UIPadding", {
				Properties = { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 22) },
			}),
		},
	})

	-- Explicit close affordance -- clicking the search icon again also
	-- closes it, but that's not obviously discoverable once it's already open.
	local SearchCloseButton = Creator:New("TextButton", {
		Properties = {
			Name = "Close",
			Size = UDim2.fromOffset(18, 18),
			Position = UDim2.new(1, -4, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Text = "",
			BackgroundTransparency = 1,
			Parent = SearchBox,
		},
	})
	Icons.X(SearchCloseButton, 10).Position = UDim2.new(0.5, -5, 0.5, -5)

	-- Overflow panel: was 4 icons crammed permanently into the top bar
	-- (originally bell + 3 decorative dots that never did anything -- the
	-- dots got cut entirely) -- now tucked behind a single kebab button and
	-- slid out on demand, same grow-the-row-leftward mechanic as Search.
	local OverflowPanelClip = Creator:New("Frame", {
		Properties = {
			Name = "OverflowPanelClip",
			LayoutOrder = 2,
			Size = UDim2.new(0, 0, 1, 0),
			ClipsDescendants = true,
			BackgroundTransparency = 1,
			Parent = TopBarIcons,
		},
	})

	local OverflowPanel = Creator:New("Frame", {
		Properties = {
			Name = "OverflowPanel",
			Size = UDim2.fromOffset(20, 20),
			Position = UDim2.new(0, 0, 0.5, -10),
			BackgroundTransparency = 1,
			Parent = OverflowPanelClip,
		},
	})

	local BellButton = Creator:New("TextButton", {
		Properties = {
			Name = "Bell",
			Size = UDim2.fromOffset(20, 20),
			Text = "",
			BackgroundTransparency = 1,
			Parent = OverflowPanel,
		},
	})
	Icons.Bell(BellButton, 16).Position = UDim2.new(0.5, -8, 0.5, -8)

	-- Unread count pill -- bound to an IntValue (not polled) so it reacts
	-- immediately to a new notification arriving while the window is open.
	-- Shows the actual number (capped "9+") rather than a bare dot, so you
	-- know roughly how much you're about to see before opening the panel.
	local BellBadge = Creator:New("Frame", {
		Properties = {
			Name = "Badge",
			Size = UDim2.fromOffset(14, 14),
			Position = UDim2.new(1, 2, 0, -4),
			AnchorPoint = Vector2.new(1, 0),
			Visible = NotificationComponent.UnreadValue.Value > 0,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = BellButton,
		},
		Theme = { BackgroundColor3 = "Accent" },
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
			Creator:New("TextLabel", {
				Properties = {
					Name = "Count",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Text = "",
					Font = Enum.Font.GothamBold,
					TextSize = 9,
					TextColor3 = Color3.new(1, 1, 1),
					ZIndex = 2,
				},
			}),
		},
	})
	local BellBadgeCount = BellBadge:FindFirstChild("Count") :: TextLabel

	local function updateBellBadge()
		local count = NotificationComponent.UnreadValue.Value
		BellBadge.Visible = count > 0
		BellBadgeCount.Text = count > 9 and "9+" or tostring(count)
	end
	Creator:Connect(BellBadge, NotificationComponent.UnreadValue:GetPropertyChangedSignal("Value"), updateBellBadge)
	updateBellBadge()

	-- History panel: floats below the topbar over whatever tab is open
	-- (high ZIndex), rather than trying to track the Bell's own shifting
	-- AbsolutePosition -- it only ever opens near the top-right corner
	-- anyway, so a fixed anchor there reads the same to the user.
	-- No UIStroke border -- nothing else that reads as a "card" in this app
	-- (Groupbox, TabBox, Dashboard cards) has one, just a solid Header fill;
	-- adding one here was an invented convention that made this read as a
	-- tooltip/dropdown rather than a native part of the interface.
	local HistoryPanel = Creator:New("Frame", {
		Properties = {
			Name = "NotificationHistory",
			Size = UDim2.fromOffset(280, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.new(1, -16, 0, 44),
			AnchorPoint = Vector2.new(1, 0),
			Visible = false,
			ZIndex = 100,
			Parent = ContentArea,
		},
		Theme = { BackgroundColor3 = "Header" },
		Children = {
			Creator:New("UICorner"),
		},
	})

	-- Matches every other card/groupbox's own title convention (bold, 14px,
	-- sat right above the body) instead of the panel just starting straight
	-- into a bare list.
	Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(1, -70, 0, 20),
			Position = UDim2.fromOffset(10, 8),
			Text = "Notifications",
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			ZIndex = 100,
			Parent = HistoryPanel,
		},
		Theme = { TextColor3 = "Text" },
	})

	local ClearHistoryButton = Creator:New("TextButton", {
		Properties = {
			Name = "Clear",
			Size = UDim2.fromOffset(50, 20),
			Position = UDim2.new(1, -10, 0, 8),
			AnchorPoint = Vector2.new(1, 0),
			Text = "Clear",
			Font = Enum.Font.Gotham,
			TextSize = 11,
			ZIndex = 100,
			Parent = HistoryPanel,
		},
		Theme = { TextColor3 = "SubText" },
	})
	Utils.Hoverable(ClearHistoryButton, 0.85)

	-- A real scrolling viewport, not AutomaticSize -- that let the panel
	-- (and the window itself) just keep growing off the bottom of the
	-- screen once there were enough entries, instead of capping and
	-- scrolling like every other list in the app does.
	local HISTORY_LIST_MAX_HEIGHT = 320
	local HistoryList = Creator:New("ScrollingFrame", {
		Properties = {
			Name = "List",
			Size = UDim2.new(1, 0, 0, 0),
			Position = UDim2.fromOffset(0, 32),
			BackgroundTransparency = 1,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			ZIndex = 100,
			Parent = HistoryPanel,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder },
			}),
			Creator:New("UIPadding", {
				Properties = {
					PaddingLeft = UDim.new(0, 10),
					PaddingRight = UDim.new(0, 10),
					PaddingBottom = UDim.new(0, 10),
				},
			}),
		},
	})

	-- >1hr shows a clock time, else a relative "just now"/"Xm ago" -- exact
	-- timestamps aren't very meaningful for something you're glancing at.
	local function formatHistoryTime(recordedAt: number): string
		local elapsed = os.time() - recordedAt
		if elapsed < 60 then
			return "Just now"
		elseif elapsed < 3600 then
			return `{elapsed // 60}m ago`
		end
		return os.date("%H:%M", recordedAt) :: string
	end

	local function rebuildHistoryPanel()
		for _, child in HistoryList:GetChildren() do
			if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
				child:Destroy()
			end
		end

		local history = NotificationComponent.History
		if #history == 0 then
			Creator:New("TextLabel", {
				Properties = {
					Size = UDim2.new(1, 0, 0, 16),
					Text = "No notifications yet.",
					TextSize = 12,
					ZIndex = 100,
					Parent = HistoryList,
				},
				Theme = { TextColor3 = "SubText" },
			})
			Creator:ReTheme(Mochi.CurrentTheme)
			HistoryList.Size = UDim2.new(1, 0, 0, 26)
			return
		end

		-- Most recent first, capped to the last 20 shown even though History
		-- itself can hold up to 50 -- this is a glance list, not an archive.
		local shown = 0
		for i = #history, 1, -1 do
			if shown >= 20 then
				break
			end
			shown += 1
			local record = history[i]

			-- Same Surface-card + icon-slot language as the Friend/Player
			-- rows elsewhere, instead of a bare list of text -- this panel
			-- used to look nothing like the rest of the app.
			local Entry = Creator:New("Frame", {
				Properties = {
					Name = `Entry{i}`,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					ZIndex = 100,
					Parent = HistoryList,
				},
				Theme = { BackgroundColor3 = "Surface" },
				Children = {
					Creator:New("UICorner"),
					Creator:New("UIPadding", {
						Properties = {
							PaddingLeft = UDim.new(0, 8),
							PaddingRight = UDim.new(0, 8),
							PaddingTop = UDim.new(0, 8),
							PaddingBottom = UDim.new(0, 8),
						},
					}),
				},
			})
			Utils.Hoverable(Entry, 0.85)

			-- Rounded square, not a circle -- matches the icon shape the
			-- toast itself already uses (Notification.luau's own Icon),
			-- rather than borrowing the circular-avatar look that's
			-- specifically a "this is a photo of a person" convention
			-- elsewhere (Friend/Player rows).
			local IconSlot = Creator:New("Frame", {
				Properties = {
					Name = "IconSlot",
					Size = UDim2.fromOffset(24, 24),
					ZIndex = 100,
					Parent = Entry,
				},
				Theme = { BackgroundColor3 = "Header" },
				Children = {
					Creator:New("UICorner"),
				},
			})
			if record.Icon then
				Creator:New("ImageLabel", {
					Properties = {
						Size = UDim2.fromScale(1, 1),
						Image = typeof(record.Icon) == "number" and `rbxassetid://{record.Icon}` or record.Icon,
						ZIndex = 100,
						Parent = IconSlot,
					},
					Children = {
						Creator:New("UICorner"),
					},
				})
			else
				Icons.Bell(IconSlot, 14).Position = UDim2.new(0.5, -7, 0.5, -7)
			end

			local TextStack = Creator:New("Frame", {
				Properties = {
					Name = "TextStack",
					Size = UDim2.new(1, -32, 0, 0),
					Position = UDim2.fromOffset(32, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					ZIndex = 100,
					Parent = Entry,
				},
			})

			Creator:New("TextLabel", {
				Properties = {
					Size = UDim2.new(1, -50, 0, 15),
					Text = record.Title,
					Font = Enum.Font.GothamBold,
					TextSize = 12,
					ZIndex = 100,
					Parent = TextStack,
				},
				Theme = { TextColor3 = "Text" },
			})

			Creator:New("TextLabel", {
				Properties = {
					Size = UDim2.new(0, 46, 0, 15),
					Position = UDim2.new(1, -46, 0, 0),
					Text = formatHistoryTime(record.Time),
					TextSize = 10,
					TextXAlignment = Enum.TextXAlignment.Right,
					ZIndex = 100,
					Parent = TextStack,
				},
				Theme = { TextColor3 = "SubText" },
			})

			Creator:New("TextLabel", {
				Properties = {
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					Position = UDim2.fromOffset(0, 16),
					Text = record.Content,
					TextWrapped = true,
					TextSize = 11,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 100,
					Parent = TextStack,
				},
				Theme = { TextColor3 = "SubText" },
			})
		end

		-- Registering a Theme on Creator:New doesn't paint the color
		-- immediately, only on the next ReTheme -- these entries are built
		-- long after the app's initial ReTheme pass, so without this they'd
		-- just sit at Roblox's stock default gray forever.
		Creator:ReTheme(Mochi.CurrentTheme)

		-- Shrink-to-fit when there's only a few entries, cap-and-scroll once
		-- there are enough to exceed the max -- UIListLayout's own
		-- AbsoluteContentSize is already up to date synchronously here,
		-- no need to wait a frame for it.
		local listLayout = HistoryList:FindFirstChildOfClass("UIListLayout") :: UIListLayout
		local contentHeight = listLayout.AbsoluteContentSize.Y + 10
		HistoryList.Size = UDim2.new(1, 0, 0, math.min(contentHeight, HISTORY_LIST_MAX_HEIGHT))
	end

	Creator:Connect(ClearHistoryButton, ClearHistoryButton.MouseButton1Click, function()
		NotificationComponent:ClearHistory()
		rebuildHistoryPanel()
	end)

	local historyOpen = false
	local function setHistoryOpen(value: boolean)
		if value == historyOpen then
			return
		end
		historyOpen = value
		HistoryPanel.Visible = value

		if value then
			rebuildHistoryPanel()
			NotificationComponent:MarkRead()
			Utils.OpenPopover(HistoryPanel, function()
				setHistoryOpen(false)
			end, function(point: Vector2): boolean
				return Utils.PointInGui(BellButton, point) or Utils.PointInGui(HistoryPanel, point)
			end)
		else
			Utils.ClosePopover(HistoryPanel)
		end
	end

	Creator:Connect(BellButton, BellButton.MouseButton1Click, function()
		setHistoryOpen(not historyOpen)
	end)

	local OverflowButton = Creator:New("TextButton", {
		Properties = {
			Name = "OverflowButton",
			LayoutOrder = 3,
			Size = UDim2.fromOffset(20, 20),
			Text = "",
			BackgroundTransparency = 1,
			Parent = TopBarIcons,
		},
	})
	Icons.Kebab(OverflowButton, 16).Position = UDim2.new(0.5, -8, 0.5, -8)

	local SEARCH_TWEEN_INFO = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local searchOpen = false

	-- The real implementation lives further down (it needs Pages/PageLayout/
	-- pageToTab, which aren't built yet at this point in the file) -- this
	-- forward declaration just lets closeSearch and the Text-changed
	-- connection above it call whatever gets assigned later.
	local updateSearchResults: ((string) -> ())? = nil

	-- Set whenever a search actually has a top match, read by the
	-- FocusLost/enterPressed handler below so Enter jumps straight to it
	-- without requiring a mouse click.
	local firstSearchMatch: { Title: string, Tab: any }? = nil

	local overflowOpen = false

	local function closeOverflow()
		if not overflowOpen then
			return
		end
		overflowOpen = false
		TweenService:Create(OverflowPanelClip, SEARCH_TWEEN_INFO, { Size = UDim2.new(0, 0, 1, 0) }):Play()
	end

	local function closeSearch()
		if not searchOpen then
			return
		end
		searchOpen = false
		SearchBox:ReleaseFocus()
		SearchBox.Text = ""
		if updateSearchResults then
			updateSearchResults("")
		end
		TweenService:Create(SearchFieldClip, SEARCH_TWEEN_INFO, { Size = UDim2.new(0, 0, 1, 0) }):Play()
	end

	Creator:Connect(SearchCloseButton, SearchCloseButton.MouseButton1Click, closeSearch)

	-- Icon only opens search now -- the "✕" is the single, sole close
	-- affordance (having the icon double as a toggle read as two different
	-- close mechanisms once the explicit close button was added).
	Creator:Connect(SearchButton, SearchButton.MouseButton1Click, function()
		if searchOpen then
			return
		end
		closeOverflow()
		searchOpen = true
		TweenService:Create(SearchFieldClip, SEARCH_TWEEN_INFO, { Size = UDim2.new(0, 160, 1, 0) }):Play()
		task.defer(function()
			SearchBox:CaptureFocus()
		end)
	end)

	Creator:Connect(SearchBox, SearchBox:GetPropertyChangedSignal("Text"), function()
		if updateSearchResults then
			updateSearchResults(SearchBox.Text)
		end
	end)

	-- Kebab button toggles the overflow panel open/closed (unlike Search,
	-- there's no text entry to "release focus" from, so a plain toggle is
	-- fine here -- no ambiguity about two competing close mechanisms).
	Creator:Connect(OverflowButton, OverflowButton.MouseButton1Click, function()
		if overflowOpen then
			closeOverflow()
			return
		end
		closeSearch()
		overflowOpen = true
		TweenService:Create(OverflowPanelClip, SEARCH_TWEEN_INFO, { Size = UDim2.new(0, 20, 1, 0) }):Play()
	end)

	local Pages = Creator:New("Frame", {
		Properties = {
			Name = "Pages",
			Size = UDim2.new(1, 0, 1, -40),
			Position = UDim2.fromOffset(0, 40),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Parent = ContentArea,
		},
		Children = {
			Creator:New("UIPageLayout", {
				Properties = {
					EasingStyle = Enum.EasingStyle.Quint,
					TweenTime = 0.25,
					FillDirection = Enum.FillDirection.Vertical,
					ScrollWheelInputEnabled = false,
					TouchInputEnabled = false,
					GamepadInputEnabled = false,
				},
			}),
		},
	})
	local PageLayout = Pages:FindFirstChildOfClass("UIPageLayout") :: UIPageLayout

	-- Populated by registerTab -- lets the global search results panel map a
	-- matched element back to which top-level tab owns it, to jump there.
	-- Dashboard/Settings/detail pages aren't registered here (they don't go
	-- through registerTab), so global search only covers regular AddTab tabs.
	local pageToTab: { [Instance]: { [any]: any } } = {}

	Creator:ReTheme(Mochi.CurrentTheme)

	Window.Instance = Root
	Window.Sidebar = TabList
	Window.Pages = Pages

	-- `activeButton == nil` deactivates every sidebar tab (used when the
	-- Settings page -- which isn't one of these buttons -- becomes active).
	local function setActiveButton(activeButton: TextButton?)
		closeSearch()
		closeOverflow()

		for _, button in TabList:GetDescendants() do
			if button:IsA("TextButton") then
				local idleTransparency = button == activeButton and 0 or 1
				button:SetAttribute("HoverIdleTransparency", idleTransparency)
				TweenService:Create(button, TweenInfo.new(0.15), {
					BackgroundTransparency = idleTransparency,
				}):Play()

				local iconLabel = button:FindFirstChild("Icon") :: TextLabel?
				local labelLabel = button:FindFirstChild("Label") :: TextLabel?
				local role = button == activeButton and "Text" or "SubText"
				if iconLabel then
					iconLabel.TextColor3 = Mochi.CurrentTheme[role]
				end
				if labelLabel then
					labelLabel.TextColor3 = Mochi.CurrentTheme[role]
					labelLabel.Font = button == activeButton and Enum.Font.GothamBold or Enum.Font.GothamMedium
				end
			end
		end

		SettingsButton:SetAttribute("HoverIdleTransparency", 1)
		TweenService:Create(SettingsButton, TweenInfo.new(0.15), { BackgroundTransparency = 1 }):Play()
	end

	-- Global search results: same floating-panel convention as the
	-- notification History panel (fixed top-right anchor, high ZIndex,
	-- Utils popover coordination) -- typing now finds a match on *any* tab
	-- and jumps there, instead of only filtering elements already visible on
	-- the current one.
	-- No UIStroke border, same reasoning as the History panel above.
	local SearchResultsPanel = Creator:New("Frame", {
		Properties = {
			Name = "SearchResults",
			Size = UDim2.fromOffset(280, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.new(1, -16, 0, 44),
			AnchorPoint = Vector2.new(1, 0),
			Visible = false,
			ZIndex = 100,
			Parent = ContentArea,
		},
		Theme = { BackgroundColor3 = "Header" },
		Children = {
			Creator:New("UICorner"),
		},
	})

	-- Same title convention as the History panel (and every card/groupbox
	-- in the app) -- these two popovers used to be the only UI in the whole
	-- window that just started straight into a bare list.
	local SearchResultsTitle = Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			Size = UDim2.new(1, -20, 0, 20),
			Position = UDim2.fromOffset(10, 8),
			Text = "Search Results",
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			ZIndex = 100,
			Parent = SearchResultsPanel,
		},
		Theme = { TextColor3 = "Text" },
	})

	-- Same fix as the History panel: a real capped scrolling viewport
	-- instead of AutomaticSize, which just kept growing the panel (and the
	-- window) off the bottom of the screen with enough matches.
	local SEARCH_RESULTS_MAX_HEIGHT = 320
	local SearchResultsList = Creator:New("ScrollingFrame", {
		Properties = {
			Name = "List",
			Size = UDim2.new(1, 0, 0, 0),
			Position = UDim2.fromOffset(0, 32),
			BackgroundTransparency = 1,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			ZIndex = 100,
			Parent = SearchResultsPanel,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder },
			}),
			Creator:New("UIPadding", {
				Properties = {
					PaddingLeft = UDim.new(0, 6),
					PaddingRight = UDim.new(0, 6),
					PaddingBottom = UDim.new(0, 6),
				},
			}),
		},
	})

	-- Walks up from a matched element to the direct child of Pages that owns
	-- it (i.e. the top-level tab page), so it can be looked up in pageToTab.
	local function findOwningPage(instance: Instance): Instance?
		local current: Instance? = instance
		while current and current.Parent ~= Pages do
			current = current.Parent
		end
		return current
	end

	local MAX_SEARCH_RESULTS = 20

	updateSearchResults = function(query: string)
		query = query:lower()

		for _, child in SearchResultsList:GetChildren() do
			if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
				child:Destroy()
			end
		end

		if query == "" then
			SearchResultsPanel.Visible = false
			Utils.ClosePopover(SearchResultsPanel)
			return
		end

		local matches = {}
		for _, element in Mochi.Flags do
			if typeof(element) == "table" and typeof(element.Instance) == "Instance" then
				local title = element.Instance:GetAttribute("SearchTitle")
				if title and title:lower():find(query, 1, true) then
					local page = findOwningPage(element.Instance)
					local tab = page and pageToTab[page]
					if tab then
						table.insert(matches, { Title = title, Tab = tab })
						if #matches >= MAX_SEARCH_RESULTS then
							break
						end
					end
				end
			end
		end

		firstSearchMatch = matches[1]
		SearchResultsTitle.Text = if #matches > 0 then `Search Results ({#matches})` else "Search Results"
		SearchResultsPanel.Visible = true
		Utils.OpenPopover(SearchResultsPanel, closeSearch, function(point: Vector2): boolean
			return Utils.PointInGui(SearchFieldClip, point) or Utils.PointInGui(SearchResultsPanel, point)
		end)

		if #matches == 0 then
			Creator:New("TextLabel", {
				Properties = {
					Size = UDim2.new(1, 0, 0, 24),
					Text = "No matches.",
					TextSize = 12,
					ZIndex = 100,
					Parent = SearchResultsList,
				},
				Theme = { TextColor3 = "SubText" },
			})
			Creator:ReTheme(Mochi.CurrentTheme)
			SearchResultsList.Size = UDim2.new(1, 0, 0, 30)
			return
		end

		for _, match in matches do
			-- Exactly Dropdown's own option-row convention (Surface bg,
			-- UICorner, left-aligned label, hover fade) -- this is a "pick
			-- from a list" interaction, and that's the pattern the rest of
			-- the app already uses for exactly that, rather than inventing
			-- a new icon-badge row style nothing else here has.
			local ResultButton = Creator:New("TextButton", {
				Properties = {
					Size = UDim2.new(1, 0, 0, 34),
					Text = "",
					ZIndex = 100,
					Parent = SearchResultsList,
				},
				Theme = { BackgroundColor3 = "Surface" },
				Children = {
					Creator:New("UICorner"),
				},
			})
			Utils.Hoverable(ResultButton, 0.85)

			Creator:New("TextLabel", {
				Properties = {
					Size = UDim2.new(1, -20, 0, 16),
					Position = UDim2.fromOffset(10, 5),
					Text = match.Title,
					Font = Enum.Font.GothamMedium,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 100,
					Parent = ResultButton,
				},
				Theme = { TextColor3 = "Text" },
			})

			Creator:New("TextLabel", {
				Properties = {
					Size = UDim2.new(1, -20, 0, 12),
					Position = UDim2.fromOffset(10, 19),
					Text = `in {match.Tab.Name}`,
					TextSize = 10,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					ZIndex = 100,
					Parent = ResultButton,
				},
				Theme = { TextColor3 = "SubText" },
			})

			Creator:Connect(ResultButton, ResultButton.MouseButton1Click, function()
				closeSearch()
				PageLayout:JumpTo(match.Tab.Instance)
				setActiveButton(match.Tab.Button)
				Window.CurrentTab = match.Tab
			end)
		end

		-- Same reason as the History panel's rebuild: a Theme registered on
		-- Creator:New doesn't paint until the next ReTheme, and this runs
		-- long after the app's initial pass.
		Creator:ReTheme(Mochi.CurrentTheme)

		local listLayout = SearchResultsList:FindFirstChildOfClass("UIListLayout") :: UIListLayout
		local contentHeight = listLayout.AbsoluteContentSize.Y + 6
		SearchResultsList.Size = UDim2.new(1, 0, 0, math.min(contentHeight, SEARCH_RESULTS_MAX_HEIGHT))
	end

	-- Enter jumps straight to the top match -- lets search be driven
	-- entirely from the keyboard instead of always requiring a follow-up
	-- click. Placed here (rather than by the Text-changed connection above)
	-- since it needs PageLayout/setActiveButton, which aren't declared yet
	-- at that earlier point in the file.
	Creator:Connect(SearchBox, SearchBox.FocusLost, function(enterPressed: boolean)
		if enterPressed and firstSearchMatch then
			local match = firstSearchMatch
			closeSearch()
			PageLayout:JumpTo(match.Tab.Instance)
			setActiveButton(match.Tab.Button)
			Window.CurrentTab = match.Tab
		end
	end)

	-- Adds :_AddElement/:AddButton/:AddToggle to `target`, backed by `container`.
	-- Shared by the Tab itself, Groupboxes, and Tabbox sub-tabs so the mandatory
	-- Flag + uniqueness rules are enforced identically everywhere elements live.
	local function wrapElementContainer(container: Instance, target: { [any]: any }): { [any]: any }
		function target:_AddElement(elementName: string, elementConfig: { Flag: string })
			assert(elementConfig.Flag, `Mochi | Add{elementName} requires a Flag`)
			assert(not Mochi.Flags[elementConfig.Flag], `Mochi | Flag "{elementConfig.Flag}" is already in use`)

			local Elements = require("../ElementsIndex")
			local element = Elements[elementName](container, elementConfig, Mochi)
			Mochi.Flags[elementConfig.Flag] = element

			local title = (elementConfig :: { Title: string? }).Title
			if title and element.Instance then
				element.Instance:SetAttribute("SearchTitle", title)
			end

			-- Instance:Destroy() already tears down any Creator:Connect
			-- connections (they're tied to the owner's Destroying signal) --
			-- this just also drops the Flag registration so a later AddX
			-- with the same Flag doesn't hit the "already in use" assert.
			function element:Destroy()
				if Mochi.Flags[elementConfig.Flag] == element then
					Mochi.Flags[elementConfig.Flag] = nil
				end
				if element.Instance then
					element.Instance:Destroy()
				end
			end

			return element
		end

		function target:AddButton(elementConfig: {
			Title: string,
			Flag: string,
			Icon: string?,
			Tooltip: string?,
			Callback: (() -> ())?,
		})
			return self:_AddElement("Button", elementConfig)
		end

		function target:AddToggle(elementConfig: {
			Title: string,
			Flag: string,
			Default: boolean?,
			Tooltip: string?,
			Callback: ((boolean) -> ())?,
		})
			return self:_AddElement("Toggle", elementConfig)
		end

		function target:AddInput(elementConfig: {
			Title: string,
			Flag: string,
			Placeholder: string?,
			Default: string?,
			ClearOnClick: boolean?,
			Tooltip: string?,
			Callback: ((string) -> ())?,
		})
			return self:_AddElement("Input", elementConfig)
		end

		function target:AddSlider(elementConfig: {
			Title: string,
			Flag: string,
			Min: number,
			Max: number,
			Default: number?,
			Rounding: number?,
			ValueBoxWidth: number?,
			Tooltip: string?,
			Callback: ((number) -> ())?,
		})
			return self:_AddElement("Slider", elementConfig)
		end

		function target:AddRangeSlider(elementConfig: {
			Title: string,
			Flag: string,
			Min: number,
			Max: number,
			Default: { number }?,
			Rounding: number?,
			Tooltip: string?,
			Callback: ((number, number) -> ())?,
		})
			return self:_AddElement("RangeSlider", elementConfig)
		end

		function target:AddKeybind(elementConfig: {
			Title: string,
			Flag: string,
			Default: Enum.KeyCode?,
			Tooltip: string?,
			Callback: ((Enum.KeyCode) -> ())?,
		})
			return self:_AddElement("Keybind", elementConfig)
		end

		function target:AddDropdown(elementConfig: {
			Title: string,
			Flag: string,
			Options: { string },
			Default: (string | { string })?,
			Multi: boolean?,
			Tooltip: string?,
			Callback: ((string | { string }) -> ())?,
		})
			return self:_AddElement("Dropdown", elementConfig)
		end

		function target:AddColorPicker(elementConfig: {
			Title: string,
			Flag: string,
			Default: Color3?,
			Tooltip: string?,
			Callback: ((Color3) -> ())?,
		})
			return self:_AddElement("ColorPicker", elementConfig)
		end

		function target:AddImage(elementConfig: {
			Flag: string,
			Image: string | number,
			Height: number?,
			ScaleType: Enum.ScaleType?,
		})
			return self:_AddElement("Image", elementConfig)
		end

		function target:AddViewport(elementConfig: {
			Flag: string,
			Model: Instance,
			Height: number?,
			AutoRotate: boolean?,
			RotateSpeed: number?,
		})
			return self:_AddElement("Viewport", elementConfig)
		end

		function target:AddParagraph(elementConfig: {
			Flag: string,
			Title: string,
			Content: string,
		})
			return self:_AddElement("Paragraph", elementConfig)
		end

		function target:AddDivider(elementConfig: { Flag: string })
			return self:_AddElement("Divider", elementConfig)
		end

		function target:AddSection(elementConfig: { Flag: string, Title: string })
			return self:_AddElement("Section", elementConfig)
		end

		function target:AddSegmented(elementConfig: {
			Title: string,
			Flag: string,
			Options: { string },
			Default: string?,
			Tooltip: string?,
			Callback: ((string) -> ())?,
		})
			return self:_AddElement("Segmented", elementConfig)
		end

		function target:AddLoading(elementConfig: { Flag: string, Title: string?, Speed: number? })
			return self:_AddElement("Loading", elementConfig)
		end

		return target
	end

	-- Creates the sidebar button (inside `buttonParent`, TabList by default) for
	-- `pageInstance` and wires tab-switching / first-tab-activation. Shared by
	-- CreateHomeTab and AddTabSection sections.
	local function registerTab(
		name: string,
		icon: string?,
		layoutOrder: number?,
		pageInstance: GuiObject,
		buttonParent: Instance?,
		maxColumns: number?
	): { [any]: any }
		buttonParent = buttonParent or TabList
		local hasIcon = icon ~= nil

		local TabButton = Creator:New("TextButton", {
			Properties = {
				Name = name,
				Size = UDim2.new(1, 0, 0, 26),
				Text = "",
				LayoutOrder = layoutOrder or #(buttonParent :: Instance):GetChildren(),
				BackgroundTransparency = 1,
				Parent = buttonParent,
			},
			Theme = { BackgroundColor3 = "Background" },
			Children = {
				Creator:New("UICorner"),
			},
		})
		Utils.Hoverable(TabButton)

		if hasIcon then
			Creator:New("TextLabel", {
				Properties = {
					Name = "Icon",
					Size = UDim2.new(0, 20, 1, 0),
					Position = UDim2.fromOffset(10, 0),
					Text = icon,
					TextSize = 13,
					Parent = TabButton,
				},
				Theme = { TextColor3 = "Text" },
			})
		end

		Creator:New("TextLabel", {
			Properties = {
				Name = "Label",
				Size = UDim2.new(1, hasIcon and -40 or -20, 1, 0),
				Position = UDim2.fromOffset(hasIcon and 34 or 14, 0),
				Text = name,
				Font = Enum.Font.GothamMedium,
				TextSize = 13,
				Parent = TabButton,
			},
			Theme = { TextColor3 = "SubText" },
		})

		pageInstance.LayoutOrder = layoutOrder or #Pages:GetChildren()
		pageInstance.Parent = Pages

		Creator:ReTheme(Mochi.CurrentTheme)

		local Tab = { Name = name, Instance = pageInstance, Button = TabButton }
		pageToTab[pageInstance] = Tab

		Creator:Connect(TabButton, TabButton.MouseButton1Click, function()
			PageLayout:JumpTo(pageInstance)
			setActiveButton(TabButton)
			Window.CurrentTab = Tab
		end)

		wrapElementContainer(pageInstance, Tab)

		-- Lazily creates the N-wide column row (a single child of the page)
		-- the first time AddGroupbox is called with a column number;
		-- AddGroupbox without one skips it and just stacks full-width. `N` is
		-- fixed per-tab (set via AddTab's Columns argument) since resizing an
		-- already-built row after boxes are placed in it isn't supported.
		local ColumnsRow: Frame?
		local columnFrames: { Frame } = {}
		local function ensureColumns(): { Frame }
			if not ColumnsRow then
				assert(maxColumns and maxColumns >= 1, `Mochi | Tab "{name}" wasn't created with a Columns count`)

				ColumnsRow = Creator:New("Frame", {
					Properties = {
						Name = "Columns",
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						BackgroundTransparency = 1,
						Parent = pageInstance,
					},
					Children = {
						Creator:New("UIListLayout", {
							Properties = {
								FillDirection = Enum.FillDirection.Horizontal,
								Padding = UDim.new(0, 8),
							},
						}),
					},
				})

				local scale = 1 / (maxColumns :: number)
				local offset = -(8 * (maxColumns :: number - 1)) / (maxColumns :: number)
				for i = 1, maxColumns :: number do
					local Column = Creator:New("Frame", {
						Properties = {
							Name = `Column{i}`,
							Size = UDim2.new(scale, offset, 0, 0),
							AutomaticSize = Enum.AutomaticSize.Y,
							BackgroundTransparency = 1,
							Parent = ColumnsRow,
						},
						Children = {
							Creator:New("UIListLayout", { Properties = { Padding = UDim.new(0, 8) } }),
						},
					})
					columnFrames[i] = Column
				end
			end
			return columnFrames
		end

		local function makeGroupbox(container: Instance, title: string)
			local Box = GroupBoxBuilder(container, title)
			local Groupbox = wrapElementContainer(Box.Body, { Instance = Box.Instance, Body = Box.Body })

			Creator:ReTheme(Mochi.CurrentTheme)

			return Groupbox
		end

		function Tab:AddGroupbox(title: string, column: number?)
			if column == nil then
				return makeGroupbox(pageInstance, title)
			end

			assert(
				maxColumns and column >= 1 and column <= maxColumns,
				`Mochi | AddGroupbox column must be between 1 and {maxColumns or 0} (set via AddTab's Columns argument)`
			)
			local columns = ensureColumns()
			return makeGroupbox(columns[column], title)
		end

		function Tab:AddTabbox(title: string?)
			local Box = TabBoxBuilder(pageInstance, title)
			local Tabbox = { Instance = Box.Instance }

			function Tabbox:AddTab(name: string)
				local Page = Box:AddTab(name)
				return wrapElementContainer(Page, { Instance = Page })
			end

			Creator:ReTheme(Mochi.CurrentTheme)

			return Tabbox
		end

		table.insert(Window.Tabs, Tab)

		if #Window.Tabs == 1 then
			PageLayout:JumpTo(pageInstance)
			setActiveButton(TabButton)
			Window.CurrentTab = Tab
		end

		return Tab
	end

	local function buildTabPage(name: string, scrollable: boolean): GuiObject
		local pageProperties: { [string]: any } = {
			Name = name,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}

		if scrollable then
			pageProperties.CanvasSize = UDim2.new(0, 0, 0, 0)
			pageProperties.AutomaticCanvasSize = Enum.AutomaticSize.Y
			pageProperties.ScrollBarThickness = 4
		end

		return Creator:New(scrollable and "ScrollingFrame" or "Frame", {
			Properties = pageProperties,
			Children = {
				Creator:New("UIListLayout", {
					Properties = { Padding = UDim.new(0, 8) },
				}),
				Creator:New("UIPadding", {
					Properties = {
						PaddingLeft = UDim.new(0, 16),
						PaddingRight = UDim.new(0, 16),
						PaddingTop = UDim.new(0, 4),
						PaddingBottom = UDim.new(0, 16),
					},
				}),
			},
		})
	end

	--[=[
		Groups a set of sidebar tabs under a small header label. Tabs can only be
		created inside a section -- there is no bare `Window:AddTab`, since an
		ungrouped tab has nowhere sensible to render in the sidebar. Returns a
		section with its own `AddTab(name, icon?, layoutOrder?, scrollable?, columns?)`
		-- `columns` fixes how many side-by-side columns `AddGroupbox` can place
		into on that tab (1-indexed); omit it for a plain full-width stack.
	]=]
	function Window:AddTabSection(title: string)
		local Section = Creator:New("Frame", {
			Properties = {
				Name = title,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = #TabList:GetChildren(),
				BackgroundTransparency = 1,
				Parent = TabList,
			},
		})

		Creator:New("TextLabel", {
			Properties = {
				Name = "Header",
				Size = UDim2.new(1, 0, 0, 14),
				Position = UDim2.fromOffset(0, 4),
				Text = title,
				Font = Enum.Font.GothamMedium,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = Section,
			},
			Theme = { TextColor3 = "SubText" },
		})

		local Body = Creator:New("Frame", {
			Properties = {
				Name = "Body",
				Size = UDim2.new(1, 0, 0, 0),
				Position = UDim2.fromOffset(0, 4 + 14 + 2),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Parent = Section,
			},
			Children = {
				Creator:New("UIListLayout", {
					Properties = { Padding = UDim.new(0, 2) },
				}),
			},
		})

		local TabSection = {}

		function TabSection:AddTab(
			name: string,
			icon: string?,
			layoutOrder: number?,
			scrollable: boolean?,
			columns: number?
		)
			if scrollable == nil then
				scrollable = true
			end

			local TabPage = buildTabPage(name, scrollable)
			return registerTab(name, icon, layoutOrder, TabPage, Body, columns)
		end

		Creator:ReTheme(Mochi.CurrentTheme)

		return TabSection
	end

	--[=[
		Creates a special first tab (always ordered before any other tab) showing a
		dashboard: greeting/clock header, Discord card, a rich server-info card, a
		changelog card, an account card, and an online-friends grid. Can only be
		called once per window.

		- `Flag: string` — **required**
		- `Version: string?` — shown in the top bar, defaults to "v1.0"
		- `DiscordInvite: string?` — optional Discord invite code (not a full url)
		- `SupportedExecutors: {string}?` — optional list of executor names shown as supported
		- `UnsupportedExecutors: {string}?` — optional list of executor names explicitly shown as unsupported (an executor in neither list reads as "unknown")
		- `Changelog: {Title: string, Date: string, Content: string}?` — optional changelog entry
	]=]
	function Window:CreateHomeTab(homeConfig: Types.HomeTabConfig)
		assert(not Window.HomeTabCreated, "Mochi | CreateHomeTab can only be called once")
		assert(homeConfig.Flag, "Mochi | CreateHomeTab requires a Flag")
		Window.HomeTabCreated = true

		local DashboardPage = Creator:New("Frame", {
			Properties = {
				Name = "Dashboard",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
			},
		})

		local Tab = registerTab("Dashboard", "▦", -1, DashboardPage)
		Mochi.Flags[homeConfig.Flag] = Tab

		-- Separates the Dashboard from the rest of the tab list -- it isn't
		-- "just another tab" the way user-added ones are. Wrapped so the line
		-- itself can sit a few pixels below the top of its list-layout slot.
		local DividerSlot = Creator:New("Frame", {
			Properties = {
				Name = "DividerSlot",
				Size = UDim2.new(1, 0, 0, 6),
				LayoutOrder = 0,
				BackgroundTransparency = 1,
				Parent = TabList,
			},
		})

		Creator:New("Frame", {
			Properties = {
				Name = "Divider",
				Size = UDim2.new(1, 0, 0, 2),
				Position = UDim2.fromOffset(0, 4),
				BackgroundTransparency = 0,
				Parent = DividerSlot,
			},
			Theme = { BackgroundColor3 = "Text" },
		})

		Creator:ReTheme(Mochi.CurrentTheme)

		-- Detail pages behind each Dashboard card (all but Discord, which
		-- already does its own thing on click) -- same "not a sidebar tab"
		-- pattern as Settings, just triggered from the card instead of a
		-- footer button. Built in its own module (DashboardDetails.luau)
		-- since this was ~700 lines on its own.
		local openDetail = DashboardDetails({
			Mochi = Mochi,
			Window = Window,
			Pages = Pages,
			PageLayout = PageLayout,
			DashboardPage = DashboardPage,
			Tab = Tab,
			homeConfig = homeConfig,
			buildTabPage = buildTabPage,
			wrapElementContainer = wrapElementContainer,
			setActiveButton = setActiveButton,
		})

		local Dashboard = require("./Dashboard")
		Dashboard(DashboardPage, homeConfig, Mochi, openDetail)

		return Tab
	end

	-- The Settings page isn't a sidebar tab -- the gear button in the footer
	-- is its only entry point, same idea as Dashboard being special-cased.
	-- Built in its own module (Settings.luau) since this was ~500 lines.
	Settings({
		Mochi = Mochi,
		Window = Window,
		Root = Root,
		Pages = Pages,
		PageLayout = PageLayout,
		SettingsButton = SettingsButton,
		buildTabPage = buildTabPage,
		wrapElementContainer = wrapElementContainer,
		setActiveButton = setActiveButton,
		scheduleSaveGeometry = scheduleSaveGeometry,
	})

	-- Own bar pinned above the Footer (separate from the AddTab-driven
	-- TabList sections above it) -- installable utility panels rather than
	-- the script's own tab content.
	Extensions({
		Mochi = Mochi,
		Root = Root,
		Sidebar = Sidebar,
		TabList = TabList,
		ContentArea = ContentArea,
		wrapElementContainer = wrapElementContainer,
	})

	-- Escape closes whichever floating popover is currently open (Search
	-- takes priority since it also has a live text cursor) instead of
	-- leaving the only way out as an outside click.
	Creator:Connect(Root, UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if processed or input.KeyCode ~= Enum.KeyCode.Escape then
			return
		end
		if searchOpen then
			closeSearch()
		elseif historyOpen then
			setHistoryOpen(false)
		end
	end)

	return Window
end
