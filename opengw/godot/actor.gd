extends "res://body.gd"
## A placed NPC or foe: stand-in body, health, and original-style foe AI (aggro, chase, melee, leash, death).
## Data comes from res://opengw-core (foes.json / npcs.json); distances are game units, converted via Game.SCALE.

const Nav := preload("res://nav.gd")
const Grid := preload("res://grid.gd")

static func aggro_range() -> float:
	return Content.knob("aggro_range")  # earshot, as formulas.json ranges earshot_aggro (exe skill table)
# Guessed rules live in constants.json (status per value), read via Content.value.
# spec: each follows its knob while it lives (body.gd reknob) until other code sets it (its setter: knob_own).
var leash: float = Content.knob("leash"):
	set(v):
		leash = v
		knob_own("leash", v)
var melee: float = Content.knob("creature_reach"):
	set(v):
		melee = v
		knob_own("melee", v)
var attack_interval: float = Content.knob("creature_attack_interval"):
	set(v):
		attack_interval = v
		knob_own("attack_interval", v)
var damage: Array = Content.value("creature_damage"):
	set(v):
		damage = v
		knob_own("damage", v)
var run_speed: float = Content.knob("creature_speed") * Game.SCALE:  # creatures 300, player 288
	set(v):
		run_speed = v
		knob_own("run_speed", v)
const ACTOR_LAYER := 2

var id := ""
var display_name := ""
var greeting := ""  # npcs.json greeting_summary (paraphrase), shown when there is no quest to talk about
var level := 0
var armor: int:  # DS-3: its own rating plus any armor its skills' descriptions give (effects.gd boosts)
	get: return effects.armor_after(_armor + offhand_armor() + _insignia_armor()) if effects else _armor  # CR-1: cracked armor too; WP-5 a shield; RN-4
	set(v): _armor = v
var hostile := false
var plane := 0  # pathing plane (nav_mesh.gd); set at spawn
var passive := false  # only fights back once attacked
var harmless := false  # never attacks, even in retaliation (aloe seeds and husks)
var rooted := false  # cannot move (plague worms, plants)
var armors := {}  # damage type -> armor rating (foes.json); armor = piercing (bows)
var _swing := 0  # IR-3: the basic attack in its first half (a counter; an interrupt bumps it, so its hit is cancelled)
var _swinging := false  # IR-3: a basic attack's hit is pending
var armor_ids := {}  # AM-1: slot -> armor item id it wears (a hero's given pieces); shown by dress
var charmable := false  # wild animal: neutral until attacked or charmed (skill 411)
var _los_blocked := false  # AI-4: the last shot's line was blocked (closes in / holds fire until a clear one)
static var los := true  # AI-4 on (tests switch it off to compare)
static var los_ray := true  # tests: false = the logic runs but the ray query is skipped (always clear)
static var rays := 0  # AI-4: line-of-sight rays cast (tests count them)
var shots := 0  # AI-3/4: projectiles this actor has fired (tests count them)
var species := ""  # WP-4d: its record's species (foes.json), for slaying upgrades; "" = none given
var weapon := {}  # SW-2: its weapon record (double strike, cleave, crit_armor); {} = the creature default
var damage_type := ""  # FW-1: its weapon's items.json damage_type (piercing, slashing, magic); "" = no weapon data
var mount = null  # the mounts module's node in follower mode (heroes, henchmen), set by its mount_attach hook (MNT-4)
var _hit_at := -1.0e9  # game seconds of the last hit: no sitting again for 5 s (RV-9b)
static var spread := true  # AI-2: melee attackers of one target step round it instead of bunching (tests switch it off)
static func melee_max() -> float:  # game units: a reach above this is ranged, and a ranged attacker doesn't side-step
	return Content.knob("melee_max_reach")
var master = null  # the player, once charmed: follows them and attacks their target (animal companion)
var returning := false  # leashed: walks home, ignores aggro until there
var group: Array = []  # other members of the same placement
var body_radius := 0.0  # PJ-1b: its body's cylinder radius in game units (body_sizes.json x scale), 0 = unknown
var target: Node3D = null  # who we fight
var _home := Vector3.ZERO
var _aggro_at := Vector3.ZERO
var _aggro_by: Array = []  # AG-4: your side's actors that took this foe's (group's) aggro, until it goes home
var _cooldown := 0.0
var _calm := 0.0  # after giving up (no path): ignore the player's proximity this long (still fights back if hit)
var _route = Nav.Route.new()  # path over the decoded pathing
var _route_logged := false  # one routing line per chase / walk home
var calm_time: float = Content.knob("calm_time"):
	set(v):
		calm_time = v
		knob_own("calm_time", v)


func _knob_defaults() -> Dictionary:
	return {leash = ["leash", 1.0], melee = ["creature_reach", 1.0], attack_interval = ["creature_attack_interval", 1.0], damage = ["creature_damage", 1.0],
		run_speed = ["creature_speed", Game.SCALE], calm_time = ["calm_time", 1.0]}


const CREATURE_PIPS := 3  # RE-1: one regeneration pip more than a player's 2


static func creature_health(level: int) -> int:
	## FH-3 (wiki "Level"): a creature's base health is 20 x level + 80 (100 at level 1 ... 920 at 42), but most level-1
	## foes before the war (the core's own maps: any zone but "explore") have 80. Level 0 has no table value (a gap: 80).
	if level == 1 and Game.zone != "explore":
		return int(Content.knob("combat_creature_health_l1_base"))
	return int(level * Content.knob("combat_creature_health_per_level") + Content.knob("combat_creature_health_base"))


static func creature_armor(level: int, profession: int) -> int:
	## RE-1 (docs/RULES.md "Creature armor"): 3 x level + the profession's bonus.
	return roundi(Content.knob("combat_creature_armor_per_level") * level + Content.knob("combat_creature_armor_bonus_p%d" % profession))


static func profession_of(name: String) -> int:
	## A foe record's profession ("Ranger", "Ranger Warrior": the first) as 1-10, by the user's own profession names;
	## 0 if none matches.
	var first := name.get_slice(" ", 0)
	for p in range(1, 11):
		if first != "" and Content.profession_name(p) == first:
			return p
	return 0


static func weapon_of(prof: int) -> Dictionary:
	## FW-1: the items.json weapon a profession holds (constants.json starter_weapon, as a generated party member's).
	var ws: Dictionary = Content.value("starter_weapon", {})
	var wid: String = ws.get(str(prof), ws.get("default", ""))
	for it in Content.data("items"):
		if it.id == wid:
			return it
	return {}


func use_weapon(w: Dictionary, ranged: bool) -> void:
	## FW-1: a foe attacks at its weapon's interval and damage type (and a ranged one flies as it), if the weapon
	## attacks the way the foe does (from range or in melee); else the creature default (2.0 s) stays.
	if w.is_empty() or (float(w.get("range_inches", 0)) > float(Content.knob("creature_reach"))) != ranged:
		return
	attack_interval = float(w.attack_interval_s)
	damage_type = preload("res://mods.gd").damage_type(w)  # WP-4: an elemental prefix
	weapon = w  # SW-2
	if ranged:
		weapon_type = Content.txt(w.get("weapon_type", ""))


func setup(d: Dictionary, is_hostile: bool) -> void:
	id = d.id
	display_name = d.name
	greeting = Content.txt(d.get("greeting_summary", ""))
	level = int(d.level)
	max_health = int(d.health) if d.get("health") != null else creature_health(level)  # RE-1, FH-3: the Level table
	health = max_health
	if d.has("move_speed"):  # milestone's column (u/s): a foe whose log read another base speed
		run_speed = float(d.move_speed) * Game.SCALE
	armor = int(d.armor.piercing) if d.has("armor") else 0
	armors = d.get("armor", {})
	if d.has("damage"):  # per-record weapon (mission allies); else the creature default (constants.json)
		damage = d.damage
	if d.has("attack_interval"):
		attack_interval = float(d.attack_interval)
	if d.has("reach"):  # a generated party member's weapon range (party_ai.gd _body_record)
		melee = float(d.reach)
	weapon = d.get("weapon", {})  # SW-2: a generated party member's weapon record
	weapon_type = Content.txt(d.get("weapon_type", "bow" if Content.txt(d.get("behavior", "")).contains("Shoots arrows") else ""))
	hostile = is_hostile
	species = Content.txt(d.get("species", "")) if d.get("species") is String else ""  # WP-4d
	if is_hostile and d.get("profession") is String and profession_of(d.profession) > 0:
		set_meta("creature_profession", profession_of(d.profession))  # RE-1: its energy (skill_user.gd)
		var two: PackedStringArray = String(d.profession).split(" ", false)
		if two.size() > 1 and profession_of(two[1]) > 0:
			set_meta("creature_profession2", profession_of(two[1]))  # UI-L10: shown on the target frame
	if is_hostile and d.get("natural_resistance"):
		set_meta("natural_resistance", true)  # NR-3 (foes.json row: a wiki boss or a page listing it)
	if is_hostile and d.get("boss"):
		set_meta("placed_boss", true)  # XP-5 (foes.json row: a wiki boss)
	var b := Content.txt(d.get("behavior", ""))
	charmable = b.contains("Charmable animal")
	harmless = b.contains("Never attacks")
	rooted = harmless or b.contains("cannot move")
	passive = b.begins_with("Passive") or b.begins_with("Does not attack") or charmable
	if b.contains("Shoots arrows"):
		melee = Content.knob("shortbow_range")
	damage_type = Content.txt(d.get("damage_type", ""))
	if is_hostile and not d.has("attack_interval"):  # FW-1: a placed foe's weapon, where its record gives a type
		var arrows := b.contains("Shoots arrows")
		var p := profession_of(Content.txt(d.get("profession", ""))) if d.get("profession") is String else 0
		var bows: Array = Content.data("items").filter(func(it): return it.get("weapon_type") == "bow")
		use_weapon(bows[0] if arrows and bows else weapon_of(p) if p > 0 else {}, arrows)
	apply_live(String(d.id))


