local HttpService = game:GetService("HttpService")

local Creator = require("@self/Utils/Creator")
local MainWindowComponent = require("@self/Components/MainWindow")
local NotificationComponent = require("@self/Components/Notification")
local binder = require("@self/Packages/binder")
local Types = require("@self/types")
local Assets = require("@self/Utils/Assets")

local CONFIG_FOLDER = "Mochi/Configs"

-- Values that don't survive JSONEncode/Decode as-is (EnumItem, Color3) get
-- wrapped going in and unwrapped coming back out; everything else (numbers,
-- strings, booleans, plain arrays from multi-select Dropdowns) passes through.
local function encodeValue(value: any): any
	if typeof(value) == "EnumItem" then
		return { __enum = tostring(value.EnumType), __name = value.Name }
	elseif typeof(value) == "Color3" then
		return { __color3 = { value.R, value.G, value.B } }
	end
	return value
end

local function decodeValue(value: any): any
	if typeof(value) == "table" then
		if value.__enum then
			return (Enum :: any)[value.__enum][value.__name]
		elseif value.__color3 then
			return Color3.new(value.__color3[1], value.__color3[2], value.__color3[3])
		end
	end
	return value
end

export type WindowConfig = Types.WindowConfig
export type NotificationConfig = Types.NotificationConfig

local PlayerGui = game.Players.LocalPlayer.PlayerGui

-- Destroy any previous run's UI before creating a new one -- re-executing
-- this script (loadstring, or re-running in Studio) would otherwise just
-- keep stacking up new ScreenGuis under the same name forever. A loop
-- rather than a single FindFirstChild also mops up any duplicates that
-- already piled up from before this fix existed.
for _, existing in PlayerGui:GetChildren() do
	if existing.Name == "Mochi Test " and existing:IsA("ScreenGui") then
		existing:Destroy()
	end
end

local GUI = Creator:New("ScreenGui", {
	Properties = {
		Name = "Mochi Test ",
		IgnoreGuiInset = true,
		Parent = PlayerGui,
	},
})

local UIScale: UIScale?

-- Each preset must define every key CurrentTheme has -- SetTheme overwrites
-- CurrentTheme's fields in place rather than replacing the table, so a
-- preset missing a key would silently leave that key on whatever the
-- previous theme had.
local THEME_PRESETS = {
	Default = {
		Background = Color3.fromRGB(26, 26, 30),
		Header = Color3.fromRGB(20, 20, 24),
		Surface = Color3.fromRGB(42, 42, 48),
		Text = Color3.fromRGB(235, 235, 240),
		SubText = Color3.fromRGB(170, 170, 178),
		Accent = Color3.fromRGB(120, 90, 230),
	},
	Midnight = {
		Background = Color3.fromRGB(18, 22, 30),
		Header = Color3.fromRGB(13, 16, 23),
		Surface = Color3.fromRGB(30, 36, 48),
		Text = Color3.fromRGB(230, 235, 240),
		SubText = Color3.fromRGB(150, 165, 180),
		Accent = Color3.fromRGB(70, 140, 230),
	},
	Crimson = {
		Background = Color3.fromRGB(28, 20, 22),
		Header = Color3.fromRGB(22, 15, 17),
		Surface = Color3.fromRGB(46, 32, 35),
		Text = Color3.fromRGB(240, 232, 233),
		SubText = Color3.fromRGB(180, 160, 162),
		Accent = Color3.fromRGB(220, 80, 95),
	},
	Forest = {
		Background = Color3.fromRGB(20, 26, 22),
		Header = Color3.fromRGB(15, 20, 17),
		Surface = Color3.fromRGB(32, 42, 35),
		Text = Color3.fromRGB(232, 238, 233),
		SubText = Color3.fromRGB(160, 178, 165),
		Accent = Color3.fromRGB(90, 190, 120),
	},
}

local Mochi = {
	Windows = {},
	Instance = GUI,
	Flags = {},
	InterfaceScale = 1,
	ThemePresets = THEME_PRESETS,
	CurrentTheme = table.clone(THEME_PRESETS.Default),
}

