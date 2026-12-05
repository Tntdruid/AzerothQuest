local addon = AzerothQuest
if not addon then return end

-- The planned route on the maps (Route.lua): the next stops as numbered markers on the world map, with a dotted line
-- between stops in the same zone, and on the minimap. The arrow said only where to go now; the map shows what comes
-- after it.
local RouteMap = {}
addon.RouteMap = RouteMap

local MAP_STOPS = 6          -- numbered markers on the world map
local MINIMAP_STOPS = 3      -- markers on the minimap
local PIN_SIZE = 18
local DOT_SIZE = 4
local DOT_SPACING = 12       -- pixels between dots on the world map
local COLORS = {pickup = {1, 0.82, 0}, active = {0.4, 0.8, 1}, turnin = {0.4, 0.83, 0.57}}

local PATH_RETRY = 2         -- seconds before the same leg is asked for again
local MAX_LEG_PATHS = 40     -- leg paths kept; more and they are all forgotten

local mapPins, dots, minimapPins = {}, {}, {}
-- Walking paths along the roads (mod-coordinates PATHMAP), by leg: "player>stop" or "stop>stop".
local legPaths, legCount, pendingLegs, askedAt, nextLegId = {}, 0, {}, {}, 0

local function isEnabled()
	return not (addon.state.db and addon.state.db.routeMap == false)
end

local function newPin(parent, size)
	local pin = CreateFrame("Frame", nil, parent)
	pin:SetWidth(size)
	pin:SetHeight(size)
	pin.border = pin:CreateTexture(nil, "BACKGROUND")
	pin.border:SetAllPoints()
	pin.border:SetTexture("Interface\\Buttons\\WHITE8X8")
	pin.border:SetVertexColor(0, 0, 0, 0.85)
	pin.fill = pin:CreateTexture(nil, "ARTWORK")
	pin.fill:SetPoint("TOPLEFT", 2, -2)
	pin.fill:SetPoint("BOTTOMRIGHT", -2, 2)
	pin.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
	pin.label = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	pin.label:SetPoint("CENTER", 0, 0)
	pin.label:SetTextColor(0, 0, 0)
	return pin
end

local function styled(pin, number, kind)
	local color = COLORS[kind] or COLORS.active
	pin.fill:SetVertexColor(color[1], color[2], color[3], 1)
	pin.label:SetText(tostring(number))
	return pin
end

local function newDot(parent)
	local dot = parent:CreateTexture(nil, "OVERLAY")
	dot:SetTexture("Interface\\Buttons\\WHITE8X8")
	dot:SetWidth(DOT_SIZE)
	dot:SetHeight(DOT_SIZE)
	dot:SetVertexColor(1, 0.82, 0, 0.8)
	return dot
end

