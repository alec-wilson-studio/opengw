## generic_skill.gd, part 1 of 6: whole functions moved unedited from the one file (tools/splitcheck.py); each calls only into the parts below it

const Fx := preload("res://fx.gd")  # FX-1
const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Desc := preload("res://desc_rules.gd")
const Defs := preload("res://skill_defs.gd")
const WELL_TYPE := 9  # NW-1: the skill table's well spells (8 skills, all "exploit ... corpse ... to create a well")
const TRAP_TYPE := 21  # the skill table's trap type
static var _durations = null  # DU-1: skill_durations.json, sourced seconds for table skills without a duration pair
static var _ench_by = null  # WP-9: the caster whose enchantment apply() is putting on (its weapon's "Of Enchanting")
static var _ench_id := 0
static var _extend := 1.0  # EM-1: this cast's own "lasts N% longer" (Extend Enchantments; Vocal Was Sogolon), x on duration()
static var _force_on = null  # DS-5: the party member a party-wide buff is being put on (bearer override)
const ATTUNE := {169: [["Earth Magic"], 30], 184: [["Fire Magic"], 30], 208: [["Water Magic"], 30], 225: [["Air Magic"], 30],
	164: [["Air Magic", "Earth Magic", "Fire Magic", "Water Magic"], "pair1", 2]}
static var _attack_snap := {}  # KD-6: instance id -> "attacking" as the skill began (its own hit turns a foe on you)
const MAINTAINED := 131072  # MT-1: the skill table's duration on maintained enchantments (all 28 are type 6)
const COMPASS := 5000.0  # UK-1: compass range in game units (constants.json note); a bearer past it loses the upkeep
const RANGE_GRACE_S := 5.0  # MT-2 (wiki "Range"): it drops only after the bearer has been past it this long
const RECALL := 925  # DE-3 (wiki "Range"): Recall's grace is 1 s
const RECALL_GRACE_S := 1.0
static var life_loss := false  # RV-12b: set while a lethal life steal goes through take_damage (no damage hooks)
static var _spreading := false
static var _app_now := 0  # EF-2: the application in progress (0 = none); its writers share one effect_start per actor and skill
static var _app_serial := 1
const CAUSES := {"bleeding": "bleeding", "blind": "blind", "burning": "burning", "crippled": "crippled",
	"deep_wound": "deep_wound", "disease": "disease", "poison": "poisoned", "dazed": "dazed", "weakness": "weakness"}
const CAUSE_WORDS := {"bleeding": "bleed", "blind": "blind", "burning": "burn|on fire", "crippled": "crippl", "deep_wound": "deep wound",
	"disease": "disease", "poisoned": "poison", "weakness": "weak", "dazed": "daze", "cracked_armor": "cracked armor", "knockdown": "knock"}
static var cond_removed := false  # HE-2: this cast's cure removed a condition (the "if a condition is removed" gate)
static var ench_removed := false  # DV-1: this cast removed one of the caster's enchantments (the "removed" gate)
const DERVISH := 10  # the skill table's profession number
const MORALE_SPENT := INF  # MO-4: a skill that waits for a morale boost is disabled (no seconds) until morale_clear
static var hit_blocked := false  # DM-2: the conditions step runs for a blocked attack: only "if ... blocked" ones apply
static var hit_crit := false  # GC-4: set by player.gd around an attack skill's conditions
static var _cond = null  # CD-1: skill_durations.json "conditions"
const ALLY_TARGETS := [3, 4]  # PA-4: the skill table's target byte: 3 an ally, 4 another ally (39 of the 42 described say "other ally")
const MELEE_ATTRS := ["Axe Mastery", "Hammer Mastery", "Swordsmanship", "Dagger Mastery", "Scythe Mastery"]  # GP-1: melee attack skills' attributes
static var attack_hit := false  # RD-1: the damage being dealt now comes from an attack (attack_damage)
static var damage_dtype := ""  # TG-5 D: the type of the damage being dealt now (actor.gd typed_hit, attack_damage); read once by damaged()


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

static func cfg() -> Dictionary:
	return Content.value("generic_skills", {})


static func is_enchantment(sk: Dictionary) -> bool:
	## RA-1: an enchantment spell (the table's type 6, as is_spell's note).
	return int(sk.get("type", -1)) == 6


static func attack_landed(t) -> void:
	## TR-4 (wiki "Trap"): any attack that hits you while you set a trap interrupts it (called where attacks land).
	if t == null or not is_instance_valid(t) or not t.has_method("interrupt"):
		return
	var id := 0
	if t.get("_casting") != null and float(t._casting) > 0.0:
		id = int(t._cast_id)  # you
	elif t.has_node("Skills") and t.get_node("Skills").casting():
		id = int(t.get_node("Skills")._cast.id)  # an AI character
	if id and (preload("res://effects.gd").skill_type(id) == TRAP_TYPE or Defs.rules(id).get("easily_interrupted", false)):  # RA-3: Precision Shot
		Fx.interrupt(t, "hit while setting a trap")


static func is_spell(sk: Dictionary) -> bool:
	## CR-1: a spell for dazed: the table types the kinds map calls spell or hex, and enchantments (type 6, per the
	## kinds note); hand-written skills included.
	var t := int(sk.get("type", -1))
	if t == TRAP_TYPE:
		return false  # TR-3 (wiki "Trap"): a trap is its own skill type, not a spell (the core kinds map files it as one)
	return t == 6 or String(cfg().get("kinds", {}).get(str(t), "")) in ["spell", "hex"]


static func _duration(sk: Dictionary, rank: int) -> float:
	var d0 := float(sk.get("duration", 0))
	var d15 := float(sk.get("duration15", d0))
	if d0 == 0.0 and d15 == 0.0:
		if _durations == null:
			_durations = JSON.parse_string(FileAccess.get_file_as_string("res://skill_durations.json")).durations
		var o: Array = _durations.get(str(int(sk.get("id", -1))), [])
		if o:
			return lerpf(float(o[0]), float(o[1]), rank / 15.0)  # DU-1: from the wiki copy (no minimum: the number is sourced)
	if d0 > 0.0 or d15 > 0.0:
		return lerpf(d0, d15, rank / 15.0)  # DU-2: the table's own duration (Ether Prism's 3 s stays 3 s); no floor
	return float(cfg().get("min_duration_s", 5.0))  # no duration anywhere: the floor (GUESSES)


