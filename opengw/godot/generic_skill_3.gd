## generic_skill.gd, part 3 of 6: whole functions moved unedited from the one file (tools/splitcheck.py); each calls only into the parts below it

extends "res://generic_skill_2.gd"

static func give_next(caster, sk: Dictionary, target, rank: int) -> void:
	## NX-1: the cast gives its "next ..." charges to you, the target ally, or each ally within earshot.
	var nx: Dictionary = Defs.rules(int(sk.get("id", 0))).get("next", {})
	if nx.is_empty():
		return
	var who := [caster]
	if nx.who == "ally":
		who = [ally_for(caster, target)]
	elif nx.who == "party":
		who = [caster]
		for m in party_of(caster):
			if is_instance_valid(m) and m != caster and m.alive() and (m.get("hostile") == true) == (caster.get("hostile") == true) \
					and caster.dist(m) <= Content.range_in("earshot_aggro", 1000.0):
				who.append(m)
	var uses: int = Desc.value(int(sk.id), int(nx.count[1]), rank) if nx.count[0] == "pair" else int(nx.count[1])
	var secs: float = float(Desc.value(int(sk.id), int(nx.secs), rank)) if int(nx.secs) > 0 else INF
	for b in who:
		if b == null or not is_instance_valid(b) or b.get("effects") == null:
			continue
		b.effects.nexts = b.effects.nexts.filter(func(c): return c.id != int(sk.id))  # a recast renews it
		b.effects.nexts.append({id = int(sk.id), on = nx.on, uses = maxi(uses, 1), until = load("res://actor.gd").game_s() + secs, nx = nx, rank = rank, by = caster})
	print("opengw skills: %s: next %d %s(s) of %d bearer(s) (NX-1)" % [sk.name, maxi(uses, 1), nx.on, who.size()])


static func _next_hit(bearer, t, c: Dictionary) -> void:
	## NX-1: what a "next ..." charge adds to the hit that uses it.
	if t == null or not is_instance_valid(t) or not t.alive():
		return
	var sk: Dictionary = load("res://skills.gd").skill(int(c.id))
	var nx: Dictionary = c.nx
	if nx.has("damage") and gate_open(bearer, t, nx.get("gate", []), sk, int(c.rank)):
		var d: int = Desc.value(int(c.id), int(nx.damage), int(c.rank))
		print("opengw skills: %s: +%d damage to %s (NX-1)" % [Content.skill_name(c.id), d, _name(t)])
		Fx.damage(t, d, bearer)  # "+N damage": added after armor (formulas.json armor_ignoring)
	if nx.has("splash"):
		var d: int = Desc.value(int(c.id), int(nx.splash), int(c.rank))
		var n := 0
		for o in t.get_tree().get_nodes_in_group("actors") + t.get_tree().get_nodes_in_group("players"):
			if n < 4 and o != t and o.alive() and (o.get("hostile") == true) == (t.get("hostile") == true) and t.dist(o) <= Content.range_in("adjacent", 156.0):
				Fx.damage(o, load("res://actor.gd").typed_hit(d, d, 3 * int(bearer.level), o, "", 0.0), bearer)
				n += 1
		print("opengw skills: %s: %d damage to %d adjacent foe(s) (NX-1)" % [Content.skill_name(c.id), d, n])
	if nx.has("condition") and String(nx.condition[0]) in causes(sk).map(func(x): return CAUSES.get(x, x)):  # DR-2
		Fx.condition(t, String(nx.condition[0]), float(Desc.value(int(c.id), int(nx.condition[1]), int(c.rank))), bearer)


# TG-3 attunements: skill -> [the attributes it is attuned to, the % of the base energy cost returned (a number, or the
# description's pair), optionally the description's pair number for the "+N to these attributes"]. 169 and 164 from the client's own text; 184, 208, 225 from the wiki copy's descriptions (the
# client's text for these three is another skill's name: GUESSES).

static func give_attune(caster, sk: Dictionary, rank: int) -> void:
	## TG-3: an attunement cast puts {attrs, pct, until} on the caster.
	var id := int(sk.get("id", 0))
	if not ATTUNE.has(id) or caster.get("effects") == null:
		return
	var pct: float = float(Desc.value(id, 1, rank)) if ATTUNE[id][1] is String else float(ATTUNE[id][1])
	var plus: int = Desc.value(id, int(ATTUNE[id][2]), rank) if ATTUNE[id].size() > 2 else 0  # NX-2: Elemental Attunement's "+N to these attributes" (its pair)
	caster.set_meta("attune_%d" % id, {attrs = ATTUNE[id][0], pct = pct, plus = plus, until = load("res://actor.gd").game_s() + duration(sk, rank)})
	print("opengw skills: %s: attuned to %s, %.0f%% back (TG-3)" % [sk.name, ATTUNE[id][0], pct])


static func shadow_step(caster, sk: Dictionary, target) -> void:
	## SH-1: the cast moves the caster: next to target foe / ally (100 game units off it, on the caster's side: ours), to
	## a nearby location (the nearby radius) directly away from its target, or to a corpse it exploits (minion.gd's
	## nearest unused one in casting range). A step that comes back ("return to your original location") remembers where.
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	var how: String = r.get("step", "")
	if r.has("pull") and caster != null and is_instance_valid(caster):  # TP-1: Draw Spirit (an allied spirit), Rebirth (the ally)
		var pt = target
		if r.pull == "spirit" and (pt == null or not is_instance_valid(pt) or not pt.is_in_group("spirits") or pt.get("hostile") != caster.get("hostile")):
			pt = null
		if pt != null and is_instance_valid(pt) and pt != caster:
			pt.global_position = caster.nearest_walkable(caster.global_position + Vector3(1.0, 0, 0)) if caster.has_method("nearest_walkable") else caster.global_position
			print("opengw skills: %s: %s is teleported to %s (TP-1)" % [sk.name, _name(pt), _name(caster)])
	if how == "" or caster == null or not is_instance_valid(caster):
		return
	var from: Vector3 = caster.global_position
	var to = null
	var t = target
	if how == "ally":
		t = ally_for(caster, target)
		if t == caster:
			t = null
	elif how in ["foe", "away"] and (t == null or not is_instance_valid(t) or t == caster):
		t = caster.get("foe")
	if how == "stay":
		to = from  # TP-1: Shadow of Haste remembers this spot (on_end steps back)
	elif how == "random_area":  # TP-1: Side Step: a random spot within "in the area" of you
		var ang := Game.roll() * TAU
		to = from + Vector3(cos(ang), 0, sin(ang)) * Content.range_in("in_the_area", 312.0) * Game.SCALE * Game.roll()
	elif how == "swap" and t != null and is_instance_valid(t) and t != caster and (t.is_in_group("minions") or t.is_in_group("spirits")) \
			and t.get("hostile") == caster.get("hostile"):  # TP-1: Swap: you and the summoned creature trade places
		to = t.global_position
		t.global_position = from
	elif how == "spirit":  # TP-1: Spirit Walk: next to the target spirit (else the nearest one of yours)
		var sp = t if t != null and is_instance_valid(t) and t.is_in_group("spirits") else null
		if sp == null:
			for s in caster.get_tree().get_nodes_in_group("spirits"):
				if s.get("hostile") == caster.get("hostile") and (sp == null or caster.dist(s) < caster.dist(sp)):
					sp = s
		if sp != null:
			to = sp.global_position + Vector3(1.0, 0, 0)
	elif how == "corpse":
		var c = preload("res://minion.gd").corpse_near(caster)
		if c != null:
			c.set_meta("exploited", true)
			to = c.global_position
	elif t != null and is_instance_valid(t):
		var dir: Vector3 = Vector3(from.x - t.global_position.x, 0, from.z - t.global_position.z).normalized()
		if dir == Vector3.ZERO:
			dir = Vector3(1, 0, 0)
		if how == "away":
			to = from + dir * Content.range_in("nearby", 240.0) * Game.SCALE
		else:
			to = t.global_position + dir * 100.0 * Game.SCALE
	if to == null:
		print("opengw skills: %s: nowhere to step to (SH-1)" % sk.name)
		return
	if caster.has_method("nearest_walkable"):
		to = caster.nearest_walkable(to)
	if r.get("step_back", false):
		caster.set_meta("sh1_from_%d" % int(sk.id), from)
		if how == "stay":  # TP-1: a stance's end isn't on_end's (it is a boost): step back when its time is up
			var key := "sh1_from_%d" % int(sk.id)
			var secs := duration(sk, preload("res://skills.gd").rank(caster, sk.get("attribute")))
			caster.get_tree().create_timer(secs, false, true).timeout.connect(func():
				if is_instance_valid(caster) and caster.has_meta(key) and caster.alive():
					caster.global_position = caster.get_meta(key)
					caster.remove_meta(key)
					print("opengw skills: %s ends: %s steps back to where it was cast (TP-1)" % [sk.name, _name(caster)]))
	if how != "stay":  # BU-4 (wiki "Bundle": shadow stepping drops it, before the step: its drop effect is where you were)
		preload("res://bundle.gd").drop(caster, "shadow step")
	caster.global_position = to
	print("opengw skills: %s: %s steps %s (%.0f units) (SH-1)" % [sk.name, _name(caster), how, Game.to_ref(from).distance_to(Game.to_ref(to))])


