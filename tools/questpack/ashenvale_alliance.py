# Quest pack: Ashenvale for the Alliance, levels 21-27. A level 23 night elf had nothing left in Ashenvale and
# Stonetalon: the quests there wait for 24 and up, and Thousand Needles starts at 25. Five quests from Astranaar's own
# givers (Sentinel Thenysil, Shindrell Swiftfire, Pelturas Whitemoon, Raene Wolfrunner, Faldreas Goeth'Shael), on
# mobs no Alliance quest kills or loots for itself: Thistlefur furbolgs, Ghostpaw Howlers, Laughing Sisters,
# Shadethicket Wood Shapers and Wildthorn Venomspitters.
# Build: python -I tools/questpack/build_quest_pack.py tools/questpack/ashenvale_alliance.py sql/2026-12-02_quest_pack_ashenvale_alliance.sql
import os
import runpy

quest = runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "kalimdor.py"))["quest"]

TITLE = "Ashenvale for the Alliance, levels 21-27."
HEADER = [
    "",
    "5 quests for the Alliance from Astranaar, for the gap at levels 22-24: the Thistlefur furbolgs, Ghostpaw",
    "Howlers, Laughing Sisters, Shadethicket Wood Shapers and Wildthorn Venomspitters.",
]

ALLIANCE = 1101
ASHENVALE = 331

ITEMS = [
    (900033, "Ghostpaw Claw", 6669, "Pale, and cold to the touch.",
     [(3824, 55, "Ghostpaw Howler")]),
    (900034, "Venomspitter Gland", 6693, "Handle with gloves. Thick gloves.",
     [(3820, 50, "Wildthorn Venomspitter")]),
]

QUESTS = [
    quest(900106, 4079, "Sentinel Thenysil", "Thistlefur Shamans", ASHENVALE, 21, 27,
          log="Kill 8 Thistlefur Shamans and 6 Thistlefur Avengers at Thistlefur Village in northern Ashenvale, then return to Sentinel Thenysil in Astranaar.",
          text="The Thistlefur furbolgs grow bolder by the day, $N. Their shamans stir the tribe to madness, and their avengers carry it into our forest.$B$BThistlefur Village lies to the north-west, past the river. Silence eight of the shamans and six of the avengers, and the tribe will think twice before it raids our roads again.",
          ret="Return to Sentinel Thenysil in Astranaar.",
          ask="Have you been to Thistlefur Village?", done="The forest is quieter already. Elune watches over you, $N.",
          races=ALLIANCE, kill=[(3924, 8), (3925, 6)]),
    quest(900107, 3845, "Shindrell Swiftfire", "Howlers in the Night", ASHENVALE, 21, 27,
          log="Bring 8 Ghostpaw Claws from the Ghostpaw Howlers of south-eastern Ashenvale to Shindrell Swiftfire in Astranaar.",
          text="Hear that howling at night, $C? The Ghostpaw packs in the south-east have grown, and their howlers lead them closer to our roads every week.$B$BA hunter learns from the claws of what she hunts. Bring me eight claws from the howlers, and our patrols will sleep easier.",
          ret="Return to Shindrell Swiftfire in Astranaar.",
          ask="Do you have the claws?", done="Fine claws, and fewer howlers. Good hunting, $N.",
          races=ALLIANCE, item=(900033, 8)),
    quest(900108, 3894, "Pelturas Whitemoon", "The Laughing Sisters", ASHENVALE, 22, 27,
          log="Kill 10 Laughing Sisters in eastern Ashenvale, then return to Pelturas Whitemoon in Astranaar.",
          text="Once they were the forest's own daughters, $N. Now the Laughing Sisters lure travellers off the paths in eastern Ashenvale, and those travellers are not seen again.$B$BIt grieves me to ask it. Put ten of them to rest.",
          ret="Return to Pelturas Whitemoon in Astranaar.",
          ask="Is it done?", done="May they find the peace they lost. Thank you, $N.",
          races=ALLIANCE, kill=[(4054, 10)]),
    quest(900109, 3691, "Raene Wolfrunner", "Shapers of Shadethicket", ASHENVALE, 22, 27,
          log="Kill 6 Shadethicket Wood Shapers in southern Ashenvale, then return to Raene Wolfrunner in Astranaar.",
          text="The elementals of Shadethicket twist the living wood into shapes it was never meant to take, $N. The wood shapers are the worst of them.$B$BThey gather south of Astranaar, near the road to Stonetalon. Six of them, and the trees there can grow straight again.",
          ret="Return to Raene Wolfrunner in Astranaar.",
          ask="Are the wood shapers gone?", done="I can almost hear the trees sigh with relief. Well done.",
          races=ALLIANCE, kill=[(3781, 6)]),
    quest(900110, 3996, "Faldreas Goeth'Shael", "Venomspitter Glands", ASHENVALE, 22, 28,
          log="Bring 6 Venomspitter Glands from the Wildthorn Venomspitters of eastern Ashenvale to Faldreas Goeth'Shael in Astranaar.",
          text="The venomspitters' poison eats through leather and bark alike, $N, and I mean to learn its secret before it eats through our sentinels.$B$BThe Wildthorn Venomspitters nest in eastern Ashenvale. Bring me six of their glands, carefully.",
          ret="Return to Faldreas Goeth'Shael in Astranaar.",
          ask="Have you the glands?", done="Careful now... yes, these will do nicely. My thanks.",
          races=ALLIANCE, item=(900034, 6)),
]
