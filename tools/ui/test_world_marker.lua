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
state.db.worldMarker = true
state.db.questTargets = true

local sent = {}
SendAddonMessage = function(prefix, message, channel, target)
	sent[#sent + 1] = {prefix = prefix, message = message, channel = channel, target = target}
end
UnitName = function() return "Tntdruid" end
GetMapZones = function(continent)
	if continent == 1 then return "Ashenvale" end
end
TomTom = {AddZWaypoint = function() return {} end, RemoveWaypoint = function() end}

-- The arrow's target goes to mod-drawestuff as a whisper to oneself.
local waypoint = {continent = 1, mapZone = "Ashenvale", text = "Quest giver", x = 42.5, y = 30}
addon:SetWaypoint(waypoint, true)
assert(#sent == 2, "the first waypoint should send the quest target setting and one marker request")
for _, request in ipairs(sent) do
	assert(request.prefix == "AQDRAW" and request.channel == "WHISPER" and request.target == "Tntdruid",
		"marker requests should be AQDRAW addon whispers to the player")
end
assert(sent[1].message == "TARGETS ON", "quest target markers should be asked for once per session")
assert(sent[2].message == "SET 42.50 30.00 Ashenvale", "the request should carry map percent and zone name")

-- The same target again is not sent twice.
addon:SetWaypoint(waypoint, true)
assert(#sent == 2, "an unchanged target should not be sent again")

-- `/aq targets` turns the quest target markers off and on.
addon:SetQuestTargetsEnabled(false)
assert(sent[#sent].message == "TARGETS OFF" and #sent == 3, "turning quest targets off should tell the server")
addon:SetQuestTargetsEnabled(true)
assert(sent[#sent].message == "TARGETS ON" and #sent == 4, "turning quest targets on should tell the server")

-- `/aq beam` off takes the marker away, and on puts it back.
addon:SetWorldMarkerEnabled(false)
assert(sent[#sent].message == "CLEAR", "turning the beam off should clear the marker")
local beforeElsewhere = #sent
addon:SetWaypoint({continent = 1, mapZone = "Ashenvale", text = "Elsewhere", x = 10, y = 10}, true)
assert(sent[#sent].message == "CLEAR" and #sent == beforeElsewhere, "with the beam off no marker should be set")
addon:SetWorldMarkerEnabled(true)
assert(sent[#sent].message == "SET 10.00 10.00 Ashenvale", "turning the beam on should mark the current target")

-- A client without the addon message API (tests, old builds) is left alone.
SendAddonMessage = nil
addon:SetWaypoint({continent = 1, mapZone = "Ashenvale", text = "Later", x = 20, y = 20}, true)

print("PASS: the arrow's target is sent to mod-drawestuff as an in-world marker")
