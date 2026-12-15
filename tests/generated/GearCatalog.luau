-- Minimal Roblox stand-ins so shared modules can load in the plain Luau CLI.
local function enumProxy(path)
	return setmetatable({ _path = path }, {
		__index = function(self, key)
			return enumProxy(self._path .. "." .. key)
		end,
	})
end

Enum = enumProxy("Enum")
Color3 = {
	fromRGB = function(r, g, b)
		return { r = r, g = g, b = b }
	end,
}
-- Location: ReplicatedStorage > GearCatalog (ModuleScript)
-- Everything you can own: kits, sticks, hit effects, announcers, plus the crates and their odds.
-- GameConfig re-exports these, so the rest of the game keeps using GameConfig.getItem & co.
-- price = nil means "crates only" (every Legendary).

local GearCatalog = {}

GearCatalog.Rarities = {
	{ id = "common", label = "COMMON", color = Color3.fromRGB(170, 175, 190) },
	{ id = "rare", label = "RARE", color = Color3.fromRGB(0, 170, 255) },
	{ id = "epic", label = "EPIC", color = Color3.fromRGB(170, 90, 255) },
	{ id = "legendary", label = "LEGENDARY", color = Color3.fromRGB(255, 190, 0) },
}

-- Kits: shell/cymbal/rim looks. aura = Legendary glow around the kit (and you, in the lobby).
GearCatalog.Kits = {
	{ id = "wood", name = "Basic Wood Kit", description = "Where every legend starts.", rarity = "common", price = 0, unlockLevel = 1,
		shellColor = Color3.fromRGB(150, 90, 50), shellMaterial = Enum.Material.Wood,
		cymbalColor = Color3.fromRGB(205, 170, 80), cymbalMaterial = Enum.Material.Metal,
		rimColor = Color3.fromRGB(200, 200, 210), rimMaterial = Enum.Material.Metal },
	{ id = "neon", name = "Neon Spray Kit", description = "Spray-painted. Glows in the dark.", rarity = "rare", price = 800, unlockLevel = 3,
		shellColor = Color3.fromRGB(25, 25, 45), shellMaterial = Enum.Material.SmoothPlastic,
		cymbalColor = Color3.fromRGB(255, 214, 0), cymbalMaterial = Enum.Material.Metal,
		rimColor = Color3.fromRGB(0, 220, 255), rimMaterial = Enum.Material.Neon },
	{ id = "crystal", name = "Crystal Prismatic Kit", description = "Rainbow light in every hit.", rarity = "epic", price = 2000, unlockLevel = 6,
		shellColor = Color3.fromRGB(190, 230, 255), shellMaterial = Enum.Material.Glass, shellTransparency = 0.25,
		cymbalColor = Color3.fromRGB(230, 200, 255), cymbalMaterial = Enum.Material.Glass,
		rimColor = Color3.fromRGB(255, 120, 230), rimMaterial = Enum.Material.Neon, shimmer = true },
	{ id = "magma", name = "Magma Kit", description = "Cracked rock. Molten core.", rarity = "epic", price = 2400, unlockLevel = 9,
		shellColor = Color3.fromRGB(60, 30, 25), shellMaterial = Enum.Material.CrackedLava,
		cymbalColor = Color3.fromRGB(255, 120, 20), cymbalMaterial = Enum.Material.Neon,
		rimColor = Color3.fromRGB(255, 80, 0), rimMaterial = Enum.Material.Neon, embers = true },
	{ id = "cosmic", name = "Cosmic Meteor Kit", description = "Forged from a fallen star.", rarity = "legendary", unlockLevel = 1,
		shellColor = Color3.fromRGB(30, 10, 70), shellMaterial = Enum.Material.ForceField,
		cymbalColor = Color3.fromRGB(120, 220, 255), cymbalMaterial = Enum.Material.Neon,
		rimColor = Color3.fromRGB(255, 255, 255), rimMaterial = Enum.Material.Neon, aura = Color3.fromRGB(140, 90, 255), stars = true },
}

