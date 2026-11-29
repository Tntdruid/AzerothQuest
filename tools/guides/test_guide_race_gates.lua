local scriptPath = debug.getinfo(1, "S").source:sub(2)
local scriptDirectory = scriptPath:match("^(.*)[/\\]") or "."
local projectRoot = scriptDirectory .. "/../.."
local root = arg[1] or projectRoot
local toc = io.open(root .. "/AzerothQuest.toc", "r")
if not toc then
	root = projectRoot
	toc = assert(io.open(root .. "/AzerothQuest.toc", "r"))
end

local allianceRaces = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}
local raceFactions = {
	Human = "Alliance",
	Dwarf = "Alliance",
	Gnome = "Alliance",
	NightElf = "Alliance",
	Draenei = "Alliance",
	Orc = "Horde",
	Scourge = "Horde",
	Tauren = "Horde",
	Troll = "Horde",
	BloodElf = "Horde",
}
local expected = {
	["BadlandsSwampOfSorrows.lua"] = {"alliance", "horde", "alliance", "horde"},
	["Ashenvale.lua"] = {"alliance", "alliance", "alliance", "horde", "horde"},
	["BloodmystIsle.lua"] = {"draenei", "draenei", "draenei"},
	["BurningSteppesWesternPlaguelands.lua"] = {"alliance", "horde", "alliance", "horde"},
	["CapitalCities.lua"] = {"alliance"},
	["ClassQuests.lua"] = {"race", "race", "race", "race"},
	["DuskwoodWetlands.lua"] = {
		"alliance", "alliance", "alliance", "alliance", "alliance", "alliance", "alliance",
		"alliance", "alliance", "alliance", "alliance", "alliance", "horde", "horde",
	},
	["Darkshore.lua"] = {"alliance", "alliance", "alliance", "alliance"},
	["Barrens.lua"] = {"horde", "horde", "horde", "horde"},
	["Feralas.lua"] = {"alliance", "alliance", "horde", "horde"},
	["Tanaris.lua"] = {"alliance", "alliance", "horde", "horde"},
	["UngoroCrater.lua"] = {"alliance", "horde"},
	["Felwood.lua"] = {"alliance", "alliance", "horde", "horde"},
	["Azshara.lua"] = {"alliance", "horde"},
	["Winterspring.lua"] = {"alliance", "horde"},
	["Silithus.lua"] = {"alliance", "horde"},
	["Outland.lua"] = {},
	["HellfirePeninsula.lua"] = {"alliance", "alliance", "horde", "horde"},
	["Zangarmarsh.lua"] = {"alliance", "alliance", "horde", "horde"},
	["TerokkarForest.lua"] = {"alliance", "alliance", "horde", "horde"},
	["Nagrand.lua"] = {"alliance", "alliance", "horde", "horde"},
	["BladesEdgeMountains.lua"] = {"alliance", "alliance", "horde", "horde"},
	["Netherstorm.lua"] = {"alliance", "alliance", "horde", "horde"},
	["ShadowmoonValley.lua"] = {"alliance", "alliance", "horde", "horde"},
	["Desolace.lua"] = {"alliance", "alliance", "horde", "horde"},
	["ThousandNeedlesDustwallow.lua"] = {"horde", "alliance", "horde", "alliance", "horde"},
	-- Both factions run the same dungeons; quests are gated per task by race.
	["Dungeons.lua"] = {"neutral", "neutral", "neutral", "neutral", "neutral", "neutral", "neutral", "neutral",
		"neutral", "neutral", "neutral", "neutral",
		"neutral", "neutral", "neutral", "neutral", "neutral", "neutral"},
	["Progression.lua"] = {"neutral", "neutral", "neutral", "neutral", "neutral", "neutral", "neutral",
		"neutral", "neutral", "neutral", "neutral", "neutral"},
	["EasternPlaguelands.lua"] = {"alliance", "horde"},
	-- Adds tasks to existing steps only (addon:AddTasksToStep).
	["EasternKingdomsExtras.lua"] = {},
	["CapitalCityQuests.lua"] = {},
	["DungeonExtras.lua"] = {},
	["QuestPack.lua"] = {},
	["SilverpineGhostlands.lua"] = {"horde", "horde"},
	["HillsbradArathi.lua"] = {"alliance", "alliance", "horde", "horde"},
	["HinterlandsSearingGorge.lua"] = {"alliance", "horde", "alliance", "horde"},
	["BlastedLands.lua"] = {"alliance", "horde"},
	["LochModan.lua"] = {
		"alliance", "alliance", "alliance", "alliance", "alliance", "alliance", "alliance",
	},
	["Icecrown.lua"] = {
		"neutral", "neutral", "neutral", "neutral", "neutral", "neutral", "neutral", "neutral", "neutral",
		"neutral", "neutral", "neutral", "neutral", "neutral", "neutral",
	},
	["Northshire.lua"] = {"alliance"},
	["Northrend.lua"] = {},
	["HowlingFjord.lua"] = {"alliance", "alliance", "horde", "horde"},
	["BoreanTundra.lua"] = {"alliance", "alliance", "horde", "horde"},
	["Dragonblight.lua"] = {"alliance", "alliance", "horde", "horde"},
	["GrizzlyHills.lua"] = {"alliance", "alliance", "horde", "horde"},
	["ZulDrak.lua"] = {"alliance", "alliance", "horde", "horde"},
	["SholazarBasin.lua"] = {"alliance", "alliance", "horde", "horde"},
	["NorthrendWaypoints.lua"] = {},
	["RedridgeMountains.lua"] = {
		"alliance", "alliance", "alliance", "alliance", "alliance", "alliance",
	},
	["StartingZones.lua"] = {
		"race", "race", "race", "race", "race", "race", "race", "race", "race", "race", "race", "race", "race",
	},
	["StarterZones.lua"] = {"race", "race", "race", "race"},
	["StranglethornVale.lua"] = {"alliance", "horde", "alliance", "horde", "alliance", "horde"},
	["StormPeaks.lua"] = {
		"neutral", "neutral", "neutral", "neutral", "neutral", "alliance", "horde", "horde",
	},
	["StonetalonMountains.lua"] = {"alliance", "horde"},
	["Westfall.lua"] = {"alliance", "human", "alliance", "alliance", "horde"},
}

