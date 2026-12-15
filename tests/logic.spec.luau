-- Run with: tests/run.sh
local BeatJudge = require("../src/StarterPlayerScripts/BeatJudge")
local GameConfig = require("./generated/GameConfig")
local SongData = require("../src/ReplicatedStorage/SongData")
local Missions = require("../src/ReplicatedStorage/Missions")
local DuelRules = require("../src/ReplicatedStorage/DuelRules")

local passed, failed = 0, 0
local function test(name: string, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("  PASS  " .. name)
	else
		failed += 1
		print("  FAIL  " .. name .. "\n        " .. tostring(err))
	end
end
local function expectEqual(actual, expected)
	if actual ~= expected then
		error(string.format("expected %s, got %s", tostring(expected), tostring(actual)), 2)
	end
end

local TIMING = GameConfig.Timing
-- 120 BPM -> one beat every 0.5s
local function judge()
	return BeatJudge.new(120, 0, TIMING)
end

print("BeatJudge")
test("hit exactly on the beat is PERFECT", function()
	expectEqual(judge():judge(1.0), "PERFECT")
end)
test("hit 0.09s off is GOOD", function()
	expectEqual(judge():judge(1.09), "GOOD")
end)
test("hit 0.2s early is OK", function()
	expectEqual(judge():judge(0.8), "OK")
end)
test("hit halfway between beats is MISS", function()
	expectEqual(judge():judge(1.25), "MISS")
end)
test("same beat only scores once (anti-spam)", function()
	local j = judge()
	expectEqual(j:judge(1.0), "PERFECT")
	expectEqual(j:judge(1.02), nil)
end)
test("a MISS does not use up the next beat", function()
	local j = judge()
	expectEqual(j:judge(1.25), "MISS")
	expectEqual(j:judge(1.5), "PERFECT")
end)
test("hits before the first beat are ignored", function()
	expectEqual(BeatJudge.new(120, 2, TIMING):judge(0.5), nil)
end)
test("song offset shifts the beat grid", function()
	expectEqual(BeatJudge.new(120, 0.3, TIMING):judge(0.8), "PERFECT")
end)
test("groove is not lost before any hit", function()
	expectEqual(judge():isGrooveLost(10), false)
end)
test("groove survives a short rest", function()
	local j = judge()
	j:judge(1.0) -- beat 2
	expectEqual(j:isGrooveLost(2.4), false) -- beat 4
end)
test("groove is lost after 3+ silent beats", function()
	local j = judge()
	j:judge(1.0) -- beat 2
	expectEqual(j:isGrooveLost(2.6), true) -- beat 5
end)
test("rejects a zero bpm", function()
	expectEqual(pcall(BeatJudge.new, 0, 0, TIMING), false)
end)

print("GameConfig")
test("multiplier steps every 10 combo and caps at 4x", function()
	expectEqual(GameConfig.getMultiplier(0), 1)
	expectEqual(GameConfig.getMultiplier(10), 1.5)
	expectEqual(GameConfig.getMultiplier(25), 2)
	expectEqual(GameConfig.getMultiplier(500), 4)
end)
test("escalation tiers at 10 / 30 / 60 combo", function()
	expectEqual(GameConfig.getTier(9), 0)
	expectEqual(GameConfig.getTier(10), 1)
	expectEqual(GameConfig.getTier(30), 2)
	expectEqual(GameConfig.getTier(99), 3)
	expectEqual(GameConfig.getTier(100), 4)
end)
test("accuracy weights grades and is 0 with no hits", function()
	expectEqual(GameConfig.getAccuracy({ perfect = 0, good = 0, ok = 0, miss = 0 }), 0)
	expectEqual(GameConfig.getAccuracy({ perfect = 2, good = 0, ok = 0, miss = 0 }), 1)
end)
test("ranks", function()
	expectEqual(GameConfig.getRank(0.97), "S")
	expectEqual(GameConfig.getRank(0.86), "A")
	expectEqual(GameConfig.getRank(0.1), "D")
end)
test("AFK / under 10 hits earns nothing", function()
	local rewards = GameConfig.calculateRewards({ perfect = 5, good = 0, ok = 0, miss = 0, maxCombo = 5 }, 1)
	expectEqual(rewards.xp, 0)
	expectEqual(rewards.notes, 0)
end)
test("perfect full run rewards", function()
	local rewards = GameConfig.calculateRewards({ perfect = 100, good = 0, ok = 0, miss = 0, maxCombo = 100 }, 1)
	expectEqual(rewards.xp, 350) -- 100 * 1.5 + 100 * 2
	expectEqual(rewards.notes, 175) -- 50 * 1.5 + 100
end)
test("quitting halfway gives half rewards", function()
	local rewards = GameConfig.calculateRewards({ perfect = 100, good = 0, ok = 0, miss = 0, maxCombo = 100 }, 0.5)
	expectEqual(rewards.xp, 175)
end)
test("level curve: 500 XP to reach level 2", function()
	expectEqual(GameConfig.xpToNextLevel(1), 500)
end)
test("every song and kit can be looked up", function()
	for _, song in ipairs(GameConfig.Songs) do
		expectEqual(GameConfig.getSong(song.id), song)
	end
	for _, kit in ipairs(GameConfig.Kits) do
		expectEqual(GameConfig.getKit(kit.id), kit)
	end
	expectEqual(GameConfig.getSong("nope"), nil)
end)

local function expectTrue(value, message)
	if not value then
		error(message or "expected true", 2)
	end
end
local function near(a, b)
	return math.abs(a - b) < 1e-6
end

print("\nShop")
local function playerData(overrides)
	local data = {
		level = 5,
		notes = 1000,
		ownedKits = { wood = true },
		equippedKit = "wood",
		ownedSticks = { wood = true },
		equippedSticks = "wood",
	}
	for key, value in pairs(overrides or {}) do
		data[key] = value
	end
	return data
end
test("every shop item can be looked up by category", function()
	for _, category in ipairs(GameConfig.ShopCategories) do
		for _, item in ipairs(category.list) do
			local found, foundCategory = GameConfig.getItem(category.id, item.id)
			expectEqual(found, item)
			expectEqual(foundCategory, category)
		end
	end
	expectEqual((GameConfig.getItem("sticks", "nope")), nil)
	expectEqual((GameConfig.getItem("hats", "wood")), nil)
end)
test("buying sticks you can afford works", function()
	local ok = GameConfig.checkPurchase(playerData(), "sticks", "glow")
	expectTrue(ok)
end)
test("can't buy what you already own", function()
	local ok, message = GameConfig.checkPurchase(playerData(), "sticks", "wood")
	expectEqual(ok, false)
	expectTrue(string.find(message, "already own") ~= nil, message)
end)
test("can't buy below the unlock level", function()
	local ok, message = GameConfig.checkPurchase(playerData({ level = 1 }), "sticks", "glow")
	expectEqual(ok, false)
	expectTrue(string.find(message, "Level 2") ~= nil, message)
end)
test("can't buy without enough Notes", function()
	local ok, message = GameConfig.checkPurchase(playerData({ notes = 100 }), "sticks", "glow")
	expectEqual(ok, false)
	expectTrue(string.find(message, "500 more") ~= nil, message)
end)
test("can only equip owned items", function()
	expectEqual((GameConfig.checkEquip(playerData(), "sticks", "gold")), false)
	expectEqual((GameConfig.checkEquip(playerData(), "kits", "wood")), true)
end)
test("new saves start with classic sticks", function()
	expectEqual(GameConfig.DEFAULT_DATA.ownedSticks.wood, true)
	expectEqual(GameConfig.DEFAULT_DATA.equippedSticks, "wood")
end)

print("\nDifficulty + charts")
test("every difficulty tightens or keeps the windows and raises rewards", function()
	local previous = nil
	for _, difficulty in ipairs(SongData.Difficulties) do
		expectTrue(difficulty.perfect < difficulty.good and difficulty.good < difficulty.ok, difficulty.id)
		if previous then
			expectTrue(difficulty.ok <= previous.ok and difficulty.reward > previous.reward, difficulty.id)
		end
		previous = difficulty
	end
end)
test("easy and normal have no chart; hard and expert do", function()
	expectEqual(SongData.buildChart("Rock", 32, SongData.getDifficulty("easy")), nil)
	expectEqual(SongData.buildChart("Rock", 32, SongData.getDifficulty("normal")), nil)
	expectEqual(#SongData.buildChart("Rock", 32, SongData.getDifficulty("hard")), 32) -- one per quarter
	expectEqual(#SongData.buildChart("Rock", 32, SongData.getDifficulty("expert")), 64) -- one per eighth
end)
test("charts land exactly on the beat grid and open each phrase with a crash", function()
	for genre in pairs(SongData.Grooves) do
		local chart = SongData.buildChart(genre, 64, SongData.getDifficulty("expert"))
		for _, note in ipairs(chart) do
			expectTrue(near((note.beat * 2) % 1, 0), genre .. " off-grid at " .. note.beat)
			expectTrue(note.pad ~= nil, genre .. " has an unknown drum letter")
		end
		expectEqual(chart[1].pad, "Crash")
	end
end)
test("expert plays a fill in the 8th bar", function()
	local chart = SongData.buildChart("Rock", 64, SongData.getDifficulty("expert"))
	local fillPads = {}
	for _, note in ipairs(chart) do
		if note.beat >= 28 and note.beat < 32 then
			fillPads[note.pad] = true
		end
	end
	expectTrue(fillPads.Tom, "no toms in the fill")
end)
local function chartJudge(notes, difficultyId)
	local difficulty = SongData.getDifficulty(difficultyId or "hard")
	return BeatJudge.new(120, 0, SongData.timingFor(difficulty, TIMING), { notes = notes })
end
test("chart: right drum on time is PERFECT", function()
	local j = chartJudge({ { beat = 2, pad = "Snare" } })
	expectEqual((j:judge(1.0, "Snare")), "PERFECT")
end)
test("chart: wrong drum on time only scores OK", function()
	local j = chartJudge({ { beat = 2, pad = "Snare" } })
	expectEqual((j:judge(1.0, "Kick")), "OK")
end)
test("chart: each note scores once, then extra hits miss", function()
	local j = chartJudge({ { beat = 2, pad = "Snare" } })
	j:judge(1.0, "Snare")
	expectEqual((j:judge(1.02, "Snare")), "MISS")
end)
test("chart: two close notes are both playable", function()
	local j = chartJudge({ { beat = 2, pad = "Kick" }, { beat = 2.5, pad = "HiHat" } }, "expert")
	expectEqual((j:judge(1.0, "Kick")), "PERFECT")
	expectEqual((j:judge(1.25, "HiHat")), "PERFECT")
end)
test("chart: hits before the chart starts don't count", function()
	local j = chartJudge({ { beat = 8, pad = "Kick" } })
	expectEqual((j:judge(0.5, "Kick")), nil)
end)
test("normal: off-beat eighths score and are flagged", function()
	local j = BeatJudge.new(120, 0, TIMING, { subdivision = 2 })
	local grade, isOffbeat = j:judge(1.25) -- beat 2.5
	expectEqual(grade, "PERFECT")
	expectEqual(isOffbeat, true)
	local onGrade, onOffbeat = j:judge(1.5) -- beat 3
	expectEqual(onGrade, "PERFECT")
	expectEqual(onOffbeat, false)
end)
test("normal: a stray hit between eighths is ignored, not a miss", function()
	local j = BeatJudge.new(60, 0, TIMING, { subdivision = 2 }) -- eighths every 0.5 s
	expectEqual((j:judge(1.25)), nil) -- 0.25 s from both slots (past OK), nearest slot is an off-beat
end)

print("\nMissions")
test("each day deals 3 different missions, the same for everyone", function()
	for day = 20000, 20030 do
		local ids = Missions.dailyIds(day)
		expectEqual(#ids, 3)
		expectTrue(ids[1] ~= ids[2] and ids[2] ~= ids[3] and ids[1] ~= ids[3], "duplicate on day " .. day)
		local again = Missions.dailyIds(day)
		expectEqual(ids[1] .. ids[2] .. ids[3], again[1] .. again[2] .. again[3])
	end
end)
test("missions reset at 00:00 UTC", function()
	local monday = 1797206400
	expectEqual(Missions.dayIndex(monday - 1) + 1, Missions.dayIndex(monday))
	local state = Missions.refresh(nil, 5)
	expectEqual(Missions.refresh(state, 5), state)
	expectTrue(Missions.refresh(state, 6) ~= state)
end)
test("songs advance missions and progress caps at the goal", function()
	local state = { day = 1, list = { { id = "play3", progress = 0, claimed = false }, { id = "perfects25", progress = 20, claimed = false }, { id = "newVenue", progress = 0, claimed = false } }, bonusClaimed = false }
	local run = { songId = "x", accuracy = 0.9, maxCombo = 10, perfect = 40, venueId = "park" }
	local after = Missions.recordSong(state, run)
	expectEqual(after.list[1].progress, 1)
	expectEqual(after.list[2].progress, 25)
	expectEqual(after.list[3].progress, 1)
	expectEqual(state.list[1].progress, 0) -- input untouched
end)
test("claiming pays once, only when done; bonus needs all three", function()
	local state = { day = 1, list = { { id = "combo50", progress = 1, claimed = false }, { id = "play3", progress = 1, claimed = false }, { id = "featured", progress = 1, claimed = false } }, bonusClaimed = false }
	local ok, notes, after = Missions.claim(state, 1)
	expectTrue(ok)
	expectEqual(notes, 300)
	expectEqual((Missions.claim(after, 1)), false)
	expectEqual((Missions.claim(after, 2)), false) -- play3 is 1/3
	expectEqual((Missions.claim(after, "bonus")), false)
end)
test("the featured song is one everybody owns", function()
	for day = 0, 10 do
		local song = GameConfig.getSong(Missions.featuredSongId(day, GameConfig.Songs))
		expectEqual(song.unlockLevel, 1)
	end
end)

print("\nDuels")
test("duel tie-break: accuracy, then max combo, then score", function()
	expectEqual(DuelRules.winner({ accuracy = 0.9, maxCombo = 5, score = 1 }, { accuracy = 0.8, maxCombo = 99, score = 999 }), "a")
	expectEqual(DuelRules.winner({ accuracy = 0.9, maxCombo = 5, score = 999 }, { accuracy = 0.9, maxCombo = 6, score = 1 }), "b")
	expectEqual(DuelRules.winner({ accuracy = 0.9, maxCombo = 6, score = 10 }, { accuracy = 0.9, maxCombo = 6, score = 11 }), "b")
	expectEqual(DuelRules.winner({ accuracy = 0.9, maxCombo = 6, score = 10 }, { accuracy = 0.9, maxCombo = 6, score = 10 }), "draw")
end)
test("duel songs are ones both players own", function()
	local shared = DuelRules.sharedSongs(GameConfig.Songs, 20, 3)
	for _, song in ipairs(shared) do
		expectTrue(song.unlockLevel <= 3, song.id)
	end
	expectTrue(#shared >= 3)
end)
test("the rival bot stays in a fair range and never beats a perfect run", function()
	for step = 0, 20 do
		local run = DuelRules.botRun(step * 3, 120, step / 20, 1 - step / 20)
		expectTrue(run.accuracy >= 0.5 and run.accuracy <= 0.96, tostring(run.accuracy))
		expectTrue(run.maxCombo >= 1 and run.maxCombo <= 120)
		expectEqual(DuelRules.winner({ accuracy = 1, maxCombo = 120, score = 0 }, run), "a")
	end
end)

print("\nGear + crates + data")
test("every crate's odds add up to 100%", function()
	for _, crate in ipairs(GameConfig.Crates) do
		local total = 0
		for _, chance in pairs(crate.odds) do
			total += chance
		end
		expectTrue(near(total, 100), crate.id .. " adds to " .. total)
	end
end)
test("crate rolls follow the odds bands", function()
	local standard = GameConfig.getCrate("standard")
	expectEqual(GameConfig.rollCrate(standard, 0, 0).rarity, "common")
	expectEqual(GameConfig.rollCrate(standard, 0.69, 0.5).rarity, "common")
	expectEqual(GameConfig.rollCrate(standard, 0.71, 0.5).rarity, "rare")
	expectEqual(GameConfig.rollCrate(standard, 0.96, 0.5).rarity, "epic")
	expectEqual(GameConfig.rollCrate(standard, 0.999, 0.99).rarity, "legendary")
end)
test("legend crate never gives commons", function()
	local legend = GameConfig.getCrate("legend")
	for step = 0, 200 do
		local result = GameConfig.rollCrate(legend, step / 200, (step * 7 % 200) / 200)
		expectTrue(result.rarity ~= "common", "rolled common at " .. step)
		expectEqual(result.item.rarity, result.rarity)
	end
end)
test("every rarity has something to drop", function()
	for _, rarity in ipairs(GameConfig.Rarities) do
		local count = 0
		for _, category in ipairs(GameConfig.ShopCategories) do
			for _, item in ipairs(category.list) do
				if item.rarity == rarity.id then
					count += 1
				end
			end
		end
		expectTrue(count > 0, rarity.id)
	end
end)
test("legendaries can't be bought, only unboxed", function()
	local ok, message = GameConfig.checkPurchase(playerData({ notes = 999999, level = 50 }), "sticks", "meteor")
	expectEqual(ok, false)
	expectTrue(string.find(message, "crates") ~= nil, message)
end)
test("new saves start with every category's free item equipped", function()
	for _, category in ipairs(GameConfig.ShopCategories) do
		local equipped = GameConfig.DEFAULT_DATA[category.equipped]
		expectTrue(GameConfig.DEFAULT_DATA[category.owned][equipped], category.id)
	end
end)
test("opening a crate charges, grants, and refunds duplicates", function()
	local data = playerData({ notes = 600, ownedEffects = { sparks = true }, cratesOpened = 0 })
	local ok, result, after = GameConfig.openCrate(data, "standard", 0, 0) -- first common in the catalog
	expectTrue(ok, tostring(result))
	expectEqual(data.notes, 600) -- input untouched
	local category = GameConfig.getCategory(result.categoryId)
	if result.isDuplicate then
		expectEqual(after.notes, 600 - 500 + 250)
	else
		expectEqual(after.notes, 100)
		expectTrue(after[category.owned][result.itemId])
	end
	expectEqual(after.cratesOpened, 1)
	local okAgain = GameConfig.openCrate(after, "standard", 0, 0)
	expectEqual(okAgain, false) -- can't afford a second one
end)
test("crates check level and Notes", function()
	expectEqual((GameConfig.openCrate(playerData({ level = 1 }), "legend", 0, 0)), false)
	expectEqual((GameConfig.openCrate(playerData({ notes = 10 }), "standard", 0, 0)), false)
	expectEqual((GameConfig.openCrate(playerData(), "nope", 0, 0)), false)
end)
test("v1 saves migrate to v2 without losing progress", function()
	local old = { level = 7, notes = 1234, ownedSticks = { wood = true, fire = true }, equippedSticks = "fire" }
	local migrated = GameConfig.migrate(old)
	expectEqual(migrated.dataVersion, 2)
	expectEqual(migrated.notes, 1234)
	expectEqual(migrated.equippedSticks, "fire")
	expectEqual(old.dataVersion, nil) -- original untouched
end)

print("\nSongs + crate + weeks")
test("first scored beat lands on a beat at or after startAt", function()
	local song = { bpm = 120, offset = 0.2, startAt = 10 }
	local first = GameConfig.firstScoredBeat(song)
	expectTrue(first >= 10 and first < 10.5)
	expectTrue(near(((first - 0.2) / 0.5) % 1, 0) or near(((first - 0.2) / 0.5) % 1, 1))
end)
test("every song has music, a tempo and room for the count-in", function()
	for _, song in ipairs(GameConfig.Songs) do
		expectTrue(song.audioId > 0 and song.bpm > 0, song.id)
		local preRoll = (GameConfig.Timing.COUNT_IN_BEATS + GameConfig.Timing.PRE_ROLL_BEATS) * 60 / song.bpm
		expectTrue(GameConfig.firstScoredBeat(song) - preRoll >= 0, song.id .. " starts before the track")
	end
end)
test("welcome crate never gives common sticks", function()
	for step = 0, 100 do
		local item = GameConfig.rollWelcomeCrate(step / 100)
		expectTrue(item.rarity ~= "common", "rolled " .. item.id)
	end
end)
test("welcome crate can give every rarity it promises", function()
	local seen = {}
	for step = 0, 1000 do
		seen[GameConfig.rollWelcomeCrate(step / 1000).rarity] = true
	end
	expectTrue(seen.rare and seen.epic and seen.legendary)
end)
test("week key changes at Monday 00:00 UTC", function()
	local monday = 1797206400 -- Mon 2026-12-14 00:00 UTC
	expectTrue(GameConfig.weekKey(monday - 1) ~= GameConfig.weekKey(monday))
	expectEqual(GameConfig.weekKey(monday), GameConfig.weekKey(monday + 6 * 86400 + 86399))
end)

print("\nStickMotion")
local StickMotion = require("../src/StarterPlayerScripts/StickMotion")
test("a hit swings down, bounces up, then settles", function()
	local phase, alpha = StickMotion.sample(0)
	expectEqual(phase, "down")
	expectTrue(near(alpha, 0))
	phase, alpha = StickMotion.sample(StickMotion.DOWN_TIME / 2)
	expectEqual(phase, "down")
	expectTrue(near(alpha, 0.5))
	phase, alpha = StickMotion.sample(StickMotion.DOWN_TIME + StickMotion.UP_TIME / 2)
	expectEqual(phase, "up")
	expectTrue(near(alpha, 0.5))
	phase = StickMotion.sample(StickMotion.DOWN_TIME + StickMotion.UP_TIME + 0.01)
	expectEqual(phase, "return")
	phase, alpha = StickMotion.sample(10)
	expectEqual(phase, "rest")
	expectTrue(near(alpha, 1))
end)
test("pads map to the hand or foot that plays them", function()
	expectEqual(StickMotion.LIMB_FOR_PAD.HiHat, "left")
	expectEqual(StickMotion.LIMB_FOR_PAD.Snare, "left")
	expectEqual(StickMotion.LIMB_FOR_PAD.Tom, "right")
	expectEqual(StickMotion.LIMB_FOR_PAD.Crash, "right")
	expectEqual(StickMotion.LIMB_FOR_PAD.Kick, "foot")
end)

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
	error("tests failed")
end