static func heals_guess(sk: Dictionary) -> bool:
	## The profession / attribute guess (generic.json), used when the description doesn't settle it.
	var prof := int(sk.get("profession", 0))
	var attr := int(sk.get("attribute_id", -1))
	if cfg().get("damage_attributes", []).any(func(x): return int(x) == attr):
		return false  # a healing profession's damage attribute (its spells hurt)
	if cfg().get("healing_attributes", []).any(func(x): return int(x) == attr):
		return true  # a healing attribute of another profession
	return cfg().get("healing_professions", []).any(func(x): return int(x) == prof)  # JSON numbers are floats


static func _cut_recharge(bearer, id: int, pct: float) -> void:
	## NX-2: skill id (just used) recharges pct% faster.
	var rc = bearer.get_node("Skills")._recharge if bearer.has_node("Skills") else bearer.get("_recharge")
	if rc is Dictionary and rc.has(id):
		rc[id] = float(rc[id]) * (1.0 - pct / 100.0)
		print("opengw skills: %s recharges %.0f%% faster: %.1f s (NX-2)" % [Content.skill_name(id), pct, rc[id]])


static func attuned_use(who, sk: Dictionary) -> void:
	## TG-3: a skill used while attuned to its attribute gives back 1 energy plus pct% of its base energy cost.
	var now: float = load("res://actor.gd").game_s()
	for id in ATTUNE:
		var a = who.get_meta("attune_%d" % id) if who.has_meta("attune_%d" % id) else null  # GT-1: no engine error when absent
		if a == null or a.until <= now or not who.effects.sources.has(id):
			continue
		if str(sk.get("attribute", "")) in a.attrs:
			var back: float = 1.0 + a.pct / 100.0 * float(Content._ref("skills").get(str(int(sk.id)), {}).get("energy", 0))
			var su = who.get_node("Skills") if who.has_node("Skills") else null
			if su != null:
				su.energy = minf(su.energy + back, su.energy_max())
			else:
				who.energy = minf(who.energy + back, who.energy_cap() if who.has_method("energy_cap") else who.max_energy)
			print("opengw skills: %s: %s gets %.1f energy back (TG-3)" % [Content.skill_name(id), _name(who), back])


static func melee_hit_taken(bearer, attacker) -> void:
	## TG-3 (Visages): the bearer hit by a melee attack: its adjacent foes lose all adrenaline and N energy.
	if bearer == null or not is_instance_valid(bearer) or bearer.get("effects") == null:
		return
	for id in bearer.effects.sources.keys():
		var mh: Dictionary = Defs.rules(id).get("melee_hit", {}) if id is int else {}
		if mh.is_empty():
			continue
		var n := 0
		for o in bearer.get_tree().get_nodes_in_group("actors") + bearer.get_tree().get_nodes_in_group("players"):
			if o.alive() and (o.get("hostile") == true) != (bearer.get("hostile") == true) and bearer.dist(o) <= Content.range_in("adjacent", 156.0):
				var su = o.get_node("Skills") if o.has_node("Skills") else null
				if su != null:
					su.adrenaline.clear()
					su.energy = maxf(su.energy - float(mh.energy), 0.0)
				elif o.get("adrenaline") is Dictionary:
					o.adrenaline.clear()
					o.energy = maxf(o.energy - float(mh.energy), 0.0)
				n += 1
		print("opengw skills: %s: %s hit in melee: %d adjacent foe(s) lose adrenaline and %d energy (TG-3)" % [Content.skill_name(id), _name(bearer), n, int(mh.energy)])


static func _snap_attacking(caster) -> Dictionary:
	## KD-6 ("attacking foes struck by Whirlwind"): who was attacking when the skill took effect, before its hits made
	## an idle foe turn on the caster.
	var out := {}
	if caster == null or not is_instance_valid(caster) or not caster.is_inside_tree():
		return out
	var side: bool = caster.get("hostile") == true
	for o in caster.get_tree().get_nodes_in_group("actors") + caster.get_tree().get_nodes_in_group("players"):
		if is_instance_valid(o) and o.alive() and (o.get("hostile") == true) != side:
			out[o.get_instance_id()] = _attacking_now(o)
	return out


static func fixed_battery(sk: Dictionary) -> bool:
	## PA-5: a fixed "+N energy regeneration" counts only on a timed skill aimed at an ally (the wiki's batteries);
	## elsewhere the fixed figure rides a form, a well or an upkeep this doesn't model.
	return Defs.rules(int(sk.get("id", 0))).has("energy_regen_flat") and int(sk.get("target_type", 0)) in ALLY_TARGETS and not maintained(sk)


static func maintained(sk: Dictionary) -> bool:
	return int(sk.get("duration", 0)) == MAINTAINED


static func end_maintained(caster, id := -1, log := true) -> void:
	## MT-1: the caster stops maintaining skill id (-1: every one; on its death, player.gd/actor.gd).
	var keep: Array = []
	for h in caster.get_meta("maintained", []):
		if id == -1 or h[1] == id:
			if is_instance_valid(h[0]):
				h[0].set_meta("fx_by_%d" % h[1], caster)  # its caster, for on_end's rank and credit (as before)
				Fx.end_effect(h[0], h[1])  # MK-1: sources AND its boosts go (HE-2 / RED-3 / DS-8 hold them open-ended while maintained); end_skill runs on_end (HE-1 / GC-3)
				if log:
					print("opengw skills: %s ends on %s" % [Content.skill_name(h[1]), _name(h[0])])
		else:
			keep.append(h)
	caster.set_meta("maintained", keep)


static func guard(bearer, amount: int) -> int:
	## TG-5 D, before the damage lands: Mark of Protection heals the bearer for it instead (up to its max); Protective
	## Bond holds a single hit to N% of max Health, its caster paying the energy each time (or it ends).
	if amount <= 0 or bearer.get("effects") == null:
		return amount
	for id in bearer.effects.damage_hooks.keys():
		if not bearer.effects.sources.has(id):
			bearer.effects.damage_hooks.erase(id)
			continue
		var h: Dictionary = bearer.effects.damage_hooks[id]
		if h.g.has("heal_instead"):
			var n := mini(amount, int(h.g.heal_instead_n))
			Fx.heal(bearer, n)
			print("opengw skills: %s: %s is healed for %d instead of taking it" % [Content.skill_name(id), _name(bearer), n])
			amount -= n
		if h.g.has("cap_pct") and amount > 0:
			var cap := floori(bearer.max_health * float(h.g.cap_pct) / 100.0)
			if amount > cap:
				var pool = energy_pool(h.by) if h.by != null and is_instance_valid(h.by) else null
				if pool != null and pool.energy >= float(h.g.energy_n):
					pool.energy -= float(h.g.energy_n)
					print("opengw skills: %s: %s loses %d, not %d (%s pays %d energy)" % [Content.skill_name(id), _name(bearer), cap, amount, _name(h.by), int(h.g.energy_n)])
					amount = cap
				else:
					Fx.end_effect(bearer, id)
					bearer.effects.sources.erase(id)
					bearer.effects.damage_hooks.erase(id)
					print("opengw skills: %s ends (no energy to pay)" % Content.skill_name(id))
	return amount


