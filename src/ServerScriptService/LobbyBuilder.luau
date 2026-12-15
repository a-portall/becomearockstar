-- Location: ServerScriptService > LobbyBuilder (ModuleScript)
-- Builds the shared lobby everyone spawns into: a neon plaza with a showcase stage in the middle
-- and four stations you walk up to: JAM OUT (play a song), SHOP, CUSTOMIZE and LEADERBOARD.
-- Each station has a ProximityPrompt tagged with the attribute LobbyZone = station id;
-- the client opens the matching menu when you trigger it.

local GarageBuilder = require(script.Parent:WaitForChild("GarageBuilder"))
local StadiumBuilder = require(script.Parent:WaitForChild("StadiumBuilder"))

local LobbyBuilder = {}

local PLAZA_TILES = 10
local TILE_SIZE = 17
local FLOOR_TOP = 0.5
local TILE_COLORS = { Color3.fromRGB(62, 40, 128), Color3.fromRGB(40, 30, 98) }
local GOLD = Color3.fromRGB(255, 200, 0)
local BLUE = Color3.fromRGB(0, 170, 255)
local PURPLE = Color3.fromRGB(176, 80, 255)
local GREEN = Color3.fromRGB(40, 210, 110)
local PINK = Color3.fromRGB(255, 90, 200)
local INK = Color3.fromRGB(28, 18, 56)
local STAGE_CENTER = Vector3.new(0, 0, -8)
local SPAWN_POSITION = Vector3.new(0, FLOOR_TOP + 0.05, 62)
local LOOK_TARGET = Vector3.new(0, 0, 10) -- stations face this point

LobbyBuilder.STATIONS = {
	{ id = "jam", title = "JAM OUT", icon = "🎶", action = "Jam Out", color = GOLD, position = Vector3.new(-48, 0, 30), width = 21 },
	{ id = "shop", title = "SHOP", icon = "🛒", action = "Shop", color = BLUE, position = Vector3.new(48, 0, 30), width = 21 },
	{ id = "customize", title = "CUSTOMIZE", icon = "🎨", action = "Customize", color = PURPLE, position = Vector3.new(-56, 0, -36), width = 21 },
	{ id = "leaderboard", title = "LEADERBOARD", icon = "🏆", action = "Leaderboard", color = GREEN, position = Vector3.new(56, 0, -36), width = 31, lift = 11 }, -- lifted: podium goes under the screen
}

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

local function uprightCylinder(props): BasePart
	local merged = table.clone(props)
	merged.Shape = Enum.PartType.Cylinder
	merged.CFrame = props.CFrame * CFrame.Angles(0, 0, math.pi / 2)
	return newPart(merged)
end

local function newModel(name: string, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

-- White text with a thick dark outline, for signs in the world.
local function signText(parent: Instance, text: string, position: UDim2, size: UDim2, strokeColor: Color3?)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	label.Position = position
	label.Size = size
	local stroke = Instance.new("UIStroke")
	stroke.Color = strokeColor or INK
	stroke.Thickness = 6
	stroke.Parent = label
	label.Parent = parent
	return label
end

local function surfaceGui(part: BasePart, face: Enum.NormalId, color: Color3?): Frame
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0
	gui.Parent = part
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color or Color3.new(1, 1, 1)
	frame.BackgroundTransparency = color and 0 or 1
	frame.Parent = gui
	if color then
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 190))
		gradient.Parent = frame
	end
	return frame
end

-- Floor -----------------------------------------------------------------------------
local function buildPlaza(lobby: Model)
	local floor = newModel("Plaza", lobby)
	local half = PLAZA_TILES * TILE_SIZE / 2
	for x = 0, PLAZA_TILES - 1 do
		for z = 0, PLAZA_TILES - 1 do
			newPart({
				Name = "Tile",
				Size = Vector3.new(TILE_SIZE, 1, TILE_SIZE),
				CFrame = CFrame.new(-half + (x + 0.5) * TILE_SIZE, FLOOR_TOP - 0.5, -half + (z + 0.5) * TILE_SIZE),
				Color = TILE_COLORS[(x + z) % 2 + 1],
				Parent = floor,
			})
		end
	end
	for _, edge in ipairs({ { 0, half }, { 0, -half }, { half, 0 }, { -half, 0 } }) do
		local alongX = edge[1] == 0
		newPart({
			Name = "Trim",
			Size = alongX and Vector3.new(half * 2 + 1.5, 0.5, 1.5) or Vector3.new(1.5, 0.5, half * 2 + 1.5),
			CFrame = CFrame.new(edge[1], FLOOR_TOP + 0.1, edge[2]),
			Color = GOLD,
			Material = Enum.Material.Neon,
			Parent = floor,
		})
	end
