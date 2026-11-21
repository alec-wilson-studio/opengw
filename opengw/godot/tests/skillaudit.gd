extends RefCounted
## SC-3 (dev tool, no gameplay): how much of each learnable skill's own text the engine applies. build-impl3's SC-1 /
## SC-2 screen (its FAM families: a regex on the skill's text and the rule keys / table fields that apply it) run in the
## engine over every skill professions 1-10 can learn (Content.profession_skills). Per skill: "applied" (every family its
## text names is covered, or it has its own code: hand-written, glyph, ritual, minion), "partly" (some), "none" (none of
## the families it names), "gap" (a partly / not one that docs/GUESSES.md names by id or name). A regex screen: a family
## can match a mention, so read the counts as a trend, not a verdict.

const Content := preload("res://content.gd")
const GLYPHS := [198, 199, 200, 201, 202, 203, 1096, 1376, 2002, 2060]
const FAM := [  # name, regex on the lower-case text, rule keys (or "causes" / "purpose:<p>") that cover it (SC-2's, + the keys
	# added since: DR-4 cond_text, SC-6/RG-1/AS-3/NC-1/RD-1/RA-2/SC-8/TP-1 and the other seats' merges)
	["damage", "%str\\d% (?:\\w+ )?damage|deals? .*damage", ["damage", "dtype", "area_dot", "damage_bonus", "damage_gate", "per", "cond_damage", "struck", "deal_pct", "trigger", "sub:damage", "attack_dtype", "revenge", "knock_instead", "dps_cap", "adjacent_hit", "sub:splash"]],
	["heal", "\\bheal(s|ed|ing)?\\b", ["heal", "self_heal", "heal_if", "heal_mod", "heal_on_end", "heal_party", "per:heal", "sub:heal", "eff:heal", "fatal_save", "overcast_area_heal", "eff:party_heal_cost", "eff:strike_back", "eff:boon", "dps_cap", "low_save", "eff:allies_heal", "verata_gaze", "item"]],
	["condition", "\\b(bleeding|blind|burning|crippled|deep wound|disease|poison|weakness|dazed|cracked armor)\\b", ["condition", "causes", "foe_cure", "cond_text", "self_cond", "cure_list", "cond_spread", "on_end", "sub:condition", "sub:causes"]],
	["knockdown", "knock(?:ed|s)? down", ["causes", "knockdown_text", "no_knockdown", "damage_bonus", "struck", "remove_gate", "knock_instead"]],
	["interrupt", "\\binterrupt", ["purpose:interrupt", "interrupt_text", "interrupt_disable", "interrupt_drain", "interrupt_energy_degen", "interrupt_foe_gain", "cast_interrupt_adjacent", "end_interrupt_adjacent", "steady_cost", "sub:steady", "easily_interrupted", "trap", "eff:interrupt_target", "eff:shivers", "item"]],
	["energy gain/loss", "\\benergy\\b(?! regeneration)", ["energy", "drain", "drain_flat", "energy_steal", "energy_regen", "energy_regen_flat", "energy_degen_flat", "trigger", "energy_gate", "res_energy", "area_drain", "steady_cost", "block_react", "interrupt_drain", "melee_hit", "next_spell", "per:energy", "sub:energy", "sub:caster_energy", "eff:caster_energy", "guard", "cost_mod", "eff:crit_strip", "per_what:heal_energy_self", "sub:bearer_energy", "eff:shivers", "reclaim", "item"]],
	["regen/degen", "(health|energy) (re|de)generation", ["regen", "degen", "regen_flat", "degen_flat", "energy_regen", "energy_regen_flat", "energy_degen_flat", "self_degen", "pet_bond", "per:regen", "per:avenge"]],
	["+armor", "\\+%str\\d% armor|\\+\\d+ armor", ["armor", "armor_fixed", "per:armor", "pet_cry"]],
	["move speed", "move[s]? %str\\d%%* (faster|slower)|move[s]? \\d+%% (faster|slower)|movement", ["move", "move_flat", "slow_move", "move_if_removed", "foe_fast", "pet_attack_fast"]],
	["attack speed", "attack[s]? %str\\d%%* (faster|slower)|attack[s]? \\d+%% (faster|slower)", ["attack", "attack_flat", "slow_attack", "foe_attack_fast"]],
	["block", "\\bblock", ["block", "unblock", "unblockable", "block_flat", "block_next", "block_projectile", "block_react", "block_damage", "block_area", "block_skills", "block_disable", "block_adrenaline", "no_block", "adjacent_block", "pet_cry", "unblock_blind"]],
	["remove condition/hex/ench", "\\b(remov|lose|cure)\\w* .{0,30}(condition|hex|enchantment)", ["cure", "unhex", "strip", "cure_party", "strip_party", "remove_gate", "remove_unless", "lose_enchantment", "cure_list", "cure_named", "cure_on_end", "foe_cure", "if_removed", "steady_cost", "sub:cure", "sub:unhex", "eff:self_cure", "eff:cure", "per:strip", "per:cure", "eff:crit_strip", "on:lost_dervish_ench", "eff:target_cure", "eff:creature_allies", "eff:party_cure", "attack_unhex", "early_cure", "item"]],
	["max health", "(?<!deep wound, lowering that foe's )maximum health", ["max_health", "balance"]],
	["steal/drain health", "steal|drain", ["steal", "drain", "energy_steal", "trigger", "next_spell", "convert", "reduce_flat", "eff:steal", "sub:steal", "eff:party_steal"]],
	["recharge", "recharge|disabled", ["next_recharge", "recharge_faster", "self_disable", "interrupt_disable", "end_recharge", "recharge_if_more_health", "self_disable_all", "on_use_recharge", "target_disable", "recharge_kinds", "interrupt_attr_disable", "on_attack", "if_removed", "recharge_if_moving", "eff:promise", "block_disable", "next_attr", "reclaim"]],
	["cost change", "(cost|costs) .{0,20}(more|less)|\\+%str\\d% energy cost|exhaustion", ["cost_mod"]],
	["damage reduction", "less damage|damage .{0,15}reduced|take[s]? %str\\d%%* less", ["reduce_pct", "reduce_flat", "reduce_first", "reduce_from", "deal_less", "deal_less_adjacent", "deal_pct", "heal_mod"]],
	["miss/fail chance", "chance (to|of) (miss|fail)|%% chance .{0,20}(fail|miss)|fail", ["miss", "no_hit", "next_spell", "failure", "end_on_miss", "on_attack", "miss_unless", "touch_fail"]],
	["trigger: next spell/skill/attack", "\\bnext (time|%str\\d% )?(skill|spell|attack|signet|shout|chant)", ["next", "next_spell", "next_recharge", "block_next", "unblock", "next_spell_attr", "cost_mod", "next_use", "next_attr"]],
	["trigger: whenever/when hit", "\\b(whenever|each time|when(ever)? .{0,30}(hit|struck|damage|attack|cast))", ["trigger", "on_attack", "end_on_skill", "cannot_ends_on_damage", "on_end", "heal_on_end", "on_damaged", "struck", "melee_hit", "cond_damage", "steady_cost", "block_react", "sacrifice_more", "minion_share", "minion_conditions", "redirect", "guard", "step_back", "adrenaline_more", "pet_call", "interrupt_text", "party_if_overcast", "cast_burst", "cast_cure", "cast_blind", "eff:shivers", "energy_gate"]],
	["per-count scaling (for each)", "\\bfor each\\b", ["per", "per_only", "trigger_per", "strip_cost", "cannot_ends_on_damage", "item"]],
	["teleport/shadow step", "shadow step|teleport", ["step", "step_back", "pull"]],
	["reflect/redirect damage", "redirect|reflect|instead of", ["redirect", "convert", "pet_bond", "attack_attribute"]],
	["condition transfer", "\\btransfer", ["cond_transfer", "minion_conditions", "draw_conditions", "draw_conditions_all", "atk_grasp"]],  # NE-1 (not in SC-2's list)
	["undead control", "\\bbond to its master|become bound to you|you become its master", ["undead_bond", "verata_gaze", "verata_aura"]],  # NE-1 (none applied yet)
	["cannot attack/cast/move", "cannot (attack|cast|use|move)|can.t (attack|cast|use)", ["cannot", "untargetable"]],
]


