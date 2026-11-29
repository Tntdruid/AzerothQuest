local addon = AzerothQuest
if not addon then return end

local state = addon.state
local LearnedSpots = {}
addon.LearnedSpots = LearnedSpots

-- Waypoints that learn: when an objective counts up ("Murloc Eye: 1/3"), where the player stood is kept,
-- account wide, so every character profits from what one found. Once MIN_SPOTS of them lie in the zone of
-- the guide's objective waypoint, the arrow goes to where most were found instead: a guide spot from the
-- server's spawns can still be at a few outlying mobs (Westfall Stew, The People's Militia). Other zones'
-- spots are ignored, so a stray kill elsewhere cannot send the player away. /aq learn turns it off.
local MIN_SPOTS = 3
local MAX_SPOTS = 30
local CLUSTER_RADIUS = 5

local previous -- [questId] = {[objective name] = count}; nil until the first scan sets the baseline
local recent = {} -- [questId] = {time, waypoint}: where an objective last counted up, this session
local visited = {} -- [questId] = {waypoint, ...}: everywhere an objective counted up, this session

local function readObjectives()
	local result = {}
	local entries = GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
	for index = 1, entries do
		local title, _, _, _, isHeader, _, _, _, questId = GetQuestLogTitle(index)
		if title and not isHeader and questId then
			local counts = {}
			for objective = 1, (GetNumQuestLeaderBoards and GetNumQuestLeaderBoards(index) or 0) do
				local text, kind = GetQuestLogLeaderBoard(objective, index)
				local name, current = (text or ""):match("^(.-):%s*(%d+)%s*/%s*%d+")
				if name and (kind == "monster" or kind == "item" or kind == "object") then
					counts[name] = tonumber(current)
				end
			end
			result[questId] = counts
		end
	end
	return result
end

local function spotsTable()
	local global = addon.db and addon.db.global
	if not global then
		return nil
	end
	global.learnedSpots = global.learnedSpots or {}
	return global.learnedSpots
end

-- Where the player stands, as a waypoint zone and map position; nil when it cannot be read reliably.
local function currentSpot()
	local continent, zone, x, y = addon.Waypoints.getPlayerZonePosition()
	local zoneName = GetRealZoneText and GetRealZoneText()
	if not (continent and x and zoneName) or addon.Waypoints.findZoneIndex(continent, zoneName) ~= zone then
		return nil
	end
	return {continent, zoneName, math.floor(x * 100 + 0.5) / 100, math.floor(y * 100 + 0.5) / 100}
end

