-- Location: StarterPlayer > StarterPlayerScripts > DrummerRig (ModuleScript)
-- Puts drumsticks in your avatar's hands and swings the right limb onto the right drum:
--   A (hi-hat) and S (snare) = left hand, D (tom) and F (crash) = right hand, SPACE (kick) = right foot.
-- Uses IKControl (Roblox inverse kinematics) on R15 avatars. R6 avatars just hold the sticks.
-- The rest of the body plays along too: head nods on the beat and glances at the crowd,
-- the torso sways and leans into each hit, elbows flare out, and the left foot taps the hi-hat pedal.

local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("GameConfig"))
local StickMotion = require(script.Parent:WaitForChild("StickMotion"))

local DrummerRig = {}
DrummerRig.__index = DrummerRig

local STICK_LENGTH = 1.9
local STICK_THICKNESS = 0.16
local GRIP_FROM_BUTT = 0.3 -- how much stick pokes out behind your fist
local STICK_REACH = STICK_LENGTH - GRIP_FROM_BUTT -- fist to tip
local HOVER_HEIGHT = 1.2 -- hands lift this far after each hit (big, whole-arm strokes)
local REST_LIFT = 0.3 -- between hits, hands wait just above striking height
local MAX_STICK_SHARE = 0.6 -- for drums close to the body, the stick never covers more than this share
local FOOT_SIDE = 0.5 -- the kick pedal sits under the right foot
local STRIKE_TOWARD_DRUMMER = 0.35 -- hit the near half of the drum head, like a real drummer
local PEDAL_FROM_SEAT = 0.55 -- kick pedal sits this share of the way from stool to kick drum
local PEDAL_HEIGHT = 0.3
local FOOT_LIFT = 0.45
local IDLE_BOB = 0.06
local TRAIL_LIFETIME = 0.16
local R6_GRIP_DROP = 0.9
local REST_PAD = { left = "Snare", right = "Tom" }
local POINT_DOWN_THE_ARM = CFrame.Angles(math.pi / 2, 0, 0) -- turns lookAt's -Z into the hand's -Y
local NOD = { playing = 0.2, idle = 0.07 } -- head nod depth (radians) on each beat
local SWAY = { playing = 0.05, idle = 0.02 }
local LEAN_YAW = 0.16 -- torso turns toward the drum being hit
local LEAN_RECOVER = 3 -- per second
local GLANCE_EVERY = { 3, 7 } -- seconds between looks at the crowd
local GLANCE_TIME = 1.2
local GLANCE_YAW = 0.55
local HAT_PEDAL_SHARE = 0.45 -- hi-hat pedal sits this share of the way from stool to hi-hat stand
local HAT_TAP_LIFT = 0.35
local ELBOW_OUT = 2.2 -- IK pole: elbows point out + back like a real drummer

local function invisiblePart(name: string, parent: Instance): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Parent = parent
	return part
end

-- Point on top of a drum/cymbal, nudged toward the stool.
local function strikePoint(part: BasePart, seatPosition: Vector3): Vector3
	local top = part.CFrame:PointToWorldSpace(Vector3.new(part.Size.X / 2, 0, 0))
	local toward = (seatPosition - top) * Vector3.new(1, 0, 1)
	if toward.Magnitude > 0.01 then
		top += toward.Unit * (part.Size.Y / 2) * STRIKE_TOWARD_DRUMMER
	end
	return top
end

local function aimAt(position: Vector3, aim: Vector3): CFrame
	if (aim - position).Magnitude < 0.01 then
		return CFrame.new(position)
	end
	return CFrame.lookAt(position, aim) * POINT_DOWN_THE_ARM
end

