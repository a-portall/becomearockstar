-- Location: ServerScriptService > Leaderboard (ModuleScript)
-- Weekly boards (reset Monday 00:00 UTC): XP EARNED and TOP SCORE, each in an OrderedDataStore
-- keyed by week. Refreshed every minute, drawn on the lobby screen, sent to clients, and the
-- XP top 3 stand on the podium. An all-time level store is kept for podium level tags.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local Leaderboard = {}

local LEVEL_STORE = "TopDrummers_v1" -- value = level * LEVEL_WEIGHT + xp
local LEVEL_WEIGHT = 1000000
local TOP_COUNT = 10
local REFRESH_SECONDS = 60
local ROW_COLORS = { Color3.fromRGB(255, 190, 0), Color3.fromRGB(190, 200, 225), Color3.fromRGB(220, 130, 60) }
local ROW_DEFAULT = Color3.fromRGB(40, 130, 255)
local INK = Color3.fromRGB(28, 18, 56)
local BOARDS = {
	{ id = "xp", prefix = "WeeklyXP_", title = "⭐ XP THIS WEEK", suffix = " XP" },
	{ id = "score", prefix = "WeeklyScore_", title = "🔥 TOP SCORE", suffix = "" },
}

local stores = {}
local entries = { xp = {}, score = {} } -- { { rank, userId, name, value, level? } }
local nameCache = {}

local function getStore(name: string, ordered: boolean)
	if stores[name] then
		return stores[name]
	end
	local ok, result = pcall(function()
		return ordered and DataStoreService:GetOrderedDataStore(name) or DataStoreService:GetDataStore(name)
	end)
	if not ok then
		warn("[Leaderboard] Couldn't open " .. name .. ": " .. tostring(result))
		return nil
	end
	stores[name] = result
	return result
end

local function weeklyStore(board)
	return getStore(board.prefix .. GameConfig.weekKey(os.time()), true)
end

