## GY-1 glyphs (docs/RULES.md "Glyphs"; wiki "Glyph" and each glyph's own page). A glyph (skill table type 12) gives
## charges that the caster's next spells use up, for its duration (most 15 s); a new glyph replaces the old; foes can't
## remove it (it is not an enchantment: nothing strips effects.glyph). Numbers are the client skill table's pairs at the
## glyph's attribute rank (scale, bonus, duration: rank 0 and 15, as the description's %str1..3%); the few the table
## doesn't carry come from the glyph's page (comments name it). The state lives on the bearer's effects node:
## effects.glyph = {id, charges, left, ...}; player.gd and skill_user.gd call the hooks below around a cast.

const Content := preload("res://content.gd")

const TYPE := 12  # the skill table's glyph type
const ELEMENTAL := [8, 9, 10, 11]  # attribute table ids: Air, Earth, Fire Magic, Water Magic (wiki "Elemental attributes")

# id -> what the glyph does (opengw-core/item_effects.json "glyphs", keyed by the id as text). A string names the table pair
# ("scale", "bonus", "duration") the number comes from; a number is the page's. secs 0 = no duration. spent_at_start: a
# cancelled or interrupted spell still uses a charge.
static var GLYPHS: Dictionary:
	get: return Content.data("item_effects").glyphs


static func at(id: int, pair: String, r: int) -> int:
	## A table pair at rank r, rounded as the tables are (Content.skill_description).
	var s = Content._ref("skills").get(str(id))
	if not s is Dictionary or s.get(pair + "0") == null:
		return 0
	return ceili(lerpf(float(s[pair + "0"]), float(s[pair + "15"]), r / 15.0) - 0.5)


static func value(spec: Dictionary, key: String, id: int, r: int) -> float:
	var v = spec.get(key, 0)
	return float(at(id, v, r)) if v is String else float(v)


static func is_glyph(sk: Dictionary) -> bool:
	return sk.get("generic", false) and int(sk.get("type", -1)) == TYPE


static func is_spell(sk: Dictionary) -> bool:
	return preload("res://generic_skill.gd").is_spell(sk)


static func of(who) -> Dictionary:
	if who == null or not is_instance_valid(who) or who.get("effects") == null:
		return {}
	return who.effects.glyph


static func start(who, sk: Dictionary) -> void:
	## The glyph's cast ends: its charges at the caster's rank in its attribute (an elemental glyph's own rank takes the
	## old glyph's elemental bonus: page notes), replacing any glyph the caster had.
	var id := int(sk.id)
	var spec: Dictionary = GLYPHS.get(str(id), {})
	if spec.is_empty() or who == null or who.get("effects") == null:
		return
	var r: int = preload("res://skills.gd").rank(who, sk.get("attribute"))
	var g := {id = id, charges = int(value(spec, "charges", id, r))}
	var secs := value(spec, "secs", id, r)
	g.left = secs if secs > 0.0 else INF
	for k in ["less", "attrs", "more_recharge", "heal", "heal_pct", "faster", "burn", "cast_s"]:
		if spec.has(k):
			g[k] = value(spec, k, id, r)
	for k in ["no_overcast", "steady", "spells_only", "renew", "drain", "spent_at_start", "dead_refund"]:
		if spec.get(k, false):
			g[k] = true
	var old: Dictionary = who.effects.glyph
	if old:
		print("opengw skills: %s replaces %s on %s (one glyph at a time)" % [Content.skill_name(id), Content.skill_name(int(old.id)), _name(who)])
	who.effects.glyph = g
	print("opengw skills: %s: glyph on %s, %d charge(s), %s (rank %d) %s" % [Content.skill_name(id), _name(who), g.charges,
		"no duration" if g.left == INF else "%.0f s" % g.left, r, g])


static func tick(who, dt: float) -> void:
	var g := of(who)
	if g.is_empty() or g.left == INF:
		return
	g.left -= dt
	if g.left <= 0.0 and not g.get("casting", false):
		end(who, "time")