-- The stops to show: the first `count` of the route planned last.
local function nextStops(count)
	local stops = addon.Route and addon.Route.getLastStops() or {}
	local shown = {}
	for index = 1, math.min(count, #stops) do
		shown[index] = stops[index]
	end
	return shown
end

-- Where a place lies on the world map now shown, in pixels from its top left, or nil when it is off that map. Through
-- Astrolabe the place is put on any map that shows it: its zone, a neighbouring zone or the continent. Only the
-- stop's own zone map counted before, so a route in Redridge showed nothing on the continent's map.
local function placePosition(continent, zoneName, mapX, mapY, mapContinent, mapZone, width, height)
	local zone = addon.Waypoints.findZoneIndex(continent, zoneName)
	local Astrolabe = addon.Waypoints.getAstrolabe and addon.Waypoints.getAstrolabe()
	if zone and Astrolabe and Astrolabe.TranslateWorldMapPosition then
		local ok, x, y = pcall(Astrolabe.TranslateWorldMapPosition, Astrolabe, continent, zone,
			mapX / 100, mapY / 100, mapContinent, mapZone)
		if ok and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
			return x * width, -y * height
		end
		return nil
	end
	if continent ~= mapContinent or zone ~= mapZone then
		return nil
	end
	return mapX / 100 * width, -mapY / 100 * height
end

local function mapPosition(stop, mapContinent, mapZone, width, height)
	local waypoint = stop.waypoint
	return placePosition(waypoint.continent, waypoint.mapZone, waypoint.x, waypoint.y, mapContinent, mapZone, width,
		height)
end

-- ---- the roads between the stops ----
--
-- The dotted line went straight from stop to stop, over the mountains around Redridge. With mod-coordinates on the
-- server (PATHMAP) each leg follows the walking path the server's creatures use, and a line from the player to the
-- first stop shows the way there. Without it the legs stay straight.

local function placeKey(waypoint)
	return ("%s;%.1f;%.1f"):format(waypoint.mapZone or "?", waypoint.x or 0, waypoint.y or 0)
end

local function canAskPaths()
	local InstanceArrow = addon.InstanceArrow
	return InstanceArrow and InstanceArrow.hasServerFeature and InstanceArrow.hasServerFeature("PATHMAP")
		and not InstanceArrow.session.inInstance or false
end

-- Asks the server for the path of a leg; from = nil is the player.
local function askLeg(key, from, to)
	local now = GetTime and GetTime() or 0
	if askedAt[key] and now - askedAt[key] < PATH_RETRY then
		return false
	end
	askedAt[key] = now
	nextLegId = nextLegId + 1
	pendingLegs[tostring(nextLegId)] = {key = key, continent = to.continent, points = {}}
	local fromText = from and ("%s;%.2f;%.2f"):format(from.mapZone, from.x, from.y) or "-;-;-"
	return addon.InstanceArrow.sendToServer(("PATHMAP %d;%s;%s;%.2f;%.2f"):format(nextLegId, fromText, to.mapZone,
		to.x, to.y))
end

local function legKey(from, to)
	return (from and placeKey(from) or "player") .. ">" .. placeKey(to)
end

-- The legs of the stops shown that have no path yet: the player's leg each time the world map opens (the player has
-- walked since), the legs between stops once, while the route stays the same.
local function askLegs(stops)
	if not canAskPaths() then
		return
	end
	local first = stops[1] and stops[1].waypoint
	if first and first.mapZone then
		local key = legKey(nil, first)
		if not legPaths[key] or legPaths[key].stale then
			askLeg(key, nil, first)
		end
	end
	for index = 2, #stops do
		local from, to = stops[index - 1].waypoint, stops[index].waypoint
		if from.continent == to.continent and from.mapZone and to.mapZone and placeKey(from) ~= placeKey(to) then
			local key = legKey(from, to)
			if not legPaths[key] then
				askLeg(key, from, to)
			end
		end
	end
end

