local RunService = game:GetService("RunService")

local Creator = require("../Utils/Creator")
local Utils = require("../Utils")

-- The legitimate version of "play a video in Roblox": a real VideoFrame,
-- fed either a Roblox video asset ID or a direct video file URL (downloaded
-- once and cached to the executor's local filesystem via writefile/
-- getcustomasset -- same mechanism Mochi:RegisterImage uses for images,
-- since Roblox has no other way to render arbitrary external media).
-- There's still no YouTube/Spotify support: those require an unauthorized
-- third-party extraction backend to work at all, which this project won't
-- ship a dependency on. Point this at a video file you actually have rights
-- to use.
local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local VIDEO_FOLDER = "Mochi/videos"

local function guessExtension(url: string): string
	local ext = url:match("%.([%a%d]+)$")
	if ext == "mp4" or ext == "webm" or ext == "mov" or ext == "ogv" then
		return ext :: string
	end
	return "mp4"
end

-- Downloads `url` to a cached local file (skipped if already cached under
-- `cacheKey`, unless forced) and hands back a getcustomasset content id.
-- Requires an executor exposing writefile/isfile/getcustomasset/makefolder
-- -- none of which exist in Studio or an official client, so this fails
-- cleanly with a reason string there rather than erroring.
local function downloadVideo(url: string, cacheKey: string, forceRedownload: boolean?): (boolean, string)
	if not (writefile and getcustomasset and isfile) then
		return false, "This executor doesn't support writefile/getcustomasset."
	end

	if makefolder and isfolder and not isfolder(VIDEO_FOLDER) then
		pcall(makefolder, VIDEO_FOLDER)
	end

	local path = `{VIDEO_FOLDER}/{cacheKey}.{guessExtension(url)}`

	if not forceRedownload and isfile(path) then
		local assetOk, assetIdOrErr = pcall(getcustomasset, path)
		if assetOk then
			return true, assetIdOrErr :: string
		end
	end

	local httpOk, body = pcall(game.HttpGet, game, url)
	if not httpOk then
		return false, "Download failed -- check the URL."
	end

	local writeOk, writeErr = pcall(writefile, path, body)
	if not writeOk then
		return false, `Failed to write file: {writeErr}`
	end

	local assetOk, assetIdOrErr = pcall(getcustomasset, path)
	if not assetOk then
		return false, `getcustomasset failed: {assetIdOrErr}`
	end
	return true, assetIdOrErr :: string
end

-- Numeric input -> treated as a Roblox video asset id (instant, no
-- download). Otherwise must be an https:// direct video file URL.
local function resolveSource(value: string, cacheKey: string, forceRedownload: boolean?): (boolean, string)
	value = value:gsub("^%s+", ""):gsub("%s+$", "")
	if value == "" then
		return false, "Enter a video asset ID or a direct video file URL."
	end
	if value:match("^%d+$") then
		return true, `rbxassetid://{value}`
	end
	if value:sub(1, 8) == "https://" then
		return downloadVideo(value, cacheKey, forceRedownload)
	end
	return false, "Enter a numeric asset ID, or a URL starting with https://."
end

