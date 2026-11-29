local addon = AzerothQuest
if not addon then return end

-- One leveling build per class. Each entry raises a talent to the given rank, in the
-- order the points should be spent from level 10 to 80 (71 points). Names match the
-- English 3.3.5a client; tools/guides/test_talents.lua checks every build against
-- the real talent trees.
addon.TalentBuilds = {
	WARRIOR = {
		{title = "Arms Leveling", talents = {
			{"Improved Heroic Strike", 3}, {"Improved Rend", 2}, {"Improved Charge", 2},
			{"Tactical Mastery", 3}, {"Impale", 2}, {"Deep Wounds", 3}, {"Anger Management", 1},
			{"Two-Handed Weapon Specialization", 3}, {"Taste for Blood", 3}, {"Sweeping Strikes", 1},
			{"Poleaxe Specialization", 5}, {"Weapon Mastery", 2}, {"Mortal Strike", 1},
			{"Strength of Arms", 2}, {"Trauma", 2}, {"Improved Mortal Strike", 3}, {"Juggernaut", 1},
			{"Improved Overpower", 2}, {"Sudden Death", 3}, {"Endless Rage", 1}, {"Blood Frenzy", 2},
			{"Wrecking Crew", 5}, {"Bladestorm", 1},
			{"Cruelty", 5}, {"Armored to the Teeth", 3}, {"Booming Voice", 2}, {"Blood Craze", 3},
			{"Commanding Presence", 5},
		}},
	},
	PALADIN = {
		{title = "Retribution Leveling", talents = {
			{"Benediction", 5}, {"Improved Judgements", 2}, {"Heart of the Crusader", 3},
			{"Conviction", 5}, {"Seal of Command", 1}, {"Pursuit of Justice", 2},
			{"Sanctity of Battle", 3}, {"Crusade", 3}, {"Two-Handed Weapon Specialization", 3},
			{"Sanctified Retribution", 1}, {"Vengeance", 3}, {"The Art of War", 2},
			{"Judgements of the Wise", 3}, {"Repentance", 1}, {"Fanaticism", 3}, {"Crusader Strike", 1},
			{"Sheath of Light", 3}, {"Swift Retribution", 3}, {"Righteous Vengeance", 3},
			{"Divine Storm", 1}, {"Sanctified Wrath", 2}, {"Divine Purpose", 2},
			{"Divine Strength", 5}, {"Divinity", 5}, {"Divine Sacrifice", 1},
			{"Seals of the Pure", 5},
		}},
	},
	HUNTER = {
		{title = "Beast Mastery Leveling", talents = {
			{"Improved Aspect of the Hawk", 5}, {"Focused Fire", 2}, {"Thick Hide", 3},
			{"Unleashed Fury", 5}, {"Aspect Mastery", 1}, {"Ferocity", 5}, {"Intimidation", 1},
			{"Bestial Discipline", 2}, {"Spirit Bond", 2}, {"Frenzy", 5}, {"Ferocious Inspiration", 3},
			{"Bestial Wrath", 1}, {"Serpent's Swiftness", 5}, {"Cobra Strikes", 3},
			{"The Beast Within", 1}, {"Longevity", 3}, {"Kindred Spirits", 5}, {"Beast Mastery", 1},
			{"Lethal Shots", 5}, {"Careful Aim", 3}, {"Mortal Shots", 5}, {"Go for the Throat", 2},
			{"Improved Arcane Shot", 3},
		}},
	},
	ROGUE = {
		{title = "Combat Leveling", talents = {
			{"Improved Sinister Strike", 2}, {"Dual Wield Specialization", 5},
			{"Improved Slice and Dice", 2}, {"Precision", 5}, {"Close Quarters Combat", 5},
			{"Lightning Reflexes", 3}, {"Aggression", 5}, {"Blade Flurry", 1}, {"Hack and Slash", 5},
			{"Weapon Expertise", 2}, {"Adrenaline Rush", 1}, {"Vitality", 3}, {"Combat Potency", 5},
			{"Surprise Attacks", 1}, {"Savage Combat", 2}, {"Prey on the Weak", 5}, {"Killing Spree", 1},
			{"Malice", 5}, {"Ruthlessness", 3}, {"Blood Spatter", 2}, {"Lethality", 5}, {"Vigor", 1},
			{"Improved Eviscerate", 2},
		}},
	},
	PRIEST = {
		{title = "Shadow Leveling", talents = {
			{"Spirit Tap", 3}, {"Improved Spirit Tap", 2}, {"Darkness", 5},
			{"Improved Shadow Word: Pain", 2}, {"Shadow Focus", 3}, {"Improved Mind Blast", 5},
			{"Mind Flay", 1}, {"Shadow Weaving", 3}, {"Vampiric Embrace", 1},
			{"Improved Vampiric Embrace", 2}, {"Focused Mind", 3}, {"Mind Melt", 2}, {"Shadowform", 1},
			{"Shadow Power", 5}, {"Improved Shadowform", 2}, {"Misery", 3}, {"Vampiric Touch", 1},
			{"Pain and Suffering", 3}, {"Twisted Faith", 5}, {"Dispersion", 1},
			{"Improved Devouring Plague", 3},
			{"Twin Disciplines", 5}, {"Improved Inner Fire", 3}, {"Improved Power Word: Fortitude", 2},
			{"Meditation", 3}, {"Inner Focus", 1}, {"Improved Power Word: Shield", 1},
		}},
	},
	DEATHKNIGHT = {
		{title = "Blood Leveling", talents = {
			{"Butchery", 2}, {"Subversion", 3}, {"Scent of Blood", 3}, {"Bladed Armor", 5},
			{"Rune Tap", 1}, {"Dark Conviction", 5}, {"Improved Rune Tap", 3}, {"Vendetta", 3},
			{"Bloody Strikes", 3}, {"Veteran of the Third War", 3}, {"Bloody Vengeance", 3},
			{"Abomination's Might", 2}, {"Hysteria", 1}, {"Bloodworms", 3}, {"Improved Death Strike", 2},
			{"Sudden Doom", 3}, {"Heart Strike", 1}, {"Might of Mograine", 3}, {"Blood Gorged", 5},
			{"Dancing Rune Weapon", 1},
			{"Improved Icy Touch", 3}, {"Runic Power Mastery", 2}, {"Black Ice", 5}, {"Icy Talons", 5},
			{"Annihilation", 1},
		}},
	},
	SHAMAN = {
		{title = "Enhancement Leveling", talents = {
			{"Ancestral Knowledge", 5}, {"Thundering Strikes", 5}, {"Elemental Weapons", 3},
			{"Shamanistic Focus", 1}, {"Improved Shields", 3}, {"Flurry", 5}, {"Spirit Weapons", 1},
			{"Improved Windfury Totem", 2}, {"Weapon Mastery", 3}, {"Mental Dexterity", 3},
			{"Dual Wield", 1}, {"Stormstrike", 1}, {"Dual Wield Specialization", 3}, {"Static Shock", 3},
			{"Lava Lash", 1}, {"Improved Stormstrike", 2}, {"Shamanistic Rage", 1},
			{"Mental Quickness", 3}, {"Maelstrom Weapon", 5}, {"Feral Spirit", 1}, {"Unleashed Rage", 3},
			{"Concussion", 5}, {"Call of Flame", 3}, {"Elemental Devastation", 3}, {"Reverberation", 5},
		}},
	},
	MAGE = {
		{title = "Frost Leveling", talents = {
			{"Improved Frostbolt", 5}, {"Ice Shards", 3}, {"Frostbite", 3}, {"Icy Veins", 1},
			{"Piercing Ice", 3}, {"Shatter", 3}, {"Improved Blizzard", 3}, {"Cold Snap", 1},
			{"Frozen Core", 3}, {"Winter's Chill", 3}, {"Cold as Ice", 2}, {"Ice Barrier", 1},
			{"Arctic Winds", 5}, {"Fingers of Frost", 2}, {"Empowered Frostbolt", 2},
			{"Summon Water Elemental", 1}, {"Brain Freeze", 3}, {"Enduring Winter", 3},
			{"Chilled to the Bone", 5}, {"Deep Freeze", 1}, {"Shattered Barrier", 2},
			{"Arcane Stability", 5}, {"Arcane Focus", 3}, {"Arcane Concentration", 5}, {"Spell Impact", 3},
		}},
	},
	WARLOCK = {
		{title = "Affliction Leveling", talents = {
			{"Improved Corruption", 5}, {"Soul Siphon", 2}, {"Improved Drain Soul", 2},
			{"Improved Curse of Agony", 1}, {"Amplify Curse", 1}, {"Improved Curse of Agony", 2},
			{"Fel Concentration", 3}, {"Empowered Corruption", 3}, {"Nightfall", 2}, {"Siphon Life", 1},
			{"Shadow Embrace", 4}, {"Shadow Mastery", 5}, {"Contagion", 5}, {"Malediction", 3},
			{"Improved Felhunter", 2}, {"Unstable Affliction", 1}, {"Pandemic", 1}, {"Shadow Embrace", 5},
			{"Eradication", 2}, {"Everlasting Affliction", 5}, {"Haunt", 1}, {"Eradication", 3},
			{"Dark Pact", 1}, {"Death's Embrace", 1}, {"Improved Life Tap", 2},
			{"Improved Shadow Bolt", 5}, {"Bane", 5}, {"Ruin", 5},
		}},
	},
	DRUID = {
		{title = "Feral Leveling", talents = {
			{"Ferocity", 5}, {"Feral Instinct", 3}, {"Savage Fury", 2}, {"Feral Swiftness", 2},
			{"Sharpened Claws", 3}, {"Predatory Strikes", 3}, {"Shredding Attacks", 2}, {"Primal Fury", 2},
			{"Primal Precision", 2}, {"Feral Charge", 1}, {"Brutal Impact", 2}, {"Heart of the Wild", 5},
			{"Leader of the Pack", 1}, {"Improved Leader of the Pack", 2}, {"Survival of the Fittest", 3},
			{"Predatory Instincts", 3}, {"Mangle", 1}, {"Improved Mangle", 3}, {"King of the Jungle", 3},
			{"Rend and Tear", 5}, {"Primal Gore", 1}, {"Berserk", 1},
			{"Furor", 5}, {"Naturalist", 5}, {"Natural Shapeshifter", 3}, {"Master Shapeshifter", 2},
			{"Omen of Clarity", 1},
		}},
	},
}
