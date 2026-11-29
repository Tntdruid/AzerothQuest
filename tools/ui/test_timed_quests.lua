-- MacKreel's Moonshine (647) allows 15 minutes from Foggy MacKreel in Arathi to Brewmeister Bilger in
-- Southshore. Timed quests say so before they are taken, and the tracker counts down their timer.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides()

local moonshine
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 647 then
			moonshine = task
		end
	end
end
assert(moonshine and moonshine.timeLimit == 900, "MacKreel's Moonshine allows 900 seconds")
assert(moonshine.notice and moonshine.notice:find("Timed quest: 15 minutes", 1, true), "the guide says it is timed")

-- The quest log: Moonshine second, with the only running timer.
local log = {{"Some Other Quest", 500}, {"MacKreel's Moonshine", 647}}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(index) return log[index][1], 30, nil, 0, nil, nil, nil, nil, log[index][2] end
GetQuestTimers = function() return 754 end
GetQuestIndexForTimer = function(timerIndex) return timerIndex == 1 and 2 or nil end
local function equal(actual, expected, label)
	assert(actual == expected, ("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)))
end
equal(addon.QuestState.getQuestTimeLeft(647), 754, "time left on MacKreel's Moonshine")
equal(addon.QuestState.getQuestTimeLeft(500), nil, "a quest without a timer")
equal(addon.Tracker.formatTimeLeft(754), "12:34", "minutes and seconds")
equal(addon.Tracker.formatTimeLeft(18000), "5:00:00", "hours for long timers")
local text = addon.Tracker.formatTimerText("MacKreel's Moonshine {timer}", 647)
assert(text:find("12:34", 1, true) and not text:find("{timer}", 1, true), "the row shows the time left")

print("PASS: timed quests say so and count down in the tracker")
