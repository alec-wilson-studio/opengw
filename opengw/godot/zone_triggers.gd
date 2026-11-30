extends RefCounted
## Shared 2D zone trigger / volume registry (circle and axis-aligned box volumes in game XY).
## Data-driven and entity-agnostic: tracks inside-sets per (volume_id, entity_key) across poll() calls
## and dispatches on_enter / on_stay / on_exit callbacks without reading any global player singleton.

var _volumes := {}  # volume_id -> {id, shape, tag, meta, ...}
var _inside := {}   # volume_id -> {entity_key -> entity}


func add_circle(id, center_xy: Vector2, radius: float, tag := "", meta := {}) -> void:
	## Register or update a circle volume centered at center_xy with the given radius.
	var r := maxf(0.0, radius)
	_volumes[id] = {
		id = id,
		shape = "circle",
		center = center_xy,
		radius = r,
		radius_sq = r * r,
		tag = tag,
		meta = meta,
	}
	if not _inside.has(id):
		_inside[id] = {}


func add_box(id, rect: Rect2, tag := "", meta := {}) -> void:
	## Register or update an axis-aligned box volume (normalized via rect.abs()).
	_volumes[id] = {
		id = id,
		shape = "box",
		rect = rect.abs(),
		tag = tag,
		meta = meta,
	}
	if not _inside.has(id):
		_inside[id] = {}


func remove(id) -> void:
	## Remove a volume and its tracked inside-set.
	_volumes.erase(id)
	_inside.erase(id)


func clear() -> void:
	## Remove all volumes and clear all tracked inside-sets.
	_volumes.clear()
	_inside.clear()


func has(id) -> bool:
	return _volumes.has(id)


func size() -> int:
	return _volumes.size()


func get_volume(id) -> Dictionary:
	return _volumes.get(id, {})


func contains(id, pos: Vector2) -> bool:
	## True when volume id exists and pos lies inside (or on the boundary of) it.
	if not _volumes.has(id):
		return false
	return _hit(_volumes[id], pos)


func matching(pos: Vector2, tag := "") -> Array:
	## Return all volume dictionaries containing pos (filtered by tag when tag is non-empty).
	var out := []
	for v in _volumes.values():
		if tag != "" and v.tag != tag:
			continue
		if _hit(v, pos):
			out.append(v)
	return out


func is_inside(id, entity, key_fn := Callable()) -> bool:
	## True if entity was inside volume id on the most recent poll().
	if entity == null or (entity is Object and not is_instance_valid(entity)):
		return false
	var prev: Dictionary = _inside.get(id, {})
	if prev.is_empty():
		return false
	return prev.has(_entity_key(entity, key_fn))


func poll(entities: Array, pos_fn: Callable, callbacks: Dictionary = {}, tag := "", key_fn := Callable()) -> void:
	## Evaluate all volumes (or those matching tag) against entities, updating inside-sets and firing
	## callbacks.on_enter(vol, entity), callbacks.on_stay(vol, entity), and callbacks.on_exit(vol, entity).
	var live := {}   # entity_key -> [entity, pos]
	var order := []  # entity_key in input order
	for e in entities:
		if e == null or (e is Object and not is_instance_valid(e)):
			continue
		var k = _entity_key(e, key_fn)
		if live.has(k):
			continue
		var p: Vector2 = pos_fn.call(e)
		live[k] = [e, p]
		order.append(k)

	var on_enter: Callable = callbacks.get("on_enter", Callable())
	var on_stay: Callable = callbacks.get("on_stay", Callable())
	var on_exit: Callable = callbacks.get("on_exit", Callable())

	for vid in _volumes.keys():
		if not _volumes.has(vid):
			continue
		var v: Dictionary = _volumes[vid]
		if tag != "" and v.tag != tag:
			continue
		var prev: Dictionary = _inside.get(vid, {})
		var now_in := {}
		var entered := []
		var stayed := []
		for k in order:
			var pair: Array = live[k]
			var ent = pair[0]
			if ent is Object and not is_instance_valid(ent):
				continue
			if _hit(v, pair[1]):
				now_in[k] = ent
				if prev.has(k):
					stayed.append(ent)
				else:
					entered.append(ent)
		var exited := []
		for k in prev.keys():
			if not now_in.has(k):
				var old = prev[k]
				if old != null and not (old is Object and not is_instance_valid(old)):
					exited.append(old)
		_inside[vid] = now_in
		if on_enter.is_valid():
			for e in entered:
				if not _volumes.has(vid):
					break
				if not (e is Object and not is_instance_valid(e)):
					on_enter.call(v, e)
		if on_stay.is_valid():
			for e in stayed:
				if not _volumes.has(vid):
					break
				if not (e is Object and not is_instance_valid(e)):
					on_stay.call(v, e)
		if on_exit.is_valid():
			for e in exited:
				if not _volumes.has(vid):
					break
				if not (e is Object and not is_instance_valid(e)):
					on_exit.call(v, e)


static func _entity_key(entity, key_fn: Callable):
	if key_fn.is_valid():
		return key_fn.call(entity)
	if entity is Object:
		return entity.get_instance_id()
	return entity


static func _hit(v: Dictionary, pos: Vector2) -> bool:
	if v.shape == "circle":
		return pos.distance_squared_to(v.center) <= v.radius_sq
	if v.shape == "box":
		var r: Rect2 = v.rect
		return pos.x >= r.position.x and pos.x <= r.end.x and pos.y >= r.position.y and pos.y <= r.end.y
	return false
