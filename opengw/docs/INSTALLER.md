# Installer, first run and modules

the brief (2026-10-14): Windows first, Linux painless; the default is the original game 1:1; modules can be toggled
at first run and later from a menu. Built as slices I-1 (zip, user dir, game detection, convert on a thread; the
per-user Windows scripts), I-2 (layering, manifests, Jump, the checklist) and I-3 (the constants backlog, the Esc-menu
Modules entry, the authentic line): 47800526, dc01ea77, 6ac7a3b0.

## 1. What the user downloads

**A plain zip, no installer tech.** Godot's own export: `opengw.exe` with the `.pck` embedded (Windows), and
a `x86_64` binary + `.pck` in a `.tar.gz` (Linux). It holds our code, `opengw-core` rules and built-in modules, never
game data. Unzip anywhere and run. "Installing" is the first-run screen (§2).

Why not an MSI/Inno Setup: nothing needs admin rights, a registry entry or a service, so the only gain would be a
Start-menu shortcut and an uninstall entry. Add Inno Setup later if author wants those.

**Per-user setup script (built 2026-10-16, local only, nothing published):** `opengw/installer/` holds `install.cmd`,
`uninstall.cmd` and `shortcut.js`, using only what Windows ships (cmd, reg, Windows Script Host). Put the exported
`opengw.exe` next to them and run `install.cmd`: it copies the exe to `%LOCALAPPDATA%\Programs\opengw` (no admin), adds a
Start menu entry and an Apps & features entry (HKCU); uninstall removes those and the installed files and keeps
`%APPDATA%\opengw` (settings, saves, cache). It ships no game data: the first start finds the install (§2).
NSIS or Inno Setup can replace it later (the call; neither is on the build box). Known cost of a zip:
an unsigned exe triggers SmartScreen ("More info → Run anyway"); signing is a release decision for author.
Linux later: an AppImage only if users ask.

I-1 is accepted on a Windows box or VM, not Wine. Release blocker: wiki-derived data in `opengw-core` (DATA-SOURCES.md
"Licence").

## 3. Authentic 1:1 by default

With no modules on, the game claims to be the original. That obliges us to: no QoL changes in the base, original
controls and numbers, and every guessed number flagged until it is researched. Built: rule numbers are rows in
`godot/opengw-core/constants.json` with a `status` and a source note; modules can override them, and the title screen
says "Authentic (N unverified)" (content.gd authentic_line).
The guess and gap rows are the backlog (GUESSES.md). The 2026-10-14 guess list that stood here is in git history.

## 4. Modules

The module system as built (manifest, load order, merge by id, `_patch` / `_delete`, where modules live, code modules)
is MODDING.md. The design rule it keeps: a data-only module needs no code; a behaviour toggle (Jump) is engine code
behind `Content.feature(<id>)` that the module switches on and tunes. Toggles apply on the next load.