static func give_armor(caster, sk: Dictionary, rank: int) -> void:
	## AM-1: a cast's fixed / typed armor (desc_rules armor_fixed) on you, or each party member within earshot, for its
	## duration; a "lose %strN% armor" entry is the pair, negative.
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if not r.has("armor_fixed"):
		return
	var entries: Array = r.armor_fixed.map(func(e): return {vs = e.vs, gate = e.gate,
		pts = -Desc.value(int(sk.id), int(e.pair), rank) if e.get("lose", false) else int(e.pts)})
	var who := [caster]
	if r.get("armor_who", "self") == "party":
		for m in party_of(caster):
			if is_instance_valid(m) and m != caster and m.alive() and (m.get("hostile") == true) == (caster.get("hostile") == true) \
					and caster.dist(m) <= Content.range_in("earshot_aggro", 1000.0):
				who.append(m)
	var until: float = load("res://actor.gd").game_s() + duration(sk, rank)
	for b in who:
		if b.get("effects") != null:
			b.effects.skill_armor[int(sk.id)] = {entries = entries, until = until}
	print("opengw skills: %s: armor %s on %d bearer(s) for %.0f s (AM-1)" % [sk.name, entries, who.size(), duration(sk, rank)])


static func _self_area_knockdowns(caster, sk: Dictionary, target, rank: int) -> void:
	## KD-6 "None Shall Pass!" ("all nearby foes that are moving are knocked down"): a skill used without a foe target
	## whose text knocks down the foes around the caster (area_foes + knockdown_text): each one there whose state fits.
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if not (r.has("knockdown_text") and r.has("area_foes")) or caster == null or not is_instance_valid(caster):
		return
	if target != null and is_instance_valid(target) and target != caster and (target.get("hostile") == true) != (caster.get("hostile") == true):
		return  # a foe target: the area goes round it (_apply_all's area_foes)
	var reach := Content.range_in(String(r.area_foes), 0.0)
	var side: bool = caster.get("hostile") == true
	var n := 0
	for o in caster.get_tree().get_nodes_in_group("actors") + caster.get_tree().get_nodes_in_group("players"):
		if o == caster or not is_instance_valid(o) or not o.alive() or (o.get("hostile") == true) == side or o.get("effects") == null:
			continue
		if caster.dist(o) > reach or not gate_open(caster, o, r.knockdown_text, sk, rank):
			continue
		var was_down: bool = o.effects.knocked_down()
		Fx.knock_down(o, -1.0, caster)
		if not was_down and o.effects.knocked_down():
			n += 1
			if r.has("recharge_per_kd"):
				_recharge_per_kd(caster, sk, rank)
	print("opengw skills: %s: %d foe(s) %s knocked down (%s)" % [sk.get("name", "?"), n, String(r.area_foes), r.knockdown_text])


static func _damage_hooks(caster, sk: Dictionary, target, rank: int) -> void:
	## TG-5 D: an enchantment's "when that ally takes damage" parts (desc_rules on_damaged / guard) go on the ally it
	## landed on, with their numbers at this rank and who cast it, while it lasts (effects.gd damage_hooks).
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if not (r.has("on_damaged") or r.has("guard")):
		return
	var bearer = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
	if bearer == null or not is_instance_valid(bearer) or bearer.get("effects") == null or not bearer.effects.sources.has(int(sk.id)):
		return
	var h := {by = caster, od = r.get("on_damaged", {}).duplicate(), g = r.get("guard", {}).duplicate()}
	for k in ["heal", "end_below", "blind_attacker", "steal", "bearer_adrenaline"]:  # RT-1: Weapon of Remedy's steal; BS-1
		if h.od.has(k):
			h.od[k + "_n"] = Desc.value(int(sk.id), int(h.od[k]), rank)
	for k in ["heal_instead", "energy"]:
		if h.g.has(k):
			h.g[k + "_n"] = Desc.value(int(sk.id), int(h.g[k]), rank)
	bearer.effects.damage_hooks[int(sk.id)] = h
	print("opengw skills: %s: on %s when it takes damage: %s %s" % [sk.name, _name(bearer), h.od, h.g])


