extends Node
## PartyAI controller (docs/PARTY.md P-1): drives an allied character's skills (pet, mission ally, later henchmen
## and heroes). M1: the skill choice is HeroAI's (heroai.gd, ported from Py4GW_Reforged, THIRD-PARTY.md): every tick _ai_tick hands it the bar. What stays here is what HeroAI
## leaves to the game client: a forced skill (UI-L3), the stand-down while a player drives the member (PC-4), the maintained enchantments dropped out of combat (PA-3, KEEP_UP PA-5),
## target choice for the fight (pick_target), flags, modes and the party's roster. Movement stays with actor.gd's master logic.
const Hooks := preload("res://hooks.gd")
const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const Players := preload("res://players.gd")
const SkillUser := preload("res://skill_user.gd")
const Generic := preload("res://generic_skill.gd")
const Skills := preload("res://skills.gd")
const Grid := preload("res://grid.gd")

const MAKE_HASTE := 1591  # PA-10: "They will only use \"Make Haste!\" on player characters and never on NPC allies"
const KEEP_ATTRS := [22, 24]  # PA-8: Beast Mastery, Wilderness Survival (the skill table's attribute ids)
const KEEP_UP := [243, 256, 268, 284]  # PA-5: wiki "Hero behavior": the 4 maintained enchantments NPCs keep up out of combat

static var party_flag = null  # Vector3: the party-wide flag (heroes and henchmen hold there), or null

var who  # the actor driven
var skills  # skill_user.gd
var kind := "ally"  # "hero", "henchman", "ally" (mission ally, stand-in) or "pet": what the party window offers
var mode := "guard"  # heroes only; everyone else stays in Guard
var flag = null  # Vector3: this hero's own flag, or null
var disabled := {}  # skill id -> true: "don't use" (hero skill micro); the AI skips it, a hotkey can still fire it
var forced := {}  # UI-L3: {id, target} a forced skill waiting to be used (wiki "Hero": Forced skill use)
var locked = null  # UI-L3: the foe this hero is locked onto until it dies (wiki "Hero": Target lock), or null
var _t := 0.0
static var live := 0  # SIM-1: AIs in the tree
var _spread := false  # SIM-1: this AI's clock is already offset by its phase


func _enter_tree() -> void:
	live += 1
	if live > _stagger_above():
		_t = _slot_s() * _phase()  # a crowd's first decisions spread over the interval, not all on one frame
		_spread = true


func _exit_tree() -> void:
	live -= 1


static func _stagger_above() -> int:
	return int(Content.knob("ai_stagger_above"))  # up to this many AIs all decide on the same clock (as ever)


static func _slot_s() -> float:
	return float(Content.value("party_ai", {}).get("tick_s", 0.25))


func _phase() -> float:
	return fmod(float(get_instance_id()) * 0.6180339887, 1.0)  # steady per AI, no gameplay roll


func _rearm() -> float:
	## Seconds to the next decision: the interval. The first time this AI is in a crowd (over ai_stagger_above) it waits its
	## phase of an interval once more, so a crowd's clocks spread over the interval while every AI keeps the same rate.
	if _spread or live <= _stagger_above():
		return _slot_s()
	_spread = true
	return _slot_s() * (1.0 + _phase())


func _init(a, bar: Array) -> void:
	who = a
	name = "PartyAI"
	skills = SkillUser.new(a, bar)


func _ready() -> void:
	who.add_child(skills)
	who.add_to_group("party")  # allies the AI looks after (players are in "players")
	print("opengw party: %s gets PartyAI with %s" % [who.display_name, skills.bar.map(func(i): return SkillUser.skill(i).get("name", str(i)))])


func modes() -> Array:
	return Hooks.ask("ai_modes", [kind], [])  # PARTY.md behaviour modes: the heroes module names them (heroes only)


func set_mode(m: String) -> void:
	if not m in modes():
		print("opengw party: %s keeps Guard (modes are for heroes)" % who.display_name)
		return
	mode = m
	print("opengw party: %s mode %s" % [who.display_name, mode])


var _walk_to = null  # the flag _flag_reached is timing a walk to, the nearest it has come (reference units) and when it last came nearer
var _walk_best := INF
var _walk_since := 0.0