func apply_live(foe_id: String, creature := 0) -> String:
	## npc_live.json: a foes.json row (its `foes` column) or a creatures.json id (its `creatures` column) a live npc is linked to swings and hits as the protocol notesmeasured; any other keeps the defaults. Returns the linked npc row's id ("" when unlinked).
	var linked := ""
	for r in Content.data("npc_live"):
		if (foe_id != "" and foe_id in r.get("foes", [])) or (creature > 0 and r.get("creatures", []).any(func(c): return int(c) == creature)):
			var pf := _preforged(int(r.get("npc", 0)))  # preforged's measured facts for the same live npc: declared weapon interval, max health
			attack_interval = _modal(pf.get("weapon_interval_declared_s"), float(r.get("attack_interval", attack_interval)))
			damage = r.get("damage", damage)
			var hp := _modal(pf.get("max_health", {}).get("values") if pf.get("max_health") else null, 0.0)
			linked = String(r.get("id", ""))
			if hp > 0.0 and not has_meta("boss") and int(level) == int(r.get("level", -1)):  # a boss keeps its row's own health (demo_foes boss.health_mult); the measured health is that npc's level's
				max_health = roundi(hp * Content.knob("foe_health_mult"))
				health = max_health
				knob_times("max_health", "foe_health_mult", true)  # spec: and again when the knob is turned
	return linked


static var _pf := {}


static func _preforged(npc: int) -> Dictionary:
	## opengw-core/preforged_foes.json (CmonMeow/preforged e78d2b7, in its own format, THIRD-PARTY.md): one row per creature seen hostile; Lakeside's rows first, another map's only where Lakeside has none.
	if _pf.is_empty():
		var d: Dictionary = Content.data("preforged_foes")
		for rows in [d.foes] + d.other_maps.values():
			for r in rows:
				if not _pf.has(int(r.npc)):
					_pf[int(r.npc)] = r
	return _pf.get(npc, {})


static func _modal(counts, fallback: float) -> float:
	## The most often measured key of a {value: count} table ("(2.0, 1.0)" is interval, then multiplier; "120" is a health); the fallback when none.
	if not counts is Dictionary or counts.is_empty():
		return fallback
	var best := ""
	for k in counts:
		if best == "" or int(counts[k]) > int(counts[best]):
			best = k
	return float(best.trim_prefix("(").split(",")[0])


# Played by the local input (control_party module): the camera pivot, the controller, and what the HUD reads
# off whichever character it drives (hud.gd: foe, energy, bar, recharge, casting).
# AI-6 scatter (wiki "Scatter": the behaviour only; distance and time are GUESSES.md rows): a foe standing in an area damage-over-time effect (AO-1 ground
# effects, group "area_dot") walks out of it, not into another one, then fights on. Single-hit area damage doesn't.
var _scatter := {}  # {to: Vector3, left: s} while walking out of an area damage-over-time effect
var controller = null  # local_input.gd while you play this character; else its AI drives it
var attacking := false  # controlled: told to attack its target
var foe:
	get: return target
var energy: float:
	get: return get_node("Skills").energy if has_node("Skills") else 0.0
var max_energy: float:
	get: return get_node("Skills").energy_max() if has_node("Skills") else 0.0
var bar: Array:
	get: return get_node("Skills").bar if has_node("Skills") else []
var _recharge: Dictionary:
	get: return get_node("Skills")._recharge if has_node("Skills") else {}
var _casting: float:
	get: return float(get_node("Skills")._cast.get("left", 0.0)) if has_node("Skills") else 0.0
var _cast_id: int:
	get: return int(get_node("Skills")._cast.get("id", 0)) if has_node("Skills") else 0


func _set_plane() -> void:
	plane = Game.nav.plane_at(global_position)


func _ready() -> void:
	add_child(effects)
	add_to_group("actors")
	if Game.nav:
		_set_plane.call_deferred()  # spawn sites set the position after add_child
	collision_layer = ACTOR_LAYER  # foes walk through each other (and the player); clicks still hit them
	collision_mask = 1
	var cap := CapsuleShape3D.new()
	cap.radius = 74.0 * Game.SCALE * 0.2
	cap.height = 74.0 * Game.SCALE
	var cs := CollisionShape3D.new()
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	add_child(cs)
	if has_meta("profession") and _profession_body(int(get_meta("profession"))):
		_home = global_position
		return
	var m = Content.data("models").get(get_meta("model", id))  # its real game model if known (models.json; gen_foes.gd picks one), else the stand-in body
	var key := preload("res://convert.gd").model_key(m) if m is Dictionary else ""
	var unit := Content.knob("unit_scale")  # a package's size for every creature (rts: small units)
	if not Content.data("body_sizes").has(key):
		key = STAND_IN
	body_radius = body_size(key)[0] * (float(m.scale) if m is Dictionary and m.has("scale") else 1.0) * unit  # PJ-1b
	_home = global_position


func _profession_body(pr: int) -> bool:
	## A generated party member (party_ai.gd generated): the profession's body size (body_sizes.json).
	var sex := Game.base_sex(String(get_meta("sex", "male")))  # CB-1: the third body is the player's alone
	if not Content.data("body_sizes").has(profession_body_key(pr, sex)):
		return false
	body_radius = body_size(profession_body_key(pr, sex))[0] * Content.knob("unit_scale")  # PJ-1b
	return true


func dress(ids: Dictionary) -> void:
	## AM-1: the armor items it wears (slot -> items.json id; a slot left out is the body's own piece).
	armor_ids = ids


func set_active(on: bool) -> void:
	## Placed but absent until a quest needs it (the foe48828 spawns on Ranger Test).
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	collision_layer = ACTOR_LAYER if on else 0


func nearest_player():
	## The closest living member of the "players" group (C-0: foes fight whoever is near, not one fixed player).
	var best = null
	for p in get_tree().get_nodes_in_group("players"):
		if p.alive() and (best == null or dist(p) < dist(best)):
			best = p
	return best


func take_damage(amount: int, from: Node3D, dtype := "") -> void:
	var t0 := Time.get_ticks_usec() if Game.prof_on else 0
	super(amount, from, dtype)
	if Game.prof_on:
		Game.lap("combat", t0)


func _immune(amount: int) -> bool:
	return not alive() or (amount > 0 and game_s() < float(get_meta("untouchable_until", -1.0)))  # RV-9b: game seconds (just back at a shrine with the party, main.gd)


func _hit_pre(amount: int, from: Node3D, loss: bool) -> int:
	_engaged_by(from)
	if master and master.get("pet") == self and not loss:
		amount = roundi(amount * Content.knob("pet_damage_taken"))  # pets take 33% less in PvE
	return amount


func _hit_stand(amount: int) -> void:
	if amount > 0:
		_hit_at = game_s()
	if sitting and amount > 0:
		_sit(false, "hit")


func _gain_adrenaline_pct(pct: int) -> void:
	if has_node("Skills"):
		get_node("Skills").gain_adrenaline(pct)


func _hit_report(amount: int) -> void:
	print("opengw foes: %s takes %d (%d/%d)" % [display_name, amount, health, max_health])


func _die(from: Node3D) -> void:
	var pai = get_node_or_null("PartyAI")
	if pai and pai.kind in ["hero", "henchman"] and master != null:  # DP-2: the party takes the death penalty too
		if master.get("dp_free"):
			print("opengw death: no death penalty in this region (%s)" % display_name)
		elif not effects.boosts.get("no_dp", {}).is_empty() or has_meta("no_dp_once"):  # MK-2 Vengeance
			remove_meta("no_dp_once") if has_meta("no_dp_once") else null
			print("opengw death: no death penalty for %s (Vengeance)" % display_name)
		elif game_s() - float(get_meta("res_at", -1e9)) < Content.knob("combat_res_grace_s"):
			print("opengw death: no death penalty for %s (died again within %.0f s of a resurrection)" % [display_name, Content.knob("combat_res_grace_s")])
		else:
			var hit := int(Content.knob("death_penalty_per_death"))
			var used := mini(hit, vit.morale)  # MO-2: the boost goes first, as yours (MO-1)
			if used > 0:
				set_morale(vit.morale - used, "died")
			set_dp(vit.dp + hit - used, "died")
	effects.on_action(["dies"])  # AS-2: "if target foe dies" (Assassin's Promise), before its effects go
	effects.clear_on_death()  # formulas.json death: most effects removed
	preload("res://generic_skill.gd").end_maintained(self)  # MT-1: and what it maintained on others
	print("opengw foes: %s dies" % display_name)
	from = _side_player(from)  # XP-2: a pet's, ally's or minion's kill counts as its top master's (minion -> hero -> you)
	if from == null and has_meta("xp_to") and is_instance_valid(get_meta("xp_to")):  # XP-5 (wiki "Experience" notes): a foe you or
		from = get_meta("xp_to")  # your side engaged (it or its group) pays you whoever kills it
	if from and from.get("_dead") == true:  # XP-6 (wiki "Death" notes): "Dead characters do not gain their share of party experience"
		print("opengw xp: none for %s: %s is down" % [display_name, from.display_name])
	elif from and not has_meta("minion") and not has_meta("revived"):  # MN-3: a minion gives none; XP-5: a resurrected foe none
		var xp: int = roundi(from.xp_for_kill(level, from.level) * Content.knob("run_xp_mult")) * (int(Content.knob("combat_boss_xp_mult")) if has_meta("boss") or _placed_boss() else 1)  # boss x2 (FO-6; XP-5 placed)
		if from.has_method("kill_share"):  # XP-4: split with your nearby heroes and henchmen (your pet gets your share)
			xp = from.kill_share(xp)
		from.gain_xp(xp, "%s (L%d)" % [display_name, level])
		if from.has_method("pet_gain_xp"):
			from.pet_gain_xp(xp)
	if hostile and (has_meta("boss") or _placed_boss()):
		boss_morale(get_tree())  # MO-1 (wiki "Morale Boost": 2%, and skills recharged, whenever any boss dies)
	corpse_age = 0.0  # CD-1: counted from this death (a quest foe retaken after a fade, a revive: foil RV-T)
	preload("res://skills.gd").soul_reaping(self)  # PA-1
	preload("res://events.gd").emit("death", self, {by = null})  # FX-2
	if from:
		set_meta("earner", from)  # who the drop is for (the top master of the kill, as the xp above); the loot_roll hook reads it
	else:
		remove_meta("earner")  # milestone: a foe retaken after a fade that dies again by no one keeps no first earner
	died.emit()
	collision_layer = 0  # corpses don't block or get clicked


