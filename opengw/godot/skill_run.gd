extends RefCounted
## The interpreter for skill records (docs/SKILL-SCRIPTING.md 2.4): cast() walks a record's effects in order, then installs
## its hooks on the target through events.gd. The same code runs every skill; no per-skill branch. A verb is the fx.gd
## function named in VERBS; skill_validate.gd's vocabulary says which verbs and arguments a record may use.

const Fx := preload("res://fx.gd")
const Ev := preload("res://events.gd")
const E := preload("res://skill_eval.gd")
const S := preload("res://skills.gd")
const Content := preload("res://content.gd")

## The text the engine logs for an interrupt reason (the vocabulary holds only the token).
const INTERRUPT_REASONS := {"knocked_down": "knocked down"}
## The events.gd hook index of a record's end effects (its hooks use 0, 1, ...).
const END_HOOK := 1000


## Runs record rec cast by caster on target at attribute rank rank: its effects in order, then its hooks on the target.
static func cast(rec: Dictionary, caster, target, rank: int) -> void:
	var prev: int = preload("res://generic_skill.gd").begin_application()  # EF-2
	_cast_in_app(rec, caster, target, rank)
	preload("res://generic_skill.gd").end_application(prev)


static func _cast_in_app(rec: Dictionary, caster, target, rank: int) -> void:
	var ctx := _ctx(rec, caster, target, rank)
	for e in rec.get("effects", []):
		_effect(e, ctx)
	for i in rec.get("hooks", []).size():
		_install(rec, i, ctx)
	if rec.has("end"):
		_install_end(rec, ctx)


## An attack's landed-hit effects (rec.on_hit: "if this attack hits"). The attack's landing calls this in its hit branch only
## (skill_defs.land); cast never runs them, so a blocked, missed, dodged or stray attack gives none.
static func land(rec: Dictionary, caster, target, rank: int) -> void:
	var ctx := _ctx(rec, caster, target, rank)
	for e in rec.get("on_hit", []):
		_effect(e, ctx)


static func _ctx(rec: Dictionary, caster, target, rank: int) -> Dictionary:
	var id := int(rec.get("id", 0))
	return {caster = caster, target = target, bearer = target, to = target, from = caster, data = {}, rank = rank,
		sk = S.skill(id), id = id, flags = {}}


## The record's end effects run when its effect ends on the target (the old on_end: the same moment the old heal_on_end
## clause runs, after the effect_end event). Its own subscription key (END_HOOK), so a hook of the same skill is not replaced.
static func _install_end(rec: Dictionary, ctx: Dictionary) -> void:
	var handler := Callable(load("res://skill_run.gd"), "_on_end").bind(rec, ctx.caster, ctx.rank, ctx.sk)
	## the end is on the actor the record's buff lands on: the ally on an ally-target skill (ally_for), else the cast target
	var on = E.actor("ally", ctx) if rec.get("effects", []).any(func(e): return e.get("do") == "buff" and e.get("to") == "ally") else ctx.target
	Ev.subscribe(on, int(rec.get("id", 0)), ["effect_end"], INF, handler, END_HOOK)


## The effect ended on who: the record's end effects, each skipped when its holder is gone (dead or freed, as the old on_end).
static func _on_end(name: String, who, data: Dictionary, rec: Dictionary, caster, rank: int, sk: Dictionary) -> void:
	var id := int(rec.get("id", 0))
	if int(data.get("skill_id", 0)) != id:
		return
	Ev.unsubscribe_hook(who, id, END_HOOK)
	var ctx := {caster = caster, target = who, bearer = who, to = who, from = caster, data = data, rank = rank, sk = sk, id = id}
	for e in rec.get("end", []):
		var holder = E.actor(str(e.get("to", "bearer")), ctx)
		if holder == null or not is_instance_valid(holder) or not holder.alive():
			continue
		_effect(e, ctx)


## Installs hook index of rec on its bearer (on_whom, default the bearer): it runs when its event reaches that bearer,
## for its lifetime (or until it has been used count times); an effect_end of the skill ends it.
static func _install(rec: Dictionary, index: int, ctx: Dictionary) -> void:
	var h: Dictionary = rec.hooks[index]
	var who = E.actor(str(h.get("on_whom", "bearer")), ctx)
	var until_used: bool = h.get("for") is String and h.for == "until_used"
	var seconds: float = INF if until_used else E.value(h.get("for", {}), ctx)
	var limit := int(h.get("count", 1 if until_used else 0))  # 0: no limit
	var handler := Callable(load("res://skill_run.gd"), "_on_event").bind(rec, index, ctx.caster, ctx.rank, ctx.sk, {n = 0}, limit)
	Ev.subscribe(who, int(rec.get("id", 0)), [str(h.on), "effect_end"], seconds, handler, index)