-- MAPPT and MAPEND from the server (InstanceArrow passes them on).
function RouteMap.onPathMessage(message)
	local id, index, mapX, mapY, zone = message:match("^MAPPT%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(.+)$")
	if id then
		local pending = pendingLegs[id]
		if pending and tonumber(mapX) and tonumber(mapY) then
			pending.points[#pending.points + 1] = {mapZone = zone, x = tonumber(mapX), y = tonumber(mapY)}
		end
		return
	end
	local endId, count, result = message:match("^MAPEND%s+(%S+)%s+(%S+)%s+(%S+)")
	local pending = endId and pendingLegs[endId]
	if not pending then
		return
	end
	pendingLegs[endId] = nil
	if legCount >= MAX_LEG_PATHS then
		legPaths, legCount = {}, 0
	end
	if not legPaths[pending.key] then
		legCount = legCount + 1
	end
	legPaths[pending.key] = {continent = pending.continent, points = result == "none" and {} or pending.points,
		result = result}
	RouteMap.updateWorldMap()
end

-- The path known for a leg, for tests and /aq report.
function RouteMap.getLegPath(from, to)
	return legPaths[legKey(from, to)]
end

function RouteMap.resetPaths()
	legPaths, legCount, pendingLegs, askedAt = {}, 0, {}, {}
end

-- Dots along a line of pixel positions (false where a corner is off the map shown), evenly spaced over its corners.
-- None nearer the end than half a marker: the next stop's marker stands there.
local function drawDots(parent, line, dotsUsed, keepClearOfEnd)
	local last = line[#line]
	local carry = DOT_SPACING
	for index = 2, #line do
		local a, b = line[index - 1], line[index]
		if a and b then
			local dx, dy = b[1] - a[1], b[2] - a[2]
			local length = math.sqrt(dx * dx + dy * dy)
			local along = carry
			while along < length do
				local x, y = a[1] + dx * along / length, a[2] + dy * along / length
				local clear = not (keepClearOfEnd and last)
					or (x - last[1]) ^ 2 + (y - last[2]) ^ 2 > (PIN_SIZE * 0.6) ^ 2
				if clear then
					dotsUsed = dotsUsed + 1
					local dot = dots[dotsUsed] or newDot(parent)
					dots[dotsUsed] = dot
					dot:ClearAllPoints()
					dot:SetPoint("CENTER", parent, "TOPLEFT", x, y)
					dot:Show()
				end
				along = along + DOT_SPACING
			end
			carry = along - length
		else
			carry = DOT_SPACING
		end
	end
	return dotsUsed
end

-- A leg as pixel positions: its road when the server gave one, ending at the stop (a partial path stops at the
-- last part of the world the server has loaded; the rest goes straight), or straight from stop to stop.
local function legLine(from, to, start, finish, mapContinent, mapZone, width, height)
	local path = legPaths[legKey(from, to)]
	local line = {start}
	if path and #path.points > 0 then
		line = from and {start} or {}
		for _, point in ipairs(path.points) do
			local x, y = placePosition(path.continent, point.mapZone, point.x, point.y, mapContinent, mapZone, width,
				height)
			line[#line + 1] = x and {x, y} or false
		end
	elseif not from then
		return nil
	end
	line[#line + 1] = finish
	return line
end

-- The world map: numbered markers for the next stops on the map shown, and dots from each to the next.
function RouteMap.updateWorldMap()
	local parent = WorldMapButton
	if not (parent and CreateFrame) then
		return
	end
	local used, dotsUsed = 0, 0
	if isEnabled() and GetCurrentMapContinent and GetCurrentMapZone then
		local mapContinent, mapZone = GetCurrentMapContinent(), GetCurrentMapZone()
		local width, height = parent:GetWidth(), parent:GetHeight()
		local stops = nextStops(MAP_STOPS)
		if WorldMapFrame and WorldMapFrame.IsShown and WorldMapFrame:IsShown() then
			askLegs(stops)
		end
		local previous
		for number, stop in ipairs(stops) do
			local x, y = mapPosition(stop, mapContinent, mapZone, width, height)
			local line
			if number == 1 then
				line = x and legLine(nil, stop.waypoint, nil, {x, y}, mapContinent, mapZone, width, height)
			elseif previous and x then
				line = legLine(stops[number - 1].waypoint, stop.waypoint, previous, {x, y}, mapContinent, mapZone,
					width, height)
			end
			if x then
				used = used + 1
				local pin = mapPins[used] or newPin(parent, PIN_SIZE)
				mapPins[used] = pin
				styled(pin, number, stop.kind)
				pin:SetFrameLevel(parent:GetFrameLevel() + 6)
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", parent, "TOPLEFT", x, y)
				pin:Show()
				if line then
					dotsUsed = drawDots(parent, line, dotsUsed, true)
				end
				previous = {x, y}
			else
				previous = nil
			end
		end
	end
	for index = used + 1, #mapPins do
		mapPins[index]:Hide()
	end
	for index = dotsUsed + 1, #dots do
		dots[index]:Hide()
	end
	return used, dotsUsed
end

-- The minimap: the next few stops, through Astrolabe, which keeps them in place as the player moves.
function RouteMap.updateMinimap()
	local Astrolabe = addon.Waypoints.getAstrolabe and addon.Waypoints.getAstrolabe()
	if not (Astrolabe and Astrolabe.PlaceIconOnMinimap and CreateFrame and Minimap) then
		return 0
	end
	local placed = 0
	if isEnabled() then
		for number, stop in ipairs(nextStops(MINIMAP_STOPS)) do
			local waypoint = stop.waypoint
			local zone = addon.Waypoints.findZoneIndex(waypoint.continent, waypoint.mapZone)
			if zone then
				placed = placed + 1
				local pin = minimapPins[placed] or newPin(Minimap, 14)
				minimapPins[placed] = pin
				styled(pin, number, stop.kind)
				pcall(Astrolabe.PlaceIconOnMinimap, Astrolabe, pin, waypoint.continent, zone,
					waypoint.x / 100, waypoint.y / 100)
			end
		end
	end
	for index = placed + 1, #minimapPins do
		if Astrolabe.RemoveIconFromMinimap then
			pcall(Astrolabe.RemoveIconFromMinimap, Astrolabe, minimapPins[index])
		end
		minimapPins[index]:Hide()
	end
	return placed
end

-- After the route is planned (Waypoints, AutoWaypoint) and when the world map changes.
function RouteMap.refresh()
	RouteMap.updateWorldMap()
	RouteMap.updateMinimap()
end

-- "/aq route": the markers on or off.
function addon:SetRouteMapEnabled(enabled)
	self.state.db.routeMap = enabled and true or false
	RouteMap.refresh()
end

if CreateFrame then
	-- Each time the world map opens the player's leg is asked for again: the player has walked since.
	if WorldMapFrame and WorldMapFrame.HookScript then
		WorldMapFrame:HookScript("OnShow", function()
			for key, path in pairs(legPaths) do
				if key:find("^player>") then
					path.stale = true
				end
			end
			RouteMap.updateWorldMap()
		end)
	end
	local events = CreateFrame("Frame")
	events:RegisterEvent("WORLD_MAP_UPDATE")
	events:SetScript("OnEvent", function()
		RouteMap.updateWorldMap()
	end)
end
