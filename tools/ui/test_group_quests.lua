-- Playing five characters together, one of them would miss a quest. The tracker names the party members
-- without a quest in their log, shift-click shares it, and /aq share shares every quest someone lacks.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

local function newFrame(parent)
	local frame = {children = {}, height = 12, shown = false, scripts = {}}
	if parent and parent.children then table.insert(parent.children, frame) end
	return setmetatable(frame, {__index = function(_, method)
		if not method:match("^%u") then return nil end
		return function(self, value, handler)
			if method == "Show" then self.shown = true
			elseif method == "Hide" then self.shown = false
			elseif method == "IsShown" then return self.shown
			elseif method == "SetHeight" then self.height = value
			elseif method == "GetHeight" or method == "GetStringHeight" then return self.height
			elseif method == "SetText" then self.value = value
			elseif method == "GetText" then return self.value
			elseif method == "SetScript" then self.scripts[value] = handler
			elseif method == "CreateFontString" or method == "CreateTexture" then return newFrame(self)
			end
		end
	end})
end
CreateFrame = function(_, name, parent)
	local frame = newFrame(parent)
	if name then _G[name] = frame end
	return frame
end
UIParent, GameTooltip = newFrame(), newFrame()
InCombatLockdown = function() return false end
SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0.5, 0.5 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Westfall" end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitLevel = function() return 12 end
GetRealZoneText = function() return "Westfall" end
GetQuestLogTitle = function() return "Westfall Stew", 13, nil, 0, nil, nil, nil, nil, 38 end
GetNumQuestLogEntries = function() return 1 end
GetNumQuestLeaderBoards = function() return 0 end

local party = {party1 = "Tntmage", party2 = "Tntpriest"}
local onQuest = {party1 = true}
GetNumPartyMembers = function() return 2 end
UnitExists = function(unit) return party[unit] ~= nil end
UnitName = function(unit) return party[unit] end
IsUnitOnQuest = function(index, unit) return index == 1 and onQuest[unit] and 1 or nil end
local pushed = 0
SelectQuestLogEntry = function() end
GetQuestLogPushable = function() return 1 end
QuestLogPushQuest = function() pushed = pushed + 1 end
IsShiftKeyDown = function() return true end
addon.Print = function() end

state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}, trackerFull = true}
local function place(text) return {continent = 2, mapZone = "Westfall", text = text, x = 56, y = 30} end
state.activeGuideId, state.activeGuide = "test", {steps = {
	{zone = "Westfall", questIds = {38}, tasks = {{questId = 38, text = "Westfall Stew (38)", minLevel = 9,
		pickupWaypoint = place("Salma Saldean"), objectiveWaypoint = place("Murlocs"), turninWaypoint = place("Salma Saldean")}}},
}}
state.currentStep = 1

local missing = addon.Group.membersWithout(38)
assert(#missing == 1 and missing[1] == "Tntpriest", "the party member without the quest is named")

addon.Tracker.update()
local row
for _, candidate in ipairs(addon.Tracker.createTracker().rows) do
	if candidate.shown and (candidate.text.value or ""):find("Westfall Stew", 1, true) then row = candidate end
end
assert(row and row.text.value:find("Not in log: Tntpriest (shift-click to share)", 1, true),
	"the tracker says who lacks the quest: " .. tostring(row and row.text.value))
row.scripts.OnClick(row)
assert(pushed == 1, "shift-click shares the quest")
-- Alt-click shows the quest chain, also with Shift held: it shared the quest instead.
local shown
local realShow = addon.QuestChains.show
addon.QuestChains.show = function(questId) shown = questId end
IsAltKeyDown = function() return true end
row.scripts.OnClick(row)
assert(shown == 38 and pushed == 1, "alt-click shows the chain, it does not share")
IsAltKeyDown = function() return false end
-- Right-click shows it too, with no modifier needed: the game reported Shift down and Alt up for one player's Alt-click.
shown = nil
row.scripts.OnClick(row, "RightButton")
assert(shown == 38 and pushed == 1, "right-click shows the chain, it does not share")
addon.QuestChains.show = realShow

assert(#addon.Group.shareMissing() == 1 and pushed == 2, "/aq share shares what someone lacks")

-- The client only knows a member's log while it sees them: far away or offline is not "not in log".
local visible, connected = {party1 = true, party2 = false}, {party1 = true, party2 = true}
UnitIsVisible = function(unit) return visible[unit] end
UnitIsConnected = function(unit) return connected[unit] end
assert(#addon.Group.membersWithout(38) == 0, "a member out of view is not called out")
visible.party2, connected.party2 = true, false
assert(#addon.Group.membersWithout(38) == 0, "nor one who is offline")
connected.party2 = true
UnitOnTaxi = function() return true end
assert(#addon.Group.membersWithout(38) == 0, "nor anyone while the player is on a flight")
UnitOnTaxi = function() return false end
assert(#addon.Group.membersWithout(38) == 1, "in view and on the ground the member is called out again")
onQuest.party2 = true
assert(#addon.Group.membersWithout(38) == 0 and #addon.Group.shareMissing() == 0,
	"with everyone on it there is nothing to share")
GetNumPartyMembers = function() return 0 end
assert(not addon.Group.share(38), "out of a party nothing is shared")

print("PASS: the tracker names party members without a quest, and shares it")
