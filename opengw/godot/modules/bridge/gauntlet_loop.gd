extends RefCounted
## Gauntlet combat-loop gamification (g18): instant gold-on-kill, kill-streak momentum bounties (gold + energy + morale),
## bonus smart/varied weapon drops, and guaranteed Boss Loot Pinatas. Gated by knob gauntlet_dopamine (default 1).

const Content := preload("res://content.gd")
const Drops := preload("res://drops.gd")
const Game := preload("res://game.gd")
const Mods := preload("res://mods.gd")

const STREAK_WINDOW_S := 18.0
const MILESTONES := [3, 5, 8, 12, 16, 20]

var n  # BridgeNode
var streak := 0
var best_streak := 0
var last_kill := -999.0
var total_kills := 0
var _rng := RandomNumberGenerator.new()
var _rng_seed := -1


func _init(node) -> void:
	n = node


func _chests():
	return n.get_parent().get_node_or_null("Chests")


func _ensure_rng() -> void:
	if _rng_seed != Game.rng.seed:
		_rng_seed = Game.rng.seed
		_rng.seed = hash([_rng_seed, "gauntlet_loop"])


func _surge_energy(lk, amount: float) -> void:
	var targets := [lk.e.agent]
	for m in n.party:
		if m.owner == lk and is_instance_valid(m.actor) and not m.down:
			targets.append(m.actor)
	for a in targets:
		if a == null or not is_instance_valid(a):
			continue
		if a.has_method("energy_cap") and a.get("energy") != null:
			a.energy = minf(float(a.energy) + amount, float(a.energy_cap()))
		elif a.has_node("Skills"):
			var su = a.get_node("Skills")
			su.energy = minf(float(su.energy) + amount, float(su.energy_max()))


func _is_milestone(s: int) -> bool:
	return s in MILESTONES or (s > 20 and s % 5 == 0)


func _streak_title(s: int) -> String:
	if s >= 12:
		return "UNSTOPPABLE x%d!" % s
	if s >= 8:
		return "ON FIRE x%d!" % s
	return "Streak x%d!" % s


func on_foe_death(foe, now: float) -> void:
	if int(Content.knob("gauntlet_dopamine")) == 0:
		return
	if foe == null or not is_instance_valid(foe) or foe.has_meta("revived"):
		return
	var lk = n.link_of(foe.get_meta("earner") if foe.has_meta("earner") else null)
	if lk == null:
		var up: Array = n._links().filter(func(x): return x.is_ready)
		if up.is_empty():
			return
		lk = up[0]
	if lk.e == null or lk.e.state == null:
		return
	_ensure_rng()
	total_kills += 1
	if now - last_kill <= STREAK_WINDOW_S:
		streak += 1
	else:
		streak = 1
	last_kill = now
	best_streak = maxi(best_streak, streak)

	var boss: bool = foe.has_meta("boss") or (foe.has_method("_placed_boss") and foe._placed_boss())
	var flvl := maxi(1, int(foe.level) if foe.get("level") != null else 1)
	var loop_mult := 1.0 + 0.35 * float(maxi(0, int(n.loops)))
	var streak_mult := 1.0 + minf(float(streak - 1) * 0.15, 2.0)
	var gmult := maxf(0.1, float(Content.knob("gauntlet_gold_mult")))

	var gold := 0
	if boss:
		gold = roundi((_rng.randi_range(160, 260) + flvl * 25) * loop_mult * gmult)
	else:
		gold = roundi((_rng.randi_range(12, 24) + flvl * 4) * loop_mult * streak_mult * gmult)
	lk.e.state.gold += gold

	if _is_milestone(streak):
		var bounty := roundi(float(streak * 15) * loop_mult * gmult)
		lk.e.state.gold += bounty
		var e_gain := 15.0 if streak >= 8 else 10.0
		_surge_energy(lk, e_gain)
		var extra := "+%d energy" % int(e_gain)
		if streak >= 8 and is_instance_valid(lk.e.agent) and lk.e.agent.has_method("add_morale"):
			lk.e.agent.add_morale(2, "kill streak")
			extra += ", +2% morale"
		var st_title := _streak_title(streak)
		n.notify("streak", {title = st_title, gold = bounty, extra = extra}, "%s +%d Gold bounty (%s)" % [st_title, bounty, extra], now, lk)

	var cn = _chests()
	if cn == null or not is_instance_valid(cn) or not cn.wire.up():
		return
	var pr := int(lk.e.state.look.get("profession", 1))
	var sec := int(lk.e.state.look.get("secondary", 0))
	var plvl := int(lk.e.agent.level) if is_instance_valid(lk.e.agent) else 1
	var plane := int(foe.get("plane")) if foe.get("plane") != null else -1

	if boss:
		_boss_pinata(cn, foe, lk, pr, sec, plvl, plane, gold, now)
	else:
		var chance := clampf(float(Content.knob("gauntlet_loot_chance")), 0.0, 1.0)
		if _rng.randf() < chance:
			_drop_bonus(cn, foe.global_position, lk, pr, sec, plvl, plane, "", now)


