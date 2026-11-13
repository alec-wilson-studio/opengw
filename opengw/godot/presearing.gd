extends RefCounted
## DM-2 pre-war demo (module 'presearing'): each of the first six professions' pre-war skills (wiki
## '<profession> (pre-war)' skill tables and 'npc13' skills offered; ids only) and Resurrection Signet (2) for
## all. START: the two its first quest ('<profession> Test') gives: kept out of the creation picks, so that quest never
## gives a skill you have (the original's starting skills aren't on the pages we have: a gap).

const PROFESSIONS := [1, 2, 3, 4, 5, 6]
const POOL := {
	1: [330, 336, 346, 384, 331, 1, 382, 2],
	2: [411, 436, 396, 431, 407, 394, 432, 446, 2],
	3: [296, 252, 288, 281, 248, 307, 299, 247, 2],
	4: [83, 115, 105, 135, 109, 100, 153, 156, 2],
	5: [28, 31, 26, 40, 76, 27, 2],
	6: [180, 220, 197, 194, 200, 230, 2],
}
const START := {
	1: [346, 1],
	2: [394, 446],
	3: [288, 252],
	4: [153, 105],
	5: [26, 40],
	6: [194, 180],
}


static func on() -> bool:
	return "presearing" in preload("res://game.gd").mods


static func pool(p: int) -> Array:
	## The skills a new character of profession p may pick from: its pool without its first quest's rewards.
	return POOL.get(p, []).filter(func(id): return not id in START.get(p, []))