## A subscribed event reached the bearer: the hook's filter, then its effects with the bearer as target.
static func _on_event(name: String, who, data: Dictionary, rec: Dictionary, index: int, caster, rank: int, sk: Dictionary,
		state: Dictionary, limit: int) -> void:
	var id := int(rec.get("id", 0))
	if name == "effect_end":
		if int(data.get("skill_id", 0)) == id:
			Ev.unsubscribe(who, id)
		return
	if not (who.get("effects") != null and who.effects.has_skill(id)):
		Ev.unsubscribe(who, id)  # the effect left without its end event (a strip, a well, zoning): the hook goes
		return
	var ctx := {caster = caster, target = who, bearer = who, to = who, from = caster, data = data, rank = rank, sk = sk, id = id}
	var h: Dictionary = rec.hooks[index]
	for g in h.get("when", []):
		if not E.gate(g, ctx):
			return
	state.n += 1
	for e in h.get("do", []):
		_effect(e, ctx)
	if limit > 0 and state.n >= limit:
		Ev.unsubscribe_hook(who, id, index)


## One effect: its from and to, then its when-gates, then its verb.
static func _effect(e: Dictionary, ctx: Dictionary) -> void:
	ctx.from = E.actor(str(e.get("from", "caster")), ctx)
	ctx.to = E.actor(str(e.get("to", "target")), ctx)
	for g in e.get("when", []):
		if not E.gate(g, ctx):
			return
	_do(e, ctx)


## Runs the inner effects of an each once per match, each match standing as the target: the whole skill applied to it, as
## generic_skill.gd _apply_all does for area_foes and area_party (approximate, from the description).
static func _each(e: Dictionary, ctx: Dictionary) -> void:
	var anchor = E.actor(str(e.get("anchor", "target")), ctx)
	var reach := Content.range_in(str(e.get("reach", "")), 0.0)
	for o in each_matches(str(e.get("who", "")), anchor, reach, str(e.get("skip", "none")), ctx):
		var sub := ctx.duplicate()
		sub.target = o
		sub.bearer = o
		sub.to = o
		for inner in e.get("effects", []):
			_effect(inner, sub)


## The matches of an each. foes_in_reach: the anchor's side (the target's, for area_foes), other than the anchor, within
## reach of the anchor. party_in_reach: the anchor's party (the caster's) within reach of the anchor. skip drops the target
## and/or the caster from the matches.
static func each_matches(who: String, anchor, reach: float, skip: String, ctx: Dictionary) -> Array:
	var skipped := []
	if skip in ["target", "target_caster"]:
		skipped.append(ctx.target)
	if skip in ["caster", "target_caster"]:
		skipped.append(ctx.caster)
	var G := preload("res://generic_skill.gd")
	var pool: Array = G.everyone(anchor.get_tree()) if who == "foes_in_reach" else G.party_of(anchor)
	var hostile: bool = anchor.get("hostile") == true
	return pool.filter(func(o): return is_instance_valid(o) and o != anchor and not o in skipped and o.alive() \
		and (o.get("hostile") == true) == hostile and anchor.dist(o) <= reach)


