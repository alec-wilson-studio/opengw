## generic_skill.gd, part 4 of 6: whole functions moved unedited from the one file (tools/splitcheck.py); each calls only into the parts below it

extends "res://generic_skill_3.gd"

static func next_action(bearer, kinds: Array, target) -> void:
	## NX-1 (effects.on_action): a skill use spends "next skill" / "next attack skill" charges (a cure at once; damage,
	## splash, a condition wait for its hit); an attack swing spends "next attack" ones; a hit delivers what waits.
	var fx = bearer.get("effects")
	if fx == null:
		return
	var now: float = load("res://actor.gd").game_s()
	fx.nexts = fx.nexts.filter(func(c): return c.until > now and c.uses > 0)
	if "hit" in kinds:
		for c in fx.pending_hit:
			_next_hit(bearer, target, c)
		fx.pending_hit.clear()
		return
	var used := -1  # NX-2: the skill used (TG-2's "id:<n>" kind)
	for k in kinds:
		if String(k).begins_with("id:"):
			used = int(String(k).substr(3))
	if used >= 0 and bearer.has_meta("nx_steady"):
		bearer.remove_meta("nx_steady")  # NX-2: a new skill use ends the last one's steady mark
	var signet: bool = used >= 0 and int(load("res://skills.gd").skill(used).get("type", -1)) == load("res://skills.gd").SIGNET_TYPE
	for c in fx.nexts:
		if c.on == "signet":  # NX-2: the next signet's recharge
			if signet:
				c.uses -= 1
				_cut_recharge(bearer, used, float(Desc.value(int(c.id), int(c.nx.recharge), int(c.rank))))
			continue
		var match_: bool = ("skill" in kinds and c.on == "skill") or ("skill" in kinds and "attack" in kinds and c.on == "attack_skill") \
			or (kinds == ["attack"] and c.on == "attack") or ("skill" in kinds and "attack" in kinds and c.on == "attack")
		if not match_:
			continue
		c.uses -= 1
		if c.nx.get("steady", false):  # NX-2: this use can't be interrupted
			if bearer.has_node("Skills"):
				bearer.get_node("Skills")._cast["nx_steady"] = true
			else:
				bearer.set_meta("nx_steady", used)
			print("opengw skills: %s: %s's skill can't be interrupted (NX-2)" % [Content.skill_name(c.id), _name(bearer)])
		elif c.nx.get("cure", false) and not fx.conditions.is_empty():
			var gone: String = fx.conditions.keys()[0]
			fx.remove_condition(gone)
			print("opengw skills: %s: %s loses %s (NX-1)" % [Content.skill_name(c.id), _name(bearer), gone])
		elif c.nx.has("damage") or c.nx.has("splash") or c.nx.has("condition"):
			fx.pending_hit.append(c)


