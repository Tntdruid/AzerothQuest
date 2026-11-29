local addon = AzerothQuest
if not addon then return end

local Group = {}
addon.Group = Group

-- Playing five characters together, one of them would miss a quest the others had and fall behind. The
-- tracker names the party members without a quest in their log (IsUnitOnQuest), and shift-click or /aq share
-- shares it. Their objective progress is not known: that would need the addon to talk between the characters.

local function partyUnits()
	local units = {}
	local count = GetNumPartyMembers and GetNumPartyMembers() or 0
	for index = 1, count do
		local unit = "party" .. index
		if not UnitExists or UnitExists(unit) then
			units[#units + 1] = unit
		end
	end
	return units
end

local function logIndex(questId)
	local entry = questId and addon.QuestState.scanQuestLog()[questId]
	return entry and entry.index
end

-- Names of the party members who do not have the quest in their log; empty out of a party or when the
-- player does not have it either. The client only knows a member's log while it sees them: far away, or
-- with the player on a flight, IsUnitOnQuest said no and the tracker called Tntwarrior "Not in log". Only
-- members in view are judged, and none during a flight.
function Group.membersWithout(questId)
	local index = logIndex(questId)
	local names = {}
	if not index or not IsUnitOnQuest or (UnitOnTaxi and UnitOnTaxi("player")) then
		return names
	end
	for _, unit in ipairs(partyUnits()) do
		local known = (not UnitIsConnected or UnitIsConnected(unit)) and (not UnitIsVisible or UnitIsVisible(unit))
		if known and not IsUnitOnQuest(index, unit) then
			names[#names + 1] = UnitName and UnitName(unit) or unit
		end
	end
	return names
end

-- Shares a quest from the player's log with the party; false when it cannot be shared.
function Group.share(questId)
	local index = logIndex(questId)
	if not index or #partyUnits() == 0 or not (SelectQuestLogEntry and QuestLogPushQuest) then
		return false
	end
	SelectQuestLogEntry(index)
	if GetQuestLogPushable and not GetQuestLogPushable() then
		return false
	end
	QuestLogPushQuest()
	return true
end

-- /aq share: every quest in the log that someone in the party lacks. Returns the titles shared.
function Group.shareMissing()
	local shared = {}
	for questId, entry in pairs(addon.QuestState.scanQuestLog()) do
		if #Group.membersWithout(questId) > 0 and Group.share(questId) then
			shared[#shared + 1] = entry.title
		end
	end
	table.sort(shared)
	return shared
end