local function nameFor(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	local resolved = ok and name or ("Drummer " .. userId)
	nameCache[userId] = resolved
	return resolved
end

local function formatNumber(value: number): string
	local text = tostring(math.floor(value))
	while true do
		local formatted, count = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		text = formatted
		if count == 0 then
			return text
		end
	end
end

-- All-time level (used for podium tags). Call whenever data changes.
function Leaderboard.submit(player: Player, data)
	local store = getStore(LEVEL_STORE, true)
	if not store or not data then
		return
	end
	local value = data.level * LEVEL_WEIGHT + math.clamp(data.xp, 0, LEVEL_WEIGHT - 1)
	task.spawn(function()
		local ok, err = pcall(store.SetAsync, store, tostring(player.UserId), value)
		if not ok then
			warn("[Leaderboard] Couldn't save level for " .. player.Name .. ": " .. tostring(err))
		end
	end)
end

-- After each song: add the XP earned this week, keep the best score this week.
function Leaderboard.recordSong(player: Player, xpEarned: number, score: number)
	local key = tostring(player.UserId)
	task.spawn(function()
		local xpStore = weeklyStore(BOARDS[1])
		if xpStore and xpEarned > 0 then
			local ok, err = pcall(xpStore.IncrementAsync, xpStore, key, math.floor(xpEarned))
			if not ok then
				warn("[Leaderboard] Weekly XP save failed for " .. player.Name .. ": " .. tostring(err))
			end
		end
		local scoreStore = weeklyStore(BOARDS[2])
		if scoreStore and score > 0 then
			local ok, err = pcall(scoreStore.UpdateAsync, scoreStore, key, function(old)
				return math.max(old or 0, math.floor(score))
			end)
			if not ok then
				warn("[Leaderboard] Weekly score save failed for " .. player.Name .. ": " .. tostring(err))
			end
		end
	end)
end

local function readBoard(board)
	local store = weeklyStore(board)
	if not store then
		return nil
	end
	local ok, pages = pcall(store.GetSortedAsync, store, false, TOP_COUNT)
	if not ok then
		warn("[Leaderboard] Couldn't read " .. board.id .. ": " .. tostring(pages))
		return nil
	end
	local fresh = {}
	for rank, item in ipairs(pages:GetCurrentPage()) do
		local userId = tonumber(item.key)
		if userId then
			table.insert(fresh, { rank = rank, userId = userId, name = nameFor(userId), value = item.value })
		end
	end
	return fresh
end

local function attachLevels(list)
	local store = getStore(LEVEL_STORE, true)
	for index = 1, math.min(3, #list) do
		local entry = list[index]
		local ok, value = pcall(function()
			return store and store:GetAsync(tostring(entry.userId))
		end)
		entry.level = ok and type(value) == "number" and math.floor(value / LEVEL_WEIGHT) or 1
	end
end

function Leaderboard.refresh()
	for _, board in ipairs(BOARDS) do
		local fresh = readBoard(board)
		if fresh then
			entries[board.id] = fresh
		end
	end
	attachLevels(entries.xp)
end

-- Seconds until the Monday 00:00 UTC reset.
local function secondsToReset(): number
	local week = 7 * 86400
	local mondayEpoch = 4 * 86400
	return week - ((os.time() - mondayEpoch) % week)
end

function Leaderboard.getEntries()
	return { xp = table.clone(entries.xp), score = table.clone(entries.score), resetsIn = secondsToReset() }
end

local function rowText(parent: Instance, text: string, x: number, width: number, align)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextXAlignment = align
	label.Text = text
	label.Position = UDim2.fromScale(x, 0.1)
	label.Size = UDim2.fromScale(width, 0.8)
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 3
	stroke.Parent = label
	label.Parent = parent
end

local function holder(parent: Instance, x: number, y: number, width: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.fromScale(width, height)
	frame.Parent = parent
	return frame
end

local function renderColumn(screen: Frame, board, x: number)
	rowText(holder(screen, x, 0.12, 0.46, 0.1), board.title, 0, 1, Enum.TextXAlignment.Center)
	local list = entries[board.id]
	if #list == 0 then
		rowText(holder(screen, x, 0.4, 0.46, 0.08), "Play a song to get on the board!", 0, 1, Enum.TextXAlignment.Center)
		return
	end
	local rowHeight = 0.075
	for index, entry in ipairs(list) do
		local row = holder(screen, x, 0.23 + (index - 1) * rowHeight, 0.46, rowHeight - 0.01)
		row.BackgroundTransparency = 0
		row.BackgroundColor3 = ROW_COLORS[index] or ROW_DEFAULT
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.3, 0)
		corner.Parent = row
		rowText(row, "#" .. entry.rank, 0.03, 0.14, Enum.TextXAlignment.Left)
		rowText(row, entry.name, 0.18, 0.5, Enum.TextXAlignment.Left)
		rowText(row, formatNumber(entry.value) .. board.suffix, 0.66, 0.31, Enum.TextXAlignment.Right)
	end
end

-- Draws both weekly boards side by side onto the lobby screen (a Frame inside a SurfaceGui).
function Leaderboard.render(screen: Frame)
	for _, child in ipairs(screen:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local days = math.floor(secondsToReset() / 86400)
	local hours = math.floor(secondsToReset() % 86400 / 3600)
	rowText(holder(screen, 0.05, 0.01, 0.9, 0.1), string.format("🏆 WEEKLY TOP DRUMMERS • resets in %dd %dh", days, hours), 0, 1, Enum.TextXAlignment.Center)
	renderColumn(screen, BOARDS[1], 0.03)
	renderColumn(screen, BOARDS[2], 0.51)
end

-- Keeps the board fresh forever. onTop3(list) gets this week's XP top 3 (for the podium).
function Leaderboard.start(screen: Frame?, onTop3)
	task.spawn(function()
		while true do
			Leaderboard.refresh()
			if screen then
				Leaderboard.render(screen)
			end
			if onTop3 then
				local ok, err = pcall(onTop3, { table.unpack(entries.xp, 1, math.min(3, #entries.xp)) })
				if not ok then
					warn("[Leaderboard] Podium update failed: " .. tostring(err))
				end
			end
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return Leaderboard
