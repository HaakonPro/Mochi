local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Creator = require("../Utils/Creator")
local Utils = require("../Utils")
local GroupBoxBuilder = require("./GroupBox")
local TabBoxBuilder = require("./TabBox")

-- Builds the whole Settings page (Interface Scale/Theme/Toggle UI, then the
-- Player/Misc/Config category tabs) and wires the footer gear button to open
-- it. Split out of MainWindow.luau, which had grown to ~2700 lines -- this
-- chunk (~500 lines) is fully self-contained: nothing outside it ever
-- touches SettingsPage/SettingsTab, so it doesn't need to return anything.
return function(context: {
	Mochi: any,
	Window: { [any]: any },
	Root: Frame,
	Pages: Instance,
	PageLayout: UIPageLayout,
	SettingsButton: TextButton,
	buildTabPage: (string, boolean) -> GuiObject,
	wrapElementContainer: (Instance, { [any]: any }) -> { [any]: any },
	setActiveButton: (TextButton?) -> (),
	scheduleSaveGeometry: () -> (),
})
	local Mochi = context.Mochi
	local Window = context.Window
	local Root = context.Root
	local Pages = context.Pages
	local PageLayout = context.PageLayout
	local SettingsButton = context.SettingsButton
	local buildTabPage = context.buildTabPage
	local wrapElementContainer = context.wrapElementContainer
	local setActiveButton = context.setActiveButton
	local scheduleSaveGeometry = context.scheduleSaveGeometry

	local SettingsPage = buildTabPage("Settings", true)
	SettingsPage.LayoutOrder = -2
	SettingsPage.Parent = Pages

	local SettingsTab = wrapElementContainer(SettingsPage, { Instance = SettingsPage })
	local GeneralBox = GroupBoxBuilder(SettingsPage, "General")
	local General = wrapElementContainer(GeneralBox.Body, { Instance = GeneralBox.Instance, Body = GeneralBox.Body })

	-- Caps how large the window can scale to at 80% of the screen (in
	-- either dimension) so it can never grow past the viewport, using the
	-- window's own base 800x500 as the scale=1 reference size.
	local viewport = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1920, 1080)
	local maxScale = math.max(1, 0.8 * math.min(viewport.X / 800, viewport.Y / 500))

	local InterfaceScaleSlider = General:AddSlider({
		Title = "Interface Scale",
		Flag = "mochi_interface_scale",
		Min = 0.5,
		Max = maxScale,
		Default = Mochi.InterfaceScale,
		Rounding = 2,
		Callback = function(scale: number)
			Mochi.InterfaceScale = scale
			scheduleSaveGeometry()
		end,
	})

	-- Undoes drag/resize/scale changes at once -- those all persist across
	-- sessions now (scheduleSaveGeometry), so without this there was no way
	-- back to the default 800x500 layout short of clearing saved data by hand.
	General:AddButton({
		Title = "Reset Window Size & Position",
		Icon = "↺",
		Flag = "mochi_reset_window",
		Callback = function()
			Root.Position = UDim2.fromScale(0.5, 0.5)
			Root.Size = UDim2.fromOffset(800, 500)
			InterfaceScaleSlider:Set(1)
			scheduleSaveGeometry()
		end,
	})

	do
		local themeNames = {}
		for name in Mochi.ThemePresets do
			table.insert(themeNames, name)
		end
		table.sort(themeNames)

		General:AddDropdown({
			Title = "Theme",
			Flag = "mochi_theme",
			Options = themeNames,
			Default = "Default",
			Tooltip = "Repaints the whole interface immediately.",
			Callback = function(name: string)
				Mochi:SetTheme(name)
			end,
		})
	end

	General:AddKeybind({
		Title = "Toggle UI",
		Flag = "mochi_toggle_ui",
		Default = Enum.KeyCode.RightControl,
		Callback = function()
			Utils.Toggle(Root)
		end,
	})

	local CategoriesBox = TabBoxBuilder(SettingsPage, "Categories")

	--// Player -- WalkSpeed/JumpPower apply immediately and persist
	-- across respawns; Fly is a simple camera-relative BodyVelocity fly.
	do
		local PlayerPage = CategoriesBox:AddTab("Player")
		local PlayerTab = wrapElementContainer(PlayerPage, { Instance = PlayerPage })

		local desiredWalkSpeed = 16
		local desiredJumpPower = 50
		local desiredJumpHeight = 7.2

		local function applyCharacterStats()
			local character = Players.LocalPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.WalkSpeed = desiredWalkSpeed
				if humanoid.UseJumpPower then
					humanoid.JumpPower = desiredJumpPower
				else
					humanoid.JumpHeight = desiredJumpHeight
				end
			end
		end

		Creator:Connect(Root, Players.LocalPlayer.CharacterAdded, applyCharacterStats)

		PlayerTab:AddSlider({
			Title = "WalkSpeed",
			Flag = "mochi_walkspeed",
			Min = 16,
			Max = 200,
			Default = desiredWalkSpeed,
			Callback = function(value: number)
				desiredWalkSpeed = value
				applyCharacterStats()
			end,
		})

		-- Some games use Humanoid.JumpPower, others use JumpHeight
		-- (Humanoid.UseJumpPower flips which one actually does anything) --
		-- only the slider matching the character's current mode is shown,
		-- and it's re-checked on every respawn since that's when a game
		-- could plausibly swap modes.
		local JumpPowerSlider = PlayerTab:AddSlider({
			Title = "JumpPower",
			Flag = "mochi_jumppower",
			Min = 50,
			Max = 200,
			Default = desiredJumpPower,
			Callback = function(value: number)
				desiredJumpPower = value
				applyCharacterStats()
			end,
		})

		local JumpHeightSlider = PlayerTab:AddSlider({
			Title = "JumpHeight",
			Flag = "mochi_jumpheight",
			Min = 0,
			Max = 25,
			Rounding = 1,
			Default = desiredJumpHeight,
			Callback = function(value: number)
				desiredJumpHeight = value
				applyCharacterStats()
			end,
		})

		local function syncJumpSliderVisibility()
			local character = Players.LocalPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local useJumpPower = humanoid == nil or humanoid.UseJumpPower
			JumpPowerSlider.Instance.Visible = useJumpPower
			JumpHeightSlider.Instance.Visible = not useJumpPower
		end

		Creator:Connect(Root, Players.LocalPlayer.CharacterAdded, syncJumpSliderVisibility)
		syncJumpSliderVisibility()

		local flySpeed = 50
		local flying = false
		local flyConnection: RBXScriptConnection?
		local flyBodyVelocity: BodyVelocity?

		local function stopFly()
			flying = false
			if flyConnection then
				flyConnection:Disconnect()
				flyConnection = nil
			end
			if flyBodyVelocity then
				flyBodyVelocity:Destroy()
				flyBodyVelocity = nil
			end
			local character = Players.LocalPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.PlatformStand = false
			end
		end

		local function startFly()
			local character = Players.LocalPlayer.Character
			if not character then
				return
			end

			-- `flying` flips true immediately so a rapid off-toggle (or
			-- another respawn) during the wait below is respected --
			-- CharacterAdded fires as soon as the character Model exists,
			-- not once Humanoid/HumanoidRootPart have actually streamed
			-- in, so a respawn-triggered startFly() needs to wait for
			-- them instead of bailing out immediately like a manual
			-- toggle-on (where they're already long since loaded) can.
			flying = true

			task.spawn(function()
				local humanoid = character:FindFirstChildOfClass("Humanoid")
					or character:WaitForChild("Humanoid", 5) :: Humanoid?
				local root = character:FindFirstChild("HumanoidRootPart")
					or character:WaitForChild("HumanoidRootPart", 5)

				if not flying or character ~= Players.LocalPlayer.Character or not humanoid or not root then
					return
				end

				humanoid.PlatformStand = true

				flyBodyVelocity = Instance.new("BodyVelocity")
				flyBodyVelocity.MaxForce = Vector3.new(1e5, 1e5, 1e5)
				flyBodyVelocity.Velocity = Vector3.zero
				flyBodyVelocity.Parent = root

				flyConnection = RunService.RenderStepped:Connect(function()
					if not flying or not flyBodyVelocity or not flyBodyVelocity.Parent then
						return
					end

					local camera = workspace.CurrentCamera
					local direction = Vector3.zero
					if UserInputService:IsKeyDown(Enum.KeyCode.W) then
						direction += camera.CFrame.LookVector
					end
					if UserInputService:IsKeyDown(Enum.KeyCode.S) then
						direction -= camera.CFrame.LookVector
					end
					if UserInputService:IsKeyDown(Enum.KeyCode.A) then
						direction -= camera.CFrame.RightVector
					end
					if UserInputService:IsKeyDown(Enum.KeyCode.D) then
						direction += camera.CFrame.RightVector
					end
					if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
						direction += Vector3.yAxis
					end
					if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
						direction -= Vector3.yAxis
					end

					flyBodyVelocity.Velocity = if direction.Magnitude > 0
						then direction.Unit * flySpeed
						else Vector3.zero
				end)
			end)
		end

		-- WalkSpeed/JumpPower/JumpHeight all reapply on CharacterAdded, but
		-- Fly didn't -- die mid-flight and the toggle stayed visually ON
		-- while flight silently stopped doing anything on the new
		-- character (its BodyVelocity died with the old one, and the old
		-- RenderStepped connection would've leaked forever otherwise).
		-- `flyEnabled` tracks the toggle's intent across respawns
		-- separately from `flying`, which tracks whether a live
		-- connection/BodyVelocity actually exists right now.
		local flyEnabled = false

		Creator:Connect(Root, Players.LocalPlayer.CharacterAdded, function()
			if flyEnabled then
				stopFly()
				startFly()
			end
		end)

		PlayerTab:AddToggle({
			Title = "Fly",
			Flag = "mochi_fly",
			Default = false,
			Callback = function(value: boolean)
				flyEnabled = value
				if value then
					startFly()
				else
					stopFly()
				end
			end,
		})

		PlayerTab:AddSlider({
			Title = "Fly Speed",
			Flag = "mochi_flyspeed",
			Min = 16,
			Max = 300,
			Default = flySpeed,
			Callback = function(value: number)
				flySpeed = value
			end,
		})
	end

	--// Misc -- Anti AFK nudges the AFK detector via a fake controller
	-- input whenever the client would otherwise be marked idle.
	do
		local MiscPage = CategoriesBox:AddTab("Misc")
		local MiscTab = wrapElementContainer(MiscPage, { Instance = MiscPage })

		local antiAfkConnection: RBXScriptConnection?

		MiscTab:AddToggle({
			Title = "Anti AFK",
			Flag = "mochi_antiafk",
			Default = false,
			Callback = function(value: boolean)
				if antiAfkConnection then
					antiAfkConnection:Disconnect()
					antiAfkConnection = nil
				end
				if value then
					antiAfkConnection = Players.LocalPlayer.Idled:Connect(function()
						local VirtualUser = game:GetService("VirtualUser")
						VirtualUser:CaptureController()
						VirtualUser:ClickButton2(Vector2.zero)
					end)
				end
			end,
		})

		MiscTab:AddDivider({ Flag = "mochi_misc_divider" })

		MiscTab:AddButton({
			Title = "Rejoin Server",
			Icon = "🔁",
			Flag = "mochi_rejoin",
			Callback = function()
				Mochi:RejoinServer()
			end,
		})

		local ServerHopLoading = MiscTab:AddLoading({
			Flag = "mochi_serverhop_loading",
			Title = "Finding a server...",
		})
		Utils.Hide(ServerHopLoading.Instance)

		MiscTab:AddButton({
			Title = "Server Hop",
			Icon = "🌐",
			Flag = "mochi_serverhop",
			Callback = function()
				-- ServerHop's request blocks the thread until it returns,
				-- so the spinner's only actually visible for that stretch --
				-- still worth it, since that stretch is exactly the part
				-- with no other feedback.
				Utils.Unhide(ServerHopLoading.Instance)
				local ok = Mochi:ServerHop()
				Utils.Hide(ServerHopLoading.Instance)

				if not ok then
					Mochi:Notification({
						Title = "Server Hop Unavailable",
						Flag = `mochi_serverhop_fail_{math.random(1, 1e9)}`,
						Content = "Your executor doesn't support HTTP requests (needs `request`/`http_request`).",
						Duration = 4,
					})
				end
			end,
		})
	end

	--// Config -- save/load/delete named presets of every Set()-able
	-- element's current value; requires executor file IO, degrades to a
	-- notification explaining why on platforms without it (e.g. Studio).
	do
		local ConfigPage = CategoriesBox:AddTab("Config")
		local ConfigTab = wrapElementContainer(ConfigPage, { Instance = ConfigPage })

		local configName = "default"

		local function notifyResult(title: string, ok: boolean, okContent: string)
			Mochi:Notification({
				Title = ok and title or "Unavailable",
				Flag = `mochi_config_result_{math.random(1, 1e9)}`,
				Content = ok and okContent or "Your executor doesn't support file IO (writefile/readfile).",
				Duration = 4,
			})
		end

		local ConfigNameInput = ConfigTab:AddInput({
			Title = "Config Name",
			Flag = "mochi_config_name",
			Default = configName,
			Placeholder = configName,
			ClearOnClick = true,
			Callback = function(value: string)
				configName = value ~= "" and value or "default"
			end,
		})

		-- Lets you pick a saved config instead of retyping its name --
		-- selecting one loads it immediately, since browsing-then-loading
		-- is the whole point of listing them.
		local SavedConfigsDropdown = ConfigTab:AddDropdown({
			Title = "Saved Configs",
			Flag = "mochi_config_list",
			Options = Mochi:ListConfigs(),
			Callback = function(value: string)
				if value == "" then
					return
				end
				configName = value
				ConfigNameInput:Set(value)
				local ok = Mochi:LoadConfig(value)
				notifyResult("Config Loaded", ok, `Loaded "{value}".`)
			end,
		})

		local function refreshSavedConfigs()
			SavedConfigsDropdown:SetOptions(Mochi:ListConfigs())
		end

		ConfigTab:AddButton({
			Title = "Refresh List",
			Icon = "🔄",
			Flag = "mochi_config_refresh",
			Callback = refreshSavedConfigs,
		})

		ConfigTab:AddButton({
			Title = "Save Config",
			Icon = "💾",
			Flag = "mochi_config_save",
			Callback = function()
				local ok = Mochi:SaveConfig(configName)
				notifyResult("Config Saved", ok, `Saved as "{configName}".`)
				if ok then
					refreshSavedConfigs()
				end
			end,
		})

		ConfigTab:AddButton({
			Title = "Load Config",
			Icon = "📂",
			Flag = "mochi_config_load",
			Callback = function()
				local ok = Mochi:LoadConfig(configName)
				notifyResult("Config Loaded", ok, `Loaded "{configName}".`)
			end,
		})

		ConfigTab:AddButton({
			Title = "Delete Config",
			Icon = "🗑️",
			Flag = "mochi_config_delete",
			Callback = function()
				local ok = Mochi:DeleteConfig(configName)
				notifyResult("Config Deleted", ok, `Deleted "{configName}".`)
				if ok then
					refreshSavedConfigs()
				end
			end,
		})

		ConfigTab:AddDivider({ Flag = "mochi_config_divider" })

		ConfigTab:AddToggle({
			Title = "Auto Load On Startup",
			Flag = "mochi_config_autoload",
			Default = Mochi:GetAutoLoadConfig() ~= nil,
			Callback = function(value: boolean)
				local ok = Mochi:SetAutoLoadConfig(value and configName or nil)
				if value then
					notifyResult("Auto Load Enabled", ok, `Will load "{configName}" on startup.`)
				end
			end,
		})

		ConfigTab:AddDivider({ Flag = "mochi_config_divider_2" })

		-- Export/Import work off a plain copyable string instead of a
		-- file, so unlike everything else in this tab they work even on
		-- executors with no file IO at all -- and double as a way to
		-- share a build with someone else.
		ConfigTab:AddButton({
			Title = "Copy Config to Clipboard",
			Icon = "📋",
			Flag = "mochi_config_export",
			Callback = function()
				local exported = Mochi:ExportConfig()
				if not exported then
					Mochi:Notification({
						Title = "Export Failed",
						Flag = `mochi_config_export_fail_{math.random(1, 1e9)}`,
						Content = "Could not encode the current config.",
						Duration = 4,
					})
					return
				end

				if setclipboard then
					setclipboard(exported)
					Mochi:Notification({
						Title = "Config Copied",
						Flag = `mochi_config_export_ok_{math.random(1, 1e9)}`,
						Content = "Copied to clipboard. Paste it anywhere to share your build.",
						Duration = 4,
					})
				else
					Mochi:Notification({
						Title = "Clipboard Unavailable",
						Flag = `mochi_config_export_noclip_{math.random(1, 1e9)}`,
						Content = "Your executor doesn't support setclipboard.",
						Duration = 4,
					})
				end
			end,
		})

		local ImportInput = ConfigTab:AddInput({
			Title = "Import Code",
			Flag = "mochi_config_import_code",
			Placeholder = "Paste an exported config here",
		})

		ConfigTab:AddButton({
			Title = "Import from Code",
			Icon = "📥",
			Flag = "mochi_config_import",
			Callback = function()
				local ok = Mochi:ImportConfig(ImportInput.Value)
				Mochi:Notification({
					Title = ok and "Config Imported" or "Import Failed",
					Flag = `mochi_config_import_result_{math.random(1, 1e9)}`,
					Content = ok and "Applied the pasted config." or "That doesn't look like a valid Mochi config string.",
					Duration = 4,
				})
			end,
		})
	end

	--// Credits -- who made Mochi. Just the two facts the author gave;
	-- nothing else is fabricated here.
	do
		local CreditsPage = CategoriesBox:AddTab("Credits")
		local CreditsTab = wrapElementContainer(CreditsPage, { Instance = CreditsPage })

		CreditsTab:AddParagraph({
			Flag = "mochi_credits_author",
			Title = "Author",
			Content = "Haakon",
		})

		CreditsTab:AddButton({
			Title = "Discord: haakonyt",
			Icon = "💬",
			Flag = "mochi_credits_discord_copy",
			Callback = function()
				if setclipboard then
					setclipboard("haakonyt")
					Mochi:Notification({
						Title = "Copied",
						Flag = `mochi_credits_discord_copy_ok_{math.random(1, 1e9)}`,
						Content = "Copied \"haakonyt\" to clipboard.",
						Duration = 3,
					})
				else
					Mochi:Notification({
						Title = "Clipboard Unavailable",
						Flag = `mochi_credits_discord_copy_noclip_{math.random(1, 1e9)}`,
						Content = "Your executor doesn't support setclipboard.",
						Duration = 3,
					})
				end
			end,
		})
	end

	Creator:ReTheme(Mochi.CurrentTheme)

	Creator:Connect(SettingsButton, SettingsButton.MouseButton1Click, function()
		setActiveButton(nil :: any)

		SettingsButton:SetAttribute("HoverIdleTransparency", 0)
		TweenService:Create(SettingsButton, TweenInfo.new(0.15), { BackgroundTransparency = 0 }):Play()

		PageLayout:JumpTo(SettingsPage)
		Window.CurrentTab = SettingsTab

		if Window.OnSettingsClick then
			Window.OnSettingsClick()
		end
	end)
end
