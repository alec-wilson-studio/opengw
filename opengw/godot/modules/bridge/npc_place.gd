extends RefCounted
## Where a bridge-only npc stands (fix, rev's 163 take: the skill trainer behind a wall, the merchant off the ground): the point
## nearest the row's offset from the arrival that the pathing walks to from the arrival, on the arrival's own piece (GenFoes.region, the 147
## arrival fix's test), by a route no longer than ROUTE_STRETCH x the straight distance + ROUTE_SLACK (no detour round a wall), ending on it,
## and within `near` of the arrival (rev's 148 take: the client does not walk the player up to a clicked npc, so the window opens only in range).
## Rings of STEP game units out from the wanted point, up to REACH; the arrival itself when none holds. One helper for every such npc.
## The standing heroes (hero_pick.gd) also keep a gap from the spots already taken.

const Game := preload("res://game.gd")
const GenFoes := preload("res://modules/foes/gen_foes.gd")
const STEP := 50.0
const REACH := 2000.0
const ROUTE_STRETCH := 1.5
const ROUTE_SLACK := 300.0
const END_NEAR := 50.0


static func route_length(from: Vector3, path: PackedVector3Array) -> float:
	## The game-unit length of a nav path from `from` (its waypoints don't hold the start).
	var out := 0.0
	var last := Game.to_ref(from)
	for p in path:
		out += Game.to_ref(p).distance_to(last)
		last = Game.to_ref(p)
	return out


static func fits(start: Vector3, at: Vector2, near := INF) -> bool:
	var w := Game.to_world(at.x, at.y, -start.y / Game.SCALE)
	var home := GenFoes.region(start)
	if Game.to_ref(start).distance_to(at) > near:
		return false
	if home < 1 or GenFoes.region(w) != home or Game.nav == null:
		return false
	var path: PackedVector3Array = Game.nav.path(start, w)
	return not path.is_empty() and Game.to_ref(path[-1]).distance_to(at) <= END_NEAR \
		and route_length(start, path) <= ROUTE_STRETCH * Game.to_ref(start).distance_to(at) + ROUTE_SLACK


static func spot(start: Vector3, offset: Vector2, near := INF, taken: Array = [], gap := 0.0) -> Vector2:
	## taken, gap (cs/city: several npcs of one row): spots already held; the point is at least gap from each.
	var want := Game.to_ref(start) + offset
	var r := 0.0
	while r <= REACH:
		var n := maxi(1, int(r / 25.0))
		for k in n:
			var c := want + Vector2(r, 0.0).rotated(TAU * k / n)
			if fits(start, c, near) and taken.all(func(p): return c.distance_to(p) >= gap):
				return c
		r += STEP
	return Game.to_ref(start)
