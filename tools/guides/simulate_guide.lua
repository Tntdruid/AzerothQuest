-- Plays a guide from start to end without the game: a character follows the arrow, takes each quest it points to,
-- does it and hands it in, and levels from the quests' own XP. The addon's own code chooses every step and target
-- (Steps.findCurrentStep, Waypoints.collectActionableWaypoints, Route.pick), on the real zone sizes of the bundled
-- Astrolabe, so the arrow's mistakes show up here before they are met in the game.
--
-- Findings (each with the step, level and place):
--   sea        the target lies on another continent while there is work on this one
--   far        a target more than FAR_YARDS away while another is within NEAR_YARDS (travel as the route weighs it)
--   zone       a waypoint in a zone the client's map does not know (a typo in a guide)
--   loop       the same target again and again without progress
--   stuck      nothing to do at the top level before the guide's end
--   error      a Lua error in the addon while simulating
--
-- Usage: lua tools/guides/simulate_guide.lua [root] [guide] [race] [class]
--   e.g. lua tools/guides/simulate_guide.lua . kalimdor NightElf HUNTER
-- As a library: dofile(".../simulate_guide.lua") returns simulate(root, guideId, race, class) -> report.
local FAR_YARDS = 4000
local NEAR_YARDS = 1000
local MAX_MOVES = 6000
local LOOP_REPEATS = 6
local TRACE = os.getenv("AQ_SIM_TRACE")

-- Astrolabe keys its zones by the client's map file names.
local ZONE_NAMES = {
	[1] = {
		Ashenvale = "Ashenvale", Aszhara = "Azshara", AzuremystIsle = "Azuremyst Isle", Barrens = "The Barrens",
		BloodmystIsle = "Bloodmyst Isle", Darkshore = "Darkshore", Darnassis = "Darnassus", Desolace = "Desolace",
		Durotar = "Durotar", Dustwallow = "Dustwallow Marsh", Felwood = "Felwood", Feralas = "Feralas",
		Moonglade = "Moonglade", Mulgore = "Mulgore", Ogrimmar = "Orgrimmar", Silithus = "Silithus",
		StonetalonMountains = "Stonetalon Mountains", Tanaris = "Tanaris", Teldrassil = "Teldrassil",
		TheExodar = "The Exodar", ThousandNeedles = "Thousand Needles", ThunderBluff = "Thunder Bluff",
		UngoroCrater = "Un'Goro Crater", Winterspring = "Winterspring",
	},
	[2] = {
		Alterac = "Alterac Mountains", Arathi = "Arathi Highlands", Badlands = "Badlands", BlastedLands = "Blasted Lands",
		BurningSteppes = "Burning Steppes", DeadwindPass = "Deadwind Pass", DunMorogh = "Dun Morogh",
		Duskwood = "Duskwood", EasternPlaguelands = "Eastern Plaguelands", Elwynn = "Elwynn Forest",
		EversongWoods = "Eversong Woods", Ghostlands = "Ghostlands", Hilsbrad = "Hillsbrad Foothills",
		Hinterlands = "The Hinterlands", Ironforge = "Ironforge", LochModan = "Loch Modan",
		Redridge = "Redridge Mountains", SearingGorge = "Searing Gorge", SilvermoonCity = "Silvermoon City",
		Silverpine = "Silverpine Forest", Stormwind = "Stormwind City", Stranglethorn = "Stranglethorn Vale",
		Sunwell = "Isle of Quel'Danas", SwampOfSorrows = "Swamp of Sorrows", Tirisfal = "Tirisfal Glades",
		Undercity = "Undercity", WesternPlaguelands = "Western Plaguelands", Westfall = "Westfall", Wetlands = "Wetlands",
	},
}

