## generic_skill.gd, part 2 of 6: whole functions moved unedited from the one file (tools/splitcheck.py); each calls only into the parts below it

extends "res://generic_skill_1.gd"

static func kind(sk: Dictionary) -> String:
	if not sk.get("generic", false):
		return ""
	if int(sk.get("type", -1)) == 22:
		return "ritual"  # RT-1: the table's ritual type (scale 1 at rank 0 = the spirit's level; spirit.gd)
	if int(sk.get("type", -1)) == 11:
		return "ward"  # WR-1: a stationary area at the caster (ward.gd), not a hit on the target
	if int(sk.get("type", -1)) == WELL_TYPE:
		return "well"  # NW-1: a ground effect at a corpse (well.gd), not a hit on the foe target
	if Defs.rules(int(sk.get("id", 0))).has("minion"):
		return "minion"  # MN-1: a corpse animates (minion.gd, approximate)
	if Defs.rules(int(sk.get("id", 0))).has("item"):
		return "item"  # BU-1: an item spell: its ashes in the caster's hands (bundle.gd)
	var k := String(cfg().get("kinds", {}).get(str(int(sk.get("type", -1))), "buff"))
	if k == "buff" and int(sk.get("target_type", 0)) == 5:  # FT-1: a foe-targeted "buff" its description says hurts
		var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
		if not causes(sk).is_empty() or r.has("damage") or r.has("steal") or "interrupt" in preload("res://skills.gd").purpose(int(sk.get("id", 0)), []) or r.has("interrupt_text") or r.has("knockdown_text") or r.has("strip") or r.has("drain") or r.has("energy_steal") or r.has("per"):  # DS-4, DS-6, DS-8; SC-1 #3; DR-3
			return "foe"
	return k


static func duration(sk: Dictionary, rank: int) -> float:
	var d := _duration(sk, rank)
	if _ench_by != null and is_instance_valid(_ench_by) and int(sk.get("id", -1)) == _ench_id and _ench_by.get("effects") != null \
			and not _ench_by.effects.boosts.get("ench_longer", {}).is_empty() and int(sk.get("profession", 0)) == 3:
		d *= 1.0 + float(_ench_by.effects.boosts.ench_longer.values()[0][0]) / 100.0  # EM-1d Blessed Aura: your Monk enchantments
	if _ench_by != null and is_instance_valid(_ench_by) and int(sk.get("id", -1)) == _ench_id:
		if is_enchantment(sk):  # EM-1: shouts / chants come here for _extend only
			d = preload("res://mods.gd").enchant_seconds(_ench_by, d)  # WP-9: every path of this enchantment (boosts too)
			var tq = preload("res://spirit.gd").covering(_ench_by, preload("res://spirit.gd").TRANQUILITY)
			if tq:  # NR-2 Tranquility: "expire N% faster" (time runs 1 + N% as fast: GUESSES)
				d /= 1.0 + preload("res://spirit.gd").pair(tq, preload("res://spirit.gd").TRANQUILITY, 2) / 100.0
		return d * _extend  # EM-1: Extend Enchantments, Vocal Was Sogolon
	return d


static func heals(sk: Dictionary) -> bool:
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if r.has("heal") != r.has("damage"):
		return r.has("heal")  # DS-7: the description says heal or damage, not both: over the profession guess
	return heals_guess(sk)


static func _maintain(caster, on, id: int, pips: int) -> void:
	## MT-1: one bearer per caster and skill; a recast moves it (the old bearer loses it).
	end_maintained(caster, id, false)
	on.effects.sources[id] = pips
	start_effect(on, id, caster)  # EF-2: a maintained enchantment starts on its bearer too
	var held: Array = caster.get_meta("maintained", [])
	held.append([on, id])
	caster.set_meta("maintained", held)


static func upkeep(caster, energy: float, pips: float, dt := 0.0) -> float:
	## UK-1 (wiki "Upkeep"): each maintained enchantment costs its caster 1 energy regeneration pip, on top of EX-1's
	## overcast. Drops (newest first) what can't be kept: a bearer beyond compass range, degeneration past 10 pips, or
	## the last one draining an empty pool. -> the caster's net pips.
	for h in caster.get_meta("maintained", []).duplicate():
		var away: bool = is_instance_valid(h[0]) and not Game.reaches(caster, h[0], COMPASS)
		if h.size() < 3:
			h.append(0.0)  # MT-2: seconds the bearer has been past compass range
		h[2] = h[2] + dt if away else 0.0
		if not is_instance_valid(h[0]) or h[2] > (RECALL_GRACE_S if int(h[1]) == RECALL else RANGE_GRACE_S):
			print("opengw skills: %s: out of compass range" % Content.skill_name(h[1]))
			end_maintained(caster, h[1])
	var held: Array = caster.get_meta("maintained", [])
	while not held.is_empty() and (pips - held.size() < -10.0 or (energy <= 0.0 and pips - held.size() < 0.0)):
		print("opengw skills: %s: can't pay its upkeep (%s energy, %+.0f pips)" % [Content.skill_name(held[-1][1]), "no" if energy <= 0.0 else "%.0f" % energy, pips - held.size()])
		end_maintained(caster, held[-1][1])
		held = caster.get_meta("maintained", [])
	var per := 2 if preload("res://spirit.gd").covering(caster, preload("res://spirit.gd").NATURES_RENEWAL) else 1  # NR-2: twice as much to maintain
	var cap := float(Content.knob_min1("energy_pips_cap"))  # EN-3 (wiki "Energy"): regeneration and degeneration capped at 10 pips
	return clampf(pips - held.size() * per, -cap, cap)  # EN-3: the upkeep drops above use the pre-cap figure


static func use_kinds(sk: Dictionary) -> Array:
	## TG-5 B: what kind of skill use this is for "whenever you use a signet / cast a weapon spell on an ally" triggers.
	var t := int(sk.get("type", -1))
	var out := []
	if t == preload("res://skills.gd").SIGNET_TYPE:
		out.append("signet")
	if t == 3:
		out.append("stance")  # TG-5 G: Mirrored Stance (the table's stance type)
	if is_spell(sk) and Content.txt(sk.get("attribute", "")) in preload("res://glyph.gd").elemental_names():  # AI-9 / ST-1: a skill with no attribute
		out.append("elemental_spell")  # TG-5 H: Mist Form
		out.append("cost:%d" % (int(sk.energy_cost) if sk.get("energy_cost") != null else 0))
	if t == preload("res://skills.gd").WEAPON_SPELL_TYPE and int(sk.get("target_type", 0)) in ALLY_TARGETS:
		out.append("weapon_spell_ally")
	return out