static func _cast_on(caster, sk: Dictionary, target, rank: int) -> void:
	## PS-1: a hex (on its foe) or an enchantment (on its bearer) has just landed: that bearer's "when an enchantment or
	## hex is cast on that target" triggers fire (Soul Barbs; before this skill's own trigger is set), and a hex's
	## "deals N less damage" (Empathy) goes on it for the hex's duration.
	var k := kind(sk)
	var bearer = target if k in ["hex", "foe"] else (_force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster))
	if bearer == null or not is_instance_valid(bearer) or bearer.get("effects") == null or not bearer.effects.sources.has(int(sk.id)):
		return
	if k == "hex":
		bearer.effects.on_action(["hexed"])
	elif is_enchantment(sk):
		bearer.effects.on_action(["enchanted"], caster)  # HX-2c Scourge Enchantment: who cast it
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if r.has("deal_less") and k in ["hex", "foe"]:
		var n: int = Desc.value(int(sk.id), int(r.deal_less), rank)
		var them: Array = [bearer]
		if r.get("deal_less_adjacent", false):  # RED-3: "target foe and all adjacent foes"
			for o in bearer.get_tree().get_nodes_in_group("actors") + bearer.get_tree().get_nodes_in_group("players"):
				if o != bearer and is_instance_valid(o) and o.alive() and (o.get("hostile") == true) == (bearer.get("hostile") == true) \
						and bearer.dist(o) <= Content.range_in("adjacent", 156.0):
					them.append(o)
		for o in them:
			Fx.buff(o, "deal_less", int(sk.id), n, duration(sk, rank))
			if r.get("no_crit", false):  # RED-3: Dulled Weapon
				Fx.buff(o, "no_crit", int(sk.id), 1.0, duration(sk, rank))
		print("opengw skills: %s: %d foe(s) deal %d less damage%s for %.0f s" % [sk.name, them.size(), n, ", no critical hits" if r.get("no_crit", false) else "", duration(sk, rank)])


static func desc_trigger(caster, sk: Dictionary, target, rank: int) -> void:
	## TG-1 (desc_rules trigger): a hex's or enchantment's "whenever target ... attacks / casts a spell / uses a skill,
	## <effect>" goes on its bearer (the hex's foe, the enchantment's ally) for as long as the skill is on it.
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if not r.has("trigger"):
		return
	var k := kind(sk)
	var bearer = caster if r.trigger.get("self", false) else (target if k in ["hex", "foe"] else (_force_on if _force_on != null else ally_for(caster, target)))  # TG-2: on you
	if bearer == null or not is_instance_valid(bearer) or bearer.get("effects") == null or not bearer.effects.sources.has(int(sk.id)):
		return  # it didn't land
	if r.trigger.get("non_spirit", false) and bearer.is_in_group("spirits"):
		return  # TG-5 F: "target non-spirit ally"
	var tr: Dictionary = r.trigger.duplicate()
	tr.amount = Desc.value(int(sk.id), int(tr.pair), rank) if tr.has("pair") else int(tr.get("amount", 0))
	tr.rank = rank  # TG-4b: a renew recasts it at this rank
	if tr.has("self_loss"):
		tr.self_loss_amount = Desc.value(int(sk.id), int(tr.self_loss), rank)  # TG-2 Zealot's Fire
	if tr.has("bonus_not_mesmer"):
		tr.bonus_amount = Desc.value(int(sk.id), int(tr.bonus_not_mesmer), rank)  # HX-2c Visions of Regret
	if tr.has("bonus_enchanted"):
		tr.bonus_amount = Desc.value(int(sk.id), int(tr.bonus_enchanted), rank)  # TG-4d Melandru's Arrows
	if tr.has("caster_loss"):
		tr.caster_loss_amount = Desc.value(int(sk.id), int(tr.caster_loss), rank)  # TG-4 Dark Aura
	if tr.has("pair2"):
		tr.amount2 = Desc.value(int(sk.id), int(tr.pair2), rank)  # TG-5 B: Boon of Creation's energy
	if tr.has("cap"):
		tr.cap_amount = Desc.value(int(sk.id), int(tr.cap), rank)  # TG-5 B: Warrior's Endurance
	if tr.has("per_max"):
		tr.per_max_amount = Desc.value(int(sk.id), int(tr.per_max), rank)  # SC-1 #3 Arcane Zeal: "(maximum N energy)"
	tr.by = caster
	bearer.effects.triggers[int(sk.id)] = tr
	print("opengw skills: %s: on %s, whenever it %s: %s %d" % [sk.name, _name(bearer), " or ".join(tr.on), tr.effect, tr.amount])


static func _timed(who, id: int, pips: int, secs: float, by) -> void:
	## A recast renews the effect: only the timer of the latest cast removes it (foil).
	secs = who.effects.shout_secs(id, secs)  # EM-1 Enduring Harmony
	who.effects.claim(id)  # ON-1: one stance / preparation / weapon spell at a time
	who.effects.sources.erase(id)  # SL-2: a recast effect counts as the newest (a recast cover hex covers again)
	who.effects.sources[id] = pips
	start_effect(who, id, by)  # FX-2
	who.set_meta("fx_end_%d" % id, preload("res://actor.gd").game_s() + secs)  # EF-1: the effects bar's time left; RV-9b: game seconds, as its Timer
	who.set_meta("fx_len_%d" % id, secs)
	who.set_meta("fx_by_%d" % id, by)  # RV-6: who cast it, for an early end's rank and credit (effects.end_skill)
	if pips < 0:
		who.effects._from = by
	var token := randi()  # this cast; a later cast replaces it (immune to time scale, foil)
	who.set_meta("generic_cast_%d" % id, token)
	var t := Timer.new()  # under `who`: freed with it, so it never calls into a freed capture (sound.gd _after)
	t.one_shot = true
	t.autostart = true
	t.wait_time = maxf(secs, 0.01)
	t.timeout.connect(func():
		t.queue_free()
		if who.get_meta("generic_cast_%d" % id, -1) == token:
			who.effects.sources.erase(id)
			preload("res://events.gd").emit("effect_end", who, {skill_id = id, early = false})  # FX-2: its time is up
			on_end(who, id, by))  # GC-3
	who.add_child(t)


static func _spirit_effects(caster, sk: Dictionary, target, rank: int, r: Dictionary) -> void:
	## RT-2: the Ritualist spirit skills (desc_rules _spirit_rules).
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree():
		return  # RG-2: desc_extras runs this for every skill; a caster out of the tree (removed mid-cast, a test's) has no spirits
	var tree: SceneTree = caster.get_tree()
	var spirits: Array = tree.get_nodes_in_group("spirits").filter(func(sp): return is_instance_valid(sp) and sp.alive())
	if r.has("spirit_transfer") and target != null and is_instance_valid(target) and target.alive() and spirits:
		spirits.sort_custom(func(a, b): return caster.dist(a) < caster.dist(b))
		var sp = spirits[0]
		var lost := mini(Desc.value(int(sk.id), int(r.spirit_transfer.pair), rank), int(sp.health))
		Fx.damage(sp, lost, caster)
		var h := lost * Desc.value(int(sk.id), int(r.spirit_transfer.per), rank)
		Fx.heal(target, h)
		print("opengw skills: %s: %s loses %d health, %s healed for %d" % [sk.name, _name(sp), lost, _name(target), h])
	if r.has("feast"):
		var gone := 0
		for sp in spirits:
			if (sp.get("hostile") == true) == (caster.get("hostile") == true) and caster.dist(sp) <= Content.range_in("nearby", 240.0):
				Fx.damage(sp, sp.health, caster)
				gone += 1
		var each: int = Desc.value(int(sk.id), int(r.feast.pair), rank)
		if gone:
			for m in everyone(tree):
				if is_instance_valid(m) and m.alive() and not m.is_in_group("spirits") and (m.get("hostile") == true) == (caster.get("hostile") == true):
					Fx.heal(m, each * gone)
		print("opengw skills: %s: %d spirit(s) destroyed, the party healed %d each" % [sk.name, gone, each * gone])
	if r.has("reclaim"):
		var mine: Array = spirits.filter(func(sp): return (sp.get_meta("caster") if sp.has_meta("caster") else null) == caster)
		for sp in mine:
			Fx.damage(sp, sp.health, caster)
		if mine:
			var pl = energy_pool(caster)
			if pl != null:
				pl.energy = minf(pl.energy + Desc.value(int(sk.id), int(r.reclaim.pair), rank), pl.energy_cap())
			var rech = caster.get("_recharge")
			if rech is Dictionary:
				for id in rech.keys():
					if int(preload("res://skills.gd").skill(int(id)).get("type", -1)) == 22:
						rech[id] = 0.0
		print("opengw skills: %s: %d of your spirit(s) die%s" % [sk.name, mine.size(), ", energy and binding rituals back" if mine else ""])
	if r.has("spirit_ward"):
		Fx.buff(caster, "spirit_ward", int(sk.id), Desc.value(int(sk.id), int(r.spirit_ward.pair), rank) / 100.0, duration(sk, rank))
		if r.spirit_ward.get("no_crit", false):
			Fx.buff(caster, "spirit_ward_crit", int(sk.id), 1.0, duration(sk, rank))
	if r.has("near_spirit_recharge"):
		Fx.buff(caster, "near_spirit_recharge", int(sk.id), Desc.value(int(sk.id), int(r.near_spirit_recharge.pair), rank) / 100.0, duration(sk, rank), is_enchantment(sk))