func set_flag(p) -> void:
	## A hero's own flag (Vector3), or null to clear it. Only heroes take a personal flag, and a member you drive (PC-5: a henchman walks to your click).
	if kind != "hero" and not who.controller:
		print("opengw party: only heroes take a personal flag")
		return
	flag = p
	print("opengw party: %s flag %s" % [who.display_name, "at (%.0f, %.0f)" % [Game.to_ref(p).x, Game.to_ref(p).y] if p != null else "cleared"])


func toggle_skill(id: int) -> void:
	if disabled.has(id):
		disabled.erase(id)
	else:
		disabled[id] = true
	print("opengw party: %s %s %s" % [who.display_name, "won't use" if disabled.has(id) else "may use", SkillUser.skill(id).get("name", str(id))])


func force(slot: int, target, queue_only := false) -> void:
	## UI-L3 (wiki "Hero": Forced skill use; the party window's skill click and the skill micro hotkeys): the skill is
	## used as soon as it can be, on your target where it fits (past a target lock), else on one the AI picks. The hero
	## cancels what it is activating and uses no other skill until then; it still attacks. A suppressed skill can be
	## forced. Already activating that skill: done. When queue_only is true (driven hero pressing keys 1-8), a skill
	## pressed mid-cast queues behind the current cast instead of cancelling it.
	if slot >= skills.bar.size():
		return
	var id: int = skills.bar[slot]
	var nm: String = SkillUser.skill(id).get("name", str(id))
	if skills.casting() and int(skills._cast.id) == id:
		forced = {}
		print("opengw party: %s is already using %s" % [who.display_name, nm])
		return
	if skills.casting() and not queue_only:
		skills.cancel("forced %s" % nm)
	forced = {id = id, target = target}
	print("opengw party: %s will use %s next" % [who.display_name, nm])
	if not skills.casting():
		_use_forced()


func _use_forced() -> bool:
	## UI-L3: try the forced skill once; true when it was used (the order is done).
	var id := int(forced.id)
	var tl: Array = ai_tags(id)
	var t = forced.target if forced.target != null and is_instance_valid(forced.target) else null
	var on = null
	if "self" in tl:
		on = who
	elif "res" in tl:
		var dead: Array = members().filter(func(m): return not m.alive())
		on = t if t != null and t in dead else (dead.front() if dead else null)
	elif "heal" in tl or "cure" in tl or "prot" in tl or "battery" in tl or "buff" in tl:
		var mine: Array = members().filter(func(m): return m.alive())
		mine.sort_custom(func(a, b): return float(a.health) / a.max_health < float(b.health) / b.max_health)
		on = t if t != null and t.alive() and t in mine else (mine.front() if mine else who)
	else:
		on = t if t != null and t.alive() and t.get("hostile") else pick_target(leader_target(get_tree().get_first_node_in_group("player")))
	if on != null and not skills.ready_to(id):
		return false  # recharging or short of energy: the order waits (wiki "Hero": until it is successfully used)
	if on == null or not skills.use(id, on):  # RV-5: no target, or ready but refused (out of range, no corpse): the
		print("opengw party: %s drops the order for %s (%s)" % [who.display_name, SkillUser.skill(id).get("name", str(id)),
			"no target" if on == null else "can't use it now"])  # order ends instead of stalling every other skill
		forced = {}
		return false
	forced = {}
	return true


func lock_target(t) -> void:
	## UI-L3 (wiki "Hero": Target lock, the crosshair): lock onto this foe until it is killed; null (or the same foe
	## again) lets go. GUESS: how a lock is cancelled (the page doesn't say).
	preload("res://bundle.gd").drop(who, "target lock")  # BU-5 (wiki "Bundle": the Hero Panel's target lock button drops it)
	locked = t if t != null and is_instance_valid(t) and t.alive() and t.get("hostile") and t != locked else null
	print("opengw party: %s %s" % [who.display_name, "locks onto %s" % t.display_name if locked else "has no target lock"])


