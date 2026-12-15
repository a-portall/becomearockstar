-- Minimal Roblox stand-ins so shared modules can load in the plain Luau CLI.
local function enumProxy(path)
	return setmetatable({ _path = path }, {
		__index = function(self, key)
			return enumProxy(self._path .. "." .. key)
		end,
	})
end

Enum = enumProxy("Enum")
Color3 = {
	fromRGB = function(r, g, b)
		return { r = r, g = g, b = b }
	end,
}
-- Location: ReplicatedStorage > GameConfig (ModuleScript)
-- Shared tuning for BECOME A ROCKSTAR. Server and client both read this file.

-- Works in Roblox (script) and in the plain Luau test runner (relative path).
local GearCatalog = require(script and script.Parent:WaitForChild("GearCatalog") or "./GearCatalog")

local GameConfig = {}

GameConfig.GAME_NAME = "BECOME A ROCKSTAR"

GameConfig.Colors = {
	Black = Color3.fromRGB(12, 12, 18),
	Panel = Color3.fromRGB(26, 26, 38),
	PanelLight = Color3.fromRGB(44, 44, 64),
	Gold = Color3.fromRGB(255, 214, 0),
	Blue = Color3.fromRGB(0, 200, 255),
	White = Color3.fromRGB(255, 255, 255),
	Red = Color3.fromRGB(255, 70, 70),
	Green = Color3.fromRGB(80, 255, 140),
	Purple = Color3.fromRGB(170, 90, 255),
	Orange = Color3.fromRGB(255, 140, 0),
	Muted = Color3.fromRGB(150, 150, 175),
	Locked = Color3.fromRGB(70, 70, 85),
}

-- The drum pads. Order = left-to-right on screen.
GameConfig.Pads = {
	{ id = "HiHat", label = "HI-HAT", keyLabel = "A", key = Enum.KeyCode.A, color = Color3.fromRGB(0, 200, 255) },
	{ id = "Snare", label = "SNARE", keyLabel = "S", key = Enum.KeyCode.S, color = Color3.fromRGB(255, 214, 0) },
	{ id = "Kick", label = "KICK", keyLabel = "SPACE", key = Enum.KeyCode.Space, color = Color3.fromRGB(255, 70, 70) },
	{ id = "Tom", label = "TOM", keyLabel = "D", key = Enum.KeyCode.D, color = Color3.fromRGB(170, 90, 255) },
	{ id = "Crash", label = "CRASH", keyLabel = "F", key = Enum.KeyCode.F, color = Color3.fromRGB(80, 255, 140) },
}

-- "Drum freely": every hit is judged against the nearest beat of the song.
-- Windows are seconds away from the beat. Generous on purpose (mobile latency).
GameConfig.Timing = {
	PERFECT_WINDOW = 0.085,
	GOOD_WINDOW = 0.155,
	OK_WINDOW = 0.24,
	GROOVE_LOST_BEATS = 2, -- stop drumming this many beats and the combo drops
	COUNT_IN_BEATS = 3, -- "3", "2", "1" on the last beats before scoring starts ("DRUM!")
	PRE_ROLL_BEATS = 4, -- beats of music before the count-in starts
}

GameConfig.Grades = {
	PERFECT = { points = 300, label = "PERFECT!", color = Color3.fromRGB(255, 214, 0) },
	GOOD = { points = 150, label = "GOOD", color = Color3.fromRGB(80, 255, 140) },
	OK = { points = 50, label = "OK", color = Color3.fromRGB(0, 200, 255) },
	MISS = { points = 0, label = "MISS", color = Color3.fromRGB(255, 70, 70) },
}

GameConfig.Combo = {
	STEP = 10,
	MULTIPLIER_PER_STEP = 0.5,
	MAX_MULTIPLIER = 4,
}

function GameConfig.getMultiplier(combo: number): number
	local steps = math.floor(combo / GameConfig.Combo.STEP)
	return math.min(1 + steps * GameConfig.Combo.MULTIPLIER_PER_STEP, GameConfig.Combo.MAX_MULTIPLIER)
end

-- Garage escalation. Tier index = position in this list.
GameConfig.EscalationTiers = {
	{ combo = 10, name = "THE NEIGHBORS HEARD YOU!" },
	{ combo = 30, name = "THE WALLS CAN'T HOLD YOU!" },
	{ combo = 60, name = "GARAGE LEGEND!!" },
	{ combo = 100, name = "THE WHOLE STREET IS SHAKING!!!" }, -- lightning + fireworks finale
}

function GameConfig.getTier(combo: number): number
	local tier = 0
	for index, tierInfo in ipairs(GameConfig.EscalationTiers) do
		if combo >= tierInfo.combo then
			tier = index
		end
	end
	return tier