func _boss_pinata(cn, foe, lk, pr: int, sec: int, plvl: int, plane: int, gold: int, now: float) -> void:
	## Guaranteed Boss Loot Pinata: 1 Gold weapon, 1 Purple+ weapon/offhand, and 1 utility drop (key/consumable/rune) fanned out around the boss.
	var offsets := [Vector3(0.8, 0.0, 0.0), Vector3(-0.8, 0.0, 0.5), Vector3(0.0, 0.0, -0.8)]
	_drop_bonus(cn, foe.global_position + offsets[0], lk, pr, sec, plvl, plane, "gold", now)
	_drop_bonus(cn, foe.global_position + offsets[1], lk, pr, sec, plvl, plane, "purple", now)
	var uroll := _rng.randf()
	if uroll < 0.40:
		cn.drop_key(foe.global_position + offsets[2], lk.e, plane)
	elif uroll < 0.70:
		var cons: Array = Drops.consumables()
		if not cons.is_empty():
			var c: Dictionary = cons[_rng.randi_range(0, cons.size() - 1)]
			cn.drop_from_foe(String(c.name), foe.global_position + offsets[2], lk.e, plane)
	else:
		var r := Drops.rune(_rng.randf())
		if not r.is_empty():
			cn.drop_from_foe(String(r[0]), foe.global_position + offsets[2], lk.e, plane)
	n.notify("boss_jackpot", {gold = gold}, "BOSS JACKPOT! +%d Gold + Gold & Purple loot!" % gold, now, lk)


func _drop_bonus(cn, at: Vector3, lk, pr: int, sec: int, plvl: int, plane: int, min_rarity: String, now: float) -> void:
	var roll := _rng.randf()
	if min_rarity != "" or roll < 0.65:
		var it: Dictionary = Drops.make_gauntlet(pr, sec, plvl, _rng, min_rarity, false)
		if not it.is_empty() and cn.drop_from_foe(String(it.name), at, lk.e, plane):
			var rar := Mods.rarity_of(it)
			if rar in ["purple", "gold"]:
				var lbl: String = cn.display_label(String(it.id))
				n.notify("rare_drop", {rarity = rar.to_upper(), item = lbl}, "%s DROP: %s" % [rar.to_upper(), lbl], now, lk)
	elif roll < 0.80:
		var cons: Array = Drops.consumables()
		if not cons.is_empty():
			var c: Dictionary = cons[_rng.randi_range(0, cons.size() - 1)]
			cn.drop_from_foe(String(c.name), at, lk.e, plane)
	elif roll < 0.90:
		var r := Drops.rune(_rng.randf())
		if not r.is_empty():
			cn.drop_from_foe(String(r[0]), at, lk.e, plane)
	else:
		var ups: Array = Content.data("items").filter(func(x): return x.get("slot") == "upgrade" and not String(x.get("mod", "")) in Mods.GOLD_ONLY)
		if not ups.is_empty():
			var u: Dictionary = ups[_rng.randi_range(0, ups.size() - 1)]
			cn.drop_from_foe(String(u.name), at, lk.e, plane)
