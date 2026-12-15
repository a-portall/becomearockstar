-- Location: ServerScriptService > BarBuilder (ModuleScript)
-- Venue 3 (Lv 12): The Underground. A dim basement club: round tables with patrons, a bar counter
-- (soda + juice only), neon wall signs, a compact stage. Stays dark whatever the day/night toggle says.
-- Same contract as the garage (DrumKit, Crowd0-2, Breakaway, Decor/Bulb, ShowFx, CameraFocus).
-- Escalation: patrons turn → the floor fills → packed room → ceiling tiles + signs fly, sparks rain.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local GarageBuilder = require(script.Parent:WaitForChild("GarageBuilder"))

local BarBuilder = {}

local shared = GarageBuilder.shared
local newPart, newFolder, makeFan = shared.newPart, shared.newFolder, shared.makeFan
local Colors = GameConfig.Colors

local HALF_WIDTH = 32
local BACK_Z, FRONT_Z = -20, 34
local CEILING = 17
local STAGE_HEIGHT = 1.6
local WALL = Color3.fromRGB(70, 45, 45)
local FLOOR = Color3.fromRGB(45, 32, 28)
local NEON_PINK = Color3.fromRGB(255, 60, 190)
local NEON_BLUE = Color3.fromRGB(0, 210, 255)
local CUP_COLORS = { Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 200, 40), Color3.fromRGB(90, 220, 120), Color3.fromRGB(80, 160, 255) }
local TABLE_SPOTS = { { -18, 10 }, { 18, 10 }, { -10, 20 }, { 10, 20 }, { -22, 26 }, { 22, 26 }, { 0, 28 } }

local function decor(props)
	props.CanCollide = props.CanCollide == true
	return newPart(props)
end

