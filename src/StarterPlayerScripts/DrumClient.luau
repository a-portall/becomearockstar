-- Location: StarterPlayer > StarterPlayerScripts > DrumClient (LocalScript)
-- Runs the game on your screen. Two modes:
--   lobby: walk around, normal camera, side buttons + station prompts open the menus.
--   stage: seated at your drums, show camera, sticks in hand, songs + scoring + escalation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local BeatJudge = require(script.Parent:WaitForChild("BeatJudge"))
local SongData = require(ReplicatedStorage:WaitForChild("SongData"))
local Escalation = require(script.Parent:WaitForChild("Escalation"))
local HudUI = require(script.Parent:WaitForChild("HudUI"))
local MenuUI = require(script.Parent:WaitForChild("MenuUI"))
local LobbyHud = require(script.Parent:WaitForChild("LobbyHud"))
local DrummerRig = require(script.Parent:WaitForChild("DrummerRig"))
local Cinematics = require(script.Parent:WaitForChild("Cinematics"))
local DayNight = require(script.Parent:WaitForChild("DayNight"))
local CrateUI = require(script.Parent:WaitForChild("CrateUI"))
local HitFx = require(script.Parent:WaitForChild("HitFx"))
local VictoryEmote = require(script.Parent:WaitForChild("VictoryEmote"))
local DuelUI = require(script.Parent:WaitForChild("DuelUI"))
local Announcer = require(script.Parent:WaitForChild("Announcer"))
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))
local BeatPulse = require(script.Parent:WaitForChild("BeatPulse"))
local BeatLane = require(script.Parent:WaitForChild("BeatLane"))
local StageBar = require(script.Parent:WaitForChild("StageBar"))
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local StartSong = remotes:WaitForChild("StartSong")
local EndSong = remotes:WaitForChild("EndSong")
local SongResult = remotes:WaitForChild("SongResult")
local DataUpdated = remotes:WaitForChild("DataUpdated")
local GetData = remotes:WaitForChild("GetData")
local BuyItem = remotes:WaitForChild("BuyItem")
local EquipItem = remotes:WaitForChild("EquipItem")
local GoToStage = remotes:WaitForChild("GoToStage")
local GoToLobby = remotes:WaitForChild("GoToLobby")
local SetVenue = remotes:WaitForChild("SetVenue")
local ClaimMission = remotes:WaitForChild("ClaimMission")
local DuelRequest = remotes:WaitForChild("DuelRequest")
local DuelEvent = remotes:WaitForChild("DuelEvent")
local DuelProgress = remotes:WaitForChild("DuelProgress")
local Explore = remotes:WaitForChild("Explore")
local GetLeaderboard = remotes:WaitForChild("GetLeaderboard")
local ClaimWelcomeCrate = remotes:WaitForChild("ClaimWelcomeCrate")
local OpenCrate = remotes:WaitForChild("OpenCrate")

local Colors = GameConfig.Colors
local MUSIC_LOAD_TIMEOUT = 5
local PLAYER_MODULE_TIMEOUT = 5
local RESULT_TIMEOUT = 10
local SHAKE_DECAY_PER_SECOND = 2.5
local KICK_SHAKE = 0.35
local TIER_SHAKE = 1.4
local MISS_SHAKE = 0.25
local HINT_SECONDS = 10
local SEAT_WAIT_SECONDS = 3
local IDLE_BEATS_PER_SECOND = 2 -- crowd sways at 120 BPM between songs
local NUDGE_SECONDS = 3
local LOBBY_JUMP_POWER = 50
local STAGE_PHASES = { menu = true, starting = true, countdown = true, playing = true, paused = true, waiting = true, results = true }
local IDLE_AT_KIT = { menu = true, results = true } -- seated, no song running: free jam + stage bar
local TUTORIAL_COMBO = 10
local CRATE_DELAY = 1.2
local GRADE_KEYS = { PERFECT = "perfect", GOOD = "good", OK = "ok" }

