# Co-op (2–4 players): architecture

Status: design note, 2026-10-15 (designer). author said "maybe co-op", so this is the plan if he says yes. No code.

**The design in one line:** one player hosts. The host simulates the world (foes, combat, loot, randomness), and
each player keeps their own character and their own game files. Only ids and numbers go over the wire. The
transport is Godot's high-level multiplayer over `ENetMultiplayerPeer`. It works on a LAN first, connecting by
IP.

## What the code assumes today (single player)

| Spot | Assumption | Co-op change |
|---|---|---|
| `game.gd` static vars | One character: `xp`, `attrs`, `gold`, `bag`, `quests`, `pet`, `visited`, `look`, `carry` | Split into **character** (local, saved) and **session** (`zone`, `arrive`, `loads`, `mods`). The host keeps a `peer_id → character summary` table |
| `main.gd` | One `_player` (134 uses); camera and HUD hang off it | One player node per peer, named by peer id, `set_multiplayer_authority(peer)`. Camera, HUD and input exist only on the local one |
| `main.gd`/`quest.gd` zoning | `the original game.carry = _player.carry()` then `reload_current_scene` | The host decides and sends RPC `zone(to, arrive)` to all peers. Each one reloads and replies `loaded`. The host keeps actors frozen until all have replied or 30 s pass |
| `actor.gd` AI | `get_first_node_in_group("player")`, aggro on that one player | AI runs **on the host only** (`multiplayer.is_server()`). It aggroes the nearest living member of `players`; `master` for pets is a peer's player node |
| `player.gd` | Input, camera and character simulation in one script | Split into **controller** (input and camera, local only) and **character** (health, energy, skills, combat) |
| 7 `randf`/`randi` calls | local | host only |

## What syncs

| Thing | Authority | How |
|---|---|---|
| Player movement | **The owning peer**, not the host | `MultiplayerSynchronizer`: position, yaw, animation, ~20 Hz. The host rejects a speed above `run_speed` × 1.2, to catch bugs rather than cheats (LAN friends) |
| Player actions: attack, skill, talk, pick up | Host | RPC `request_<action>(target id)`. The host checks range, energy and recharge, resolves it, then broadcasts the result (damage numbers, effects, recharge start) |
| Foes, NPCs, pets | Host | Synchronizer on position, yaw, animation, health, target. Clients turn off actor `_physics_process` |
| Health, energy, XP, death | Host | Synced each change. A client shows them but never computes them |
| Loot | Host | The host rolls the drop and assigns it to one party member. Only that member can pick it up, until a timer `loot_reserve` (`guess`) runs out. Picking up is an RPC; the item goes into that peer's own bag |
| Quests | Each peer's own log | The host broadcasts **events**: `killed(foe id)`, `talked(npc id)`, `picked(item id)`, `charmed(foe id)`. Each peer advances its own quests. Quest-only foes spawn if **any** member has that quest active. Dialogue is local |
| Zoning | Host | As above. The whole party zones together. A member who crosses a portal alone triggers it for everyone, as in the original game (party travels as one) |
| Outpost/map travel | Host | The host picks the destination from **its** `visited` list. Members follow |

**XP:** each kill is reported to each member within range. *Gap: how game shares kill XP in a party is not in our
data. Default: every member within the compass range (5000, formulas `compass_visibility`) gets the full `xp_per_kill` for their own level. author to confirm
from play.*

**Death:** when a member dies, they stay down. When the whole party is down, everyone respawns at the nearest
shrine with the existing death penalty. *Also from play memory: author to confirm.*

## Save/load and content per player

- **Each player saves only their own character** in their own `user://` (`character.cfg` and later the save
  file). The host never writes a guest's save.
  - **On join**, a guest sends a summary: look, level, attributes, skill bar, equipment, pet.
  - **On leave or zone**, the host sends back each guest's deltas: XP, gold, items, quest events. The guest
    saves them.
  - This trusts the guest's own character. That is fine for friends; anti-cheat is out of scope.
- **game files:** every player needs their own install and their own converted cache. No game data is ever sent.
  The protocol carries map ids, model ids and skill ids only.
- **Content packs and modules:** the host's enabled list sets the rules.
  - **On join**, the guest sends `[(id, version, sha256 of its data files)]`. Any difference means the join is
    refused with a list ("host has fast_run, you don't").
  - Names and text resolve on each machine from its own files and pack, so pack text never crosses the network.
  - A guest without the host's content pack can't join that game: same rule, same message.

## Connection

- **Esc menu → "Co-op":**
  - **Host** opens a port: default 24680, a `guess` that can be changed in the menu.
  - **Join** asks for an IP address. A party holds up to 4.
- Joining is allowed in an **outpost only**. The guest loads into the host's current outpost.
- **Disconnects:**
  - A guest who drops is removed; their pet and reserved loot go with them.
  - If the host drops, guests return to single player in the last outpost and keep their saved state.
- **Out of scope:** internet play (port forwarding is the user's business; a relay or NAT punching is a later
  question), PvP, trading, chat beyond a minimal line.

## Testing

- **QA on local:** two instances, the guest `--headless`, each with its own user-data dir and cache copy.
  - Both instances are silent and run under one flock. Two instances count as **one heavy job**, and the memory
    gate needs about 2× the usual headroom.
- Pass condition: both logs agree on foe health, XP, drops and the zone sequence.

## Slices and effort (impl working days; rough)

| Slice | What | Effort | Risk |
|---|---|---|---|
| C-0 | Refactor with no networking: split `the original game` into character and session, split player into controller and character, actors aggro the `players` group, randomness behind one host function. Single player unchanged; QA reruns every scripted flag | 2–3 d | medium: touches everything |
| C-1 | Host/Join by IP, both players in one outpost, movement and looks synced, mod-list check | 2 d | low |
| C-2 | Foes on the host: actor sync, action RPCs, health/energy/death, pets | 4–5 d | **high**: combat timing, recharge and casting state |
| C-3 | Party zoning and portals, `loaded` handshake, map travel | 2 d | medium |
| C-4 | Loot reservation, quest events, XP sharing, guest save deltas | 3 d | medium |
| C-5 | Co-op menu, disconnect handling, error messages | 1–2 d | low |

**Total about 3 weeks of implementation, plus QA per slice.**

C-0 pays off even with no co-op, because it gives cleaner state for the save/load work. It is the only slice
worth doing before author decides.

**Open for author:** (a) co-op yes or no; (b) game party XP and death rules from his play; (c) whether LAN is enough
for now.