static func end(who, why: String) -> void:
	var g := of(who)
	if g:
		print("opengw skills: %s ends on %s (%s)" % [Content.skill_name(int(g.id)), _name(who), why])
		who.effects.glyph = {}


static func cost_less(who, sk: Dictionary) -> int:
	## Glyph of (Lesser) Energy: the spell costs this much less (not below 0; skills.gd effective_energy).
	var g := of(who)
	return int(g.get("less", 0)) if g and is_spell(sk) else 0


static func no_overcast(who, sk: Dictionary) -> bool:
	## Glyph of Energy: the spell's own overcast is not caused (page: only the base overcast cost).
	var g := of(who)
	return g.get("no_overcast", false) and is_spell(sk)


static func cast_time(who, sk: Dictionary, t: float) -> float:
	## Glyph of Sacrifice (1/4 s, page anomaly) and Essence (instant): the spell's activation.
	var g := of(who)
	return minf(t, float(g.cast_s)) if g.has("cast_s") and is_spell(sk) else t


static func steady(who, sk: Dictionary) -> bool:
	## Glyph of Concentration: the spell can't be interrupted and dazed doesn't touch it.
	return of(who).get("steady", false) and is_spell(sk)


const RECHARGE_FLOOR := 0.5  # RC-1 (wiki "Recharge time"): reductions stack multiplicatively, at most 50% off


static func recharge(who, sk: Dictionary, base: float, mult := 1.0) -> float:
	## Renewal: none; Sacrifice: +30 s (the scale pair); Swiftness: 25% faster (the bonus pair). RC-1: mult is the
	## other reductions (WP-4's weapon halving); with Swiftness it is held to x0.5 (Fast Casting, in base, is outside).
	var fx = who.get("effects") if who != null else null
	if fx != null:  # SC-6 2: recharge-speed stances on you, multiplied in (RC-1: held to x0.5 with the rest)
		for k in ["recharge_all"] + (["recharge_spell"] if is_spell(sk) else []):
			for id in fx.boosts.get(k, {}):
				mult *= 1.0 - float(fx.boosts[k][id][0])
		for k in fx.boosts:  # SC-6 r2: "<kind> recharge N% faster"
			if String(k).begins_with("rechargek:") and preload("res://generic_skill.gd").kind_matches(String(k).substr(10), sk, int(sk.get("id", 0)), -1):
				for id in fx.boosts[k]:
					mult *= 1.0 - float(fx.boosts[k][id][0])
	mult *= preload("res://spirit.gd").recharge_mult(who)  # NR-1: Quickening Zephyr, Energizing Wind
	var g := of(who)
	if g.is_empty() or not is_spell(sk):
		return base * maxf(mult, RECHARGE_FLOOR)
	if g.get("renew", false):
		return 0.0
	return base * maxf(mult * (1.0 - float(g.get("faster", 0.0)) / 100.0), RECHARGE_FLOOR) + float(g.get("more_recharge", 0.0))


static func attr_bonus(who, attr) -> int:
	## Elemental Power, Energy: elemental attributes up while the glyph lasts, for every skill (pages' notes).
	## NX-2: plus Elemental Attunement's "+N to Air, Fire, Water and Earth" while it lasts.
	if attr == null:
		return 0
	var att = who.get_meta("attune_164") if who != null and is_instance_valid(who) and who.has_meta("attune_164") else null  # GT-1: no engine error when absent
	var plus: int = int(att.plus) if att != null and att.until > preload("res://actor.gd").game_s() and who.get("effects") != null \
		and who.effects.sources.has(164) and str(attr) in att.attrs else 0
	var g := of(who)
	if g.is_empty() or not g.has("attrs"):
		return plus
	return plus + (int(g.attrs) if str(attr) in elemental_names() else 0)


static var _elemental = null


static func elemental_names() -> Array:
	## The four elemental attributes' engine keys (Content.file_skill's attribute names).
	if _elemental == null:
		_elemental = []
		for i in ELEMENTAL:
			var a = Content._ref("attributes").get(str(i))
			if a is Dictionary:
				_elemental.append(Content.text_id(int(a.name_text), 0))
	return _elemental