static func damaged(bearer, amount: int, from, only_steal := false) -> void:
	## TG-5 D, after the damage: heal (and adjacent allies), its caster's energy (by damage type), end when the
	## caster's Health is below N%, blind the attacker (an attack).
	if amount <= 0 or bearer.get("effects") == null or not bearer.alive():
		return
	for id in bearer.effects.damage_hooks.keys():
		if not bearer.effects.sources.has(id):
			bearer.effects.damage_hooks.erase(id)
			continue
		var h: Dictionary = bearer.effects.damage_hooks[id]
		var od: Dictionary = h.od
		if only_steal and not od.has("steal"):
			continue  # RV-12b: a life steal fires only the "damage or life steal" hooks
		var by = h.by if h.by != null and is_instance_valid(h.by) else null
		if od.has("end_below") and by != null and by.health * 100 < by.max_health * int(od.end_below_n):
			Fx.end_effect(bearer, id)
			bearer.effects.sources.erase(id)
			bearer.effects.damage_hooks.erase(id)
			print("opengw skills: %s ends (%s below %d%% Health)" % [Content.skill_name(id), _name(by), int(od.end_below_n)])
			continue
		if od.has("heal"):
			var who := [bearer]
			if od.get("adjacent", false):
				for o in party_of(bearer):
					if o != bearer and is_instance_valid(o) and o.alive() and (o.get("hostile") == true) == (bearer.get("hostile") == true) and bearer.dist(o) <= Content.range_in("adjacent", 156.0):
						who.append(o)
			for w in who:
				Fx.heal(w, int(od.heal_n))
			print("opengw skills: %s: %d healed for %d" % [Content.skill_name(id), who.size(), int(od.heal_n)])
		if od.has("bearer_energy"):  # MK-1 Balthazar's Spirit: "target ally gains ... 1 energy after taking damage"
			var bp = energy_pool(bearer)
			if bp != null:
				bp.energy = minf(bp.energy + int(od.bearer_energy), bp.energy_cap())
			print("opengw skills: %s: %s gains %d energy" % [Content.skill_name(id), _name(bearer), int(od.bearer_energy)])
		if od.has("bearer_adrenaline_n"):  # BS-1 Balthazar's Spirit: the adrenaline (the bonus pair at the caster's rank, in adrenaline units)
			var su = bearer if bearer.has_method("gain_adrenaline") else bearer.get_node_or_null("Skills")
			if su != null:
				su.gain_adrenaline(int(od.bearer_adrenaline_n))
			print("opengw skills: %s: %s gains %d adrenaline" % [Content.skill_name(id), _name(bearer), int(od.bearer_adrenaline_n)])
		if od.has("caster_energy") and by != null:
			if not od.has("types") or damage_dtype in od.types:
				var pool = energy_pool(by)
				if pool != null:
					pool.energy = minf(pool.energy + int(od.caster_energy), pool.energy_cap())
				print("opengw skills: %s: %s gains %d energy" % [Content.skill_name(id), _name(by), int(od.caster_energy)])
		if od.has("steal") and from != null and is_instance_valid(from) and from.get("effects") != null and from.alive() and (from.get("hostile") == true) != (bearer.get("hostile") == true):
			var got := steal_health(from, bearer, int(od.steal_n))  # RT-1: Weapon of Remedy: once; RV-12b: life stealing
			var cured := 0
			for c in bearer.effects.conditions.keys().slice(0, int(od.get("cure", 0))):
				bearer.effects.remove_condition(c)
				cured += 1
			print("opengw skills: %s: %s steals %d from %s, loses %d condition(s)" % [Content.skill_name(id), _name(bearer), got, _name(from), cured])
			if od.get("once", false):
				Fx.end_effect(bearer, id)
				bearer.effects.sources.erase(id)
				bearer.effects.damage_hooks.erase(id)
			continue
		if od.has("blind_attacker") and attack_hit and from != null and is_instance_valid(from) and from.get("effects") != null and "blind" in causes(skill_rec(id)):
			Fx.condition(from, "blind", float(od.blind_attacker_n), bearer)
	damage_dtype = ""  # (read once)


static func steal_health(from, to, n: int) -> int:
	## RV-12b (wiki "Life stealing": "does not count as damage or healing, therefore it ignores armor and bypasses most
	## forms of protection"; more than the foe has: it "will lose all of its health plus 1, and your character will gain
	## exactly that much"): health moves from from to to; no armor, reductions, damage hooks, damage monitor or heal
	## modifiers. Lethal: the death runs through take_damage with life_loss set (kill credit, cries, drops). -> gained.
	if n <= 0 or from == null or not is_instance_valid(from) or not from.alive():
		return 0
	if (float(from.get("untouchable")) > 0.0 if from.get("untouchable") != null else preload("res://actor.gd").game_s() < float(from.get_meta("untouchable_until", -1.0))):
		return 0  # LO-1 (foil): just back at a shrine: untouchable; take_damage would refuse the death but the gain still came
	if from.get("effects") != null and from.effects.damage_to_heal(n):
		return 0  # Reversal of Fortune, Life Sheath: "the next time ... takes damage or life steal", healed instead
	var got := n
	if n >= int(from.health):
		got = int(from.health) + 1  # "all of its health plus 1"
		life_loss = true
		Fx.damage(from, int(from.health), to)
		life_loss = false
	else:
		from.health -= n
	if to != null and is_instance_valid(to) and to.alive():
		Fx.heal(to, got)
	if from.alive():
		damaged(from, got, to, true)  # Weapon of Remedy: "takes damage or life steal" (only those hooks)
	return got


static func _cast_once(caster, sk: Dictionary, rank: int) -> void:
	## TG-5 phase A (desc_rules _cast_once): "when you cast this ...": once, at the cast, around the caster.
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if not (r.has("cast_burst") or r.has("cast_blind") or r.has("cast_cure")):
		return
	var reach := Content.range_in("nearby", 240.0)
	var foes := []
	for o in caster.get_tree().get_nodes_in_group("actors") + caster.get_tree().get_nodes_in_group("players"):
		if is_instance_valid(o) and o != caster and o.alive() and (o.get("hostile") == true) != (caster.get("hostile") == true) and caster.dist(o) <= reach:
			foes.append(o)
	if r.has("cast_burst"):
		var n := Desc.value(int(sk.id), int(r.cast_burst.pair), rank)
		for o in foes:
			Fx.damage(o, load("res://actor.gd").typed_hit(n, n, 3 * int(caster.level), o, String(r.cast_burst.dtype)), caster)
		print("opengw skills: %s: %d nearby foe(s) struck for %d %s (when cast)" % [sk.name, foes.size(), n, r.cast_burst.dtype])
	if r.has("cast_blind") and "blind" in causes(sk):  # DR-2: the table lists blind
		var secs := float(Desc.value(int(sk.id), int(r.cast_blind), rank))
		for o in foes:
			Fx.condition(o, "blind", secs, caster)
		print("opengw skills: %s: %d nearby foe(s) blinded for %.0f s (when cast)" % [sk.name, foes.size(), secs])
	if r.has("cast_cure"):
		var gone := []
		if caster.effects.conditions.has(String(r.cast_cure.named)):
			caster.effects.remove_condition(String(r.cast_cure.named))
			gone.append(r.cast_cure.named)
		for c in caster.effects.conditions.keys().slice(0, int(r.cast_cure.more)):
			caster.effects.remove_condition(c)
			gone.append(c)
		print("opengw skills: %s: %s is relieved of %s (when cast)" % [sk.name, _name(caster), ", ".join(gone) if gone else "nothing"])


static func near_spirit_recharge(who, sk: Dictionary, base: float) -> float:
	## RT-2 Ghostly Haste: a spell cast while within earshot of a spirit recharges N% faster.
	if who == null or who.get("effects") == null or who.effects.boosts.get("near_spirit_recharge", {}).is_empty() or not is_spell(sk):
		return base
	var near: bool = who.get_tree().get_nodes_in_group("spirits").any(func(sp): return is_instance_valid(sp) and sp.alive() and who.dist(sp) <= Content.range_in("earshot_aggro", 1000.0))
	return base * (1.0 - who.effects._boost("near_spirit_recharge")) if near else base