static func attack_attr(who, attr):
	## RT-1 (Weapon of Mastery: "your attacks use channeling magic instead of your normal weapon attribute"): the
	## attribute this character's attacks use: the skill's own while it lasts, else the weapon's.
	if who == null or who.get("effects") == null or who.effects.boosts.get("attack_attribute", {}).is_empty():
		return attr
	return skill_rec(int(who.effects.boosts.attack_attribute.keys()[0])).get("attribute", attr)


static func skill_rec(id: int) -> Dictionary:
	return preload("res://skills.gd").skill(id)


static func adrenaline_gain(who, points: int) -> int:
	## TG-5 G: adrenaline gained, with "you gain N% more" effects on who (they add); NR-1 Infuriating Heat doubles it.
	points = preload("res://spirit.gd").adrenaline(who, points)
	if who == null or who.get("effects") == null:
		return points
	var m := 1.0
	for id in who.effects.boosts.get("adrenaline_more", {}):
		m += float(who.effects.boosts.adrenaline_more[id][0])
	if enchantments_on(who).is_empty():  # EM-1 Natural Temper: "while not under the effects of an enchantment"
		for id in who.effects.boosts.get("adrenaline_more_unench", {}):
			m += float(who.effects.boosts.adrenaline_more_unench[id][0])
	return roundi(points * m)


static func pay_steady(who) -> bool:
	## TG-5 E: Mantra of Resolve / Pious Concentration: an interrupt is refused if its price is paid (energy, or one of
	## your Dervish enchantments); without it the effect ends and the interrupt goes ahead.
	if who == null or who.get("effects") == null:
		return false
	for id in who.effects.boosts.get("steady_cost", {}).keys():
		var cost := float(who.effects.boosts.steady_cost[id][0])
		if cost >= 0.0:
			var pool = energy_pool(who)
			if pool != null and pool.energy >= cost:
				pool.energy -= cost
				print("opengw skills: %s: not interrupted (%s pays %d energy)" % [Content.skill_name(id), _name(who), int(cost)])
				return true
		else:
			var dv = who.effects.sources.keys().filter(func(s): return s is int and who.effects.skill_type(s) == 6 \
				and int(Content._ref("skills").get(str(s), {}).get("profession", 0)) == DERVISH)
			if not dv.is_empty():
				Fx.end_effect(who, dv[0])
				print("opengw skills: %s: not interrupted (%s loses %s)" % [Content.skill_name(id), _name(who), Content.skill_name(dv[0])])
				return true
		Fx.end_effect(who, id)
		print("opengw skills: %s ends (nothing to pay)" % Content.skill_name(id))
	return false


static func on_condition(bearer, cond: String, gained: bool, secs: float, from) -> void:
	## TG-5 E: Fragility (the hexed foe and its adjacent allies take N each time it gains or loses a new condition);
	## Fevered Dreams (a new condition on the hexed foe goes on every foe in the area too; not again from those).
	if bearer == null or not is_instance_valid(bearer) or bearer.get("effects") == null:
		return
	for id in bearer.effects.boosts.get("cond_damage", {}).keys():
		var n := int(bearer.effects.boosts.cond_damage[id][0])
		var hit := [bearer]
		for o in bearer.get_tree().get_nodes_in_group("actors") + bearer.get_tree().get_nodes_in_group("players"):
			if o != bearer and is_instance_valid(o) and o.alive() and (o.get("hostile") == true) == (bearer.get("hostile") == true) and bearer.dist(o) <= Content.range_in("adjacent", 156.0):
				hit.append(o)
		for o in hit:
			Fx.damage(o, n, null)
		print("opengw skills: %s: %s %s %s: %d take %d" % [Content.skill_name(id), _name(bearer), "suffers" if gained else "recovers from", cond, hit.size(), n])
	if gained and not _spreading and not bearer.effects.boosts.get("cond_spread", {}).is_empty():
		_spreading = true
		var n2 := 0
		for o in bearer.get_tree().get_nodes_in_group("actors") + bearer.get_tree().get_nodes_in_group("players"):
			if o != bearer and is_instance_valid(o) and o.alive() and o.get("effects") != null and (o.get("hostile") == true) == (bearer.get("hostile") == true) and bearer.dist(o) <= Content.range_in("in_the_area", 312.0):
				Fx.condition(o, cond, secs, from)
				n2 += 1
		_spreading = false
		print("opengw skills: %s spreads to %d foe(s) in the area (Fevered Dreams)" % [cond, n2])


static func near_spirit(who) -> bool:
	## TG-5 A: a spirit (spirit.gd, group "spirits") within earshot of who (Spirit Channeling).
	var reach := Content.range_in("earshot_aggro", 1000.0)
	return who.get_tree().get_nodes_in_group("spirits").any(func(s): return is_instance_valid(s) and s.alive() and who.dist(s) <= reach)


## EF-2: one application (a cast) begins; the outermost one sets the id its writers share. Returns what to restore.

static func begin_application() -> int:
	var prev := _app_now
	if prev == 0:
		_app_now = _app_serial
		_app_serial += 1
	return prev


static func end_application(prev: int) -> void:
	_app_now = prev


## EF-2: the one effect_start emit. Every writer of a skill's effect on who calls it (_timed, _maintain, an enchantment's
## boost, a held value): once per application of the skill on that actor, so a cast that writes the effect in two places
## emits one. A writer outside any cast is its own application.

static func start_effect(who, id: int, by) -> void:
	if who == null or not is_instance_valid(who) or who.get("effects") == null:
		return
	var app := _app_now
	if app == 0:
		app = _app_serial
		_app_serial += 1
	if who.effects.started.get(id, 0) == app:
		return
	who.effects.started[id] = app
	preload("res://events.gd").emit("effect_start", who, {skill_id = id, by = by})
	preload("res://fx.gd").skill_effect_started(who, id)  # GS-1: the record's visual and sound


