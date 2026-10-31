## Approximate effects for skills with no hand-written behaviour (player.gd covers a few by id): driven only by the
## the client exe skill table (CACHE/skills.json via Content.file_skill): type, profession, attribute, energy, activation,
## recharge, scale and duration at rank 0 and 15. constants.json generic_skills maps the table's type number to a
## kind (status guess):
##   attack  - the next weapon hit adds the scaled number
##   spell   - the scaled number as damage to your foe target; a healing profession's spells heal instead
##   hex     - your foe target degenerates only as its text says (EM-1b: no default) for the scaled duration
##   buff    - you regenerate (generic_skills.buff_pips) for the scaled duration
##   ritual  - (type 22, RT-1) a stand-in spirit of the scaled level for the scaled duration (spirit.gd)
##   foe     - (FT-1) a "buff" type with target byte 5 whose description gives damage or a condition: on your foe
## Every use logs "approximate"; the tooltip says so. Works for every campaign's skills (professions 1-10): only the
## table numbers are used.

extends "res://generic_skill_5.gd"

static func apply(player, sk: Dictionary, target, value: int, rank: int) -> void:
	var prev := begin_application()  # EF-2
	_apply_in_app(player, sk, target, value, rank)
	end_application(prev)


static func _apply_in_app(player, sk: Dictionary, target, value: int, rank: int) -> void:
	if preload("res://skill_defs.gd").cast(int(sk.get("id", 0)), player, target, rank):
		return  # a skill with a record or a script of its own (skill_defs.gd) runs only that
	## WP-9: while an enchantment is applied, duration() lengthens it for its caster's weapon (every path: buff, boosts).
	var was = [_ench_by, _ench_id, _extend]
	_extend = 1.0
	var fx0 = player.get("effects") if player != null and is_instance_valid(player) else null
	var sid := int(sk.get("id", 0))
	if fx0 != null and is_enchantment(sk) and int(sk.get("profession", 0)) == DERVISH and not fx0.boosts.get("ench_next_longer", {}).is_empty():
		var eid = fx0.boosts.ench_next_longer.keys()[0]  # EM-1 Extend Enchantments: "your next Dervish enchantment lasts N% longer" (once)
		_extend = 1.0 + float(fx0.boosts.ench_next_longer[eid][0])
		fx0.spend("ench_next_longer", eid)
		print("opengw skills: %s lasts %.0f%% longer (Extend Enchantments)" % [sk.name, (_extend - 1.0) * 100.0])
	if fx0 != null and fx0.skill_type(sid) in [15, 27] and not fx0.boosts.get("shout_use_longer", {}).is_empty():
		_extend = 1.0 + float(fx0.boosts.shout_use_longer.values().map(func(v): return float(v[0])).max())  # EM-1 Vocal Was Sogolon
	if is_enchantment(sk) or fx0 != null and fx0.skill_type(sid) in [15, 27]:
		_ench_by = player
		_ench_id = sid
	var snap_was := _attack_snap
	_attack_snap = _snap_attacking(player)
	_apply_all(player, sk, target, value, rank)
	_ench_by = was[0]
	_ench_id = was[1]
	_extend = was[2]
	_self_area_knockdowns(player, sk, target, rank)
	_attack_snap = snap_was


