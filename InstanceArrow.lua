local addon = AzerothQuest
if not addon then return end
local state = addon.state

-- The arrow inside dungeons and raids. The 3.3.5 client has no map for most instances, so
-- GetPlayerMapPosition gives 0,0 there and TomTom's arrow has nothing to go on. The server module
-- mod-coordinates sends the player's world position and the bosses of the instance (addon prefix
-- AQCOORD, whispered to oneself like AQDRAW), and this arrow points at the next boss still alive.
-- Where the client has a dungeon map and the server knows it, the bosses are also pinned on that map.
-- Where the client knows the player's position itself (Wrath instances, classic and TBC ones with the WDM patch),
-- the arrow stays hidden and the world arrow guides: mod-coordinates only serves what the client lacks.
-- Without the module the whispers just come back unanswered and nothing shows.
local InstanceArrow = {}
addon.InstanceArrow = InstanceArrow

local PREFIX = "AQCOORD"
local POSITION_INTERVAL = 250
local ARRIVAL_YARDS = 15
local TWO_PI = math.pi * 2
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

-- The arrow texture is TomTom's sprite sheet: 108 directions in 9 columns and 12 rows of 56x42 on 512x512.
local ARROW_TEXTURE = "Interface\\AddOns\\AzerothQuest\\Images\\Arrow"
local ARROW_CELLS, ARROW_COLUMNS = 108, 9
local CELL_WIDTH, CELL_HEIGHT, SHEET_SIZE = 56, 42, 512

local session = {
	inInstance = false,
	streaming = false,
	serverVersion = nil,  -- set once mod-coordinates answers HELLO
	position = nil,       -- {map, zone, area, x, y, z, facing}
	bosses = {},          -- from the last BOSSEND
	incoming = nil,       -- BOSS lines being collected
	target = nil,         -- encounter index of the boss the arrow points at
	skipped = {},         -- encounter indexes passed over with /aq dungeon next
	questTarget = nil,    -- the nearest quest objective spot still needed (DungeonObjectives.lua)
	path = nil,           -- {key, points, index, result}: the walking path to the target (mod-coordinates PATH)
	incomingPath = nil,   -- PATHPT lines being collected
	pathAskedAt = nil,
	pathPendingKey = nil,
}
InstanceArrow.session = session

local function isEnabled()
	return not (state.db and state.db.instanceArrow == false)
end

-- Whether the client itself knows the player's position on a map here: the instance has a dungeon map. Checked at
-- most every two seconds, and never while the world map is open, as reading the position moves the map.
local CLIENT_CHECK_SECONDS = 2

function InstanceArrow.checkClientPosition(force)
	if not (session.inInstance and SetMapToCurrentZone and GetPlayerMapPosition) then
		session.clientHasPosition = false
		return false
	end
	if WorldMapFrame and WorldMapFrame:IsShown() then
		return session.clientHasPosition or false
	end
	local now = GetTime and GetTime() or 0
	if not force and session.clientCheckedAt and now - session.clientCheckedAt < CLIENT_CHECK_SECONDS then
		return session.clientHasPosition or false
	end
	session.clientCheckedAt = now
	-- The shared read (once per frame), which is nil where the client has no position (0,0).
	local read = addon.Waypoints and addon.Waypoints.getPlayerZonePosition
	if read then
		session.clientHasPosition = read() ~= nil
	else
		SetMapToCurrentZone()
		local x, y = GetPlayerMapPosition("player")
		session.clientHasPosition = (x and y and (x > 0 or y > 0)) and true or false
	end
	return session.clientHasPosition
end

-- The dungeon arrow is only for where the client has no position of its own (0,0).
local function needsArrow()
	return session.inInstance and isEnabled() and not session.clientHasPosition
end

local function send(message)
	if not SendAddonMessage or not UnitName then
		return false
	end
	SendAddonMessage(PREFIX, message, "WHISPER", UnitName("player"))
	return true