static func _heal_on_end(bearer, id: int, by) -> void:
	## HE-1 (the description: "when ... ends, you gain / that ally (foe) is healed for N", "the caster is healed for N
	## when ... ends"): the bearer (or the caster) gets the pair at the caster's rank, through its healing modifiers.
	if preload("res://skill_defs.gd").record(id).has("end"):
		return  # the record's end effects own it now (skill_run.gd _on_end): not a second heal
	var he: Dictionary = Defs.rules(id).get("heal_on_end", {})
	if he.is_empty():
		return
	var who = by if he.who == "caster" else bearer
	if who == null or not is_instance_valid(who) or not who.alive():
		return
	var S = load("res://skills.gd")
	var sk: Dictionary = S.skill(id)
	var rank: int = S.rank(by, sk.get("attribute")) if by != null and is_instance_valid(by) else 0
	var n := roundi(Desc.value(id, int(he.pair), rank) * who.effects.heal_mult())  # WA-1 deep wound and the like
	var was: int = who.health
	Fx.heal(who, n)
	print("opengw skills: %s ends: %s healed for %d (HE-1)" % [Content.skill_name(id), _name(who), who.health - was])


static func _em1d_self(caster, sk: Dictionary, target, rank: int, r: Dictionary) -> void:
	## EM-1d slice 2: gains for the caster.
	if r.has("self_gain_if") and target != null and is_instance_valid(target) and target.get("max_health") != null:
		var g: Dictionary = r.self_gain_if
		var v := Desc.value(int(sk.id), int(g.pair), rank)
		if target.health * 100 < int(g.below) * target.max_health:
			if g.what == "health":
				caster.health = mini(caster.max_health, caster.health + v)
				print("opengw skills: %s: %s is below %d%%: %s gains %d health" % [sk.name, _name(target), int(g.below), _name(caster), v])
			elif caster.has_method("gain_adrenaline"):
				caster.gain_adrenaline(v * 25)
				print("opengw skills: %s: %s is below %d%%: %s gains %d strike(s) of adrenaline" % [sk.name, _name(target), int(g.below), _name(caster), v])
		else:
			print("opengw skills: %s: %s isn't below %d%% health: nothing" % [sk.name, _name(target), int(g.below)])


static func next_attr_start(who, sk: Dictionary) -> void:
	## RT-2b Ritual Lord: your next skill (not Ritual Lord itself) takes the boost; a binding ritual (type 22) recharges
	## N% faster and Ritual Lord recharges at once. The boost goes when that skill finishes (next_attr_end).
	var na = who.get_meta("next_attr") if who != null and is_instance_valid(who) and who.has_meta("next_attr") else null
	if na == null or not na.armed or int(sk.get("id", -1)) == int(na.id) or who.effects.boosts.get("next_attr", {}).is_empty():
		return
	na.armed = false
	na.skill = int(sk.id)
	if int(sk.get("type", -1)) == 22 and who.get("_recharge") is Dictionary:
		who._recharge[int(sk.id)] = float(who._recharge.get(int(sk.id), 0.0)) * (1.0 - float(na.faster))
		who._recharge[int(na.id)] = 0.0
		print("opengw skills: Ritual Lord: %s recharges %d%% faster, Ritual Lord at once" % [sk.get("name", "?"), roundi(float(na.faster) * 100)])


static func next_attr_end(who, id: int) -> void:
	var na = who.get_meta("next_attr") if who != null and is_instance_valid(who) and who.has_meta("next_attr") else null
	if na != null and int(na.get("skill", -1)) == id:
		if who.effects.boosts.get("next_attr", {}).has(int(na.id)):
			Fx.end_effect(who, int(na.id))
		who.remove_meta("next_attr")


static func next_attr_bonus(who, attr) -> int:
	## RT-2b: Ritual Lord's +N on that profession's attributes while it waits for (or runs) your next skill.
	if attr == null or who == null or not is_instance_valid(who) or who.get("effects") == null or who.effects.boosts.get("next_attr", {}).is_empty():
		return 0
	var na = (who.get_meta("next_attr") if who.has_meta("next_attr") else null)
	if na == null:
		return 0
	for a in Content._ref("attributes"):
		if Content.attr_name(int(a)).to_lower() == Content.txt(attr).to_lower():
			return int(who.effects._boost("next_attr")) if Content.profession_name(int(Content._ref("attributes")[a].profession)).to_lower() == String(na.prof) else 0
	return 0


static func spirit_ward(spirit) -> Array:
	## RT-2 Armor of Unfeeling: [damage fraction kept, crit immune] for a spirit within earshot of its caster's ward.
	var c = spirit.get_meta("caster") if spirit != null and is_instance_valid(spirit) and spirit.has_meta("caster") else null
	if c == null or not is_instance_valid(c) or c.get("effects") == null or c.effects.boosts.get("spirit_ward", {}).is_empty() or c.dist(spirit) > Content.range_in("earshot_aggro", 1000.0):
		return [1.0, false]
	return [1.0 - c.effects._boost("spirit_ward"), not c.effects.boosts.get("spirit_ward_crit", {}).is_empty()]


static func heal_out(caster, sk: Dictionary) -> float:
	## MK-2 (Unyielding Aura: "your monk spells heal for +N% more health"): the caster's outgoing heal multiplier for sk.
	if caster == null or not is_instance_valid(caster) or caster.get("effects") == null:
		return 1.0
	var m := 1.0
	var key := "heal_out:%d" % int(sk.get("profession", 0))
	for id in caster.effects.boosts.get(key, {}):
		m *= 1.0 + float(caster.effects.boosts[key][id][0])
	return m


static func _end_res_random(bearer, by) -> void:
	## MK-2 Unyielding Aura's end: one random other dead party member back with full health and energy, at its caster.
	var c = by if by != null and is_instance_valid(by) else bearer
	var dead: Array = (c.get_tree().get_nodes_in_group("party") + c.get_tree().get_nodes_in_group("players")).filter(func(a): return a != c \
		and is_instance_valid(a) and not a.alive() and (a.get("hostile") == true) == (c.get("hostile") == true))
	if dead.is_empty():
		return
	var who = dead[preload("res://game.gd").roll_int(0, dead.size() - 1)]
	who.revive(who.max_health)
	var pl = energy_pool(who)
	if pl != null:
		pl.energy = pl.energy_cap()
	who.global_position = c.global_position
	print("opengw skills: Unyielding Aura ends: %s is back with full health and energy, at %s" % [_name(who), _name(c)])


