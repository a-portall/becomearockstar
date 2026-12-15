-- Location: ReplicatedStorage > Missions (ModuleScript)
-- Daily missions: 3 a day from a pool, new set at 00:00 UTC (same clock as the weekly boards).
-- Pure functions over the save's `missions` table ({ day, list = { { id, progress, claimed } }, bonusClaimed }),
-- always returning new tables. The server is the only one that applies them.

local Missions = {}

Missions.PER_DAY = 3
Missions.BONUS_NOTES = 400 -- for finishing all three

Missions.Pool = {
	{ id = "play3", text = "Play 3 songs", goal = 3, notes = 150 },
	{ id = "accuracy85", text = "Finish a song with 85%+ accuracy", goal = 1, notes = 250 },
	{ id = "combo50", text = "Hit a 50× combo", goal = 1, notes = 300 },
	{ id = "featured", text = "Play today's featured song", goal = 1, notes = 200 },
	{ id = "perfects25", text = "Land 25 PERFECT hits", goal = 25, notes = 200 },
	{ id = "duelWin", text = "Win a duel", goal = 1, notes = 300 },
	{ id = "newVenue", text = "Play a song away from the garage", goal = 1, notes = 200 },
}

function Missions.get(missionId: string)
	for _, mission in ipairs(Missions.Pool) do
		if mission.id == missionId then
			return mission
		end
	end
	return nil
end

function Missions.dayIndex(unixTime: number): number
	return math.floor(unixTime / 86400)
end

-- Same 3 missions for everyone on a given day (seeded by the day number).
function Missions.dailyIds(day: number)
	-- tiny LCG so this stays pure Luau (and testable outside Roblox)
	local seed = (day * 7919 + 13) % 2147483647
	local function nextInteger(low: number, high: number): number
		seed = (seed * 48271) % 2147483647
		return low + seed % (high - low + 1)
	end
	local ids = {}
	for _, mission in ipairs(Missions.Pool) do
		table.insert(ids, mission.id)
	end
	for index = #ids, 2, -1 do
		local swap = nextInteger(1, index)
		ids[index], ids[swap] = ids[swap], ids[index]
	end
	return { table.unpack(ids, 1, Missions.PER_DAY) }
end

-- Today's featured song: rotates daily through the songs everyone can play (unlockLevel 1).
function Missions.featuredSongId(day: number, songs): string?
	local open = {}
	for _, song in ipairs(songs) do
		if song.unlockLevel <= 1 then
			table.insert(open, song.id)
		end
	end
	return open[day % math.max(#open, 1) + 1]
end

-- New day? Deal a fresh set. Otherwise returns the same state.
function Missions.refresh(state, day: number)
	if state and state.day == day then
		return state
	end
	local list = {}
	for _, id in ipairs(Missions.dailyIds(day)) do
		table.insert(list, { id = id, progress = 0, claimed = false })
	end
	return { day = day, list = list, bonusClaimed = false }
end

local function advance(state, amounts)
	local list = {}
	for index, entry in ipairs(state.list) do
		local mission = Missions.get(entry.id)
		local amount = amounts[entry.id] or 0
		local progress = mission and math.min(mission.goal, entry.progress + amount) or entry.progress
		list[index] = { id = entry.id, progress = progress, claimed = entry.claimed }
	end
	return { day = state.day, list = list, bonusClaimed = state.bonusClaimed }
end

-- run = { songId, accuracy (0..1), maxCombo, perfect, venueId, featuredSongId }
function Missions.recordSong(state, run)
	return advance(state, {
		play3 = 1,
		accuracy85 = run.accuracy >= 0.85 and 1 or 0,
		combo50 = run.maxCombo >= 50 and 1 or 0,
		featured = run.songId == run.featuredSongId and 1 or 0,
		perfects25 = run.perfect,
		newVenue = (run.venueId and run.venueId ~= "garage") and 1 or 0,
	})
end

function Missions.recordDuelWin(state)
	return advance(state, { duelWin = 1 })
end

function Missions.isDone(entry): boolean
	local mission = Missions.get(entry.id)
	return mission ~= nil and entry.progress >= mission.goal
end

-- which = a list index (1..3) or "bonus". Returns (ok, notes | message, newState).
function Missions.claim(state, which)
	if which == "bonus" then
		if state.bonusClaimed then
			return false, "Bonus already claimed.", state
		end
		for _, entry in ipairs(state.list) do
			if not entry.claimed then
				return false, "Finish and claim all 3 missions first!", state
			end
		end
		return true, Missions.BONUS_NOTES, { day = state.day, list = state.list, bonusClaimed = true }
	end
	local entry = type(which) == "number" and state.list[which]
	if not entry then
		return false, "That mission doesn't exist.", state
	end
	if entry.claimed then
		return false, "Already claimed!", state
	end
	if not Missions.isDone(entry) then
		return false, "Not finished yet - keep drumming!", state
	end
	local list = table.clone(state.list)
	list[which] = { id = entry.id, progress = entry.progress, claimed = true }
	return true, Missions.get(entry.id).notes, { day = state.day, list = list, bonusClaimed = state.bonusClaimed }
end

return Missions
