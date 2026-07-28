local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Utils = {}

local DRAG_TWEEN_INFO = TweenInfo.new(0.15, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

-- Makes `frame` draggable by dragging `handle` (defaults to `frame` itself).
-- Supports mouse and touch input. Movement is tweened rather than snapped
-- straight to the input position each frame, which is what actually smooths
-- dragging out -- a raw 1:1 Position assignment is what reads as "janky".
function Utils.MakeDraggable(frame: GuiObject, handle: GuiObject?)
	handle = handle or frame

	-- A plain Frame with Active == false (the default) never receives
	-- InputBegan at all -- only GuiButtons or explicitly Active frames do.
	if not (handle :: GuiObject):IsA("GuiButton") then
		(handle :: Frame).Active = true
	end

	local dragging = false
	local dragStart: Vector2
	local startPos: UDim2

	Utils.Connect((handle :: GuiObject).InputBegan, function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end

		dragging = true
		dragStart = input.Position
		startPos = frame.Position

		local endConnection: RBXScriptConnection
		endConnection = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
				endConnection:Disconnect()
			end
		end)
	end)

	-- Deliberately global (not handle.InputChanged): once a drag starts the
	-- cursor routinely leaves the handle's own bounds, and a GuiObject-scoped
	-- signal stops firing the moment that happens.
	Utils.Connect(UserInputService.InputChanged, function(input: InputObject)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end

		local delta = input.Position - dragStart
		local goal = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)

		TweenService:Create(frame, DRAG_TWEEN_INFO, { Position = goal }):Play()
	end)
end

-- Makes `frame` resizable by dragging `handle` (typically a small corner
-- grip). Unlike MakeDraggable, this snaps 1:1 with the cursor instead of
-- tweening -- a resize handle lagging behind the mouse reads as broken, not
-- smooth, the way a slight drag-lag on window movement can get away with.
-- `getMaxSize` is a function rather than a fixed Vector2 since the viewport
-- (and therefore the sensible max) can change while the window is open.
function Utils.MakeResizable(
	frame: GuiObject,
	handle: GuiObject,
	minSize: Vector2,
	getMaxSize: () -> Vector2,
	onResize: ((Vector2) -> ())?
)
	if not handle:IsA("GuiButton") then
		(handle :: Frame).Active = true
	end

	local resizing = false
	local dragStart: Vector2
	local startSize: UDim2

	Utils.Connect(handle.InputBegan, function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end

		resizing = true
		dragStart = input.Position
		startSize = frame.Size

		local endConnection: RBXScriptConnection
		endConnection = input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				resizing = false
				endConnection:Disconnect()
			end
		end)
	end)

	Utils.Connect(UserInputService.InputChanged, function(input: InputObject)
		if not resizing then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end

		local delta = input.Position - dragStart
		local maxSize = getMaxSize()
		local goalX = math.clamp(startSize.X.Offset + delta.X, minSize.X, maxSize.X)
		local goalY = math.clamp(startSize.Y.Offset + delta.Y, minSize.Y, maxSize.Y)

		frame.Size = UDim2.new(startSize.X.Scale, goalX, startSize.Y.Scale, goalY)

		if onResize then
			onResize(Vector2.new(goalX, goalY))
		end
	end)
end

-- Thin wrapper so callers don't need to hold onto connections themselves;
-- ties the connection's lifetime to `signal`'s instance where possible.
function Utils.Connect(signal: RBXScriptSignal, callback: (...any) -> ()): RBXScriptConnection
	return signal:Connect(callback)
end

local HOVER_TWEEN_INFO = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- Fades `instance`'s BackgroundTransparency towards `hoverTransparency` on
-- mouse-over and back to its "idle" value on mouse-out. The idle value isn't
-- fixed at call time -- it's read from the "HoverIdleTransparency" attribute
-- on every hover, defaulting to the instance's current BackgroundTransparency
-- the first time. That lets other code (e.g. an active-tab highlight) shift
-- the resting state later just by setting the attribute, without fighting
-- this connection for control of the property.
function Utils.Hoverable(instance: GuiObject, hoverTransparency: number?)
	hoverTransparency = hoverTransparency or 0.5

	if not instance:IsA("GuiButton") then
		(instance :: Frame).Active = true
	end

	if instance:GetAttribute("HoverIdleTransparency") == nil then
		instance:SetAttribute("HoverIdleTransparency", instance.BackgroundTransparency)
	end

	Utils.Connect(instance.MouseEnter, function()
		local idle = instance:GetAttribute("HoverIdleTransparency") :: number
		if hoverTransparency < idle then
			TweenService:Create(instance, HOVER_TWEEN_INFO, { BackgroundTransparency = hoverTransparency }):Play()
		end
	end)

	Utils.Connect(instance.MouseLeave, function()
		local idle = instance:GetAttribute("HoverIdleTransparency") :: number
		TweenService:Create(instance, HOVER_TWEEN_INFO, { BackgroundTransparency = idle }):Play()
	end)
end

