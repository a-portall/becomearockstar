-- Location: StarterPlayer > StarterPlayerScripts > BeatLane (ModuleScript)
-- The beat cue on the left: below the song title, above the drum pads.
-- Markers fall down a glass lane into a ring; the ring flashes gold exactly on each beat.
-- Easy/Normal: one white marker per beat (any pad counts). Hard/Expert: pass `notes` and each
-- marker takes its drum's colour and label, so you can see which drum to hit.
-- Lives in its own ScreenGui ("BeatLane") so cutscene cut-ins can leave it on screen.

local TweenService = game:GetService("TweenService")

local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("GameConfig"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local create = UIKit.create
local Colors = GameConfig.Colors

local BeatLane = {}
BeatLane.__index = BeatLane

local LOOK_AHEAD_BEATS = 3 -- markers appear this many beats before they land
local HIT_LINE = 0.86 -- ring centre, as a share of the lane height
local POOL_SIZE = 16
local MARKER_SIZE = 0.62 -- share of lane width
local FLASH_SECONDS = 0.18

local padColors, padLetters = {}, {}
for _, pad in ipairs(GameConfig.Pads) do
	padColors[pad.id] = pad.color
	padLetters[pad.id] = pad.keyLabel == "SPACE" and "␣" or pad.keyLabel
end

function BeatLane.new(playerGui: PlayerGui)
	local self = setmetatable({ markers = {}, lastBeat = nil }, BeatLane)
	self.gui = create("ScreenGui", {
		Name = "BeatLane",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		Enabled = false,
		DisplayOrder = 21, -- above the cutscene bars
		Parent = playerGui,
	})
	-- glass lane, left edge, between the song card (ends ~14%) and the pads (start ~75%)
	self.lane = create("Frame", {
		Name = "Lane",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromScale(0.02, 0.17),
		Size = UDim2.fromScale(0.065, 0.5),
		BackgroundColor3 = Colors.Blue,
		BackgroundTransparency = 0.55,
		ClipsDescendants = false,
		Parent = self.gui,
	}, {
		UIKit.corner(0.35),
		UIKit.border(UIKit.INK, 3),
		create("UISizeConstraint", { MinSize = Vector2.new(46, 200), MaxSize = Vector2.new(84, 520) }),
	})
	create("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new(0.6, 0.1),
		Parent = self.lane,
	})
	-- the ring markers land in
	self.ring = create("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, HIT_LINE),
		Size = UDim2.fromScale(1.25, 1.25),
		SizeConstraint = Enum.SizeConstraint.RelativeXX,
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = self.lane,
	}, {
		UIKit.corner(1),
		create("UIStroke", { Color = Colors.Gold, Thickness = 5 }),
	})
	self.ringStroke = self.ring:FindFirstChildOfClass("UIStroke")
	self.ringFill = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colors.Gold,
		BackgroundTransparency = 1,
		ZIndex = 2,
		Parent = self.ring,
	}, { UIKit.corner(1) })
	UIKit.label({
		Text = "BEAT",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 1.02),
		Size = UDim2.fromScale(1.4, 0.06),
		Parent = self.lane,
	})
	for index = 1, POOL_SIZE do
		local marker = create("Frame", {
			Name = "Marker" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(MARKER_SIZE, MARKER_SIZE),
			SizeConstraint = Enum.SizeConstraint.RelativeXX,
			BackgroundColor3 = Colors.White,
			Visible = false,
			ZIndex = 4,
			Parent = self.lane,
		}, { UIKit.corner(1), UIKit.border(UIKit.INK, 2.5) })
		local letter = UIKit.label({ Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = marker })
		table.insert(self.markers, { frame = marker, letter = letter })
	end
	return self
end

function BeatLane:setVisible(isVisible: boolean)
	self.gui.Enabled = isVisible
	if not isVisible then
		self.lastBeat = nil
	end
end

function BeatLane:_flash()
	self.ringFill.BackgroundTransparency = 0.2
	self.ringStroke.Thickness = 8
	TweenService:Create(self.ringFill, TweenInfo.new(FLASH_SECONDS * 2), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(self.ringStroke, TweenInfo.new(FLASH_SECONDS), { Thickness = 5 }):Play()
	UIKit.pop(self.ring, 1.25)
end

-- beat = current position in beats (0 = first scored beat; negative during the count-in).
-- notes = optional { { beat = number, pad = "Kick" } } for Hard/Expert; nil = a marker on every beat.
-- showMarkers = false for free jam (ring pulse only).
function BeatLane:update(beat: number, notes, showMarkers: boolean?)
	local whole = math.floor(beat)
	if whole ~= self.lastBeat then
		if self.lastBeat ~= nil then
			self:_flash()
		end
		self.lastBeat = whole
	end
	local used = 0
	if showMarkers ~= false then
		local function place(targetBeat: number, padId: string?)
			used += 1
			local marker = self.markers[used]
			if not marker then
				return
			end
			local ahead = targetBeat - beat -- beats until it lands
			marker.frame.Visible = true
			marker.frame.Position = UDim2.fromScale(0.5, HIT_LINE - HIT_LINE * ahead / LOOK_AHEAD_BEATS)
			marker.frame.BackgroundColor3 = padId and padColors[padId] or Colors.White
			marker.letter.Text = padId and padLetters[padId] or ""
		end
		if notes then
			for _, note in ipairs(notes) do
				if note.beat > beat - 0.25 and note.beat <= beat + LOOK_AHEAD_BEATS then
					place(note.beat, note.pad)
				end
			end
		else
			for target = math.max(0, math.ceil(beat - 0.25)), math.floor(beat + LOOK_AHEAD_BEATS) do
				place(target, nil)
			end
		end
	end
	for index = used + 1, POOL_SIZE do
		self.markers[index].frame.Visible = false
	end
end

return BeatLane
