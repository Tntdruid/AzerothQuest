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

local mapPins, dots, minimapPins = {}, {}, {}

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

-- Where a stop lies on the world map now shown, in pixels from its top left, or nil when it is off that map. Through
-- Astrolabe the stop is placed on any map that shows its place: its zone, a neighbouring zone or the continent. Only
-- the stop's own zone map counted before, so a route in Redridge showed nothing on the continent's map.
local function mapPosition(stop, mapContinent, mapZone, width, height)
	local waypoint = stop.waypoint
	local zone = addon.Waypoints.findZoneIndex(waypoint.continent, waypoint.mapZone)
	local Astrolabe = addon.Waypoints.getAstrolabe and addon.Waypoints.getAstrolabe()
	if zone and Astrolabe and Astrolabe.TranslateWorldMapPosition then
		local ok, x, y = pcall(Astrolabe.TranslateWorldMapPosition, Astrolabe, waypoint.continent, zone,
			waypoint.x / 100, waypoint.y / 100, mapContinent, mapZone)
		if ok and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
			return x * width, -y * height
		end
		return nil
	end
	if waypoint.continent ~= mapContinent or zone ~= mapZone then
		return nil
	end
	return waypoint.x / 100 * width, -waypoint.y / 100 * height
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
		local previous
		for number, stop in ipairs(nextStops(MAP_STOPS)) do
			local x, y = mapPosition(stop, mapContinent, mapZone, width, height)
			if x then
				used = used + 1
				local pin = mapPins[used] or newPin(parent, PIN_SIZE)
				mapPins[used] = pin
				styled(pin, number, stop.kind)
				pin:SetFrameLevel(parent:GetFrameLevel() + 6)
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", parent, "TOPLEFT", x, y)
				pin:Show()
				if previous then
					local dx, dy = x - previous[1], y - previous[2]
					local steps = math.floor(math.sqrt(dx * dx + dy * dy) / DOT_SPACING)
					for step = 1, steps - 1 do
						dotsUsed = dotsUsed + 1
						local dot = dots[dotsUsed] or newDot(parent)
						dots[dotsUsed] = dot
						dot:ClearAllPoints()
						dot:SetPoint("CENTER", parent, "TOPLEFT", previous[1] + dx * step / steps,
							previous[2] + dy * step / steps)
						dot:Show()
					end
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
	local events = CreateFrame("Frame")
	events:RegisterEvent("WORLD_MAP_UPDATE")
	events:SetScript("OnEvent", function()
		RouteMap.updateWorldMap()
	end)
end
