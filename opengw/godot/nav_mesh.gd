extends RefCounted
## The pathing trapezoids with their planes (paths.mesh, MAP.md "Pathing"): which trapezoid holds a point, and the
## nearest one to a point that is off the pathing. Coordinates are game x/y, the floats paths.f32 holds.

const Content := preload("res://content.gd")
const Hooks := preload("res://hooks.gd")

const BUCKET := 256.0  # game units per side of the lookup grid over trapezoid bounding boxes
var traps := PackedFloat32Array()  # 6 per trapezoid: yt, yb, xtl, xtr, xbl, xbr
var planes := PackedInt32Array()  # per trapezoid: its plane
var nb := PackedInt32Array()  # 4 per trapezoid: the neighbours on its plane (two below, two above), -1 none
var searches := 0  # A* runs so far (tests)
var flags := PackedByteArray()  # per trapezoid: CLOSED (a zone closure), SHUT (never walkable)
var mask := 3  # the flag bits that make a trapezoid unwalkable for locate, nearest, walk and route (0: ignore them)
const CLOSED := 1
const SHUT := 2
var _lab := {}  # mask -> PackedInt32Array: the connected piece (>= 1) of each trapezoid, over neighbour and portal links
var _bucket := {}  # bucket key -> PackedInt32Array of trapezoid indices
var _pt := {}  # trapezoid -> PackedInt32Array: the trapezoids its portals lead to (touching, on the other plane)
var _g := PackedFloat32Array()  # A* scratch per trapezoid, valid when _seen / _done equal _gen
var _from := PackedInt32Array()
var _ex := PackedFloat32Array()  # where the best route to the trapezoid enters it
var _ey := PackedFloat32Array()
var _seen := PackedInt32Array()
var _done := PackedInt32Array()
var _gen := 0
var _hf := PackedFloat32Array()  # the open list: a binary heap of keys and trapezoids
var _hn := PackedInt32Array()


func _init(b: PackedByteArray) -> void:
	var n := b.decode_u32(0) if b.size() >= 4 else 0
	var o := 4 + 12 * n
	var ids := PackedInt32Array()  # per trapezoid, 2 portal ids on its plane (-1 none)
	var po := []  # per portal: [plane, other plane, pair id, flags, PackedInt32Array of trapezoids]
	var pk := {}  # (plane, other plane, pair id) -> portal
	for k in n:
		var nt := b.decode_u32(4 + 12 * k)
		var np := b.decode_u32(8 + 12 * k)
		var base := planes.size()
		for i in nt:
			for j in 4:
				var v := b.decode_s32(o + 44 * i + 4 * j)
				nb.append(v if v < 0 else v + base)
			for j in 2:
				var q := b.decode_u16(o + 44 * i + 16 + 2 * j)
				ids.append(-1 if q == 0xffff else po.size() + q)
			for j in 6:
				traps.append(b.decode_float(o + 44 * i + 20 + 4 * j))
			planes.append(k)
		var l := o + 44 * nt + 9 * np  # the plane's trapezoid-index list
		for i in np:
			var r := o + 44 * nt + 9 * i
			var list := PackedInt32Array()
			for m in b.decode_u16(r):
				list.append(base + b.decode_u32(l + 4 * (b.decode_u16(r + 2) + m)))
			pk[Vector3i(k, b.decode_u16(r + 4), b.decode_u16(r + 6))] = po.size()
			po.append([k, b.decode_u16(r + 4), b.decode_u16(r + 6), b.decode_u8(r + 8), list])
		o = l + 4 * b.decode_u32(12 + 12 * k)
	for t in planes.size():
		for j in 2:
			var p = po[ids[2 * t + j]] if ids[2 * t + j] >= 0 else null
			var q = pk.get(Vector3i(p[1], p[0], p[2])) if p != null and not p[3] & 0x4 else null  # the pair, unless flag 0x4 "not used for path finding" (GWCA Pathing.h:56; MAP.md tag 9)
			for m in (po[q][4] if q != null else []):
				if _gap(t, m) < 0.01:
					var l: PackedInt32Array = _pt.get(t, PackedInt32Array())
					l.append(m)
					_pt[t] = l
	for t in planes.size():
		var r := _box(t)
		for bx in range(floori(r.position.x / BUCKET), floori(r.end.x / BUCKET) + 1):
			for by in range(floori(r.position.y / BUCKET), floori(r.end.y / BUCKET) + 1):
				var l: PackedInt32Array = _bucket.get(_key(bx, by), PackedInt32Array())
				l.append(t)
				_bucket[_key(bx, by)] = l
	flags.resize(planes.size())
	_g.resize(planes.size())
	_ex.resize(planes.size())
	_ey.resize(planes.size())
	_from.resize(planes.size())
	_seen.resize(planes.size())
	_done.resize(planes.size())


