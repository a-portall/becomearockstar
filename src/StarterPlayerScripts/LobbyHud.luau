-- Location: StarterPlayer > StarterPlayerScripts > LobbyHud (ModuleScript)
-- Lobby overlay: square icon buttons down the left (PLAY / SHOP / STYLE / LEADERS)
-- and level + Notes pills along the top.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local create = UIKit.create

local BUTTONS = {
	{ id = "play", icon = "🥁", caption = "PLAY", color = Color3.fromRGB(255, 176, 0) },
	{ id = "shop", icon = "🛒", caption = "SHOP", color = Color3.fromRGB(30, 140, 255) },
	{ id = "customize", icon = "🎨", caption = "STYLE", color = Color3.fromRGB(150, 70, 255) },
	{ id = "leaderboard", icon = "🏆", caption = "LEADERS", color = Color3.fromRGB(30, 200, 100) },
	{ id = "missions", icon = "📋", caption = "MISSIONS", color = Color3.fromRGB(255, 90, 160) },
	{ id = "duel", icon = "⚔️", caption = "DUEL", color = Color3.fromRGB(240, 50, 60) },
}
local LEVEL_COLOR = Color3.fromRGB(150, 70, 255)
local NOTES_COLOR = Color3.fromRGB(255, 176, 0)
local XP_FILL = Color3.fromRGB(80, 220, 255)
local HINT_COLOR = Color3.fromRGB(255, 120, 30)
local PILLS_WIDTH, PILLS_HEIGHT = 330, 34

local LobbyHud = {}
LobbyHud.__index = LobbyHud

-- onButton(id) is called with "play" | "shop" | "customize" | "leaderboard".
function LobbyHud.new(playerGui: PlayerGui, onButton)
	local self = setmetatable({ buttons = {} }, LobbyHud)
	self.gui = create("ScreenGui", {
		Name = "LobbyHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	self:_buildButtons(onButton)
	self:_buildPills()
	self.hint = UIKit.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.12),
		Size = UDim2.fromScale(0.6, 0.06),
		TextColor3 = HINT_COLOR,
		Visible = false,
		Parent = self.gui,
	})
	return self
end

function LobbyHud:_buildButtons(onButton)
	local column = create("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.52, 0),
		Size = UDim2.fromScale(0.1, 0.86),
		Parent = self.gui,
	}, {
		create("UIListLayout", { Padding = UDim.new(0.02, 0), SortOrder = Enum.SortOrder.LayoutOrder }),
		create("UISizeConstraint", { MaxSize = Vector2.new(96, 660) }),
	})
	for order, info in ipairs(BUTTONS) do
		local button = UIKit.iconButton({ LayoutOrder = order, Size = UDim2.fromScale(1, 0.15), Parent = column }, info.color, info.icon, info.caption)
		create("UIAspectRatioConstraint", { AspectRatio = 1, Parent = button })
		button.Activated:Connect(function()
			onButton(info.id)
		end)
		self.buttons[info.id] = button
	end
end

-- Level + Notes live centred in Roblox's top bar row in the lobby AND at venues,
-- so the lower screen stays clear for drumming. Own ScreenGui: not hidden with the lobby buttons.
function LobbyHud:_buildPills()
	self.topGui = create("ScreenGui", {
		Name = "TopBar",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 5,
		Parent = self.gui.Parent,
	})
	local row = create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(PILLS_WIDTH, PILLS_HEIGHT),
		Parent = self.topGui,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0.03, 0),
		}),
	})
	UIKit.centerInTopbar(row) -- day/night toggle stays top-left beside chat; level + notes in the middle
	local level = create("Frame", { BackgroundColor3 = LEVEL_COLOR, Size = UDim2.fromScale(0.56, 1), LayoutOrder = 1, Parent = row }, {
		UIKit.corner(0.5),
		UIKit.gradient(),
		UIKit.border(UIKit.INK, 3),
	})
	self.levelLabel = UIKit.label({ Text = "LV 1", Position = UDim2.fromScale(0.05, 0.1), Size = UDim2.fromScale(0.3, 0.8), Parent = level })
	local barBack = create("Frame", {
		BackgroundColor3 = UIKit.darken(LEVEL_COLOR, 0.4),
		Position = UDim2.fromScale(0.38, 0.28),
		Size = UDim2.fromScale(0.56, 0.44),
		Parent = level,
	}, { UIKit.corner(1), UIKit.border(UIKit.INK, 2) })
	self.xpFill = create("Frame", { BackgroundColor3 = XP_FILL, Size = UDim2.fromScale(0, 1), Parent = barBack }, { UIKit.corner(1), UIKit.gradient() })
	self.xpLabel = UIKit.label({ Text = "", Position = UDim2.fromScale(0, 0.05), Size = UDim2.fromScale(1, 0.9), Parent = barBack })

	local notes = create("Frame", { BackgroundColor3 = NOTES_COLOR, Size = UDim2.fromScale(0.4, 1), LayoutOrder = 2, Parent = row }, {
		UIKit.corner(0.5),
		UIKit.gradient(),
		UIKit.border(UIKit.INK, 3),
	})
	self.notesLabel = UIKit.label({ Text = "🎵 0", Position = UDim2.fromScale(0.08, 0.1), Size = UDim2.fromScale(0.84, 0.8), Parent = notes })
	self.notesPill = notes
end

function LobbyHud:render(data)
	local needed = GameConfig.xpToNextLevel(data.level)
	self.levelLabel.Text = "LV " .. data.level
	self.xpLabel.Text = string.format("%s / %s", UIKit.formatNumber(data.xp), UIKit.formatNumber(needed))
	TweenService:Create(self.xpFill, TweenInfo.new(0.4), { Size = UDim2.fromScale(math.clamp(data.xp / needed, 0, 1), 1) }):Play()
	local notesText = "🎵 " .. UIKit.formatNumber(data.notes)
	if self.notesLabel.Text ~= notesText then
		self.notesLabel.Text = notesText
		UIKit.pop(self.notesPill, 1.15)
	end
end

function LobbyHud:showHint(text: string?)
	self.hint.Visible = text ~= nil
	self.hint.Text = text or ""
end

function LobbyHud:setVisible(isVisible: boolean)
	self.gui.Enabled = isVisible
end

-- Bounce the PLAY button to draw new players toward it.
function LobbyHud:nudgePlay()
	UIKit.pop(self.buttons.play, 1.25)
end

return LobbyHud
