-- In combat a tracker row holding a secure button (kill or item button) is protected: moving, showing
-- or hiding it is blocked. Re-sorting as the player reached the mobs for Costly Menace put another
-- quest on the frozen row and hid it. In combat the rows keep their order and are not touched.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

local inCombat = false
InCombatLockdown = function() return inCombat end
local blocked = {}
local function isProtected(frame)
	if frame.secure then return true end
	for _, child in ipairs(frame.children) do
		if isProtected(child) then return true end
	end
	return false
end
local PROTECTED = {Show = true, Hide = true, SetPoint = true, ClearAllPoints = true, SetHeight = true}
local function newFrame(parent, secure)
	local frame = {children = {}, secure = secure, height = 12, shown = false}
	if parent and parent.children then table.insert(parent.children, frame) end
	return setmetatable(frame, {__index = function(_, method)
		if not method:match("^%u") then
			return nil
		end
		return function(self, value)
			if PROTECTED[method] and inCombat and isProtected(self) then
				blocked[#blocked + 1] = method
				return
			end
			if method == "Show" then self.shown = true
			elseif method == "Hide" then self.shown = false
			elseif method == "IsShown" then return self.shown
			elseif method == "SetHeight" then self.height = value
			elseif method == "GetHeight" or method == "GetStringHeight" then return self.height
			elseif method == "SetText" then self.value = value
			elseif method == "GetText" then return self.value
			elseif method == "CreateFontString" or method == "CreateTexture" then return newFrame(self)
			end
		end
	end})
end
CreateFrame = function(_, name, parent, template)
	local frame = newFrame(parent, template and template:find("Secure", 1, true) ~= nil)
	if name then _G[name] = frame end
	return frame
end
UIParent = newFrame()
GameTooltip = newFrame()

SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0, 0 end
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitLevel = function() return 30 end
GetRealZoneText = function() return "Hillsbrad Foothills" end
local log = {
	{title = "Costly Menace", id = 564, objective = "Mountain Lion slain: 2/8", done = false},
	{title = "Bartolo's Yeti Fur Cloak", id = 565, objective = "Yeti Fur: 3/10", kind = "item", done = false},
}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(i) return log[i].title, 34, nil, 0, nil, nil, nil, nil, log[i].id end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function(_, i) return log[i].objective, log[i].kind or "monster", log[i].done end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}, trackerFull = true}
local function place(text) return {continent = 2, mapZone = "Hillsbrad Foothills", text = text, x = 50, y = 50} end
local costly = {questId = 564, text = "Costly Menace (564)", objectiveWaypoint = place("Mountain Lion")}
local cloak = {questId = 565, text = "Bartolo's Yeti Fur Cloak (565)", objectiveWaypoint = place("Yeti")}
state.activeGuideId, state.activeGuide = "test", {steps = {{zone = "Hillsbrad Foothills", questIds = {564, 565},
	tasks = {costly, cloak}}}}
state.currentStep = 1

local function rowTexts()
	local texts = {}
	for index, row in ipairs(addon.Tracker.createTracker().rows) do
		texts[index] = row.text.value or ""
	end
	return texts
end
addon.Tracker.update()
local before = rowTexts()
assert(before[1]:find("Costly Menace", 1, true), "Costly Menace leads before the fight:\n" .. table.concat(before, "\n"))
assert(addon.Tracker.createTracker().rows[1].markButton, "Costly Menace has a kill button")

-- The fight starts and the cloak becomes ready to turn in, which would sort it first.
inCombat = true
log[2].done = true
log[1].objective = "Mountain Lion slain: 3/8"
addon.Tracker.update()
local during = rowTexts()
assert(#blocked == 0, "no protected call in combat, got: " .. table.concat(blocked, ", "))
assert(during[1]:find("Costly Menace", 1, true) and during[1]:find("3/8", 1, true),
	"Costly Menace keeps its row and updates its progress in combat:\n" .. table.concat(during, "\n"))

-- After the fight the tracker sorts again.
inCombat = false
addon.Tracker.update()
local after = rowTexts()
assert(after[1]:find("Yeti Fur Cloak", 1, true), "after combat the ready quest comes first:\n" .. table.concat(after, "\n"))
print("PASS: the tracker keeps its rows in combat and re-sorts after it")
