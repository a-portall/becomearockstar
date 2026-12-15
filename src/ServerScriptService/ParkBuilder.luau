-- Location: ServerScriptService > ParkBuilder (ModuleScript)
-- Venue 2 (Lv 5): City Park Stage. A bandshell on a lawn: paths, trees, benches, a fountain,
-- picnic blankets, bunting, streetlamps and city towers behind. Same contract as the garage
-- (DrumKit, Crowd0-2, Breakaway, Decor/Bulb, ShowFx, CameraFocus), so the client just works.
-- Escalation: picnickers → lawn fills → packed lawn → bunting + tents fly, confetti + lightning.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local GarageBuilder = require(script.Parent:WaitForChild("GarageBuilder"))

local ParkBuilder = {}

local shared = GarageBuilder.shared
local newPart, newFolder, makeFan = shared.newPart, shared.newFolder, shared.makeFan
local Colors = GameConfig.Colors

local GROUND_SIZE = 360
local STAGE_HEIGHT = 2.5
local STAGE_HALF_WIDTH = 17
local STAGE_BACK, STAGE_FRONT = -19, 3
local SHELL_RADIUS = 18
local SHELL_SEGMENTS = 9
local TREE_RING_RADIUS = 150
local GRASS = Color3.fromRGB(86, 160, 72)
local PATH = Color3.fromRGB(205, 190, 160)
local SHELL = Color3.fromRGB(245, 238, 220)
local BLANKET_COLORS = { Color3.fromRGB(230, 60, 60), Color3.fromRGB(60, 120, 230), Color3.fromRGB(250, 200, 40), Color3.fromRGB(150, 80, 220) }
local FLAG_COLORS = { Colors.Red, Colors.Gold, Colors.Blue, Colors.Green, Colors.Purple }

local function decor(props)
	props.CanCollide = props.CanCollide == true
	return newPart(props)
end

local function buildGround(venue: Model, at)
	local folder = newFolder("Structure", venue)
	newPart({ Name = "Floor", Size = Vector3.new(GROUND_SIZE, 1, GROUND_SIZE), CFrame = at(0, -0.5, 40), Color = GRASS, Material = Enum.Material.Grass, Parent = folder })
	-- paths: a main aisle to the stage and a ring around the fountain
	newPart({ Name = "Aisle", Size = Vector3.new(6, 0.1, 90), CFrame = at(0, 0.05, 50), Color = PATH, Material = Enum.Material.Pavement, Parent = folder })
	newPart({ Name = "CrossPath", Size = Vector3.new(120, 0.1, 6), CFrame = at(0, 0.05, 62), Color = PATH, Material = Enum.Material.Pavement, Parent = folder })
	for index = 0, 15 do
		local angle = index / 16 * math.pi * 2
		newPart({ Name = "FountainPath", Size = Vector3.new(6, 0.12, 5.4), CFrame = at(math.cos(angle) * 14, 0.06, 62 + math.sin(angle) * 14) * CFrame.Angles(0, -angle, 0), Color = PATH, Material = Enum.Material.Pavement, Parent = folder })
	end
end

