# Third-party notices

Grenth's Gauntlet and its OpenGW engine are MIT licensed (see LICENSE), except the data set under "OpenGW wiki-derived tables" below, which is GFDL. This file lists everything in the repo that comes from outside, and what is only used or consulted.

## Godot Engine (used, not vendored)

The engine binary and export templates are used to run and build the game. No engine source or binary is in this repo. Godot is MIT licensed:

> Copyright (c) 2014-present Godot Engine contributors.
> Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

Built games bundle the engine's own further third-party notices; see Godot's COPYRIGHT.txt and LICENSE.txt.

## Addons, shaders, snippets

None from outside. `opengw/godot/addons/` holds `modkit` (our own). No foreign copyright, licence or SPDX header was found in any other file.

How this was checked: listed all tracked files for addons, font, shader, image, audio and model extensions and for LICENSE/NOTICE/COPYING/README names; searched all tracked text for `SPDX`, `Copyright`, `(c) <year>`, `Licensed under`, and the names of common licences (MIT, Apache, GPL, BSD, Creative Commons, CC0, OFL). Every hit is one of the items above or a docs sentence about licensing.

## GWToolbox / GWCA (reference only)

Used as read-only reference (field names, units, layout). GWToolbox++ (<https://github.com/gwdevhub/GWToolboxpp>) and GWCA (<https://github.com/GregLando113/GWCA>) are both MIT licensed. No code copied; they are mentioned in docs only.


`opengw/godot/opengw-core/portal_connections.json` copies the portal rows of GWToolbox's `GWToolboxdll/Windows/Pathfinding/portal_connections.json` (MIT, Copyright (c) 2024 Guild Wars Dev Hub; tag 8.34_Release-5-g1ce867e5) whose two maps are ours (145-148, 160-165): map ids and game-unit points only, no code. The portal points of placements.json read from it.

`opengw/tools/valueids/valueids.json` (a log reader's table, no game code) takes the value ids of the server messages 0x9F-0xA3 and their meanings from GWCA's `Packets/StoC.h` `GenericValueID` (MIT; GWToolboxpp 8.34_Release, GWCA ef67cdc8c). The same list is in Py4GW_Reforged_Native (apoguita, <https://github.com/apoguita/Py4GW_Reforged_Native>, Apache-2.0, commit e2f5664, `include/GW/common/stoc.h:39-71`). Ids and names only; the decoder is ours.

The roster rows in the bridge's look row (constants.json, `"src": "GWToolbox TransmoModule default ..."`) take their model file ids and flags from GWToolbox's TransmoModule default list (MIT, Copyright (c) 2024 Guild Wars Dev Hub). Ids only, no code; the four-message transmo shape it emulates is what our server sends.

## OpenTyria (forked, in the bridge's relay)

The bridge's relay is a fork of OpenTyria, <https://github.com/ldufr/OpenTyria>, a server for the Guild Wars client. It is dedicated to the public domain under the Unlicense, so no notice is required; we credit it anyway. The fork is not in this repo.

Upstream commit of the fork: 53acb8e984784d0e219e4e4ade6a4925562e3fe6.

The fork takes two things from GWPS (apoguita, <https://github.com/apoguita/GWPS>, Unlicense, commit eb1381d): its fix of the chat line split (`code/OpenTyria/GmChat.c:51, 73`: each fragment built from its own slice, a NULL build stops), and, as test rows (fork `tests.c` `test_import_counts`), its live-client pathing census of our eleven maps (145-148, 160-166) (planes and trapezoids, `docs/test-log.md:635-660`) and one standing point per map (`code/OpenTyria/GmMapsConfig.c`).

## Rurik (consulted, not vendored)

Facts read from Rurik, under the MIT licence: the sex value for a player appearance, the movement gate thresholds, and that a hero is a player-class agent (player create, worn items, visual equipment), the form the ally takes. No code is copied, and the ally's AI numbers are the engine's own. (Superseded in the engine, 2026-11-02: the bridge's ally is an NPC body, as live's transmo shows, not a player agent plus items; see `modules/bridge/ally.gd` and the wire ledger. What was read from Rurik stays recorded here.)

## gw-preservation (consulted, not vendored)

Facts read from the gw-preservation server project by Energy (the author of the one commit in our clone, 1de35bd, 2026-08-05; the clone carries no LICENSE or README, so its licence is not known and none is claimed). The facts: the order in which a server answers an equip request. Facts only; no code is copied. The copy we read is via our fork.

## reforged-extractor (consulted, not vendored)

We used the field map of reforged-extractor by Fournux (the author of the commits in our clone, b164db5, 2026-08-16), a Rust toolkit for extracting structured Guild Wars game data. It is MIT licensed, Copyright (c) 2026 ReforgedExtractor contributors. No code is copied. The copy we read is via our fork.

## GuildWarsMapBrowser (consulted, not vendored)

Jonathan Greve's GuildWarsMapBrowser, <https://github.com/Jonathan-Greve/GuildWarsMapBrowser>, is the modder's viewer for the dat's files, models and maps, and our cross-check for the file formats the dat reader parses. It is read, never built or run here, and no code is copied. Its licence is custom: the MIT permission text plus two conditions on copies and derived software, namely that the copyright notice, the permission notice and a link to the original repository stay with copies, and that the author's name (Jonathan Bjørn Greve) and the repository link be credited in the documentation or shown in derived software. This entry is that credit. Copyright (c) 2023 Jonathan Bjørn Greve.

## OpenGW wiki-derived tables (GFDL)

**OpenGW wiki-derived tables.** The files listed here are a modified version of content from the Guild Wars Wiki. This notice covers those files only. Under GFDL section 7 the licence does not apply to the other works in this repo, and the engine code stays MIT.

Original authors: Guild Wars Wiki contributors. The wiki's copyright page: "Original Content provided by individual contributors is available under the GNU Free Documentation License 1.3 or later version (GFDL)."

Copyright (c) 2026 Alec Wilson (alec@wilson.studio), for the modifications.

Permission is granted to copy, distribute and/or modify this document under the terms of the GNU Free Documentation License, Version 1.3 or any later version published by the Free Software Foundation; with no Invariant Sections, no Front-Cover Texts, and no Back-Cover Texts. A copy of the license is included in the file GFDL-1.3.txt.

History: 2026, OpenGW wiki-derived tables, Alec Wilson (alec@wilson.studio), publisher Alec Wilson (alec@wilson.studio). Numbers and mechanics were taken from wiki pages (local snapshot, pages cached 2026-09-13 and 14) by a generator, removed on 2026-10-16; the files have been edited by hand since, and quests carry our own short summaries.

Network location of the original: <https://wiki.guildwars.com/>

The wiki gives no warranty for its content; see its General disclaimer, <https://wiki.guildwars.com/wiki/Guild_Wars_Wiki:General_disclaimer>.

ArenaNet content is not licensed by this notice, and none is included.

Covered files, each whole, with no splitting of mixed files:

- `opengw/godot/opengw-core/`, the whole folder (`opengw/data/opengw-core` links to it)
- `opengw/godot/modules/presearing_quests/foes.json`
- `opengw/godot/modules/presearing_traders/merchants.json`
- `opengw/godot/modules/foes/constants.json`
- `opengw/docs/OPEN-QUESTIONS.md`

Rows naming the wiki at main f1ba91c1: 110 of 1351 in opengw-core, 16 of 312 in modules. That is a floor, which is why the folder is covered whole.


## Py4GW_Reforged HeroAI (merged, M1)

The party and foe skill-choice loop is a port to GDScript of HeroAI from Py4GW_Reforged (apoguita/Py4GW_Reforged, commit 8aac606): `combat.py` (the band order, the cast conditions, the target rules), `targeting.py` and `interrupt.py`, keeping their names and structure. Its per-skill table, `custom_skill_src/*.py` (eleven files), is vendored under `opengw/godot/opengw-core/heroai/` (unchanged but for one line of `elementalist.py`, where a skill's name is written as its id) and read in its own format by `godot/heroai_table.gd`. **No licence file was found in the fork at that commit**; the project's owner decided on 11 November 2026 to take it with credit and accepts that risk.

## Py4GW_Reforged consumable map (merged, bundle 6)

The consumable item rows in `opengw/godot/opengw-core/items.json` (slot `consumable`: `model_id`, `effect_name`) are the `CONSUMABLE_MODELID_TO_EFFECT_NAME` map of Py4GW_Reforged (apoguita/Py4GW_Reforged, commit 8aac606), `Py4GWCoreLib/enums.py`, with the model numbers of its `Py4GWCoreLib/enums_src/Model_enums.py`, kept in its own two columns and spellings (15 rows). The `effect` column (the effect's skill id) is from GWCA's `Constants/Skills.h` (see GWToolbox / GWCA above). The same terms as the HeroAI entry above apply: no licence file was found in the fork at that commit, taken with credit by the owner's decision of 11 November 2026.

The ground-item rows of a loose rune and a weapon upgrade (`opengw/godot/modules/chests/constants.json`, `rune` and `upgrade`) take their model numbers from the same `Model_enums.py` (Rune_Of_Superior_Vigor; Sword_Hilt, Axe_Grip, Bow_Grip, Hammer_Grip, Staff_Wrapping, WandWrapping, Scythe_Grip, Spear_Grip; Inscriptions_General), the numbers only, under the same terms.

## ArenaNet

No ArenaNet material is licensed here, and none is in the repo.
