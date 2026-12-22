local addon = AzerothQuest
if not addon then
	return
end
local AceGUI = LibStub("AceGUI-3.0")

local gearUpgrades = {}
addon.GearUpgrades = gearUpgrades

local MAX_ROWS = 10
local MAX_RETRIES = 6

-- ARMOR er nu med for alle roller. Foer blev den kun talt for tanks, saa hvide/graa
-- armor-items (rigtig mange leveling-upgrades) fik score nil og blev aldrig foreslaaet.
-- Uden for tanks er armor lidt vaerd: ved 0.015 slog en graa mail-del med 350 armor en blaa leather-del med
-- +5 agility og +4 stamina for en hunter. Ved 0.005 svarer 1 agility til omkring 110 armor.
local ROLE_WEIGHTS = {
	physical = {
		STRENGTH = 0.55, AGILITY = 0.55, STAMINA = 0.12, ATTACK_POWER = 0.45,
		RANGED_ATTACK_POWER = 0.45, HIT_RATING = 0.9, CRIT_RATING = 0.65, HASTE_RATING = 0.55,
		EXPERTISE_RATING = 0.75, ARMOR_PENETRATION_RATING = 0.65, DPS = 1.2, ARMOR = 0.005,
	},
	caster = {
		SPELL_POWER = 1, HIT_RATING = 0.9, CRIT_RATING = 0.55, HASTE_RATING = 0.65,
		INTELLECT = 0.3, SPIRIT = 0.15, MANA_REGEN = 0.08, STAMINA = 0.1, ARMOR = 0.005,
		DPS = 0.2,
	},
	healer = {
		SPELL_POWER = 0.85, INTELLECT = 0.55, SPIRIT = 0.45, MANA_REGEN = 0.5,
		CRIT_RATING = 0.35, HASTE_RATING = 0.4, STAMINA = 0.12, ARMOR = 0.005,
	},
	tank = {
		STAMINA = 0.75, DEFENSE_RATING = 0.8, DODGE_RATING = 0.6, PARRY_RATING = 0.5,
		BLOCK_RATING = 0.35, BLOCK_VALUE = 0.45, ARMOR = 0.015, STRENGTH = 0.25,
		AGILITY = 0.25, HIT_RATING = 0.2, EXPERTISE_RATING = 0.3,
	},
}

-- Wand/bue/kaster-DPS vaegtes anderledes end melee-DPS. Wands er en warlocks/mages/priests hoved-DPS
-- mellem spells. Roller uden post her bruger den almindelige DPS-vaegt.
local RANGED_DPS_WEIGHTS = {
	caster = 1.0,
	healer = 0.5,
}

local STAT_NAMES = {
	ITEM_MOD_STRENGTH_SHORT = "STRENGTH",
	ITEM_MOD_AGILITY_SHORT = "AGILITY",
	ITEM_MOD_STAMINA_SHORT = "STAMINA",
	ITEM_MOD_INTELLECT_SHORT = "INTELLECT",
	ITEM_MOD_SPIRIT_SHORT = "SPIRIT",
	ITEM_MOD_ATTACK_POWER_SHORT = "ATTACK_POWER",
	ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RANGED_ATTACK_POWER",
	ITEM_MOD_SPELL_POWER_SHORT = "SPELL_POWER",
	ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SPELL_POWER",
	ITEM_MOD_SPELL_HEALING_DONE_SHORT = "SPELL_POWER",
	ITEM_MOD_HIT_RATING_SHORT = "HIT_RATING",
	ITEM_MOD_CRIT_RATING_SHORT = "CRIT_RATING",
	ITEM_MOD_HASTE_RATING_SHORT = "HASTE_RATING",
	ITEM_MOD_EXPERTISE_RATING_SHORT = "EXPERTISE_RATING",
	ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT = "ARMOR_PENETRATION_RATING",
	ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEFENSE_RATING",
	ITEM_MOD_DODGE_RATING_SHORT = "DODGE_RATING",
	ITEM_MOD_PARRY_RATING_SHORT = "PARRY_RATING",
	ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK_RATING",
	ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCK_VALUE",
	ITEM_MOD_MANA_REGENERATION_SHORT = "MANA_REGEN",
	ITEM_MOD_MANA_REGENERATION = "MANA_REGEN",
	ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "DPS",
	DAMAGE_PER_SECOND = "DPS",
	RESISTANCE0_NAME = "ARMOR",
	ARMOR = "ARMOR",
}

local CLASS_TALENT_ROLES = {
	WARRIOR = {"physical", "physical", "tank"},
	PALADIN = {"healer", "tank", "physical"},
	HUNTER = {"physical", "physical", "physical"},
	ROGUE = {"physical", "physical", "physical"},
	PRIEST = {"healer", "healer", "caster"},
	DEATHKNIGHT = {"tank", "physical", "physical"},
	SHAMAN = {"caster", "physical", "healer"},
	MAGE = {"caster", "caster", "caster"},
	WARLOCK = {"caster", "caster", "caster"},
	DRUID = {"caster", "physical", "healer"},
}

local DEFAULT_ROLES = {
	WARRIOR = "physical", PALADIN = "physical", HUNTER = "physical", ROGUE = "physical",
	PRIEST = "caster", DEATHKNIGHT = "physical", SHAMAN = "physical", MAGE = "caster",
	WARLOCK = "caster", DRUID = "physical",
}

local DUAL_WIELD_CLASSES = {
	WARRIOR = true, HUNTER = true, ROGUE = true, DEATHKNIGHT = true, SHAMAN = true,
}

