local addon = AzerothQuest
if not addon then return end

local allianceRaces = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}
local hordeRaces = {"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}

local function waypoint(text, x, y)
	return {
		text = text,
		continent = 4,
		mapZone = "The Storm Peaks",
		x = x,
		y = y,
	}
end

local function quest(id, name, prerequisiteQuestIds, prerequisiteQuestAnyIds, races, details)
	local task = {
		questId = id,
		text = name .. " (" .. id .. ")",
		minLevel = 77,
	}
	if prerequisiteQuestIds then task.prerequisiteQuestIds = prerequisiteQuestIds end
	if prerequisiteQuestAnyIds then task.prerequisiteQuestAnyIds = prerequisiteQuestAnyIds end
	if races then task.races = races end
	for key, value in pairs(details or {}) do
		task[key] = value
	end
	if addon.ApplyNorthrendDetails then
		addon.ApplyNorthrendDetails(task)
	end
	return task
end

local function step(title, text, x, y, tasks, races)
	local result = {
		minLevel = 77,
		maxLevel = 80,
		zone = "The Storm Peaks",
		text = text,
		questIds = {},
		tasks = tasks,
		waypoints = {waypoint(title, x, y)},
	}
	if races then result.races = races end
	for _, task in ipairs(tasks) do
		table.insert(result.questIds, task.questId)
	end
	return result
end

local steps = {
	step("K3", "Help the goblins at K3, then clear the nearby minefield, Garm's Bane, and Crystalweb Cavern.", 41.02, 86.44, {
		quest(12818, "Clean Up"),
		quest(12819, "Just Around the Corner", {12818}),
		quest(12826, "Slightly Unstable", nil, {12819}),
		quest(12820, "A Delicate Touch", nil, {12826}),
		quest(12821, "Opening the Backdoor", {12828}, {12820}),
		quest(12822, "Know No Fear", nil, {12821}),
		quest(12823, "A Flawless Plan", nil, {12821}),
		quest(12824, "Demolitionist Extraordinaire", nil, {12823}),
		quest(12827, "Reclaimed Rations"),
		quest(12828, "Ample Inspiration", {12836}),
		quest(12829, "Moving In", nil, {12827}),
		quest(12830, "Ore Repossession", nil, {12827}),
		quest(12831, "Only Partly Forgotten", nil, {12827}),
		quest(12832, "Bitter Departure", nil, {12831}),
		quest(12836, "Expression of Gratitude"),
		quest(12853, "Luxurious Getaway!"),
			quest(12862, "When All Else Fails", nil, {12824}, allianceRaces, {
				pickupWaypoint = waypoint("Ricket", 40.93, 85.31),
				navigateToTurnin = true,
				turninWaypoint = waypoint("Rork Sharpchin", 28.83, 74.07),
			}),
			quest(13060, "When All Else Fails", nil, {12824}, hordeRaces, {
				pickupWaypoint = waypoint("Ricket", 40.93, 85.31),
				navigateToTurnin = true,
				turninWaypoint = waypoint("Olut Alegut", 36.97, 49.51),
			}),
			quest(12833, "Overstock", nil, {12824}, nil, {
				optional = true,
				pickupWaypoint = waypoint("Ricket", 40.93, 85.31),
				objectiveWaypoint = waypoint("Garm's Bane", 43.10, 81.20),
				turninWaypoint = waypoint("Ricket", 40.93, 85.31),
				notice = "Optional daily; completing it can count once toward the Storm Peaks achievement.",
			}),
			quest(12989, "The Slithering Darkness", nil, {12900}, nil, {
				pickupWaypoint = waypoint("Astrid Bjornrittar", 49.75, 71.81),
				objectiveWaypoint = waypoint("Ravenous Jormungar", 55.04, 61.52),
				turninWaypoint = waypoint("Astrid Bjornrittar", 49.75, 71.81),
			}),
	}),
	step("Forlorn Mine", "Rescue the goblin prisoners at Sifreldar Village, then follow Lok'lira's and Mildred's chain into the Forlorn Mine.", 42.80, 68.90, {
		quest(12843, "They Took Our Men!"),
		quest(12844, "Equipment Recovery"),
		quest(12846, "Leave No Goblin Behind", {12843}),
		quest(12841, "The Crone's Bargain", nil, {12846}),
		quest(12905, "Mildred the Cruel", nil, {12841}),
		quest(12906, "Discipline", nil, {12905}),
		quest(12907, "Examples to be Made", nil, {12906}),
		quest(12908, "A Certain Prisoner", nil, {12907}),
		quest(12921, "A Change of Scenery", nil, {12908}),
	}),
	step("Brunnhildar Village", "Work through the Hyldsmeet chain, then help Brijana and the Brunnhildar against Valkyrion.", 47.47, 69.08, {
		quest(12969, "Is That Your Goblin?", nil, {12921}),
		quest(12970, "The Hyldsmeet", nil, {12969}),
		quest(12971, "Taking on All Challengers", nil, {12970}),
		quest(12972, "You'll Need a Bear", nil, {12971}),
		quest(12851, "Going Bearback", nil, {12972}),
		quest(12856, "Cold Hearted", nil, {12851}),
		quest(13063, "Deemed Worthy", nil, {12856}),
		quest(12900, "Making a Harness", nil, {13063}),
		quest(12983, "The Last of Her Kind", nil, {12900}),
		quest(12996, "The Warm-Up", nil, {12983}),
		quest(12997, "Into the Pit", nil, {12996}),
		quest(13061, "Prepare for Glory", nil, {12997}),
		quest(13062, "Lok'lira's Parting Gift", nil, {13061}),
		quest(12886, "The Drakkensryd", nil, {13062}),
		quest(13064, "Sibling Rivalry", nil, {12886}),
		quest(12915, "Mending Fences", nil, {13064}),
		quest(12925, "Aberrations"),
		quest(12942, "Off With Their Black Wings"),
		quest(12953, "Valkyrion Must Burn", nil, {12841}),
		quest(12968, "Yulda's Folly"),
	}),
	step("Bouldercrag's Refuge", "Join the Exiles of Ulduar and help Bouldercrag's Earthen fight the Stormforged and the forces of Loken.", 31.42, 38.07, {
		quest(12885, "The Exiles of Ulduar", {12872}, nil, allianceRaces),
		quest(12929, "The Earthen of Ulduar", {12928}, nil, hordeRaces),
		quest(12930, "Rare Earth"),
		quest(12931, "Fighting Back", nil, {12930}),
		quest(12937, "Relief for the Fallen", nil, {12930}),
		quest(12957, "Slaves of the Stormforged", nil, {12931}),
		quest(12964, "The Dark Ore", nil, {12931}),
		quest(12965, "The Gifts of Loken", nil, {12957}),
		quest(12978, "Facing the Storm", nil, {12957}),
		quest(12979, "Armor of Darkness"),
		quest(12980, "The Armor's Secrets", nil, {12979}),
		quest(12984, "Valduran the Stormborn", nil, {12980}),
		quest(12988, "Destroy the Forges!", nil, {12984}),
		quest(12991, "Hit Them Where it Hurts", nil, {12984}),
		quest(12993, "A Colossal Threat", nil, {12988}),
		quest(12998, "The Heart of the Storm", nil, {12993}),
		quest(13007, "The Iron Colossus", nil, {12998}),
			quest(12888, "SCRAP-E", nil, nil, nil, {
				startItemId = 41267,
				startItem = "SCRAP-E Access Card",
				pickupHint = "Loot a SCRAP-E Access Card from Library Guardians to start this quest.",
				pickupWaypoint = waypoint("Library Guardians", 40.81, 39.41),
				objectiveWaypoint = waypoint("SCRAP-E", 37.70, 46.58),
				turninWaypoint = waypoint("SCRAP-E", 37.70, 46.58),
			}),
			quest(12889, "The Prototype Console", {12888}, nil, nil, {
				pickupWaypoint = waypoint("SCRAP-E", 37.70, 46.58),
				objectiveWaypoint = waypoint("Prototype Console", 37.48, 46.84),
				turninWaypoint = waypoint("Prototype Console", 37.48, 46.84),
			}),
	}),
	step("Dun Niffelem", "Follow Thorim's story and the Sons of Hodir chains. Optional daily quests can help finish the Loremaster achievement.", 65.44, 60.15, {
		quest(12922, "The Refiner's Fire"),
		quest(12956, "A Spark of Hope", nil, {12922}),
		quest(12924, "Forging an Alliance", nil, {12956}),
		quest(13009, "A New Beginning", nil, {12924}),
		quest(13050, "Veranus", nil, {13009}),
		quest(13051, "Territorial Trespass", nil, {13050}),
		quest(13010, "Krolmir, Hammer of Storms", nil, {13051}),
		quest(13057, "The Terrace of the Makers", nil, {13010}),
		quest(12966, "You Can't Miss Him"),
		quest(12967, "Battling the Elements", nil, {12966}),
		quest(12975, "In Memoriam"),
		quest(12976, "A Monument to the Fallen", nil, {12975}),
		quest(12985, "Forging a Head"),
		quest(12987, "Mounting Hodir's Helm", nil, {12985}),
		quest(13005, "The Earthen Oath", {13057}),
		quest(13011, "Jormuttar is Soo Fat..."),
		quest(13035, "Loken's Lackeys", {13057}),
			quest(13001, "Raising Hodir's Spear", nil, nil, nil, {
				pickupWaypoint = waypoint("Lorekeeper Randvir", 64.84, 59.06),
				turninWaypoint = waypoint("Lorekeeper Randvir", 64.84, 59.06),
			}),
			quest(13047, "The Reckoning", {13035}, nil, nil, {
				turninWaypoint = waypoint("King Jokkum", 65.44, 60.15),
			}),
			quest(13420, "Everfrost", nil, nil, nil, {
				startItemId = 44725,
				startItem = "Everfrost Chip",
				pickupHint = "Collect an Everfrost Chip to start this quest.",
				pickupWaypoint = waypoint("Everfrost Chip", 55.36, 64.17),
				navigateToTurnin = true,
				turninWaypoint = waypoint("Calder", 67.11, 60.97),
			}),
			quest(12977, "Blowing Hodir's Horn", {12976}, nil, nil, {
				optional = true,
				pickupWaypoint = waypoint("Hodir's Horn", 64.18, 64.44),
				objectiveWaypoint = waypoint("Thunderfall", 72.10, 51.80),
				turninWaypoint = waypoint("Hodir's Horn", 64.18, 64.44),
				notice = "Optional daily; free 5 Niffelem Forefathers and 5 Restless Frostborn with Hodir's Horn.",
			}),
			quest(12981, "Hot and Cold", {12967}, nil, nil, {
				optional = true,
				pickupWaypoint = waypoint("Fjorn's Anvil", 63.13, 62.94),
				objectiveWaypoint = waypoint("Smoldering Scraps", 75.30, 62.80),
				turninWaypoint = waypoint("Fjorn's Anvil", 63.13, 62.94),
				notice = "Optional daily; collect Essence of Ice from Brittle Revenants near 69.7, 60.2, then use it on the scraps.",
			}),
			quest(13006, "Polishing the Helm", {12987}, nil, nil, {
				optional = true,
				pickupWaypoint = waypoint("Hodir's Helm", 64.21, 59.21),
				objectiveWaypoint = waypoint("Viscous Oils", 55.60, 63.40),
				turninWaypoint = waypoint("Hodir's Helm", 64.21, 59.21),
				navigateToTurnin = true,
				notice = "Optional daily; collect 5 Viscous Oils in Hibernal Cavern, then apply them to Hodir's Helm.",
			}),
	}),
	step("Frosthold", "Complete the Alliance quests at Frosthold and follow the Explorers' League trail toward Ulduar.", 29.40, 73.76, {
		quest(12854, "On Brann's Trail"),
		quest(12855, "Sniffing Out the Perpetrator", {12854}),
		quest(12858, "Pieces to the Puzzle", nil, {12855}),
		quest(12860, "Data Mining", nil, {12858}),
		quest(12863, "Offering Thanks"),
		quest(12864, "Missing Scouts", nil, {12863}),
		quest(12865, "Loyal Companions", {12863}),
		quest(12866, "Stemming the Aggressors", nil, {12864}),
		quest(12867, "Baby Stealers", nil, {12865}),
		quest(12868, "Sirana Iceshriek", nil, {12866}),
		quest(12870, "Ancient Relics"),
		quest(12871, "Aid from the Explorers' League", {12872}),
		quest(13415, "The Library Console", nil, {12860}),
		quest(12872, "Norgannon's Shell", nil, {13415}),
		quest(12873, "The Frostborn King", nil, {12871}),
		quest(12874, "Fervor of the Frostborn", nil, {12873}),
		quest(12875, "An Experienced Guide", nil, {12874}),
		quest(12876, "Unwelcome Guests", {12874}),
		quest(12877, "The Lonesome Watcher", nil, {12875}),
		quest(12986, "Fate of the Titans", nil, {12877}),
		quest(12878, "The Hidden Relic", nil, {12986}),
		quest(12879, "Fury of the Frostborn King", nil, {12878}),
		quest(12880, "The Master Explorer", nil, {12879}),
			quest(12973, "The Brothers Bronzebeard", {12880}, nil, nil, {
				pickupWaypoint = waypoint("Brann Bronzebeard", 39.56, 56.37),
				turninWaypoint = waypoint("Velog Icebellow", 30.26, 74.76),
				navigateToTurnin = true,
			}),
	}, allianceRaces),
	step("Grom'arsh Crash-Site", "Follow the Horde's Brann Bronzebeard investigation from Grom'arsh and recover the Explorer's League records.", 37.31, 49.66, {
		quest(12882, "Ancient Relics"),
		quest(12895, "The Missing Bronzebeard"),
		quest(12909, "The Nose Knows", nil, {12895}),
		quest(12910, "Sniffing Out the Perpetrator", nil, {12909}),
		quest(12913, "Speak Orcish, Man!", nil, {12910}),
		quest(12917, "Speaking with the Wind's Voice", nil, {12913}),
		quest(12920, "Catching up with Brann", {12917}),
		quest(12926, "Pieces to the Puzzle", nil, {12920}),
		quest(12927, "Data Mining", nil, {12926}),
		quest(13416, "The Library Console", nil, {12927}),
		quest(12928, "Norgannon's Shell", nil, {13416}),
		quest(13000, "Emergency Measures", nil, nil, hordeRaces, {
			pickupWaypoint = waypoint("Bloodguard Lorga", 36.44, 49.09),
			objectiveWaypoint = waypoint("Gimorak's Den", 48.98, 46.55),
			turninWaypoint = waypoint("Bloodguard Lorga", 36.44, 49.09),
		}),
	}, hordeRaces),
	step("Camp Tunka'lo", "Help Xarantaur restore the Taunka timeline, then aid the Horde tracker at Gimorak's Den.", 65.77, 51.42, {
		quest(13426, "Xarantaur, the Witness"),
		quest(13034, "The Witness and the Hero", nil, {13426}),
		quest(13037, "Memories of Stormhoof", nil, {13034}),
		quest(13038, "Distortions in Time"),
		quest(13048, "Where Time Went Wrong"),
		quest(13049, "The Hero's Arms"),
		-- The Horn of Elemental Fury has no server spawn to generate a waypoint from: placed by hand.
		quest(13058, "Changing the Wind's Course", nil, nil, nil,
			{objectiveWaypoint = waypoint("Horn of Elemental Fury", 64.56, 47.4)}),
		quest(13054, "The Missing Tracker"),
		quest(13055, "Cave Medicine", nil, {13054}),
		quest(13056, "There's Always Time for Revenge", nil, {13055}),
		quest(13273, "Going After the Core", {12928}),
		quest(13274, "The Core's Keeper", nil, {13273}),
		quest(13285, "Forging the Keystone", nil, {13274}),
	}, hordeRaces),
}

addon:RegisterGuideSection("northrend", steps)