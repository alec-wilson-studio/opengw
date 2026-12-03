# OpenGW & Grenth's Gauntlet

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Data: GFDL 1.3](https://img.shields.io/badge/Tables-GFDL%201.3-lightgrey.svg)](GFDL-1.3.txt)
[![Engine: Godot 4](https://img.shields.io/badge/Engine-Godot%204-478cbf.svg)](https://godotengine.org/)

**OpenGW** is an open-source, modular RPG engine written in Godot 4. It ships with **Grenth's Gauntlet**, a playable roguelite game mode built on top of the engine where runs progress from a hub through seeded stages to a boss while preserving the vault between attempts.

Development began in October 2026.

---

## What OpenGW Is (and Isn't)

- **Requires a legally owned game install.** OpenGW ships no proprietary game assets, executables, textures, audio, or copyrighted game data. Client-specific data is read or generated locally from an existing installation.
- **Offline / local-only.** OpenGW is an independent game logic engine designed to run locally. It does not connect to, emulate, or modify live official servers.
- **Independent project.** OpenGW is not affiliated with, endorsed by, or sponsored by ArenaNet or NCSOFT.

---

## Companion Repositories

The playable stack is split across three lean repositories assembled into a single release bundle by `opengw/tools/build_bundle.py`:

- **OpenGW** *(this repo)* — Core Godot 4 game engine, combat/skill rules, Grenth's Gauntlet modules, and headless test suite.
- **[opengw-relay](https://github.com/alec-wilson-studio/opengw-relay)** — Local C packet relay (fork of OpenTyria) bridging the game client on `127.0.0.1:6112` to OpenGW over local UDP, with packet bounds guards and extensible slash-command forwarding.
- **[ogwtoolbox](https://github.com/alec-wilson-studio/ogwtoolbox)** — Offline/loopback-only UI kit and controls DLL (fork of GWToolbox++) providing the Kit UI, Party Portraits bar, Tome Book, Character Select models, and Active Pause/Drive controls, with live-server/MMO modules removed and a hard localhost guard (`OpenGWGuard`).

---

## Project Status

- **Working today**
  - Core combat, attribute, condition, hex, and skill rule engine
  - Party & hero AI, enemy encounter waves, shrines, and environmental hazards
  - Inventory, item mods, runes/insignias, drops, saving, and persistent storage
  - Pathmesh navigation, zone triggers, and data-driven game balance knobs
  - Grenth's Gauntlet roguelite loop (hub → seeded stages → boss → vault)
  - Headless automated test suite and static verification tooling
- **In progress**
  - Expanded skill coverage and JSON rule overrides
  - Additional roguelite stages, encounters, and hazards
  - Co-op polish and modding API stabilization

---

## In-Game Commands

| Command | Effect |
|---|---|
| `/pause` | Toggle Active Pause |
| `/drive <name>` | Take direct control of a party hero (or return to the player) |
| `/knob <id> <value>` | Adjust a live balance or gameplay knob |
| `/warp <spot>` | Warp to a stage or test location |
| `/kit <subcommand>` | Client overlay & UI kit controls (`ogwtoolbox`) |

Custom slash commands can also be forwarded to OpenGW via `commands.txt` beside the `opengw-relay` binary.

---

## Quick Start

### Prerequisites
- [Godot 4](https://godotengine.org/) (headless or desktop build)
- Python 3 (for test, validation, and bundle tooling)
- A local game data directory (`--gamedir`)

### Running from Source

```bash
# Engine only
git clone https://github.com/alec-wilson-studio/opengw.git

# Or full stack (includes relay/ and toolbox/ submodules)
git clone --recursive https://github.com/alec-wilson-studio/opengw.git

cd opengw/opengw/godot

# Launch pointing at a local install directory
godot --path . -- --gamedir=/path/to/install
```

For packaged setups, see [INSTALLER.md](opengw/docs/INSTALLER.md).

---

## Architecture & Repository Layout

```text
opengw/
├── godot/
│   ├── *.gd                # Core engine (combat, skills, AI, inventory, nav, saves)
│   ├── opengw-core/        # Wiki-derived & hand-authored data tables + knobs
│   ├── modules/            # Pluggable modules (waves, chests, foes, heroes, quests, bridge, …)
│   └── tests/              # Headless unit and integration tests
├── tools/                  # Test runner (leansuite.sh), linters, codegen, bundle builder
├── docs/                   # Rules, modding, scripting, party, co-op, and installer docs
└── installer/              # Local installer helpers
```

Grenth's Gauntlet is composed from pluggable modules under `opengw/godot/modules/`, so new game modes and rule variants can be added without modifying the core engine.

---

## Modding & Scripting

OpenGW is built to be data-driven: balance values live in tunable knobs, skill rules support structured JSON overrides (`opengw-core/skill_rule_overrides.json`), and gameplay systems are split into loadable modules.

- [MODDING.md](opengw/docs/MODDING.md) — Creating modules, overriding tables, and tuning knobs
- [SKILL-SCRIPTING.md](opengw/docs/SKILL-SCRIPTING.md) — Writing custom skill logic
- [RULES.md](opengw/docs/RULES.md) — Engine combat and mechanics reference
- [PARTY.md](opengw/docs/PARTY.md) · [COOP.md](opengw/docs/COOP.md) · [MOUNTS.md](opengw/docs/MOUNTS.md) — Subsystem guides

---

## Running Tests

Tests are split into two tiers:

```bash
# 1. Standalone table / unit tests (no game install required)
godot --headless --path opengw/godot -- --knobs_test
godot --headless --path opengw/godot -- --quest_test

# 2. Full headless integration suite (requires local --gamedir and cache)
GODOT=godot OPENGW_DATA=/path/to/data \
  bash opengw/tools/leansuite.sh . /path/to/cache /tmp/opengw-tests 1 \
  bootall knobs_test demotest demoloot demodrive demowarp healtest energytest savetest1 savetest2
```

---

## Contributing

Bug reports, gameplay feedback, and pull requests are welcome. Before opening a PR, run the static checks and relevant headless test rows:

```bash
python3 opengw/tools/doccheck.py
python3 opengw/tools/timercheck.py
```

---

## License & Acknowledgments

- **Engine & tooling:** MIT License — see [LICENSE](LICENSE).
- **Wiki-derived data tables:** GNU Free Documentation License 1.3 — see [GFDL-1.3.txt](GFDL-1.3.txt).
- **Third-party credits & notices:** see [THIRD-PARTY.md](THIRD-PARTY.md).