-- Whether a weapon may go in the off hand now. The class alone was not enough: a level 14 hunter was offered
-- Daryl's Shortsword for the empty off hand and got "This item cannot be equipped" (hunters and warriors learn
-- Dual Wield at 20, shamans from a talent). The 3.3.5 client has no CanDualWield(), so it asks whether Dual
-- Wield (spell 674, or the shaman talent 30798) is known; without IsSpellKnown, the class list.
local DUAL_WIELD_SPELLS = {674, 30798}
local function canDualWield(class)
	if not DUAL_WIELD_CLASSES[class] then
		return false
	end
	if IsSpellKnown then
		for _, spellId in ipairs(DUAL_WIELD_SPELLS) do
			if IsSpellKnown(spellId) then
				return true
			end
		end
		return false
	end
	return true
end

-- Weapon subclass IDs from ItemSubClass.dbc, keyed by the subtype name GetItemInfo returns.
-- The auction house list is not used: it leaves out hidden subclasses (Exotic, Spears), so its
-- positions do not match the IDs.
local WEAPON_SUBCLASS_IDS = {
	["One-Handed Axes"] = 0, ["Two-Handed Axes"] = 1, ["Bows"] = 2, ["Guns"] = 3, ["One-Handed Maces"] = 4,
	["Two-Handed Maces"] = 5, ["Polearms"] = 6, ["One-Handed Swords"] = 7, ["Two-Handed Swords"] = 8,
	["Staves"] = 10, ["Fist Weapons"] = 13, ["Daggers"] = 15, ["Thrown"] = 16, ["Spears"] = 17,
	["Crossbows"] = 18, ["Wands"] = 19, ["Miscellaneous"] = 14, ["Fishing Poles"] = 20,
}

-- Tools, not weapons: the Skinning Knife, Mining Pick and Blacksmith Hammer (Miscellaneous) and fishing
-- poles have no weapon skill and were offered as upgrades the character could not use in combat.
local TOOL_WEAPON_SUBCLASSES = {[14] = true, [20] = true}