static func _phase_e_cast(caster, sk: Dictionary, target, rank: int) -> void:
	## TG-5 E: the effects that live on their bearer while the skill lasts: steady_cost (yours), cond_damage /
	## cond_spread (the hexed foe's), as boosts so they end with it.
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	var id := int(sk.id)
	var secs := duration(sk, rank)
	if r.has("pet_call"):  # TG-5 H: Call of Feeding / Call of Disruption: on your animal companion while it lasts
		var pet = caster.get("pet")
		if pet != null and is_instance_valid(pet) and pet.get("effects") != null:
			var pc: Dictionary = r.pet_call
			if pc.has("reduce_flat"):
				Fx.buff(pet, "reduce_flat", id, float(Desc.value(id, int(pc.reduce_flat), rank)), secs)
			if pc.has("heal_on_hit"):
				pet.effects.sources[id] = 0
				pet.effects.triggers[id] = {on = ["hit"], effect = "heal", amount = Desc.value(id, int(pc.heal_on_hit), rank), by = caster}
			if pc.has("pen"):
				Fx.buff(pet, "armor_pen", id, float(Desc.value(id, int(pc.pen), rank)) / 100.0, secs)
			if pc.has("armor_elemental"):  # PC-1 Call of Elemental Protection (AM-1's typed skill armor)
				pet.effects.skill_armor[id] = {until = preload("res://actor.gd").game_s() + secs, entries = [{vs = "elemental", pts = Desc.value(id, int(pc.armor_elemental), rank), gate = []}]}
			if pc.has("max_health"):  # PC-1 Call of Vitality (DS-8's timed health boost)
				Fx.buff(pet, "health", id, float(Desc.value(id, int(pc.max_health), rank)), secs)
			var pips := 0
			if pc.has("regen_hp"):  # PC-1 Call of Healing: N Health a second = N / 2 pips (RULES "Health pip"; rounded: GUESSES)
				pips = maxi(1, roundi(Desc.value(id, int(pc.regen_hp), rank) / 2.0))
			if pc.has("interrupt_chance") and "interrupt" in preload("res://skills.gd").purpose(id, []):  # DR-2: the table lists it
				pet.effects.sources[id] = 0
				pet.effects.triggers[id] = {on = ["hit"], effect = "interrupt_target", gate = "casting", chance = float(Desc.value(id, int(pc.interrupt_chance), rank)) / 100.0, amount = 0, by = caster}
			_timed(pet, id, pips, secs, caster)
			print("opengw skills: %s on %s: %s" % [sk.name, _name(pet), pc])
	if r.has("cast_slower") and target != null and is_instance_valid(target) and target.get("effects") != null and target.effects.sources.has(id):
		Fx.buff(target, "cast", id, 1.0 + float(Desc.value(id, int(r.cast_slower), rank)) / 100.0, secs)  # HX-2c Frustration: its spells N% slower
	if r.has("party_armor_projectile"):  # PC-1 "Shields Up!": you and the party in earshot
		var v := Desc.value(id, int(r.party_armor_projectile), rank)
		var n := 0
		for a in party_of(caster):
			if a.alive() and a.get("effects") != null and caster.dist(a) <= Content.range_in("earshot", 1000.0):
				Fx.buff(a, "armor_projectile", id, float(v), secs)
				n += 1
		print("opengw skills: %s: %d in earshot have +%d armor against projectile attacks for %.0f s" % [sk.name, n, v, secs])
	if r.has("ally_adrenaline_more"):  # RT-1: Weapon of Fury, on the ally it lands on
		var on = _force_on if _force_on != null else ally_for(caster, target)
		if on != null and is_instance_valid(on) and on.get("effects") != null:
			Fx.buff(on, "adrenaline_more", id, float(Desc.value(id, int(r.ally_adrenaline_more), rank)) / 100.0, secs)
	if r.has("self_adrenaline_more"):  # EM-1: Focused Anger / Natural Temper (that one only while you aren't enchanted)
		var sam: Dictionary = r.self_adrenaline_more
		Fx.buff(caster, "adrenaline_more_unench" if sam.unenchanted else "adrenaline_more", id, float(Desc.value(id, int(sam.pair), rank)) / 100.0, secs, is_enchantment(sk))
		print("opengw skills: %s: %s gains %d%% more adrenaline%s for %.0f s" % [sk.name, _name(caster), Desc.value(id, int(sam.pair), rank), " while not enchanted" if sam.unenchanted else "", secs])
	if r.has("onslaught"):  # EM-1: Onslaught: attack, move and adrenaline N% faster
		var ov := float(Desc.value(id, int(r.onslaught), rank)) / 100.0
		for key in ["attack", "speed", "adrenaline_more"]:
			Fx.buff(caster, key, id, ov, secs, is_enchantment(sk))
		print("opengw skills: %s: %s attacks, moves and gains adrenaline %.0f%% faster for %.0f s" % [sk.name, _name(caster), ov * 100.0, secs])
	if r.has("self_immune"):  # EM-1: Sight Beyond Sight
		Fx.buff(caster, "immune:" + String(r.self_immune), id, 1.0, secs, is_enchantment(sk))
		print("opengw skills: %s: %s can't be %s for %.0f s" % [sk.name, _name(caster), r.self_immune, secs])
	if r.has("doom") and target != null and is_instance_valid(target) and target.alive() and target.get("hostile") != caster.get("hostile"):
		var rc: Dictionary = caster.get("_recharge") if caster.get("_recharge") is Dictionary else {}
		var bar_ids: Array = caster.get("bar") if caster.get("bar") is Array else []
		var nb := bar_ids.filter(func(b): return int(b) > 0 and int(preload("res://skills.gd").skill(int(b)).get("type", -1)) == 22 \
			and int(preload("res://skills.gd").skill(int(b)).get("profession", 0)) == 8 and float(rc.get(int(b), 0.0)) > 0.0).size()
		var dn: int = mini(Desc.value(id, int(r.doom.per), rank) * nb, Desc.value(id, int(r.doom.max), rank))  # EM-1 Doom
		if dn > 0:
			var hit: int = preload("res://actor.gd").typed_hit(dn, dn, float(caster.level), target, "lightning", 0.0, caster, true)
			Fx.damage(target, hit, caster)
		print("opengw skills: %s: %d recharging binding ritual(s): %d lightning damage to %s" % [sk.name, nb, dn, _name(target)])
	if r.has("helped_cast"):  # EM-1 "Help!": on the target non-spirit ally
		var on4 = _force_on if _force_on != null else ally_for(caster, target)
		if on4 != null and is_instance_valid(on4) and on4.get("effects") != null and not on4.is_in_group("spirits"):
			Fx.buff(on4, "helped_cast", id, float(Desc.value(id, int(r.helped_cast), rank)) / 100.0, secs)
			if r.has("ally_gains_health") and on4.alive():  # its "gains N Health" (heal modifiers on the ally, as heal_if)
				var gn := roundi(Desc.value(id, int(r.ally_gains_health), rank) * on4.effects.heal_mult())
				Fx.heal(on4, gn)
	for key2 in ["ench_next_longer", "shout_use_longer", "summon_cast"]:  # EM-1: Extend Enchantments, Vocal Was Sogolon, Accelerated Growth: on you
		if r.has(key2):
			Fx.buff(caster, key2, id, float(Desc.value(id, int(r[key2]), rank)) / 100.0, secs, is_enchantment(sk))
			print("opengw skills: %s: %s for %.0f s (%s %d%%)" % [sk.name, _name(caster), secs, key2, Desc.value(id, int(r[key2]), rank)])
	if r.has("shout_longer"):  # EM-1: Enduring Harmony: on the target non-spirit ally
		var on3 = _force_on if _force_on != null else ally_for(caster, target)
		if on3 != null and is_instance_valid(on3) and on3.get("effects") != null and not on3.is_in_group("spirits"):
			Fx.buff(on3, "shout_longer", id, float(Desc.value(id, int(r.shout_longer), rank)) / 100.0, secs)
			print("opengw skills: %s: shouts and chants last %d%% longer on %s" % [sk.name, Desc.value(id, int(r.shout_longer), rank), _name(on3)])
	if r.has("adrenaline_if_shout"):  # EM-1: Signet of Aggression: N strikes if a shout or chant is on you
		var fx = caster.effects
		var ids: Array = fx.sources.keys() + fx.boosts.values().reduce(func(acc, d): return acc + d.keys(), [])
		if ids.any(func(x): return x is int and x != id and fx.skill_type(x) in [15, 27]) and caster.has_method("gain_adrenaline"):
			var n: int = Desc.value(id, int(r.adrenaline_if_shout), rank)
			caster.gain_adrenaline(n * preload("res://skills.gd").points_per_hit())
			print("opengw skills: %s: %s gains %d strike(s) of adrenaline (a shout or chant on it)" % [sk.name, _name(caster), n])
	if r.get("attack_attribute", false):  # RT-1: Weapon of Mastery: your attacks use this skill's attribute
		var on2 = _force_on if _force_on != null else ally_for(caster, target)
		if on2 != null and is_instance_valid(on2) and on2.get("effects") != null:
			Fx.buff(on2, "attack_attribute", id, 1.0, secs)
	if r.has("struck_blind"):  # RT-1: Weapon of Shadow: whoever strikes the ally with an attack is Blinded (SJ-1's hook)
		var on3 = _force_on if _force_on != null else ally_for(caster, target)
		if on3 != null and is_instance_valid(on3) and on3.get("effects") != null:
			Fx.buff(on3, "struck_blind", id, float(Desc.value(id, int(r.struck_blind), rank)), secs)
	if r.has("bind_spirit"):  # RT-1: Signet of Binding: lose the pair, the enemy spirit is yours
		if target != null and is_instance_valid(target) and target.is_in_group("spirits") and (target.get("hostile") == true) != (caster.get("hostile") == true):
			var lose := Desc.value(id, int(r.bind_spirit), rank)
			caster.health = maxi(0, caster.health - lose)
			target.hostile = caster.get("hostile") == true
			target.target = null
			target.set_meta("caster", caster)
			if target.has_node("Spirit"):
				target.get_node("Spirit").caster = caster
			print("opengw skills: %s: %s loses %d Health, takes control of %s" % [sk.name, _name(caster), lose, _name(target)])
	if r.has("adrenaline_more"):  # TG-5 G: "For Great Justice!"
		Fx.buff(caster, "adrenaline_more", id, float(Desc.value(id, int(r.adrenaline_more), rank)) / 100.0, secs)
	if r.has("steady_cost"):
		var cost: float = float(Desc.value(id, int(r.steady_cost.pair), rank)) if r.steady_cost.has("pair") else -1.0  # -1: a Dervish enchantment
		Fx.buff(caster, "steady_cost", id, cost, secs)
		print("opengw skills: %s: %s can't be interrupted for %.0f s (each time: %s)" % [sk.name, _name(caster), secs, "%d energy" % cost if cost >= 0.0 else "1 Dervish enchantment"])
	var on = target if target != null and is_instance_valid(target) and target.get("effects") != null else null
	if on != null and r.has("cond_damage"):
		Fx.buff(on, "cond_damage", id, float(Desc.value(id, int(r.cond_damage), rank)), secs)
	if on != null and r.get("cond_spread", false):
		Fx.buff(on, "cond_spread", id, 1.0, secs)


