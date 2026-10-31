## BU-1 (wiki "Bundle", "Item spell"): a held item. An item spell puts its ashes in the caster's hands for the skill's
## duration (desc_rules item); while held, its held effects apply, and the holder's weapons are disabled (no attacks,
## no attack skills, no off-hand benefits). One bundle at a time. It drops, and its drop effect happens at once, when
## its time is up, the holder dies, casts another item spell, switches weapon sets, or uses Drop item (keys.gd
## drop_bundle); a dropped item spell bundle is gone. Ashes don't slow the holder (only some other bundles do).
## The held spec lives on the holder (meta "bundle": {id, rank, token}); its held boosts are keyed by the skill id, so
## dropping it ends them (effects.end_skill).

const Fx := preload("res://fx.gd")  # FX-1
const Desc := preload("res://desc_rules.gd")
const Defs := preload("res://skill_defs.gd")


static func holding(who) -> bool:
	return who != null and is_instance_valid(who) and who.has_meta("bundle")


static func held_id(who) -> int:
	return int(who.get_meta("bundle").id) if holding(who) else 0


static func hold(who, sk: Dictionary, rank: int, secs: float) -> void:
	## The item spell sk's ashes, for secs. Another one already held drops first ("casts another item spell").
	if holding(who):
		drop(who, "another item spell")
	var id := int(sk.id)
	var token := randi()
	who.set_meta("bundle", {id = id, rank = rank, token = token})
	var r: Dictionary = Defs.rule(id).get("item", {})
	var v := func(k: String) -> int: return Desc.value(id, int(r[k]), rank) if r.has(k) else 0
	var fx = who.effects
	if r.has("armor"):
		fx.boost("armor", id, float(v.call("armor")), secs)
	if r.has("max_health"):
		fx.boost("health", id, float(v.call("max_health")), secs)
	if r.has("max_energy"):
		fx.boost("bundle_energy", id, float(v.call("max_energy")), secs)
	if r.has("cost"):  # BU-2 Attuned, Anguished: a cost change while held (cost_mod.gd; the drop removes it)
		var c: Dictionary = r.cost
		preload("res://cost_mod.gd").add(who, id, {kind = c.kind, pct = Desc.value(id, int(c.pct), rank) if c.has("pct") else 0,
			less = Desc.value(id, int(c.less), rank) if c.has("less") else 0}, secs)
	if r.has("regen_per"):  # BU-2 Resilient Was Xiko: +pips per hex or condition on you, refreshed each second
		var per: int = v.call("regen_per")
		var tick := Timer.new()
		tick.wait_time = 1.0
		tick.autostart = true
		tick.timeout.connect(func():
			if not (holding(who) and int(who.get_meta("bundle").token) == token):
				tick.queue_free()
				return
			_xiko(who, id, per))
		who.add_child(tick)
		_xiko(who, id, per)
	var t := Timer.new()
	t.one_shot = true
	t.autostart = true
	t.wait_time = maxf(secs, 0.01)
	t.timeout.connect(func():
		t.queue_free()
		if holding(who) and int(who.get_meta("bundle").token) == token:
			drop(who, "its time is up"))
	who.add_child(t)
	print("opengw skills: %s holds %s's bundle for %.0f s (%s)" % [_who(who), sk.get("name", "?"), secs, r])


static func _xiko(who, id: int, per: int) -> void:
	var fx = who.effects
	var n: int = fx.conditions.size() + fx.sources.keys().filter(func(k): return k is int and k != id and int(fx.sources[k]) < 0).size()
	if not fx.sources.has(id):  # EF-2: starts once, at pickup (the each-second tick only refreshes it; a drop erases it)
		preload("res://generic_skill.gd").start_effect(who, id, null)
	fx.sources[id] = mini(10, per * n)


static func held(who) -> Dictionary:
	## BU-2: the held item's rules ({} when nothing is held), for the hooks below.
	return Defs.rule(held_id(who)).get("item", {}) if holding(who) else {}


static func steady(who) -> bool:
	return held(who).get("steady", false)  # Tranquil Was Tanasen: can't be interrupted


static func pen(who, sk: Dictionary) -> float:
	## Cruel / Destructive: Ritualist skills' armor penetration while held (0..1).
	var it := held(who)
	if not it.has("pen") or int(sk.get("profession", 0)) != 8:
		return 0.0
	return Desc.value(held_id(who), int(it.pen), int(who.get_meta("bundle").rank)) / 100.0


static func hit_cap(who, amount: int) -> int:
	## Defiant Was Xinrae: no more than N% of max health from a single hit while held.
	var it := held(who)
	if not it.has("hit_cap"):
		return amount
	var cap := roundi(int(who.max_health) * Desc.value(held_id(who), int(it.hit_cap), int(who.get_meta("bundle").rank)) / 100.0)
	if amount > cap:
		print("opengw combat: %s: a %d hit is held to %d (Defiant Was Xinrae)" % [_who(who), amount, cap])
	return mini(amount, cap)


static func struck(who, by) -> void:
	## Vengeful Was Khanhei: a foe's attack hits the holder: steal from that foe.
	var it := held(who)
	if not it.has("steal_struck") or by == null or not is_instance_valid(by) or not by.alive():
		return
	var n: int = mini(Desc.value(held_id(who), int(it.steal_struck), int(who.get_meta("bundle").rank)), int(by.health))
	Fx.damage(by, n, who)
	who.health = mini(int(who.health) + n, int(who.max_health))
	print("opengw combat: %s steals %d health from %s (Vengeful Was Khanhei)" % [_who(who), n, _who(by)])