static func clear_flags(tree: SceneTree) -> void:
	## Every hero's own flag and the party flag.
	for a in tree.get_nodes_in_group("party"):
		var ai = a.get_node_or_null("PartyAI")
		if ai and ai.flag != null:
			ai.set_flag(null)
	set_party_flag(null)


func avoid_from(base: Vector3) -> Vector3:
	## Avoid Combat (H-2): with a living foe within party_ai.avoid_range of this hero, stand avoid_distance further
	## from it than base (its heel point or flag); else base.
	var cfg: Dictionary = Content.value("party_ai", {})
	var near = null
	for a in get_tree().get_nodes_in_group("actors"):
		if a.hostile and a.alive() and a.visible and who.dist(a) < float(cfg.get("avoid_range", 0)) and (near == null or who.dist(a) < who.dist(near)):
			near = a
	if near == null:
		return base
	var away: Vector3 = base - near.global_position
	away.y = 0.0
	if away.length() < 0.01:
		away = who.global_position - near.global_position
		away.y = 0.0
	return base + away.normalized() * float(cfg.get("avoid_distance", 0)) * Game.SCALE


static func set_party_flag(p) -> void:
	party_flag = p
	print("opengw party: party flag %s" % ("at (%.0f, %.0f)" % [Game.to_ref(p).x, Game.to_ref(p).y] if p != null else "cleared"))


func _flag_reached(hold: Vector3) -> bool:
	## True within flag_arrive of the flag, or when the walk there has made no progress for flag_stuck_s (no route, or blocked): she then fights what is in reach instead of standing passive for good.
	var d := Vector2(who.global_position.x - hold.x, who.global_position.z - hold.z).length() / Game.SCALE
	var now: float = who.game_s()
	if hold != _walk_to or d < _walk_best - Content.knob("flag_progress"):
		_walk_to = hold
		_walk_best = d
		_walk_since = now
	return d <= Content.knob("flag_arrive") or now - _walk_since > Content.knob("flag_stuck_s")


func hold_point():
	## Where this member stays: its own flag, else the party flag (not pets), else null (follow the leader).
	if flag != null:
		return flag
	if party_flag != null and kind != "pet":
		return party_flag
	return null


static func leader_target(leader):
	## TG-2: the foe the party fights for its leader: the called target (Ctrl+Space) while it lives, else what the
	## leader is attacking; null for none.
	var c = Game.called
	if c != null and is_instance_valid(c) and c.alive() and c.hostile:
		return c
	return leader.foe if leader and leader.attacking and leader.foe and leader.foe.alive() and leader.foe.hostile else null


func pick_target(leader_target):
	## The foe to fight this frame, by mode and flag: Avoid fights nothing; flagged members only fight what is in
	## reach; Aggressive (Fight) takes a called target, else your target within spirit range, else _fight_pick (HB-1), Guard the nearest one
	## that has hit you or the party within guard_hit_window_s (PG-1; GW's Guard assists your target and answers a hit, it does not open). Unflagged members break off a fight you have left (PG-1).
	if mode == "avoid":
		return null
	if locked != null and not (is_instance_valid(locked) and locked.alive()):
		locked = null  # UI-L3: the lock ends when its foe is killed
	if locked != null and (hold_point() == null or _flag_reached(hold_point())):
		return locked  # UI-L3: past modes and a flag she is at (GUESS: the page doesn't say how a lock meets them); a flag not yet reached comes first and the lock resumes there (milestone: Space, then W)
	var t = leader_target
	var lead = who._leader()
	var called: bool = t != null and t == Game.called  # CS-2/TG-2: a called target (Ctrl+Space), the first tier at any distance
	if mode == "aggressive" and t != null and not called and who.dist(t) > Content.range_in("spirit", 2512.0):
		t = null  # HB-1: your selected target counts only within spirit range of the member
	if mode == "aggressive" and t == null:
		t = _fight_pick(lead)
	for a in Grid.near(get_tree(), "actors", who.global_position, who.aggro_range()) if t == null and mode != "aggressive" else []:
		if a.hostile and a.alive() and a.visible and who.dist(a) < who.aggro_range() and (t == null or who.dist(a) < who.dist(t)) \
				and who.game_s() - float(a.get_meta("hit_party_at", -1.0e9)) < Content.knob("guard_hit_window_s"):
			t = a
	var hold = hold_point()
	if t != null and hold != null and (who.dist(t) > who.melee or not _flag_reached(hold)):
		return null  # holding a flag: no chasing, and a flag she has not reached comes first (she fought on 47 units from a far one: milestone take 3); she fights what is in reach once there
	if t != null and hold_point() == null and lead != null and lead.dist(t) > who.aggro_range() and not called and not (lead.get("foe") == t and lead.get("attacking")):
		return null  # you are out of earshot of the fight and not shooting it: follow you
	return t