-- Sticks. trail = streak behind the tip when you swing.
GearCatalog.Sticks = {
	{ id = "wood", name = "Classic Sticks", description = "Trusty hickory.", rarity = "common", price = 0, unlockLevel = 1, color = Color3.fromRGB(222, 184, 135), material = Enum.Material.Wood },
	{ id = "glow", name = "Glow Sticks", description = "Leaves a blue streak.", rarity = "rare", price = 600, unlockLevel = 2, color = Color3.fromRGB(0, 200, 255), material = Enum.Material.Neon, trail = Color3.fromRGB(0, 200, 255) },
	{ id = "bubblegum", name = "Bubblegum Sticks", description = "Sweet pink streaks.", rarity = "rare", price = 750, unlockLevel = 3, color = Color3.fromRGB(255, 110, 200), material = Enum.Material.Neon, trail = Color3.fromRGB(255, 110, 200) },
	{ id = "gold", name = "Golden Sticks", description = "Pure rockstar flex.", rarity = "epic", price = 1500, unlockLevel = 5, color = Color3.fromRGB(255, 214, 0), material = Enum.Material.Neon, trail = Color3.fromRGB(255, 214, 0) },
	{ id = "frost", name = "Frost Sticks", description = "Ice cold grooves.", rarity = "epic", price = 1800, unlockLevel = 6, color = Color3.fromRGB(170, 240, 255), material = Enum.Material.Ice, trail = Color3.fromRGB(170, 240, 255) },
	{ id = "lightning", name = "Lightning Arc Sticks", description = "Crackles on every hit.", rarity = "epic", price = 2200, unlockLevel = 8, color = Color3.fromRGB(150, 200, 255), material = Enum.Material.Neon, trail = Color3.fromRGB(120, 170, 255), sparks = true },
	{ id = "fire", name = "Fire Ember Sticks", description = "Too hot to hold.", rarity = "epic", price = 2500, unlockLevel = 8, color = Color3.fromRGB(255, 110, 20), material = Enum.Material.Neon, trail = Color3.fromRGB(255, 80, 0), fire = true },
	{ id = "meteor", name = "Meteor Shower Sticks", description = "Every hit is a shooting star.", rarity = "legendary", unlockLevel = 1, color = Color3.fromRGB(180, 120, 255), material = Enum.Material.Neon, trail = Color3.fromRGB(255, 255, 255), fire = true, sparks = true },
}

-- Hit effects: what bursts out of a drum when you hit it.
GearCatalog.Effects = {
	{ id = "sparks", name = "Clean Sparks", description = "A tidy little pop.", rarity = "common", price = 0, unlockLevel = 1, color = Color3.fromRGB(255, 240, 200), burst = 6 },
	{ id = "stars", name = "Gold Stars", description = "Stars fly off every hit.", rarity = "rare", price = 700, unlockLevel = 2, color = Color3.fromRGB(255, 214, 0), burst = 10, ring = false },
	{ id = "shockwave", name = "Electric Shockwave", description = "A blue ring rips outward.", rarity = "epic", price = 1700, unlockLevel = 5, color = Color3.fromRGB(80, 200, 255), burst = 14, ring = true },
	{ id = "fireburst", name = "Fire Burst", description = "Flames on the downbeat.", rarity = "epic", price = 2000, unlockLevel = 7, color = Color3.fromRGB(255, 110, 20), burst = 16, ring = true },
	{ id = "supernova", name = "Cosmic Supernova", description = "A tiny galaxy, every hit.", rarity = "legendary", unlockLevel = 1, color = Color3.fromRGB(170, 120, 255), burst = 24, ring = true },
}

-- Announcers: who shouts your combos. style picks the voice lines (see Announcer on the client).
GearCatalog.Announcers = {
	{ id = "hype", name = "Hype DJ", description = "LET'S GOOO!", rarity = "common", price = 0, unlockLevel = 1, color = Color3.fromRGB(255, 120, 200) },
	{ id = "chant", name = "Stadium Crowd Chant", description = "The whole crowd has your back.", rarity = "rare", price = 900, unlockLevel = 4, color = Color3.fromRGB(80, 255, 140) },
	{ id = "robot", name = "Cyber Robot", description = "COMBO. DETECTED.", rarity = "epic", price = 2200, unlockLevel = 7, color = Color3.fromRGB(0, 230, 255) },
	{ id = "legend", name = "Rockstar Legend", description = "A voice from the hall of fame.", rarity = "legendary", unlockLevel = 1, color = Color3.fromRGB(255, 190, 0) },
}

-- Victory emotes: played on your avatar when you finish a song (and when you win a duel).
GearCatalog.Emotes = {
	{ id = "rockHand", name = "Rock Hand", description = "Horns up, fist pumping.", rarity = "common", price = 0, unlockLevel = 1, color = Color3.fromRGB(255, 120, 80) },
	{ id = "headbang", name = "Headbang", description = "Whole body says YES.", rarity = "rare", price = 650, unlockLevel = 2, color = Color3.fromRGB(80, 200, 255) },
	{ id = "stickTwirl", name = "Stick Twirl", description = "Spin 'em like a pro.", rarity = "rare", price = 850, unlockLevel = 4, color = Color3.fromRGB(255, 214, 0) },
	{ id = "crossX", name = "Crossed Sticks X", description = "The rockstar salute.", rarity = "epic", price = 1900, unlockLevel = 6, color = Color3.fromRGB(170, 90, 255) },
	{ id = "powerSlide", name = "Power Slide", description = "Lean back. Soak it in.", rarity = "legendary", unlockLevel = 1, color = Color3.fromRGB(255, 190, 0) },
}