end

-- For RouteMap.lua, which asks the server for the roads of the route (PATHMAP).
function InstanceArrow.sendToServer(message)
	return send(message)
end

-- Whether the server's mod-coordinates has a feature, from its HELLO ("POS,WHERE,BOSSES,PATH,FIND,PATHMAP").
function InstanceArrow.hasServerFeature(name)
	return session.serverFeatures and ("," .. session.serverFeatures .. ","):find("," .. name .. ",", 1, true) and true
		or false
end

local function splitWords(text)
	local words = {}
	for word in text:gmatch("%S+") do
		words[#words + 1] = word
	end
	return words
end

-- "-" means the server has no value.
local function number(word)
	return word ~= "-" and tonumber(word) or nil
end

local function bossDistance(boss, position)
	if not (boss.x and position) then
		return nil
	end
	local dx, dy = boss.x - position.x, boss.y - position.y
	return math.sqrt(dx * dx + dy * dy)
end

-- The boss the arrow points at: the one already chosen while it is still open, otherwise the first open
-- boss with a position in encounter order, the order the instance is played in. Not the nearest: in
-- Icecrown Citadel the wings are far apart behind teleporters, and after Deathbringer Saurfang the Lich
-- King is nearer as the crow flies than Festergut. Bosses friendly to the player are passed by: their
-- encounter never ends for them.
local function isOpen(boss)
	return not boss.done and not boss.friendly and boss.x
end

function InstanceArrow.getTarget()
	if session.target then
		for _, boss in ipairs(session.bosses) do
			if boss.index == session.target and isOpen(boss) then
				return boss
			end
		end
		session.target = nil
	end
	local best
	for _, boss in ipairs(session.bosses) do
		if isOpen(boss) and not session.skipped[boss.index] and (not best or boss.index < best.index) then
			best = boss
		end
	end
	if not best and next(session.skipped) then
		-- Every open boss was skipped: start over rather than show nothing.
		session.skipped = {}
		return InstanceArrow.getTarget()
	end
	session.target = best and best.index
	return best
end

-- Quest objectives inside the instance (DungeonObjectives.lua, from the server's spawns): the nearest spot of an
-- objective a quest in the log still needs, such as the Magenta Fungus Caps of Uldaman Reagent Run. Worked out
-- when a position or the quest log comes in, not every frame.
local function isObjectiveNeeded(logIndex, name)
	if not (GetNumQuestLeaderBoards and GetQuestLogLeaderBoard) then
		return true
	end
	for objective = 1, GetNumQuestLeaderBoards(logIndex) or 0 do
		local text, _, finished = GetQuestLogLeaderBoard(objective, logIndex)
		if text and text:find(name, 1, true) then
			return not finished
		end
	end
	return false
end

function InstanceArrow.findQuestTarget(position)
	local inMap = position and addon.DUNGEON_OBJECTIVES and addon.DUNGEON_OBJECTIVES[position.map]
	if not (inMap and addon.QuestState) then
		return nil
	end
	local best, bestDistance
	for questId, logged in pairs(addon.QuestState.scanQuestLog()) do
		local objectives = inMap[questId]
		if objectives and not logged.complete then
			for _, objective in ipairs(objectives) do
				local name, spots = objective[1], objective[2]
				if isObjectiveNeeded(logged.index, name) then
					for index = 1, #spots - 1, 2 do
						local dx, dy = spots[index] - position.x, spots[index + 1] - position.y
						local distance = math.sqrt(dx * dx + dy * dy)
						if not bestDistance or distance < bestDistance then
							bestDistance = distance
							best = {name = ("%s (%s)"):format(name, logged.title), x = spots[index], y = spots[index + 1],
								questId = questId, objective = name}
						end
					end
				end
			end
		end
	end
	return best
end

-- The walking path (mod-coordinates' PATH, from the server's mmaps): the arrow pointed straight at the boss, through
-- walls and floors. With a path the arrow points at its next corner, and the distance is counted along it. The path
-- is asked for again when the target changes or the player is PATH_STRAY yards off it, at most every few seconds.
local PATH_REQUEST_INTERVAL = 2
local PATH_STRAY = 20
local PATH_REACHED = 5

local function targetKey(target)
	return target and ("%.0f:%.0f"):format(target.x, target.y) or nil
end

local function hasPathFeature()
	return session.serverFeatures and session.serverFeatures:find("PATH", 1, true) and true or false
end

local function flatDistance(a, b)
	local dx, dy = a.x - b.x, a.y - b.y
	return math.sqrt(dx * dx + dy * dy)
end

-- The player's distance to the rest of the path: to the nearest of its segments from the current corner on.
local function distanceToPath(path, position)
	local points, best = path.points, nil
	-- From the corner before the current one, or where the path was asked from.
	local previous = points[path.index - 1] or path.origin or points[path.index]
	for index = path.index, #points do
		local point = points[index]
		local ax, ay, bx, by = previous.x, previous.y, point.x, point.y
		local dx, dy = bx - ax, by - ay
		local length = dx * dx + dy * dy
		local t = length > 0 and math.max(0, math.min(1, ((position.x - ax) * dx + (position.y - ay) * dy) / length)) or 0
		local px, py = ax + t * dx - position.x, ay + t * dy - position.y
		local distance = math.sqrt(px * px + py * py)
		best = best and math.min(best, distance) or distance
		previous = point
	end
	return best or 0
end

function InstanceArrow.updatePath(target, position)
	if not (hasPathFeature() and target and position and target.x) then
		return
	end
	local key = targetKey(target)
	local path = session.path
	local needed = not path or path.key ~= key
		or (#path.points > 0 and distanceToPath(path, position) > PATH_STRAY)
	local now = GetTime and GetTime() or 0
	if needed and (not session.pathAskedAt or now - session.pathAskedAt >= PATH_REQUEST_INTERVAL) then
		session.pathAskedAt, session.pathPendingKey, session.incomingPath = now, key, {}
		send(("PATH %.1f %.1f %s"):format(target.x, target.y, target.z and ("%.1f"):format(target.z) or "-"))
	end
end

-- Where the arrow points along the path to `target`: the next corner not yet reached, and the walk left.
function InstanceArrow.followPath(target, position)
	local path = session.path
	if not (path and position and path.key == targetKey(target) and #path.points > 0) then
		return nil
	end
	-- Corners reached, and corners passed by a shortcut (nearer to a later corner than to this one).
	while path.index < #path.points do
		local here = flatDistance(position, path.points[path.index])
		if here <= PATH_REACHED or flatDistance(position, path.points[path.index + 1])
			<= flatDistance(path.points[path.index], path.points[path.index + 1]) then
			path.index = path.index + 1
		else
			break
		end
	end
	local corner = path.points[path.index]
	local walk = flatDistance(position, corner)
	for index = path.index + 1, #path.points do
		walk = walk + flatDistance(path.points[index - 1], path.points[index])
	end
	return {name = target.name, x = corner.x, y = corner.y, z = corner.z, pathDistance = walk, finalTarget = target}
end

-- What the arrow points at: the quests first, the nearest spot of an objective a quest in the log still needs;
-- the next boss once they are done. A boss nearer than the objective used to win, and with a boss always
-- somewhere near the arrow hardly ever showed the quests.
-- The guide's own destination inside the instance (Marshal Windsor for A Crumpled Up Note, the Core Fragment): the
-- guide knows it by name only, so the server is asked where that name stands on this map (mod-coordinates' FIND).
-- Found, it comes before the quest objectives and the bosses.
local function stripInside(text)
	return (tostring(text or ""):gsub("%s*%(inside [^)]*%)", ""))
end

function InstanceArrow.setGuideDestination(waypoint)
	if not (session.inInstance and session.serverFeatures and session.serverFeatures:find("FIND", 1, true)) then
		return
	end
	local name = waypoint and stripInside(waypoint.text)
	if not name or name == "" then
		session.guideTarget, session.guideAsked = nil, nil
		return
	end
	local label = stripInside(waypoint.title or waypoint.text)
	if session.guideAsked == name then
		if session.guideTarget then
			session.guideTarget.name = label
		end
		return
	end
	session.guideAsked, session.guideTarget, session.guideLabel = name, nil, label
	send("FIND " .. name)
end

local function getFinalTarget()
	if session.guideTarget and session.position then
		return session.guideTarget
	end
	if session.questTarget and session.position then
		return session.questTarget
	end
	return InstanceArrow.getTarget()
end

-- The dungeon arrow takes over from the world arrow: inside a dungeon or raid without a map position of the
-- client's own, with mod-coordinates answering.
function InstanceArrow.isActive()
	return needsArrow() and session.serverVersion ~= nil or false
end
InstanceArrow.getFinalTarget = getFinalTarget

function InstanceArrow.getArrowTarget()
	local target = getFinalTarget()
	return target and InstanceArrow.followPath(target, session.position) or target
end

-- Which of the 108 arrow cells points from the player towards the target. World coordinates have +x
-- north and +y west; facing and the bearing both turn counter-clockwise from north, as in TomTom.
function InstanceArrow.getArrowCell(position, facing, target)
	local bearing = atan2(target.y - position.y, target.x - position.x)
	local angle = bearing - facing
	return math.floor(angle / TWO_PI * ARROW_CELLS + 0.5) % ARROW_CELLS
end

local arrowFrame

local function savePosition(frame)
	local point, _, relativePoint, x, y = frame:GetPoint()
	if state.db then
		state.db.instanceArrowPosition = {point, relativePoint, x, y}
	end
end

local function getArrowFrame()
	if arrowFrame or not CreateFrame then
		return arrowFrame
	end
	arrowFrame = CreateFrame("Frame", "AzerothQuestInstanceArrow", UIParent)
	arrowFrame:SetSize(84, 84)
	local saved = state.db and state.db.instanceArrowPosition
	if saved then
		arrowFrame:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
	else
		arrowFrame:SetPoint("TOP", UIParent, "TOP", 0, -140)
	end
	arrowFrame:SetMovable(true)
	arrowFrame:EnableMouse(true)
	arrowFrame:RegisterForDrag("LeftButton")
	arrowFrame:SetScript("OnDragStart", arrowFrame.StartMoving)
	arrowFrame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		savePosition(self)
	end)

	arrowFrame.arrow = arrowFrame:CreateTexture(nil, "OVERLAY")
	arrowFrame.arrow:SetTexture(ARROW_TEXTURE)
	arrowFrame.arrow:SetSize(CELL_WIDTH, CELL_HEIGHT)
	arrowFrame.arrow:SetPoint("TOP", 0, 0)

	arrowFrame.title = arrowFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	arrowFrame.title:SetPoint("TOP", arrowFrame.arrow, "BOTTOM", 0, -2)
	arrowFrame.distance = arrowFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	arrowFrame.distance:SetPoint("TOP", arrowFrame.title, "BOTTOM", 0, -2)

	arrowFrame:SetScript("OnUpdate", function(self)
		InstanceArrow.updateArrow(self)
	end)
	arrowFrame:Hide()
	return arrowFrame
end

function InstanceArrow.updateArrow(frame)
	local position = session.position
	local target = InstanceArrow.getArrowTarget()
	if not (position and target and needsArrow()) then
		frame:Hide()
		return
	end
	-- The client's facing turns smoothly between the server's position updates.
	local facing = GetPlayerFacing and GetPlayerFacing() or position.facing
	local cell = InstanceArrow.getArrowCell(position, facing, target)
	local column, row = cell % ARROW_COLUMNS, math.floor(cell / ARROW_COLUMNS)
	frame.arrow:SetTexCoord(column * CELL_WIDTH / SHEET_SIZE, (column + 1) * CELL_WIDTH / SHEET_SIZE,
		row * CELL_HEIGHT / SHEET_SIZE, (row + 1) * CELL_HEIGHT / SHEET_SIZE)
	frame.title:SetText(target.name)
	local distance = target.pathDistance or bossDistance(target, position)
	frame.distance:SetText(distance <= ARRIVAL_YARDS and "Here" or ("%.0f yards"):format(distance))
end

local function refreshArrow()
	session.questTarget = needsArrow() and InstanceArrow.findQuestTarget(session.position) or nil
	if needsArrow() then
		InstanceArrow.updatePath(getFinalTarget(), session.position)
	end
	local frame = getArrowFrame()
	if not frame then
		return
	end
	if needsArrow() and session.position and InstanceArrow.getArrowTarget() then
		frame:Show()
	else
		frame:Hide()
	end
end

-- The position stream feeds only the dungeon arrow.
local function startStreaming()
	if session.streaming then
		return
	end
	session.streaming = true
	send("POS " .. POSITION_INTERVAL)
	send("WHERE")
end

local function stopStreaming()
	if not session.streaming then
		return
	end
	session.streaming = false
	send("POS 0")
end

-- Entering or leaving the world, an instance or a zone. A loading screen (PLAYER_ENTERING_WORLD) may
-- also go straight from one instance to another, so it always starts over.
function InstanceArrow.onZoneChanged(event)
	local inInstance, instanceType = false, nil
	if IsInInstance then
		inInstance, instanceType = IsInInstance()
	end
	local wasInInstance = session.inInstance
	session.inInstance = inInstance and (instanceType == "party" or instanceType == "raid") or false
	if session.inInstance ~= wasInInstance or event == "PLAYER_ENTERING_WORLD" then
		session.bosses, session.target, session.skipped, session.position = {}, nil, {}, nil
		session.path, session.incomingPath, session.pathAskedAt = nil, nil, nil
		session.guideTarget, session.guideAsked, session.guideLabel = nil, nil, nil
		session.clientHasPosition, session.clientCheckedAt = nil, nil
		-- In the new instance everything is asked for again; leaving one stops the stream below.
		if session.inInstance then
			session.streaming, session.asked = false, nil
		end
	end
	if session.inInstance and isEnabled() then
		InstanceArrow.checkClientPosition(true)
		if not session.asked then
			-- The bosses are asked for also where the client has a map: they are pinned on it.
			session.asked = true
			if not session.serverVersion then
				send("HELLO")
			end
			if needsArrow() then
				startStreaming()
			end
			send("BOSSES")
		elseif needsArrow() then
			startStreaming()
		else
			stopStreaming()
		end
	else
		stopStreaming()
		-- Asked once at login, outside instances too, so /aq report and /aq dungeon status can say whether the
		-- server has the module before the first dungeon.
		if event == "PLAYER_ENTERING_WORLD" and not session.serverVersion and not session.helloSent then
			session.helloSent = send("HELLO")
		end
	end
	refreshArrow()
	InstanceArrow.updatePins()
end

-- After a fight a boss may be dead: ask again which are done.
function InstanceArrow.onCombatEnded()
	if session.inInstance and session.asked then
		send("BOSSES")
	end
end

-- Moving between parts of an instance with and without a map position: the dungeon arrow and the world arrow
-- hand over to each other.
function InstanceArrow.onUpdate()
	if not (session.inInstance and isEnabled()) then
		return
	end
	local before = session.clientHasPosition
	InstanceArrow.checkClientPosition()
	if session.clientHasPosition ~= before then
		InstanceArrow.onZoneChanged()
		if addon.AutoWaypoint then
			addon:AutoWaypoint()
		end
	end
end

-- A message from mod-coordinates. Without the module our own requests come back the same way, so
-- only answers in the module's format count: "HELLO 1 ...", "POS" with ten values, "BOSS"/"BOSSEND".
function InstanceArrow.onAddonMessage(prefix, message, _, sender)
	if prefix ~= PREFIX or not message or (UnitName and sender and sender ~= UnitName("player")) then
		return
	end
	local words = splitWords(message)
	local kind = words[1]
	if kind == "HELLO" and tonumber(words[2]) then
		session.serverVersion = tonumber(words[2])
		session.serverFeatures = words[3]  -- "POS,WHERE,BOSSES[,MAPS]"
	elseif kind == "POS" and #words >= 11 then
		session.serverVersion = session.serverVersion or 1
		session.position = {map = tonumber(words[2]), zone = tonumber(words[3]), area = tonumber(words[4]),
			x = tonumber(words[5]), y = tonumber(words[6]), z = tonumber(words[7]), facing = tonumber(words[8])}
		refreshArrow()
	elseif kind == "BOSS" and #words >= 8 then
		session.incoming = session.incoming or {}
		local name = message:match("^BOSS%s+%S+%s+%S+%s+%S+%s+%S+%s+%S+%s+%S+%s+(.+)$")
		-- State 2: a boss friendly to the player, who cannot fight it (the Lost Dwarves for the Alliance).
		session.incoming[#session.incoming + 1] = {index = tonumber(words[2]), done = words[3] == "1", friendly = words[3] == "2",
			entry = tonumber(words[4]), x = number(words[5]), y = number(words[6]), z = number(words[7]), name = name}
	elseif kind == "BOSSMAP" and #words >= 7 then
		-- Where the boss before it lies on the dungeon map (servers with the WDM patch's maps).
		local index = tonumber(words[2])
		for _, boss in ipairs(session.incoming or session.bosses) do
			if boss.index == index then
				boss.mapArea, boss.floor = tonumber(words[3]), tonumber(words[4])
				boss.mapX, boss.mapY, boss.exactFloor = tonumber(words[5]), tonumber(words[6]), words[7] == "1"
			end
		end
	elseif kind == "FOUND" and #words >= 5 then
		local name = message:match("^FOUND%s+%S+%s+%S+%s+%S+%s+(.+)$")
		if name and name == session.guideAsked then
			session.guideTarget = {name = session.guideLabel or name, x = tonumber(words[2]), y = tonumber(words[3]),
				z = tonumber(words[4]), guide = true}
			refreshArrow()
		end
	elseif kind == "NOTFOUND" then
		-- Not on this map (the guide's destination is outside): the quest objectives and bosses, as before.
		session.guideTarget = nil
		refreshArrow()
	elseif kind == "PATHPT" and #words >= 5 then
		session.incomingPath = session.incomingPath or {}
		session.incomingPath[#session.incomingPath + 1] = {x = tonumber(words[3]), y = tonumber(words[4]),
			z = tonumber(words[5])}
	elseif kind == "PATHEND" and #words >= 3 then
		local points = words[3] == "none" and {} or (session.incomingPath or {})
		session.path = {key = session.pathPendingKey, points = points, index = 1, result = words[3],
			origin = session.position and {x = session.position.x, y = session.position.y} or nil}
		session.incomingPath = nil
		refreshArrow()
	elseif (kind == "MAPPT" or kind == "MAPEND") and addon.RouteMap then
		addon.RouteMap.onPathMessage(message)
	elseif kind == "BOSSEND" and #words >= 4 then
		session.serverVersion = session.serverVersion or 1
		session.bosses = session.incoming or {}
		session.incoming = nil
		refreshArrow()
		InstanceArrow.updatePins()
	end
end

-- Boss pins on the world map, for clients with dungeon maps (3.3.5's own Wrath maps, or the WDM patch
-- for classic and TBC). The server says on which map (GetCurrentMapAreaID) and floor
-- (GetCurrentMapDungeonLevel) each boss is; the pins show when the world map shows that floor.
local PIN_SIZE, TARGET_PIN_SIZE = 18, 26
local SKULL_TEXTURE = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"

local function pinsEnabled()
	return not (state.db and state.db.instancePins == false)
end

-- The bosses to pin on a map floor, with the arrow's target marked.
function InstanceArrow.getPins(mapAreaId, floor)
	local pins = {}
	if not (session.inInstance and pinsEnabled() and mapAreaId) then
		return pins
	end
	local target = InstanceArrow.getTarget()
	for _, boss in ipairs(session.bosses) do
		if boss.mapArea == mapAreaId and boss.mapX and (boss.floor == 0 or boss.floor == (floor or 0)) then
			pins[#pins + 1] = {boss = boss, x = boss.mapX, y = boss.mapY, isTarget = boss == target}
		end
	end
	return pins
end

local pinFrames = {}

local function getPinFrame(index, parent)
	if pinFrames[index] then
		return pinFrames[index]
	end
	local pin = CreateFrame("Button", nil, parent)
	pin.icon = pin:CreateTexture(nil, "OVERLAY")
	pin.icon:SetAllPoints()
	pin.icon:SetTexture(SKULL_TEXTURE)
	pin:SetScript("OnEnter", function(self)
		local tooltip = WorldMapTooltip or GameTooltip
		tooltip:SetOwner(self, "ANCHOR_RIGHT")
		tooltip:SetText(self.boss.name)
		tooltip:AddLine(self.boss.done and "Killed" or self.boss.friendly and "Friendly to you: you cannot fight this boss"
			or self.isTarget and "Next: the dungeon arrow points here" or "Still alive", 1, 1, 1)
		tooltip:Show()
	end)
	pin:SetScript("OnLeave", function()
		(WorldMapTooltip or GameTooltip):Hide()
	end)
	pinFrames[index] = pin
	return pin
end

function InstanceArrow.updatePins()
	local parent = WorldMapButton
	if not (parent and CreateFrame) then
		return
	end
	local mapAreaId = GetCurrentMapAreaID and GetCurrentMapAreaID()
	local floor = GetCurrentMapDungeonLevel and GetCurrentMapDungeonLevel() or 0
	local pins = InstanceArrow.getPins(mapAreaId, floor)
	local width, height = parent:GetWidth(), parent:GetHeight()
	for index, info in ipairs(pins) do
		local pin = getPinFrame(index, parent)
		local size = info.isTarget and TARGET_PIN_SIZE or PIN_SIZE
		pin:SetSize(size, size)
		pin:SetFrameLevel(parent:GetFrameLevel() + 5)
		pin:ClearAllPoints()
		pin:SetPoint("CENTER", parent, "TOPLEFT", info.x / 100 * width, -info.y / 100 * height)
		local faded = info.boss.done or info.boss.friendly
		pin:SetAlpha(faded and 0.4 or 1)
		pin.icon:SetDesaturated(faded and true or false)
		pin.boss, pin.isTarget = info.boss, info.isTarget
		pin:Show()
	end
	for index = #pins + 1, #pinFrames do
		pinFrames[index]:Hide()
	end
end

function addon:SetInstancePinsEnabled(enabled)
	state.db.instancePins = enabled and true or false
	InstanceArrow.updatePins()
end

function addon:SetInstanceArrowEnabled(enabled)
	state.db.instanceArrow = enabled and true or false
	session.asked = nil
	InstanceArrow.onZoneChanged()
end

-- /aq dungeon next: point at another open boss.
function addon:NextInstanceBoss()
	local current = InstanceArrow.getTarget()
	if not current then
		self:Print("No boss to point at here.")
		return
	end
	session.skipped[current.index] = true
	session.target = nil
	local nextBoss = InstanceArrow.getTarget()
	refreshArrow()
	InstanceArrow.updatePins()
	self:Print("Dungeon arrow: " .. (nextBoss and nextBoss.name or "no other boss"))
end

-- Whether the server has mod-coordinates, for /aq report: "yes (protocol 2, POS,WHERE,BOSSES,MAPS)", "no answer"
-- once the login HELLO went unanswered, or "not asked yet".
function InstanceArrow.describeServer()
	if session.serverVersion then
		return ("yes (protocol %d%s)"):format(session.serverVersion,
			session.serverFeatures and (", " .. session.serverFeatures) or "")
	end
	return session.helloSent and "no answer" or "not asked yet"
end

-- /aq dungeon status: what the arrow knows, for when it does not show.
function addon:ExplainInstanceArrow()
	local position = session.position
	self:Print(("Dungeon arrow %s; in a dungeon or raid: %s; mod-coordinates on the server: %s."):format(
		isEnabled() and "enabled" or "disabled", session.inInstance and "yes" or "no",
		InstanceArrow.describeServer()))
	if session.inInstance and session.clientHasPosition then
		self:Print("Your client has a map position here: the dungeon arrow stays hidden and the world arrow guides; "
			.. "mod-coordinates only sends the bosses for the map pins.")
	end
	if position then
		self:Print(("Position from the server: map %s, x %.1f, y %.1f."):format(tostring(position.map), position.x, position.y))
	end
	local open, friendly = 0, 0
	for _, boss in ipairs(session.bosses) do
		if boss.friendly then
			friendly = friendly + 1
		elseif not boss.done then
			open = open + 1
		end
	end
	self:Print(("Bosses: %d, still open: %d, friendly to you (passed by): %d."):format(#session.bosses, open, friendly))
	local target = InstanceArrow.getTarget()
	if target then
		local distance = bossDistance(target, position)
		self:Print(("Pointing at %s%s."):format(target.name, distance and (" (%.0f yards)"):format(distance) or ""))
	end
	if session.questTarget then
		self:Print(("Nearest quest objective: %s (%.0f yards)%s."):format(session.questTarget.name,
			bossDistance(session.questTarget, position) or 0,
			getFinalTarget() == session.questTarget and ", the arrow points there" or ""))
	end
	local onMap = 0
	for _, boss in ipairs(session.bosses) do
		if boss.mapArea then
			onMap = onMap + 1
		end
	end
	local mapAreaId = GetCurrentMapAreaID and GetCurrentMapAreaID()
	local floor = GetCurrentMapDungeonLevel and GetCurrentMapDungeonLevel() or 0
	self:Print(("Map pins %s: %d bosses have a map spot; the world map shows area %s floor %s, %d pins there."):format(
		pinsEnabled() and "enabled" or "disabled", onMap, tostring(mapAreaId), tostring(floor),
		#InstanceArrow.getPins(mapAreaId, floor)))
end

if CreateFrame then
	local events = CreateFrame("Frame")
	events:RegisterEvent("PLAYER_ENTERING_WORLD")
	events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	events:RegisterEvent("PLAYER_REGEN_ENABLED")
	events:RegisterEvent("CHAT_MSG_ADDON")
	events:RegisterEvent("WORLD_MAP_UPDATE")
	events:RegisterEvent("QUEST_LOG_UPDATE")
	events:SetScript("OnEvent", function(_, event, ...)
		if not state.db then
			return
		end
		if event == "CHAT_MSG_ADDON" then
			InstanceArrow.onAddonMessage(...)
		elseif event == "QUEST_LOG_UPDATE" then
			if session.inInstance then
				refreshArrow()
			end
		elseif event == "WORLD_MAP_UPDATE" then
			InstanceArrow.updatePins()
		elseif event == "PLAYER_REGEN_ENABLED" then
			InstanceArrow.onCombatEnded()
		else
			InstanceArrow.onZoneChanged(event)
		end
	end)
	events:SetScript("OnUpdate", function()
		if state.db then
			InstanceArrow.onUpdate()
		end
	end)
end