static func revenge(caster, sk: Dictionary, target) -> void:
	## MK-2 Vengeance: back to life, N% more damage for its seconds, and it dies when they end (no death penalty for a
	## death while it lasts, nor for that one).
	var rv = Defs.rules(int(sk.get("id", 0))).get("revenge")
	if rv == null or target == null or not is_instance_valid(target) or target.get("effects") == null:
		return
	_timed(target, int(sk.id), 0, float(rv.secs), caster)
	Fx.buff(target, "deal_more", int(sk.id), int(rv.more) / 100.0, float(rv.secs), true)
	if rv.get("no_dp", false):
		Fx.buff(target, "no_dp", int(sk.id), 1.0, float(rv.secs) + 0.5, true)
	print("opengw skills: %s: %s deals %d%% more damage for %d s, then dies" % [sk.name, _name(target), int(rv.more), int(rv.secs)])


static func on_blocked(caster, sk: Dictionary, target, rank: int) -> void:
	## DM-2 (the description: "if this attack is blocked, your target takes N damage / is knocked down ..."): when the
	## attack skill is blocked, its block damage (the pair, through armor by the skill's type) on the target or every foe
	## in the area around it, then the conditions its "if ... blocked" clause gates (the client table's, DR-2).
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if r.has("block_adrenaline"):  # BL-4: "if it is blocked, you gain N strikes worth of adrenaline"
		var pts: int = int(r.block_adrenaline) * preload("res://skills.gd").points_per_hit()
		var ap = caster if caster.has_method("gain_adrenaline") else caster.get_node_or_null("Skills")
		if ap != null:
			ap.gain_adrenaline(pts)
			print("opengw skills: %s is blocked: %s gains %d strike(s) of adrenaline (BL-4)" % [sk.name, _name(caster), int(r.block_adrenaline)])
	if not r.has("block_damage") and not r.get("gates", {}).values().has(["blocked"]) and r.get("knockdown_text", []) != ["blocked"] \
			and not r.get("cond_text", []).any(func(e): return e[1] == ["blocked"]):  # DR-3, DR-4
		return
	if target == null or not is_instance_valid(target) or not target.alive():
		return
	if r.has("block_damage"):
		var v := Desc.value(int(sk.id), int(r.block_damage), rank)
		var hit := [target]
		if r.get("block_area", "") != "":
			var reach := Content.range_in(String(r.block_area), 0.0)
			for o in target.get_tree().get_nodes_in_group("actors") + target.get_tree().get_nodes_in_group("players"):
				if o != target and o.alive() and (o.get("hostile") == true) == (target.get("hostile") == true) and target.dist(o) <= reach:
					hit.append(o)
		for o in hit:
			var d: int = load("res://actor.gd").typed_hit(v, v, 3 * int(caster.level), o, Desc.dtype(int(sk.id)), pen_with_bundle(Desc.penetration(int(sk.id)), caster, sk), caster, is_spell(sk))  # RED-2
			print("opengw skills: %s is blocked: %s takes %d (DM-2)" % [sk.name, _name(o), d])
			Fx.damage(o, d, caster)
	hit_blocked = true
	desc_condition(caster, sk, target, rank)
	hit_blocked = false


