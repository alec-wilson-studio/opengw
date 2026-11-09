extends "res://party_ai.gd"
## FO-2 (module foes): a generated foe's skills. PartyAI turned round: its members are its own group, its target is whoever it fights (actor.gd aggro).
## M1: the skill choice is HeroAI's (heroai.gd), at the foes' pace (_gap). Movement stays with actor.gd.


var _gap := 0.0  # seconds until this foe may use another skill


func foe_side() -> bool:
	return true


func _init(a, bar: Array) -> void:
	super(a, bar)
	name = "FoeAI"
	kind = "foe"


func _ready() -> void:
	_gap = Game.roll_range(0.0, float(Content.knob("foe_skill_first_s")))  # B1-5: a pack's first casts are spread, not one tick
	who.add_child(skills)  # not in the "party" group: it is no ally
	print("opengw foes: %s gets FoeAI with %s" % [who.display_name, skills.bar.map(func(i): return SkillUser.skill(i).get("name", str(i)))])


static func arm(a, ids: Array) -> void:
	## FK-1: a placed foe uses its own skills (its core foes.json row skill_ids): the ones in the user's skill table, through these
	## rules; a skill the AI has no use for (ai_tags) stays on the bar unused.
	var bar: Array = ids.map(func(i): return int(i)).filter(func(i): return not SkillUser.skill(i).is_empty())
	if bar.size() < ids.size():
		print("opengw foes: %s: %d of its %d skills aren't in your skill table" % [a.display_name, ids.size() - bar.size(), ids.size()])
	if bar.is_empty():
		return
	a.add_child(preload("res://modules/foes/foe_ai.gd").new(a, bar.slice(0, int(Content.knob("ai_skill_bar_max")))))


func members() -> Array:
	return who.group.filter(func(a): return is_instance_valid(a)) if who.group else [who]


func _ai_tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = _rearm()
	if not who.alive() or skills.casting() or not who.get("_scatter").is_empty():
		return  # AI-6: scattering, it uses no skills until it is out (wiki "Scatter")
	_gap -= _t if _gap > 0.0 else 0.0
	if _gap > 0.0:
		return  # foes pace their skills (knob foe_skill_gap): a group opening all at once flattened new characters
	if preload("res://heroai.gd").step(self, who.target == null or not is_instance_valid(who.target) or not who.target.alive()):  # M1: HeroAI chooses (heroai.gd), at the foes' pace; with no target only its out-of-combat skills
		_gap = _pace()


func _pace() -> float:
	return float(Content.knob("foe_skill_gap"))
