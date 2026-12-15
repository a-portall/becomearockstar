-- Location: StarterPlayer > StarterPlayerScripts > DuelUI (ModuleScript)
-- Everything you see for 1v1 duels:
--   • the ⚔️ DUEL window (RIVAL bot, QUICK MATCH, challenge anyone in this server)
--   • the "X challenges you!" pop-up
--   • the live YOU vs THEM bar during the song
--   • the finish: YOU WIN! (gold, confetti) or the giant red DRUMMED stamp (red vignette + slam)

local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local DuelUI = {}
DuelUI.__index = DuelUI

local RED = Color3.fromRGB(240, 50, 60)
local GOLD = Color3.fromRGB(255, 190, 0)
local GREEN = Color3.fromRGB(30, 200, 100)
local BLUE = Color3.fromRGB(30, 140, 255)
local GREY = Color3.fromRGB(120, 120, 150)
local STAMP_ROTATION = -12
local RESULT_SECONDS = 4.5
local OVERLAY_DIM = 0.35

-- callbacks = { onBot, onQuick, onCancelQuick, onChallenge(userId), onRespond(accept) }
function DuelUI.new(playerGui: PlayerGui, callbacks)
	local self = setmetatable({ callbacks = callbacks }, DuelUI)
	self.gui = UIKit.create("ScreenGui", { Name = "Duel", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 25, Parent = playerGui })
	self:_buildWindow()
	self:_buildBar()
	return self
end

