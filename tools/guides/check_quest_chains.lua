local questieRoot = assert(arg[1],
	"Usage: lua tools/guides/check_quest_chains.lua <QuestieAzeroth root> (run from the AzerothQuest root)")
questieRoot = questieRoot:gsub("\\", "/"):gsub("/$", "")

local function readQuestieData()
	local questieDB = {}
	QuestieLoader = {
		ImportModule = function(_, moduleName)
			assert(moduleName == "QuestieDB", "unexpected Questie module: " .. tostring(moduleName))
			return questieDB
		end,
	}
	assert(loadfile(questieRoot .. "/Database/Wotlk/wotlkQuestDB.lua"))()
	return assert((loadstring or load)(questieDB.questData))()
end

local questieQuests = readQuestieData()

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

dofile("tools/load_addon.lua")(".")
local addon = AzerothQuest
local toc = assert(io.open("AzerothQuest.toc", "r"))
for line in toc:lines() do
	local guideFile = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if guideFile then assert(loadfile(guideFile))() end
end
toc:close()
-- The guide as the game runs it: FinalizeGuides moves quests into return steps and after the step of their
-- prerequisite, which is the order a player sees.
addon:FinalizeGuides()

local function parseCsvLine(line)
	local fields, field = {}, {}
	local quoted = false
	local index = 1
	while index <= #line do
		local character = line:sub(index, index)
		if character == '"' then
			if quoted and line:sub(index + 1, index + 1) == '"' then
				field[#field + 1] = '"'
				index = index + 1
			else
				quoted = not quoted
			end
		elseif character == ";" and not quoted then
			fields[#fields + 1] = table.concat(field)
			field = {}
		else
			field[#field + 1] = character
		end
		index = index + 1
	end
	fields[#fields + 1] = table.concat(field)
	return fields
end

-- Quests without a zones/*.csv row whose Questie prerequisites the server does not enforce.
-- Verified in AzerothCore quest_template_addon (PrevQuestID 0, no NextQuestID link) and conditions.
local serverWithoutPrerequisites = {
	[2206] = "2205 Seek out SI: 7 is its breadcrumb",
	[2242] = "2241 The Apple Falls is its breadcrumb",
	[9513] = "no server link to 9506 A Small Start",
	[9523] = "no server link to 9506 A Small Start",
	[9564] = "item-started; no server link to 9538 Learning the Language",
}

local function readServerChains()
	local command = package.config:sub(1, 1) == "\\"
		and "dir /b zones\\*.csv"
		or "find zones -maxdepth 1 -type f -name '*.csv' -printf '%f\\n'"
	local listing = assert(io.popen(command), "could not enumerate zones/*.csv")
	local chains, csvCount, rowCount = {}, 0, 0
	for filename in listing:lines() do
		csvCount = csvCount + 1
		local file = assert(io.open("zones/" .. filename, "r"), "could not read zones/" .. filename)
		file:read("*l")
		for line in file:lines() do
			local fields = parseCsvLine(line)
			local questId, previousId = tonumber(fields[4]), tonumber(fields[6])
			if questId and previousId then
				rowCount = rowCount + 1
				local chain = chains[questId]
				if not chain then
					chain = {previous = {}, alternatePrevious = {}}
					chains[questId] = chain
				end
				if previousId > 0 then
					chain.previous[previousId] = true
				elseif previousId < 0 then
					chain.alternatePrevious[-previousId] = true
				end
			end
		end
		file:close()
	end
	local _, reason, code = listing:close()
	assert(code == 0, "failed to enumerate zones/*.csv: " .. tostring(reason))
	return chains, csvCount, rowCount
end

local serverChains, csvCount, serverRowCount = readServerChains()


local function racesOverlap(first, second)
	if not first or not second then return true end
	for _, race in ipairs(first) do
		for _, other in ipairs(second) do
			if race == other then return true end
		end
	end
	return false
end

local function addIds(target, values)
	if type(values) == "number" then
		if values > 0 then target[values] = true end
	elseif type(values) == "table" then
		for _, value in pairs(values) do addIds(target, value) end
	end
end

local function asSortedList(values)
	local result = {}
	for value in pairs(values) do result[#result + 1] = value end
	table.sort(result)
	return result
end

local function listText(values)
	local sorted = asSortedList(values)
	for index, value in ipairs(sorted) do sorted[index] = tostring(value) end
	return table.concat(sorted, ", ")
end

local routeTasks, routeCount, stepCount = {}, 0, 0
for guideId, guide in pairs(addon.guides) do
	for stepIndex, step in ipairs(guide.steps or {}) do
		stepCount = stepCount + 1
		local stepPrerequisites = {}
		addIds(stepPrerequisites, step.prerequisiteQuestIds)
		addIds(stepPrerequisites, step.prerequisiteQuestAnyIds)
		for taskIndex, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				local questIds = {}
				addIds(questIds, task.questId)
				addIds(questIds, task.questIds)
				for questId in pairs(questIds) do
					local taskPrerequisites = {}
					addIds(taskPrerequisites, task.prerequisiteQuestIds)
					addIds(taskPrerequisites, task.prerequisiteQuestAnyIds)
					local entry = {
						guideId = guideId,
						stepIndex = stepIndex,
						taskIndex = taskIndex,
						zone = step.zone or "?",
						taskPrerequisites = taskPrerequisites,
						stepPrerequisites = stepPrerequisites,
						activeParentQuestIds = task.activeParentQuestIds,
						required = task.prerequisiteQuestIds or {},
						anyOf = task.prerequisiteQuestAnyIds or {},
						races = task.races or step.races,
					}
					if not routeTasks[questId] then routeTasks[questId] = {} end
					routeTasks[questId][#routeTasks[questId] + 1] = entry
					routeCount = routeCount + 1
				end
			end
		end
	end
end

local findings = {
	missingAuthoritative = {},
	sourceDifferences = {},
	unrouted = {},
	order = {},
	stepOrder = {},
	unavailable = {},
	activeParent = {},
}
local uniqueQuestCount = 0
for questId, entries in pairs(routeTasks) do
	uniqueQuestCount = uniqueQuestCount + 1
	local quest = questieQuests[questId]
	local chain = serverChains[questId]
	local serverPrevious = chain and chain.previous or {}
	local questiePrevious = {}
	local questieGroups = {}
	local questieParent
	if quest then
		local requiredGroups = quest[12]
		if type(requiredGroups) == "table" then
			for _, value in pairs(requiredGroups) do
				local group = {}
				addIds(group, value)
				if next(group) then questieGroups[#questieGroups + 1] = group end
			end
		end
		local alternatives = {}
		addIds(alternatives, quest[13])
		if next(alternatives) then questieGroups[#questieGroups + 1] = alternatives end
		for _, group in ipairs(questieGroups) do
			for predecessorId in pairs(group) do questiePrevious[predecessorId] = true end
		end
		if type(quest[25]) == "number" and quest[25] > 0 then questieParent = quest[25] end
	else
		findings.unavailable[#findings.unavailable + 1] = ("quest %d has no Questie entry"):format(questId)
	end

	local sourcesDiffer = false
	for predecessorId in pairs(serverPrevious) do
		if not questiePrevious[predecessorId] then sourcesDiffer = true end
	end
	for predecessorId in pairs(questiePrevious) do
		if not serverPrevious[predecessorId] then sourcesDiffer = true end
	end
	if chain and quest and sourcesDiffer then
		findings.sourceDifferences[#findings.sourceDifferences + 1] =
			("quest %d: server PrevQuestID [%s], Questie prerequisites [%s]")
				:format(questId, listText(serverPrevious), listText(questiePrevious))
	end
	local authoritativeGroups = {}
	if chain then
		if next(serverPrevious) then authoritativeGroups[#authoritativeGroups + 1] = serverPrevious end
	elseif not serverWithoutPrerequisites[questId] then
		for _, group in ipairs(questieGroups) do authoritativeGroups[#authoritativeGroups + 1] = group end
	end

	for _, entry in ipairs(entries) do
		local where = ("%s / %s / quest %d"):format(entry.guideId, entry.zone, questId)
		local modelsParent = false
		for _, parentId in ipairs(entry.activeParentQuestIds or {}) do
			if parentId == questieParent then modelsParent = true end
		end
		if questieParent and not modelsParent then
			findings.activeParent[#findings.activeParent + 1] =
				(where .. " has active parent quest " .. questieParent .. "; completion prerequisites cannot model this")
		end
		local routePrerequisites = {}
		for predecessorId in pairs(entry.taskPrerequisites) do routePrerequisites[predecessorId] = true end
		for predecessorId in pairs(entry.stepPrerequisites) do routePrerequisites[predecessorId] = true end
		for _, group in ipairs(authoritativeGroups) do
			local gateFound = false
			for predecessorId in pairs(group) do
				if routePrerequisites[predecessorId] then gateFound = true end
			end
			if not gateFound then
				local sourceName = chain and "server" or "Questie"
				findings.missingAuthoritative[#findings.missingAuthoritative + 1] =
					(where .. " is missing " .. sourceName .. " prerequisite gate(s): " .. listText(group))
			end
		end
		-- A guide prerequisite that neither source has is checked by check_prerequisites.py, which follows the
		-- server's own rules (NextQuestID groups, the conditions table): the zones/*.csv rows read here hold one
		-- previous quest each, so The New Frontier's "any of 1015, 1019, 1047" looked unverified.
		for predecessorId in pairs(routePrerequisites) do
			if not routeTasks[predecessorId] then
				findings.unrouted[#findings.unrouted + 1] =
					(where .. " prerequisite " .. predecessorId .. " is not tracked in any guide")
			end
		end
		-- Order as FinalizeGuides leaves it: the first step of this guide, for the same races, that holds a
		-- prerequisite (each required one, the earliest of "any of") must not come after the quest's step.
		local function firstStep(predecessorId)
			local first
			for _, predecessor in ipairs(routeTasks[predecessorId] or {}) do
				if predecessor.guideId == entry.guideId and racesOverlap(predecessor.races, entry.races)
					and (not first or predecessor.stepIndex < first) then
					first = predecessor.stepIndex
				end
			end
			return first
		end
		for _, predecessorId in ipairs(entry.required) do
			local first = firstStep(predecessorId)
			if first and first > entry.stepIndex then
				findings.order[#findings.order + 1] =
					(where .. " is gated by quest " .. predecessorId .. " in a later step")
			end
		end
		local firstOfAny
		for _, predecessorId in ipairs(entry.anyOf) do
			local first = firstStep(predecessorId)
			if first and (not firstOfAny or first < firstOfAny) then firstOfAny = first end
		end
		if firstOfAny and firstOfAny > entry.stepIndex then
			findings.order[#findings.order + 1] =
				(where .. " is gated by any of " .. table.concat(entry.anyOf, ", ") .. ", all in later steps")
		end
		-- A step gated by a quest of a later step waits for it as a whole (listed once per step, for review).
		if entry.taskIndex == 1 then
			for predecessorId in pairs(entry.stepPrerequisites) do
				local first = firstStep(predecessorId)
				if first and first > entry.stepIndex then
					findings.stepOrder[#findings.stepOrder + 1] = ("%s / %s (step %d) waits for quest %d of step %d")
						:format(entry.guideId, entry.zone, entry.stepIndex, predecessorId, first)
				end
			end
		end
	end
end

local function printFindings(label, items)
	print(("%s: %d"):format(label, #items))
	for _, item in ipairs(items) do print("  - " .. item) end
end

print(("Loaded %d guides, %d steps, %d quest tasks (%d unique quest IDs)")
	:format((function() local count = 0; for _ in pairs(addon.guides) do count = count + 1 end; return count end)(),
		stepCount, routeCount, uniqueQuestCount))
print(("Loaded %d server CSVs (%d rows) and %d Questie quests")
	:format(csvCount, serverRowCount, (function() local count = 0; for _ in pairs(questieQuests) do count = count + 1 end; return count end)()))
print("Negative server prev_quest_id links are not treated as required predecessors; Questie prerequisites still apply.")
printFindings("Missing authoritative prerequisite gates", findings.missingAuthoritative)
printFindings("Server / Questie prerequisite differences", findings.sourceDifferences)
printFindings("Prerequisites absent from all guides", findings.unrouted)
printFindings("Prerequisite ordering conflicts", findings.order)
printFindings("Steps waiting for a quest of a later step (review)", findings.stepOrder)
printFindings("Quest IDs absent from Questie", findings.unavailable)
printFindings("Questie active-parent requirements", findings.activeParent)

local findingCount = #findings.missingAuthoritative + #findings.sourceDifferences
	+ #findings.unrouted
	+ #findings.order + #findings.unavailable + #findings.activeParent
if findingCount > 0 then os.exit(1) end
print("PASS: all guide quest-chain prerequisites match the loaded sources")