static func _key(bx: int, by: int) -> int:
	return (bx + 32768) * 65536 + by + 32768


func _box(t: int) -> Rect2:
	var i := t * 6
	var x0 := minf(minf(traps[i + 2], traps[i + 3]), minf(traps[i + 4], traps[i + 5]))
	var x1 := maxf(maxf(traps[i + 2], traps[i + 3]), maxf(traps[i + 4], traps[i + 5]))
	return Rect2(x0, traps[i + 1], x1 - x0, traps[i] - traps[i + 1])


func _corners(t: int) -> PackedVector2Array:
	var i := t * 6
	return PackedVector2Array([Vector2(traps[i + 4], traps[i + 1]), Vector2(traps[i + 5], traps[i + 1]),
			Vector2(traps[i + 3], traps[i]), Vector2(traps[i + 2], traps[i])])


func _inside(t: int, x: float, y: float) -> bool:
	var i := t * 6
	if y < traps[i + 1] or y > traps[i]:
		return false
	var f := (y - traps[i + 1]) / maxf(traps[i] - traps[i + 1], 0.001)
	return x >= lerpf(traps[i + 4], traps[i + 2], f) and x <= lerpf(traps[i + 5], traps[i + 3], f)


func locate(x: float, y: float, plane: int) -> int:
	## The trapezoid holding (x, y) on that plane (-1: any plane, the first hit), or -1.
	for t in _bucket.get(_key(floori(x / BUCKET), floori(y / BUCKET)), PackedInt32Array()):
		if (plane < 0 or planes[t] == plane) and flags[t] & mask == 0 and _inside(t, x, y):
			return t
	return -1


func nearest(x: float, y: float, plane: int, limit: float, want := 0) -> Array:
	## [trapezoid, x, y]: the nearest trapezoid within limit, and the nearest spot of it, nav_snap_inset
	## inside; [] beyond that (nav_buffer only widens the bucket ring scan). A point already on a trapezoid is returned as it is.
	## want > 0: only trapezoids of that connected piece.
	var t := locate(x, y, plane)
	if t >= 0 and (want == 0 or label(t) == want):
		return [t, x, y]
	var reach := limit + Content.knob("nav_buffer")
	var p := Vector2(x, y)
	var best := -1
	var at := Vector2.ZERO
	var bd := limit * limit
	var bx := floori(x / BUCKET)
	var by := floori(y / BUCKET)
	for r in range(0, ceili(reach / BUCKET) + 2):
		if best >= 0 and (r - 1) * BUCKET > sqrt(bd):
			break
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue  # the ring only
				for c in _bucket.get(_key(bx + dx, by + dy), PackedInt32Array()):
					if (plane >= 0 and planes[c] != plane) or flags[c] & mask != 0 or (want > 0 and label(c) != want):
						continue
					var q := _closest(c, p)
					if p.distance_squared_to(q) < bd:
						bd = p.distance_squared_to(q)
						best = c
						at = q
	if best < 0:
		return []
	var q := _inset(best, at)
	return [best, q.x, q.y]


func _inset(t: int, at: Vector2) -> Vector2:
	## at (a spot on the edge of t) moved nav_snap_inset towards the middle of t.
	var mid := Vector2.ZERO
	for q in _corners(t):
		mid += q / 4.0
	var inset := Content.knob("nav_snap_inset")
	return at + (mid - at) * minf(inset / maxf(at.distance_to(mid), 0.001), 1.0)


