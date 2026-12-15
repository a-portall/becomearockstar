-- Location: ReplicatedStorage > DuelRules (ModuleScript)
-- Pure duel rules: who won, which songs a duel can use, and the Rival bot's run. Testable.

local DuelRules = {}

DuelRules.LEAD_SECONDS = 8 -- time between "duel on!" and the synced count-in, to get to your kit
DuelRules.WIN_NOTES_SHARE = 0.5 -- the winner gets +50% of that song's Notes
DuelRules.DIFFICULTY = "normal"
DuelRules.BOT_NAME = "RIVAL 🤖"

-- run = { accuracy, maxCombo, score }. Tie-break: accuracy, then max combo, then score.
-- Returns "a", "b" or "draw".
function DuelRules.winner(a, b): string
	local keys = { "accuracy", "maxCombo", "score" }
	for _, key in ipairs(keys) do
		local left, right = a[key] or 0, b[key] or 0
		if math.abs(left - right) > 1e-9 then
			return left > right and "a" or "b"
		end
	end
	return "draw"
end

-- Songs both players have unlocked (the duel song is picked from these).
function DuelRules.sharedSongs(songs, levelA: number, levelB: number)
	local level = math.min(levelA, levelB)
	local list = {}
	for _, song in ipairs(songs) do
		if song.unlockLevel <= level then
			table.insert(list, song)
		end
	end
	return list
end

-- The bot's whole run, decided up front from two 0..1 rolls. Gets better with your level so it
-- stays a fair fight. beats = scored beats in the song.
function DuelRules.botRun(level: number, beats: number, skillRoll: number, comboRoll: number)
	local accuracy = math.clamp(0.6 + math.min(level, 30) * 0.008 + (skillRoll - 0.5) * 0.16, 0.5, 0.96)
	local maxCombo = math.max(1, math.floor(beats * accuracy ^ 4 * (0.35 + comboRoll * 0.4)))
	local score = math.floor(beats * accuracy * 300 * (1 + maxCombo / beats))
	return { accuracy = accuracy, maxCombo = maxCombo, score = score }
end

-- Bot progress at a point in the song (0..1), for the live bars.
function DuelRules.botProgress(run, alpha: number)
	local t = math.clamp(alpha, 0, 1)
	return {
		accuracy = run.accuracy,
		combo = math.floor(run.maxCombo * math.min(1, t * 1.6)) % (run.maxCombo + 1),
		score = math.floor(run.score * t),
	}
end

return DuelRules
