# Party, henchmen, heroes, and the "play your heroes" mod

Status: design note, 2026-10-15 (designer). author: "eventually we want heroes and henchmen, I want a mod to play
the heroes yourself too." Engine design only. Names, builds and recruit locations come from a content pack.

## What game actually has where (from memory, author to confirm)

- **Pre-war:** no henchmen and no heroes. The party is the player plus other players, the pet, and scripted
  mission allies. `maps.json` sets `party_size` for 2 maps (4 each); the others don't set it.
- **Henchmen** (campaign 1 onward): AI allies hired in an outpost. Each has a fixed profession, skill bar and
  gear, set by the game, and levels with the area.
- **Heroes** (from the second expansion): AI allies the player owns. The player sets their skills, attributes and
  gear, and controls them with behaviour modes, flags and per-skill control. At first a party could hold 3
  heroes; much later, 7.
- **The default stays authentic:** henchmen and heroes appear only on maps whose rules allow them, which is none
  in pre-war. The party system itself (party window, party size, zoning together) is authentic everywhere.

## Engine: one character model for everyone

Today only the player casts skills. Foes and allies have a basic attack only, and `actor.master` covers pets and
mission allies. The core change sits on **COOP C-0** (the player is split into *controller* and *character*):

- A **character** has health, energy, a skill bar with recharges and casting, attributes, gear, a level and a
  `party` id. The player, henchmen, heroes and (later) foes are all characters.
- A **controller** drives a character:
  - `LocalInput` is today's player input and camera;
  - `PartyAI` drives allies;
  - `FoeAI` is today's actor AI;
  - `Remote` is a co-op peer.

  Swapping a character's controller is the whole mechanism behind both the mod and co-op hand-off.
- Actors aggro the `players` group (C-0). Party members join that group, so foes fight the whole party.

## Party

- Size = the map's `party_size`, falling back to a default in `constants.json`.
- Members are listed in order. In the party panel (P) each row shows name or id, profession, level and a health
  bar, and clicking a row targets that member (UI.md UI-4, now built).
- **Outposts:** form the party there, by adding henchmen and heroes from the party window. You can't leave an
  outpost with too many members.
- **Zoning:** the whole party zones together, as COOP.md specifies.
  - AI members are spawned around the arrival point in formation.
  - `the original game.carry` holds every member's state, not just the player's.
- **Death and resurrection:** a dead member stays down until it is resurrected by a skill or by the shrine rule. DH-1 (wiki "Death"): the shrine timer starts once no living hero or henchman has a resurrection skill on its bar; then the whole party moves to the shrine, the dead at full health and energy, the living keeping theirs.
  - When the whole party is down, everyone respawns at the nearest shrine. This is the same open rule as in
    COOP.md, for author to confirm.
  - Henchmen and heroes take the death penalty like players.

## Party AI (`PartyAI` controller)

One small priority list, run every 0.25 s. The first rule that applies wins:

1. **Avoid:** if standing in a damaging area, or the leader is retreating, move away.
2. **Resurrect** a dead member, if the character has a resurrection skill.
3. **Heal or protect** the member with the lowest health % below 60%, if the character has a heal or protection
   skill. A protection skill goes first on the member under attack.
4. **Assist:** attack the leader's target (or the "called" target). Use offensive skills in bar order, if
   energy and recharge allow. With no leader target, Guard fights the nearest foe attacking the leader or a member
   (PG-1). A member with no flag drops a fight when the leader is out of earshot of it and isn't attacking it (PG-1).
5. **Follow:** keep to a formation slot behind the leader. Never wander into foe aggro range ahead of the leader.