static func _em1d_boosts(caster, sk: Dictionary, target, rank: int, r: Dictionary) -> void:
	## EM-1d slice 1: the enchantment's effect on its bearer (the ally it targets, else the caster), for its duration.
	var keys := ["hit_cap_pct", "reverse_next", "knock_back", "spell_break", "ench_longer", "kd_gain"].filter(func(k): return r.has(k))
	if keys.is_empty():
		return
	var who = ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster
	if who == null or not is_instance_valid(who) or who.get("effects") == null:
		return
	var secs := duration(sk, rank)
	for k in keys:
		var v := 1.0
		match k:
			"hit_cap_pct":
				v = float(r.hit_cap_pct) / 100.0
			"kd_gain":
				v = 1.0
			"reverse_next", "ench_longer":
				v = float(Desc.value(int(sk.id), int(r[k]), rank))
		Fx.buff(who, k, int(sk.id), v, secs, is_enchantment(sk))
		print("opengw skills: %s: %s on %s (%s %.2f) for %.0f s" % [sk.name, k, _name(who), k, v, secs])


static func _em1d_odds(caster, sk: Dictionary, target, rank: int, r: Dictionary) -> void:
	## EM-1d slice 3: the timed parts (the arrow ones are read where you shoot: player.gd _shoot).
	var secs := duration(sk, rank)
	if r.has("cond_longer_bow"):
		var v := float(Desc.value(int(sk.id), int(r.cond_longer_bow), rank)) / 100.0
		Fx.buff(caster, "cond_longer_bow", int(sk.id), v, secs)
		print("opengw skills: %s: conditions %s applies with a bow last %d%% longer for %.0f s" % [sk.name, _name(caster), roundi(v * 100), secs])
	if r.has("pet_run"):
		for w in [caster, caster.get("pet")]:
			if w != null and is_instance_valid(w) and w.get("effects") != null:
				Fx.buff(w, "speed", int(sk.id), float(r.pet_run) / 100.0, secs)
		print("opengw skills: %s: %s and pet run %d%% faster for %.0f s" % [sk.name, _name(caster), int(r.pet_run), secs])
	if target == null or not is_instance_valid(target) or target.get("effects") == null:
		return
	if r.has("attrs_zero"):
		Fx.buff(target, "attrs_zero", int(sk.id), 1.0, secs)
		print("opengw skills: %s: %s's attributes are 0 for %.0f s" % [sk.name, _name(target), secs])
	if r.has("sacrifice_twice"):
		for o in [target] + _area_foes(target, "adjacent", caster):
			Fx.buff(o, "sacrifice_twice", int(sk.id), 1.0, secs)
		print("opengw skills: %s: %s and adjacent foes sacrifice twice as much for %.0f s" % [sk.name, _name(target), secs])


static func desc_damage(sk: Dictionary, value: int, rank: int, caster = null, target = null) -> int:
	## DS-1: the description's damage pair when it names one (else the scaled number as before). DM-1: plus its bonus
	## pair when the bonus's gate holds (the caster and target given).
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if r.has("per_dagger"):
		return per_dagger_bonus(caster, sk, rank)  # SN-2 Blades of Steel: its only bonus is per recharging dagger attack
	if not r.has("damage"):
		return value
	var v: int = value if r.damage == 1 else Desc.value(int(sk.id), r.damage, rank)  # pair 1 is the scaled number already
	var dg: Array = r.get("damage_gate", [])
	if dg and caster != null and target != null and is_instance_valid(target) and not gate_open(caster, target, dg, sk, rank):
		print("opengw skills: %s: its damage needs %s: none" % [sk.name, dg])  # DM-1: the description's only damage is conditional
		return 0
	var b: Array = r.get("damage_bonus", [])
	if b and caster != null and target != null and is_instance_valid(target) and gate_open(caster, target, b[1], sk, rank):
		v += Desc.value(int(sk.id), int(b[0]), rank)
		print("opengw skills: %s: bonus %s: +%d" % [sk.name, b[1], Desc.value(int(sk.id), int(b[0]), rank)])
	if r.damage != 1 or b:
		print("opengw skills: %s: approximate (from description): damage %d (pair %d)" % [sk.name, v, r.damage])
	return v


static func _degen(sk: Dictionary, bearer, spec: Dictionary, rank: int) -> void:
	## SC-2 phase 2: -N energy pips on the bearer for the skill's duration (effects.gd energy_regen: energy_degen boost).
	var n := int(spec.flat) if spec.has("flat") else Desc.value(int(sk.id), int(spec.pair), rank)
	if n <= 0 or bearer == null or not is_instance_valid(bearer) or bearer.get("effects") == null:
		return
	Fx.buff(bearer, "energy_degen", int(sk.id), float(n), duration(sk, rank))
	print("opengw skills: %s: approximate (from description): %s -%d energy degeneration for %.0f s" % [sk.name, _name(bearer), n, duration(sk, rank)])


static func grasp_attack_skill(caster, sk: Dictionary, target) -> void:
	## DE-2 Grenth's Grasp ("your attack skills also Cripple that foe for N s and you transfer M conditions from yourself to
	## that foe"): an attack skill of the bearer landed on target.
	if caster == null or not is_instance_valid(caster) or caster.get("effects") == null or not (kind(sk) == "attack" or preload("res://skill_user.gd").is_attack(sk)):
		return
	if target == null or not is_instance_valid(target) or not target.alive() or (target.get("hostile") == true) == (caster.get("hostile") == true):
		return
	for gid in caster.effects.boosts.get("atk_grasp", {}).keys():
		Fx.condition(target, "crippled", float(caster.effects.boosts.atk_grasp[gid][0]), caster)
		var n: int = int(caster.get_meta("atk_grasp_n_%d" % gid, 0))
		var moved := []
		for cid in caster.effects.conditions.keys().slice(0, n):
			var secs := float(caster.effects.conditions[cid])
			caster.effects.remove_condition(cid)
			Fx.condition(target, cid, secs, caster)
			moved.append(cid)
		print("opengw skills: %s: %s crippled; %s passed to it" % [Content.skill_name(gid), _name(target), moved])


