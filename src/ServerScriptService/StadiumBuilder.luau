-- Location: ServerScriptService > StadiumBuilder (ModuleScript)
-- The concert stadium around the lobby plaza: a walkable field, a horseshoe of stands,
-- light towers, jumbotrons and a main concert stage. An invisible border keeps players on the
-- field; beyond it (scenery only) a bay opens to the south with a city skyline and mountains.

local StadiumBuilder = {}

local FIELD_RADIUS = 190 -- players can walk out to here
local STANDS_INNER = 200
local STAND_ROWS = 11
local ROW_DEPTH = 9
local ROW_RISE = 5
local SEGMENTS = 48
local OPEN_START, OPEN_END = 60, 120 -- degrees (0 = +X, 90 = +Z/south): no stands here, view of the bay
local BORDER_HEIGHT = 80
local SEAT_COLORS = { Color3.fromRGB(220, 40, 70), Color3.fromRGB(30, 90, 200), Color3.fromRGB(240, 190, 20), Color3.fromRGB(120, 50, 200) }
local CONCRETE = Color3.fromRGB(110, 110, 125)
local STEEL = Color3.fromRGB(55, 55, 70)
local SEAT_SPACING = 3.6
local NEON_GOLD = Color3.fromRGB(255, 215, 0)
local NEON_BLUE = Color3.fromRGB(0, 180, 255)
local BEAT_TAG = "BeatNeon" -- client BeatPulse pulses every part with this tag on the music's beat
local LIGHT_COLORS = { Color3.fromRGB(255, 240, 200), Color3.fromRGB(0, 200, 255), Color3.fromRGB(255, 90, 200) }

