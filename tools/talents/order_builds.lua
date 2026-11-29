-- Orders leveling talent builds into the order points can be spent, from level 10 to 80 (71 points).
-- Each spec below is a priority list of {talent, rank}; the order follows the 3.3.5a trees
-- (tools/talents/talent_reference.lua): every point goes to the first talent in the list that can take one
-- (its tier opened by 5 points per tier in its tree, its prerequisite met). Prints the builds as Lua for
-- TalentBuilds.lua, and fails when a list cannot reach 71 points or names an unknown talent.
--
-- Usage (from the AzerothQuest root): lua tools/talents/order_builds.lua > builds.txt
local reference = dofile("tools/talents/talent_reference.lua")
local POINTS = 71
local failed = false

local SPECS = {
	WARRIOR = {
		{"Fury Leveling", {{"Cruelty", 5}, {"Unbridled Wrath", 5}, {"Blood Craze", 3}, {"Commanding Presence", 2},
			{"Dual Wield Specialization", 5}, {"Enrage", 5}, {"Precision", 3}, {"Death Wish", 1}, {"Flurry", 5},
			{"Bloodthirst", 1}, {"Intensify Rage", 3}, {"Improved Whirlwind", 2}, {"Improved Berserker Stance", 5},
			{"Rampage", 1}, {"Bloodsurge", 3}, {"Unending Fury", 5}, {"Titan's Grip", 1},
			{"Improved Heroic Strike", 3}, {"Improved Charge", 2}, {"Tactical Mastery", 3}, {"Impale", 2},
			{"Deep Wounds", 3}, {"Anger Management", 1}, {"Improved Rend", 2}}},
		{"Protection Leveling", {{"Improved Thunder Clap", 3}, {"Shield Specialization", 5}, {"Incite", 3},
			{"Improved Revenge", 2}, {"Shield Mastery", 2}, {"Toughness", 5}, {"Puncture", 3}, {"Concussion Blow", 1},
			{"One-Handed Weapon Specialization", 5}, {"Improved Defensive Stance", 2}, {"Vigilance", 1},
			{"Focused Rage", 3}, {"Vitality", 3}, {"Devastate", 1}, {"Critical Block", 3}, {"Warbringer", 1},
			{"Sword and Board", 3}, {"Damage Shield", 2}, {"Last Stand", 1}, {"Improved Bloodrage", 2},
			{"Anticipation", 4}, {"Shockwave", 1}, {"Improved Heroic Strike", 3}, {"Improved Charge", 2}, {"Tactical Mastery", 3},
			{"Improved Rend", 2}, {"Deflection", 5}}},
	},
	PALADIN = {
		{"Protection Leveling", {{"Divinity", 5}, {"Divine Strength", 5}, {"Improved Righteous Fury", 3},
			{"Toughness", 5}, {"Divine Sacrifice", 1}, {"Divine Guardian", 2}, {"Improved Devotion Aura", 3},
			{"Blessing of Sanctuary", 1}, {"Sacred Duty", 2}, {"One-Handed Weapon Specialization", 3},
			{"Spiritual Attunement", 2}, {"Holy Shield", 1}, {"Ardent Defender", 3}, {"Redoubt", 3},
			{"Combat Expertise", 3}, {"Touched by the Light", 3}, {"Avenger's Shield", 1},
			{"Guarded by the Light", 2}, {"Shield of the Templar", 3}, {"Judgements of the Just", 2},
			{"Hammer of the Righteous", 1}, {"Stoicism", 3}, {"Anticipation", 4}, {"Benediction", 5}, {"Improved Judgements", 2},
			{"Heart of the Crusader", 3}}},
		{"Holy Leveling", {{"Spiritual Focus", 5}, {"Healing Light", 3}, {"Divine Intellect", 5}, {"Illumination", 5},
			{"Aura Mastery", 1}, {"Improved Blessing of Wisdom", 2}, {"Divine Favor", 1}, {"Sanctified Light", 3},
			{"Holy Power", 5}, {"Light's Grace", 3}, {"Holy Shock", 1}, {"Blessed Life", 3}, {"Holy Guidance", 5},
			{"Divine Illumination", 1}, {"Judgements of the Pure", 5}, {"Infusion of Light", 2},
			{"Enlightened Judgements", 2}, {"Beacon of Light", 1}, {"Purifying Power", 2}, {"Seals of the Pure", 5},
			{"Benediction", 5}, {"Improved Judgements", 2}, {"Heart of the Crusader", 3}, {"Conviction", 5}}},
	},
	HUNTER = {
		{"Marksmanship Leveling", {{"Lethal Shots", 5}, {"Careful Aim", 3}, {"Mortal Shots", 5}, {"Aimed Shot", 1},
			{"Go for the Throat", 2}, {"Rapid Killing", 2}, {"Improved Arcane Shot", 3}, {"Efficiency", 5},
			{"Readiness", 1}, {"Improved Stings", 3}, {"Barrage", 3}, {"Combat Experience", 2},
			{"Ranged Weapon Specialization", 3}, {"Piercing Shots", 3}, {"Trueshot Aura", 1}, {"Improved Barrage", 3},
			{"Master Marksman", 5}, {"Silencing Shot", 1}, {"Improved Steady Shot", 3}, {"Wild Quiver", 3},
			{"Marked for Death", 5}, {"Chimera Shot", 1}, {"Improved Aspect of the Hawk", 5}, {"Focused Fire", 2},
			{"Thick Hide", 3}}},
		{"Survival Leveling", {{"Improved Tracking", 5}, {"Savage Strikes", 2}, {"Surefooted", 3},
			{"Survival Instincts", 2}, {"Survivalist", 5}, {"T.N.T.", 3}, {"Lock and Load", 3}, {"Hunter vs. Wild", 3},
			{"Killer Instinct", 3}, {"Lightning Reflexes", 5}, {"Expose Weakness", 3}, {"Thrill of the Hunt", 3},
			{"Wyvern Sting", 1}, {"Master Tactician", 5}, {"Sniper Training", 3}, {"Black Arrow", 1},
			{"Hunting Party", 3}, {"Explosive Shot", 1}, {"Lethal Shots", 5}, {"Careful Aim", 3}, {"Mortal Shots", 5},
			{"Go for the Throat", 2}, {"Improved Arcane Shot", 3}}},
	},
	ROGUE = {
		{"Assassination Leveling", {{"Malice", 5}, {"Improved Eviscerate", 3}, {"Ruthlessness", 3},
			{"Puncturing Wounds", 3}, {"Lethality", 5}, {"Vigor", 1}, {"Vile Poisons", 3}, {"Improved Poisons", 5},
			{"Cold Blood", 1}, {"Quick Recovery", 2}, {"Seal Fate", 5}, {"Murder", 2}, {"Overkill", 1},
			{"Focused Attacks", 3}, {"Find Weakness", 3}, {"Master Poisoner", 3}, {"Mutilate", 1},
			{"Turn the Tables", 3}, {"Cut to the Chase", 5}, {"Hunger For Blood", 1},
			{"Dual Wield Specialization", 5}, {"Precision", 5}, {"Improved Slice and Dice", 2}, {"Improved Gouge", 3}}},
		{"Subtlety Leveling", {{"Relentless Strikes", 5}, {"Opportunity", 2}, {"Camouflage", 3}, {"Serrated Blades", 3},
			{"Master of Deception", 3}, {"Elusiveness", 2}, {"Heightened Senses", 2}, {"Enveloping Shadows", 3},
			{"Setup", 3}, {"Dirty Tricks", 2},
			{"Ghostly Strike", 1}, {"Initiative", 3}, {"Improved Ambush", 2}, {"Preparation", 1}, {"Dirty Deeds", 2},
			{"Hemorrhage", 1}, {"Master of Subtlety", 3}, {"Deadliness", 5}, {"Premeditation", 1}, {"Cheat Death", 3},
			{"Sinister Calling", 5}, {"Honor Among Thieves", 3}, {"Shadowstep", 1}, {"Waylay", 2},
			{"Slaughter from the Shadows", 5}, {"Shadow Dance", 1}, {"Malice", 5}, {"Ruthlessness", 3},
			{"Improved Eviscerate", 2}, {"Lethality", 5}, {"Puncturing Wounds", 3}, {"Vigor", 1}}},
	},
	PRIEST = {
		{"Discipline Leveling", {{"Twin Disciplines", 5}, {"Improved Inner Fire", 3},
			{"Improved Power Word: Fortitude", 2}, {"Meditation", 3}, {"Inner Focus", 1},
			{"Improved Power Word: Shield", 3}, {"Mental Agility", 3}, {"Soul Warding", 1}, {"Mental Strength", 5},
			{"Focused Power", 2}, {"Enlightenment", 3}, {"Power Infusion", 1}, {"Improved Flash Heal", 3},
			{"Focused Will", 3}, {"Renewed Hope", 2}, {"Rapture", 3}, {"Aspiration", 2}, {"Divine Aegis", 3},
			{"Pain Suppression", 1}, {"Grace", 2}, {"Borrowed Time", 5}, {"Penance", 1}, {"Spirit Tap", 3},
			{"Improved Spirit Tap", 2}, {"Darkness", 5}, {"Improved Shadow Word: Pain", 2}, {"Mind Flay", 1},
			{"Shadow Affinity", 3}}},
		{"Holy Leveling", {{"Holy Specialization", 5}, {"Improved Renew", 3}, {"Divine Fury", 5}, {"Inspiration", 3},
			{"Improved Healing", 3}, {"Searing Light", 2}, {"Spirit of Redemption", 1}, {"Spiritual Guidance", 5},
			{"Surge of Light", 2}, {"Spiritual Healing", 5}, {"Holy Concentration", 3}, {"Empowered Healing", 5},
			{"Serendipity", 3}, {"Body and Soul", 2}, {"Circle of Healing", 1}, {"Empowered Renew", 3},
			{"Test of Faith", 3}, {"Divine Providence", 5}, {"Guardian Spirit", 1}, {"Twin Disciplines", 5},
			{"Improved Inner Fire", 3}, {"Improved Power Word: Fortitude", 2}, {"Inner Focus", 1}, {"Meditation", 3}}},
	},
	DEATHKNIGHT = {
		{"Frost Leveling", {{"Improved Icy Touch", 3}, {"Runic Power Mastery", 2}, {"Black Ice", 5}, {"Icy Talons", 5},
			{"Nerves of Cold Steel", 3}, {"Annihilation", 3}, {"Killing Machine", 5}, {"Chill of the Grave", 2},
			{"Deathchill", 1}, {"Glacier Rot", 3}, {"Improved Icy Talons", 1}, {"Merciless Combat", 2}, {"Rime", 3},
			{"Blood of the North", 3}, {"Threat of Thassarian", 3}, {"Frost Strike", 1}, {"Guile of Gorefiend", 3},
			{"Lichborne", 1}, {"Tundra Stalker", 5}, {"Howling Blast", 1}, {"Butchery", 2}, {"Subversion", 3},
			{"Bladed Armor", 5}, {"Dark Conviction", 5}, {"Two-Handed Weapon Specialization", 2}}},
		{"Unholy Leveling", {{"Vicious Strikes", 2}, {"Virulence", 3}, {"Epidemic", 2}, {"Morbidity", 3},
			{"Ravenous Dead", 3}, {"Outbreak", 3}, {"Necrosis", 5}, {"Blood-Caked Blade", 3}, {"Unholy Blight", 1},
			{"Impurity", 5}, {"Dirge", 2}, {"Desecration", 2}, {"Reaping", 3}, {"Desolation", 5}, {"Crypt Fever", 3},
			{"Bone Shield", 1}, {"Ebon Plaguebringer", 3}, {"Scourge Strike", 1}, {"Rage of Rivendare", 5},
			{"Summon Gargoyle", 1}, {"Butchery", 2}, {"Subversion", 3}, {"Bladed Armor", 5}, {"Dark Conviction", 5},
			{"Two-Handed Weapon Specialization", 2}}},
	},
	SHAMAN = {
		{"Elemental Leveling", {{"Convection", 5}, {"Concussion", 5}, {"Call of Flame", 3},
			{"Elemental Devastation", 3}, {"Reverberation", 5}, {"Elemental Focus", 1}, {"Elemental Fury", 5},
			{"Call of Thunder", 1}, {"Unrelenting Storm", 3}, {"Elemental Precision", 3}, {"Lightning Mastery", 5},
			{"Elemental Mastery", 1}, {"Storm, Earth and Fire", 3}, {"Elemental Oath", 2}, {"Lightning Overload", 3},
			{"Totem of Wrath", 1}, {"Lava Flows", 3}, {"Shamanism", 5}, {"Thunderstorm", 1},
			{"Ancestral Knowledge", 5}, {"Enhancing Totems", 3}, {"Thundering Strikes", 3},
			{"Improved Ghost Wolf", 2}}},
		{"Restoration Leveling", {{"Improved Healing Wave", 5}, {"Tidal Focus", 5}, {"Improved Water Shield", 3},
			{"Tidal Force", 1}, {"Ancestral Healing", 3}, {"Restorative Totems", 3}, {"Tidal Mastery", 5},
			{"Healing Way", 3}, {"Nature's Swiftness", 1}, {"Purification", 5}, {"Mana Tide Totem", 1},
			{"Cleanse Spirit", 1}, {"Improved Chain Heal", 2}, {"Nature's Blessing", 3}, {"Ancestral Awakening", 3},
			{"Earth Shield", 1}, {"Improved Earth Shield", 2}, {"Tidal Waves", 5}, {"Riptide", 1},
			{"Convection", 5}, {"Concussion", 5}, {"Call of Flame", 3}, {"Elemental Focus", 1},
			{"Elemental Fury", 5}}},
	},
	MAGE = {
		{"Fire Leveling", {{"Improved Fireball", 5}, {"Ignite", 5}, {"World in Flames", 3}, {"Pyroblast", 1},
			{"Master of Elements", 3}, {"Critical Mass", 3}, {"Playing with Fire", 3}, {"Blast Wave", 1},
			{"Fire Power", 5}, {"Pyromaniac", 3}, {"Combustion", 1}, {"Molten Fury", 2}, {"Empowered Fire", 3},
			{"Dragon's Breath", 1}, {"Hot Streak", 3}, {"Burnout", 5}, {"Incineration", 3}, {"Living Bomb", 1},
			{"Arcane Subtlety", 2}, {"Arcane Focus", 3}, {"Arcane Concentration", 5}, {"Spell Impact", 3},
			{"Student of the Mind", 3}, {"Focus Magic", 1}, {"Arcane Meditation", 3}}},
		{"Arcane Leveling", {{"Arcane Focus", 3}, {"Arcane Stability", 5}, {"Arcane Concentration", 5},
			{"Spell Impact", 3}, {"Student of the Mind", 3}, {"Focus Magic", 1}, {"Arcane Meditation", 3},
			{"Torment the Weak", 3}, {"Arcane Mind", 5}, {"Presence of Mind", 1}, {"Arcane Instability", 3},
			{"Arcane Potency", 2}, {"Arcane Empowerment", 3}, {"Arcane Power", 1}, {"Arcane Flows", 2},
			{"Mind Mastery", 5}, {"Missile Barrage", 5}, {"Spell Power", 2}, {"Netherwind Presence", 3},
			{"Arcane Barrage", 1}, {"Arcane Subtlety", 2}, {"Improved Frostbolt", 5}, {"Ice Shards", 3},
			{"Precision", 3}}},
	},
	WARLOCK = {
		{"Demonology Leveling", {{"Demonic Embrace", 3}, {"Fel Synergy", 2}, {"Improved Health Funnel", 2}, {"Improved Imp", 3},
			{"Demonic Brutality", 3}, {"Improved Succubus", 3}, {"Master Conjuror", 2}, {"Demonic Resilience", 3},
			{"Nemesis", 3},
			{"Fel Vitality", 3}, {"Soul Link", 1}, {"Fel Domination", 1}, {"Demonic Aegis", 3}, {"Unholy Power", 5},
			{"Master Summoner", 2}, {"Mana Feed", 1}, {"Master Demonologist", 5}, {"Molten Core", 3},
			{"Demonic Empowerment", 1}, {"Demonic Knowledge", 3}, {"Demonic Tactics", 5}, {"Decimation", 2},
			{"Improved Demonic Tactics", 3}, {"Summon Felguard", 1}, {"Demonic Pact", 5}, {"Metamorphosis", 1},
			{"Improved Curse of Agony", 2}, {"Suppression", 3}, {"Improved Corruption", 5},
			{"Improved Life Tap", 2}, {"Soul Siphon", 2}, {"Fel Concentration", 3}, {"Amplify Curse", 1},
			{"Improved Drain Soul", 2}}},
		{"Destruction Leveling", {{"Improved Shadow Bolt", 5}, {"Bane", 5}, {"Cataclysm", 3}, {"Ruin", 5},
			{"Intensity", 2}, {"Backlash", 3}, {"Improved Immolate", 3}, {"Devastation", 1}, {"Emberstorm", 5},
			{"Conflagrate", 1}, {"Soul Leech", 3}, {"Pyroclasm", 3}, {"Shadow and Flame", 5},
			{"Improved Soul Leech", 2}, {"Backdraft", 3}, {"Empowered Imp", 3}, {"Fire and Brimstone", 5},
			{"Chaos Bolt", 1}, {"Improved Curse of Agony", 2}, {"Suppression", 3}, {"Improved Corruption", 5},
			{"Improved Life Tap", 2}, {"Soul Siphon", 2}}},
	},
	DRUID = {
		{"Balance Leveling", {{"Starlight Wrath", 5}, {"Moonglow", 3}, {"Nature's Majesty", 2},
			{"Improved Moonfire", 2}, {"Nature's Grace", 3}, {"Nature's Splendor", 1}, {"Vengeance", 5},
			{"Lunar Guidance", 3}, {"Insect Swarm", 1}, {"Improved Insect Swarm", 3}, {"Moonfury", 3},
			{"Balance of Power", 2}, {"Moonkin Form", 1}, {"Improved Moonkin Form", 3}, {"Improved Faerie Fire", 3},
			{"Owlkin Frenzy", 3}, {"Wrath of Cenarius", 5}, {"Eclipse", 3}, {"Typhoon", 1}, {"Force of Nature", 1},
			{"Earth and Moon", 3}, {"Starfall", 1}, {"Improved Mark of the Wild", 2}, {"Nature's Focus", 3},
			{"Naturalist", 5}, {"Omen of Clarity", 1}, {"Subtlety", 3}}},
		{"Restoration Leveling", {{"Improved Mark of the Wild", 2}, {"Nature's Focus", 3}, {"Furor", 5},
			{"Naturalist", 5}, {"Intensity", 3}, {"Omen of Clarity", 1}, {"Improved Rejuvenation", 3},
			{"Nature's Swiftness", 1}, {"Gift of Nature", 5}, {"Empowered Touch", 2}, {"Nature's Bounty", 5},
			{"Living Spirit", 3}, {"Swiftmend", 1}, {"Natural Perfection", 3}, {"Empowered Rejuvenation", 5},
			{"Living Seed", 3}, {"Tree of Life", 1}, {"Improved Tree of Life", 3}, {"Gift of the Earthmother", 5},
			{"Wild Growth", 1}, {"Starlight Wrath", 5}, {"Moonglow", 3}, {"Nature's Majesty", 2},
			{"Nature's Grace", 3}}},
	},
}