end

local function buildSpawn(lobby: Model): SpawnLocation
	local spawn = newPart({
		ClassName = "SpawnLocation",
		Name = "LobbySpawn",
		Size = Vector3.new(10, 0.2, 10),
		CFrame = CFrame.lookAt(SPAWN_POSITION, Vector3.new(0, SPAWN_POSITION.Y, 0)),
		Color = GOLD,
		Material = Enum.Material.Neon,
		Transparency = 0.6,
		CanCollide = false,
		Neutral = true,
		Duration = 0,
		Parent = lobby,
	}) :: SpawnLocation
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	for _, other in ipairs(workspace:GetDescendants()) do
		if other:IsA("SpawnLocation") and other ~= spawn then
			other.Enabled = false
		end
	end
	return spawn
end

-- Center stage ---------------------------------------------------------------------------
local function buildStage(lobby: Model)
	local stage = newModel("ShowcaseStage", lobby)
	local c = STAGE_CENTER
	uprightCylinder({ Name = "Base", Size = Vector3.new(3, 36, 36), CFrame = CFrame.new(c.X, FLOOR_TOP + 1.5, c.Z), Color = PURPLE, Parent = stage })
	uprightCylinder({ Name = "Rim", Size = Vector3.new(0.5, 37.5, 37.5), CFrame = CFrame.new(c.X, FLOOR_TOP + 2.8, c.Z), Color = GOLD, Material = Enum.Material.Neon, Parent = stage })
	uprightCylinder({ Name = "Deck", Size = Vector3.new(0.4, 34, 34), CFrame = CFrame.new(c.X, FLOOR_TOP + 3.1, c.Z), Color = BLUE, Parent = stage })
	GarageBuilder.buildShowcaseKit(CFrame.new(c.X, FLOOR_TOP + 3.1, c.Z), "neon", stage)

	-- Giant title sign behind the stage
	local signCenter = Vector3.new(c.X, 22, c.Z - 24)
	local sign = newPart({ Name = "TitleSign", Size = Vector3.new(54, 16, 1.5), CFrame = CFrame.new(signCenter), Color = PURPLE, Parent = stage })
	local face = surfaceGui(sign, Enum.NormalId.Back, Color3.fromRGB(120, 60, 255))
	signText(face, "🥁 BECOME A ROCKSTAR", UDim2.fromScale(0.04, 0.12), UDim2.fromScale(0.92, 0.52))
	signText(face, "FROM THE GARAGE TO THE STARS", UDim2.fromScale(0.12, 0.66), UDim2.fromScale(0.76, 0.2), Color3.fromRGB(90, 40, 0))
	for _, offset in ipairs({ Vector3.new(0, 8.6, 0), Vector3.new(0, -8.6, 0) }) do
		newPart({ Name = "SignTrim", Size = Vector3.new(56, 1.2, 2), CFrame = CFrame.new(signCenter + offset), Color = GOLD, Material = Enum.Material.Neon, Parent = stage })
	end
	for _, x in ipairs({ -22, 22 }) do
		newPart({ Name = "SignPost", Size = Vector3.new(2, 14, 2), CFrame = CFrame.new(c.X + x, FLOOR_TOP + 7, c.Z - 24), Color = Color3.fromRGB(60, 60, 75), Parent = stage })
		-- speaker stacks
		local speaker = newPart({ Name = "Speaker", Size = Vector3.new(6, 10, 5), CFrame = CFrame.new(c.X + x, FLOOR_TOP + 5, c.Z - 10), Color = Color3.fromRGB(45, 40, 70), Parent = stage })
		uprightCylinder({ Name = "Woofer", Size = Vector3.new(0.4, 4, 4), CFrame = CFrame.new(speaker.Position + Vector3.new(0, -1.8, 2.6)) * CFrame.Angles(math.pi / 2, 0, 0), Color = PINK, Material = Enum.Material.Neon, Parent = stage })
		uprightCylinder({ Name = "Tweeter", Size = Vector3.new(0.4, 2, 2), CFrame = CFrame.new(speaker.Position + Vector3.new(0, 2.6, 2.6)) * CFrame.Angles(math.pi / 2, 0, 0), Color = BLUE, Material = Enum.Material.Neon, Parent = stage })
	end

	-- Colored spotlights aimed at the kit
	local colors = { GOLD, BLUE, PINK, PURPLE }
	for index, angle in ipairs({ 45, 135, 225, 315 }) do
		local radians = math.rad(angle)
		local position = Vector3.new(c.X + math.cos(radians) * 26, 18, c.Z + math.sin(radians) * 26)
		newPart({ Name = "SpotPole", Size = Vector3.new(0.8, 18, 0.8), CFrame = CFrame.new(position.X, FLOOR_TOP + 9, position.Z), Color = Color3.fromRGB(60, 60, 75), Parent = stage })
		local head = newPart({ Name = "SpotHead", Size = Vector3.new(2, 2, 3), CFrame = CFrame.lookAt(position, Vector3.new(c.X, 4, c.Z)), Color = colors[index], Material = Enum.Material.Neon, Parent = stage })
		local spot = Instance.new("SpotLight")
		spot.Color = colors[index]
		spot.Brightness = 6
		spot.Range = 40
		spot.Angle = 40
		spot.Face = Enum.NormalId.Front
		spot.Parent = head
	end