local function buildBandshell(venue: Model, at)
	local folder = newFolder("Bandshell", venue)
	local depth = STAGE_FRONT - STAGE_BACK
	newPart({ Name = "Stage", Size = Vector3.new(STAGE_HALF_WIDTH * 2, STAGE_HEIGHT, depth), CFrame = at(0, STAGE_HEIGHT / 2, (STAGE_BACK + STAGE_FRONT) / 2), Color = Color3.fromRGB(120, 85, 60), Material = Enum.Material.WoodPlanks, Parent = folder })
	newPart({ Name = "StageLip", Size = Vector3.new(STAGE_HALF_WIDTH * 2, 0.3, 0.4), CFrame = at(0, STAGE_HEIGHT - 0.15, STAGE_FRONT), Color = Colors.Gold, Material = Enum.Material.Neon, Parent = folder })
	for _, x in ipairs({ -5, 5 }) do
		newPart({ Name = "Steps", Size = Vector3.new(4, STAGE_HEIGHT / 2, 2), CFrame = at(x, STAGE_HEIGHT / 4, STAGE_FRONT + 1), Color = Color3.fromRGB(110, 80, 55), Material = Enum.Material.WoodPlanks, Parent = folder })
	end
	-- the shell: a half-ring of tilted panels arching over the back of the stage
	local centre = Vector3.new(0, STAGE_HEIGHT, STAGE_BACK + 6)
	for index = 0, SHELL_SEGMENTS - 1 do
		local angle = math.pi * (index + 0.5) / SHELL_SEGMENTS -- 0..pi, left to right behind the kit
		local x, z = -math.cos(angle) * SHELL_RADIUS, -math.sin(angle) * SHELL_RADIUS * 0.6
		local width = math.pi * SHELL_RADIUS / SHELL_SEGMENTS + 1
		local panel = at(centre.X + x, centre.Y + 9, centre.Z + z) * CFrame.Angles(0, math.atan2(x, z), 0) * CFrame.Angles(math.rad(-18), 0, 0)
		newPart({ Name = "ShellPanel", Size = Vector3.new(width, 20, 1), CFrame = panel, Color = SHELL, Material = Enum.Material.SmoothPlastic, Parent = folder })
		newPart({ Name = "ShellRib", Size = Vector3.new(0.4, 20, 0.4), CFrame = panel * CFrame.new(width / 2, 0, -0.6), Color = Colors.Gold, Material = Enum.Material.Neon, CanCollide = false, Parent = folder })
	end
	newPart({ Name = "Crown", Size = Vector3.new(SHELL_RADIUS * 2 + 4, 1.4, 6), CFrame = at(0, STAGE_HEIGHT + 19, STAGE_BACK + 1), Color = SHELL, Parent = folder })
	-- the venue sign
	local sign = newPart({ Name = "Sign", Size = Vector3.new(18, 3, 0.4), CFrame = at(0, STAGE_HEIGHT + 17, STAGE_BACK + 4.3), Color = Colors.Black, CanCollide = false, Parent = folder })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Colors.Gold
	label.Text = "🌳 CITY PARK STAGE 🌳"
	label.Parent = gui
end

local function tree(folder: Instance, at, x: number, z: number, scale: number)
	decor({ Name = "Trunk", Size = Vector3.new(1.2, 8, 1.2) * scale, CFrame = at(x, 4 * scale, z), Color = Color3.fromRGB(100, 70, 45), Material = Enum.Material.Wood, CanCollide = true, Parent = folder })
	local green = Color3.fromRGB(60, 140 + math.floor(scale * 10) % 40, 60)
	decor({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.one * 8 * scale, CFrame = at(x, 9 * scale, z), Color = green, Material = Enum.Material.Grass, Parent = folder })
	decor({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.one * 5.5 * scale, CFrame = at(x + 2 * scale, 11.5 * scale, z - 1), Color = green, Material = Enum.Material.Grass, Parent = folder })
end

local function bench(folder: Instance, cframe: CFrame)
	decor({ Name = "BenchSeat", Size = Vector3.new(6, 0.4, 1.8), CFrame = cframe * CFrame.new(0, 1.4, 0), Color = Color3.fromRGB(140, 90, 50), Material = Enum.Material.WoodPlanks, CanCollide = true, Parent = folder })
	decor({ Name = "BenchBack", Size = Vector3.new(6, 1.6, 0.3), CFrame = cframe * CFrame.new(0, 2.4, 0.9), Color = Color3.fromRGB(140, 90, 50), Material = Enum.Material.WoodPlanks, Parent = folder })
	for _, x in ipairs({ -2.6, 2.6 }) do
		decor({ Name = "BenchLeg", Size = Vector3.new(0.3, 1.3, 1.6), CFrame = cframe * CFrame.new(x, 0.65, 0), Color = Color3.fromRGB(40, 40, 45), Material = Enum.Material.Metal, Parent = folder })
	end
end

local function lamp(folder: Instance, at, x: number, z: number)
	decor({ Name = "LampPole", Size = Vector3.new(0.5, 12, 0.5), CFrame = at(x, 6, z), Color = Color3.fromRGB(30, 35, 40), Material = Enum.Material.Metal, CanCollide = true, Parent = folder })
	local head = decor({ Name = "LampHead", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.6, CFrame = at(x, 12.4, z), Color = Color3.fromRGB(255, 235, 180), Material = Enum.Material.Neon, Parent = folder })
	local light = Instance.new("PointLight")
	light.Range = 32
	light.Brightness = 1.2
	light.Color = Color3.fromRGB(255, 220, 160)
	light.Parent = head
end