static func _removal_ok(caster, sk: Dictionary, target, r: Dictionary, rank: int) -> bool:
	## RM-1: the removals' gate: "if target ally is enchanted" (on the ally), "if target foe has more than N% health",
	## and "if you have more enchantments than target foe, no effect".
	if r.has("remove_unless") and target != null and is_instance_valid(target):
		var mine: int = caster.effects.sources.keys().filter(func(k): return k is int and caster.effects.skill_type(k) == 6).size()
		var theirs: int = target.effects.sources.keys().filter(func(k): return k is int and target.effects.skill_type(k) == 6).size()
		if mine > theirs:
			print("opengw skills: %s: no effect (you have more enchantments than %s)" % [sk.name, _name(target)])
			return false
	if not r.has("remove_gate"):
		return true
	var g = r.remove_gate
	if g is String and g.begins_with("foe:"):  # RM-2: a gate on the foe target ("if target foe is knocked down")
		return target != null and is_instance_valid(target) and target_is(target, g.trim_prefix("foe:"))
	if g is String:
		var who = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		return who.effects.enchanted() if g == "enchanted" else target_is(who, g)
	if g is Array and g[0] == "above" and target != null and is_instance_valid(target):
		return target.health * 100 > Desc.value(int(sk.id), int(g[1]), rank) * target.max_health
	return true


static func heal_flips() -> Dictionary:
	## DS-7 (startup log): player-profession generic spells whose description turns the profession guess around.
	var n := {to_heal = 0, to_damage = 0}
	for p in range(1, 11):
		for id in Content.profession_skills(p):
			var sk: Dictionary = Content.file_skill(id)
			if kind(sk) == "spell" and heals(sk) != heals_guess(sk):
				n["to_heal" if heals(sk) else "to_damage"] += 1
	return n


static func foe_buff_count() -> int:
	## FT-1 (startup log): player-profession table skills that became "foe".
	var n := 0
	for p in range(1, 11):
		for id in Content.profession_skills(p):
			if kind(Content.file_skill(id)) == "foe":
				n += 1
	return n


static func next_spell_fails(caster, id: int, target) -> bool:
	## NT-1: caster finishes spell id on target: a hex on the caster whose description says "the next time target foe
	## casts a spell that targets an ally / a foe, the spell fails and you steal up to N health / energy" makes it fail
	## (when the target is on that side), the hex's caster steals, and the hex ends. True when the spell fails.
	if caster == null or not is_instance_valid(caster) or caster.get("effects") == null or not is_spell(preload("res://skills.gd").skill(id)):
		return false
	var ally_t: bool = target != null and is_instance_valid(target) and (target.get("hostile") == true) == (caster.get("hostile") == true)
	for h in caster.effects.sources.keys():
		if not h is int or not Defs.rules(h).has("next_spell"):
			continue
		var ns: Dictionary = Defs.rules(h).next_spell
		if (ns.side == "ally") != ally_t:
			continue
		var by_rank: Array = caster.get_meta("nt_%d" % h, [null, 0])
		Fx.end_effect(caster, h)
		caster.remove_meta("nt_%d" % h)
		var by = by_rank[0]
		var n := Desc.value(h, int(ns.pair), int(by_rank[1]))
		print("opengw skills: %s fails (%s on %s)" % [Content.skill_name(id), Content.skill_name(h), _name(caster)])
		if by != null and is_instance_valid(by) and by.alive():
			if ns.steal == "health":
				var got := steal_health(caster, by, n)  # RV-12b: life stealing (not damage)
				print("opengw skills: %s steals %d health from %s" % [_name(by), got, _name(caster)])
			else:
				var fsu = caster.get_node_or_null("Skills")
				var pool = fsu if fsu != null else (caster if caster.get("energy") != null else null)
				var got := minf(float(n), float(pool.energy)) if pool != null else 0.0
				if pool != null:
					pool.energy -= got
				var bsu = by.get_node_or_null("Skills")
				var bp = bsu if bsu != null else (by if by.get("energy") != null else null)
				if bp != null:
					bp.energy = minf(bp.energy + got, bp.energy_cap())
				print("opengw skills: %s steals %.0f energy from %s" % [_name(by), got, _name(caster)])
		return true
	return false


static func self_disable(user, id: int, rank: int) -> void:
	## SC-6 (each skill's own text): "all (of) your <signets | non-attack | non-spear attack | other attack> skills are
	## disabled for N seconds" when it is used: each such skill on the bar recharges at least that long. GUESS: a disable
	## is a recharge here, so an adrenal skill disabled this way loses its adrenaline (AD-3).
	var r := Defs.rules(id)
	var br := bar_recharge(user)
	if br.is_empty():
		return
	var SU := preload("res://skill_user.gd")
	for d in r.get("self_disable_all", [r.self_disable] if r.has("self_disable") else []):
		var secs := float(Desc.value(id, int(d.pair), rank)) if int(d.pair) else float(d.secs)
		var hit := []
		for sid in br[0]:
			sid = int(sid)
			if sid > 0 and kind_matches(String(d.what), SU.skill(sid), sid, id):
				br[1][sid] = maxf(float(br[1].get(sid, 0.0)), secs)
				hit.append(Content.skill_name(sid))
		user.set_meta("sd_hit_%d" % id, hit.size())  # SN-2: Expunge Enchantments counts them
		print("opengw skills: %s: %s skills disabled %.0f s: %s" % [Content.skill_name(id), String(d.what).replace("_", " "), secs, hit])
	if r.has("on_use_recharge"):  # SC-6 r1 (its own text): Keystone Signet (your other signets), Flourish (your attack skills)
		var u: Dictionary = r.on_use_recharge
		var done := []
		var was := 0
		for sid in br[0]:
			sid = int(sid)
			if sid > 0 and not (u.but_self and sid == id) and kind_matches(String(u.what), SU.skill(sid), sid, id):
				was += 1 if float(br[1].get(sid, 0.0)) > 0.0 else 0
				br[1][sid] = 0.0
				done.append(Content.skill_name(sid))
		print("opengw skills: %s: recharged %s" % [Content.skill_name(id), done])
		if r.has("recharged_energy"):  # GP-1 Flourish: N energy per skill it recharged (one that was recharging)
			var pool = energy_pool(user)
			var e := Desc.value(id, int(r.recharged_energy), rank) * was if pool != null else 0
			if pool != null:
				pool.energy = minf(pool.energy + float(e), pool.energy_cap())
			print("opengw skills: %s: +%d energy (%d recharged)" % [Content.skill_name(id), e, was])