static func audit(guesses := "", list_prof := 0) -> Dictionary:
	## -> {per: {profession: {applied, partly, none, gap, total}}, all: {...}, open: {family: count}, rows: [[id, name,
	## status, open families]] for list_prof's partly / none / gap skills (0: none listed)}.
	var Desc := preload("res://desc_rules.gd")
	var Generic := preload("res://generic_skill.gd")
	var Sk := preload("res://skills.gd")
	var core := {}
	for s in Content.data("skills"):
		core[int(s.id)] = true
	var rx := []
	for f in FAM:
		rx.append(RegEx.create_from_string(String(f[1])))
	var per := {}
	var all := {applied = 0, partly = 0, none = 0, gap = 0, total = 0}
	var open := {}
	var rows := []
	var seen := {}
	for pr in range(1, 11):
		var c := {applied = 0, partly = 0, none = 0, gap = 0, total = 0}
		for i in Content.profession_skills(pr):
			var id := int(i)
			if seen.has(id):
				continue
			seen[id] = true
			var row = Content._ref("skills").get(str(id))
			var sk: Dictionary = Sk.skill(id)
			if row is Dictionary and Content.text_id(int(row.name_text)).strip_edges().to_upper() == "REMOVE":
				continue  # an unused client record named REMOVE (1330-1332), not a skill (dev-impl@ogw-systems)
			var t: String = Content.text_id(Content.skill_desc_tid(row)).to_lower() if row is Dictionary else ""
			var status := "applied"
			if not (core.has(id) or id in GLYPHS or preload("res://skill_defs.gd").has(id) or Generic.kind(sk) in ["ritual", "minion", "well", "ward"] or Generic.ATTUNE.has(id) \
					or (row is Dictionary and int(row.get("type", -1)) == 14 and Desc.rules(id - 1).has("spirit_hit")) or t == ""):
				var have := {}
				for k in Desc.rules(id):
					have[k] = true
				if row is Dictionary and not row.get("causes", []).is_empty():
					have["causes"] = true
				for p in (row.get("purpose", []) if row is Dictionary else []):
					have["purpose:" + String(p)] = true
				if not Desc.failure(id).is_empty():  # SC-13's failure chance (skills.gd fails_low_attribute)
					have["failure"] = true
				for ck in ["next", "next_use", "trigger", "on_damaged", "guard"]:  # a container rule: what it carries (sub:<key>, eff:<effect>)
					var cv = Desc.rules(id).get(ck)
					if cv is Dictionary:
						for sk2 in cv:
							if not (cv[sk2] is bool and not cv[sk2]) and not (cv[sk2] is int and cv[sk2] == 0):
								have["sub:" + String(sk2)] = true
						if cv.has("effect"):
							have["eff:" + String(cv.effect)] = true
						for o in (cv.get("on", []) if cv.get("on", []) is Array else []):
							have["on:" + String(o)] = true  # the event it listens for (DV-1's "whenever you lose a Dervish enchantment")
				var trg = Desc.rules(id).get("trigger")
				if trg is Dictionary and trg.has("per_count"):  # a trigger that counts (Channeling, Arcane Zeal)
					have["trigger_per"] = true
				var pr_rule = Desc.rules(id).get("per")
				if pr_rule is Dictionary:  # the PER table's kind (heal_self, armor_self, energy, ...): its family
					have["per:" + Content.txt(pr_rule.get("what", "")).get_slice("_", 0)] = true
					have["per_what:" + Content.txt(pr_rule.get("what", ""))] = true
				if int(row.get("type", -1)) == Generic.TRAP_TYPE:
					have["trap"] = true  # TR-4: a trap is easily interrupted by its type
				t = RegEx.create_from_string("if you have more energy than target foe|(a foe |foe )?suffering from \\w+|(strikes )?nearby instead of adjacent").sub(t, "", true)  # gates and overcast reach, not clauses
				t = RegEx.create_from_string(", (slowing his movement|lowering (your target's|that foe's|target foe's|your) maximum health by 20%%)").sub(t, "", true)  # a condition's own description
				var t_nolist := RegEx.create_from_string("\\([^)]*\\)").sub(t, "", true)  # a listed "(bleeding, blind, ...)" isn't a clause
				var named := 0
				var covered := 0
				var mine := []
				for f in range(FAM.size()):
					if rx[f].search(t_nolist if FAM[f][0] == "condition" else t):
						named += 1
						if FAM[f][2].any(func(k): return have.has(k)):
							covered += 1
						else:
							open[FAM[f][0]] = int(open.get(FAM[f][0], 0)) + 1
							mine.append(FAM[f][0])
				if named > 0 and covered == 0:
					status = "none"
				elif covered < named:
					status = "partly"
				if status != "applied" and guesses != "" and guesses.contains(Content.skill_name(id)):  # named in a GUESSES row
					status = "gap"
				if status != "applied" and pr == list_prof:
					rows.append([id, Content.skill_name(id), status, mine, have.keys(), Desc.rules(id), t])
			c[status] += 1
			c.total += 1
			all[status] += 1
			all.total += 1
		per[pr] = c
	return {per = per, all = all, open = open, rows = rows}