func _closest(t: int, p: Vector2) -> Vector2:
	var c := _corners(t)
	var best := c[0]
	for k in 4:
		var q := Geometry2D.get_closest_point_to_segment(p, c[k], c[(k + 1) % 4])
		if p.distance_squared_to(q) < p.distance_squared_to(best):
			best = q
	return best


func mark(ids: PackedInt32Array, bit: int, on := true) -> void:
	## Set (or clear) a flag bit on the trapezoids; the pieces are found again on next use.
	for t in ids:
		flags[t] = flags[t] | bit if on else flags[t] & ~bit
	_lab = {}


func centre(t: int) -> Vector2:
	var m := Vector2.ZERO
	for q in _corners(t):
		m += q / 4.0
	return m


func area(t: int) -> float:
	var i := t * 6
	return (traps[i] - traps[i + 1]) * (traps[i + 3] - traps[i + 2] + traps[i + 5] - traps[i + 4]) / 2.0


func label(t: int) -> int:
	## The connected piece (>= 1) of trapezoid t under the current mask: union over neighbour and portal links, built once
	## per mask (6,000 trapezoids, not 400,000 cells) until mark() changes a flag.
	if not _lab.has(mask):
		_lab[mask] = _pieces(mask)
	return _lab[mask][t]


func pieces() -> int:
	label(0)
	var top := 0
	for v in _lab[mask]:
		top = maxi(top, v)
	return top


func _pieces(m: int, only := PackedInt32Array()) -> PackedInt32Array:
	## Union-find over the links of the trapezoids with no flag in m (only: just those); ids 1.. by first trapezoid, 0 = not walkable.
	var up: Array = range(planes.size())  # (an Array: the lambda below edits it in place)
	var inside := PackedByteArray()
	inside.resize(planes.size())
	for t in (only if not only.is_empty() else range(planes.size())):
		inside[t] = 1 if flags[t] & m == 0 else 0
	var root := func(t: int) -> int:
		while up[t] != t:
			up[t] = up[up[t]]
			t = up[t]
		return t
	for t in planes.size():
		if inside[t] == 0:
			continue
		for n in [nb[t * 4], nb[t * 4 + 1], nb[t * 4 + 2], nb[t * 4 + 3]] + Array(_pt.get(t, PackedInt32Array())):
			if n >= 0 and inside[n] == 1:
				up[root.call(t)] = root.call(n)
	var out := PackedInt32Array()
	out.resize(planes.size())
	var ids := {}
	for t in planes.size():
		if inside[t] == 1:
			var r: int = root.call(t)
			if not ids.has(r):
				ids[r] = ids.size() + 1
			out[t] = ids[r]
	return out


func groups(only: PackedInt32Array) -> Array:
	## The trapezoids of only, split into connected pieces (links as label() uses them, flags ignored): an Array of PackedInt32Array.
	var lab := _pieces(0, only)
	var out := []
	for t in only:
		while out.size() < lab[t]:
			out.append(PackedInt32Array())
		out[lab[t] - 1].append(t)
	return out


func _gap(t: int, m: int) -> float:
	var g := INF
	for c in _corners(t):
		g = minf(g, c.distance_to(_closest(m, c)))
	for c in _corners(m):
		g = minf(g, c.distance_to(_closest(t, c)))
	return g


func _dist(t: int, p: Vector2) -> float:
	return 0.0 if _inside(t, p.x, p.y) else p.distance_to(_closest(t, p))


func _gate(t: int, n: int) -> Vector3:
	## x0, x1, y of the edge t shares with its neighbour n: the overlap of their spans on the line between them.
	var i := t * 6
	var j := n * 6
	var x0: float
	var x1: float
	var y: float
	if traps[j + 1] + traps[j] < traps[i + 1] + traps[i]:  # n below
		x0 = maxf(traps[i + 4], traps[j + 2])
		x1 = minf(traps[i + 5], traps[j + 3])
		y = traps[i + 1]
	else:
		x0 = maxf(traps[i + 2], traps[j + 4])
		x1 = minf(traps[i + 3], traps[j + 5])
		y = traps[i]
	return Vector3(x0, x1, y) if x0 <= x1 else Vector3((x0 + x1) / 2.0, (x0 + x1) / 2.0, y)