static func corpse_in_earshot(who) -> bool:
	## HX-2c: a corpse (a dead creature not yet faded, any side) within earshot of who.
	var reach := Content.range_in("earshot_aggro", 1000.0)
	for o in who.get_tree().get_nodes_in_group("actors"):
		if is_instance_valid(o) and not o.alive() and not o.is_queued_for_deletion() and who.dist(o) <= reach:
			return true
	return false


static func water_hexed(t, but := 0) -> bool:
	## HX-2c: t is under a hex (table types 4 / 8) of the Water Magic attribute (the client's attribute 11).
	if t == null or t.get("effects") == null:
		return false
	var water := preload("res://template.gd").attr_key(11)
	for id in t.effects.sources:
		if int(id) == but:
			continue
		var r = Content._ref("skills").get(str(int(id)))
		if r is Dictionary and int(r.get("type", 0)) in [4, 8] and preload("res://template.gd").attr_key(int(r.get("attribute", -1))) == water:
			return true
	return false


static func enchantments_on(who) -> Array:
	## RV-8: the enchantment skills (skill table type 6) on who: its sources and boosts, each once.
	var fx = who.get("effects") if who != null and is_instance_valid(who) else null
	if fx == null:
		return []
	var ids := {}
	for id in fx.sources.keys():
		if id is int and fx.skill_type(id) == 6:
			ids[id] = true
	for k in fx.boosts:
		for id in fx.boosts[k].keys():
			if id is int and fx.skill_type(id) == 6:
				ids[id] = true
	return ids.keys()


static func pen_with_bundle(p: float, who, sk: Dictionary) -> float:
	## BU-2 (Cruel / Destructive Was ...): a held item's armor penetration for Ritualist skills, combined with the skill's own.
	var b: float = preload("res://bundle.gd").pen(who, sk)
	return 1.0 - (1.0 - p) * (1.0 - b) if b > 0.0 else p


static func per_count(caster, target, count: String, lost: float, pre := {}) -> int:
	## SC-1 #3: how many of the counted thing there are (desc_rules per.count); effects.gd sources: a hex is a negative
	## pip source, an enchantment any other (as the effects row and strip read them).
	if count in ["ench_self_lost", "necro_hex_removed", "hex_cond_removed", "cond_moved"]:
		return int(pre.get("n", 0))  # per_before's snapshot
	if count == "cond_removed_all":
		return int(pre.get("removed", 0))
	var on = caster if count in ["spirits_earshot", "maintained_self", "ench_self", "cond_self", "dead_allies", "foes_earshot", "allies_earshot", "ench_self_other", "foes_area", "allies_nearby", "signets_bar"] else target
	if on == null or not is_instance_valid(on):
		return 0
	var fx = on.get("effects")
	match count:
		"energy_lost":
			return int(lost)
		"cond_self":
			return fx.conditions.size() if fx else 0
		"ench_target", "ench_self":
			return enchantments_on(on).size()  # RV-8: enchantment skills, not every non-hex effect
		"ench_hex_target":
			return enchantments_on(on).size() + (fx.sources.keys().filter(func(id): return id is int and int(fx.sources[id]) < 0).size() if fx else 0)
		"cond_target":
			return fx.conditions.size() if fx else 0
		"dead_allies":
			return on.get_tree().get_nodes_in_group("party").filter(func(a): return a != on and not a.alive()).size()
		"spirits_earshot":  # RT-2 Mend Body and Soul: spirits within earshot of you (any side)
			return on.get_tree().get_nodes_in_group("spirits").filter(func(sp): return is_instance_valid(sp) and sp.alive() \
				and on.dist(sp) <= Content.range_in("earshot_aggro", 1000.0)).size()
		"maintained_self":  # MK-2 Blessed Signet: the enchantments you are maintaining
			return caster.get_meta("maintained", []).filter(func(h): return is_instance_valid(h[0])).size()
		"allies_earshot":  # SC-1 #3 phase 3: the caster's allies within earshot (not itself)
			var reach2 := Content.range_in("earshot_aggro", 1000.0)
			var side2: bool = on.get("hostile") == true
			return (on.get_tree().get_nodes_in_group("actors") + on.get_tree().get_nodes_in_group("players")).filter(func(a): return a != on and is_instance_valid(a) \
				and a.alive() and (a.get("hostile") == true) == side2 and on.dist(a) <= reach2).size()
		"cond_removed_all":  # Cautery Signet: the conditions this cast removed (you and the party)
			return int(pre.get("removed", 0))
		"ench_self_other":  # Mirage Cloak: your enchantments other than this skill's (set by per_effect)
			return enchantments_on(on).filter(func(id): return id != int(pre.get("self_id", -1))).size()
		"allies_nearby":  # Leader's Zeal: the caster's allies within "nearby" (240), not itself
			var reach4 := Content.range_in("nearby", 240.0)
			var side4: bool = on.get("hostile") == true
			return (on.get_tree().get_nodes_in_group("actors") + on.get_tree().get_nodes_in_group("players")).filter(func(a): return a != on and is_instance_valid(a) \
				and a.alive() and (a.get("hostile") == true) == side4 and on.dist(a) <= reach4).size()
		"signets_bar":  # Mantra of Signets: signets on the caster's bar (skills.gd SIGNET_TYPE)
			var bar2: Array = on.bar if on.get("bar") is Array else (on.get_node("FoeAI").skills.bar if on.has_node("FoeAI") else [])
			return bar2.filter(func(id): return int(id) > 0 and int(preload("res://skills.gd").skill(int(id)).get("type", -1)) == preload("res://skills.gd").SIGNET_TYPE).size()
		"hex_target":  # Signet of Twilight: hexes on the target
			return fx.sources.keys().filter(func(id): return id is int and int(fx.sources[id]) < 0).size() if fx else 0
		"foes_area":  # SC-1 #3 Channeling: foes within "in the area" (312) of the caster
			var reach3 := Content.range_in("in_the_area", 312.0)
			var side3: bool = on.get("hostile") == true
			return (on.get_tree().get_nodes_in_group("actors") + on.get_tree().get_nodes_in_group("players")).filter(func(a): return a != on and is_instance_valid(a) \
				and a.alive() and (a.get("hostile") == true) != side3 and on.dist(a) <= reach3).size()
		"foes_earshot":  # SC-1 #18: foes of the caster within earshot (aggro range)
			var reach := Content.range_in("earshot_aggro", 1000.0)
			var side: bool = on.get("hostile") == true
			return everyone(on.get_tree()).filter(func(a): return a != on and a.alive() and (a.get("hostile") == true) != side and on.dist(a) <= reach).size()  # GR-1: you too
		"adrenal_target":
			var bar: Array = on.bar if on.get("bar") is Array else (on.get_node("FoeAI").skills.bar if on.has_node("FoeAI") else [])
			return bar.filter(func(id): return int(id) > 0 and preload("res://skills.gd").adrenaline_points(preload("res://skills.gd").skill(int(id))) > 0).size()
	return 0


