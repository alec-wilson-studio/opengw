extends SceneTree
## The alforged run rules (modules/alforged/alforged.gd) on the five row tables, headless, no game window:
##   godot --headless --audio-driver Dummy --path godot --script res://tests/alforged_test.gd
## Budget draws, modifier packages, counters and unlocks, vault buy and refund, offers and rerolls.

const A := preload("res://modules/alforged/alforged.gd")
var _fails := 0


func _check(name: String, ok: bool) -> void:
	print("alforged test: %s %s" % ["ok  " if ok else "FAIL", name])
	if not ok:
		_fails += 1


func _cost(picks: Array) -> int:
	return picks.reduce(func(a, r): return a + int(r.cost), 0)


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var w := A.table("waves")
	var worst := 0
	var spent_ok := true
	for budget in range(0, 61):
		for boss in [false, true]:
			for i in 40:
				var p := A.draw_waves(w, budget, boss, rng)
				var cap: int = budget / w.boss_divisor if boss else budget
				worst = maxi(worst, _cost(p) - cap)
				spent_ok = spent_ok and p.size() <= w.pick_cap
	_check("waves: a budget of N always yields total cost <= N (boss: N / boss_divisor)", worst <= 0)
	var cheap := {"pick_cap": 4, "boss_divisor": 2, "rows": [{"id": "c", "foe": "1", "count": 1, "cost": 1}]}
	_check("waves: the pick cap holds", A.draw_waves(cheap, 100, false, rng).size() == 4 and spent_ok)
	_check("waves: an empty pool yields nothing", A.draw_waves({"pick_cap": 4, "boss_divisor": 2, "rows": []}, 100, false, rng).is_empty())
	_check("waves: a budget under the cheapest cost yields nothing", A.draw_waves(w, 2, false, rng).is_empty())
	_check("waves: a budget that fits one group's cost exactly can spend it all", _cost(A.draw_waves({"pick_cap": 4, "boss_divisor": 2, "rows": [{"id": "d", "foe": "1", "count": 1, "cost": 5}]}, 10, false, rng)) == 10)
	_check("waves: the boss budget is half", A.draw_waves({"pick_cap": 9, "boss_divisor": 2, "rows": [{"id": "d", "foe": "1", "count": 1, "cost": 5}]}, 10, true, rng).size() == 1)

	var m: Array = A.table("modifiers").rows
	var base := {"creature_speed": 300, "run_speed": 288, "calm_time": 10.0}
	var changed := true
	var named_only := true
	for row in m:
		var out := A.apply_modifier(row, base)
		for k in base:
			changed = changed and out.has(k)  # every base key survives
			named_only = named_only and (row.knobs.has(k) or out.get(k) == base[k])  # an unnamed key keeps its value
		for k in out:
			named_only = named_only and (base.has(k) or row.knobs.has(k))  # no key appears that is neither base nor named
		for k in row.knobs:
			changed = changed and out.get(k) == row.knobs[k]
		named_only = named_only and base.creature_speed == 300 and base.size() == 3  # the input dict is not touched
	_check("modifiers: loading a modifier changes the named knobs", changed)
	_check("modifiers: and nothing else", named_only)
	_check("modifiers: stacked rewards multiply", is_equal_approx(A.reward_multiplier([m[0], m[2]]), m[0].reward_multiplier * m[2].reward_multiplier) and A.reward_multiplier([]) == 1.0)

	var u: Array = A.table("counters").rows
	_check("counters: nothing is unlocked at zero", A.unlocked(u, {}, []).is_empty())
	_check("counters: a counter crossing its threshold unlocks exactly the rows that name it", A.unlocked(u, {"kills_161": 9}, []).is_empty() and A.unlocked(u, {"kills_161": 10}, []) == ["u_first_blood"])
	_check("counters: requires_all waits for every requirement", A.unlocked(u, {"kills_163": 25}, []).is_empty() and A.unlocked(u, {"kills_163": 25, "zones_cleared": 1}, []) == ["u_pack_hunter"])
	_check("counters: requires_all false takes any one", A.unlocked(u, {"bosses": 1}, []) == ["u_survivor"])
	_check("counters: an unlock already held is not given again", A.unlocked(u, {"kills_161": 99}, ["u_first_blood"]).is_empty())

	var v: Array = A.table("vault").rows
	var st := {"coins": 1000, "levels": {}, "spent": {}}
	var paid := []
	for i in 3:
		var before: int = st.coins
		_check("vault: level %d bought" % (i + 1), A.buy(v, st, "v_health"))
		paid.append(before - st.coins)
	_check("vault: the cost array is honoured, level by level", paid == v[0].costs.map(func(c): return int(c)))
	var coins: int = st.coins
	_check("vault: max level caps", not A.buy(v, st, "v_health") and st.coins == coins and st.levels.v_health == 3)
	_check("vault: value is per level", is_equal_approx(A.vault_value(v, st, "v_health"), 30.0))
	A.refund(st, "v_health")
	_check("vault: a refund returns the full spend", st.coins == 1000 and not st.levels.has("v_health") and A.vault_value(v, st, "v_health") == 0.0)
	var poor := {"coins": 10, "levels": {}, "spent": {}}
	_check("vault: too few coins buys nothing", not A.buy(v, poor, "v_health") and poor.coins == 10 and poor.levels.is_empty())

	var o := A.table("offers")
	var tally := {}
	var held := {}
	var over := false
	for i in 300:
		for id in A.offer(o, ["offer_pack", "offer_veteran"], held, "rare", rng):
			held[id] = held.get(id, 0) + 1
			over = over or held[id] > o.rows.filter(func(r): return r.id == id)[0].max_quantity
	_check("offers: never exceeds max_quantity", not over and held.size() > 0)
	var draw := A.offer(o, [], {}, "common", rng)
	_check("offers: a draw is three distinct rows", draw.size() == 3 and draw.size() == draw.filter(func(i): return draw.count(i) == 1).size())
	var common := 0
	var rare := 0
	for i in 600:
		common += A.offer({"draw": 1, "pool": ["o_lucky", "o_sharp"], "growth": [], "rows": o.rows}, [], {}, "common", rng).count("o_lucky")
		rare += A.offer({"draw": 1, "pool": ["o_lucky", "o_sharp"], "growth": [], "rows": o.rows}, [], {}, "rare", rng).count("o_lucky")
	_check("offers: weights change the draw (o_lucky: %d of 600 common, %d rare)" % [common, rare], rare > common * 2)
	var none := true
	for i in 100:
		none = none and not "o_veteran" in A.offer(o, ["offer_veteran"], {}, "common", rng)
	_check("offers: a weight of 0 is never drawn", none)
	var with_pack := 0
	var without := 0
	for i in 200:
		with_pack += A.offer(o, ["offer_pack"], {}, "rare", rng).count("o_pack")
		without += A.offer(o, [], {}, "rare", rng).count("o_pack")
	_check("offers: a draw uses the grown pool (o_pack: %d of 200 with its unlock, %d without)" % [with_pack, without], with_pack > 0 and without == 0)
	_check("offers: the pool grows when the named unlock lands", A.pool(o, []) == o.pool and "o_pack" in A.pool(o, ["offer_pack"]) and not "o_veteran" in A.pool(o, ["offer_pack"]))
	var rs := {"rerolls": 2}
	_check("offers: rerolls draw anew and run out", A.reroll(o, rs, [], {}, "common", rng).size() == 3 and A.reroll(o, rs, [], {}, "common", rng).size() == 3 and A.reroll(o, rs, [], {}, "common", rng).is_empty() and rs.rerolls == 0)
	var hunt: Dictionary = A.table("hunt_146")
	var fx: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/hunt_schedules.json")).wave_settings
	for f in fx:
		var row: Dictionary = hunt.settings.filter(func(r): return r.setting == f.setting and int(r.party) == int(f.party))[0].merged({ramp_s = hunt.ramp_s})
		var gen: Array = A.hunt_schedule(row, float(hunt.ramp_s))
		var at_ok: bool = gen.size() == f.schedule.size()
		var foes_ok: bool = at_ok
		var hworst := 0.0
		if at_ok:
			for i in gen.size():
				hworst = maxf(hworst, absf(float(gen[i].at) - float(f.schedule[i].at_s)))
				foes_ok = foes_ok and (int(gen[i].size) == int(f.schedule[i].foes) or absf(float(f.schedule[i].at_s) - float(row.late_from) * float(hunt.ramp_s)) <= 3.0)  # a wave on the late_from edge may fall either side
		_check("hunt: %s party %d: the generator gives the fixture's %d waves, every size exact (the late_from edge either side), every time within 6 s (the sheet's gaps are rounded by hand: the time rule drifts 5.3 s at most) (%d waves, hworst %.1f s)" % [f.setting, int(f.party), f.schedule.size(), gen.size(), hworst], at_ok and foes_ok and hworst <= 6.0)
	var intended: Array = A.hunt_schedule(hunt.settings.filter(func(r): return r.setting == "intended" and int(r.party) == 2)[0].merged({ramp_s = hunt.ramp_s}), 435.0)
	_check("hunt: intended, party 2: 14 waves, 34 foes, size 3 from the wave at 272 s", intended.size() == 14 and intended.reduce(func(a, w): return a + int(w.size), 0) == 34 and intended.filter(func(w): return int(w.size) == 3)[0].at > 265.0)
	var pr := RandomNumberGenerator.new()
	pr.seed = 5
	var roles_ok := true
	for n in range(1, 40):
		var who: Array = A.hunt_pick(hunt, n, 2, n > 8, pr)
		roles_ok = roles_ok and who.size() == (3 if n > 8 else 2) and who.count(648) <= 1 and (n >= 3 or not 648 in who) and not 651 in who
	_check("hunt: a wave's creatures follow its encounter row (1 melee + 1 ranged, then 2 + 1), the fire caster not before wave 3 and at most one, no healer (Q6)", roles_ok)
	_check("hunt: no encounter row for a party of 3 yields nothing", A.hunt_pick(hunt, 1, 3, false, pr).is_empty())
	print("alforged test: %d failed" % _fails)
	quit(1 if _fails else 0)
