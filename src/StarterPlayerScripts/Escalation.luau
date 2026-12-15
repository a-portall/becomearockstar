-- Location: StarterPlayer > StarterPlayerScripts > Escalation (ModuleScript)
-- Makes the garage react to your drumming. All changes are local to your screen.
-- Tier 1: neighbors show up. Tier 2: walls + roof blow away, block party, spotlights.
-- Tier 3: pyro, sparks, color-cycling lights.
-- Tier 4 (100 combo): lightning strikes the street and fireworks go off on the beat.

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local CrowdDancer = require(script.Parent:WaitForChild("CrowdDancer"))

local Escalation = {}
Escalation.__index = Escalation

local Colors = GameConfig.Colors
local BREAKAWAY_DISTANCE = 45
local BREAKAWAY_TIME = 1.6
local BULB_FLASH = 1.8
local PAD_FLASH_BRIGHTNESS = 5
local PAD_FLASH_TIME = 0.18
local SPARK_BURST = 25
local SPOT_COLORS = { Colors.Gold, Colors.Blue, Colors.Red, Colors.Purple, Colors.Green }
local FINALE_EVERY_BEATS = 2
local BOLT_SEGMENTS = 7
local BOLT_HEIGHT = 90
local BOLT_LIFE = 0.22
local FIREWORK_LIFE = 1.4
local FIREWORK_SPARKS = 80
local FINALE_SPREAD = 60 -- studs either side of the driveway
local FINALE_DEPTH = { 40, 110 } -- how far down the street (garage-local Z)

local finaleFolder = Instance.new("Folder")
finaleFolder.Name = "FinaleFx"

local function fxPart(size: Vector3, cframe: CFrame, color: Color3): Part
	local newPart = Instance.new("Part")
	newPart.Anchored = true
	newPart.CanCollide = false
	newPart.CanQuery = false
	newPart.CanTouch = false
	newPart.CastShadow = false
	newPart.Material = Enum.Material.Neon
	newPart.Color = color
	newPart.Size = size
	newPart.CFrame = cframe
	newPart.Parent = finaleFolder
	return newPart
end

-- A jagged neon bolt from the sky to `ground`, with a flash of light.
local function strikeLightning(ground: Vector3)
	local points = { ground + Vector3.new(0, BOLT_HEIGHT, 0) }
	for index = 1, BOLT_SEGMENTS - 1 do
		local height = BOLT_HEIGHT * (1 - index / BOLT_SEGMENTS)
		table.insert(points, ground + Vector3.new(math.random(-6, 6), height, math.random(-6, 6)))
	end
	table.insert(points, ground)
	local flash
	for index = 1, #points - 1 do
		local from, to = points[index], points[index + 1]
		local bolt = fxPart(Vector3.new(0.7, 0.7, (to - from).Magnitude), CFrame.lookAt((from + to) / 2, to), Color3.fromRGB(200, 230, 255))
		if index == #points - 1 then
			flash = Instance.new("PointLight")
			flash.Range = 60
			flash.Brightness = 8
			flash.Color = Color3.fromRGB(180, 210, 255)
			flash.Parent = bolt
		end
		TweenService:Create(bolt, TweenInfo.new(BOLT_LIFE), { Transparency = 1 }):Play()
		task.delay(BOLT_LIFE, bolt.Destroy, bolt)
	end
end

-- A firework shell bursting high over the street.
local function launchFirework(position: Vector3)
	local color = SPOT_COLORS[math.random(1, #SPOT_COLORS)]
	local shell = fxPart(Vector3.new(1, 1, 1), CFrame.new(position), color)
	shell.Transparency = 1
	local burst = Instance.new("ParticleEmitter")
	burst.Color = ColorSequence.new(color, Colors.White)
	burst.LightEmission = 1
	burst.Lifetime = NumberRange.new(0.8, 1.2)
	burst.Speed = NumberRange.new(35, 50)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Drag = 2.5
	burst.Acceleration = Vector3.new(0, -12, 0)
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0) })
	burst.Transparency = NumberSequence.new(0, 1)
	burst.Enabled = false
	burst.Parent = shell
	burst:Emit(FIREWORK_SPARKS)
	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = 50
	glow.Brightness = 4
	glow.Parent = shell
	TweenService:Create(glow, TweenInfo.new(FIREWORK_LIFE), { Brightness = 0 }):Play()
	task.delay(FIREWORK_LIFE + 0.4, shell.Destroy, shell)