static func on_end(bearer, id: int, by) -> void:
	## GC-3 (the description's "when ... ends" clause): the condition it names goes on the bearer's nearby / adjacent foes,
	## or on the bearer itself ("that foe": a hex's), when the effect ends; only a condition the table lists (DR-2).
	var rr: Dictionary = Defs.rules(id)
	if rr.has("end_strike") and bearer != null and is_instance_valid(bearer) and bearer.has_meta("end_strike_%d" % id):  # HX-2b
		var es: Array = bearer.get_meta("end_strike_%d" % id)
		bearer.remove_meta("end_strike_%d" % id)
		var st: Dictionary = rr.end_strike
		var src = es[0] if es[0] != null and is_instance_valid(es[0]) else null
		var v := Desc.value(id, int(st.pair), int(es[1]))
		if st.get("per_second", false):
			v *= maxi(1, int(load("res://actor.gd").game_s() - float(es[2])))  # Rising Bile: N for each second it was on
		var who: Array = [bearer] if bearer.alive() else []
		var area_v := v
		if String(st.area) != "":
			area_v = roundi(v * int(st.pct) / 100.0)
			for o in bearer.get_tree().get_nodes_in_group("actors") + bearer.get_tree().get_nodes_in_group("players"):
				if o != bearer and is_instance_valid(o) and o.alive() and (o.get("hostile") == true) == (bearer.get("hostile") == true) \
						and bearer.dist(o) <= Content.range_in(String(st.area), 240.0):
					who.append(o)
		for o in who:
			var amount := v if o == bearer else area_v
			var hd: int = load("res://actor.gd").typed_hit(amount, amount, 3 * int(src.level) if src != null and src.get("level") != null else 0, o, String(st.dtype), Desc.penetration(id), src, true)
			if st.get("knockdown", false) and o == bearer:
				Fx.knock_down(o, -1.0, src)
			Fx.damage(o, hd, src)
			if st.has("cond") and o.alive():
				Fx.condition(o, String(st.cond[0]), float(Desc.value(id, int(st.cond[1]), int(es[1]))), src)
		print("opengw skills: %s ends on %s: %d foe(s) struck (%d) (HX-2b)" % [Content.skill_name(id), _name(bearer), who.size(), v])
	if rr.has("end_energy") and bearer != null and is_instance_valid(bearer) and bearer.has_meta("end_energy_%d" % id):  # HX-2a Renewing Surge
		var ee: Array = bearer.get_meta("end_energy_%d" % id)
		bearer.remove_meta("end_energy_%d" % id)
		var epool = energy_pool(ee[0]) if ee[0] != null and is_instance_valid(ee[0]) else null
		if epool != null:
			epool.energy = minf(float(epool.energy) + int(ee[1]), float(epool.energy_cap()))
			print("opengw skills: %s ends on %s: %s gains %d energy (HX-2a)" % [Content.skill_name(id), _name(bearer), _name(ee[0]), int(ee[1])])
	if rr.has("overcast_hex") and bearer != null and is_instance_valid(bearer) and bearer.alive() and bearer.has_meta("oh_hit_%d" % id):  # EM-2f Lightning Strike
		var v := int(bearer.get_meta("oh_hit_%d" % id))
		bearer.remove_meta("oh_hit_%d" % id)
		var src = by if by != null and is_instance_valid(by) else null
		var dmg: int = load("res://actor.gd").typed_hit(v, v, 3 * int(src.level) if src != null and src.get("level") != null else 0, bearer, String(rr.overcast_hex.dtype),
			Desc.penetration(id), src, true)
		print("opengw skills: %s ends on %s: struck again for %d (EM-2f)" % [Content.skill_name(id), _name(bearer), dmg])
		Fx.damage(bearer, dmg, src)
	if rr.has("verata_aura") and bearer != null and is_instance_valid(bearer):  # NE-2: "you lose your bond with any undead bound to you"
		for a in bearer.get_tree().get_nodes_in_group("minions"):
			if is_instance_valid(a) and a.alive() and a.has_meta("verata_aura") and a.get_meta("verata_aura") == bearer:
				a.remove_meta("verata_aura")
				preload("res://minion.gd").free_from(a)
	if rr.has("recall") and bearer != null and is_instance_valid(bearer) and bearer.has_meta("recall_to"):  # SN-3 Recall ends
		var ally = bearer.get_meta("recall_to")
		var secs := float(bearer.get_meta("recall_secs", 0.0))
		bearer.remove_meta("recall_to")
		if ally != null and is_instance_valid(ally) and ally.alive():
			step_next_to(bearer, ally, Content.skill_name(id))
		var br := bar_recharge(bearer)
		if not br.is_empty():
			for sid in br[0]:
				if int(sid) > 0:
					br[1][int(sid)] = maxf(float(br[1].get(int(sid), 0.0)), secs)
		print("opengw skills: %s ends: all of %s's skills disabled %.0f s (SN-3)" % [Content.skill_name(id), _name(bearer), secs])
	if rr.has("early_cure") and bearer != null and is_instance_valid(bearer) and bearer.get("effects") != null:  # AV-1 Enchanted Haste
		var n := Desc.value(id, int(rr.early_cure), preload("res://skills.gd").rank(by, preload("res://skills.gd").skill(id).get("attribute")) if by != null else 0)
		bearer.effects.lose("condition", n)  # SL-1
		print("opengw skills: %s ends early on %s: up to %d condition(s) off (AV-1)" % [Content.skill_name(id), _name(bearer), n])
	if rr.has("end_transfer") and bearer != null and is_instance_valid(bearer) and bearer.alive():  # DE-2 Grenth's Fingers
		var by_rank = by if by != null and is_instance_valid(by) else bearer
		var S9 := preload("res://skills.gd")
		var n: int = Desc.value(id, int(rr.end_transfer.count), S9.rank(by_rank, S9.skill(id).get("attribute")))  # its caster's rank, as the other end effects
		var to := everyone(bearer.get_tree()).filter(func(o): return o != bearer and o.alive() and (o.get("hostile") == true) != (bearer.get("hostile") == true) \
			and bearer.dist(o) <= Content.range_in("nearby", 240.0))
		var moved := []
		for cid in bearer.effects.conditions.keys().slice(0, n):
			var secs := float(bearer.effects.conditions[cid])
			bearer.effects.remove_condition(cid)
			for o in to:
				Fx.condition(o, cid, secs, bearer)
			moved.append(cid)
		print("opengw skills: %s ends: %s passed to %d nearby foe(s)" % [Content.skill_name(id), moved, to.size()])
	if rr.has("revenge") and bearer != null and is_instance_valid(bearer) and bearer.alive():  # MK-2 Vengeance: it dies
		bearer.set_meta("no_dp_once", true)
		Fx.damage(bearer, bearer.health, null)
		print("opengw skills: %s ends: %s dies" % [Content.skill_name(id), _name(bearer)])
	if rr.get("end_res_random", false) and bearer != null and is_instance_valid(bearer):
		_end_res_random(bearer, by)
	if bearer != null and is_instance_valid(bearer) and bearer.get("effects") != null and is_enchantment(preload("res://skills.gd").skill(id)):
		bearer.effects.on_action(["ench_ended"] + (["lost_dervish_ench"] if int(preload("res://skills.gd").skill(id).get("profession", 0)) == 10 else []))  # TG-4b
	if bearer != null and is_instance_valid(bearer) and bearer.get("effects") != null and bearer.effects.skill_type(id) in [15, 27]:
		bearer.effects.on_action(["shout_ended"])  # TG-5 F: a shout or chant (table types 15, 27) ended on it (the Finales)
	if by != null and is_instance_valid(by) and by.has_meta("sh1_from_%d" % id):  # SH-1: "you return to your original location"
		by.global_position = by.get_meta("sh1_from_%d" % id)
		by.remove_meta("sh1_from_%d" % id)
		print("opengw skills: %s ends: %s returns (SH-1)" % [Content.skill_name(id), _name(by)])
	if not is_instance_valid(bearer) or not bearer.alive():  # RV-6: a dead bearer's effects ended at its death (GUESSES)
		return
	_heal_on_end(bearer, id, by)  # HE-1
	if Defs.rules(id).has("end_adrenaline_melee") and bearer.get("bar") is Array:  # GP-1 Defensive Stance: a strike per melee attack skill
		var S1 = load("res://skills.gd")
		var n := 0
		for sid in bearer.bar:
			var s1: Dictionary = S1.skill(int(sid)) if int(sid) > 0 else {}
			if not s1.is_empty() and S1.is_attack_skill(s1) and str(s1.get("attribute", "")) in MELEE_ATTRS:
				n += 1
		n = mini(n, Desc.value(id, int(Defs.rules(id).end_adrenaline_melee), S1.rank(bearer, S1.skill(id).get("attribute"))))
		if n > 0 and bearer.has_method("gain_adrenaline"):
			bearer.gain_adrenaline(n * 25)  # a strike of adrenaline is 25 points (skills.gd strikes_of)
		print("opengw skills: %s ends: %s gains %d strike(s) of adrenaline" % [Content.skill_name(id), _name(bearer), n])
	if Defs.rules(id).has("end_health_per_energy"):  # EL-2: Ether Prodigy: lose N health per point of energy you have
		var S0 = load("res://skills.gd")
		var per: int = Desc.value(id, int(Defs.rules(id).end_health_per_energy), S0.rank(bearer, S0.skill(id).get("attribute")))
		var pool = energy_pool(bearer)
		var loss: int = per * int(pool.energy if pool != null else 0.0)
		print("opengw skills: %s ends: %s loses %d health (%d per energy)" % [Content.skill_name(id), _name(bearer), loss, per])
		if loss >= bearer.health:
			Fx.damage(bearer, bearer.health, null)
		elif loss > 0:
			bearer.health -= loss
	if Defs.rules(id).get("end_interrupt_adjacent", false):  # DR-8: "when this enchantment ends, all adjacent foes are interrupted"
		for o in _foes_near(bearer, "adjacent"):
			print("opengw skills: %s ends: interrupts %s" % [Content.skill_name(id), _name(o)])
			Fx.interrupt(o, Content.skill_name(id))
	var ce := int(Defs.rules(id).get("cure_on_end", 0))
	if ce > 0:  # RM-2 (1540): "when this enchantment ends, you are cured of N conditions"
		var S2 = load("res://skills.gd")
		var crank: int = S2.rank(by, S2.skill(id).get("attribute")) if by != null and is_instance_valid(by) else 0
		var cn := Desc.value(id, ce, crank)
		var gone := 0
		for cid in bearer.effects.conditions.keys().slice(0, cn):
			bearer.effects.remove_condition(cid)
			gone += 1
		print("opengw skills: %s ends: %s cured of %d condition(s) (RM-2)" % [Content.skill_name(id), _name(bearer), gone])
	if Defs.rules(id).get("end_recharge", false):
		var who = by if by != null and is_instance_valid(by) else bearer  # SC-6 2: "when it ends, <it> is recharged"
		var br := bar_recharge(who)
		if br:
			br[1][id] = 0.0
			print("opengw skills: %s ends: recharged" % Content.skill_name(id))
	var oe: Dictionary = Defs.rules(id).get("on_end", {})
	if oe.is_empty():
		return
	var S = load("res://skills.gd")  # at run time (skills.gd preloads this script)
	var sk: Dictionary = S.skill(id)
	if not causes(sk).is_empty() and not oe.condition in causes(sk).map(func(x): return CAUSES.get(x, x)):
		return  # the table lists other conditions; DR-5: one that lists none takes the text's (as DR-3/4)
	var rank: int = S.rank(by, sk.get("attribute")) if by != null and is_instance_valid(by) else 0
	var secs := float(Desc.value(id, int(oe.pair), rank))
	var hit := []
	if oe.who == "bearer":
		hit = [bearer] if bearer.alive() else []
	else:
		var reach := Content.range_in(String(oe.who), 0.0)
		for o in bearer.get_tree().get_nodes_in_group("actors") + bearer.get_tree().get_nodes_in_group("players"):
			if o != bearer and o.alive() and (o.get("hostile") == true) != (bearer.get("hostile") == true) and bearer.dist(o) <= reach:
				hit.append(o)
	for o in hit:
		Fx.condition(o, oe.condition, secs, by if by != null and is_instance_valid(by) else null)
	print("opengw skills: %s ends: %s for %.0f s on %d (GC-3)" % [Content.skill_name(id), oe.condition, secs, hit.size()])


