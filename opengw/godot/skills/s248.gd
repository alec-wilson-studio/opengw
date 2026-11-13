extends "res://skill_script.gd"
## Skill 248 (EM-1): an enchantment on an ally. While it lasts, pair 1 percent of the damage each attack does to that ally
## (the number that lands) goes back to the attacker, at most pair 2 a hit. Maintained or timed as the table says.

const Events := preload("res://events.gd")
const Fx := preload("res://fx.gd")
const Desc := preload("res://desc_rules.gd")
const Generic := preload("res://generic_skill.gd")
const Skills := preload("res://skills.gd")


func cast(caster, target, rank: int) -> void:
	var ally = Generic.ally_for(caster, target)
	var sk: Dictionary = Skills.skill(id)
	if Generic.maintained(sk):
		Generic._maintain(caster, ally, id, 1)  # the shared upkeep path (a maintained enchantment)
	else:
		Fx.timed(ally, id, Generic.duration(sk, rank), caster, 0)
	Events.subscribe(ally, id, ["attack_hit", "effect_end"], INF, heard.bind(caster, Desc.value(id, 1, rank), Desc.value(id, 2, rank)))


func heard(name: String, bearer, data: Dictionary, _caster, pct: int, cap: int) -> void:
	if name == "effect_end":
		if int(data.get("skill_id", 0)) == id:
			Events.unsubscribe(bearer, id)
		return
	var by = data.get("attacker")
	if data.get("target") != bearer or by == bearer or by == null or not is_instance_valid(by):
		return  # an attack on the bearer only
	var back := mini(roundi(int(data.get("amount", 0)) * pct / 100.0), cap)
	if back > 0:
		Fx.damage(by, back, bearer)
