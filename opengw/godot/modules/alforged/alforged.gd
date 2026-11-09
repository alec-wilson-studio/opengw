## Alforged run rules (modules/alforged, package, no core hook): five row tables in this folder and one function each.
## Pure: rows and a RandomNumberGenerator in, results out; nothing here reads the game, a knob or the scene.
## waves.json, modifiers.json, counters.json, vault.json, offers.json; tests/alforged_test.gd checks them headless.

static func table(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://modules/alforged/%s.json" % name))


static func draw_waves(t: Dictionary, budget: int, boss: bool, rng: RandomNumberGenerator) -> Array:
	## Wave rows drawn at random while one fits the budget left (a boss stage holds budget / boss_divisor), at most pick_cap picks.
	var left := budget / int(t.boss_divisor) if boss else budget
	var picks := []
	while picks.size() < int(t.pick_cap):
		var fits: Array = t.rows.filter(func(r): return int(r.cost) <= left)
		if fits.is_empty():
			break
		var r: Dictionary = fits[rng.randi() % fits.size()]
		left -= int(r.cost)
		picks.append(r)
	return picks


static func hunt_gap(row: Dictionary, t: float) -> float:
	## B2-4: the gap to the next wave at stage time t: row gap_start_s to gap_end_s over ramp_s (the caller puts the table's ramp_s into the row), then the last gap.
	return lerpf(float(row.gap_start_s), float(row.gap_end_s), minf(t / float(row.ramp_s), 1.0))


static func hunt_size(row: Dictionary, t: float) -> int:
	## B2-4: members in the wave born at stage time t (the late size from late_from of ramp_s on, and after).
	return int(row.wave_size_late) if t / float(row.ramp_s) >= float(row.late_from) else int(row.wave_size)


static func hunt_schedule(row: Dictionary, until_s: float) -> Array:
	## B2-4: [{n (1 on), at (s), size}] for every wave born before until_s: t_(n+1) = t_n + gap, and the breather after every breather_every-th wave.
	var out := []
	var at := 0.0
	var n := 1
	while at < until_s:
		out.append({n = n, at = at, size = hunt_size(row, at)})
		at += hunt_gap(row, at) + (float(row.breather_s) if n % int(row.breather_every) == 0 else 0.0)
		n += 1
	return out


static func hunt_pick(t: Dictionary, n: int, party: int, late: bool, rng: RandomNumberGenerator) -> Array:
	## B2-4: the creatures of wave n: the encounter row of this party size and early or late that is on, each member's role drawn from the table's creatures for it
	## (a creature with min_wave waits for that wave, with max_per_wave takes at most that many). [] when no row fits.
	var rows: Array = t.encounters.filter(func(r): return bool(r.on) and int(r.party) == party and bool(r.late) == late)
	if rows.is_empty():
		return []
	var out := []
	for role in rows[0].members:
		var pool: Array = t.roles[role].filter(func(c): return n >= int(c.get("min_wave", 0)) and out.count(int(c.foe)) < int(c.get("max_per_wave", 99)))
		out.append(int(pool[rng.randi() % pool.size()].foe))
	return out


static func apply_modifier(row: Dictionary, overrides: Dictionary) -> Dictionary:
	## The overrides with the modifier's knobs set; no other key changes.
	return overrides.merged(row.knobs, true)


static func reward_multiplier(rows: Array) -> float:
	return rows.reduce(func(a, r): return a * float(r.reward_multiplier), 1.0)


static func unlocked(rows: Array, counts: Dictionary, have: Array) -> Array:
	## Ids of the unlock rows not in `have` whose requirements hold on the counts (all of them, or any when requires_all is false).
	return rows.filter(func(u):
		if u.id in have:
			return false
		var met: Array = u.requirements.map(func(q): return q.kind == "STAT_AT_LEAST" and int(counts.get(q.key, 0)) >= int(q.amount))
		return not met.is_empty() and (met.all(func(m): return m) if u.requires_all else met.any(func(m): return m))).map(func(u): return u.id)


static func buy(rows: Array, st: Dictionary, id: String) -> bool:
	## st = {coins, levels {id: n}, spent {id: n}}. Buys the next level when one is left and the coins cover its cost.
	var r: Dictionary = rows.filter(func(x): return x.id == id)[0]
	var lv: int = st.levels.get(id, 0)
	if lv >= int(r.max_level) or st.coins < int(r.costs[lv]):
		return false
	st.coins -= int(r.costs[lv])
	st.spent[id] = st.spent.get(id, 0) + int(r.costs[lv])
	st.levels[id] = lv + 1
	return true


static func refund(st: Dictionary, id: String) -> void:
	## Every level of the row back, the full spend returned.
	st.coins += st.spent.get(id, 0)
	st.spent.erase(id)
	st.levels.erase(id)


static func vault_value(rows: Array, st: Dictionary, id: String) -> float:
	var r: Dictionary = rows.filter(func(x): return x.id == id)[0]
	return float(r.value_per_level) * st.levels.get(id, 0)


static func pool(t: Dictionary, have: Array) -> Array:
	## The starting ids plus those each growth entry adds once its unlock is in `have`.
	var out: Array = t.pool.duplicate()
	for g in t.growth:
		if g.unlock in have:
			out.append_array(g.add)
	return out


static func offer(t: Dictionary, have: Array, owned: Dictionary, tier: String, rng: RandomNumberGenerator) -> Array:
	## Up to `draw` distinct pool rows by weight at the tier, none at max_quantity, none of weight 0.
	var ids := pool(t, have)
	var cand: Array = t.rows.filter(func(r): return r.id in ids and owned.get(r.id, 0) < int(r.max_quantity) and float(r.weights.get(tier, 0)) > 0.0)
	var out := []
	while out.size() < int(t.draw) and not cand.is_empty():
		var total := 0.0
		for r in cand:
			total += float(r.weights[tier])
		var x := rng.randf() * total
		var k := 0
		while k < cand.size() - 1 and x >= float(cand[k].weights[tier]):
			x -= float(cand[k].weights[tier])
			k += 1
		out.append(cand[k].id)
		cand.remove_at(k)
	return out


static func reroll(t: Dictionary, st: Dictionary, have: Array, owned: Dictionary, tier: String, rng: RandomNumberGenerator) -> Array:
	## A new offer for one reroll of st.rerolls; the old offer stands ([]) when none is left.
	if st.rerolls <= 0:
		return []
	st.rerolls -= 1
	return offer(t, have, owned, tier, rng)
