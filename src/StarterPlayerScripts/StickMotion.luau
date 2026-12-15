-- Location: StarterPlayer > StarterPlayerScripts > StickMotion (ModuleScript)
-- Pure timing for one drum hit (unit-tested). DrummerRig turns it into arm movement:
--   down   = stick swings from where it was onto the drum
--   up     = quick rebound off the drum head
--   return = drift back to the resting spot
--   rest   = waiting for the next hit

local StickMotion = {}

StickMotion.DOWN_TIME = 0.06
StickMotion.UP_TIME = 0.12
StickMotion.RETURN_TIME = 0.45

-- Which limb plays each pad. Left hand covers the left side of the kit, right hand the right.
StickMotion.LIMB_FOR_PAD = {
	HiHat = "left",
	Snare = "left",
	Tom = "right",
	Crash = "right",
	Kick = "foot",
}

local function smoothstep(t: number): number
	return t * t * (3 - 2 * t)
end

-- elapsed = seconds since the hit. Returns (phase, alpha 0..1 within that phase).
function StickMotion.sample(elapsed: number): (string, number)
	local downTime, upTime, returnTime = StickMotion.DOWN_TIME, StickMotion.UP_TIME, StickMotion.RETURN_TIME
	local t = math.max(elapsed, 0)
	if t < downTime then
		return "down", t / downTime
	end
	t -= downTime
	if t < upTime then
		return "up", t / upTime
	end
	t -= upTime
	if t < returnTime then
		return "return", smoothstep(t / returnTime)
	end
	return "rest", 1
end

return StickMotion
