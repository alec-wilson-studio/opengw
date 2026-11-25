# Modding guide

For mod authors. This describes the module system as it is built today: `godot/content.gd`, `setup.gd` and
`menu.gd`.

## The `opengw` command and the assistant Code plugin

`tools/opengw` (Python 3 standard library only; the real file is `plugin/opengw-modding/bin/opengw`) makes, checks, tests and switches on modules from a terminal. It reads and writes the files the game uses (`opengw.cfg`, `knobs.cfg`, the modules folder; `opengw where` prints them) and runs the game headless (`OPENGW_GAME`, or `GODOT` in a checkout) for what lives inside it. Every verb has `--help` and `--json`.

| Verb | What |
|---|---|
| `mods list` / `info <id>` / `enable <id>` / `disable <id>` | the Modules menu's list and tick, in `opengw.cfg` |
| `knobs list [prefix]` / `get` / `set <id> <value>` / `reset <id>` | the F10 Knobs tab of the dev menu, in `knobs.cfg` |
| `package save <name>` / `load <name>` | the chat `/knobs save` and `/knobs <name>` |
| `mod new <id> [--skills] [--ui]` | a valid template under your modules folder |
| `skill validate <file>\|<id>` / `skill test <id>` | the static check, and the cast test (three ranks, no game data) |
| `check <module>` | module.json and skills over one module |
| `hooks` | the hook names core asks, with the file and line of each ask (from the source tree) |

Two rules: the command never needs the rig (no queue, no `rig send`, no forge paths), and the game never needs the command. The plugin `plugin/opengw-modding/` (install lines in `plugin/README.md`) carries one skill that walks an agent through the loop: `mod new`, a skill row, `skill validate`, `skill test`, `mods enable`.