static func gate_open(caster, target, g: Array, sk: Dictionary, rank: int) -> bool:
	## GC-1..4, DM-1: a description gate ([] = none) on the target's state or (self_*) the caster's.
	if g.is_empty():
		return true
	match g[0]:
		"has":
			return target.effects.conditions.has(g[1])
		"more_energy":  # GC-4: the caster's energy against the target's
			return float(caster.get("energy") if caster.get("energy") != null else 0.0) > float(target.get("energy") if target.get("energy") != null else 0.0)
		"below":  # GC-2: under the description's health percentage (a pair)
			return target.health * 100 < Desc.value(int(sk.id), int(g[1]), rank) * target.max_health
		"below_pct":  # DM-1: a fixed percentage
			return target.health * 100 < int(g[1]) * target.max_health
		"above_pct":
			return target.health * 100 > int(g[1]) * target.max_health
		"self_enchanted":  # DM-1: the caster's own state
			return caster.effects.enchanted()
		"self_not_enchanted":
			return not caster.effects.enchanted()
		"self_stance":
			return caster.effects.has_type(3)
		"self_no_stance":  # RT-1
			return not caster.effects.has_type(3)
		"self_weapon_spell":
			return caster.effects.has_type(25)
		"self_overcast":
			return float(caster.get("overcast") if caster.get("overcast") != null else 0.0) > 0.0
		"water_hex":  # HX-2c Freezing Gust: another Water Magic hex (not this one, itself a Water Magic hex)
			return water_hexed(target, int(sk.get("id", 0)))
		"not_water_hex":
			return not water_hexed(target, int(sk.get("id", 0)))
		"self_spirit_or_corpse":  # HX-2c Lamentation: "if you are within earshot of a spirit or corpse"
			return near_spirit(caster) or corpse_in_earshot(caster)
	return g.size() == 1 and target_is(target, g[0])


