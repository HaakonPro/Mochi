-- Small central place for anything image-related: right now just a memoized
-- player-thumbnail fetcher, so a view rendering many avatars (friend lists,
-- player pickers, etc.) doesn't refire GetUserThumbnailAsync for the same
-- UserId every time it repaints. Grows into wherever future icon/image asset
-- ids live instead of scattering rbxassetid literals across element files.
local Players = game:GetService("Players")

local Assets = {}

-- Keyed by "userId_thumbnailType_size" -> content id string. Never evicted --
-- a session realistically touches at most a few hundred distinct thumbnails,
-- not enough to matter, and it saves every repeat fetch for the run's lifetime.
local thumbnailCache: { [string]: string } = {}
local pendingThumbnails: { [string]: { (string) -> () } } = {}

-- Calls `callback(content)` once resolved. Multiple concurrent requests for
-- the same key share a single GetUserThumbnailAsync call instead of racing.
function Assets.GetPlayerThumbnail(
	userId: number,
	thumbnailType: Enum.ThumbnailType?,
	size: Enum.ThumbnailSize?,
	callback: (string) -> ()
)
	thumbnailType = thumbnailType or Enum.ThumbnailType.HeadShot
	size = size or Enum.ThumbnailSize.Size100x100
	local key = `{userId}_{thumbnailType.Name}_{size.Name}`

	local cached = thumbnailCache[key]
	if cached then
		callback(cached)
		return
	end

	local waiters = pendingThumbnails[key]
	if waiters then
		table.insert(waiters, callback)
		return
	end

	pendingThumbnails[key] = { callback }

	task.spawn(function()
		local ok, content =
			pcall(Players.GetUserThumbnailAsync, Players, userId, thumbnailType :: Enum.ThumbnailType, size :: Enum.ThumbnailSize)
		content = ok and content or ""

		thumbnailCache[key] = content
		local queued = pendingThumbnails[key]
		pendingThumbnails[key] = nil
		if queued then
			for _, waiter in queued do
				waiter(content)
			end
		end
	end)
end

-- Custom image registry, same idea as Starlight's ImageParser: exploit
-- executors expose writefile/isfile/getcustomasset, which together let a
-- remote-hosted PNG get cached to the executor's local filesystem once and
-- then turned into a content id Roblox will actually render -- without ever
-- needing the image uploaded to Roblox as a real asset (no moderation risk,
-- no ownership requirements, ships from wherever Mochi's own icon files are
-- hosted). Falls back to a plain rbxassetid, and everything no-ops cleanly
-- when those globals just aren't there (Studio, or an executor that doesn't
-- expose them) -- GetImage still returns something sane either way.
local FILE_SYSTEM_FOLDER = "Mochi/assets"
local FILE_SYSTEM_EXTENSION = "png"

local registeredImages: {
	[string]: { RobloxId: number?, URL: string?, Path: string?, Id: string? },
} = {}

-- makefolder throws if the parent doesn't exist yet -- walk the path and
-- create each segment in order rather than assuming one call handles it.
local function ensureFolder(path: string)
	if not (makefolder and isfolder) then
		return
	end
	local segments = {}
	for segment in path:gmatch("[^/]+") do
		table.insert(segments, segment)
	end
	local current = ""
	for i = 1, #segments - 1 do
		current = current == "" and segments[i] or `{current}/{segments[i]}`
		if not isfolder(current) then
			pcall(makefolder, current)
		end
	end
end

-- `robloxId` is the always-available fallback (used as-is, and used while
-- the custom download is still in flight); `url`, if given, is fetched once
-- and cached to disk so every later GetImage call resolves to the real
-- custom image instead of the fallback.
function Assets.RegisterImage(name: string, robloxId: number?, url: string?, forceRedownload: boolean?)
	assert(not registeredImages[name], `Mochi | Image "{name}" is already registered`)

	registeredImages[name] = {
		RobloxId = robloxId,
		URL = url,
		Path = url and `{FILE_SYSTEM_FOLDER}/{name}.{FILE_SYSTEM_EXTENSION}` or nil,
		Id = nil,
	}

	if url then
		Assets.DownloadImage(name, forceRedownload)
	end
end

-- Synchronous (like the reference) rather than task.spawn'd -- these are a
-- handful of small icon files fetched once at UI construction, and callers
-- reading GetImage right after registering expect the file to already be
-- there if it's going to be there at all.
function Assets.DownloadImage(name: string, forceRedownload: boolean?): (boolean, string?)
	local asset = registeredImages[name]
	if not asset or not asset.URL then
		return false, "no URL registered for this image"
	end
	if not (getcustomasset and writefile and isfile) then
		return false, "executor does not expose writefile/isfile/getcustomasset"
	end

	ensureFolder(asset.Path :: string)

	if not forceRedownload and isfile(asset.Path :: string) then
		return true
	end

	local ok, err = pcall(function()
		writefile(asset.Path :: string, game:HttpGet(asset.URL :: string))
	end)
	return ok, err
end

-- Always returns *something* renderable: the cached custom asset id if one
-- was successfully downloaded, otherwise the rbxassetid fallback, otherwise
-- an empty string for an unregistered name.
function Assets.GetImage(name: string): string
	local asset = registeredImages[name]
	if not asset then
		return ""
	end
	if asset.Id then
		return asset.Id
	end

	-- Deliberately NOT cached to asset.Id here -- the custom download may
	-- still be in flight, so returning the fallback now shouldn't stop a
	-- later call from picking up the real custom asset once it lands.
	if getcustomasset and asset.Path and isfile and isfile(asset.Path) then
		local ok, customId = pcall(getcustomasset, asset.Path)
		if ok and customId then
			asset.Id = customId
			return customId
		end
	end

	return asset.RobloxId and `rbxassetid://{asset.RobloxId}` or ""
end

return Assets