local CLASS_UNUSABLE_WEAPON_SUBCLASSES = {
	WARRIOR = {[19] = true},
	PALADIN = {[2] = true, [3] = true, [10] = true, [13] = true, [15] = true, [16] = true, [18] = true, [19] = true},
	HUNTER = {[4] = true, [5] = true, [19] = true},
	ROGUE = {[1] = true, [5] = true, [6] = true, [8] = true, [10] = true, [19] = true},
	PRIEST = {[0] = true, [1] = true, [2] = true, [3] = true, [5] = true, [6] = true, [7] = true, [8] = true,
		[13] = true, [16] = true, [18] = true},
	DEATHKNIGHT = {[2] = true, [3] = true, [10] = true, [13] = true, [15] = true, [16] = true, [18] = true,
		[19] = true},
	SHAMAN = {[2] = true, [3] = true, [6] = true, [7] = true, [8] = true, [16] = true, [18] = true, [19] = true},
	MAGE = {[0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [8] = true,
		[13] = true, [16] = true, [18] = true},
	WARLOCK = {[0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [8] = true,
		[13] = true, [16] = true, [18] = true},
	DRUID = {[0] = true, [1] = true, [2] = true, [3] = true, [7] = true, [8] = true, [16] = true, [18] = true,
		[19] = true},
}

-- Shamans need the Two-Handed Axes and Maces training for these.
local SHAMAN_TWO_HAND_SUBCLASSES = {[1] = true, [5] = true}

-- What the character has actually learned: a class may use polearms, but only after training them.
-- Keys are weapon subclass IDs or armor subtypes; spells and skill names are checked against the DBCs.
local PROFICIENCIES = {
	{key = 0, spell = 196, skill = "Axes"}, {key = 1, spell = 197, skill = "Two-Handed Axes"},
	{key = 2, spell = 264, skill = "Bows"}, {key = 3, spell = 266, skill = "Guns"},
	{key = 4, spell = 198, skill = "Maces"}, {key = 5, spell = 199, skill = "Two-Handed Maces"},
	{key = 6, spell = 200, skill = "Polearms"}, {key = 7, spell = 201, skill = "Swords"},
	{key = 8, spell = 202, skill = "Two-Handed Swords"}, {key = 10, spell = 227, skill = "Staves"},
	{key = 13, spell = 15590, skill = "Fist Weapons"}, {key = 15, spell = 1180, skill = "Daggers"},
	{key = 16, spell = 2567, skill = "Thrown"}, {key = 18, spell = 5011, skill = "Crossbows"},
	{key = 19, spell = 5009, skill = "Wands"},
	{key = "Cloth", spell = 9078, skill = "Cloth"}, {key = "Leather", spell = 9077, skill = "Leather"},
	{key = "Mail", spell = 8737, skill = "Mail"}, {key = "Plate", spell = 750, skill = "Plate Mail"},
	{key = "Shields", spell = 9116, skill = "Shield"},
}

local PROFICIENCY_ARMOR_TYPES = {Cloth = true, Leather = true, Mail = true, Plate = true, Shields = true}
local RELIC_CLASSES ={Librams = "PALADIN", Idols = "DRUID", Totems = "SHAMAN", Sigils = "DEATHKNIGHT"}

-- Refreshed on every scan. A category with no known proficiency at all means the client gave no
-- answer, so it falls back to the class rules instead of hiding every item.
local knownProficiencies, checkWeaponProficiency, checkArmorProficiency = {}, false, false

local function readProficiencies()
	knownProficiencies, checkWeaponProficiency, checkArmorProficiency = {}, false, false
	local function learn(key)
		knownProficiencies[key] = true
		if type(key) == "number" then
			checkWeaponProficiency = true
		else
			checkArmorProficiency = true
		end
	end
	local keyBySkill = {}
	for _, proficiency in ipairs(PROFICIENCIES) do
		keyBySkill[proficiency.skill] = proficiency.key
		if IsSpellKnown and IsSpellKnown(proficiency.spell) then
			learn(proficiency.key)
		end
	end
	if GetNumSkillLines and GetSkillLineInfo then
		for index = 1, GetNumSkillLines() do
			local name, isHeader = GetSkillLineInfo(index)
			if name and not isHeader and keyBySkill[name] ~= nil then
				learn(keyBySkill[name])
			end
		end
	end
end

local EQUIP_LOCATIONS = {
	INVTYPE_HEAD = {label = "Head", slots = {1}},
	INVTYPE_NECK = {label = "Neck", slots = {2}},
	INVTYPE_SHOULDER = {label = "Shoulder", slots = {3}},
	INVTYPE_CHEST = {label = "Chest", slots = {5}},
	INVTYPE_ROBE = {label = "Chest", slots = {5}},
	INVTYPE_WAIST = {label = "Waist", slots = {6}},
	INVTYPE_LEGS = {label = "Legs", slots = {7}},
	INVTYPE_FEET = {label = "Feet", slots = {8}},
	INVTYPE_WRIST = {label = "Wrist", slots = {9}},
	INVTYPE_HAND = {label = "Hands", slots = {10}},
	INVTYPE_CLOAK = {label = "Back", slots = {15}},
	INVTYPE_FINGER = {label = "Ring", slots = {11, 12}},
	INVTYPE_TRINKET = {label = "Trinket", slots = {13, 14}},
	INVTYPE_WEAPONMAINHAND = {label = "Main hand", slots = {16}},
	INVTYPE_WEAPONOFFHAND = {label = "Off hand", slots = {17}},
	INVTYPE_SHIELD = {label = "Off hand", slots = {17}},
	INVTYPE_HOLDABLE = {label = "Off hand", slots = {17}},
	INVTYPE_2HWEAPON = {label = "Two-hand", slots = {16, 17}, combined = true},
	INVTYPE_RANGED = {label = "Ranged", slots = {18}},
	INVTYPE_RANGEDRIGHT = {label = "Ranged", slots = {18}},
	INVTYPE_THROWN = {label = "Ranged", slots = {18}},
	INVTYPE_RELIC = {label = "Relic", slots = {18}},
}

-- Kun disse slots har cloth/leather/mail/plate. Ringe, halskaeder og cloaks er "Miscellaneous"/Cloth.
local ARMOR_TYPE_SLOTS = {
	INVTYPE_HEAD = true, INVTYPE_SHOULDER = true, INVTYPE_CHEST = true, INVTYPE_ROBE = true,
	INVTYPE_WAIST = true, INVTYPE_LEGS = true, INVTYPE_FEET = true, INVTYPE_WRIST = true,
	INVTYPE_HAND = true,
}

-- Hoejeste armor-type klassen maa bruge: 1 cloth, 2 leather, 3 mail, 4 plate
local function getMaxArmorRank(class, level)
	if class == "WARRIOR" or class == "PALADIN" then
		return level >= 40 and 4 or 3
	elseif class == "DEATHKNIGHT" then
		return 4
	elseif class == "HUNTER" or class == "SHAMAN" then
		return level >= 40 and 3 or 2
	elseif class == "ROGUE" or class == "DRUID" then
		return 2
	end
	return 1
end

-- GetItemInfo gives the subtype in the client's language. The auction house lists the same names in a fixed order
-- (ItemSubClass.dbc's order without the hidden subclasses), so each local name is matched to its English one there.
-- Lists of another length (an unexpected client) leave the names as they are.
local ENGLISH_SUBCLASSES = {
	[1] = {"One-Handed Axes", "Two-Handed Axes", "Bows", "Guns", "One-Handed Maces", "Two-Handed Maces", "Polearms",
		"One-Handed Swords", "Two-Handed Swords", "Staves", "Fist Weapons", "Miscellaneous", "Daggers", "Thrown",
		"Crossbows", "Wands", "Fishing Poles"},
	[2] = {"Miscellaneous", "Cloth", "Leather", "Mail", "Plate", "Shields", "Librams", "Idols", "Totems", "Sigils"},
}
local englishByLocalName

local function englishSubType(subType)
	if not englishByLocalName then
		englishByLocalName = {}
		for classId, english in pairs(ENGLISH_SUBCLASSES) do
			local names = GetAuctionItemSubClasses and {GetAuctionItemSubClasses(classId)} or {}
			if #names == #english then
				for index, name in ipairs(names) do
					englishByLocalName[name] = english[index]
				end
			end
		end
	end
	return subType and englishByLocalName[subType] or subType
end
gearUpgrades.englishSubType = englishSubType

local ARMOR_RANKS = {Cloth = 1, Leather = 2, Mail = 3, Plate = 4}
local function getArmorRank(subType)
	return subType and ARMOR_RANKS[subType] or nil
end

local function canUseWeapon(class, equipLoc, subType)
	local unusableSubclasses = CLASS_UNUSABLE_WEAPON_SUBCLASSES[class]
	if not unusableSubclasses or (equipLoc ~= "INVTYPE_WEAPON" and equipLoc ~= "INVTYPE_WEAPONMAINHAND"
		and equipLoc ~= "INVTYPE_WEAPONOFFHAND" and equipLoc ~= "INVTYPE_2HWEAPON" and equipLoc ~= "INVTYPE_RANGED"
		and equipLoc ~= "INVTYPE_RANGEDRIGHT" and equipLoc ~= "INVTYPE_THROWN") then
		return true
	end
	-- Unknown names (an unexpected client) are allowed rather than hiding every weapon.
	local subclass = subType and WEAPON_SUBCLASS_IDS[subType]
	if TOOL_WEAPON_SUBCLASSES[subclass] then
		return false
	end
	if subclass and checkWeaponProficiency then
		return knownProficiencies[subclass] or false
	end
	if class == "SHAMAN" and SHAMAN_TWO_HAND_SUBCLASSES[subclass] then
		return IsSpellKnown and IsSpellKnown(16268) or false
	end
	if not subclass or not unusableSubclasses[subclass] then
		return true
	end
	return false
end

gearUpgrades.canUseWeapon = canUseWeapon

-- Hjaelper med at faa uncachede items hentet fra serveren (GET_ITEM_INFO_RECEIVED findes ikke i 3.3.5).
local scanTip
local function primeItem(itemLink)
	if not scanTip then
		scanTip = CreateFrame("GameTooltip", "AzerothQuestGearScanTip", UIParent, "GameTooltipTemplate")
	end
	scanTip:SetOwner(UIParent, "ANCHOR_NONE")
	scanTip:SetHyperlink(itemLink)
	scanTip:Hide()
end

local function getActiveTalentTree()
	if not GetNumTalentTabs or not GetTalentTabInfo then
		return nil
	end
	local activeGroup = GetActiveTalentGroup and GetActiveTalentGroup() or 1
	local bestTree, bestPoints = nil, 0
	for tab = 1, GetNumTalentTabs() do
		local ok, _, _, points = pcall(GetTalentTabInfo, tab, false, false, activeGroup)
		points = ok and tonumber(points) or 0
		if points > bestPoints then
			bestTree, bestPoints = tab, points
		end
	end
	return bestTree
end

local function getPlayerWeights()
	local className, class
	if UnitClass then
		className, class = UnitClass("player")
	end
	class = class or ""
	local tree = getActiveTalentTree()
	local role = (tree and CLASS_TALENT_ROLES[class] and CLASS_TALENT_ROLES[class][tree]) or DEFAULT_ROLES[class] or "physical"
	local weights = {}
	for stat, weight in pairs(ROLE_WEIGHTS[role]) do
		weights[stat] = weight
	end
	local primaryStat
	if role == "caster" or role == "healer" then
		primaryStat = "INTELLECT"
	elseif role == "tank" then
		primaryStat = class == "DRUID" and "AGILITY" or "STRENGTH"
	elseif class == "HUNTER" or class == "ROGUE" or class == "DRUID" or class == "SHAMAN" then
		primaryStat = "AGILITY"
	else
		primaryStat = "STRENGTH"
	end
	weights[primaryStat] = (weights[primaryStat] or 0) + 0.5
	weights.RANGED_DPS = RANGED_DPS_WEIGHTS[role]
	return class, className or class, role, weights
end

local function scoreStats(stats, weights, isRanged)
	if type(stats) ~= "table" then
		return nil
	end
	local score, hasWeightedStat = 0, false
	for key, value in pairs(stats) do
		local stat = STAT_NAMES[key] or key
		local weight = weights[stat]
		if isRanged and stat == "DPS" and weights.RANGED_DPS then
			weight = weights.RANGED_DPS
		end
		value = tonumber(value)
		if weight and value and value ~= 0 then
			score = score + value * weight
			hasWeightedStat = true
		end
	end
	if not hasWeightedStat then
		return nil
	end
	return score
end

-- For tests.
gearUpgrades.scoreStats = scoreStats
gearUpgrades.ROLE_WEIGHTS = ROLE_WEIGHTS

local function getItemScore(itemLink, weights, isRanged)
	if not GetItemStats then
		return nil
	end
	local ok, stats = pcall(GetItemStats, itemLink)
	if not ok then
		return nil
	end
	return scoreStats(stats, weights, isRanged)
end

-- Returnerer status ("ok" / "skip" / "uncached") + data.
local function inspectItem(itemLink, class, level)
	local name, _, _, itemLevel, requiredLevel, _, subType, _, equipLoc = GetItemInfo(itemLink)
	if not name then
		return "uncached"
	end
	subType = englishSubType(subType)
	if (tonumber(requiredLevel) or 0) > level then
		return "skip"
	end
	if not canUseWeapon(class, equipLoc, subType) then
		return "skip"
	end
	if IsEquippableItem and not IsEquippableItem(itemLink) then
		return "skip"
	end
	local group
	if equipLoc == "INVTYPE_WEAPON" then
		group = {
			label = "One hand",
			slots = canDualWield(class) and {16, 17} or {16},
		}
	elseif equipLoc == "INVTYPE_WEAPONOFFHAND" and not canDualWield(class) then
		return "skip"
	else
		group = EQUIP_LOCATIONS[equipLoc]
	end
	if not group then
		return "skip"
	end
	if RELIC_CLASSES[subType] and RELIC_CLASSES[subType] ~= class then
		return "skip"
	end
	if (ARMOR_TYPE_SLOTS[equipLoc] or equipLoc == "INVTYPE_SHIELD") and checkArmorProficiency
		and PROFICIENCY_ARMOR_TYPES[subType] and not knownProficiencies[subType] then
		return "skip"
	end
	if ARMOR_TYPE_SLOTS[equipLoc] then
		local rank = getArmorRank(subType)
		if rank and rank > getMaxArmorRank(class, level) then
			return "skip"
		end
	end
	return "ok", group, name, itemLevel
end

local function getBaseline(group, equippedScores, twoHandEquipped)
	if group.combined then
		local mainHand, offHand = equippedScores[16], equippedScores[17]
		if mainHand == false or offHand == false then
			return nil
		end
		return (mainHand or 0) + (offHand or 0)
	end
	if twoHandEquipped and (group.slots[1] == 16 or group.slots[1] == 17) then
		-- Kun vaaben/off-hand: et 1H-vaaben erstatter to-haandsvaabnet; off-hand-items kan ikke sammenlignes.
		if #group.slots == 1 and group.slots[1] == 17 then
			return nil
		end
		return equippedScores[16] or nil, 16
	end
	local baseline, baselineSlot
	for _, slot in ipairs(group.slots) do
		local score = equippedScores[slot]
		if score ~= false and (baseline == nil or score < baseline) then
			baseline, baselineSlot = score, slot
		end
	end
	return baseline, baselineSlot
end

-- Quest tools: equippable items a guide quest has you use (task.useItemId), such as Morbent's Bane
-- for Morbent Fel. While the quest is active the advisor never suggests swapping one out and offers
-- to equip it from the bags; once the quest is done it points back to the gear the tool replaced.
local QUEST_TOOL_GAIN = 1000000
gearUpgrades.replacedByQuestTool = {} -- slot -> item ID of the gear a quest tool replaced

local function itemIdOf(itemLink)
	return itemLink and tonumber(itemLink:match("item:(%d+)")) or nil
end

local function getActiveQuestTools()
	local tools = {}
	local guide = addon.state and addon.state.activeGuide
	local getQuestTaskState = addon.QuestState and addon.QuestState.getQuestTaskState
	if not guide or not getQuestTaskState then
		return tools
	end
	for _, step in ipairs(guide.steps or {}) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.useItemId and not tools[task.useItemId]
				and getQuestTaskState(task) == "active" then
				tools[task.useItemId] = task
			end
		end
	end
	return tools
end

-- Worn items that do their work in certain zones keep their slot there, whatever their stats: Scourgestones only
-- drop while the Argent Dawn Commission is worn, and in the Plaguelands any trinket outscored it.
local KEPT_IN_ZONES = {
	[12846] = {["Western Plaguelands"] = true, ["Eastern Plaguelands"] = true, Stratholme = true, Scholomance = true},
}
gearUpgrades.KEPT_IN_ZONES = KEPT_IN_ZONES

local function findUpgradeSuggestions()
	local class, className, role, weights = getPlayerWeights()
	local level = UnitLevel and UnitLevel("player") or 1
	local uncached = 0
	readProficiencies()

	-- false = udstyret item er ikke cachet endnu (ukendt), 0 = tomt slot eller item uden nyttige stats
	local equippedScores = {}
	local twoHandEquipped = false
	for slot = 1, 19 do
		local itemLink = GetInventoryItemLink and GetInventoryItemLink("player", slot)
		if not itemLink then
			equippedScores[slot] = 0
		elseif not GetItemInfo(itemLink) then
			primeItem(itemLink)
			uncached = uncached + 1
			equippedScores[slot] = false
		else
			equippedScores[slot] = getItemScore(itemLink, weights, slot == 18) or 0
			if slot == 16 and select(9, GetItemInfo(itemLink)) == "INVTYPE_2HWEAPON" then
				twoHandEquipped = true
			end
		end
	end

	-- A worn quest tool keeps its slot until the quest is done; worn gear that a tool once replaced
	-- is back where it belongs.
	local questTools, heldTools = getActiveQuestTools(), {}
	for slot = 1, 19 do
		local equippedId = itemIdOf(GetInventoryItemLink and GetInventoryItemLink("player", slot))
		local tool = equippedId and questTools[equippedId]
		if tool then
			equippedScores[slot] = false
			heldTools[tool.useItemId] = true
		end
		local keptZones = equippedId and KEPT_IN_ZONES[equippedId]
		if keptZones and GetRealZoneText and keptZones[GetRealZoneText()] then
			equippedScores[slot] = false
		end
		if equippedId and gearUpgrades.replacedByQuestTool[slot] == equippedId then
			gearUpgrades.replacedByQuestTool[slot] = nil
		end
	end

	local suggestionsBySlot = {}
	local seenItems = {}
	-- Naar et 2H-vaaben er udstyret, vurderes 1H + off-hand samlet (se bunden af funktionen)
	local mains, offs = {}, {}
	local upgrades = {}  -- alle links der er en upgrade (bruges til gron pil paa item-knapper)
	local function considerItem(itemLink, source, order, bag)
		if not itemLink or seenItems[itemLink] then
			return
		end
		seenItems[itemLink] = true
		local status, group, itemName, itemLevel = inspectItem(itemLink, class, level)
		if status == "uncached" then
			primeItem(itemLink)
			uncached = uncached + 1
			return
		end
		if status ~= "ok" then
			return
		end
		local tool = questTools[itemIdOf(itemLink)]
		if tool then
			if not heldTools[tool.useItemId] and source ~= "Quest reward" then
				upgrades[itemLink] = true
				local toolSlot = group.slots[1]
				suggestionsBySlot["quest:" .. tool.useItemId] = {
					name = itemName, link = itemLink, label = group.label, score = 0, baseline = 0,
					gain = QUEST_TOOL_GAIN, order = order, key = "quest:" .. tool.useItemId, itemLevel = itemLevel,
					role = role, source = source, bag = bag, slot = order, replaces = {toolSlot},
					questTask = tool, equip = {{link = itemLink, slot = toolSlot}},
				}
			end
			return
		end
		if twoHandEquipped and not group.combined and (group.slots[1] == 16 or group.slots[1] == 17) then
			local weaponScore = getItemScore(itemLink, weights)
			if weaponScore then
				local entry = {
					name = itemName, link = itemLink, score = weaponScore,
					order = order, source = source, itemLevel = itemLevel, bag = bag,
				}
				if group.slots[1] == 16 then
					mains[#mains + 1] = entry
				end
				if group.slots[1] == 17 or group.slots[2] == 17 then
					offs[#offs + 1] = entry
				end
			end
			return
		end
		local candidateScore = getItemScore(itemLink, weights, group.slots[1] == 18)
		local baseline, baselineSlot = getBaseline(group, equippedScores, twoHandEquipped)
		if candidateScore and baseline and candidateScore > baseline then
			upgrades[itemLink] = true
			local key = group.label .. ":" .. table.concat(group.slots, ",") .. (group.combined and ":combined" or "")
			local current = suggestionsBySlot[key]
			local gain = candidateScore - baseline
			if not current or gain > current.gain then
				suggestionsBySlot[key] = {
					name = itemName,
					link = itemLink,
					label = group.label,
					score = candidateScore,
					baseline = baseline,
					gain = gain,
					combined = group.combined,
					order = order,
					key = key,
					itemLevel = itemLevel,
					role = role,
					source = source,
					bag = bag,
					slot = order,
					replaces = group.combined and {16, 17} or {baselineSlot},
					equip = {{link = itemLink, slot = baselineSlot}},
				}
			end
		end
	end

	if GetContainerNumSlots and GetContainerItemLink then
		for bag = 0, NUM_BAG_SLOTS or 4 do
			for slot = 1, GetContainerNumSlots(bag) do
				considerItem(GetContainerItemLink(bag, slot), "Bags", slot, bag)
			end
		end
	end
	if GetQuestItemLink then
		local function considerQuestItems(buttonType, itemCount)
			for index = 1, itemCount do
				considerItem(GetQuestItemLink(buttonType, index), "Quest reward", index)
			end
		end
		if GetNumQuestChoices then
			considerQuestItems("choice", GetNumQuestChoices())
		end
		if GetNumQuestRewards then
			considerQuestItems("reward", GetNumQuestRewards())
		end
	end

	if twoHandEquipped and equippedScores[16] ~= false and #mains > 0 then
		local base = equippedScores[16] or 0
		local best
		local function offer(gain, main, off)
			if gain > 0 and (not best or gain > best.gain) then
				best = {main = main, off = off, gain = gain}
			end
		end
		for _, main in ipairs(mains) do
			offer(main.score - base, main, nil)
			for _, off in ipairs(offs) do
				if off.link ~= main.link then
					offer(main.score + off.score - base, main, off)
				end
			end
		end
		if best then
			local main, off = best.main, best.off
			upgrades[main.link] = true
			if off then
				upgrades[off.link] = true
			end
			local fromReward = main.source == "Quest reward" or (off and off.source == "Quest reward")
			suggestionsBySlot["weapons:combo"] = {
				name = off and (main.name .. " + " .. off.name) or main.name,
				link = off and (main.link .. " + " .. off.link) or main.link,
				label = off and "Main hand + Off hand" or "One hand",
				score = main.score + (off and off.score or 0),
				baseline = base,
				gain = best.gain,
				order = main.order,
				key = "weapons:combo",
				itemLevel = main.itemLevel,
				role = role,
				source = fromReward and "Quest reward" or main.source,
				bag = main.bag,
				slot = main.order,
				replaces = {16},
				equip = off and {{link = main.link, slot = 16}, {link = off.link, slot = 17}}
					or {{link = main.link, slot = 16}},
			}
		end
	end

	local suggestions = {}
	for _, suggestion in pairs(suggestionsBySlot) do
		for _, step in ipairs(suggestion.equip or {}) do
			if gearUpgrades.replacedByQuestTool[step.slot] == itemIdOf(step.link) then
				suggestion.reason = "Quest done: put it back on"
			end
		end
		suggestions[#suggestions + 1] = suggestion
	end
	table.sort(suggestions, function(left, right)
		if left.gain ~= right.gain then
			return left.gain > right.gain
		end
		return left.order < right.order
	end)
	return suggestions, role, className, uncached, upgrades
end

gearUpgrades.FindUpgrades = findUpgradeSuggestions

local function createPanel()
	local panel = AceGUI:Create("Window")
	panel:SetTitle("Gear upgrade advisor")
	panel:SetLayout("Flow")
	panel:SetWidth(420)
	panel:SetHeight(300)
	panel:Hide()
	panel:SetCallback("OnClose", function()
		if gearUpgrades.enabled then
			if addon.SetGearUpgradeAdvisorEnabled then
				addon:SetGearUpgradeAdvisorEnabled(false)
			else
				gearUpgrades:SetEnabled(false)
			end
		end
	end)
	return panel
end

-- Groen pil paa standardtasker, Bagnon og quest reward-vinduet. The addon ships its own arrow:
-- the Blizzard UI-MicroStream textures only exist from Cataclysm on, so 3.3.5 drew nothing.
local ARROW_TEXTURE = "Interface\\AddOns\\AzerothQuest\\Textures\\UpgradeArrow"

local function setArrow(button, show)
	if show then
		if not button.aqUpgradeArrow then
			local arrow = button:CreateTexture(nil, "OVERLAY")
			arrow:SetTexture(ARROW_TEXTURE)
			arrow:SetWidth(18)
			arrow:SetHeight(18)
			-- Top left stays clear of the stack count (bottom right) and Bagnon's quality border text.
			arrow:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
			button.aqUpgradeArrow = arrow
		end
		button.aqUpgradeArrow:Show()
	elseif button.aqUpgradeArrow then
		button.aqUpgradeArrow:Hide()
	end
end

local function updateBagFrame(frame)
	if not frame or not frame.GetName then
		return
	end
	local name = frame:GetName()
	local bag = frame:GetID()
	local upgrades = gearUpgrades.upgradeLinks or {}
	for index = 1, frame.size or 0 do
		local button = _G[name .. "Item" .. index]
		if button then
			local link = GetContainerItemLink(bag, button:GetID())
			setArrow(button, link and upgrades[link])
		end
	end
end

local function updateQuestOverlays()
	local upgrades = gearUpgrades.upgradeLinks or {}
	local rewardPanelShown = QuestFrameRewardPanel and QuestFrameRewardPanel:IsShown()
	for index = 1, 20 do
		local button = _G["QuestInfoItem" .. index]
		if not button then
			break
		end
		local show = false
		if rewardPanelShown and button:IsShown() and button.type and GetQuestItemLink then
			local link = GetQuestItemLink(button.type, button:GetID())
			show = link and upgrades[link] or false
		end
		setArrow(button, show)
	end
end

local function updateBagnonItem(button)
	if not button or not button.GetFrameID or button:GetFrameID() ~= "inventory" then
		return
	end
	local link
	if button.GetItem and (not button.IsCached or not button:IsCached()) then
		link = button:GetItem()
	end
	local upgrades = gearUpgrades.upgradeLinks or {}
	setArrow(button, link and upgrades[link])
end

local function hookBagnonItemSlots()
	local itemSlots = _G.Bagnon and _G.Bagnon.ItemSlot
	if not itemSlots or itemSlots.aqUpgradeArrowHooked or not hooksecurefunc then
		return
	end
	hooksecurefunc(itemSlots, "Update", updateBagnonItem)
	itemSlots.aqUpgradeArrowHooked = true
end

local function updateBagnonOverlays()
	local bagnon = _G.Bagnon
	local frame = bagnon and bagnon.GetFrame and bagnon:GetFrame("inventory")
	local itemFrame = frame and frame.GetItemFrame and frame:GetItemFrame()
	for _, button in pairs(itemFrame and itemFrame.itemSlots or {}) do
		updateBagnonItem(button)
	end
end

local function updateOverlays()
	hookBagnonItemSlots()
	for index = 1, NUM_CONTAINER_FRAMES or 13 do
		local frame = _G["ContainerFrame" .. index]
		if frame and frame:IsShown() then
			updateBagFrame(frame)
		end
	end
	updateBagnonOverlays()
	updateQuestOverlays()
end

if ContainerFrame_Update then
	hooksecurefunc("ContainerFrame_Update", updateBagFrame)
end
if QuestInfo_ShowRewards then
	hooksecurefunc("QuestInfo_ShowRewards", updateQuestOverlays)
end

-- Equip-knap: skifter udstyr via EquipItemByName. Flere trin (1H + off-hand) koeres med lidt mellemrum,
-- saa serveren naar at flytte det foerste item foer det naeste.
local equipQueue, equipWait = {}, 0
local equipFrame = CreateFrame("Frame")
equipFrame:Hide()
equipFrame:SetScript("OnUpdate", function(self, elapsed)
	equipWait = equipWait - elapsed
	if equipWait > 0 then
		return
	end
	local step = table.remove(equipQueue, 1)
	if step then
		EquipItemByName(step.link, step.slot)
	end
	if #equipQueue > 0 then
		equipWait = 0.6
	else
		self:Hide()
	end
end)

local function equipSuggestion(suggestion)
	if InCombatLockdown() then
		addon:Print("Cannot swap gear in combat.")
		return
	end
	if not suggestion.equip then
		return
	end
	for index = #equipQueue, 1, -1 do
		equipQueue[index] = nil
	end
	for index, step in ipairs(suggestion.equip) do
		equipQueue[index] = step
		-- Remember what a quest tool replaces, to suggest it again when the quest is done.
		local replacedId = suggestion.questTask and itemIdOf(GetInventoryItemLink("player", step.slot))
		if replacedId then
			gearUpgrades.replacedByQuestTool[step.slot] = replacedId
		end
	end
	addon:Print(("Equipping %s"):format(suggestion.link))
	equipWait = 0
	equipFrame:Show()
end

gearUpgrades.Equip = equipSuggestion

-- Debounce + retry: BAG_UPDATE fyrer mange gange i toek, og uncachede items skal proeves igen.
local driver = CreateFrame("Frame")
driver:Hide()
local waitLeft, retries = 0, 0
local refreshPanel

local function scheduleRefresh(delay)
	waitLeft = delay
	driver:Show()
end

driver:SetScript("OnUpdate", function(self, elapsed)
	waitLeft = waitLeft - elapsed
	if waitLeft <= 0 then
		self:Hide()
		refreshPanel(true)
	end
end)

function refreshPanel(isRetry)
	if not isRetry then
		retries = 0
	end
	local suggestions, role, className, uncached, upgrades = findUpgradeSuggestions()
	gearUpgrades.suggestions = suggestions
	gearUpgrades.upgradeLinks = upgrades
	updateOverlays()
	if addon.GearPopup and uncached == 0 then
		addon.GearPopup.offer(suggestions, role)
	end
	if uncached > 0 and retries < MAX_RETRIES then
		retries = retries + 1
		scheduleRefresh(1)
	end
	if not gearUpgrades.enabled then
		return
	end
	gearUpgrades.panel = gearUpgrades.panel or createPanel()
	gearUpgrades.panel:SetTitle(("Gear upgrades - %s %s"):format(className, role))
	gearUpgrades.panel:ReleaseChildren()
	if #suggestions == 0 then
		local emptyText = AceGUI:Create("Label")
		emptyText:SetFullWidth(true)
		emptyText:SetText(uncached > 0 and "Loading item info..." or "No bag or quest reward upgrades found.")
		gearUpgrades.panel:AddChild(emptyText)
	else
		for index, suggestion in ipairs(suggestions) do
			if index > MAX_ROWS then
				break
			end
			local fromBags = suggestion.source ~= "Quest reward"
			local source = fromBags and "Bag: " or "Reward: "
			local row = AceGUI:Create("Label")
			local benefit = suggestion.questTask
				and ("needed for " .. suggestion.questTask.text:gsub("%s*%(%d+%)$", ""))
				or ("+%.1f score"):format(suggestion.gain)
			row:SetText(("%s%s  %s  %s"):format(source, suggestion.label, benefit, suggestion.link))
			row:SetColor(0.9, 0.94, 1)
			if fromBags and suggestion.equip then
				-- Quest rewards ligger ikke i tasken endnu, saa de faar ingen knap
				row:SetRelativeWidth(0.78)
				gearUpgrades.panel:AddChild(row)
				local button = AceGUI:Create("Button")
				button:SetText("Equip")
				button:SetRelativeWidth(0.2)
				button:SetCallback("OnClick", function()
					equipSuggestion(suggestion)
				end)
				gearUpgrades.panel:AddChild(button)
			else
				row:SetFullWidth(true)
				gearUpgrades.panel:AddChild(row)
			end
		end
	end
	gearUpgrades.panel:DoLayout()
end

local function showPanel(panel)
	panel:Show()
	local frame = panel.frame
	if frame then
		frame:SetFrameStrata("FULLSCREEN_DIALOG")
		frame:SetToplevel(true)
		frame:SetAlpha(1)
		frame:ClearAllPoints()
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		frame:Show()
		if frame.Raise then
			frame:Raise()
		end
	end
end

function gearUpgrades:SetEnabled(enabled)
	self.enabled = enabled and true or false
	if self.enabled then
		self.panel = self.panel or createPanel()
		refreshPanel()
		showPanel(self.panel)
	else
		if self.panel then
			self.panel:Hide()
		end
	end
end

function gearUpgrades:Refresh()
	scheduleRefresh(0.3)
	retries = 0
end

function gearUpgrades:IsPanelShown()
	local frame = self.panel and self.panel.frame
	return frame and frame.IsShown and frame:IsShown() or false
end

function gearUpgrades:GetPanelStatus()
	local frame = self.panel and self.panel.frame
	if not frame then
		return "missing"
	end
	local shown = frame.IsShown and frame:IsShown() or false
	local visible = frame.IsVisible and frame:IsVisible() or false
	local width = frame.GetWidth and frame:GetWidth() or 0
	local height = frame.GetHeight and frame:GetHeight() or 0
	return ("shown=%s visible=%s size=%dx%d"):format(
		shown and "yes" or "no", visible and "yes" or "no", width, height)
end

-- Pilene skal vaere der selvom panelet er lukket, saa beregn ved login
local loginFrame = CreateFrame("Frame")
loginFrame:RegisterEvent("ADDON_LOADED")
loginFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
loginFrame:SetScript("OnEvent", function(_, event, addonName)
	if event == "ADDON_LOADED" and addonName == "Bagnon" then
		hookBagnonItemSlots()
		updateBagnonOverlays()
	elseif event == "PLAYER_ENTERING_WORLD" then
		gearUpgrades:Refresh()
	end
end)

-- Diagnose: /aqgear skriver til chatten hvorfor items bliver (ikke) foreslaaet
local function out(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99AQ gear:|r " .. tostring(msg))
end

local function dumpStats(itemLink)
	if not GetItemStats then
		return "GetItemStats missing"
	end
	local ok, stats = pcall(GetItemStats, itemLink)
	if not ok then
		return "error: " .. tostring(stats)
	end
	if type(stats) ~= "table" then
		return "returned " .. type(stats)
	end
	local parts = {}
	for key, value in pairs(stats) do
		parts[#parts + 1] = key .. "=" .. tostring(value)
	end
	return #parts > 0 and table.concat(parts, ", ") or "(empty table)"
end

function gearUpgrades:Debug()
	local ok, err = pcall(function()
		local class, _, role, weights = getPlayerWeights()
		local level = UnitLevel("player")
		out(("class=%s role=%s level=%d tree=%s enabled=%s panel=%s"):format(
			tostring(class), role, level, tostring(getActiveTalentTree()),
			tostring(self.enabled), self:GetPanelStatus()))
		if not self.enabled then
			out("Advisor is OFF - use /aq gear on")
		end
		readProficiencies()
		local learned = {}
		for _, proficiency in ipairs(PROFICIENCIES) do
			if knownProficiencies[proficiency.key] then
				learned[#learned + 1] = proficiency.skill
			end
		end
		out(("proficiencies (weapons %s, armor %s): %s"):format(
			checkWeaponProficiency and "checked" or "class rules", checkArmorProficiency and "checked" or "class rules",
			#learned > 0 and table.concat(learned, ", ") or "none found"))
		out("--- equipped ---")
		for slot = 1, 19 do
			local link = GetInventoryItemLink("player", slot)
			if link then
				out(("slot %d %s score=%s | %s"):format(slot, link, tostring(getItemScore(link, weights, slot == 18)), dumpStats(link)))
			end
		end
		out("--- bags (equippable only) ---")
		local shown = 0
		for bag = 0, NUM_BAG_SLOTS or 4 do
			for slot = 1, GetContainerNumSlots(bag) do
				local link = GetContainerItemLink(bag, slot)
				if link and shown < 15 then
					local name, _, _, _, reqLevel, _, subType, _, equipLoc = GetItemInfo(link)
					if not name or (equipLoc and equipLoc ~= "") then
						shown = shown + 1
						local status = inspectItem(link, class, level)
						out(("%s name=%s equipLoc=%s subType=%s req=%s equippable=%s status=%s score=%s | %s"):format(
							link, tostring(name), tostring(equipLoc), tostring(subType), tostring(reqLevel),
							tostring(IsEquippableItem and IsEquippableItem(link)), status,
							tostring(getItemScore(link, weights, EQUIP_LOCATIONS[equipLoc] and EQUIP_LOCATIONS[equipLoc].slots[1] == 18)), dumpStats(link)))
					end
				end
			end
		end
		local suggestions, _, _, uncached = findUpgradeSuggestions()
		out(("--- result: %d suggestions, %d uncached ---"):format(#suggestions, uncached))
		for _, s in ipairs(suggestions) do
			out(("%s %s gain=%.2f (score %.2f vs baseline %.2f)"):format(s.label, s.link, s.gain, s.score, s.baseline))
		end
	end)
	if not ok then
		out("LUA ERROR: " .. tostring(err))
	end
end

SLASH_AQGEAR1 = "/aqgear"
SlashCmdList["AQGEAR"] = function()
	gearUpgrades:Debug()
end
