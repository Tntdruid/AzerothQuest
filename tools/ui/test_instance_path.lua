-- The dungeon arrow pointed straight at the next boss, through walls and floors. With mod-coordinates' PATH (the
-- server's mmaps) it follows the walking path corner by corner, counts the distance along it, and asks again when
-- the target changes or the player leaves the path.
local root = arg[1] or "."
LibStub = function(library)
	if library == "AceAddon-3.0" then return {NewAddon = function() return {} end} end
	return {}
end
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.state.db = {instanceArrow = true}
local InstanceArrow = addon.InstanceArrow
local session = InstanceArrow.session
local sent = {}
SendAddonMessage = function(_, message) sent[#sent + 1] = message end
UnitName = function() return "Tester" end
IsInInstance = function() return true, "party" end
local now = 100
GetTime = function() return now end
local function receive(message) InstanceArrow.onAddonMessage("AQCOORD", message, "WHISPER", "Tester") end

InstanceArrow.onZoneChanged("PLAYER_ENTERING_WORLD")
receive("HELLO 2 POS,WHERE,BOSSES,PATH")
receive("BOSS 0 0 644 100.0 0.0 10.0 Boss Behind The Wall")
receive("BOSSEND 36 0 1")
sent = {}
receive("POS 36 1581 1581 0.0 0.0 10.0 0.000 1 - -")
local asked = sent[#sent]
assert(asked and asked:find("^PATH 100%.0 0%.0 10%.0"), "the path to the boss is asked for: " .. tostring(asked))
-- Around the wall: north, east, back south to the boss.
receive("PATHPT 0 0.0 40.0 10.0")
receive("PATHPT 1 100.0 40.0 10.0")
receive("PATHPT 2 100.0 0.0 10.0")
receive("PATHEND 3 ok")
local target = InstanceArrow.getArrowTarget()
assert(target.x == 0 and target.y == 40, "the arrow points at the first corner, not through the wall")
assert(math.abs(target.pathDistance - 180) < 0.1, "the distance along the path: " .. target.pathDistance)
-- At the first corner: on to the second.
receive("POS 36 1581 1581 2.0 39.0 10.0 0.000 1 - -")
target = InstanceArrow.getArrowTarget()
assert(target.x == 100 and target.y == 40, "past the first corner, the second")
-- Far off the path: asked for again after the interval, not at once.
sent = {}
receive("POS 36 1581 1581 50.0 -60.0 10.0 0.000 1 - -")
assert(#sent == 0, "not again within " .. "two seconds")
now = now + 3
receive("POS 36 1581 1581 50.0 -61.0 10.0 0.000 1 - -")
assert(sent[#sent] and sent[#sent]:find("^PATH "), "off the path: asked for again")
-- No path found: straight at the boss, as before.
receive("PATHEND 0 none")
target = InstanceArrow.getArrowTarget()
assert(target.name == "Boss Behind The Wall" and target.x == 100 and not target.pathDistance, "no path: straight on")
-- A server without PATH is never asked.
session.serverFeatures = "POS,WHERE,BOSSES"
session.path = nil
sent = {}
now = now + 10
receive("POS 36 1581 1581 0.0 0.0 10.0 0.000 1 - -")
for _, message in ipairs(sent) do assert(not message:find("^PATH"), "no PATH without the feature") end
-- The guide's own destination inside the instance, found by name (FIND): Marshal Windsor for A Crumpled Up Note came
-- before the bosses; the world arrow only pointed at the entrance.
session.serverFeatures = "POS,WHERE,BOSSES,PATH,FIND"
sent = {}
InstanceArrow.setGuideDestination({text = "Marshal Windsor (inside Blackrock Depths)",
	title = "Marshal Windsor (inside Blackrock Depths) - Turn in: A Crumpled Up Note"})
assert(sent[#sent] == "FIND Marshal Windsor", "the server is asked where he stands: " .. tostring(sent[#sent]))
assert(InstanceArrow.isActive(), "inside with mod-coordinates the dungeon arrow takes over")
receive("FOUND 30.0 -20.0 5.0 Marshal Windsor")
local final = InstanceArrow.getFinalTarget()
assert(final.guide and final.x == 30 and final.name == "Marshal Windsor - Turn in: A Crumpled Up Note",
	"the guide's destination first: " .. tostring(final.name))
sent = {}
InstanceArrow.setGuideDestination({text = "Marshal Windsor (inside Blackrock Depths)", title = "Marshal Windsor"})
assert(#sent == 0, "asked once per destination")
InstanceArrow.setGuideDestination({text = "Lothos Riftwaker", title = "Lothos Riftwaker - Pick up"})
receive("NOTFOUND Lothos Riftwaker")
assert(InstanceArrow.getFinalTarget().name == "Boss Behind The Wall", "not on this map: the bosses as before")
print("PASS: the dungeon arrow follows the walking path from mod-coordinates")
