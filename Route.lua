local addon = AzerothQuest
if not addon then return end

-- The planned route. The arrow went to whatever was nearest, one target at a time: it handed in one quest and walked
-- back out for the next, or ran past a quest giver to come back for it later. The route takes everything the arrow
-- weighs (Waypoints.collectActionableWaypoints), expands each quest into what is left of it (pick up, objective, hand
-- in) and orders those stops for the shortest walk, each quest's stops in their own order. The arrow goes to the
-- first stop, and the tracker lists the quests in the route's order.
-- The route is planned again only when a quest changes (taken, objective done, handed in), not as the player moves:
-- the arrow no longer flips between two targets at about the same distance.
local Route = {}
addon.Route = Route

local FAR = 1000000          -- a stop on another continent, or with no distance known: last
local MAX_STOPS = 40         -- more stops than this: the nearest ones are planned, the rest follow
local IMPROVE_PASSES = 30
local REPLAN_AWAY = 300    -- yards walked away from the route's first stop before it is planned again

local plannedSignature, plannedOrder, plannedFirst
local lastStops

local function waypointsDistance(first, second)
	if not first or not second then
		return FAR
	end
	if first == second or (first.mapZone == second.mapZone and first.x == second.x and first.y == second.y) then
		return 0
	end
	if first.continent ~= second.continent then
		return FAR
	end
	local Waypoints = addon.Waypoints
	local zone = Waypoints.findZoneIndex(first.continent, first.mapZone)
	local distance = zone and Waypoints.getWaypointDistance(first.continent, zone, first.x, first.y, second)
	return distance or FAR / 2
end

-- Travel between two places as yards run: walking, or flying between known flight paths (the flight's time as yards
-- run), or a boat or zeppelin to another continent (Crossings.lua). Between stops the route used the straight line on
-- the map: a hand-in two zones away weighed like a walk, and one across the sea like nothing at all.
local RUN_SPEED, FLIGHT_SPEED = 7, 32
local SAIL_YARDS = 180 * RUN_SPEED   -- waiting for the boat and the crossing, about three minutes
local FLY_FROM = 600                 -- a walk shorter than this is never flown
local nearestMasterCache = setmetatable({}, {__mode = "k"})

local function playerFaction()
	local race = UnitRace and select(2, UnitRace("player"))
	return race and addon.RACE_FACTIONS and addon.RACE_FACTIONS[race]
end

local function isFlightPathKnown(entry)
	local known = addon.state.db and addon.state.db.knownFlightPaths
	return known and (known[entry.node] or known[entry.node:match("^([^,]+)") or entry.node]) and true or false
end

-- The known flight path nearest a place on its continent, and the walk to it.
local function nearestMaster(waypoint)
	local cached = nearestMasterCache[waypoint]
	if cached ~= nil then
		return cached.master, cached.distance
	end
	local faction = playerFaction()
	local best, bestDistance
	for _, entry in ipairs(addon.FLIGHT_MASTERS or {}) do
		if entry.continent == waypoint.continent and (entry.faction == "both" or entry.faction == faction)
			and isFlightPathKnown(entry) then
			local distance = waypointsDistance(waypoint, entry)
			if distance < FAR / 2 and (not bestDistance or distance < bestDistance) then
				best, bestDistance = entry, distance
			end
		end
	end
	nearestMasterCache[waypoint] = {master = best or false, distance = bestDistance}
	return best, bestDistance
end

local function flightYards(departure, landing)
	local measured = addon.db and addon.db.global and addon.db.global.flightTimes
	local seconds = measured and measured[departure.node .. " > " .. landing.node]
		or addon.FLIGHT_TIMES and addon.FLIGHT_TIMES[departure.node] and addon.FLIGHT_TIMES[departure.node][landing.node]
	if seconds then
		return seconds * RUN_SPEED
	end
	return waypointsDistance(departure, landing) * RUN_SPEED / FLIGHT_SPEED
end

-- On one continent: the walk, or the walk to the flight path nearest the start, the flight, and the walk from the
-- one nearest the end, whichever is shorter.
local function sameContinentCost(first, second)
	local walk = waypointsDistance(first, second)
	if walk <= FLY_FROM then
		return walk
	end
	local departure, toDeparture = nearestMaster(first)
	local landing, fromLanding = nearestMaster(second)
	if departure and landing and departure ~= landing then
		return math.min(walk, toDeparture + flightYards(departure, landing) + fromLanding)
	end
	return walk
end

function Route.travelCost(first, second)
	if not first or not second then
		return FAR
	end
	if first.continent == second.continent then
		return sameContinentCost(first, second)
	end
	local faction = playerFaction()
	local best = FAR
	for _, crossing in ipairs(addon.CROSSINGS or {}) do
		if crossing.faction == "Neutral" or crossing.faction == faction then
			for side = 1, 2 do
				local here, there = crossing.ends[side], crossing.ends[3 - side]
				if here.continent == first.continent and there.continent == second.continent then
					best = math.min(best, sameContinentCost(first, here) + SAIL_YARDS + sameContinentCost(there, second))
				end
			end
		end
	end
	return best