func _survived(from: Node3D) -> void:
	if hostile and from and is_instance_valid(from) and not from.get("hostile"):
		_took_aggro(from)  # AG-4: hitting a foe takes its aggro, even while it fights someone else
	if hostile and from and has_meta("caster"):  # AG-2 (wiki "Aggro"): damaging a minion or spirit aggroes the foe
		var c = get_meta("caster")  # that controls it
		if is_instance_valid(c) and c != self and c.get("hostile") and c.alive() and c.target == null:
			c.take_aggro(from)
	if hostile and target == null and from:  # no attacker (a shot whose shooter is gone): nobody to turn on
		take_aggro(from)


func _heels() -> bool:
	## A pet (or an ally with no PartyAI) heels loosely; party members keep their formation slot (_slot).
	var ai = get_node_or_null("PartyAI")
	return ai == null or ai.kind == "pet" or ai.hold_point() != null


func _slot(lead, ai) -> Vector3:
	## PARTY.md rule 5: a formation slot behind the leader (two columns, 2 m apart, rows 2 m back), by party order.
	## FM-1: "behind" is against the leader's last travel direction (kept while it stands; turning on the spot doesn't
	## swing the party round), and a slot in earshot of an idle foe moves to the leader's far side from it.
	var k: int = get_tree().get_nodes_in_group("party").filter(func(a): return a.get_node_or_null("PartyAI") and a.get_node("PartyAI").kind != "pet").find(self)
	var v := Vector3(lead.velocity.x, 0, lead.velocity.z)
	if v.length() > 0.5:
		lead.set_meta("travel_back", -v.normalized())
	var back: Vector3 = lead.get_meta("travel_back", lead.global_basis.z)  # the leader faces -z
	var side := back.cross(Vector3.UP)
	var off: Vector3 = back * (2.0 + 2.0 * (k / 2)) + side * (1.0 if k % 2 else -1.0)
	var at: Vector3 = lead.global_position + off
	for a in get_tree().get_nodes_in_group("actors"):
		if a.hostile and a.alive() and a.visible and a.target == null and Vector2(at.x - a.global_position.x, at.z - a.global_position.z).length() / Game.SCALE < aggro_range():
			var away := Vector3(lead.global_position.x - a.global_position.x, 0, lead.global_position.z - a.global_position.z).normalized()
			# the formation turned to face away from it (columns kept). ponytail: the first idle foe in earshot only;
			# foes on every side are not solved
			return lead.global_position + off.rotated(Vector3.UP, back.signed_angle_to(away, Vector3.UP))
	return at


func set_party_ai(bar: Array):
	## An ally whose skills PartyAI uses (party_ai.gd); returns the controller.
	var ai = preload("res://party_ai.gd").new(self, bar)
	add_child(ai)
	return ai


func casting_spell() -> bool:
	## IR-1: using a spell right now (dazed interrupts it when applied).
	if not has_node("Skills"):
		return false
	var su = get_node("Skills")
	return su.casting() and preload("res://generic_skill.gd").is_spell(su.skill(su._cast.id))


func interrupt(why: String, real := true) -> void:
	if real and ((has_node("Skills") and get_node("Skills").casting()) or _swinging) and preload("res://generic_skill.gd").shield_interrupt(self, why):
		return  # EM-2f Mantra of Concentration
	## Knockdown (effects.gd) stops a skill being cast (real = false: not an interrupt, RV-4). IR-3: a basic attack
	## before its hit stops too (wiki "Interrupt": all attacks); its attack timer runs on as set (unstated: a GAP).
	if real and preload("res://bundle.gd").steady(self):
		print("opengw skills: %s can't be interrupted (%s): Tranquil Was Tanasen" % [display_name, why])
		return
	if real and ((has_node("Skills") and get_node("Skills").casting()) or _swinging) and effects != null:
		effects.on_action(["interrupted"] + (["skill_interrupted"] if has_node("Skills") and get_node("Skills").casting() else []))  # HX-2c Frustration
	if has_node("Skills"):
		get_node("Skills").interrupt(why, real)
	if _swinging:
		_swing += 1
		_swinging = false
		print("opengw combat: %s's attack %s (%s) before it hit" % [display_name, "interrupted" if real else "stopped", why])


func make_pet(p: Node3D, fresh := false) -> void:
	## Charmed (Animal companion page): an ally at its own level, health level*20+80, armor level*3+20.
	master = p
	hostile = false
	target = null
	returning = false
	group = []
	max_health = roundi(level * Content.knob("combat_pet_health_per_level") + Content.knob("combat_pet_health_base"))
	health = max_health if fresh else mini(health, max_health)  # charming keeps the foe's health; a zone-in (PX-2) is full
	armor = roundi(level * Content.knob("combat_pet_armor_per_level") + Content.knob("combat_pet_armor_base"))
	run_speed *= Content.knob("pet_speed")
	collision_layer = 0  # never blocks the player or catches clicks meant for foes
	var kept: Dictionary = Game.me.pet if Game.me.pet is Dictionary and Content.txt(Game.me.pet.get("id", "")) == Content.txt(id) else {}
	Game.me.pet = kept.merged({id = id, level = level}, true)  # the same pet zoning in keeps its XP and mode (PX-1, PT-1)
	print("opengw pet: %s (L%d) is now your animal companion (%d/%d hp, armor %d)" % [display_name, level, health, max_health, armor])


func respawn_home() -> void:
	## A dead quest foe comes back at its spawn point (A Test of Marksmanship retake: the worms rise again).
	global_position = _home
	if Game.nav:
		_set_plane()
	health = max_health
	target = null
	returning = false
	collision_layer = ACTOR_LAYER
	corpse_age = 0.0  # CD-1: a corpse that faded or was exploited comes back whole (foil RV-T)
	visible = true
	if has_meta("exploited"):
		remove_meta("exploited")
	preload("res://events.gd").emit("spawn", self, {kind = "respawn"})
	print("opengw foes: %s respawns" % display_name)


func _on_vit(old_dp: int, old_morale: int, why: String) -> void:
	## DP-2, MO-2: the store (body.gd) changed: max health follows (the base before the change, rescaled) and the party entry (saved) too.
	var full := unscaled_health(max_health - effects.health_bonus() - int(get_meta("upg_health", 0)), {dp = old_dp, morale = old_morale})  # RN-4 less the upgrades
	var dp_moved: bool = vit.dp != old_dp
	_party_entry_set("dp" if dp_moved else "morale", vit.dp if dp_moved else vit.morale)
	_rescale(full)
	print("opengw death: %s %s %d%% (%s): max health %d" % [display_name, "death penalty" if dp_moved else "morale boost", vit.dp if dp_moved else vit.morale, why, max_health])


func _party_entry_set(key: String, v: int) -> void:
	## The save's copy too (autosave and quit write Game.me.party; the snapshot runs at zone changes).
	for e in Game.me.party:
		if e.get("record") == get_meta("record", ""):
			e[key] = v


func _rescale(full: float) -> void:
	## DP-2 / MO-2: max health = base less the death penalty plus the morale boost (as player.gd base_health_now).
	var upg: int = preload("res://runes.gd").health(self) + preload("res://insignias.gd").health(self) if has_meta("runes") or has_meta("insignias") else 0
	set_meta("upg_health", upg)  # RN-4: the runes' and insignias' health, flat on top (as yours, player.gd base_health_now)
	effects.level_health(maxi(1, scaled_health(full, vit) + upg), false)
	if has_node("Skills"):
		var su = get_node("Skills")
		su.energy = minf(su.energy, su.energy_max())


func _insignia_armor() -> int:
	## RN-4: a hero's insignias against any hit, the five pieces averaged.
	if not has_meta("insignias"):
		return 0
	var I := preload("res://insignias.gd")
	return roundi(range(I.SLOTS).reduce(func(t, i): return t + I.piece_armor(self, i), 0) / float(I.SLOTS))


