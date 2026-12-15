-- Location: ServerScriptService > MissionService (ModuleScript)
-- Applies the daily missions (ReplicatedStorage.Missions) to player saves: deals today's set,
-- counts songs/duel wins toward them, and pays out claims. GameServer calls into it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local Missions = require(ReplicatedStorage:WaitForChild("Missions"))

local MissionService = {}

local deps = nil -- { DataManager, syncPlayer, isRateLimited }

local function today(): number
	return Missions.dayIndex(os.time())
end

-- Updates the save's missions with transform(state) -> state, after dealing today's set.
local function updateMissions(player: Player, transform)
	local after = deps.DataManager.update(player, function(current)
		local state = Missions.refresh(current.missions, today())
		current.missions = transform and transform(state) or state
		return current
	end)
	if after then
		deps.syncPlayer(player, after)
	end
	return after
end

function MissionService.featuredSongId(): string?
	return Missions.featuredSongId(today(), GameConfig.Songs)
end

-- Call after a verified run. run = { songId, accuracy, maxCombo, perfect, venueId }
function MissionService.recordSong(player: Player, run)
	local record = table.clone(run)
	record.featuredSongId = MissionService.featuredSongId()
	updateMissions(player, function(state)
		return Missions.recordSong(state, record)
	end)
end

function MissionService.recordDuelWin(player: Player)
	updateMissions(player, Missions.recordDuelWin)
end

-- Deals today's missions when the player joins (or when the day rolled over while away).
function MissionService.refresh(player: Player)
	updateMissions(player, nil)
end

local function claim(player: Player, which)
	if deps.isRateLimited(player, "ClaimMission") then
		return { ok = false, message = "Slow down!" }
	end
	if which ~= "bonus" and not (type(which) == "number" and which == math.floor(which) and which >= 1 and which <= Missions.PER_DAY) then
		return { ok = false, message = "That mission doesn't exist." }
	end
	local result = { ok = false, message = "Couldn't claim that." }
	local after = deps.DataManager.update(player, function(current)
		local state = Missions.refresh(current.missions, today())
		local ok, notesOrMessage, newState = Missions.claim(state, which)
		current.missions = newState
		if ok then
			current.notes += notesOrMessage
			result = { ok = true, notes = notesOrMessage }
		else
			result = { ok = false, message = notesOrMessage }
		end
		return current
	end)
	if after then
		deps.syncPlayer(player, after)
	end
	return result
end

-- remotes = { ClaimMission = RemoteFunction }
function MissionService.init(dependencies, remotes)
	deps = dependencies
	remotes.ClaimMission.OnServerInvoke = claim
end

return MissionService