static func cast_start(who, sk: Dictionary) -> void:
	## A skill starts (its cost, recharge and activation already read the glyph). A non-spell ends Sacrifice; a spell
	## marks the glyph as in use, and Energy / Lesser Energy / Renewal spend their charge now.
	var g := of(who)
	if g.is_empty() or is_glyph(sk):
		return
	if not is_spell(sk):
		if g.get("spells_only", false):
			end(who, "a non-spell skill")
		return
	g.casting = true
	if g.get("spent_at_start", false):
		_spend(who, g)


static func before_finish(who, sk: Dictionary, target) -> void:
	## The spell's effect is next: Immolation burns a foe target first (page notes), Restoration heals the caster.
	var g := of(who)
	if g.is_empty() or not g.get("casting", false) or not is_spell(sk):
		return
	if g.has("burn") and target != null and is_instance_valid(target) and target != who and target.alive() \
			and bool(target.get("hostile")) != bool(who.get("hostile")):
		preload("res://fx.gd").condition(target, "burning", float(g.burn), who)  # SL-1
	if g.has("heal") and who.alive():
		var base := int(sk.energy_cost) if sk.get("energy_cost") != null else 0  # page: independent of cost modifiers
		var amount := int(g.heal) + floori(base * float(g.heal_pct) / 100.0)
		who.health = mini(who.health + amount, who.max_health)
		preload("res://events.gd").emit("hp", who, {hp = who.health, max = who.max_health, delta = amount, by = null, heal = true})
		print("opengw skills: %s heals %s for %d (%d + %d%% of %d energy)" % [Content.skill_name(int(g.id)), _name(who), amount,
			int(g.heal), int(g.heal_pct), base])


static func after_finish(who, sk: Dictionary, target = null) -> void:
	## The spell took effect: its charge is used (Essence: and all energy is lost, after the spell's own gains).
	## GY-2 (wiki "Glyph of Lesser Energy" notes): a spell that fails because its target died while it was cast uses no
	## charge of that glyph (its charge, spent at the start, comes back). Other glyphs' pages don't say (GUESSES).
	var g := of(who)
	if g.is_empty() or not g.get("casting", false) or not is_spell(sk):
		return
	g.casting = false
	if g.get("dead_refund", false) and target_died(who, sk, target):
		g.charges += 1
		print("opengw skills: %s: no charge used on %s (the target died during the cast), %d left" % [
			Content.skill_name(int(g.id)), _name(who), g.charges])
		return
	if g.get("drain", false):
		var pool = who.get_node("Skills") if who.has_node("Skills") else who
		pool.energy = 0.0
		print("opengw skills: %s: %s loses all energy" % [Content.skill_name(int(g.id)), _name(who)])
	if not g.get("spent_at_start", false):
		_spend(who, g)
	elif g.charges <= 0 or g.left <= 0.0:
		end(who, "used up")


static func target_died(who, sk: Dictionary, target) -> bool:
	## GY-2: the spell's target (not the caster) is gone or dead at the end of its cast; a resurrection's isn't a failure.
	if target == null or (is_instance_valid(target) and target == who):
		return false
	if "resurrect" in preload("res://skills.gd").purpose(int(sk.get("id", 0)), []):
		return false
	return not is_instance_valid(target) or not target.alive()


static func cancelled(who) -> void:
	## The spell was interrupted or cancelled: no charge used, except where spent at the start (page notes).
	var g := of(who)
	if g.is_empty() or not g.get("casting", false):
		return
	g.casting = false
	if g.charges <= 0 or g.left <= 0.0:
		end(who, "used up")


static func _spend(who, g: Dictionary) -> void:
	g.charges -= 1
	print("opengw skills: %s: a charge used on %s, %d left" % [Content.skill_name(int(g.id)), _name(who), g.charges])
	if g.charges <= 0 and not g.get("casting", false):
		end(who, "used up")


static func _name(n) -> String:
	return Content.txt(n.get("display_name")) if n != null and n.get("display_name") else "you"