func _fight_pick(lead):
	## HB-1 (docs/RULES.md "Hero targets", wiki "Hero"): with no target of yours, a Fight member takes foes engaged with
	## the party first, else any foe in aggro range; among them one below 50% health (the lowest) first, else the one
	## with the lowest armor (the nearest of equals). It keeps its current foe while that is still as good a choice.
	var near := []
	var engaged := []
	for a in Grid.near(get_tree(), "actors", who.global_position, who.aggro_range()):
		if a.hostile and a.alive() and a.visible and who.dist(a) < who.aggro_range():
			near.append(a)
			if is_instance_valid(a.target) and (a.target == lead or a.target == who or a.target.is_in_group("party")):
				engaged.append(a)
	var pool: Array = engaged if engaged else near
	if pool.is_empty():
		return null
	var low: Array = pool.filter(func(a): return a.health < a.max_health * Content.knob("ai_target_low_health_frac"))
	var best = null
	if low:
		for a in low:
			if best == null or a.health < best.health or (a.health == best.health and who.dist(a) < who.dist(best)):
				best = a
	else:
		for a in pool:
			if best == null or a.armor < best.armor or (a.armor == best.armor and who.dist(a) < who.dist(best)):
				best = a
	var cur = who.target
	if cur != null and is_instance_valid(cur) and cur in pool and cur != best:
		var cur_low: bool = cur.health < cur.max_health * Content.knob("ai_target_low_health_frac")
		if (low and cur_low and cur.health <= best.health) or (not low and cur.armor <= best.armor):
			return cur  # as good: no switching between equals
	return best


static func snapshot(tree: SceneTree) -> Array:
	## The AI party (not pets: they travel as Players.local().state.pet) as records to re-spawn after a zone change. In an outpost
	## the party is the list itself (members don't walk around towns), so it is kept as it is.
	var pl = tree.get_first_node_in_group("players")
	if pl and pl.outpost:
		return Players.local().state.party
	var out := []
	for a in tree.get_nodes_in_group("party"):
		var ai = a.get_node_or_null("PartyAI")
		if ai and ai.kind != "pet" and a.master != null:
			var was: Array = Players.local().state.party.filter(func(m): return m.get("record") == a.get_meta("record", ""))
			var e: Dictionary = was[0].duplicate(true) if was else {}  # keeps profession, sex, weapon: a generated member's
			e.merge({kind = ai.kind, mode = ai.mode, bar = ai.skills.bar, disabled = ai.disabled.keys(),  # body
				record = a.get_meta("record", ""), name = a.display_name, level = a.level, xp = a.get_meta("xp", 0), attrs = a.get_meta("attrs", {}),
				dp = a.vit.dp, morale = a.vit.morale,
				runes = a.get_meta("runes", ["", "", "", "", ""]).duplicate(), insignias = a.get_meta("insignias", ["", "", "", "", ""]).duplicate()}, true)  # DP-2, MO-2, RN-4
			if not e.has("id"):
				e.id = a.id  # a foe-record member's; a generated one keeps its own row id (a henchman's roster row: the bridge finds its body by it after the next zone)
			out.append(e)
	return out