-- XP to the next level (WotLK's table), 1-59.
local XP_TO_LEVEL = {400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8700, 9800, 11000, 12300, 13600, 15000,
	16400, 17800, 19300, 20800, 22400, 24000, 25500, 27200, 28900, 30500, 32200, 33900, 36300, 38800, 41600, 44600,
	48000, 51400, 55000, 58700, 62400, 66200, 70200, 74300, 78500, 82800, 87100, 91600, 95300, 101000, 105800,
	110700, 115700, 120900, 126100, 131500, 137000, 142500, 148200, 154000, 159900, 165800, 172000}
-- Killing on the way gives about half as much again as the quests (with it, 2 levels are ground in Kalimdor).
local KILL_XP_FACTOR = tonumber(os.getenv("AQ_SIM_KILL_XP") or "") or 0.5

local function readZoneSizes(root)
	local file = assert(io.open(root .. "/Libs/!Astrolabe/Astrolabe.lua", "r"))
	local source = file:read("*a")
	file:close()
	local start = assert(source:find("WorldMapSize = {", 1, true), "Astrolabe's WorldMapSize")
	local open = source:find("{", start, true)
	local depth, index = 0, open
	repeat
		local char = source:sub(index, index)
		if char == "{" then depth = depth + 1 elseif char == "}" then depth = depth - 1 end
		index = index + 1
	until depth == 0
	local chunk = assert((loadstring or load)("return " .. source:sub(open, index - 1)))
	return chunk()
end

local function simulate(root, guideId, race, class)
	root = root or "."
	local report = {findings = {}, moves = 0, quests = 0, grindLevels = 0, guide = guideId, race = race, class = class}
	local function find(kind, text)
		report.findings[#report.findings + 1] = {kind = kind, text = text}
	end

	-- The world: zones per continent in the client's (alphabetical) order, with Astrolabe's sizes in yards.
	local sizes = readZoneSizes(root)
	local zones, zoneSize = {}, {}
	for continent, names in pairs(ZONE_NAMES) do
		zones[continent], zoneSize[continent] = {}, {}
		for fileName, name in pairs(names) do
			local data = sizes[continent] and sizes[continent].zoneData and sizes[continent].zoneData[fileName]
			if data then
				zones[continent][#zones[continent] + 1] = name
				zoneSize[continent][name] = data
			end
		end
		table.sort(zones[continent])
	end
	local function zoneIndex(continent, name)
		for index, zoneName in ipairs(zones[continent] or {}) do
			if zoneName == name then return index end
		end
	end
	local function world(continent, zone, x, y)
		local data = zoneSize[continent] and zoneSize[continent][zones[continent][zone]]
		if not data then return nil end
		return data.xOffset + data.width * x, data.yOffset + data.height * y
	end
	local function yards(c1, z1, x1, y1, c2, z2, x2, y2)
		if c1 ~= c2 then return nil end
		local ax, ay = world(c1, z1, x1, y1)
		local bx, by = world(c2, z2, x2, y2)
		if not ax or not bx then return nil end
		return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
	end

	-- The character.
	local player = {continent = 1, zone = 1, x = 50, y = 50, level = 1, xp = 0}
	local log, completed, now = {}, {}, 1000
	local unpack = table.unpack or unpack

	UnitRace = function() return race, race end
	UnitClass = function() return class, class end
	UnitLevel = function() return player.level end
	UnitName = function() return "Simulated" end
	UnitFactionGroup = function()
		local horde = {Orc = true, Troll = true, Tauren = true, Scourge = true, BloodElf = true}
		return horde[race] and "Horde" or "Alliance"
	end
	GetTime = function() return now end
	IsInInstance = function() return false end
	WorldMapFrame = nil
	SetMapToCurrentZone = function() end
	GetPlayerMapPosition = function() return player.x / 100, player.y / 100 end
	GetCurrentMapContinent = function() return player.continent end
	GetCurrentMapZone = function() return player.zone end
	GetCurrentMapDungeonLevel = function() return 0 end
	GetMapZones = function(continent) return unpack(zones[continent] or {}) end
	GetRealZoneText = function() return zones[player.continent][player.zone] end
	GetZoneText = GetRealZoneText
	GetSubZoneText = function() return "" end
	GetQuestGreenRange = function() return 8 end
	GetNumQuestLogEntries = function() return #log, #log end
	GetQuestLogTitle = function(index)
		local entry = log[index]
		if not entry then return nil end
		-- title, level, tag, group size, header, collapsed, complete, daily, quest ID
		return entry.title, entry.level, nil, 0, nil, nil, entry.complete and 1 or nil, nil, entry.questId
	end
	GetNumQuestLeaderBoards = function(index) return log[index] and 1 or 0 end
	GetQuestLogLeaderBoard = function(_, index)
		local entry = log[index]
		return entry and (entry.complete and "Objective: 1/1" or "Objective: 0/1"), "monster", entry and entry.complete
	end
	GetQuestLogSelection = function() return 0 end
	SelectQuestLogEntry = function() end
	Astrolabe = {ComputeDistance = function(_, ...) return yards(...) end}

	local addon = AzerothQuest
	local state = addon.state
	state.db = {questLevelLead = 3, completedQuests = completed, completedOnceQuests = {}, skippedQuests = {},
		guideRaces = {}, guideSteps = {}, knownFlightPaths = {}, autoWaypoint = true}
	local guide = assert(addon.guides[guideId], "no guide " .. tostring(guideId))
	state.activeGuideId, state.activeGuide, state.currentStep = guideId, guide, 1
	if addon.Route and addon.Route.reset then addon.Route.reset() end

	-- Unknown zones in the guide's waypoints.
	local reported = {}
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			for _, key in ipairs({"pickupWaypoint", "turninWaypoint"}) do
				local waypoint = type(task) == "table" and task[key]
				if waypoint and waypoint.continent and ZONE_NAMES[waypoint.continent] and waypoint.mapZone
					and not zoneIndex(waypoint.continent, waypoint.mapZone) and not reported[waypoint.mapZone] then
					reported[waypoint.mapZone] = true
					find("zone", ("%s: %s in %q, a zone the map does not know"):format(step.zone or "?", task.text or "?",
						waypoint.mapZone))
				end
			end
		end
	end

	-- Start where the guide's first quest is.
	for _, step in ipairs(guide.steps) do
		local waypoint
		for _, task in ipairs(step.tasks or {}) do
			waypoint = waypoint or (type(task) == "table" and task.pickupWaypoint)
		end
		local zone = waypoint and zoneIndex(waypoint.continent, waypoint.mapZone)
		if zone then
			player.continent, player.zone, player.x, player.y = waypoint.continent, zone, waypoint.x, waypoint.y
			break
		end
	end

	local faction = UnitFactionGroup()
	local function learnFlightPaths()
		local zoneName = zones[player.continent][player.zone]
		for _, master in ipairs(addon.FLIGHT_MASTERS or {}) do
			if master.continent == player.continent and master.mapZone == zoneName
				and (master.faction == "both" or master.faction == faction) then
				state.db.knownFlightPaths[master.node] = true
			end
		end
	end
	learnFlightPaths()

	local function levelUp(xp)
		player.xp = player.xp + xp
		while player.level < 60 and player.xp >= XP_TO_LEVEL[player.level] do
			player.xp = player.xp - XP_TO_LEVEL[player.level]
			player.level = player.level + 1
		end
	end

	local function logIndex(questId)
		for index, entry in ipairs(log) do
			if entry.questId == questId then return index end
		end
	end

	local function where()
		return ("level %d, step %d (%s), %s %.0f,%.0f"):format(player.level, state.currentStep,
			guide.steps[state.currentStep] and guide.steps[state.currentStep].zone or "?",
			zones[player.continent][player.zone] or "?", player.x, player.y)
	end

	local lastKey, repeats, idle = nil, 0, 0
	local topLevel = guide.maxLevel or 60
	for _ = 1, MAX_MOVES do
		now = now + 1
		if addon.Waypoints.forgetPlayerPosition then addon.Waypoints.forgetPlayerPosition() end
		local ok, step = pcall(addon.Steps.findCurrentStep)
		if not ok then
			find("error", tostring(step) .. " at " .. where())
			break
		end
		if TRACE and state.currentStep ~= report.lastTracedStep then
			-- What the step left behind, with its state now.
			local leftStep = report.lastTracedStep and guide.steps[report.lastTracedStep]
			for _, task in ipairs(leftStep and leftStep.tasks or {}) do
				local questId = type(task) == "table" and task.questId
				if questId and not completed[questId] and addon.QuestState.taskIsPlayerRaceAvailable(task)
					and addon.QuestState.isTaskRequired(task) and not addon.QuestState.isQuestSatisfied(questId) then
					local status = addon.QuestState.getQuestTaskState(task)
					local missing = {}
					for _, prerequisite in ipairs(task.prerequisiteQuestIds or {}) do
						if not completed[prerequisite] then missing[#missing + 1] = prerequisite end
					end
					print(("TRACE   left %s (%d) %s, min %s, quest level %s%s"):format(task.text or "?", questId, status,
						tostring(task.minLevel), tostring(addon.QUEST_LEVELS[questId]),
						#missing > 0 and (", waits for " .. table.concat(missing, ",")) or ""))
				end
			end
			local watch = tonumber(os.getenv("AQ_SIM_WATCH_STEP") or "")
			local watched = watch and guide.steps[watch]
			if watched then
				local S = addon.Steps
				print(("TRACE   watch step %d: available %s, race %s, completed %s, prerequisites %s, actionable %s, min %s, expires %s, closed %s"):format(
					watch, tostring(S.stepIsAvailable(watched)), tostring(S.stepIsRaceAvailable(watched)),
					tostring(S.isCompleted(watched)), tostring(S.areStepPrerequisitesMet(watched)),
					tostring(S.stepHasActionableQuest(watched)), tostring(watched.minLevel), tostring(watched.expiresAtLevel),
					tostring(S.isClosedProgressionStep(watched))))
				if os.getenv("AQ_SIM_WATCH_TASKS") then
					for _, task in ipairs(watched.tasks or {}) do
						if type(task) == "table" and task.questId then
							print(("TRACE     %s (%d) %s min %s req %s"):format(task.text or "?", task.questId,
								addon.QuestState.getQuestTaskState(task), tostring(task.minLevel),
								tostring(addon.QuestState.isTaskRequired(task))))
						end
					end
				end
			end
			report.lastTracedStep = state.currentStep
			print(("TRACE step %d %s at level %d, %d done"):format(state.currentStep, step and step.zone or "?",
				player.level, report.quests))
		end
		local entries
		ok, entries = pcall(addon.Waypoints.collectActionableWaypoints, step)
		if not ok then
			find("error", tostring(entries) .. " at " .. where())
			break
		end
		if #entries == 0 then
			if player.level >= topLevel then
				-- Quests the guide still has for this character, none of which the arrow offers.
				local left = {}
				for _, guideStep in ipairs(guide.steps) do
					if addon.Steps.stepIsRaceAvailable(guideStep) then
						for _, task in ipairs(guideStep.tasks or {}) do
							local questId = type(task) == "table" and task.questId
							if questId and not completed[questId] and addon.QuestState.taskIsPlayerRaceAvailable(task)
								and addon.QuestState.isTaskRequired(task) and not addon.QuestState.isQuestSatisfied(questId) then
								left[#left + 1] = ("%s (%d, %s)"):format(task.text or "?", questId, guideStep.zone or "?")
							end
						end
					end
				end
				if #left > 0 then
					report.left = left
					find("stuck", ("nothing to do at %s, with %d guide quests left: %s"):format(where(), #left,
						table.concat(left, "; ", 1, math.min(#left, 8))))
				end
				break
			end
			-- Grind a level.
			report.grindLevels = report.grindLevels + 1
			levelUp(XP_TO_LEVEL[player.level] - player.xp)
		else
			local picked
			ok, picked = pcall(function()
				return addon.Route and addon.Route.pick(entries) or addon.Waypoints.pickNearestWaypoint(entries)
			end)
			if not ok then
				find("error", tostring(picked) .. " at " .. where())
				break
			end
			-- Both return the waypoint: find its entry.
			local chosen = entries[1]
			for _, entry in ipairs(entries) do
				if entry.waypoint == picked then chosen = entry break end
			end
			picked = chosen
			local waypoint = picked.waypoint
			local questId = picked.questId or waypoint.questId or (picked.task and picked.task.questId)
			local zone = waypoint.continent and zoneIndex(waypoint.continent, waypoint.mapZone)

			-- Across the sea while this continent has work.
			if waypoint.continent and waypoint.continent ~= player.continent then
				for _, other in ipairs(entries) do
					if other.waypoint.continent == player.continent then
						find("sea", ("%s on continent %d, while %s is here, at %s"):format(waypoint.title or waypoint.text
							or "?", waypoint.continent, other.waypoint.title or other.waypoint.text or "?", where()))
						break
					end
				end
			end
			-- As the route weighs it: walking, flying between known flight paths, or sailing, in yards run.
			local here = {continent = player.continent, mapZone = zones[player.continent][player.zone], x = player.x,
				y = player.y}
			local function travel(target)
				local cost = addon.Route.travelCost(here, target)
				return cost < 100000 and cost or nil
			end
			local distance = zone and travel(waypoint)
			-- Far away past work close by.
			if distance and distance > FAR_YARDS then
				local nearest, nearestYards
				for _, other in ipairs(entries) do
					local otherZone = other.waypoint.continent and zoneIndex(other.waypoint.continent, other.waypoint.mapZone)
					local otherYards = otherZone and travel(other.waypoint)
					if otherYards and (not nearestYards or otherYards < nearestYards) then
						nearest, nearestYards = other, otherYards
					end
				end
				if nearestYards and nearestYards < NEAR_YARDS then
					find("far", ("%.0f yards to %s, past %s %.0f yards away, at %s"):format(distance,
						waypoint.title or waypoint.text or "?", nearest.waypoint.title or nearest.waypoint.text or "?",
						nearestYards, where()))
				end
			end

			-- Go there, and learn the zone's flight paths on the way, as a player does.
			if zone then
				player.continent, player.zone, player.x, player.y = waypoint.continent, zone, waypoint.x, waypoint.y
				learnFlightPaths()
			end
			report.moves = report.moves + 1

			-- Do what is there: take the quest, do it, or hand it in.
			local progressed = false
			if waypoint.flightPathId and not state.db.knownFlightPaths[waypoint.flightPathId] then
				state.db.knownFlightPaths[waypoint.flightPathId] = true
				progressed = true
			end
			if questId and not completed[questId] then
				local index = logIndex(questId)
				if not index then
					log[#log + 1] = {questId = questId, title = (picked.task and picked.task.text or tostring(questId))
						:gsub("%s*%(%d+%)%s*$", ""), level = addon.QUEST_LEVELS and addon.QUEST_LEVELS[questId] or 1}
					progressed = true
				elseif not log[index].complete then
					log[index].complete = true
					local xp = addon.QuestState.getQuestXP(questId, player.level) or 0
					levelUp(math.floor(xp * KILL_XP_FACTOR))
					progressed = true
				else
					table.remove(log, index)
					completed[questId] = true
					if addon.QuestState.noteHandedInThisSession then addon.QuestState.noteHandedInThisSession(questId) end
					levelUp(addon.QuestState.getQuestXP(questId, player.level) or 0)
					report.quests = report.quests + 1
					progressed = true
				end
			end

			local key = ("%s@%s"):format(tostring(questId), tostring(waypoint.title or waypoint.text))
			repeats = (key == lastKey and not progressed) and repeats + 1 or 0
			lastKey = key
			if not progressed then idle = idle + 1 end
			if repeats >= LOOP_REPEATS then
				find("loop", ("%s again and again at %s"):format(waypoint.title or waypoint.text or "?", where()))
				-- Get past it: the quest done, or the level that may be missing.
				if questId then completed[questId] = true end
				levelUp(XP_TO_LEVEL[player.level] - player.xp)
				repeats = 0
			end
		end
	end
	report.level, report.step, report.steps = player.level, state.currentStep, #guide.steps
	return report
end

if arg and arg[0] and arg[0]:find("simulate_guide%.lua$") then
	local root = arg[1] or "."
	dofile(root .. "/tools/load_addon.lua")(root)
	for line in io.lines(root .. "/AzerothQuest.toc") do
		local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)%s*$")
		if file then assert(loadfile(root .. "/" .. file))() end
	end
	AzerothQuest.state.db = {questLevelLead = 3}
	AzerothQuest:FinalizeGuides()
	local report = simulate(root, arg[2] or "kalimdor", arg[3] or "NightElf", arg[4] or "HUNTER")
	local counts = {}
	for _, finding in ipairs(report.findings) do
		counts[finding.kind] = (counts[finding.kind] or 0) + 1
		print(("[%s] %s"):format(finding.kind, finding.text))
	end
	local summary = {}
	for kind, count in pairs(counts) do summary[#summary + 1] = kind .. "=" .. count end
	table.sort(summary)
	print(("%s as %s %s: %d quests, %d moves, %d levels ground, ended at level %d on step %d of %d. Findings: %s")
		:format(report.guide, report.race, report.class, report.quests, report.moves, report.grindLevels, report.level,
			report.step, report.steps, #summary > 0 and table.concat(summary, ", ") or "none"))
end

return simulate
