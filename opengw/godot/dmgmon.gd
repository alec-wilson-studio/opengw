extends RefCounted
const Content := preload("res://content.gd")  # by path, as actor.gd
## CL-1 damage monitor (wiki "User interface", Damage monitor): the skills that damaged you lately, each with how many
## times it did; an entry stays 5 s after its last hit, longer if it hits again; frozen while you are dead (entries don't
## expire until you're back). Damage that isn't from a skill (weapon attacks, shots) isn't listed. Logic and a plain
## readout only (no styling yet). A skill damage site calls by(id) right before take_damage; both take_damage paths
## take() it first thing (so a later plain hit is never blamed on a skill), and yours notes it once the damage lands.

const KEEP_S := 5.0
static var pending := 0  # the skill whose damage is landing right now (0: not a skill)
static var entries := {}  # skill id -> {count, last (game s)}


static func by(id: int) -> void:
	pending = id


static func take() -> int:
	## The pending skill, cleared.
	var id := pending
	pending = 0
	return id


static func note(id: int) -> void:
	## A hit from skill id landed on you.
	if id <= 0:
		return
	var e: Dictionary = entries.get(id, {count = 0, last = 0.0})
	e.count += 1
	e.last = preload("res://actor.gd").game_s()
	entries[id] = e


static func list(dead := false) -> Array:
	## [{id, count}], the latest hit first; expired entries drop out unless you're dead (frozen).
	var now: float = preload("res://actor.gd").game_s()
	if not dead:
		for id in entries.keys():
			if now - float(entries[id].last) > KEEP_S:
				entries.erase(id)
	var out := entries.keys().map(func(id): return {id = id, count = entries[id].count, last = entries[id].last})
	out.sort_custom(func(a, b): return a.last > b.last)
	return out.map(func(e): return {id = e.id, count = e.count})


static func readout(dead := false) -> String:
	## Plain text: one "name xN" per entry.
	return ", ".join(list(dead).map(func(e): return "%s x%d" % [Content.skill_name(int(e.id)), e.count]))