end

local function objectivePoint(task)
	if task.objectiveWaypoints and task.objectiveWaypoints[1] then
		return task.objectiveWaypoints[1].waypoint
	end
	return task.objectiveWaypoint
end

-- The stops left of one quest, in their order: what it waits for first, then the rest of it.
local function stopsOf(entry)
	local task = entry.task
	local stops = {{waypoint = entry.waypoint, kind = entry.status}}
	if not task then
		return stops
	end
	if entry.status == "pickup" then
		local objective = objectivePoint(task)
		if objective and objective ~= entry.waypoint then
			stops[#stops + 1] = {waypoint = objective, kind = "active"}
		end
		if task.turninWaypoint and task.turninWaypoint.continent == entry.waypoint.continent then
			stops[#stops + 1] = {waypoint = task.turninWaypoint, kind = "turnin"}
		end
	elseif entry.status == "active" and task.turninWaypoint and task.turninWaypoint ~= entry.waypoint
		and task.turninWaypoint.continent == entry.waypoint.continent then
		stops[#stops + 1] = {waypoint = task.turninWaypoint, kind = "turnin"}
	end
	return stops
end

-- A quest the guide wants done first (waypointPriority, a hand-in that must come first), in the zone the player is in:
-- the priority keeps a chain going where it is played. Elsewhere it waits its turn by distance: from Lakeshire the
-- route flew to Ironforge for The Absent Minded Prospector's hand-in in Menethil (a Darkshore priority) before
-- Rethban Ore for Brother Paxton in Elwynn Forest, on the way.
local function isFirstNeeded(entry, currentZone)
	return (entry.waypointPriority or (entry.status == "turnin" and entry.turninPriority))
		and (not currentZone or not entry.waypoint or entry.waypoint.mapZone == currentZone) or false
end

local function groupKey(entry, index)
	return entry.questId and ("q" .. entry.questId) or ("e" .. index)
end

-- Which quests and what state they are in: the route is planned again when this changes.
local function signatureOf(entries)
	local parts = {}
	for index, entry in ipairs(entries) do
		parts[#parts + 1] = groupKey(entry, index) .. ":" .. tostring(entry.status)
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

-- The order of the stops: the quests the guide wants first (waypointPriority, a hand-in that must come first), then
-- the nearest stop whose quest's earlier stops are done, then moving single stops to a better place while that
-- shortens the walk and keeps each quest's stops in order.
local function buildNodes(entries)
	local nodes = {}
	local currentZone = addon.Steps and addon.Steps.getCurrentZoneName and addon.Steps.getCurrentZoneName()
	for index, entry in ipairs(entries) do
		for sequence, stop in ipairs(stopsOf(entry)) do
			nodes[#nodes + 1] = {waypoint = stop.waypoint, kind = stop.kind, group = groupKey(entry, index),
				sequence = sequence, entry = entry, first = isFirstNeeded(entry, currentZone) and sequence == 1}
		end
	end
	return nodes
end

local function plan(entries, fromPlayer)
	local nodes = buildNodes(entries)
	local count = #nodes
	local start = {}
	for index, node in ipairs(nodes) do
		start[index] = fromPlayer(node.waypoint) or FAR
	end
	local between = {}
	local function distance(from, to)
		local row = between[from]
		if not row then
			row = {}
			between[from] = row
		end
		local value = row[to]
		if not value then
			value = Route.travelCost(nodes[from].waypoint, nodes[to].waypoint)
			row[to] = value
		end
		return value
	end

	-- Greedy: the forced-first stops, then always the nearest stop that may come next.
	local order, placed, placedSequence = {}, {}, {}
	local function mayCome(index)
		local node = nodes[index]
		return not placed[index] and (placedSequence[node.group] or 0) == node.sequence - 1
	end
	local function take(index)
		placed[index] = true
		placedSequence[nodes[index].group] = nodes[index].sequence
		order[#order + 1] = index
	end
	local fixed = 0
	while true do
		local best, bestDistance
		for index, node in ipairs(nodes) do
			if node.first and mayCome(index) and (not bestDistance or start[index] < bestDistance) then
				best, bestDistance = index, start[index]
			end
		end
		if not best then
			break
		end
		take(best)
		fixed = fixed + 1
	end
	while #order < count do
		local last = order[#order]
		local best, bestDistance
		for index = 1, count do
			if mayCome(index) then
				local value = last and distance(last, index) or start[index]
				if not bestDistance or value < bestDistance then
					best, bestDistance = index, value
				end
			end
		end
		take(best)
		if #order >= MAX_STOPS then
			-- The rest in the order found, unplanned: a step with that much left is planned again later.
			for index = 1, count do
				if not placed[index] and mayCome(index) then
					take(index)
				end
			end
			for index = 1, count do
				if not placed[index] then
					take(index)
				end
			end
		end
	end

	local function cost(sequence)
		local total, previous = 0, nil
		for _, index in ipairs(sequence) do
			total = total + (previous and distance(previous, index) or start[index])
			previous = index
		end
		return total
	end
	local function keepsOrder(sequence)
		local seen = {}
		for _, index in ipairs(sequence) do
			local node = nodes[index]
			if (seen[node.group] or 0) ~= node.sequence - 1 then
				return false
			end
			seen[node.group] = node.sequence
		end
		return true
	end
	if count <= MAX_STOPS then
		local best = cost(order)
		for _ = 1, IMPROVE_PASSES do
			local improved = false
			for from = fixed + 1, count do
				for to = fixed + 1, count do
					if to ~= from then
						local candidate = {}
						for _, index in ipairs(order) do
							candidate[#candidate + 1] = index
						end
						local moved = table.remove(candidate, from)
						table.insert(candidate, to, moved)
						if keepsOrder(candidate) then
							local value = cost(candidate)
							if value < best - 1 then
								order, best, improved = candidate, value, true
							end
						end
					end
				end
			end
			if not improved then
				break
			end
		end
	end

	local stops = {}
	for _, index in ipairs(order) do
		stops[#stops + 1] = nodes[index]
	end
	return stops
end

-- The planned stops for these entries, from where the player stands. Nil when the player's position cannot be read.
function Route.plan(entries)
	local Waypoints = addon.Waypoints
	local continent, zone, x, y = Waypoints.getPlayerZonePosition()
	if not continent or #entries == 0 then
		return nil
	end
	-- The player as a place on the map, for the same travel costs as between stops.
	local here
	for _, name in ipairs((GetMapZones and {GetMapZones(continent)} or {})) do
		if type(name) == "string" and Waypoints.findZoneIndex(continent, name) == zone then
			here = {continent = continent, mapZone = name, x = x, y = y}
			break
		end
	end
	local function fromPlayer(waypoint)
		if here then
			return Route.travelCost(here, waypoint)
		end
		if waypoint.continent ~= continent then
			return FAR
		end
		return Waypoints.getTravelDistance(continent, zone, x, y, waypoint)
	end
	local signature = signatureOf(entries)
	-- Walked well away from the route's first stop (to do something else first): planned again from here.
	local strayed = false
	if signature == plannedSignature and plannedOrder and plannedFirst then
		local now = fromPlayer(plannedFirst.waypoint)
		strayed = now and plannedFirst.distance and now > plannedFirst.distance + REPLAN_AWAY
	end
	if signature == plannedSignature and plannedOrder and not strayed then
		-- The same quests in the same state: the route stays, with today's waypoints for each stop.
		local byKey = {}
		for _, node in ipairs(buildNodes(entries)) do
			byKey[node.group .. "#" .. node.sequence] = node
		end
		local stops = {}
		for _, key in ipairs(plannedOrder) do
			if byKey[key] then
				stops[#stops + 1] = byKey[key]
				byKey[key] = nil
			end
		end
		for _, node in pairs(byKey) do
			stops[#stops + 1] = node
		end
		lastStops = stops
		return stops
	end
	local stops = plan(entries, fromPlayer)
	plannedSignature, plannedOrder = signature, {}
	for _, node in ipairs(stops) do
		plannedOrder[#plannedOrder + 1] = node.group .. "#" .. node.sequence
	end
	plannedFirst = stops[1] and {waypoint = stops[1].waypoint, distance = fromPlayer(stops[1].waypoint)} or nil
	lastStops = stops
	return stops
end

-- The waypoint of the route's first stop (an entry's own waypoint: the first stop of a quest is where it stands now).
function Route.pick(entries)
	local stops = Route.plan(entries)
	local first = stops and stops[1]
	return first and first.entry.waypoint or nil
end

-- The order of the quests on the route: questId = position, for the tracker.
function Route.questOrder(entries)
	local stops = Route.plan(entries)
	local order, position = {}, 0
	for _, node in ipairs(stops or {}) do
		local questId = node.entry.questId
		if questId and not order[questId] then
			position = position + 1
			order[questId] = position
		end
	end
	return order
end

-- Forget the planned route (a new step, another guide).
function Route.reset()
	plannedSignature, plannedOrder, plannedFirst = nil, nil, nil
	lastStops = nil
end

-- The order of the quests on the route planned last (questId = position), without planning again: the tracker
-- numbers its quests by it.
function Route.lastQuestOrder()
	local order, position = {}, 0
	for _, key in ipairs(plannedOrder or {}) do
		local questId = tonumber(key:match("^q(%d+)#"))
		if questId and not order[questId] then
			position = position + 1
			order[questId] = position
		end
	end
	return order
end

-- The stops of the route planned last, for the arrow's text and the maps (RouteMap.lua).
function Route.getLastStops()
	return lastStops
end
