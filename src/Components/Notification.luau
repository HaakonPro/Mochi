local TweenService = game:GetService("TweenService")
local Creator = require("../Utils/Creator")
local Icons = require("../Utils/Icons")

local Notification = {}

-- Toasts stop stacking past this many -- without a cap, a burst of
-- notifications just grows the stack off the top of the screen forever.
-- Every notification is still recorded in History regardless of whether it
-- ever got a visible toast, and UnreadValue drives the Bell's badge.
local MAX_VISIBLE = 3
local MAX_HISTORY = 50

function Notification.Init(Mochi)
	local Holder = Creator:New("Frame", {
		Properties = {
			Name = "NotificationHolder",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -20, 1, -20),
			Size = UDim2.fromOffset(300, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = Mochi.Instance,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = {
					FillDirection = Enum.FillDirection.Vertical,
					VerticalAlignment = Enum.VerticalAlignment.Bottom,
					Padding = UDim.new(0, 6),
				},
			}),
		},
	})

	Notification.Mochi = Mochi
	Notification.Holder = Holder
	Notification.ActiveRoots = {} :: { Frame }
	Notification.History = {} :: { { Title: string, Content: string, Icon: (string | number)?, Time: number } }

	-- An IntValue rather than a plain Lua field so MainWindow's Bell badge
	-- can bind :GetPropertyChangedSignal("Value") and update itself
	-- immediately, instead of polling every frame to notice a change.
	local UnreadValue = Instance.new("IntValue")
	UnreadValue.Name = "UnreadCount"
	UnreadValue.Value = 0
	UnreadValue.Parent = Holder
	Notification.UnreadValue = UnreadValue
end

