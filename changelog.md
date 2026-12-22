# Changelog

Alle væsentlige ændringer i AzerothQuest dokumenteres her.

## Unreleased

## 1.10.0 - 2026-12-22

### Changed

- Item icons and gear upgrades work in any client language: Attack and Auto Shot are found by spell, armor and weapons by where they are worn, and weapon and armor types through the auction house's own list. On a client in another language than English, AzerothQuest says once at login that the guides need English zone names.
- Your position is read once per frame instead of once for every part that asks, so the map is moved to your zone far less often, which other map addons see too.

### Fixed

- With work left on the continent you are on, the arrow no longer sails to the other one for a delivery: at 19 on the Zoram Strand it went to Stormwind and Ironforge for Stonetalon's deliveries, to come back for Ratchet and the rest of Kalimdor. They wait until this continent is done.
- The Kalimdor guide's Duskwood quests open: it took Duskwood's level 20 step from Eastern Kingdoms but not the earlier one with Raven Hill and The Hermit, so Jitters' Growling Gut, Supplies from Darkshire and the rest of the step never opened. A guide continuing into another now takes the steps with the quests its steps need first; they open from the level the guide continues at.
- Quest chains that could never open now can. Felnok Steelspring (Burning Steppes) is back for Chillwind Horns in Winterspring, and The Key to Scholomance and Araj's Scarab are back in Western Plaguelands. These quests had been left out for going to the other continent. A quest Eastern Kingdoms leaves out for going to Kalimdor now comes back when a quest after the boat waits for it. The Horde gets An OOX of Your Own, since it has all three OOX rescues. Added missing links: Arcane Runes for Return to Tymor, Return to the Blasted Lands for Uniting the Shattered Amulet, Report to Sen'jin Village for Report to Orgnil, and Morrowgrain Research for The Mystery of Morrowgrain.
- The Raene's Cleansing step in Ashenvale stays open to level 33 (was 30): its last quests are level 28 and still green, but a Night Elf back from Duskwood at 30 found it closed at 31.

## 1.9.0 - 2026-12-18

### Changed

- The dungeon arrow only shows where your client has no position of its own. In instances with a map (the Wrath ones, and classic and TBC ones with the WDM patch) it stays hidden and the normal arrow guides, and the server no longer streams your position there: mod-coordinates only sends the bosses for the map pins. Walk into a part without a map and the dungeon arrow takes over again. `/aq dungeon status` says which applies.

## 1.8.1 - 2026-12-05

### Fixed

- When everything the current step has left lies across the sea, quests ready to hand in on your own continent come first. At 25 in Lakeshire with the Ashenvale step current, the arrow pointed 30,400 yards to Ashenvale while Rethban Ore was ready for Brother Paxton in Elwynn Forest and The Absent Minded Prospector for Menethil Harbor, where the boat to Kalimdor leaves.
- A quest the guide wants handed in first keeps that priority only in the zone you are in. From Lakeshire the route flew to Ironforge for The Absent Minded Prospector's hand-in in Menethil, a Darkshore priority, before Rethban Ore for Brother Paxton in Elwynn Forest, on the way.

## 1.8.0 - 2026-12-05

### Added

- The route on the world map follows the roads: with mod-coordinates' new `PATHMAP` command the server works out the walking path of each leg between the stops, and from the player to the first stop, and the dotted line goes along it instead of straight over the mountains around Redridge. The server has paths only where it has loaded the world (around players); past that the line goes straight to the stop. A server with an older mod-coordinates keeps the straight lines.

## 1.7.1 - 2026-12-04

### Fixed