static func per_effect(caster, sk: Dictionary, target, rank: int, per: Dictionary, lost: float, pre := {}) -> void:
	## SC-1 #3: a "for each" clause (desc_rules per) when the skill lands.
	pre = pre.duplicate()
	pre.self_id = int(sk.id)
	var n := per_count(caster, target, String(per.count), lost, pre)
	if per.has("count_max"):
		n = mini(n, int(per.count_max))
	var v := per_amount(sk, rank, per) * n
	if per.has("max_flat") and String(per.what) != "block_extra":
		v = mini(v, int(per.max_flat))
	if per.has("max") and String(per.what) in ["energy", "heal_target", "heal_self"]:
		v = mini(v, Desc.value(int(sk.id), int(per.max), rank))  # SC-1 #3 tail: "(maximum %strN% ...)" (Leader's Zeal, Eremite's Zeal, Dwayna's Touch)
	match String(per.what):
		"damage":
			var dmg := per_damage(caster, sk, target, rank, per, lost)
			if per.has("share") and dmg > 0:  # Energy Surge: nearby foes take that share of it
				var reach := Content.range_in("nearby", 240.0)
				for o in everyone(caster.get_tree()):  # GR-1: you too
					if o != target and o.alive() and (o.get("hostile") == true) == (target.get("hostile") == true) and target.dist(o) <= reach:
						var d2 := roundi(dmg * float(per.share))
						Fx.damage(o, d2, caster)
						print("opengw skills: %s: approximate (from description): %s nearby takes %d (%d%%)" % [sk.name, _name(o), d2, roundi(float(per.share) * 100)])
		"heal_self", "heal_target":
			var who = caster if per.what == "heal_self" else target
			if who != null and is_instance_valid(who) and who.alive() and v > 0:
				Fx.heal(who, v)
			print("opengw skills: %s: approximate (from description): %s healed %d (%d for each of %d %s)" % [sk.name, _name(who), v, per_amount(sk, rank, per), n, String(per.count).replace("_", " ")])
		"energy":
			var su = caster.get_node_or_null("Skills")
			if su != null:
				su.energy = minf(su.energy + v, su.energy_cap())
			elif caster.get("max_energy") != null:
				caster.energy = minf(caster.energy + v, caster.energy_cap())
			print("opengw skills: %s: approximate (from description): %s gains %d energy (%d for each of %d %s)" % [sk.name, _name(caster), v, per_amount(sk, rank, per), n, String(per.count).replace("_", " ")])
		"energy_loss":  # MK-2 Purge Signet: you lose N per hex and condition it removed
			var pl0 = energy_pool(caster)
			if pl0 != null:
				pl0.energy = maxf(pl0.energy - v, 0.0)
			print("opengw skills: %s: %s loses %d energy (%d for each of %d removed)" % [sk.name, _name(caster), v, per_amount(sk, rank, per), n])
		"contemplation":  # per enchantment lost: health, then a hex and a condition each, up to max
			for id in enchantments_on(caster):  # "lose all enchantments" (DV-1 reads only "you lose ..."); RV-8: enchantments
				Fx.end_effect(caster, id)  # only, ended as DV-1 does (their on-end effects, boosts and metas go too)
			Fx.heal(caster, v)
			var cap := mini(n, Desc.value(int(sk.id), int(per.max), rank))
			var hx: Array = caster.effects.sources.keys().filter(func(id): return id is int and int(caster.effects.sources[id]) < 0).slice(0, cap)
			for id in hx:
				caster.effects.end_skill(id)
			var cs: Array = caster.effects.conditions.keys().slice(0, cap)
			for c in cs:
				caster.effects.remove_condition(c)
			print("opengw skills: %s: approximate (from description): %d enchantment(s) lost: +%d health, %d hex(es) and %d condition(s) off" % [sk.name, n, v, hx.size(), cs.size()])
		"armor_target":
			var on = ally_for(caster, target)
			var secs := float(Desc.value(int(sk.id), int(per.secs), rank))
			if v > 0 and on != null:
				Fx.buff(on, "armor", int(sk.id), float(v), secs, is_enchantment(sk))
			print("opengw skills: %s: approximate (from description): %s +%d armor for %.0f s (%d Necromancer hex(es) removed)" % [sk.name, _name(on), v, secs, n])
		"avenge":  # each dead ally: 10 s more of +pair regeneration and faster attacks
			var secs2 := 10.0 * n
			if n > 0:
				_timed(caster, int(sk.id), mini(10, per_amount(sk, rank, per)), secs2, caster)
				Fx.buff(caster, "attack", int(sk.id), float(per.share), secs2, false)
			print("opengw skills: %s: approximate (from description): %d dead all(y/ies): +%d health regeneration, %d%% faster attacks for %.0f s" % [sk.name, n, per_amount(sk, rank, per), roundi(float(per.share) * 100), secs2])
		"adrenaline":  # one strike per foe, up to max
			var k := mini(n, Desc.value(int(sk.id), int(per.max), rank))
			if k > 0 and caster.has_method("gain_adrenaline"):
				caster.gain_adrenaline(preload("res://skills.gd").points_per_hit() * k)
			elif k > 0 and caster.has_node("Skills"):
				caster.get_node("Skills").gain_adrenaline(preload("res://skills.gd").points_per_hit() * k)
			print("opengw skills: %s: approximate (from description): %s gains %d strike(s) of adrenaline (%d foes in earshot)" % [sk.name, _name(caster), k, n])
		"burn_self":  # Cautery Signet (DR-4: the condition its own text states): burning, N s per condition removed
			if v > 0:
				Fx.condition(caster, "burning", float(v))
			print("opengw skills: %s: approximate (from description): %s burns %d s (%d condition(s) removed)" % [sk.name, _name(caster), v, n])
		"heal_energy_self":  # "Victory Is Mine!": pair 1 health and pair 2 energy per condition on the foe
			var e2: int = Desc.value(int(sk.id), int(per.pair2), rank) * n
			Fx.heal(caster, v)
			var pool = energy_pool(caster)
			if pool != null:
				pool.energy = minf(pool.energy + e2, pool.energy_cap())
			print("opengw skills: %s: approximate (from description): %s gains %d health and %d energy (%d condition(s) on the foe)" % [sk.name, _name(caster), v, e2, n])
		"armor_self":  # Mantra of Signets: +pair armor per signet on your bar, for the duration
			var secs3 := float(Desc.value(int(sk.id), int(per.secs), rank))
			if v > 0:
				Fx.buff(caster, "armor", int(sk.id), float(v), secs3, is_enchantment(sk))
			print("opengw skills: %s: approximate (from description): %s +%d armor (%d signet(s)) for %.0f s" % [sk.name, _name(caster), v, n, secs3])
		"strip_target":  # Signet of Twilight: the foe loses one enchantment per hex on it
			var gone := 0
			if target != null and is_instance_valid(target):
				for id in enchantments_on(target).slice(0, n):
					Fx.end_effect(target, id)
					gone += 1
			print("opengw skills: %s: approximate (from description): %s loses %d enchantment(s) (%d hex(es))" % [sk.name, _name(target), gone, n])
		"cure_target":  # RT-2 Mend Body and Soul: the ally loses one condition per spirit within earshot
			if target != null and is_instance_valid(target) and target.get("effects") != null:
				var cs3: Array = target.effects.conditions.keys().slice(0, n)
				for c in cs3:
					target.effects.remove_condition(c)
				print("opengw skills: %s: %s loses %d condition(s) (%d spirit(s) in earshot)" % [sk.name, _name(target), cs3.size(), n])
		"cure_self":  # Signet of Malice: you lose one condition per condition on the foe
			var cs2: Array = caster.effects.conditions.keys().slice(0, n)
			for c in cs2:
				caster.effects.remove_condition(c)
			print("opengw skills: %s: approximate (from description): %s loses %d condition(s) (%d on the foe)" % [sk.name, _name(caster), cs2.size(), n])
		"block_extra":  # Mirage Cloak: its fixed block (block_flat) plus pair% per other enchantment, up to max
			var r: Dictionary = Defs.rules(int(sk.id))
			var total := mini(int(r.get("block_flat", 0)) + v, int(per.get("max_flat", 100)))
			Fx.buff(caster, "block", int(sk.id), total / 100.0, duration(sk, rank), is_enchantment(sk))
			print("opengw skills: %s: approximate (from description): %s blocks %d%% (%d other enchantment(s))" % [sk.name, _name(caster), total, n])
		"regen_self":
			var pips := mini(10, v)
			if pips > 0:
				_timed(caster, int(sk.id), pips, float(Desc.value(int(sk.id), int(per.secs), rank)), caster)
			print("opengw skills: %s: approximate (from description): %s +%d health regeneration (%d conditions)" % [sk.name, _name(caster), pips, n])


