-- Location: StarterPlayer > StarterPlayerScripts > CrowdDancer (ModuleScript)
-- Plays official Roblox dance emotes on the avatar crowd, switching moves every few bars
-- and speeding up with the song. Bigger crowds unlock wilder moves.
-- Fans arrive over time (the server builds avatars one by one), so folders are watched.

local CrowdDancer = {}
CrowdDancer.__index = CrowdDancer

local function anim(id: number): string
	return "rbxassetid://" .. id
end

-- Roblox catalog emotes (animation IDs looked up from the emote assets).
local MOVES = {
	rockOn = anim(10714403700),
	topRock = anim(10714336041),
	highWave = anim(10714362852),
	jumpingCheer = anim(5895324424),
	shuffle = anim(10714371274),
	lineDance = anim(10714383856),
	dorky = anim(10714069471),
	babyDance = anim(10713983178),
	airDance = anim(10713957138),
	floss = anim(10714340543),
	dolphin = anim(10714068222),
	jumpingWave = anim(10714378156),
	breakDance = anim(10714003221),
	idle = anim(507766666), -- default R15 idle: shifting weight between songs
}

local TIER_MOVES = {
	[0] = { "rockOn", "topRock", "highWave", "shuffle" },
	[1] = { "rockOn", "topRock", "jumpingCheer", "shuffle", "lineDance", "babyDance", "highWave" },
	[2] = { "jumpingCheer", "lineDance", "dorky", "airDance", "floss", "dolphin", "jumpingWave", "rockOn" },
	[3] = { "jumpingCheer", "floss", "dolphin", "jumpingWave", "breakDance", "airDance", "dorky" },
	[4] = { "jumpingCheer", "jumpingWave", "breakDance", "airDance" }, -- 100+: frenzy
}
local MAX_TIER = 4
local UNISON_TIER = 3 -- from 60 combo the whole crowd moves together
local LIGHTS_TIER = 1 -- from 10 combo phones and glowsticks come out
local LIGHT_COLORS = { Color3.fromRGB(255, 240, 200), Color3.fromRGB(0, 255, 160), Color3.fromRGB(255, 60, 200), Color3.fromRGB(0, 200, 255) }
local SWITCH_BEATS = 8
local FADE = 0.35
local BASE_BPM = 110 -- emotes are animated around this tempo
local MIN_SPEED, MAX_SPEED = 0.8, 1.3

local function setHidden(model: Instance, hidden: boolean)
	local value = hidden and 1 or 0
	for _, item in ipairs(model:GetDescendants()) do
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.LocalTransparencyModifier = value
		end
	end
end

-- folders = { [tier] = Folder }
function CrowdDancer.new(folders)
	local self = setmetatable({ fans = {}, rng = Random.new(), shownTier = 0, isPlaying = false }, CrowdDancer)
	for tier, folder in pairs(folders) do
		for _, model in ipairs(folder:GetChildren()) do
			self:_add(model, tier)
		end
		folder.ChildAdded:Connect(function(model)
			self:_add(model, tier)
		end)
	end
	return self
end

function CrowdDancer:_add(model: Instance, tier: number)
	local humanoid = model:WaitForChild("Humanoid", 10)
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if not animator then
		return
	end
	local fan = { model = model, tier = tier, animator = animator, tracks = {}, nextSwitch = 0, lag = self.rng:NextNumber(0, 0.15) }
	table.insert(self.fans, fan)
	setHidden(model, tier > self.shownTier)
	self:_play(fan, self.isPlaying and self:_pick(fan) or "idle", 1)
end

function CrowdDancer:_track(fan, move: string): AnimationTrack
	local track = fan.tracks[move]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = MOVES[move]
		track = fan.animator:LoadAnimation(animation)
		track.Looped = true
		fan.tracks[move] = track
	end
	return track
end