- The bundled libraries load: WoW reads the paths in `Libs\embeds.xml` from that folder, they began with `Libs\`, and none of LibStub, Ace3 or Astrolabe was ever loaded (FrameXML.log). AzerothQuest ran only because another addon brought Ace3, and TomTom kept its own Astrolabe.
- Maps a client patch adds, such as Northshire Valley as a map of its own, are placed on the real zone under them (Elwynn Forest), from the continent's map: Astrolabe has no size for them, so Theocritus in Elwynn Forest was 28,000 yards from Northshire and Brother Paxton's hand-in there got no arrow. Any map Astrolabe reports missing data for at login is handled the same way, and so are caves' floor maps out in the world (the WDM patch's The Grizzled Den in Dun Morogh), whose positions were read as the zone's, and any map the guides have no places in, even one Astrolabe knows: in "Northshire Valley" Brother Paxton's hand-in got no arrow.
- The route planned its distances from the player only in the first zone of a continent: a zone list cut to its first name.
- TomTom's arrow on such a map too: the bundled Astrolabe (revision 108, which TomTom uses as well) reads the player's position on the continent's map there. TomTom showed 27,186 yards to Brother Paxton, 20 yards away in Northshire. AzerothQuest now loads its Astrolabe itself, before TomTom: with the !Astrolabe addon disabled TomTom used its own revision 107, which has no size for the WDM patch's maps.

## 1.7.0 - 2026-12-04

### Added

- The dungeon arrow follows the walking path: with mod-coordinates' new `PATH` command the server works out the way from its mmaps, as its creatures do, and the arrow points at the next corner of it instead of straight at the boss through walls and floors. The distance is counted along the path, and the path is asked for again when the target changes or you are 20 yards off it. A server with an older mod-coordinates keeps the straight arrow.
- Inside a dungeon or raid with mod-coordinates the dungeon arrow takes over from the world arrow, which only pointed at the entrance with no distance, and goes to the guide's own destination there first, such as Marshal Windsor for A Crumpled Up Note: the server finds it by name on the instance's map (`FIND`). Then the quest objectives and the bosses, as before.
- A planned route: the arrow no longer goes to whatever is nearest, one target at a time. The quests it weighs are laid out as stops (pick up, objective, hand in) in the order with the shortest walk, each quest's stops in their own order: everything at a hub is picked up before leaving, objectives that lie together are done in one round, and the hand-ins come together. The arrow goes to the first stop, and the tracker lists and numbers the quests in the route's order. The route is planned again when a quest changes, or when the player walks 300 yards away from its first stop, so the arrow no longer flips between targets at about the same distance (`Route.lua`).
- The route weighs travel between its stops as time: walking, flying between known flight paths (by the flight's measured or estimated time), or a boat or zeppelin to another continent. A hand-in two zones away is no longer weighed like a short walk, nor one across the sea like nothing at all.
- The route on the maps: the next six stops as numbered markers on the world map (yellow to pick up, blue for objectives, green to hand in), with a dotted line between stops in the same zone, and the next three on the minimap; `/aq route` turns them off and on. The arrow's text says which stop it is, as "1/5" (`RouteMap.lua`).

### Fixed

- "Most to do now" leaves out continents the progression stage has not opened: Outland before the Dark Portal (stage 8), Northrend before the Sunwell is done (stage 13). It suggested Hellfire Peninsula to a level 60 at stage 0.
- A progression stage with its quests done and only the boss left gives the arrow its raid's entrance, among the quests in the log: with Attunement to the Core done the arrow never went to Molten Core.
- No hearthstone advice inside an instance: the position reads as another continent there, and in Blackrock Depths the tracker said to hearth to Aerie Peak, 7670 yards from the Core Fragment inside.
- The turn-in XP reminder knows mod-individual-progression's level cap (60 before the Dark Portal, 70 before the Sunwell is done): a level 60 at stage 0 was told its quests were "enough for level 61".
- The guide window's progress bar shows its bars instead of "|r|||||r".
- The progression guide opens only the step of your next mod-individual-progression stage, also with its quests done and only the boss left: a level 60 at stage 0 was sent to stage 7, the Scourge Invasion, whose event quests need nothing before them. A closed stage's quests are not offered from the open one either: in Ironforge at stage 0 the arrow went to the Argent Recruiter for Light's Hope Chapel, a stage 7 quest.
- A step is no longer held by a walk above the level lead already in the log, nor by a hand-in on the other continent: a level 23 in Ashenvale with Reclaiming the Charred Vale (for Falfindel at Thalanaar) and Retrieval for Mauren (for Collin Mauren in Stormwind) stayed on the Stonetalon step, and never went on to the quest pack's Astranaar quests or to Eastern Kingdoms. The arrow still takes both, the one in Stormwind on the way. With Eastern Kingdoms' step saved, the next look in Ashenvale no longer goes back to the Stonetalon step for them.

## 1.6.1 - 2026-12-04

### Fixed

- Quests to pick up on another continent take the arrow there only three or more at a time: at 59 in Stormwind it went to Duke Hydraxis' island in Azshara for Poisoned Water and Stormers and Rumblers.
- A flight lands outside the target's zone only where that is at least twice as near the target as the player: from Astranaar and Auberdine the arrow flew to Ratchet for Duke Hydraxis, across the sea from there.
- The Ashenvale pack's third quest is Felslayers of Ashenvale (8 Felslayers in western Ashenvale): The Laughing Sisters asked the Alliance to kill Darnassus' own dryads, which are friendly to it. Run `sql/2026-12-02_quest_pack_ashenvale_alliance.sql` and `sql/2026-12-02_quest_pack_poi.sql` again. The pack's guide build now stops on any quest whose mobs are friendly to a faction it is for.

## 1.6.0 - 2026-12-02

### Added

- Quest pack: Ashenvale for the Alliance (`sql/2026-12-02_quest_pack_ashenvale_alliance.sql`), 5 quests for levels 21-27 from Astranaar's givers, for the gap at 22-24 where Ashenvale and Stonetalon had nothing left before Thousand Needles: Thistlefur Shamans, Howlers in the Night, The Laughing Sisters, Shapers of Shadethicket and Venomspitter Glands. Map areas for all 110 pack quests in `sql/2026-12-02_quest_pack_poi.sql`. With the pack on the server its quests count as something to do now, so the guide stays in Ashenvale for them before going on to Eastern Kingdoms.

### Changed

- The Kalimdor guide goes on in Eastern Kingdoms' steps from level 18 instead of 45, when its own steps only wait for a level: a level 23 night elf had nothing left in Ashenvale and Stonetalon before Thousand Needles, and is now sent to Redridge (handing in Retrieval for Mauren in Stormwind on the way), and back when the level is there.

### Fixed

- A walk to the next quest giver is left out once the quest it leads to is taken or done, from Questie's quest chains (`addon.QUEST_NEXT_IN_CHAIN`, deliveries only): a level 22 night elf with Gerenzo Wrenchwhistle in the log was sent from Ashenvale to Ratchet for Ziz Fizziks, the walk to Ziz for Super Reaper 6000, which the server does not call a breadcrumb.

## 1.5.2 - 2026-12-02

### Changed

- The Questie fork is called QuestieAzeroth now, in a folder of its own, so it is not mistaken for other Questie-335 versions. AzerothQuest loads after it, as it did after Questie-335, and the guide tools read its data from there.

### Fixed

- Class quests that teach spells the character already knows count as done, with the rest of their chain: a level 24 hunter made by playerbots, with a pet and Tame Beast, was told to take Taming the Beast from Dazalar. From the server's quest rewards (`addon.QUEST_LEARNED_SPELLS`): the hunters' Taming the Beast chains and the mages' Arcane Refreshment.
- Covert Ops - Alpha and Beta are done in one trip from Gaxim Rustfizzle in Stonetalon Mountains: the arrow handed in Alpha before doing Beta, though both objectives lie close together and both are handed in to Gaxim.

## 1.5.1 - 2026-11-30

### Fixed

- In Dreams completes when Grand Inquisitor Isillien dies (`sql/2026-11-30_in_dreams_isillien_credit.sql`): Isillien only summons Tirion Fordring 25 seconds into the fight, and a group that killed him sooner, as with playerbots, never saw Tirion and never got the credit.
- Araj's Scarab and The Key to Scholomance are in Western Plaguelands' steps for both factions, with Araj the Summoner in Andorhal: after Fire Plume Forged in Tanaris, Araj's Scarab sat in the log without a guide.
- Chasing A-Me 01 waits until The Mighty U'cha is done when both are in the log: A-Me 01 waits in U'cha's cave, and the arrow went to her hand-in (counted at half its distance) and the escort before U'cha's Pelt. A quest done after others at the same place (`afterQuestIds`) waits, at every step, while one of them is in the log and not complete.
- A quest starter in the bags gets its button wherever the guide stands: A Mangled Journal, looted while the guide was on another step, had none, so Williden's Journal was never started. Any item that starts a quest not done and not in the log is listed first with "Use:", also for quests outside the guide.

## 1.5.0 - 2026-11-29

### Added

- Leveling talent builds for every talent tree: three per class, one for each tree, each spending its points to the tree's 51-point talent. At level 10, or at login above it without a choice yet, a window like the gear upgrade lets you pick one; Later asks again next session, and the options change it at any time.
- The Eastern Kingdoms guide goes on in Kalimdor after the Plaguelands: its steps from level 47 (Tanaris' southern desert, Un'Goro Crater, Felwood, Azshara, Winterspring and Silithus) come after its own, so a character done with Eastern Kingdoms at 56 is sent to Un'Goro Crater instead of waiting for 57. The Kalimdor guide goes on in Eastern Kingdoms the same way, with its steps from level 45: the Blasted Lands, the Burning Steppes and the Plaguelands.
- Boats and zeppelins: a target on another continent is reached by the crossing with the shortest walks to and from its docks, for your faction, by air to the dock's zone when a flight path goes there. From Ironforge the arrow pointed 25,000 yards across the sea at Liv Rizzlefix in Ratchet. The crossings come from the server's transports (`Crossings.lua`, `tools/guides/build_crossings.py`).
- Dungeon guides for levels 45-60: Sunken Temple, Blackrock Depths, Blackrock Spire, Dire Maul, Scholomance and Stratholme, each with its quests, its lead-ins and the class quests for the Dungeon Set 2 armour (optional, for your class only). The leveling guides are now called Eastern Kingdoms 1-60 and Kalimdor 1-60.
- Whether the server has mod-coordinates is asked once at login, outside instances too, and `/aq report` and `/aq dungeon status` say so with what it offers ("yes (protocol 2, POS,WHERE,BOSSES,MAPS)", or "no answer"). Before, it was only asked inside the first dungeon.

### Fixed

- Quests asking for an item only a profession gives well say so, and the arrow no longer hunts the rare that drops it: Chasing A-Me 01 sent the player from Un'Goro Crater to Clunk in Searing Gorge, at 4%, for a Mithril Casing any Engineer makes. "Mithril Casing is made by Engineering: buy it at the Auction House, or have someone with Engineering make it." 21 guide quests, from the server's recipes, vendors and drops (`addon.QUEST_CRAFTED_ITEMS`).
- Away from its zone, a step that only waits for a level no longer holds the guide while a later step has quests for now: in Ironforge at 56 the Plaguelands' step, with Hameya's Plea and The Eastern Plagues at 57, was kept, and the tracker only said Un'Goro Crater had the most to do.
- A guide used up no longer leaves the tracker silent: at 56 a dwarf had done Eastern Kingdoms, whose last quests wait for 57, and the arrow had nothing. "Most to do now" names the zone of another leveling guide when the own one has none, as "Un'Goro Crater (13 quests, Kalimdor 1-60 guide)".
- `/aq path delete` finds a path whatever the case: slash commands arrive in lower case, so "slag pit" found no "Slag Pit". `/aq path start` with a name already in use records it again under that name instead of beside it, as "faldir's cove" beside Faldir's Cove; a shipped path says it cannot be deleted.

## 1.4.0 - 2026-11-27

### Added

- Quest pack: Searing Gorge and Blasted Lands (`sql/2026-11-27_quest_pack_searing_blasted.sql`), 5 quests for levels 46-55 for both factions from Thorium Point and Kum'isha the Collector, for the gap at 48-49 where the guide opened only 3 and 8 quests. Map areas for all 105 pack quests in `sql/2026-11-27_quest_pack_poi.sql`.
- Mob levels learned in play: the level of each hostile mob you target nearby is kept by where you stood, for every character on the account. A quest whose objective lies among mobs seen two or more levels above it waits for theirs, from the next login or `/reload`.

### Fixed

- Darkshore's Washed Ashore (2) points at the skeletal sea turtle west of Auberdine, and the two Beached Sea Turtles in the north (44.2, 20.6 and 53.1, 18.1) and Sentinel Aynasha's escort (One Shot. One Kill., 45.9, 90.3) have their spots: they had none.
- The Absent Minded Prospector's escort is offered after the first part: handed in at Prospector Remtravel, his window still showed the old list, and the guide skipped the escort as not offered. A quest whose prerequisite was handed in this session is not skipped that way, a skipped quest you take is no longer skipped, and the next quest of a chain handed in this session is offered from anywhere, as quests to hand in are.
- Quests that are only handed in, and quests whose item is made from another, know from the server's data where to fetch what they ask for: the arrow goes there first, then to the hand-in, as for Locked Away and Two Halves Become One. About 40 quests, such as The Super Egg-O-Matic and the Felwood salve quests.
- Quest mobs spread over several groups in a zone get a waypoint at each group, from the server's spawns, and the arrow takes the nearest: about 380 quests had one spot for mobs found all over, such as Westfall's Harvest Watchers in four fields.
- Quests ready to hand in elsewhere come before the step's quest above the level lead: in Ashenvale A Lost Master and The Absent Minded Prospector, ready in Darkshore, were never handed in while the arrow went to The Tower of Althalaxx. A hand-in waiting for its level, such as Return to Chromie, is a last resort too: with nothing else the arrow had nothing.
- Marauders of Darrowshire points at the Scourge Champions, who drop the Fetid Skulls, and has a button for the Mystic Crystal that turns them into Resonating Skulls. The arrow stood at Carlin Redpath.
- The Stones That Bind Us goes on once a group of servants is freed: the quest log says "Servants of Grol Freed" where the guide says "Servant of Grol", and the arrow stayed at Grol's. Objective names now match word for word, plurals and words such as Freed, marked or slain aside.
- When Smokey Sings, I Get Violent knows all eight Scourge Structures, and has a button for Smokey's Special Compound. The quest log only counts them, so the arrow skips the places where an objective counted up this session: the nearest structure still standing comes next.
- NPCs mod-individual-progression hides until a later progression stage are left out of the guide until you reach it: the hearthstone reminder named Jessica Chambers at Light's Hope Chapel, who only shows after Ahn'Qiraj. The same holds for quest givers; the list comes from the server's data.
- A Plague Upon Thee waits for the level 55-58 Scourge and Monstrous Plaguebats around the termites: it opened at 48, and the arrow sent a level 51 there.

## 1.3.1 - 2026-11-23

### Fixed

- The Eastern Plaguelands quest pack's quests come from Carlin Redpath and Caretaker Alen: mod-individual-progression hides Lord Maxwell Tyrosus, Leonid Barthalomew and Smokey LaRue at Light's Hope Chapel. Run `sql/2026-11-23_quest_pack_eastern_plaguelands.sql` again.
- All Along the Watchtowers goes on to the towers still to mark: the quest log says "Tower One marked" where the guide says "Andorhal Tower One", and with Tower Four marked the arrow stayed there. An objective's name from the log now matches a longer guide text.

## 1.3.0 - 2026-11-23

### Added

- Quest pack: Eastern Plaguelands (`sql/2026-11-23_quest_pack_eastern_plaguelands.sql`), 8 quests for levels 53-60 for both factions from Light's Hope Chapel, for the gap at 54-56 where the guide opened only 4 to 8 quests a level. Map areas for all 100 pack quests in `sql/2026-11-23_quest_pack_poi.sql`.
- Quest pack: Western Plaguelands (`sql/2026-11-22_quest_pack_western_plaguelands.sql`), 14 quests for levels 50-54, seven for each faction from Chillwind Camp and The Bulwark, where the zone's own quests open at 52-53, the Weeping Cave's oozes included.
- Quest items for the whole group, as SQL for the server (`sql/2026-11-21_quest_items_multi_drop.sql`): every quest item a quest needs from creatures is looted by each group member with the quest, not once per kill for the whole group. With four playerbots that took five times the kills, as for Thick Yeti Fur and the Blackrock Medallions. `tools/questpack/build_multi_drop.py` builds it from the server data.

### Fixed

- A delivery in the quest log, such as Auntie Marlene or Uncle Carlin, is ready to hand in: the server never marks a quest without objectives complete, so they counted as quests in progress, and in the west of the Eastern Plaguelands the arrow went 1100 yards to the termites past Marlene. Escorts and scripted events, with no objective in the log either, still wait until done.
- Demon Dogs knows every spawn group of its hounds, not one spot each, so the arrow goes to the nearest: Frenzied Plaguehounds stand by the termite farms too, not only in the north-east.
- A quest in your log above the level lead whose objective is within 300 yards, or counted up within 300 yards in the last ten minutes, is done now, unless red: at 52 Demon Dogs, Carrion Grubbage and Blood Tinged Skies waited while their mobs stood around you, and the arrow went 1000 yards to the termites.
- Augustus' Receipt Book waits for Terrordale's level 54-60 mobs, not its quest level 55: the arrow sent a level 52 there.
- Pamela's Doll points at the doll's head, left and right side in Darrowshire's houses, the nearest one still missing first, and has a button to put the doll together. The arrow stood at Pamela.
- A quest handed in without ever being in the quest log, such as Locked Away at the Dalsons' cabinet, counts as done: the arrow came back to the cabinet. The game's "Locked Away completed." marks it, the one handed in nearest when two share a name.
- Locked Away comes in its two parts, neither of which goes in the quest log: the Dalsons' outhouse asks for the key the Wandering Skeleton on the farm drops, and handing it in brings out Farmer Dalson, whose key opens the cabinet. The arrow goes for each key until it is in the bags, then to where it is handed in. Quests that only ask for items get the same. `sql/2026-11-23_dalson_cabinet_key_drop.sql` makes Farmer Dalson drop his key again: the quest item SQL had made it drop only with a quest in the log that never is. The guide had only the cabinet, with no word of where its key came from.
- The same quest from several givers is done once: with Argent Dawn Commission done at Chillwind Camp, the arrow went 4000 yards to Light's Hope for the same commission. Quests with one title and one reward item count as one, unless one leads to the other.
- Quests you have outgrown (above the server's MaxLevel for them) are no longer offered: at 51 the arrow sent you to Gryphon Master Talonaxe for the quest pack's Witherbark Cruelty, which stops at 49. Talking to the giver of a quest you have outgrown says so: "Witherbark Cruelty is for levels up to 49: at 51 you have outgrown it".
- The True Masters (Ragged John's Story) points at Ragged John by Flame Crest, whose story the quest wants, not back at Marshal Maxwell who gave it.
- Little Pamela waits for the level 55 mobs on the way to Darrowshire: as a mere walk it was offered at 50. A quest given a fight level counts as a fight even where the server data shows no kill.
- Two Halves Become One points at the Jabbering Ghoul by the Felstone farm, which drops the Good Luck Other-Half-Charm, not at Janice Felstone who gave it, and has a button to join the halves. Quest items that are made from another item rather than dropped now count that item's sources, which gave Tanaris' samples quest their three spots too.
- The gear advisor leaves a worn Argent Dawn Commission on in the Western and Eastern Plaguelands, Stratholme and Scholomance: Scourgestones only drop while it is worn, and any trinket was offered in its place.
- A guide quest its giver does not offer is skipped when you talk to the giver, with a note and `/aq restore` to bring it back: Argent Officer Pureheart listed only the Scourgestone quests, and the arrow kept pointing at him for Argent Dawn Commission. Only quests you are level enough for by the server's own minimum count.
- Broodling Essence says how it is done (the Draco-Incarcinatrix 900 on a living Black or Scalding Broodling, then kill it) and has a button for the device. With playerbots the broodlings died before it was used, and each gave one essence for the whole group: `sql/2026-11-21_broodling_essence_quest_loot.sql` makes the essence a quest drop of the broodlings as well, for everyone in the group with the quest.
- Tablet of the Seven points at the tablet where it stands, at 54.1, 40.8 in the ruins of Thaurissan, not at 62.9, 39.5.
- Right-click on a quest in the tracker shows its quest chain, as Alt-click does; Alt-click shared the quest instead when the game reported Shift held. Shift-click shares only with no other key down.
- Gor'tesh the Brute Lord opens by the level 55-57 Blackrock orcs Gor'tesh stands among, not by its quest level 53: the arrow sent a level 49 there. The same holds for any quest whose named creature stands in a camp of stronger ones, from the server's spawns.
- With nothing left in the step or the quest log and the next step not open yet, the arrow goes to the nearest quest of the guide you can take now, a later step's first: at 49 with the Blasted Lands done and the Burning Steppes opening at 50 it had nothing, while Extinguish the Firegut could be taken from Oralius.
- The Eastern Kingdoms guide leaves out quests given there whose objectives the server has only in Kalimdor, also when the guide has no waypoint for them: A Little Slime Goes a Long Way, given in Ironforge, sent a level 49 hunter to Laris Geardawdle, while its jars are filled on oozes in Felwood.
- A quest ready to hand in far away no longer pulls the arrow out of the zone: it counts as half its distance, but at most 500 yards less. In south Darkshore at level 16 the arrow went to Delgren the Purifier in Ashenvale, past four quests to do in Darkshore and two to hand in at Auberdine.
- The quest pack's quests that collect items, such as Moonstalker Pelts, have the tracker's button to target and mark the mobs that drop them.

## 1.2.0 - 2026-11-20

### Fixed

- Set Them Ablaze! opens by the level 48 Dark Irons around the Sentry Braziers, not by its quest level 52: it waited until 49 with the default lead.
- WANTED: Murkdeep! points at the Greymist murloc camp on Darkshore's southern shore, where Murkdeep comes out once its murlocs are killed, not at the wanted poster in Auberdine.
- A quest whose prerequisite you skipped counts as skipped too: Spirit of the Boar and Spiritual Domination, after a skipped A Boar's Vitality and Vulture's Vigor, waited as locked for good, held the Blasted Lands step, and left the arrow with nothing. Doing the skipped quest after all brings them back.
- Elites that are summoned rather than spawned say so too: "Blacklash is a level 50 elite: bring a group." for Tremors of the Earth, and Negolash, Myzrael, Shadra, Gahz'rilla, Goc and about 40 more. Only elites standing out in the world were noted before.
- Facing Negolash points at the Ruined Lifeboat on the Wild Shore, where Negolash appears when Enticing Negolash is handed in there, not back at Captain Smotts in Booty Bay. Enticing Negolash says what to bring: 10 Barbecued Buzzard Wing and 5 Junglevine Wine, and where to get them.
- Quests the server lets you repeat, such as Rage of Ages, Spirit of the Boar and the other Blasted Lands buff quests, are done for the guide once handed in. They never reach the server's list of completed quests, so the guide offered them again and again. 30 guide quests are repeatable; the list comes from the server data.
- Badlands Reagent Run II says how it is done: open the Thaumaturgy Vessel Lockbox, then use an Empty Thaumaturgy Vessel on a living Scalding Whelp, once every 30 seconds. The arrow goes to the nearer of the two groups of whelps, north and south of Lethlor Ravine; it sent you north past the whelps around you. The tracker has a button for the vessel. Quests from other guides show their notes in the tracker too.
- The tracker shows the arrow's quest when it comes from another guide or step, such as Badlands Reagent Run II from Uldaman's guide: first, with its objectives and "From Dungeon: Uldaman", instead of grey among the quests not in the guide while the arrow pointed at it. Quests left out of the guide because they go on in Kalimdor say so: abandon them.
- Tremors of the Earth points at the Seal of the Earth in the east of the Badlands, where Blacklash and Hematus are summoned, not back at Garek who gave it. Until Seal of the Earth is done, Tremors leads to the nearest Pillar of Diamond, Opal or Amethyst whose runestone you still lack, then to the seal to place them: Blacklash and Hematus only appear after that. Seal of the Earth's Pillars of Diamond, Opal and Amethyst are where the server has them (the guide had two of them at the same spot, all three wrong), and both quests say how the event works.
- With nothing left in the step but quests above the level lead, the arrow first goes to a quest in your log that can be done now in the zone you are in: at 46 in the Badlands it went to Garek for Tremors of the Earth (level 50) instead of the whelps for Badlands Reagent Run II. Quests in other zones come after the step's quests above the lead.

### Removed

- Prayer to Elune in Searing Gorge: a short talk among level 50 elites for 675 XP, and its follow-up goes to Darnassus.
- The Slag Pit and Pillow paths into the caves below Searing Gorge, with the rules that came with them (subzones on path points, quest objectives beside a path's middle, cave entrances). The game gives no height, so the passages below and Thorium Point above overlap on the map, and the arrow kept mixing them up. Faldir's Cove and To Badlands stay. If you recorded them yourself, remove them with `/aq path delete Pillow` and `/aq path delete Slag Pit`.

### Added

- The AzerothQuest quest pack: 78 new quests in 24 zones where the route runs thin, as SQL for the server (`sql/2026-11-20_quest_pack_*.sql`). They scale with your level (XP and money too), stay within each zone's levels, and are themed after their zone and giver; their quest items drop for everyone in the group with the quest. The guide offers them as optional quests in their zone's step, with waypoints for giver and objectives, but only on a server that has the pack: it asks the server for one of the pack's items at login and leaves the pack out if the server does not know it. `sql/2026-11-20_quest_pack_poi.sql` gives them their areas on the world map, as the game's own quests have: where the creatures to kill or loot are, and where to hand in. `tools/questpack/` builds the SQL, the map areas and the guide's tasks.
  - Restart WoW after updating: there is a new file.
- CustomItemFix is built in: items the server added, whose icon the client does not know, show their own icon instead of a question mark in the bags, the bank and on the action bars, and custom armor and weapons equip with a right-click. The separate CustomItemFix addon is no longer needed; while it is enabled, it does the work and AzerothQuest stays out of the way.
  - Restart WoW after updating: there is a new file.
- Items in your bags that open with a right-click, such as the Satchel of Helpful Goods from the dungeon finder, clams and crates, get a tracker line with a button that opens them: "Open: Satchel of Helpful Goods (2)". Locked boxes are left out.
- The Undermarket, after Shadoweaver in Searing Gorge, for tailors from 250: Trade Master Kovic and Clunk. Its follow-up to Vizzklick in Tanaris is left out with the other Kalimdor quests.

## 1.1.0 - 2026-11-17

### Added

- Paths into caves. A recorded path remembers the subzone of each point, so a way down by elevators into a cave below the zone, like the Slag Pit under Searing Gorge, works: on the surface the arrow keeps to the surface part of the path, not the passage below it, and with the target down in the cave it always goes by the path, even where the target looks nearer on the map. Record it from outside: `/aq path start Slag Pit`, walk to the elevators, ride down, walk to the target, `/aq path stop`.
  - Paths with subzones are only used from inside those subzones, or on the way to a quest objective down in them. NPCs to take quests from or hand them in to never send the arrow down a path: Taskmaster Scrange at Thorium Point, which lies above the Slag Pit on the map, had the arrow lead into the pit to hand in.
  - A quest objective beside the middle of a path is reached along it too: the arrow follows the path from where it was recorded from (its way in) up to the point nearest the target. The shipped Pillow path, from the Cauldron through the Slag Pit, leads to Overseer Maltorius and the Fiery Flux plans, the Dark Iron pillows and the Taskmasters and Slavers of Culling the Competition.
  - A path that leads from one subzone into another is named on the arrow by where it leads: "Path into The Slag Pit", not by the name it was recorded under ("Path to Pillow" for every quest down there).
  - The Slag Pit path is shipped: the way down to the Incendosaurs of Incendosaurs? Whateverosaur is More Like It, whose guide spot is moved to where they were found (50.5, 38.7), not 12 map units north.
- Quests whose target is in a cave can name the cave (`cave = "The Slag Pit"`): with its entrances known, the arrow goes to the nearest entrance while you are on the surface.

- The dungeon arrow also points at quest objectives inside the instance, from where the server spawns them: the Magenta Fungus Caps of Uldaman Reagent Run, Gnomeregan's Gyrochronatom and about 110 more objectives in 26 dungeons and raids. It goes to the nearest spot of an objective a quest in your log still needs, "Magenta Fungus Cap (Uldaman Reagent Run)", before any boss, and to the next boss once your quests there are done. `/aq dungeon status` names the nearest objective. It needs mod-coordinates on the server, like the dungeon arrow.
  - Restart WoW after updating: there is a new file.

- An arrow inside dungeons and raids. The game gives no position there, so the arrow points nowhere; with the server module mod-coordinates the server sends where you are and where the bosses stand, and an arrow points at the next boss still alive, in the order the instance is played: "Edwin VanCleef, 120 yards". After each fight it checks which bosses are dead and moves on to the next; in Icecrown Citadel it goes on to Festergut after Saurfang, not to the Lich King who is nearer behind a teleporter. Drag it where you want it. `/aq dungeon` turns it off and on, `/aq dungeon next` points at another boss, `/aq dungeon status` says what it knows. Without the module nothing shows.
  - Restart WoW after updating: there is a new file.

- Bosses on the dungeon map. With mod-coordinates' dungeon maps on the server, each boss of the instance you are in gets a skull on the world map, on the floor it stands on: the one the dungeon arrow points at is bigger, killed ones are faded, and hovering one names it. Classic and TBC dungeons need the WDM patch for their maps; Wrath ones have them already. `/aq dungeon pins` turns them off and on.

- Recorded paths can lead from one zone into another. With you in one of a path's zones and the arrow's target in the zone at one of its ends, the arrow follows the path towards that zone, wherever in it the target is: "Path to Badlands (6/29)". The second shipped path, To Badlands, goes through the pass between Searing Gorge and the Badlands, both ways. More found quest objective spots are shipped too.
  - A path whose name says where it goes is not doubled on the arrow: "Path (29/29)", not "Path to To Badlands".

- The tracker shows the XP waiting in your quest log: "Ready to hand in: 3 quests, 12,450 XP (enough for level 43)", or how much is still missing for the next level. It is worked out as the server does it, so quests far below your level count for less. It shows from two quests ready, or from one that gives a level.

- When the guide's step only waits for your level, the tracker names the zone with the most you can do now: "Most to do now: Badlands (5 quests)". Quests you can take, and quests in your log you can do or hand in, are counted where they are. It shows from three quests, and not when you are already in that zone. Steps for other races and grey quests are not counted: a dwarf was sent to Eversong Woods.

- Group quests say how many players they are made for, from the server: "Group quest: 3 players."

- The tracker says when to use your hearthstone. With it ready, and the inn it is bound to much nearer the arrow's target than you are, it shows "Hearth to Booty Bay: Cortello's Riddle is 600 yards from there" with a button to use it. It needs to save at least 800 yards; a target on the continent you are bound on, while you are on another, counts too.

- Paths you record for the arrow. For a place a straight arrow cannot reach, such as the long way down to Faldir's Cove, type `/aq path start Faldir's Cove` where the way begins, walk it, and `/aq path stop` at the end. When the arrow's target lies at either end of a path and you are near it, the arrow follows the path point by point: "Path to Faldir's Cove (12/40)". `/aq path` lists your paths, `/aq path delete <name>` removes one. Away from the path, the arrow first goes to where it begins. Paths are kept for all your characters, and recorded paths are shipped with the addon for everyone: the way down to Faldir's Cove is the first, for Land Ho!, Deep Sea Salvage, Drowned Sorrows and the Sunken Treasure chain.
  - Restart WoW after updating: there is a new file.