static func respawn(main: Node, player, members: Array) -> Array:
	## The AI party re-joins around you after a zone change: in a line behind you (formation), with its bar and mode.
	var out := []
	for i in members.size():
		var m: Dictionary = members[i]
		if m.has("profession") and m.get("kind") == "henchman" and int(player.level) != int(m.get("level", 0)):  # H-4: area level
			print("opengw party: %s at your level %d (was %d)" % [m.get("name", m.id), player.level, int(m.get("level", 0))])
			m.level = int(player.level)  # the record too (Players.local().state.party in an outpost; the snapshot keeps it)
		var rec: Array = [_body_record(m)] if m.has("profession") else Content.data("foes").filter(func(f): return f.id == m.id)
		if rec.is_empty():
			continue
		var a = preload("res://actor.gd").new()
		a.setup(rec[0], false)
		a.knob_base("run_speed", "run_speed", Game.SCALE * (Content.knob("move_henchman_speed") if m.get("kind") == "henchman" else 1.0))  # spec: as the knob turns; PA-9 (wiki "Henchman"): heroes at your speed, henchmen 104%
		if m.has("profession"):
			a.set_meta("profession", int(m.profession))  # its body (actor.gd _profession_body)
			a.set_meta("secondary", int(m.get("secondary", 0)))  # SEC-3: its label (hud.gd target_label)
			a.set_meta("sex", m.get("sex", "male"))
		if m.get("name"):
			a.display_name = m.name  # a pack record's name, else the foe record's
		if m.get("level", 0) > 0:
			a.level = m.level
		if m.get("xp", 0) > 0:
			a.set_meta("xp", int(m.xp))  # a hero's own XP (hero_xp)
		if m.get("attrs"):
			var attrs := {}
			for k in m.attrs:
				attrs[k] = int(m.attrs[k])  # the save's JSON numbers come back as floats
			a.set_meta("attrs", attrs)  # skills.gd rank
		a.set_meta("record", m.get("record", ""))
		main.add_child(a)
		a.global_position = player.nearest_walkable(player.global_position + player.global_basis.z * (2.0 + 1.5 * i))
		a.master = player
		var ai = a.set_party_ai(m.bar)
		if int(m.get("dp", 0)) > 0:
			a.set_dp(int(m.dp), "carried")  # DP-2: it zones in with the penalty it had
		if int(m.get("morale", 0)) > 0:
			a.set_morale(clampi(int(m.morale), 0, int(Content.knob("morale_cap"))), "carried")  # MO-2: and the boost
		if a.has_meta("profession") and (m.get("runes") is Array or m.get("insignias") is Array):  # RN-4: its armor upgrades (a slot that isn't one that fits: left empty)
			var R := preload("res://runes.gd")
			var I := preload("res://insignias.gd")
			var rl: Array = m.get("runes") if m.get("runes") is Array else []
			var il: Array = m.get("insignias") if m.get("insignias") is Array else []
			a.set_meta("runes", range(5).map(func(k): return String(rl[k]) if k < rl.size() and rl[k] is String and R.fits(String(rl[k]), a) else ""))
			a.set_meta("insignias", range(5).map(func(k): return String(il[k]) if k < il.size() and il[k] is String and I.fits(String(il[k]), a) else ""))
			a.refresh_upgrades()
		ai.kind = m.kind
		ai.mode = m.mode
		if m.kind == "hero":
			a.set_pieces(Hooks.ask("hero_pieces", [m], {}))  # HA-1
			a.dress(m.get("armor_pieces", {}))  # AM-1
			a.set_offhand(load("res://player.gd").item_by_id(Content.txt(m.get("offhand", ""))))  # WP-5
		for id in m.get("disabled", []):
			ai.disabled[int(id)] = true
		out.append(a)
	if out:
		print("opengw party: %d member(s) follow you into this zone" % out.size())
	return out


static func party_size(map: Dictionary) -> int:
	## The map's party size: its act's (heroes constants act_party, the act listing the map), else maps.json party_size, else the
	## user's client exe map table (CACHE/maps.json party_max), else constants.json party_size_default.
	var cap: int = int(Content.knob("hero_cap")) if not Content.value("bridge", {}).is_empty() else 0
	var base := 0
	for act in Content.value("act_party", []):
		if map.get("id") in act.maps:
			base = int(act.party_size)
			break
	if base <= 0 and map.get("party_size") != null:
		base = int(map.party_size)
	if base <= 0:
		var row = Content._ref("maps").get(str(int(map.get("ref_map_id", -1)))) if map.get("ref_map_id") != null else null
		if row is Dictionary and int(row.get("party_max", 0)) > 0:
			base = int(row.get("party_max"))
	if base <= 0:
		base = int(Content.knob("party_size_default"))
	return maxi(base, cap + 1) if cap > 0 else base


