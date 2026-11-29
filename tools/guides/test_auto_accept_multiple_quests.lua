local root = assert(arg[1], "addon root required")

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

UnitRace = function() return "Night Elf", "NightElf" end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitLevel = function() return 20 end
GetNumQuestLogEntries = function() return 0 end
GetQuestLogTitle = function() return nil end
addon.Print = function() end

state.db = {
	autoAcceptQuests = true, autoTurnInNoItems = true,
	completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
}
state.activeGuideId = "test"
state.activeGuide = {steps = {{tasks = {
	{questId = 994, text = "Escape Through Force (994)", manualChoice = true},
	{questId = 995, text = "Escape Through Stealth (995)", manualChoice = true},
	{questId = 9672, text = "The Bloodcurse Legacy (9672)", manualChoice = true},
	{questId = 9751, text = "The Bloodcurse Legacy (9751)", manualChoice = true},
	{questId = 1001, text = "Regular guide quest (1001)"},
	{questId = 174, text = "Look to the Stars (1) (174)"},
}}}}

-- Gossip lists: the first matching guide quest is selected; player choices never are.
local gossipQuests, selectedGossip
GetNumGossipAvailableQuests = function() return #gossipQuests end
GetGossipAvailableQuests = function()
	local values = {}
	for _, title in ipairs(gossipQuests) do
		for _, value in ipairs({title, 10, false, 0, false, false, false}) do values[#values + 1] = value end
	end
	return (table.unpack or unpack)(values)
end
SelectGossipAvailableQuest = function(index) selectedGossip = index end
local function gossip(titles)
	gossipQuests, selectedGossip = titles, nil
	addon:OnGossipShow()
	return selectedGossip
end
assert(gossip({"Other quest", "Regular guide quest"}) == 2,
	"auto-accept should select a matching guide quest after an unrelated gossip quest")
assert(gossip({"Look to the Stars"}) == 1, "numbered guide task titles should match the in-game quest title")
for _, title in ipairs({"Escape Through Force", "Escape Through Stealth", "The Bloodcurse Legacy"}) do
	assert(gossip({title}) == nil, ("auto-accept must not choose %s for the player"):format(title))
end
state.db.autoAcceptQuests = false
assert(gossip({"Regular guide quest"}) == nil, "auto-accept must respect its setting")
state.db.autoAcceptQuests = true

-- Accepting a quest retries both quest lists, so several guide quests are taken in a row.
local greetingSelected
GetNumAvailableQuests = function() return 1 end
GetAvailableTitle = function() return "Regular guide quest" end
SelectAvailableQuest = function(index) greetingSelected = index end
gossipQuests, selectedGossip = {"Regular guide quest"}, nil
addon:OnQuestAccepted()
assert(greetingSelected == 1 and selectedGossip == 1,
	"accepting a quest should retry the quest-greeting and gossip lists")

-- Item-free auto-turn-in only completes quests without any item reward.
local turnedIn, choices, rewards = false, 0, 0
GetNumQuestChoices = function() return choices end
GetNumQuestRewards = function() return rewards end
GetQuestReward = function() turnedIn = true end
addon:OnQuestComplete()
assert(turnedIn, "eligible quests should be completed automatically")
for _, reward in ipairs({{1, 0}, {0, 1}}) do
	turnedIn, choices, rewards = false, reward[1], reward[2]
	addon:OnQuestComplete()
	assert(not turnedIn, "quests with item rewards should not be auto-turned in")
end
choices, rewards = 0, 0
addon:SlashCommand("autoturnin")
turnedIn = false
addon:OnQuestComplete()
assert(not state.db.autoTurnInNoItems and not turnedIn, "/aq autoturnin should toggle item-free auto-turn-in")

-- Guide quest auto-turn-in: "Regular guide quest" is complete in the quest log.
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "Regular guide quest", 10, nil, 0, nil, nil, 1, nil, 1001 end
state.db.autoTurnInNoItems = false
local activeQuests, selectedActive = {}, nil
GetGossipActiveQuests = function()
	local values = {}
	for _, title in ipairs(activeQuests) do
		for _, value in ipairs({title, 10, false, true}) do values[#values + 1] = value end
	end
	return (table.unpack or unpack)(values)
end
SelectGossipActiveQuest = function(index) selectedActive = index end
local function gossipWithTurnIns(active, available)
	activeQuests, gossipQuests, selectedActive, selectedGossip = active, available, nil, nil
	addon:OnGossipShow()
	return selectedActive, selectedGossip
end

state.db.autoTurnInQuests = false
local active, available = gossipWithTurnIns({"Regular guide quest"}, {"Look to the Stars"})
assert(not active and available == 1, "without the setting, ready quests are left for the player")
addon:SlashCommand("turnin")
assert(state.db.autoTurnInQuests, "/aq turnin should enable guide quest auto-turn-in")
active, available = gossipWithTurnIns({"Unrelated quest", "Regular guide quest"}, {"Look to the Stars"})
assert(active == 2 and not available, "a ready guide quest is handed in before new quests are accepted")
active, available = gossipWithTurnIns({"Unrelated quest"}, {"Look to the Stars"})
assert(not active and available == 1, "quests that are not guide quests are never handed in")

local greetingActive
GetNumActiveQuests = function() return 1 end
GetActiveTitle = function() return "Regular guide quest" end
SelectActiveQuest = function(index) greetingActive = index end
greetingSelected = nil
addon:OnQuestGreeting()
assert(greetingActive == 1 and not greetingSelected, "the quest greeting hands in ready guide quests first")

local completed, titleText = false, "Regular guide quest"
GetTitleText = function() return titleText end
IsQuestCompletable = function() return true end
CompleteQuest = function() completed = true end
addon:OnQuestProgress()
assert(completed, "the Continue page of a ready guide quest should be clicked automatically")
completed, titleText = false, "Unrelated quest"
addon:OnQuestProgress()
assert(not completed, "only guide quests are continued automatically")

titleText = "Regular guide quest"
local rewardChoice
GetQuestReward = function(choice) turnedIn, rewardChoice = true, choice end
for _, case in ipairs({{0, true, nil}, {1, true, 1}, {3, false, nil}}) do
	turnedIn, rewardChoice, choices, rewards = false, nil, case[1], 1
	addon:OnQuestComplete()
	assert(turnedIn == case[2] and rewardChoice == case[3],
		("a guide quest with %d reward choices: completed=%s"):format(case[1], tostring(turnedIn)))
end

local coreFile = assert(io.open(root .. "/Core.lua", "rb"))
local core = coreFile:read("*a")
coreFile:close()
for _, event in ipairs({'"QUEST_ACCEPTED", "OnQuestAccepted"', '"QUEST_PROGRESS", "OnQuestProgress"',
	'"QUEST_COMPLETE", "OnQuestComplete"'}) do
	assert(core:find("self:RegisterEvent(" .. event .. ")", 1, true), "missing event registration " .. event)
end

print("PASS: auto-accept and item-free auto-turn-in guards")