local function sorted(values)
	local result = {}
	for _, value in ipairs(values) do
		result[#result + 1] = value
	end
	table.sort(result)
	return result
end

local function assertRaceList(actual, wanted, message)
	assert(actual, message .. ": missing race gate")
	local actualSorted, wantedSorted = sorted(actual), sorted(wanted)
	assert(#actualSorted == #wantedSorted, message .. ": wrong race count")
	for index, race in ipairs(wantedSorted) do
		assert(actualSorted[index] == race, message .. ": unexpected race " .. tostring(actualSorted[index]))
	end
end

local found = {}
for line in toc:lines() do
	local guideFile = line:gsub("\\", "/"):match("^Guides/([^/]+%.lua)$")
	if guideFile and guideFile ~= "EasternKingdoms.lua" then
		local classifications = expected[guideFile]
		assert(classifications, "guide module is missing from the race-gate manifest: " .. guideFile)
		found[guideFile] = true

		local sections = {}
		AzerothQuest = {
			RegisterGuide = function() end,
			RegisterGuideSection = function(_, guideId, steps)
				sections[#sections + 1] = {guideId = guideId, steps = steps}
			end,
			AddTasksToStep = function() end, -- adds to steps checked in their own modules
		}
		if guideFile == "Icecrown.lua" then
			assert(loadfile(root .. "/Guides/Icecrown/QuestData.lua"))()
		end
		assert(loadfile(root .. "/Guides/" .. guideFile))()

		local stepIndex = 0
		for _, section in ipairs(sections) do
			for _, step in ipairs(section.steps) do
				stepIndex = stepIndex + 1
				local classification = classifications[stepIndex]
				assert(classification, guideFile .. ": unclassified step " .. stepIndex)
				if classification == "alliance" then
					assertRaceList(step.races, allianceRaces, guideFile .. " step " .. stepIndex)
				elseif classification == "draenei" then
					assertRaceList(step.races, {"Draenei"}, guideFile .. " step " .. stepIndex)
				elseif classification == "human" then
					assertRaceList(step.races, {"Human"}, guideFile .. " step " .. stepIndex)
				elseif classification == "horde" then
					assertRaceList(step.races, {"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}, guideFile .. " step " .. stepIndex)
				elseif classification == "race" then
					assert(step.races and #step.races > 0,
						guideFile .. " step " .. stepIndex .. ": missing race-specific route gate")
					local routeFaction
					for _, race in ipairs(step.races) do
						local faction = raceFactions[race]
						assert(faction, guideFile .. " step " .. stepIndex .. ": invalid race key " .. tostring(race))
						assert(not routeFaction or routeFaction == faction,
							guideFile .. " step " .. stepIndex .. ": mixed-faction race gate")
						routeFaction = faction
					end
				elseif classification == "neutral" then
					assert(not step.races, guideFile .. " step " .. stepIndex .. ": neutral step was unexpectedly race-gated")
				else
					assert(false, guideFile .. ": unknown classification " .. tostring(classification))
				end
			end
		end
		assert(stepIndex == #classifications,
			guideFile .. ": update the race-gate manifest for added or removed steps")
	end
end
toc:close()

for guideFile in pairs(expected) do
	assert(found[guideFile], "guide race-gate manifest references a file not loaded by the TOC: " .. guideFile)
end

local guideRegistrations = 0
LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local registerGuide = addon.RegisterGuide
addon.RegisterGuide = function(self, guide)
	guideRegistrations = guideRegistrations + 1
	return registerGuide(self, guide)
end
assert(loadfile(root .. "/Guides/EasternKingdoms.lua"))()

local tocFile = assert(io.open(root .. "/AzerothQuest.toc", "r"))
for line in tocFile:lines() do
	local guideFile = line:gsub("\\", "/"):match("^(Guides/[^/]+%.lua)$")
	if guideFile and guideFile ~= "Guides/EasternKingdoms.lua" then
		if guideFile == "Guides/Icecrown.lua" then
			assert(loadfile(root .. "/Guides/Icecrown/QuestData.lua"))()
		end
		assert(loadfile(root .. "/" .. guideFile))()
	end
end
tocFile:close()

assert(guideRegistrations == 23, "each guide (4 leveling, 18 dungeons, progression) must be registered exactly once")
assert(#addon.guides.outland.steps == 28, "Outland step order/count changed")
assert(addon.guides.outland.steps[25].zone == "Shadowmoon Valley: Wildhammer Stronghold")
assert(addon.guides.outland.steps[21].zone == "Netherstorm: Area 52 and the manaforges")
assert(addon.guides.outland.steps[17].zone == "Blade's Edge Mountains: Sylvanaar")
assert(addon.guides.outland.steps[13].zone == "Nagrand: Telaar and the Throne of the Elements")
assert(addon.guides.outland.steps[9].zone == "Terokkar Forest: Shattrath and Allerian Stronghold")
assert(addon.guides.outland.steps[5].zone == "Zangarmarsh: Cenarion Refuge and Telredor")
assert(addon.guides.outland.steps[1].zone == "Hellfire Peninsula: Honor Hold")
assert(#addon.guides.dungeon_gnomeregan.steps == 1, "each dungeon guide has a single step")
assert(#addon.guides.eastern_kingdoms.steps == 71, "Eastern Kingdoms step order/count changed")
assert(#addon.guides.kalimdor.steps == 59,
	("Kalimdor step order/count changed: got %d"):format(#addon.guides.kalimdor.steps))
-- The Barrens (four Horde steps) comes after Darkshore's steps, before Ashenvale; Desolace follows Stonetalon.
assert(addon.guides.kalimdor.steps[20].zone == "The Barrens: The Crossroads"
	and addon.guides.kalimdor.steps[23].zone == "The Barrens: Bael Modan and the south",
	"The Barrens should follow Darkshore in the Kalimdor guide")
assert(addon.guides.kalimdor.steps[30].zone == "Stonetalon Mountains"
	and addon.guides.kalimdor.steps[31].zone == "Desolace: Nijel's Point"
	and addon.guides.kalimdor.steps[34].zone == "Desolace: Shadowprey Village and the south",
	"Desolace should follow Stonetalon Mountains at the end of the Kalimdor guide")
assert(#addon.guides.northrend.steps == 47, "Northrend step order/count changed")
assert(addon.guides.northrend.steps[1].zone == "Howling Fjord: Valgarde and Fort Wildervar")
assert(addon.guides.northrend.steps[25].zone == "Icecrown")
assert(addon.guides.northrend.steps[40].zone == "The Storm Peaks")
assert(addon.guides.eastern_kingdoms.steps[10].zone == "Westfall: Saldean's and Furlbrow's Farms")
assert(addon.guides.eastern_kingdoms.steps[13].zone == "Westfall: Lighthouse and Defias Brotherhood")
assert(addon.guides.eastern_kingdoms.steps[14].factionNotice and not addon.guides.eastern_kingdoms.steps[14].zone,
	"the Horde Westfall notice must stay a zone-less faction notice template")

UnitLevel = function() return 80 end
UnitRace = function() return "Orc", "Orc" end
GetRealZoneText = function() return "Westfall" end
local state = addon.state
local findCurrentStep = addon.Steps.findCurrentStep
local hordeDatabase = {guideSteps = {}, guideRaces = {}}
state.db = hordeDatabase
state.activeGuideId = "eastern_kingdoms"
state.currentStep = 41
state.activeGuide = addon.guides.eastern_kingdoms

local selectedStep = findCurrentStep()
assert(selectedStep and selectedStep.factionNotice and selectedStep.zone == "Westfall"
	and selectedStep.text:find("Westfall is Alliance territory. Horde characters", 1, true),
	"level-80 Horde in Westfall must get the generated Horde zone notice")
assert(hordeDatabase.guideSteps.eastern_kingdoms == nil,
	"a generated zone notice must not overwrite the saved route step")

addon.Print = function() end
addon.Tracker.update = function() end
addon.Tracker.setEnabled(false)
addon:SlashCommand("track")
assert(addon.Tracker.isEnabled(), "/aq track must show the tracker")
addon:SlashCommand("tracker")
assert(not addon.Tracker.isEnabled(), "/aq tracker must toggle the tracker off")

print("PASS: TOC modules are classified and load in order with stable guide registration/progress")