function DrummerRig.new(kit: Model)
	local self = setmetatable({ kit = kit, seat = kit:WaitForChild("DrumSeat"), parts = {}, limbs = nil }, DrummerRig)
	local seatPosition = self.seat.Position
	self.strikes = {}
	for _, pad in ipairs(GameConfig.Pads) do
		local part = kit:WaitForChild(pad.id)
		if pad.id ~= "Kick" then
			self.strikes[pad.id] = strikePoint(part, seatPosition)
		end
	end
	local stand = kit:WaitForChild("HiHatStand")
	local hatPedal = seatPosition + ((stand.Position - seatPosition) * Vector3.new(1, 0, 1)) * HAT_PEDAL_SHARE
	self.hatPedal = Vector3.new(hatPedal.X, kit:WaitForChild("Kick").Position.Y - kit.Kick.Size.Y / 2 + PEDAL_HEIGHT, hatPedal.Z)
	local kick = kit:WaitForChild("Kick")
	local pedal = seatPosition + ((kick.Position - seatPosition) * Vector3.new(1, 0, 1)) * PEDAL_FROM_SEAT
	pedal += self.seat.CFrame.RightVector * FOOT_SIDE
	self.pedal = Vector3.new(pedal.X, kick.Position.Y - kick.Size.Y / 2 + PEDAL_HEIGHT, pedal.Z)
	return self
end

function DrummerRig:_track(instance: Instance): Instance
	table.insert(self.parts, instance)
	return instance
end

-- R15: the stick is anchored and re-aimed every frame from the real fist to the drum (see _placeStick).
-- R6: no IK, so the stick is simply welded into the hand. gripDrop = fist distance below the arm's center.
function DrummerRig:_makeStick(hand: BasePart, gripDrop: number, isAimed: boolean): BasePart
	local stick = Instance.new("Part")
	stick.Name = "Drumstick"
	stick.Size = Vector3.new(STICK_THICKNESS, STICK_LENGTH, STICK_THICKNESS)
	stick.CanCollide = false
	stick.CanQuery = false
	stick.CanTouch = false
	stick.Massless = true
	if isAimed then
		stick.Anchored = true
	else
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = stick
		weld.C0 = CFrame.new(0, -gripDrop - (STICK_LENGTH / 2 - GRIP_FROM_BUTT), 0)
		weld.Parent = stick
	end
	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.Position = Vector3.new(0, -STICK_LENGTH / 2, 0)
	tip.Parent = stick
	local mid = Instance.new("Attachment")
	mid.Name = "Mid"
	mid.Position = Vector3.new(0, -STICK_LENGTH / 2 + 0.6, 0)
	mid.Parent = stick
	local trail = Instance.new("Trail")
	trail.Attachment0 = tip
	trail.Attachment1 = mid
	trail.Lifetime = TRAIL_LIFETIME
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = stick
	stick.Parent = hand.Parent
	return self:_track(stick)
end

function DrummerRig:_makeIK(humanoid: Humanoid, name: string, root: BasePart, effector: BasePart, ikType, pole: BasePart?)
	local target = self:_track(invisiblePart(name .. "Target", workspace))
	local ik = Instance.new("IKControl")
	ik.Name = name
	ik.Type = ikType
	ik.ChainRoot = root
	ik.EndEffector = effector
	ik.Target = target
	ik.Weight = 1
	ik.SmoothTime = 0
	ik.Pole = pole
	ik.Parent = humanoid
	self:_track(ik)
	return target
end

-- Where the hand goes so the stick tip lands on the drum: one stick-length back toward the shoulder,
-- so the arm reaches out along the line from shoulder to drum.
function DrummerRig:_handPose(padId: string, shoulder: Vector3)
	local strike = self.strikes[padId]
	local toDrum = strike - shoulder
	local reach = math.min(STICK_REACH, toDrum.Magnitude * MAX_STICK_SHARE)
	local direction = toDrum.Magnitude > 0.01 and toDrum.Unit or -Vector3.yAxis
	return strike - direction * reach, strike
end

