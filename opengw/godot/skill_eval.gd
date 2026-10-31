extends RefCounted
## Values, selectors and gates of a skill record (docs/SKILL-SCRIPTING.md 2.2): the one place a record's numbers and
## tokens become numbers and actors. Reads the skill table and the actors' state; writes nothing. skill_run.gd builds
## the context these take: caster, target, bearer, from, to, data (the event's fields), rank, sk (the skill table row).
## Pair numbers are the old parser's (desc_rules.gd PAIRS): 1 is the scale pair, 2 the bonus pair (both Desc.value, the
## same arithmetic the damage and heal lines use), 3 the duration (generic_skill.gd duration). Counters ("per") read only
## energy_lost (the drain's result, ctx.lost); state and chance gates are not wired yet: each warns and reads as 0 or false,
## and the validator's vocabulary is where a new one is added.

const S := preload("res://skills.gd")
const D := preload("res://desc_rules.gd")
const G := preload("res://generic_skill.gd")
const Content := preload("res://content.gd")


## The vocabulary (skill_validate.gd) the records are checked against.
static func vocab() -> Dictionary:
	return preload("res://skill_validate.gd").vocab()


## A Value at this context as a number. A "pct" of max_health reads the subject (ctx.to).
static func value(v, ctx: Dictionary) -> float:
	if not v is Dictionary:
		return 0.0
	if v.has("mult"):  # a Value times a plain number (27: the adjacent foes take 75% of the target's damage)
		return float(v.mult) * value(v.of, ctx)
	if v.has("pair"):
		var i := int(v.pair)
		if i == 3:
			return G.duration(ctx.sk, ctx.rank)
		return float(D.value(int(ctx.id), i, int(ctx.rank)))
	if v.has("per"):  # a count times a pair: "N for each point of energy lost" (generic_skill.gd per_amount x energy_lost)
		var p: Dictionary = v.per
		var count := int(ctx.get("lost", 0.0)) if str(p.get("count", "")) == "energy_lost" else 0
		return float(count * D.value(int(ctx.id), int(p.pair), int(ctx.rank)))
	if v.has("flat"):
		return float(v.flat)
	if v.has("percent"):
		return float(v.percent) / 100.0
	if v.has("pair_pct"):
		return float(D.value(int(ctx.id), int(v.pair_pct), int(ctx.rank))) / 100.0
	if v.has("pct"):
		var subject = ctx.get("to")
		if v.has("of") and v.of == "max_health" and _ok(subject):
			return float(v.pct) / 100.0 * float(subject.max_health)
		return float(v.pct)
	if v.has("const"):
		return float(Content.value(str(v.const), 0.0))
	if v.has("rank"):
		return lerpf(float(v.rank[0]), float(v.rank[1]), ctx.rank / Content.knob("skill_eval_rank_max"))
	push_warning("skill_eval: value %s not wired yet" % str(v))
	return 0.0


## A selector at this context: an actor, or null when it does not resolve (minion, spirit and corpse are not wired yet).
static func actor(sel: String, ctx: Dictionary):
	match sel:
		"caster":
			return ctx.caster
		"target":
			return ctx.target
		"bearer":
			return ctx.bearer
		"attacker":
			return ctx.data.get("attacker")
		"hit":
			return ctx.data.get("target")  # the target of the event (an attack's target, for a trigger)
		"ally":  # the old buff branch's pick (generic_skill.ally_for, AB-1): the selected ally if valid, else the most hurt in range, else you
			return G.ally_for(ctx.caster, ctx.target)
		"to":
			return ctx.get("to")
		"from":
			return ctx.get("from")
		"pet":
			return _pet(ctx.caster)
		"pet_or_target":
			var pet = _pet(ctx.caster)
			return pet if pet != null else ctx.target
	return null


## Whether one gate holds at this context. A "not" takes one gate, written as a list or spread over the items.
static func gate(g, ctx: Dictionary) -> bool:
	if not g is Array or g.is_empty():
		return false
	var name := str(g[0])
	var a: Array = g.slice(1)
	var subject = ctx.get("to")
	match name:
		"not":
			return not gate(a[0] if a.size() == 1 and a[0] is Array else a, ctx)
		"has":
			return _ok(subject) and subject.effects.conditions.has(str(a[0]))
		"state":  # the engine's own reading of a target state (generic_skill.gd target_is): of you, or of the selector given
			var who = actor(str(a[1]), ctx) if a.size() > 1 else subject
			return _ok(who) and G.target_is(who, str(a[0]))
		"holding":  # BU-1: you hold an item (energy_gate holding)
			return preload("res://bundle.gd").holding(ctx.get("caster"))
		"below_pct":
			return _ok(subject) and _ratio(subject) * 100.0 < float(a[0])
		"above_pct":
			return _ok(subject) and _ratio(subject) * 100.0 > float(a[0])
		"early_end":
			return ctx.data.get("early", false) == true
		"rank_ge":
			return ctx.rank >= int(a[0])
		"alive":
			var who = actor(str(a[0]), ctx)
			return _ok(who) and who.alive()
		"hostile":
			var foe = actor(str(a[0]), ctx)
			return _ok(foe) and foe.get("hostile") == true
		"opposed":  # the selector is on the other side from the caster (a foe to a player, or the reverse)
			var other = actor(str(a[0]), ctx)
			return _ok(other) and (other.get("hostile") == true) != (ctx.get("caster").get("hostile") == true)
		"animal":
			var beast = actor(str(a[0]), ctx)  # an animal is what can be made a pet (has make_pet)
			return _ok(beast) and beast.has_method("make_pet")
		"other":
			var other = actor(str(a[0]), ctx)
			return _ok(other) and other != ctx.caster
		"event":
			var seen = ctx.data.get(str(a[0]))
			var want = actor(str(a[1]), ctx)
			return _ok(seen) and seen == want
		"flag":  # a flag the record's own effects set (skill_run.gd: "removed" when a remove took one)
			return bool(ctx.get("flags", {}).get(str(a[0]), false))
		"skill_kind":  # F6: the skill of the event (data.skill_id) is a spell (is_spell), or a hex or enchantment (type 6, or a hex)
			var sk: Dictionary = S.skill(int(ctx.data.get("skill_id", 0)))
			if str(a[0]) == "spell":
				return G.is_spell(sk)
			var t := int(sk.get("type", -1))
			return t == 6 or String(G.cfg().get("kinds", {}).get(str(t), "")) == "hex"
		"combo_eq":
			return int(S.skill(int(ctx.data.get("skill_id", 0))).get("combo", 0)) == int(a[0])
	push_warning("skill_eval: gate %s not wired yet" % name)
	return false


static func _ok(who) -> bool:
	return who != null and is_instance_valid(who)


static func _ratio(who) -> float:
	return float(who.health) / maxf(1.0, float(who.max_health))


static func _pet(caster):
	return caster.get("pet") if _ok(caster) else null