static func member_armor(level: int, profession: int) -> int:
	## HN-1 (docs/RULES.md "Hero armor"): a generated hero's or henchman's armor: 3 x level + its profession's bonus, the
	## creature rule (actor.gd creature_armor), which the source gives for heroes by profession and level.
	return preload("res://actor.gd").creature_armor(level, profession)


static func _body_record(m: Dictionary) -> Dictionary:
	## A generated member's numbers: level health (progression), armor and its profession's starter weapon (guesses).
	var lvl := clampi(int(m.get("level", 1)), 1, Content.max_level())
	var weapons: Dictionary = Content.value("starter_weapon", {})
	var wid: String = String(m.weapon) if m.get("weapon") else weapons.get(str(int(m.profession)), weapons.get("default", ""))  # H-3: given
	var w0: Dictionary = load("res://player.gd").item_by_id(wid)  # WP-6: a customized weapon too (its +20%)
	var w: Array = [w0] if w0 else []
	var d := {id = m.record, name = m.name, level = lvl, health = Content.data("progression").levels[lvl].base_health,
		armor = {piercing = member_armor(lvl, int(m.get("profession", 0)))}}  # HN-1
	if w:
		d.damage = [w[0].damage_min, w[0].damage_max]
		d.attack_interval = w[0].attack_interval_s
		d.reach = w[0].range_inches
		d.weapon_type = w[0].get("weapon_type", "")  # AI-3: what a ranged hit flies as (actor.gd _shoot)
		d.damage_type = preload("res://mods.gd").damage_type(w[0])  # FW-1; WP-4 elemental prefix
		d.weapon = w[0]  # SW-2: double strike, cleave, crit_armor (actor.gd)
	return d


static func dismiss(record_id: String, st = null) -> void:
	## st: the party's player's state (the local player's by default)
	st = st if st != null else Players.local().state
	Hooks.ask("dismiss_gear", [record_id])  # heroes module: its gear comes back first
	st.party = st.party.filter(func(m): return m.get("record") != record_id)
	print("opengw party: %s leaves the party" % record_id)


static func recruitable(map: Dictionary) -> Array:
	## Henchmen and heroes a content pack offers in this outpost (henchmen.json / heroes.json; none in opengw-core):
	## the map must allow the kind (maps.json "allows"), and a record may limit itself to some outposts.
	var out := []
	for kind in ["henchmen", "heroes"]:
		if not kind in map.get("allows", []):
			continue
		var recs = Content.data(kind)
		for r in (recs if recs is Array else []):
			if r.get("outposts", []).is_empty() or map.id in r.outposts:
				out.append(r)
	return out


static func recruit(rec: Dictionary, map: Dictionary, st = null, others := 0) -> String:
	## Add a pack record to st's party (in an outpost; the local player's by default). others: the party's seats already
	## taken beside st and its members (coop: the other players and their members). Returns "" or why not.
	st = st if st != null else Players.local().state
	var n: int = 1 + others + st.party.size()
	if n >= party_size(map):
		return "The party is full (%d of %d)" % [n, party_size(map)]
	if st.party.any(func(m): return m.get("record") == rec.get("record", rec.id)):
		return "Already in the party"
	if rec.has("profession"):  # generated (H-1): the record is the party entry
		st.party.append(rec.duplicate(true))
		print("opengw party: %s joins (%d of %d), bar %s" % [rec.name, n + 1, party_size(map), rec.bar])
		return ""
	st.party.append({id = rec.foe, kind = "hero" if rec.get("kind") == "hero" else "henchman", mode = "guard",
		bar = rec.get("bar", []), disabled = [], record = rec.id, name = rec.get("name", rec.id), level = int(rec.get("level", 0))})
	print("opengw party: %s joins (%d of %d)" % [rec.get("name", rec.id), n + 1, party_size(map)])
	return ""