static func _on_interrupt(caster, sk: Dictionary, target, r: Dictionary, rank: int, was: int) -> void:
	## SC-2 phase 2: what "If target foe is casting a spell or chant, that skill is interrupted and ..." gives once the
	## interrupt landed on a spell (a chant is not modelled as a skill type here: a gap).
	if not is_spell(preload("res://skill_user.gd").skill(was)):
		return
	var su = energy_pool(target)
	if r.has("interrupt_drain") and su != null:
		var v := Desc.value(int(sk.id), int(r.interrupt_drain), rank)
		su.energy = maxf(su.energy - v, 0.0)
		print("opengw skills: %s: approximate (from description): %s loses %d energy (interrupted)" % [sk.name, _name(target), v])
	if r.has("interrupt_foe_gain") and su != null:
		var g := Desc.value(int(sk.id), int(r.interrupt_foe_gain), rank)
		su.energy = minf(su.energy + g, su.energy_cap())
		print("opengw skills: %s: approximate (from description): %s gains %d energy (interrupted)" % [sk.name, _name(target), g])
	if r.has("interrupt_energy_degen"):
		_degen(sk, target, r.interrupt_energy_degen, rank)


static func desc_condition(caster, sk: Dictionary, target, rank: int) -> void:
	## CT-3: the conditions (and knockdown) the skill table says this skill causes; the description only gives the seconds
	## (DS-1's pair). DR-2: a skill the table lists nothing for causes nothing (the description's guesses are gone).
	ench_removed = false
	lose_enchantment(caster, sk)  # DV-1: first, so "if an enchantment was removed" sees it
	apply_if_removed(caster, sk, target, rank)  # DE-1
	grasp_attack_skill(caster, sk, target)  # DE-2 Grenth's Grasp
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	var cs := causes(sk)
	if r.has("knockdown_text") and not "knockdown" in cs and target != null and is_instance_valid(target) and target.alive():
		var kg: Array = r.knockdown_text  # DR-3: the skill's own text says so (strict main clause); its gate as GC's
		if (kg == ["blocked"]) if hit_blocked else gate_open(caster, target, kg, sk, rank):
			print("opengw skills: %s: approximate (from its text): knocks down %s" % [sk.name, _name(target)])
			var down_before: bool = target.effects.knocked_down()
			Fx.knock_down(target, -1.0, caster)  # KD-5: the caster's Stonefist
			if r.has("recharge_per_kd") and not down_before and target.effects.knocked_down():
				_recharge_per_kd(caster, sk, rank)
	if not cs.is_empty():
		if target == null or not is_instance_valid(target) or not target.alive():
			return
		var gates: Dictionary = r.get("gates", {})  # the description's if/when on a listed condition (lead, DR-1)
		var open := func(c: String) -> bool:
			if hit_blocked:  # DM-2: a blocked attack: only what its "if ... blocked" clause gives
				return gates.get(c, []) == ["blocked"]
			return gate_open(caster, target, gates.get(c, []), sk, rank)
		if "knockdown" in cs and not gates.has("knockdown") and r.has("knockdown_text") and not hit_blocked:  # KD-6: the text's subject gate
			if gate_open(caster, target, r.knockdown_text, sk, rank):
				print("opengw skills: %s: knocks down %s (%s)" % [sk.name, _name(target), r.knockdown_text])
				Fx.knock_down(target, -1.0, caster)
		elif "knockdown" in cs and not r.get("no_table_knockdown", false) and open.call("knockdown"):  # AS-4: a mention, not a knockdown
			print("opengw skills: %s: approximate (from the skill table): knocks down %s" % [sk.name, _name(target)])
			Fx.knock_down(target, -1.0, caster)
		# ponytail: no described seconds -> min_duration_s (the table's duration pair is often the skill's own, a trap's 90 s)
		var secs := float(Desc.value(int(sk.id), r.condition[1], rank)) if r.has("condition") else condition_secs(sk)
		for c in cs:
			if CAUSES.has(c) and open.call(CAUSES[c]) and not _on_hit_gives(sk, CAUSES[c]):  # 382: the record's landed hit gives it (skill_defs.land)
				var own: Array = r.get("cond_text", []).filter(func(e): return e[0] == CAUSES[c])  # DR-4: that condition's own seconds
				var cs_s := secs
				if not own.is_empty() and (int(own[0][2]) or int(own[0][3])):
					cs_s = float(Desc.value(int(sk.id), int(own[0][2]), rank)) if int(own[0][2]) else float(own[0][3])
				print("opengw skills: %s: approximate (from the skill table): %s on %s for %.0f s" % [sk.name, CAUSES[c], _name(target), cs_s])
				Fx.condition(target, CAUSES[c], cs_s, caster)
		return
	# DR-2: the table's call where it lists any; DR-4: else the skill's own text (strict main clause, desc_rules cond_text)
	if target == null or not is_instance_valid(target) or not target.alive():
		return
	if preload("res://skill_defs.gd").lands_on_hit(int(sk.id)):  # 382: its record's on_hit effects give the landed hit's condition
		return
	for e in r.get("cond_text", []):
		var cg: Array = e[1]
		if not ((cg == ["blocked"]) if hit_blocked else gate_open(caster, target, cg, sk, rank)):
			continue
		var cs_secs := float(Desc.value(int(sk.id), int(e[2]), rank)) if int(e[2]) else (float(e[3]) if int(e[3]) else condition_secs(sk))
		print("opengw skills: %s: approximate (from its text): %s on %s for %.0f s" % [sk.name, e[0], _name(target), cs_secs])
		Fx.condition(target, String(e[0]), cs_secs, caster)


