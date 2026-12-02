<p align="center"><img src="icon.png" width="160" alt="AzerothQuest"></p>

<h1 align="center">AzerothQuest</h1>

<p align="center">A quest guide addon for World of Warcraft 3.3.5a and AzerothCore.<br>
<img alt="WoW 3.3.5a" src="https://img.shields.io/badge/WoW-3.3.5a-blue"> <img alt="AzerothCore" src="https://img.shields.io/badge/AzerothCore-compatible-brightgreen"> <img alt="Status" src="https://img.shields.io/badge/status-in%20development-orange"> <img alt="License" src="https://img.shields.io/badge/license-MIT-lightgrey"></p>

> [!WARNING]
> **AzerothQuest is under active development.** Guides, waypoints and settings change often, and things can
> break between versions. Bug reports are welcome: `/aq report` in game gives a report to paste into an issue.

A lightweight, standalone quest guide for World of Warcraft 3.3.5a (Wrath of the Lich King), made for
[AzerothCore](https://www.azerothcore.org/) servers, including servers with
[mod-individual-progression](https://github.com/Grimfeather/mod-individual-progression) and playerbots.

## Features

- Leveling guides for both factions: Eastern Kingdoms 1-60, Kalimdor 1-60, Outland 58-70 and Northrend 68-80,
  plus dungeon guides and a progression guide for mod-individual-progression's stages.
- A tracker and an arrow to the next quest giver, objective or hand-in, built from the server's own quest,
  spawn and loot data. Flight paths, boats and recorded paths are used on the way.
- Quests held back until your level suits them, quests the server hides for your progression stage left out,
  and a report (`/aq report`) that explains what the guide is waiting for.
- Gear upgrade suggestions, leveling talent builds and party quest sharing.

## Install

Pick one:

- **[AddOn Update Tool 3.3.5a](https://github.com/Tntdruid/AddOn-Update-Tool-335a)**: *+ Add from URL* with
  `https://github.com/Tntdruid/AzerothQuest`. It installs the folder under the right name and keeps it updated.
- **Release zip**: download `AzerothQuest-x.y.z.zip` from [Releases](https://github.com/Tntdruid/AzerothQuest/releases/latest)
  and unpack it into `World of Warcraft\Interface\AddOns`. It holds the `AzerothQuest` folder, ready to use.
- **From the repository**: *Code → Download ZIP*, unpack it, rename the folder from `AzerothQuest-main` to
  `AzerothQuest` and put it in `World of Warcraft\Interface\AddOns`.

Restart the game afterwards (not only `/reload`). `/aq` shows the commands.

### Questie

AzerothQuest works with **[QuestieAzeroth](https://github.com/Tntdruid/QuestieAzeroth)**, a Questie-335 fork for
AzerothCore with mod-individual-progression: its quest data follows the progression stages and knows the
quests of mod-azerothquest-pack. Add `https://github.com/Tntdruid/QuestieAzeroth` to the AddOn Update Tool (or
find it under *Browse*), or download its latest release and put it in `Interface\AddOns` as a folder named
`QuestieAzeroth`. Only one Questie can run at a time. AzerothQuest also runs on its own.

### Optional

- [TomTom](https://github.com/Ketho/TomTom) alongside, and Astrolabe (bundled) for distances.
- Server modules by the same author:
  [mod-azerothquest-pack](https://github.com/Tntdruid/mod-azerothquest-pack) (extra quests for level gaps, which
  the guide knows) and [mod-coordinates](https://github.com/Tntdruid/mod-coordinates) (an arrow inside dungeons
  and raids).

## Development

The guide data is generated from an AzerothCore database export and the 3.3.5 DBC files with the scripts in
`tools/`. The Lua regression tests run with `powershell -ExecutionPolicy Bypass -File tools/run_tests.ps1`.
Changes are listed in [changelog.md](changelog.md).

## License

AzerothQuest is released under the [MIT License](LICENSE). The bundled libraries keep their own licenses: Ace3
(`Libs/Ace3-LICENSE.txt`) and Astrolabe (LGPL, `Libs/!Astrolabe/lgpl.txt`).