static func _do(e: Dictionary, ctx: Dictionary) -> void:
	var to = ctx.to
	var from = ctx.from
	var id: int = ctx.id
	match str(e.get("do", "")):
		"each":
			_each(e, ctx)
		"heal":
			var n := int(E.value(e.get("amount", {}), ctx))
			if e.get("heal_mult", false) and to != null and is_instance_valid(to) and to.get("effects") != null:
				n = roundi(n * to.effects.heal_mult())  # WA-1: the bearer's healing modifiers (deep wound and the like), as the old on_end clause
			Fx.heal(to, n)
		"gain_energy":
			Fx.gain_energy(to, int(E.value(e.get("amount", {}), ctx)))
		"lose_energy":
			Fx.lose_energy(to, int(E.value(e.get("amount", {}), ctx)))
		"steal_health":
			Fx.steal_health(from, to, int(E.value(e.get("amount", {}), ctx)))
		"condition":
			Fx.condition(to, str(e.get("id", "")), E.value(e.get("secs", {}), ctx), from, int(e.get("app", 0)))
		"knock_down":
			Fx.knock_down(to, E.value(e.get("secs", {}), ctx) if e.has("secs") else -1.0, from)
		"interrupt":  # why "skill": the interrupting skill's own name (the old desc_extras interrupt)
			var why := str(e.get("why", ""))
			Fx.interrupt(to, str(ctx.sk.get("name", "")) if why == "skill" else str(INTERRUPT_REASONS.get(why, "")),
				bool(e.get("real", true)))
		"end_effect":
			Fx.end_effect(to, id)
		"buff":
			var secs: float = E.value(e.get("secs", {}), ctx)
			if e.get("resist", false) and to != ctx.caster and to != null and is_instance_valid(to) and to.get("effects") != null:
				secs *= to.effects.resistance()  # NR-1: a foe's slow lasts as long as its resistance allows (generic_skill.gd slow path)
			Fx.buff(to, str(e.get("kind", "")), id, E.value(e.get("amount", {}), ctx), secs,
				bool(e.get("enchantment", false)))
		"drain":  # DS-8 / SC-2: the foe's energy down by amount; the per-count of the same skill reads what was taken (energy_lost)
			var lost := Fx.drain(to, int(E.value(e.get("amount", {}), ctx)))
			ctx.lost = lost
			print("opengw skills: %s: approximate (from description): %s loses %d energy" % [str(ctx.sk.get("name", "")), str(to.name) if is_instance_valid(to) else "", int(lost)])
		"hold":
			var values := []
			for v in e.get("values", []):
				values.append(E.value(v, ctx))
			Fx.hold(to, str(e.get("kind", "")), id, values)
		"damage":
			var amount := int(E.value(e.get("amount", {}), ctx))
			if e.has("pen"):  # the old spell hit (generic_skill.gd, the spell branch): typed at 3 x the caster's level, with the bundle's penetration
				var G := preload("res://generic_skill.gd")
				amount = load("res://actor.gd").typed_hit(amount, amount, int(Content.knob("combat_damage_per_level")) * int(from.level), to, str(e.get("dtype", "")),
					G.pen_with_bundle(float(e.pen), from, ctx.sk), from, bool(e.get("spell", false)))
				preload("res://dmgmon.gd").by(id)  # CL-1: the skill this damage comes from
			Fx.damage(to, amount, from, str(e.get("dtype", "")))
		"hex":
			Fx.hex(to, id, E.value(e.get("secs", {}), ctx), from, mini(Content.knob_min1("energy_pips_cap"), int(E.value(e.degen, ctx))) if e.has("degen") else 0)  # the old branch caps the pips at 10
		"timed":
			Fx.timed(to, id, E.value(e.get("secs", {}), ctx), from, mini(Content.knob_min1("energy_pips_cap"), int(E.value(e.regen, ctx))) if e.has("regen") else 0)  # the old buff branch caps the pips at 10
		"area_dot":  # AO-1 / ground effect: the spot is the target's; the penetration takes the bundle, as the spell hit does
			var pen := preload("res://generic_skill.gd").pen_with_bundle(float(e.get("pen", 0.0)), from, ctx.sk)
			Fx.area_dot(from, to, str(e.get("reach", "")), E.value(e.get("secs", {}), ctx), int(E.value(e.get("amount", {}), ctx)),
				str(ctx.sk.get("name", "")), str(e.get("dtype", "")), pen, id)
		"revive":
			Fx.revive(to, E.value(e.get("pct", {}), ctx), E.value(e.energy, ctx) if e.has("energy") else -1.0)
		"summon":  # a minion's level is the record's level value (fx.gd summon; minion.gd raise picks the corpse)
			Fx.summon(to, from, str(e.get("kind", "")), int(E.value(e.get("level", {}), ctx)) if e.has("level") else 0, ctx.sk)
		"step":
			Fx.step(ctx.caster, ctx.target, str(e.get("how", "")))
		"remove":  # the flag "removed" says this removal took one (27 Shatter Delusions: its damage waits on it)
			ctx.flags.removed = Fx.remove(to, str(e.get("kind", "")), int(E.value(e.get("amount", {}), ctx)), str(e.get("id", ""))) > 0
		"stat":
			var factor := float(e.get("mult", 1.0 + float(e.get("add", 0.0))))
			Fx.stat(to, str(e.get("stat", "")), id, factor, E.value(e.get("duration", {}), ctx), bool(e.get("toggle", false)))
		_:
			push_warning("skill_run: skill %d verb %s not wired" % [id, str(e.get("do", ""))])
