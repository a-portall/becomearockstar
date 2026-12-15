-- Studio command-bar tool: measures BPM + first-beat offset of music assets.
-- Plays each track silently (fader at 0) through an AudioAnalyzer and runs a
-- Fourier comb over low-end onsets. Prints "PROBE id bpm offset len".
local IDS = _G.PROBE_IDS or {}
local START, SECONDS = _G.PROBE_START or 20, _G.PROBE_SECONDS or 30

local function wire(a, b)
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance, w.Parent = a, b, a
end

local function score(onsets, bpm)
	local p = 60 / bpm
	local re, im = 0, 0
	for _, o in onsets do
		local a = 2 * math.pi * o[1] / p
		re += o[2] * math.cos(a)
		im += o[2] * math.sin(a)
	end
	return math.sqrt(re * re + im * im), math.atan2(im, re)
end

local function probe(id)
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "BeatProbe" .. id, workspace
	local player = Instance.new("AudioPlayer")
	player.Asset, player.Parent = "rbxassetid://" .. id, folder
	local analyzer = Instance.new("AudioAnalyzer")
	analyzer.Parent = folder
	local fader = Instance.new("AudioFader")
	fader.Volume, fader.Parent = 0, folder
	local out = Instance.new("AudioDeviceOutput")
	out.Parent = folder
	wire(player, analyzer); wire(player, fader); wire(fader, out)

	local t0 = os.clock()
	while not player.IsReady and os.clock() - t0 < 15 do task.wait(0.1) end
	if not player.IsReady then
		print("PROBE", id, "NOT READY (private or bad id)")
		folder:Destroy()
		return
	end
	local length = player.TimeLength
	player.TimePosition = math.min(START, math.max(0, length - SECONDS - 1))
	local startPos = player.TimePosition
	player:Play()
	local playClock = os.clock()

	local frames = {}
	local stop = os.clock() + SECONDS
	while os.clock() < stop do
		task.wait()
		local spec = analyzer:GetSpectrum()
		local n = math.max(2, math.floor(#spec / 40))
		local low = 0
		for i = 1, math.min(n, #spec) do low += spec[i] end
		table.insert(frames, { startPos + os.clock() - playClock, math.log(1 + 1000 * low) + 0.5 * math.log(1 + 1000 * analyzer.RmsLevel) })
	end
	player:Stop()
	folder:Destroy()

	-- peak-pick the positive flux so only real hits count
	local flux, sum, sq = {}, 0, 0
	for i = 2, #frames do
		local d = math.max(0, frames[i][2] - frames[i - 1][2])
		flux[i] = d
		sum += d
		sq += d * d
	end
	local count = math.max(1, #frames - 1)
	local mean = sum / count
	local std = math.sqrt(math.max(0, sq / count - mean * mean))
	local onsets = {}
	for i = 4, #frames - 3 do
		local d = flux[i]
		local isPeak = d > mean + 0.5 * std
		for j = i - 2, i + 2 do
			if j ~= i and (flux[j] or 0) > d then isPeak = false end
		end
		if isPeak then table.insert(onsets, { frames[i][1], d }) end
	end

	local scores = {}
	for bpm = 70, 180, 0.1 do
		table.insert(scores, { bpm, (score(onsets, bpm)) })
	end
	table.sort(scores, function(a, b) return a[2] > b[2] end)
	local picked = {}
	for _, c in scores do
		local far = true
		for _, p in picked do
			if math.abs(p[1] - c[1]) < 3 then far = false end
		end
		if far then table.insert(picked, c) end
		if #picked == 4 then break end
	end
	local parts = {}
	for _, c in picked do
		local _, phase = score(onsets, c[1])
		local p = 60 / c[1]
		table.insert(parts, string.format("%.1f@%.3f(%.0f)", c[1], ((phase / (2 * math.pi)) * p) % p, c[2]))
	end
	print("PROBE", id, string.format("len=%.0f on=%d", length, #onsets), table.concat(parts, " "))
end

for _, id in IDS do task.spawn(probe, id) end
print("PROBE started", #IDS)