A module with `"code": true` runs its code under `--modtool` too (the command boots the game's own module loader), with the same trust as the game: only enable and test modules you would run.

**Not built:** an MCP server for the live loop (set a knob while playing, read the log, take a frame): one small server over a local socket to the running game, if it is wanted later.

## What a module is

A module is a folder holding a `module.json` manifest plus data files named like the engine's own files in
`godot/opengw-core/`. A module changes **data**, such as numbers or records. It can also switch on a **feature**
that already exists in the engine. It can add code only when its manifest says `"code": true`.

```
<modules root>/<id>/
  module.json
  constants.json      (any opengw-core file name: foes.json, maps.json, ...)
```

**Modules roots, searched in this order:**
- `res://modules/` holds the built-in modules that ship with the game.
- `user://modules/` holds your own: `%APPDATA%\opengw\modules` on Windows,
  `~/.local/share/opengw/modules` on Linux.

If both roots hold the same `id`, the built-in one is used.

## module.json

**FROZEN (format 1).** Later changes are additive only: a new optional field, never a changed meaning or a removed
field. A change that cannot be additive gets `format` 2, which a format-1 build refuses to load. The check lives in
`godot/addons/modkit/manifest.gd`, the load plan in `Content.resolve_mods`, and
`godot/tests/manifest_test.gd` runs it.

| Field | Type | | Meaning |
|---|---|---|---|
| `format` | int | optional, default 1 | Manifest format, a whole number (1.5 is refused). Anything other than 1 is refused. Write it: `"format": 1` |
| `id` | string | optional, default the folder name | If given it must equal the folder name, else the module is refused. The folder name is lower-case letters, digits, `_`; 1 to 64 characters |
| `name` | string | required | The checklist line on the first-run screen and in the Esc menu |
| `version` | string | optional | The module's own version, dotted numbers (`1.2.0`; `1.2` means `1.2.0`) |
| `description` | string | optional | Shown beside the name |
| `kind` | string | optional, default `gameplay` | `package` is a preset (see Packages); `content` marks a content pack (user-supplied, in user://modules, never in git or the export): it loads before every gameplay module (still after its own `requires`) |
| `authentic` | bool | optional, default false | `false` makes the title line say "Modded: <name> (not authentic)" while it is on |
| `features` | [string] | optional | Engine features this module switches on (see below). The engine must already have them |
| `code` | bool | optional, default false | `true` declares `<id>/<id>.gd` (GDScript, full game access; one-time warning logged). Without it no `.gd` is loaded. `true` with no such file is refused |
| `dev` | bool | optional, default false | `true` keeps the module out of the player's Modules menu (work in progress); `--mods` and the saved list still turn it on |
| `opengw` | string | optional, default any | Engine versions it runs on: comparisons joined by spaces, all must hold: `>=0.3`, `>=0.3 <1`, `=0.3.1`, `*`. This build is 0.3.0 (`Content.ENGINE_VERSION`) |
| `requires` | {id: range string} | optional | Modules that must be enabled, at a version in the range (same syntax; `"*"` for any); a value that is not a range string (`{"a": 5}`) is refused. They load first |
| `conflicts` | [id] | optional | Modules that must not be enabled together with this one. **Symmetric:** if either names the other, the one later in the enabled list is refused, whichever side wrote it |
| `load_after` | [id] | optional | Soft order: if that module is enabled it loads first; if not, nothing happens |
| `overrides` | [string] | optional | The opengw-core file names this module replaces or extends. Compared with the files the module ships: a name it does not ship, or a shipped file with a core namesake that is not listed, is logged (`opengw mods: <id>: ...`), not refused |
| `keys` | [[string]] | optional | Hotkeys the module adds: rows `[action, label, primary, secondary]` (secondary optional), shown in Options > Controls while it is on. A row for an action core already has replaces its default |
| `x_*` | any | optional | Free for tools and authors; never read by the engine |

Any other field is **refused** (a typo such as `dependancies` should not pass silently); that includes `dir`, which is
the engine's own. A field of the wrong type is refused with its name, before any other check uses it. A `module.json`
that is not valid JSON, or not an object, is refused as such. Ranges: negative parts and anything that is not a
version comparison are refused with the offending term.

**Load plan.** `Content.resolve_mods` takes the enabled list (opengw.cfg, or `--mods=`) and returns the ids that load:
- Same order as the list, except that `requires` and `load_after` modules move ahead of the module that names them.
- A module is refused when its manifest is invalid, its `opengw` range does not include this build, a required module is
  not enabled, refused or out of range, or it conflicts with a module earlier in the list (the earlier one stays).
- Modules needing a refused module are refused too. A cycle in `requires` / `load_after` refuses only the modules in the
  cycle (and, through `requires`, what needs them); a module that merely loads after one keeps loading.
- **On failure only that module stays off.** The log has one line per refusal:
  `opengw mods: REFUSED <id>: <reason>`. Nothing else is stopped.
- Not checked: that a listed `features` name exists.

Smallest valid manifest: `{"name": "Fast run"}` (in the folder `fast_run`). A full one:
```json
{"format": 1, "id": "party_select", "name": "Party select", "version": "1.0.0",
 "description": "Drag a box to select party members.", "authentic": false, "code": true,
 "opengw": ">=0.3", "features": ["party_select"], "requires": {"heroes": ">=1.0"},
 "conflicts": [], "load_after": ["control_party"]}
```

## How data merges

Load order: `opengw-core`, then every enabled module in the enabled list's order. Later layers win.
`Content.data(kind)` merges each enabled module's `<kind>.json` over the result.

- **List files** (records with an `id`), such as `constants.json`, `foes.json` and `npcs.json`:
  - Same `id`: the record is **replaced** whole.
  - `"_patch": true`: only the fields you give are **merged** into the existing record.
  - `"_delete": true`: the record is **removed**.
  - A new `id` adds a record.
- **Dictionary files**, such as `models.json` and `text_ids.json`: merged key by key, recursively.
- Anything else: the module's value replaces the base.

When this happens: changes apply on the **next load**, meaning zoning or restarting. The log shows each file a
module supplied as `opengw data: <kind>.json from module <id>`.

## Constants

Rule numbers live in `opengw-core/constants.json` as `{"id", "value", "status", "where", "note"}`, and scripts read
them with `Content.knob("<id>")`, clamped to the row's `lo` and `hi`.

Patch only the value:

```json
[{"id": "run_speed", "_patch": true, "value": 400, "status": "design"}]
```

Use `"status": "design"` for numbers you made up. Look up ids in `opengw-core/constants.json`. The `where` field
names the script that reads each one.

## Features

Some behaviour is engine code that stays off until a module lists it under `features`. Module code checks it with
`Content.feature("<name>")`; core asks hooks instead (below). A module cannot invent a feature: the engine must already have it.

| Feature | Effect |
|---|---|

## Hooks

Core never names a module. A module with `"code": true` answers hooks, plain methods on `<id>/<id>.gd`; core asks with
`Hooks.ask(name, args, default)` (first enabled module that has the method answers; the default when none does),
`Hooks.each` (every module answers, in order) or `Hooks.has(name)`. When two enabled modules answer one `ask` hook the
log says so once (`hook <name> is answered by <a> and <b>; <a> wins`). A module keeps per-body state in the body's
`body_state` dictionary under its own key prefix; core does not read it.
Hotkeys come from the manifest `keys`, not from core.

Every hook core asks, from the source (`opengw hooks`):

<!-- generated by `opengw hooks --md`; regenerate, do not edit by hand -->
<!-- hooks:begin -->
| Hook | Kind | Files |
|---|---|---|
| `ai_modes` | ask | party_ai.gd |
| `blocked` | ask | player.gd |
| `dismiss_gear` | ask | party_ai.gd |
| `dismount` | ask | body.gd, player.gd |
| `drive` | ask | actor.gd |
| `foe_think` | ask | actor.gd |
| `hero_pieces` | ask | party_ai.gd |
| `hero_xp` | ask | player.gd |
| `idle_intent` | ask | player.gd |
| `leader` | ask | actor.gd |
| `loot_roll` | ask | main.gd |
| `mount_attach` | ask | actor.gd, player.gd |
| `mount_mult` | ask | actor.gd, player.gd |
| `mounted` | ask | actor.gd, player.gd |
| `move_step` | ask, has | player.gd |
| `nav_built` | each | main.gd |
| `nav_cost` | ask, has | nav_mesh.gd |
| `nav_portal` | each, has | nav.gd |
| `nav_walkable` | ask, has | nav.gd |
| `npc_talk` | ask | player.gd |
| `speed_mult` | ask | player.gd |
| `zone_built` | each | main.gd |
| `zone_ui` | each | main.gd |
<!-- hooks:end -->

New in S6 (the contract for the next modules; no module answers these three yet): `npc_talk(npc, player) -> bool` (true: the module handled the talk, the
stock dialogue does not open), `loot_roll(foe, drops) -> Array` (the list of `[item or "", amount]` the foe drops, change or
extend it), `foe_think(foe, dt) -> bool` (true: the module drove this hostile foe this frame, the stock AI skips it).
`foe_source(what, arg)` is the foes module's single answer for everything a foe is made from (`"creatures"`, `"foe"`,
`"arm"`); with that module off the creature table is empty, so placed foes keep their record's `skill_ids` only.
`dev_build() -> bool` (devmenu) is what the chat `/` dev commands and the allies' bar numbers ask.
`dev_tab() -> Dictionary` (knobs) adds a tab to the dev menu: `{id, title, key, page, opened, search}` (`page` a Control built once; `key` an action name or "", pressed it opens the menu on that tab; `opened` a Callable run each time the tab is shown; `search` a LineEdit that keeps the menu keys while typing). The last three are optional.
`dev_verbs.json` (a table only modules ship; the devmenu module's own holds the built-in verbs): one row per dev action,
`{id, group, label, args, fn, note, feature?}`. `args` are specs `int lo hi default [step]`, `bool [1|0]`, `text [default]`,
`id <table>` (a core table's ids, or a `ids_<table>` method in `modules/devmenu/dev.gd`) and `target`; an int bound or default, or a
bool default, may name a value read now (a `now_<name>` method there: `max_level`, `level`, `god`). `fn` is a public dev
menu method or `<module>.<method>`; nothing else is called. Each row is a button on the dev menu's Verbs tab and `/dev <id> [args]` in chat (dev builds; `/dev` alone lists
them); `opengw dev list` prints them. `tests/tables_test.gd` validates every module's rows.

**No hook yet** (core still carries these, active by bound keys or by `Hooks.has`): the hero flag commands and hero skill
keys (`local_input.gd` `_hero_flag`, `_hero_skill`), Avoid Combat's `avoid_from` and the hero rank
read in `skills.gd` (a `attrs` meta on the actor), the dev chat command list (`chatlog.gd` `DEV_CMDS`), and the sprint
default-binding rule in `keys.gd`. Each is a single-use site; adding a hook for it waits for a second module that needs it.

## Example: Fast run (data only)

Drop this into `user://modules/fast_run/`:

`module.json`:
```json
{"format": 1, "id": "fast_run", "name": "Fast run", "version": "1.0.0",
 "description": "Everyone runs about 40% faster.", "authentic": false}
```
`constants.json`:
```json
[{"id": "run_speed", "_patch": true, "value": 400, "status": "design"}]
```

`run_speed` is the player's speed. Creatures read `creature_speed` instead (falling back to `run_speed`), so foes
keep their pace. Patch `creature_speed` as well to speed them up.

## Packages

A package is a module with no code: `"kind": "package"`, `"code": false`, `requires` naming the modules it bundles, and a
`constants.json` of the values it sets. Ticking it turns its `requires` on too (through `Content.resolve_mods`, so conflicts
and order hold at once); unticking it turns off the ones no other enabled module requires. Its rows beat the core's and
those of the modules it requires. The title names the package, not its modules, and the Knobs tab (F10) shows
`from <package>` on each value a package sets; Reset returns to that value. `modules/alforged` is the forge's preset.

`/knobs save <name>` writes your own: `user://modules/<name>/` with `module.json` (a package requiring the modules on now)
and `constants.json` (your knobs as rows). `/knobs <name>` ticks it. `tests/spool_test.gd` checks all of this.

## Enable and disable

- **First-run screen or Esc menu:** tick the module in the checklist. The setting is saved in `user://opengw.cfg`
  under `[modules] enabled`, in tick order.
- **Command line:** `--mods=mounts` overrides the saved list for that run (used by tests).
- **Remove:** untick it, or delete its folder from `user://modules`.

## Missions are quest rows

A mission is a quest row with `"enter": "<map>"` and these optional fields; `quest.gd problems()` checks them. The example is `ascalon_academy_mission` in `opengw-core/quests.json`.

- `fail`: a list of `party_wipe` and `npc_dead:<npc id>`. An objective's `time_limit` running out fails any quest. A fail resets the quest and, for a mission, returns the party to its outpost after `on_complete.delay`, as `/resign` does.
- Objective `{"type": "enter", "box": [x0, y0, x1, y1]}` or `{"at": [x, y], "r": n}` (map ref units), with optional `"spawns": [foe ids]`: stepping in advances the objective and wakes those foes.
- `bonus`: a list of objectives (`kill` with `target` and `count`, or `enter`) each with its own `reward` (`xp`, `gold`, `items`), paid once while the mission is on.
- `scene`: `[{"camera": [x, y, z, yaw], "text": "<key in dialogue_summary>", "secs": n}]`, played once by `cutscene.gd` when the mission map loads; the player cannot act until it ends. Keyframes and text keys only. A row the validator refuses is skipped at load, with a warning.

A second mission needs only a row.

## Out of scope

- **Character, creature and animated prop models** cannot be replaced yet (only their textures).
- Keep modules small and independent.
- Copyrighted material. Modules in this repo carry only our own data. What you put in your own local module is
  your responsibility.