static func inert(sk: Dictionary) -> bool:
	## EL-1: an approximate spell whose table number is 0 at every rank and whose description gives it nothing to do
	## (no damage pair, condition, knockdown, energy or boost): casting it does nothing here.
	if not sk.get("generic", false) or sk.get("scaling", []).is_empty():
		return false
	var sc: Dictionary = sk.scaling[0]
	if float(sc.r0) != 0.0 or float(sc.r12) != 0.0:
		return false
	if not causes(sk).is_empty():
		return false  # CT-3: the table says it causes a condition
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if "interrupt" in preload("res://skills.gd").purpose(int(sk.get("id", 0)), []) or r.has("interrupt_text") or r.has("knockdown_text"):
		return false  # DR-2: the table says it interrupts; DR-3: its text interrupts or knocks down
	for k in ["damage", "energy", "energy_regen", "energy_regen_flat", "move", "attack", "move_flat", "attack_flat", "slow_move", "slow_attack", "armor", "degen", "steal", "block", "block_flat", "block_next", "reduce_pct", "reduce_flat", "reduce_first", "deal_less", "attr_plus", "attr_pct", "sacrifice_more", "minion_share", "minion_conditions", "reduce_from", "block_adrenaline", "no_block", "block_skills", "next_spell", "next_recharge", "heal_on_end", "foe_cure", "augury", "recall", "wire", "per_dagger", "cripple_splash", "move_dot", "ench_reduce", "deal_cap", "strip_per_disabled", "half_haste", "early_cure", "attack_unhex", "adjacent_hit", "miss_unless", "unblock_blind", "touch_fail", "dps_cap", "knock_instead", "res_each", "dur_each", "next_use", "adjacent_block", "foe_fast", "move_if_removed", "cure_on_end", "cure_named", "heal_party", "low_save", "heal_mod", "heal_if", "fatal_save", "unblock", "strip", "cure", "unhex", "heal", "drain", "energy_steal", "max_health", "self_heal", "attack_dtype", "draw_conditions", "draw_conditions_all", "heal_out", "revenge", "end_res_random", "res_health", "spirit_transfer", "feast", "reclaim", "spirit_ward", "near_spirit_recharge", "next_attr", "item_bonus", "hit_cap_pct", "reverse_next", "knock_back", "spell_break", "ench_longer", "recharge_per_kd", "reduce_per_rank", "end_adrenaline_melee", "recharged_energy", "regen_per_cond", "lich", "attr_plus_pair", "undead_heal", "no_table_knockdown", "self_gain_if", "kd_gain", "arrow_fast", "two_arrows", "cond_longer_bow", "pet_run", "attrs_zero", "sacrifice_twice", "party_armor_projectile"]:
		if r.has(k):
			return false
	return true


static func per_before(caster, target, r: Dictionary) -> Dictionary:
	## SC-1 #3: what a phase-2 count needs from before the skill's own removals.
	var count := String(r.get("per", {}).get("count", ""))
	if count == "ench_self_lost":
		return {n = per_count(caster, null, "ench_self", 0.0)}
	if count == "cond_moved" and target != null and is_instance_valid(target) and target.get("effects"):  # MK-1b Draw Conditions
		return {n = target.effects.conditions.size()}
	if count == "hex_cond_removed" and target != null and is_instance_valid(target) and target.get("effects"):  # MK-2 Purge Signet
		var fx0 = target.effects
		return {n = fx0.conditions.size() + fx0.sources.keys().filter(func(id): return id is int and int(fx0.sources[id]) < 0).size()}
	if count == "necro_hex_removed" and target != null and is_instance_valid(target) and target.get("effects"):
		var fx = target.effects
		return {n = fx.sources.keys().filter(func(id): return id is int and int(fx.sources[id]) < 0 \
			and int(Content._ref("skills").get(str(id), {}).get("profession", 0)) == 4).size()}  # 4: Necromancer
	return {}


static func per_damage(caster, sk: Dictionary, target, rank: int, per: Dictionary, lost: float) -> int:
	## SC-1 #3: amount x count damage on target (capped by the max pair), the type its clause names (else typeless).
	if target == null or not is_instance_valid(target) or not target.alive():
		return 0
	var n := per_count(caster, target, String(per.count), lost)
	var v := per_amount(sk, rank, per) * n
	if per.has("max"):
		v = mini(v, Desc.value(int(sk.id), int(per.max), rank))
	if v <= 0:
		print("opengw skills: %s: approximate (from description): no %s on %s, no extra damage" % [sk.name, String(per.count).replace("_", " "), _name(target)])
		return 0
	var dt := Content.txt(per.get("dtype", ""))
	var dmg: int = load("res://actor.gd").typed_hit(v, v, 3 * caster.level, target, dt if dt else "typeless", 0.0, caster, is_spell(sk))  # RED-2
	print("opengw skills: %s: approximate (from description): %d for each of %d (%s) hits %s for %d" % [sk.name, per_amount(sk, rank, per), n, String(per.count).replace("_", " "), _name(target), dmg])
	preload("res://dmgmon.gd").by(int(sk.id))
	Fx.damage(target, dmg, caster)
	return dmg


static func res_each(caster, sk: Dictionary, who, rank: int) -> bool:
	## PR-2 Signet of Return: "resurrect target party member with N% Health and N% Energy for each party member within
	## earshot": both shares times the living party members within earshot of the caster (you too), capped at 100%.
	var spec = Defs.rules(int(sk.get("id", 0))).get("res_each")
	var pool = energy_pool(who)
	if spec == null:
		return false
	var n := party_of(caster).filter(func(m): return is_instance_valid(m) and m != who and m.alive() \
		and caster.dist(m) <= Content.range_in("earshot_aggro", 1000.0)).size()
	var hp := clampf(float(Desc.value(int(sk.id), int(spec.health), rank)) * n, 0.0, 100.0)
	var en := clampf(float(Desc.value(int(sk.id), int(spec.energy), rank)) * n, 0.0, 100.0)
	who.revive(maxi(1, roundi(who.max_health * hp / 100.0)))
	if pool != null:
		pool.energy = pool.energy_cap() * en / 100.0
	print("opengw party: %s returns %s with %d%% health, %d%% energy (%d in earshot) (PR-2)" % [_name(caster), _name(who), roundi(hp), roundi(en), n])
	return true


static func grasp_moving(by, t) -> void:
	## DE-2 Harrier's Grasp ("attacks against moving foes also Cripple those foes for N s ... ends after you apply Cripple M
	## times"): an attack of the bearer hit t.
	if by == null or not is_instance_valid(by) or by.get("effects") == null or t == null or not is_instance_valid(t) or not t.alive():
		return
	for hid in by.effects.boosts.get("atk_moving", {}).keys():
		if not target_is(t, "moving"):
			continue
		Fx.condition(t, "crippled", float(by.effects.boosts.atk_moving[hid][0]), by)
		var left: int = int(by.get_meta("atk_moving_n_%d" % hid, 0)) - 1
		by.set_meta("atk_moving_n_%d" % hid, left)
		print("opengw skills: %s: %s (moving) crippled (%d left)" % [Content.skill_name(hid), _name(t), maxi(left, 0)])
		if left <= 0:
			Fx.end_effect(by, hid)