- On the taxi map, the flight path the arrow says to fly to is marked with a pulsing green ring and "Fly here".

- Where quest objectives were found now comes with the addon. The spots the arrow learns (where an objective counted up) are collected from players' SavedVariables into QuestSpotsData.lua, about 950 spots for 208 objectives of 142 quests so far, and every character uses them with its own: "(where players found them)". The Night Watch's Skeletal Horrors at Tranquil Gardens and the Coast Isn't Clear's murlocs on Westfall's south coast are found this way, not where the guide said.
  - Restart WoW after updating: there is a new file.
- For guide work, `tools/guides/import_learned_spots.py <SavedVariables\AzerothQuest.lua>` adds the spots in a SavedVariables file to QuestSpotsData.lua and lists the guide spots furthest from where the objectives were found.

- Help with a full quest log. From 23 of 25 quests, the tracker names the quests worth abandoning to make room, with the reason: a dungeon's quests first ("abandon The Defias Brotherhood (for The Deadmines)"), then red ones ("Southshore (level 38)"), quests the guide does not have and quests that wait three levels or more. Quests ready to hand in are never named. With the log full, the arrow and the tracker stop sending you to new quests, which you could not take anyway. A quest is only suggested to take now for later, and only auto-accepted early, while the log keeps room below 23 with it: Zanzil's Secret was suggested for later and, once taken, named as the quest to abandon.

- Quest chains, like Wowhead's series. `/aq chain` opens a window with the chain of the quest the arrow goes to, or of any quest (`/aq chain Gather Rot Blossoms` or its ID), and Alt-click on a quest in the tracker opens its chain. Each quest is listed with where it is taken and handed in, and whether it is done, in your log, ready to hand in, open or waiting for a level; the one you are at is marked. Click a quest for its waypoint. The tracker's details for a quest say where it stands in its chain and where the next one goes, for example "Chain 7/15, next: Juice Delivery > Abercrombie (Duskwood)".
  - Restart WoW after updating: there is a new file.
- For guide work, `tools/guides/check_chain_routes.py` reads every chain as the player walks it and lists long trips back to a place just left, chains that wait three or more levels for their next quest, quests in an earlier step than the one before them, and follow-up quests on the server that no guide has.

- A beam of light in the world where the arrow points, so you can see the spot itself and not only the arrow. Only you see it. It needs the server module mod-drawestuff. Without it, nothing changes. The beam appears when you come within about 150 yards. `/aq beam` turns it on or off.
  - Slim beams also mark the five nearest mobs and objects within 60 yards that a quest in your log still needs: mobs to kill, mobs that drop a quest item you lack, and things to loot or use. A beam goes when its target is dead, looted or in combat, or when you have enough. `/aq targets` turns them on or off.
- Playing in a group, the tracker names the party members who do not have a quest in their log, for example "Not in log: Tntpriest". Shift-click the quest in the tracker to share it with the party. `/aq share` shares every quest someone in the party lacks. Only party members close enough to see are judged, and nobody while you are on a flight: the game does not know the quest log of someone far away, so they were wrongly listed as missing the quest. Their objective progress is not shown: that would need the addon to talk between characters.
- Waypoints learn where you actually find quest targets. When an objective counts up, such as "Murloc Eye: 1/3", AzerothQuest remembers where you stood, for all your characters. After three times in the same zone, the arrow goes where you found most of them, marked "(where you found them)", instead of the guide's spot. Kills in another zone do not count. `/aq learn` turns this on or off.
  - Restart WoW after updating: there are two new files.

- `/aq report` opens a window with everything a bug report needs, ready to copy with Ctrl+C: your character, the guide step, your exact position and subzone, where the arrow points and why, and your quest log with each objective's progress. Paste it instead of a screenshot. The last report is also kept in the SavedVariables file.
  - Restart WoW after updating: there is a new file.

- 59 quests the guides did not have yet, from the live server, each in the step of its zone and faction:
  - Silithus (58-60): Hermit Ortell's Twilight Lexicon, the search for Natalia with Commander Mar'alith and Brann Bronzebeard's dwarves, the Abyssal Council for the Wildmanes and Aurel Goldleaf, Deathclasp, and the reports to Marshal Bluewall or General Kirika. The Wind Stone quests say what to wear to summon a Templar or a Duke.
  - Winterspring: High Chief Winterfall and Words of the High Chief, Witch Doctor Mau'ari's luck quests, Shy-Rotam, Jaron Stoneshaper's Enraged Wildkin (Alliance), Ranshalla's chain from Erelas Ambersky, so Wildkin of Elune can now be reached (Alliance), and Guarding Secrets with Wild Guardians in Felwood (Horde).
  - Outland: Showdown against Goc in Blade's Edge Mountains, and Altruis the Sufferer's quests in Nagrand with their Aldor and Scryer lead-ins in Shadowmoon Valley.
  - Kravel Koalbeard's errands between Booty Bay and the Mirage Raceway, Stolen Silver in the Barrens (Horde) and Amped for Revolt! in Icecrown (Horde).
  - Dungeon and raid chains, level 70 reputation chains (Netherwing, Ogri'la, Sha'tari Skyguard), profession and PvP quests and the Ahn'Qiraj war effort tasks are still not included.

- Flight times. When the arrow sends you to a flight master, it says how long the flight takes, for example "Fly to Ironforge (about 1:49)". On the taxi map, the tooltip of a destination shows the time, with the hops of a longer route added up. The times are worked out from the game's flight paths and the server's flight speed, and checked against the 713 flights FlightMap has measured, to within a few seconds. A flight you have taken is timed, and from then on that time is used for all your characters. If FlightMap is installed, its own flight time line on the taxi map is enough, so AzerothQuest does not add a second one. While you fly, a small bar shows where you are going and counts down the time left. Drag it to move it, or switch it off in the options ("Show a flight timer bar while flying"). When no time is known for a route, the bar counts up instead. `/aq flight` shows what the addon knows about your flights.
  - Restart WoW after updating: there is a new file.

- The tracker reminds you of Taming the Beast as soon as you can take it, wherever you are. For example, a level 10 dwarf hunter sees "Class quest: Taming the Beast from Grif Wildheart (Dun Morogh)". Click it for its waypoint. The class quests are in a step of their own at the end of the guide, so before this you only heard of them when you happened to be in the trainer's zone.
- At a quest giver, the tracker tells you to take a quest the server offers that the quest level setting holds back, so you do not have to walk back for it later. With the setting at +2 you see, for example, "Take Filthy Paws from Mountaineer Stormpike now for later (level 13)". Once it is in your log, the guide lists it as too high for now and comes back to it at that level. With auto-accept on, these quests are accepted automatically too.

- Quests from the capital cities, 109 Alliance and 81 Horde from the live server: Stormwind, Ironforge, Darnassus, the Exodar, Orgrimmar, Thunder Bluff, Undercity, Silvermoon, Shattrath and Dalaran. Each one is in the levelling step that matches its level and faction, as an optional quest. While you are in the city, the tracker lists up to three of them to pick up: the current step's first, then the nearest. Grey quests are not listed. Chains that go on outside the city, like The Missing Diplomat in Duskwood, the Wetlands and Dustwallow Marsh, are shown in those zones.
  - Cloth donations, raid boss heads, the tier 0.5 chain, riding lessons, Netherwing mounts, repeatable Aldor and Scryer turn-ins, Dalaran's dailies and holiday quests are not included.
  - Quests from givers who are hostile to your faction are left out, such as Zardeth's Horde quest in Stormwind.
  - Restart WoW after updating: the guide has a new file.

- Grizzly Hills, Zul'Drak and Sholazar Basin complete the Northrend guide from 68 to 80. It is now called "Northrend 68-80".
  - Grizzly Hills (73-75), 95 Alliance and 86 Horde quests: Amberpine Lodge, then the Westfall Brigade, or Conquest Hold, then Camp Oneqwah. Conquest Hold's chain starts with To Conquest Hold, But Be Careful! from High Executor Wroth in Venomspite, which is part of the route.
  - Zul'Drak (74-78), 112 Alliance and 113 Horde quests: the Ebon Watch and Light's Breach, then the Argent Stand, the Amphitheater of Anguish and Zim'Torga. The Ebon Watch quests after the Drak'Tharon Keep dungeon quest are optional.
  - Sholazar Basin (75-78), the same 81 quests for both factions: Nesingwary Base Camp, then the war between the Frenzyheart and the Oracles and the Avatar of Freya's waygates.
  - Zepik, Lafoo, Moodle and Goregek follow you and have no spawn. Their quests are picked up and handed in where you do them.
  - Restart WoW after updating: the guide has three new files.

- Dragonblight (levels 71-75) in the Northrend guide after Borean Tundra, for both factions: 136 Alliance and 147 Horde quests from the live server, in two steps per faction.
  - Alliance: Stars' Rest, Fordragon Hold, Moa'ki Harbor and the Wrathgate, then Wyrmrest Temple and Wintergarde Keep.
  - Horde: Agmar's Hammer, the Kor'kron Vanguard, Moa'ki Harbor and the Wrathgate, then Wyrmrest Temple and Venomspite.
  - Breadcrumbs from Borean Tundra and Howling Fjord are optional, and so is the Alliance chain to the Battle for Undercity, which starts in Stormwind.
  - The Eye of Eternity keys and Chromie's Culling of Stratholme quest are dungeon and raid quests, so they are not in the guide.
  - Restart WoW after updating: the guide has a new file.

- Borean Tundra (levels 68-74) in the Northrend guide after Howling Fjord, for both factions: 126 Alliance and 151 Horde quests from the live server, in two steps per faction.
  - Alliance: Valiance Keep, Kaskala and Unu'pe, then Fizzcrank Airstrip, the Amber Ledge, the Transitus Shield and Coldarra.
  - Horde: Warsong Hold, Garrosh's Landing, Kaskala and Unu'pe, then Taunka'le Village, Bor'gorok Outpost, the Transitus Shield and Coldarra.
  - The arrival quests come in versions for different races and are optional, since you only get one. Herald of War (to Thrall in Orgrimmar) and Across Transborea (to Dragonblight) are optional too.
  - The guide is now called "Northrend: Howling Fjord and Borean Tundra 68-74, Icecrown and Storm Peaks 77-80".
  - Restart WoW after updating: the guide has a new file.

- Howling Fjord (levels 68-72) at the start of the Northrend guide, before Icecrown and the Storm Peaks: 138 Alliance and 111 Horde quests from the live server, in two steps per faction.
  - Alliance: Valgarde, Utgarde, the Explorers' League Outpost and Fort Wildervar, then Westguard Keep (Skorn, Gjalerbron, Steel Gate) with Kamagua and Scalawag Point.
  - Horde: Vengeance Landing, the Windrunner fleet, New Agamand, Baleheim and Camp Winterhoof, then the Apothecary Camp with Kamagua and Scalawag Point.
  - At Skorn, the Westguard Sergeant and the Winterhoof Brave only come when you use the Westguard Command Insignia or the Winterhoof Emblem. Their quests point to Skorn, and the insignia and emblem get use buttons.
  - The Cleansing points to the Frostblade Shrine, where you meditate.
  - The guide is now called "Northrend: Howling Fjord 68-72, Icecrown and Storm Peaks 77-80".
  - Restart WoW after updating: the guide has a new file.

- The tracker lists the nearest quests you can pick up in your zone, three at most, below the quests in your log. Click one for its waypoint. In Kharanos with nothing in the log, it used to say only "No guide quests in your quest log." and never mentioned Frostmane Hold or Operation Recombobulation. Optional, grey and reputation-locked quests are not listed.

- Netherstorm and Shadowmoon Valley (levels 67-70) complete the Outland guide from 58 to 70 for both factions.
  - Netherstorm, 149 quests: first Area 52, the manaforges and the Kirin'Var mages at Sunfury Hold, then the Stormspire, the Eco-Domes, the Ethereum and the Protectorate's fight with Dimensius. Its hubs are neutral, so both factions get the same steps. The Aldor or Scryers quests at the manaforges wait for your reputation with that side.
  - Shadowmoon Valley, 64 quests per faction: first Wildhammer Stronghold or Shadowmoon Village (Legion Hold, the Deathforge, the fel reavers and the Path of Conquest), then the Aldor and Scryers, Karabor, the Ashtongue, Teron Gorefiend and Neltharaku.
  - Some quest givers only appear when summoned, and each has a waypoint: the Image of Archmage Vargoth (his staff gets a use button), the Image of Commander Ameer, and the gryphon or wind rider of the Path of Conquest (the flare gun gets a use button).
  - The Netherwing reputation chain needs a flying mount and has daily quests, so it is not in the guide. Neither is Learning to Fly, nor the Karazhan attunement.
  - Restart WoW after updating: the guide has two new files.

- Blade's Edge Mountains (levels 65-68) in the Outland guide for both factions: 72 Alliance and 71 Horde quests from the live server, in two steps per faction after Nagrand.
  - Alliance: Sylvanaar (Commander Skyshadow, the ogres, the Stouthammers and Vindicator Vuuleen), then Toshley's Station and Evergrove (the gnomes' test flights, Baron Sablemane, the Wyrmcult and Wildlord Antelarion).
  - Horde: Thunderlord Stronghold (Tor'chunk Twoclaws, Rexxar, Baron Sablemane and T'chali), then Mok'Nathal Village and Evergrove (Leoroxx, the spirit caller, the Wyrmcult and Wildlord Antelarion).
  - The level 70 dailies of Ogri'la and the Skyguard are not in the guide.
  - Breadcrumbs on to Netherstorm and Shadowmoon Valley are optional.
  - Restart WoW after updating: the guide has a new file.

- Nagrand (levels 65-68) in the Outland guide for both factions: 77 Alliance and 94 Horde quests from the live server, in two steps per faction after Terokkar Forest.
  - First step: Telaar or Garadar, the Throne of the Elements, Nesingwary's camp, the Consortium at Aeris Landing, Wazat and Lantresor of the Blade.
  - Second step: the Ring of Blood, Nesingwary's masteries, the Murkblood, Altruis the Sufferer and, for the Horde, Saurfang the Younger and the Greatmother's chain.
  - Garadar's chain runs through Kilrath in Terokkar Forest, and Altruis' through Sal'salabim in Shattrath. Both are now part of Nagrand instead of being optional in Terokkar.
  - Trips to Thrall in Orgrimmar and A'dal in Shattrath at the end of the Mag'har chain, and the visions that lead on to Netherstorm and Shadowmoon Valley, are optional.
  - Restart WoW after updating: the guide has a new file.

- Terokkar Forest and Shattrath City (levels 62-65) in the Outland guide for both factions: 79 Alliance and 83 Horde quests from the live server, in two steps per faction after Zangarmarsh.
  - First step: Shattrath City (A'dal, Khadgar's City of Light, the Lower City and Wind Trader Lathrai), then Allerian Stronghold or Stonebreaker Hold, Firewing Point and the Cenarion Thicket.
  - Second step: the Lower City's Skettis camp with Kirrik and Mekeda, the Auchenai tombs, the Bone Wastes and the Sha'tari Base Camp.
  - The Aldor or Scryers quests are optional. You choose a side, and each side's quests lock the other side's.
  - Sal'salabim, Can't Stay Away and Discovering Your Roots are for later zones, so they are not in this part.
  - Restart WoW after updating: the guide has a new file.

- Quests in your log that the guide does not list now show in the tracker, below the guide quests. Holiday quests such as Fire Brigade Practice show there with their progress, kill objectives get the kill button, and a quest item gets a use button. The Water Bucket for Hallow's End's fire quests (Fire Brigade Practice, Fire Training, Stop the Fires! and "Let the Fires Come!") gets a button while it is in your bags. They have no arrow, because the guide has no coordinates for them. Hover over one to see its objectives, or use the full tracker view.