return {
	Id = "video",
	Name = "Video Player",
	Icon = "🎬",
	Description = "Plays a Roblox video asset ID or a direct video file URL.",
	Build = function(Body: Frame, wrapElementContainer: (Instance, { [any]: any }) -> { [any]: any })
		local Tab = wrapElementContainer(Body, { Instance = Body })

		local Preview = Creator:New("VideoFrame", {
			Properties = {
				Name = "Preview",
				Size = UDim2.new(1, 0, 0, 280),
				Looped = false,
				Volume = 0.5,
				Parent = Body,
			},
			Theme = { BackgroundColor3 = "Header" },
			Children = {
				Creator:New("UICorner"),
			},
		})

		local SourceInput = Tab:AddInput({
			Title = "Video ID / URL",
			Flag = "mochi_ext_video_source",
			Placeholder = "asset id, or a direct https:// video file",
		})

		local Status = Tab:AddParagraph({
			Flag = "mochi_ext_video_status",
			Title = "Status",
			Content = "Nothing loaded.",
		})

		local loadCounter = 0

		local function loadAndPlay(sourceValue: string, cacheKey: string, displayName: string?, forceRedownload: boolean?)
			loadCounter += 1
			local thisLoad = loadCounter
			Status:Set("Loading...")

			-- resolveSource's download path hits the network synchronously
			-- -- spawned so that doesn't freeze the rest of the UI.
			task.spawn(function()
				local ok, result = resolveSource(sourceValue, cacheKey, forceRedownload)
				if thisLoad ~= loadCounter then
					return -- a newer load started while this one was in flight
				end
				if not ok then
					Status:Set(result)
					return
				end
				Preview.Video = result
				Preview:Play()
				Status:Set(displayName and `Playing "{displayName}".` or "Playing.")
			end)
		end

		local PlayPauseButton = Tab:AddButton({
			Title = "Play",
			Icon = "▶️",
			Flag = "mochi_ext_video_playpause",
			Callback = function()
				if Preview.Playing then
					Preview:Pause()
					return
				end
				if Preview.Video == "" then
					if SourceInput.Value == "" then
						Status:Set("Enter or load a video ID/URL first.")
						return
					end
					loadAndPlay(SourceInput.Value, "adhoc")
					return
				end
				Preview:Play()
			end,
		})

		Tab:AddButton({
			Title = "Stop",
			Icon = "⏹️",
			Flag = "mochi_ext_video_stop",
			Callback = function()
				Preview:Pause()
				Preview.TimePosition = 0
				Status:Set("Stopped.")
			end,
		})

		Tab:AddButton({
			Title = "Replay",
			Icon = "🔁",
			Flag = "mochi_ext_video_replay",
			Callback = function()
				if Preview.Video == "" then
					Status:Set("Enter or load a video ID/URL first.")
					return
				end
				Preview.TimePosition = 0
				Preview:Play()
			end,
		})

		-- The actual scrubber -- percent of the video (0-100) rather than
		-- raw seconds, since AddSlider's Min/Max are fixed at creation and
		-- TimeLength isn't known until the video loads. `syncing` tells the
		-- Heartbeat's own live-position updates apart from a real drag: the
		-- Heartbeat sets it around its own :Set() call so that update's
		-- round-trip through the Callback below is a no-op instead of
		-- re-seeking Preview to a rounded value 60 times a second.
		local syncingPositionSlider = false

		local PositionSlider = Tab:AddSlider({
			Title = "Position (%)",
			Flag = "mochi_ext_video_position",
			Min = 0,
			Max = 100,
			Default = 0,
			Callback = function(value: number)
				if syncingPositionSlider or Preview.TimeLength <= 0 then
					return
				end
				Preview.TimePosition = (value / 100) * Preview.TimeLength
			end,
		})

		local SeekRow = Creator:New("Frame", {
			Properties = {
				Name = "SeekRow",
				Size = UDim2.new(1, 0, 0, 32),
				BackgroundTransparency = 1,
				Parent = Body,
			},
			Children = {
				Creator:New("UIListLayout", {
					Properties = { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) },
				}),
			},
		})

		local function seekButton(name: string, title: string, delta: number)
			local Btn = Creator:New("TextButton", {
				Properties = {
					Name = name,
					Size = UDim2.new(0.5, -3, 1, 0),
					Text = title,
					Font = Enum.Font.GothamMedium,
					TextSize = 13,
					Parent = SeekRow,
				},
				Theme = { BackgroundColor3 = "Surface", TextColor3 = "Text" },
				Children = {
					Creator:New("UICorner"),
				},
			})
			Utils.Hoverable(Btn, 0.85)
			Creator:Connect(Btn, Btn.MouseButton1Click, function()
				local total = Preview.TimeLength > 0 and Preview.TimeLength or math.huge
				Preview.TimePosition = math.clamp(Preview.TimePosition + delta, 0, total)
			end)
		end

		seekButton("SeekBack", "« 10s", -10)
		seekButton("SeekForward", "10s »", 10)

		Tab:AddToggle({
			Title = "Loop",
			Flag = "mochi_ext_video_loop",
			Default = false,
			Callback = function(value: boolean)
				Preview.Looped = value
			end,
		})

		Creator:Connect(Body, RunService.Heartbeat, function()
			if Preview.Playing then
				PlayPauseButton.Instance.Title.Text = "Pause"
				PlayPauseButton.Instance.Icon.Text = "⏸️"
				local total = Preview.TimeLength > 0 and formatTime(Preview.TimeLength) or "?:??"
				Status:Set(`Playing -- {formatTime(Preview.TimePosition)} / {total}`)

				if Preview.TimeLength > 0 then
					syncingPositionSlider = true
					PositionSlider:Set(math.clamp(Preview.TimePosition / Preview.TimeLength * 100, 0, 100))
					syncingPositionSlider = false
				end
			else
				PlayPauseButton.Instance.Title.Text = "Play"
				PlayPauseButton.Instance.Icon.Text = "▶️"
			end
		end)

		Tab:AddDivider({ Flag = "mochi_ext_video_divider_1" })

		local NameInput = Tab:AddInput({
			Title = "Video Name",
			Flag = "mochi_ext_video_name",
			Placeholder = "For saving",
		})

		-- name -> raw ID/URL as typed (re-resolved, from cache when
		-- possible, on each select -- see downloadVideo's isfile check).
		-- Session-only, same as every other extension's saved state.
		local savedVideos: { [string]: string } = {}

		local SavedDropdown = Tab:AddDropdown({
			Title = "Saved Videos",
			Flag = "mochi_ext_video_saved",
			Options = {},
			Callback = function(name: string)
				if name == "" then
					return
				end
				local sourceValue = savedVideos[name]
				if not sourceValue then
					return
				end
				SourceInput:Set(sourceValue)
				NameInput:Set(name)
				loadAndPlay(sourceValue, name, name)
			end,
		})

		local function refreshSavedOptions()
			local names = {}
			for name in savedVideos do
				table.insert(names, name)
			end
			table.sort(names)
			SavedDropdown:SetOptions(names)
		end

		Tab:AddButton({
			Title = "Save Video",
			Icon = "💾",
			Flag = "mochi_ext_video_save",
			Callback = function()
				local sourceValue = SourceInput.Value
				local name = NameInput.Value ~= "" and NameInput.Value or nil
				if sourceValue == "" or not name then
					Status:Set("Enter both a Video ID/URL and a Video Name to save.")
					return
				end
				savedVideos[name] = sourceValue
				refreshSavedOptions()
				Status:Set(`Saved "{name}".`)
			end,
		})

		Tab:AddButton({
			Title = "Remove Saved Video",
			Icon = "🗑️",
			Flag = "mochi_ext_video_remove",
			Callback = function()
				local name = SavedDropdown.Value :: string
				if name == "" or not savedVideos[name] then
					Status:Set("Select a saved video to remove first.")
					return
				end
				savedVideos[name] = nil
				refreshSavedOptions()
				SavedDropdown:Set("")
				Status:Set(`Removed "{name}".`)
			end,
		})

		Tab:AddDivider({ Flag = "mochi_ext_video_divider_2" })

		Tab:AddSlider({
			Title = "Volume",
			Flag = "mochi_ext_video_volume",
			Min = 0,
			Max = 100,
			Default = 50,
			Callback = function(value: number)
				Preview.Volume = value / 100
			end,
		})
	end,
}