local function neonText(part: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.6
	label.Text = text
	label.Parent = gui
end

local function buildRoom(venue: Model, at)
	local folder = newFolder("Structure", venue)
	local depth = FRONT_Z - BACK_Z
	local midZ = (FRONT_Z + BACK_Z) / 2
	newPart({ Name = "Floor", Size = Vector3.new(HALF_WIDTH * 2, 1, depth), CFrame = at(0, -0.5, midZ), Color = FLOOR, Material = Enum.Material.WoodPlanks, Parent = folder })
	newPart({ Name = "BackWall", Size = Vector3.new(HALF_WIDTH * 2, CEILING, 1), CFrame = at(0, CEILING / 2, BACK_Z - 0.5), Color = WALL, Material = Enum.Material.Brick, Parent = folder })
	newPart({ Name = "FrontWall", Size = Vector3.new(HALF_WIDTH * 2, CEILING, 1), CFrame = at(0, CEILING / 2, FRONT_Z + 0.5), Color = WALL, Material = Enum.Material.Brick, Parent = folder })
	for _, side in ipairs({ -1, 1 }) do
		newPart({ Name = "SideWall", Size = Vector3.new(1, CEILING, depth + 2), CFrame = at(side * (HALF_WIDTH + 0.5), CEILING / 2, midZ), Color = WALL, Material = Enum.Material.Brick, Parent = folder })
	end
	newPart({ Name = "CeilingFrame", Size = Vector3.new(HALF_WIDTH * 2 + 2, 1, depth + 2), CFrame = at(0, CEILING + 2.5, midZ), Color = Color3.fromRGB(25, 25, 30), Material = Enum.Material.Concrete, Parent = folder })
	-- stage at the back
	newPart({ Name = "Stage", Size = Vector3.new(26, STAGE_HEIGHT, 16), CFrame = at(0, STAGE_HEIGHT / 2, BACK_Z + 8), Color = Color3.fromRGB(30, 30, 35), Material = Enum.Material.DiamondPlate, Parent = folder })
	decor({ Name = "StageEdge", Size = Vector3.new(26, 0.25, 0.3), CFrame = at(0, STAGE_HEIGHT - 0.1, BACK_Z + 16), Color = NEON_PINK, Material = Enum.Material.Neon, Parent = folder })
	-- red curtain behind the kit
	for index = 0, 12 do
		decor({ Name = "Curtain", Size = Vector3.new(2.1, CEILING - 1, 0.6), CFrame = at(-12.6 + index * 2.1, (CEILING - 1) / 2, BACK_Z + 0.4 + (index % 2) * 0.3), Color = Color3.fromRGB(150, 20, 35), Material = Enum.Material.Fabric, Parent = folder })
	end
	-- the stairs you came down (for exploring)
	newPart({ Name = "Door", Size = Vector3.new(6, 9, 0.4), CFrame = at(-24, 4.5, FRONT_Z - 0.1), Color = Color3.fromRGB(60, 40, 30), Material = Enum.Material.Wood, CanCollide = false, Parent = folder })
	local exit = decor({ Name = "ExitSign", Size = Vector3.new(4, 1.2, 0.2), CFrame = at(-24, 10, FRONT_Z - 0.2), Color = Colors.Black, Parent = folder })
	neonText(exit, Enum.NormalId.Back, "EXIT", Color3.fromRGB(80, 255, 120))
end

local function roundTable(folder: Instance, at, x: number, z: number, rng: Random)
	decor({ Name = "TableTop", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 5, 5), CFrame = at(x, 3.2, z) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(35, 30, 30), Material = Enum.Material.Wood, CanCollide = true, Parent = folder })
	decor({ Name = "TableLeg", Size = Vector3.new(0.4, 3, 0.4), CFrame = at(x, 1.6, z), Color = Color3.fromRGB(60, 60, 65), Material = Enum.Material.Metal, CanCollide = true, Parent = folder })
	for seat = 0, 2 do
		local angle = seat / 3 * math.pi * 2 + rng:NextNumber(0, 1)
		decor({ Name = "Chair", Size = Vector3.new(1.6, 1.8, 1.6), CFrame = at(x + math.cos(angle) * 3.6, 0.9, z + math.sin(angle) * 3.6), Color = Color3.fromRGB(120, 30, 40), Material = Enum.Material.Fabric, CanCollide = true, Parent = folder })
	end
	for cup = 0, 1 do
		decor({ Name = "SodaCup", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 0.5, 0.5), CFrame = at(x + (cup - 0.5) * 1.6, 3.8, z + rng:NextNumber(-1, 1)) * CFrame.Angles(0, 0, math.pi / 2), Color = CUP_COLORS[rng:NextInteger(1, #CUP_COLORS)], Material = Enum.Material.Glass, Transparency = 0.2, Parent = folder })
	end
	local candle = decor({ Name = "Candle", Size = Vector3.new(0.3, 0.4, 0.3), CFrame = at(x, 3.55, z), Color = Color3.fromRGB(255, 190, 90), Material = Enum.Material.Neon, Parent = folder })
	local glow = Instance.new("PointLight")
	glow.Range = 7
	glow.Brightness = 1
	glow.Color = Color3.fromRGB(255, 170, 90)
	glow.Parent = candle
end

local function buildBarCounter(folder: Instance, at)
	local x = HALF_WIDTH - 4
	decor({ Name = "Counter", Size = Vector3.new(3, 4, 30), CFrame = at(x, 2, 12), Color = Color3.fromRGB(90, 50, 30), Material = Enum.Material.Wood, CanCollide = true, Parent = folder })
	decor({ Name = "CounterTop", Size = Vector3.new(3.6, 0.3, 30.6), CFrame = at(x, 4.15, 12), Color = Color3.fromRGB(30, 30, 35), Material = Enum.Material.Marble, Parent = folder })
	decor({ Name = "CounterGlow", Size = Vector3.new(0.2, 0.2, 30), CFrame = at(x - 1.6, 0.4, 12), Color = NEON_BLUE, Material = Enum.Material.Neon, Parent = folder })
	for index = 0, 5 do
		decor({ Name = "Stool", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 1.6, 1.6), CFrame = at(x - 3, 2.6, 0 + index * 5) * CFrame.Angles(0, 0, math.pi / 2), Color = NEON_PINK, Material = Enum.Material.SmoothPlastic, CanCollide = true, Parent = folder })
		decor({ Name = "StoolLeg", Size = Vector3.new(0.3, 2.4, 0.3), CFrame = at(x - 3, 1.2, 0 + index * 5), Color = Color3.fromRGB(60, 60, 65), Material = Enum.Material.Metal, Parent = folder })
	end
	-- the shelf of soda bottles behind it
	for shelf = 0, 2 do
		decor({ Name = "Shelf", Size = Vector3.new(1.4, 0.2, 26), CFrame = at(HALF_WIDTH - 0.8, 5 + shelf * 2.4, 12), Color = Color3.fromRGB(70, 45, 30), Material = Enum.Material.Wood, Parent = folder })
		for bottle = 0, 11 do
			decor({ Name = "SodaBottle", Size = Vector3.new(0.5, 1.4, 0.5), CFrame = at(HALF_WIDTH - 0.8, 5.8 + shelf * 2.4, 1 + bottle * 2), Color = CUP_COLORS[(bottle + shelf) % #CUP_COLORS + 1], Material = Enum.Material.Glass, Transparency = 0.15, Parent = folder })
		end
	end
	local sign = decor({ Name = "SodaSign", Size = Vector3.new(0.2, 2.2, 10), CFrame = at(HALF_WIDTH - 0.3, 13, 12), Color = Colors.Black, Parent = folder })
	neonText(sign, Enum.NormalId.Left, "SODA BAR", NEON_BLUE)
end

local function buildDecor(venue: Model, at, rng: Random)
	local folder = newFolder("Decor", venue)
	local bulb = decor({ Name = "Bulb", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, CFrame = at(0, CEILING - 2, BACK_Z + 10), Color = Color3.fromRGB(255, 200, 140), Material = Enum.Material.Neon, Parent = folder })
	local light = Instance.new("PointLight")
	light.Range = 26
	light.Brightness = 1.2
	light.Color = Color3.fromRGB(255, 170, 120)
	light.Parent = bulb
	for _, spot in ipairs(TABLE_SPOTS) do
		roundTable(folder, at, spot[1], spot[2], rng)
	end
	buildBarCounter(folder, at)
	-- neon wall art on the left wall
	local left = -HALF_WIDTH + 0.3
	local main = decor({ Name = "ClubSign", Size = Vector3.new(0.2, 4, 18), CFrame = at(left, 10, 6), Color = Colors.Black, Parent = folder })
	neonText(main, Enum.NormalId.Right, "THE UNDERGROUND", NEON_PINK)
	local live = decor({ Name = "LiveSign", Size = Vector3.new(0.2, 2, 8), CFrame = at(left, 5.5, 22), Color = Colors.Black, Parent = folder })
	neonText(live, Enum.NormalId.Right, "♪ LIVE DRUMS ♪", Colors.Gold)
	for index = 0, 3 do
		decor({ Name = "NeonTube", Size = Vector3.new(0.3, 0.3, 10), CFrame = at(left + 0.2, 2.5 + index * 0.01, -6 + index * 11), Color = index % 2 == 0 and NEON_PINK or NEON_BLUE, Material = Enum.Material.Neon, Parent = folder })
	end
	local glow = decor({ Name = "RoomGlow", Size = Vector3.one, CFrame = at(0, CEILING - 4, 14), Transparency = 1, Parent = folder })
	local roomLight = Instance.new("PointLight")
	roomLight.Range = 40
	roomLight.Brightness = 0.6
	roomLight.Color = Color3.fromRGB(180, 80, 200)
	roomLight.Parent = glow
end

-- What flies at tier 2: the ceiling tiles and the hanging neon.
local function buildBreakaway(venue: Model, at, rng: Random)
	local folder = newFolder("Breakaway", venue)
	local tile = 8
	for x = -HALF_WIDTH + tile / 2, HALF_WIDTH - tile / 2, tile do
		for z = BACK_Z + tile / 2, FRONT_Z - tile / 2, tile do
			local part = newPart({ Name = "CeilingTile", Size = Vector3.new(tile - 0.2, 0.6, tile - 0.2), CFrame = at(x, CEILING + 0.3, z), Color = Color3.fromRGB(55, 50, 55), Material = Enum.Material.Concrete, CanCollide = false, Parent = folder })
			part:SetAttribute("BlowDir", Vector3.new(rng:NextNumber(-0.5, 0.5), 1, rng:NextNumber(-0.3, 0.6)))
		end
	end
	for index, x in ipairs({ -12, 0, 12 }) do
		local hanging = newPart({ Name = "HangingNeon", Size = Vector3.new(6, 0.35, 0.35), CFrame = at(x, CEILING - 3, 6 + index * 2), Color = index == 2 and NEON_BLUE or NEON_PINK, Material = Enum.Material.Neon, CanCollide = false, Parent = folder })
		hanging:SetAttribute("BlowDir", Vector3.new(x / 12, 0.8, 0.5))
	end
end

local function buildCrowds(venue: Model, at, rng: Random, owner: Player)
	local origin = at(0, 0, 0).Position
	local drummer = origin + Vector3.new(0, STAGE_HEIGHT, -8)
	local crowds = { newFolder("Crowd0", venue), newFolder("Crowd1", venue), newFolder("Crowd2", venue) }
	local spots = {}
	-- tier 0: three regulars by the nearest tables
	for _, spot in ipairs({ { -14, 9 }, { 14, 11 }, { -6, 19 } }) do
		makeFan(spots, crowds[1], origin + Vector3.new(spot[1], 0, spot[2]), drummer, origin)
	end
	-- tier 1: people leave their tables for the front
	for column = 0, 9 do
		makeFan(spots, crowds[2], origin + Vector3.new(-18 + column * 4, 0, 4 + (column % 2) * 2.5), drummer, origin)
	end
	-- tier 2: the whole room, wall to wall
	for row = 0, 2 do
		for column = 0, 8 do
			local jitter = Vector3.new(rng:NextNumber(-0.8, 0.8), 0, rng:NextNumber(-0.8, 0.8))
			makeFan(spots, crowds[3], origin + Vector3.new(-22 + column * 5.2, 0, 14 + row * 6) + jitter, drummer, origin)
		end
	end
	task.spawn(shared.fillCrowd, spots, owner, rng)
end

function BarBuilder.build(origin: CFrame, owner: Player): Model
	local venue = Instance.new("Model")
	venue.Name = "Bar_" .. owner.UserId
	venue:SetAttribute("OwnerUserId", owner.UserId)
	venue:SetAttribute("VenueId", "bar")
	venue:SetAttribute("Indoor", true) -- the finale throws sparks instead of lightning
	local rng = Random.new(owner.UserId + 33)
	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end
	local function onStage(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y + STAGE_HEIGHT, z)
	end
	buildRoom(venue, at)
	buildDecor(venue, at, rng)
	buildBreakaway(venue, at, rng)
	shared.buildDrumKit(venue, onStage)
	buildCrowds(venue, at, rng, owner)
	-- spots hang from the ceiling instead of the garage's driveway poles
	shared.buildShowFx(venue, onStage, {
		{ Vector3.new(-14, CEILING - 3, -14), Vector3.new(0, 2, 18) },
		{ Vector3.new(14, CEILING - 3, -14), Vector3.new(0, 2, 18) },
		{ Vector3.new(-16, CEILING - 3, 26), Vector3.new(0, 3, -6) },
		{ Vector3.new(16, CEILING - 3, 26), Vector3.new(0, 3, -6) },
	})
	shared.buildCamera(venue, onStage)
	venue.PrimaryPart = venue.Structure.Floor
	venue.PrimaryPart.PivotOffset = venue.PrimaryPart.CFrame:ToObjectSpace(origin)
	return venue
end

return BarBuilder
