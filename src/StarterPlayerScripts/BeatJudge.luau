-- Location: StarterPlayer > StarterPlayerScripts > BeatJudge (ModuleScript)
-- Pure timing logic. Two modes:
--   grid  (Easy/Normal, "drum freely"): every hit is graded against the nearest grid slot
--          (quarters, or eighths when subdivision = 2). Each slot scores once, so spamming doesn't farm.
--   chart (Hard/Expert): hits are graded against the nearest unplayed chart note; hitting the
--          wrong drum on time still counts, but only as OK.

local BeatJudge = {}
BeatJudge.__index = BeatJudge

-- options = { subdivision = number?, notes = { { beat, pad } }? }
function BeatJudge.new(bpm: number, offset: number?, timing, options)
	assert(type(bpm) == "number" and bpm > 0, "BeatJudge.new: bpm must be a positive number")
	assert(type(timing) == "table", "BeatJudge.new: timing table is required")
	options = options or {}
	return setmetatable({
		beatLength = 60 / bpm,
		offset = offset or 0,
		timing = timing,
		subdivision = options.subdivision or 1,
		notes = options.notes,
		claimed = {},
		lastClaimedBeat = nil,
		cursor = 1, -- chart mode: first note that might still be playable
	}, BeatJudge)
end

function BeatJudge:getBeatPosition(songTime: number): number
	return (songTime - self.offset) / self.beatLength
end

function BeatJudge:getCurrentBeat(songTime: number): number
	return math.floor(self:getBeatPosition(songTime))
end

-- Grid mode: nearest slot index (in 1/subdivision beats) and how many seconds away the hit was.
function BeatJudge:nearestBeat(songTime: number): (number, number)
	local slots = self:getBeatPosition(songTime) * self.subdivision
	local index = math.floor(slots + 0.5)
	return index, math.abs(slots - index) * self.beatLength / self.subdivision
end

function BeatJudge:gradeForDistance(distance: number): string
	local timing = self.timing
	if distance <= timing.PERFECT_WINDOW then
		return "PERFECT"
	elseif distance <= timing.GOOD_WINDOW then
		return "GOOD"
	elseif distance <= timing.OK_WINDOW then
		return "OK"
	end
	return "MISS"
end

function BeatJudge:_judgeGrid(songTime: number): (string?, boolean)
	local index, distance = self:nearestBeat(songTime)
	if index < 0 or self.claimed[index] then
		return nil, false
	end
	local grade = self:gradeForDistance(distance)
	local isOffbeat = index % self.subdivision ~= 0
	if grade ~= "MISS" then
		self.claimed[index] = true
		self.lastClaimedBeat = index / self.subdivision
	elseif isOffbeat then
		return nil, false -- a stray hit between beats on Normal isn't a miss, it just doesn't score
	end
	return grade, isOffbeat
end

function BeatJudge:_judgeChart(songTime: number, padId: string?): (string?, boolean)
	local notes = self.notes
	local position = self:getBeatPosition(songTime)
	local okBeats = self.timing.OK_WINDOW / self.beatLength
	-- skip notes that can no longer be hit
	while notes[self.cursor] and notes[self.cursor].beat < position - okBeats do
		self.cursor += 1
	end
	local bestIndex, bestDistance = nil, math.huge
	local index = self.cursor
	while notes[index] and notes[index].beat <= position + okBeats do
		local distance = math.abs(notes[index].beat - position) * self.beatLength
		if not self.claimed[index] and distance < bestDistance then
			bestIndex, bestDistance = index, distance
		end
		index += 1
	end
	if not bestIndex then
		if position < (notes[1] and notes[1].beat or 0) - okBeats then
			return nil, false -- before the chart starts
		end
		return "MISS", false
	end
	self.claimed[bestIndex] = true
	self.lastClaimedBeat = notes[bestIndex].beat
	local grade = self:gradeForDistance(bestDistance)
	if padId and notes[bestIndex].pad ~= padId then
		grade = "OK" -- on time, wrong drum
	end
	return grade, false
end

-- Returns ("PERFECT" | "GOOD" | "OK" | "MISS" | nil, isOffbeat). nil = the hit doesn't count
-- (before the first beat, or that slot was already scored).
function BeatJudge:judge(songTime: number, padId: string?): (string?, boolean)
	if self.notes then
		return self:_judgeChart(songTime, padId)
	end
	return self:_judgeGrid(songTime)
end

-- True when the player has stopped drumming for too many beats.
function BeatJudge:isGrooveLost(songTime: number): boolean
	if self.lastClaimedBeat == nil then
		return false
	end
	return math.floor(self:getBeatPosition(songTime) - self.lastClaimedBeat) > self.timing.GROOVE_LOST_BEATS
end

return BeatJudge