static func _residual_shouts(caster, sk: Dictionary, rank: int, r: Dictionary) -> void:
	## RA-2 (each skill's own text): Symbiotic Bond (your pet: +regen, half its damage to you), Call of Ferocity (your pet
	## attacks N% faster). "I Will Survive!" and "I Will Avenge You!" are the PER table's (SC-1 #3).
	var id := int(sk.id)
	var pet = caster.get("pet")
	var has_pet: bool = pet != null and is_instance_valid(pet) and pet.alive()
	if r.has("pet_bond") and has_pet:
		var secs := duration(sk, rank)
		_timed(pet, id, mini(10, Desc.value(id, int(r.pet_bond.regen), rank)), secs, caster)
		Fx.buff(pet, "redirect_all", id, float(r.pet_bond.frac), secs)
		pet.set_meta("redirect_to_%d" % id, caster)
		print("opengw skills: %s: %s +%d regen, half its damage to %s for %.0f s" % [sk.name, _name(pet), Desc.value(id, int(r.pet_bond.regen), rank), _name(caster), secs])
	if r.has("pet_attack_fast") and has_pet:
		Fx.buff(pet, "attack", id, float(r.pet_attack_fast.pct) / 100.0, float(r.pet_attack_fast.secs))
		if r.pet_attack_fast.has("move"):  # RA-3: Call of Haste
			Fx.buff(pet, "speed", id, float(r.pet_attack_fast.move) / 100.0, float(r.pet_attack_fast.secs))  # speed_mult reads "speed"
		print("opengw skills: %s: %s attacks %d%% faster for %d s" % [sk.name, _name(pet), int(r.pet_attack_fast.pct), int(r.pet_attack_fast.secs)])
	if r.has("pet_cry") and has_pet:  # RA-3: Otyugh's Cry: +armor (pair) and unblockable attacks on the pet
		var cs := duration(sk, rank)
		Fx.buff(pet, "armor", id, float(Desc.value(id, int(r.pet_cry.armor), rank)), cs)
		Fx.buff(pet, "unblock", id, 0.0, cs)  # 0: for its duration (a positive value counts "next N attacks")
		print("opengw skills: %s: %s +%d armor, unblockable for %.0f s" % [sk.name, _name(pet), Desc.value(id, int(r.pet_cry.armor), rank), cs])