func walk(a: Vector2, ta: int, b: Vector2, cap: int, slack: float) -> bool:
	## The straight line a -> b (a in trapezoid ta) through the mesh by its real edge crossings: true when it reaches b
	## within cap crossings without leaving the pathing. The line may graze a slanted side, and a crossing may miss the next
	## trapezoid's span, by slack.
	var d := b - a
	var t := ta
	var s0 := 0.0
	for _k in cap + 1:
		var i := t * 6
		var h := maxf(traps[i] - traps[i + 1], 0.001)
		var kl := (traps[i + 2] - traps[i + 4]) / h
		var kr := (traps[i + 3] - traps[i + 5]) / h
		var fy := a.y - traps[i + 1]
		var w0 := [fy, traps[i] - a.y, a.x - traps[i + 4] - kl * fy + slack, traps[i + 5] + kr * fy - a.x + slack]  # room left to each side
		var wd := [d.y, -d.y, d.x - kl * d.y, kr * d.y - d.x]  # and how fast the line eats it
		var s := 1.0
		var side := -1
		for j in 4:
			if wd[j] < 0.0 and w0[j] / -wd[j] < s:
				s = maxf(w0[j] / -wd[j], s0)
				side = j
		if side < 0:
			return true
		if side > 1:
			return false  # leaves through a slanted side: pathing ends there
		s0 = s
		var x := a.x + d.x * s
		var up := side == 1
		var next := -1
		for k in 4:
			var n := nb[t * 4 + k]
			if n < 0 or flags[n] & mask != 0 or (traps[n * 6 + 1] + traps[n * 6] > traps[i + 1] + traps[i]) != up:
				continue
			var g := _gate(t, n)
			if x >= g.x - slack and x <= g.y + slack:
				next = n
				break
		if next < 0:
			return false
		t = next
	return false


func route(a: Vector2, ta: int, b: Vector2, tb: int) -> Dictionary:
	## A* over the trapezoids from ta (holds a) to b (in tb, or -1 off the pathing): g is the distance between crossing
	## points, h the distance from b to the candidate (nearest edge) less 0.01; portals lead to the touching trapezoids of the
	## other plane. Then the corridor of gates and its funnel. {pts, planes (of each point), ok}; b unreachable: the
	## best trapezoid by distance is the end and ok is false.
	searches += 1
	_gen += 1
	_hf.clear()
	_hn.clear()
	_seen[ta] = _gen
	_g[ta] = 0.0
	_from[ta] = -1
	_ex[ta] = a.x
	_ey[ta] = a.y
	_push(0.0, ta)
	var hook := Hooks.has("nav_cost")
	var best := ta
	var bd := INF
	var found := false
	while not _hn.is_empty():
		var t := _pop()
		if _done[t] == _gen:
			continue
		_done[t] = _gen
		if t == tb:
			found = true
			break
		var dt := _dist(t, b)
		if dt < bd:
			bd = dt
			best = t
		var e := Vector2(_ex[t], _ey[t])
		for k in 4:
			var n := nb[t * 4 + k]
			if n < 0 or _done[n] == _gen or flags[n] & mask != 0:
				continue
			var g := _gate(t, n)
			var x := g.x if e.y == b.y else clampf(e.x + (g.z - e.y) * (b.x - e.x) / (b.y - e.y), g.x, g.y)
			_relax(n, Vector2(x, g.z), t, b, hook)
		for n in _pt.get(t, PackedInt32Array()):
			if _done[n] != _gen and flags[n] & mask == 0:
				_relax(n, e if _inside(n, e.x, e.y) else _closest(n, e), t, b, hook)
	var last := tb if found else best
	var chain := PackedInt32Array()
	while last >= 0:
		chain.append(last)
		last = _from[last]
	chain.reverse()
	var ok := found
	var cap := int(Content.knob("nav_corridor_cap"))
	if chain.size() > cap:
		chain.resize(cap)  # the client's corridor ends here
		ok = false
	var end := b if ok else Vector2(_ex[chain[-1]], _ey[chain[-1]])
	if not found and chain[-1] == best:
		end = b if _inside(best, b.x, b.y) else _inset(best, _closest(best, b))
	var pts := PackedVector2Array()
	var pl := PackedInt32Array()
	var l := PackedVector2Array([a])
	var r := PackedVector2Array([a])
	for k in range(1, chain.size()):
		var p := chain[k - 1]
		var n := chain[k]
		if planes[n] != planes[p]:  # a portal: the path passes one point, and the next stretch is on the other plane
			var c := Vector2(_ex[n], _ey[n])
			l.append(c)
			r.append(c)
			_funnel(l, r, pts, pl, planes[p])
			pl[-1] = planes[n]
			l = PackedVector2Array([c])
			r = PackedVector2Array([c])
		else:
			var g := _gate(p, n)
			var down := traps[n * 6] + traps[n * 6 + 1] < traps[p * 6] + traps[p * 6 + 1] or (traps[n * 6] + traps[n * 6 + 1] == traps[p * 6] + traps[p * 6 + 1] and l[-1].x > r[-1].x)  # (a flat strip keeps the gate before's side: its own two ends tell nothing)
			l.append(Vector2(g.y if down else g.x, g.z))  # left and right as one walks through
			r.append(Vector2(g.x if down else g.y, g.z))
	l.append(end)
	r.append(end)
	_funnel(l, r, pts, pl, planes[chain[-1]])
	return {pts = pts, planes = pl, ok = ok}