function CrowdDancer:_pick(fan): string
	local pool = TIER_MOVES[math.clamp(self.shownTier, 0, MAX_TIER)]
	local move = pool[self.rng:NextInteger(1, #pool)]
	if move == fan.move and #pool > 1 then
		return pool[(table.find(pool, move) % #pool) + 1]
	end
	return move
end

-- A phone screen or a glowstick in the fan's raised hand (hidden until the crowd gets going).
function CrowdDancer:_light(fan)
	if fan.light or not fan.model.Parent then
		return fan.light
	end
	local hand = fan.model:FindFirstChild("RightHand") or fan.model:FindFirstChild("Right Arm")
	if not hand then
		return nil
	end
	local isPhone = self.rng:NextNumber() < 0.5
	local light = Instance.new("Part")
	light.Name = isPhone and "Phone" or "Glowstick"
	light.Size = isPhone and Vector3.new(0.5, 0.9, 0.1) or Vector3.new(0.15, 1.2, 0.15)
	light.Color = isPhone and LIGHT_COLORS[1] or LIGHT_COLORS[self.rng:NextInteger(2, #LIGHT_COLORS)]
	light.Material = Enum.Material.Neon
	light.CanCollide = false
	light.CanQuery = false
	light.CanTouch = false
	light.Massless = true
	light.CFrame = hand.CFrame * CFrame.new(0, -0.6, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = light
	weld.Parent = light
	light.Parent = fan.model
	fan.light = light
	return light
end

function CrowdDancer:_play(fan, move: string, speed: number, isUnison: boolean?)
	if fan.move == move then
		return
	end
	if fan.move then
		self:_track(fan, fan.move):Stop(FADE)
	end
	fan.move = move
	local track = self:_track(fan, move)
	track:Play(FADE)
	track:AdjustSpeed(speed)
	-- start at a random point so neighbors aren't perfect clones (unless the whole crowd is in sync)
	track.TimePosition = isUnison and 0 or self.rng:NextNumber(0, math.max(0, track.Length - 0.1))
end

-- Fans at or below `tier` are visible (the crowd grows as you play).
function CrowdDancer:showTier(tier: number)
	self.shownTier = tier
	for _, fan in ipairs(self.fans) do
		setHidden(fan.model, fan.tier > tier)
		local light = (tier >= LIGHTS_TIER and fan.tier <= tier) and self:_light(fan) or fan.light
		if light then
			light.LocalTransparencyModifier = (tier >= LIGHTS_TIER and fan.tier <= tier) and 0 or 1
		end
	end
end

-- beat = song position in beats; bpm = song tempo. Call every frame.
function CrowdDancer:update(beat: number, isPlaying: boolean, bpm: number?)
	self.isPlaying = isPlaying
	local speed = math.clamp((bpm or BASE_BPM) / BASE_BPM, MIN_SPEED, MAX_SPEED)
	if isPlaying and self.shownTier >= UNISON_TIER then
		-- everyone switches together on the phrase, to the same move, from the same frame
		local phrase = math.floor(beat / SWITCH_BEATS)
		if phrase ~= self.unisonPhrase then
			self.unisonPhrase = phrase
			local pool = TIER_MOVES[math.clamp(self.shownTier, 0, MAX_TIER)]
			local move = pool[phrase % #pool + 1]
			for _, fan in ipairs(self.fans) do
				if fan.tier <= self.shownTier then
					fan.move = fan.move == move and nil or fan.move -- force a restart so they line up
					self:_play(fan, move, speed, true)
					fan.nextSwitch = (phrase + 1) * SWITCH_BEATS
				end
			end
		end
		return
	end
	self.unisonPhrase = nil
	for _, fan in ipairs(self.fans) do
		if fan.tier <= self.shownTier then
			if not isPlaying then
				self:_play(fan, "idle", 1)
				fan.nextSwitch = 0
			elseif fan.move == "idle" or beat - fan.lag >= fan.nextSwitch then
				self:_play(fan, self:_pick(fan), speed)
				fan.nextSwitch = (math.floor(beat / SWITCH_BEATS) + 1) * SWITCH_BEATS
			end
		end
	end
end

function CrowdDancer:reset()
	self:showTier(0)
	for _, fan in ipairs(self.fans) do
		self:_play(fan, "idle", 1)
		fan.nextSwitch = 0
	end
end

return CrowdDancer