local state = {
	phase = "loading", -- loading | lobby | traveling | exploring | menu | starting | countdown | playing | paused | waiting | results
	data = nil,
	garage = nil,
	song = nil,
	judge = nil,
	music = nil,
	startClock = 0, -- os.clock() at audio time 0 (fallback clock when music can't play)
	firstBeat = 0, -- audio time of the first scored beat
	songEnd = 0,
	countTarget = 0, -- audio time the count-in lands on ("DRUM!")
	countBeat = nil,
	hasStarted = false, -- StartSong sent to the server
	tutorial = nil, -- { comboShown, crowdShown } while the first-time walkthrough runs
	lastBeat = -1,
	combo = 0,
	tier = 0,
	shake = 0,
	stats = nil,
}

local hud, menu, lobbyHud, escalation, rig, cinematics, dayNight, tutorial -- created once the garage exists
local hitFx -- the equipped hit effect
local waitForGarage -- defined in Startup, used by the tour
local duelUI -- the ⚔️ DUEL window, invites, live bar and finish
local announcer -- your equipped announcer voice
local beatPulse, beatLane, stageBar
local controls = nil -- Roblox PlayerModule controls (nil if the place has none)

-- Sounds ------------------------------------------------------------------------
local function assetUrl(id): string?
	if type(id) == "number" and id > 0 then
		return "rbxassetid://" .. id
	end
	return nil
end

local function makeSound(soundId: string, volume: number): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume
	sound.Parent = SoundService
	return sound
end

local hitSounds = {}
local keyToPad = {}
for _, pad in ipairs(GameConfig.Pads) do
	hitSounds[pad.id] = makeSound(assetUrl(GameConfig.DrumSounds[pad.id]) or GameConfig.FallbackSounds.Hit, 0.7)
	keyToPad[pad.key] = pad.id
end
local tickSound = makeSound(GameConfig.FallbackSounds.Tick, 0.35)
local lobbyMusic = makeSound(assetUrl(GameConfig.LobbyMusic.audioId) or "", GameConfig.LobbyMusic.volume)
lobbyMusic.Looped = true
local freeJam = GameConfig.FreeJamMusic
local freeJamMusic = makeSound(assetUrl(freeJam.audioId) or "", 0)
freeJamMusic.Looped = true

local function fadeTo(sound: Sound, volume: number, seconds: number)
	if volume > 0 and not sound.IsPlaying and sound.SoundId ~= "" then
		sound.Volume = 0
		sound:Play()
	end
	local tween = TweenService:Create(sound, TweenInfo.new(seconds), { Volume = volume })
	tween:Play()
	if volume == 0 then
		tween.Completed:Connect(function(playbackState)
			if playbackState == Enum.PlaybackState.Completed and sound.Volume == 0 then
				sound:Stop()
			end
		end)
	end
end

-- Chill groove while you sit at the kit between songs (free jam). Fades out when a song counts in.
local function setFreeJam(isOn: boolean)
	if freeJamMusic.SoundId == "" then
		return
	end
	fadeTo(freeJamMusic, isOn and freeJam.volume or 0, freeJam.fadeSeconds)
	if isOn then
		beatPulse:follow(freeJamMusic, freeJam.bpm, freeJam.offset)
	end
end

-- Seated at the kit with no song: free-jam groove + EXPLORE/LOBBY buttons.
local function idleAtKit()
	stageBar:setExploring(false)
	stageBar:setVisible(true)
	beatLane:setVisible(false)
	setFreeJam(true)
end

local function prepareMusic(song): Sound?
	local url = assetUrl(song.audioId)
	if not url then
		return nil
	end
	local music = makeSound(url, 0.6)
	local started = os.clock()
	while not music.IsLoaded and os.clock() - started < MUSIC_LOAD_TIMEOUT do
		task.wait()
	end
	if not music.IsLoaded then
		warn("[DrumClient] Music for " .. song.name .. " didn't load - check the audioId in GameConfig")
		music:Destroy()
		return nil
	end
	return music
end


-- Audio time right now (or the fallback clock when there's no music).
local function getAudioTime(): number
	if state.music and state.music.IsPlaying then
		return state.music.TimePosition
	end
	return os.clock() - state.startClock
end

-- Character + camera ---------------------------------------------------------------
-- Optional: some places don't ship Roblox's PlayerModule. The server keeps you seated anyway.
local function loadControls()
	local playerModuleScript = script.Parent:WaitForChild("PlayerModule", PLAYER_MODULE_TIMEOUT)
	if not playerModuleScript then
		return
	end
	local ok, result = pcall(function()
		return require(playerModuleScript):GetControls()
	end)
	if ok then
		controls = result
	else
		warn("[DrumClient] Couldn't load movement controls: " .. tostring(result))
	end
end

local function setControlsEnabled(isEnabled: boolean)
	if not controls then
		return
	end
	if isEnabled then
		controls:Enable()
	else
		controls:Disable()
	end
end

local function crowdBeat(): (number, boolean)
	if (state.phase == "playing" or state.phase == "countdown") and state.judge then
		return state.judge:getBeatPosition(getAudioTime()), true
	end
	return os.clock() * IDLE_BEATS_PER_SECOND, false
end

local function updateStageCamera(deltaTime: number)
	local beat, isPlaying = crowdBeat()
	escalation:update(deltaTime, beat, isPlaying, state.song and state.song.bpm)
	rig:update(beat, isPlaying)
	if cinematics.active then
		return -- a cutscene owns the camera
	end
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	state.shake = math.max(0, state.shake - deltaTime * SHAKE_DECAY_PER_SECOND)
	local amount = state.shake
	local wobble = CFrame.new((math.random() - 0.5) * amount, (math.random() - 0.5) * amount, 0)
		* CFrame.Angles(0, 0, (math.random() - 0.5) * amount * 0.04)
	camera.CFrame = cinematics:shaken(state.garage.CameraFocus.CFrame * wobble, deltaTime)
end

local function useStageCamera(isStage: boolean)
	RunService:UnbindFromRenderStep("DrumCamera")
	local camera = workspace.CurrentCamera
	if isStage then
		RunService:BindToRenderStep("DrumCamera", Enum.RenderPriority.Camera.Value + 1, updateStageCamera)
		return
	end
	camera.CameraType = Enum.CameraType.Custom
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

-- Gameplay ---------------------------------------------------------------------
local function freshStats()
	return { perfect = 0, good = 0, ok = 0, miss = 0, maxCombo = 0, score = 0 }
end

local function breakCombo(message: string)
	if state.combo == 0 then
		return
	end
	if state.combo >= GameConfig.EscalationTiers[1].combo then
		announcer:say("break")
	end
	state.combo = 0
	hud:setCombo(0)
	hud:setScore(state.stats.score, 1)
	hud:showGrade(message, Colors.Red)
	state.shake = math.max(state.shake, MISS_SHAKE)
end

local pauseForLesson -- defined below (needs startCountIn)

local function registerHit(grade: string)
	local stats = state.stats
	stats[GRADE_KEYS[grade]] += 1
	state.combo += 1
	stats.maxCombo = math.max(stats.maxCombo, state.combo)
	local multiplier = GameConfig.getMultiplier(state.combo)
	stats.score += math.floor(GameConfig.Grades[grade].points * multiplier)
	hud:showGrade(GameConfig.Grades[grade].label, GameConfig.Grades[grade].color)
	hud:setCombo(state.combo)
	hud:setScore(stats.score, multiplier)
	local comboLine = Announcer.COMBO_LINES[state.combo]
	if comboLine then
		announcer:say(comboLine)
	end

	local tier = GameConfig.getTier(state.combo)
	if tier > state.tier then
		state.tier = tier
		escalation:setTier(tier)
		hud:showBanner(GameConfig.EscalationTiers[tier].name)
		state.shake = TIER_SHAKE
		cinematics:flourish()
		if state.tutorial and not state.tutorial.crowdShown then
			state.tutorial.crowdShown = true
			task.delay(1, pauseForLesson, "crowdLesson")
		end
	elseif state.tutorial and state.combo == TUTORIAL_COMBO and not state.tutorial.comboShown then
		state.tutorial.comboShown = true
		task.spawn(pauseForLesson, "comboLesson")
	end
end

local function onPadPressed(padId: string)
	if not STAGE_PHASES[state.phase] then
		return
	end
	SoundService:PlayLocalSound(hitSounds[padId])
	rig:hit(padId)
	escalation:hitPad(padId)
	hitFx:play(rig.strikes[padId])
	if hud.gui.Enabled then
		hud:flashPad(padId)
	end
	if state.phase ~= "playing" then
		return
	end
	if padId == "Kick" and state.tier >= 2 then
		state.shake = math.max(state.shake, KICK_SHAKE)
	end

	local grade = state.judge:judge(getAudioTime(), padId)
	if grade == nil then
		return
	elseif grade == "MISS" then
		state.stats.miss += 1
		if state.combo > 0 then
			breakCombo("MISS")
		else
			hud:showGrade("MISS", Colors.Red)
		end
	else
		registerHit(grade)
	end
end

local function stopMusic()
	if state.music then
		state.music:Stop()
		state.music:Destroy()
		state.music = nil
	end
end

local function finishSong()
	if state.phase ~= "playing" then
		return
	end
	state.phase = "waiting"
	stopMusic()
	beatLane:setVisible(false)
	hud:showHint(nil)
	EndSong:FireServer(table.clone(state.stats))
	if state.tutorial then
		hud:setVisible(false)
		task.spawn(function()
			tutorial:finale(state.garage)
		end)
	end

	task.delay(RESULT_TIMEOUT, function()
		if state.phase == "waiting" then
			warn("[DrumClient] No result from the server - returning to the set list")
			state.phase = "menu"
			hud:setVisible(false)
			escalation:reset()
			menu:openWindow("songs")
		end
	end)
end

-- Studio-only test aid: set the "AutoDrum" attribute on the player to drum every beat.
local AUTO_DRUM_PATTERN = { "Kick", "HiHat", "Snare", "HiHat" }
local IS_STUDIO = RunService:IsStudio()

local function onBeat(beatIndex: number)
	escalation:onBeat(beatIndex)
	hud:pulsePads()
	if not state.music then
		SoundService:PlayLocalSound(tickSound)
	end
	if IS_STUDIO and player:GetAttribute("AutoDrum") then
		onPadPressed(AUTO_DRUM_PATTERN[beatIndex % #AUTO_DRUM_PATTERN + 1])
	end
end

-- Rewinds so the music plays a few beats, then counts 3-2-1 onto `target` (audio time, on a beat).
local function startCountIn(target: number)
	local beatLength = 60 / state.song.bpm
	local timing = GameConfig.Timing
	local startAt = math.max(0, target - (timing.COUNT_IN_BEATS + timing.PRE_ROLL_BEATS) * beatLength)
	state.countTarget = target
	state.countBeat = nil
	state.startClock = os.clock() - startAt
	if state.music then
		state.music.TimePosition = startAt
		state.music:Resume()
	end
	state.phase = "countdown"
	hud:showCountdown("GET READY")
end

-- Tutorial lessons mid-song: pause the music, play the cutscene, count back in.
function pauseForLesson(lesson: string)
	if state.phase ~= "playing" or not state.tutorial then
		return
	end
	state.phase = "paused"
	local resumeAt = getAudioTime()
	if state.music then
		state.music:Pause()
	end
	hud:setVisible(false)
	tutorial[lesson](tutorial, state.garage)
	hud:setVisible(true)
	local beatLength = 60 / state.song.bpm
	startCountIn(state.firstBeat + math.ceil((resumeAt - state.firstBeat) / beatLength) * beatLength)
end

-- difficultyId: nil = the tutorial (Easy) or your remembered pick for this song.
local function startSong(songId: string, hint: string?, difficultyId: string?)
	if state.phase ~= "menu" and state.phase ~= "results" then
		return
	end
	local song = GameConfig.getSong(songId)
	if not song then
		return
	end
	local remembered = state.data and state.data.songDifficulty and state.data.songDifficulty[songId]
	local difficulty = SongData.getDifficulty(difficultyId or (hint and "easy") or remembered or SongData.DEFAULT_DIFFICULTY)
		or SongData.getDifficulty(SongData.DEFAULT_DIFFICULTY)
	if state.data and state.data.level < (difficulty.unlockLevel or 1) then
		difficulty = SongData.getDifficulty(SongData.DEFAULT_DIFFICULTY)
	end
	if state.data and state.data.level < song.unlockLevel then
		menu:toast("That song is still locked!", Colors.Red)
		return
	end

	state.phase = "starting" -- the music loads (yields) before the count-in exists; the heartbeat waits
	menu:close()
	stageBar:setVisible(false)
	setFreeJam(false)
	escalation:reset()
	state.song = song
	state.stats = freshStats()
	state.combo = 0
	state.tier = 0
	state.lastBeat = -1
	state.hasStarted = false
	hud:setSong(song)
	hud:setScore(0, 1)
	hud:setCombo(0)
	hud:showHint(hint)
	hud:setVisible(true)

	stopMusic()
	state.music = prepareMusic(song)
	state.firstBeat = GameConfig.firstScoredBeat(song)
	state.songEnd = state.firstBeat + song.duration
	state.difficulty = difficulty
	state.notes = SongData.buildChart(song.genre, song.duration * song.bpm / 60, difficulty)
	state.judge = BeatJudge.new(song.bpm, state.firstBeat, SongData.timingFor(difficulty, GameConfig.Timing), {
		subdivision = difficulty.subdivision,
		notes = state.notes,
	})
	if state.music then
		state.music:Play()
		beatPulse:follow(state.music, song.bpm, song.offset)
	end
	beatLane:setVisible(true)
	startCountIn(state.firstBeat)

	if hint then
		task.delay(HINT_SECONDS, function()
			hud:showHint(nil)
		end)
	end
end

local function updateCountIn()
	local audioTime = getAudioTime()
	local beatLength = 60 / state.song.bpm
	local beatsLeft = (state.countTarget - audioTime) / beatLength
	local beat = math.floor(-beatsLeft + 1e-3)
	if beat ~= state.countBeat then
		state.countBeat = beat
		hud:pulsePads()
		escalation:onBeat(beat)
		local count = -beat
		if count >= 1 and count <= GameConfig.Timing.COUNT_IN_BEATS then
			hud:showCountdown(tostring(count))
			if not state.music then
				SoundService:PlayLocalSound(tickSound)
			end
		end
	end
	if beatsLeft <= 0 then
		hud:showCountdown("DRUM!")
		task.delay(0.6, function()
			if state.phase ~= "countdown" then
				hud:showCountdown(nil)
			end
		end)
		if not state.hasStarted then
			state.hasStarted = true
			announcer:say("start")
			StartSong:FireServer(state.song.id, state.difficulty.id)
		end
		state.phase = "playing"
	end
end

local function updateBeatLane()
	if state.judge and (state.phase == "countdown" or state.phase == "playing") then
		beatLane:update(state.judge:getBeatPosition(getAudioTime()), state.notes)
	end
end

local function onHeartbeat()
	updateBeatLane()
	if state.phase == "countdown" then
		updateCountIn()
		return
	end
	if state.phase ~= "playing" then
		return
	end
	local songTime = getAudioTime()
	hud:setProgress((songTime - state.firstBeat) / state.song.duration)

	local beat = state.judge:getCurrentBeat(songTime)
	if beat > state.lastBeat and beat >= 0 then
		state.lastBeat = beat
		onBeat(beat)
	end
	if state.combo > 0 and state.judge:isGrooveLost(songTime) then
		breakCombo("LOST THE GROOVE!")
	end
	if songTime >= state.songEnd then
		finishSong()
	end
end

local function quitSong()
	if state.phase == "playing" then
		finishSong()
	end
end

-- Stage / lobby -------------------------------------------------------------------
local function stickItem()
	local data = state.data
	return data and GameConfig.getItem("sticks", data.equippedSticks) or GameConfig.Sticks[1]
end

local function attachRigWhenSeated()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local deadline = os.clock() + SEAT_WAIT_SECONDS
	while humanoid and not humanoid.Sit and os.clock() < deadline do
		task.wait(0.1)
	end
	if humanoid and STAGE_PHASES[state.phase] then
		rig:attach(character, stickItem())
	end
end

local function zoomToSeat()
	local focus = state.garage.CameraFocus.CFrame
	cinematics:play({ { from = focus * CFrame.new(0, 6, 22), to = focus, time = 1.3, title = "LET'S ROCK!", shake = 0.4 } }, false)
end

-- First show: tour the garage, learn the pads, then the first song starts by itself.
local function runStageTutorial()
	tutorial:stageIntro(state.garage)
	tutorial:howToPlay(state.garage)
	state.phase = "menu"
	startSong(GameConfig.Songs[1].id, "Hit any drum on the beat!")
end

local function setupStage()
	state.phase = "menu"
	lobbyMusic:Stop()
	tutorial:clearArrows()
	lobbyHud:setVisible(false)
	lobbyHud:showHint(nil)
	setControlsEnabled(false)
	escalation:reset()
	useStageCamera(true)
	task.spawn(attachRigWhenSeated)
	if state.tutorial then
		state.phase = "paused" -- nothing else may start a song during the walkthrough
		task.spawn(runStageTutorial)
		return
	end
	zoomToSeat()
	idleAtKit()
	menu:openWindow("songs")
end

-- Tour --------------------------------------------------------------------------
-- First-visit fly-through shots, venue-local: { from eye, from look, to eye, to look, seconds }.
local FLY_THROUGH = {
	park = {
		{ Vector3.new(-80, 50, 130), Vector3.new(0, 8, 20), Vector3.new(60, 32, 90), Vector3.new(0, 8, 0), 3.6 },
		{ Vector3.new(0, 10, 48), Vector3.new(0, 6, -8), Vector3.new(0, 7, 16), Vector3.new(0, 5, -8), 2.4 },
	},
	bar = {
		{ Vector3.new(-26, 13, 30), Vector3.new(0, 4, -6), Vector3.new(24, 11, 26), Vector3.new(0, 4, -8), 3.4 },
		{ Vector3.new(0, 7, 24), Vector3.new(0, 4, -10), Vector3.new(0, 6, 6), Vector3.new(0, 4, -10), 2.2 },
	},
}

local function flyThrough(venue)
	local shots = FLY_THROUGH[venue.id]
	if not shots then
		return
	end
	local origin = state.garage:GetPivot()
	local function look(eye: Vector3, target: Vector3): CFrame
		return CFrame.lookAt(origin * eye, origin * target)
	end
	local list = {}
	for index, shot in ipairs(shots) do
		table.insert(list, {
			from = look(shot[1], shot[2]),
			to = look(shot[3], shot[4]),
			time = shot[5],
			title = index == 1 and (venue.icon .. " " .. string.upper(venue.name)) or nil,
			subtitle = index == 1 and venue.tagline or nil,
		})
	end
	cinematics:play(list, true)
end

-- "Sit & Drum" prompt on your own stool (only enabled while you're exploring).
local function addSeatPrompt(venue: Model)
	local stool = venue:WaitForChild("DrumKit"):FindFirstChild("DrumSeat")
	if not stool then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Sit & Drum"
	prompt.ObjectText = "Your Kit"
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Enabled = player:GetAttribute("Exploring") == true
	prompt:SetAttribute("LobbyZone", "sit")
	prompt.Parent = stool
	state.seatPrompt = prompt
end

-- Points the client at the player's current venue model (after joining or a venue swap).
local function bindVenue()
	local venue = waitForGarage()
	if venue == state.garage then
		return
	end
	if rig then
		rig:release()
	end
	state.garage = venue
	escalation = Escalation.new(venue)
	rig = DrummerRig.new(venue:WaitForChild("DrumKit"))
	addSeatPrompt(venue)
end

local function switchVenue(venueId: string)
	local venue = GameConfig.getVenue(venueId)
	if not venue or not state.data or (state.phase ~= "menu" and state.phase ~= "results") then
		return
	end
	if state.data.currentVenue == venueId then
		return
	end
	if state.data.level < venue.unlockLevel then
		menu:toast(string.format("Reach Level %d to play %s!", venue.unlockLevel, venue.name), Colors.Red)
		return
	end
	state.phase = "traveling"
	menu:close()
	setFreeJam(false)
	rig:release()
	local ok, result = pcall(SetVenue.InvokeServer, SetVenue, venueId)
	if not ok or type(result) ~= "table" or not result.ok then
		menu:toast(type(result) == "table" and result.message or "Couldn't get there - try again!", Colors.Red)
		setupStage()
		return
	end
	bindVenue()
	if result.firstVisit then
		flyThrough(venue)
	end
	setupStage()
end

local function setupLobby()
	if state.music then
		state.music:Stop()
		state.music:Destroy()
		state.music = nil
	end
	state.phase = "lobby"
	hud:setVisible(false)
	beatLane:setVisible(false)
	stageBar:setVisible(false)
	setFreeJam(false)
	menu:close()
	rig:release()
	escalation:reset()
	useStageCamera(false)
	setControlsEnabled(true)
	lobbyHud:setVisible(true)
	dayNight:setVisible(true)
	if not lobbyMusic.IsPlaying then
		lobbyMusic:Play()
	end
	beatPulse:follow(lobbyMusic, GameConfig.LobbyMusic.bpm, GameConfig.LobbyMusic.offset)
end

-- The client owns its character's physics, so it does the final move back to the lobby itself.
-- target = spawn CFrame from the server (the lobby itself is streamed out while you're at a venue).
local function teleportToLobby(target: CFrame?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not target then
		local lobby = workspace:FindFirstChild("Lobby")
		local spawn = lobby and lobby:FindFirstChild("LobbySpawn")
		target = spawn and spawn.CFrame * CFrame.new(0, 4, 0)
	end
	if not humanoid or not target then
		warn("[DrumClient] Couldn't find the lobby spawn to return to")
		return
	end
	-- The client owns its character's physics: break the seat weld locally too, stand up, then move.
	local seatWeld = humanoid.SeatPart and humanoid.SeatPart:FindFirstChild("SeatWeld")
	if seatWeld then
		seatWeld:Destroy()
	end
	humanoid.Sit = false
	humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	humanoid.UseJumpPower = true
	humanoid.JumpPower = LOBBY_JUMP_POWER
	character:PivotTo(target)
end

local function enterStage()
	if state.phase ~= "lobby" then
		return
	end
	state.phase = "traveling"
	menu:close()
	local ok, seated = pcall(function()
		return GoToStage:InvokeServer()
	end)
	if not ok or not seated then
		state.phase = "lobby"
		menu:toast("Couldn't reach your drums - try again!", Colors.Red)
		return
	end
	setupStage()
end

-- One clean way out of any venue state (seated, results, exploring, even mid-song).
local function returnToLobby()
	if state.phase == "lobby" or state.phase == "traveling" or state.phase == "loading" then
		return
	end
	if state.phase == "playing" or state.phase == "countdown" then
		stopMusic()
	end
	state.phase = "traveling"
	cinematics.skipToken += 1 -- end any cutscene that still owns the camera
	local ok, result = pcall(function()
		return GoToLobby:InvokeServer()
	end)
	if not ok then
		warn("[DrumClient] GoToLobby failed: " .. tostring(result))
	end
	setupLobby()
	teleportToLobby(ok and typeof(result) == "CFrame" and result or nil)
end

-- Stand up from the kit and walk around the venue.
local function exploreVenue()
	if not IDLE_AT_KIT[state.phase] then
		return
	end
	local ok, allowed = pcall(function()
		return Explore:InvokeServer()
	end)
	if not ok or not allowed then
		menu:toast("Can't stand up right now!", Colors.Red)
		return
	end
	state.phase = "exploring"
	menu:close()
	rig:release()
	useStageCamera(false)
	setControlsEnabled(true)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local seatWeld = humanoid.SeatPart and humanoid.SeatPart:FindFirstChild("SeatWeld")
		if seatWeld then
			seatWeld:Destroy()
		end
		humanoid.Sit = false
		humanoid.UseJumpPower = true
		humanoid.JumpPower = LOBBY_JUMP_POWER
	end
	stageBar:setExploring(true)
	stageBar:setVisible(true)
end

-- Back to the drum stool (button or the stool's prompt).
local function sitDown()
	if state.phase ~= "exploring" then
		return
	end
	state.phase = "traveling"
	local ok, seated = pcall(function()
		return GoToStage:InvokeServer()
	end)
	if not ok or not seated then
		state.phase = "exploring"
		menu:toast("Couldn't reach your drums - try again!", Colors.Red)
		return
	end
	setupStage()
end

local function showSetList()
	state.phase = "menu"
	idleAtKit()
	escalation:reset()
	hud:setVisible(false)
	menu:openWindow("songs")
end

local function callShop(remote: RemoteFunction, categoryId: string, itemId: string)
	local ok, result = pcall(function()
		return remote:InvokeServer(categoryId, itemId)
	end)
	if not ok or type(result) ~= "table" then
		menu:toast("Shop error - try again!", Colors.Red)
		return
	end
	menu:toast(result.message, result.ok and Colors.Green or Colors.Red)
end

-- Duels ---------------------------------------------------------------------------
local DUEL_PROGRESS_SECONDS = 1

local function duelRequest(action: string, argument)
	local ok, result = pcall(DuelRequest.InvokeServer, DuelRequest, action, argument)
	if not ok or type(result) ~= "table" then
		return { ok = false, message = "Couldn't reach the duel server." }
	end
	if not result.ok and result.message then
		menu:toast(result.message, Colors.Red)
	end
	return result
end

local function openDuels()
	if duelUI:isOpen() then
		duelUI:close()
		return
	end
	menu:close()
	local result = duelRequest("list")
	duelUI:open(result.ok and result.players or {})
end

-- A duel was set up: get to your kit and start the same song at the same server time.
local function runDuel(event)
	state.duel = { opponent = event.opponent, songId = event.songId }
	duelUI:close()
	duelUI:setQueued(false)
	menu:toast("⚔️ DUEL vs " .. event.opponent .. "! Get ready...", Colors.Gold)
	if state.phase == "lobby" then
		enterStage()
	elseif state.phase == "exploring" then
		sitDown()
	end
	while workspace:GetServerTimeNow() < event.startAt do
		task.wait(0.05)
	end
	if state.phase ~= "menu" and state.phase ~= "results" then
		return -- still travelling / mid-cutscene: the server counts it as a no-show
	end
	duelUI:startBar(event.opponent)
	startSong(event.songId, nil, event.difficultyId)
	while state.duel and (state.phase == "starting" or state.phase == "countdown" or state.phase == "playing") do
		local accuracy = GameConfig.getAccuracy(state.stats)
		duelUI:setYou(accuracy, state.combo, state.stats.score)
		DuelProgress:FireServer({ score = state.stats.score, combo = state.combo, accuracy = accuracy })
		task.wait(DUEL_PROGRESS_SECONDS)
	end
end

local function onDuelEvent(event)
	if type(event) ~= "table" then
		return
	end
	if event.type == "start" then
		task.spawn(runDuel, event)
	elseif event.type == "progress" then
		duelUI:setThem(event.accuracy, event.combo, event.score)
	elseif event.type == "invite" then
		duelUI:showInvite(event.from)
	elseif event.type == "declined" then
		menu:toast(event.by .. " said no thanks.", Colors.Red)
	elseif event.type == "result" then
		state.duel = nil
		state.lastDuelOutcome = event.outcome
		task.spawn(duelUI.showResult, duelUI, event)
	end
end

local function openLeaderboard()
	local ok, entries = pcall(function()
		return GetLeaderboard:InvokeServer()
	end)
	menu:showLeaderboard(ok and type(entries) == "table" and entries or {})
	menu:openWindow("leaderboard")
end

-- Lobby buttons and station prompts both land here.
local function openZone(zoneId: string)
	if zoneId == "sit" then
		task.spawn(sitDown)
		return
	end
	if state.phase ~= "lobby" then
		return
	end
	if zoneId == "jam" or zoneId == "play" then
		task.spawn(enterStage)
	elseif zoneId == "leaderboard" then
		duelUI:close()
		task.spawn(openLeaderboard)
	elseif zoneId == "duel" then
		task.spawn(openDuels)
	elseif zoneId == "shop" or zoneId == "customize" or zoneId == "missions" then
		duelUI:close()
		if menu.open == zoneId then
			menu:close()
		else
			menu:openWindow(zoneId)
		end
	end
end

-- The victory moment: the camera swings round to your face while you play your equipped emote.
local VICTORY_MIN_ACCURACY = 0.5
local function playVictory(rank: string)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not head or not root then
		return
	end
	rig:release()
	local emoteId = state.data and state.data.equippedEmote
	VictoryEmote.play(character, emoteId)
	UIKit.playSound("youWin")
	local forward, up = root.CFrame.LookVector, Vector3.yAxis
	local focus = head.Position
	cinematics:play({
		{
			from = CFrame.lookAt(focus + forward * 16 + up * 4 + root.CFrame.RightVector * 6, focus),
			to = CFrame.lookAt(focus + forward * 6 + up * 0.8, focus),
			time = VictoryEmote.DURATION,
			title = "RANK " .. rank .. "!",
			shake = 0.3,
		},
	}, true)
	task.spawn(attachRigWhenSeated)
end

local function onSongResult(result)
	if state.phase ~= "waiting" then
		return
	end
	hud:setVisible(false)
	if not result.ok then
		menu:toast(result.message or "Something went wrong.", Colors.Red)
		showSetList()
		return
	end
	while cinematics.active do -- let the tutorial finale finish first
		task.wait(0.1)
	end
	if (result.accuracy or 0) >= 0.7 then
		announcer:say("win")
	end
	local lostDuel = state.lastDuelOutcome == "lose"
	state.lastDuelOutcome = nil
	if (result.accuracy or 0) >= VICTORY_MIN_ACCURACY and not state.tutorial and not lostDuel then
		playVictory(result.rank)
	end
	state.phase = "results"
	state.lastSongId = result.songId
	idleAtKit()
	menu:showResults(result)
	if result.leveledUp then
		cinematics:flourish("LEVEL " .. result.level .. "!", "You're climbing the charts.")
	end
	if state.tutorial and state.data and not state.data.welcomeCrateClaimed then
		task.wait(CRATE_DELAY)
		local prize = CrateUI.show(playerGui, function()
			return ClaimWelcomeCrate:InvokeServer()
		end)
		state.tutorial = nil
		if prize then
			menu:toast("Equip your " .. prize.name .. " in CUSTOMIZE!", Colors.Green)
		end
	end
end

local function onDataUpdated(data)
	local previousSticks = state.data and state.data.equippedSticks
	state.data = data
	menu:render(data)
	lobbyHud:render(data)
	if data.equippedSticks ~= previousSticks then
		rig:setSticks(stickItem())
	end
	hitFx:setEffect(GameConfig.getItem("effects", data.equippedEffect) or GameConfig.Effects[1])
	announcer:setStyle(GameConfig.getItem("announcers", data.equippedAnnouncer))
end

local function loadData()
	for _ = 1, 20 do
		local ok, data = pcall(function()
			return GetData:InvokeServer()
		end)
		if ok and data then
			return data
		end
		task.wait(0.5)
	end
	return nil
end

function waitForGarage(): Model
	local name = player:GetAttribute("GarageName")
	while not name do
		player:GetAttributeChangedSignal("GarageName"):Wait()
		name = player:GetAttribute("GarageName")
	end
	local garage = workspace:WaitForChild("Plots"):WaitForChild(name)
	garage:WaitForChild("CameraFocus")
	return garage
end

-- Startup ------------------------------------------------------------------------
local function nudgeNewPlayer()
	lobbyHud:showHint("Walk to 🎶 JAM OUT (or press PLAY) to start drumming!")
	while state.tutorial and state.phase ~= "traveling" and not STAGE_PHASES[state.phase] do
		if state.phase == "lobby" then
			lobbyHud:nudgePlay()
		end
		task.wait(NUDGE_SECONDS)
	end
end

local function init()
	bindVenue()
	hitFx = HitFx.new()
	hud = HudUI.new(playerGui, onPadPressed, quitSong)
	cinematics = Cinematics.new(playerGui)
	dayNight = DayNight.new(playerGui)
	beatPulse = BeatPulse.new()
	beatLane = BeatLane.new(playerGui)
	stageBar = StageBar.new(playerGui, {
		onExplore = function()
			task.spawn(exploreVenue)
		end,
		onSit = function()
			task.spawn(sitDown)
		end,
		onLobby = function()
			task.spawn(returnToLobby)
		end,
	})
	player:GetAttributeChangedSignal("Exploring"):Connect(function()
		if state.seatPrompt then
			state.seatPrompt.Enabled = player:GetAttribute("Exploring") == true
		end
	end)
	tutorial = Tutorial.new({
		cinematics = cinematics,
		onDemoHit = function(padId: string)
			SoundService:PlayLocalSound(hitSounds[padId])
			rig:hit(padId)
			escalation:hitPad(padId)
		end,
	})
	announcer = Announcer.new(playerGui)
	duelUI = DuelUI.new(playerGui, {
		onBot = function()
			duelRequest("bot")
		end,
		onQuick = function()
			local result = duelRequest("quick")
			duelUI:setQueued(result.ok and result.queued == true)
		end,
		onCancelQuick = function()
			duelRequest("cancel")
		end,
		onChallenge = function(userId)
			duelRequest("challenge", userId)
		end,
		onRespond = function(isAccepted)
			duelRequest("respond", isAccepted)
		end,
	})
	DuelEvent.OnClientEvent:Connect(onDuelEvent)
	lobbyHud = LobbyHud.new(playerGui, openZone)
	lobbyHud:setVisible(false)
	menu = MenuUI.new(playerGui, {
		onPlaySong = function(songId, difficultyId)
			task.spawn(startSong, songId, nil, difficultyId)
		end,
		onBuy = function(categoryId, itemId)
			callShop(BuyItem, categoryId, itemId)
		end,
		onEquip = function(categoryId, itemId)
			callShop(EquipItem, categoryId, itemId)
		end,
		onOpenCrate = function(crateId)
			if state.isOpeningCrate then
				return
			end
			state.isOpeningCrate = true
			menu:close()
			task.spawn(function()
				CrateUI.show(playerGui, function()
					return OpenCrate:InvokeServer(crateId)
				end, GameConfig.getCrate(crateId))
				state.isOpeningCrate = false
				menu:openWindow("shop")
			end)
		end,
		onPlayAgain = function()
			task.spawn(startSong, state.lastSongId or GameConfig.Songs[1].id, nil, state.difficulty and state.difficulty.id)
		end,
		onSetList = showSetList,
		onClaimMission = function(which)
			local ok, result = pcall(ClaimMission.InvokeServer, ClaimMission, which)
			if ok and type(result) == "table" and result.ok then
				UIKit.playSound("youWin")
				menu:toast(string.format("+🎵 %d Notes!", result.notes), Colors.Green)
			else
				menu:toast(type(result) == "table" and result.message or "Couldn't claim - try again!", Colors.Red)
			end
		end,
		onVenue = function(venueId)
			task.spawn(switchVenue, venueId)
		end,
		onLobby = function()
			task.spawn(returnToLobby)
		end,
	})

	task.spawn(loadControls)
	RunService.Heartbeat:Connect(onHeartbeat)
	SongResult.OnClientEvent:Connect(onSongResult)
	DataUpdated.OnClientEvent:Connect(onDataUpdated)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local zoneId = prompt:GetAttribute("LobbyZone")
		if type(zoneId) == "string" then
			openZone(zoneId)
		end
	end)
	-- Respawning (or the server sending you back) always lands you in the lobby.
	player:GetAttributeChangedSignal("OnStage"):Connect(function()
		if not player:GetAttribute("OnStage") and (STAGE_PHASES[state.phase] or state.phase == "exploring") then
			setupLobby()
		end
	end)
	player.CharacterAdded:Connect(function()
		if state.phase == "lobby" then
			task.defer(useStageCamera, false)
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		local padId = keyToPad[input.KeyCode]
		if padId then
			onPadPressed(padId)
		end
	end)

	local data = loadData()
	if not data then
		warn("[DrumClient] Couldn't load player data from the server")
		return
	end
	onDataUpdated(data)
	setupLobby()
	if not data.tutorialDone then
		state.tutorial = { comboShown = false, crowdShown = false }
		setControlsEnabled(false)
		tutorial:lobbyIntro(player.Character)
		useStageCamera(false)
		setControlsEnabled(true)
		task.spawn(nudgeNewPlayer)
	end
end

init()
