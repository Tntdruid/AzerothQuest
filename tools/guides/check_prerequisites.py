"""Compare every guide task's prerequisites with the server's own rules.

The server unlocks a quest the way Player::SatisfyQuestPreviousQuest does (ServerData.quest_prerequisites):
PrevQuestID plus every quest whose NextQuestID points here, any one of them unless they share a negative
ExclusiveGroup; a negative PrevQuestID is an active parent. check_quest_chains.lua only sees one previous quest
per zones/*.csv row, so it called The New Frontier's "any of 1015, 1019, 1047" unverified although the server
has exactly that.

The conditions table (source type 19) gates some quests too: Seeds of Chaos needs one of three quests rewarded.

Reported, and exit status 1:
- a prerequisite neither the server nor Questie has: the guide hides a quest the player can already take;
- all of several quests required where the server needs any one of them.
Listed for review only:
- prerequisites only Questie has. Northrend quest givers often stand in a phase that opens after another quest,
  which Questie records and the quest tables do not; dropping such a wait could send the player to an NPC
  that is not there yet;
- server prerequisites the guide leaves out (it may show a quest the server still refuses; FinalizeGuides and
  the step order often cover them).

Usage (from the AzerothQuest root):
    python -I tools/guides/check_prerequisites.py <azerothcore root> <dbc dir> [QuestieAzeroth root]
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from azerothcore_data import ServerData  # noqa: E402

# Reviewed: the guide waits on purpose for a quest the server does not require.
EXCEPTIONS = {
    2159: "Dolanaar Delivery: taken last in Shadowglen, after Crown of the Earth (921), by request",
}

QUESTIE = sys.argv[3] if len(sys.argv) > 3 else \
    "C:/Games/World of Warcraft Min Server/Interface/AddOns/QuestieAzeroth"

dump = subprocess.run(["lua", "-e", r'''
local questieRoot = os.getenv("AQ_QUESTIE")
local questie = {}
if questieRoot and io.open(questieRoot .. "/Database/Wotlk/wotlkQuestDB.lua") then
	local questieDB = {}
	QuestieLoader = {ImportModule = function() return questieDB end}
	assert(loadfile(questieRoot .. "/Database/Wotlk/wotlkQuestDB.lua"))()
	questie = assert((loadstring or load)(questieDB.questData))()
end
-- Questie's preQuestGroup (12) and preQuestSingle (13), flattened.
local function questiePrevious(id)
	local found = {}
	local function add(value)
		if type(value) == "number" and value > 0 then found[#found + 1] = value
		elseif type(value) == "table" then for _, v in pairs(value) do add(v) end end
	end
	local quest = questie[id]
	if quest then add(quest[12]); add(quest[13]) end
	return table.concat(found, ",")
end
LibStub = function(l) if l == "AceAddon-3.0" then return {NewAddon = function() return {} end} end return {} end
dofile("tools/load_addon.lua")(".")
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(f))() end
end
-- As the game runs it: FinalizeGuides adds the server's prerequisites a task leaves out (QUEST_PREREQUISITES).
AzerothQuest:FinalizeGuides()
local function list(t) local r = {} for _, v in ipairs(t or {}) do r[#r + 1] = v end return table.concat(r, ",") end
local ids = {}
for id in pairs(AzerothQuest.guides) do ids[#ids + 1] = id end
table.sort(ids)
for _, id in ipairs(ids) do
	for index, step in ipairs(AzerothQuest.guides[id].steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId then
				print(table.concat({id, index, step.zone or "?", task.questId, task.text or "",
					list(task.prerequisiteQuestIds), list(task.prerequisiteQuestAnyIds), list(task.activeParentQuestIds),
					questiePrevious(task.questId)}, "\t"))
			end
		end
	end
end'''], capture_output=True, text=True, encoding="utf-8", check=True,
    env=dict(os.environ, AQ_QUESTIE=QUESTIE.replace("\\", "/"))).stdout

server = ServerData(sys.argv[1], sys.argv[2])
links = {int(row["ID"]): row for row in server.rows("quest_template_addon")}


def ids(text):
    return {int(value) for value in text.split(",") if value}


findings, questie_only, missing, seen, checked = [], [], [], set(), 0
for line in dump.splitlines():
    guide, step, zone, quest, text, required, any_of, active, questie = line.split("\t")
    quest = int(quest)
    required, any_of, active = ids(required), ids(any_of), ids(active)
    key = (quest, frozenset(required), frozenset(any_of), frozenset(active))
    if key in seen:
        continue
    seen.add(key)
    checked += 1
    server_required, server_any, server_active = (set(group) for group in server.quest_prerequisites(links, quest))
    # The conditions table gates some quests too (Seeds of Chaos, Opening the Backdoor).
    conditions = server.quest_conditions().get(quest, [])
    known = server_required | server_any | server_active | {q for group in conditions for q in group}
    where = "%s step %s (%s): %s" % (guide, step, zone, text)
    extra = (required | any_of | active) - known
    if extra - ids(questie) and quest not in EXCEPTIONS:
        findings.append("%s waits for %s, which neither the server nor Questie requires"
                        % (where, sorted(extra - ids(questie))))
    if extra & ids(questie):
        questie_only.append("%s waits for %s (Questie only)" % (where, sorted(extra & ids(questie))))
    if len(server_any) > 1 and len(required & server_any) > 1 and quest not in EXCEPTIONS:
        findings.append("%s requires all of %s; the server needs any one of %s"
                        % (where, sorted(required & server_any), sorted(server_any)))
    # "Any of" one quest is the same as requiring it (Icecrown's quest data lists its chain links that way).
    must = required | (any_of if len(any_of) == 1 else set())
    left_out = (server_required - must) | (server_active - active - must)
    if server_any and not (any_of & server_any or required & server_any):
        left_out |= server_any
    waited = required | any_of | active
    if conditions and not any(group <= waited for group in conditions):
        left_out |= conditions[0] - waited  # A Tale of Valor: the conditions table needs 13139
    if left_out:
        missing.append("%s: server also needs %s" % (where, sorted(left_out)))

print("Checked %d guide tasks' prerequisites against the server" % checked)
print("Guide prerequisites neither the server nor Questie has: %d" % len(findings))
for finding in findings:
    print("  - " + finding)
print("Guide prerequisites only Questie has (review): %d" % len(questie_only))
for line in questie_only:
    print("  - " + line)
print("Server prerequisites the guide leaves out (review): %d" % len(missing))
for line in missing:
    print("  - " + line)
sys.exit(1 if findings else 0)