local function order(classToken, title, wanted)
	local trees = reference[classToken]
	local where = {}
	for treeIndex, tree in ipairs(trees) do
		for _, talent in ipairs(tree.talents) do
			where[talent.name] = where[talent.name] or {tree = treeIndex, talent = talent}
		end
	end
	local ranks, inTree, spent, sequence = {}, {}, 0, {}
	for _, entry in ipairs(wanted) do
		assert(where[entry[1]], ("%s %s: unknown talent %s"):format(classToken, title, entry[1]))
	end
	while spent < POINTS do
		local chosen
		for _, entry in ipairs(wanted) do
			local name, target = entry[1], entry[2]
			local info = where[name]
			local talent = info.talent
			local rank = ranks[name] or 0
			if rank < target and rank < talent.maxRank and (inTree[info.tree] or 0) >= (talent.tier - 1) * 5
				and (not talent.prereq or (ranks[talent.prereq] or 0) >= talent.prereqRank) then
				chosen = entry
				break
			end
		end
		if not chosen then
			io.stderr:write(("%s %s: stuck at %d points"):format(classToken, title, spent) .. "\n")
			return nil
		end
		local name = chosen[1]
		ranks[name] = (ranks[name] or 0) + 1
		inTree[where[name].tree] = (inTree[where[name].tree] or 0) + 1
		spent = spent + 1
		local last = sequence[#sequence]
		if last and last[1] == name then
			last[2] = ranks[name]
		else
			sequence[#sequence + 1] = {name, ranks[name]}
		end
	end
	local parts = {}
	for _, entry in ipairs(sequence) do
		parts[#parts + 1] = ("{%q, %d}"):format(entry[1], entry[2])
	end
	return parts
end

local function emit(classToken, spec, parts)
	local lines, line = {}, "			"
	for index, part in ipairs(parts) do
		local piece = part .. (index < #parts and ", " or ",")
		if #line + #piece > 116 then
			lines[#lines + 1] = (line:gsub("%s+$", ""))
			line = "			"
		end
		line = line .. piece
	end
	lines[#lines + 1] = line
	print(("%s		{title = %q, talents = {"):format(classToken, spec[1]))
	for _, text in ipairs(lines) do
		print(classToken .. text)
	end
	print(classToken .. "		}},")
end

for _, classToken in ipairs({"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE",
	"WARLOCK", "DRUID"}) do
	for _, spec in ipairs(SPECS[classToken] or {}) do
		local parts = order(classToken, spec[1], spec[2])
		if parts then
			emit(classToken, spec, parts)
		else
			failed = true
		end
	end
end
if failed then
	os.exit(1)
end
