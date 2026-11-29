local addon = AzerothQuest
if not addon then return end

-- Quest chains as a series, like Wowhead's: The Hermit to Bride of the Embalmer is fifteen quests between
-- Darkshire and Abercrombie's shack. The chain is read from the guide's prerequisites (FinalizeGuides adds the
-- server's), so it shows the order the guide follows and where each link sends the player.
local QuestChains = {}
addon.QuestChains = QuestChains

local MAX_LENGTH = 40

local indexedGuide, tasksById, followUps
local function buildIndex()
	local guide = addon.state.activeGuide
	if tasksById and indexedGuide == guide then
		return
	end
	indexedGuide, tasksById, followUps = guide, {}, {}
	local available = addon.QuestState.taskIsPlayerRaceAvailable
	for _, step in ipairs(guide and guide.steps or {}) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId and not tasksById[task.questId] and available(task) then
				tasksById[task.questId] = task
			end
		end
	end
	for questId, task in pairs(tasksById) do
		for _, prerequisite in ipairs(task.prerequisiteQuestIds or {}) do
			if tasksById[prerequisite] then
				followUps[prerequisite] = followUps[prerequisite] or {}
				table.insert(followUps[prerequisite], questId)
			end
		end
	end
	for _, list in pairs(followUps) do
		table.sort(list)
	end
end

-- The guide quests of the chain through questId, first to last, and the position of questId in it.
function QuestChains.getChain(questId)
	buildIndex()
	if not tasksById[questId] then
		return nil
	end
	local onPath = {[questId] = true}
	local first = questId
	for _ = 1, MAX_LENGTH do
		local previous
		for _, prerequisite in ipairs(tasksById[first].prerequisiteQuestIds or {}) do
			if tasksById[prerequisite] and not onPath[prerequisite] then
				previous = prerequisite
				break
			end
		end
		if not previous then
			break
		end
		onPath[previous] = true
		first = previous
	end
	local chain, position, seen = {}, nil, {}
	local current = first
	while current and not seen[current] and #chain < MAX_LENGTH do
		seen[current] = true
		chain[#chain + 1] = tasksById[current]
		if current == questId then
			position = #chain
		end
		local nextId
		for _, candidate in ipairs(followUps[current] or {}) do
			-- Toward the quest asked about while before it, then the first follow-up.
			if onPath[candidate] then
				nextId = candidate
				break
			end
			nextId = nextId or candidate
		end
		current = nextId
	end
	return chain, position
end

local function placeText(waypoint)
	if not waypoint then
		return "?"
	end
	return ("%s (%s)"):format((waypoint.text or "?"):gsub("%s*%(NPC %d+%)%s*$", ""), waypoint.mapZone or "?")
end

local function stateText(task)
	local status = addon.QuestState.getQuestTaskState(task)
	local level = UnitLevel and UnitLevel("player") or 1
	if status == "done" or status == "skipped" then
		return "|cff67d391done|r", status
	elseif status == "turnin" then
		return "|cffffd100ready to hand in|r", status
	elseif status == "active" then
		return "|cffffffffin the log|r", status
	elseif task.minLevel and level < task.minLevel then
		return ("|cffff8060level %d|r"):format(task.minLevel), status
	elseif status == "pickup" then
		return "|cff8b9299can be taken|r", status
	end
	return "|cff8b9299later|r", status
end

local function title(task)
	return (task.text or tostring(task.questId)):gsub("%s*%(%d+%)%s*$", "")
end

-- The line for a quest's tracker details: where it stands in its chain and where the next link goes.
function QuestChains.describeNext(questId)
	local chain, position = QuestChains.getChain(questId)
	if not chain or #chain < 2 or not position then
		return nil
	end
	local following = chain[position + 1]
	if not following then
		return ("Chain %d/%d: the last quest."):format(position, #chain)
	end
	local destination = following.objectiveWaypoint or following.turninWaypoint
	return ("Chain %d/%d, next: %s > %s"):format(position, #chain, title(following), placeText(destination))
end

-- /aq chain: the whole series, done, current and coming, with where each quest is taken and handed in.
function QuestChains.print(questId)
	local chain, position = QuestChains.getChain(questId)
	if not chain then
		addon:Print("That quest is not in the active guide for your character.")
		return
	end
	if #chain < 2 then
		addon:Print(("%s is not part of a chain in the guide."):format(title(chain[1])))
		return
	end
	addon:Print(("Chain: %s to %s, %d quests"):format(title(chain[1]), title(chain[#chain]), #chain))
	for index, task in ipairs(chain) do
		local stateLabel = stateText(task)
		local marker = index == position and "|cff67d391>|r" or " "
		addon:Print(("%s %d. %s [%s] %s > %s"):format(marker, index, title(task), stateLabel,
			placeText(task.pickupWaypoint), placeText(task.turninWaypoint)))
	end
end

-- The chain in a window: one line per quest, coloured by state, with where it is taken and handed in; click a quest
-- for its waypoint. /aq chain opens it, and right-click (or Alt-click) on a quest in the tracker.
local window

local function destinationFor(task, status)
	if status == "pickup" then
		return task.pickupWaypoint
	elseif status == "active" then
		return task.objectiveWaypoint or (task.objectiveWaypoints and task.objectiveWaypoints[1]
			and task.objectiveWaypoints[1].waypoint) or task.turninWaypoint
	elseif status == "turnin" then
		return task.turninWaypoint
	end
end

function QuestChains.show(questId)
	local chain, position = QuestChains.getChain(questId)
	local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
	if not chain or #chain < 2 or not (AceGUI and AceGUI.Create) then
		QuestChains.print(questId)
		return
	end
	if not window then
		window = AceGUI:Create("Window")
		window:SetLayout("Fill")
		window:SetWidth(520)
		window:SetHeight(460)
		window:SetCallback("OnClose", function(widget)
			AceGUI:Release(widget)
			window = nil
		end)
		local scroll = AceGUI:Create("ScrollFrame")
		scroll:SetLayout("List")
		window:AddChild(scroll)
		window.scroll = scroll
	end
	window:SetTitle(("Chain: %s, %d quests"):format(title(chain[1]), #chain))
	window.scroll:ReleaseChildren()
	for index, task in ipairs(chain) do
		local stateLabel, status = stateText(task)
		local current = index == position
		local label = AceGUI:Create("InteractiveLabel")
		label:SetFullWidth(true)
		label:SetFontObject(GameFontHighlight)
		label:SetText(("%s%d. %s%s|r  [%s]\n|cff8b9299    %s  >  %s|r"):format(current and "|cff67d391> |r" or "   ",
			index, current and "|cff67d391" or (status == "done" or status == "skipped") and "|cff8b9299" or "|cffffffff",
			title(task), stateLabel, placeText(task.pickupWaypoint), placeText(task.turninWaypoint)))
		local destination = destinationFor(task, status)
		if destination then
			label:SetHighlight("Interface\\QuestFrame\\UI-QuestTitleHighlight")
			label:SetCallback("OnClick", function()
				addon:SetWaypoint(addon.Waypoints.withPurpose(destination, status, task), nil, {task.questId})
			end)
		end
		window.scroll:AddChild(label)
		local spacer = AceGUI:Create("Label")
		spacer:SetFullWidth(true)
		spacer:SetText(" ")
		spacer:SetHeight(4)
		window.scroll:AddChild(spacer)
	end
	window:Show()
end