local function buildFountain(folder: Instance, at)
	decor({ Name = "Basin", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 16, 16), CFrame = at(0, 0.8, 62) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(190, 190, 200), Material = Enum.Material.Marble, CanCollide = true, Parent = folder })
	decor({ Name = "Water", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 14.6, 14.6), CFrame = at(0, 1.55, 62) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(60, 160, 230), Material = Enum.Material.Glass, Transparency = 0.3, Parent = folder })
	local spout = decor({ Name = "Spout", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 2, 2), CFrame = at(0, 3, 62) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(200, 200, 210), Material = Enum.Material.Marble, Parent = folder })
	local jet = Instance.new("ParticleEmitter")
	jet.Name = "FountainJet"
	jet.Color = ColorSequence.new(Color3.fromRGB(200, 235, 255))
	jet.Transparency = NumberSequence.new(0.3, 1)
	jet.Size = NumberSequence.new(0.6, 1.2)
	jet.Lifetime = NumberRange.new(1, 1.4)
	jet.Speed = NumberRange.new(14, 18)
	jet.SpreadAngle = Vector2.new(8, 8)
	jet.Acceleration = Vector3.new(0, -24, 0)
	jet.EmissionDirection = Enum.NormalId.Right -- the cylinder's axis points up
	jet.Rate = 50
	jet.Parent = spout
end

local function buildCity(folder: Instance, at, rng: Random)
	for index = 0, 13 do
		local x = -150 + index * 23 + rng:NextNumber(-4, 4)
		local height = rng:NextNumber(50, 120)
		local width = rng:NextNumber(14, 22)
		local tower = decor({ Name = "Tower", Size = Vector3.new(width, height, 18), CFrame = at(x, height / 2, -120 - rng:NextNumber(0, 40)), Color = Color3.fromRGB(70 + index * 3, 80, 110), Material = Enum.Material.Glass, Reflectance = 0.15, Parent = folder })
		for row = 1, math.floor(height / 12) do
			decor({ Name = "Windows", Size = Vector3.new(width - 2, 0.6, 0.2), CFrame = tower.CFrame * CFrame.new(0, -height / 2 + row * 12, 9.05), Color = Color3.fromRGB(255, 230, 150), Material = Enum.Material.Neon, Parent = folder })
		end
	end
end