local FADE_TWEEN_INFO = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- Which properties on a given class actually carry a "transparency" -- Hide
-- fades all of them together rather than just the frame's own background,
-- otherwise text/images/strokes would just cut off opaque mid-fade.
local TRANSPARENCY_PROPERTIES: { [string]: { string } } = {
	Frame = { "BackgroundTransparency" },
	ScrollingFrame = { "BackgroundTransparency", "ScrollBarImageTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency" },
	TextBox = { "BackgroundTransparency", "TextTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	ImageButton = { "BackgroundTransparency", "ImageTransparency" },
	UIStroke = { "Transparency" },
}

-- Per-instance original transparency values -- re-captured fresh on every
-- Hide call (not cached forever) so a legitimate later restyle isn't frozen
-- out by a stale first-seen snapshot; Unhide just consumes whatever the most
-- recent Hide recorded.
local lastFadeValues = setmetatable({}, { __mode = "k" }) :: { [Instance]: { [Instance]: { [string]: number } } }

local function eachFadeable(root: Instance, fn: (Instance) -> ())
	local props = TRANSPARENCY_PROPERTIES[root.ClassName]
	if props then
		fn(root)
	end
	for _, descendant in root:GetDescendants() do
		if TRANSPARENCY_PROPERTIES[descendant.ClassName] then
			fn(descendant)
		end
	end
end

-- Fades `instance` and all its descendants out, then hides it -- Visible is
-- only flipped once the tween finishes, since a Visible == false object
-- can't render mid-fade.
function Utils.Hide(instance: GuiObject)
	if not instance.Visible then
		return
	end

	local captured = {}
	lastFadeValues[instance] = captured

	eachFadeable(instance, function(inst)
		local props = TRANSPARENCY_PROPERTIES[inst.ClassName]
		local original = {}
		local goal = {}
		for _, prop in props do
			original[prop] = (inst :: any)[prop]
			goal[prop] = 1
		end
		captured[inst] = original

		TweenService:Create(inst, FADE_TWEEN_INFO, goal):Play()
	end)

	task.delay(FADE_TWEEN_INFO.Time, function()
		instance.Visible = false
	end)
end

-- Shows `instance` and fades it (and all its descendants) back in to
-- whatever transparency Hide most recently recorded for it.
function Utils.Unhide(instance: GuiObject)
	if instance.Visible then
		return
	end

	local captured = lastFadeValues[instance]

	-- Jump straight to fully transparent before showing, so there's
	-- something to fade in *from* instead of flashing fully opaque first.
	if captured then
		for inst, original in captured do
			for prop in original do
				(inst :: any)[prop] = 1
			end
		end
	end

	instance.Visible = true

	if captured then
		for inst, original in captured do
			TweenService:Create(inst, FADE_TWEEN_INFO, original):Play()
		end
	end
end

-- Returns the target state, not necessarily the current `Visible` value --
-- Hide/Unhide fade asynchronously, so Visible hasn't flipped yet by the time
-- this returns.
function Utils.Toggle(instance: GuiObject): boolean
	local willBeVisible = not instance.Visible
	if willBeVisible then
		Utils.Unhide(instance)
	else
		Utils.Hide(instance)
	end
	return willBeVisible
end

-- "0m 34s" under an hour, "1h 2m 34s" once it crosses an hour -- never a
-- leading "0h" before that, and always shows seconds so a fresh session
-- doesn't just read "0m" for its first minute.
function Utils.FormatDuration(totalSeconds: number): string
	local seconds = math.floor(totalSeconds)
	local hours = seconds // 3600
	local minutes = (seconds % 3600) // 60
	local secs = seconds % 60
	if hours > 0 then
		return `{hours}h {minutes}m {secs}s`
	end
	return `{minutes}m {secs}s`
end

-- True when the device has touch but no mouse/keyboard -- i.e. phones and
-- tablets, not a touch-capable laptop that also has a mouse plugged in.
function Utils.IsMobile(): boolean
	return UserInputService.TouchEnabled and not UserInputService.MouseEnabled and not UserInputService.KeyboardEnabled
end

function Utils.IsConsole(): boolean
	return UserInputService.GamepadEnabled and not UserInputService.MouseEnabled and not UserInputService.KeyboardEnabled
end

-- Wraps `fn` so overlapping calls while it's still running are dropped
-- instead of queued or re-entered.
function Utils.Debounce(fn: (...any) -> ()): (...any) -> ()
	local busy = false
	return function(...)
		if busy then
			return
		end
		busy = true
		fn(...)
		busy = false
	end
end

-- One shared floating bubble reused across every tooltip in the whole
-- interface (rather than one per anchor) -- only one can ever be visible at
-- a time anyway, and it keeps a hover-heavy page from accumulating dozens of
-- idle offscreen instances.
local tooltipBubble: Frame? = nil
local tooltipLabel: TextLabel? = nil

local function ensureTooltipBubble(screenGui: Instance): (Frame, TextLabel)
	if tooltipBubble and tooltipBubble.Parent then
		return tooltipBubble, tooltipLabel :: TextLabel
	end

	local Bubble = Instance.new("Frame")
	Bubble.Name = "MochiTooltip"
	Bubble.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	Bubble.BorderSizePixel = 0
	Bubble.AutomaticSize = Enum.AutomaticSize.XY
	Bubble.Size = UDim2.fromOffset(0, 0)
	Bubble.Visible = false
	Bubble.ZIndex = 1000
	Bubble.Parent = screenGui

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(0, 6)
	Corner.Parent = Bubble

	local Stroke = Instance.new("UIStroke")
	Stroke.Color = Color3.fromRGB(60, 60, 68)
	Stroke.Thickness = 1
	Stroke.Parent = Bubble

	local Padding = Instance.new("UIPadding")
	Padding.PaddingLeft = UDim.new(0, 8)
	Padding.PaddingRight = UDim.new(0, 8)
	Padding.PaddingTop = UDim.new(0, 6)
	Padding.PaddingBottom = UDim.new(0, 6)
	Padding.Parent = Bubble

	local Label = Instance.new("TextLabel")
	Label.Name = "Label"
	Label.BackgroundTransparency = 1
	Label.Font = Enum.Font.GothamMedium
	Label.TextSize = 12
	Label.TextColor3 = Color3.fromRGB(225, 225, 230)
	Label.TextWrapped = true
	Label.Size = UDim2.fromOffset(220, 0)
	Label.AutomaticSize = Enum.AutomaticSize.Y
	Label.ZIndex = 1001
	Label.Parent = Bubble

	tooltipBubble = Bubble
	tooltipLabel = Label

	return Bubble, Label
end

-- Shows `text` in a floating bubble below `anchor` on hover. `screenGui`
-- needs to be the root Mochi.Instance so the bubble renders above every
-- other window element regardless of which ScrollingFrame `anchor` lives in.
function Utils.SetupTooltip(anchor: GuiObject, text: string, screenGui: Instance)
	if not anchor:IsA("GuiButton") then
		(anchor :: Frame).Active = true
	end

	Utils.Connect(anchor.MouseEnter, function()
		local bubble, label = ensureTooltipBubble(screenGui)
		label.Text = text
		bubble.Position = UDim2.fromOffset(anchor.AbsolutePosition.X, anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y + 4)
		bubble.Visible = true
	end)

	Utils.Connect(anchor.MouseLeave, function()
		if tooltipBubble then
			tooltipBubble.Visible = false
		end
	end)
end

-- True when `point` (screen space) falls within `gui`'s current rendered
-- bounds. A closed/zero-size popover naturally contributes an empty rect,
-- so callers don't need a separate "am I even open" check.
function Utils.PointInGui(gui: GuiObject, point: Vector2): boolean
	local pos, size = gui.AbsolutePosition, gui.AbsoluteSize
	return point.X >= pos.X and point.X <= pos.X + size.X and point.Y >= pos.Y and point.Y <= pos.Y + size.Y
end

-- Coordinates Dropdown/ColorPicker-style popovers: opening one closes any
-- other currently-open popover, and clicking anywhere outside a popover's own
-- hit area (its toggle button plus its panel) closes it. Each popover is
-- keyed by an arbitrary `handle` (its own Dropdown/ColorPicker table works
-- fine) so it can look itself up to avoid closing itself as "another" one.
local openPopovers: { [any]: { close: () -> (), isInside: (Vector2) -> boolean } } = {}
local popoverListenerConnected = false

local function ensurePopoverListener()
	if popoverListenerConnected then
		return
	end
	popoverListenerConnected = true

	-- InputBegan (mouse/touch DOWN) rather than a Click event -- it fires
	-- before the target control's own MouseButton1Click (which fires on
	-- release), so a click on another popover's toggle button closes this
	-- one first and lets that button's own handler run normally afterward,
	-- instead of the two fighting over the open/close state in the same frame.
	Utils.Connect(UserInputService.InputBegan, function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local point = Vector2.new(input.Position.X, input.Position.Y)
		for handle, entry in table.clone(openPopovers) do
			if not entry.isInside(point) then
				entry.close()
				openPopovers[handle] = nil
			end
		end
	end)
end

-- Call when a popover opens. Closes every other currently-open popover first.
function Utils.OpenPopover(handle: any, close: () -> (), isInside: (Vector2) -> boolean)
	ensurePopoverListener()
	for otherHandle, entry in table.clone(openPopovers) do
		if otherHandle ~= handle then
			entry.close()
			openPopovers[otherHandle] = nil
		end
	end
	openPopovers[handle] = { close = close, isInside = isInside }
end

-- Call whenever a popover closes itself (via its own toggle, an option pick,
-- etc.), not just when the global listener closes it -- otherwise a stale
-- entry would linger and get "closed" again harmlessly, but would also keep
-- blocking other popovers from opening cleanly until it's overwritten.
function Utils.ClosePopover(handle: any)
	openPopovers[handle] = nil
end

return Utils