-- Call once the avatar is sitting on the drum stool.
function DrummerRig:attach(character: Model, stickItem)
	self:release()
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local isR15 = humanoid.RigType == Enum.HumanoidRigType.R15
	local limbs = {}
	for _, side in ipairs({ "left", "right" }) do
		local prefix = side == "left" and "Left" or "Right"
		local hand = character:FindFirstChild(prefix .. (isR15 and "Hand" or " Arm"))
		if hand then
			local limb = { stick = self:_makeStick(hand, R6_GRIP_DROP, isR15), handPart = hand, hitTime = -math.huge }
			if isR15 then
				local upper = character:FindFirstChild(prefix .. "UpperArm")
				limb.upper = upper
				limb.pole = self:_track(invisiblePart("ElbowPole" .. prefix, workspace))
				limb.side = side == "left" and -1 or 1
				limb.target = self:_makeIK(humanoid, "DrumIK" .. prefix, upper, hand, Enum.IKControlType.Position, limb.pole)
				local restHand, restAim = self:_handPose(REST_PAD[side], upper.Position)
				limb.restPos = restHand + Vector3.yAxis * REST_LIFT
				limb.restAim = restAim
				limb.current, limb.currentAim = limb.restPos, restAim
			end
			limbs[side] = limb
		end
	end
	if isR15 and character:FindFirstChild("RightUpperLeg") then
		local target = self:_makeIK(humanoid, "DrumIKFoot", character.RightUpperLeg, character.RightFoot, Enum.IKControlType.Position)
		local rest = self.pedal + Vector3.yAxis * FOOT_LIFT
		limbs.foot = { target = target, hitTime = -math.huge, restPos = rest, current = rest }
	end
	if isR15 and character:FindFirstChild("LeftUpperLeg") then
		limbs.hatFoot = { target = self:_makeIK(humanoid, "DrumIKHatFoot", character.LeftUpperLeg, character.LeftFoot, Enum.IKControlType.Position) }
	end
	self.body = self:_findBodyJoints(character)
	self.lean, self.glanceUntil, self.nextGlance, self.glanceYaw = 0, 0, os.clock() + 3, 0
	self.limbs = limbs
	self:setSticks(stickItem)
end

function DrummerRig:setSticks(stickItem)
	if not self.limbs or not stickItem then
		return
	end
	for _, side in ipairs({ "left", "right" }) do
		local limb = self.limbs[side]
		if limb then
			local stick = limb.stick
			stick.Color = stickItem.color
			stick.Material = stickItem.material
			local trail = stick:FindFirstChildOfClass("Trail")
			trail.Enabled = stickItem.trail ~= nil
			if stickItem.trail then
				trail.Color = ColorSequence.new(stickItem.trail)
				trail.Transparency = NumberSequence.new(0.1, 1)
			end
			local fire = stick:FindFirstChildOfClass("Fire")
			if stickItem.fire and not fire then
				fire = Instance.new("Fire")
				fire.Size = 2
				fire.Heat = 4
				fire.Parent = stick
			elseif not stickItem.fire and fire then
				fire:Destroy()
			end
		end
	end
end

function DrummerRig:hit(padId: string)
	if not self.limbs then
		return
	end
	local limbName = StickMotion.LIMB_FOR_PAD[padId]
	local limb = self.limbs[limbName]
	if not limb or not limb.target then
		return
	end
	limb.from = limb.current
	limb.hitTime = os.clock()
	if limb.side then
		self.lean = -limb.side * LEAN_YAW -- +yaw turns the torso to its left
	end
	if limbName ~= "foot" then
		limb.aimFrom = limb.currentAim
		limb.hand, limb.strike = self:_handPose(padId, limb.upper.Position)
		limb.hover = limb.hand + Vector3.yAxis * HOVER_HEIGHT
	end
end

function DrummerRig:_updateHand(limb, now: number)
	local phase, alpha = StickMotion.sample(now - limb.hitTime)
	local position, aim
	if phase == "down" then
		position, aim = limb.from:Lerp(limb.hand, alpha), limb.aimFrom:Lerp(limb.strike, alpha)
	elseif phase == "up" then
		position, aim = limb.hand:Lerp(limb.hover, alpha), limb.strike
	elseif phase == "return" then
		position, aim = limb.hover:Lerp(limb.restPos, alpha), limb.strike:Lerp(limb.restAim, alpha)
	else
		position, aim = limb.restPos + Vector3.yAxis * math.sin(now * 4) * IDLE_BOB, limb.restAim
	end
	limb.current, limb.currentAim = position, aim
	limb.target.CFrame = CFrame.new(position)
	-- Stick runs from the fist toward the aim point, so its tip lands on the drum.
	local fist = limb.handPart.Position
	local direction = aim - fist
	direction = direction.Magnitude > 0.01 and direction.Unit or -Vector3.yAxis
	local center = fist + direction * (STICK_LENGTH / 2 - GRIP_FROM_BUTT)
	limb.stick.CFrame = aimAt(center, center + direction)