static func give_sn3(caster, sk: Dictionary, target, rank: int) -> void:
	## SN-3 (from apply): Scorpion Wire's wire and Augury of Death's mark on the target foe (boosts, hex duration x
	## resistance; meta sn3_by_<key> = the caster); Recall's ally (meta recall_to on the caster, used when it ends).
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	var id := int(sk.get("id", 0))
	for key in ["wire", "augury"]:
		if r.has(key) and target != null and is_instance_valid(target) and target.get("effects") != null and target != caster:
			if not target.effects.boosts.has(key):
				target.effects.boosts[key] = {}
			var v: float = float(r.wire) if key == "wire" else float(Desc.value(id, int(r.augury.pct), rank)) / 100.0
			Fx.hold(target, key, id, [v, duration(sk, rank) * target.effects.resistance()])
			target.set_meta("sn3_by_" + key, caster)
			if key == "augury":
				target.set_meta("augury_wound", float(Desc.value(id, int(r.augury.secs), rank)))
	if r.has("recall"):
		var ally = ally_for(caster, target)
		if ally != null and is_instance_valid(ally) and ally != caster:
			caster.set_meta("recall_to", ally)
			caster.set_meta("recall_secs", float(Desc.value(id, int(r.recall), rank)))


static func give_instead(caster, sk: Dictionary, target, rank: int) -> void:
	## PR-3: knock_instead / dps_cap on the target ally (boost [amount, seconds]); touch_fail ([count, seconds]) on each
	## party member in earshot of the caster, the caster too.
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	for key in ["knock_instead", "dps_cap", "touch_fail", "hex_break"]:
		if not r.has(key):
			continue
		var on: Array = party_of(caster).filter(func(m): return is_instance_valid(m) and m.alive() and m.get("effects") != null \
			and caster.dist(m) <= Content.range_in("earshot_aggro", 1000.0)) if key == "touch_fail" else [ally_for(caster, target)]
		for m in on:
			if m == null or not is_instance_valid(m) or m.get("effects") == null:
				continue
			Fx.hold(m, key, int(sk.id), [float(Desc.value(int(sk.id), int(r[key]), rank)), duration(sk, rank)])
		print("opengw skills: %s: %s on %d (PR-3)" % [sk.name, key, on.size()])


static func give_next_use(caster, sk: Dictionary, rank: int) -> void:
	## PR-1: "for N seconds, the next time each ally within earshot uses a <kind>, that ally <effect>": a charge
	## (boost "next_use", the skill id -> [caster's rank, seconds]) on each party member in earshot, you too.
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if not r.has("next_use"):
		return
	var n := 0
	for m in party_of(caster):
		if m.alive() and caster.dist(m) <= Content.range_in("earshot_aggro", 1000.0) and m.get("effects") != null:
			Fx.hold(m, "next_use", int(sk.id), [float(rank), duration(sk, rank)])
			n += 1
	print("opengw skills: %s: the next %s of %d ally(ies) in earshot (PR-1)" % [sk.name, r.next_use.kind, n])
