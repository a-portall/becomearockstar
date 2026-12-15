-- Location: ReplicatedStorage > SongData (ModuleScript)
-- Difficulty tiers + generated drum charts. Charts come from the song's BPM and a genre groove,
-- so every song gets an on-tempo chart without hand-charting. Pure Luau (testable).
--
-- Easy   : any pad on each quarter beat.
-- Normal : any pad on beats; off-beat eighths also count (extra hits = extra points).
-- Hard   : a quarter-note pattern with coloured drums; the right drum scores fully, a wrong one = OK.
-- Expert : the full eighth-note groove + fills every 8 bars; the right drum scores fully.

local SongData = {}

SongData.Difficulties = {
	{ id = "easy", label = "EASY", color = { 80, 255, 140 }, perfect = 0.085, good = 0.155, ok = 0.24, reward = 1.0, subdivision = 1 },
	{ id = "normal", label = "NORMAL", color = { 0, 200, 255 }, perfect = 0.085, good = 0.155, ok = 0.24, reward = 1.25, subdivision = 2 },
	{ id = "hard", label = "HARD", color = { 255, 140, 0 }, perfect = 0.07, good = 0.13, ok = 0.2, reward = 1.6, chart = "quarters", unlockLevel = 3 },
	{ id = "expert", label = "EXPERT", color = { 255, 70, 70 }, perfect = 0.06, good = 0.11, ok = 0.17, reward = 2.0, chart = "eighths", unlockLevel = 8 },
}
SongData.DEFAULT_DIFFICULTY = "normal"

local PAD_FOR = { K = "Kick", S = "Snare", H = "HiHat", T = "Tom", C = "Crash" }

-- 8 eighth-note steps per 4/4 bar. Hard plays the odd steps (the quarters), Expert plays them all.
SongData.Grooves = {
	Rock = { "K", "H", "S", "H", "K", "K", "S", "H" },
	["Pop-Punk"] = { "K", "H", "S", "H", "K", "H", "S", "S" },
	["Hip-Hop"] = { "K", "H", "H", "H", "S", "H", "K", "H" }, -- half-time snare on 3
	Funk = { "K", "H", "S", "K", "H", "K", "S", "H" },
	Synth = { "K", "H", "S", "H", "K", "H", "S", "H" }, -- four-on-the-floor feel
	Anime = { "K", "H", "S", "K", "K", "H", "S", "H" },
}
SongData.FILL = { "S", "S", "T", "T", "S", "T", "T", "T" } -- Expert: last bar of every 8
SongData.STEPS_PER_BAR = 8
SongData.FILL_EVERY_BARS = 8

function SongData.getDifficulty(difficultyId: string?)
	for _, difficulty in ipairs(SongData.Difficulties) do
		if difficulty.id == difficultyId then
			return difficulty
		end
	end
	return nil
end

-- Judge timing table for BeatJudge (same shape as GameConfig.Timing).
function SongData.timingFor(difficulty, baseTiming)
	local timing = table.clone(baseTiming)
	timing.PERFECT_WINDOW = difficulty.perfect
	timing.GOOD_WINDOW = difficulty.good
	timing.OK_WINDOW = difficulty.ok
	return timing
end

-- Notes for a chart difficulty: { { beat = number, pad = "Kick" }, ... }, beat 0 = first scored beat.
-- beats = how many beats the clip lasts. Returns nil for Easy/Normal (drum freely).
function SongData.buildChart(genre: string, beats: number, difficulty)
	if not difficulty.chart then
		return nil
	end
	local groove = SongData.Grooves[genre] or SongData.Grooves.Rock
	local stepBeats = 4 / SongData.STEPS_PER_BAR -- 0.5 beats per step
	local isExpert = difficulty.chart == "eighths"
	local notes = {}
	local totalSteps = math.floor(beats / stepBeats)
	for step = 0, totalSteps - 1 do
		local bar = step // SongData.STEPS_PER_BAR
		local inBar = step % SongData.STEPS_PER_BAR + 1
		local isQuarter = inBar % 2 == 1
		if isExpert or isQuarter then
			local isFillBar = isExpert and bar % SongData.FILL_EVERY_BARS == SongData.FILL_EVERY_BARS - 1
			local letter = isFillBar and SongData.FILL[inBar] or groove[inBar]
			if inBar == 1 and bar % SongData.FILL_EVERY_BARS == 0 then
				letter = "C" -- crash on the downbeat of every 8-bar phrase
			end
			table.insert(notes, { beat = step * stepBeats, pad = PAD_FOR[letter] })
		end
	end
	return notes
end

-- Most hits a clean run could score per beat (the server's anti-cheat bound).
function SongData.hitsPerBeat(difficulty): number
	if difficulty.chart == "eighths" or difficulty.subdivision == 2 then
		return 2
	end
	return 1
end

return SongData