function DuelUI:_buildWindow()
	local window = UIKit.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.5, 0.66), Visible = false, Parent = self.gui }, RED, true)
	UIKit.create("UISizeConstraint", { MaxSize = Vector2.new(720, 560), Parent = window })
	UIKit.label({ Text = "⚔️ DUEL", Position = UDim2.fromScale(0.05, 0.02), Size = UDim2.fromScale(0.7, 0.12), TextXAlignment = Enum.TextXAlignment.Left, Parent = window })
	local close = UIKit.button({ Text = "X", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.97, 0.03), Size = UDim2.fromScale(0.1, 0.1), Parent = window }, RED:Lerp(Color3.new(0, 0, 0), 0.25))
	UIKit.create("UIAspectRatioConstraint", { AspectRatio = 1, Parent = close })
	close.Activated:Connect(function()
		self:close()
	end)
	UIKit.label({ Text = "Same song. Same tempo. Best accuracy wins (+50% Notes)!", Position = UDim2.fromScale(0.05, 0.14), Size = UDim2.fromScale(0.9, 0.06), Parent = window })
	local bot = UIKit.button({ Text = "🤖 RIVAL BOT", Position = UDim2.fromScale(0.05, 0.23), Size = UDim2.fromScale(0.43, 0.13), Parent = window }, BLUE)
	bot.Activated:Connect(function()
		self.callbacks.onBot()
	end)
	self.quick = UIKit.button({ Text = "⚡ QUICK MATCH", Position = UDim2.fromScale(0.52, 0.23), Size = UDim2.fromScale(0.43, 0.13), Parent = window }, GOLD)
	self.quick.Activated:Connect(function()
		if self.isQueued then
			self.callbacks.onCancelQuick()
			self:setQueued(false)
		else
			self.callbacks.onQuick()
		end
	end)
	UIKit.label({ Text = "CHALLENGE SOMEONE HERE", Position = UDim2.fromScale(0.05, 0.39), Size = UDim2.fromScale(0.9, 0.06), Parent = window })
	self.list = UIKit.create("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.05, 0.47),
		Size = UDim2.fromScale(0.9, 0.5),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 6,
		Parent = window,
	}, { UIKit.create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	self.window = window
end

function DuelUI:_buildBar()
	local bar = UIKit.panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 132), Size = UDim2.fromOffset(440, 64), Visible = false, Parent = self.gui }, Color3.fromRGB(60, 40, 120))
	self.youText = UIKit.label({ Text = "YOU", Position = UDim2.fromScale(0.03, 0.08), Size = UDim2.fromScale(0.44, 0.5), TextXAlignment = Enum.TextXAlignment.Left, Parent = bar })
	self.themText = UIKit.label({ Text = "THEM", Position = UDim2.fromScale(0.53, 0.08), Size = UDim2.fromScale(0.44, 0.5), TextXAlignment = Enum.TextXAlignment.Right, Parent = bar })
	local track = UIKit.create("Frame", { Position = UDim2.fromScale(0.03, 0.64), Size = UDim2.fromScale(0.94, 0.24), BackgroundColor3 = RED, Parent = bar }, { UIKit.corner(0.5), UIKit.border(UIKit.INK, 2) })
	self.youFill = UIKit.create("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = BLUE, Parent = track }, { UIKit.corner(0.5) })
	self.bar = bar
end

function DuelUI:open(players)
	for _, child in ipairs(self.list:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	if #players == 0 then
		UIKit.label({ Text = "Nobody else here right now - try the RIVAL bot!", Size = UDim2.new(1, 0, 0, 40), Parent = self.list })
	end
	for order, entry in ipairs(players) do
		local row = UIKit.create("Frame", { BackgroundTransparency = 1, LayoutOrder = order, Size = UDim2.new(1, -10, 0, 46), Parent = self.list })
		UIKit.label({ Text = entry.name, Size = UDim2.fromScale(0.62, 1), TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		local challenge = UIKit.button({ Text = "CHALLENGE", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.36, 1), Parent = row }, GREEN)
		challenge.Activated:Connect(function()
			self.callbacks.onChallenge(entry.userId)
			UIKit.setButtonText(challenge, "SENT ✓")
		end)
	end
	self.window.Visible = true
	UIKit.pop(self.window, 0.85)
	UIKit.playSound("open")
end

function DuelUI:close()
	if self.window.Visible then
		UIKit.playSound("close")
	end
	self.window.Visible = false
end

function DuelUI:isOpen(): boolean
	return self.window.Visible
end

function DuelUI:setQueued(isQueued: boolean)
	self.isQueued = isQueued
	UIKit.setButtonText(self.quick, isQueued and "🔎 SEARCHING... (tap to stop)" or "⚡ QUICK MATCH")
end

-- "X challenges you!" with ACCEPT / NO (auto-declines after 15 s).
function DuelUI:showInvite(fromName: string)
	if self.invite then
		self.invite:Destroy()
	end
	local popup = UIKit.panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.14), Size = UDim2.fromOffset(460, 150), Parent = self.gui }, RED, true)
	UIKit.label({ Text = "⚔️ " .. fromName .. " challenges you!", Position = UDim2.fromScale(0.05, 0.06), Size = UDim2.fromScale(0.9, 0.34), Parent = popup })
	local accept = UIKit.button({ Text = "ACCEPT", Position = UDim2.fromScale(0.06, 0.5), Size = UDim2.fromScale(0.42, 0.38), Parent = popup }, GREEN)
	local decline = UIKit.button({ Text = "NO THANKS", Position = UDim2.fromScale(0.52, 0.5), Size = UDim2.fromScale(0.42, 0.38), Parent = popup }, GREY)
	UIKit.pop(popup, 0.8)
	UIKit.playSound("swoosh")
	self.invite = popup
	local function answer(isAccepted: boolean)
		if self.invite ~= popup then
			return
		end
		self.invite = nil
		popup:Destroy()
		self.callbacks.onRespond(isAccepted)
	end
	accept.Activated:Connect(function()
		answer(true)
	end)
	decline.Activated:Connect(function()
		answer(false)
	end)
	task.delay(15, answer, false)
end

function DuelUI:startBar(opponent: string)
	self.opponent = opponent
	self.themScore = 0
	self.themText.Text = opponent
	self.youText.Text = "YOU"
	self.bar.Visible = true
	UIKit.pop(self.bar, 0.8)
end

function DuelUI:hideBar()
	self.bar.Visible = false
end

local function line(name: string, accuracy: number, combo: number): string
	return string.format("%s  %d%%  ×%d", name, math.floor(accuracy * 100 + 0.5), combo)
