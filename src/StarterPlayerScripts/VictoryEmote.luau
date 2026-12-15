-- Location: StarterPlayer > StarterPlayerScripts > VictoryEmote (ModuleScript)
-- Victory emotes, played on your own R15 avatar at the kit (results screen, duel wins).
-- Procedural: each emote is a set of joint angles over time, written to Motor6D.Transform every
-- frame after the Animator runs, so no animation assets are needed. Upper body only, because
-- you're sitting on the drum stool. R6 avatars simply skip it.

local RunService = game:GetService("RunService")

local VictoryEmote = {}

local DURATION = 3.2
local BLEND_IN = 0.25
local TAU = math.pi * 2

-- Each emote: function(t) -> { [jointName] = { x, y, z } } (radians). +X lifts arms forward/up,
-- leans the torso back and tilts the head up (same convention as the podium poses).
local EMOTES = {
	rockHand = function(t)
		local pump = math.sin(t * TAU * 2) * 0.25
		return {
			Waist = { 0.15, 0.1, 0 }, Neck = { 0.3, 0, 0 },
			RightShoulder = { 2.7 + pump, 0, 0.3 }, RightElbow = { 0.2 - pump, 0, 0 },
			LeftShoulder = { 0.4, 0, -0.5 }, LeftElbow = { 1.2, 0, 0 },
		}
	end,
	headbang = function(t)
		local bang = math.sin(t * TAU * 2.5)
		return {
			Waist = { 0.25 * bang, 0, 0 }, Neck = { 0.5 * bang - 0.1, 0, 0 },
			RightShoulder = { 0.7, 0, 0.2 }, LeftShoulder = { 0.7, 0, -0.2 },
			RightElbow = { 0.8, 0, 0 }, LeftElbow = { 0.8, 0, 0 },
		}
	end,
	stickTwirl = function(t)
		return {
			Waist = { 0.1, -0.2, 0 }, Neck = { 0.2, 0.3, 0 },
			RightShoulder = { 1.8, 0, 1.0 }, RightElbow = { 0.3, 0, 0 }, RightWrist = { 0, t * TAU * 2, 0 },
			LeftShoulder = { 2.4, 0, -0.4 }, LeftElbow = { 0.4, 0, 0 }, LeftWrist = { 0, -t * TAU * 2, 0 },
		}
	end,
	crossX = function(t)
		local slam = math.max(0, math.sin(t * TAU * 1.5)) * 0.25
		return {
			Waist = { 0.05 + slam * 0.4, -0.35, 0 }, Neck = { -0.1, 0.45, 0.1 },
			RightShoulder = { 2.35 + slam, 0, -0.6 }, LeftShoulder = { 2.35 + slam, 0, 0.6 },
			RightElbow = { 0.7, 0, 0 }, LeftElbow = { 0.7, 0, 0 },
		}
	end,
	powerSlide = function(t)
		local lean = math.min(1, t * 1.5)
		local wave = math.sin(t * TAU) * 0.2
		return {
			Waist = { 0.7 * lean, 0.2, 0 }, Neck = { 0.55 * lean, -0.2, 0 },
			RightShoulder = { 3.0 + wave, 0, 0.5 }, RightElbow = { 0.15, 0, 0 },
			LeftShoulder = { 1.4 - wave, 0, -1.2 }, LeftElbow = { 0.5, 0, 0 },
		}
	end,
}

local function jointsOf(character: Model)
	local joints = {}
	for _, item in ipairs(character:GetDescendants()) do
		if item:IsA("Motor6D") then
			joints[item.Name] = item
		end
	end
	return joints
end

-- Plays emoteId on the character and calls onDone afterwards. Returns a stop() function.
function VictoryEmote.play(character: Model?, emoteId: string?, onDone: (() -> ())?)
	local pose = EMOTES[emoteId or ""] or EMOTES.rockHand
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		if onDone then
			task.defer(onDone)
		end
		return function() end
	end
	local joints = jointsOf(character)
	local started = os.clock()
	local connection
	local function stop()
		if connection then
			connection:Disconnect()
			connection = nil
			if onDone then
				onDone()
			end
		end
	end
	-- PreSimulation runs after the Animator has written this frame's pose, so ours wins.
	connection = RunService.PreSimulation:Connect(function()
		local t = os.clock() - started
		if t >= DURATION or not character.Parent then
			stop()
			return
		end
		local weight = math.min(1, t / BLEND_IN) * math.min(1, (DURATION - t) / BLEND_IN)
		for name, angles in pairs(pose(t)) do
			local joint = joints[name]
			if joint then
				joint.Transform = CFrame.Angles(angles[1] * weight, angles[2] * weight, angles[3] * weight)
			end
		end
	end)
	return stop
end

VictoryEmote.DURATION = DURATION

return VictoryEmote
