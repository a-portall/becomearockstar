-- Location: ServerScriptService > GameServer (Script)
-- Owns remotes, the lobby, per-player garages, song sessions, rewards, the shop and the leaderboard.
-- Players spawn in the lobby and walk around. "Jam Out" (GoToStage) seats them at their own drum kit;
-- GoToLobby sends them back.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local SongData = require(ReplicatedStorage:WaitForChild("SongData"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local GarageBuilder = require(script.Parent:WaitForChild("GarageBuilder"))
local ParkBuilder = require(script.Parent:WaitForChild("ParkBuilder"))
local BarBuilder = require(script.Parent:WaitForChild("BarBuilder"))
local LobbyBuilder = require(script.Parent:WaitForChild("LobbyBuilder"))
local Leaderboard = require(script.Parent:WaitForChild("Leaderboard"))
local Podium = require(script.Parent:WaitForChild("Podium"))
local MissionService = require(script.Parent:WaitForChild("MissionService"))
local DuelService = require(script.Parent:WaitForChild("DuelService"))

local AUTOSAVE_INTERVAL_SECONDS = 180
local SHUTDOWN_SAVE_TIMEOUT_SECONDS = 25
local PLOT_SPACING = 400
local REMOTE_COOLDOWN_SECONDS = 0.4
local HIT_ALLOWANCE = 4 -- extra hits tolerated for lag when validating a run
local COMPLETION_GRACE_SECONDS = 1.5
local MAX_REASONABLE_COUNT = 100000
local RESEAT_DELAY_SECONDS = 0.3
local LOBBY_JUMP_POWER = 50
local PLOTS_Z = 4000 -- garages sit far from the stadium so its scenery never shows up in them

-- Default look; each player can switch day/night on their own screen (DayNight on the client).
Lighting.ClockTime = 14
Lighting.Brightness = 2.5
Lighting.Ambient = Color3.fromRGB(90, 90, 110)
Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 160)

-- Remotes ----------------------------------------------------------------
local remotesFolder = Instance.new("Folder")
remotesFolder.Name = "Remotes"
local function makeRemote(className: string, name: string)
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end
local StartSong = makeRemote("RemoteEvent", "StartSong")
local EndSong = makeRemote("RemoteEvent", "EndSong")
local SongResult = makeRemote("RemoteEvent", "SongResult")
local DataUpdated = makeRemote("RemoteEvent", "DataUpdated")
local GetData = makeRemote("RemoteFunction", "GetData")
local BuyItem = makeRemote("RemoteFunction", "BuyItem")
local EquipItem = makeRemote("RemoteFunction", "EquipItem")
local GoToStage = makeRemote("RemoteFunction", "GoToStage")
local GoToLobby = makeRemote("RemoteFunction", "GoToLobby")
local Explore = makeRemote("RemoteFunction", "Explore") -- stand up from the kit and walk the venue
local GetLeaderboard = makeRemote("RemoteFunction", "GetLeaderboard")
local ClaimWelcomeCrate = makeRemote("RemoteFunction", "ClaimWelcomeCrate")
local OpenCrate = makeRemote("RemoteFunction", "OpenCrate")
local SetVenue = makeRemote("RemoteFunction", "SetVenue")
local ClaimMission = makeRemote("RemoteFunction", "ClaimMission")
local DuelRequest = makeRemote("RemoteFunction", "DuelRequest")
local DuelEvent = makeRemote("RemoteEvent", "DuelEvent")
local DuelProgress = makeRemote("RemoteEvent", "DuelProgress")
remotesFolder.Parent = ReplicatedStorage

local lobby = LobbyBuilder.build()
Podium.build(lobby.podiumFrame, lobby.model)
Leaderboard.start(lobby.leaderboardScreen, Podium.show)

local plotsFolder = Instance.new("Folder")
plotsFolder.Name = "Plots"
plotsFolder.Parent = workspace

local plotOwners = {} -- [plotIndex] = Player
local playerPlots = {} -- [Player] = { index = number, garage = Model }
local sessions = {} -- [Player] = { songId = string, startedAt = number }
local onStage = {} -- [Player] = true while at their venue (seated or exploring)
local exploring = {} -- [Player] = true while walking around their venue (no auto re-sit)
local lastRemoteCall = {} -- [Player] = { [remoteName] = os.clock() }

-- Helpers ----------------------------------------------------------------
local function isRateLimited(player: Player, remoteName: string): boolean
	local calls = lastRemoteCall[player] or {}
	local now = os.clock()
	if calls[remoteName] and now - calls[remoteName] < REMOTE_COOLDOWN_SECONDS then
		return true
	end
	local updated = table.clone(calls)
	updated[remoteName] = now
	lastRemoteCall[player] = updated
	return false
end

local function isWholeNumber(value): boolean
	return type(value) == "number" and value >= 0 and value == math.floor(value) and value < math.huge
end

local function isValidCount(value): boolean
	return isWholeNumber(value) and value < MAX_REASONABLE_COUNT
end

local function claimPlot(player: Player): number
	local index = 0
	while plotOwners[index] do
		index += 1
	end
	plotOwners[index] = player
	return index
end

local function createLeaderstats(player: Player, data)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local level = Instance.new("IntValue")
	level.Name = "Level"
	level.Value = data.level
	level.Parent = stats
	local notes = Instance.new("IntValue")
	notes.Name = "Notes"
	notes.Value = data.notes
	notes.Parent = stats
	stats.Parent = player
end

local function syncPlayer(player: Player, data)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Level.Value = data.level
		stats.Notes.Value = data.notes
	end
	DataUpdated:FireClient(player, data)
end

MissionService.init({ DataManager = DataManager, syncPlayer = syncPlayer, isRateLimited = isRateLimited }, { ClaimMission = ClaimMission })
ReplicatedStorage:SetAttribute("FeaturedSongId", MissionService.featuredSongId())
DuelService.init({
	DataManager = DataManager,
	syncPlayer = syncPlayer,
	isRateLimited = isRateLimited,
	MissionService = MissionService,
	remotes = { DuelRequest = DuelRequest, DuelEvent = DuelEvent, DuelProgress = DuelProgress },
})

local function getHumanoid(player: Player): (Model?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or not character:FindFirstChild("HumanoidRootPart") then
		return nil, nil
	end
	return character, humanoid
end

local function setOnStage(player: Player, isOnStage: boolean)
	onStage[player] = isOnStage or nil
	player:SetAttribute("OnStage", isOnStage)
end

-- Sit the player at their own drum kit. Stays seated (re-sits if knocked off) until GoToLobby.
local function seatAtDrums(player: Player): boolean
	local plot = playerPlots[player]
	local character, humanoid = getHumanoid(player)
	if not plot or not character or not humanoid then
		return false
	end
	setOnStage(player, true)
	exploring[player] = nil
	player:SetAttribute("Exploring", false)
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 0
	local seat = plot.garage.DrumKit.DrumSeat
	character:PivotTo(seat.CFrame * CFrame.new(0, 3, 0))
	seat:Sit(humanoid)
	return true
end

local function watchSeat(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		warn("[GameServer] Character for " .. player.Name .. " has no Humanoid")
		return
	end
	humanoid:GetPropertyChangedSignal("Sit"):Connect(function()
		if humanoid.Sit or not onStage[player] or exploring[player] then
			return
		end
		task.wait(RESEAT_DELAY_SECONDS)
		local plot = playerPlots[player]
		if onStage[player] and not exploring[player] and plot and character.Parent and not humanoid.Sit then
			plot.garage.DrumKit.DrumSeat:Sit(humanoid)
		end
	end)
end

-- Frees the character from the drum seat (destroy the weld first, or Sit = false gets undone).
local function unseat(humanoid: Humanoid)
	local seatWeld = humanoid.SeatPart and humanoid.SeatPart:FindFirstChild("SeatWeld")
	if seatWeld then
		seatWeld:Destroy()
	end
	humanoid.Sit = false
	humanoid.UseJumpPower = true
	humanoid.JumpPower = LOBBY_JUMP_POWER
end

-- Order matters: clear the stage flags BEFORE unseating, or watchSeat re-sits you instantly.
local function sendToLobby(player: Player)
	sessions[player] = nil
	exploring[player] = nil
	player:SetAttribute("Exploring", false)
	setOnStage(player, false)
	local character, humanoid = getHumanoid(player)
	if not character or not humanoid then
		return
	end
	unseat(humanoid)
	character:PivotTo(lobby.spawn.CFrame * CFrame.new(0, 4, 0))
end

-- Stand up and walk around your own venue. GoToStage sits you back down.
local function startExploring(player: Player): boolean
	if not onStage[player] then
		return false
	end
	local plot = playerPlots[player]
	local character, humanoid = getHumanoid(player)
	if not plot or not character or not humanoid then
		return false
	end
	sessions[player] = nil -- leaving the kit ends any song in progress
	exploring[player] = true
	player:SetAttribute("Exploring", true)
	unseat(humanoid)
	local seat = plot.garage.DrumKit.DrumSeat
	character:PivotTo(seat.CFrame * CFrame.new(0, 3, -6)) -- step out in front of the kit
	return true
end

-- Venues -----------------------------------------------------------------
local VENUE_BUILDERS = { garage = GarageBuilder.build, park = ParkBuilder.build, bar = BarBuilder.build }

-- Builds a venue at the player's plot, streams it to them only, and tells their client its name.
local function buildVenue(player: Player, plotIndex: number, venueId: string, kitId: string): Model
	local builder = VENUE_BUILDERS[venueId] or GarageBuilder.build
	local venue = builder(CFrame.new((plotIndex + 1) * PLOT_SPACING, 1, PLOTS_Z), player)
	GarageBuilder.applyKit(venue, kitId)
	venue.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	venue.Parent = plotsFolder
	venue:AddPersistentPlayer(player)
	player:SetAttribute("VenueId", venueId)
	player:SetAttribute("GarageName", venue.Name)
	return venue
end

local function venueFor(data): string
	local venue = GameConfig.getVenue(data.currentVenue)
	if venue and data.level >= venue.unlockLevel then
		return venue.id
	end
	return "garage"
end

-- Players ----------------------------------------------------------------
local function onPlayerAdded(player: Player)
	local data = DataManager.load(player)
	if not data then
		player:Kick("We couldn't load your save data. Please rejoin in a moment!")
		return
	end
	if not player.Parent then
		DataManager.release(player)
		return
	end

	createLeaderstats(player, data)

	local index = claimPlot(player)
	local garage = buildVenue(player, index, venueFor(data), data.equippedKit)
	playerPlots[player] = { index = index, garage = garage }

	setOnStage(player, false)
	player.CharacterAdded:Connect(function(character)
		setOnStage(player, false) -- respawning always puts you back in the lobby
		exploring[player] = nil
		player:SetAttribute("Exploring", false)
		watchSeat(player, character)
	end)
	if player.Character then
		task.spawn(watchSeat, player, player.Character)
	end
	Leaderboard.submit(player, data)

	syncPlayer(player, data)
	MissionService.refresh(player)
end

local function onPlayerRemoving(player: Player)
	DuelService.playerLeft(player)
	sessions[player] = nil
	lastRemoteCall[player] = nil
	onStage[player] = nil
	exploring[player] = nil
	DataManager.release(player)
	local plot = playerPlots[player]
	if plot then
		plot.garage:Destroy()
		plotOwners[plot.index] = nil
		playerPlots[player] = nil
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

-- Songs ------------------------------------------------------------------
local function validateStats(stats, song, elapsed: number, difficulty)
	if type(stats) ~= "table" then
		return nil, "stats is not a table"
	end
	local counts = {}
	for _, key in ipairs({ "perfect", "good", "ok", "miss", "maxCombo" }) do
		if not isValidCount(stats[key]) then
			return nil, "invalid " .. key
		end
		counts[key] = stats[key]
	end
	-- Score is bounded below by the max-score check, not by the count cap.
	if not isWholeNumber(stats.score) then
		return nil, "invalid score"
	end
	counts.score = stats.score
	local hits = counts.perfect + counts.good + counts.ok
	local playedSeconds = math.min(elapsed, song.duration) + COMPLETION_GRACE_SECONDS
	local beatsPossible = (math.floor(playedSeconds * song.bpm / 60) + 1) * SongData.hitsPerBeat(difficulty)
	if hits > beatsPossible + HIT_ALLOWANCE then
		return nil, string.format("%d hits but only %d beats", hits, beatsPossible)
	end
	if counts.maxCombo > hits then
		return nil, "combo higher than hits"
	end
	local grades = GameConfig.Grades
	local maxScore = (counts.perfect * grades.PERFECT.points + counts.good * grades.GOOD.points + counts.ok * grades.OK.points)
		* GameConfig.Combo.MAX_MULTIPLIER
	if counts.score > maxScore then
		return nil, "score too high"
	end
	return counts, nil
end

local function applyRewards(data, song, counts, rewards)
	local best = data.bestScores[song.id] or 0
	data.xp += rewards.xp
	data.notes += rewards.notes
	data.songsPlayed += 1
	data.bestScores[song.id] = math.max(best, counts.score)
	while data.level < GameConfig.Progression.MAX_LEVEL and data.xp >= GameConfig.xpToNextLevel(data.level) do
		data.xp -= GameConfig.xpToNextLevel(data.level)
		data.level += 1
	end
	return data
end

StartSong.OnServerEvent:Connect(function(player: Player, songId, difficultyId)
	if isRateLimited(player, "StartSong") or type(songId) ~= "string" or type(difficultyId) ~= "string" then
		return
	end
	local song = GameConfig.getSong(songId)
	local difficulty = SongData.getDifficulty(difficultyId)
	local data = DataManager.get(player)
	if not song or not difficulty or not data or data.level < song.unlockLevel or not onStage[player] then
		return
	end
	if data.level < (difficulty.unlockLevel or 1) then
		return
	end
	sessions[player] = { songId = song.id, difficultyId = difficulty.id, startedAt = os.clock() }
	DataManager.update(player, function(current)
		current.songDifficulty[song.id] = difficulty.id -- the set list remembers your last pick
		return current
	end)
end)

EndSong.OnServerEvent:Connect(function(player: Player, stats)
	if isRateLimited(player, "EndSong") then
		return
	end
	local session = sessions[player]
	if not session then
		SongResult:FireClient(player, { ok = false, message = "No song was running." })
		return
	end
	sessions[player] = nil

	local song = GameConfig.getSong(session.songId)
	local difficulty = SongData.getDifficulty(session.difficultyId)
	local elapsed = os.clock() - session.startedAt
	local counts, reason = validateStats(stats, song, elapsed, difficulty)
	if not counts then
		warn(string.format("[GameServer] Rejected run from %s: %s", player.Name, tostring(reason)))
		SongResult:FireClient(player, { ok = false, message = "That run couldn't be verified." })
		return
	end

	local before = DataManager.get(player)
	if not before then
		return
	end
	local completion = math.clamp((elapsed + COMPLETION_GRACE_SECONDS) / song.duration, 0, 1)
	local rewards = GameConfig.calculateRewards(counts, completion, difficulty.reward)
	local after = DataManager.update(player, function(data)
		return applyRewards(data, song, counts, rewards)
	end)

	syncPlayer(player, after)
	Leaderboard.submit(player, after)
	Leaderboard.recordSong(player, rewards.xp, counts.score)
	DuelService.recordRun(player, { songId = song.id, accuracy = rewards.accuracy, maxCombo = counts.maxCombo, score = counts.score, notes = rewards.notes })
	if rewards.xp > 0 then -- a real run (enough hits), not an instant quit
		MissionService.recordSong(player, {
			songId = song.id,
			accuracy = rewards.accuracy,
			maxCombo = counts.maxCombo,
			perfect = counts.perfect,
			venueId = player:GetAttribute("VenueId"),
		})
	end
	SongResult:FireClient(player, {
		ok = true,
		songId = song.id,
		songName = song.name,
		difficulty = difficulty.label,
		score = counts.score,
		maxCombo = counts.maxCombo,
		accuracy = rewards.accuracy,
		rank = rewards.rank,
		xp = rewards.xp,
		notes = rewards.notes,
		completion = completion,
		isNewBest = counts.score > (before.bestScores[song.id] or 0),
		leveledUp = after.level > before.level,
		level = after.level,
	})
end)

-- Shop -------------------------------------------------------------------
local function applyKitToGarage(player: Player, kitId: string)
	local plot = playerPlots[player]
	if plot then
		GarageBuilder.applyKit(plot.garage, kitId)
	end
end

GetData.OnServerInvoke = function(player: Player)
	return DataManager.get(player)
end

local function equipNow(player: Player, category, itemId: string)
	if category.id == "kits" then
		applyKitToGarage(player, itemId)
	end
end

BuyItem.OnServerInvoke = function(player: Player, categoryId, itemId)
	if isRateLimited(player, "BuyItem") then
		return { ok = false, message = "Slow down!" }
	end
	local data = DataManager.get(player)
	if type(categoryId) ~= "string" or type(itemId) ~= "string" or not data then
		return { ok = false, message = "That item doesn't exist." }
	end
	local ok, message = GameConfig.checkPurchase(data, categoryId, itemId)
	if not ok then
		return { ok = false, message = message }
	end
	local item, category = GameConfig.getItem(categoryId, itemId)
	local after = DataManager.update(player, function(current)
		current.notes -= item.price
		current[category.owned][item.id] = true
		current[category.equipped] = item.id
		return current
	end)
	equipNow(player, category, item.id)
	syncPlayer(player, after)
	return { ok = true, message = message }
end

EquipItem.OnServerInvoke = function(player: Player, categoryId, itemId)
	if isRateLimited(player, "EquipItem") then
		return { ok = false, message = "Slow down!" }
	end
	local data = DataManager.get(player)
	if type(categoryId) ~= "string" or type(itemId) ~= "string" or not data then
		return { ok = false, message = "You don't own that yet." }
	end
	local ok, message = GameConfig.checkEquip(data, categoryId, itemId)
	if not ok then
		return { ok = false, message = message }
	end
	local item, category = GameConfig.getItem(categoryId, itemId)
	local after = DataManager.update(player, function(current)
		current[category.equipped] = item.id
		return current
	end)
	equipNow(player, category, item.id)
	syncPlayer(player, after)
	return { ok = true, message = message }
end

-- Stage / lobby ------------------------------------------------------------
GoToStage.OnServerInvoke = function(player: Player)
	if isRateLimited(player, "GoToStage") then
		return false
	end
	return seatAtDrums(player)
end

GoToLobby.OnServerInvoke = function(player: Player)
	if isRateLimited(player, "GoToLobby") then
		return false
	end
	sendToLobby(player)
	-- The lobby is streamed out on a client that is at its venue, so send the spawn spot back
	-- and let the client (which owns its character's physics) make the final move.
	-- Pre-stream it too, so the stadium is there when they land.
	local target = lobby.spawn.CFrame * CFrame.new(0, 4, 0)
	pcall(player.RequestStreamAroundAsync, player, target.Position)
	return target
end

Explore.OnServerInvoke = function(player: Player)
	if isRateLimited(player, "Explore") then
		return false
	end
	return startExploring(player)
end

-- Tour: swap your venue (from the set list). You're re-seated at the new kit.
SetVenue.OnServerInvoke = function(player: Player, venueId)
	if isRateLimited(player, "SetVenue") then
		return { ok = false, message = "Slow down!" }
	end
	local data = DataManager.get(player)
	local plot = playerPlots[player]
	local venue = type(venueId) == "string" and GameConfig.getVenue(venueId)
	if not data or not plot or not venue then
		return { ok = false, message = "That venue doesn't exist." }
	end
	if data.level < venue.unlockLevel then
		return { ok = false, message = string.format("Reach Level %d to play %s!", venue.unlockLevel, venue.name) }
	end
	if sessions[player] or DuelService.isDueling(player) then
		return { ok = false, message = "Finish your song first!" }
	end
	if player:GetAttribute("VenueId") == venue.id then
		return { ok = true, firstVisit = false }
	end
	local wasOnStage = onStage[player] == true
	setOnStage(player, false) -- so watchSeat doesn't re-sit you on the old stool mid-swap
	local _, humanoid = getHumanoid(player)
	if humanoid then
		unseat(humanoid)
	end
	local old = plot.garage
	plot.garage = buildVenue(player, plot.index, venue.id, data.equippedKit)
	old:Destroy()
	local firstVisit = not data.venuesVisited[venue.id]
	local after = DataManager.update(player, function(current)
		current.currentVenue = venue.id
		current.venuesVisited[venue.id] = true
		return current
	end)
	syncPlayer(player, after)
	if wasOnStage then
		seatAtDrums(player)
	end
	return { ok = true, firstVisit = firstVisit }
end

GetLeaderboard.OnServerInvoke = function()
	return Leaderboard.getEntries()
end

-- First-session reward. The server rolls it; the client only plays the reel animation.
ClaimWelcomeCrate.OnServerInvoke = function(player: Player)
	if isRateLimited(player, "ClaimWelcomeCrate") then
		return { ok = false, message = "Slow down!" }
	end
	local data = DataManager.get(player)
	if not data or data.welcomeCrateClaimed or data.songsPlayed < 1 then
		return { ok = false, message = "No crate to open." }
	end
	local crate = GameConfig.WelcomeCrate
	local item = GameConfig.rollWelcomeCrate(math.random())
	local isDuplicate = data.ownedSticks[item.id] == true
	local notes = crate.NOTES + (isDuplicate and crate.DUPLICATE_NOTES or 0)
	local after = DataManager.update(player, function(current)
		current.welcomeCrateClaimed = true
		current.tutorialDone = true
		current.notes += notes
		current.ownedSticks[item.id] = true
		return current
	end)
	syncPlayer(player, after)
	return { ok = true, stickId = item.id, notes = notes, isDuplicate = isDuplicate }
end

-- Shop crates. The server rolls (GameConfig.openCrate, same odds the shop shows); the client animates.
OpenCrate.OnServerInvoke = function(player: Player, crateId)
	if isRateLimited(player, "OpenCrate") then
		return { ok = false, message = "Slow down!" }
	end
	local data = DataManager.get(player)
	if type(crateId) ~= "string" or not data then
		return { ok = false, message = "That crate doesn't exist." }
	end
	local ok, result, newData = GameConfig.openCrate(data, crateId, math.random(), math.random())
	if not ok then
		return { ok = false, message = result }
	end
	-- Re-check against the live profile inside the update so two quick calls can't both spend the same Notes.
	local applied = false
	local after = DataManager.update(player, function(current)
		if current.notes ~= data.notes or current.cratesOpened ~= data.cratesOpened then
			return current
		end
		applied = true
		return newData
	end)
	if not applied then
		return { ok = false, message = "Try that again!" }
	end
	syncPlayer(player, after)
	result.ok = true
	return result
end

-- Saving -----------------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL_SECONDS)
		ReplicatedStorage:SetAttribute("FeaturedSongId", MissionService.featuredSongId())
		for _, player in ipairs(DataManager.getLoadedPlayers()) do
			task.spawn(DataManager.save, player)
		end
	end
end)

game:BindToClose(function()
	-- Release (not just save) so a PlayerRemoving that fires during shutdown finds nothing left to save.
	for _, player in ipairs(DataManager.getLoadedPlayers()) do
		task.spawn(DataManager.release, player)
	end
	task.wait() -- let the spawned saves start
	local deadline = os.clock() + SHUTDOWN_SAVE_TIMEOUT_SECONDS
	while DataManager.getSavesInFlight() > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)