func refresh_upgrades() -> void:
	## RN-4: a hero's runes or insignias changed: mirror them into its party entry (saved) and rescale health and energy.
	for e in Game.me.party:
		if e.get("record") == get_meta("record", ""):
			e.runes = get_meta("runes", ["", "", "", "", ""]).duplicate()
			e.insignias = get_meta("insignias", ["", "", "", "", ""]).duplicate()
	var full := unscaled_health(max_health - effects.health_bonus() - int(get_meta("upg_health", 0)), vit)
	_rescale(full)
	print("opengw items: %s's armor upgrades: runes %s, insignias %s (max health %d)" % [display_name, get_meta("runes", []), get_meta("insignias", []), max_health])


static func game_s() -> float:
	## DP-2: game seconds (physics frames), the clock the grace after a resurrection counts.
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)


static func boss_morale(tree: SceneTree) -> void:
	## MO-1: a boss died: your party gets a 2% morale boost (constants morale_per_boss) and every skill recharges. You:
	## player.add_morale (it counters the death penalty first); heroes and henchmen: the same (MO-2 add_morale), and their
	## skills recharge.
	var pct := int(Content.knob("morale_per_boss"))
	var me = tree.get_first_node_in_group("player")
	if me != null and me.alive():
		me.add_morale(pct, "a boss died")  # MO-4: clears the morale-spent skills (add_morale)
		for id in me._recharge.keys():
			me._recharge[id] = 0.0
	for m in tree.get_nodes_in_group("party"):
		if m == me or not is_instance_valid(m) or not m.alive():
			continue
		var pai = m.get_node_or_null("PartyAI")
		if pai and pai.kind in ["hero", "henchman"]:  # MO-2 (not pets, minions or spirits: wiki)
			m.add_morale(pct, "a boss died")
		if m.has_node("Skills"):
			var su = m.get_node("Skills")
			for id in su._recharge.keys():
				su._recharge[id] = 0.0
	print("opengw death: a boss died: party +%d%% morale, skills recharged" % pct)


func revive(hp: int) -> void:
	set_meta("res_at", game_s())  # DP-2: the grace starts
	if hostile:
		set_meta("revived", true)  # XP-5: a resurrected foe gives no XP (wiki "Experience")
	health = maxi(hp, 1)
	collision_layer = ACTOR_LAYER  # clickable again
	preload("res://events.gd").emit("hp", self, {hp = health, max = max_health, delta = health, by = null})
	print("opengw pet: %s is back (%d/%d hp)" % [display_name, health, max_health])


static func _side_player(a):
	## XP-2: the actor at the top of a's master chain (minion -> hero -> you; 4 hops, no loop) when it earns XP, else null.
	for _hop in 4:
		if not (a and is_instance_valid(a) and a.get("master") and a.master != a):
			break
		a = a.master
	return a if a and is_instance_valid(a) and a.has_method("gain_xp") else null


func _engaged_by(who) -> void:
	## XP-5 (wiki "Experience" notes): a foe that aggroes on, or is hit by, you or your party or summons, pays you its kill
	## XP whoever kills it; so does every member of its group. GUESS: skills on an ally already in the fight not counted.
	if not hostile:
		return
	var p = _side_player(who)
	if p == null:
		return
	for m in group + [self]:
		if is_instance_valid(m):
			m.set_meta("xp_to", p)


func _placed_boss() -> bool:
	## XP-5: a placed foe whose core foes.json row is a wiki boss (setup sets the placed_boss meta).
	return has_meta("placed_boss")


func _chain_aggro(who: Node3D) -> void:
	## FO-12 (foes module; formulas.json aggro_and_leash: nearby groups of the same type chain-aggro): other generated
	## groups wearing the same body, with a member in earshot of this one, join the fight.
	var pulled := 0
	for a in get_tree().get_nodes_in_group("actors"):
		if a.get("group") == null or a.group == group or not a.has_meta("chain_aggro") or a.get_meta("model", "") != get_meta("model", "") \
				or not a.alive() or a.target != null or a.returning or dist(a) >= aggro_range():
			continue
		for m in a.group:
			if m.alive() and m.target == null and not m.returning:
				m.aggro(who)
				pulled += 1
	if pulled:
		print("opengw foes: %s pulls %d more of its kind" % [display_name, pulled])


func take_aggro(who: Node3D) -> void:
	## A foe turns on who, with its group (passive foes, the skale, defend alone) and FO-12's chain aggro.
	aggro(who)
	for m in group if not passive else []:
		if m != self and m.alive() and m.target == null and not m.returning:
			m.aggro(who)
	if has_meta("chain_aggro") and not passive:
		_chain_aggro(who)


func _took_aggro(who) -> void:
	## AG-4: who (your side) took the aggro of this foe's group.
	if not hostile or who == null or not is_instance_valid(who) or who.get("hostile"):
		return
	for m in group + [self]:
		if is_instance_valid(m) and not who in m._aggro_by:
			m._aggro_by.append(who)


func _nearest_enemy(reach: float):
	## The nearest living one of the player's side within reach: the player, heroes, henchmen, pets, allies (FO-4), spirits (RT-1), minions (MN-1), or null.
	var pl = nearest_player()
	var near = pl if pl and pl.alive() and dist(pl) < reach else null
	var tr := get_tree()
	for a in Grid.near(tr, "party", global_position, reach) + Grid.near(tr, "spirits", global_position, reach) + Grid.near(tr, "minions", global_position, reach):
		if a != self and a.alive() and not a.hostile and dist(a) < reach and (near == null or dist(a) < dist(near)):
			near = a
	return near


func _next_aggro():
	## AG-4: the nearest one that took this foe's aggro and is still alive and within its leash (from where the fight
	## began), or null: the whole team has broken it. GUESS: the nearest (the page says the targeting factors are unknown).
	var best = null
	for a in _aggro_by:
		if is_instance_valid(a) and a.alive() and a != target and (leash <= 0.0 or Vector2(a.global_position.x - _aggro_at.x, a.global_position.z - _aggro_at.z).length() / Game.SCALE <= leash) \
				and (best == null or dist(a) < dist(best)):
			best = a
	return best


static func skill_aggro(user, t, secs: float) -> void:
	## AG-2 (wiki "Aggro", gaining aggro): a skill with a cast time used on a foe aggroes it (and its group); an
	## instant one doesn't. Your side's skills only (a foe's on a foe is its own business).
	if secs <= 0.0 or user == null or user.get("hostile") or t == null or not is_instance_valid(t) or not t.get("hostile") \
			or not t.alive() or t.target != null:
		return
	print("opengw foes: %s notices %s's skill" % [t.display_name, user.display_name])
	t.take_aggro(user)


static func ally_skill_aggro(user, ally) -> void:
	## AG-5 (wiki "Aggro", gaining aggro: "Using a skill on an ally that already holds aggro"): every foe group whose
	## aggro that ally took (AG-4) adds the user to it. Your side only; the ally itself or a foe target: nothing.
	if user == null or ally == null or user == ally or not is_instance_valid(user) or not is_instance_valid(ally) \
			or user.get("hostile") or ally.get("hostile"):
		return
	for f in user.get_tree().get_nodes_in_group("actors"):
		if is_instance_valid(f) and f.hostile and f.alive() and f.target != null and ally in f._aggro_by and not user in f._aggro_by:
			print("opengw foes: %s takes aggro: %s used a skill on %s" % [f.display_name, user.get("display_name") if user.get("display_name") else "you", ally.get("display_name") if ally.get("display_name") else "you"])
			f._took_aggro(user)


func aggro(who: Node3D) -> void:
	_engaged_by(who)
	_took_aggro(who)
	target = who
	returning = false
	_route.clear()
	_route_logged = false
	_aggro_at = global_position
	print("opengw foes: %s aggroes on %s" % [display_name, who.get("display_name") if who.get("display_name") else who.name])


func mastery() -> int:
	## WP-2: a character with attributes (a hero or henchman): its rank in its weapon's attribute; -1 for creatures and
	## weapons with no attribute.
	return preload("res://skills.gd").rank(self, preload("res://generic_skill.gd").attack_attr(self, weapon.attribute)) if has_meta("attrs") and weapon.get("attribute") != null else -1  # RT-1: Weapon of Mastery


func strike_level() -> float:
	## WP-2 (wiki "Damage calculation"): with a mastery, as the player's: 5 per rank up to (level + 4) / 2, then 2 per
	## rank; creatures 3 x level. The mastery also sets the critical chance (crit_chance's rank).
	return weapon_strike_level(level, mastery())


const PHYSICAL := ["blunt", "piercing", "slashing"]  # DT-1 (docs/RULES.md "Damage types")
const ELEMENTAL := ["cold", "earth", "fire", "lightning"]
const IGNORES_ARMOR := ["shadow", "holy", "typeless"]  # skills' shadow, most holy, typeless (wiki "Armor-ignoring damage")
const ARMOR_VS := {1: [PHYSICAL, 20], 2: [ELEMENTAL, 30]}  # wiki "Basic armor": warrior +20 vs physical, ranger +30 vs elemental


static func wearer_profession(t) -> int:
	## DT-1: whose basic armor t wears: the player's profession, a hero's or henchman's (party_ai meta); creatures 0.
	if t.is_in_group("player"):
		return int(Game.me.look.get("profession", 0))
	return int(t.get_meta("profession", 0)) if t.has_meta("profession") and not t.get("hostile") else 0


