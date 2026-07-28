local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")

local Creator = require("../Utils/Creator")
local Utils = require("../Utils")

-- Roblox has no webview/iframe, and Sound only plays Roblox-hosted audio
-- assets -- there's no supported way to pull audio from YouTube or Spotify
-- from inside the client. This works off a plain Roblox audio asset ID
-- instead, which is the closest real equivalent, plus a session-only saved
-- -tracks list (name -> asset id) so you're not re-pasting IDs every time.
local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return {
	Id = "radio",
	Name = "Radio Player",
	Icon = "📻",
	Description = "Plays Roblox audio assets -- save tracks, seek, loop, and control volume.",
	Build = function(Body: Frame, wrapElementContainer: (Instance, { [any]: any }) -> { [any]: any })
		local Tab = wrapElementContainer(Body, { Instance = Body })

		-- Parented to SoundService (not the panel) so it keeps playing
		-- across theme changes/panel rebuilds -- there are none right now,
		-- but nothing about a Sound depends on the panel existing.
		local sound = Instance.new("Sound")
		sound.Name = "MochiRadioSound"
		sound.Volume = 0.5
		sound.Parent = SoundService

		local IdInput = Tab:AddInput({
			Title = "Asset ID",
			Flag = "mochi_ext_radio_id",
			Placeholder = "e.g. 1837458180",
		})

		local function currentAssetId(): string?
			local digitsOnly = IdInput.Value:gsub("%D", "")
			return digitsOnly ~= "" and digitsOnly or nil
		end

		local Status = Tab:AddParagraph({
			Flag = "mochi_ext_radio_status",
			Title = "Status",
			Content = "Nothing loaded.",
		})

		local function playId(id: string)
			sound.SoundId = `rbxassetid://{id}`
			sound:Play()
		end

		local PlayPauseButton = Tab:AddButton({
			Title = "Play",
			Icon = "▶️",
			Flag = "mochi_ext_radio_playpause",
			Callback = function()
				if sound.IsPlaying then
					sound:Pause()
					return
				end
				local id = currentAssetId()
				if not id then
					Status:Set("Enter or load an Asset ID first.")
					return
				end
				if sound.SoundId ~= `rbxassetid://{id}` then
					playId(id)
				else
					sound:Play()
				end
			end,
		})

		Tab:AddButton({
			Title = "Stop",
			Icon = "⏹️",
			Flag = "mochi_ext_radio_stop",
			Callback = function()
				sound:Stop()
				Status:Set("Stopped.")
			end,
		})

		Tab:AddButton({
			Title = "Replay",
			Icon = "🔁",
			Flag = "mochi_ext_radio_replay",
			Callback = function()
				local id = currentAssetId()
				if not id then
					Status:Set("Enter or load an Asset ID first.")
					return
				end
				sound.TimePosition = 0
				playId(id)
			end,
		})

		-- The actual scrubber -- percent of the track (0-100) rather than
		-- raw seconds, since AddSlider's Min/Max are fixed at creation and
		-- TimeLength isn't known until the Sound finishes loading. `syncing`
		-- distinguishes the Heartbeat below just reflecting live playback
		-- position from an actual drag: without it, every position update
		-- would round-trip through the Callback and re-set TimePosition to
		-- a rounded-to-the-nearest-percent value 60 times a second, causing
		-- audible stutter instead of smooth playback.
		local syncingPositionSlider = false

		local PositionSlider = Tab:AddSlider({
			Title = "Position (%)",
			Flag = "mochi_ext_radio_position",
			Min = 0,
			Max = 100,
			Default = 0,
			Callback = function(value: number)
				if syncingPositionSlider or sound.TimeLength <= 0 then
					return
				end
				sound.TimePosition = (value / 100) * sound.TimeLength
			end,
		})

		-- Side-by-side instead of two more full-width AddButton rows --
		-- panel was getting tall enough that a couple of these were worth
		-- folding together.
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
				local total = sound.TimeLength > 0 and sound.TimeLength or math.huge
				sound.TimePosition = math.clamp(sound.TimePosition + delta, 0, total)
			end)
		end

		seekButton("SeekBack", "« 10s", -10)
		seekButton("SeekForward", "10s »", 10)

		Tab:AddToggle({
			Title = "Loop",
			Flag = "mochi_ext_radio_loop",
			Default = false,
			Callback = function(value: boolean)
				sound.Looped = value
			end,
		})

		-- Keeps the play/pause label and the "now playing" position in sync
		-- with the Sound's own state regardless of what changed it (a
		-- button here, the track ending on its own, etc.) instead of
		-- tracking a separate "is playing" flag that could drift from reality.
		Creator:Connect(Body, RunService.Heartbeat, function()
			if sound.IsPlaying then
				PlayPauseButton.Instance.Title.Text = "Pause"
				PlayPauseButton.Instance.Icon.Text = "⏸️"
				local id = sound.SoundId:match("%d+") or "?"
				local total = sound.TimeLength > 0 and formatTime(sound.TimeLength) or "?:??"
				Status:Set(`Playing rbxassetid://{id} -- {formatTime(sound.TimePosition)} / {total}`)

				if sound.TimeLength > 0 then
					syncingPositionSlider = true
					PositionSlider:Set(math.clamp(sound.TimePosition / sound.TimeLength * 100, 0, 100))
					syncingPositionSlider = false
				end
			else
				PlayPauseButton.Instance.Title.Text = "Play"
				PlayPauseButton.Instance.Icon.Text = "▶️"
			end
		end)

		Tab:AddDivider({ Flag = "mochi_ext_radio_divider_1" })

		local NameInput = Tab:AddInput({
			Title = "Track Name",
			Flag = "mochi_ext_radio_trackname",
			Placeholder = "For saving",
		})

		-- name -> asset id. Session-only: not written to disk, so this
		-- resets on rejoin, same as every other extension's state.
		local savedTracks: { [string]: string } = {}

		local SavedDropdown = Tab:AddDropdown({
			Title = "Saved Tracks",
			Flag = "mochi_ext_radio_saved",
			Options = {},
			Callback = function(name: string)
				if name == "" then
					return
				end
				local id = savedTracks[name]
				if not id then
					return
				end
				IdInput:Set(id)
				NameInput:Set(name)
				playId(id)
			end,
		})

		local function refreshSavedOptions()
			local names = {}
			for name in savedTracks do
				table.insert(names, name)
			end
			table.sort(names)
			SavedDropdown:SetOptions(names)
		end

		Tab:AddButton({
			Title = "Save Track",
			Icon = "💾",
			Flag = "mochi_ext_radio_save",
			Callback = function()
				local id = currentAssetId()
				local name = NameInput.Value ~= "" and NameInput.Value or nil
				if not id or not name then
					Status:Set("Enter both an Asset ID and a Track Name to save.")
					return
				end
				savedTracks[name] = id
				refreshSavedOptions()
				Status:Set(`Saved "{name}".`)
			end,
		})

		Tab:AddButton({
			Title = "Remove Saved Track",
			Icon = "🗑️",
			Flag = "mochi_ext_radio_remove",
			Callback = function()
				local name = SavedDropdown.Value :: string
				if name == "" or not savedTracks[name] then
					Status:Set("Select a saved track to remove first.")
					return
				end
				savedTracks[name] = nil
				refreshSavedOptions()
				SavedDropdown:Set("")
				Status:Set(`Removed "{name}".`)
			end,
		})

		Tab:AddDivider({ Flag = "mochi_ext_radio_divider_2" })

		Tab:AddSlider({
			Title = "Volume",
			Flag = "mochi_ext_radio_volume",
			Min = 0,
			Max = 100,
			Default = 50,
			Callback = function(value: number)
				sound.Volume = value / 100
			end,
		})
	end,
}
