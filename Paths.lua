local addon = AzerothQuest
if not addon then return end

-- Recorded paths for places a straight arrow cannot reach: the way down to Faldir's Cove winds a long way along
-- Arathi's coast. /aq path start <name> records where the player walks, a point every RECORD_STEP map units,
-- until /aq path stop. When the arrow's target lies at one end of a path and the player is near the path, the
-- arrow follows it point by point instead of pointing straight through the cliffs. Paths are kept account wide
-- (AzerothQuestDB.global.recordedPaths); those shipped with the addon (QuestSpotsData.lua, SHIPPED_PATHS) too.
local Paths = {}
addon.Paths = Paths

local RECORD_STEP = 0.8   -- map units between recorded points
local END_NEAR = 18       -- a target this close to a path's end (and nearer it than the other end) is reached along it
local AT_TARGET = 4       -- this close to the target the arrow points at it
local ON_PATH = 8         -- the player this close to a point of the path follows it
local LOOK_AHEAD = 2      -- points ahead of the nearest one the arrow aims at
local MIN_POINTS = 3

local recording, recordElapsed = nil, 0

local function storedPaths()
	local global = addon.db and addon.db.global
	if not global then
		return nil
	end
	global.recordedPaths = global.recordedPaths or {}
	return global.recordedPaths
end

-- The key of the path called `name` in `paths`, whatever its case: slash commands arrive in lower case, so
-- "/aq path delete slag pit" finds "Slag Pit". An exact match first.
local function findName(paths, name)
	if not (paths and name and name ~= "") then
		return nil
	end
	if paths[name] then
		return name
	end
	local wanted = name:lower()
	for key in pairs(paths) do
		if key:lower() == wanted then
			return key
		end
	end
	return nil
end

local function distance(a, b)
	return math.sqrt(((a.x - b.x) * 1.5) ^ 2 + (a.y - b.y) ^ 2)
end

local function here()
	local continent, zone, x, y = addon.Waypoints.getPlayerZonePosition()
	local zoneName = GetRealZoneText and GetRealZoneText()
	if not (continent and x and zoneName) or addon.Waypoints.findZoneIndex(continent, zoneName) ~= zone then
		return nil
	end
	return {continent = continent, mapZone = zoneName, x = math.floor(x * 100 + 0.5) / 100,
		y = math.floor(y * 100 + 0.5) / 100}
end

function Paths.start(name)
	name = (name or ""):match("^%s*(.-)%s*$")
	if name == "" then
		addon:Print("Usage: /aq path start <name>, then walk the way and /aq path stop.")
		return
	end
	-- Slash commands arrive in lower case: "faldir's cove" is saved as "Faldir's Cove".
	-- A name already in use, in any case, is recorded again under that name instead of beside it.
	local existing = findName(storedPaths(), name) or findName(addon.SHIPPED_PATHS, name)
	if existing then
		name = existing
	elseif name == name:lower() then
		name = name:gsub("(%a)([%w']*)", function(first, rest) return first:upper() .. rest end)
	end
	recording, recordElapsed = {name = name, points = {}}, 0
	local spot = here()
	if spot then
		recording.points[1] = spot
	end
	addon:Print(("Recording the path %q: walk the way, then /aq path stop."):format(name))
end