static func armor_vs(t, dtype: String, at := -1.0, pen := 0.0) -> float:
	## DT-1: the armor t meets against damage of type dtype ("" or "magic": typeless, as before). at = the rating
	## already picked (a basic attack's hit location, AR-1); -1 = t's armor. A typed rating in its record (foes.json
	## armor.<type>) wins over the one rating, then cracked armor (CR-1), its profession's basic-armor bonus against
	## that type's group, and armor penetration (pen 0..1: the armor counts as (1 - pen) of itself).
	## CV-1 (wiki "Monster"): a warrior or ranger creature has the same extra (+20 vs physical, +30 vs elemental)
	## unless its record gives a rating for that type.
	var a: float = at if at >= 0.0 else float(t.armor)
	var typed = t.get("armors")
	var own_typed: bool = dtype != "" and at < 0.0 and typed is Dictionary and typed.has(dtype)
	if own_typed:
		a = float(t.effects.armor_after(int(typed[dtype]))) if t.get("effects") else float(typed[dtype])
	var who := wearer_profession(t)
	if t.get("hostile") and not own_typed:
		who = int(t.get_meta("creature_profession", 0))
	var vs: Array = ARMOR_VS.get(who, [[], 0])
	if t.has_method("piece_vs"):
		a += t.piece_vs(dtype, at >= 0.0)  # AR-6: your basic-armor "vs" bonus by the piece hit (or the pieces averaged)
	elif dtype in vs[0]:
		a += Content.knob("armor_vs_bonus_p%d" % who)
	if t.has_method("insignia_vs"):
		a += t.insignia_vs(dtype, at >= 0.0)  # RN-2: your insignias against this type
	if t.has_method("offhand_armor_vs"):
		a += t.offhand_armor_vs(dtype)  # WP-3: a shield's "+N armor vs <type>"
	a += preload("res://mods.gd").armor(t, dtype)  # WP-4: the weapon's armor
	var inh: int = preload("res://mods.gd").armor(t, dtype, true)  # WX-3: inherent armor is bonus armor (cap 25 with the skills')
	if inh > 0:
		a += mini(inh, maxi(0, int(Content.knob("skill_inherent_armor_cap")) - (t.effects.armor_bonus() if t.get("effects") != null else 0)))
	if t.get("effects") != null:
		a += t.effects.skill_armor_vs(dtype)  # AM-1: a skill's "+N armor against physical / elemental damage"
	return a * (1.0 - clampf(pen, 0.0, 1.0))


static func stone_type(dtype: String, t, by) -> String:
	## EM-2d Stone Striker: elemental or physical damage its bearer takes or deals is earth damage.
	var on := func(x) -> bool: return x != null and is_instance_valid(x) and x.get("effects") != null and not x.effects.boosts.get("stone_striker", {}).is_empty()
	return "earth" if dtype in ["fire", "cold", "lightning", "blunt", "piercing", "slashing"] and (on.call(t) or on.call(by)) else dtype


static func typed_hit(base_min: float, base_max: float, strike_level: float, t, dtype: String, pen := 0.0, by = null, spell := false) -> int:
	## DT-1: hit_damage against t for a skill's damage type: shadow, holy and typeless ignore armor and level (the base
	## as it is; no armor penetration either), others meet armor_vs. Weapons never pass these (their holy keeps armor).
	dtype = preload("res://spirit.gd").hit_dtype(by, t, dtype)  # NR-3: Greater Conflagration, Winter
	dtype = stone_type(dtype, t, by)  # EM-2d Stone Striker
	if dtype in IGNORES_ARMOR:
		var raw := roundi(Game.roll_range(base_min, base_max))
		return t.effects.reduce(dtype, raw, by, spell) if t.get("effects") != null else raw  # RED-1: reductions count on it too; RED-2
	if t.get("effects") != null and dtype != "":
		t.effects.on_action(["took:" + dtype])  # TG-2: "whenever you take <type> damage"
	preload("res://generic_skill.gd").damage_dtype = dtype  # TG-5 D: for "takes physical or elemental damage" (the take_damage that follows)
	var dmg: int = preload("res://mods.gd").received(t, dtype, hit_damage(base_min, base_max, strike_level, armor_vs(t, dtype, -1.0, pen)) + preload("res://spirit.gd").hit_bonus(by, dtype))  # NR-3 Winnowing  # WP-4c: an off-hand's less physical damage
	return t.effects.reduce(dtype, dmg, by, spell) if t.get("effects") != null else dmg  # RED-1; RED-2: who hit, a spell


static var tick_usec := 0  # tests: time spent in actors' _physics_process


func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_tick(dt)
	tick_usec += Time.get_ticks_usec() - t0


var corpse_age := 0.0  # CD-1: seconds since it died


func corpse_fades() -> bool:
	## CD-1 (docs/RULES.md, wiki "Corpse"): a non-boss foe's or creature's corpse goes after corpse_fade_s (45: the
	## page gives about 45 s for fleshy creatures and seconds for others, which we can't tell apart); a party member's,
	## a pet's, a hero's or a boss's stays (allies wait for a resurrection; the page gives no time for bosses).
	return not (is_in_group("party") or is_in_group("players") or is_in_group("player") or has_meta("boss") \
		or (get("master") != null and master.get("pet") == self))