static func _cannot(caster, sk: Dictionary, target, rank: int, r: Dictionary) -> void:
	## CA-1: "<who> cannot <use signets / shouts or chants / cast spells / attack>" for the skill's duration (effects.gd
	## cannot); "ends if the target takes damage" ends it then (effects.took_damage); "you cannot be the target of
	## (enemy) spells" on you.
	var id := int(sk.id)
	var secs := duration(sk, rank)
	for c in r.get("cannot", []):
		var on: Array = []
		match String(c.who):
			"self":
				on = [caster]
			"foe":
				on = [target] if target != null and is_instance_valid(target) and target.alive() else []
			"foe_nearby":
				on = ([target] + _area_foes(target, "nearby", caster)) if target != null and is_instance_valid(target) and target.alive() else []
			"adjacent":
				on = everyone(caster.get_tree()).filter(func(a): return a.alive() and a.get("hostile") != caster.get("hostile") \
					and a.dist(caster) <= Content.range_in("adjacent", 156.0))  # RV-9: a foe's reaches you too
		for o in on:
			var s: float = secs * (o.effects.resistance() if o != caster else 1.0)  # NR-1
			Fx.buff(o, "cannot_" + String(c.what), id, 1.0, s)
			if r.get("cannot_ends_on_damage", false):
				Fx.buff(o, "end_on_damage", id, 1.0, s)
			print("opengw skills: %s: %s cannot %s for %.0f s%s" % [sk.name, _name(o), {"signet": "use signets", "shout": "use shouts or chants",
				"spell": "cast spells", "attack": "attack"}[String(c.what)], s, " (until it takes damage)" if r.get("cannot_ends_on_damage", false) else ""])
	if r.has("untargetable"):
		Fx.buff(caster, "untargetable_" + String(r.untargetable), id, 1.0, secs)
		print("opengw skills: %s: %s can't be the target of %sspells for %.0f s" % [sk.name, _name(caster), "enemy " if r.untargetable == "enemy" else "", secs])


static func cannot_use(who, sk: Dictionary, target = null) -> String:
	## CA-1: why who can't use sk on target now ("" = it can): a "cannot ..." effect on who, or a target that can't be the
	## target of (enemy) spells.
	if who == null or not is_instance_valid(who) or who.get("effects") == null:
		return ""
	var t := int(sk.get("type", -1))
	var S := preload("res://skills.gd")
	if not S.profession_ok(who, sk):
		return "wrong profession"  # T6
	if "resurrect" in S.purpose(int(sk.get("id", 0)), []) and preload("res://spirit.gd").covering(who, preload("res://spirit.gd").FROZEN_SOIL):
		return "can't resurrect here (Frozen Soil)"  # NR-2
	if who.effects.cannot("signet") and t == S.SIGNET_TYPE:
		return "can't use signets"
	if who.effects.cannot("shout") and t in S.SHOUT_TYPES:
		return "can't use shouts or chants"
	if who.effects.cannot("spell") and is_spell(sk):
		return "can't cast spells"
	if who.effects.cannot("attack") and preload("res://skill_user.gd").is_attack(sk):
		return "can't attack"
	if preload("res://bundle.gd").holding(who) and (preload("res://skill_user.gd").is_attack(sk) or preload("res://skill_defs.gd").bow_ride(int(sk.get("id", 0)))):
		return "Your hands are full"  # BU-1 (wiki "Bundle": weapons disabled, no attack skills); UI-L14 greys them
	if is_spell(sk) and target != null and is_instance_valid(target) and target != who and target.get("effects") != null:
		if target.effects.cannot("untargetable_all") or (target.effects.cannot("untargetable_enemy") and target.get("hostile") != who.get("hostile")):
			return "%s can't be the target of spells" % _name(target)
	return ""


static func attack_damage(t, dmg: int, by) -> void:
	## RD-1: a weapon or attack-skill hit: the damage is an attack's while it is dealt (Life Bond takes half of it).
	attack_hit = true
	var M := preload("res://mods.gd")
	dmg = preload("res://spirit.gd").shelter(t, dmg)  # EM-1 Shelter
	damage_dtype = M.damage_type(M.weapon_of(by)) if by != null and is_instance_valid(by) else ""  # TG-5 D
	Fx.damage(t, dmg, by)
	attack_hit = false
	damage_dtype = ""
	grasp_moving(by, t)  # DE-2 Harrier's Grasp
	if by != null and is_instance_valid(by) and by.alive() and t.get("effects") != null and is_instance_valid(t):  # SJ-1
		for id in t.effects.boosts.get("struck", {}).keys():
			var v := int(t.effects.boosts.struck[id][0])
			print("opengw skills: %s: %s struck %s: knocked down%s" % [Content.skill_name(id), _name(by), _name(t), ", takes %d" % v if v else ""])
			Fx.knock_down(by, -1.0, t)
			if v > 0:
				var src = t.get_meta("struck_by_%d" % id, t)
				var hit: int = load("res://actor.gd").typed_hit(v, v, 3 * int(src.level if is_instance_valid(src) else t.level), by, String(Defs.rules(id).struck.dtype), 0.0)
				Fx.damage(by, hit, src if is_instance_valid(src) else t)
		for id in t.effects.boosts.get("struck_blind", {}).keys():  # RT-1: Weapon of Shadow
			Fx.condition(by, "blind", float(t.effects.boosts.struck_blind[id][0]), t)
			print("opengw skills: %s: %s struck %s: Blinded" % [Content.skill_name(id), _name(by), _name(t)])
		if is_melee(by):  # TF-1 Tainted Flesh: a melee striker catches its condition
			for id in t.effects.boosts.get("melee_struck", {}).keys():
				var cond := String(t.get_meta("melee_struck_cond_%d" % id, "disease"))
				Fx.condition(by, cond, float(t.effects.boosts.melee_struck[id][0]), t)
				print("opengw skills: %s: %s struck %s in melee: %s" % [Content.skill_name(id), _name(by), _name(t), cond])


static func auspicious_after(who, id: int) -> void:
	## EM-2e Auspicious Incantation: "the next spell you cast is disabled for an additional N seconds, and you gain N% of
	## that spell's Energy cost" (its table cost), then it ends.
	var fx = who.get("effects") if who != null and is_instance_valid(who) else null
	if fx == null or fx.boosts.get("auspicious", {}).is_empty() or not is_spell(load("res://skills.gd").skill(id)):
		return
	var aid = fx.boosts.auspicious.keys()[0]
	var rk := int(fx.boosts.auspicious[aid][0])
	var ar: Dictionary = Defs.rules(int(aid)).auspicious
	var extra := float(Desc.value(int(aid), int(ar.secs), rk))
	var br := bar_recharge(who)
	if not br.is_empty():
		br[1][id] = float(br[1].get(id, 0.0)) + extra
	var gain := roundi(float(load("res://skills.gd").skill(id).get("energy_cost", 0)) * float(Desc.value(int(aid), int(ar.pct), rk)) / 100.0)
	var pool = energy_pool(who)
	if pool != null:
		pool.energy = minf(float(pool.energy) + gain, float(pool.energy_cap()))
	print("opengw skills: %s: %s recharges %.0f s longer; %s gains %d energy" % [Content.skill_name(int(aid)), Content.skill_name(id), extra, _name(who), gain])
	fx.end_skill(int(aid))