static func max_energy(who) -> float:
	## Held max energy (Mighty Was Vorizun), for energy_cap.
	var fx = who.get("effects") if who != null and is_instance_valid(who) else null
	if fx == null:
		return 0.0
	var n := 0.0
	for id in fx.boosts.get("bundle_energy", {}):
		n += float(fx.boosts.bundle_energy[id][0])
	return n


static func drop(who, why: String) -> void:
	## Drops the held bundle: its held effects end, its drop effect happens now (wiki "Bundle": no delay).
	if not holding(who):
		return
	var b: Dictionary = who.get_meta("bundle")
	who.remove_meta("bundle")
	var id := int(b.id)
	var rank := int(b.rank)
	Fx.end_effect(who, id)
	preload("res://cost_mod.gd").remove(who, id)  # BU-2
	var r: Dictionary = Defs.rule(id).get("item", {})
	var v := func(k: String) -> int: return Desc.value(id, int(r[k]), rank) if r.has(k) else 0
	var name := Content.skill_name(id)
	print("opengw skills: %s drops %s's bundle (%s)" % [_who(who), name, why])
	var d: Dictionary = r.get("drop", {})
	if not who.alive() and not d.has("res_party"):
		return  # dying drops it; its drop effect on a dead holder: none of these apply (but Lively Was Naomei's, below)
	if d.get("recharge_rit_hexes", false) and who.get("_recharge") != null:  # BU-2 Anguished: all your Ritualist hexes
		for sid in who._recharge.keys():
			var s2: Dictionary = preload("res://skills.gd").skill(int(sid))
			if int(s2.get("type", -1)) in [4, 8] and int(s2.get("profession", 0)) == 8:
				who._recharge[sid] = 0.0
		print("opengw skills: %s: drop: your Ritualist hexes are recharged" % name)
	if d.has("res_party"):  # BU-2 Lively Was Naomei: 3 s after the drop (wiki "Bundle" and its page's notes), the dead party in the area;
		# BU-3 (its notes): a holder who dies drops it and is resurrected too (the holder is in that dead party)
		var pct: int = Desc.value(id, int(d.res_party), rank)
		if not who.alive() and _party(who).filter(func(m): return m != who).is_empty():
			print("opengw skills: %s: the holder was the last one standing: the party wipes (its page's notes), no resurrection" % name)
			return
		var at: Vector3 = who.global_position
		who.get_tree().create_timer(3.0).timeout.connect(func():
			var reach := Content.range_in("in_the_area", 312.0)
			var n := 0
			for m in preload("res://generic_skill.gd").party_of(who):
				if is_instance_valid(m) and not m.alive() and (m.get("hostile") == true) == (who.get("hostile") == true) \
						and Game.to_ref(m.global_position).distance_to(Game.to_ref(at)) <= reach:
					m.revive(maxi(1, roundi(int(m.max_health) * pct / 100.0)))
					if m.get("max_energy") != null:
						m.energy = 0.0
					elif m.has_node("Skills"):
						m.get_node("Skills").energy = 0.0
					n += 1
			print("opengw skills: %s: drop: %d party member(s) resurrected with %d%% health, no energy" % [name, n, pct]))
	if not who.alive():
		return  # BU-3: a dead holder's other drop effects don't apply
	if d.has("heal_self"):
		var n: int = Desc.value(id, int(d.heal_self), rank)
		who.health = mini(who.health + n, who.max_health)
		print("opengw skills: %s: drop: %s gains %d health" % [name, _who(who), n])
	if d.has("heal_party"):
		var n2: int = Desc.value(id, int(d.heal_party), rank)
		for m in _party(who):
			m.health = mini(m.health + n2, m.max_health)
		print("opengw skills: %s: drop: the party is healed for %d" % [name, n2])
	if d.has("cure_self"):
		var c: int = Desc.value(id, int(d.cure_self), rank)
		for cid in who.effects.conditions.keys().slice(0, c):
			who.effects.remove_condition(cid)
		print("opengw skills: %s: drop: %s loses up to %d condition(s)" % [name, _who(who), c])
	if d.has("foes"):  # struck / blinded / stolen from: the foes nearby or in the area
		var reach := Content.range_in(String(d.foes.area), 240.0)
		var hit := 0
		for o in who.get_tree().get_nodes_in_group("actors") + who.get_tree().get_nodes_in_group("players"):
			if not (is_instance_valid(o) and o.alive() and (o.get("hostile") == true) != (who.get("hostile") == true) and who.dist(o) <= reach):
				continue
			hit += 1
			if d.foes.has("damage"):
				var dmg: int = load("res://actor.gd").typed_hit(Desc.value(id, int(d.foes.damage), rank), Desc.value(id, int(d.foes.damage), rank),
					3 * int(who.level), o, Content.txt(d.foes.get("dtype", "typeless")), 0.0, who, true)
				Fx.damage(o, dmg, who)
			if d.foes.has("steal"):
				var s: int = mini(Desc.value(id, int(d.foes.steal), rank), int(o.health))
				Fx.damage(o, s, who)
				who.health = mini(who.health + s, who.max_health)
			if d.foes.has("condition"):
				Fx.condition(o, String(d.foes.condition), float(Desc.value(id, int(d.foes.secs), rank)), who)
			if d.foes.get("knockdown", false) and o.effects.has_method("knock_down"):
				Fx.knock_down(o, -1.0, who)
		print("opengw skills: %s: drop: %d foe(s) %s (%.0f)" % [name, hit, d.foes, reach])


static func _party(who) -> Array:
	var side: bool = who.get("hostile") == true
	var out: Array = preload("res://generic_skill.gd").party_of(who).filter(func(m): return is_instance_valid(m) \
		and m.alive() and (m.get("hostile") == true) == side)
	if not who in out:
		out.append(who)
	return out


static func _who(who) -> String:
	return "you" if who.is_in_group("player") else Content.txt(who.get("display_name"))


const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