static func count(tree: SceneTree) -> int:
	## Party members that count toward the size: players and AI allies, not pets (as in the original game). In an outpost: you
	## plus the party list.
	var pl = tree.get_first_node_in_group("players")
	if pl and pl.outpost:
		return 1 + Players.local().state.party.size()
	return tree.get_nodes_in_group("players").size() + tree.get_nodes_in_group("party").filter(func(a):
		var ai = a.get_node_or_null("PartyAI")
		return ai != null and ai.kind != "pet").size()


func members() -> Array:
	return get_tree().get_nodes_in_group("players") + get_tree().get_nodes_in_group("party")


const TRAP_TYPE := 21  # AI-7: the skill table's trap type (trap.gd TR-5)


static func ai_tags(id: int) -> Array:
	## What the AI may use a skill for: its tags (skill_tags.json), else from the skill table's kind (generic_skill.gd):
	## a healing spell heals; other spells, hexes and attacks go at a foe; buffs are left to the player.
	var tl: Array = SkillUser.tags(id).get("tags", [])
	if tl:
		return tl
	var sk := SkillUser.skill(id)
	var p = Skills.purpose(id)  # AT-2: the skill table's purpose bits (any language); the description rules only without them
	if p != null and "resurrect" in p:
		return ["res"]  # skills.gd revives with it
	var dr: Dictionary = preload("res://skill_defs.gd").rules(id) if p == null else {}
	var cures: bool = (dr.has("cure") or dr.has("unhex")) and not dr.has("damage") if p == null \
		else ("remove_hex" in p or "remove_condition" in p) and not "damage" in p
	if cures and Generic.kind(sk) in ["spell", "buff"]:
		return ["cure"]  # AI-5: for a party member with a condition or hex
	if (preload("res://skill_defs.gd").rules(id).has("energy_regen") or Generic.fixed_battery(sk)) and int(sk.get("target_type", 0)) in Generic.ALLY_TARGETS:
		return ["battery"]  # PA-4: energy for another ally
	if p != null and "protect_ally" in p and not ("heal" in p or "damage" in p) and Generic.kind(sk) in ["spell", "buff"] \
			and int(Content._ref("skills")[str(id)].get("target", 0)) != 5:
		return ["prot"]  # AT-3: the table's protect-ally mark (+24 bit 12), aimed at self or an ally: for an ally under attack
	var dr8: Dictionary = preload("res://skill_defs.gd").rules(id)
	if Generic.kind(sk) == "ward":
		return ["ward"]  # AI-8: a ward
	if Generic.kind(sk) == "item":
		return ["item"]  # AI-8: an item spell, held in a fight; a martial holder drops it to attack
	var ai_own := preload("res://skill_defs.gd").ai_tag(id)
	if ai_own != "":
		return [ai_own]  # a record (or script) names its own use rule
	for k9 in AI9_TAGS:  # AI-9: held / conditional skills (PR-1, PR-3, SN-1, SN-3, SN-2)
		if dr8.has(k9):
			return [AI9_TAGS[k9]]
	if dr8.get("step", "") == "foe" and Generic.kind(sk) in ["spell", "attack", "foe", "hex"]:
		return ["step"]  # AI-8: a shadow step to a foe out of reach
	var st8: int = preload("res://effects.gd").skill_type(id)
	if st8 == 19 or (st8 == 22 and int(Content._ref("skills").get(str(id), {}).get("attribute", -1)) in KEEP_ATTRS):
		return ["keep"]  # PA-8 (wiki "Hero behavior"): preparations and Beast Mastery / Wilderness Survival spirits, kept up at all times
	if (dr8.has("next") or dr8.has("cost_mod")) and Generic.kind(sk) == "buff":
		return ["feed"]  # AI-8: a next-attack charge / cost change, just before a skill it feeds
	if int(sk.get("type", -1)) == TRAP_TYPE and not Generic.heals(sk):
		return ["trap"]  # AI-7: set when a foe is within earshot but not adjacent
	var dr7: Dictionary = preload("res://skill_defs.gd").rules(id)
	if Generic.kind(sk) == "buff" and (dr7.has("block") or dr7.has("block_flat") or dr7.has("block_next")):
		return ["defend"]  # AI-7: a block stance / enchantment when a foe is attacking it
	match Generic.kind(sk):
		"spell":
			if p != null and ("heal" in p) != ("damage" in p):
				return ["heal"] if "heal" in p else ["attack"]
			if Generic.heals(sk):
				return ["heal"]
			return [] if Generic.inert(sk) else ["attack"]  # EL-1: a spell with nothing to do isn't an attack
		"hex", "attack", "foe":
			return ["attack"]
		"buff", "ritual":
			return ["buff"]  # on itself, in a fight (a ritual's spirit stands by the caster)
		"minion":  # MN-2: only with an unused foe corpse in range (physics step 3c), never as a plain buff
			return ["minion"]
		"ward":  # WR-1: on itself in a fight, as a buff (the ward sits where it stands)
			return ["buff"]
		"well":  # NW-3: on the same corpse gate as minions (step 3c; GUESSES.md), at the corpse it exploits
			return ["well"]
	return []


