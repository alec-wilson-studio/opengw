## generic_skill.gd, part 5 of 6: whole functions moved unedited from the one file (tools/splitcheck.py); each calls only into the parts below it

extends "res://generic_skill_4.gd"

static func _apply(player, sk: Dictionary, target, value: int, rank: int) -> void:
	## A spell, hex or buff when its cast finishes (attacks ride the next hit: player.gd _shoot).
	var k := kind(sk)
	var secs := duration(sk, rank)  # WP-4 / WP-9: an enchantment's is lengthened by its caster's weapon (apply)
	if int(sk.get("type", -1)) == preload("res://skills.gd").WEAPON_SPELL_TYPE:
		secs *= preload("res://skills.gd").spawning_mult(player)  # PA-1 Spawning Power
	match k:
		"spell":
			if heals(sk):
				var who = target if target != null and is_instance_valid(target) and not target.get("hostile") and target.alive() else player  # never a dead ally (no res by heal)
				var hr: Dictionary = Defs.rules(int(sk.get("id", 0)))
				if hr.get("per_only", false) or hr.has("spirit_transfer") or hr.has("feast"):  # SC-1 #3: its only heal is "for each ..." (desc_extras); RT-2: the spirit skills' own
					return
				if hr.has("heal_if") and not hr.has("heal"):
					return  # HE-2: its only heal is the gated one (desc_extras), not the profession guess's
				if hr.has("heal"):
					value = Desc.value(int(sk.id), hr.heal, rank)  # DS-7
					print("opengw skills: %s: approximate (from description): heals for %d" % [sk.name, value])
				var df: int = preload("res://skills.gd").divine_favor(player, sk)  # PA-1
				if df:
					value += df
					print("opengw skills: %s: Divine Favor +%d" % [sk.name, df])
				value = roundi(value * who.effects.heal_mult() * heal_out(player, sk))  # HE-2: healing modifiers (and deep wound) on the healed one; MK-2: the healer's (Unyielding Aura)
				Fx.heal(who, value)
				print("opengw skills: %s %s (approximate: heal) heals %s for %d" % ["Your" if _name(player) == "you" else _name(player) + "'s", sk.name, _name(who), value])
				who.effects.on_action(["healed"], player)  # MK-1: "every time target foe is healed, the healer takes N" (Scourge Healing)
			elif target != null and is_instance_valid(target) and target.alive() and (Defs.rules(int(sk.id)).get("per_only", false) or Defs.rules(int(sk.id)).get("no_hit", false)):
				desc_condition(player, sk, target, rank)  # SC-1 #3: its only damage is "for each ..."; #19: none (desc_extras)
			elif target != null and is_instance_valid(target) and target.alive():
				value = desc_damage(sk, value, rank, player, target)
				if Defs.rules(int(sk.id)).has("item_bonus") and preload("res://bundle.gd").holding(player):  # RT-2b Channeled Strike
					value += Desc.value(int(sk.id), int(Defs.rules(int(sk.id)).item_bonus), rank)
				var dmg: int = load("res://actor.gd").typed_hit(value, value, 3 * player.level, target, Desc.dtype(int(sk.id)),
					pen_with_bundle(Desc.penetration(int(sk.id)), player, sk), player, true)  # DT-1; RED-2: a spell, and who cast it
				print("opengw skills: %s (approximate: %sspell) hits %s for %d" % [sk.name, Desc.dtype(int(sk.id)) + " " if Desc.dtype(int(sk.id)) else "", _name(target), dmg])
				preload("res://chatlog.gd").post("combat", "%s %s hits %s for %d" % ["Your" if _name(player) == "you" else _name(player) + "'s", sk.name, _name(target), dmg])
				preload("res://dmgmon.gd").by(int(sk.id))  # CL-1
				Fx.damage(target, dmg, player)
				desc_condition(player, sk, target, rank)
		"hex":
			if target != null and is_instance_valid(target) and target.alive() and Defs.rules(int(sk.id)).has("overcast_hex"):
				# EM-2f Lightning Strike (the table types it a hex): its text's strike always lands; the hex only when you are
				# Overcast (desc_extras block, then on_end strikes again)
				var lv := desc_damage(sk, value, rank, player, target)
				var ldmg: int = load("res://actor.gd").typed_hit(lv, lv, 3 * player.level, target, Desc.dtype(int(sk.id)), Desc.penetration(int(sk.id)), player, true)
				print("opengw skills: %s (from its text: spell) hits %s for %d" % [sk.name, _name(target), ldmg])
				Fx.damage(target, ldmg, player)
			elif target != null and is_instance_valid(target) and target.alive():
				var r: Dictionary = Defs.rules(int(sk.id))
				var hv := desc_damage(sk, value, rank, player, target) if r.get("hex_strike", false) else 0
				if hv > 0:  # HX-1: its text's strike, before the hex lands (the hex path dealt nothing); HX-2c: 0 when its gate is shut
					var hd: int = load("res://actor.gd").typed_hit(hv, hv, 3 * player.level, target, Desc.dtype(int(sk.id)), Desc.penetration(int(sk.id)), player, true)
					print("opengw skills: %s (from its text: strike, then hex) hits %s for %d" % [sk.name, _name(target), hd])
					preload("res://dmgmon.gd").by(int(sk.id))  # CL-1
					Fx.damage(target, hd, player)
					if not target.alive():
						return
				var pips := mini(10, Desc.value(int(sk.id), r.degen, rank)) if r.has("degen") else (mini(10, int(r.degen_flat)) if r.has("degen_flat") else 0)  # RG-1: a fixed one; EM-1b: none unless its text says so (was an invented 2)
				Fx.hex(target, int(sk.id), secs, player, pips)  # the rules every hex shares (fx.gd)
				secs = float(target.get_meta("fx_len_%d" % int(sk.id), secs))  # its length as applied, for the rest
				if r.has("miss"):  # SC-13: "N% chance to miss with attacks" while hexed (wiki "Miss": multiplies with others)
					var mv: int = Desc.value(int(sk.id), int(r.miss[0]), rank) if int(r.miss[0]) else int(r.miss[1])
					Fx.buff(target, "miss", int(sk.id), mv / 100.0, secs)
					print("opengw skills: %s: approximate (from description): %s misses %d%% of attacks for %.0f s" % [sk.name, _name(target), mv, secs])
				if r.has("energy_degen_flat"):  # RG-1 (its own text): "-N Energy degeneration" on the foe while it lasts
					Fx.buff(target, "energy_degen", int(sk.id), float(r.energy_degen_flat), secs)
					print("opengw skills: %s: %s -%d energy pips for %.0f s" % [sk.name, _name(target), int(r.energy_degen_flat), secs])
				if r.has("self_degen"):  # RG-1: Malaise: "you suffer -N Health degeneration" (the caster, as long)
					Fx.hex(player, int(sk.id), secs, player, int(r.self_degen))  # SL-1: a hex on yourself, the one hex path
					print("opengw skills: %s: %s suffers -%d health pips for %.0f s" % [sk.name, _name(player), int(r.self_degen), secs])
				if r.has("next_spell") or r.has("next_recharge"):  # NT-1: who cast it and at what rank, for its one trigger
					target.set_meta("nt_%d" % int(sk.id), [player, rank])
				print("opengw skills: %s (approximate%s: hex) on %s for %.0f s, %d pips" % [sk.name, " (from description)" if r.has("degen") else "",
					_name(target), secs, pips])
				desc_condition(player, sk, target, rank)
		"attack":  # the player's ride the next weapon hit (player.gd _shoot); an AI character's land now with its weapon
			if not player.has_method("gain_xp") and target != null and is_instance_valid(target) and target.alive():
				if target.effects.blocks(player, int(sk.id), player.attack_kind() if player.has_method("attack_kind") else ""):  # DS-4; UB-1
					print("opengw skills: %s blocks %s's %s" % [_name(target), _name(player), sk.name])
					on_blocked(player, sk, target, rank)  # DM-2
					return
				value = desc_damage(sk, value, rank, player, target)
				var wt := Content.txt(player.get("damage_type")) if player.get("damage_type") != null else ""  # DT-1: its weapon's type (FW-1)
				var hit: int = load("res://actor.gd").typed_hit(player.damage[0], player.damage[1], 3 * player.level, target, "" if wt == "magic" else wt,
					preload("res://skills.gd").strength_pen(player, sk), player)  # PA-1 Strength; RED-2: who hit
				hit = roundi(hit * player.effects.damage_mult())  # WA-1 weakness: the weapon part only
				var dmg: int = hit + value  # +N after armor (formulas.json armor_ignoring)
				print("opengw skills: %s's %s (approximate: attack) hits %s for %d (weapon %d after armor + %d)" % [_name(player), sk.name, _name(target), dmg, hit, value])
				preload("res://dmgmon.gd").by(int(sk.id))  # CL-1
				attack_damage(target, dmg, player)  # RD-1: an attack's damage
				attack_landed(target)  # TR-4
				if player.has_node("Skills"):
					player.get_node("Skills").gain_adrenaline()  # AD-2: a landed skill attack charges too (as the player's)
				desc_condition(player, sk, target, rank)
		"foe":  # FT-1: on your foe target: the description's damage pair (through armor, as a spell) and/or its condition
			if target != null and is_instance_valid(target) and target.alive() and (target.get("hostile") == true) != (player.get("hostile") == true):
				var r: Dictionary = Defs.rules(int(sk.id))
				if r.has("damage"):
					var v := Desc.value(int(sk.id), r.damage, rank)
					var dmg: int = load("res://actor.gd").typed_hit(v, v, 3 * player.level, target, Desc.dtype(int(sk.id)), pen_with_bundle(Desc.penetration(int(sk.id)), player, sk), player, is_spell(sk))  # DT-1; RED-2
					print("opengw skills: %s: approximate (from description): foe-targeted, hits %s for %d" % [sk.name, _name(target), dmg])
					preload("res://dmgmon.gd").by(int(sk.id))  # CL-1
					Fx.damage(target, dmg, player)
				desc_condition(player, sk, target, rank)
		"item":  # BU-1: hold the ashes for the skill's duration (held effects; the drop effect when dropped)
			preload("res://bundle.gd").hold(player, sk, rank, secs)
		"minion":  # MN-1: the nearest unused corpse rises as a minion of the description's level (minion.gd, approximate)
			preload("res://minion.gd").raise(player, sk, maxi(1, Desc.value(int(sk.id), int(Defs.rules(int(sk.id)).minion), rank)))
		"ritual":  # RT-1: a stand-in spirit of the scaled level for the scaled duration (spirit.gd, approximate)
			preload("res://spirit.gd").summon(player, sk, maxi(1, value), secs, rank)
		"buff":
			var on = _force_on if _force_on != null else (ally_for(player, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else player)  # AB-1; DS-5
			var br: Dictionary = Defs.rules(int(sk.id))
			var bp := mini(10, Desc.value(int(sk.id), br.regen, rank)) if br.has("regen") else (mini(10, int(br.regen_flat)) if br.has("regen_flat") else int(cfg().get("buff_pips", 1)))  # RG-1
			if preload("res://well.gd").blocks_enchant(on, int(sk.id)):
				print("opengw skills: %s: %s can't be enchanted (a well)" % [sk.name, _name(on)])  # NW-1
				return
			if br.has("regen") or br.has("regen_flat"):
				print("opengw skills: %s: approximate (from description): %+d regen pips" % [sk.name, bp])
			if br.has("energy_degen_flat") and on == player:  # RG-1 (its own text): your own "-N Energy degeneration / regeneration"
				Fx.buff(player, "energy_degen", int(sk.id), float(br.energy_degen_flat), secs)  # while it lasts (Obsidian Flesh, Zealous Renewal)
				print("opengw skills: %s: %s -%d energy pips for %.0f s" % [sk.name, _name(player), int(br.energy_degen_flat), secs])
			if maintained(sk):  # MT-1: until the caster ends it, recasts it or dies
				_maintain(player, on, int(sk.id), bp)
				print("opengw skills: %s (approximate: buff) on %s, maintained (upkeep: -1 energy pip)" % [sk.name, _name(on)])
			else:
				_timed(on, int(sk.id), bp, secs, player)
				print("opengw skills: %s (approximate: buff) on %s for %.0f s" % [sk.name, _name(on), secs])


static func desc_extras(caster, sk: Dictionary, target, rank: int) -> void:
	## DS-2: energy the description says the caster gains, and a "move/attack N% faster" boost on the bearer (the ally
	## for an ally-targeted skill, else the caster) for the skill's scaled duration.
	cond_removed = false  # HE-2: set by this cast's cure
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	var rm_ok := _removal_ok(caster, sk, target, r, rank)  # RM-1: the description's gate on its removals
	var pre := per_before(caster, target, r)  # SC-1 #3: counts taken before DV-1, cures and unhexes change them
	lose_enchantment(caster, sk)  # DV-1: skills with no conditions step (once per cast either way)
	apply_if_removed(caster, sk, target, rank)  # DE-1 (once per cast either way)
	if r.has("energy") and r.has("energy_gate") and not (near_spirit(caster) if r.energy_gate == "spirit_earshot" else (preload("res://bundle.gd").holding(caster) if r.energy_gate == "holding" else (target != null and is_instance_valid(target) and target_is(target, String(r.energy_gate))))):  # TG-5 H: holding an item (BU-1)
		print("opengw skills: %s: no energy (%s: %s)" % [sk.name, _name(target) if target != null and is_instance_valid(target) else "no target", String(r.energy_gate).replace("_", " ")])  # SC-2 phase 3
	elif r.has("energy") and not r.has("spell_renew"):  # EL-2: Ether Renewal's energy is per spell, not on the cast
		var v := float(Desc.value(int(sk.id), r.energy, rank))
		var su = caster.get_node_or_null("Skills")
		if su != null:
			su.energy = minf(su.energy + v, su.energy_cap())  # EX-1: less overcast
		elif caster.get("max_energy") != null:
			caster.energy = minf(caster.energy + v, caster.energy_cap())  # EX-1
		print("opengw skills: %s: approximate (from description): %s gains %.0f energy" % [sk.name, _name(caster), v])
	if r.has("self_heal") and _force_on == null:  # DS-9: once per cast (not again for each party member a DS-5 buff reaches)
		var n := Desc.value(int(sk.id), r.self_heal, rank)
		var was: int = caster.health
		Fx.heal(caster, n)
		print("opengw skills: %s: approximate (from description): %s gains %d health (%d -> %d)" % [sk.name, _name(caster), n, was, caster.health])
	if r.has("steal") and target != null and is_instance_valid(target) and target.alive() \
			and (target.get("hostile") == true) != (caster.get("hostile") == true):  # DS-4
		var n := steal_health(target, caster, Desc.value(int(sk.id), r.steal, rank))  # RV-12b: life stealing (not damage)
		print("opengw skills: %s: approximate (from description): steals %d health from %s" % [sk.name, n, _name(target)])
	if r.has("attack_dtype"):  # MK-1 Judge's Insight: on its ally, for the skill's duration
		var ah = _force_on if _force_on != null else ally_for(caster, target)
		Fx.buff(ah, "attack_dtype", int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
		ah.set_meta("attack_dtype_%d" % int(sk.id), String(r.attack_dtype))
		if r.has("penetration"):  # MK-1b: "... and have +20% armor penetration": the ally's attacks too
			Fx.buff(ah, "attack_pen", int(sk.id), int(r.penetration) / 100.0, duration(sk, rank), is_enchantment(sk))
		print("opengw skills: %s: %s's attacks deal %s damage for %.0f s" % [sk.name, _name(ah), r.attack_dtype, duration(sk, rank)])
	if r.has("draw_conditions_all"):  # MK-3 Martyr: every ally's conditions (with their time left) move to you; no range stated (GUESSES)
		var moved_all := 0
		for o in everyone(caster.get_tree()):
			if o != caster and is_instance_valid(o) and o.alive() and o.get("effects") != null and (o.get("hostile") == true) == (caster.get("hostile") == true):
				for c in o.effects.conditions.keys():
					Fx.condition(caster, String(c), float(o.effects.conditions[c]), o)
					o.effects.remove_condition(String(c))
					moved_all += 1
		print("opengw skills: %s: %d condition(s) move from your allies to %s" % [sk.name, moved_all, _name(caster)])
	if r.has("draw_conditions") and target != null and is_instance_valid(target) and target != caster and target.get("effects") != null:
		var moved := 0  # MK-1 Draw Conditions: the ally's conditions (with their time left) move to you
		for c in target.effects.conditions.keys():
			Fx.condition(caster, String(c), float(target.effects.conditions[c]), target)
			target.effects.remove_condition(String(c))
			moved += 1
		print("opengw skills: %s: %d condition(s) move from %s to %s" % [sk.name, moved, _name(target), _name(caster)])
	if r.has("heal_out"):  # MK-2 Unyielding Aura: your <profession> spells heal N% more, while it lasts (maintained: until it ends)
		var prof: int = {"warrior": 1, "ranger": 2, "monk": 3, "necromancer": 4, "mesmer": 5, "elementalist": 6, "assassin": 7, "ritualist": 8, "paragon": 9, "dervish": 10}.get(String(r.heal_out.prof), 0)
		var hv: int = Desc.value(int(sk.id), int(r.heal_out.pair), rank)
		Fx.buff(caster, "heal_out:%d" % prof, int(sk.id), hv / 100.0, duration(sk, rank) if not maintained(sk) else 1.0e9, is_enchantment(sk))
		print("opengw skills: %s: %s's %s spells heal %d%% more" % [sk.name, _name(caster), r.heal_out.prof, hv])
	_spirit_effects(caster, sk, target, rank, r)  # RT-2
	if r.has("reduce_per_rank"):  # GP-1 Shield Stance: -N per rank of the attribute, up to its max, for its duration
		var rp: Dictionary = r.reduce_per_rank
		var red := mini(int(rp.per) * load("res://skills.gd").rank(caster, String(rp.attr).capitalize()), Desc.value(int(sk.id), int(rp.max), rank))
		Fx.buff(caster, "reduce_flat", int(sk.id), float(red), duration(sk, rank), is_enchantment(sk))
		print("opengw skills: %s: %s takes %d less damage for %.0f s%s" % [sk.name, _name(caster), red, duration(sk, rank), " (with a shield)" if r.get("shield_gate", false) else ""])
	if r.has("regen_per_cond"):  # GP-1 Melandru's Resilience: per condition and hex on you, counted live (effects.gd)
		Fx.buff(caster, "regen_per_cond", int(sk.id), float(Desc.value(int(sk.id), int(r.regen_per_cond.regen), rank)), duration(sk, rank), is_enchantment(sk))
		Fx.buff(caster, "energy_per_cond", int(sk.id), float(r.regen_per_cond.energy), duration(sk, rank), is_enchantment(sk))
		print("opengw skills: %s: +%d health and +%d energy regeneration per condition and hex on %s for %.0f s" % [sk.name,
			Desc.value(int(sk.id), int(r.regen_per_cond.regen), rank), int(r.regen_per_cond.energy), _name(caster), duration(sk, rank)])
	_em1d_boosts(caster, sk, target, rank, r)
	_em1d_self(caster, sk, target, rank, r)
	_em1d_odds(caster, sk, target, rank, r)
	if r.has("next_attr"):  # RT-2b Ritual Lord: your <profession> attributes +N for your next skill, for its seconds
		var na: Dictionary = r.next_attr
		Fx.buff(caster, "next_attr", int(sk.id), Desc.value(int(sk.id), int(na.pair), rank), Desc.value(int(sk.id), int(na.secs), rank))
		caster.set_meta("next_attr", {id = int(sk.id), prof = String(na.prof), faster = Desc.value(int(sk.id), int(na.faster), rank) / 100.0, armed = true})
		print("opengw skills: %s: your %s attributes +%d for your next skill" % [sk.name, na.prof, Desc.value(int(sk.id), int(na.pair), rank)])
	if r.has("lich"):  # GP-1b Aura of the Lich (wiki notes: every corpse in earshot even past your cap; the extras die at once)
		var Mn := preload("res://minion.gd")
		var cs: Array = Mn.corpses_in(caster, Content.range_in("earshot", 1000.0))
		var lvl := Desc.value(int(sk.id), int(r.lich), rank)
		var made := [Mn.animate(caster, sk, lvl, caster.global_position)]
		for c in cs:
			c.set_meta("exploited", true)
			made.append(Mn.animate(caster, sk, lvl, c.global_position, c.display_name))
		var room := Mn.cap(caster, sk) - (Mn.owned(caster) - made.size())
		var extra := made.slice(maxi(0, room))
		for a in extra:
			Fx.damage(a, a.health, null)
		print("opengw skills: %s: %d corpse(s) exploited, %d minion(s), %d over the cap die" % [sk.name, cs.size(), made.size(), extra.size()])
	if r.has("attr_plus_pair"):  # GP-1b
		for a in r.attr_plus_pair:
			Fx.buff(caster, "attr_plus:" + String(a), int(sk.id), float(Desc.value(int(sk.id), int(r.attr_plus_pair[a]), rank)), duration(sk, rank))
	if r.has("undead_heal"):  # GP-1b Blood of the Master: every allied minion healed; 2% more max health lost per one
		var uh: Dictionary = r.undead_heal
		var v := Desc.value(int(sk.id), int(uh.pair), rank)
		var n := 0
		for a in caster.get_tree().get_nodes_in_group("minions"):
			if preload("res://minion.gd").undead(a) and (a.get("hostile") == true) == (caster.get("hostile") == true):
				a.health = mini(a.max_health, a.health + v)
				n += 1
		var loss := roundi(float(caster.max_health) * uh.extra * n / 100.0)
		print("opengw skills: %s: %d minion(s) healed for %d; %s sacrifices %d more health (%d%% each)" % [sk.name, n, v, _name(caster), loss, int(uh.extra)])
		if loss >= caster.health:
			Fx.damage(caster, caster.health, null)
		elif loss > 0:
			caster.health -= loss
	for key in ["attr_plus", "attr_pct"]:  # TG-4d: attributes up while it lasts (Awaken the Blood, Mantra of Celerity)
		for a in r.get(key, {}):
			Fx.buff(caster, "%s:%s" % [key, a], int(sk.id), float(r[key][a]), duration(sk, rank))
			print("opengw skills: %s: %s %s%d%s for %.0f s" % [sk.name, a, "+" if key == "attr_plus" else "+", int(r[key][a]), "%" if key == "attr_pct" else "", duration(sk, rank)])
	for key in ["sacrifice_more", "minion_share", "minion_conditions"]:  # TG-4d
		if r.has(key):
			Fx.buff(caster, key, int(sk.id), float(r[key]) if not r[key] is bool else 1.0, duration(sk, rank))
	if r.has("reduce_pct") or r.has("reduce_flat") or r.has("reduce_first"):  # RED-1: the bearer takes less damage while it lasts
		var holder = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		if r.has("reduce_pct"):
			var pct: int = Desc.value(int(sk.id), int(r.reduce_pct.pair), rank)
			Fx.buff(holder, "reduce_pct:" + String(r.reduce_pct.type), int(sk.id), pct / 100.0, duration(sk, rank), is_enchantment(sk))
			print("opengw skills: %s: %s takes %d%% less %sdamage for %.0f s" % [sk.name, _name(holder), pct,
				String(r.reduce_pct.type) + " " if r.reduce_pct.type else "", duration(sk, rank)])
		if r.has("reduce_flat"):
			var n: int = Desc.value(int(sk.id), int(r.reduce_flat), rank)
			Fx.buff(holder, "reduce_flat", int(sk.id), n, duration(sk, rank), is_enchantment(sk))
			print("opengw skills: %s: damage %s receives is reduced by %d for %.0f s" % [sk.name, _name(holder), n, duration(sk, rank)])
		if r.has("reduce_first"):
			var n0: int = Desc.value(int(sk.id), int(r.reduce_first), rank)
			Fx.buff(holder, "reduce_first", int(sk.id), n0, duration(sk, rank), is_enchantment(sk))
			print("opengw skills: %s: %s takes %d less damage for %.0f s" % [sk.name, _name(holder), n0, duration(sk, rank)])
	if r.has("deal_pct") and _force_on == null:  # RED-3: "you / target ally deal(s) N% less damage" (Flurry, Life Attunement)
		var dp_on = ally_for(caster, target) if r.deal_pct.who == "ally" else caster
		var dp_secs: float = duration(sk, rank) if not maintained(sk) else 1.0e9  # while maintained, as HE-2's heal_mod
		Fx.buff(dp_on, "deal_pct", int(sk.id), int(r.deal_pct.pct) / 100.0, dp_secs, is_enchantment(sk))
		print("opengw skills: %s: %s deals %d%% less damage for %.0f s" % [sk.name, _name(dp_on), int(r.deal_pct.pct), dp_secs])
	if r.has("reduce_from") and _force_on == null:  # RED-2: less damage from some attackers, while it lasts
		var rf: Dictionary = r.reduce_from
		var v: int = Desc.value(int(sk.id), int(rf.pair), rank)
		var who: Array = [ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster]
		if rf.party:  # "party members within earshot"
			var reach := Content.range_in("earshot_aggro", 1000.0)
			who = party_of(caster).filter(func(m): return is_instance_valid(m) \
				and m.alive() and (m.get("hostile") == true) == (caster.get("hostile") == true) and caster.dist(m) <= reach)
			if not caster in who:
				who.append(caster)
		for h in who:
			Fx.buff(h, "reduce_from:%s:%s" % [rf.from, "pct" if rf.pct else "flat"], int(sk.id), v / 100.0 if rf.pct else float(v), duration(sk, rank), is_enchantment(sk))
		print("opengw skills: %s: %d bearer(s) take %d%s less damage from %s for %.0f s" % [sk.name, who.size(), v, "%" if rf.pct else "", String(rf.from).replace("_", " "), duration(sk, rank)])
	if r.has("block") or r.has("block_flat"):
		var holder = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		var pct: int = Desc.value(int(sk.id), r.block, rank) if r.has("block") else int(r.block_flat)  # BL-2: or a fixed one
		var what := "block_projectile" if r.get("block_projectile", false) else "block"  # BL-2: projectile attacks only
		Fx.buff(holder, what, int(sk.id), pct / 100.0, duration(sk, rank), is_enchantment(sk))
		print("opengw skills: %s: approximate (from description): %s blocks %d%% of %s for %.0f s" % [sk.name, _name(holder),
			pct, "projectile attacks" if what == "block_projectile" else "attacks", duration(sk, rank)])
	if r.has("block_next"):  # BL-3: one block of the next qualifying attack while it lasts; the follow-up lands on that attacker
		var bh = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		if not bh.effects.boosts.has("block_next"):
			bh.effects.boosts["block_next"] = {}
		bh.effects.claim(int(sk.id))
		Fx.hold(bh, "block_next", int(sk.id), [float(rank), duration(sk, rank)])  # [the caster's rank, seconds]
		print("opengw skills: %s: approximate (from description): %s blocks the next %sattack%s for %.0f s" % [sk.name, _name(bh),
			"melee " if r.block_next.melee else "", " skill" if r.block_next.skill else "", duration(sk, rank)])
	if r.has("cannot") or r.has("untargetable"):  # CA-1 (its own text): what the bearer(s) can't do while it lasts
		_cannot(caster, sk, target, rank, r)
	if r.has("recharge_kinds"):  # SC-6 r2 (its own text): "<kind> recharge N% faster" while it lasts (Glyph.recharge, RC-1's cap)
		for rk in r.recharge_kinds:
			var holder = ally_for(caster, target) if rk.ally else caster
			var pct := Desc.value(int(sk.id), int(rk.pair), rank) if int(rk.pair) else int(rk.pct)
			Fx.buff(holder, "rechargek:" + String(rk.kind), int(sk.id), pct / 100.0, duration(sk, rank))
			print("opengw skills: %s: %s's %s recharge %d%% faster for %.0f s" % [sk.name, _name(holder), String(rk.kind), pct, duration(sk, rank)])
	if r.has("target_disable") and target != null and is_instance_valid(target) and target != caster:
		for td in r.target_disable:  # SC-6 r2: Blackout (the touched foe), Rebirth (the ally), Signet of Humility (the elite)
			var br := bar_recharge(target)
			var secs := float(Desc.value(int(sk.id), int(td.pair), rank)) if int(td.pair) else float(td.secs)
			for sid in br[0] if br else []:
				sid = int(sid)
				if sid > 0 and (td.what == "all" or Content.elite(sid)):
					br[1][sid] = maxf(float(br[1].get(sid, 0.0)), secs)
			print("opengw skills: %s: %s's %s skills disabled %.0f s" % [sk.name, _name(target), td.what, secs])
	_residual_shouts(caster, sk, rank, r)  # RA-2
	_named_conditions(caster, sk, rank, r)  # SC-8
	if r.has("verata_gaze") or r.has("verata_aura"):
		_verata(caster, sk, target, rank, r)  # NE-2
	if r.has("cond_transfer") and target != null and is_instance_valid(target) and target.get("hostile") != caster.get("hostile"):
		_cond_transfer(caster, sk, target, rank, r.cond_transfer)  # NE-1
	if r.has("next_spell_attr"):  # ME-2: Signet of Illusions: the next spell (in its time) uses that attribute (skills.gd)
		caster.set_meta("attr_next_spell", {attr = String(r.next_spell_attr), until = load("res://actor.gd").game_s() + duration(sk, rank)})
		print("opengw skills: %s: your next spell uses %s for %.0f s" % [sk.name, r.next_spell_attr, duration(sk, rank)])
	if r.has("recharge_faster"):  # SC-6 2 (its own text): your skills (or spells) recharge N% faster while it lasts
		Fx.buff(caster, "recharge_" + String(r.recharge_faster.kind), int(sk.id), float(r.recharge_faster.pct) / 100.0, duration(sk, rank))
		print("opengw skills: %s: %s's %s recharge %d%% faster for %.0f s" % [sk.name, _name(caster),
			"skills" if r.recharge_faster.kind == "all" else "spells", int(r.recharge_faster.pct), duration(sk, rank)])
	if r.has("ends_below"):  # SC-6 2: "ends if your Health drops below N%" (effects.gd checks it)
		Fx.buff(caster, "end_below", int(sk.id), float(r.ends_below), duration(sk, rank))
	if r.has("no_block") and target != null and is_instance_valid(target) and target.alive() and (target.get("hostile") == true) != (caster.get("hostile") == true):  # BL-4: "target foe cannot block" for the duration (the hex's)
		Fx.buff(target, "no_block", int(sk.id), 1.0, duration(sk, rank) * target.effects.resistance())
		print("opengw skills: %s: approximate (from description): %s cannot block for %.0f s" % [sk.name, _name(target), duration(sk, rank)])
	if r.has("block_skills"):  # BL-4: "you block any attack skills used against you" while it lasts
		var bsk = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		Fx.buff(bsk, "block_skills", int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
		print("opengw skills: %s: approximate (from description): %s blocks every attack skill for %.0f s" % [sk.name, _name(bsk), duration(sk, rank)])
	if r.has("unblock"):  # UB-1: "for N seconds, your [melee|dagger|next N] attacks / arrows cannot be blocked"
		var u: Dictionary = r.unblock
		var holder = _force_on if _force_on != null else (ally_for(caster, target) if u.who == "ally" else caster)
		var n := Desc.value(int(sk.id), int(u.count), rank) if int(u.count) else int(u.get("next", 0))  # 0: every attack while it lasts
		if int(u.count) and n <= 0:  # "your next 0 attacks" at a low rank: nothing
			print("opengw skills: %s: no attacks made unblockable at rank %d" % [sk.name, rank])
		else:
			Fx.buff(holder, "unblock_" + String(u.kind) if u.kind else "unblock", int(sk.id), n, duration(sk, rank))
			print("opengw skills: %s: %s's %sattacks can't be blocked for %.0f s%s" % [sk.name, _name(holder),
				{"melee": "melee ", "daggers": "dagger ", "bow": "bow ", "skill": "skill "}.get(String(u.kind), ""), duration(sk, rank), " (next %d)" % n if n else ""])
	var foe_t: bool = target != null and is_instance_valid(target) and target.alive() and (target.get("hostile") == true) != (caster.get("hostile") == true)
	if foe_t and target.has_method("interrupt") and ("interrupt" in preload("res://skills.gd").purpose(int(sk.get("id", 0)), [])
			or (r.has("interrupt_text") and gate_open(caster, target, r.interrupt_text, sk, rank))):  # DS-6; DR-2: the table's purpose; DR-3: its own text
		print("opengw skills: %s: approximate (from description): interrupts %s" % [sk.name, _name(target)])
		var was := using(target)
		Fx.interrupt(target, sk.name)
		if was > 0 and using(target) != was:
			_on_interrupt(caster, sk, target, r, rank, was)  # SC-2 phase 2
			if r.has("interrupt_attr_disable"):  # SC-6 r2: Power Block: that skill and its attribute's
				var br2 := bar_recharge(target)
				var at := String(preload("res://skill_user.gd").skill(was).get("attribute", ""))
				var s2 := float(Desc.value(int(sk.id), int(r.interrupt_attr_disable.pair), rank)) if int(r.interrupt_attr_disable.pair) else float(r.interrupt_attr_disable.secs)
				for sid in br2[0] if br2 else []:
					if int(sid) > 0 and (int(sid) == was or (at != "" and String(preload("res://skill_user.gd").skill(int(sid)).get("attribute", "")) == at)):
						br2[1][int(sid)] = maxf(float(br2[1].get(int(sid), 0.0)), s2)
				print("opengw skills: %s: %s's %s skills disabled %.0f s" % [sk.name, _name(target), at if at else Content.skill_name(was), s2])
		if was > 0 and r.has("interrupt_disable") and using(target) != was:  # SC-6: it stays disabled longer
			var d: Dictionary = r.interrupt_disable
			var br := bar_recharge(target)
			var gate_ok: bool = d.get("gate", "") != "enchanted" or caster.effects.has_type(preload("res://skills.gd").ENCHANTMENT_TYPE)  # r1: Lyssa's Assault
			if br and gate_ok and not (d.spell and not is_spell(preload("res://skill_user.gd").skill(was))):
				var more := float(Desc.value(int(sk.id), int(d.pair), rank)) if int(d.pair) else float(d.secs)
				br[1][was] = float(br[1].get(was, 0.0)) + more if d.get("add", true) else maxf(float(br[1].get(was, 0.0)), more)  # r1: "disabled for N"
				print("opengw skills: %s: %s's %s is disabled %.0f s more (%.0f s left)" % [sk.name, _name(target),
					Content.skill_name(was), more, br[1][was]])
	var stripped := 0  # SC-1 #24: Jaundiced Gaze's "if an enchantment is removed"
	if r.has("strip") and foe_t and rm_ok:  # DS-6: a foe's approximate enchantments are its positive sources
		var gone := 0
		var gone_ids := []
		for id in target.effects.sources.keys():
			if gone < int(r.strip) and int(target.effects.sources.get(id, 0)) > 0 and id is int:  # an on_end above can kill the bearer (sources cleared)
				target.effects.end_skill(id)  # FX-LIFE: its models go with it
				gone_ids.append(id)
				gone += 1
		print("opengw skills: %s: approximate (from description): %s loses %d enchantment(s)" % [sk.name, _name(target), gone])
		stripped = gone
		if r.has("strip_cost"):  # NE-1: Rend Enchantments: "for each Monk enchantment removed, you lose N Health"
			var of_prof := gone_ids.filter(func(e): return int(preload("res://skill_user.gd").skill(int(e)).get("profession", 0)) == int(r.strip_cost.prof)).size()
			var cost: int = of_prof * Desc.value(int(sk.id), int(r.strip_cost.pair), rank)
			if cost > 0:
				if caster.health > cost:
					caster.health -= cost
				else:
					Fx.damage(caster, caster.health, null)
				print("opengw skills: %s: %d %s enchantment(s) removed: %s loses %d health" % [sk.name, of_prof, Content.profession_name(int(r.strip_cost.prof)), _name(caster), cost])
		if r.has("strip_party") and not gone_ids.is_empty():  # RM-1: the target's party members lose the same one(s)
			var sp := 0
			for o in party_of(target):  # GR-1
				if o != target and o.alive() and (o.get("hostile") == true) == (target.get("hostile") == true):
					for id in gone_ids:
						if o.effects.sources.has(id):
							o.effects.end_skill(id)
							sp += 1
			print("opengw skills: %s: approximate (from description): its party loses %d of the same" % [sk.name, sp])
	var lost := 0.0  # SC-1 #3: the energy the drain actually took ("for each point of energy lost")
	if (r.has("drain") or r.has("drain_flat")) and foe_t:  # DS-8: the foe's energy pool (skill_user.gd; a foe without one has none to lose)
		var su = energy_pool(target)  # SC-2: you too (a foe's drain on you)
		var v := int(r.drain_flat) if r.has("drain_flat") else Desc.value(int(sk.id), r.drain, rank)  # SC-2: a fixed number
		if su != null:
			lost = minf(float(v), su.energy)
			su.energy = maxf(su.energy - v, 0.0)
		print("opengw skills: %s: approximate (from description): %s loses %d energy%s" % [sk.name, _name(target), v, "" if su != null else " (it has none)"])
	if r.has("energy_steal") and foe_t:  # DS-8: min(N, the foe's energy) to the caster, up to its max
		var fsu = energy_pool(target)  # SC-2: you too
		var n := minf(float(Desc.value(int(sk.id), r.energy_steal, rank)), fsu.energy if fsu != null else 0.0)
		if fsu != null:
			fsu.energy -= n
		var csu = caster.get_node_or_null("Skills")
		if csu != null:
			csu.energy = minf(csu.energy + n, csu.energy_cap())  # EN-2: its own pool (EX-1: less overcast)
		elif caster.get("max_energy") != null:
			caster.energy = minf(caster.energy + n, caster.energy_cap())  # EX-1
		print("opengw skills: %s: approximate (from description): steals %.0f energy from %s%s" % [sk.name, n, _name(target), "" if fsu != null else " (it has none)"])
	if r.has("max_health") and kind(sk) != "ritual":  # DS-8: a timed boost (effects.gd syncs max health); MK-1: maintained too, until it ends
		var holder = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		var v := Desc.value(int(sk.id), r.max_health, rank)
		Fx.buff(holder, "health", int(sk.id), v, duration(sk, rank) if not maintained(sk) else 1.0e9, is_enchantment(sk))
		print("opengw skills: %s: approximate (from description): %s has +%d maximum health for %.0f s" % [sk.name, _name(holder), v, duration(sk, rank)])
	var removed := 0  # SC-1 #3 phase 3: conditions this cast took off (you and the party), for Cautery Signet
	if (r.has("cure") or r.has("unhex")) and rm_ok and not r.has("cure_list"):  # DS-6: off the bearer (the ally, else you); SC-8: a listed one is _named_conditions
		var who = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		var c: int = who.effects.lose("condition", int(r.get("cure", 0)))  # SL-1: the one removal path
		var h: int = who.effects.lose("hex", int(r.get("unhex", 0)))  # SC-13: its boosts (a miss chance, a slow) go with it
		print("opengw skills: %s: approximate (from description): %s loses %d condition(s), %d hex(es)" % [sk.name, _name(who), c, h])
		cond_removed = c > 0  # HE-2: "if a condition is removed"
		removed += c
	if r.has("cure_named"):  # RM-2 (1513): "removes the Blindness condition": that one, off the bearer
		var cn = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		if cn.effects.conditions.has(String(r.cure_named)):
			cn.effects.remove_condition(String(r.cure_named))
			print("opengw skills: %s: approximate (from description): %s loses %s" % [sk.name, _name(cn), r.cure_named])
	if r.has("cure_party") and rm_ok:  # RM-1: "all party members lose all conditions": the rest of the party in earshot too
		var cp := 0
		for m in party_of(caster):
			if is_instance_valid(m) and m != caster and m.alive() and (m.get("hostile") == true) == (caster.get("hostile") == true) \
					and caster.dist(m) <= Content.range_in("earshot_aggro", 1000.0):
				for cid in m.effects.conditions.keys().slice(0, int(r.get("cure", 99))):
					m.effects.remove_condition(cid)
					cp += 1
		print("opengw skills: %s: approximate (from description): the party loses %d condition(s)" % [sk.name, cp])
		removed += cp
	if r.has("foe_cure"):  # RM-1: the foes' conditions (the target, or every foe adjacent to you)
		var fc_hit: Array = [target] if r.foe_cure.area == "target" and foe_t else []
		if r.foe_cure.area == "adjacent_you":
			for o in caster.get_tree().get_nodes_in_group("actors") + caster.get_tree().get_nodes_in_group("players"):
				if o.alive() and (o.get("hostile") == true) != (caster.get("hostile") == true) and caster.dist(o) <= Content.range_in("adjacent", 156.0):
					fc_hit.append(o)
		var fcn := 0
		for o in fc_hit:
			for cid in o.effects.conditions.keys().slice(0, int(r.foe_cure.n)):
				o.effects.remove_condition(cid)
				fcn += 1
		print("opengw skills: %s: approximate (from description): %d foe(s) lose %d condition(s)" % [sk.name, fc_hit.size(), fcn])
	if r.has("convert"):  # SC-1 #19: the bearer's next damage or life steal heals instead (effects.damage_to_heal)
		var cb = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		var cap := Desc.value(int(sk.id), int(r.convert), rank)
		Fx.buff(cb, "convert", int(sk.id), float(cap), duration(sk, rank), is_enchantment(sk))
		print("opengw skills: %s: approximate (from description): %s's next hit heals instead, up to %d, for %.0f s" % [sk.name, _name(cb), cap, duration(sk, rank)])
	if r.has("balance") and foe_t and _force_on == null:  # SC-1 #19: half the health difference moves to the one with less
		var d := absi(int(target.health) - int(caster.health)) / 2
		var hi = target if target.health > caster.health else caster
		var lo = caster if hi == target else target
		var moved := mini(d, int(lo.max_health) - int(lo.health))
		if hi == target:  # "up to your maximum Health": only what fits moves
			hi.health -= moved
		else:
			hi.health -= d  # "you lose half the difference, and that foe gains an equal amount"
			moved = d
		lo.health = mini(int(lo.health) + moved, int(lo.max_health))
		print("opengw skills: %s: approximate (from description): %s gives %s %d health (difference %d)" % [sk.name, _name(hi), _name(lo), moved, d * 2])
	if r.has("cost_mod") and _force_on == null and (r.cost_mod.get("gate") != "stripped" or stripped > 0):  # SC-1 #24
		var cmr: Dictionary = r.cost_mod
		var val := func(k: String) -> int: return Desc.value(int(sk.id), int(cmr[k]), rank) if cmr.has(k) else 0
		var spec := {kind = cmr.kind, less = int(cmr.get("less_flat", val.call("less"))), min = int(cmr.get("min_flat", val.call("min"))),
			uses = int(cmr.get("uses_flat", val.call("uses"))), faster = float(val.call("faster")), instant = cmr.get("instant", false),
			prof = int(cmr.get("prof", -1)), pct = int(cmr.get("pct_flat", val.call("pct")))}  # AS-1: a fixed 100 (free)
		var bearers: Array = [ally_for(caster, target) if cmr.kind == "ench_on" else caster]
		if cmr.get("party", false):  # Energizing Chorus: each ally within earshot (you too)
			var reach := Content.range_in("earshot_aggro", 1000.0)
			bearers = party_of(caster).filter(func(a): return is_instance_valid(a) \
				and a.alive() and (a.get("hostile") == true) == (caster.get("hostile") == true) and caster.dist(a) <= reach)
			if not caster in bearers:
				bearers.append(caster)
		for on in bearers:
			preload("res://cost_mod.gd").add(on, int(sk.id), spec.duplicate(), float(val.call("secs")))
		print("opengw skills: %s: approximate (from description): %d bearer(s) %s for %d s" % [sk.name, bearers.size(), spec, val.call("secs")])
	if (r.has("atk_grasp") or r.has("atk_moving")) and _force_on == null:  # DE-2: your attacks' extra while it lasts
		var key := "atk_grasp" if r.has("atk_grasp") else "atk_moving"
		var spec: Dictionary = r[key]
		Fx.buff(caster, key, int(sk.id), float(Desc.value(int(sk.id), int(spec.secs), rank)), duration(sk, rank), is_enchantment(sk))
		caster.set_meta("%s_n_%d" % [key, int(sk.id)], Desc.value(int(sk.id), int(spec.get("transfer", spec.get("uses", 0))), rank))
		print("opengw skills: %s: %s's attacks %s for %.0f s" % [sk.name, _name(caster), "skills cripple and pass conditions" if key == "atk_grasp" else "on moving foes cripple", duration(sk, rank)])
	if r.has("per") and _force_on == null:  # SC-1 #3: once per cast, after the skill's own cure / unhex
		pre.removed = removed
		per_effect(caster, sk, target, rank, r.per, lost, pre)
	if r.has("heal_mod"):  # HE-2: on the foe target (a hex) or the bearer (an ally's enchantment), for the duration
		var hm_on = target if foe_t else (_force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster))
		var frac: float = float(r.heal_mod.flat) if int(r.heal_mod.pair) == 0 else signf(int(r.heal_mod.pair)) * Desc.value(int(sk.id), absi(int(r.heal_mod.pair)), rank) / 100.0
		var hm_secs: float = duration(sk, rank) if not maintained(sk) else 1.0e9
		Fx.buff(hm_on, "heal_mod", int(sk.id), frac, hm_secs, is_enchantment(sk))
		print("opengw skills: %s: approximate (from description): %s gets %+.0f%% from healing for %.0f s" % [sk.name, _name(hm_on), frac * 100.0, hm_secs])
	if r.has("heal_if"):  # HE-2: a heal behind a GC-2 state gate on the ally (else you)
		var hw = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		var ok: bool = cond_removed if r.heal_if.gate == "cond_removed" else target_is(hw, String(r.heal_if.gate))
		if r.heal_if.gate == "foe_more_health":  # HE-3 (952): the foe target has more health than you
			hw = caster
			ok = target != null and is_instance_valid(target) and int(target.health) > int(caster.health)
		if ok and hw.alive():
			var hn := roundi(Desc.value(int(sk.id), int(r.heal_if.pair), rank) * hw.effects.heal_mult())
			var hwas: int = hw.health
			Fx.heal(hw, hn)
			print("opengw skills: %s: approximate (from description): %s healed for %d (%s)" % [sk.name, _name(hw), hw.health - hwas, r.heal_if.gate])
	if r.has("heal_party"):  # HE-3: party members in earshot (279: and you; 1527: the enchanted ones)
		var hpn := 0
		for m in party_of(caster):
			if not is_instance_valid(m) or not m.alive() or (m.get("hostile") == true) != (caster.get("hostile") == true):
				continue
			if (m == caster and not r.heal_party.self_too) or caster.dist(m) > Content.range_in("earshot_aggro", 1000.0):
				continue
			if r.heal_party.gate == "enchanted" and not m.effects.enchanted():
				continue
			var pv := roundi(Desc.value(int(sk.id), int(r.heal_party.pair), rank) * m.effects.heal_mult())
			Fx.heal(m, pv)
			hpn += 1
		print("opengw skills: %s: approximate (from description): heals %d party member(s)" % [sk.name, hpn])
	if r.has("low_save"):  # HE-3 (1504): the next hit taking the ally below N% heals it (effects.low_save)
		var lsv = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		if not lsv.effects.boosts.has("low_save"):
			lsv.effects.boosts["low_save"] = {}
		lsv.effects.claim(int(sk.id))
		Fx.hold(lsv, "low_save", int(sk.id), [float(rank), duration(sk, rank)])
	if r.has("fatal_save"):  # HE-2: the next fatal damage on the ally is negated and it is healed (effects.fatal_save)
		var fsv = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		if not fsv.effects.boosts.has("fatal_save"):
			fsv.effects.boosts["fatal_save"] = {}
		fsv.effects.claim(int(sk.id))
		Fx.hold(fsv, "fatal_save", int(sk.id), [float(rank), duration(sk, rank)])
		print("opengw skills: %s: approximate (from description): %s is saved from the next fatal damage for %.0f s" % [sk.name, _name(fsv), duration(sk, rank)])
	if r.has("energy_regen") or fixed_battery(sk):  # PA-4: "+N energy regeneration" on the bearer for the skill's duration (a battery)
		var eb = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		var ev := mini(10, Desc.value(int(sk.id), r.energy_regen, rank) if r.has("energy_regen") else int(r.energy_regen_flat))
		Fx.buff(eb, "energy_regen", int(sk.id), float(ev), duration(sk, rank))
		print("opengw skills: %s: approximate (from description): %s +%d energy regeneration for %.0f s" % [sk.name, _name(eb), ev, duration(sk, rank)])
	for key in ["move", "attack", "armor"]:
		if r.has(key):
			var bearer = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
			var v := Desc.value(int(sk.id), r[key], rank)
			var secs := duration(sk, rank)
			if key == "armor":  # DS-3: points, not a fraction
				Fx.buff(bearer, "armor", int(sk.id), float(v), secs, is_enchantment(sk))
				print("opengw skills: %s: approximate (from description): %s +%d armor for %.0f s" % [sk.name, _name(bearer), v, secs])
				continue
			Fx.buff(bearer, "speed" if key == "move" else "attack", int(sk.id), v / 100.0, secs, is_enchantment(sk))
			print("opengw skills: %s: approximate (from description): %s %s %d%% faster for %.0f s" % [sk.name, _name(bearer), key, v, secs])
	for key in ["move", "attack"]:  # SS-1: a fixed "N% faster" (no pair)
		if r.has(key + "_flat") and not r.has(key):
			var fb = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
			var fv := int(r[key + "_flat"])
			var fsecs := duration(sk, rank)
			if r.has("dur_each"):  # PR-2: N seconds per ally within earshot of you (not you), up to the maximum
				var allies := party_of(caster).filter(func(m): return is_instance_valid(m) and m != caster and m.alive() \
					and caster.dist(m) <= Content.range_in("earshot_aggro", 1000.0)).size()
				fsecs = minf(float(Desc.value(int(sk.id), int(r.dur_each.per), rank)) * allies, float(Desc.value(int(sk.id), int(r.dur_each.cap), rank)))
			Fx.buff(fb, "speed" if key == "move" else "attack", int(sk.id), fv / 100.0, fsecs, is_enchantment(sk))
			print("opengw skills: %s: approximate (from description): %s %s %d%% faster for %.0f s" % [sk.name, _name(fb), key, fv, fsecs])
		if r.has("slow_" + key):  # SS-1: "moves / attacks N% slower" on the foe target (or on you when the text says "you")
			var sl: Dictionary = r["slow_" + key]
			var on = caster if sl.who == "self" else (target if foe_t else null)
			var hit_list: Array = []
			if sl.who == "area_you":  # SS-2: every foe near you (no target needed)
				for o in caster.get_tree().get_nodes_in_group("actors") + caster.get_tree().get_nodes_in_group("players"):
					if o.alive() and (o.get("hostile") == true) != (caster.get("hostile") == true) and caster.dist(o) <= Content.range_in("nearby", 240.0):
						hit_list.append(o)
			elif on != null:
				hit_list = [on] + _area_foes(on, Content.txt(sl.get("area", "")), caster)  # AS-3: "target foe and all adjacent foes / foes in the area"
			var pct := Desc.value(int(sk.id), int(sl.pair), rank) if int(sl.pair) else int(sl.flat)
			if not Array(sl.get("gate", [])).is_empty():  # EL-1: "if you have more energy than target foe, ... moves 90% slower"
				hit_list = hit_list.filter(func(o): return gate_open(caster, o, sl.gate, sk, rank))
			for o in hit_list:
				var ssecs: float = duration(sk, rank) * (o.effects.resistance() if o != caster else 1.0)  # NR-1, as the hex itself
				if key == "move":
					Fx.buff(o, "slow", int(sk.id), pct / 100.0, ssecs)
				else:
					Fx.buff(o, "attack", int(sk.id), -pct / 100.0, ssecs)  # AS-1: slower is a negative "faster"; its caps hold
				print("opengw skills: %s: approximate (from description): %s %s %d%% slower for %.0f s" % [sk.name, _name(o), key, pct, ssecs])
	if r.has("foe_fast") and foe_t:  # SS-2 (927): the hexed foe moves faster
		var fv: int = Desc.value(int(sk.id), int(r.foe_fast.pair), rank) if int(r.foe_fast.pair) else int(r.foe_fast.flat)
		Fx.buff(target, "speed", int(sk.id), fv / 100.0, duration(sk, rank) * target.effects.resistance())
		print("opengw skills: %s: approximate (from description): %s moves %d%% faster" % [sk.name, _name(target), fv])
	if r.has("move_if_removed") and cond_removed:  # SS-2 (1599): the ally whose condition went moves faster
		var mw = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		var mv := Desc.value(int(sk.id), int(r.move_if_removed), rank)
		Fx.buff(mw, "speed", int(sk.id), mv / 100.0, duration(sk, rank), is_enchantment(sk))
		print("opengw skills: %s: approximate (from description): %s moves %d%% faster" % [sk.name, _name(mw), mv])
	if r.has("foe_attack_fast") and foe_t:  # AS-3: Reckless Haste: the hexed foes attack N% faster (AS-1's caps hold)
		for o in [target] + _area_foes(target, String(r.foe_attack_fast.area), caster):
			Fx.buff(o, "attack", int(sk.id), float(r.foe_attack_fast.pct) / 100.0, duration(sk, rank) * o.effects.resistance())
			print("opengw skills: %s: %s attacks %d%% faster" % [sk.name, _name(o), int(r.foe_attack_fast.pct)])
	if r.has("melee_struck"):  # TF-1 Tainted Flesh: allies in the area of the target ally: immune to it, and a melee striker catches it
		var mc = ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster
		var secs4 := duration(sk, rank)
		var cs4: int = Desc.value(int(sk.id), int(r.melee_struck.pair), rank)
		var them: Array = [mc] + _area_foes(mc, "in_the_area", caster)  # mc and its own side "in the area" of it
		for o in them:
			Fx.buff(o, "melee_struck", int(sk.id), float(cs4), secs4, is_enchantment(sk))
			Fx.buff(o, "immune:" + String(r.melee_struck.immune), int(sk.id), 1.0, secs4, is_enchantment(sk))
			o.set_meta("melee_struck_cond_%d" % int(sk.id), String(r.melee_struck.condition))
		print("opengw skills: %s: %d all(y/ies): immune to %s; a melee striker gets %s for %d s (%.0f s)" % [sk.name, them.size(), r.melee_struck.immune, r.melee_struck.condition, cs4, secs4])
	if r.has("struck"):  # SJ-1: the ally it's on knocks down (and hurts) whoever strikes it with an attack, while it lasts
		var sb = _force_on if _force_on != null else (ally_for(caster, target) if int(sk.get("target_type", 0)) in ALLY_TARGETS else caster)
		var sv := float(Desc.value(int(sk.id), int(r.struck.pair), rank)) if int(r.struck.pair) else 0.0
		Fx.buff(sb, "struck", int(sk.id), sv, duration(sk, rank), is_enchantment(sk))
		sb.set_meta("struck_by_%d" % int(sk.id), caster)
		print("opengw skills: %s: whoever strikes %s with an attack is knocked down%s for %.0f s" % [sk.name, _name(sb), " and takes %d" % int(sv) if sv else "", duration(sk, rank)])
	if r.has("spell_renew"):  # EL-2: Ether Renewal: each spell you cast while it lasts (effects.on_action "spell")
		Fx.buff(caster, "spell_renew", int(sk.id), float(rank), duration(sk, rank), is_enchantment(sk))
	if r.has("signet_slow") and target != null and is_instance_valid(target) and (target.get("hostile") == true) != (caster.get("hostile") == true):
		for o in [target] + _area_foes(target, "adjacent", caster):  # EL-2: Rust: signets take twice as long to activate
			Fx.buff(o, "signet_slow", int(sk.id), float(r.signet_slow), duration(sk, rank) * o.effects.resistance())
			print("opengw skills: %s: %s's signets take %.0fx as long for %.0f s" % [sk.name, _name(o), float(r.signet_slow), duration(sk, rank)])
	if r.has("overcast_signet_lock") and float(caster.get("overcast") if caster.get("overcast") != null else 0.0) > 0.0 \
			and target != null and is_instance_valid(target) and (target.get("hostile") == true) != (caster.get("hostile") == true):
		var lock := float(Desc.value(int(sk.id), int(r.overcast_signet_lock), rank))
		var SU := preload("res://skill_user.gd")
		for o in [target] + _area_foes(target, "adjacent", caster):  # GP-5 Rust: Overcast: their signets interrupted and disabled
			if o.has_method("interrupt") and int(SU.skill(using(o)).get("type", -1)) == load("res://skills.gd").SIGNET_TYPE:
				Fx.interrupt(o, sk.name)
			var br := bar_recharge(o)
			var hit := 0
			for sid in br[0] if not br.is_empty() else []:
				if int(sid) > 0 and int(SU.skill(int(sid)).get("type", -1)) == load("res://skills.gd").SIGNET_TYPE:
					br[1][int(sid)] = maxf(float(br[1].get(int(sid), 0.0)), lock)
					hit += 1
			print("opengw skills: %s (overcast): %s's %d signet(s) disabled %.0f s" % [sk.name, _name(o), hit, lock])
	if r.has("keystone"):  # GP-5 Keystone Signet: the next N foe-targeted signets splash the target's adjacent foes
		var ky: Dictionary = r.keystone
		Fx.buff(caster, "keystone", int(sk.id), float(Desc.value(int(sk.id), int(ky.uses), rank)), float(Desc.value(int(sk.id), int(ky.secs), rank)))
		caster.set_meta("keystone_dmg", Desc.value(int(sk.id), int(ky.pair), rank))
	var foe_on: bool = target != null and is_instance_valid(target) and target.alive() and (target.get("hostile") == true) != (caster.get("hostile") == true)
	if r.get("no_enchant", false) and foe_on:  # EM-2 Shadow Shroud: no enchantment can land on it (NW-1's check)
		target.set_meta("no_enchant_until", preload("res://actor.gd").game_s() + duration(sk, rank))
		print("opengw skills: %s: %s can't be enchanted for %.0f s (EM-2)" % [sk.name, _name(target), duration(sk, rank)])
	if r.has("cast_slow") and foe_on:  # EM-2 Stolen Speed: its spells and its adjacent foes' take twice as long
		for o in [target] + _area_foes(target, "adjacent", caster):
			Fx.buff(o, "cast", int(sk.id), float(r.cast_slow), duration(sk, rank))
		print("opengw skills: %s: %s and adjacent foes cast %.0fx as long (EM-2)" % [sk.name, _name(target), float(r.cast_slow)])
	if r.get("interrupt_recharge", false):  # EM-2 Persistence of Memory: on you while it lasts
		Fx.buff(caster, "interrupt_recharge", int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
	if r.has("end_strike") and foe_on:  # HX-2b: when this hex ends (on_end), the strike its text gives
		target.set_meta("end_strike_%d" % int(sk.id), [caster, rank, preload("res://actor.gd").game_s()])
	if r.has("death_strike") and foe_on:  # HX-2b Icy Veins: if the foe dies while hexed, nearby foes are struck
		Fx.buff(target, "death_strike", int(sk.id), float(Desc.value(int(sk.id), int(r.death_strike.pair), rank)), duration(sk, rank) * target.effects.resistance())
		target.set_meta("death_strike_by", caster)
	if r.has("hex_tick") and foe_on and r.hex_tick.get("overcast", false) and not float(caster.get("overcast") if caster.get("overcast") != null else 0.0) > 0.0:
		pass  # HX-2b Smoldering Embers: no tick unless you are Overcast
	elif r.has("hex_tick") and foe_on:  # HX-2a: N damage each second while hexed (gate: while it has a condition)
		var hsecs: float = duration(sk, rank) * target.effects.resistance()
		Fx.buff(target, "hex_tick", int(sk.id), float(Desc.value(int(sk.id), int(r.hex_tick.pair), rank)), hsecs)
		target.set_meta("hex_tick_gate_%d" % int(sk.id), String(r.hex_tick.gate))
		target.set_meta("hex_tick_by_%d" % int(sk.id), caster)
	if r.has("move_dot_hex") and foe_on:  # HX-2a: damage each second while moving (SN-2's move_dot), nearby foes too
		var mvn := float(Desc.value(int(sk.id), int(r.move_dot_hex.pair), rank))
		for o in [target] + (_area_foes(target, String(r.move_dot_hex.area), caster) if String(r.move_dot_hex.area) != "" else []):
			Fx.hold(o, "move_dot", int(sk.id), [mvn, duration(sk, rank) * o.effects.resistance()])
			o.set_meta("move_dot_by", caster)
	if r.has("end_energy") and foe_on:  # HX-2a Renewing Surge: when it ends, you gain N energy (on_end)
		target.set_meta("end_energy_%d" % int(sk.id), [caster, Desc.value(int(sk.id), int(r.end_energy), rank)])
	if r.get("interrupt_shield", false):  # EM-2f Mantra of Concentration: the next interrupt on you doesn't happen
		Fx.buff(caster, "interrupt_shield", int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
	if r.has("overcast_hex") and foe_on and float(caster.get("overcast") if caster.get("overcast") != null else 0.0) > 0.0:  # EM-2f Lightning Strike
		var oh: Dictionary = r.overcast_hex
		_timed(target, int(sk.id), 0, float(Desc.value(int(sk.id), int(oh.secs), rank)) * target.effects.resistance(), caster)
		target.set_meta("oh_hit_%d" % int(sk.id), Desc.value(int(sk.id), int(oh.pair), rank))
		print("opengw skills: %s (overcast): %s hexed; struck again when it ends (EM-2f)" % [sk.name, _name(target)])
	if r.has("auspicious"):  # EM-2e Auspicious Incantation: on you until your next spell resolves (auspicious_after)
		Fx.buff(caster, "auspicious", int(sk.id), float(rank), duration(sk, rank), is_enchantment(sk))
	if r.get("no_adrenaline", false) and foe_on:  # EM-2d Soothing Images: the foe and its adjacent foes gain none
		for o in [target] + _area_foes(target, "adjacent", caster):
			Fx.buff(o, "no_adrenaline", int(sk.id), 1.0, duration(sk, rank) * o.effects.resistance())
	if r.get("signet_fc", false):  # EM-2d Symbolic Celerity: your signets' rank from Fast Casting (skills.gd)
		Fx.buff(caster, "signet_fc", int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
	if r.get("stone_striker", false):  # EM-2d Stone Striker: your attacks' type, and elemental/physical damage you deal or take, is earth
		Fx.buff(caster, "stone_striker", int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
		Fx.buff(caster, "attack_dtype", int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
		caster.set_meta("attack_dtype_%d" % int(sk.id), "earth")
	if r.has("party_haste"):  # EM-2c Celestial Haste: "your entire party": casting N% faster, skills recharge N% faster
		var cp := float(Desc.value(int(sk.id), int(r.party_haste.cast), rank)) / 100.0
		var rp := float(Desc.value(int(sk.id), int(r.party_haste.recharge), rank)) / 100.0
		var n := 0
		for o in [caster] + party_of(caster):
			if is_instance_valid(o) and o.alive() and o.get("effects") != null:
				Fx.buff(o, "cast", int(sk.id), 1.0 - cp, duration(sk, rank))
				Fx.buff(o, "recharge_all", int(sk.id), rp, duration(sk, rank))
				n += 1
		print("opengw skills: %s: %d party member(s) cast %d%% faster, recharge %d%% faster (EM-2c)" % [sk.name, n, roundi(cp * 100), roundi(rp * 100)])
	if r.has("elite_drain") and foe_on:  # EM-2c Price of Pride: on the hexed foe (effects.on_action spends it)
		Fx.buff(target, "elite_drain", int(sk.id), float(Desc.value(int(sk.id), int(r.elite_drain), rank)), duration(sk, rank) * target.effects.resistance())
	if r.has("hex_longer"):  # EM-2c Mantra of Persistence: on you (the hex branch reads it)
		Fx.buff(caster, "hex_longer", int(sk.id), float(Desc.value(int(sk.id), int(r.hex_longer), rank)) / 100.0, duration(sk, rank))
	if r.has("double_strike"):  # EM-2b Locust's Fury: on you while it lasts (weapon_hits reads it)
		Fx.buff(caster, "double_strike", int(sk.id), float(Desc.value(int(sk.id), int(r.double_strike), rank)) / 100.0, duration(sk, rank), is_enchantment(sk))
	if r.has("cond_copy") and foe_on:  # EM-2b Epidemic / Extend Conditions: the foe's conditions, with their time left, on foes around it
		var cc: Dictionary = r.cond_copy
		var mult := 1.0 + (float(Desc.value(int(sk.id), int(cc.pct), rank)) / 100.0 if int(cc.pct) else 0.0)
		var conds: Dictionary = target.effects.conditions.duplicate()
		var hit := 0
		for o in _area_foes(target, String(cc.reach), caster):
			for c in conds:
				var secs := float(conds[c]) * mult
				if cc.has("cap"):
					secs = minf(secs, float(cc.cap))
				Fx.condition(o, c, secs, caster)
			hit += 1
		print("opengw skills: %s: %s's %d condition(s) spread to %d foe(s) (x%.2f) (EM-2b)" % [sk.name, _name(target), conds.size(), hit, mult])
	if r.has("cond_gather") and foe_on:  # EM-2b Hypochondria: every foe in the area's conditions move to the target
		var moved := 0
		for o in _area_foes(target, String(r.cond_gather), caster):
			for c in o.effects.conditions.keys():
				Fx.condition(target, c, float(o.effects.conditions[c]), caster)
				o.effects.remove_condition(c)
				moved += 1
		print("opengw skills: %s: %d condition(s) moved onto %s (EM-2b)" % [sk.name, moved, _name(target)])
	if r.has("tease") and foe_on:  # EM-2 Tease: only if the foe is using a skill
		if using(target) > 0:
			var ten := Desc.value(int(sk.id), int(r.tease), rank)
			var got := 0
			for o in [target] + _area_foes(target, "in_the_area", caster):
				if o.has_method("interrupt"):
					Fx.interrupt(o, sk.name)
				var pool = energy_pool(o)
				if pool != null:
					var take: float = minf(float(pool.energy), float(ten))
					pool.energy -= take
					got += int(take)
			var mine = energy_pool(caster)
			if mine != null:
				mine.energy = minf(float(mine.energy) + got, float(mine.energy_cap()))
			print("opengw skills: %s: %s was using a skill: it and foes in the area interrupted; %d energy stolen (EM-2)" % [sk.name, _name(target), got])
		else:
			print("opengw skills: %s: %s isn't using a skill: nothing (EM-2)" % [sk.name, _name(target)])
	if r.has("summon_splash") and target != null and is_instance_valid(target):  # CF-1 Spiritual Pain
		var sv := Desc.value(int(sk.id), int(r.summon_splash), rank)
		var hit := 0
		for o in foes_of(caster):
			if o != target and (o.is_in_group("spirits") or o.has_meta("minion")) and o.dist(target) <= Content.range_in("in_the_area", 312.0):
				Fx.damage(o, sv, caster)
				hit += 1
		print("opengw skills: %s: %d hostile summoned creature(s) near %s take %d (CF-1)" % [sk.name, hit, _name(target), sv])
	if r.has("iweapon"):  # GP-2b Illusionary Weaponry
		var secs := duration(sk, rank)
		Fx.buff(caster, "iweapon", int(sk.id), float(Desc.value(int(sk.id), int(r.iweapon), rank)), secs)
		var br := bar_recharge(caster)
		var SU := preload("res://skill_user.gd")
		var ill := 0
		for sid in br[0] if not br.is_empty() else []:
			if int(sid) > 0 and String(SU.skill(int(sid)).get("attribute", "")) == String(sk.get("attribute", "")):
				ill += 1  # an equipped skill of its own attribute (Illusion Magic), itself too
		Fx.buff(caster, "armor", int(sk.id), float(Desc.value(int(sk.id), int(r.iw_armor), rank) * ill), secs)
		print("opengw skills: %s: melee attacks deal %d; +%d armor (%d Illusion Magic skill(s))" % [sk.name, Desc.value(int(sk.id), int(r.iweapon), rank), Desc.value(int(sk.id), int(r.iw_armor), rank) * ill, ill])
	if r.has("reduce_all"):  # EL-1: Ice Fort: all damage the user takes is reduced to 0 while it lasts
		Fx.buff(caster, "reduce_pct:", int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
	if r.has("end_on_move"):  # EL-1: it ends when the user moves (effects.gd checks)
		Fx.buff(caster, "end_on_move", int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
	if r.has("overcast_area_heal") and float(caster.get("overcast") if caster.get("overcast") != null else 0.0) > 0.0 and target != null and is_instance_valid(target):
		var hv: int = Desc.value(int(sk.id), int(r.overcast_area_heal), rank)  # EL-1: Phoenix: overcast: allies in the blast are healed
		var reach := float(Content.file_skill(int(sk.id)).get("area", 0.0))
		reach = reach if reach > 0.0 else Content.range_in("nearby", 240.0)
		for a in caster.get_tree().get_nodes_in_group("actors") + caster.get_tree().get_nodes_in_group("players"):
			if is_instance_valid(a) and a.alive() and a.get("hostile") == caster.get("hostile") and a.dist(target) <= reach:
				Fx.heal(a, hv)
				print("opengw skills: %s: %s is healed for %d (overcast)" % [sk.name, _name(a), hv])
	if r.has("no_knockdown"):  # IM-1: the user can't be knocked down for the skill's duration
		Fx.buff(caster, "no_knockdown", int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
	if r.has("immune"):  # IM-1: the user is immune to a condition (or all) for the skill's duration
		Fx.buff(caster, "immune_" + String(r.immune), int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
		for c in (caster.effects.conditions.keys() if r.immune == "all" else ([r.immune] if caster.effects.conditions.has(r.immune) else [])):
			caster.effects.remove_condition(c)  # immune: one it already has goes too (our reading)
	if r.has("crit_immune"):  # IM-1: no critical hits on the user (and, Stone Sheath, the target ally)
		var bearers: Array = [caster]
		if r.crit_immune.ally and target != null and is_instance_valid(target) and target != caster and target.get("hostile") == caster.get("hostile"):
			bearers.append(target)
		for b in bearers:
			Fx.buff(b, "crit_immune", int(sk.id), 1.0, duration(sk, rank), is_enchantment(sk))
	if r.has("cast_interrupt_adjacent"):  # DR-8: "when you activate this enchantment, all adjacent foes are interrupted"
		for o in _foes_near(caster, "adjacent"):
			print("opengw skills: %s: interrupts %s (adjacent to %s)" % [sk.name, _name(o), _name(caster)])
			Fx.interrupt(o, sk.name)
	if r.has("end_on_skill"):  # AS-3: Berserker Stance: ends when you use another skill (effects.on_action)
		Fx.buff(caster, "end_on_skill", int(sk.id), 1.0, duration(sk, rank))
	if r.has("end_on_miss"):  # MS-1: ends when one of your attacks fails to hit (effects.on_action "miss")
		Fx.buff(caster, "end_on_miss", int(sk.id), 1.0, duration(sk, rank))
	if r.has("arrow_wager"):  # MS-1: Marksman's Wager: +pair energy per arrow that hits, -N per one that fails
		Fx.buff(caster, "arrow_wager", int(sk.id), float(Desc.value(int(sk.id), int(r.arrow_wager.pair), rank)), duration(sk, rank))