static func report(tree: SceneTree, list_prof := 0) -> void:
	## Prints the table (--skillaudit). GUESSES.md is read from the checkout next to the project (docs/).
	var g := ProjectSettings.globalize_path("res://").path_join("../docs/GUESSES.md")
	var guesses := FileAccess.get_file_as_string(g) if FileAccess.file_exists(g) else ""
	var a := audit(guesses, list_prof)
	print("opengw audit: SC-3 skill coverage (learnable skills; a regex screen of each skill's own text)%s" % ("" if guesses else " (GUESSES.md not found: no gap column)"))
	print("opengw audit: %-14s %5s %8s %7s %5s %5s %7s" % ["profession", "total", "applied", "partly", "none", "gap", "applied%"])
	for pr in a.per:
		var c: Dictionary = a.per[pr]
		print("opengw audit: %-14s %5d %8d %7d %5d %5d %6.0f%%" % [Content.profession_name(pr), c.total, c.applied, c.partly, c.none, c.gap, 100.0 * c.applied / maxf(c.total, 1.0)])
	var t: Dictionary = a.all
	print("opengw audit: %-14s %5d %8d %7d %5d %5d %6.0f%%" % ["all", t.total, t.applied, t.partly, t.none, t.gap, 100.0 * t.applied / maxf(t.total, 1.0)])
	var fams: Array = a.open.keys()
	fams.sort_custom(func(x, y): return int(a.open[x]) > int(a.open[y]))
	print("opengw audit: open clauses by family: %s" % ", ".join(fams.slice(0, 8).map(func(f): return "%s %d" % [f, a.open[f]])))
	for r in a.rows:  # --skillaudit=<profession>: its open skills, one line each
		print("opengw audit: %s %d %s: %s (its rule keys: %s)" % [r[2], r[0], r[1], ", ".join(r[3]), ", ".join(r[4])])
		if OS.get_cmdline_user_args().has("--skillaudit-rules"):  # the parsed rule itself (checking a family's keys)
			print("opengw audit:   rules %s" % str(r[5]).left(400))
			print("opengw audit:   text %s" % r[6])
