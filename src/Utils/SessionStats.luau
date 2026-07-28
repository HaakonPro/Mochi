-- Single shared source of truth for the session-level data both the
-- Dashboard cards and their detail pages display (place info, ping, region,
-- friends). Both used to fetch this independently -- meaning opening a
-- detail page re-ran the exact same MarketplaceService/GetFriendsAsync/etc.
-- calls the Dashboard card had already made a moment earlier. Auto-starts
-- itself on first require (below), so nothing else needs to remember to
-- call Start().
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local LocalizationService = game:GetService("LocalizationService")
local Stats = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer

local SessionStats = {
	PlaceName = "Loading...",
	PlaceDescription = "",
	Ping = 0,
	SessionStart = os.clock(),
	Region = "...",
	FPS = 0,
	MemoryMB = 0,
	FriendsLoaded = false,
	FriendsFailed = false,
	Friends = {
		InServer = 0,
		Online = 0,
		Total = 0,
		Offline = 0,
		OnlineFriends = {} :: { any },
		AllNames = {} :: { string },
	},
}

function SessionStats.GetSessionLength(): number
	return os.clock() - SessionStats.SessionStart
end

-- Capped at 50 -- GetFriendsAsync can return thousands of pages for popular
-- accounts and this only ever backs a glance list, not a directory.
local ALL_FRIENDS_CAP = 50

local function fetchPlaceInfo()
	local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, game.PlaceId)
	SessionStats.PlaceName = ok and info.Name or "Unknown Place"
	SessionStats.PlaceDescription = ok and (info.Description ~= "" and info.Description or "No description provided.")
		or "Unavailable"
end

local function fetchRegion()
	local ok, region = pcall(LocalizationService.GetCountryRegionForPlayerAsync, LocalizationService, LocalPlayer)
	SessionStats.Region = ok and region or "Unavailable"
end

local function fetchFriends()
	local ok, result = pcall(function()
		local onlineFriends = LocalPlayer:GetFriendsOnline(200)
		local inServer = 0
		for _, friend in onlineFriends do
			if friend.UserName and Players:FindFirstChild(friend.UserName) then
				inServer += 1
			end
		end

		local total = 0
		local allNames = {}
		local pages = Players:GetFriendsAsync(LocalPlayer.UserId)
		while true do
			for _, entry in pages:GetCurrentPage() do
				total += 1
				if #allNames < ALL_FRIENDS_CAP then
					table.insert(allNames, entry.Username)
				end
			end
			if pages.IsFinished then
				break
			end
			pages:AdvanceToNextPageAsync()
		end

		return {
			Online = #onlineFriends,
			InServer = inServer,
			Total = total,
			Offline = total - #onlineFriends,
			OnlineFriends = onlineFriends,
			AllNames = allNames,
		}
	end)

	if ok then
		SessionStats.Friends = result
	else
		SessionStats.FriendsFailed = true
	end
	SessionStats.FriendsLoaded = true
end

local started = false
local function start()
	if started then
		return
	end
	started = true

	task.spawn(fetchPlaceInfo)
	task.spawn(fetchRegion)
	task.spawn(fetchFriends)

	local frames = 0
	local fpsWindowStart = os.clock()
	RunService.Heartbeat:Connect(function()
		SessionStats.Ping = math.floor(LocalPlayer:GetNetworkPing() * 1000)

		frames += 1
		local elapsed = os.clock() - fpsWindowStart
		if elapsed >= 1 then
			SessionStats.FPS = math.floor(frames / elapsed)
			frames = 0
			fpsWindowStart = os.clock()
		end

		SessionStats.MemoryMB = math.floor(Stats:GetTotalMemoryUsageMb())
	end)
end

start()

return SessionStats