static func per_amount(sk: Dictionary, rank: int, per: Dictionary) -> int:
	return int(per.fixed) if per.has("fixed") else Desc.value(int(sk.id), int(per.pair), rank)


static func res_energy(sk: Dictionary, who, rank: int) -> void:
	## SC-2 phase 3: a resurrection's energy for who (its description's N% of max energy; full; zero).
	var spec = Defs.rules(int(sk.get("id", 0))).get("res_energy")
	var pool = energy_pool(who)
	if spec == null or pool == null or not pool.has_method("energy_cap"):
		return
	var pct := float(Desc.value(int(sk.id), int(spec.pair), rank)) if spec.has("pair") else float(spec.pct)
	pool.energy = pool.energy_cap() * clampf(pct, 0.0, 100.0) / 100.0
	print("opengw party: %s comes back with %d%% energy (%.0f)" % [_name(who), roundi(pct), pool.energy])


static func energy_pool(who):
	## SC-2: whose energy a skill takes or gives: an AI character's Skills node (skill_user.gd), or you (player.gd).
	if who == null or not is_instance_valid(who):
		return null
	var su = who.get_node_or_null("Skills")
	return su if su != null else (who if who.get("max_energy") != null else null)


# CT-3: the skill table's causes names (skills.json, RULES.md +24/+28) -> constants.json condition ids; slow and cold
# aren't conditions here, knockdown goes through knock_down()

static func causes(sk: Dictionary) -> Array:
	## CT-3: the conditions the client skill table says this skill causes (any language); [] when none or the cache
	## predates them (VERSION 56).
	var s = Content._ref("skills").get(str(int(sk.get("id", 0))))
	var cs: Array = s.causes if s is Dictionary and s.get("causes") is Array else []
	var drop: Array = Defs.rules(int(sk.get("id", 0))).get("drop_causes", [])
	cs = cs.filter(func(c): return not c in drop) if drop else cs  # CF-1: a table cause its own text (and wiki page) doesn't have
	return cs.filter(func(c): return text_names(s, c))  # DM-3: and any other one its own text never names (Chilblains: disease)


static func text_names(rec, c: String) -> bool:
	## DM-3: whether skill record rec's own description (TX-1's text id) names condition c (any form: "Diseased",
	## "suffers from Bleeding", "knocked down"); true without a real description (another language, no %str numbers: a
	## name-only or "(monster only)" text) or for a cause with no word here, so only a description that plainly lacks it drops it.
	if Game.lang != 0 or not rec is Dictionary or not CAUSE_WORDS.has(c):
		return true
	var t := Content.text_id(Content.skill_desc_tid(rec)).to_lower()
	if not "%str" in t:
		return true  # no real description to judge by (a monster's name-only or "(monster only)" text, another record's)
	return RegEx.create_from_string(CAUSE_WORDS[c]).search(t) != null


static func morale_lock(who, id: int, secs: float) -> float:
	## MO-4: a skill whose text says it only recharges on a morale boost (record recharge "morale", else the text's rule) is
	## disabled once used (MORALE_SPENT) until morale_clear. Yours is kept in Game.me.morale_spent, so it stays spent
	## across explorable zones (runtime only, not saved). An outpost does not clear it (wiki: the signet's text).
	## GAP (unsourced): spent state survives explorable zones; add_morale (player.gd) clears on any boost > 0, even one that only counters the death penalty or is capped (old behaviour; the wiki text names only "a morale boost").
	var morale: bool = preload("res://skill_defs.gd").record(id).get("recharge", "") == "morale" or Defs.rules(id).get("morale_recharge", false)
	if not morale:
		return secs
	if who != null and who.is_in_group("player") and not id in Game.me.morale_spent:
		Game.me.morale_spent.append(id)
	print("opengw skills: %s: disabled until a morale boost (MO-4)" % Content.skill_name(id))
	return MORALE_SPENT


static func morale_clear(player) -> void:
	## MO-4: the one clear. The player gained a morale boost: every skill spent on one is ready again.
	for id in Game.me.morale_spent:
		if player != null and is_instance_valid(player) and player.get("_recharge") is Dictionary and player._recharge.has(int(id)):
			player._recharge[int(id)] = 0.0
	Game.me.morale_spent.clear()


static func _boost_ids(who) -> Array:
	var ids := []
	for k in who.effects.boosts:
		ids.append_array(who.effects.boosts[k].keys())
	return ids


static func lose_enchantment(caster, sk: Dictionary) -> void:
	## DV-1 (the description: "you lose / remove 1 Dervish enchantment", "you lose all enchantments"): once per cast, the
	## caster's most recently applied Dervish enchantment ends (our pick: no page names the order; GUESSES), or every
	## enchantment for "all"; end_skill, so its own "when ... ends" still happens. Sets ench_removed for the gates.
	## GT-1: never the skill being cast itself (Ether Prodigy "Lose all enchantments. For N seconds, ...": the others,
	## then it starts; ending itself at once fired its own end, 2 health per energy, and killed --glyphtest's caster).
	var how: String = Defs.rules(int(sk.get("id", 0))).get("lose_enchantment", "")
	if how == "" or caster == null or not is_instance_valid(caster):
		return
	var key := "%d:%d" % [Engine.get_physics_frames(), int(sk.id)]
	if caster.get_meta("dv1_done", "") == key:
		return
	caster.set_meta("dv1_done", key)
	var fx = caster.effects
	var held: Array = fx.sources.keys()
	for k in fx.boosts:
		held.append_array(fx.boosts[k].keys())
	var mine: Array = held.filter(func(id): return id is int and id != int(sk.id) and fx.skill_type(id) == 6 and (how == "all" or int(Content._ref("skills").get(str(id), {}).get("profession", 0)) == DERVISH))
	var uniq := {}
	for id in mine:
		uniq[id] = float(caster.get_meta("fx_end_%d" % id, 0.0)) - float(caster.get_meta("fx_len_%d" % id, 0.0))  # when it was applied (game s, RV-9b)
	var order: Array = uniq.keys()
	order.sort_custom(func(a, b): return uniq[a] > uniq[b])
	var gone := order if how == "all" else order.slice(0, 1)
	for id in gone:
		fx.end_skill(id)
	ench_removed = not gone.is_empty()
	print("opengw skills: %s: %s -> enchantment lost: %s (DV-1)" % [sk.name, _name(caster), ", ".join(gone.map(func(id): return Content.skill_name(id))) if gone else "no enchantment"])


