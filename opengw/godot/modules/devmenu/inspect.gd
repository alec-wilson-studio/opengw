extends RefCounted
## Inspect (module devmenu, D3): what rows are behind the thing you looked at. of() reads what the game already keeps on an actor
## (its foes/npcs row id, model meta, placement meta, skill bar, armor, effects, the knobs read at setup) into lines {t, id, tbl}: an id is a table id (/mod <table> <id>) or a knob id.

const Game := preload("res://game.gd")
const Content := preload("res://content.gd")
const SETUP := [["leash", "leash"], ["creature_reach", "melee"], ["creature_attack_interval", "attack_interval"], ["calm_time", "calm_time"]]  # knob -> the actor var that holds it (spec: it follows the knob while the actor lives, until other code sets it)


static func _l(t: String, id := "", tbl := "") -> Dictionary:
	return {t = t, id = id, tbl = tbl}


static func of(a, at := Vector3.ZERO, me = null) -> Array:
	## The lines for an actor (or, for null, the ground at `at`); `me` is your character (it has dp and morale).
	if a == null:
		return []
	var out := []
	var table := "foes" if a.hostile else "npcs"
	var rec: Dictionary = {}
	for r in Content.data(table):
		if r.id == a.id:
			rec = r
	out.append(_l("%s  L%d  hp %d/%d  armor %d  speed %.0f" % [a.display_name, a.level, a.health, a.max_health, a.armor, a.run_speed]))
	out.append(_l("row " + (a.id if rec else "(none: a generated actor)"), a.id if rec else "", table))
	var model: String = str(a.get_meta("model", a.id))
	if Content.data("models").has(model):
		out.append(_l("model " + model, model, "models"))
	if a.has_meta("placement"):
		out.append(_l("placement " + str(a.get_meta("placement")), str(a.get_meta("placement")), "placements"))
	if a.bar:
		out.append(_l("bar"))
		for s in a.bar:
			out.append(_l("  skill %s" % s, str(s), "skills"))
	if rec.get("skill_ids") and not a.bar:  # a bar shows what is armed; an unarmed ally has only its row
		out.append(_l("row skills (not armed)"))
		for s in rec.skill_ids:
			out.append(_l("  skill %s" % s, str(s), "skills"))
	for slot in a.armor_ids:
		out.append(_l("armor %s %s" % [slot, a.armor_ids[slot]], str(a.armor_ids[slot]), "items"))
	if a == me:
		out.append(_l("dp %s  morale %s" % [Game.me.vit.dp, Game.me.vit.morale]))
	var e = a.effects
	if e:
		var src := {}
		for s in e.sources:
			if str(s).is_valid_int():  # "natural" and the like are not skills
				src[str(s)] = "regen source"
		for k in e.boosts:
			for s in e.boosts[k]:
				src[str(s)] = "boost " + str(k)
		for s in e.skill_armor:
			src[str(s)] = "armor"
		for s in e.triggers:
			src[str(s)] = "trigger"
		for n in e.nexts:
			src[str(n.id)] = "next"
		for s in src:
			out.append(_l("effect %s (%s)" % [s, src[s]], s, "skills"))
		for c in e.conditions:
			out.append(_l("condition %s %.1f s" % [c, e.conditions[c]]))
	for k in SETUP:
		out.append(_l("knob %s = %s held by this actor" % [k[0], a.get(k[1])], k[0], "knob"))
	out.append(_l("knob creature_speed = %s  (this actor now runs at %.0f)" % [Content.knob("creature_speed"), a.run_speed / Game.SCALE], "creature_speed", "knob"))
	return out


