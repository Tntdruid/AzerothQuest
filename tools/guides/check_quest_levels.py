"""Check each guide task's minLevel against the server's quest MinLevel.

A task minLevel above the server value keeps the quest "Later" (locked) after the player can already
take it, as happened with The Weathered Grave; one below shows it before the server offers it. A delivery keeps
the guide's minLevel, so there it must match the server: The Weathered Grave said 25 where the server needs 28.
The addon raises a task's minLevel to its quest level less QUEST_LEVEL_LEAD when loading it (red
quests wait), so the higher of the two is expected.
Exits with status 1 on any difference.

Usage (from the AzerothQuest root):
    python -I tools/guides/check_quest_levels.py <azerothcore root> <dbc dir>
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

server = ServerData(sys.argv[1], sys.argv[2])
dump = subprocess.run(["lua", "-e", r'''
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(f))() end
end
for guideId, guide in pairs(AzerothQuest.guides) do
	for index, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId and task.minLevel then
				local raised = (AzerothQuest.QUEST_LEVELS[task.questId] or 0) - AzerothQuest.QUEST_LEVEL_LEAD
				-- A delivery keeps its own minLevel (The Weathered Grave stayed at 25 while the server needs 28).
				if AzerothQuest.QUEST_DELIVERIES[task.questId] or task.noFight then
					raised = 0
				end
				-- The addon applies the raise when it finalizes the guides (the player's setting is known then).
				print(("%s\t%d\t%d\t%d\t%d\t%s"):format(guideId, index, task.questId, math.max(task.minLevel, raised), raised, task.text))
			end
		end
	end
end'''], capture_output=True, text=True, check=True).stdout
levels = {int(row["ID"]): int(row["MinLevel"]) for row in server.rows("quest_template")}

findings = []
for line in dump.splitlines():
    guide, step, quest, level, raised, text = line.split("\t", 5)
    quest, level, raised = int(quest), int(level), int(raised)
    server_level = levels.get(quest)
    # The server's MinLevel 0 means "no minimum"; guides use 1 for it.
    if server_level is not None and level != max(server_level, 1, raised) and not (server_level == 0 and level <= max(1, raised)):
        findings.append("%s step %s: %s minLevel %d, server %d" % (guide, step, text, level, server_level))
print("Guide quest levels that differ from the server: %d" % len(findings))
for finding in findings:
    print("  - " + finding)
sys.exit(1 if findings else 0)