static func apply_if_removed(caster, sk: Dictionary, target, rank: int) -> void:
	## DE-1 (each Dervish skill's own text): what it adds "if an enchantment was removed in this way", once per cast, right
	## after DV-1 removed (or didn't) one of the caster's enchantments. Its extra damage is a second hit after the base one.
	var ir: Dictionary = Defs.rules(int(sk.get("id", 0))).get("if_removed", {})
	if ir.is_empty() or not ench_removed or caster == null or not is_instance_valid(caster):
		return
	var key := "%d:%d" % [Engine.get_physics_frames(), int(sk.id)]
	if caster.get_meta("de1_done", "") == key:
		return
	caster.set_meta("de1_done", key)
	var id := int(sk.id)
	var dt := Desc.dtype(id)
	var foe_ok: bool = target != null and is_instance_valid(target) and target.alive() and (target.get("hostile") == true) != (caster.get("hostile") == true)
	if ir.has("damage") and foe_ok:
		var v := Desc.value(id, int(ir.damage), rank)
		Fx.damage(target, load("res://actor.gd").typed_hit(v, v, 3 * int(caster.level), target, dt if dt else "", 0.0, caster, is_spell(sk)), caster)
		print("opengw skills: %s: an enchantment was removed: +%d more damage" % [sk.name, v])
	if ir.get("strip_stance", false) and foe_ok:
		for sid in target.effects.sources.keys() + _boost_ids(target):
			if sid is int and target.effects.skill_type(sid) == 3:  # the table's stance type
				Fx.end_effect(target, sid)
				print("opengw skills: %s: %s loses a stance (%s)" % [sk.name, _name(target), Content.skill_name(sid)])
				break
	if ir.has("recharge_pct"):
		var pct: int = int(ir.recharge_pct.flat) if ir.recharge_pct.has("flat") else Desc.value(id, int(ir.recharge_pct.pair), rank)
		var rch = caster.get("_recharge") if caster.get("_recharge") != null else (caster.get_node("Skills")._recharge if caster.has_node("Skills") else null)
		if rch != null and rch.has(id):
			rch[id] = float(rch[id]) * (1.0 - pct / 100.0)
			print("opengw skills: %s: recharges %d%% faster (%.1f s)" % [sk.name, pct, float(rch[id])])
	if ir.has("adjacent_damage") and foe_ok:
		var av := Desc.value(id, int(ir.adjacent_damage), rank)
		for o in _area_foes(target, "adjacent", caster):
			Fx.damage(o, load("res://actor.gd").typed_hit(av, av, 3 * int(caster.level), o, dt if dt else "", 0.0, caster, is_spell(sk)), caster)
		print("opengw skills: %s: adjacent foes take %d" % [sk.name, av])
	if ir.has("unhex"):
		var gone: int = caster.effects.lose("hex", Desc.value(id, int(ir.unhex), rank))  # SL-1
		print("opengw skills: %s: %s loses %d hex(es)" % [sk.name, _name(caster), gone])
	if ir.has("area_strip"):
		var asd := Desc.value(id, int(ir.area_strip.damage), rank)
		var hit := 0
		for o in everyone(caster.get_tree()):
			if o != caster and o.alive() and (o.get("hostile") == true) != (caster.get("hostile") == true) and caster.dist(o) <= Content.range_in("nearby", 240.0):
				for eid in enchantments_on(o).slice(0, int(ir.area_strip.n)):
					Fx.end_effect(o, eid)
				Fx.damage(o, load("res://actor.gd").typed_hit(asd, asd, 3 * int(caster.level), o, String(ir.area_strip.dtype), 0.0, caster, is_spell(sk)), caster)
				hit += 1
		print("opengw skills: %s: %d nearby foe(s) lose %d enchantment(s) and take %d" % [sk.name, hit, int(ir.area_strip.n), asd])
	if ir.has("strip_hit") and foe_ok:
		var es: Array = enchantments_on(target)
		if es:
			Fx.end_effect(target, es[0])
		print("opengw skills: %s: %s loses %d enchantment(s)" % [sk.name, _name(target), mini(1, es.size())])


static func ally_for(caster, target):
	## AB-1: who an ally-targeted buff lands on: the caster's own ally if one is targeted, else the most hurt one of its
	## side in casting range (party and players, or a foe's group), else the caster.
	var hostile: bool = caster.get("hostile") == true
	if target != null and is_instance_valid(target) and target != caster and target.alive() and (target.get("hostile") == true) == hostile:
		return target
	var side: Array = caster.get("group") if hostile and caster.get("group") != null else \
		party_of(caster)  # GR-1: its party (you and your party members; a foe's side without minions / spirits)
	var reach: float = Content.range_in("casting", float(Content.value("party_ai", {}).get("cast_range", 1000)))
	var best = caster
	for a in side:
		if is_instance_valid(a) and a != caster and a.alive() and caster.dist(a) <= reach \
				and float(a.health) / a.max_health < float(best.health) / best.max_health:
			best = a
	return best


static func block_reaction(holder, by, id: int, rank: int, blocked := 0) -> void:
	## BL-3: holder's "block the next attack" (skill id) just blocked by's attack: the description's damage on the
	## attacker, then the conditions / knockdown the skill table says it causes (CT-3, DR-2), on that attacker.
	var sk: Dictionary = preload("res://skills.gd").skill(id)
	var r: Dictionary = Defs.rules(id)
	if by == null or not is_instance_valid(by) or not by.alive():
		return
	if r.has("damage"):
		var v := Desc.value(id, int(r.damage), rank)
		var dmg: int = load("res://actor.gd").typed_hit(v, v, 3 * int(holder.level), by, Desc.dtype(id), Desc.penetration(id))
		print("opengw skills: %s: %s's block strikes %s for %d" % [sk.get("name", id), _name(holder), _name(by), dmg])
		Fx.damage(by, dmg, holder)
	if not by.alive():
		return
	if r.has("block_disable") and blocked > 0:  # SC-6 2 (its own text): the blocked attack skill, N more seconds
		var br := bar_recharge(by)
		if br:
			br[1][blocked] = float(br[1].get(blocked, 0.0)) + float(r.block_disable)
			print("opengw skills: %s: %s's %s is disabled %d s more" % [sk.get("name", id), _name(by), Content.skill_name(blocked), int(r.block_disable)])
	var secs := float(Desc.value(id, r.condition[1], rank)) if r.has("condition") else condition_secs(sk)  # the description's seconds
	for c in causes(sk):  # the table's conditions; the text's "while wielding ..." gate was the block's own (effects.gd)
		if c == "knockdown":
			print("opengw skills: %s: knocks down %s" % [sk.get("name", id), _name(by)])
			Fx.knock_down(by, -1.0, holder)
		elif CAUSES.has(c):
			print("opengw skills: %s: %s on %s for %.0f s" % [sk.get("name", id), CAUSES[c], _name(by), secs])
			Fx.condition(by, CAUSES[c], secs, holder)


static func kind_matches(what: String, s: Dictionary, sid: int, id: int) -> bool:
	## SC-6 (+ r1): whether bar skill s (sid) is of the kind a "your <kind> are disabled / recharged" clause of id names.
	var SU := preload("res://skill_user.gd")
	var atk: bool = SU.is_attack(s)
	if what.begins_with("non_prof:"):
		return int(s.get("profession", 0)) != int(what.substr(9))
	if what.begins_with("attr:"):
		return Content.txt(s.get("attribute", "")).to_lower() == what.substr(5)
	if what.begins_with("prof:"):
		return int(s.get("profession", 0)) == int(what.substr(5))
	if what.begins_with("prof_ench:"):
		return int(s.get("profession", 0)) == int(what.substr(10)) and int(s.get("type", -1)) == 6
	if what.begins_with("type:"):
		return int(s.get("type", -1)) == int(what.substr(5))
	if what.begins_with("attr_foe:"):
		return Content.txt(s.get("attribute", "")).to_lower() == what.substr(9) and int(s.get("target_type", 0)) == 5
	match what:
		"offhand_dual": return int(s.get("combo", 0)) in [2, 3]
		"spell_or_binding": return is_spell(s) or (int(s.get("type", -1)) == 22 and int(s.get("profession", 0)) == 8)
		"signet": return int(s.get("type", -1)) == preload("res://skills.gd").SIGNET_TYPE
		"non_attack": return not atk
		"other_non_attack": return not atk and sid != id
		"non_spear_attack": return atk and not int(s.get("weapon_req", 0)) & 64
		"non_dagger_attack": return atk and not int(s.get("weapon_req", 0)) & 8
		"other_attack": return atk and sid != id
		"attack": return atk
		"stance_ench": return int(s.get("type", -1)) in [3, 6]
		"spell": return is_spell(s)  # CA-1: Shroud of Silence's own spells
		"self": return sid == id
		"all": return true
	return false


