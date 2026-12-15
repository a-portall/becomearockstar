-- Location: ServerScriptService > DataManager (ModuleScript)
-- Loads and saves each player's progress with DataStoreService.

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local STORE_NAME = "BecomeARockstar_PlayerData_v1"
local MAX_ATTEMPTS = 3
local RETRY_DELAY_SECONDS = 2

local DataManager = {}

local profiles = {} -- [Player] = { data = table, canSave = boolean }

local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataManager] DataStore unavailable: " .. tostring(result))
	end
end

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in pairs(value) do
		copy[key] = deepCopy(child)
	end
	return copy
end

-- Returns a new table: saved data with any missing fields filled from the template.
local function reconcile(saved, template)
	local result = deepCopy(saved)
	for key, defaultValue in pairs(template) do
		if result[key] == nil then
			result[key] = deepCopy(defaultValue)
		elseif type(defaultValue) == "table" and type(result[key]) == "table" then
			result[key] = reconcile(result[key], defaultValue)
		end
	end
	return result
end

local function withRetries(label: string, operation)
	local lastError = nil
	for attempt = 1, MAX_ATTEMPTS do
		local ok, result = pcall(operation)
		if ok then
			return true, result
		end
		lastError = result
		warn(string.format("[DataManager] %s failed (attempt %d/%d): %s", label, attempt, MAX_ATTEMPTS, tostring(result)))
		if attempt < MAX_ATTEMPTS then
			task.wait(RETRY_DELAY_SECONDS)
		end
	end
	return false, lastError
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function useTemporaryProfile(player: Player)
	warn("[DataManager] Using temporary data for " .. player.Name .. " (progress will NOT save). "
		.. "Publish the game and turn on Game Settings > Security > Enable Studio Access to API Services.")
	profiles[player] = { data = deepCopy(GameConfig.DEFAULT_DATA), canSave = false }
	return deepCopy(profiles[player].data)
end

-- Returns a copy of the player's data, or nil if it couldn't be loaded.
function DataManager.load(player: Player)
	if not store then
		return RunService:IsStudio() and useTemporaryProfile(player) or nil
	end

	local ok, saved = withRetries("Load " .. player.Name, function()
		return store:GetAsync(keyFor(player))
	end)
	if not ok then
		return RunService:IsStudio() and useTemporaryProfile(player) or nil
	end

	local data = GameConfig.migrate(reconcile(type(saved) == "table" and saved or {}, GameConfig.DEFAULT_DATA))
	profiles[player] = { data = data, canSave = true }
	return deepCopy(data)
end

function DataManager.get(player: Player)
	local profile = profiles[player]
	return profile and deepCopy(profile.data) or nil
end

-- transform receives a copy of the data and must return the new data table.
function DataManager.update(player: Player, transform)
	local profile = profiles[player]
	if not profile then
		return nil
	end
	local nextData = transform(deepCopy(profile.data))
	if type(nextData) ~= "table" then
		error("[DataManager] update transform must return a table")
	end
	profiles[player] = { data = nextData, canSave = profile.canSave }
	return deepCopy(nextData)
end

local savesInFlight = 0

local function saveProfile(player: Player, profile): boolean
	if not profile or not profile.canSave or not store then
		return false
	end
	local snapshot = deepCopy(profile.data)
	savesInFlight += 1
	local ok = withRetries("Save " .. player.Name, function()
		store:UpdateAsync(keyFor(player), function()
			return snapshot
		end)
	end)
	savesInFlight -= 1
	return ok
end

function DataManager.save(player: Player): boolean
	return saveProfile(player, profiles[player])
end

-- Drops the profile before saving so a shutdown save can't write the same key twice.
function DataManager.release(player: Player): boolean
	local profile = profiles[player]
	profiles[player] = nil
	return saveProfile(player, profile)
end

function DataManager.getSavesInFlight(): number
	return savesInFlight
end

function DataManager.getLoadedPlayers()
	local players = {}
	for player in pairs(profiles) do
		table.insert(players, player)
	end
	return players
end

return DataManager