Mochi = binder.Wrap(Mochi, {
	InterfaceScale = function(Value)
		assert(UIScale, "Mochi | Cannot set InterfaceScale before Mochi:Initialise() has been called")
		UIScale.Scale = Value
	end,
})

function Mochi:Initialise()
	assert(not UIScale, "Mochi | Mochi:Initialise() has already been called")

	UIScale = Creator:New("UIScale", {
		Properties = {
			Name = "InterfaceScale",
			Parent = GUI,
			Scale = Mochi.InterfaceScale,
		},
	})

	NotificationComponent.Init(Mochi)
end

--[=[
	Creates the main window.

	- `Title: string` — **required**, shown in the title bar
	- `Flag: string` — **required**, unique key registered under `Mochi.Flags`
	- `SubTitle: string?` — optional, shown under the title
	- `Tags: {Title: string, Color: Color3}[]?` — optional colored badges next to the title
]=]
function Mochi:CreateWindow(config: WindowConfig)
	assert(config.Title, "Mochi | CreateWindow requires a Title")
	assert(config.Flag, "Mochi | CreateWindow requires a Flag")
	assert(not Mochi.Flags[config.Flag], `Mochi | Flag "{config.Flag}" is already in use`)

	if Mochi.Windows.MainWindow then
		task.spawn(error, "Mochi | Can not create more than one Main Window.")
		return
	end

	local Window = MainWindowComponent(config, Mochi)
	Mochi.Windows.MainWindow = Window
	Mochi.Flags[config.Flag] = Window

	-- Deferred so it fires only once the calling script's setup thread
	-- actually yields/finishes -- i.e. after every tab/element it registers
	-- synchronously below this call has been created and has a Flag to load into.
	task.defer(function()
		local autoloadName = Mochi:GetAutoLoadConfig()
		if autoloadName then
			Mochi:LoadConfig(autoloadName)
		end
	end)

	return Window
end

--[=[
	Shows a stacking notification in the bottom-right corner.

	- `Title: string` — **required**
	- `Flag: string` — **required**, unique key registered under `Mochi.Flags`
	- `Content: string` — **required**, the body text
	- `Icon: (string | number)?` — optional, an asset id or image url
	- `Duration: number?` — optional seconds before auto-dismiss; defaults to a length based on `Title` size (clamped 3-10s)
]=]
function Mochi:Notification(config: NotificationConfig)
	assert(config.Title, "Mochi | Notification requires a Title")
	assert(config.Flag, "Mochi | Notification requires a Flag")
	assert(not Mochi.Flags[config.Flag], `Mochi | Flag "{config.Flag}" is already in use`)

	local notification = NotificationComponent:Notify(config)
	Mochi.Flags[config.Flag] = notification

	return notification
end

local function hasFileIO(): boolean
	return (writefile :: any) ~= nil and (isfile :: any) ~= nil and (isfolder :: any) ~= nil and (makefolder :: any) ~= nil
end

local function ensureConfigFolder()
	if not (isfolder :: any)("Mochi") then
		(makefolder :: any)("Mochi")
	end
	if not (isfolder :: any)(CONFIG_FOLDER) then
		(makefolder :: any)(CONFIG_FOLDER)
	end
end

--[=[
	Saves every currently-registered element that exposes both a `.Value`
	and a `:Set()` (Toggle, Slider, Input, Dropdown, ColorPicker, Keybind --
	Buttons and purely-visual elements are skipped automatically since they
	have neither) to `Mochi/Configs/<name>.json`. Requires an executor with
	file IO; returns false without erroring if unavailable.
]=]
function Mochi:SaveConfig(name: string): boolean
	if not hasFileIO() then
		warn("Mochi | SaveConfig requires an executor with file IO support")
		return false
	end

	local data = {}
	for flag, element in Mochi.Flags do
		if typeof(element) == "table" and element.Value ~= nil and typeof(element.Set) == "function" then
			data[flag] = encodeValue(element.Value)
		end
	end

	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, data)
	if not ok then
		warn("Mochi | Failed to encode config:", encoded)
		return false
	end

	ensureConfigFolder();
	(writefile :: any)(`{CONFIG_FOLDER}/{name}.json`, encoded)

	return true