- Zangarmarsh (levels 60-65) in the Outland guide for both factions: 61 Alliance and 59 Horde quests from the live server, in two steps per faction after Hellfire Peninsula.
  - Alliance: the Cenarion Refuge and Telredor (Umbrafen Lake, the drains, the Dead Mire and Feralfen), then Orebor Harborage (the Ango'rosh, the Daggerfen and Marshlight Lake).
  - Horde: the Cenarion Refuge and Swamprat Post, then Zabra'jin (Shadow Hunter Denjai, the Daggerfen and Zurjaya's fishing quests).
  - Both factions go on to Sporeggar and Watcher Leesa'oh in the west.
  - Each faction's outposts are hostile to the other, so their quests are only in that faction's steps.
  - The Cenarion Expedition and Return to the Marsh start at the Cenarion Post in Hellfire Peninsula. The guide shows them only while you are there and does not send you back.
  - Breadcrumbs to Nagrand and Terokkar Forest are optional.
  - Restart WoW after updating: the guide has a new file.

- A new Outland guide, starting with Hellfire Peninsula (levels 58-63) for both factions: 81 Alliance and 92 Horde quests from the live server, in two steps per faction. Pick "Outland 58-70" in the guide selector.
  - Alliance: Honor Hold (the Dark Portal, Force Commander Danath, Zeth'Gor, Expedition Point and Shatter Point), then the west from the Temple of Telhamat (the Longbeards, the Cenarion Post and Naladu).
  - Horde: Thrallmar (Nazgrel, Spinebreaker Post and Reaver's Fall), then the west from Falcon Watch (the blood elves, the Mag'har Post, the Cenarion Post and Naladu).
  - Each step starts with Through the Dark Portal. With mod-individual-progression the Dark Portal opens at progression stage 8 (see the Progression guide).
  - The Mag'har chain via Thrall in Orgrimmar and Report to Zurai, which leads on to Zangarmarsh, are optional. The level 70 quests (Magtheridon and the Hellfire Citadel keys) are not in the guide.
  - Aeranas, who appears when you use Avruu's Orb, has his own waypoint at Haal'eshi Gorge.
  - Restart WoW after updating: the guide has two new files.

- 22 Eastern Kingdoms quests a full audit of the live server found missing, each in the step it belongs to: Eagan Peltskinner in Northshire, the Mornbrew errands in Coldridge Valley, A Rogue's Deal in Tirisfal, Well Watcher Solanian's class breadcrumbs and the Sunstrider Isle quests in Eversong, Allegiance to the Horde, Dream Dust in the Swamp, An OOX of Your Own and Grim Message. Dungeon chains such as Scholomance (Western Plaguelands) and Uldaman's reagent runs stay out of the leveling route.
- Quests that need a reputation say so and wait for it: "Needs Friendly with Timbermaw Hold.", or "Only while below Neutral with Booty Bay." for Traitor to the Bloodsail. Until your reputation meets the requirement, the arrow does not send you to the quest giver and the guide does not wait for it. The addon reads your standing from the reputation list.

- A slider in the options sets how far above your level guide quests open, from 1 to 10 levels (default 5). Lower is safer, higher gets you more quests earlier. It is saved per character and applies after /reload; a Reload UI button sits next to it.

- The rest of Kalimdor up to level 58 for both factions, built from the live server: 188 quests in six new zones after Feralas. Kalimdor now has a route from level 1 to 58 for the Alliance and the Horde.
  - Tanaris (43-55): Gadgetzan and Steamwheedle Port, then the southern desert with Tooga, the Dunemaul ogres and the Uldum pedestal.
  - Un'Goro Crater (50-56): Marshal's Refuge, J.D. Collie's crystal pylons, Lar'korwi and the apes, A-Me 01 and Linken's chain.
  - Felwood (48-58): the Emerald Sanctuary and Jaedenar, Eridan Bluewind's Jadefire, the Cenarion salves, Trey Lightforge and Timbermaw Hold.
  - Azshara (47-58): Loh'atu's spirits, Kim'jael, Duke Hydraxis and Loramus Thalipedes. Jediga's quests are Horde only, because she is of the Orgrimmar faction and her deliveries go to the Horde capitals.
  - Winterspring (52-58): Everlook, Donova Snowden and the Winterfall furbolgs, Storm Shadowhoof's hunts and Umi's yetis.
  - Silithus (55-58): Cenarion Hold's supply lines, Beetix and Noggle, Geologist Larksbane and Southwind Village. The war effort quests are in the Progression guide.
  - Places the server does not mark have their own waypoints: the crystal pylons, the moonwell in Darnassus for Felbound Ancients, the corrupted moonwell for Winna's kitten, the Gorishi hive where the Queen is summoned, and Southwind's tower.
  - Restart WoW after updating: the guide has six new files.
- The faction check also looks at who a quest is handed in to, not only who gives it.

- Feralas for both factions (levels 40-52), built from the live server: 74 quests in two steps per faction, after Dustwallow Marsh.
  - Alliance: Feathermoon Stronghold (the Hatecrest naga, the Ruins of Solarsal, the missing courier) and the High Wilderness (the Moonweavers' Grimtotem camp, the Zukk'ash hive, Rockbiter and Shay, the Stave of Equinex).
  - Horde: Camp Mojache (the Woodpaw gnolls, the Gordunni ogres) and Witch Doctor Uzer'i's muisek hunts, the Northspring harpies and the Dark Heart.
  - Uzer'i's muisek chain needs the trip to Neeru Fireblade in Orgrimmar, so A Strange Request is part of the route. Mountain Giant Muisek points to the Land Walkers and Cliff Giants, and Freedom for All Creatures to the Sprite Darter pen in the Grimtotem camp.
  - Long chains that leave the zone are optional: the Stave of Equinex (Teldrassil and Tanaris), the orphaned hatchling (Thousand Needles and the Hinterlands) and the reports to Orgrimmar.
  - Restart WoW after updating: the guide has a new file.

- The Barrens for the Horde (levels 10-30), built from the live server: 82 quests in four steps, between Durotar and Ashenvale.
  - The Crossroads (10-18): Sergra Darkthorn's hunts, Thork's raiders, the harpies for Darsok, the Kolkar for Regthar Deathgate, and the wind rider errands that teach the flight paths.
  - Ratchet and the north (14-20): Gazlowe's pirates, the Samophlange, Wizzlecrank's Shredder, the Venture Co. and Northwatch Hold.
  - Camp Taurajo (18-25): Jorn Skyseer's beasts, Mangletooth's quilboar, Tatternack and Mankrik's wife.
  - Bael Modan and the south (22-30): Gann Stonespire, Feegly the Exiled and Mahren Skyseer.
  - Verog the Dervish points to the Kolkar at the Stagnant Oasis, since he appears as you kill them. The Crossroads, Ratchet and Camp Taurajo flight paths and inns are in the steps.
  - Restart WoW after updating: the guide has a new file.

- Quests that need an elite say so: "Colonel Kurzen is a level 40 elite: bring a group." The guide finds these from the server, for about 80 quests: a kill objective that is elite, or an item only an elite drops (Kurzen's Head). Among them are Hogger, Mor'Ladim, the Arathi Wanted posters and King Mukla.

- The Hidden Key now waits until Colonel Kurzen opens at level 35, and says "Do it together with Colonel Kurzen: same place." This also holds once the key is in your bags: the arrow skips the strongbox and the tracker lists The Hidden Key last until level 35, so both are done on one trip. Bookie Herod's Strongbox is in the same cave as Kurzen, so going in for the key alone wasted a trip. Other quests can be paired the same way.

- Timed quests are marked, and the tracker counts them down. The guide says "Timed quest: 15 minutes from when you take it." before you take one, so you can set off when ready. Once it is in your quest log, its tracker row shows the time left (12:34), updated every second, even in combat. Eight guide quests have a time limit on the server, among them MacKreel's Moonshine (Arathi to Southshore, 15 minutes).

- Optional breadcrumb quests given outside their step's zone are now mentioned only when you are in that zone. For example, in Stormwind the tracker reminds you to pick up James Hyal (1301) from Connor Rivers, the breadcrumb to Vincent Hyal in Menethil Harbor. Click the reminder for a waypoint. The arrow no longer sends you to another zone for such a quest, and the reminder goes once you have taken the quest it leads to. The server's breadcrumb list decides which quests get this, so future guide quests get it too. It covers 29 quests, among them Tinkmaster Overspark and Klockmort's Essentials for Gnomeregan, Malin's Request, Horde Trauma, the four A Call to Arms: The Plaguelands! quests, Brother Anton and Trouble In Darkshore?.

- A Progression tab in the spellbook. It is a side tab below your spell tabs, with the book icon. It shows your mod-individual-progression stage, what is open to you, what moves you to the next stage, and the full list of stages, with a button that opens the Progression guide. The addon reads the stage from the module's hidden marker quests (66000 + stage) in the server's completed-quest list, so it needs no GM command, and it refreshes the list each time you open the tab.

- A Progression guide for mod-individual-progression. Choose "Progression (mod-individual-progression)" in the guide list. It has one step per stage, built from the live server and the module's own stage list. Each step has the quests that stage needs, a note on the boss that moves you on, and a waypoint to the raid entrance.
  - Stages 1-3: Attunement to the Core, the Onyxia chains for each faction (Drakefire Amulet / Blood of the Black Dragon Champion) and Blackhand's Command.
  - Stages 4-5: Simply Bang a Gong! and Chaos and Destruction. The long Scarab Lord chain is there too, as an optional alternative.
  - Stage 7: the Scourge Invasion quests and the Naxxramas attunement, with the module's Naxxramas teleporter in Eastern Plaguelands.
  - Stage 8: Into the Breach, which opens the Dark Portal.
  - Stages 9-12: Karazhan's Master's Key and the attunements for Serpentshrine Cavern, Tempest Keep, Hyjal and the Black Temple.
  - Stages reached by a boss kill alone (C'Thun, Kil'jaeden) are notes the guide moves past.

- Into the Breach (Agent Proudwell at the Dark Portal) is now in the Blasted Lands step for both factions. On this server, mod-individual-progression uses it to open the Dark Portal: turning it in moves your character to the TBC stage. Proudwell only appears once you have reached the Naxxramas stage, so the quest is optional and has a note explaining this. `server.md` describes it too.

- Ten more Eastern Kingdoms quests that a full audit found missing:
  - Wanted: "Hogger" in Elwynn.
  - Redridge's wanted posters for Gath'Ilzogg and Lieutenant Fangore, and Morganth, which ends Theocritus' chain.
  - Wetlands: Fiora Longears and James Hyal, both optional leads to Kalimdor.
  - Valik in Alterac Mountains.
  - Supplies for Nethergarde, from Darkshire to the Blasted Lands.
  - A Plague Upon Thee (5902), the Horde step of the termite chain. Without it, the chain could not be finished.

- Silverpine Forest and Ghostlands for the Horde (levels 10-21), from the live server. They close the gap between the Undead and Blood Elf starting zones and Hillsbrad.
  - Silverpine Forest: the Sepulcher, with Dalar Dawnweaver's Arugal chain, the Rot Hide gnolls, Renferrel's recipe for death, Ambermill and Fenris Isle.
  - Ghostlands: Tranquillien, with Arcanist Vandril's villages, the Amani trolls, Dar'Khan's lieutenants and Deatholme.
  - Both zones include their flight path and inn.
  - Culinary Crunch has no objective waypoint, because the live loot table only drops its spider legs in Duskwood.

- Burning Steppes, Western Plaguelands and Eastern Plaguelands for both factions, from the live server. The level 50-60 route is now complete, and the three placeholders are replaced.
  - Burning Steppes (50-56), Alliance at Morgan's Vigil: Oralius' ogres and the True Masters chain.
  - Burning Steppes (50-56), Horde at Flame Crest: Krom'Grul and The Rise of the Machines.
  - Western Plaguelands (51-58), from Chillwind Camp (Alliance) or The Bulwark (Horde): the Scourge cauldrons, the watchtowers and Andorhal, Janice Felstone and Chromie.
  - Eastern Plaguelands (53-60), from Light's Hope Chapel: the Redpaths of Darrowshire, Tirion Fordring's redemption, Nathanos Blightcaller and Aurora Skycaller.
  - Left out: repeatable turn-ins (cauldrons, scourgestones, Craftsman's Writs), dungeon and raid chains (Scholomance, Stratholme, Blackrock, Naxxramas) and reputation rewards.
  - A Plague Upon Thee now ends at the Northridge Lumber Mill crate.
- Gammerita, Mon! now waits for Snapjaws, Mon!, as the live server's chain requires.

- Searing Gorge and Blasted Lands for both factions, from the live server. Searing Gorge replaces its placeholder.
  - Searing Gorge (43-50): Thorium Point's Thorium Brotherhood jobs, Kalaran Windblade's Torch of Retribution and the Grimesilt outhouse, with the Thorium Point flight path for both factions. Alliance also gets the Horn of the Beast, Suntara Stones and Prayer to Elune.
  - Blasted Lands (45-55): the Bloodmages' buff quests, Kum'isha, and the Fallen Hero of the Horde's chain, which is optional because it is given at the Swamp of Sorrows border. Alliance gets the Nethergarde Keep flight path.
  - Proof of Deed (Loch Modan) is the end of Searing Gorge's Horn of the Beast chain. It was left out as a Hinterlands quest before and is included now.

- Swamp of Sorrows and The Hinterlands for both factions, from the live server. The Hinterlands replaces its single-quest placeholder.
  - Swamp of Sorrows, Alliance (35-45): Watcher Biggs' lost caravan, the Draenei at Harborage and Galen's escape.
  - Swamp of Sorrows, Horde (35-45): Stonard, with Katar's and Tok'Kar's coastal threat, Fel'zerul and the Atal'ai exiles, and the Stonard flight path and inn.
  - The Hinterlands, Alliance (40-50): Aerie Peak, with the Wildhammer troll hunts, Sharpbeak, Featherbeard and Rhapsody Shindigger.
  - The Hinterlands, Horde (40-50): Revantusk Village, with Huntsman Markhor, Primal Torntusk, Rin'ji and Lydon's venom.
  - Quests that are turned in elsewhere, PvP quests, and the Sunken Temple chain are optional or left out.

- Waypoints for Northrend. Icecrown and The Storm Peaks listed their quests without positions, so the arrow had almost nothing to point at. Now every one of their 367 quests has its pickup and turn-in, and most have an objective waypoint, all from the live server.
  - NPCs on the Orgrim's Hammer and The Skybreaker gunships point to where the ship flies, for example "Sky-Reaver Korm Blackscar (Orgrim's Hammer)".
  - Objectives that exist only as scripted events (vehicle and kill-credit quests) have no position anywhere and stay without an objective waypoint. That is about one in five in Icecrown and one in six in The Storm Peaks.

- Filled the gaps in four older zones, checked against the live server. Each zone has a coverage test so new gaps show up.
  - Dun Morogh: A Pilot's Revenge, The Public Servant, Tundra MacGrann's Stolen Stash and Protecting the Herd, for Dwarves and Gnomes in Kharanos.
  - Loch Modan: the Honor Students chain for Dwarves and Gnomes.
  - Westfall: Grimbooze Thunderbrew's Sweet Amber chain, optional because it crosses seven zones at level 40.
  - Stonetalon Mountains: Blood Feeders, Arachnophobia, Elemental War, Jin'Zil's Forest Magic and Calling in the Reserves for Horde, and Retrieval for Mauren for Alliance.

- Badlands for both factions, from the live server. It replaces the single-quest placeholder with 54 quest tasks in two steps.
  - Alliance (35-45): Prospectors Ryedol and Ironband, Sigrun Ironhew and Garek, plus the Hammertoe and Theldurin chains.
  - Horde (35-45): Kargath, with Neeka Bloodscar, Jarkal Mossmeld, Gorn and Innkeeper Shul'kar.
  - Both factions get Lotwil Veriatus's rock elemental studies and Rigglefuzz's pearls.
  - Kargath sits on the edge of the Badlands map, and the tools had put its NPCs in Searing Gorge. They are now in Badlands, so Badlands Reagent Run and Broken Alliances are regular local quests.

- Thousand Needles and Dustwallow Marsh for both factions, after Desolace in the Kalimdor guide: 218 quest tasks in five steps, built from the live server.
  - Horde: Freewind Post (25-33), with the Galak centaur, Dorn Plainstalker's tests, Hagar's alien egg and the Grimtotem captives.
  - Both factions: the Shimmering Flats racing camps (30-38).
  - Alliance: Theramore (35-45), with the Defias deserters, Tabetha and Direhorn Post, and Jaina's Alcaz Island chain.
  - Horde: Brackenwall Village (35-45), with Nazeer's spies, the Black Shield, Krog and the brood of Onyxia.
  - Both Dustwallow steps include Mudsprocket, Witch Hill and Stonemaul.
  - Quests that continue on another continent or in another zone, or that repeat, are optional.
  - The steps include the Freewind Post, Theramore and Brackenwall flight paths and their inns.

- `server.md` lists the server modules the guide is built for. mod-individual-progression is required for the vanilla quest data, and the note says which other modules affect the guide and which don't.

- Stranglethorn Vale is rebuilt for both factions from the server data: 103 quests in six steps instead of 27 in four. Alliance starts at the Rebel Camp and Nesingwary's Expedition, Horde at Grom'gol. Both continue in Booty Bay and come back for the Bloodsail Buccaneers at 37. Lieutenant Doren's Kurzen chain, Bookie Herod, Baron Revilgaz's Stone of the Tides, the Grom'gol and Yenniku chains, Mok'thardin, Drizzlik, Crank Fizzlebub and MacKinley are all in. Quests that need another zone, a rare drop or a summoned monster are optional. The steps include the Rebel Camp, Grom'gol and Booty Bay flight paths and the Grom'gol and Booty Bay inns.

- Return visits: quests a zone gives out for a later visit now get their own "Return to …" step, placed where the route reaches their level. Southshore's Alterac quests (Assassin's Contract, Baron's Demise, Crushridge Warmongers and The Ensorcelled Parchment) come back at level 34, after Arathi and Nesingwary's camp. Tarren Mill's Crown of Will and Taretha's Gift come back at 31 and 37, Arathi's Breaking the Keystone at 37-38, the Tower of Althalaxx chain at 20 and 27, Kayneth Stillwind at 25, Stonetalon's later quests at 22 and Desolace's The Corrupter at 36. Any guide gets this automatically, and a step that waits for your level no longer holds up a later zone where you can quest now.
- The tracker's kill button now also works for quests where you collect items from mobs. For Farren's Proof it targets the Torn Fin murlocs that drop the Murloc Heads. It knows the droppers of 372 guide quests' items, preferring the mobs in the quest's own zone, and kill objectives still come first. When the droppers share a name start that no other mob in the zone has, such as "Torn Fin", the button targets the nearest of them. Before, it tried the names in turn and could pick a farther mob over one standing next to you.
- The tracker now shows the step's reminders below the quests. "Set your hearthstone: Innkeeper Anderson (Southshore)" stays until you are bound there, and "Learn the Southshore flight path: Darla Harris" stays until you know it. Click a reminder to point the arrow at the innkeeper or flight master. These reminders used to appear only in the guide window.
- Route help for quest targets in another zone: when you know a flight path where you are and one in the target zone, the arrow first points to your local flight master, for example "Felicia Maline - Fly to Southshore: Huraan - Pick up: Missing Crystals". Otherwise the arrow's title names the target zone. The addon knows every flight master in the game. It learns which paths you have when you open the flight map, so open it once at any flight master.
- Rebuilt Hillsbrad Foothills and Arathi Highlands from the server data for both factions. Alliance: Southshore (Farren's coast, Syndicate, Crushridge, Dibbs' letters, the plague chain) and Refuge Pointe (Stromgarde, Trelane's tower, Thandol Span). Horde: Tarren Mill (Lydon's elixirs, the Battle of Hillsbrad, Helcular, Gol'dir and Taretha) and Hammerfall (raptor spirits, Call to Arms, Trollbane's sigils). Both factions also get Myzrael's shards and Faldir's Cove. That is 142 quests with the Southshore, Refuge Pointe, Tarren Mill and Hammerfall flight paths and inn reminders. Quests only reachable through a lead-in from a city or another zone are optional.
- The gear advisor understands quest tools such as Morbent's Bane for Morbent Fel. While the quest is active it offers to equip the tool ("Quest item: Needed for Morbent Fel") and never suggests swapping it out. Once the quest is ready to hand in, it offers your old off-hand back ("Quest done: put it back on"). Morbent Fel also gets a Use button for Morbent's Bane.
- Added the rest of Abercrombie's Duskwood chain after Note to the Mayor: Translate Abercrombie's Note, Wait for Sirra to Finish, Translation to Ello, and the optional Bride of the Embalmer with Digging Through the Dirt (Eliza is a level 31 elite). Also added the optional Lightforge Ingots in Wetlands (a second round of The Lost Ingots, hidden once you take Blessed Arm) and the Draenei breadcrumb Travel to Darkshire.
- Added a guide for each classic leveling dungeon, chosen in the guide selector with its own saved progress: Wailing Caverns, The Deadmines, Shadowfang Keep, Blackfathom Deeps, The Stockade, Gnomeregan, Razorfen Kraul, Scarlet Monastery, Razorfen Downs, Uldaman, Zul'Farrak and Maraudon. Each holds every quest for its dungeon on the server, plus the lead-in quests as optional tasks. It marks the entrance, points anything inside the dungeon to the entrance, and only shows quests whose givers serve your faction. The selector lists the leveling guides first and the dungeons after them by level, and hides dungeons whose quests all belong to the other faction.
- Added a Desolace guide (levels 30-40) after Stonetalon Mountains, with two Alliance steps (Nijel's Point, then the centaur clans and the south) and two Horde steps (Ghost Walker Post, then Shadowprey Village). It covers every startable Desolace quest on the server plus the lead-ins from Ironforge, Stormwind, Orgrimmar, The Barrens and Thousand Needles, the Gelkis and Magram clan chains as a choice you make yourself, the Nijel's Point and Shadowprey Village flight paths, and Use buttons for the Burning Gem, Demon Pick, Hand of Iruxos, Kodo Kombobulator and Ghost Magnets.
- Added a gear upgrade popup: when a bag item is an upgrade, a window shows your equipped item next to the new one, the stat gains and losses, the score gain and a bind-on-equip warning, with Equip and Skip item buttons. It waits until combat ends, the close button quiets that item for the session, Skip item hides it for good (`/aq gear reset` brings skipped items back), and `/aq gear popup` or the options turn it off.
- The guide now takes server breadcrumbs for their XP: Journey to Stonetalon Peak, Kayneth Stillwind and A Helping Hand in Ashenvale, Mountaineer Stormpike's Task and Report to Mountaineer Rockgar in Loch Modan, and Westbrook Garrison Needs Help! in Elwynn Forest. A breadcrumb only has to be picked up before the step moves on; you hand it in when you reach its area.
- Added `/aq quest <id or name>`, which shows why the guide treats a quest as done, open or locked: the server completed list, the addon's own turn-in record, skips, the quest log and any prerequisites still missing.
- Added guide quest auto-turn-in (option or `/aq turnin`): ready guide quests are picked from the gossip and greeting lists before new quests, the Continue page is clicked, and quests with at most one reward choice are completed while real reward choices are left to you.
- Added 38 missing Ashenvale quests as optional tasks: Forest Song and the Velinde chain for the Alliance, and the Zoram'gar and Splintertree Post quests, including Warsong Supplies, for the Horde.
- Added a Goldshire and Eastvale quest step for Humans and a Kharanos step for Dwarves and Gnomes after their starting valleys.
- Added the missing level 5-12 quests to the Tirisfal, Eversong, Teldrassil, Azuremyst, Durotar and Mulgore starting routes, including the Prodigal Lich chain.
- Added the Windshear Crag goblin chain to the Stonetalon route for both factions: Ziz Fizziks, Super Reaper 6000, Further Instructions and Gerenzo Wrenchwhistle.
- Added a Talondeep Path tunnel waypoint and travel note to the Stonetalon route.
- Added a report-only quest-chain audit for all guides using local AzerothCore and Questie data.
- Added built-in leveling talent builds for all ten classes; the tracker shows the next talent point without another addon.
- Added an options selector for leveling talent builds available to the character's class.
- Added flight-path reminders and tracking for Auberdine, Astranaar, Zoram'gar Outpost, and Splintertree Post.
- Added an explicit Washed Ashore pickup and search instruction to the Auberdine guide step.
- Added Nessa Shadowsong as an optional Night Elf breadcrumb before The Bounty of Teldrassil.
- Added the optional Trouble In Darkshore? breadcrumb to the Darkshore route for its 490 XP before The Absent Minded Prospector.
- Added Alliance and Horde Ashenvale leveling routes for their local quest hubs and major quest chains.
- Added the remaining required Raene's Cleansing quests through level 30, including Dartol's Rod item use.
- Added the missing level 17-22 Alliance chains for Pridewings of Stonetalon and the Stonetalon gnomish operation.
- Added Reception from Tyrande and corrected Update for Sentinel Thenysil's pickup and turn-in waypoints.
- Added the optional Supplies to Auberdine escort to the Darkshore route with its verified Ashenvale and Darkshore waypoints.
- Added an Alliance Darkshore leveling route with Auberdine quests, major side chains, and cross-zone turn-in tracking.
- Added the Trek to Ashenvale and Onward to Ashenvale report quests to the Darkshore handoff.
- Added Sigrun Ironhew's Fiery Blaze Enchantments quest to the Badlands guide with pickup, objective, and turn-in tracking.
- Added the Wanted! Marez Cowl and Wanted! Otto and Falconcrest quests to the Arathi guide with pickup, objective, and turn-in tracking.
- Added Skulk Rock Clean-up to the Hinterlands guide with pickup, objective, and turn-in tracking.
- Added the Alliance-only Extinguish the Firegut quest to the Burning Steppes guide with faction-gated tracking and waypoints.
- Added the Lord Maxwell Tyrosus report quest to the Eastern Plaguelands guide with its prerequisite and separate pickup/turn-in waypoints.
- Added the usable Questie Bloodmyst side-quest chains and Draenei Paladin Redemption chain.
- Added Mac'Aree Mushroom Menagerie to the Bloodmyst route with all four mushroom objectives.
- Added a Blood Watch flight master waypoint for Audience with the Prophet before its Exodar turn-in.
- Added High Chief Bristlelimb's spawn location, yell, and key-drop guidance to Saving Princess Stillpine.
- Added The Missing Fisherman breadcrumb and its Cowlen follow-up quests to the Draenei Azuremyst route.
- Added Chieftain Oomooroo to the Azuremyst Stillpine route with both cave objectives.
- Added an Affliction leveling talent helper for Warlocks.
- Added the item-start quest Gurf's Dignity to the Azuremyst Stillpine route.
- Added the Strange Findings quest chain to the Draenei Azuremyst route, with Nightstalker Clean Up after the Odesyus' Landing quests.
- Active quests with a required item can now be progressed using an icon Use button in the tracker.
- Active kill quests now show a button that targets the quest mob and marks it with a skull.
- Added automatic faction guidance in opposing-faction zones, based on the guide's existing quest routes.
- Added an AzerothQuest options category under Interface > AddOns for the quest tracker, automatic waypoints, quest auto-accept, and item-free auto-turn-in.
- Added a Hunter Beast Mastery leveling talent helper that previews upcoming points and tracks the recommended build.
- Added an X button to close the guide tracker; `/aq track` or `/aq tracker` opens it again.
- Added a dark, movable guide selector available with `/aq guides`.
- Guide selection now offers alternate same-faction starting routes and shows quests available to the character's race.
- Quest tasks can now be skipped or restored per character without marking them completed in-game.
- Quests can now be skipped or restored with `/aq skip` and `/aq restore`, using a quest name or ID.
- Looted quest starter items now appear in the tracker with a Use button.
- Added a Duskwood leveling route with its major quest chains and a handoff to Wetlands.
- Added the Horde Nothing But The Truth quest chain from Beggar's Haunt through the Swamp of Sorrows to Stonard.
- Expanded the Wetlands route with its harbor, coastal, Greenwarden, excavation, and Dun Modr quest chains.
- Added hearthstone reminders at Alliance-accessible inns throughout the Eastern Kingdoms leveling route.
- Added race-specific level 1-5 quest routes for all eight racial starting areas.
- Added Rescue the Survivors! to the Draenei Ammen Vale route after Urgent Delivery!.
- Expanded Northshire, Deathknell, Shadowglen, and Ammen Vale quest chains; added tracked Horde routes from level 5 to 10.
- Added Night Elf and Draenei level 5-10 quest routes, including the Bloodmyst prerequisite handoff.
- Guide quests can now be auto-accepted from questgiver and gossip dialogs with `/aq autoaccept`.
- Quests with no item rewards can be auto-turned in with `/aq autoturnin`.
- Added Seasoned Wolf Kabobs to the Darkshire quest step.
- Added a Bloodmyst Isle leveling route covering Kessel's Crossing, Blood Watch, and the Sunhawk chains.
- Added flight path tracking that hides flight master reminders and waypoints after a character learns the route.
- Added the hunters' Taming the Beast quests at level 10, each race at its own trainer.
- Added an optional stat-weighted gear upgrade advisor for bag items and quest rewards.
- Added green upgrade arrows to items displayed in Bagnon inventory.
- Added the An Old History Book item-start quest to the Duskwood guide.
- Added Alliance and Horde Stranglethorn Vale routes, including the Rebel Camp, Nesingwary, Bloodscalp, and Grom'gol quest chains.
- Added 228 available non-daily Icecrown quests to the Northrend guide, with faction and class restrictions.
- Added a Storm Peaks leveling route with 141 regular quests, faction-specific steps, and four optional Loremaster daily quests.
- Added the Stonetalon Mountains route to the Kalimdor guide with Alliance and Horde quests for levels 10–25.

### Changed

- The tracker takes less room. The kill and item buttons on a quest's line are smaller, so a line with a button is no taller than the others. Quests in your log that are still too high for you share one line, for example "9 quests for later  level 23+"; hover it to see each quest with its level and zone. `/aq tracker full` still lists them one by one.
- The tracker and arrow are much lighter. With 20 quests in the log, one tracker refresh read the quest log about 14,000 times. It happened every 1.5 seconds while you moved, because each of the guide's 2,700 tasks read the log anew. The quest log is now read once per frame, and the tracker only works out the state of the current step's tasks and the quests in your log. A refresh now reads the log about 30 times.

- The tracker's "Same spot" line now also groups quests whose targets are within 250 yards of each other, not only quests with the very same target. The Hidden Key (Bookie Herod's Strongbox) and Special Forces (the Kurzen Commandos) are in the same cave in Kurzen's Compound, so each row now names the other.

- The arrow now goes to a quest you can hand in before the next objective, unless the turn-in is more than twice as far. After blowing up the Thandol Span (633), it now sends you across the bridge to Rhag Garmason first, before the Witherbark trolls for Worth Its Weight in Gold (691). The arrow also keeps its target while the world map is open. Before, it could jump to another quest when you looked at the map. The arrow now also measures distances to quests in a neighbouring zone. The addon looked for Astrolabe in the wrong place, so a turn-in just across a zone border, like Rhag Garmason on the Wetlands side of the bridge, had no distance and lost to anything in your own zone. The route help also walks you there when that is shorter than flying. Before, it sent you 1000 yards to the flight master in Refuge Pointe to fly to Menethil, instead of 400 yards across the Thandol Span.

- Quest waypoints now say why to go there, such as "Piznik - Pick up: Gerenzo's Orders", on the TomTom arrow and in the tracker tooltip.
- The Hunter talent helper now follows a corrected Beast Mastery build that recommends real Beast Mastery talents.
- Prevented Stonetalon waypoints from returning to Kaela for quests superseded by their follow-ups.
- Adjusted the Darkshore route so WANTED: Murkdeep! sits immediately after The Absent Minded Prospector chain, matching the nearby Auberdine area.
- Alliance Ashenvale steps now unlock only after the required Darkshore quests are complete or skipped.
- The quest tracker now separates the next pickup, ready turn-ins, active objectives, and local available quests.
- The tracker now lists accepted guide quests, including quests ready to turn in, without filtering by distance.
- Quest waypoints now go directly to TomTom instead of switching through LibRover route nodes.
- Auto-waypoints now prioritize available quest givers in the current zone before objectives elsewhere.
- Active local objectives and prioritized chain turn-ins now take priority over new pickups; the Bloodmyst dragon quest chain receives waypoint priority.
- For Love Eternal no longer overrides closer regular pickups such as Buzzbox 827.

- TomTom now provides all waypoint guidance; the in-addon compass and map marker have been removed.
- The Bloodmyst route now prioritizes the Kessel quest chain through Report to Exarch before other local quests.
- The quest tracker now shows each quest's start, next objective destination, or turn-in beneath its title.
- Uncovering the Past now points to the next missing tablet fragment before routing back to Prospector Whelgar.
- The tracker now sorts quests by proximity, and hides the Hunter talent helper when no talent points are available.
- The quest tracker now only shows quests with waypoints within 12 zone-map units.
- Darkshore auto-waypoints include local pickups in nearest-target selection.
- The route now moves from Duskwood to Wetlands at level 25 without requiring every Duskwood quest to be completed.
- Automatic waypoints now choose the nearest actionable quest using cross-zone map distances.
- Duskwood's Ogre Thieves and final Look to the Stars quests now appear in the same step.
- Starting-zone choices now stay within the character's faction.
- The Ammen Vale route now delays Inoculation's turn-in until Spare Parts is ready to turn in.
- Word from Azure Watch (9314) now stays last in the tracker while finishing the Ammen Vale quests.
- Quest tracking, auto-accept, and navigation now respect the character's race-specific quest eligibility.
- Waypoints bruger nu TomTom som eneste navigation, og aktive quests vælger den næste ufuldførte objective-destination.
- Guiden vælger nu automatisk et tilgængeligt quest-step i spillerens aktuelle zone.
- Guide, tracker og waypoint opdateres automatisk ved zoneskift.
- Tracker-listen viser også relevante quests fra andre steps i den aktuelle zone.
- Auto-waypoint bruger nu samme lokale questliste som trackeren og vælger waypoint efter quest-status.
- Alliance starter-zone handoffs now match the Eastern Kingdoms or Kalimdor guide.
- Horde level-10 handoffs now match the Eastern Kingdoms or Kalimdor guide.

### Removed

- The Eastern Kingdoms guide keeps to its continent. The quests that send you to Kalimdor, such as Akiris by the Bundle to Theramore, the second Cortello's Riddle to Dustwallow Marsh, Rhapsody's Kalimdor Kocktail, The Ancient Egg and the New Frontier leads to Darnassus, are left out, with the quests that wait for them. Ghostlands and Eversong stay. If you have one in your log, it is listed among the quests outside the guide.

- Fiora Longears is gone from the Wetlands guide. The lead to Theramore, on another continent, took the arrow 22,000 yards from Westfall. When the arrow has nothing nearby to go to and falls back on a quest in your log, it now stays on your continent.

- The level 10 class quests other than Taming the Beast are gone from the guides: The Hunter's Path, Training the Beast and the warrior, warlock, mage, rogue, druid, shaman and paladin trainer quests. The server offers every race's version, so the guide could send a dwarf hunter from Ironforge to Teldrassil and on to Azuremyst Isle for nothing. Your trainer still gives you the quests if you want them.

- The unused second copy of Astrolabe in `Libs/Astrolabe` (another addon's fork, never loaded) and the old quest-ID extractor for another addon's guide files. The addon keeps using the installed `!Astrolabe`.

### Fixed

- The Star, the Hand and the Heart and Forbidden Knowledge are left out of the Eastern Kingdoms guide: the Hand of Dagun comes from Dagun the Ravenous, summoned at the Seaworn Altar in Dustwallow Marsh. The guide did not list that objective, so the arrow had nothing for the quest.
- Shadoweaver (Nilith Lokrav, Searing Gorge, for tailors from 230) is in the Searing Gorge steps, and Badlands Reagent Run II, after Uldaman Reagent Run, in the Uldaman dungeon guide (for alchemists from 210): the arrow goes to the Scalding Whelps in Lethlor Ravine while it is in your log.
  - Restart WoW after updating: there is a new file.
- The Key to Freedom is a random drop: the arrow no longer sends you to the Dark Irons for the Grimesilt Outhouse Key. Once it drops, the tracker shows a button to use it.
- With nothing to do in the step, the arrow also goes to dungeon quests in your log whose objective lies out in the world: Agmond's Fate's urns, Solution to Doom's tablet and Krom Stoutarm's chest outside Uldaman. At 44 in Booty Bay, with the Searing Gorge step waiting for level 45-48, the arrow showed nothing. Work inside a dungeon still does not pull the arrow to its entrance.
- Quests that wait for a Kalimdor quest the Eastern Kingdoms guide never had are left out too. An OOX of Your Own waited for the OOX rescues in Tanaris and Feralas, and in the Hinterlands step that wait was all the arrow had, so it showed nothing. Also gone: the Sharpbeak chain after Thadius Grimshade (Nekrum's Medallion is in Zul'Farrak), A Sticky Situation and Dream Dust in the Swamp.
- The dungeon arrow no longer waits at a boss you cannot fight. In Uldaman the Lost Dwarves are friendly to the Alliance, so their encounter never ended and the arrow stayed on them; now it passes them by, and their pin is faded with "Friendly to you". Needs mod-coordinates updated on the server.

- A quest started by an item you already carry is no longer held back by the level lead, only by the server's level: the fight for it is done. Margol's Horn, looted from the level 48 elite Margol the Rager, waited for level 46 before The Horn of the Beast was offered. The Horn of the Beast now also says that Margol is a level 48 elite, and Proof of Deed, the horn to Ironforge, is not held back.
- Rescue OOX-09/HL! in the Hinterlands is offered from level 44 at a lead of 2, not 46: the quest is level 48, but its escort meets level 46 mobs at most.
- Suntara Stones is offered after Caught! in Searing Gorge, not from level 46. The quest is level 48, but its escort meets level 44 mobs at most. Its letter to Ironforge is not held back either.
- Cortello's Riddle is no longer in the Stranglethorn guide. It gives no XP on the server, and the rest of the chain goes on in Dustwallow Marsh, so the arrow sent you to its scroll on the shore for nothing.
- An optional quest you abandon is skipped, so the arrow does not send you back for it. Required quests stay. A skipped quest can be taken back into the guide from the tracker.

- A quest in your log with no objectives goes on to whoever takes it, not back to where it began: Cortello's Riddle sent you to the scroll on Stranglethorn's shore instead of the next one in Swamp of Sorrows.

- A quest NPC that walks a long route says so, for 84 quests: Old Murk-Eye along Westfall's coast, Mor'Ladim, Boss Tho'grun, Private Thorsen, Crier Goodman and others. The notes come from the server's waypoint paths.
- With several timers running, the arrow goes to the guide's quest with the least time left.
- Eight follow-up quests the guides lacked are in: Botanist Taerix and Botanical Legwork in Ammen Vale, Galgar's Cactus Apple Surprise and Burning Blade Medallion in the Valley of Trials, Enchanted Azsharite Fel Weaponry, Wasteland and Uncovering Past Secrets for Silithus, The Activation Rune for Sholazar Basin and Failed Incursion in Zangarmarsh. Arcane Runes stays out: its finisher is not on the server.

- Objective spots come from the server's spawns where the guide had too few, for 58 quests:
  - A rare at one of several places gets them all, and the quest says so: Baron Vardus' four places in Alterac, Tethis, Washte Pawne, Lakota'mani, Baron Longshore and 19 more.
  - Objectives in different places get a spot each where the guide had one for all: The Totem of Infliction's ghoul fangs at Raven Hill and skeleton fingers at Tranquil Gardens, The Coast Isn't Clear's murlocs along the whole coast.
  - Where players found an objective again and again away from the guide's spot, and the server has it there too, the spot moves there, also with `/aq learn` off: The Dark Iron War, Singing Blue Shards, A Hunter's Challenge and others. Of the 42 guide spots far from where objectives were found, 20 are left, each with too few finds to be sure.

- The gear advisor no longer prefers grey armor to blue armor with stats. Armor counted so much for damage dealers and healers that a grey mail chest with 350 armor beat a blue leather one with +5 agility and +4 stamina for a hunter. Outside tanks, armor now counts a third as much: about 110 armor for one point of agility.

- With nothing to do in the step or zone, the arrow also goes to a dungeon quest that is ready to hand in. In Ironforge with the Hinterlands step waiting for level 42, Bring the Light (Razorfen Downs) was ready for Archbishop Benedictus in Stormwind and the arrow showed nothing. A dungeon quest's objectives are still not pointed to: they need a group.

- After logging in or /reload the guide could show other quests and steps than before. It chose, and saved, a step before the server's list of completed quests had arrived. Now it keeps the saved step until the list is in, at most 10 seconds.

- Badlands Reagent Run is in the Alliance Badlands route: Ghak Healtouch in Thelsamar gives it, and the buzzards, coyotes and rock elementals are all in the Badlands. Before, only the Uldaman dungeon guide had it.

- A quest with its timer running now takes the arrow before everything else, in any step or zone. With A Meal Served Cold in the log, the arrow went to Arathi while the 30 minutes ran out. `/aq arrow` marks it "timer running".

- Optional quests can be skipped too, with the Skip button in the guide window or `/aq skip`. The Green Hills of Stranglethorn kept the arrow at Barnil Stonepot with no way to drop it.

- Panther Mastery (Bhag'thera): she spawns at one of three places, and the guide only knew one. The arrow goes to the nearest of them, and the quest says where the other two are.

- The guide knows when a quest needs a whole group of earlier quests. Lucien Tosselwrench gives Liquid Stone only after both Gyro... What? and Study of the Elements: Rock, but the guide sent you to him after the first alone. The server's rule for such groups is now followed everywhere, which gives 33 quests the wait they were missing, most of them in Northrend.

- Quests that need a profession or skill you do not have are left out, like another class's quests: Liquid Stone (Alchemy), the Salve quests in Felwood, Sacred Cloth (Tailoring 290) and 12 more. The arrow sent a hunter without Alchemy to Lucien Tosselwrench. A quest already in your log stays.

- Pearl Diving's Blue Pearls are found on the Saltscale murlocs of Stranglethorn Vale's west coast: the arrow sent you to a dry spot in the Badlands. The Kessel Run points to the three people to warn on Azuremyst Isle instead of Kessel's Crossing. `tools/guides/check_objective_zones.py` checks every objective spot against the zones where the server has the quest's targets; these two were the only ones off.

- The arrow sends you to the flight master when the target's zone has no flight path you know, flying to the known one nearest to the target. From Booty Bay it pointed 8,440 yards on foot to Lotwil Veriatus in the Badlands, which has no Alliance flight path; now it says to fly to Thelsamar.

- Cortello's Riddle no longer sends a level 35 to the scroll on Stranglethorn's south-west shore among level 40 nagas. A quest without a fight that starts from an item now counts the danger where the item is found, not only at the people who give and take it; 16 such quests now wait for their level, Cortello's Riddle until 41 with the quest level setting at +2.

- Land Ho! (Arathi Highlands) waits for the Faldir's Cove quests, which open at 40, instead of sending you to the hard-to-reach cove at 35 for one hand-in. It is in the later Arathi step with Deep Sea Salvage and the Sunken Treasure chain.

- Hints of a New Plague? (Arathi Highlands) says where to find the Forsaken Courier: it walks the road west to Thoradin's Wall and back, and the arrow goes to where it rests for a minute.

- No more lag spikes in dungeons. Every bag update, loot message, quest log update and change in a party member's quest log scanned your bags, re-rated your gear and rebuilt the tracker and the arrow. In a dungeon, with loot and a party (or bots), that happened many times a second, and the addon's memory climbed past 50 MB. A burst of such events is now handled once, a third of a second after the first one.

- The Green Hills of Stranglethorn no longer has the arrow running after its pages. The pages drop from trolls and other creatures all over Stranglethorn Vale, and the arrow went to two made-up page spots and back to Barnil Stonepot. Chapter I to IV are offered once all the chapter's pages are in your bags, and The Green Hills itself has no waypoint while it is in your log.

- A quest that is only taken while another is in your log, to help with it, is no longer offered once that quest is ready to hand in. With The Embalmer's Heart looted, the arrow still sent you to Eliza's Grave Dirt for Digging Through the Dirt, which only summons Eliza.

- The Weathered Grave, Morgan Ladimore and The Daughter Who Lived in Duskwood wait for level 28, as the server does. The guide offered them at 25 and sent a level 26 to the grave on Raven Hill for a quest the server would not give yet. `tools/guides/check_quest_levels.py` now checks quests without a fight, which keep the guide's level, against the server too.

- When the arrow goes to a quest above your quest level setting because nothing else is left nearby, the tracker shows that quest on top instead of hiding it among the quests for later. In Wetlands at level 25 with +2, the arrow went to War Banners (level 28) while the tracker only listed it under "9 quests for later". Its details say it is above your setting.

- A quest ready to hand in no longer pulls you away from a quest that ends in the same place. At Stonewatch in Redridge, the Blackrock Champions were 300 yards north and Verner Osgood, for Howling in the Hills, 300 yards south in Lakeshire. The arrow chose Verner, though Blackrock Bounty is handed in to Guard Howe in Lakeshire too. Now it goes to the champions first, and you hand in both on one trip. A hand-in within 100 yards is still done in passing. A hand-in whose next quest leads away is not held back: in Darkshire, Gather Rot Blossoms for Tavernkeep Smitts gives Juice Delivery for Abercrombie in the west, where The Night Watch's skeletons are too, so Smitts comes first and then one trip west. The tracker puts the quest the arrow goes to at the top, so both show the same next step: in Darkshire it put Gather Rot Blossoms for Tavernkeep Smitts first while the arrow went west to Jitters and The Night Watch.

- A quest started by an item you already have, such as Theocritus' Retrieval with the Glowing Shadowhide Pendant, no longer sends the arrow back to where the item dropped, with "Pick up" and nothing to fetch there. The tracker says "Use: Glowing Shadowhide Pendant to start Theocritus' Retrieval" at the top of the quests to pick up, with a button to use it.

- The arrow no longer shows nothing while quests in your log can be done somewhere else. At level 21 in Menethil Harbor, the Wetlands step only waited for The Third Fleet (level 25) and the Wetlands quests in the log were red, so there was no waypoint, although Shadow Magic and Solomon's Law in Redridge and Stonegear's Search in Dun Morogh were ready to do. With nothing to do in the step or the zone, the arrow now goes to the nearest quest in your log that you can do, wherever it is. `/aq arrow` marks it "in the log elsewhere".

- Teldrassil, for night elves:
  - Iverron's chain is in the Shadowglen step: A Good Friend, A Friend in Need and both Iverron's Antidote quests, with the arrow going to the Grell, the Moonpetal Lilies and the Webwood Spiders for the antidote.
  - Dolanaar Delivery is taken last, from Porthannius on the way out of Shadowglen, once Tenaron's Crown of the Earth is done.
  - Crown of the Earth goes to the right moonwell for each phial: Starbreeze for the Jade Phial, the Pools of Arlithrien for the Tourmaline Phial and the Oracle Glade for the Amethyst Phial. Before, the first two pointed to the moonwell in Dolanaar and the last had no spot at all.
  - The Glowing Fruit and Ursal the Mauler say that two players may be needed.
  - Mist, walking the cub back to Sentinel Arynia Cloudsbreak, holds no fight and is offered at the server's level 7, whatever the quest level setting.
  - Tears of the Moon: the arrow goes to the nearer of Lady Sathrah's two spawn spots.

- The Algaz Gauntlet: with the Dragonmaw Scouts and Grunts dead, the arrow stayed on them although "Traverse Dun Algaz" was left. It now goes on to the north end of the pass. An objective without a count, such as Traverse Dun Algaz, also counts as done once the quest log says so, so the arrow does not send you back there when you passed it first.

- Quests with no fight in them no longer send you among mobs far above your level. The Hermit (level 25) can be taken at 17, and the guide offered it then, but Abercrombie stands among level 28 mobs in Duskwood. Such a quest now waits for its level like any other quest, also when it is already in your log, ready to hand in. 64 quests are treated this way, among them Encroaching Gnolls in Redridge. The same goes for a quest that only has you carry what its giver hands over to someone standing among hostile creatures, such as Deliveries to Sven (level 23): the supplies are in your bags at once, so the arrow sent you to Sven on the Duskwood coast right away. Now it waits in the log until the quest's level. One handed in in a town, such as The Legend of Stalvan to Clerk Daltry in Darkshire, or among creatures below the quest's minimum level, such as to Marshal Haggard among Elwynn's wolves, does not wait. In the tracker, a hand-in that waits is listed with the quests for later. A delivery where the mobs around both people are about its level, such as Mountaineer Stormpike's Task, is still offered early.

- The arrow no longer points nowhere when the step waits for a level and the quests in your log are above the quest level setting. At level 17 with +2, the Redridge step waited for Messenger to Darkshire (level 18), and A Baying of Gnolls and The Everstill Bridge (level 20) waited for level 18 too, so there was no waypoint at all. With nothing else to do, the arrow now goes to the nearest of those quests, unless it is red. `/aq arrow` marks such a target "above the level lead".

- The arrow now offers a flight to Ironforge, Stormwind, Orgrimmar, Thunder Bluff, the Undercity and Shattrath. Their flight masters were placed on the surrounding zone's map, so Report to Ironforge sent you walking 1763 yards from Loch Modan instead of to the Thelsamar flight master. Inside these cities the arrow can now also send you to the local flight master. Once you reach the flight master, the arrow keeps the flight: a target you fly to is weighed by the trip, counting the flight's time, not by the straight line, which had made the crocolisks in Loch Modan look closer than Ironforge.
- The gear advisor no longer offers a weapon for your off hand before you can dual wield. A level 14 hunter was offered Daryl's Shortsword for the empty off hand, and the game said "This item cannot be equipped". Hunters and warriors learn Dual Wield at level 20, and shamans get it from a talent. Until then, one-hand weapons are only compared with your main hand.

- Loch Modan: In Defense of the King's Lands (263) now sends you to the Stonesplinter troggs by the Stonewrought Dam, where Bingles' Missing Supplies also takes you, instead of the far south. For Bingles' Missing Supplies, the arrow goes to the nearest of Bingles' four lost tools that you still need, not only the wrench.

- The guide waits for every quest the server needs before it offers the next one. 54 quests were offered too early, mostly in Northrend chains, and the arrow went to a giver who would not give them yet. Others wait for a progression stage, such as the Silithus quests at Cenarion Hold and the Scourge invasion quests. The server's own quest links now fill in what the guide data left out, also for quests added later.

- On the Offensive is gone from the Bloodmyst Isle guide. Nobody gives it on the server, so the guide kept sending you to Vindicator Aalesia for a quest she does not have, and the Blood Watch step could never be finished.
- The Master's Glaive in Darkshore is handed in at the Scrying Bowl at the glaive, which the Phial of Scrying makes, not to Onu. The guide sent you back to Onu first.

- Horde characters in The Barrens are reminded to set their hearthstone at the Crossroads. The note says "in the Crossroads" and the inn is listed as The Crossroads, so the reminder never matched it. Town names in hearthstone notes now match whatever their case.

- The progression guide's raid attunements point to the right dungeon. The Master's Touch sent you to Karazhan, but Medivh is in the Black Morass in the Caverns of Time. Skar'this the Heretic, for The Mark of Vashj and The Cudgel of Kar'desh, is in the Slave Pens, not in Tempest Keep. Magtheridon, Seer Olum and the dungeon items of Molten Core and Blackrock Spire now point to their entrance, named like "Seer Olum (inside Coilfang: Serpentshrine Cavern)". Ten other waypoints in the guide follow the live server again.

- The guide no longer goes back to a step for a quest whose prerequisite comes later. 79 quests, such as The Story Thus Far... in Icecrown, were listed one step before the quest that unlocks them. Their step could not be finished until the next one was, so the guide kept returning to it. Such a quest now moves on to the step of its prerequisite, along with the quests that follow it.
- Ashenvale opens for the Alliance after Darkshore again, at level 18. It waited for the last parts of The Tower of Althalaxx, which only open at level 26, so Ashenvale stayed closed until then.
- Four quests wait for what the server requires before the guide offers them: Divination: Gorefiend's Armor and Gorefiend's Cloak in Shadowmoon Valley, and Hellscream's Vigil and Hellscream's Champion in the Borean Tundra.

- Four more objectives point to the right place. Banner of the Stonemaul goes to the banner itself, and The Fare of Lar'korwi goes to the carcass. The Swamp Talker points to the Swamp Talker, who has the Warchief's Orders. The Fate of the Ruby Dragonshrine no longer sends you to a spot next to Krasus before going to Krasus himself, because once the Ruby Brooch starts the quest you only need to hand it in.
- A Tale of Valor in Icecrown waits for Into The Frozen Heart Of Northrend, as the server requires, so the guide no longer offers it before the server lets you take it.

- 20 pickup and turn-in waypoints now point to where the quest giver stands. In Orgrimmar, Belgrom Rockmaul is in the Valley of Honor, not by the bank, which is 42 map units away. Neeru Fireblade is in the Cleft of Shadow, and Warcaller Gorlach was also in the wrong place. Korran for Parts of the Swarm is at the Crossroads in The Barrens, not in Thousand Needles. Gaeriyan (Gadgetzan) and Oran Snakewrithe (Undercity) were also a few steps off. Seer Udalo, who stands only inside the Arcatraz, now gets a waypoint at its entrance in Netherstorm instead of a spot next to Akama in Shadowmoon Valley.

- Nothing But The Truth now asks for what the server wants: 5 Shadow Panther Hearts, the Mire Lord's fungus and a Deepstrider Tumor from Desolace. The guide asked for Green Whelp Blood from the Dreaming Whelps, which the quest does not need, and gave no waypoint for the tumor. Two Deepstriders drop it, each walking a path in Desolace, and the arrow takes the nearer.
- Roll the Bones points to the Diemetradons south of Marshal's Refuge, the largest group of the dinosaurs that drop the bones. A note says that a few bones also lie on the ground around 32, 76. There are too few of them for a group.
- Northrend waypoints follow the live server again, for 30 quests in Icecrown and The Storm Peaks. For example, Reading the Bones and Crush Dem Vrykuls! now point to where the most Vrykul stand, and Relic of Ulduar has a waypoint for the first time. General Lightsbane, Illidan's illusion and the Horn of Elemental Fury are summoned by their quests, so the server has no spawn for them. They keep their waypoints, and no longer send you straight to the turn-in.

- 30 quest objectives across the game now point to where their mobs or objects actually are. Some pointed to the wrong end of the zone: The Stone Circle sent you to the south of the Barrens, while Marvon's Chest is in Ratchet. The Scrimshank Redemption pointed to the far west of Tanaris, 47 map units from the surveying gear. Others pointed to an empty spot, such as Wildmane Totem (Mulgore), Pelt Collection (Eversong Woods), Salvaging the Data (Bloodmyst Isle), Red Leather Bandanas (Westfall), the Basilisk Brains in the Blasted Lands and the Vrykul Banners at Jotunheim. Each now points to the nearest large group of the right mobs, counted from the server's spawns.

- The guide no longer leaves quests in your log behind in an earlier zone. At level 13 in Westfall, the arrow said to fly to Lakeshire for Redridge, while Loch Modan, which comes before Redridge in the guide, still had Filthy Paws, Stormpike's Delivery and In Defense of the King's Lands in the log. Away from the step you are on, the guide now goes back to an earlier step that has quests in your log. A step you skipped with the step arrows, with none of its quests in your log, stays skipped. In the zone you are in, that zone's step still comes first.

- The People's Militia (Defias Pillagers and Looters) now sends you to Moonbrook. The waypoint said Moonbrook but pointed to open grassland west of it, where only a few of them roam. Moonbrook has most of them.

- Westfall Stew no longer points to a "Westfall gathering area" in the middle of the zone. With only the Murloc Eyes left, the arrow stood there instead of at the murlocs on the coast. That spot is gone. When a quest's objectives have not been read yet, for example just after you take it, the arrow now goes to the nearest of its own objective spots.

- Westfall Stew now has a waypoint for each ingredient. The arrow pointed to one spot in the middle of Westfall for all four, so with only the Murloc Eyes left it still sent you there, far from any murloc. It now points to the nearest unfinished ingredient: the murlocs on the north coast, the Fleshrippers, the Harvest Golems or the Goretusks.

- Furlbrow's Deed is now a random drop. The guide sent you to Furlbrow's farmhouse to loot the deed, and the arrow said 0 yards with nothing there. The quest actually starts from the Westfall Deed, a 4% drop from the Defias in Westfall. Furlbrow's Deed is the item the quest gives you. Like other random drops, the arrow no longer sends you for it, and once you loot a Westfall Deed you get a button to use it. The Legend of Stalvan at the Old Footlocker and the Sealed Crate now say to open those, as they give the quest.

- The arrow no longer pulls you back to another zone to hand in a quest from a later step. After Elmore's Task in Stormwind, on the way to Redridge at level 11, it pointed 4900 yards back to Loch Modan to hand in Stormpike's Delivery. That quest belongs to a Loch Modan step and only counted because it is picked up in Stormwind. A quest from another step now only gets the arrow when where it sends you is in the zone you are in. Stormpike's Delivery is handed in when you are back in Loch Modan. The tracker follows the arrow: such a quest is listed after the quests of the step you are in, and is no longer shown in full at the top as the next thing to do. Neither is a quest that is too high for now.

- Quests with no fight in them are no longer held back by the quest level setting. Mountaineer Stormpike's Task is a level 15 quest that only asks you to speak to Mountaineer Stormpike, and the server opens it at level 9. With the default +5 lead it waited for level 10. About 1000 "speak to", "report to" and "find" quests now open at the server's level. Escorts and scripted events still follow the setting. Above the setting they are only taken in passing in the step you are in, and they do not choose the next zone. At +2, Encroaching Gnolls (level 16) took a level 11 dwarf to Redridge, where nothing else could be done yet.

- Shimmer Stout shows in the tracker and the guide again while it is in your log. It was marked as replaced by Rejold's New Brew, but on the server Rejold's New Brew is the breadcrumb that leads to it, so it vanished on the way to Loch Modan once Rejold's New Brew was done. A quest in your log is now never treated as replaced by another quest.

- One level short of the next zone, the guide no longer just waits. At level 9 with Dun Morogh done, both Westfall and Loch Modan open at level 10, so the guide showed only the "Stormwind / Ironforge" notes while Loch Modan had quests a level 9 could do. A step one level away now opens early when it has quests you can take now. If more than one does, the guide picks the one whose nearest quest giver is closest to you, so a dwarf in Dun Morogh gets Loch Modan. A step with quests in the zone you are in always comes first, so in Loch Modan at level 9 the guide no longer sends you 5900 yards to Westfall. The arrow points to those quests too. It used to lock a step's pickups while you were below the step's level.

- The guide no longer waits for a quest you have missed. Guarded Thunderbrew Barrel is only offered while Bitter Rivals is in your log. Once Bitter Rivals was handed in, the barrel could not be taken any more, yet the Kharanos step waited for it. Quests like that are no longer waited for once their parent quest is handed in.

- The guide no longer stays on a step in your zone when nothing in it can be done right now. In Dun Morogh at level 10, the Kharanos step still had a quest you could not take yet, so the arrow had nothing to show and the guide never went on to Loch Modan. Such a step now holds the guide only while no later open step has a quest to do. When the arrow has nothing, `/aq arrow` also lists the quests the step still waits for and why: the level, an earlier quest, a quest that must be in your log, or the zone it is shown in. On a step with nothing left, it lists the next steps and whether they are open and have something to do.

- The guide no longer gets stuck on a step that only has notes. Skipping Tundra MacGrann's Stolen Stash finished the Kharanos step and left the guide on "Stormwind / Ironforge", which only says to train your level 10 abilities. With no quests to finish, it stayed there from level 10 to 12 while Loch Modan was open. A notes step now only holds the guide while no later open step has a quest to do.

- A hearthstone note naming two inns no longer sends you to the wrong one. On a step with only notes ("Stormwind or Ironforge"), a dwarf is now sent to Ironforge, the capital of your race. In Ironforge, a dwarf was told to bind at Innkeeper Farley in Goldshire for "Goldshire or Kharanos" while already bound in Kharanos. Now there is no reminder once you are bound at either inn. Otherwise the guide picks the inn in your zone, or else the one where the step's quests for you are.

- Frostmane Hold's exploration point is only 8 yards wide, deep in the cave, but TomTom calls the waypoint reached at 15 yards. The waypoint now says "deep in the cave", and the quest tells you to keep going after the arrow says you have arrived.

- The gear advisor no longer suggests tools as weapon upgrades. The Skinning Knife was offered as an upgrade, but like the Mining Pick, the Blacksmith Hammer and fishing poles it is a tool you cannot fight with.

- The hearthstone reminder now goes away when you bind at an inn whose bind location is the inn's own name. Bound at Kharanos ("Thunderbrew Distillery is now your home."), the tracker still said "Set your hearthstone: Innkeeper Belm (Kharanos)". The inns at Kharanos, Thelsamar, Menethil Harbor and Brill are known by their inn names. Any other inn is learned when you bind at its innkeeper.

- The arrow moves on to the next objective as soon as you loot an item. After looting Felix's Bucket of Bolts for A Refugee's Quandary, the arrow stayed at the bucket until you moved or reloaded. A bag update only redrew the tracker and left the arrow where it was, and the quest log update could reuse what had been read before the objective changed. Both now read the quest log again and pick the next waypoint. A waypoint you click in the tracker for one objective now also moves on once that objective is done.

- The guide no longer sends you out of a starting area while you still have its quests in the log. In Coldridge Valley, Senir's Observations sent you to Mountaineer Thalos with Bring Back the Mug and A Refugee's Quandary not handed in. Now these breadcrumbs wait until the area's quests in your log are done: Senir's Observations, Report to Goldshire, Vital Intelligence, Aiding the Outrunners, Crown of the Earth, The Missing Scout and Rites of the Earthmother. Quests you take at the edge of a starting area also wait for that area: Supplies to Tannok (Coldridge tunnel, to Kharanos), Travel to Azure Watch (Ammen Vale) and Completing the Delivery (Sunstrider Isle, to Falconwing Square).

- The Boar Hunter in Coldridge Valley now points to the Small Crag Boars around Talin Keeneye, where the quest is given and where the first Coldridge Valley Mail Delivery is handed in. Before, it sent you back east to Sten Stoutarm.

- More Dun Morogh and Loch Modan objectives now point to where most of the mobs are. A Favor for Evershine sends you to the Ice Claw Bears, Elder Crag Boars and Snow Leopards around Rejold Barleybrew, not to spots across the zone. Stocking Jetsteam's boar meat is now by Pilot Bellowfiz, and Crocolisk Hunting points to the large group of crocolisks in the middle of the lake. Newly generated guides now pick the dense group of mobs nearest the quest giver.

- Quest levels follow the latest server update: 22 quests the server now opens one or two levels later, such as Wind Rider (Thousand Needles), Other Fish to Fry (Desolace) and The Hunter's Way (Mulgore), wait for that level.

- The guide no longer keeps you in a zone where only red quests are left. At level 32 in Arathi, with Stones of Binding, Wand over Fist and the Wanted posters still too hard, it stayed on Refuge Pointe. Now it moves on to Stranglethorn Vale and brings you back to those quests when you return at their level.

- The guide no longer sends you to quest givers who are hostile to your faction. The server opens these quests to every race, but you can only take them from a friendly NPC. Alliance no longer gets Valik (Henchman Valik in Alterac Mountains) or Nathanos Blightcaller's quests in Eastern Plaguelands, and Horde no longer gets Mercy for the Cursed (Swamp of Sorrows) or A Gesture of Goodwill (The Hinterlands), whose Draenei givers only talk to the Alliance. A new check finds such cases.

- Other Fish to Fry (Desolace) and Wanted: Maggot Eye (Tirisfal Glades) now open at the server's level, 30 and 6.

- `/aq quest` now says when a quest is locked by your level: "Unlocks at level 31 (you are 30): a level 36 quest opens 5 levels early".

- Setting a waypoint by clicking a quest is more reliable. If TomTom refuses a waypoint, the addon clears the previous one and tries again. If that also fails, the message now says why. Clicking the same quest twice no longer removes the waypoint it just set.

- Quests that start from a rare random drop no longer send the arrow out to farm the item. This covers Crystal in the Mountains (Pendant of Myzrael, 5% from hundreds of Arathi creatures), An Old History Book, Find OOX-09/HL!, A Letter Undelivered, The Lady's Necklace, Grime-Encrusted Ring, the Envelope, Missive and Document from the Front, and a few more: any starter that drops less than 15% of the time. Until you loot the item, such a quest has no tracker row and does not hold up its step, and neither do the quests that follow it. Once the item is in your bags, the quest shows up with a button to use it.

- Opening the spellbook's Progression tab no longer leaves the selected spell tab highlighted as well. The "Show all spell ranks" checkbox and the page buttons are hidden while the panel shows. Only the Progression tab is highlighted while its panel shows. Closing the panel highlights your spell tab again, and clicking another spell tab highlights just that one.

- Rebuilt all generated data for Grimfeather's newer mod-individual-progression. The only quest that changed in the guide is Chaos and Destruction, which now asks only for Lieutenant General Nokhor, not the two Anubisath Warbringers. `sql/2026-10-16_fix_ipp_av_creature_formations.sql` clears the old Alterac Valley patrol formations that stopped the module's `av.sql` from applying when upgrading from the original version.

- NPCs at the edge of a zone map were placed on the neighbouring zone's map, so the arrow and the zone matching pointed the wrong way. The tools now use the zone the game reports for the NPC, and a new check catches the rest. Fixed:
  - Kargath in Badlands, including Jarkal Mossmeld's Uldaman quests.
  - The Crossroads, Far Watch Post and Camp Taurajo in the Barrens; the guide had them on the Durotar and Mulgore maps.
  - Falconwing Square in Eversong Woods; it was on the Silvermoon City map.
  - Myriam Moonsinger at Razorfen Downs.
  - "Stinky" Ignatz in Dustwallow Marsh.
- Innkeepers are now checked against the server's innkeeper flag. 14 more inns are known for hearthstone reminders, among them the Crossroads, Camp Taurajo, Ratchet, Astranaar, Gadgetzan, Feathermoon and Revantusk Village.

- The guide now follows the live server, which runs mod-individual-progression, instead of AzerothCore's own data. Quest levels and kill targets are rebuilt from it, and quests and NPCs that differ are fixed:
  - Neeru Fireblade's position in Orgrimmar.
  - Min levels of 12 quests, among them The Hunter's Way, Conscript of the Horde, WANTED: Murkdeep! and Message in a Bottle.
  - The dungeon guides now name the givers the server uses. For example, Into the Scarlet Monastery and An Unholy Alliance are given by Varimathras.
- Battle of Hillsbrad (14351) and the Undead rogue quest The Deathstalkers (14420) from patch 3.3 can't be taken on the server. They are replaced by the vanilla quests the server does offer: Battle of Hillsbrad (550, report to Varimathras) and the four-part Deathstalkers chain (1886, 1898, 1899, 1978).

- The arrow no longer sends you to a red quest you already have in your log. At level 30 it pointed to Crushridge Warmongers (level 40) instead of the mountain lions for Costly Menace. Such a quest stays in the tracker, greyed out and listed last, with "Too high for now: come back at level 36". The arrow picks it up again once you reach that level.

- Costly Menace no longer drops out of the tracker when you reach the mountain lions. The lions are across the border in Alterac Mountains, but their waypoints were on the Hillsbrad map, so the arrow turned to Crushridge Warmongers and the quest sank to the bottom of the tracker. The waypoints are now on the Alterac map, with a note on where more Hulking Mountain Lions roam.
- The tracker no longer jumbles its rows during a fight. A row with a kill or item button cannot be moved in combat, so sorting by distance as you reached the mobs could put another quest's text on that row. In combat the rows now keep their order and only update their progress, and the tracker sorts again when the fight ends.

- The guide no longer sends you to red quests. A level 30 character was offered Baron's Demise (level 40) and Crushridge Bounty (level 36) in Southshore, because the server lets you take them from level 30. Guide quests now wait until they are at most 5 levels above you, so Crushridge Bounty comes at 31 and Baron's Demise at 35. Five Duskwood quests of level 30-32 (The Night Watch 3, The Legend of Stalvan 13, Look to the Stars 4, Ogre Thieves and Note to the Mayor) moved from the early Duskwood steps to the later Duskwood steps so they are still offered.
- Soothing Turtle Bisque in Southshore now also guides you to Micha Yance to buy the Soothing Spices once you have the 10 Turtle Meat. The server asks for both, although the core's base data lists only the meat.
- The tracker's kill button no longer targets a mob you are already done with. For Down the Coast it fell back to "/target Torn" and picked a finished Torn Fin Tidehunter instead of the Torn Fin Oracle. The first-word fallback is now only used when no other kill objective shares that word, and plural names try their singular first.
- The guide no longer waits on a step you are not high enough level for, such as Arathi at level 29, while an earlier step still has quests you can do now, such as Southshore. That could happen when an update added steps and moved your saved place forward. A finished step from another zone ("All quests in this step are done") is also no longer kept while you stand in a zone the guide routes; it is only kept while you pass through a zone without a route, such as a sea crossing.
- A new Death Knight now starts with the Eastern Kingdoms guide and its Plaguelands steps, whatever its race. Night Elf, Draenei, Orc, Troll and Tauren Death Knights used to get the Kalimdor guide, which ends around level 40.
- Removed the Loch Modan Watch test step (Tunnel Rat Sweep, Trogg Breakers and The Road to Redridge). Those quests do not exist on the server.
- Passing through a zone no longer pulls the arrow to grey quests you have not taken, such as Captain Sanders' Hidden Treasure in Westfall at level 29. Quests on your current step and quests already in your log still get their waypoints.
- Auto-accept now takes the next quest in a chain when the quest giver offers it right after a hand-in, for example Lightforge Iron after The Doomed Fleet. The guide saw the follow-up as locked for that moment because the quest log had not caught up yet. This affects every chain where the server offers the next quest directly.
- Duskwood no longer vanishes from the guide at level 25 with its level 26-30 quests still open. The early Duskwood steps still hand off to Wetlands at 25, and after Wetlands the guide now returns to Darkshire for the worgen chain, the Ladimore chain (The Weathered Grave) and the Ello chain. Before, the worgen step and the Sven's journal step in Wetlands could never be chosen at all.
- The Weathered Grave now shows from level 25 as on the server, and once taken the arrow leads to Sirra Von'Indi in Darkshire instead of back to the grave. Seven other Duskwood and Wetlands quests (Eight-Legged Menaces, The Night Watch, the Worgen in the Woods chain and Daily Delivery) also unlock at their server level now.
- About 50 class quests (the "Speak with..." and trainer summons) and six zone quests (Sven's Revenge, The Legend of Stalvan, Lifting the Curse, Bookie Herod, Galaen's Journal and Fetch!) now have a turn-in waypoint, so the arrow knows where to go once they are complete.
- Fixed objective waypoints that pointed away from their target: Zzarc' Vul for Look To The Stars now points into the back of the Vul'Gol Ogre Mound (and the quest unlocks at level 20 as on the server), and Old Murk-Eye, Ol' Sooty, Ilkrud Magthrull, Ursangous and the Washed Ashore sea creature use their server spawns.
- Leveling routes no longer send you to dungeon quests: Red Silk Bandanas and The Defias Brotherhood (Deadmines) left Westfall and The Fury Runs Deep (Stockade) left Wetlands, and Icecrown's Tempering The Blade (Frozen Halls) is now optional with a group notice.
- Search Stillpine Hold in Azuremyst Isle now unlocks after either Stillpine Hold or Beasts of the Apocalypse!, as on the server, instead of waiting for both.
- Green upgrade arrows now appear on bag items (default bags and Bagnon) and quest rewards that are gear upgrades. The arrow used a texture that only exists from Cataclysm on, so it was invisible in 3.3.5; AzerothQuest now ships its own arrow. This works with the advisor panel closed, but needs a full client restart after updating.
- The gear upgrade advisor now knows which weapon types each class can use. It read the types from the auction house list, whose order differs from the real weapon types, so for example mages and priests never got wand or dagger upgrades, while fist weapons were suggested.
- The gear upgrade advisor only suggests weapons, armor and shields your character has the proficiency for, so Equip no longer fails with "You do not have the required proficiency for that item". Untrained weapon skills (such as polearms before a weapon master) and other classes' relics are skipped, and `/aqgear` lists the proficiencies it found.
- A breadcrumb or lead-in quest is no longer shown as a pickup once its follow-up is in your quest log or done, for example Journey to Stonetalon Peak after Reclaiming the Charred Vale. This applies to 22 quests in Ashenvale, Duskwood, Wetlands, Loch Modan, Stranglethorn Vale and the starting zones.
- After an update that adds files, AzerothQuest now asks in chat for a full World of Warcraft restart instead of failing with Lua errors after /reload.
- Raene's Cleansing now sends you to the Saltspittle murlocs on the Zoram Strand for the Glowing Gem instead of Thistlefur Village.
- Northrend waypoints now use the correct continent, so distances, auto-waypoints and TomTom work in Icecrown and the Storm Peaks.
- Darnassus and Exodar class-quest waypoints now resolve on Kalimdor, and Stonetalon's Stormwind waypoints use the Stormwind City zone.
- Quest pickups now follow the server's quest chains: 88 quests wait for their real prerequisite, and quests the server does not gate are no longer hidden.
- Breadcrumb quests are optional and no longer block a step when the main quest was taken directly.
- The guide no longer stalls on a step whose remaining quests wait on a later step's quest chain.
- Death Knights are no longer locked out of the Argent Vanguard quests in Icecrown.
- The Warsong update quests now appear while The Warsong Reports is active, at the Warsong scouts in Ashenvale.
- Stonetalon Mountains now routes to the real quest givers, kill areas and item sources for both factions.
- Corrected pickup and turn-in waypoints in Stormwind, Duskwood, Bloodmyst, Teldrassil, the Storm Peaks, and for Draenei shaman and Hunter's Path class quests.
- Removed quests that cannot be started on the server, such as the old priest racial quests and Fiora Longears, so they no longer block their steps.
- Supplies to Auberdine now appears as its own required level 19-24 guide step.
- Ruuzel now routes to Talen at Questie's verified turn-in location once all quest objectives are complete.
- Corrected the Stonetalon Mountains route to use the zone's actual quest chains and the stable Horde race key in the 3.3.5a guide.
- The quest tracker header now shows the player's current zone instead of a previous guide step's zone.
- The guide tracker now selects the current zone's step instead of showing a stale step from another zone.
- The taxi map now saves all current and reachable flight paths, with proximity tracking as a fallback.
- Corrected The Tower of Althalaxx (4) waypoint to the Dark Strand cultists that drop the Glowing Soul Gem.
- Corrected The Tower of Althalaxx (5) waypoint to Ilkrud Magthrull at Fire Scar Shrine.
- Corrected The Ancient Statuette objective waypoint to the game's statuette spawn in Ashenvale.
- Corrected The Tower of Althalaxx soul objective waypoints to the Circle of Imprisonment locations.
- The optional Powers Below quest no longer sends a waypoint to its item-farming camp before the book is found; accepted quests route to Gerrig.
- One Shot. One Kill. remains tracked without routing to Sentinel Aynasha's inaccessible mountain spawn; its Onaeya turn-in stays navigable.
- Beached Sea Turtle (4725) no longer points to its unverified pickup spawn; accepted quests still route to Gwennyth.
- Beached Sea Turtle (4727) no longer points to an object without an AzerothCore world spawn; accepted quests still route to Gwennyth.
- Added a tracker Use button for the Horn of Awakening during The Sleeper Has Awakened.
- A Lost Master now points to the Moonstalker Sire and Matriarch areas that drop its pelts.
- The Blackwood Corrupted now shows a Use button for the Filled Cleansing Bowl when it is in the player's bags.
- The Blackwood Corrupted now routes to each sample cache and the northern bonfire.
- As Water Cascades now points to the Auberdine Moonwell while active.
- Guide steps now advance after the required route is complete, even when optional side quests remain in the same zone.
- Guide quests now stay treated as required in the tracker and completion logic, so optional markers no longer downgrade or hide them.
- The guide now keeps the current selected step visible instead of dropping to a blank "No guide step available" state when no step is currently eligible.
- The tracker no longer disappears after reload when the quest-completion refresh finds a locally locked next step.
- Washed Ashore now routes to the fixed Auberdine shore-search waypoint instead of falling back to Gwennyth while active.
- Fruit of the Sea now points to verified Reef Crawler spawn areas in Darkshore.
- Pickup-first and chain-priority flags no longer override a closer actionable quest.
- Manually selected tracker waypoints now stay active until reached instead of being replaced by automatic routing.
- Manually selected quest waypoints now release when their quest is completed.
- Corrected Vindicator Corin's quest waypoints to Vindicator's Rest in Bloodmyst Isle.
- Fiora Longears now points to Red Jack Flint in Ratchet for pickup and Fiora in Auberdine for the objective.
- For Love Eternal now points to Anaya Dawnrunner's verified Ameth'Aran patrol area.
- Therylune's active waypoint now follows her verified escape path, and Kerlonian's leads to Liladris.
- Gerrig, Shindrell, and Nessa waypoints now use their verified WotLK coordinates.
- The Buzzbox chain now retains waypoint and turn-in priority through Buzzbox 525.
- The Absent Minded Prospector chain now retains waypoint and turn-in priority through its final quest.
- The Onu quest chain now retains waypoint and turn-in priority through Mathystra Relics, whose objective points to the verified relic spawn area.
- The Plagued Lands quest chain now keeps waypoint priority from its first quest through Tharnariun's Hope.
- A Lost Master and its Escape Through Force/Stealth branches now retain waypoint priority through the full chain.
- Escape Through Force and Escape Through Stealth now wait for the player to choose instead of being auto-accepted as the first matching quest.
- Beached Turtle and Sea Creature quests now stay locked until Washed Ashore (2) is complete.
- Buzzbox 827 now remains visible in the Darkshore tracker beyond its nearby pickup radius.
- The Bloodcurse quest chain now prioritizes objectives and turn-ins through Ending the Bloodcurse.
- The alternative Bloodcurse Legacy quest now stays locked until Urgent Delivery is complete.
- The Bloodcurse Legacy quest variants now wait for the player to choose instead of being auto-accepted.
- Completing either Bloodcurse Legacy variant now hides the other pickup.
- The Bloodcurse Legacy pickup now points to the Blood Watch mailbox instead of Admiral Odesyus.
- The Way to Auberdine now navigates to Valaar's Berth while the quest is active.
- The Bloodcurse Legacy now routes to Captain Edward Hanes from Blood Watch ahead of closer prioritized objectives.
- Oh, the Tangled Webs They Weave now routes back to Vindicator Corin as soon as it is ready to turn in.
- They're Alive! Maybe... now routes back to Researcher Cornelius as soon as it is ready to turn in.
- Bloodmyst now routes to Vindicator Aesom's actual location and follows the Keira3 server quest series.
- Turn-ins are deferred until active objectives in the current guide step are complete.
- Guide initialization now tolerates reentrant addon loading before guide modules register.
- Prophet Velen quest waypoints now resolve to The Exodar instead of Bloodmyst Isle.
- Gear upgrade suggestions now exclude weapon types the character's class cannot equip.
- The gear upgrade advisor now uses the same reliable AceGUI window system as the quest guide.
- More Irradiated Crystal Shards now leaves the tracker after its first completion.
- Fire Taboo now points to the Mosshide Trappers that drop Crude Flints.
- Active kill quest buttons now fall back to a mob-name prefix and use the guarded skull-marker callback.
- Nek'rosh's Gambit now sets a waypoint to the Dragonmaw Catapult when ready to turn in.
- Starter-zone handoffs now auto-advance to the next actionable route instead of remaining on an empty step.
- Elekks Are Serious Business now routes from Torallius in the Exodar to Vorkhan on Bloodmyst Isle.
- Automatic waypoints now return if TomTom clears the destination while the player is moving through a zone.
- Murlocs... Why Here? Why Now? now points to the nearby Siltfin and Stillpine Grain camp.
- Added the missing Stillpine and Kurken quest chains to the Azuremyst guide.
- Added Warn Your People to the Azuremyst route, with its Azure Watch turn-in.
- Azuremyst automatically follows the next available quest in the Stillpine totem chain before unrelated quests.
- Tree's Company now points to the Naga flag meeting on Azuremyst Isle.
- Word from Azure Watch now displays the Azure Watch hearthstone reminder after completion.
- Red Snapper - Very Tasty! now points to the Red Snapper schools in eastern Azuremyst Isle.
- Draenei characters can now follow the Northshire quest route.
- New characters now start on the guide continent that matches their race.
- Blisters on The Land now requires Fire Taboo first.
- The Fury Runs Deep now correctly points to The Stockade.
- The options panel now opens inside Blizzard's Interface settings instead of appearing over the game world.
- Auto-waypoints now apply quest-status priority only within a fixed distance of the nearest destination.
- The Night Watch (3) (58) is now gated until level 30.
- The Weathered Grave is now gated until level 30.
- I Shoot Magic Into the Darkness now stays out of the tracker until its prerequisite chain is complete.
- Translations... now points to Interrogator Elysia's verified Blood Watch location.
- The Shadowy Figure chain is now tracked through Morbent Fel (55), including its Stormwind and Wetlands legs.
- The Duskwood tracker now includes the Dusky Crab Cakes, Return to Jitters, and Sven's Camp quests.
- Gather Rot Blossoms now points to the nearby Duskwood spawn at 80.8, 58.5.
- Faction-exclusive zone steps are now restricted to their intended races, and mixed-faction notes no longer send
  players to the other faction's hub or inn.
- Horde characters now get a faction-appropriate guide message in Westfall instead of Alliance quest steps.
- Empty race-incompatible guide steps no longer appear as completed in the tracker.
- Race-specific steps, tracker quests, and navigation now stay within the player's race.
- Kalimdor is now registered in the guide list when the addon loads.
- Seasoned Wolf Kabobs now points to Felicia Gump in Stormwind while its seasoning objective is incomplete.
- The Totem of Infliction now routes its Ghoul Fangs objective to the ghouls near Raven Hill.
- The Look to the Stars guide step now remains available through level 30.
- The final Look to the Stars objective is now held until level 30 to avoid sending lower-level characters to Zzarc'Vul.
- Auto-accept now recognizes numbered guide quest titles such as “Look to the Stars”.
- Auto-accept continues to the next matching guide quest after accepting one from the same questgiver.
- The opening Duskwood step remains available through level 30, so the route starts in Darkshire instead of skipping to the western zone.
- The Redridge-to-Duskwood transition now advances after its Redridge quests are completed or skipped.
- Gossip auto-accept now checks each quest title in the 3.3.5 API response correctly.
- Auto-waypoints now reevaluate the nearest destination as the player moves instead of sticking to the initial tracker quest.
- Automatic waypoints now refresh when the guide step or zone changes, removing the previous destination.
- Fixed an error that could prevent quest-starter buttons from appearing in the tracker.
- Bloodmyst quest tasks now respect their verified minimum levels.
- Bloodmyst route steps are now correctly restricted to Draenei characters.
- Signs of the Legion now points to Tzerak's confirmed spawn at 36.51, 71.61 for its item-start quest.
- Redridge-quests som Redridge Goulash (92), Solomon's Law (91) og Blackrock Menace (20) kan nu vises samtidig i Redridge Mountains.
- Låste quests skjules nu fra trackeren, så listen kun viser quests, der kan arbejdes på nu.
- Worgen in the Woods-kæden i Duskwood flyttes nu til et senere step med korrekt minimumsniveau, da Nightbane-worgen'ene er niveau 27-29.
- The Azuremyst guide now hides Vindicator Aldar (10304) once Inoculation (9303) is active or complete.