local function newPart(props): BasePart
	local part = Instance.new(props.ClassName or "Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	for key, value in pairs(props) do
		if key ~= "Parent" and key ~= "ClassName" then
			part[key] = value
		end
	end
	part.Parent = props.Parent
	return part
end

local CollectionService = game:GetService("CollectionService")

-- Neon strip that pulses with the beat. accent = "gold" (beats 1 and 3) or "blue" (beats 2 and 4).
local function beatNeon(props, accent: string): BasePart
	props.Material = Enum.Material.Neon
	props.Color = accent == "gold" and NEON_GOLD or NEON_BLUE
	props.CastShadow = false
	props.CanCollide = false
	props.CanQuery = false
	local part = newPart(props)
	part:SetAttribute("Accent", accent)
	CollectionService:AddTag(part, BEAT_TAG)
	return part
end

-- Seats are decoration: no collision, no queries, no shadows (thousands of them).
local function seat(cframe: CFrame, color: Color3, parent: Instance)
	newPart({ Name = "Seat", Size = Vector3.new(2.6, 0.7, 2.4), CFrame = cframe * CFrame.new(0, 0.35, 0), Color = color, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Parent = parent })
	newPart({ Name = "SeatBack", Size = Vector3.new(2.6, 2.4, 0.5), CFrame = cframe * CFrame.new(0, 1.4, 1.05), Color = color, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Parent = parent })
end

local function newModel(name: string, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

local function isOpen(degrees: number): boolean
	return degrees > OPEN_START and degrees < OPEN_END
end

-- Point on a circle at `degrees` (0 = +X, 90 = +Z).
local function around(radius: number, degrees: number, y: number): Vector3
	local radians = math.rad(degrees)
	return Vector3.new(math.cos(radians) * radius, y, math.sin(radians) * radius)
end

local function facingCenter(position: Vector3): CFrame
	return CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
end

local function buildField(stadium: Model)
	local field = newModel("Field", stadium)
	-- grass in alternating mowed rings
	for ring = 0, 3 do
		local diameter = (FIELD_RADIUS + 4) * 2 - ring * 70
		newPart({ Name = "Grass", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, diameter, diameter), CFrame = CFrame.new(0, -0.1 + ring * 0.02, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = ring % 2 == 0 and Color3.fromRGB(60, 150, 60) or Color3.fromRGB(75, 170, 70), Material = Enum.Material.Grass, Parent = field })
	end
	-- running track ring just inside the stands
	newPart({ Name = "Track", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, STANDS_INNER * 2 + 4, STANDS_INNER * 2 + 4), CFrame = CFrame.new(0, -0.2, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(190, 80, 60), Parent = field })
	-- The Studio template's Baseplate (top at y = 0) used to cover our ground: remove it.
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	-- outer ground: real terrain grass (top at y = -0.5) so the outside looks like a park, not Studio
	local terrain = workspace.Terrain
	-- Terrain.Decoration (animated grass) can only be set in edit mode: the installer turns it on.
	terrain:FillBlock(CFrame.new(0, -4.5, -400), Vector3.new(2048, 4, 1400), Enum.Material.Grass)
	terrain:FillBlock(CFrame.new(0, -4.6, FIELD_RADIUS + 40), Vector3.new(2048, 4, 60), Enum.Material.LeafyGrass)
end

local function buildStands(stadium: Model)
	local stands = newModel("Stands", stadium)
	local step = 360 / SEGMENTS
	for segment = 0, SEGMENTS - 1 do
		local degrees = segment * step + step / 2
		if not isOpen(degrees) then
			local color = SEAT_COLORS[math.floor(segment / 3) % #SEAT_COLORS + 1]
			for row = 0, STAND_ROWS - 1 do
				local radius = STANDS_INNER + row * ROW_DEPTH + ROW_DEPTH / 2
				local height = 4 + row * ROW_RISE
				local width = 2 * math.pi * radius / SEGMENTS + 0.6
				local center = around(radius, degrees, height / 2)
				local rowPart = newPart({ Name = "Row", Size = Vector3.new(width, height, ROW_DEPTH), CFrame = facingCenter(center), Color = CONCRETE, Parent = stands })
				-- individual seats along the tread (back half), facing the field
				local count = math.max(1, math.floor(width / SEAT_SPACING))
				for index = 1, count do
					local x = (index - (count + 1) / 2) * SEAT_SPACING
					seat(rowPart.CFrame * CFrame.new(x, height / 2, ROW_DEPTH * 0.15), color, stands) -- back rest sits on +Z, away from the field
				end
				if row == 0 then -- front lip neon, alternating accents per segment
					beatNeon({ Name = "LipNeon", Size = Vector3.new(width, 0.5, 0.5), CFrame = rowPart.CFrame * CFrame.new(0, height / 2, -ROW_DEPTH / 2 - 0.2), Parent = stands }, segment % 2 == 0 and "gold" or "blue")
				end
			end
			-- back wall + roof lip
			local outer = STANDS_INNER + STAND_ROWS * ROW_DEPTH + 2
			local wallHeight = 4 + STAND_ROWS * ROW_RISE + 14
			local wallWidth = 2 * math.pi * outer / SEGMENTS + 1
			newPart({ Name = "BackWall", Size = Vector3.new(wallWidth, wallHeight, 4), CFrame = facingCenter(around(outer, degrees, wallHeight / 2)), Color = STEEL, Parent = stands })
			local roof = newPart({ Name = "RoofLip", Size = Vector3.new(wallWidth, 2, 26), CFrame = facingCenter(around(outer - 12, degrees, wallHeight)) * CFrame.Angles(-0.12, 0, 0), Color = Color3.fromRGB(230, 230, 240), Parent = stands })
			beatNeon({ Name = "RoofNeon", Size = Vector3.new(wallWidth, 0.5, 0.5), CFrame = roof.CFrame * CFrame.new(0, -1.1, -13), Parent = stands }, "blue")
			if segment % 4 == 0 then -- hanging banners under the roof lip
				local bannerColor = segment % 8 == 0 and Color3.fromRGB(200, 30, 60) or Color3.fromRGB(40, 30, 120)
				newPart({ Name = "Banner", Size = Vector3.new(8, 16, 0.3), CFrame = facingCenter(around(outer - 2.5, degrees, wallHeight - 10)), Color = bannerColor, Material = Enum.Material.Fabric, CastShadow = false, Parent = stands })
				beatNeon({ Name = "BannerTrim", Size = Vector3.new(8.2, 0.5, 0.4), CFrame = facingCenter(around(outer - 2.6, degrees, wallHeight - 18)), Parent = stands }, "gold")
			end
		end
	end
end

local function buildLightTowers(stadium: Model)
	local towers = newModel("LightTowers", stadium)
	for index, degrees in ipairs({ 20, 160, 215, 270, 325 }) do
		local base = around(STANDS_INNER + STAND_ROWS * ROW_DEPTH + 10, degrees, 0)
		newPart({ Name = "Mast", Size = Vector3.new(4, 130, 4), CFrame = CFrame.new(base + Vector3.new(0, 65, 0)), Color = STEEL, Parent = towers })
		local bank = newPart({ Name = "LightBank", Size = Vector3.new(24, 12, 2), CFrame = CFrame.lookAt(base + Vector3.new(0, 132, 0), Vector3.new(0, 0, 0)), Color = LIGHT_COLORS[(index - 1) % #LIGHT_COLORS + 1], Material = Enum.Material.Neon, Parent = towers })
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Range = 60
		spot.Angle = 50
		spot.Brightness = 3
		spot.Color = bank.Color
		spot.Parent = bank
	end
end

local function jumbotronText(part: BasePart, title: string, subtitle: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 12
	gui.Parent = part
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(70, 40, 200)
	frame.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(Color3.fromRGB(255, 90, 200), Color3.fromRGB(60, 40, 220))
	gradient.Parent = frame
	for index, text in ipairs({ title, subtitle }) do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Text = text
		label.Position = UDim2.fromScale(0.05, index == 1 and 0.12 or 0.62)
		label.Size = UDim2.fromScale(0.9, index == 1 and 0.46 or 0.24)
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(28, 18, 56)
		stroke.Thickness = 8
		stroke.Parent = label
		label.Parent = frame
	end
end

local function buildJumbotrons(stadium: Model)
	local screens = newModel("Jumbotrons", stadium)
	for _, entry in ipairs({ { 200, "🥁 BECOME A ROCKSTAR", "LIVE TONIGHT" }, { 340, "🔥 WORLD TOUR", "FROM THE GARAGE TO THE STARS" } }) do
		local position = around(STANDS_INNER + STAND_ROWS * ROW_DEPTH - 10, entry[1], 4 + STAND_ROWS * ROW_RISE + 26)
		local screen = newPart({ Name = "Screen", Size = Vector3.new(70, 34, 2), CFrame = facingCenter(position), Color = Color3.fromRGB(20, 20, 30), Parent = screens })
		newPart({ Name = "Frame", Size = Vector3.new(74, 38, 1.5), CFrame = screen.CFrame * CFrame.new(0, 0, 1.2), Color = STEEL, Parent = screens })
		newPart({ Name = "Legs", Size = Vector3.new(6, position.Y, 6), CFrame = CFrame.new(position.X, position.Y / 2, position.Z), Color = STEEL, Parent = screens })
		jumbotronText(screen, entry[2], entry[3])
	end
end

-- The big concert stage at the north end (walkable).
local function buildMainStage(stadium: Model)
	local stage = newModel("MainStage", stadium)
	local z = -(FIELD_RADIUS - 28)
	newPart({ Name = "Deck", Size = Vector3.new(90, 6, 34), CFrame = CFrame.new(0, 3, z), Color = Color3.fromRGB(30, 30, 40), Parent = stage })
	beatNeon({ Name = "DeckEdge", Size = Vector3.new(91, 0.6, 1), CFrame = CFrame.new(0, 6.2, z + 17), Parent = stage }, "gold")
	newPart({ Name = "Steps", Size = Vector3.new(20, 3, 6), CFrame = CFrame.new(0, 1.5, z + 20), Color = Color3.fromRGB(60, 60, 75), Parent = stage })
	local wall = newPart({ Name = "LedWall", Size = Vector3.new(70, 30, 2), CFrame = CFrame.lookAt(Vector3.new(0, 24, z - 14), Vector3.new(0, 24, 0)), Color = Color3.fromRGB(20, 20, 30), Parent = stage })
	jumbotronText(wall, "ROCK THE STADIUM", "PLAY TO FILL THE SEATS")
	-- truss arch
	for _, x in ipairs({ -42, 42 }) do
		newPart({ Name = "TrussLeg", Size = Vector3.new(3, 44, 3), CFrame = CFrame.new(x, 22, z), Color = Color3.fromRGB(200, 200, 210), Material = Enum.Material.DiamondPlate, Parent = stage })
		for level = 1, 3 do
			newPart({ Name = "SpeakerBox", Size = Vector3.new(7, 6, 6), CFrame = CFrame.new(x * 1.18, 3 + level * 6.2, z + 8), Color = Color3.fromRGB(25, 25, 32), Parent = stage })
		end
	end
	newPart({ Name = "TrussTop", Size = Vector3.new(88, 3, 3), CFrame = CFrame.new(0, 44, z), Color = Color3.fromRGB(200, 200, 210), Material = Enum.Material.DiamondPlate, Parent = stage })
	beatNeon({ Name = "TrussNeon", Size = Vector3.new(88, 0.5, 0.5), CFrame = CFrame.new(0, 42.3, z + 1.6), Parent = stage }, "blue")
	for _, x in ipairs({ -42, 42 }) do
		beatNeon({ Name = "TrussLegNeon", Size = Vector3.new(0.5, 40, 0.5), CFrame = CFrame.new(x, 22, z + 1.6), Parent = stage }, "gold")
	end
	for index = 0, 6 do
		local x = -36 + index * 12
		local head = newPart({ Name = "StageLight", Size = Vector3.new(2.2, 2.2, 3), CFrame = CFrame.lookAt(Vector3.new(x, 41.5, z), Vector3.new(x * 0.5, 6, z + 20)), Color = LIGHT_COLORS[index % #LIGHT_COLORS + 1], Material = Enum.Material.Neon, Parent = stage })
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Range = 45
		spot.Angle = 35
		spot.Brightness = 4
		spot.Color = head.Color
		spot.Parent = head
	end
end

-- Invisible ring + a visible railing at the open end, so players stay on the field.
local function buildBorder(stadium: Model)
	local border = newModel("Border", stadium)
	local count = 64
	for index = 0, count - 1 do
		local degrees = index * 360 / count
		local width = 2 * math.pi * FIELD_RADIUS / count + 1
		local center = around(FIELD_RADIUS + 2, degrees, BORDER_HEIGHT / 2)
		newPart({ Name = "Wall", Size = Vector3.new(width, BORDER_HEIGHT, 2), CFrame = facingCenter(center), Transparency = 1, CanQuery = false, Parent = border })
		if isOpen(degrees) then
			newPart({ Name = "Railing", Size = Vector3.new(width, 0.6, 0.6), CFrame = facingCenter(around(FIELD_RADIUS, degrees, 3.5)), Color = Color3.fromRGB(230, 230, 240), Material = Enum.Material.Metal, Parent = border })
			newPart({ Name = "Post", Size = Vector3.new(0.5, 3.5, 0.5), CFrame = CFrame.new(around(FIELD_RADIUS, degrees, 1.75)), Color = Color3.fromRGB(230, 230, 240), Material = Enum.Material.Metal, Parent = border })
		end
	end
	-- a ceiling so nobody jumps over
	newPart({ Name = "Ceiling", Size = Vector3.new(2 * FIELD_RADIUS + 20, 2, 2 * FIELD_RADIUS + 20), CFrame = CFrame.new(0, BORDER_HEIGHT, 0), Transparency = 1, CanQuery = false, Parent = border })
end

-- Scenery beyond the border: beach, bay, city skyline, mountains. Not reachable.
local function buildBackdrop(stadium: Model, rng: Random)
	local backdrop = newModel("Backdrop", stadium)
	newPart({ Name = "Beach", Size = Vector3.new(1600, 2, 120), CFrame = CFrame.new(0, -1.2, FIELD_RADIUS + 70), Color = Color3.fromRGB(235, 210, 150), Material = Enum.Material.Sand, Parent = backdrop })
	-- real terrain water (waves + reflections) from the beach out to the city
	local terrain = workspace.Terrain
	terrain.WaterColor = Color3.fromRGB(20, 110, 170)
	terrain.WaterWaveSize = 0.35
	terrain.WaterWaveSpeed = 12
	terrain.WaterReflectance = 0.6
	terrain.WaterTransparency = 0.55
	terrain:FillBlock(CFrame.new(0, -14, FIELD_RADIUS + 820), Vector3.new(4096, 12, 1400), Enum.Material.Sand) -- sea floor
	terrain:FillBlock(CFrame.new(0, -6, FIELD_RADIUS + 820), Vector3.new(4096, 4, 1400), Enum.Material.Water)
	-- city across the bay
	local towerColors = { Color3.fromRGB(150, 170, 200), Color3.fromRGB(110, 130, 170), Color3.fromRGB(190, 200, 215), Color3.fromRGB(90, 100, 140) }
	for index = 1, 70 do
		local x = rng:NextNumber(-900, 900)
		local z = FIELD_RADIUS + rng:NextNumber(780, 1000)
		local height = rng:NextNumber(60, 260) * (1 - math.abs(x) / 1400)
		local width = rng:NextNumber(30, 70)
		local tower = newPart({ Name = "Tower", Size = Vector3.new(width, height, width), CFrame = CFrame.new(x, height / 2, z), Color = towerColors[index % #towerColors + 1], Material = Enum.Material.Glass, Reflectance = 0.2, CastShadow = false, Parent = backdrop })
		if index % 3 == 0 then
			newPart({ Name = "Beacon", Size = Vector3.new(3, 3, 3), CFrame = CFrame.new(x, height + 2, z), Color = Color3.fromRGB(255, 60, 60), Material = Enum.Material.Neon, CastShadow = false, Parent = backdrop })
		end
		tower:SetAttribute("Scenery", true)
	end
	newPart({ Name = "CityShore", Size = Vector3.new(2000, 4, 400), CFrame = CFrame.new(0, -0.5, FIELD_RADIUS + 900), Color = Color3.fromRGB(90, 95, 105), Parent = backdrop })
	-- mountains ring the horizon
	for index = 0, 13 do
		local degrees = index * 360 / 14 + rng:NextNumber(-8, 8)
		local radius = rng:NextNumber(1500, 1800)
		local height = rng:NextNumber(260, 480)
		local center = around(radius, degrees, 0)
		newPart({ Name = "Mountain", Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1) * height * 1.6, CFrame = CFrame.new(center), Color = Color3.fromRGB(80, 105, 90), Material = Enum.Material.Rock, CastShadow = false, Parent = backdrop })
		newPart({ Name = "SnowCap", Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1) * height * 0.5, CFrame = CFrame.new(center + Vector3.new(0, height * 0.62, 0)), Color = Color3.fromRGB(240, 245, 255), Material = Enum.Material.Snow, CastShadow = false, Parent = backdrop })
	end
end

function StadiumBuilder.build(parent: Instance): Model
	local stadium = newModel("Stadium", parent)
	buildField(stadium)
	buildStands(stadium)
	buildLightTowers(stadium)
	buildJumbotrons(stadium)
	buildMainStage(stadium)
	buildBorder(stadium)
	buildBackdrop(stadium, Random.new(7))
	return stadium
end

return StadiumBuilder