static func _apply_all(player, sk: Dictionary, target, value: int, rank: int) -> void:
	var cwr: Dictionary = Defs.rules(int(sk.get("id", 0))).get("cure_wave", {})
	if not cwr.is_empty():
		_cure_wave(player, sk, cwr, rank)  # EL-2: Crystal Wave (its own rule: the plain approximation would hit the target)
		return
	if kind(sk) == "attack" and not player.has_method("gain_xp") and target != null and is_instance_valid(target):
		var roll: String = preload("res://combat.gd").roll_hit(player, target, int(sk.get("id", 0)), String(player.attack_kind()) if player.has_method("attack_kind") else "")
		if roll != "hit":  # FX-3: an AI's attack skill misses (blind) or is blocked like yours (it never did)
			print("opengw combat: %s's %s %s %s" % [_name(player), sk.get("name", ""), "misses" if roll == "miss" else "is blocked by", _name(target)])
			load("res://body.gd").emit_attack_miss(player, target, int(sk.get("id", 0)), roll == "blocked")
			return
	shadow_step(player, sk, target)  # SH-1: first (the rest lands from the new spot)
	give_attune(player, sk, rank)  # TG-3
	give_next(player, sk, target, rank)  # NX-1
	give_next_use(player, sk, rank)  # PR-1
	give_instead(player, sk, target, rank)  # PR-3
	var rw: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if rw.has("end_below"):  # GP-2 Illusion of Weakness: "you lose N health" (not damage), then it ends below the share
		var lose: int = Desc.value(int(sk.id), int(rw.self_lose), rank)
		player.health = maxi(1, player.health - lose)
		Fx.buff(player, "end_below", int(sk.id), float(rw.end_below), duration(sk, rank))
		print("opengw skills: %s: %s loses %d health; ends below %d%%" % [sk.name, _name(player), lose, roundi(float(rw.end_below) * 100.0)])
	give_sn1(player, sk, target, rank)  # SN-1
	give_sn2(player, sk, target, rank)  # SN-2
	give_sn3(player, sk, target, rank)  # SN-3
	if Defs.rules(int(sk.get("id", 0))).get("attack_unhex", false) and player.get("effects") != null:  # AV-1 Avatar of Dwayna, while it lasts
		Fx.hold(player, "attack_unhex", int(sk.id), [1.0, duration(sk, rank)])
	give_armor(player, sk, rank)  # AM-1
	if preload("res://effects.gd").skill_type(int(sk.get("id", 0))) == TRAP_TYPE and not heals(sk):
		preload("res://trap.gd").set_trap(player, sk, value, rank)  # TR-5: set on the ground; its effect when it goes off
		return
	var dot: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if dot.get("recharge_if_more_health", false) and target != null and is_instance_valid(target) and target.health > player.health:
		var br := bar_recharge(player)  # SC-6 1b (its own text): "if that foe had more Health than you, it recharges instantly"
		if br:
			br[1][int(sk.id)] = 0.0
			print("opengw skills: %s recharges instantly (%s had %d Health, you %d)" % [sk.name, _name(target), target.health, player.health])
	if dot.has("recharge_if_moving") and target != null and is_instance_valid(target) and target_is(target, "moving"):
		var brm := bar_recharge(player)  # AS-2 (its own text): "this spell recharges N% faster if cast on a moving foe"
		if brm and brm[1].has(int(sk.id)):
			var pct: int = Desc.value(int(sk.id), int(dot.recharge_if_moving), rank)
			brm[1][int(sk.id)] = float(brm[1][int(sk.id)]) * (1.0 - pct / 100.0)
			print("opengw skills: %s recharges %d%% faster (%s is moving): %.1f s" % [sk.name, pct, _name(target), brm[1][int(sk.id)]])
	if dot.get("at_you", false):
		target = player  # MS-3: "at your location"
	if dot.get("area_dot", false) and kind(sk) == "spell" and target != null and is_instance_valid(target) and target.alive():
		var dsecs := float(dot.get("dot_secs", duration(sk, rank)))
		if dot.get("double_if_enchanted", false) and player.effects.enchanted():
			dsecs *= 2.0  # TG-5 A: "if you are enchanted when you cast this spell, it lasts twice as long" (Mystic Sandstorm)
			print("opengw skills: %s lasts twice as long (%.0f s): you are enchanted" % [sk.name, dsecs])
		var reach_key := String(dot.overcast_area) if dot.has("overcast_area") and float(player.get("overcast") if player.get("overcast") != null else 0.0) > 0.0 else String(dot.area_foes)  # EM-2f Lava Font
		var ae = preload("res://area_dot.gd").cast(player, target.global_position, Content.range_in(reach_key, 0.0),
			dsecs, desc_damage(sk, value, rank), String(sk.name),
			Desc.dtype(int(sk.id)), pen_with_bundle(Desc.penetration(int(sk.id)), player, sk), int(sk.id))  # AO-1: a ground effect, not one hit; RV-3: typed
		if dot.has("area_drain"):
			ae.energy_loss = Desc.value(int(sk.id), int(dot.area_drain), rank)  # SC-2 phase 3: per second, each foe inside
			print("opengw skills: %s: and %d energy loss each second (SC-2)" % [sk.name, ae.energy_loss])
		desc_condition(player, sk, target, rank)
		return
	if Defs.rules(int(sk.get("id", 0))).has("adjacent_block"):  # WR-1 (810)
		preload("res://ward.gd").aura(player, sk, rank, duration(sk, rank), int(Defs.rules(int(sk.id)).adjacent_block))
		return
	if kind(sk) == "ward":
		preload("res://ward.gd").ward(player, sk, rank, duration(sk, rank))  # WR-1: its description's effects live in the ward
		return
	if kind(sk) == "well":
		preload("res://well.gd").well(player, sk, rank, duration(sk, rank))  # NW-1: its description's effects live in the well
		return
	_apply(player, sk, target, value, rank)
	_cast_on(player, sk, target, rank)  # PS-1
	_cast_once(player, sk, rank)  # TG-5 phase A
	_phase_e_cast(player, sk, target, rank)  # TG-5 phase E
	desc_extras(player, sk, target, rank)  # DS-2
	if kind(sk) == "attack" and not player.has_method("gain_xp"):
		on_skill_hit(player, sk, target, rank)  # SN-1: an AI's attack skill lands here (yours on the hit, player.gd)
		load("res://body.gd").emit_attack_hit(player, target, int(sk.get("id", 0)), 0, false)  # FX-2: an AI's attack skill (lead: same as yours)
	desc_trigger(player, sk, target, rank)  # TG-1
	_damage_hooks(player, sk, target, rank)  # TG-5 D
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	var k := kind(sk)
	if r.has("area_share") and target != null and is_instance_valid(target):  # HX-2c: 75% of the target's damage to adjacent foes, only that
		if gate_open(player, target, r.get("damage_gate", []), sk, rank):
			var sv := roundi(desc_damage(sk, value, rank, player, target) * float(r.area_share))
			var side2: bool = target.get("hostile") == true
			for o in player.get_tree().get_nodes_in_group("actors") + player.get_tree().get_nodes_in_group("players"):
				if o != target and o != player and o.alive() and (o.get("hostile") == true) == side2 and target.dist(o) <= Content.range_in("adjacent", 156.0):
					var sd: int = load("res://actor.gd").typed_hit(sv, sv, 3 * player.level, o, Desc.dtype(int(sk.id)), Desc.penetration(int(sk.id)), player, true)
					Fx.damage(o, sd, player)
					print("opengw skills: %s: %s takes %d (75%% of the target's)" % [sk.name, _name(o), sd])
	elif r.has("area_foes") and k in ["spell", "hex", "attack", "foe"] and target != null and is_instance_valid(target):
		var reach := Content.range_in(String(r.area_foes), 0.0)  # DS-5: formulas.json ranges
		var hit := 0
		var side: bool = target.get("hostile") == true
		for o in player.get_tree().get_nodes_in_group("actors") + player.get_tree().get_nodes_in_group("players"):
			if o != target and o != player and o.alive() and (o.get("hostile") == true) == side and target.dist(o) <= reach:
				_apply(player, sk, o, value, rank)
				if r.get("trigger", {}).get("each", false):
					desc_trigger(player, sk, o, rank)  # TG-5 E: "whenever each foe ..." (Mark of Rodgort) on every foe it hexed
				if r.get("per", {}).get("count") == "ench_target":
					per_damage(player, sk, o, rank, r.per, 0.0)  # SC-1 #3: each foe counts its own enchantments
				hit += 1
		print("opengw skills: %s: approximate (from description): %d more foe(s) %s the target (%.0f)" % [sk.name, hit, String(r.area_foes).replace("_", " "), reach])
	var allies := 0  # PA-1 Leadership: allies (not the caster) this reached
	var overcast_party: bool = r.get("party_if_overcast", false) and float(player.get("overcast") if player.get("overcast") != null else 0.0) > 0.0  # TG-5 A: Swirling Aura
	if (r.has("area_party") or overcast_party) and k == "buff":
		var reach := Content.range_in("earshot_aggro", 1000.0)
		var done = ally_for(player, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else player
		var n := 0
		for m in party_of(player):
			if is_instance_valid(m) and m != done and m.alive() and player.dist(m) <= reach and (m.get("hostile") == true) == (player.get("hostile") == true):
				_force_on = m
				_apply(player, sk, m, value, rank)
				desc_extras(player, sk, m, rank)
				desc_trigger(player, sk, m, rank)  # TG-5 F: each ally it reaches carries its trigger ("Fall Back!")
				_force_on = null
				n += 1
		print("opengw skills: %s: approximate (from description): on %d more party member(s) in earshot" % [sk.name, n])
		allies = n + (1 if done != player else 0)
	elif k == "buff" and int(sk.get("target_type", 0)) in ALLY_TARGETS and ally_for(player, target) != player:
		allies = 1
	preload("res://skills.gd").leadership(player, sk, allies)  # PA-1


static func mirror_stance(by, stance_id: int) -> void:
	## TG-5 G: Mirrored Stance: its caster enters the stance the hexed foe just used (at the caster's own rank).
	if by == null or not is_instance_valid(by) or not by.alive():
		return
	var sk: Dictionary = preload("res://skills.gd").skill(stance_id)
	var rank: int = preload("res://skills.gd").rank(by, sk.get("attribute"))
	print("opengw skills: Mirrored Stance: %s enters %s too" % [_name(by), sk.get("name", stance_id)])
	apply(by, sk, by, preload("res://skills.gd").scaled_at(sk, rank), rank)
