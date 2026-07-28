local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Creator = require("../Utils/Creator")
local Utils = require("../Utils")
local Assets = require("../Utils/Assets")
local SessionStats = require("../Utils/SessionStats")

local LocalPlayer = Players.LocalPlayer

local COLUMN_GAP = 4

-- Builds the shared visual chrome (background, icon, title, padded body) for a
-- card, but callers set the actual Size themselves -- cards are not uniform.
local function cardShell(
	parent: Instance,
	name: string,
	icon: string,
	title: string,
	size: UDim2
): { Instance: Frame, Body: Frame }
	local Card = Creator:New("Frame", {
		Preset = "Card",
		Properties = {
			Name = name,
			Size = size,
			Parent = parent,
		},
		Theme = { BackgroundColor3 = "Header" },
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(0, 8) } }),
		},
	})

	local HeaderRow = Creator:New("Frame", {
		Properties = {
			Name = "HeaderRow",
			Size = UDim2.new(1, -20, 0, 30),
			Position = UDim2.fromOffset(10, 10),
			BackgroundTransparency = 1,
			Parent = Card,
		},
	})

	Creator:New("TextLabel", {
		Properties = {
			Size = UDim2.fromOffset(22, 30),
			Text = icon,
			TextSize = 20,
			Parent = HeaderRow,
		},
		Theme = { TextColor3 = "Text" },
	})

	Creator:New("TextLabel", {
		Properties = {
			Size = UDim2.new(1, -24, 1, 0),
			Position = UDim2.fromOffset(24, 0),
			Text = title,
			Font = Enum.Font.GothamBold,
			TextSize = 19,
			Parent = HeaderRow,
		},
		Theme = { TextColor3 = "Text" },
	})

	local Body = Creator:New("Frame", {
		Properties = {
			Name = "Body",
			Size = UDim2.new(1, -20, 1, -48),
			Position = UDim2.fromOffset(10, 48),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Parent = Card,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = { Padding = UDim.new(0, 6) },
			}),
		},
	})

	return { Instance = Card, Body = Body }
end

local function text(parent: Instance, str: string, size: number?, bold: boolean?, role: string?)
	return Creator:New("TextLabel", {
		Properties = {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Text = str,
			TextWrapped = true,
			TextSize = size or 12,
			Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium,
			Parent = parent,
		},
		Theme = { TextColor3 = role or "SubText" },
	})
end

local function statPair(parent: Instance, left: { string }, right: { string })
	local Row = Creator:New("Frame", {
		Properties = {
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundTransparency = 1,
			Parent = parent,
		},
	})

	local valueLabels = {}
	local cells = {}

	for i, pair in { left, right } do
		local Cell = Creator:New("Frame", {
			Properties = {
				Size = UDim2.new(0.5, -4, 1, 0),
				Position = UDim2.new((i - 1) * 0.5, (i - 1) * 8, 0, 0),
				BackgroundTransparency = 1,
				Parent = Row,
			},
		})

		local Label = text(Cell, pair[1], 12, true, "Text")
		Label.Size = UDim2.new(1, 0, 0, 16)

		local Value = text(Cell, pair[2], 10, false, "SubText")
		Value.Position = UDim2.fromOffset(0, 15)
		Value.Size = UDim2.new(1, 0, 0, 13)

		valueLabels[i] = Value
		cells[i] = Cell
	end

	return {
		Instance = Row,
		LeftValue = valueLabels[1],
		RightValue = valueLabels[2],
		LeftCell = cells[1],
		RightCell = cells[2],
	}
end

-- Makes the whole card clickable to open a fuller detail page -- same
-- pattern as Discord's own Click overlay, just reusable across every card
-- that has one (all but Discord itself, which already has its own
-- copy-invite click behavior).
local function makeCardClickable(card: { Instance: Frame, Body: Frame }, onClick: () -> ())
	local Click = Creator:New("TextButton", {
		Properties = {
			Name = "OpenDetail",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 5,
			Parent = card.Instance,
		},
	})

	Creator:Connect(Click, Click.MouseButton1Click, onClick)
end

