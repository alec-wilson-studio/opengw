# Mounts module

Status: spec, 2026-10-15 (designer). Brief from author: a mounts mod.

The module is `modules/mounts/`:
- off by default, with `authentic: false` (game has no mounts);
- feature `mount`;
- tuned only through its `constants.json`, every value `design`.

No names anywhere: mounts are game model file ids from the user's own files.

## Behaviour

- **Mounting:**
  - Action `mount` (SETTINGS.md S-2; default key **B** while the module is on; lead 2026-10-15).
  - Takes a **1 s summon**: you stand still and the cast bar shows. Moving, attacking or taking damage cancels
    it.
  - Press again to dismount (instant).
- **Speed:** `run_speed × mount_speed` (default 1.5). Walking backwards and strafing keep their factors.
  Turning is unchanged.
- **Dismount automatically on:**
  - an attack or skill use;
  - taking damage;
  - entering an outpost (and you can't mount in one);
  - a zone change, death, or a knockdown.

  After a forced dismount, there is a `mount_cooldown` of 5 s before you can mount again.
- **Sprint:** the sprint module exists (modules/sprint). Its multiplier and the mount's multiply, uncapped (1.5 × 1.5 =
  2.25 × run); `mount_max_speed` (2.0 × run) caps only the mount's own value. Capping the product is an open decision.
- **Pets and party members** move at their leader's mounted multiplier while they heel a mounted leader, so they
  keep up (actor.gd `_keep_up`). Fighting a target, or once the leader dismounts, they run at their own speed.

## Engine shape

- **Visual only:** the mount is a child `Character` node of the player. The player's capsule, pathing and
  collision are unchanged. There is no new physics.
- **Animation:**
  - The mount plays `run` when moving and `idle` otherwise.
  - The rider's body never plays `run` while mounted.
- **Sound:** none at first. Mount footsteps from the user's files come later.

## Party and co-op

- **Party AI members** (PARTY.md; MNT-4): a hero or henchman heeling a mounted leader rides the leader's mount
  model (same scale and rider offset), with no summon time. It gets off when it takes a target, takes damage (then
  `mount_cooldown` before it rides again), is controlled (control-party mod) or the leader dismounts. Pets don't
  ride. Mounts module off: nothing changes. `--mntfollowtest` checks it.
- **Co-op (COOP.md):**
  - `mounted` and `mount_model` are character fields synced from the owner.
  - Each peer draws the mount from its own cache: same file id, the user's own files.
  - Modules must match on join (COOP.md), so both sides have `mounts`.
  - A peer whose cache lacks that model converts it on demand. Until then it shows no mount.
- **Control-party mod:** mounted state belongs to the character, so switching control keeps it.

## Slices

- **M-1, smallest:**
  - What it covers:
    - the module and feature;
    - the mount key with a 1 s summon;
    - the speed multiplier;
    - every auto-dismount rule;
    - a test flag that mounts on load and logs the mounted speed (removed in test/cut; the tag pre-test-cut-2026-11-02 has it).
  - Done when a silent run with `--mods=mounts` logs the mounted speed. `--fight` logs a dismount on the first attack.
  - About 1 day.
- **M-4:** co-op sync, once COOP C-1 exists.
  - **M-4a (done, single player):** pet and party speed-matching (above). `--mntfollowtest` checks it.