function Paths.stop()
	if not recording then
		addon:Print("No path is being recorded.")
		return
	end
	local spot = here()
	local last = recording.points[#recording.points]
	if spot and (not last or last.mapZone ~= spot.mapZone or distance(last, spot) > 0.1) then
		recording.points[#recording.points + 1] = spot
	end
	local paths = storedPaths()
	if #recording.points < MIN_POINTS or not paths then
		addon:Print(("The path %q has too few points (%d): walk further before stopping."):format(recording.name,
			#recording.points))
		recording = nil
		return
	end
	paths[recording.name] = recording.points
	addon:Print(("Saved the path %q: %d points. The arrow follows it to targets at its ends."):format(recording.name,
		#recording.points))
	recording = nil
	addon:AutoWaypoint()
end

function Paths.isRecording()
	return recording ~= nil
end

-- From the OnUpdate in Core.lua: a point each RECORD_STEP map units walked.
function Paths.update(elapsed)
	if not recording then
		return
	end
	recordElapsed = recordElapsed + elapsed
	if recordElapsed < 0.5 then
		return
	end
	recordElapsed = 0
	local spot = here()
	local last = recording.points[#recording.points]
	if spot and (not last or last.mapZone ~= spot.mapZone or distance(last, spot) >= RECORD_STEP) then
		recording.points[#recording.points + 1] = spot
	end
end

function Paths.list()
	local names = {}
	for name, points in pairs(storedPaths() or {}) do
		names[#names + 1] = ("%s (%d points)"):format(name, #points)
	end
	for name, points in pairs(addon.SHIPPED_PATHS or {}) do
		if not findName(storedPaths(), name) then
			names[#names + 1] = ("%s (%d points, shipped)"):format(name, #points)
		end
	end
	table.sort(names)
	addon:Print(#names > 0 and ("Paths: " .. table.concat(names, ", ")) or "No paths recorded yet.")
end

function Paths.delete(name)
	name = (name or ""):match("^%s*(.-)%s*$")
	local paths = storedPaths()
	local found = findName(paths, name)
	if found then
		paths[found] = nil
		addon:Print(("Deleted the path %q."):format(found))
	elseif findName(addon.SHIPPED_PATHS, name) then
		addon:Print(("The path %q comes with the addon and cannot be deleted."):format(findName(addon.SHIPPED_PATHS, name)))
	else
		addon:Print(("No recorded path %q."):format(name))
	end
end

-- The waypoint along a path to `target`, or nil: the target within END_NEAR of one end of a path in its zone, the
-- player within ON_PATH of a point of it, and not at the target already. Walked from either end.
-- The arrow's name for a path: "Path to Faldir's Cove", but a name that says where it goes itself ("To Badlands")
-- is not doubled into "Path to To Badlands"; walked within one of its zones it may lead the other way, so it is
-- only "Path".
local function pathLabel(name)
	if name:lower():find("^to ") then
		return "Path"
	end
	return "Path to " .. name
end

-- A path from one zone into another (To Badlands, through the pass between Searing Gorge and the Badlands): with
-- the player in one of its zones and the target in the zone at one of its ends, the arrow follows it towards that
-- end, wherever in that zone the target is. Away from the path, to the first point of it in the player's zone. The
-- arrow names the zone it leads to ("Path to Searing Gorge" when walked back), not the recorded name.
local function steerAcrossZones(name, points, player, target)
	local count = #points
	local first, last = points[1], points[count]
	if count < MIN_POINTS or first.mapZone == last.mapZone or player.mapZone == target.mapZone then
		return nil
	end
	local forward
	if last.mapZone == target.mapZone then
		forward = true
	elseif first.mapZone == target.mapZone then
		forward = false
	else
		return nil
	end
	local nearest, nearestDistance, entry
	for step = 1, count do
		local index = forward and step or (count - step + 1)
		local point = points[index]
		if point.mapZone == player.mapZone then
			entry = entry or index
			local away = distance(point, player)
			if not nearestDistance or away < nearestDistance then
				nearest, nearestDistance = index, away
			end
		end
	end
	if not nearest then
		return nil
	end
	local function walked(index)
		return forward and index or (count - index + 1)
	end
	if nearestDistance > ON_PATH then
		local point = points[entry]
		return {continent = point.continent, mapZone = point.mapZone, x = point.x, y = point.y, text = name,
			title = ("Path to %s (start) - %s"):format(target.mapZone, target.title or target.text), questId = target.questId},
			nearestDistance
	end
	local aim = forward and math.min(count, nearest + LOOK_AHEAD) or math.max(1, nearest - LOOK_AHEAD)
	local point = points[aim]
	return {continent = point.continent, mapZone = point.mapZone, x = point.x, y = point.y, text = name,
		title = ("Path to %s (%d/%d) - %s"):format(target.mapZone, walked(aim), count, target.title or target.text),
		questId = target.questId}, nearestDistance
end

function Paths.steer(target)
	if not target or not target.mapZone then
		return nil
	end
	local player = here()
	if player and player.mapZone ~= target.mapZone then
		local best, bestDistance
		for _, source in ipairs({storedPaths() or {}, addon.SHIPPED_PATHS or {}}) do
			for name, points in pairs(source) do
				local waypoint, away = steerAcrossZones(name, points, player, target)
				if waypoint and (not bestDistance or away < bestDistance) then
					best, bestDistance = waypoint, away
				end
			end
		end
		return best
	end
	if not player or player.mapZone ~= target.mapZone or distance(player, target) <= AT_TARGET then
		return nil
	end
	local function consider(name, points)
		local count = #points
		if count < MIN_POINTS then
			return nil
		end
		local first, last = points[1], points[count]
		local forward
		-- The ships and nagas of Deep Sea Salvage lie out in Faldir's Cove, beyond the path's end at Lolo.
		local toLast = last.mapZone == target.mapZone and distance(last, target)
		local toFirst = first.mapZone == target.mapZone and distance(first, target)
		if toLast and toLast <= END_NEAR and (not toFirst or toLast < toFirst) then
			forward = true
		elseif toFirst and toFirst <= END_NEAR and (not toLast or toFirst < toLast) then
			forward = false
		else
			return nil
		end
		-- Past the end of the path, in the cove: straight at the target.
		local endPoint = forward and last or first
		if distance(player, target) <= distance(endPoint, target) then
			return nil
		end
		local nearest, nearestDistance
		for index, point in ipairs(points) do
			if point.mapZone == player.mapZone then
				local away = distance(point, player)
				if not nearestDistance or away < nearestDistance then
					nearest, nearestDistance = index, away
				end
			end
		end
		if not nearest then
			return nil
		end
		-- Away from the path: to where it begins, when that is nearer than the target (from Refuge Pointe to the
		-- top of the way down to Faldir's Cove, not straight at the cove below the cliffs).
		if nearestDistance > ON_PATH then
			local entry = forward and first or last
			local toEntry = entry.mapZone == player.mapZone and distance(entry, player)
			if not toEntry or toEntry >= distance(player, target) then
				return nil
			end
			return {continent = entry.continent, mapZone = entry.mapZone, x = entry.x, y = entry.y, text = name,
				title = ("%s (start) - %s"):format(pathLabel(name), target.title or target.text), questId = target.questId},
				toEntry
		end
		local aim = forward and math.min(count, nearest + LOOK_AHEAD) or math.max(1, nearest - LOOK_AHEAD)
		local point = points[aim]
		local step = forward and aim or (count - aim + 1)
		return {continent = point.continent, mapZone = point.mapZone, x = point.x, y = point.y,
			text = name, title = ("%s (%d/%d) - %s"):format(pathLabel(name), step, count, target.title or target.text),
			questId = target.questId}, nearestDistance
	end
	local best, bestDistance
	for _, source in ipairs({storedPaths() or {}, addon.SHIPPED_PATHS or {}}) do
		for name, points in pairs(source) do
			local waypoint, away = consider(name, points)
			if waypoint and (not bestDistance or away < bestDistance) then
				best, bestDistance = waypoint, away
			end
		end
	end
	return best
end
