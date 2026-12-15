-- Location: ServerScriptService > DuelService (ModuleScript)
-- 1v1 duels inside this server: challenge a player, quick-match with whoever else is queued,
-- or take on the RIVAL bot. Both players play the same song on Normal from a synced start
-- (server time); live accuracy/combo bars are relayed; the server decides the winner from the
-- verified runs (DuelRules.winner) and pays the winner +50% Notes.
-- Cross-server matchmaking (MemoryStore queue + reserved servers) is a later step.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local DuelRules = require(ReplicatedStorage:WaitForChild("DuelRules"))

local DuelService = {}

local INVITE_SECONDS = 20
local RESULT_GRACE_SECONDS = 25 -- after the song should have ended, a missing result = forfeit
local PROGRESS_INTERVAL = 1
local MAX_PROGRESS_SCORE = 10000000

local deps = nil -- { DataManager, syncPlayer, isRateLimited, MissionService, remotes }
local invites = {} -- [target Player] = { from = Player, expires = number }
local queue = {} -- players waiting for a quick match
local duels = {} -- [Player] = duel

local function send(player: Player, payload)
	if player and player.Parent then
		deps.remotes.DuelEvent:FireClient(player, payload)
	end
end

local function opponentOf(duel, player: Player)
	return duel.a == player and duel.b or duel.a
end

local function nameOf(side): string
	return typeof(side) == "Instance" and side.DisplayName or DuelRules.BOT_NAME
end

local function removeFromQueue(player: Player)
	local index = table.find(queue, player)
	if index then
		table.remove(queue, index)
	end
end

local function isFree(player: Player): boolean
	return player.Parent ~= nil and not duels[player] and deps.DataManager.get(player) ~= nil
end

local function pay(player: Player, notes: number)
	local week = GameConfig.weekKey(os.time())
	local after = deps.DataManager.update(player, function(current)
		current.notes += notes
		current.duelWins += 1
		local weekly = current.weeklyDuelWins
		current.weeklyDuelWins = { week = week, wins = (weekly.week == week and weekly.wins or 0) + 1 }
		return current
	end)
	if after then
		deps.syncPlayer(player, after)
	end
	deps.MissionService.recordDuelWin(player)
end

local function finish(duel)
	if duel.done then
		return
	end
	duel.done = true
	local runA = duel.results[duel.a] or { accuracy = 0, maxCombo = 0, score = 0, notes = 0 }
	local runB = duel.isBot and duel.botRun or (duel.results[duel.b] or { accuracy = 0, maxCombo = 0, score = 0, notes = 0 })
	local verdict = DuelRules.winner(runA, runB)
	for _, side in ipairs({ duel.a, duel.b }) do
		if typeof(side) == "Instance" then
			local isA = side == duel.a
			local mine, theirs = isA and runA or runB, isA and runB or runA
			local outcome = verdict == "draw" and "draw" or ((verdict == "a") == isA and "win" or "lose")
			local bonus = outcome == "win" and math.floor((mine.notes or 0) * DuelRules.WIN_NOTES_SHARE) or 0
			if outcome == "win" then
				pay(side, bonus)
			end
			send(side, { type = "result", outcome = outcome, bonus = bonus, you = mine, them = theirs, opponent = nameOf(opponentOf(duel, side)) })
			duels[side] = nil
		end
	end
end

