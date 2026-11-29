"""Check that every guide quest with a quest tool sets it as the task's useItemId.

A quest tool is an equippable item with a Use effect that the quest giver hands over to use on the
quest's objectives, such as Morbent's Bane for Morbent Fel (ServerData.quest_tools). With useItemId the
tracker shows a Use button and the gear advisor keeps the tool on while the quest is active; without
it the advisor suggests swapping the tool out mid-quest. Exits with status 1 when one is missing.

Usage (from the AzerothQuest root):
    python -I tools/guides/check_quest_tools.py <azerothcore root> <dbc dir>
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
			if type(task) == "table" and task.questId then
				print(("%s\t%d\t%d\t%d\t%s"):format(guideId, index, task.questId, task.useItemId or 0, task.text))
			end
		end
	end
end'''], capture_output=True, text=True, check=True).stdout
rows = [line.split("\t", 4) for line in dump.splitlines() if line.strip()]
tools = server.quest_tools({int(row[2]) for row in rows})

checked, findings = 0, []
for guide, step, quest, use_item, text in rows:
    tool = tools.get(int(quest))
    if not tool:
        continue
    checked += 1
    if int(use_item) != tool[0]:
        findings.append("%s step %s: %s should have useItemId = %d (%s)" % (guide, step, text, tool[0], tool[1]))
print("Checked %d guide quests with a quest tool" % checked)
print("Quest tools missing from useItemId: %d" % len(findings))
for finding in findings:
    print("  - " + finding)
sys.exit(1 if findings else 0)