**Behaviour modes** (heroes only, in the party window):
- **Guard** is the default: rules 1–5.
- **Fight** (the client's Fight/Guard/AvoidCombat; pets share them; internal id still "aggressive") attacks foes in range without waiting for the leader.
- **Avoid combat** follows and heals, but doesn't attack.

Skill choice uses tags on each skill record (`heal`, `prot`, `res`, `attack`, `cond`, `self`). The tags are
engine data keyed by skill id; there is no text in them. Thresholds such as 60% are `constants.json` `guess`
values.

## Heroes vs henchmen

| | Henchman | Hero |
|---|---|---|
| Build | Fixed (pack record) | Set by the player: skills, attributes, gear (reuses the K and I windows on the hero) |
| Level | Area level (pack) | Its own XP, saved with the player's character |
| Modes | none (Guard) | Guard / Fight / Avoid combat |
| **Flagging** | A party-wide flag only | Party-wide flag plus a flag per hero. A flag is a point on the ground, set by clicking the compass or the world (or the mission map, U: MM-3, which also shows every flag). The hero moves there and holds until the flag is cleared |
| **Skill micro** | none | Party window: click a hero's skill to force it (used as soon as it can be, on your target where it fits; the hero cancels what it is activating and uses no other skill until then), Shift+click to suppress it (never used unless forced); hotkey to force hero N's skill M; Lock / Unlock locks a hero onto your target until it dies (UI-L3, wiki "Hero") |
| Saved | no | yes (`user://` character save: `heroes[]`) |

**Engine vs pack:**
- **The engine holds:** the party rules, AI, modes, flags, the character model, the save format, and skill tags
  keyed by skill id.
- **The pack holds:** which henchmen and heroes exist, with their names, models (by game model file id),
  professions, builds, level per area, and where they are recruited. In pack data, `maps.json` rules mark the
  maps that allow henchmen and heroes.
- **With no pack:** no henchmen or heroes exist. The party system still works for players, pets and mission
  allies.

## The "play your heroes" mod (`modules/control_party`, not authentic)

- **Feature `control_party`.** **Ctrl+F1…F8** switches control to party member N, and **Ctrl+\`** switches back
  to your own character. These are new action ids in SETTINGS.md S-2, unbound unless the module is on.
- **Switching:**
  - The member's controller swaps from `PartyAI` to `LocalInput`.
  - The previous character gets `PartyAI` in Guard mode, following the new leader.
  - The camera moves to the new character.
  - The HUD, skill bar and target frame rebind to it.
- **Party role:** the controlled character becomes the **party leader** for follow and assist, so the rest of the
  party follows whoever you are playing.
- **Rules kept:** zoning, quests and XP still belong to the **owner's** character. Kills by any member count as
  they do in a normal party. Quest dialogue only opens on the owner, or on whichever character talks, depending
  on a module constant: owner by default.
- **Co-op (COOP.md):** a hero is a character with a controller. The host can hand a hero to a joining player by
  setting that hero's controller to `Remote(peer)`. When the player leaves, it reverts to `PartyAI`. The hero's
  build and XP stay in the owner's save; the guest only steers it.

## Slices and effort (impl days; rough)

| Slice | What | Effort | Needs |
|---|---|---|---|
| P-0 | **COOP C-0**: character vs controller split, `players` group | 2–3 d | already specced |
| P-1 | AI characters cast skills: skill bar, energy, recharge and casting for any character, plus skill tags | 2–3 d | P-0 |
| P-2 | `PartyAI` priority list + follow formation; test with a mission ally given a skill bar | 2 d | P-1 |
| P-3 | **Play-your-heroes mod**: controller swap, camera/HUD rebind, leader handoff | 1–2 d | P-0 (P-2 for the left-behind AI to be useful) |
| P-4 | Party zoning, death and res rules, party window add/remove in outposts | 2 d | P-0 |
| P-5 | Henchmen from pack records | 1 d | P-2, P-4, a pack |
| P-6 | Heroes: build editing, modes, flags, skill micro, save | 4–5 d | P-5 |

**Build first:** P-0 → P-1 → P-3. Those give a playable "switch to my ally" mod on the existing mission ally and
pet with no content pack, and P-0 also unblocks co-op. P-2 makes the AI worth leaving in charge. P-5 and P-6 wait
for the content split and for maps that allow henchmen and heroes (post-war), which nothing has today.

**Open for author:** confirm the game facts in the first section (written from memory, not checked); whether the mod's
switch keys suit him.