static func rescuers(tree: SceneTree) -> Array:
	## DH-1: the party members (not pets) standing and capable of resurrection; none, and the shrine timer runs.
	return tree.get_nodes_in_group("party").filter(func(a):
		var ai = a.get_node_or_null("PartyAI")
		return a.alive() and ai != null and ai.kind != "pet" and _can_res(a))


static func _can_res(m) -> bool:
	## PA-9: this party member has a resurrection skill on its bar and can still use it: recharging counts (it comes back), spent for the area does not (B1-7: a once-per-area
	## signet used up leaves nobody capable, DH-1's shrine timer then starts).
	var su = m.get_node("PartyAI").skills if m.has_node("PartyAI") else null
	var bar: Array = su.bar if su != null else (m.get("bar") if m.get("bar") != null else [])
	return bar.any(func(i): return int(i) != 0 and "res" in ai_tags(int(i)) and not (su != null and is_inf(float(su._recharge.get(int(i), 0.0))) and int(su._cast.get("id", 0)) != int(i)))  # the cast under way counts: the recharge goes infinite at its start


const AI9_TAGS := {"next_use": "chant", "knock_instead": "guard", "dps_cap": "guard", "deal_cap": "danger", "recall": "recall",
	"wire": "wire", "augury": "augury", "move_dot": "move_hex", "half_haste": "haste"}  # AI-10: SN-2's


static func martial(who) -> bool:
	## AI-8: a fighter that attacks with its weapon (warrior, ranger, assassin, paragon, dervish: professions 1, 2, 7, 9, 10).
	return int(who.get("profession") if who.get("profession") != null else 0) in [1, 2, 7, 9, 10]


func foe_side() -> bool:
	return false  # foe_ai.gd: true (PA-6's source page is about heroes; foes keep reapplying)


func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec() if Game.prof_on else 0
	if not forced.is_empty() and who.alive() and not skills.casting() and who.get("_scatter").is_empty():
		_use_forced()
	_ai_tick(dt)
	if Game.prof_on:
		Game.lap("ai", t0)


func _ai_tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = _rearm()
	if not who.alive() or skills.casting() or not who.get("_scatter").is_empty():
		return  # down, busy, or scattering (AI-6: no skills until out)
	if forced:  # UI-L3: a forced skill first, and no other skill until it is used (RV-5: unless the order was dropped); PC-3: a driven member's press is one
		if _use_forced() or not forced.is_empty():
			return
	if who.controller:
		return  # you are playing it (PC-4: the bridge's /drive): only your presses
	var drop: Array = who.get_meta("maintained", []).filter(func(h): return not int(h[1]) in KEEP_UP)
	if who.effects._calm >= Content.knob("ai_out_of_combat_s") and not drop.is_empty():  # PA-3: out of combat (effects.gd); PA-5: KEEP_UP stays
		print("opengw party: %s drops its maintained enchantments out of combat" % who.display_name)
		for h in drop:
			Generic.end_maintained(who, int(h[1]))
	preload("res://heroai.gd").step(self, who.effects._calm >= Content.knob("ai_out_of_combat_s"))  # M1: HeroAI chooses (heroai.gd); out of combat only its out-of-combat skills