func _tick(dt: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if not alive():
		Nav.glide(self, dt)
		corpse_age += dt
		if visible and corpse_age >= Content.knob("corpse_fade_s") and corpse_fades():
			visible = false  # gone (kept as a node: groups and tests still hold it)
			print("opengw foes: %s's corpse fades (%.0f s)" % [display_name, corpse_age])
		return
	var player = nearest_player()
	if harmless:
		Nav.glide(self, dt)
		return
	if master:  # pet or mission ally: fight the leader's target, else heel
		var lead = _leader()
		var f = preload("res://party_ai.gd").leader_target(lead)  # the called target (TG-2), else what the leader attacks
		var ai = get_node_or_null("PartyAI")
		if ai:
			if controller != null:  # driven hero: full manual control — only attack the player's explicit lock target, never auto-acquire nearby foes
				f = ai.locked if ai.locked != null and is_instance_valid(ai.locked) and ai.locked.alive() else null
			else:
				f = ai.pick_target(f)  # behaviour mode and flags (party_ai.gd)
			if mount == null:
				Hooks.ask("mount_attach", [self, ai.kind])  # mounts module: sets self.mount (not for pets)
		if master.get("pet") == self and Game.me.pet is Dictionary:  # PT-1: the pet's mode (party window)
			match Content.txt(Game.me.pet.get("mode", "guard")):
				"heel":
					f = null  # fights nothing, stays at your side
				"attack":
					if f == null:  # your target first, else the nearest foe it can reach
						for a in preload("res://generic_skill.gd").foes_of(self):  # GR-1: the other side (you, for a foe's)
							if dist(a) < aggro_range() and (f == null or dist(a) < dist(f)):
								f = a
		if f == null and has_meta("minion"):  # MN-1: a minion with no called target goes for the nearest foe near it
			for a in preload("res://generic_skill.gd").foes_of(self):  # GR-1: a foe's minion goes for you and your party
				if dist(a) < aggro_range() and (f == null or dist(a) < dist(f)):
					f = a
		target = f if f and f.alive() and f.hostile else null
		var hold = ai.hold_point() if ai else null
		_home = hold if hold != null else (_slot(lead, ai) if ai and ai.kind != "pet" else lead.global_position)
		if ai and ai.mode == "avoid":
			_home = ai.avoid_from(_home)  # Avoid Combat: away from nearby foes (party_ai.gd)
		_aggro_at = global_position  # pets don't leash
	_calm -= dt
	if hostile and controller == null and target == null and not passive and not returning and _calm <= 0.0:
		var near = _nearest_enemy(aggro_range())
		for c in group if near == null else []:  # AG-2 (wiki "Aggro"): corpse aggro: a dead member's bubble wakes the rest
			if c != self and is_instance_valid(c) and not c.alive():
				for a in get_tree().get_nodes_in_group("players") + get_tree().get_nodes_in_group("party"):
					if a.alive() and not a.hostile and c.dist(a) < aggro_range():
						near = a
						print("opengw foes: %s wakes at %s's corpse (%s came near it)" % [display_name, c.display_name, a.display_name])
						break
				if near:
					break
		if near:
			aggro(near)
			for m in group:
				if m != self and m.alive() and m.target == null and not m.returning:
					m.aggro(near)
			if has_meta("chain_aggro"):
				_chain_aggro(near)
	_cooldown -= dt
	if effects.knocked_down():  # down: no moving or attacking
		Nav.glide(self, dt)
		return
	if controller and Hooks.ask("drive", [self, dt], false):  # control_party: the local input drives it
		return
	if hostile and Hooks.ask("foe_think", [self, dt], false):  # a module drives this foe this frame
		return
	var goal := Vector3.INF
	if _scattering(dt):
		goal = _scatter.to  # AI-6: out of the area first
	elif target != null:
		var next = (_next_aggro() if not target.alive() else null)
		if next == null and not target.alive() and hostile:  # B1-1 (live 10 Nov, "ran past me"): the target fell and nobody else hit it: the nearest of the party in reach, not home
			next = _nearest_enemy(aggro_range())
		if next != null:  # AG-4 (wiki "Aggro": everyone who took aggro keeps it until the whole team breaks it or dies)
			print("opengw foes: %s turns to %s (%s is down)" % [display_name, next.display_name, target.display_name])
			var began := _aggro_at  # AG-4: the leash still counts from where the fight began, not from where it turned (aggro() resets _aggro_at)
			aggro(next)  # the fight goes on: _aggro_by and the XP credit stay with the new target
			_aggro_at = began
		elif not target.alive() and leash <= 0.0:  # B1-1: no leash in the run: hold the ground, the scan stays on
			target = null
			_home = global_position
		elif not target.alive() or (leash > 0.0 and Vector2(global_position.x - _aggro_at.x, global_position.z - _aggro_at.z).length() / Game.SCALE > leash \
				and not (melee > melee_max() and dist(target) <= melee)):  # FA-1 (wiki "Aggro"): "Ranged foes will continue to attack while the player is in range"
			print("opengw foes: %s leashes back" % display_name)
			_go_home()
		elif dist(target) > (melee if melee > melee_max() else minf(melee, Content.knob("melee_stand"))) and not (master and dist(target) <= melee + Content.knob("move_pet_leash_slack")):  # a melee foe runs in to touch her (live: 65-88 u), not to the reach edge
			if controller == null or int(Content.knob("click_autorun")) == 1:
				goal = target.global_position
		else:
			if melee > melee_max() and _cooldown <= 0.0:  # AI-4: about to shoot: one ray for a clear line
				_los_blocked = los and dist(target) > Content.knob("ai_point_blank_range") and _blocked()  # point blank: shoot (closing in onto the
				# target itself piled foes into walls next to it, ~30 ms physics a frame with 3 of them: QA)
				if _los_blocked:
					_cooldown = Content.knob("ai_los_retry_s")  # look again then (not every frame)
			if _los_blocked and not rooted:
				goal = target.global_position  # no clear shot from here: close in until there is one
			else:
				_face(target.global_position)
				if _cooldown <= 0.0:
					_strike()
			if spread:
				_side_step()
	elif Vector2(global_position.x - _home.x, global_position.z - _home.z).length() > (Content.knob("pet_heel") * Game.SCALE if master and _heels() else 1.5):
		goal = _home
	elif returning:
		returning = false  # no heal: low-level pre-war foes don't regenerate out of combat (constants.json foe_ooc_regen)
		if has_meta("reset_heal") and leash > 0.0:  # generated foes (foes module) recover at home
			health = max_health
		print("opengw foes: %s is home (%d/%d)" % [display_name, health, max_health])
	if has_node("Skills") and not rooted and get_node("Skills").walk_goal() != Vector3.INF:
		goal = get_node("Skills").walk_goal()  # TR-2: closing in for a touch skill (skill_user.gd)
	if goal != Vector3.INF and rooted:
		goal = Vector3.INF
		if target != null and dist(target) > melee:
			_go_home()  # can't follow: forget the target
	if goal != Vector3.INF:
		var chasing := target != null and _scatter.is_empty()  # AI-6: walking out of an area isn't chasing (no give-up)
		var t_path := Time.get_ticks_usec() if Game.prof_on else 0
		var step: Vector3 = _route.steer(global_position, goal, dt, plane, int(target.get("plane")) if target != null and target.get("plane") != null else -1)
		if Game.prof_on:
			Game.lap("path", t_path)
		plane = _route.plane  # a portal point passed moves you to its plane
		if _route.fresh and not _route_logged and _route.pts:
			_route_logged = true
			var straight := Vector2(goal.x - global_position.x, goal.z - global_position.z).length() / Game.SCALE
			var along: float = Nav.length(global_position, _route.pts)
			if chasing and along > straight * 1.15:
				print("opengw foes: %s routes around an obstacle to %s: %.0f units along the pathing vs %.0f straight, %d turns" % [
					display_name, target.name, along, straight, _route.pts.size()])
			elif not chasing:
				print("opengw foes: %s %s along the pathing: %.0f units, %d turns" % [display_name, "walks home" if returning else "walks a patrol leg", along, _route.pts.size()])  # F1: a patrol leg is not a walk home
		if chasing and _route.fresh and _route.gap > melee:
			print("opengw foes: %s has no path to %s (%.0f units short), gives up" % [display_name, target.name, _route.gap])
			if leash <= 0.0:  # B1-2: no leash: it stands here and scans again after calm_time
				_home = global_position
			_go_home()
			_calm = calm_time
			step = global_position
		var dir := step - global_position
		dir.y = 0
		dir = dir.normalized()
		var speed: float = run_speed * effects.speed_mult() * _keep_up()  # crippled: slower
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		_face(step)
		if sitting:
			_sit(false, "moving")
	else:
		var with_leader := _sits_with_leader()
		if with_leader != sitting:
			_sit(with_leader, "with the leader" if with_leader else "the leader stood")
	Nav.glide(self, dt)


func _side_step() -> void:
	## AI-2: in reach of its target, move round it (along the circle, so it stays in reach) away from the other
	## attackers of that target nearer than Content.knob("melee_space_gap"); only onto open pathing cells. The strike above is unaffected.
	if rooted or melee > melee_max():  # can't move (RT-1 spirits) or attacks from range: stays where it is
		return
	var gap_k := Content.knob("melee_space_gap")  # read once: per pair it was most of the tick in a big fight
	var away := Vector3.ZERO
	for o in Grid.near(get_tree(), "actors", global_position, gap_k) + Grid.near(get_tree(), "players", global_position, gap_k):  # GR-1: you too
		if o == self or o.get("target") != target or not o.alive():
			continue
		var d: Vector3 = global_position - o.global_position
		d.y = 0
		var gap := d.length() / Game.SCALE
		if gap < gap_k:
			if gap < 1.0:  # on the same spot: split by id, so the two go opposite ways
				d = Vector3(1, 0, 0).rotated(Vector3.UP, float(get_instance_id() % 628) / 100.0) * Game.SCALE
			away += d.normalized() * (gap_k - gap)
	if away == Vector3.ZERO:
		return
	var r: Vector3 = global_position - target.global_position
	r.y = 0
	r = r.normalized()
	var along: Vector3 = away - r * away.dot(r)  # tangential part: stay at the same distance from the target
	if along.length() < 0.01:
		along = r.cross(Vector3.UP)  # straight behind one another: either way round
	var v: Vector3 = along.normalized() * run_speed * Content.knob("move_side_step_speed_frac")
	if _open(global_position + v * 0.25):
		velocity.x = v.x
		velocity.z = v.z


func in_area_dot(centre: Vector3, radius: float, _source: Node3D) -> void:
	## AI-6: called by an area damage-over-time effect (AO-1) on each tick, before its damage, for an actor inside it. A
	## foe and its whole group scatter at once (wiki "Scatter", Notes), and so does a hero or henchman (the page: allies
	## scatter too; you don't, nor a pet, a controlled character, a rooted or leashing one): each cancels what it is
	## casting and walks to just past the edge, away from the centre, on open pathing and outside any other such area;
	## already walking out: nothing more.
	if not _scatter_from(centre, radius):
		return
	for m in group:
		if is_instance_valid(m) and m != self:
			m._scatter_from(centre, radius)


func _scatter_from(centre: Vector3, radius: float) -> bool:
	## AI-6: start walking out of one area (true), or not (not a foe that can, or already walking out).
	var ally: bool = is_in_group("party") and not hostile and not (master != null and master.get("pet") == self)  # hero, henchman
	if not (hostile and master == null) and not ally:
		return false
	if not alive() or controller or rooted or returning or not _scatter.is_empty():
		return false
	interrupt("scatter", false)  # it cancels its current action (wiki "Scatter", Notes)
	var away := Vector3(global_position.x - centre.x, 0.0, global_position.z - centre.z)
	var reach := (radius + Content.knob("scatter_margin")) * Game.SCALE
	if away.length() >= reach:
		return true  # a group member already clear of it: it only stops what it was doing
	if away.length() < 0.001:
		away = Vector3(1, 0, 0).rotated(Vector3.UP, float(get_instance_id() % 628) / 100.0)  # at the centre: any way, its own
	away = away.normalized()
	for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0, PI]:  # straight out first, then wider turns
		var to := centre + away.rotated(Vector3.UP, turn) * reach
		to.y = global_position.y
		if _open(to) and not _in_other_area(to, centre):
			_scatter = {to = to, left = Content.knob("scatter_seconds")}
			print("opengw foes: %s scatters out of an area (%.0f units) to %.0f units from its centre" % [display_name, radius,
				Vector2(to.x - centre.x, to.z - centre.z).length() / Game.SCALE])
			return true
	print("opengw foes: %s finds no way out of the area" % display_name)
	return true


func _in_other_area(p: Vector3, centre: Vector3) -> bool:
	## AI-6: p inside another live area damage-over-time effect (group "area_dot": centre, radius, ends_at in game s).
	var now := float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
	for a in get_tree().get_nodes_in_group("area_dot"):
		var c = a.get("centre")
		if c is Vector3 and (c as Vector3).distance_to(centre) > 0.01 and float(a.get("ends_at") if a.get("ends_at") != null else INF) > now \
				and Vector2(p.x - c.x, p.z - c.z).length() / Game.SCALE <= float(a.get("radius") if a.get("radius") != null else 0.0):
			return true
	return false


func _scattering(dt: float) -> bool:
	## AI-6: walking out of an area; done when there, rooted meanwhile, or after Content.knob("scatter_seconds") (it fights on).
	if _scatter.is_empty():
		return false
	_scatter.left -= dt
	var to: Vector3 = _scatter.to
	if rooted or _scatter.left <= 0.0 or Vector2(to.x - global_position.x, to.z - global_position.z).length() / Game.SCALE < 20.0:
		print("opengw foes: %s is out of the area%s" % [display_name, "" if _scatter.left > 0.0 else " (gave up)"])
		_scatter = {}
		return false
	return true


