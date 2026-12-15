-- Location: StarterPlayer > StarterPlayerScripts > BeatPulse (ModuleScript)
-- Makes every part tagged "BeatNeon" pulse in time with whatever music is playing.
-- Gold parts flash on beats 1 and 3, blue parts on beats 2 and 4; between beats they dim smoothly.
-- One RenderStepped loop for all parts; a part is only written when its brightness visibly changes.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local BeatPulse = {}
BeatPulse.__index = BeatPulse

local TAG = "BeatNeon"
local DIM = 0.3 -- brightness between beats (share of the full colour)
local ACCENT_BOOST = 1 -- full flash on the part's own accent beat
local OFF_BEAT = 0.6 -- flash on the other beats
local DECAY = 3.2 -- how fast a flash fades (per beat)
local STEP = 0.04 -- skip writes smaller than this

function BeatPulse.new()
	local self = setmetatable({ sound = nil, bpm = 120, offset = 0, parts = {}, last = {} }, BeatPulse)
	local function add(part: Instance)
		if part:IsA("BasePart") then
			self.parts[part] = { color = part.Color, accent = part:GetAttribute("Accent") == "gold" and 0 or 1 }
		end
	end
	for _, part in ipairs(CollectionService:GetTagged(TAG)) do
		add(part)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(part)
		self.parts[part] = nil
		self.last[part] = nil
	end)
	RunService.RenderStepped:Connect(function()
		self:_update()
	end)
	return self
end

-- Follow a Sound at a known tempo. offset = seconds into the audio of the first downbeat.
function BeatPulse:follow(sound: Sound?, bpm: number?, offset: number?)
	self.sound = sound
	self.bpm = bpm or 120
	self.offset = offset or 0
end

function BeatPulse:_brightness(beats: number, accent: number): number
	local beatIndex = math.floor(beats)
	local phase = beats - beatIndex
	local peak = (beatIndex % 2 == accent) and ACCENT_BOOST or OFF_BEAT
	return DIM + (peak - DIM) * math.exp(-DECAY * phase)
end

function BeatPulse:_update()
	local sound = self.sound
	local isPlaying = sound ~= nil and sound.IsPlaying
	local beats = isPlaying and (sound.TimePosition - self.offset) * self.bpm / 60 or 0
	for part, info in pairs(self.parts) do
		local level = isPlaying and self:_brightness(beats, info.accent) or 1
		local previous = self.last[part]
		if previous == nil or math.abs(previous - level) >= STEP then
			self.last[part] = level
			part.Color = Color3.new(info.color.R * level, info.color.G * level, info.color.B * level)
		end
	end
end

return BeatPulse