local function buildDecor(venue: Model, at, rng: Random)
	local folder = newFolder("Decor", venue)
	local bulb = decor({ Name = "Bulb", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.2, CFrame = at(0, STAGE_HEIGHT + 15, STAGE_BACK + 6), Color = Color3.fromRGB(255, 220, 150), Material = Enum.Material.Neon, Parent = folder })
	local light = Instance.new("PointLight")
	light.Range = 34
	light.Brightness = 1.8
	light.Color = Color3.fromRGB(255, 210, 150)
	light.Parent = bulb
	buildFountain(folder, at)
	buildCity(folder, at, rng)
	for _, spot in ipairs({ { -30, 12 }, { 30, 12 }, { -42, 40 }, { 42, 40 }, { -24, 82 }, { 26, 86 }, { -60, 70 }, { 62, 64 } }) do
		tree(folder, at, spot[1], spot[2], rng:NextNumber(0.9, 1.4))
	end
	for index = 0, 39 do
		local angle = index / 40 * math.pi * 2
		tree(folder, at, math.cos(angle) * TREE_RING_RADIUS, 40 + math.sin(angle) * TREE_RING_RADIUS, rng:NextNumber(1.2, 1.8))
	end
	for _, z in ipairs({ 30, 46, 78 }) do
		bench(folder, at(-8, 0, z) * CFrame.Angles(0, math.pi / 2, 0))
		bench(folder, at(8, 0, z) * CFrame.Angles(0, -math.pi / 2, 0))
	end
	for _, z in ipairs({ 14, 38, 62, 86 }) do
		lamp(folder, at, -5, z)
		lamp(folder, at, 5, z)
	end
	-- picnic blankets on the lawn (the first fans sit near these)
	for index, spot in ipairs({ { -14, 14 }, { 14, 16 }, { -22, 26 }, { 20, 28 }, { -16, 40 }, { 18, 44 } }) do
		decor({ Name = "Blanket", Size = Vector3.new(7, 0.1, 6), CFrame = at(spot[1], 0.06, spot[2]) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0), Color = BLANKET_COLORS[(index - 1) % #BLANKET_COLORS + 1], Material = Enum.Material.Fabric, Parent = folder })
		decor({ Name = "Basket", Size = Vector3.new(1.6, 1.1, 1.1), CFrame = at(spot[1] + 2, 0.6, spot[2] - 1.5), Color = Color3.fromRGB(170, 120, 60), Material = Enum.Material.Wood, Parent = folder })
	end
end

-- What flies away at tier 2: bunting over the lawn and the two snack tents' canopies.
local function buildBreakaway(venue: Model, at, rng: Random)
	local folder = newFolder("Breakaway", venue)
	local function piece(props, blowDir: Vector3)
		props.CanCollide = false
		local part = newPart(props)
		part:SetAttribute("BlowDir", blowDir)
		return part
	end
	for line = 0, 2 do
		local z = 12 + line * 12
		piece({ Name = "BuntingRope", Size = Vector3.new(44, 0.12, 0.12), CFrame = at(0, 12, z), Color = Colors.White, Parent = folder }, Vector3.new(0, 1, 0.3))
		for flag = 0, 10 do
			local x = -20 + flag * 4
			piece({ Name = "Flag", Size = Vector3.new(2, 1.6, 0.1), CFrame = at(x, 11.1, z), Color = FLAG_COLORS[(flag + line) % #FLAG_COLORS + 1], Material = Enum.Material.Fabric, Parent = folder }, Vector3.new(rng:NextNumber(-1, 1), 1, rng:NextNumber(0, 1)))
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		local x = side * 32
		for _, corner in ipairs({ { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } }) do
			decor({ Name = "TentPole", Size = Vector3.new(0.3, 7, 0.3), CFrame = at(x + corner[1], 3.5, 24 + corner[2]), Color = Colors.White, Parent = venue.Decor })
		end
		piece({ Name = "Canopy", Size = Vector3.new(8, 0.6, 8), CFrame = at(x, 7.3, 24), Color = side < 0 and Colors.Red or Colors.Blue, Material = Enum.Material.Fabric, Parent = folder }, Vector3.new(side, 1, 0))
		decor({ Name = "SnackTable", Size = Vector3.new(6, 2.6, 2), CFrame = at(x, 1.3, 24), Color = Colors.White, Material = Enum.Material.Plastic, CanCollide = true, Parent = venue.Decor })
	end
end

local function buildCrowds(venue: Model, at, rng: Random, owner: Player)
	local origin = at(0, 0, 0).Position
	local drummer = origin + Vector3.new(0, STAGE_HEIGHT, -8)
	local crowds = { newFolder("Crowd0", venue), newFolder("Crowd1", venue), newFolder("Crowd2", venue) }
	local spots = {}
	-- tier 0: three picnickers at the front blankets
	for _, spot in ipairs({ { -12, 14 }, { 16, 16 }, { -20, 25 } }) do
		makeFan(spots, crowds[1], origin + Vector3.new(spot[1], 0, spot[2]), drummer, origin)
	end
	-- tier 1: the lawn fills in front of the stage
	for column = 0, 9 do
		makeFan(spots, crowds[2], origin + Vector3.new(-18 + column * 4, 0, 10 + (column % 2) * 3), drummer, origin)
	end
	-- tier 2: packed lawn
	for row = 0, 2 do
		for column = 0, 8 do
			local jitter = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
			makeFan(spots, crowds[3], origin + Vector3.new(-24 + column * 6, 0, 20 + row * 6) + jitter, drummer, origin)
		end
	end
	task.spawn(shared.fillCrowd, spots, owner, rng)
end

function ParkBuilder.build(origin: CFrame, owner: Player): Model
	local venue = Instance.new("Model")
	venue.Name = "Park_" .. owner.UserId
	venue:SetAttribute("OwnerUserId", owner.UserId)
	venue:SetAttribute("VenueId", "park")
	local rng = Random.new(owner.UserId + 21)
	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end
	local function onStage(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y + STAGE_HEIGHT, z)
	end
	buildGround(venue, at)
	buildBandshell(venue, at)
	buildDecor(venue, at, rng)
	buildBreakaway(venue, at, rng)
	shared.buildDrumKit(venue, onStage)
	buildCrowds(venue, at, rng, owner)
	shared.buildShowFx(venue, onStage)
	shared.buildCamera(venue, onStage)
	venue.PrimaryPart = venue.Structure.Floor
	venue.PrimaryPart.PivotOffset = venue.PrimaryPart.CFrame:ToObjectSpace(origin) -- pivot = the stage origin, like the garage
	return venue
end

return ParkBuilder