-- Crates. odds = % per rarity (adds to 100); what you see in the shop is exactly what the server rolls.
GearCatalog.Crates = {
	{ id = "standard", name = "Standard Crate", icon = "📦", price = 500, unlockLevel = 1, color = Color3.fromRGB(60, 140, 255),
		odds = { common = 70, rare = 25, epic = 4.5, legendary = 0.5 } },
	{ id = "rockstar", name = "Rockstar Crate", icon = "🎸", price = 1500, unlockLevel = 3, color = Color3.fromRGB(170, 90, 255),
		odds = { common = 40, rare = 40, epic = 17, legendary = 3 } },
	{ id = "legend", name = "Legend Crate", icon = "👑", price = 4000, unlockLevel = 6, color = Color3.fromRGB(255, 170, 0),
		odds = { common = 0, rare = 50, epic = 40, legendary = 10 } },
}
GearCatalog.DUPLICATE_REFUND = 0.5 -- share of the crate price you get back for a duplicate

-- Everything you can buy/equip. owned/equipped = the save-data fields for that category.
GearCatalog.Categories = {
	{ id = "kits", label = "KITS", icon = "🥁", list = GearCatalog.Kits, owned = "ownedKits", equipped = "equippedKit" },
	{ id = "sticks", label = "STICKS", icon = "🥢", list = GearCatalog.Sticks, owned = "ownedSticks", equipped = "equippedSticks" },
	{ id = "effects", label = "EFFECTS", icon = "✨", list = GearCatalog.Effects, owned = "ownedEffects", equipped = "equippedEffect" },
	{ id = "announcers", label = "VOICES", icon = "📣", list = GearCatalog.Announcers, owned = "ownedAnnouncers", equipped = "equippedAnnouncer" },
	{ id = "emotes", label = "EMOTES", icon = "🤘", list = GearCatalog.Emotes, owned = "ownedEmotes", equipped = "equippedEmote" },
}

function GearCatalog.getCrate(crateId: string)
	for _, crate in ipairs(GearCatalog.Crates) do
		if crate.id == crateId then
			return crate
		end
	end
	return nil
end

-- Every item of a rarity, across all categories: { { item, category }, ... }
function GearCatalog.itemsOfRarity(rarityId: string)
	local found = {}
	for _, category in ipairs(GearCatalog.Categories) do
		for _, item in ipairs(category.list) do
			if item.rarity == rarityId then
				table.insert(found, { item = item, category = category })
			end
		end
	end
	return found
end

-- rarityRoll, itemRoll = 0..1. Returns { item, category, rarity } (pure, so it's testable).
function GearCatalog.rollCrate(crate, rarityRoll: number, itemRoll: number)
	local target = math.clamp(rarityRoll, 0, 0.999999) * 100
	local running = 0
	local rarityId = nil
	for _, rarity in ipairs(GearCatalog.Rarities) do
		local chance = crate.odds[rarity.id] or 0
		if chance > 0 then
			running += chance
			rarityId = rarity.id
			if target < running then
				break
			end
		end
	end
	local pool = GearCatalog.itemsOfRarity(rarityId)
	local pick = pool[math.clamp(math.floor(itemRoll * #pool) + 1, 1, #pool)]
	return { item = pick.item, category = pick.category, rarity = rarityId }
end

-- The whole purchase, pure: checks the crate, rolls, and returns (ok, result | message, newData).
-- Duplicates refund DUPLICATE_REFUND of the price instead of granting the item.
function GearCatalog.openCrate(data, crateId: string, rarityRoll: number, itemRoll: number)
	local crate = GearCatalog.getCrate(crateId)
	if not crate then
		return false, "That crate doesn't exist.", data
	end
	if data.level < crate.unlockLevel then
		return false, string.format("Reach Level %d to open the %s.", crate.unlockLevel, crate.name), data
	end
	if data.notes < crate.price then
		return false, string.format("You need %d more Notes.", crate.price - data.notes), data
	end
	local roll = GearCatalog.rollCrate(crate, rarityRoll, itemRoll)
	local owned = data[roll.category.owned] or {}
	local isDuplicate = owned[roll.item.id] == true
	local refund = isDuplicate and math.floor(crate.price * GearCatalog.DUPLICATE_REFUND) or 0
	local newData = table.clone(data)
	newData.notes = data.notes - crate.price + refund
	newData.cratesOpened = (data.cratesOpened or 0) + 1
	if not isDuplicate then
		local newOwned = table.clone(owned)
		newOwned[roll.item.id] = true
		newData[roll.category.owned] = newOwned
	end
	return true, {
		crateId = crate.id,
		categoryId = roll.category.id,
		itemId = roll.item.id,
		rarity = roll.rarity,
		isDuplicate = isDuplicate,
		refund = refund,
	}, newData
end

return GearCatalog