static func _named_conditions(caster, sk: Dictionary, rank: int, r: Dictionary) -> void:
	## SC-8 (each skill's own text): the named conditions removed from you or your allies in earshot (and "one additional
	## condition"), and a condition its user suffers.
	if r.has("cure_list"):
		var cn: Dictionary = r.cure_list
		var who: Array = [caster]
		if cn.who == "allies_earshot":
			who = party_of(caster).filter(func(a): return is_instance_valid(a) \
				and a.alive() and a.get("hostile") == caster.get("hostile") and (a == caster or caster.dist(a) <= Content.range_in("earshot_aggro", 1000.0)))
		for w in who:
			var gone := []
			for c in cn.conds:
				if w.effects.conditions.has(c):
					w.effects.remove_condition(c)
					gone.append(c)
			for k in int(cn.extra):
				var left: Array = w.effects.conditions.keys()
				if left:
					w.effects.remove_condition(left[0])
					gone.append(left[0])
			if gone:
				cond_removed = true  # HE-2: "if a condition is removed"
			print("opengw skills: %s: %s loses %s" % [sk.name, _name(w), gone])
	if r.has("self_cond"):
		var e: Array = r.self_cond
		var secs := float(Desc.value(int(sk.id), int(e[1]), rank)) if int(e[1]) else float(e[2])
		Fx.condition(caster, String(e[0]), secs, caster)
		print("opengw skills: %s: %s suffers %s for %.0f s" % [sk.name, _name(caster), e[0], secs])


static func area_tick(id: int, o, source) -> void:
	## EL-2: a ground effect's tick just struck o: Lightning Storm interrupts it; Maelstrom ("interrupts spell-casting
	## when it hits", DR-3's interrupt_text) interrupts it if it is casting.
	var r: Dictionary = Defs.rules(id)
	if r.has("attacking_tick") and o.alive() and target_is(o, "attacking"):  # GP-3 Mystic Sandstorm: "attacking foes take an additional N"
		var S = load("res://skills.gd")
		var sk: Dictionary = S.skill(id)
		var extra := Desc.value(id, int(r.attacking_tick), S.rank(source, sk.get("attribute")) if is_instance_valid(source) else 0)
		Fx.damage(o, extra, source)
		print("opengw skills: %s: %s is attacking: +%d (GP-3)" % [Content.skill_name(id), _name(o), extra])
	if r.has("knockdown_text") and not r.knockdown_text.is_empty() and o.alive() and o.get("effects") != null \
			and gate_open(source, o, r.knockdown_text, {id = id}, 0):  # KD-6: Unsteady Ground "attacking foes struck", Earth Vortex "using a skill when struck"
		print("opengw skills: %s: %s is knocked down (%s)" % [Content.skill_name(id), _name(o), r.knockdown_text])
		Fx.knock_down(o, -1.0, source)
	if not o.has_method("interrupt") or not o.alive():
		return
	if r.get("interrupt_tick", false) or (r.has("interrupt_text") and gate_open(source, o, r.interrupt_text, {id = id}, 0)):
		print("opengw skills: %s interrupts %s (tick)" % [Content.skill_name(id), _name(o)])
		Fx.interrupt(o, Content.skill_name(id))


static func spirit_hit(spirit, t) -> void:
	## SP-2 (the ritual's client text): a spirit's attack just landed on t: Dissonance interrupts it; Wanderlust knocks a
	## stationary foe down and the spirit loses its pair's health (at its caster's rank).
	var rid := int(spirit.get_meta("ritual", 0))
	var sh: Dictionary = Defs.rules(rid).get("spirit_hit", {}) if rid else {}
	if sh.is_empty() or not t.alive():
		return
	if sh.get("interrupt", false) and t.has_method("interrupt"):
		print("opengw skills: %s's spirit interrupts %s" % [Content.skill_name(rid), _name(t)])
		Fx.interrupt(t, Content.skill_name(rid))
	if sh.has("knockdown_still") and target_is(t, "not_moving"):
		var S = load("res://skills.gd")
		var c = (spirit.get_meta("caster") if spirit.has_meta("caster") else null)
		var cost: int = Desc.value(rid, int(sh.knockdown_still), S.rank(c, S.skill(rid).get("attribute")) if c != null and is_instance_valid(c) else 0)
		print("opengw skills: %s's spirit knocks down %s (stationary); the spirit loses %d health" % [Content.skill_name(rid), _name(t), cost])
		Fx.knock_down(t)
		spirit.health = maxi(spirit.health - cost, 0)
		if spirit.health <= 0:
			Fx.damage(spirit, 0, null)


static func give_sn2(caster, sk: Dictionary, target, rank: int) -> void:
	## SN-2 (from apply): Shameful Fear's move_dot on the foe (boost [damage, seconds], meta move_dot_by); Shadow Form's
	## ench_reduce / deal_cap on you; Deadly Haste's half_haste on you; Expunge Enchantments' extra strips (one per skill its
	## use disabled: self_disable left the count in meta sd_hit_<id>).
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	var id := int(sk.get("id", 0))
	if r.has("move_dot") and target != null and is_instance_valid(target) and target.get("effects") != null and target != caster:
		Fx.hold(target, "move_dot", id, [float(Desc.value(id, int(r.move_dot), rank)), duration(sk, rank) * target.effects.resistance()])
		target.set_meta("move_dot_by", caster)
	for key in ["ench_reduce", "deal_cap"]:
		if r.has(key) and caster.get("effects") != null:
			Fx.hold(caster, key, id, [float(Desc.value(id, int(r[key]), rank)), duration(sk, rank)])
	if r.has("half_haste") and caster.get("effects") != null:
		Fx.hold(caster, "half_haste", id, [float(Desc.value(id, int(r.half_haste.cast), rank)) / 100.0, duration(sk, rank)])
		caster.set_meta("half_haste_recharge", float(Desc.value(id, int(r.half_haste.recharge), rank)) / 100.0)
	if r.get("strip_per_disabled", false) and target != null and is_instance_valid(target) and target.get("effects") != null:
		var n := int(caster.get_meta("sd_hit_%d" % id, 0))
		var gone := 0
		gone = target.effects.lose("enchantment", n)  # SL-1
		print("opengw skills: %s: %d more enchantment(s) off %s (%d skills disabled) (SN-2)" % [sk.name, gone, _name(target), n])


static func wire_tick(bearer) -> void:
	## SN-3 Scorpion Wire (effects _physics_process): its caster more than 900 from the bearer: the caster steps to it and
	## it is knocked down, once.
	var held: Dictionary = bearer.effects.boosts.get("wire", {})
	if held.is_empty():
		return
	var by = (bearer.get_meta("sn3_by_wire") if bearer.has_meta("sn3_by_wire") else null)  # GM-1
	if by == null or not is_instance_valid(by) or not by.alive():
		return
	var id = held.keys()[0]
	if by.dist(bearer) <= float(held[id][0]):
		return
	bearer.effects.spend("wire", id)
	step_next_to(by, bearer, Content.skill_name(int(id)))
	Fx.knock_down(bearer)


