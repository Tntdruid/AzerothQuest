local root = assert(arg[1], "addon root required")

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
state.db = state.db or {}
state.db.instanceArrow = true
local printed = {}
addon.Print = function(_, text) printed[#printed + 1] = text end

local InstanceArrow = assert(addon.InstanceArrow, "InstanceArrow.lua should be loaded from the toc")
local session = InstanceArrow.session

local sent = {}
SendAddonMessage = function(prefix, message, channel, target)
	sent[#sent + 1] = message
	assert(prefix == "AQCOORD" and channel == "WHISPER" and target == "Tntdruid",
		"requests should be AQCOORD addon whispers to the player")
end
UnitName = function() return "Tntdruid" end
local inInstance, instanceType = true, "party"
IsInInstance = function() return inInstance, instanceType end

local function receive(message)
	InstanceArrow.onAddonMessage("AQCOORD", message, "WHISPER", "Tntdruid")
end

-- Logging in outside an instance asks once whether the server has mod-coordinates, so /aq report can say so
-- before the first dungeon; a zone change does not ask again.
assert(InstanceArrow.describeServer() == "not asked yet")
inInstance = false
InstanceArrow.onZoneChanged("PLAYER_ENTERING_WORLD")
InstanceArrow.onZoneChanged("ZONE_CHANGED_NEW_AREA")
InstanceArrow.onZoneChanged("PLAYER_ENTERING_WORLD")
assert(table.concat(sent, "|") == "HELLO", "one HELLO at login: " .. table.concat(sent, "|"))
assert(InstanceArrow.describeServer() == "no answer", InstanceArrow.describeServer())
sent = {}
inInstance = true

-- Entering a dungeon asks mod-coordinates for the position stream and the bosses.
InstanceArrow.onZoneChanged("PLAYER_ENTERING_WORLD")
assert(table.concat(sent, "|") == "HELLO|POS 250|WHERE|BOSSES", "entering should ask for HELLO, POS, WHERE and BOSSES")

-- Without the module the requests come back unanswered and must not count as answers.
for _, echo in ipairs({"HELLO", "POS 250", "WHERE", "BOSSES"}) do
	receive(echo)
end
assert(not session.serverVersion and not session.position, "echoed requests are not server answers")
assert(not InstanceArrow.getTarget(), "without the module there is nothing to point at")

-- A whisper from someone else is ignored.
InstanceArrow.onAddonMessage("AQCOORD", "HELLO 1 POS", "WHISPER", "Someone")
assert(not session.serverVersion, "only the player's own whisper channel is trusted")

-- The module answers.
receive("HELLO 1 POS,WHERE,BOSSES")
assert(session.serverVersion == 1, "HELLO with a version marks the module as present")
assert(InstanceArrow.describeServer() == "yes (protocol 1, POS,WHERE,BOSSES)", InstanceArrow.describeServer())
receive("POS 36 1581 1581 0.0 0.0 10.0 0.000 1 - -")
assert(session.position and session.position.x == 0 and session.position.map == 36, "POS should store the world position")
receive("BOSS 0 1 644 50.0 0.0 10.0 Rhahk'Zor")
receive("BOSS 1 0 642 -300.0 0.0 10.0 Sneed's Shredder")
receive("BOSS 2 0 639 100.0 20.0 10.0 Edwin VanCleef")
receive("BOSS 3 0 0 - - - Summoned Boss")
assert(#session.bosses == 0, "bosses are only used once BOSSEND arrives")
receive("BOSSEND 36 0 4")
assert(#session.bosses == 4, "BOSSEND should take the collected bosses")
assert(session.bosses[3].name == "Edwin VanCleef", "a boss name keeps its spaces")
assert(session.bosses[4].x == nil, "a boss without a spawn has no position")

-- The arrow points at the first open boss in encounter order, even when a later one is nearer
-- (VanCleef is 100 yards away, Sneed's Shredder 300), and not at the dead one.
local target = InstanceArrow.getTarget()
assert(target and target.name == "Sneed's Shredder", "the first open boss in encounter order should be the target")

-- Once it is killed the arrow moves on to the next one.
receive("BOSS 0 1 644 50.0 0.0 10.0 Rhahk'Zor")
receive("BOSS 1 1 642 -300.0 0.0 10.0 Sneed's Shredder")
receive("BOSS 2 0 639 100.0 20.0 10.0 Edwin VanCleef")
receive("BOSS 3 0 0 - - - Summoned Boss")
receive("BOSSEND 36 0 4")
assert(InstanceArrow.getTarget().name == "Edwin VanCleef", "a killed target should give way to the next one")

-- Icecrown Citadel: after Saurfang the Lich King is nearer as the crow flies than Festergut, behind a
-- teleporter, but the arrow goes on to Festergut.
receive("POS 631 4812 4812 -461.5 2211.1 541.2 0.000 1 - -")
receive("BOSS 2 1 37813 -461.5 2211.1 541.2 Deathbringer Saurfang")
receive("BOSS 3 0 36626 4267.9 3137.3 360.6 Festergut")
receive("BOSS 11 0 36597 428.6 -2123.9 865.0 The Lich King")
receive("BOSSEND 631 0 3")
assert(InstanceArrow.getTarget().name == "Festergut", "the arrow should follow the encounter order, not the nearest boss")

-- `/aq dungeon next` passes over the current boss; with every open boss skipped it starts over.
addon:NextInstanceBoss()
assert(InstanceArrow.getTarget().name == "The Lich King", "next should point at the following open boss")
addon:NextInstanceBoss()
assert(InstanceArrow.getTarget().name == "Festergut", "with every open boss skipped it should start over")

-- Direction: +x is north, +y is west, facing turns counter-clockwise from north (TomTom's cells).
local here = {x = 0, y = 0}
assert(InstanceArrow.getArrowCell(here, 0, {x = 10, y = 0}) == 0, "a boss straight ahead is cell 0")
assert(InstanceArrow.getArrowCell(here, 0, {x = 0, y = 10}) == 27, "a boss to the west, facing north, is a quarter turn left")
assert(InstanceArrow.getArrowCell(here, 0, {x = 0, y = -10}) == 81, "a boss to the east, facing north, is a quarter turn right")
assert(InstanceArrow.getArrowCell(here, math.pi / 2, {x = 10, y = 0}) == 81, "facing west, a boss to the north is on the right")
assert(InstanceArrow.getArrowCell(here, 0, {x = -10, y = 0}) == 54, "a boss behind is half a turn")

-- With dungeon maps on the server each boss also gets a BOSSMAP line: pins on the map floor it is on.
receive("BOSS 2 1 37813 -461.5 2211.1 541.2 Deathbringer Saurfang")
receive("BOSSMAP 2 604 3 51.48 8.80 1")
receive("BOSS 4 0 36626 4267.9 3137.3 360.6 Festergut")
receive("BOSSMAP 4 604 5 19.80 65.30 1")
receive("BOSS 9 0 36789 4203.6 2483.9 365.0 Valithria Dreamwalker")
receive("BOSSMAP 9 604 5 76.70 73.70 0")
receive("BOSS 10 0 36853 - - - Sindragosa")
receive("BOSS 11 0 36597 428.6 -2123.9 865.0 The Lich King")
receive("BOSSMAP 11 604 7 49.60 90.60 1")
receive("BOSSEND 631 0 5")
local pins = InstanceArrow.getPins(604, 5)
assert(#pins == 2, "floor 5 of Icecrown Citadel should pin Festergut and Valithria")
assert(pins[1].boss.name == "Festergut" and pins[1].x == 19.8 and pins[1].y == 65.3, "a pin should carry the map spot")
assert(pins[1].isTarget and not pins[2].isTarget, "the arrow's target should be the marked pin")
assert(pins[2].boss.exactFloor == false, "a guessed floor should be kept")
assert(#InstanceArrow.getPins(604, 7) == 1, "the Lich King is on floor 7")
local saurfang = InstanceArrow.getPins(604, 3)
assert(#saurfang == 1 and saurfang[1].boss.done, "a killed boss keeps its pin (drawn faded)")
assert(#InstanceArrow.getPins(756, 1) == 0, "another map shows none of these pins")
assert(#InstanceArrow.getPins(nil, 0) == 0, "without a map nothing is pinned")
addon:SetInstancePinsEnabled(false)
assert(#InstanceArrow.getPins(604, 5) == 0, "`/aq dungeon pins` off should remove the pins")
addon:SetInstancePinsEnabled(true)
assert(#InstanceArrow.getPins(604, 5) == 2, "turning pins on should bring them back")

-- Drawing: pins go on the world map's detail button at their spot, the target bigger, killed ones faded.
local function mockFrame()
	local frame = {calls = {}, shown = false}
	return setmetatable(frame, {__index = function(_, method)
		return function(self, ...)
			self.calls[method] = {...}
			if method == "Show" then self.shown = true elseif method == "Hide" then self.shown = false end
			if method == "CreateTexture" or method == "CreateFontString" then return mockFrame() end
			if method == "GetWidth" then return 1000 elseif method == "GetHeight" then return 600 end
			if method == "GetFrameLevel" then return 2 end
		end
	end})
end
local created = {}
CreateFrame = function() local frame = mockFrame(); created[#created + 1] = frame; return frame end
WorldMapButton = mockFrame()
GetCurrentMapAreaID = function() return 604 end
local shownFloor = 5
GetCurrentMapDungeonLevel = function() return shownFloor end
local beforeDraw = #created
InstanceArrow.updatePins()
local festergutPin, valithriaPin = created[beforeDraw + 1], created[beforeDraw + 2]
assert(festergutPin and valithriaPin and festergutPin.shown and valithriaPin.shown, "two pins should show on floor 5")
local point = festergutPin.calls.SetPoint
assert(point[1] == "CENTER" and point[3] == "TOPLEFT" and math.abs(point[4] - 198) < 0.01 and math.abs(point[5] + 391.8) < 0.01,
	"a pin should sit at its map spot on the detail frame")
assert(festergutPin.calls.SetSize[1] > valithriaPin.calls.SetSize[1], "the arrow's target pin should be bigger")
shownFloor = 3
InstanceArrow.updatePins()
assert(festergutPin.shown and festergutPin.boss.name == "Deathbringer Saurfang", "pins are reused for the floor shown")
assert(festergutPin.calls.SetAlpha[1] < 1, "a killed boss's pin should be faded")
assert(not valithriaPin.shown, "pins left over from another floor should hide")
CreateFrame, WorldMapButton, GetCurrentMapAreaID, GetCurrentMapDungeonLevel = nil, nil, nil, nil

-- A boss friendly to the player (state 2) is passed by: Uldaman's Lost Dwarves for the Alliance, whose
-- encounter can never end for them.
receive("BOSS 0 2 6906 -207.7 266.1 -46.4 The Lost Dwarves")
receive("BOSS 1 0 7228 -237.5 307.5 -46.7 Ironaya")
receive("BOSSEND 70 0 2")
assert(session.bosses[1].friendly and not session.bosses[1].done, "state 2 should mark a friendly boss, not a killed one")
assert(InstanceArrow.getTarget().name == "Ironaya", "the arrow should pass a friendly boss by")
receive("BOSS 0 2 6906 -207.7 266.1 -46.4 The Lost Dwarves")
receive("BOSS 1 1 7228 -237.5 307.5 -46.7 Ironaya")
receive("BOSSEND 70 0 2")
assert(not InstanceArrow.getTarget(), "with only a friendly boss left there is nothing to point at")

-- Combat ending asks again which bosses are done.
local beforeCombat = #sent
InstanceArrow.onCombatEnded()
assert(sent[#sent] == "BOSSES" and #sent == beforeCombat + 1, "leaving combat should refresh the bosses")

-- `/aq dungeon` off stops the stream; on starts it again.
addon:SetInstanceArrowEnabled(false)
assert(sent[#sent] == "POS 0", "turning the arrow off should stop the position stream")
addon:SetInstanceArrowEnabled(true)
assert(sent[#sent] == "BOSSES", "turning it on should ask again")

-- Leaving the instance stops the stream and forgets the bosses.
inInstance, instanceType = false, "none"
InstanceArrow.onZoneChanged("PLAYER_ENTERING_WORLD")
assert(sent[#sent] == "POS 0", "leaving should stop the position stream")
assert(#session.bosses == 0 and not session.position, "leaving should forget the instance")
local afterLeaving = #sent
InstanceArrow.onZoneChanged("ZONE_CHANGED_NEW_AREA")
assert(#sent == afterLeaving, "outside instances nothing more is sent")

-- A battleground is not a dungeon.
inInstance, instanceType = true, "pvp"
InstanceArrow.onZoneChanged("PLAYER_ENTERING_WORLD")
assert(#sent == afterLeaving, "battlegrounds do not use the dungeon arrow")

-- `/aq dungeon status` explains.
local beforeStatus = #printed
addon:ExplainInstanceArrow()
assert(printed[beforeStatus + 1]:find("mod%-coordinates on the server: yes %(protocol 1, POS,WHERE,BOSSES%)"),
	"status should say that the module answered")

-- Where the client knows the player's position itself (a dungeon map: Wrath, or the WDM patch), the dungeon arrow stays
-- hidden and the server sends no position stream; the bosses are still asked for, for the map pins.
local clientX, clientY, mapOpen, now, mapMoves = 0.42, 0.55, false, 100, 0
SetMapToCurrentZone = function() mapMoves = mapMoves + 1 end
GetPlayerMapPosition = function() return clientX, clientY end
-- An instance's map reads as continent -1 (the shared position read in Waypoints.lua).
GetCurrentMapContinent, GetCurrentMapZone = function() return -1 end, function() return 0 end
WorldMapFrame = {IsShown = function() return mapOpen end}
GetTime = function() return now end
inInstance, instanceType = true, "raid"
sent = {}
InstanceArrow.onZoneChanged("PLAYER_ENTERING_WORLD")
assert(table.concat(sent, "|") == "BOSSES", "with a map position only the bosses are asked for: " .. table.concat(sent, "|"))
receive("POS 631 4812 4812 -358.3 2209.6 42.3 3.2 1 39.12 55.02 604 1")
receive("BOSS 0 0 36612 -401.4 2211.1 42.1 Lord Marrowgar")
receive("BOSSEND 631 0 1")
assert(not InstanceArrow.isActive(), "the world arrow guides where the client has a map position")
assert(InstanceArrow.getTarget().name == "Lord Marrowgar", "the bosses are still known, for the pins")
local beforeMapStatus = #printed
addon:ExplainInstanceArrow()
assert(printed[beforeMapStatus + 2]:find("client has a map position"), "status should say why the arrow is hidden")

-- Into a part of the instance with no map position (0,0): the dungeon arrow takes over and the stream starts.
sent = {}
clientX, clientY, now = 0, 0, now + 3
InstanceArrow.onUpdate()
assert(InstanceArrow.isActive(), "without a map position the dungeon arrow takes over")
assert(table.concat(sent, "|") == "POS 250|WHERE", "the position stream should start: " .. table.concat(sent, "|"))
-- With the world map open the position is not read (that would move the map), so nothing changes.
local movesBefore = mapMoves
clientX, clientY, mapOpen, now = 0.42, 0.55, true, now + 3
InstanceArrow.onUpdate()
assert(mapMoves == movesBefore and InstanceArrow.isActive(), "an open world map should not be moved by the check")
-- Back on the map: the stream stops and the world arrow guides again.
mapOpen, now = false, now + 3
InstanceArrow.onUpdate()
assert(not InstanceArrow.isActive() and sent[#sent] == "POS 0", "back on the map the stream should stop")
SetMapToCurrentZone, GetPlayerMapPosition, WorldMapFrame = nil, nil, nil
GetCurrentMapContinent, GetCurrentMapZone = nil, nil

-- A client without the addon message API is left alone.
SendAddonMessage = nil
inInstance, instanceType = true, "raid"
InstanceArrow.onZoneChanged("PLAYER_ENTERING_WORLD")

print("PASS: the dungeon arrow follows mod-coordinates' position and bosses")