## A record's landed-hit effects (rec.on_hit) already apply condition cond: the table's cause for it is then skipped, so one hit
## gives it once (the Inspector's 382 double bleed). Only that cause: the record's other table causes still run.

static func _on_hit_gives(sk: Dictionary, cond: String) -> bool:
	var rec: Dictionary = preload("res://skill_defs.gd").record(int(sk.get("id", 0)))
	for e in rec.get("on_hit", []):
		if e.get("do") == "condition" and str(e.get("id", "")) == cond:
			return true
	return false


static func target_is(t, state: String) -> bool:
	## GC-1: a description's gate on the target's state, as the engine knows it (checked before the skill's interrupt).
	## casting: a spell in progress; moving: walking or running now; attacking: told to attack (you, a controlled
	## actor) or an AI foe with its target within its weapon reach (our reading of "attacking").
	match state:
		"casting":
			return t.has_method("casting_spell") and t.casting_spell()
		"using_skill":  # HX-2c Overload: any skill in its activation (a spell, an attack skill, ...)
			if t.get("_casting") != null and float(t._casting) > 0.0:
				return true
			return t.has_node("Skills") and t.get_node("Skills").casting()
		"not_enchanted":  # HX-2c Enchanter's Conundrum
			return not t.effects.enchanted()
		"water_hex":  # HX-2c Freezing Gust
			return water_hexed(t)
		"not_water_hex":
			return not water_hexed(t)
		"moving":
			return Vector2(t.velocity.x, t.velocity.z).length() > 0.1
		"not_moving":
			return Vector2(t.velocity.x, t.velocity.z).length() <= 0.1
		"burning":  # PR-2: "if target foe is Burning"
			return t.get("effects") != null and t.effects.conditions.has("burning")
		"hexed":  # GC-2; RV-5: hexes are the table's types 4 and 8 (as well.gd)
			return t.effects.hexed()
		"overcast":  # skill 194: the actor is Overcast (the energy it has lost to exhaustion: you, or an AI's Skills node; else 0)
			var oc = t.get("overcast")
			if oc == null and t.has_node("Skills"):
				oc = t.get_node("Skills").get("overcast")
			return float(oc or 0.0) > 0.0
		"removed":  # DV-1: this cast removed one of the caster's enchantments
			return ench_removed
		"not_removed":
			return not ench_removed
		"blocked":  # DM-2: closed on a hit (on_blocked runs those)
			return hit_blocked
		"crit":  # GC-4: the hit that carries this attack skill was critical (player.gd sets hit_crit; AI skill hits roll none)
			return hit_crit
		"condition":
			return not t.effects.conditions.is_empty()
		"isolated":  # DR-8: "not adjacent to any allies" (Horns of the Ox): no other creature of its side within adjacent range
			var reach := Content.range_in("adjacent", 156.0)
			return not (t.get_tree().get_nodes_in_group("actors") + t.get_tree().get_nodes_in_group("players")).any(func(a): return a != t \
				and is_instance_valid(a) and a.alive() and a.get("hostile") == t.get("hostile") and t.dist(a) <= reach)
		"not_casting":  # DR-7: "if target foe is not using a skill"
			return not target_is(t, "casting")
		"moving_or_knocked_down":  # DR-4 (QA): "a foe that is moving or knocked down" (Melandru's Shot)
			return target_is(t, "moving") or target_is(t, "knocked_down")
		"two_conditions":  # TG-6: "if target foe has two or more conditions" (Fevered Dreams)
			return t.get("effects") != null and t.effects.conditions.size() >= 2
		"hexed_or_condition":  # DR-4: "suffering from a hex or condition" (Iron Palm)
			return target_is(t, "hexed") or target_is(t, "condition")
		"not_enchanted":
			return not t.effects.enchanted()
		"enchanted":  # HE-2: "if that ally is under the effects of an enchantment"
			return t.effects.enchanted()
		"knocked_down":
			return t.effects.knocked_down()
		"below_half_health":  # SC-2 phase 3: "if target foe is below 50% Health"
			return t.health * 2 < t.max_health
		"not_attacking":  # RT-1: Warmonger's Weapon
			return not target_is(t, "attacking")
		"attacking_or_moving":  # KD-6: Gust "foes struck ... while attacking or moving"
			return target_is(t, "attacking") or target_is(t, "moving")
		"using_skill":  # KD-6: Earth Vortex "any foe using a skill when struck": any skill being activated
			if t.has_method("casting_spell") and t.casting_spell():
				return true
			if t.has_node("Skills"):
				return t.get_node("Skills").casting()
			return float(t.get("_casting") if t.get("_casting") != null else 0.0) > 0.0
		"attacking":
			if _attack_snap.has(t.get_instance_id()):  # KD-6: as the skill began
				return bool(_attack_snap[t.get_instance_id()])
			return _attacking_now(t)
	return false


static func _attacking_now(t) -> bool:
	if t.get("attacking"):
		return true
	var tt = t.get("target")
	return tt != null and is_instance_valid(tt) and t.has_method("dist") and t.dist(tt) <= float(t.get("melee") if t.get("melee") != null else 0.0) + 20.0


static func condition_secs(sk: Dictionary) -> float:
	## CD-1: no described pair: the sourced seconds from skill_durations.json "conditions", else min_duration_s (a gap).
	if _cond == null:
		_cond = JSON.parse_string(FileAccess.get_file_as_string("res://skill_durations.json")).get("conditions", {})
	return float(_cond.get(str(int(sk.get("id", -1))), cfg().get("min_duration_s", 5.0)))