end

--[=[
	Restores a config saved by `SaveConfig`, calling `:Set()` on every
	currently-registered element whose Flag appears in the file. Flags saved
	under a previous session that no longer exist are silently skipped.
]=]
function Mochi:LoadConfig(name: string): boolean
	if not hasFileIO() then
		warn("Mochi | LoadConfig requires an executor with file IO support")
		return false
	end

	local path = `{CONFIG_FOLDER}/{name}.json`
	if not (isfile :: any)(path) then
		return false
	end

	local ok, decoded = pcall(function()
		return HttpService:JSONDecode((readfile :: any)(path))
	end)
	if not ok then
		warn("Mochi | Failed to decode config:", decoded)
		return false
	end

	for flag, value in decoded :: { [string]: any } do
		local element = Mochi.Flags[flag]
		if element and typeof(element.Set) == "function" then
			element:Set(decodeValue(value))
		end
	end

	return true
end

local CONFIG_EXPORT_PREFIX = "MOCHI1:"

--[=[
	Same data SaveConfig writes to disk, but returned as a copyable string
	instead -- works on executors with no file IO at all, and lets configs be
	shared between users (paste the string into ImportConfig on their end).
	Not base64 or otherwise obscured: it's just the prefix + plain JSON, which
	is already safe, printable clipboard text.
]=]
function Mochi:ExportConfig(): string?
	local data = {}
	for flag, element in Mochi.Flags do
		if typeof(element) == "table" and element.Value ~= nil and typeof(element.Set) == "function" then
			data[flag] = encodeValue(element.Value)
		end
	end

	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, data)
	if not ok then
		warn("Mochi | Failed to encode config:", encoded)
		return nil
	end

	return CONFIG_EXPORT_PREFIX .. encoded
end