end

-- Stations --------------------------------------------------------------------------------
local function stationProp(station, frame: CFrame, model: Model)
	if station.id == "jam" then
		GarageBuilder.buildShowcaseKit(frame * CFrame.new(0, 1.1, 3.5) * CFrame.Angles(0, math.pi, 0), "wood", model)
	elseif station.id == "shop" then
		for _, tilt in ipairs({ 0.5, -0.5 }) do
			newPart({ Name = "GiantStick", Size = Vector3.new(1.2, 14, 1.2), Shape = Enum.PartType.Cylinder, CFrame = frame * CFrame.new(0, 8, 4) * CFrame.Angles(0, 0, tilt) * CFrame.Angles(0, 0, math.pi / 2), Color = GOLD, Material = Enum.Material.Neon, Parent = model })
		end
	elseif station.id == "customize" then
		newPart({ Name = "MirrorFrame", Size = Vector3.new(9, 12, 0.6), CFrame = frame * CFrame.new(0, 7.1, 5.2), Color = PINK, Parent = model })
		newPart({ Name = "Mirror", Size = Vector3.new(7.6, 10.6, 0.3), CFrame = frame * CFrame.new(0, 7.1, 4.8), Color = Color3.fromRGB(200, 230, 255), Material = Enum.Material.Glass, Reflectance = 0.6, Transparency = 0.1, Parent = model })
	end
end

local function buildStation(lobby: Model, station)
	local model = newModel("Station_" .. station.id, lobby)
	local base = Vector3.new(station.position.X, FLOOR_TOP, station.position.Z)
	local frame = CFrame.lookAt(base, Vector3.new(LOOK_TARGET.X, FLOOR_TOP, LOOK_TARGET.Z))
	local half = station.width / 2
	local lift = station.lift or 0

	uprightCylinder({ Name = "Pad", Size = Vector3.new(0.6, 18, 18), CFrame = frame * CFrame.new(0, 0.3, 0), Color = station.color, Parent = model })
	uprightCylinder({ Name = "PadRing", Size = Vector3.new(0.4, 19.5, 19.5), CFrame = frame * CFrame.new(0, 0.2, 0), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, Parent = model })
	for _, x in ipairs({ -half + 1.25, half - 1.25 }) do
		newPart({ Name = "Pillar", Size = Vector3.new(2.5, 14 + lift, 2.5), CFrame = frame * CFrame.new(x, 7 + lift / 2, 7), Color = station.color, Parent = model })
	end
	local beam = newPart({ Name = "Beam", Size = Vector3.new(station.width, 4, 3), CFrame = frame * CFrame.new(0, 15.5 + lift, 7), Color = station.color, Parent = model })
	signText(surfaceGui(beam, Enum.NormalId.Front, station.color), station.icon .. " " .. station.title, UDim2.fromScale(0.04, 0.08), UDim2.fromScale(0.92, 0.84))
	newPart({ Name = "BeamTrim", Size = Vector3.new(station.width, 0.5, 3.2), CFrame = frame * CFrame.new(0, 13.3 + lift, 7), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, Parent = model })

	local iconAnchor = newPart({ Name = "IconAnchor", Size = Vector3.new(1, 1, 1), CFrame = frame * CFrame.new(0, 21 + lift, 7), Transparency = 1, CanCollide = false, CanQuery = false, Parent = model })
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromScale(7, 7)
	billboard.LightInfluence = 0
	billboard.MaxDistance = 250
	billboard.Parent = iconAnchor
	signText(billboard, station.icon, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))

	local promptPart = newPart({ Name = "PromptPart", Size = Vector3.new(1, 1, 1), CFrame = frame * CFrame.new(0, 3, 0), Transparency = 1, CanCollide = false, CanQuery = false, Parent = model })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = station.action
	prompt.ObjectText = station.title
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 22 -- stations are wide; 14 left dead spots at the edges
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt:SetAttribute("LobbyZone", station.id)
	prompt.Parent = promptPart

	stationProp(station, frame, model)
	return model, frame
