extends RefCounted
## CL-1 skill monitor (wiki "User interface", Skill monitor): your target's skill use: the skill and its activation,
## "activating" (with progress) until it ends, then "completed" or "interrupted". The last state stays until the next
## skill (the page gives no time). A cast cancelled by its own user (moving, turning around) clears it: the page names
## no state for that (a GAP). Kept as meta "skillmon" on whoever uses the skill. Logic and a plain readout only.

const Content := preload("res://content.gd")


static func started(who: Node, id: int, secs: float) -> void:
	who.set_meta("skillmon", {id = id, state = "activating", t0 = preload("res://actor.gd").game_s(), secs = secs})


static func ended(who: Node, how: String) -> void:
	## how: "completed" or "interrupted"; "" clears (cancelled by the user).
	if not who.has_meta("skillmon"):
		return
	var m: Dictionary = who.get_meta("skillmon")
	if m.has("t1"):
		return  # already ended: a reset with no cast must not restart the fade
	m.state = how if how != "" else "cancelled"  # cancelled: no readout (state() is {}), but the cast bar still fades out
	m.t1 = preload("res://actor.gd").game_s()
	who.set_meta("skillmon", m)


static func state(who) -> Dictionary:
	## {id, state, progress 0..1} or {} (nothing shown).
	if who == null or not is_instance_valid(who) or not who.has_meta("skillmon") or who.get_meta("skillmon").state == "cancelled":
		return {}
	var m: Dictionary = who.get_meta("skillmon")
	var p := 1.0
	if m.state == "activating" and float(m.secs) > 0.0:
		p = clampf((preload("res://actor.gd").game_s() - float(m.t0)) / float(m.secs), 0.0, 1.0)
	return {id = m.id, state = m.state, progress = p}


static func readout(who) -> String:
	var s := state(who)
	if s.is_empty():
		return ""
	return "%s: %s%s" % [preload("res://content.gd").skill_name(int(s.id)), s.state, " %d%%" % roundi(s.progress * 100.0) if s.state == "activating" else ""]


static func bar(who) -> Dictionary:
	## REA N-A / T7: the cast bar of one activation, {progress 0..1, alpha 0..1} or {} (hidden). It fades in from the start and
	## out from the stop or cancel; the fade lengths are the knobs cast_bar_fade_in / cast_bar_fade_out (s; 0 = at once).
	if who == null or not is_instance_valid(who) or not who.has_meta("skillmon"):
		return {}
	var m: Dictionary = who.get_meta("skillmon")
	var now: float = preload("res://actor.gd").game_s()
	var a := clampf((now - float(m.t0)) / maxf(Content.knob("cast_bar_fade_in"), 0.0001), 0.0, 1.0)
	if m.has("t1"):
		a = minf(a, 1.0 - clampf((now - float(m.t1)) / maxf(Content.knob("cast_bar_fade_out"), 0.0001), 0.0, 1.0))
	if a <= 0.0:
		return {}
	var p := 1.0 if m.state != "activating" and m.state != "cancelled" else (clampf((now - float(m.t0)) / float(m.secs), 0.0, 1.0) if float(m.secs) > 0.0 else 1.0)
	if m.state == "cancelled" and float(m.secs) > 0.0:
		p = clampf((float(m.t1) - float(m.t0)) / float(m.secs), 0.0, 1.0)  # frozen where it was cancelled
	return {progress = p, alpha = a}