static func _open(p: Vector3) -> bool:
	## p on open pathing of the zone (nav.gd), or no pathing loaded.
	var n = Game.nav
	if n == null:
		return true
	return n.open(p)


func _sits_with_leader() -> bool:
	## E-2: a heeling hero or henchman (not a pet, not riding, not fighting or controlled) near a sitting leader.
	if master == null or target != null or controller != null or Hooks.ask("mounted", [self], false) or game_s() - _hit_at < Content.knob("ai_sit_after_hit_s"):
		return false
	var ai = get_node_or_null("PartyAI")
	if ai == null or ai.kind == "pet":
		return false
	var lead = _leader()
	return lead != null and lead.get("sitting") == true and dist(lead) < Content.knob("move_sit_with_range")


func _lead_emote(lead) -> String:
	var e = lead.get("emote") if lead else null
	return String(e) if e else "sit"


func _sit(on: bool, why: String) -> void:
	sitting = on
	preload("res://events.gd").emit("animate", self, {clip = _lead_emote(_leader()) if on else "idle"})  # E-3: the leader's emote (sit, kneel, cheer)
	print("opengw party: %s %s (%s)" % [display_name, "sits" if on else "stands", why])


func _go_home() -> void:
	target = null
	_aggro_by.clear()  # AG-4: aggro is broken
	returning = true
	_route.clear()
	_route_logged = false


func attack_kind() -> String:
	## UB-1: what this one attacks with, for "your melee attacks / arrows cannot be blocked": its weapon_type (bow,
	## caster, spear), else "ranged" from range, else "melee".
	return weapon_type if weapon_type else ("ranged" if melee > melee_max() else "melee")


func _strike() -> void:
	## One basic attack on the target (AI or controlled). RV-4 (wiki "Scythe": every bonus and penalty per successful
	## hit): blind, block and the critical roll are per hit: each of a scythe's targets and each dagger strike.
	if effects.cannot("attack"):  # CA-1: Pacifism, Amity, Obsidian Flesh
		_cooldown = Content.knob("combat_blocked_retry_s")  # looks again shortly
		return
	_cooldown = attack_interval * effects.attack_interval_mult()  # DS-2
	effects.on_action(["attack"], target)  # TG-1: "whenever target attacks"; TG-3: who it attacks (Spoil Victor)
	_swing += 1  # IR-3 (wiki "Attack speed"): the hit comes halfway through the attack; an interrupt before then stops it
	var mine := _swing
	_swinging = true
	if melee > melee_max():  # a shot: the bridge draws it from the start of the swing
		var kit := shot_kit()
		emit_swing_start(self, target, kit[0], kit[1], _cooldown * 0.5 + kit[1])
	else:  # protocol notes: a melee swing's 0xA0 [4] goes at its start, the hit later
		emit_swing_start(self, target, "melee", 0.0, _cooldown * 0.5)
	await get_tree().create_timer(_cooldown * 0.5, false).timeout
	if mine != _swing or not is_instance_valid(self):
		return
	_swinging = false
	if not alive() or effects.knocked_down() or not is_instance_valid(target) or not target.alive():
		return
	if melee <= melee_max() and not effects.boosts.get("iweapon", {}).is_empty():  # GP-2b: once to each target of the attack
		for a in [target] + cleave_targets(target):
			preload("res://generic_skill.gd").illusion_weapon(self, a)
		return
	if melee <= melee_max():
		for a in cleave_targets(target):  # SW-2: a scythe hits more foes next to the target (wiki "Scythe")
			print("opengw foes: %s also swings at %s (scythe)" % [display_name, a.get("display_name") if a.get("display_name") else a.name])
			_hit_one(a)
	var hits := weapon_hits(weapon)
	if hits == 2:
		print("opengw foes: %s double strikes" % display_name)
	for k in hits:
		if not is_instance_valid(target) or not target.alive():
			return
		_hit_one(target)


func hit_pen() -> float:
	## RV-5: a basic hit's armor penetration, as yours (player.gd _shoot): the weapon's own (WP-1 hornbow 10%) and
	## WP-4's chance, combined (each lets the rest of the armor through).
	return attack_pen(weapon)


func _hit_one(t: Node3D) -> void:
	## One hit of a basic attack on t: blind miss, block, armor, critical roll, then it lands (or flies from range).
	var roll: String = preload("res://combat.gd").roll_hit(self, t, 0, attack_kind())  # FX-3: the same roll as yours
	if roll == "miss":
		print("opengw combat: %s misses %s (blind)" % [display_name, t.get("display_name") if t.get("display_name") else t.name])
		effects.on_action(["miss", "bow"] if attack_kind() == "bow" else ["miss"], t)  # MS-1
		emit_attack_miss(self, t, 0, false)  # FX-2: both sides
		return
	if roll == "blocked":  # DS-4; UB-1
		print("opengw combat: %s blocks %s's attack" % [t.get("display_name") if t.get("display_name") else "you", display_name])
		effects.on_action(["miss", "bow"] if attack_kind() == "bow" else ["miss"], t)  # MS-1: a blocked attack failed to hit
		emit_attack_miss(self, t, 0, true)  # FX-2: both sides
		return
	var dtype := String(get("damage_type")) if get("damage_type") != null else ""  # DT-1: its weapon's type (FW-1), "" typeless
	if effects.attack_dtype() != "":
		dtype = effects.attack_dtype()  # MK-1 Judge's Insight
	dtype = preload("res://spirit.gd").hit_dtype(self, t, dtype, attack_kind())  # NR-3
	dtype = stone_type(dtype, t, self)  # EM-2d Stone Striker: a weapon hit on its bearer is earth too
	var arm: float = armor_vs(t, "" if dtype == "magic" else dtype,
		float(t.hit_armor() + preload("res://mods.gd").armor_vs_attacker(t, self)) if t.has_method("hit_armor") else -1.0, hit_pen())  # WP-4d: your off-hand vs its species  # AR-1: the player's hit location
	if t.get("effects") != null and attack_kind() in preload("res://effects.gd").PROJECTILE_KINDS:
		arm += t.effects._boost("armor_projectile")  # PC-1 "Shields Up!": against projectile attacks
	var Sk := preload("res://skills.gd")
	var crit_armor := float(weapon.get("crit_armor", Content.knob("combat_crit_armor_default")))  # SW-2: a scythe's x1.09 crit (SW-1)
	var mm := mastery()
	var req: float = preload("res://requirement.gd").weapon_mult(self, weapon)  # WP-2
	# RD-3 (wiki "Spirit"): a spirit's attack is armor-ignoring damage, and its critical hits deal no extra
	var hit: Array = [roundi(Game.roll_range(damage[0], damage[1])), false] if is_in_group("spirits") \
		else weapon_hit(damage[0] * req, damage[1] * req, strike_level(), arm, effective_crit_chance(t, mm), crit_armor)  # RED-3: Dulled Weapon  # PA-1 Critical Strikes
	if hit[1]:
		Sk.on_crit(self, t)
	var dmg := maxi(0, roundi(hit[0] * effects.damage_mult() * preload("res://mods.gd").damage_mult(self, t)) - effects.deal_less()) + preload("res://spirit.gd").hit_bonus(self, dtype, attack_kind())  # NR-3  # weakness; WP-4 inscriptions; PS-1 Empathy
	dmg = preload("res://mods.gd").received(t, "" if dtype == "magic" else dtype, dmg)  # WP-4c: the target's off-hand
	if t.get("effects") != null:
		dmg = t.effects.reduce("" if dtype == "magic" else dtype, dmg, self)  # RED-1; RED-2: the attacker
	if t.get("effects") != null and dtype not in ["", "magic"]:
		t.effects.on_action(["took:" + dtype])  # TG-2: "whenever you take <type> damage" (a weapon's type)
	if master and master.get("pet") == self:
		dmg = roundi(dmg * Content.knob("pet_damage_bonus"))  # pets deal 33% more in PvE
	if melee > melee_max():  # AI-3: from range the hit flies (an arrow or a caster's bolt) and lands on arrival
		_shoot(t, dmg, hit[1])
	else:
		_land(t, dmg, hit[1])