-- Clears the Bell's unread badge -- called when the notification history
-- panel is opened (i.e. the user has now seen what's in it).
function Notification:MarkRead()
	self.UnreadValue.Value = 0
end

-- Empties the history list itself (distinct from MarkRead, which only
-- clears the unread badge) -- used by the History panel's "Clear All".
function Notification:ClearHistory()
	table.clear(self.History)
end

local function fadeOutAndDestroy(Root: Frame, tweenTime: number)
	local tween = TweenService:Create(Root, TweenInfo.new(tweenTime), { BackgroundTransparency = 1 })
	tween:Play()
	tween.Completed:Wait()
	Root:Destroy()
end

function Notification:Notify(data: {
	Title: string,
	Content: string,
	Duration: number?,
	Icon: (string | number)?,
	ButtonText: string?,
	Callback: (() -> ())?,
})
	local Mochi = self.Mochi

	table.insert(self.History, { Title = data.Title, Content = data.Content, Icon = data.Icon, Time = os.time() })
	if #self.History > MAX_HISTORY then
		table.remove(self.History, 1)
	end
	self.UnreadValue.Value += 1

	-- Cap reached -- instantly (well, quickly) dismiss the oldest visible
	-- toast to make room, same as it dismissing on its own timeout. It's
	-- already been recorded in History above, so nothing is actually lost.
	if #self.ActiveRoots >= MAX_VISIBLE then
		local oldest = table.remove(self.ActiveRoots, 1) :: Frame
		if oldest and oldest.Parent then
			oldest:SetAttribute("Dismissed", true)
		end
	end

	local Root = Creator:New("Frame", {
		Preset = "Card",
		Properties = {
			Name = data.Title,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = #self.Holder:GetChildren(),
			Parent = self.Holder,
		},
		Theme = { BackgroundColor3 = "Header" },
		Children = {
			Creator:New("UICorner"),
			Creator:New("UIPadding", {
				Properties = {
					PaddingLeft = UDim.new(0, 12),
					PaddingRight = UDim.new(0, 12),
					PaddingTop = UDim.new(0, 10),
					PaddingBottom = UDim.new(0, 10),
				},
			}),
			Creator:New("UIListLayout", {
				Properties = { Padding = UDim.new(0, 8) },
			}),
		},
	})
	table.insert(self.ActiveRoots, Root)

	-- Icon (if given) sits to the left of Title/Content as a small square
	-- thumbnail; both an asset id and a raw url are accepted, same convention
	-- as Image.luau's AddImage.
	local Header = Creator:New("Frame", {
		Properties = {
			Name = "Header",
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = Root,
		},
	})

	local textOffset = 0
	if data.Icon then
		textOffset = 36
		Creator:New("ImageLabel", {
			Properties = {
				Name = "Icon",
				Size = UDim2.fromOffset(28, 28),
				Image = typeof(data.Icon) == "number" and `rbxassetid://{data.Icon}` or data.Icon,
				Parent = Header,
			},
			Theme = { BackgroundColor3 = "Surface" },
			Children = {
				Creator:New("UICorner"),
			},
		})
	end

	-- Manual close affordance -- without it, a notification with no
	-- ButtonText action could only ever be dismissed by waiting out its timer.
	local CLOSE_BUTTON_WIDTH = 22
	local CloseButton = Creator:New("TextButton", {
		Properties = {
			Name = "Close",
			Size = UDim2.fromOffset(16, 16),
			Position = UDim2.new(1, -16, 0, 0),
			Text = "",
			BackgroundTransparency = 1,
			Parent = Header,
		},
	})
	Icons.X(CloseButton, 10).Position = UDim2.new(0.5, -5, 0.5, -5)

	local TextStack = Creator:New("Frame", {
		Properties = {
			Name = "TextStack",
			Size = UDim2.new(1, -textOffset - CLOSE_BUTTON_WIDTH, 0, 0),
			Position = UDim2.fromOffset(textOffset, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Parent = Header,
		},
		Children = {
			Creator:New("UIListLayout", {
				Properties = { Padding = UDim.new(0, 2) },
			}),
		},
	})

	Creator:New("TextLabel", {
		Properties = {
			Name = "Title",
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 18),
			Text = data.Title,
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = TextStack,
		},
		Theme = { TextColor3 = "Text" },
	})

	Creator:New("TextLabel", {
		Properties = {
			Name = "Content",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Text = data.Content,
			TextWrapped = true,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = TextStack,
		},
		Theme = { TextColor3 = "SubText" },
	})

	if data.ButtonText then
		local ActionButton = Creator:New("TextButton", {
			Properties = {
				Name = "Action",
				LayoutOrder = 1,
				Size = UDim2.new(1, 0, 0, 26),
				Text = data.ButtonText,
				TextSize = 12,
				Font = Enum.Font.GothamMedium,
				Parent = Root,
			},
			Theme = { BackgroundColor3 = "Surface", TextColor3 = "Text" },
			Children = {
				Creator:New("UICorner"),
			},
		})

		Creator:Connect(ActionButton, ActionButton.MouseButton1Click, function()
			if data.Callback then
				data.Callback()
			end
			Root:SetAttribute("Dismissed", true)
		end)
	end

	Creator:Connect(CloseButton, CloseButton.MouseButton1Click, function()
		Root:SetAttribute("Dismissed", true)
	end)

	Creator:ReTheme(Mochi.CurrentTheme)

	local Notif = { Instance = Root }

	Root.BackgroundTransparency = 1
	TweenService:Create(Root, TweenInfo.new(0.25), { BackgroundTransparency = 0 }):Play()

	local duration = data.Duration or math.clamp((#data.Title * 0.1) + 2.5, 3, 10)

	task.delay(duration, function()
		if Root:GetAttribute("Dismissed") then
			return
		end
		Root:SetAttribute("Dismissed", true)
	end)

	Root:GetAttributeChangedSignal("Dismissed"):Connect(function()
		if not Root:GetAttribute("Dismissed") then
			return
		end
		local index = table.find(self.ActiveRoots, Root)
		if index then
			table.remove(self.ActiveRoots, index)
		end
		fadeOutAndDestroy(Root, 0.15)
	end)

	return Notif
end

return Notification
