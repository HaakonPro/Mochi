local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Creator = require("../Utils/Creator")
local Utils = require("../Utils")
local Assets = require("../Utils/Assets")
local SessionStats = require("../Utils/SessionStats")
local GroupBoxBuilder = require("./GroupBox")

-- Builds the 5 detail pages behind the Dashboard cards (Server/Changelog/
-- Runtime/Account/Friends) and returns the `openDetail` table Dashboard.luau
-- uses to wire each card's click handler. Split out of MainWindow.luau,
-- which had grown to ~2700 lines -- this chunk (~700 lines) only touches a
-- narrow slice of the rest of the window, so that slice is passed in
-- explicitly via `context` instead of this living as a closure inside
-- MainWindow's own function body.
return function(context: {
	Mochi: any,
	Window: { [any]: any },
	Pages: Instance,
	PageLayout: UIPageLayout,
	DashboardPage: GuiObject,
	Tab: { [any]: any },
	homeConfig: { [any]: any },
	buildTabPage: (string, boolean) -> GuiObject,
	wrapElementContainer: (Instance, { [any]: any }) -> { [any]: any },
	setActiveButton: (TextButton?) -> (),
}): { [string]: () -> () }
	local Mochi = context.Mochi
	local Window = context.Window
	local Pages = context.Pages
	local PageLayout = context.PageLayout
	local DashboardPage = context.DashboardPage
	local Tab = context.Tab
	local homeConfig = context.homeConfig
	local buildTabPage = context.buildTabPage
	local wrapElementContainer = context.wrapElementContainer
	local setActiveButton = context.setActiveButton

	-- All 5 of these used to share the exact same LayoutOrder (-3), lower
	-- than every real tab -- inserting them into Pages (a UIPageLayout,
	-- which re-sorts on every insert) reshuffled everything's index and
	-- was the actual cause of "clicking a tab sometimes shows a
	-- different one". Each now gets its own high, unique LayoutOrder so
	-- they always sort at the very end and never touch real tab order.
	local nextDetailPageOrder = 1000
	local function buildDetailPage(name: string): GuiObject
		local Page = buildTabPage(name, true)
		Page.LayoutOrder = nextDetailPageOrder
		nextDetailPageOrder += 1
		Page.Parent = Pages
		return Page
	end

	-- Detail-page tabs are built via wrapElementContainer directly (they
	-- aren't real registerTab tabs), so they never got AddGroupbox --
	-- that's only added inside registerTab itself. Same workaround as
	-- Settings' Config tab.
	local function addGroupboxTo(tab: { Instance: Instance }, title: string): { [any]: any }
		local Box = GroupBoxBuilder(tab.Instance, title)
		return wrapElementContainer(Box.Body, { Instance = Box.Instance, Body = Box.Body })
	end

	local function openDetailPage(page: GuiObject)
		setActiveButton(nil :: any)
		PageLayout:JumpTo(page)
		Window.CurrentTab = { Instance = page }
	end

	-- Restores Dashboard exactly as if its own sidebar button was
	-- clicked (highlight included), not just a bare page jump.
	local function goToDashboard()
		PageLayout:JumpTo(DashboardPage)
		setActiveButton(Tab.Button)
		Window.CurrentTab = Tab
	end

	-- Every detail tab gets this as its first element.
	local function addBackButton(tab: { [any]: any }, flag: string)
		tab:AddButton({
			Title = "← Back to Dashboard",
			Flag = flag,
			Callback = goToDashboard,
		})
		tab:AddDivider({ Flag = flag .. "_divider" })
	end

	local openDetail = {}

	do
		local ServerPage = buildDetailPage("Server Details")
		local ServerTab = wrapElementContainer(ServerPage, { Instance = ServerPage })
		addBackButton(ServerTab, "mochi_detail_server_back")

		local Overview = addGroupboxTo(ServerTab, "Overview")
		local PlaceNameParagraph = Overview:AddParagraph({
			Flag = "mochi_detail_server_name",
			Title = "Loading...",
			Content = "",
		})
		Creator:Connect(ServerPage, RunService.Heartbeat, function()
			PlaceNameParagraph.Instance.Title.Text = SessionStats.PlaceName
			PlaceNameParagraph:Set(SessionStats.PlaceDescription)
		end)

		Overview:AddParagraph({
			Flag = "mochi_detail_server_ids",
			Title = "Identifiers",
			Content = `PlaceId: {game.PlaceId}\nGameId: {game.GameId}\nJobId: {game.JobId}`,
		})

		Overview:AddButton({
			Title = "Copy Join Script",
			Icon = "📋",
			Flag = "mochi_detail_server_copy",
			Callback = function()
				local script =
					`game:GetService("TeleportService"):TeleportToPlaceInstance({game.PlaceId}, "{game.JobId}", game:GetService("Players").LocalPlayer)`
				if setclipboard then
					setclipboard(script)
				end
			end,
		})

		local LiveStats = addGroupboxTo(ServerTab, "Live Stats")
		local PingParagraph = LiveStats:AddParagraph({
			Flag = "mochi_detail_server_ping",
			Title = "Ping",
			Content = "...",
		})
		local SessionParagraph = LiveStats:AddParagraph({
			Flag = "mochi_detail_server_session",
			Title = "Session Length",
			Content = "0m",
		})
		local RegionParagraph = LiveStats:AddParagraph({
			Flag = "mochi_detail_server_region",
			Title = "Region",
			Content = "...",
		})
		-- PrivateServerId/PrivateServerOwnerId print an engine-level warning
		-- to the output the moment they're touched from the client, even
		-- inside a pcall (pcall only stops the Lua-side error, not the
		-- engine's own print) -- so unlike everything else here, this one
		-- just isn't readable from the client at all. Left out rather than
		-- spamming the console every session.

		-- All of Ping/Session/Region/FPS/Memory come from the shared
		-- SessionStats singleton -- the Dashboard's own Server card
		-- already ticks these every Heartbeat, so this page doesn't
		-- need its own independent fetches/tickers for the same numbers.
		Creator:Connect(ServerPage, RunService.Heartbeat, function()
			PingParagraph:Set(`{SessionStats.Ping}ms`)
			SessionParagraph:Set(Utils.FormatDuration(SessionStats.GetSessionLength()))
			RegionParagraph:Set(SessionStats.Region)
		end)

		local PerformanceBox = addGroupboxTo(ServerTab, "Performance")
		local FpsParagraph = PerformanceBox:AddParagraph({
			Flag = "mochi_detail_server_fps",
			Title = "FPS",
			Content = "...",
		})
		local MemoryParagraph = PerformanceBox:AddParagraph({
			Flag = "mochi_detail_server_memory",
			Title = "Memory Usage",
			Content = "...",
		})
		-- Deliberately no "instance count" stat here -- #workspace:GetDescendants()
		-- walks the entire workspace tree every refresh, which gets very
		-- expensive (and laggy) on builds with a lot of parts.
		Creator:Connect(ServerPage, RunService.Heartbeat, function()
			FpsParagraph:Set(`{SessionStats.FPS}`)
			MemoryParagraph:Set(`{SessionStats.MemoryMB} MB`)
		end)

		local PlayersBox = addGroupboxTo(ServerTab, `Players ({#Players:GetPlayers()}/{Players.MaxPlayers})`)

		local PlayerRows = Creator:New("Frame", {
			Properties = {
				Name = "PlayerRows",
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Parent = (PlayersBox :: any).Body,
			},
			Children = {
				Creator:New("UIListLayout", {
					Properties = { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder },
				}),
			},
		})

		-- Same avatar + name/username + expand-on-click card as Friends'
		-- rows, minus a Join button -- there's nowhere to join, you're
		-- already standing in this server.
		local function addPlayerRow(player: Player)
			local Row = Creator:New("Frame", {
				Properties = {
					Name = tostring(player.UserId),
					Size = UDim2.new(1, 0, 0, 44),
					BackgroundTransparency = 1,
					Parent = PlayerRows,
				},
			})

			local Card = Creator:New("Frame", {
				Properties = { Name = "Card", Size = UDim2.new(1, 0, 0, 44), Parent = Row },
				Theme = { BackgroundColor3 = "Surface" },
				Children = {
					Creator:New("UICorner"),
				},
			})

			local Avatar = Creator:New("ImageLabel", {
				Properties = {
					Name = "Avatar",
					Size = UDim2.fromOffset(32, 32),
					Position = UDim2.fromOffset(6, 6),
					Parent = Card,
				},
				Theme = { BackgroundColor3 = "Header" },
				Children = {
					Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
				},
			})
			Assets.GetPlayerThumbnail(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100, function(content)
				Avatar.Image = content
			end)

			Creator:New("TextLabel", {
				Properties = {
					Name = "DisplayName",
					Size = UDim2.new(1, -50, 0, 16),
					Position = UDim2.fromOffset(46, 6),
					Text = player.DisplayName,
					TextSize = 13,
					Font = Enum.Font.GothamBold,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = Card,
				},
				Theme = { TextColor3 = "Text" },
			})

			Creator:New("TextLabel", {
				Properties = {
					Name = "Username",
					Size = UDim2.new(1, -50, 0, 14),
					Position = UDim2.fromOffset(46, 23),
					Text = `@{player.Name}`,
					TextSize = 11,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = Card,
				},
				Theme = { TextColor3 = "SubText" },
			})

			local ExpandClick = Creator:New("TextButton", {
				Properties = {
					Name = "ExpandClick",
					Size = UDim2.new(1, 0, 1, 0),
					BackgroundTransparency = 1,
					Text = "",
					Parent = Card,
				},
			})

			local Details = Creator:New("Frame", {
				Properties = {
					Name = "Details",
					Size = UDim2.new(1, 0, 0, 0),
					Position = UDim2.fromOffset(0, 44),
					AutomaticSize = Enum.AutomaticSize.Y,
					Visible = false,
					Parent = Row,
				},
			})
			local DetailsLabel = Creator:New("TextLabel", {
				Properties = {
					Name = "Info",
					Size = UDim2.new(1, -12, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					Position = UDim2.fromOffset(6, 4),
					Text = `UserId: {player.UserId}`,
					TextSize = 11,
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = Details,
				},
				Theme = { TextColor3 = "SubText" },
			})

			local expanded = false
			Creator:Connect(ExpandClick, ExpandClick.MouseButton1Click, function()
				expanded = not expanded
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				DetailsLabel.Text = `UserId: {player.UserId}\nTeam: {player.Team and player.Team.Name or "No Team"}\nHealth: {humanoid and math.floor(humanoid.Health) or "?"} / {humanoid and math.floor(humanoid.MaxHealth) or "?"}`
				Details.Visible = expanded
				Row.Size = UDim2.new(1, 0, 0, expanded and (44 + Details.AbsoluteSize.Y + 8) or 44)
			end)
			Creator:Connect(Details, Details:GetPropertyChangedSignal("AbsoluteSize"), function()
				if expanded then
					Row.Size = UDim2.new(1, 0, 0, 44 + Details.AbsoluteSize.Y + 8)
				end
			end)

			return Row
		end

		for _, player in Players:GetPlayers() do
			addPlayerRow(player)
		end

		openDetail.Server = function()
			openDetailPage(ServerPage)
		end
	end

	do
		local ChangelogPage = buildDetailPage("Changelog Details")
		local ChangelogTab = wrapElementContainer(ChangelogPage, { Instance = ChangelogPage })
		addBackButton(ChangelogTab, "mochi_detail_changelog_back")

		local AboutBox = addGroupboxTo(ChangelogTab, "About This Script")
		AboutBox:AddParagraph({
			Flag = "mochi_detail_changelog_version",
			Title = "Version",
			Content = homeConfig.Version or "v1.0",
		})

		local LatestBox = addGroupboxTo(ChangelogTab, "Latest Update")
		if homeConfig.Changelog then
			LatestBox:AddParagraph({
				Flag = "mochi_detail_changelog_title",
				Title = homeConfig.Changelog.Title,
				Content = homeConfig.Changelog.Date,
			})
			LatestBox:AddDivider({ Flag = "mochi_detail_changelog_divider" })
			LatestBox:AddParagraph({
				Flag = "mochi_detail_changelog_content",
				Title = "Notes",
				Content = homeConfig.Changelog.Content,
			})
		else
			LatestBox:AddParagraph({
				Flag = "mochi_detail_changelog_content",
				Title = "No changelog provided",
				Content = "",
			})
		end

		openDetail.Changelog = function()
			openDetailPage(ChangelogPage)
		end
	end

	do
		local RuntimePage = buildDetailPage("Runtime Details")
		local RuntimeTab = wrapElementContainer(RuntimePage, { Instance = RuntimePage })
		addBackButton(RuntimeTab, "mochi_detail_runtime_back")

		local executorName = ((identifyexecutor :: any) and (identifyexecutor :: any)()) or "Roblox Studio"
		local isSupported = homeConfig.SupportedExecutors
			and table.find(homeConfig.SupportedExecutors, executorName) ~= nil
		local isUnsupported = homeConfig.UnsupportedExecutors
			and table.find(homeConfig.UnsupportedExecutors, executorName) ~= nil
		local statusText = if isUnsupported
			then "Not supported by this script"
			elseif isSupported then "Supported by this script"
			else "Support unknown"

		local CurrentBox = addGroupboxTo(RuntimeTab, "Current")
		CurrentBox:AddParagraph({
			Flag = "mochi_detail_runtime_current",
			Title = executorName,
			Content = statusText,
		})

		local SupportedBox = addGroupboxTo(RuntimeTab, "Supported Executors")
		SupportedBox:AddParagraph({
			Flag = "mochi_detail_runtime_supported",
			Title = homeConfig.SupportedExecutors and `{#homeConfig.SupportedExecutors} listed` or "0 listed",
			Content = homeConfig.SupportedExecutors and #homeConfig.SupportedExecutors > 0 and table.concat(
				homeConfig.SupportedExecutors,
				", "
			) or "None listed.",
		})

		local UnsupportedBox = addGroupboxTo(RuntimeTab, "Unsupported Executors")
		UnsupportedBox:AddParagraph({
			Flag = "mochi_detail_runtime_unsupported",
			Title = homeConfig.UnsupportedExecutors and `{#homeConfig.UnsupportedExecutors} listed` or "0 listed",
			Content = homeConfig.UnsupportedExecutors and #homeConfig.UnsupportedExecutors > 0 and table.concat(
				homeConfig.UnsupportedExecutors,
				", "
			) or "None listed.",
		})

		openDetail.Runtime = function()
			openDetailPage(RuntimePage)
		end
	end

	do
		local AccountPage = buildDetailPage("Account Details")
		local AccountTab = wrapElementContainer(AccountPage, { Instance = AccountPage })
		addBackButton(AccountTab, "mochi_detail_account_back")

		local LocalPlayer = Players.LocalPlayer

		local ProfileBox = addGroupboxTo(AccountTab, "Profile")
		local AvatarImage = ProfileBox:AddImage({
			Flag = "mochi_detail_account_avatar",
			Image = "",
			Height = 100,
			ScaleType = Enum.ScaleType.Fit,
		})
		Assets.GetPlayerThumbnail(
			LocalPlayer.UserId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size180x180,
			function(content)
				AvatarImage:Set(content)
			end
		)
		ProfileBox:AddParagraph({
			Flag = "mochi_detail_account_name",
			Title = LocalPlayer.DisplayName,
			Content = `@{LocalPlayer.Name}`,
		})

		local DetailsBox = addGroupboxTo(AccountTab, "Details")
		DetailsBox:AddParagraph({
			Flag = "mochi_detail_account_info",
			Title = "Info",
			Content = `UserId: {LocalPlayer.UserId}\nAccount Age: {LocalPlayer.AccountAge} days\nMembership: {LocalPlayer.MembershipType.Name}\nLocale: {LocalPlayer.LocaleId}`,
		})

		DetailsBox:AddButton({
			Title = "Copy User ID",
			Icon = "📋",
			Flag = "mochi_detail_account_copy_id",
			Callback = function()
				if setclipboard then
					setclipboard(tostring(LocalPlayer.UserId))
				end
			end,
		})

		local CharacterBox = addGroupboxTo(AccountTab, "Character")
		local TeamParagraph = CharacterBox:AddParagraph({
			Flag = "mochi_detail_account_team",
			Title = "Team",
			Content = "...",
		})
		local HealthParagraph = CharacterBox:AddParagraph({
			Flag = "mochi_detail_account_health",
			Title = "Health",
			Content = "...",
		})
		local StatsParagraph = CharacterBox:AddParagraph({
			Flag = "mochi_detail_account_stats",
			Title = "WalkSpeed / Jump",
			Content = "...",
		})
		local PositionParagraph = CharacterBox:AddParagraph({
			Flag = "mochi_detail_account_position",
			Title = "Position",
			Content = "...",
		})

		Creator:Connect(AccountPage, RunService.Heartbeat, function()
			TeamParagraph:Set(LocalPlayer.Team and LocalPlayer.Team.Name or "No Team")

			local character = LocalPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local rootPart = character and character:FindFirstChild("HumanoidRootPart")

			if humanoid then
				HealthParagraph:Set(`{math.floor(humanoid.Health)} / {math.floor(humanoid.MaxHealth)}`)
				if humanoid.UseJumpPower then
					StatsParagraph.Instance.Title.Text = "WalkSpeed / JumpPower"
					StatsParagraph:Set(`{math.floor(humanoid.WalkSpeed)} / {math.floor(humanoid.JumpPower)}`)
				else
					StatsParagraph.Instance.Title.Text = "WalkSpeed / JumpHeight"
					StatsParagraph:Set(
						`{math.floor(humanoid.WalkSpeed)} / {string.format("%.1f", humanoid.JumpHeight)}`
					)
				end
			else
				HealthParagraph:Set("No Character")
				StatsParagraph:Set("No Character")
			end

			if rootPart then
				local pos = rootPart.Position
				PositionParagraph:Set(`{math.floor(pos.X)}, {math.floor(pos.Y)}, {math.floor(pos.Z)}`)
			else
				PositionParagraph:Set("No Character")
			end
		end)

		openDetail.Account = function()
			openDetailPage(AccountPage)
		end
	end

	do
		local FriendsPage = buildDetailPage("Friends Details")
		local FriendsTab = wrapElementContainer(FriendsPage, { Instance = FriendsPage })
		addBackButton(FriendsTab, "mochi_detail_friends_back")

		local SummaryBox = addGroupboxTo(FriendsTab, "Summary")
		local InServerParagraph = SummaryBox:AddParagraph({
			Flag = "mochi_detail_friends_inserver",
			Title = "In Server",
			Content = "...",
		})
		local OnlineParagraph = SummaryBox:AddParagraph({
			Flag = "mochi_detail_friends_online_count",
			Title = "Online",
			Content = "...",
		})
		local TotalParagraph =
			SummaryBox:AddParagraph({ Flag = "mochi_detail_friends_total", Title = "Total", Content = "..." })

		local OnlineBox = addGroupboxTo(FriendsTab, "Online Friends")
		local OnlineLoadingLabel = OnlineBox:AddParagraph({
			Flag = "mochi_detail_friends_loading",
			Title = "Loading...",
			Content = "",
		})

		local FriendRows = Creator:New("Frame", {
			Properties = {
				Name = "FriendRows",
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				Parent = (OnlineBox :: any).Body,
			},
			Children = {
				Creator:New("UIListLayout", {
					Properties = { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder },
				}),
			},
		})

		-- One row per online friend: avatar + display/username, an inline
		-- expandable details panel (LastLocation/LastOnline -- the extra
		-- info GetFriendsOnline already gives us for free), and a Join
		-- button that hops straight into their server via their PlaceId.
		local function addFriendRow(friend: { [string]: any })
			local Row = Creator:New("Frame", {
				Properties = {
					Name = tostring(friend.VisitorId),
					Size = UDim2.new(1, 0, 0, 44),
					BackgroundTransparency = 1,
					Parent = FriendRows,
				},
			})

			local Card = Creator:New("Frame", {
				Properties = { Name = "Card", Size = UDim2.new(1, 0, 0, 44), Parent = Row },
				Theme = { BackgroundColor3 = "Surface" },
				Children = {
					Creator:New("UICorner"),
				},
			})

			local Avatar = Creator:New("ImageLabel", {
				Properties = {
					Name = "Avatar",
					Size = UDim2.fromOffset(32, 32),
					Position = UDim2.fromOffset(6, 6),
					Parent = Card,
				},
				Theme = { BackgroundColor3 = "Header" },
				Children = {
					Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
				},
			})
			Assets.GetPlayerThumbnail(
				friend.VisitorId,
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size100x100,
				function(content)
					Avatar.Image = content
				end
			)

			-- No reliable client-side "DisplayName from UserId" API without
			-- GetUserInfosByUserIdsAsync (not available in every runtime this
			-- targets) -- UserName is the one field GetFriendsOnline always
			-- gives us, so that's the name shown.
			Creator:New("TextLabel", {
				Properties = {
					Name = "Username",
					Size = UDim2.new(1, -160, 0, 16),
					Position = UDim2.fromOffset(46, 6),
					Text = `@{friend.UserName}`,
					TextSize = 13,
					Font = Enum.Font.GothamBold,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = Card,
				},
				Theme = { TextColor3 = "Text" },
			})

			Creator:New("TextLabel", {
				Properties = {
					Name = "Status",
					Size = UDim2.new(1, -160, 0, 14),
					Position = UDim2.fromOffset(46, 23),
					Text = "Online",
					TextSize = 11,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = Card,
				},
				Theme = { TextColor3 = "SubText" },
			})

			local JoinButton = Creator:New("TextButton", {
				Properties = {
					Name = "Join",
					Size = UDim2.fromOffset(60, 24),
					Position = UDim2.new(1, -8, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					Text = "Join",
					TextSize = 12,
					Font = Enum.Font.GothamBold,
					Parent = Card,
				},
				Theme = { BackgroundColor3 = "Accent", TextColor3 = "Text" },
				Children = {
					Creator:New("UICorner"),
				},
			})
			Creator:Connect(JoinButton, JoinButton.MouseButton1Click, function()
				-- `pcall(Obj.Method, Obj, ...)` evaluates the `Obj.Method`
				-- index as a pcall *argument*, before pcall itself ever
				-- runs -- if the method doesn't exist there, indexing
				-- throws unprotected. Wrapping the whole call in an
				-- anonymous function keeps that lookup inside the pcall.
				pcall(function()
					TeleportService:TeleportToPlayerAsync(friend.PlaceId, friend.VisitorId)
				end)
			end)

			-- Clicking the card itself (not Join) toggles a details panel
			-- open below it -- covers the row so it doesn't compete with
			-- Join's own hit area.
			local ExpandClick = Creator:New("TextButton", {
				Properties = {
					Name = "ExpandClick",
					Size = UDim2.new(1, -76, 1, 0),
					BackgroundTransparency = 1,
					Text = "",
					Parent = Card,
				},
			})

			local Details = Creator:New("Frame", {
				Properties = {
					Name = "Details",
					Size = UDim2.new(1, 0, 0, 0),
					Position = UDim2.fromOffset(0, 44),
					AutomaticSize = Enum.AutomaticSize.Y,
					Visible = false,
					Parent = Row,
				},
			})
			Creator:New("TextLabel", {
				Properties = {
					Name = "Info",
					Size = UDim2.new(1, -12, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					Position = UDim2.fromOffset(6, 4),
					Text = `Last Location: {friend.LastLocation}\nPlaceId: {friend.PlaceId}`,
					TextSize = 11,
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Left,
					Parent = Details,
				},
				Theme = { TextColor3 = "SubText" },
			})

			local expanded = false
			Creator:Connect(ExpandClick, ExpandClick.MouseButton1Click, function()
				expanded = not expanded
				Details.Visible = expanded
				Row.Size = UDim2.new(1, 0, 0, expanded and (44 + Details.AbsoluteSize.Y + 8) or 44)
			end)
			Creator:Connect(Details, Details:GetPropertyChangedSignal("AbsoluteSize"), function()
				if expanded then
					Row.Size = UDim2.new(1, 0, 0, 44 + Details.AbsoluteSize.Y + 8)
				end
			end)

			Creator:ReTheme(Mochi.CurrentTheme)
		end

		-- Capped at 50 -- GetFriendsAsync can return thousands of pages for
		-- popular accounts and this is just a glance list, not a directory.
		local ALL_FRIENDS_CAP = 50
		local AllFriendsBox = addGroupboxTo(FriendsTab, `All Friends (first {ALL_FRIENDS_CAP})`)
		local AllFriendsParagraph = AllFriendsBox:AddParagraph({
			Flag = "mochi_detail_friends_all_list",
			Title = "Names",
			Content = "Loading...",
		})

		-- Reads the same fetch the Dashboard's Friends card already
		-- triggered on startup, instead of re-running GetFriendsOnline/
		-- GetFriendsAsync again just because this page happened to open.
		task.spawn(function()
			while not SessionStats.FriendsLoaded do
				task.wait()
			end

			OnlineLoadingLabel:Destroy()

			if SessionStats.FriendsFailed then
				AllFriendsParagraph:Set("Unavailable")
				return
			end

			local result = SessionStats.Friends
			InServerParagraph:Set(tostring(result.InServer))
			OnlineParagraph:Set(tostring(result.Online))
			TotalParagraph:Set(tostring(result.Total))
			AllFriendsParagraph:Set(#result.AllNames > 0 and table.concat(result.AllNames, ", ") or "No friends.")

			if #result.OnlineFriends == 0 then
				OnlineBox:AddParagraph({
					Flag = "mochi_detail_friends_none_online",
					Title = "No friends online",
					Content = "",
				})
			else
				for _, friend in result.OnlineFriends do
					addFriendRow(friend)
				end
			end
		end)

		openDetail.Friends = function()
			openDetailPage(FriendsPage)
		end
	end

	return openDetail
end