func _land(t: Node3D, dmg: int, crit: bool) -> void:
	## A basic attack's hit arrives: log, chat line, sound, damage, adrenaline.
	set_meta("hit_at", game_s())  # PA-8: when this one last hit a foe (party_ai: an Avatar waits for it)
	if is_in_group("spirits") and t != null and is_instance_valid(t) and t.get("effects") != null:
		t.effects.on_action(["hit_by_spirit"], self)  # TG-5 G: Painful Bond (the spirit as the event's target)
		preload("res://generic_skill.gd").spirit_hit(self, t)  # SP-2: its ritual's own on-hit text
	var who: String = t.get("display_name") if t.get("display_name") else t.name
	var dt = get("damage_type")  # DT-1: the type in the log
	print("opengw foes: %s %s %s for %d (%s)" % [display_name, "critically hits" if crit else "hits", who, dmg,
		String(dt) if dt != null and String(dt) not in ["", "magic"] else "typeless"])
	preload("res://chatlog.gd").post("combat", "%s hits %s for %d" % [display_name, who if t.get("display_name") else "you", dmg])
	var immune: bool = is_instance_valid(t) and t.has_method("_immune") and t._immune(dmg)
	preload("res://generic_skill.gd").attack_damage(t, dmg, self)  # RD-1: an attack's damage
	preload("res://bundle.gd").struck(t, self)  # BU-2 Vengeful Was Khanhei: a foe's attack hit the holder
	var hit_reach := Content.knob("combat_melee_hit_reach_max")
	if melee <= hit_reach:  # TG-3: a melee hit (reach 144; bows and spears reach ~1000)
		preload("res://generic_skill.gd").melee_hit_taken(t, self)
	effects.on_action((["hit", "bow"] if attack_kind() == "bow" else ["hit"]) + (["hit_melee"] if melee <= hit_reach else []), t)  # TG-1: "whenever target hits with an attack"; NX-1: the target; MS-1; TG-5 B
	preload("res://generic_skill.gd").attack_landed(t)  # TR-4
	var hit_amt := 0 if immune else dmg
	emit_attack_hit(self, t, 0, hit_amt, crit)  # FX-2: both sides
	preload("res://mods.gd").on_hit(self, t)  # WP-4: life drain, energy on hit
	if has_node("Skills"):
		get_node("Skills").gain_adrenaline(preload("res://skills.gd").points_per_hit() * preload("res://mods.gd").adrenaline_mult(self))  # AD-2: adrenal skills charge on landed hits; WP-4 double


func _blocked() -> bool:
	## AI-4: whether the chest-to-chest line to the target crosses terrain or a prop wall (Game.WALL_LAYER). Cast
	## only when a ranged attacker is about to shoot; logs when the answer changes.
	var hit := line_hit(self, target) if los_ray else {}
	var now := not hit.is_empty()
	rays += 1
	if now != _los_blocked:
		print("opengw foes: %s %s %s%s" % [display_name, "has no clear shot at" if now else "has a clear shot at",
			target.get("display_name") if target.get("display_name") else target.name,
			(" (%s, %.1f m away), %s" % [blocker(hit),
			global_position.distance_to(hit.position), "holds fire" if rooted else "closes in"]) if now else ""])
	return now


# PJ-1 (wiki "Projectile"): a projectile is aimed from the target's position and velocity when it is fired (it leads
# the target); a target that changes speed or direction after the shot dodges it. PJ-1b: "changes" = its body (the
# client's collision cylinder) no longer covers the aimed point.
const HUMAN_RADIUS := 14.41  # PJ-1b: the human animation files' cylinder radius (0xFA1: 15018, 16049, 87341), for a body without one


static func lead_point(t: Node3D, fly: float) -> Vector3:
	## PJ-1: where a projectile fired now at t's chest meets it if t keeps its ground velocity for the flight.
	var v: Vector3 = t.velocity if t is CharacterBody3D else Vector3.ZERO
	return t.global_position + Vector3(v.x, 0.0, v.z) * fly + Vector3.UP * Flight.aim_above()  # client aim: ground + 24 units


static func dodges(t: Node3D, aim: Vector3) -> bool:
	## PJ-1: on arrival, t's body is farther than its radius from the aimed point (it changed speed or direction). PJ-1b:
	## the radius is its body's own collision cylinder from the client (body_radius), else a human's.
	var r = t.get("body_radius")
	return Vector2(t.global_position.x - aim.x, t.global_position.z - aim.z).length() / Game.SCALE > (float(r) if r != null and float(r) > 0.0 else HUMAN_RADIUS)


const STAND_IN := "130139"  # body_sizes.json key of the stand-in body (a creature with no model of its own)


static func profession_body_key(pr: int, sex: String) -> String:
	return "prof%d_%s" % [pr, sex]


static func body_size(key: String) -> Array:
	## PJ-1b: a body's collision cylinder [radius, height] in game units, from body_sizes.json (the client's 0xFA1 cylinder).
	return Content.data("body_sizes")[key]


func shot_kit() -> Array:
	## [weapon type, flight seconds] of this foe's shot (the bridge draws the same shot at swing start).
	var wt := weapon_type
	if wt.is_empty():  # a generated ranged foe (FO-7): Rangers shoot, the other ranged professions cast
		wt = "bow" if has_meta("profession") and int(get_meta("profession")) == 2 else "caster"
	var w: Array = Content.data("items").filter(func(it): return it.get("weapon_type") == wt)
	var fly: float = float(w[0].get("arrow_flight_time_s", Content.knob("arrow_time"))) if w else Content.knob("arrow_time")  # the player's weapons fly the same
	return [wt, fly * preload("res://spirit.gd").arrow_fly_mult(self)]  # NR-3 Favorable Winds


func _shoot(t: Node3D, dmg: int, crit: bool) -> void:
	## AI-3: an arrow (bow), a spear or a caster's bolt flies from the chest to the target's chest in that weapon
	## type's flight time (items.json arrow_flight_time_s, as the player's own attacks); the hit lands only if the
	## target is still alive then. The projectile and its flight live in the world (AI-4, QA): a shooter freed in
	## mid-flight still lands its hit.
	var kit := shot_kit()
	var wt: String = kit[0]
	var fly: float = kit[1]
	var bolt := wt == "caster"
	# FX-2: the attack starts (before the arrow is made): a subscriber may change the shot's numbers
	var atk_data := {attacker = self, target = t, skill_id = 0, bonus = 0, arrows = 1, flight_mult = 1.0, dmg_mult = 1.0, splash = 0}
	preload("res://events.gd").emit("attack_start", self, atk_data)  # FX-2: the attacker only
	fly *= float(atk_data.get("flight_mult", 1.0))  # FX-2: its flight-time multiplier
	dmg = maxi(0, roundi(dmg * float(atk_data.get("dmg_mult", 1.0))))  # FX-2: its damage multiplier
	var atk_arrows: int = int(atk_data.get("arrows", 1))  # FX-2: how many arrows it flies
	var to: Vector3 = Flight.nudged(global_position, lead_point(t, fly))  # PJ-1: leads a moving target
	var me: WeakRef = weakref(self)
	var who := display_name
	var kind := "bolt" if bolt else ("arrow" if wt == "bow" else "spear")
	for k in maxi(1, atk_arrows):  # FX-2: the attack_start subscriber's arrow count
		shots += 1
		print("opengw foes: %s shoots %s at %s (%.0f units, %.2f s)" % [display_name, {"bow": "an arrow", "caster": "a bolt"}.get(wt, "a " + wt),
			t.get("display_name") if t.get("display_name") else t.name, dist(t), fly])
		var land := func():
			if not (is_instance_valid(t) and t.alive()):
				return
			if dodges(t, to):  # PJ-1: it changed speed or direction after the shot
				var what: String = {"bow": "arrow", "caster": "bolt"}.get(wt, wt)
				var you: bool = t.has_method("gain_xp")  # the player
				print("opengw combat: %s %s %s's %s" % ["You" if you else Content.txt(t.get("display_name")), "dodge" if you else "dodges", who, what])
				var sh = me.get_ref()
				if sh:
					sh.effects.on_action(["miss", "bow"] if sh.attack_kind() == "bow" else ["miss"], t)  # MS-1: a dodged shot failed to hit
				if you:
					preload("res://chatlog.gd").post("combat", "You dodge %s's %s" % [who, what])
				return
			var shooter = me.get_ref()
			if shooter:
				shooter._land(t, dmg, crit)
			else:  # the shooter is gone (freed): the hit still lands, with nobody to credit
				print("opengw foes: %s's shot hits %s for %d (the shooter is gone)" % [who, t.get("display_name") if t.get("display_name") else t.name, dmg])
				preload("res://generic_skill.gd").attack_damage(t, dmg, null)  # RD-1
				preload("res://generic_skill.gd").attack_landed(t)
		launch(t, to, fly, kind, land, true)

static func line_hit(a: Node3D, t: Node3D) -> Dictionary:
	## The line-of-sight rule for shots (AI-4, LOS-2; spells have none: the skill data marks no projectiles): the first terrain, prop-floor or prop-wall (Game.WALL_LAYER) hit on
	## the line from a's chest (a 74-unit human's) to t's chest (its own height), or {} = clear. Back faces don't count
	## (a prop floor's underside next to a isn't a wall).
	var q := PhysicsRayQueryParameters3D.create(a.global_position + Vector3.UP * HEIGHT * Content.knob("unit_scale") * 0.7,
		t.global_position + Vector3.UP * chest_height(t), 1 | Game.WALL_LAYER, [a.get_rid(), t.get_rid()])
	q.hit_back_faces = false
	return a.get_world_3d().direct_space_state.intersect_ray(q)


static func blocker(hit: Dictionary) -> String:
	## What a line_hit stopped at, for logs and notices.
	return "a prop wall" if int(hit.collider.get("collision_layer")) & Game.WALL_LAYER else "terrain or a prop"


static func chest_height(_a: Node3D) -> float:
	## Where a shot lands (QA): 0.7 of a 74-unit human.
	return HEIGHT * 0.7


func _leader():
	## Whom an ally follows and assists: its master (control_party: whoever you are playing).
	return Hooks.ask("leader", [self], master)


func _keep_up() -> float:
	## Mounts (MOUNTS.md MNT-3): an ally heeling a mounted leader runs at the leader's mounted multiplier so it keeps up;
	## fighting (a target), it runs at its own speed.
	if master == null or target != null:
		return 1.0
	return Hooks.ask("mount_mult", [_leader()], 1.0)


func _face(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = atan2(-d.x, -d.z)