static func redirect(bearer, amount: int) -> int:
	## RD-1 (each skill's own text, Life Bond): "whenever target other ally takes damage from an attack, half the damage
	## is redirected to you. The damage you receive this way is reduced by N": -> what the bearer still takes.
	## RA-2: Symbiotic Bond: half of ALL damage to your pet goes to you (effects boost redirect_all).
	if amount <= 0 or bearer == null or bearer.get("effects") == null:
		return amount
	if not bearer.effects.boosts.get("minion_share", {}).is_empty():  # TG-4d Dark Bond: N% of it to your closest minion
		var mn = bearer.effects.closest_minion()
		if mn != null:
			var pct := 0.0
			for id in bearer.effects.boosts.minion_share:
				pct = maxf(pct, float(bearer.effects.boosts.minion_share[id][0]))
			var moved := int(amount * pct / 100.0)
			print("opengw skills: Dark Bond: %d of %s's %d damage goes to %s" % [moved, _name(bearer), amount, _name(mn)])
			Fx.damage(mn, moved, null)
			amount -= moved
	for id in bearer.effects.boosts.get("redirect_all", {}).keys():
		var to = bearer.get_meta("redirect_to_%d" % id) if bearer.has_meta("redirect_to_%d" % id) else null
		if to != null and is_instance_valid(to) and to.alive() and to != bearer:
			var moved := int(amount * float(bearer.effects.boosts.redirect_all[id][0]))
			print("opengw skills: %s: %d of %s's %d damage goes to %s" % [Content.skill_name(id), moved, _name(bearer), amount, _name(to)])
			var was := attack_hit
			attack_hit = false
			Fx.damage(to, moved, null)
			attack_hit = was
			amount -= moved
	if not attack_hit:
		return amount
	for c in bearer.get_tree().get_nodes_in_group("players") + bearer.get_tree().get_nodes_in_group("actors"):
		if not is_instance_valid(c) or c == bearer or not c.alive():
			continue
		for h in c.get_meta("maintained", []):
			if h[0] != bearer or not Defs.rules(int(h[1])).has("redirect"):
				continue
			var rd: Dictionary = Defs.rules(int(h[1])).redirect
			var moved := int(amount * float(rd.frac))
			var S = load("res://skills.gd")
			var less: int = Desc.value(int(h[1]), int(rd.reduce), S.rank(c, S.skill(int(h[1])).get("attribute"))) if int(rd.reduce) else 0
			print("opengw skills: %s: %d of %s's %d damage goes to %s (%d after -%d)" % [Content.skill_name(int(h[1])), moved, _name(bearer), amount,
				_name(c), maxi(moved - less, 0), less])
			attack_hit = false  # the redirected part isn't an attack on the caster
			Fx.damage(c, maxi(moved - less, 0), null)
			attack_hit = true
			return amount - moved
	return amount


static func _cure_wave(caster, sk: Dictionary, cw: Dictionary, rank: int) -> void:
	## EL-2 (Crystal Wave's text): foes adjacent to you take the first pair as damage and lose all their conditions; each
	## condition removed deals the second pair more (both through armor, the skill's type).
	var base: int = Desc.value(int(sk.id), int(cw.damage), rank)
	var per: int = Desc.value(int(sk.id), int(cw.per), rank)
	for o in _foes_near(caster, "adjacent"):
		var n: int = o.effects.conditions.size()
		o.effects.conditions.clear()
		var v := base + per * n
		var dmg: int = load("res://actor.gd").typed_hit(v, v, 3 * int(caster.level), o, Desc.dtype(int(sk.id)), Desc.penetration(int(sk.id)))
		print("opengw skills: %s: %s loses %d condition(s) and takes %d" % [sk.name, _name(o), n, dmg])
		Fx.damage(o, dmg, caster)


static func _area_foes(center, area: String, caster) -> Array:
	## AS-3: the other foes "adjacent" to / "in the area" of center (formulas.json ranges), on center's side; [] for "".
	if area == "" or center == null or not is_instance_valid(center):
		return []
	var reach := Content.range_in(area, 0.0)
	return everyone(center.get_tree()).filter(func(a): return a != center and a.alive() \
		and a.get("hostile") == center.get("hostile") and a.get("hostile") != caster.get("hostile") and a.dist(center) <= reach)  # RV-9: you too


static func foes_of(who) -> Array:
	## GR-1: every living, visible combatant on the other side from who (you included when who is a foe).
	return everyone(who.get_tree()).filter(func(a): return is_instance_valid(a) and a != who and a.alive() and a.visible \
		and (a.get("hostile") == true) != (who.get("hostile") == true))


static func per_dagger_bonus(caster, sk: Dictionary, rank: int) -> int:
	## SN-2 Blades of Steel: +N for each dagger attack (skill table combo 1-3) on the user's bar that is recharging now, up
	## to the maximum bonus.
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if not r.has("per_dagger") or caster == null:
		return 0
	var br := bar_recharge(caster)
	if br.is_empty():
		return 0
	var n := 0
	for sid in br[0]:
		sid = int(sid)
		if sid > 0 and sid != int(sk.id) and int(preload("res://skill_user.gd").skill(sid).get("combo", 0)) > 0 and float(br[1].get(sid, 0.0)) > 0.0:
			n += 1
	var v := mini(Desc.value(int(sk.id), int(r.per_dagger.pair), rank) * n, Desc.value(int(sk.id), int(r.per_dagger.max), rank))
	print("opengw skills: %s: +%d (%d recharging dagger attack(s)) (SN-2)" % [sk.name, v, n])
	return v


static func step_next_to(who, t, why: String) -> void:
	## SN-3: who Shadow Steps next to t (SH-1's spot: 100 units off t on who's side), dropping a bundle first (BU-4).
	if who == null or t == null or not is_instance_valid(who) or not is_instance_valid(t) or not who.alive():
		return
	var from: Vector3 = who.global_position
	var dir: Vector3 = Vector3(from.x - t.global_position.x, 0, from.z - t.global_position.z).normalized()
	if dir == Vector3.ZERO:
		dir = Vector3(1, 0, 0)
	var to: Vector3 = t.global_position + dir * 100.0 * Game.SCALE
	if who.has_method("nearest_walkable"):
		to = who.nearest_walkable(to)
	preload("res://bundle.gd").drop(who, "shadow step")
	who.global_position = to
	print("opengw skills: %s: %s steps to %s (SN-3)" % [why, _name(who), _name(t)])


static func skill_misses(caster, id: int) -> bool:
	## SN-1 Golden Phoenix Strike: "if you are not under the effects of an enchantment, this skill misses".
	if id <= 0 or Defs.rules(id).get("miss_unless", "") != "enchanted" or caster == null or caster.get("effects") == null:
		return false
	if caster.effects.enchanted():
		return false
	print("opengw combat: %s's %s misses (not enchanted)" % [_name(caster), Content.skill_name(id)])
	return true


