-- Location: StarterPlayer > StarterPlayerScripts > Tutorial (ModuleScript)
-- The first-time walkthrough, one cutscene per lesson:
--   lobbyIntro   stadium flyover -> the JAM OUT station -> back to you, then glowing ground arrows
--   stageIntro   garage walls -> your kit -> take your seat
--   howToPlay    the camera visits each drum while your character hits it (key + name on screen)
--   comboLesson  at your first 10x combo (the song pauses)
--   crowdLesson  at the first crowd level-up (the song pauses)
--   finale       sweep over the crowd you built, then results + the welcome crate
-- DrumClient decides when; this module only stages the shots.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local Tutorial = {}
Tutorial.__index = Tutorial

local ARROW_SPACING = 7
local ARROW_COLOR = Color3.fromRGB(255, 200, 0)

local function look(from: Vector3, at: Vector3): CFrame
	return CFrame.lookAt(from, at)
end

-- deps = { cinematics, onDemoHit(padId) }
function Tutorial.new(deps)
	return setmetatable({ cinematics = deps.cinematics, onDemoHit = deps.onDemoHit, arrows = nil }, Tutorial)
end

-- Lobby ------------------------------------------------------------------------------------
function Tutorial:lobbyIntro(character: Model?)
	local lobby = workspace:WaitForChild("Lobby")
	local jam = lobby:WaitForChild("Station_jam"):WaitForChild("PromptPart").Position
	local spawn = lobby:WaitForChild("LobbySpawn").Position
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local you = root and root.Position or spawn + Vector3.new(0, 3, 0)
	local behind = root and (root.CFrame * CFrame.new(0, 4, 12)).Position or you + Vector3.new(0, 5, 14)
	self.cinematics:play({
		{ from = look(Vector3.new(-260, 150, 120), Vector3.zero), to = look(Vector3.new(-90, 110, -260), Vector3.zero), time = 4, title = "WELCOME TO THE STADIUM", subtitle = "Your journey from garage drummer to rockstar starts now." },
		{ from = look(jam + Vector3.new(-30, 30, 40), jam), to = look(jam + Vector3.new(-12, 10, 22), jam + Vector3.new(0, 4, 0)), time = 3, title = "🎶 JAM OUT", subtitle = "This is where you play. Head here for your first show!", shake = 0.3 },
		{ from = look(you + Vector3.new(0, 40, 30), you), to = look(behind, you + Vector3.new(0, 2, 0)), time = 2.2, title = "FOLLOW THE ARROWS", subtitle = "Walk to JAM OUT and press E." },
	})
	self:showArrows(spawn, jam)
end

function Tutorial:showArrows(from: Vector3, to: Vector3)
	self:clearArrows()
	local folder = Instance.new("Folder")
	folder.Name = "TutorialArrows"
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local count = math.floor(flat.Magnitude / ARROW_SPACING) - 1
	local parts = {}
	for index = 1, count do
		local position = Vector3.new(from.X, 0.65, from.Z) + flat.Unit * index * ARROW_SPACING
		local facing = CFrame.lookAt(position, position + flat.Unit)
		for _, side in ipairs({ -1, 1 }) do -- two angled bars = a chevron
			local bar = Instance.new("Part")
			bar.Anchored = true
			bar.CanCollide = false
			bar.CanQuery = false
			bar.CanTouch = false
			bar.Material = Enum.Material.Neon
			bar.Color = ARROW_COLOR
			bar.Size = Vector3.new(0.7, 0.2, 3.2)
			bar.CFrame = facing * CFrame.new(side * 1, 0, 0.8) * CFrame.Angles(0, side * math.rad(40), 0)
			bar.Parent = folder
			table.insert(parts, { part = bar, index = index })
		end
	end
	folder.Parent = workspace
	-- a light wave runs along the arrows toward the station
	local connection = RunService.RenderStepped:Connect(function()
		local wave = os.clock() * 8
		for _, entry in ipairs(parts) do
			entry.part.Transparency = 0.55 - 0.5 * math.max(0, math.sin((entry.index - wave) * 0.6))
		end
	end)
	self.arrows = { folder = folder, connection = connection }
end

function Tutorial:clearArrows()
	if self.arrows then
		self.arrows.connection:Disconnect()
		self.arrows.folder:Destroy()
		self.arrows = nil
	end
end