static func augury_hit(bearer, amount: int) -> void:
	## SN-3 Augury of Death (take_damage, the amount about to land): the hit that first takes the bearer below N% of its
	## Health: a Deep Wound for N seconds on it, and its caster steps to it; once.
	var held: Dictionary = bearer.effects.boosts.get("augury", {})
	if held.is_empty() or amount <= 0:
		return
	var id = held.keys()[0]
	var line := float(held[id][0]) * float(bearer.max_health)
	if float(bearer.health) < line or float(bearer.health - amount) >= line:
		return
	bearer.effects.spend("augury", id)
	Fx.condition(bearer, "deep_wound", float(bearer.get_meta("augury_wound", 5.0)))
	print("opengw skills: %s: %s drops below %.0f%%: Deep Wound (SN-3)" % [Content.skill_name(int(id)), _name(bearer), line * 100.0 / maxf(float(bearer.max_health), 1.0)])
	step_next_to((bearer.get_meta("sn3_by_augury") if bearer.has_meta("sn3_by_augury") else null), bearer, Content.skill_name(int(id)))


static func on_skill_hit(caster, sk: Dictionary, target, rank: int) -> void:
	## SN-1, when an attack skill hits target: a dual attack (skill table combo 3) by the mark's caster knocks a Mark of
	## Instability foe down (and spends it); "all adjacent foes take N damage" (adjacent_hit) to each foe next to target.
	if target == null or not is_instance_valid(target) or target.get("effects") == null:
		return
	var rs: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if rs.has("reap_splash") and not target.effects.conditions.is_empty():  # GP-3 Reap Impurities
		var gone: String = target.effects.conditions.keys()[0]
		target.effects.remove_condition(gone)
		var rv := Desc.value(int(sk.id), int(rs.reap_splash), rank)
		var n := 0
		for o in foes_of(caster):
			if o != target and o.dist(target) <= Content.range_in("adjacent", 156.0):
				Fx.damage(o, rv, caster)
				n += 1
		print("opengw skills: %s: %s loses %s; %d adjacent foe(s) take %d holy (GP-3)" % [sk.name, _name(target), gone, n, rv])
	if rs.has("chill_splash") and int(target.health) < int(caster.health):  # GP-3 Chilling Victory
		var chv := Desc.value(int(sk.id), int(rs.chill_splash), rank)
		var n2 := 0
		for o in foes_of(caster):
			if o == target or o.dist(target) <= Content.range_in("adjacent", 156.0):
				Fx.damage(o, chv, caster)
				n2 += 1
		print("opengw skills: %s: %s has less health than you: %d foe(s) take %d cold (GP-3)" % [sk.name, _name(target), n2, chv])
	if rs.has("cripple_splash") and target.effects.conditions.has("crippled"):  # SN-2 Jungle Strike: a foe that was Crippled
		var cv := Desc.value(int(sk.id), int(rs.cripple_splash), rank)
		for o in foes_of(caster):
			if o == target or o.dist(target) <= Content.range_in("adjacent", 156.0):
				Fx.damage(o, cv, caster)
		print("opengw skills: %s: the Crippled foe and its adjacent foes take %d (SN-2)" % [sk.name, cv])
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if r.has("adjacent_hit"):
		var v := Desc.value(int(sk.id), int(r.adjacent_hit), rank)
		for o in foes_of(caster):
			if o != target and o.dist(target) <= Content.range_in("adjacent", 156.0):
				Fx.damage(o, v, caster)
				print("opengw skills: %s: %s takes %d (adjacent)" % [sk.name, _name(o), v])


static func used_skill(user, id: int) -> void:
	## PR-1: user just used skill id: a "next_use" charge whose kind matches (attack skill / spell / signet / shout or chant)
	## pays out (energy, a heal, a hex or condition off) and is spent.
	if user == null or not is_instance_valid(user) or user.get("effects") == null:
		return
	if not user.effects.boosts.get("attack_unhex", {}).is_empty():  # AV-1: a Dervish (profession 10) attack skill takes a hex off
		var ask: Dictionary = preload("res://skills.gd").skill(id)
		if int(ask.get("profession", 0)) == 10 and preload("res://skill_user.gd").is_attack(ask):
			if user.effects.lose("hex", 1) > 0:  # SL-1
				print("opengw skills: %s loses a hex (%s: %s) (AV-1)" % [_name(user), Content.skill_name(int(user.effects.boosts.attack_unhex.keys()[0])), ask.get("name", id)])
	var held: Dictionary = user.effects.boosts.get("next_use", {})
	if held.is_empty():
		return
	var sk: Dictionary = preload("res://skills.gd").skill(id)
	var t := int(sk.get("type", -1))
	var kinds := {"attack skill": preload("res://skill_user.gd").is_attack(sk), "spell": is_spell(sk), "signet": t == preload("res://skills.gd").SIGNET_TYPE,
		"shout": t in preload("res://skills.gd").SHOUT_TYPES}
	for cid in held.keys():
		var nu: Dictionary = Defs.rules(int(cid)).get("next_use", {})
		if nu.is_empty() or not kinds.get(nu.kind, false):
			continue
		var rank := int(held[cid][0])
		user.effects.spend("next_use", cid)
		if int(nu.energy) > 0:
			var pool = energy_pool(user)
			if pool != null:
				pool.energy = minf(pool.energy + Desc.value(int(cid), int(nu.energy), rank), pool.energy_cap())
		if int(nu.heal) > 0:
			Fx.heal(user, roundi(Desc.value(int(cid), int(nu.heal), rank) * user.effects.heal_mult()))
		if nu.unhex:
			user.effects.lose("hex", 1)  # SL-1
		if nu.cure:
			user.effects.lose("condition", 1)
		print("opengw skills: %s's %s pays out (%s: %s) (PR-1)" % [_name(user), Content.skill_name(int(cid)), nu.kind, sk.get("name", id)])


static func _cond_transfer(caster, sk: Dictionary, target, rank: int, c: Dictionary) -> void:
	## NE-1 (its own text): "transfer all / N negative condition(s) [with P% of their remaining durations] from yourself
	## to target [touched] foe [and all adjacent foes]": each moved condition leaves you and lands on each of them. Which N
	## of several: the oldest first (GUESSES).
	var n: int = Desc.value(int(sk.id), int(c.count), rank) if int(c.count) else 1000
	var pct: float = float(Desc.value(int(sk.id), int(c.pct), rank)) / 100.0 if int(c.pct) else 1.0
	var to: Array = [target] + (_area_foes(target, "adjacent", caster) if c.adjacent else [])
	var moved := []
	for id in caster.effects.conditions.keys().slice(0, n):
		var secs := float(caster.effects.conditions[id]) * pct
		caster.effects.remove_condition(id)
		for o in to:
			Fx.condition(o, id, secs, caster)
		moved.append("%s %.0f s" % [id, secs])
	print("opengw skills: %s: transfers %s to %d foe(s)" % [sk.name, ", ".join(moved) if moved else "nothing", to.size()])