end

function DuelUI:setYou(accuracy: number, combo: number, score: number)
	self.youText.Text = line("YOU", accuracy, combo)
	self.youScore = score
	self:_balance()
end

function DuelUI:setThem(accuracy: number, combo: number, score: number)
	self.themText.Text = line(self.opponent or "THEM", accuracy, combo)
	self.themScore = score
	self:_balance()
end

-- The blue/red tug-of-war follows the scores.
function DuelUI:_balance()
	local you, them = self.youScore or 0, self.themScore or 0
	local share = (you + them) > 0 and you / (you + them) or 0.5
	TweenService:Create(self.youFill, TweenInfo.new(0.4), { Size = UDim2.fromScale(math.clamp(share, 0.04, 0.96), 1) }):Play()
end

local function confetti(parent: Instance)
	local colors = { GOLD, BLUE, GREEN, RED, Color3.fromRGB(255, 120, 220) }
	for index = 1, 40 do
		local piece = UIKit.create("Frame", {
			Position = UDim2.fromScale(math.random(), -0.05),
			Size = UDim2.fromOffset(math.random(8, 16), math.random(14, 24)),
			Rotation = math.random(0, 360),
			BackgroundColor3 = colors[index % #colors + 1],
			Parent = parent,
		})
		TweenService:Create(piece, TweenInfo.new(math.random(18, 32) / 10, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(piece.Position.X.Scale + (math.random() - 0.5) * 0.3, 1.1),
			Rotation = piece.Rotation + math.random(-360, 360),
		}):Play()
	end
end

-- outcome = "win" | "lose" | "draw". Blocks for a few seconds (or until tapped).
function DuelUI:showResult(result)
	self:hideBar()
	local overlay = UIKit.create("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Parent = self.gui })
	TweenService:Create(overlay, TweenInfo.new(0.25), { BackgroundTransparency = OVERLAY_DIM }):Play()
	local detail = string.format("%s: %d%% ×%d   vs   %s: %d%% ×%d",
		"YOU", math.floor(result.you.accuracy * 100 + 0.5), result.you.maxCombo,
		result.opponent, math.floor(result.them.accuracy * 100 + 0.5), result.them.maxCombo)
	if result.outcome == "lose" then
		-- red vignette, then the stamp slams down
		local vignette = UIKit.create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED, BackgroundTransparency = 1, Parent = overlay }, {
			UIKit.create("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 0.2) }) }),
		})
		TweenService:Create(vignette, TweenInfo.new(0.3), { BackgroundTransparency = 0.1 }):Play()
		local stamp = UIKit.label({ Text = "DRUMMED", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.8, 0.3), Rotation = STAMP_ROTATION, TextColor3 = RED, Parent = overlay })
		UIKit.create("UIStroke", { Color = Color3.fromRGB(90, 0, 10), Thickness = 6, Parent = stamp })
		local scale = UIKit.create("UIScale", { Scale = 3.5, Parent = stamp })
		TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		task.delay(0.18, UIKit.playSound, "slam")
	elseif result.outcome == "win" then
		local title = UIKit.label({ Text = "YOU WIN!", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.7, 0.22), TextColor3 = GOLD, Parent = overlay })
		UIKit.pop(title, 1.6)
		UIKit.label({ Text = string.format("+🎵 %d bonus Notes", result.bonus), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.5, 0.07), Parent = overlay })
		confetti(overlay)
		UIKit.playSound("youWin")
		UIKit.playSound("firework")
	else
		UIKit.pop(UIKit.label({ Text = "DRAW!", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.6, 0.2), Parent = overlay }), 1.4)
	end
	UIKit.label({ Text = detail, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromScale(0.8, 0.06), Parent = overlay })
	local closed = false
	overlay.Activated:Connect(function()
		closed = true
	end)
	local deadline = os.clock() + RESULT_SECONDS
	while not closed and os.clock() < deadline do
		task.wait(0.1)
	end
	overlay:Destroy()
end

return DuelUI
