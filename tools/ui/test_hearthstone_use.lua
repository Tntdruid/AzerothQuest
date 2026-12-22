-- The guide said where to bind the hearthstone, never when to use it. With it ready and the inn it is bound to
-- much nearer the arrow's target, the tracker says "Hearth to Booty Bay" with a button to use it.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
addon.state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}
local bind = "Booty Bay"
GetBindLocation = function() return bind end
local bags, cooldown = 1, 0
GetItemCount = function(item) return item == 6948 and bags or 0 end
GetItemCooldown = function() return cooldown, 3600 end
GetTime = function() return 1000 end
WorldMapFrame = nil
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.5, 0.5 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Ironforge", "Stranglethorn Vale" end
GetRealZoneText = function() return "Ironforge" end
-- Yards: from Ironforge to the target 9000, from Booty Bay's inn 600.
Astrolabe = {ComputeDistance = function(_, _, zone) return zone == 1 and 9000 or 600 end}
local target = {continent = 2, mapZone = "Stranglethorn Vale", text = "Cortello's Riddle", x = 30, y = 90}
addon.Waypoints.getAutoDestination = function() return target end

local function hearth()
	local found = {}
	addon.Steps.addHearthstoneReminder(found)
	return found[1]
end
local advice = hearth()
assert(advice and advice.text:find("Hearth to Booty Bay", 1, true) and advice.useItem == "item:6948",
	"far from the target, bound near it: hearth " .. tostring(advice and advice.text))
cooldown = 900
assert(not hearth(), "on cooldown: nothing")
cooldown = 0
bags = 0
assert(not hearth(), "no hearthstone in the bags: nothing")
bags = 1
Astrolabe = {ComputeDistance = function(_, _, zone) return zone == 1 and 1200 or 600 end}
assert(not hearth(), "the target nearby: walk")
bind = "Thelsamar"
Astrolabe = {ComputeDistance = function(_, _, zone) return zone == 1 and 9000 or 8500 end}
assert(not hearth(), "bound far from the target too: nothing")
-- Inside an instance the position reads as continent -1: not another continent. In Blackrock Depths the tracker said
-- to hearth to Aerie Peak, 7670 yards from the Core Fragment inside.
bind = "Booty Bay"
Astrolabe = {ComputeDistance = function(_, _, zone) return zone == 1 and 9000 or 600 end}
assert(hearth(), "outside, far away: hearth")
GetCurrentMapContinent = function() return -1 end
AzerothQuest.Waypoints.forgetPlayerPosition() -- the position is read once per frame
assert(not hearth(), "inside an instance: nothing")
GetCurrentMapContinent = function() return 2 end
print("PASS: the tracker says when the hearthstone saves the way")
