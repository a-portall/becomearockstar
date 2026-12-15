-- Location: StarterPlayer > StarterPlayerScripts > HitFx (ModuleScript)
-- The equipped hit effect: a burst on the drum you hit (sparks, stars, shockwave ring, fire, supernova).
-- Client-only and pooled: one emitter part, a handful of reusable rings.

local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local HitFx = {}
HitFx.__index = HitFx

local RING_POOL = 6
local RING_START = 0.6
local RING_END = 5
local RING_TIME = 0.3
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local STAR_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE_TEXTURE = "rbxasset://textures/particles/fire_main.dds"

local TEXTURE_FOR = { stars = STAR_TEXTURE, fireburst = FIRE_TEXTURE, supernova = SPARK_TEXTURE }

function HitFx.new()
	local self = setmetatable({}, HitFx)
	self.anchor = Instance.new("Part")
	self.anchor.Name = "HitFxAnchor"
	self.anchor.Anchored = true
	self.anchor.CanCollide = false
	self.anchor.CanQuery = false
	self.anchor.CanTouch = false
	self.anchor.Transparency = 1
	self.anchor.Size = Vector3.one * 0.2
	self.emitter = Instance.new("ParticleEmitter")
	self.emitter.Enabled = false
	self.emitter.Lifetime = NumberRange.new(0.25, 0.5)
	self.emitter.Speed = NumberRange.new(8, 16)
	self.emitter.SpreadAngle = Vector2.new(70, 70)
	self.emitter.Drag = 6
	self.emitter.LightEmission = 1
	self.emitter.Transparency = NumberSequence.new(0, 1)
	self.emitter.Parent = self.anchor
	self.anchor.Parent = workspace
	self.rings = {}
	for index = 1, RING_POOL do
		local ring = Instance.new("Part")
		ring.Name = "HitRing" .. index
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.Transparency = 1
		ring.Size = Vector3.new(0.1, RING_START, RING_START)
		ring.Parent = workspace
		self.rings[index] = ring
	end
	self.nextRing = 1
	self:setEffect(nil)
	return self
end

-- effect = a GameConfig.Effects entry.
function HitFx:setEffect(effect)
	self.effect = effect
	if not effect then
		return
	end
	local color = effect.color
	self.emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	self.emitter.Texture = TEXTURE_FOR[effect.id] or SPARK_TEXTURE
	local big = effect.rarity == "legendary" and 1.4 or (effect.rarity == "epic" and 1 or 0.6)
	self.emitter.Size = NumberSequence.new(big, 0)
	self.emitter.Speed = NumberRange.new(6 * big, 14 * big)
	self.emitter.Rotation = NumberRange.new(0, 360)
	self.emitter.RotSpeed = NumberRange.new(-180, 180)
end

function HitFx:_ring(position: Vector3)
	local ring = self.rings[self.nextRing]
	self.nextRing = self.nextRing % #self.rings + 1
	ring.Color = self.effect.color
	ring.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)) -- lie flat on the drum head
	ring.Size = Vector3.new(0.1, RING_START, RING_START)
	ring.Transparency = 0.1
	TweenService:Create(ring, TweenInfo.new(RING_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, RING_END, RING_END),
		Transparency = 1,
	}):Play()
end

-- A short light flash for the rarest effects.
function HitFx:_flash(position: Vector3)
	local flashPart = Instance.new("Part")
	flashPart.Anchored = true
	flashPart.CanCollide = false
	flashPart.CanQuery = false
	flashPart.Transparency = 1
	flashPart.Size = Vector3.one * 0.2
	flashPart.Position = position
	local light = Instance.new("PointLight")
	light.Color = self.effect.color
	light.Range = 14
	light.Brightness = 5
	light.Parent = flashPart
	flashPart.Parent = workspace
	TweenService:Create(light, TweenInfo.new(0.25), { Brightness = 0 }):Play()
	Debris:AddItem(flashPart, 0.3)
end

function HitFx:play(position: Vector3?)
	local effect = self.effect
	if not effect or not position then
		return
	end
	self.anchor.Position = position
	self.emitter:Emit(effect.burst)
	if effect.ring then
		self:_ring(position)
	end
	if effect.rarity == "legendary" then
		self:_flash(position)
	end
end

return HitFx