static func party_of(who) -> Array:
	## GR-1 (dev-qa): the "party" a party-wide or ally skill means: on your side the players and the party members only
	## (not your minions, spirits or neutral NPCs: a skill names those when it means them); on a foe's side its own
	## creatures but its minions and spirits. Dead ones included (resurrection, bundle drops): callers filter.
	var hostile: bool = who.get("hostile") == true
	return everyone(who.get_tree()).filter(func(a): return is_instance_valid(a) and (a.get("hostile") == true) == hostile \
		and not a.has_meta("minion") and not a.is_in_group("spirits") \
		and (hostile or a.is_in_group("party") or a.is_in_group("players") or a.is_in_group("player")))


static func allies_of(who) -> Array:
	## GR-1: every living combatant on who's side (who too), you included.
	return everyone(who.get_tree()).filter(func(a): return is_instance_valid(a) and a.alive() and (a.get("hostile") == true) == (who.get("hostile") == true))


static func _verata(caster, sk: Dictionary, target, rank: int, r: Dictionary) -> void:
	## NE-2 (each skill's own text): Verata's Gaze: target hostile animated undead (minion.gd undead) with a living master
	## breaks free; without one it becomes yours, healed N. Verata's Aura: every hostile one in the area is bound to you
	## (meta verata_aura) until it ends (on_end lets them go). Their skill-table failure chance is SC-13's.
	var Mn := preload("res://minion.gd")
	var foe_side := func(a): return Mn.undead(a) and (a.get("hostile") == true) != (caster.get("hostile") == true)
	if r.has("verata_gaze") and foe_side.call(target):
		var m = target.get_meta("caster") if target.has_meta("caster") else null
		if m != null and is_instance_valid(m) and m.alive():
			Mn.free_from(target)
		else:
			Mn.bind(target, caster)
			var h: int = Desc.value(int(sk.id), int(r.verata_gaze), rank)
			Fx.heal(target, h)
			print("opengw skills: %s: %s heals %s for %d" % [sk.name, _name(caster), target.display_name, h])
	if r.has("verata_aura"):
		var reach := Content.range_in("in_the_area", 312.0)
		var n := 0
		for a in caster.get_tree().get_nodes_in_group("minions"):
			if foe_side.call(a) and caster.dist(a) <= reach:
				Mn.bind(a, caster)
				a.set_meta("verata_aura", caster)
				n += 1
		print("opengw skills: %s: %d undead bound to %s" % [sk.name, n, _name(caster)])


static func on_attack(user, id: int, t, landed: bool, rank: int, frac_before: float) -> void:
	## SC-6 1b (each skill's own text): after attack skill id hit (landed) or missed: "all your <skills / attack skills>
	## (except it) are recharged", "<it> recharges instantly" (when it strikes a foe below N% Health: frac_before is the
	## foe's Health fraction before the hit), "all your <skills / non-attack skills> are disabled for N seconds".
	var br := bar_recharge(user)
	if br.is_empty():
		return
	var SU := preload("res://skill_user.gd")
	for e in Defs.rules(id).get("on_attack", []):
		if (e.when == "hit") != landed or (float(e.below) > 0.0 and frac_before >= float(e.below)):
			continue
		var done := []
		for sid in br[0] if e.what != "self" else [id]:
			sid = int(sid)
			if sid <= 0 or (e.get("but_self", false) and sid == id):
				continue
			var s := SU.skill(sid)
			if (e.what == "attack" and not SU.is_attack(s)) or (e.what == "non_attack" and SU.is_attack(s)):
				continue
			if e.effect == "recharge":
				br[1][sid] = 0.0
			elif e.effect == "more":  # SC-6 r1: Repeating Strike
				br[1][sid] = float(br[1].get(sid, 0.0)) + float(e.secs)
			else:
				br[1][sid] = maxf(float(br[1].get(sid, 0.0)), float(Desc.value(id, int(e.pair), rank)) if int(e.pair) else float(e.secs))
			done.append(Content.skill_name(sid))
		print("opengw skills: %s %s: %s %s" % [Content.skill_name(id), "hit" if landed else "missed",
			"recharged" if e.effect == "recharge" else "disabled", done])


static func next_recharge(user, id: int, secs: float) -> float:
	## NT-1: user starts skill id: a hex on it whose description says "the next time target foe uses a skill, that skill
	## takes an additional N seconds to recharge" adds N to this recharge, then ends. -> the recharge.
	if user == null or not is_instance_valid(user) or user.get("effects") == null:
		return secs
	for h in user.effects.sources.keys():
		if h is int and Defs.rules(h).has("next_recharge"):
			var by_rank: Array = user.get_meta("nt_%d" % h, [null, 0])
			var add := float(Desc.value(h, int(Defs.rules(h).next_recharge), int(by_rank[1])))
			Fx.end_effect(user, h)
			if user.has_meta("nt_%d" % h):
				user.remove_meta("nt_%d" % h)
			print("opengw skills: %s recharges %.0f s longer (%s on %s)" % [Content.skill_name(id), add, Content.skill_name(h), _name(user)])
			return secs + add
	return secs


static func block_reaction4(holder, by, id: int, rx: Dictionary) -> void:
	## BL-4: a chance block (or 377's skill block) of skill id's just happened: the attacker's damage, the adjacent foes'
	## damage (the pairs, typeless), energy gained or lost (11: "or Distortion ends" when there's not enough), adrenaline.
	var S = load("res://skills.gd")
	var sk: Dictionary = S.skill(id)
	var by_cast = holder.get_meta("fx_by_%d" % id, holder)
	var rank: int = S.rank(by_cast if by_cast != null and is_instance_valid(by_cast) else holder, sk.get("attribute"))
	if rx.has("attacker") and by != null and is_instance_valid(by) and by.alive():
		var d := Desc.value(id, int(rx.attacker), rank)
		print("opengw skills: %s: the block strikes %s for %d (BL-4)" % [sk.get("name", id), _name(by), d])
		Fx.damage(by, d, holder)
	if rx.has("adjacent"):
		var d2 := Desc.value(id, int(rx.adjacent), rank)
		var n := 0
		for o in holder.get_tree().get_nodes_in_group("actors") + holder.get_tree().get_nodes_in_group("players"):
			if o.alive() and (o.get("hostile") == true) != (holder.get("hostile") == true) and holder.dist(o) <= Content.range_in("adjacent", 156.0):
				Fx.damage(o, d2, holder)
				n += 1
		print("opengw skills: %s: the block strikes %d adjacent foe(s) for %d (BL-4)" % [sk.get("name", id), n, d2])
	var pool = energy_pool(holder)
	if rx.has("energy") and pool != null:
		pool.energy = minf(pool.energy + float(rx.energy), pool.energy_cap())
		print("opengw skills: %s: the block gives %s %d energy (BL-4)" % [sk.get("name", id), _name(holder), int(rx.energy)])
	if rx.has("energy_loss") and pool != null:
		var lose := float(Desc.value(id, int(rx.energy_loss), rank))
		if pool.energy >= lose:
			pool.energy -= lose
			print("opengw skills: %s: the block costs %s %.0f energy (BL-4)" % [sk.get("name", id), _name(holder), lose])
		else:
			Fx.end_effect(holder, id)
			print("opengw skills: %s ends: not enough energy for the block (BL-4)" % sk.get("name", id))
	if rx.get("adrenaline", false):
		var ap = holder if holder.has_method("gain_adrenaline") else holder.get_node_or_null("Skills")
		if ap != null:
			ap.gain_adrenaline()  # "you gain adrenaline": one hit's worth (Skills.points_per_hit)