end

local function setVisible(container: Instance, visible: boolean)
	for _, item in ipairs(container:GetDescendants()) do
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.Transparency = visible and 0 or 1
		end
	end
end

local function collect(container: Instance, className: string)
	local found = {}
	for _, item in ipairs(container:GetDescendants()) do
		if item:IsA(className) then
			table.insert(found, item)
		end
	end
	return found
end

-- Each drum gets a hidden light that flashes on hit (so it never fights the kit's colors).
local function makeHitFlash(part: BasePart, color: Color3): PointLight
	local light = part:FindFirstChild("HitFlash") or Instance.new("PointLight")
	light.Name = "HitFlash"
	light.Color = color
	light.Range = 10
	light.Brightness = 0
	light.Parent = part
	return light
end

function Escalation.new(garage: Model)
	local self = setmetatable({}, Escalation)
	self.garage = garage
	self.tier = 0
	self.cycleSpots = false
	self.isFinale = false
	self.tweens = {}
	finaleFolder.Parent = workspace

	self.crowds = {
		[0] = garage:WaitForChild("Crowd0"),
		[1] = garage:WaitForChild("Crowd1"),
		[2] = garage:WaitForChild("Crowd2"),
	}
	self.dancer = CrowdDancer.new(self.crowds)

	self.breakaway = {}
	for _, part in ipairs(collect(garage:WaitForChild("Breakaway"), "BasePart")) do
		table.insert(self.breakaway, { part = part, cframe = part.CFrame, transparency = part.Transparency })
	end
	self.posterGuis = collect(garage.Breakaway, "SurfaceGui")

	local bulb = garage:WaitForChild("Decor"):WaitForChild("Bulb")
	self.bulbLight = bulb:FindFirstChildOfClass("PointLight")
	self.bulbBrightness = self.bulbLight and self.bulbLight.Brightness or 1

	local showFx = garage:WaitForChild("ShowFx")
	self.spotRigs = showFx:WaitForChild("Spotlights")
	self.spotLights = collect(self.spotRigs, "SpotLight")
	self.pyro = showFx:WaitForChild("Pyro")
	self.fires = collect(self.pyro, "Fire")
	self.sparks = collect(self.pyro, "ParticleEmitter")

	self.padLights = {}
	local kit = garage:WaitForChild("DrumKit")
	for _, pad in ipairs(GameConfig.Pads) do
		local part = kit:FindFirstChild(pad.id)
		if part then
			self.padLights[pad.id] = makeHitFlash(part, pad.color)
		end
	end

	self:reset()
	return self
end

function Escalation:_track(tween: Tween)
	table.insert(self.tweens, tween)
	tween:Play()
end

function Escalation:reset()
	for _, tween in ipairs(self.tweens) do
		tween:Cancel()
	end
	self.tweens = {}
	self.tier = 0
	self.cycleSpots = false
	self.isFinale = false
	finaleFolder:ClearAllChildren()

	self.dancer:reset()
	for _, entry in ipairs(self.breakaway) do
		entry.part.CFrame = entry.cframe
		entry.part.Transparency = entry.transparency
	end
	for _, gui in ipairs(self.posterGuis) do
		gui.Enabled = true
	end

	setVisible(self.spotRigs, false)
	for _, spot in ipairs(self.spotLights) do
		spot.Enabled = false
		spot.Color = Colors.Gold
	end
	setVisible(self.pyro, false)
	for _, fire in ipairs(self.fires) do
		fire.Enabled = false
	end
	for _, emitter in ipairs(self.sparks) do
		emitter.Enabled = false
	end
	if self.bulbLight then
		self.bulbLight.Brightness = self.bulbBrightness
	end
end

function Escalation:_blowAway()
	for _, gui in ipairs(self.posterGuis) do
		gui.Enabled = false
	end
	for _, entry in ipairs(self.breakaway) do
		local direction = entry.part:GetAttribute("BlowDir") or Vector3.yAxis
		local spin = CFrame.Angles(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
		local target = (entry.cframe + direction.Unit * BREAKAWAY_DISTANCE) * spin
		local info = TweenInfo.new(BREAKAWAY_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		self:_track(TweenService:Create(entry.part, info, { CFrame = target, Transparency = 1 }))
	end
end

function Escalation:_applyTier(tier: number)
	self.dancer:showTier(tier)
	if tier == 2 then
		self:_blowAway()
		setVisible(self.spotRigs, true)
		for _, spot in ipairs(self.spotLights) do
			spot.Enabled = true
		end
	elseif tier == 3 then
		setVisible(self.pyro, true)
		for _, fire in ipairs(self.fires) do
			fire.Enabled = true
		end
		for _, emitter in ipairs(self.sparks) do
			emitter.Enabled = true
		end
		self.cycleSpots = true
	elseif tier == 4 then
		self.isFinale = true
	end
end

-- Tier 4: every other beat, lightning hits the street and a firework bursts overhead.
function Escalation:_finaleBeat()
	local origin = self.garage:GetPivot()
	if self.garage:GetAttribute("Indoor") then
		-- indoors: no lightning, the bursts go off just under the (missing) ceiling
		launchFirework((origin * CFrame.new(math.random(-20, 20), 13, math.random(2, 26))).Position)
		return
	end
	local x = math.random(-FINALE_SPREAD, FINALE_SPREAD)
	local z = math.random(FINALE_DEPTH[1], FINALE_DEPTH[2])
	strikeLightning((origin * CFrame.new(x, 0, z)).Position)
	launchFirework((origin * CFrame.new(-x * 0.6, math.random(45, 70), z + 20)).Position)
end

-- Only goes up during a song. Walls don't rebuild themselves mid-show.
function Escalation:setTier(tier: number)
	for nextTier = self.tier + 1, tier do
		self:_applyTier(nextTier)
	end
	self.tier = math.max(self.tier, tier)
end

function Escalation:onBeat(beatIndex: number)
	if self.bulbLight then
		self.bulbLight.Brightness = self.bulbBrightness * BULB_FLASH
	end
	if self.isFinale and beatIndex % FINALE_EVERY_BEATS == 0 then
		self:_finaleBeat()
	end
	if self.cycleSpots then
		local color = SPOT_COLORS[(beatIndex % #SPOT_COLORS) + 1]
		for _, spot in ipairs(self.spotLights) do
			spot.Color = color
		end
	end
end

function Escalation:hitPad(padId: string)
	local light = self.padLights[padId]
	if light then
		light.Brightness = PAD_FLASH_BRIGHTNESS
		TweenService:Create(light, TweenInfo.new(PAD_FLASH_TIME), { Brightness = 0 }):Play()
	end
	if padId == "Crash" and self.tier >= 3 then
		for _, emitter in ipairs(self.sparks) do
			emitter:Emit(SPARK_BURST)
		end
	end
end

-- Call every frame: the crowd dances to the beat, the bulb settles back down.
-- beat = song position in beats; isPlaying = false between songs (the crowd just sways).
function Escalation:update(deltaTime: number, beat: number, isPlaying: boolean, bpm: number?)
	self.dancer:update(beat, isPlaying, bpm)
	if self.bulbLight and self.bulbLight.Brightness > self.bulbBrightness then
		local settled = self.bulbLight.Brightness - deltaTime * self.bulbBrightness * 4
		self.bulbLight.Brightness = math.max(self.bulbBrightness, settled)
	end
end

return Escalation