end

-- audioId = 0 means "no music yet" (a metronome click plays instead).
-- offset = seconds from the start of the audio to the first beat.
-- Licensed covers from the Roblox Creator Store.
-- offset = audio time of a downbeat; startAt = where play begins (snapped to a beat in code).
-- The music starts COUNT_IN_BEATS before startAt so you hear the groove before scoring.
GameConfig.Songs = {
	{ id = "teen_spirit", name = "Smells Like Teen Spirit", artist = "808SOUL (cover)", genre = "Rock", bpm = 117, offset = 0, startAt = 24, duration = 90, audioId = 97295042546426, unlockLevel = 1 },
	{ id = "back_in_black", name = "Back in Black", artist = "Stephen Keyz (cover)", genre = "Rock", bpm = 91.2, offset = 0, startAt = 16, duration = 90, audioId = 114825088174424, unlockLevel = 1 },
	{ id = "gods_plan", name = "God's Plan", artist = "ScottJohn (cover)", genre = "Hip-Hop", bpm = 75, offset = 0, startAt = 16, duration = 90, audioId = 128196632038950, unlockLevel = 1 },
	-- Phase 2 covers (Creator Store, DistroKid/TooLost uploads). bpm = the original's tempo until
	-- tools/beat_probe.lua measures each cover; startAt = a chorus build.
	{ id = "small_things", name = "All The Small Things", artist = "Cover", genre = "Pop-Punk", bpm = 148, offset = 0, startAt = 30, duration = 90, audioId = 95161157563229, unlockLevel = 3 },
	{ id = "eye_of_tiger", name = "Eye Of The Tiger", artist = "Cover", genre = "Rock", bpm = 97, offset = 0, startAt = 30, duration = 90, audioId = 97766312036526, unlockLevel = 5 },
	{ id = "uptown_funk", name = "Uptown Funk", artist = "Cover", genre = "Funk", bpm = 83, offset = 0.063, startAt = 30, duration = 90, audioId = 92165296831754, unlockLevel = 8 }, -- probe: 166/83 twice (this upload is not 115); verify by ear
	{ id = "blinding_lights", name = "Blinding Lights", artist = "Cover", genre = "Synth", bpm = 171, offset = 0.115, startAt = 30, duration = 90, audioId = 125938670191268, unlockLevel = 12 }, -- probe: 170.9 @ 0.115
	{ id = "gurenge", name = "Gurenge", artist = "Cover (Demon Slayer OP)", genre = "Anime", bpm = 135, offset = 0, startAt = 40, duration = 90, audioId = 85618337212098, unlockLevel = 15 },
}

GameConfig.LobbyMusic = { audioId = 73089021210884, volume = 0.35, bpm = 124, offset = 0 } -- Seven Nation Army (The Dead Hands cover); bpm drives the stadium neon pulse
-- Plays while you sit at a kit before starting a song (free jam). Crossfades out when the count-in starts.
-- "Chillin at Home (alternate without fx)" - APMOfficial (Roblox-licensed), 153 s hip-hop groove.
-- bpm is an estimate until tools/beat_probe.lua measures it; backup: 9046863253 "Poolside" (APM lo-fi).
GameConfig.FreeJamMusic = { audioId = 9042666762, volume = 0.3, bpm = 88, offset = 0, fadeSeconds = 1 }