end

-- The leaderboard station gets a big screen between its pillars. Returns the screen's Frame.
local function buildLeaderboardScreen(model: Model, frame: CFrame): Frame
	local screen = newPart({ Name = "Screen", Size = Vector3.new(25, 12, 0.8), CFrame = frame * CFrame.new(0, 18.2, 7), Color = GREEN, Parent = model })
	return surfaceGui(screen, Enum.NormalId.Front, Color3.fromRGB(20, 150, 90))
end

local function buildLamps(lobby: Model)
	local lamps = newModel("Lamps", lobby)
	local half = PLAZA_TILES * TILE_SIZE / 2 - 4
	local colors = { GOLD, BLUE, PINK, GREEN }
	local spots = {
		Vector3.new(-half, 0, -half), Vector3.new(half, 0, -half), Vector3.new(-half, 0, half), Vector3.new(half, 0, half),
		Vector3.new(-half, 0, 0), Vector3.new(half, 0, 0), Vector3.new(-25, 0, half), Vector3.new(25, 0, half),
	}
	for index, spot in ipairs(spots) do
		local color = colors[(index - 1) % #colors + 1]
		newPart({ Name = "LampPole", Size = Vector3.new(0.8, 12, 0.8), CFrame = CFrame.new(spot.X, FLOOR_TOP + 6, spot.Z), Color = Color3.fromRGB(60, 60, 75), Parent = lamps })
		local head = newPart({ Name = "LampHead", Shape = Enum.PartType.Ball, Size = Vector3.new(2.4, 2.4, 2.4), CFrame = CFrame.new(spot.X, FLOOR_TOP + 12.6, spot.Z), Color = color, Material = Enum.Material.Neon, CanCollide = false, Parent = lamps })
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 32
		light.Brightness = 2
		light.Parent = head
	end
end

-- The stadium field is terrain grass with animated blades, which poke up through thin parts.
-- Under everything the lobby builds on the ground, swap the grass for plain (bladeless) ground.
local GROUND_PART_MAX_BOTTOM = 2 -- studs above the field: anything lower sits "on the grass"
local GROUND_PART_MIN_FOOTPRINT = 3
local function clearGrassUnder(lobby: Model)
	local terrain = workspace.Terrain
	for _, part in ipairs(lobby:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local extents = part.CFrame:VectorToWorldSpace(part.Size)
			local width, depth = math.abs(extents.X), math.abs(extents.Z)
			local bottom = part.Position.Y - math.abs(extents.Y) / 2
			if bottom < GROUND_PART_MAX_BOTTOM and math.min(width, depth) >= GROUND_PART_MIN_FOOTPRINT and math.max(width, depth) < 400 then
				terrain:FillBlock(CFrame.new(part.Position.X, -4.5, part.Position.Z), Vector3.new(width + 2, 4, depth + 2), Enum.Material.Ground)
			end
		end
	end
end

-- Returns { model, spawn, leaderboardScreen, podiumFrame }.
-- podiumFrame = floor center under the leaderboard screen, facing the plaza.
function LobbyBuilder.build()
	local lobby = Instance.new("Model")
	lobby.Name = "Lobby"
	StadiumBuilder.build(lobby)
	buildPlaza(lobby)
	local spawn = buildSpawn(lobby)
	buildStage(lobby)
	buildLamps(lobby)
	local leaderboardScreen, podiumFrame
	for _, station in ipairs(LobbyBuilder.STATIONS) do
		local model, frame = buildStation(lobby, station)
		if station.id == "leaderboard" then
			leaderboardScreen = buildLeaderboardScreen(model, frame)
			podiumFrame = frame * CFrame.new(0, 0.6, 3.5)
		end
	end
	clearGrassUnder(lobby)
	lobby.Parent = workspace
	return { model = lobby, spawn = spawn, leaderboardScreen = leaderboardScreen, podiumFrame = podiumFrame }
end

return LobbyBuilder