end

function DrummerRig:_updateFoot(limb, now: number)
	local phase, alpha = StickMotion.sample(now - limb.hitTime)
	local position
	if phase == "down" then
		position = limb.from:Lerp(self.pedal, alpha)
	elseif phase == "up" then
		position = self.pedal:Lerp(limb.restPos, alpha)
	else
		position = limb.restPos
	end
	limb.current = position
	limb.target.CFrame = CFrame.new(position)
end

-- Neck + waist joints, with their original C0s so we can add motion on top and restore later.
function DrummerRig:_findBodyJoints(character: Model)
	local joints = {}
	for _, name in ipairs({ "Neck", "Waist" }) do
		local joint = character:FindFirstChild(name, true)
		if joint and joint:IsA("Motor6D") then
			joints[name] = { joint = joint, c0 = joint.C0 }
		end
	end
	return joints
end

function DrummerRig:_updateBody(beat: number, isPlaying: boolean, deltaTime: number, now: number)
	local mode = isPlaying and "playing" or "idle"
	local pulse = (1 - beat % 1) ^ 3 -- 1 right on the beat, fading after
	self.lean += (0 - self.lean) * math.min(1, deltaTime * LEAN_RECOVER)
	if now > self.nextGlance then -- glance out at the crowd now and then
		self.glanceYaw = (math.random() < 0.5 and -1 or 1) * GLANCE_YAW * math.random(60, 100) / 100
		self.glanceUntil = now + GLANCE_TIME
		self.nextGlance = now + math.random(GLANCE_EVERY[1], GLANCE_EVERY[2])
	end
	local glance = now < self.glanceUntil and self.glanceYaw or 0
	local neck, waist = self.body.Neck, self.body.Waist
	if neck then
		neck.joint.C0 = neck.c0 * CFrame.Angles(-NOD[mode] * pulse, glance, 0)
	end
	if waist then
		waist.joint.C0 = waist.c0 * CFrame.Angles(SWAY[mode] * 0.6 * pulse, self.lean, math.sin(beat * math.pi) * SWAY[mode])
	end
	local hatFoot = self.limbs.hatFoot
	if hatFoot then -- left foot keeps time on the hi-hat pedal
		hatFoot.target.CFrame = CFrame.new(self.hatPedal + Vector3.yAxis * HAT_TAP_LIFT * (1 - pulse))
	end
end

function DrummerRig:_updatePoles()
	local seat = self.seat.CFrame
	for _, side in ipairs({ "left", "right" }) do
		local limb = self.limbs[side]
		if limb and limb.pole then
			-- the seat faces the kit, so its RightVector is the drummer's right (side: -1 left, 1 right)
			limb.pole.CFrame = CFrame.new(limb.upper.Position + seat.RightVector * limb.side * ELBOW_OUT - seat.LookVector * 1.5 - Vector3.yAxis)
		end
	end
end

-- Call every frame while seated. beat = song (or idle) position in beats.
function DrummerRig:update(beat: number?, isPlaying: boolean?)
	if not self.limbs then
		return
	end
	local now = os.clock()
	local deltaTime = now - (self.lastUpdate or now)
	self.lastUpdate = now
	if self.body then
		self:_updateBody(beat or now * 2, isPlaying == true, deltaTime, now)
		self:_updatePoles()
	end
	for _, side in ipairs({ "left", "right" }) do
		local limb = self.limbs[side]
		if limb and limb.target then
			self:_updateHand(limb, now)
		end
	end
	if self.limbs.foot then
		self:_updateFoot(self.limbs.foot, now)
	end
end

-- Takes the sticks away and lets the arms move normally again (walking around the lobby).
function DrummerRig:release()
	for _, entry in pairs(self.body or {}) do
		entry.joint.C0 = entry.c0
	end
	self.body = nil
	for _, instance in ipairs(self.parts) do
		instance:Destroy()
	end
	self.parts = {}
	self.limbs = nil
end

return DrummerRig