--[=[
	Restores a config from a string produced by ExportConfig, calling
	:Set() on every currently-registered element whose Flag appears in it.
	Returns false (without erroring) if the string isn't a recognizable
	Mochi export.
]=]
function Mochi:ImportConfig(text: string): boolean
	if text:sub(1, #CONFIG_EXPORT_PREFIX) ~= CONFIG_EXPORT_PREFIX then
		warn("Mochi | ImportConfig: not a recognizable Mochi config string")
		return false
	end

	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(text:sub(#CONFIG_EXPORT_PREFIX + 1))
	end)
	if not ok then
		warn("Mochi | Failed to decode config string:", decoded)
		return false
	end

	for flag, value in decoded :: { [string]: any } do
		local element = Mochi.Flags[flag]
		if element and typeof(element.Set) == "function" then
			element:Set(decodeValue(value))
		end
	end

	return true
end

--[=[ Lists saved config names (without the .json extension). ]=]
function Mochi:ListConfigs(): { string }
	if not ((listfiles :: any) and (isfolder :: any)) then
		return {}
	end
	if not (isfolder :: any)(CONFIG_FOLDER) then
		return {}
	end

	local names = {}
	for _, path in (listfiles :: any)(CONFIG_FOLDER) do
		local name = (path :: string):match("([^/\\]+)%.json$")
		if name then
			table.insert(names, name)
		end
	end

	return names
end

--[=[ Deletes a saved config; returns false if it didn't exist. ]=]
function Mochi:DeleteConfig(name: string): boolean
	if not (delfile :: any) then
		return false
	end

	local path = `{CONFIG_FOLDER}/{name}.json`
	if (isfile :: any) and (isfile :: any)(path) then
		(delfile :: any)(path)
		return true
	end

	return false
end

local AUTOLOAD_MARKER = `{CONFIG_FOLDER}/.autoload`

--[=[
	Marks `name` to be loaded automatically the next time this script runs
	(applied once, deferred until the caller's setup script finishes
	registering elements -- see the `task.defer` in `CreateWindow`). Pass
	`nil` to disable auto-load.
]=]
function Mochi:SetAutoLoadConfig(name: string?): boolean
	if not hasFileIO() then
		return false
	end

	if name then
		ensureConfigFolder();
		(writefile :: any)(AUTOLOAD_MARKER, name)
	elseif (isfile :: any)(AUTOLOAD_MARKER) and (delfile :: any) then
		(delfile :: any)(AUTOLOAD_MARKER)
	end

	return true
end

--[=[ Returns the config name marked for auto-load, or nil if none/unavailable. ]=]
function Mochi:GetAutoLoadConfig(): string?
	if not hasFileIO() or not (isfile :: any)(AUTOLOAD_MARKER) then
		return nil
	end

	local ok, content = pcall((readfile :: any), AUTOLOAD_MARKER)
	if ok and content ~= "" then
		return content
	end

	return nil
end

local WINDOW_GEOMETRY_PATH = "Mochi/window.json"

--[=[
	Persists the main window's current Position/Size/InterfaceScale to
	`Mochi/window.json` so the next session can restore it via
	`LoadWindowGeometry`. Called automatically (debounced) whenever the
	window is moved, resized, or rescaled -- not something a caller needs to
	invoke manually. Requires an executor with file IO; returns false
	without erroring if unavailable.
]=]
function Mochi:SaveWindowGeometry(): boolean
	if not hasFileIO() then
		return false
	end

	local Window = Mochi.Windows.MainWindow
	if not Window or not Window.Instance then
		return false
	end

	local Root = Window.Instance :: Frame
	local data = {
		X = Root.Position.X.Offset,
		Y = Root.Position.Y.Offset,
		Width = Root.Size.X.Offset,
		Height = Root.Size.Y.Offset,
		Scale = Mochi.InterfaceScale,
	}

	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, data)
	if not ok then
		return false
	end

	if not (isfolder :: any)("Mochi") then
		(makefolder :: any)("Mochi")
	end
	(writefile :: any)(WINDOW_GEOMETRY_PATH, encoded)

	return true
end

--[=[
	Returns the last-saved window geometry ({X, Y, Width, Height, Scale}, all
	in pixel offsets except Scale), or nil if none was saved or file IO is
	unavailable. Applied automatically by `CreateWindow` -- not something a
	caller typically needs to call directly.
]=]
function Mochi:LoadWindowGeometry(): { X: number, Y: number, Width: number, Height: number, Scale: number }?
	if not hasFileIO() or not (isfile :: any)(WINDOW_GEOMETRY_PATH) then
		return nil
	end

	local ok, decoded = pcall(function()
		return HttpService:JSONDecode((readfile :: any)(WINDOW_GEOMETRY_PATH))
	end)
	if not ok or typeof(decoded) ~= "table" then
		return nil
	end

	return decoded :: any
end

--[=[ Teleports back into a fresh instance of the current place. ]=]
function Mochi:RejoinServer(): boolean
	local Players = game:GetService("Players")
	local TeleportService = game:GetService("TeleportService")

	local ok, err = pcall(function()
		TeleportService:Teleport(game.PlaceId, Players.LocalPlayer)
	end)
	if not ok then
		warn("Mochi | RejoinServer failed:", err)
	end

	return ok
end

-- Common names across executors for an unrestricted HTTP request function
-- (HttpService:GetAsync can't reach games.roblox.com from a LocalScript).
local function findHttpRequest(): ((any) -> any)?
	return (request :: any)
		or (http_request :: any)
		or (syn and (syn :: any).request)
		or (http and (http :: any).request)
end

--[=[
	Teleports to a different live server of the current place, picked
	randomly from the public server list. Requires an executor with an
	unrestricted HTTP request function (`request`/`http_request`/etc.) since
	the server list API isn't reachable via HttpService from a LocalScript;
	warns and returns false without one instead of erroring.
]=]
function Mochi:ServerHop(): boolean
	local httpRequest = findHttpRequest()
	if not httpRequest then
		warn("Mochi | ServerHop requires an executor with an HTTP request function (e.g. `request`)")
		return false
	end

	local Players = game:GetService("Players")
	local TeleportService = game:GetService("TeleportService")
	local HttpServiceRef = game:GetService("HttpService")
	local placeId = game.PlaceId

	local ok, response = pcall(httpRequest, {
		Url = `https://games.roblox.com/v1/games/{placeId}/servers/Public?sortOrder=Asc&limit=100`,
		Method = "GET",
	})
	if not ok or not response or response.StatusCode ~= 200 then
		warn("Mochi | ServerHop failed to fetch the server list")
		return false
	end

	local decodeOk, decoded = pcall(HttpServiceRef.JSONDecode, HttpServiceRef, response.Body)
	if not decodeOk or not decoded.data then
		warn("Mochi | ServerHop failed to parse the server list")
		return false
	end

	local candidates = {}
	for _, server in decoded.data :: { any } do
		if server.id ~= game.JobId and server.playing < server.maxPlayers then
			table.insert(candidates, server.id)
		end
	end

	if #candidates == 0 then
		warn("Mochi | ServerHop found no other available servers")
		return false
	end

	TeleportService:TeleportToPlaceInstance(placeId, candidates[math.random(1, #candidates)], Players.LocalPlayer)

	return true
end

--[=[
	Registers a named custom image, usable anywhere an Image/Icon field takes
	a string (AddImage, custom tab icons, etc.) via `Mochi:GetImage(name)`.

	`robloxId` is an always-available fallback (used immediately, and while
	the download below is in flight). `url`, if given, is downloaded once and
	cached to the executor's local filesystem via writefile/getcustomasset --
	Roblox has no other way to render an arbitrary external image, and this
	needs an executor that exposes those (no-ops cleanly in Studio or
	elsewhere that doesn't: GetImage just returns the robloxId fallback, or
	"" if there isn't one). `name` must be unique across the whole session.
]=]
function Mochi:RegisterImage(name: string, robloxId: number?, url: string?, forceRedownload: boolean?)
	Assets.RegisterImage(name, robloxId, url, forceRedownload)
end

--[=[
	Returns the display id for a name registered via RegisterImage: the
	cached custom download if it landed, else the robloxId fallback, else "".
]=]
function Mochi:GetImage(name: string): string
	return Assets.GetImage(name)
end

--[=[
	Switches to a built-in preset ("Default", "Midnight", "Crimson", or
	"Forest") or a custom palette table with the same keys as `CurrentTheme`.
	Repaints every themed instance immediately, including elements whose
	color depends on their *current state* rather than just the palette
	(e.g. Toggle's switch) -- any element exposing a `:Repaint()` method
	gets called after the palette-wide repaint so state-dependent colors are
	recomputed too.
]=]
function Mochi:SetTheme(nameOrPalette: string | { [string]: Color3 }): boolean
	local palette = typeof(nameOrPalette) == "string" and Mochi.ThemePresets[nameOrPalette] or nameOrPalette
	if not palette then
		warn(`Mochi | Unknown theme "{tostring(nameOrPalette)}"`)
		return false
	end

	for key, color in palette :: { [string]: Color3 } do
		Mochi.CurrentTheme[key] = color
	end

	Creator:ReTheme(Mochi.CurrentTheme)

	-- Some elements have state-dependent colors (e.g. Toggle's Switch, which
	-- depends on Value, not just the palette) and aren't fully covered by
	-- Creator's static ThemeRegistry -- give those a chance to recompute.
	for _, element in Mochi.Flags do
		if typeof(element) == "table" and typeof(element.Repaint) == "function" then
			element:Repaint()
		end
	end

	return true
end

function Mochi:Destroy()
	Creator:DisconnectAll()
	GUI:Destroy()
end

return Mochi
