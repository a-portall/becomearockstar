-- Location: StarterPlayer > StarterPlayerScripts > HudUI (ModuleScript)
-- In-song HUD: song + progress, score, combo, grade popups, banners, and the drum pads.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local Colors = GameConfig.Colors
local create = UIKit.create

local PAD_FLASH_TIME = 0.15
local GRADE_SHOW_TIME = 0.5
local BANNER_SHOW_TIME = 2.2
local MIN_COMBO_SHOWN = 2
local SONG_CARD_COLOR = Color3.fromRGB(40, 120, 255)
local SCORE_CARD_COLOR = Color3.fromRGB(255, 160, 0)

local HudUI = {}
HudUI.__index = HudUI

function HudUI.new(playerGui: PlayerGui, onPadPressed, onQuit)
	local self = setmetatable({ pads = {}, gradeToken = 0, bannerToken = 0 }, HudUI)
	self.gui = create("ScreenGui", {
		Name = "DrumHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = false, -- keep the song title clear of Roblox's top-bar buttons
		Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	self:_buildTopBar(onQuit)
	self:_buildCenter()
	self:_buildPads(onPadPressed)
	return self
end

function HudUI:_buildTopBar(onQuit)
	local songCard = UIKit.panel({
		Position = UDim2.fromScale(0.02, 0.03),
		Size = UDim2.fromScale(0.32, 0.11),
		Parent = self.gui,
	}, SONG_CARD_COLOR, true)
	self.songLabel = UIKit.label({
		Position = UDim2.fromScale(0.06, 0.1),
		Size = UDim2.fromScale(0.7, 0.48),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
		Parent = songCard,
	})
	local barBack = create("Frame", {
		BackgroundColor3 = UIKit.darken(SONG_CARD_COLOR, 0.35),
		Position = UDim2.fromScale(0.06, 0.66),
		Size = UDim2.fromScale(0.88, 0.17),
		ZIndex = 3,
		Parent = songCard,
	}, { UIKit.corner(1), UIKit.border(UIKit.INK, 2) })
	self.progressFill = create("Frame", {
		BackgroundColor3 = Colors.Gold,
		Size = UDim2.fromScale(0, 1),
		ZIndex = 4,
		Parent = barBack,
	}, { UIKit.corner(1), UIKit.gradient() })
	local quitButton = UIKit.button({
		Text = "X",
		Position = UDim2.fromScale(0.8, 0.08),
		Size = UDim2.fromScale(0.15, 0.5),
		ZIndex = 3,
		Parent = songCard,
	}, Colors.Red)
	quitButton.Activated:Connect(onQuit)

	local scoreCard = UIKit.panel({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(0.98, 0.03),
		Size = UDim2.fromScale(0.26, 0.11),
		Parent = self.gui,
	}, SCORE_CARD_COLOR, true)
	self.scoreLabel = UIKit.label({
		Text = "0",
		Position = UDim2.fromScale(0.06, 0.1),
		Size = UDim2.fromScale(0.6, 0.8),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
		Parent = scoreCard,
	})
	local multiplierPill = create("Frame", {
		BackgroundColor3 = Colors.Blue,
		Position = UDim2.fromScale(0.68, 0.18),
		Size = UDim2.fromScale(0.27, 0.64),
		ZIndex = 3,
		Parent = scoreCard,
	}, { UIKit.corner(0.5), UIKit.gradient(), UIKit.border(UIKit.INK, 2.5) })
	self.multiplierLabel = UIKit.label({
		Text = "x1",
		Position = UDim2.fromScale(0.08, 0.1),
		Size = UDim2.fromScale(0.84, 0.8),
		ZIndex = 4,
		Parent = multiplierPill,
	})
	self.multiplierPill = multiplierPill
end

function HudUI:_centerLabel(props)
	local merged = table.clone(props)
	merged.AnchorPoint = Vector2.new(0.5, 0.5)
	merged.Visible = false
	merged.ZIndex = 5
	merged.Parent = self.gui
	return UIKit.label(merged)
end

function HudUI:_buildCenter()
	self.comboLabel = self:_centerLabel({ Position = UDim2.fromScale(0.5, 0.26), Size = UDim2.fromScale(0.3, 0.14), TextColor3 = Colors.Gold })
	self.comboCaption = self:_centerLabel({ Text = "COMBO", Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(0.16, 0.055), TextColor3 = Colors.Gold })
	self.gradeLabel = self:_centerLabel({ Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromScale(0.36, 0.09) })
	self.bannerLabel = self:_centerLabel({ Position = UDim2.fromScale(0.5, 0.17), Size = UDim2.fromScale(0.7, 0.09), TextColor3 = Colors.Purple })
	self.countdownLabel = self:_centerLabel({ Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.35, 0.26), TextColor3 = Colors.Blue })
	self.hintLabel = self:_centerLabel({ Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromScale(0.6, 0.065), TextColor3 = Colors.Blue })
end

function HudUI:_buildPad(pad, order: number, bar: Frame, showKeys: boolean, onPadPressed)
	local button = UIKit.button({
		Name = pad.id,
		Size = UDim2.fromScale(0.19, 1),
		LayoutOrder = order,
		Parent = bar,
	}, pad.color, true)
	local stroke = button:FindFirstChildOfClass("UIStroke")
	button.Label.Text = pad.label
	button.Label.Position = UDim2.fromScale(0.5, showKeys and 0.38 or 0.5)
	button.Label.Size = UDim2.fromScale(0.86, 0.42)
	if showKeys then
		local chip = create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = UIKit.WHITE,
			BackgroundTransparency = 0.55,
			Position = UDim2.fromScale(0.5, 0.64),
			Size = UDim2.fromScale(0.62, 0.24),
			ZIndex = button.ZIndex + 1,
			Parent = button,
		}, { UIKit.corner(0.5), UIKit.border(UIKit.INK, 2) })
		UIKit.label({
			Text = pad.keyLabel,
			Position = UDim2.fromScale(0.08, 0.08),
			Size = UDim2.fromScale(0.84, 0.84),
			ZIndex = button.ZIndex + 2,
			Parent = chip,
		})
	end
	button.InputBegan:Connect(function(input: InputObject)
		local inputType = input.UserInputType
		if inputType == Enum.UserInputType.Touch or inputType == Enum.UserInputType.MouseButton1 then
			onPadPressed(pad.id)
		end
	end)
	self.pads[pad.id] = { button = button, color = pad.color, stroke = stroke }