-- On every quest log update: each objective that counted up since the last scan is remembered where the
-- player stands. The first scan after login only sets the counts.
function LearnedSpots.recordProgress()
	local now = readObjectives()
	local spots = spotsTable()
	if previous then
		local spot
		for questId, counts in pairs(now) do
			for name, count in pairs(counts) do
				local before = previous[questId] and previous[questId][name]
				if before and count > before then
					spot = spot or currentSpot() or false
					if spot then
						local place = {continent = spot[1], mapZone = spot[2], x = spot[3], y = spot[4]}
						recent[questId] = {time = GetTime and GetTime() or 0, waypoint = place}
						visited[questId] = visited[questId] or {}
						table.insert(visited[questId], place)
					end
					if spot and spots then
						spots[questId] = spots[questId] or {}
						local list = spots[questId][name] or {}
						spots[questId][name] = list
						list[#list + 1] = spot
						while #list > MAX_SPOTS do
							table.remove(list, 1)
						end
					end
				end
			end
		end
	end
	previous = now
end

-- The waypoint where most of an objective's spots in `zone` lie, or nil with fewer than MIN_SPOTS there.
local cache = {}
-- The account's own spots, then those shipped with the addon (QuestSpotsData.lua, from players' SavedVariables
-- by tools/guides/import_learned_spots.py): every character starts with where objectives were found before.
local function learnedWaypoint(questId, name, zone)
	local spots = spotsTable()
	local own = spots and spots[questId] and spots[questId][name]
	local shipped = addon.SHIPPED_SPOTS and addon.SHIPPED_SPOTS[questId] and addon.SHIPPED_SPOTS[questId][name]
	if not own and not shipped then
		return nil
	end
	local inZone, ownCount = {}, 0
	for _, spot in ipairs(own or {}) do
		if spot[2] == zone then
			inZone[#inZone + 1] = spot
			ownCount = ownCount + 1
		end
	end
	for _, spot in ipairs(shipped or {}) do
		if spot[2] == zone then
			inZone[#inZone + 1] = spot
		end
	end
	if #inZone < MIN_SPOTS then
		return nil
	end
	-- One table per objective while its spots do not change, so the arrow and tracker see the same waypoint.
	local key = questId .. "\0" .. name .. "\0" .. zone
	local cached = cache[key]
	if cached and cached.count == #inZone and cached.own == ownCount then
		return cached.waypoint
	end
	local best, bestGroup
	for _, spot in ipairs(inZone) do
		local group = {}
		for _, other in ipairs(inZone) do
			if math.abs(spot[3] - other[3]) <= CLUSTER_RADIUS and math.abs(spot[4] - other[4]) <= CLUSTER_RADIUS then
				group[#group + 1] = other
			end
		end
		if not bestGroup or #group > #bestGroup then
			best, bestGroup = spot, group
		end
	end
	local x, y = 0, 0
	for _, spot in ipairs(bestGroup) do
		x, y = x + spot[3], y + spot[4]
	end
	local waypoint = {continent = best[1], mapZone = zone,
		text = name .. (ownCount > 0 and " (where you found them)" or " (where players found them)"),
		x = math.floor(x / #bestGroup * 100 + 0.5) / 100, y = math.floor(y / #bestGroup * 100 + 0.5) / 100,
		learned = true}
	cache[key] = {count = #inZone, own = ownCount, waypoint = waypoint}
	return waypoint
end

-- For the arrow: the learned waypoint for the first unfinished objective named in `objectives` that
-- `matches` (nil matches any), in the zone of the guide's `waypoint`; nil to keep the guide's.
function LearnedSpots.waypointFor(questId, objectives, waypoint, matches)
	if not (questId and waypoint and waypoint.mapZone) or (state.db and state.db.learnedWaypoints == false) then
		return nil
	end
	for _, objective in ipairs(objectives or {}) do
		local name, current, maximum = objective:match("^(.-):%s*(%d+)%s*/%s*(%d+)")
		if name and tonumber(current) < tonumber(maximum) and (not matches or objective:find(matches, 1, true)) then
			local learned = learnedWaypoint(questId, name, waypoint.mapZone)
			if learned then
				return learned
			end
		end
	end
	return nil
end

-- For tests.
-- Where an objective of the quest last counted up, if within `seconds`: the player is at its mobs, wherever the
-- guide's single spot for them lies (Plaguehound Runts are all over Eastern Plaguelands).
function LearnedSpots.recentProgress(questId, seconds)
	local last = recent[questId]
	if last and GetTime and GetTime() - last.time <= seconds then
		return last.waypoint
	end
end

-- The places of `spots` where none of the quest's objectives counted up this session: of the eight Scourge Structures
-- of When Smokey Sings, those still standing. All of them when every place has been visited.
local VISITED_RADIUS = 2 -- map units
function LearnedSpots.notVisited(questId, spots)
	local places = visited[questId]
	if not places then
		return spots
	end
	local left = {}
	for _, spot in ipairs(spots) do
		local seen = false
		for _, place in ipairs(places) do
			seen = seen or place.mapZone == spot.mapZone
				and math.sqrt(((place.x - spot.x) * 1.5) ^ 2 + (place.y - spot.y) ^ 2) <= VISITED_RADIUS
		end
		if not seen then
			left[#left + 1] = spot
		end
	end
	return #left > 0 and left or spots
end

-- Mob levels learned in play: the level of each hostile, normal mob the player targets nearby is kept, account
-- wide, in cells of MOB_CELL map units of the zone. FinalizeGuides lets a quest whose objective lies among mobs
-- seen well above its level wait for theirs: the server data put Augustus' Terrordale, Gor'tesh's camp and the
-- termites' Scourge camp too low.
local MOB_CELL, MOB_KEEP, MOB_LEAST = 4, 15, 5
local function mobTable()
	local global = addon.db and addon.db.global
	if not global then
		return nil
	end
	global.mobLevels = global.mobLevels or {}
	return global.mobLevels
end

function LearnedSpots.recordMob(unit)
	local levels = mobTable()
	if not levels or not UnitExists or not UnitExists(unit) or UnitIsPlayer(unit) or not UnitCanAttack("player", unit)
		or (UnitClassification and UnitClassification(unit) ~= "normal") or (UnitPlayerControlled and UnitPlayerControlled(unit))
		or not (CheckInteractDistance and CheckInteractDistance(unit, 4)) then
		return
	end
	local level = UnitLevel(unit)
	local spot = level and level > 0 and currentSpot()
	if not spot then
		return
	end
	local zone = levels[spot[2]] or {}
	levels[spot[2]] = zone
	local key = math.floor(spot[3] / MOB_CELL) .. ":" .. math.floor(spot[4] / MOB_CELL)
	local list = zone[key] or {}
	zone[key] = list
	list[#list + 1] = level
	while #list > MOB_KEEP do
		table.remove(list, 1)
	end
end

-- The median level of the mobs seen around a waypoint (its cell and the ones next to it), or nil with fewer than
-- MOB_LEAST seen there.
function LearnedSpots.mobLevelNear(waypoint)
	local levels = mobTable()
	local zone = levels and waypoint and waypoint.mapZone and levels[waypoint.mapZone]
	if not zone then
		return nil
	end
	local cx, cy = math.floor(waypoint.x / MOB_CELL), math.floor(waypoint.y / MOB_CELL)
	local seen = {}
	for dx = -1, 1 do
		for dy = -1, 1 do
			for _, level in ipairs(zone[(cx + dx) .. ":" .. (cy + dy)] or {}) do
				seen[#seen + 1] = level
			end
		end
	end
	if #seen < MOB_LEAST then
		return nil
	end
	table.sort(seen)
	return seen[math.floor(#seen / 2) + 1]
end

function LearnedSpots.reset()
	previous = nil
	cache = {}
end