func _relax(n: int, c: Vector2, t: int, b: Vector2, hook: bool) -> void:
	var step := c.distance_to(Vector2(_ex[t], _ey[t]))
	if hook:
		step = Hooks.ask("nav_cost", [t, n, step], step)
	var g := _g[t] + step
	if _seen[n] == _gen and g >= _g[n]:
		return
	_seen[n] = _gen
	_g[n] = g
	_from[n] = t
	_ex[n] = c.x
	_ey[n] = c.y
	_push(g + maxf(_dist(n, b) - 0.01, 0.0), n)


func _push(f: float, n: int) -> void:
	var i := _hn.size()
	_hf.append(f)
	_hn.append(n)
	while i > 0 and _hf[(i - 1) / 2] > f:
		_hf[i] = _hf[(i - 1) / 2]
		_hn[i] = _hn[(i - 1) / 2]
		i = (i - 1) / 2
	_hf[i] = f
	_hn[i] = n


func _pop() -> int:
	var top := _hn[0]
	var f := _hf[-1]
	var n := _hn[-1]
	_hf.resize(_hf.size() - 1)
	_hn.resize(_hn.size() - 1)
	var size := _hn.size()
	var i := 0
	while size > 0:
		var c := 2 * i + 1
		if c >= size:
			break
		if c + 1 < size and _hf[c + 1] < _hf[c]:
			c += 1
		if _hf[c] >= f:
			break
		_hf[i] = _hf[c]
		_hn[i] = _hn[c]
		i = c
	if size > 0:
		_hf[i] = f
		_hn[i] = n
	return top


static func _funnel(l: PackedVector2Array, r: PackedVector2Array, pts: PackedVector2Array, pl: PackedInt32Array, plane: int) -> void:
	## The string pull over the gates (left and right ends as one walks through): the turn points and the end, appended to pts.
	var apex := l[0]
	var left := apex
	var right := apex
	var li := 0
	var ri := 0
	var i := 1
	while i < l.size():
		if (right - apex).cross(r[i] - apex) >= 0.0:
			if apex == right or (left - apex).cross(r[i] - apex) < 0.0:
				right = r[i]
				ri = i
			else:  # the right end crossed the left: the left end is a turn
				pts.append(left)
				pl.append(plane)
				apex = left
				right = apex
				ri = li
				i = li + 1
				continue
		if (left - apex).cross(l[i] - apex) <= 0.0:
			if apex == left or (right - apex).cross(l[i] - apex) > 0.0:
				left = l[i]
				li = i
			else:
				pts.append(right)
				pl.append(plane)
				apex = right
				left = apex
				li = ri
				i = ri + 1
				continue
		i += 1
	pts.append(l[-1])
	pl.append(plane)