-- UI + stinger sounds. Mostly Roblox's licensed "(SFX)" library, IDs from the SFX pack file names.
GameConfig.UISounds = {
	click = { id = 9119720940, volume = 0.5 }, -- Switches Clicks Buttons (SFX)
	hover = { id = 10066936758, volume = 0.25 }, -- RBLX UI Hover 02 (SFX)
	open = { id = 15675055424, volume = 0.4 }, -- Roblox_UI_Cute_Pop (Roblox-owned; old 134434584830434 was private)
	close = { id = 15675081158, volume = 0.4 }, -- Roblox_UI_Cute_Goodbye (old 84455342987526 couldn't be shared)
	swoosh = { id = 133820081532712, volume = 0.5 }, -- cutscene bars / cut-ins
	tick = { id = 4621722813, volume = 0.4 }, -- crate reel
	slam = { id = 9125401975, volume = 1 }, -- DRUMMED stamp (Boom Impact Deep, SFX)
	firework = { id = 269146157, volume = 0.7 },
	youWin = { id = 17828922294, volume = 0.8 },
}

-- Audio time of the first scored beat: the first beat at/after startAt.
function GameConfig.firstScoredBeat(song): number
	local beat = 60 / song.bpm
	return song.offset + math.ceil((song.startAt - song.offset) / beat - 1e-6) * beat
end

function GameConfig.getSong(songId: string)
	for _, song in ipairs(GameConfig.Songs) do
		if song.id == songId then
			return song
		end
	end
	return nil
end

-- Venues you can tour. Each player has their own copy, built at their plot (see VenueService).
GameConfig.Venues = {
	{ id = "garage", name = "The Garage", icon = "🏠", unlockLevel = 1, tagline = "Where every legend starts." },
	{ id = "park", name = "City Park Stage", icon = "🌳", unlockLevel = 5, tagline = "Your first real crowd." },
	{ id = "bar", name = "The Underground", icon = "🎤", unlockLevel = 12, tagline = "Dark room. Loud drums." },
}

function GameConfig.getVenue(venueId: string)
	for _, venue in ipairs(GameConfig.Venues) do
		if venue.id == venueId then
			return venue
		end
	end
	return nil
end

-- Gear lives in GearCatalog; these aliases keep older code working.
GameConfig.Kits = GearCatalog.Kits
GameConfig.Sticks = GearCatalog.Sticks
GameConfig.Effects = GearCatalog.Effects
GameConfig.Announcers = GearCatalog.Announcers
GameConfig.Emotes = GearCatalog.Emotes
GameConfig.Rarities = GearCatalog.Rarities
GameConfig.Crates = GearCatalog.Crates
GameConfig.getCrate = GearCatalog.getCrate
GameConfig.rollCrate = GearCatalog.rollCrate
GameConfig.openCrate = GearCatalog.openCrate
GameConfig.DUPLICATE_REFUND = GearCatalog.DUPLICATE_REFUND

function GameConfig.getKit(kitId: string)
	for _, kit in ipairs(GameConfig.Kits) do
		if kit.id == kitId then
			return kit
		end
	end
	return nil
end

function GameConfig.getRarity(rarityId: string)
	for _, rarity in ipairs(GameConfig.Rarities) do
		if rarity.id == rarityId then
			return rarity
		end
	end
	return GameConfig.Rarities[1]
end

-- First-session crate: guaranteed rare or better sticks + Notes.
GameConfig.WelcomeCrate = {
	NOTES = 250,
	DUPLICATE_NOTES = 500, -- if you already own the sticks it rolls
	WEIGHTS = { rare = 50, epic = 35, legendary = 15 },
}

-- roll = 0..1. Returns the stick item the welcome crate gives.
function GameConfig.rollWelcomeCrate(roll: number)
	local weights = GameConfig.WelcomeCrate.WEIGHTS
	local pool, total = {}, 0
	for _, item in ipairs(GameConfig.Sticks) do
		local weight = weights[item.rarity] or 0
		if weight > 0 then
			-- split a rarity's weight across its sticks
			local same = 0
			for _, other in ipairs(GameConfig.Sticks) do
				if other.rarity == item.rarity then
					same += 1
				end
			end
			total += weight / same
			table.insert(pool, { item = item, upTo = total })
		end
	end
	local target = math.clamp(roll, 0, 0.999999) * total
	for _, entry in ipairs(pool) do
		if target < entry.upTo then
			return entry.item
		end
	end
	return pool[#pool].item
end

-- Weekly leaderboards reset at Monday 00:00 UTC. Returns e.g. "W2938" (weeks since 1970-01-05, a Monday).
function GameConfig.weekKey(unixTime: number): string
	local MONDAY_EPOCH = 4 * 86400
	return "W" .. math.floor((unixTime - MONDAY_EPOCH) / (7 * 86400))
end


GameConfig.ShopCategories = GearCatalog.Categories

function GameConfig.getCategory(categoryId: string)
	for _, category in ipairs(GameConfig.ShopCategories) do
		if category.id == categoryId then
			return category
		end
	end
	return nil
end

function GameConfig.getItem(categoryId: string, itemId: string)
	local category = GameConfig.getCategory(categoryId)
	if not category then
		return nil, nil
	end
	for _, item in ipairs(category.list) do
		if item.id == itemId then
			return item, category
		end
	end
	return nil, category
end

-- Shared buy/equip rules. Returns (ok, message). The server is the one that enforces them.
function GameConfig.checkPurchase(data, categoryId: string, itemId: string)
	local item, category = GameConfig.getItem(categoryId, itemId)
	if not item or not category then
		return false, "That item doesn't exist."
	end
	if data[category.owned][item.id] then
		return false, "You already own " .. item.name .. "."
	end
	if item.price == nil then
		return false, item.name .. " only drops from crates."
	end
	if data.level < item.unlockLevel then
		return false, string.format("Reach Level %d to unlock %s.", item.unlockLevel, item.name)
	end
	if data.notes < item.price then
		return false, string.format("You need %d more Notes.", item.price - data.notes)
	end
	return true, item.name .. " unlocked!"
end

function GameConfig.checkEquip(data, categoryId: string, itemId: string)
	local item, category = GameConfig.getItem(categoryId, itemId)
	if not item or not category or not data[category.owned][item.id] then
		return false, "You don't own that yet."
	end
	return true, item.name .. " equipped!"
end

-- Paste Roblox audio asset IDs here (numbers). 0 = use the fallback click.
GameConfig.DrumSounds = {
	HiHat = 95854523038482,
	Snare = 92526824118703,
	Kick = 116067718033274,
	Tom = 86578341911472,
	Crash = 867331312,
}

GameConfig.FallbackSounds = {
	Hit = "rbxasset://sounds/clickfast.wav",
	Tick = "rbxasset://sounds/clickfast.wav",
}

GameConfig.Progression = {
	BASE_XP = 100,
	BASE_NOTES = 50,
	XP_PER_COMBO = 2,
	NOTES_PER_COMBO = 1,
	MIN_HITS_FOR_REWARD = 10, -- stops AFK farming
	MAX_LEVEL = 100,
	LEVEL_XP_BASE = 400,
	LEVEL_XP_STEP = 100,
}

function GameConfig.xpToNextLevel(level: number): number
	local progression = GameConfig.Progression
	return progression.LEVEL_XP_BASE + level * progression.LEVEL_XP_STEP
end

function GameConfig.getAccuracy(counts): number
	local judged = counts.perfect + counts.good + counts.ok + counts.miss
	if judged == 0 then
		return 0
	end
	local weighted = counts.perfect + counts.good * 0.7 + counts.ok * 0.4
	return weighted / judged
end

function GameConfig.getRank(accuracy: number): string
	if accuracy >= 0.95 then
		return "S"
	elseif accuracy >= 0.85 then
		return "A"
	elseif accuracy >= 0.7 then
		return "B"
	elseif accuracy >= 0.5 then
		return "C"
	end
	return "D"
end

-- counts = { perfect, good, ok, miss, maxCombo }; completion = 0..1 of the song played.
-- rewardMultiplier = the difficulty's reward (Easy 1, Normal 1.25, Hard 1.6, Expert 2).
function GameConfig.calculateRewards(counts, completion: number, rewardMultiplier: number?)
	local progression = GameConfig.Progression
	local accuracy = GameConfig.getAccuracy(counts)
	local hits = counts.perfect + counts.good + counts.ok
	local scale = math.clamp(completion, 0, 1) * (rewardMultiplier or 1)
	if hits < progression.MIN_HITS_FOR_REWARD then
		scale = 0
	end
	local performance = 0.5 + accuracy
	return {
		accuracy = accuracy,
		rank = GameConfig.getRank(accuracy),
		xp = math.floor((progression.BASE_XP * performance + counts.maxCombo * progression.XP_PER_COMBO) * scale),
		notes = math.floor((progression.BASE_NOTES * performance + counts.maxCombo * progression.NOTES_PER_COMBO) * scale),
	}
end

GameConfig.DEFAULT_DATA = {
	level = 1,
	xp = 0,
	notes = 0,
	songsPlayed = 0,
	ownedKits = { wood = true },
	equippedKit = "wood",
	ownedSticks = { wood = true },
	equippedSticks = "wood",
	ownedEffects = { sparks = true },
	equippedEffect = "sparks",
	ownedAnnouncers = { hype = true },
	equippedAnnouncer = "hype",
	ownedEmotes = { rockHand = true },
	equippedEmote = "rockHand",
	bestScores = {}, -- [songId] = best score (any difficulty)
	songDifficulty = {}, -- [songId] = last difficulty picked in the set list
	currentVenue = "garage",
	venuesVisited = { garage = true }, -- [venueId] = true after the first-visit fly-through
	missions = { day = -1, list = {}, bonusClaimed = false },
	duelWins = 0,
	weeklyDuelWins = { week = "", wins = 0 },
	cratesOpened = 0,
	tutorialDone = false,
	welcomeCrateClaimed = false,
	dataVersion = 2,
}

GameConfig.DATA_VERSION = 2

-- Upgrades an old save (already reconciled with DEFAULT_DATA) to the current version. Returns a new table.
function GameConfig.migrate(data)
	local result = table.clone(data)
	if (result.dataVersion or 1) < 2 then
		-- v1 -> v2: Fire Sticks became the Epic "Fire Ember" (same id, nothing to move);
		-- v1 had no version stamp, effects or announcers - the defaults above already filled those in.
		result.dataVersion = 2
	end
	return result
end

return GameConfig