-- Garage ------------------------------------------------------------------------------------
local function garageFrame(garage: Model)
	local origin = garage:WaitForChild("Structure"):WaitForChild("Floor").CFrame
	return function(x: number, y: number, z: number): Vector3
		return (origin * CFrame.new(x, y, z)).Position
	end
end

function Tutorial:stageIntro(garage: Model)
	local at = garageFrame(garage)
	local kit = garage.DrumKit.Snare.Position
	return self.cinematics:play({
		{ from = look(at(-12, 9, 6), at(-6, 7, -15)), to = look(at(12, 9, 6), at(6, 7, -15)), time = 3.5, title = "THE GARAGE", subtitle = "Every legend starts somewhere. Posters on the wall, dreams in your head." },
		{ from = look(kit + Vector3.new(6, 4, 7), kit), to = look(kit + Vector3.new(-6, 3, 6), kit), time = 3, title = "YOUR FIRST KIT", subtitle = "Hi-hat, snare, kick, tom and crash." },
		{ from = look(at(0, 7, 8), at(0, 3, -8)), to = garage.CameraFocus.CFrame, time = 2.2, title = "TAKE YOUR SEAT", subtitle = "This is your view while you play." },
	})
end

function Tutorial:howToPlay(garage: Model)
	local shots = {}
	for _, pad in ipairs(GameConfig.Pads) do
		local part = garage.DrumKit:FindFirstChild(pad.id)
		if part then
			local target = part.Position
			local from = target + Vector3.new(0, 3.5, 6.5)
			local hits = 0
			table.insert(shots, {
				from = look(from + Vector3.new(1.5, 0.5, 0), target),
				to = look(from, target),
				time = 1.6,
				title = pad.keyLabel .. "  =  " .. pad.label,
				color = pad.color,
				subtitle = "Press " .. pad.keyLabel .. " (or tap the " .. pad.label .. " pad) to hit it.",
				onFrame = function(alpha: number)
					-- the drummer plays it twice during the shot
					local due = alpha > 0.25 and (alpha > 0.65 and 2 or 1) or 0
					while hits < due do
						hits += 1
						self.onDemoHit(pad.id)
					end
				end,
			})
		end
	end
	table.insert(shots, { from = garage.CameraFocus.CFrame, time = 3.5, title = "HIT ON THE BEAT", subtitle = "Any drum counts. The music starts first, then 3-2-1 counts you in. Watch the pads pulse!" })
	return self.cinematics:play(shots)
end

function Tutorial:comboLesson(garage: Model)
	local focus = garage.CameraFocus.CFrame
	return self.cinematics:play({
		{ from = focus, to = focus * CFrame.new(0, -1.5, -5), time = 2.5, title = "🔥 10x COMBO!", subtitle = "Every 10 hits in a row raises your multiplier: x1.5, x2... up to x4.", shake = 0.6 },
		{ from = focus * CFrame.new(0, -1.5, -5), to = focus, time = 2.5, title = "DON'T MISS", subtitle = "A miss (or stopping) resets your combo. Back in 3-2-1..." },
	})
end

function Tutorial:crowdLesson(garage: Model)
	local at = garageFrame(garage)
	return self.cinematics:play({
		{ from = look(at(-20, 10, 10), at(0, 3, 24)), to = look(at(18, 8, 12), at(0, 3, 26)), time = 3.5, title = "THE CROWD IS GROWING!", subtitle = "Keep your combo up to level up the show.", shake = 0.8 },
		{ from = look(at(0, 18, 50), at(0, 3, 0)), to = look(at(0, 12, 34), at(0, 3, 0)), time = 2.5, title = "MORE FANS. BIGGER SHOW.", subtitle = "Higher levels blow the walls away and bring lights and pyro!" },
	})
end

function Tutorial:finale(garage: Model)
	local at = garageFrame(garage)
	return self.cinematics:play({
		{ from = look(at(-30, 14, 50), at(0, 3, 30)), to = look(at(30, 14, 50), at(0, 3, 30)), time = 3.5, title = "WHAT A SHOW!", subtitle = "Look at the crowd you pulled in.", shake = 0.5 },
		{ from = look(at(0, 30, 60), at(0, 2, 0)), to = look(at(-6, 9, 14), at(0, 3, -8)), time = 2.5, title = "A STAR IS BORN", subtitle = "Let's see how you did..." },
	}, false)
end

return Tutorial