static func ally_buff_count() -> int:
	## AB-1 (startup log): table skills whose approximate buff now lands on an ally (target byte 3).
	var n := 0
	var kinds: Dictionary = cfg().get("kinds", {})
	for id in Content._ref("skills"):
		var s: Dictionary = Content._ref("skills")[id]
		if int(s.get("target", 0)) == 3 and not kinds.has(str(int(s.type))) and int(s.type) != 22:
			n += 1
	return n


static func _name(t) -> String:
	return Content.txt(t.get("display_name")) if t.get("display_name") else "you"


static func using(t) -> int:
	## SC-6: the skill t is activating (or swinging) now, else 0.
	if t == null or not is_instance_valid(t):
		return 0
	if t.has_method("gain_xp"):  # you
		return int(t._cast_id) if t._casting > 0.0 else maxi(int(t._swing_id), 0)
	var su = t.get_node_or_null("Skills")
	return int(su._cast.id) if su != null and su.casting() else 0


static func _recharge_per_kd(caster, sk: Dictionary, rank: int) -> void:
	## KD-6 "None Shall Pass!": "recharges N seconds faster for each foe knocked down (maximum M seconds)": its recharge,
	## started when it was used, is cut N per foe it knocked down this use, M at most in all.
	var rk: Dictionary = Defs.rules(int(sk.id)).recharge_per_kd
	var br := bar_recharge(caster)
	if br.is_empty():
		return
	var key := "kd6_%d" % int(sk.id)
	var now := "%d" % Engine.get_physics_frames()
	var done: Array = caster.get_meta(key) if caster.has_meta(key) else ["", 0.0]
	if done[0] != now:
		done = [now, 0.0]
	var cut := minf(float(Desc.value(int(sk.id), int(rk.per), rank)), float(Desc.value(int(sk.id), int(rk.max), rank)) - float(done[1]))
	if cut <= 0.0:
		return
	done[1] = float(done[1]) + cut
	caster.set_meta(key, done)
	br[1][int(sk.id)] = maxf(0.0, float(br[1].get(int(sk.id), 0.0)) - cut)
	print("opengw skills: %s: recharges %.0f s faster (%.0f in all this use)" % [sk.name, cut, done[1]])


static func bar_recharge(u) -> Array:
	## SC-6: [bar, recharge dict (id -> seconds)] of you (player.gd) or an AI (skill_user.gd), else [].
	if u == null or not is_instance_valid(u):
		return []
	if u.has_method("gain_xp"):
		return [u.bar, u._recharge]
	var su = u.get_node_or_null("Skills")
	return [su.bar, su._recharge] if su != null else []


static func shield_interrupt(who, why: String) -> bool:
	## EM-2f Mantra of Concentration: "the next time you would be interrupted, you are not interrupted": spends it.
	var fx = who.get("effects") if who != null and is_instance_valid(who) else null
	if fx == null or fx.boosts.get("interrupt_shield", {}).is_empty():
		return false
	var sid = fx.boosts.interrupt_shield.keys()[0]
	print("opengw skills: %s isn't interrupted (%s): %s" % [_name(who), why, Content.skill_name(int(sid))])
	fx.end_skill(int(sid))
	return true


static func illusion_weapon(attacker, t) -> bool:
	## GP-2b Illusionary Weaponry: "your melee attacks neither hit nor fail to hit. Instead, [it] deals N damage to your
	## targets for each melee attack": no miss, block, armor or critical roll; N to the target; true = handled.
	var fx = attacker.get("effects") if attacker != null and is_instance_valid(attacker) else null
	if fx == null or fx.boosts.get("iweapon", {}).is_empty() or not is_melee(attacker) or t == null or not is_instance_valid(t) or not t.alive():
		return false
	var n := int(fx.boosts.iweapon.values()[0][0])
	print("opengw combat: %s's melee attack: Illusionary Weaponry deals %d to %s" % [_name(attacker), n, _name(t)])
	Fx.damage(t, n, attacker)
	return true


static func is_melee(by) -> bool:
	## TF-1: whether this attacker's attacks are melee (an AI's attack_kind; yours: your weapon's range).
	if by == null or not is_instance_valid(by):
		return false
	if by.has_method("attack_kind"):
		return by.attack_kind() == "melee" or by.attack_kind() in ["axe", "sword", "hammer", "daggers", "scythe"]
	if by.has_method("weapon"):
		return float(by.weapon().get("range_inches", 0)) <= 144.0
	return false


static func _foes_near(who, area: String) -> Array:
	## DR-8: who's foes (you included, for a foe) within the named range of who.
	var reach := Content.range_in(area, 0.0)
	return (who.get_tree().get_nodes_in_group("actors") + who.get_tree().get_nodes_in_group("players")).filter(func(a): return a != who \
		and is_instance_valid(a) and a.alive() and (a.get("hostile") == true) != (who.get("hostile") == true) and a.has_method("interrupt") and who.dist(a) <= reach)


static func damage_dealt(by, amount: int) -> int:
	## SN-2 Shadow Form: "you cannot deal more than N damage with a single skill or attack" (each hit's amount, capped).
	if by == null or not is_instance_valid(by) or by.get("effects") == null or amount <= 0:
		return amount
	var held: Dictionary = by.effects.boosts.get("deal_cap", {})
	if held.is_empty():
		return amount
	return mini(amount, int(held.values()[0][0]))


static func assassin_enchantments(who) -> int:
	## SN-2 Shadow Form: how many Assassin (profession 7) enchantments are on who (its N-point reduction each, effects reduce).
	if who == null or who.get("effects") == null:
		return 0
	return who.effects.sources.keys().filter(func(h): return h is int and who.effects.skill_type(h) == 6 \
		and int(preload("res://skills.gd").skill(h).get("profession", 0)) == 7).size()


static func give_sn1(caster, sk: Dictionary, target, rank: int) -> void:
	## SN-1: Unseen Fury's "cannot be blocked by Blinded foes" on the caster (boost unblock_blind [1, its seconds]).
	var r: Dictionary = Defs.rules(int(sk.get("id", 0)))
	if r.has("unblock_blind") and caster.get("effects") != null:
		Fx.hold(caster, "unblock_blind", int(sk.id), [1.0, float(Desc.value(int(sk.id), int(r.unblock_blind), rank))])


static func everyone(tree: SceneTree) -> Array:
	## RV-9 (foil): every combatant: the actors and the players (you aren't in "actors"; well.gd and trap.gd do the same).
	return tree.get_nodes_in_group("actors") + tree.get_nodes_in_group("players")