end

function HudUI:_buildPads(onPadPressed)
	local bar = create("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.97),
		Size = UDim2.fromScale(0.96, 0.22),
		Parent = self.gui,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0.012, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local showKeys = UserInputService.KeyboardEnabled
	for order, pad in ipairs(GameConfig.Pads) do
		self:_buildPad(pad, order, bar, showKeys, onPadPressed)
	end
end

function HudUI:setVisible(isVisible: boolean)
	self.gui.Enabled = isVisible
end

function HudUI:setSong(song)
	self.songLabel.Text = string.format("%s  •  %s", song.name, song.genre)
	self.progressFill.Size = UDim2.fromScale(0, 1)
end

function HudUI:setProgress(alpha: number)
	self.progressFill.Size = UDim2.fromScale(math.clamp(alpha, 0, 1), 1)
end

function HudUI:setScore(score: number, multiplier: number)
	self.scoreLabel.Text = UIKit.formatNumber(score)
	local text = "x" .. tostring(multiplier)
	if self.multiplierLabel.Text ~= text then
		self.multiplierLabel.Text = text
		UIKit.pop(self.multiplierPill)
	end
end

function HudUI:setCombo(combo: number)
	local visible = combo >= MIN_COMBO_SHOWN
	self.comboLabel.Visible = visible
	self.comboCaption.Visible = visible
	self.comboLabel.Text = tostring(combo)
	if visible then
		UIKit.pop(self.comboLabel, combo % 10 == 0 and 1.6 or 1.15)
	end
end

-- color tints the outline (text itself stays white).
function HudUI:showGrade(text: string, color: Color3)
	self.gradeToken += 1
	local token = self.gradeToken
	self.gradeLabel.Text = text
	self.gradeLabel.TextColor3 = color
	self.gradeLabel.Visible = true
	UIKit.pop(self.gradeLabel)
	task.delay(GRADE_SHOW_TIME, function()
		if self.gradeToken == token then
			self.gradeLabel.Visible = false
		end
	end)
end

function HudUI:showBanner(text: string)
	self.bannerToken += 1
	local token = self.bannerToken
	self.bannerLabel.Text = text
	self.bannerLabel.Visible = true
	UIKit.pop(self.bannerLabel, 1.8)
	task.delay(BANNER_SHOW_TIME, function()
		if self.bannerToken == token then
			self.bannerLabel.Visible = false
		end
	end)
end

function HudUI:showCountdown(text: string?)
	self.countdownLabel.Visible = text ~= nil
	if text then
		self.countdownLabel.Text = text
		UIKit.pop(self.countdownLabel, 1.6)
	end
end

function HudUI:showHint(text: string?)
	self.hintLabel.Visible = text ~= nil
	self.hintLabel.Text = text or ""
end

function HudUI:flashPad(padId: string)
	local pad = self.pads[padId]
	if not pad then
		return
	end
	pad.button.BackgroundColor3 = UIKit.WHITE
	TweenService:Create(pad.button, TweenInfo.new(PAD_FLASH_TIME), { BackgroundColor3 = pad.color }):Play()
	UIKit.pop(pad.button, 0.9)
end

-- Pads breathe on every beat so you can feel the tempo even with no music.
function HudUI:pulsePads()
	for _, pad in pairs(self.pads) do
		pad.stroke.Thickness = 6
		TweenService:Create(pad.stroke, TweenInfo.new(0.2), { Thickness = 3 }):Play()
	end
end

return HudUI