local function startDuel(a: Player, b)
	local dataA = deps.DataManager.get(a)
	local levelB = typeof(b) == "Instance" and (deps.DataManager.get(b) or { level = 1 }).level or dataA.level
	local songs = DuelRules.sharedSongs(GameConfig.Songs, dataA.level, levelB)
	local song = songs[math.random(1, #songs)]
	local startAt = workspace:GetServerTimeNow() + DuelRules.LEAD_SECONDS
	local duel = {
		a = a,
		b = b,
		isBot = typeof(b) ~= "Instance",
		songId = song.id,
		difficultyId = DuelRules.DIFFICULTY,
		startAt = startAt,
		endsAt = startAt + song.duration + 8,
		results = {},
		done = false,
	}
	if duel.isBot then
		duel.botRun = DuelRules.botRun(dataA.level, math.floor(song.duration * song.bpm / 60), math.random(), math.random())
	end
	for _, side in ipairs({ a, b }) do
		if typeof(side) == "Instance" then
			duels[side] = duel
			removeFromQueue(side)
			invites[side] = nil
			send(side, { type = "start", songId = song.id, difficultyId = duel.difficultyId, startAt = startAt, opponent = nameOf(opponentOf(duel, side)) })
		end
	end
	-- live bot bars + forfeit timer
	task.spawn(function()
		while not duel.done and workspace:GetServerTimeNow() < duel.endsAt + RESULT_GRACE_SECONDS do
			if duel.isBot then
				local alpha = (workspace:GetServerTimeNow() - startAt) / song.duration
				if alpha > 0 then
					local progress = DuelRules.botProgress(duel.botRun, alpha)
					progress.type = "progress"
					send(a, progress)
				end
			end
			task.wait(PROGRESS_INTERVAL)
		end
		finish(duel)
	end)
end

local function request(player: Player, action, argument)
	if deps.isRateLimited(player, "Duel") then
		return { ok = false, message = "Slow down!" }
	end
	if type(action) ~= "string" then
		return { ok = false, message = "Huh?" }
	end
	if action == "list" then
		return { ok = true, players = DuelService.challengeable(player) }
	end
	if action == "cancel" then
		removeFromQueue(player)
		return { ok = true }
	end
	if duels[player] then
		return { ok = false, message = "You're already in a duel!" }
	end
	if action == "bot" then
		startDuel(player, "bot")
		return { ok = true }
	elseif action == "quick" then
		for _, other in ipairs(queue) do
			if other ~= player and isFree(other) then
				startDuel(other, player)
				return { ok = true }
			end
		end
		if not table.find(queue, player) then
			table.insert(queue, player)
		end
		return { ok = true, queued = true }
	elseif action == "challenge" then
		local target = type(argument) == "number" and Players:GetPlayerByUserId(argument)
		if not target or target == player or not isFree(target) then
			return { ok = false, message = "They can't duel right now." }
		end
		invites[target] = { from = player, expires = os.clock() + INVITE_SECONDS }
		send(target, { type = "invite", from = player.DisplayName, fromUserId = player.UserId })
		return { ok = true, sent = true }
	elseif action == "respond" then
		local invite = invites[player]
		invites[player] = nil
		if not invite or invite.expires < os.clock() or not isFree(invite.from) then
			return { ok = false, message = "That challenge expired." }
		end
		if argument == true then
			startDuel(invite.from, player)
		else
			send(invite.from, { type = "declined", by = player.DisplayName })
		end
		return { ok = true }
	end
	return { ok = false, message = "Huh?" }
end

-- Live bars: relay a player's progress to their opponent (numbers only, clamped).
local function onProgress(player: Player, progress)
	local duel = duels[player]
	if not duel or duel.isBot or type(progress) ~= "table" then
		return
	end
	local score, combo, accuracy = tonumber(progress.score), tonumber(progress.combo), tonumber(progress.accuracy)
	if not score or not combo or not accuracy then
		return
	end
	send(opponentOf(duel, player), {
		type = "progress",
		score = math.clamp(math.floor(score), 0, MAX_PROGRESS_SCORE),
		combo = math.clamp(math.floor(combo), 0, 10000),
		accuracy = math.clamp(accuracy, 0, 1),
	})
end

-- GameServer calls this with every verified run. run = { songId, accuracy, maxCombo, score, notes }
function DuelService.recordRun(player: Player, run)
	local duel = duels[player]
	if not duel or duel.done or run.songId ~= duel.songId then
		return
	end
	duel.results[player] = run
	local other = opponentOf(duel, player)
	if duel.isBot or duel.results[other] or not (typeof(other) == "Instance" and other.Parent) then
		finish(duel)
	end
end

function DuelService.isDueling(player: Player): boolean
	return duels[player] ~= nil
end

function DuelService.playerLeft(player: Player)
	removeFromQueue(player)
	invites[player] = nil
	local duel = duels[player]
	duels[player] = nil
	if duel and not duel.done then
		duel.results[player] = nil -- a no-show loses
		local other = opponentOf(duel, player)
		if typeof(other) == "Instance" then
			duel.results[other] = duel.results[other] or { accuracy = 0.01, maxCombo = 0, score = 0, notes = 0 }
		end
		finish(duel)
	end
end

-- remotes = { DuelRequest = RemoteFunction, DuelEvent = RemoteEvent, DuelProgress = RemoteEvent }
function DuelService.init(dependencies)
	deps = dependencies
	deps.remotes.DuelRequest.OnServerInvoke = request
	deps.remotes.DuelProgress.OnServerEvent:Connect(onProgress)
end

-- Who can be challenged right now (for the DUEL window).
function DuelService.challengeable(viewer: Player)
	local list = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= viewer and isFree(other) then
			table.insert(list, { userId = other.UserId, name = other.DisplayName })
		end
	end
	return list
end

return DuelService