return function(
	parent: Instance,
	config: {
		Flag: string,
		Version: string?,
		DiscordInvite: string?,
		SupportedExecutors: { string }?,
		UnsupportedExecutors: { string }?,
		Changelog: { Title: string, Date: string, Content: string }?,
	},
	Mochi,
	openDetail: {
		Server: (() -> ())?,
		Changelog: (() -> ())?,
		Runtime: (() -> ())?,
		Account: (() -> ())?,
		Friends: (() -> ())?,
	}?
)
	--// header row: avatar, greeting, live clock
	local Header = Creator:New("Frame", {
		Properties = {
			Name = "Header",
			Size = UDim2.new(1, 0, 0, 144),
			BackgroundTransparency = 1,
			Parent = parent,
		},
	})

	local Avatar = Creator:New("ImageLabel", {
		Properties = {
			Size = UDim2.fromOffset(80, 80),
			Position = UDim2.fromOffset(0, 20),
			Parent = Header,
		},
		Children = {
			Creator:New("UICorner", { Properties = { CornerRadius = UDim.new(1, 0) } }),
		},
	})

	Assets.GetPlayerThumbnail(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100, function(content)
		Avatar.Image = content
	end)

	local WelcomeLabel = text(Header, `Welcome, {LocalPlayer.DisplayName}`, 26, true, "Text")
	WelcomeLabel.Position = UDim2.fromOffset(96, 40)
	WelcomeLabel.Size = UDim2.new(1, -300, 0, 30)

	local GreetingLabel = text(Header, "", 14)
	GreetingLabel.Position = UDim2.fromOffset(96, 72)
	GreetingLabel.Size = UDim2.new(1, -300, 0, 18)

	local ClockLabel = text(Header, "", 22, true, "SubText")
	ClockLabel.Size = UDim2.new(0, 160, 0, 26)
	ClockLabel.Position = UDim2.new(1, -200, 0, 40)
	ClockLabel.TextXAlignment = Enum.TextXAlignment.Right

	local DateLabel = text(Header, "", 22, false, "SubText")
	DateLabel.Size = UDim2.new(0, 160, 0, 16)
	DateLabel.Position = UDim2.new(1, -200, 0, 66)
	DateLabel.TextXAlignment = Enum.TextXAlignment.Right

	local function greetingFor(hour: number): string
		if hour >= 4 and hour < 12 then
			return "Good Morning."
		elseif hour >= 12 and hour < 19 then
			return "Good Afternoon."
		elseif hour >= 19 and hour <= 23 then
			return "Good Evening."
		else
			return "Sweet Dreams."
		end
	end

	Creator:Connect(Header, RunService.Heartbeat, function()
		local now = os.date("*t")
		GreetingLabel.Text = `{greetingFor(now.hour)} | {LocalPlayer.DisplayName}`
		ClockLabel.Text = string.format("%02d:%02d:%02d", now.hour, now.min, now.sec)
		DateLabel.Text = string.format("%02d/%02d/%02d", now.day, now.month, now.year % 100)
	end)

	--// 3-column grid, fixed height so children can size proportionally within it
	local Grid = Creator:New("Frame", {
		Properties = {
			Name = "Grid",
			Size = UDim2.new(1, -88, 0.976, -177),
			Position = UDim2.new(0, 44, 0, 144),
			BackgroundTransparency = 1,
			Parent = parent,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, COLUMN_GAP),
				},
			}),
		},
	})

	local function column(name: string): Frame
		return Creator:New("Frame", {
			Properties = {
				Name = name,
				Size = UDim2.new(0.333, -4, 1, 0),
				BackgroundTransparency = 1,
				Parent = Grid,
			},
		})
	end

	local ColumnLeft = column("Left")
	local ColumnCenter = column("Center")
	local ColumnRight = column("Right")

	--// Discord -- fixed 80px, whole card is clickable (no separate button)
	do
		local Discord = cardShell(ColumnLeft, "Discord", "💬", "Discord", UDim2.new(1, 0, 0, 80))
		local DiscordDesc = text(Discord.Body, "Tap to join the Discord for this script.")

		if config.DiscordInvite then
			local Click = Creator:New("TextButton", {
				Properties = {
					Name = "Click",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Text = "",
					ZIndex = 5,
					Parent = Discord.Instance,
				},
			})

			Creator:Connect(Click, Click.MouseButton1Click, function()
				local url = `https://discord.gg/{config.DiscordInvite}`
				if setclipboard then
					setclipboard(url)
					DiscordDesc.Text = "Copied invite to clipboard!"
				else
					DiscordDesc.Text = url
				end
				task.delay(2, function()
					DiscordDesc.Text = "Tap to join the Discord for this script."
				end)
			end)
		end
	end

	--// Server -- fills the rest of the Left column
	do
		local Server = cardShell(ColumnLeft, "Server", "🖥️", "Server", UDim2.new(1, 0, 1, -(80 + COLUMN_GAP)))
		Server.Instance.Position = UDim2.fromOffset(0, 80 + COLUMN_GAP)

		local PlaceLabel = text(Server.Body, "Loading server info...")

		statPair(Server.Body, { "Players", `{#Players:GetPlayers()}` }, { "Capacity", `{Players.MaxPlayers}` })

		local PingJoinRow = statPair(Server.Body, { "Ping", "..." }, { "Join Script", "Tap to copy" })

		Creator:Connect(Server.Instance, RunService.Heartbeat, function()
			PlaceLabel.Text = SessionStats.PlaceName
			PingJoinRow.LeftValue.Text = `{SessionStats.Ping}ms`
		end)

		local JoinClick = Creator:New("TextButton", {
			Properties = {
				Name = "JoinScriptClick",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = "",
				ZIndex = 10,
				Parent = PingJoinRow.RightCell,
			},
		})

		Creator:Connect(JoinClick, JoinClick.MouseButton1Click, function()
			local script =
				`game:GetService("TeleportService"):TeleportToPlaceInstance({game.PlaceId}, "{game.JobId}", game:GetService("Players").LocalPlayer)`
			if setclipboard then
				setclipboard(script)
				PingJoinRow.RightValue.Text = "Copied!"
			else
				PingJoinRow.RightValue.Text = "Unavailable"
			end
			task.delay(2, function()
				PingJoinRow.RightValue.Text = "Tap to copy"
			end)
		end)

		local SessionRegionRow = statPair(Server.Body, { "Session", "0m 0s" }, { "Region", "..." })

		Creator:Connect(Server.Instance, RunService.Heartbeat, function()
			SessionRegionRow.LeftValue.Text = Utils.FormatDuration(SessionStats.GetSessionLength())
			SessionRegionRow.RightValue.Text = SessionStats.Region
		end)

		if openDetail and openDetail.Server then
			makeCardClickable(Server, openDetail.Server)
		end
	end

	--// Changelog -- fills the Center column above Runtime
	do
		local Changelog =
			cardShell(ColumnCenter, "Changelog", "📄", "Changelog", UDim2.new(1, 0, 1, -(80 + COLUMN_GAP)))

		if config.Changelog then
			text(Changelog.Body, config.Changelog.Title, 13, true, "Text")
			text(Changelog.Body, config.Changelog.Date, 11)
			text(Changelog.Body, config.Changelog.Content, 12)
		else
			text(Changelog.Body, "No changelog provided.")
		end

		if openDetail and openDetail.Changelog then
			makeCardClickable(Changelog, openDetail.Changelog)
		end
	end

	--// Runtime -- fixed 80px, sits below Changelog
	do
		local executorName = (identifyexecutor and identifyexecutor()) or "Roblox Studio"
		local isSupported = config.SupportedExecutors and table.find(config.SupportedExecutors, executorName) ~= nil
		local isUnsupported = config.UnsupportedExecutors and table.find(config.UnsupportedExecutors, executorName) ~= nil

		local Runtime = cardShell(ColumnCenter, "Runtime", "📦", executorName, UDim2.new(1, 0, 0, 80))
		Runtime.Instance.Position = UDim2.new(0, 0, 1, -80)

		-- Explicitly-unsupported beats explicitly-supported (shouldn't
		-- overlap, but a deny-list is a stronger claim than an allow-list),
		-- and an executor in neither list reads as unknown, not "supported".
		local statusText, statusColor
		if isUnsupported then
			statusText = "Your Executor is Not Supported By This Script"
			statusColor = Color3.fromRGB(220, 120, 120)
		elseif isSupported then
			statusText = "Your Executor is Supported By This Script"
			statusColor = Color3.fromRGB(120, 220, 140)
		else
			statusText = "Your Executor Support is Unknown"
			statusColor = Color3.fromRGB(220, 190, 120)
		end

		local StatusLabel = text(Runtime.Body, statusText, 13, true)
		StatusLabel.TextColor3 = statusColor

		if openDetail and openDetail.Runtime then
			makeCardClickable(Runtime, openDetail.Runtime)
		end
	end

	--// Status -- 42.3% of the Right column
	do
		local Status = cardShell(ColumnRight, "Status", "👤", "Account", UDim2.new(1, 0, 0.423, 0))
		text(Status.Body, "Coming soon.")

		if openDetail and openDetail.Account then
			makeCardClickable(Status, openDetail.Account)
		end
	end

	--// Friends -- 57.7% of the Right column
	do
		local Friends = cardShell(ColumnRight, "Friends", "👥", "Friends", UDim2.new(1, 0, 0.577, -COLUMN_GAP))
		Friends.Instance.Position = UDim2.new(0, 0, 0.423, COLUMN_GAP)

		local Row1 = statPair(Friends.Body, { "In Server", "..." }, { "Offline", "..." })
		local Row2 = statPair(Friends.Body, { "Online", "..." }, { "Total", "..." })

		task.spawn(function()
			while not SessionStats.FriendsLoaded do
				task.wait()
			end

			local result = SessionStats.Friends
			if SessionStats.FriendsFailed then
				Row1.LeftValue.Text = "Unavailable"
				Row1.RightValue.Text = "Unavailable"
				Row2.LeftValue.Text = "Unavailable"
				Row2.RightValue.Text = "Unavailable"
				return
			end

			Row1.LeftValue.Text = tostring(result.InServer)
			Row1.RightValue.Text = tostring(result.Offline)
			Row2.LeftValue.Text = tostring(result.Online)
			Row2.RightValue.Text = tostring(result.Total)
		end)

		if openDetail and openDetail.Friends then
			makeCardClickable(Friends, openDetail.Friends)
		end
	end

	Creator:ReTheme(Mochi.CurrentTheme)
end
