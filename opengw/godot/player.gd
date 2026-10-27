extends "res://body.gd"
## Original-style movement + camera. W/S forward/back, A/D turn, Q/E strafe, R auto-run, left-click to move,
## right-drag orbits the camera, wheel zooms, the camera swings back behind the player while moving.
## The map's pathing trapezoids bound where you can walk; props collide with their meshes.
## Tab / click a foe = target, Space = bow auto-attack (walks into range first), 1-8 = skill bar.

const Req := preload("res://requirement.gd")  # UI-L11: tooltips say whether you meet an item's requirement
const Settings := preload("res://settings.gd")
const Actor := preload("res://actor.gd")  # the line-of-sight rule (line_hit), LOS-2
const Skills := preload("res://skills.gd")
const Glyph := preload("res://glyph.gd")  # GY-1
const Mods := preload("res://mods.gd")  # WP-4

# Rule constants come from constants.json (Content.value): guesses are tracked there, not here.
var run_speed: float = Content.knob("run_speed") * Game.SCALE:  # spec: follows its knob (body.gd reknob) until other code sets it
	set(v):
		run_speed = v
		knob_own("run_speed", v)


func _knob_defaults() -> Dictionary:
	return {run_speed = ["run_speed", Game.SCALE]}

var controller = null  # what drives this character: LocalInput (local_input.gd), later PartyAI / Remote (C-0)
static var _rules_logged := false  # LD-1: the skill-rule counts are logged once per session
var emote := ""  # E-3/E-4: the emote clip while sitting is true ("sit", "kneel", "cheer", "wave", "bow", "laugh", "dance"); "" = none
const EMOTES := ["sit", "kneel", "cheer", "wave", "bow", "laugh", "dance"]  # E-1/E-3/E-4: the poses start_emote takes
const EMOTE_ONCE := ["cheer", "wave", "bow", "laugh"]  # E-3/E-4: these play once, then you stand by yourself (dance loops)
var _emote_s := 0.0  # seconds the emote has played: a one-shot ends at the emote_once_seconds knob
var _turn_held := 0.0  # seconds the turn key has been held (M05 ramp)
var body_radius := 0.0  # PJ-1b: your body's cylinder radius (body_sizes.json); 0 = a human's (actor.gd HUMAN_RADIUS)
var mount = null  # the mounts module's node (modules/mounts/mount.gd), set by its mount_attach hook (docs/MOUNTS.md)
var _dead := false
# The bow's damage, attack interval, range and arrow flight time come from the equipped weapon (weapon(), items.json).
# Levels + attributes (progression.json). XP and attribute ranks live in Game, so they survive zoning; level is derived.
static var ATTRS: Array:  # the profession's attributes, primary first, English names from the user's files (Content)
	get: return Content.attributes(Game.profession()) + (Content.attributes(Game.secondary()).slice(1) if Game.secondary() else [])  # SEC-1: the secondary's, less its primary attribute
var level := level_for(Game.me.xp)
var dp_free := false  # DP-1: this map gives no death penalty (the core's maps; main.gd)
var _since_res := 1e9  # DP-1: game seconds since the last resurrection (no penalty for dying again within the grace)
var armor: int:  # AR-1: the average of the five worn pieces (skill damage and the panel); basic attacks use hit_armor()
	get: return effects.armor_after(roundi(range(ARMOR_SLOTS.size()).reduce(func(t, i): return t + pieces()[ARMOR_SLOTS[i]] + Insignias.piece_armor(self, i), 0) / float(ARMOR_SLOTS.size()))  # RN-2
		+ offhand_armor())  # DS-3, CR-1; WP-3 a shield adds to the whole rating
const STARTER_ARMOR := {head = "armor_head", chest = "armor_chest", hands = "armor_hands", legs = "armor_legs",
	feet = "armor_feet"}  # an unworn slot: its base armor piece (items.json), as an empty weapon slot is the starter weapon
# AR-5 (wiki "Basic armor" table): each piece's own part of that: profession -> slot -> [energy, recovery pips, health]
# (casters: chest and gloves +5, leggings and boots +1 recovery; ranger chest +5, leggings +1; assassin chest +5,
# leggings and boots +1; paragon chest and gloves +5; dervish chest +25 health, gloves +5, leggings and boots +1). The
# pieces sum to the suit's armor_energy_max_pN and armor_energy_pips_pN knobs (heroes, with no pieces, keep the whole suit's).
const BASIC_PIECE := {
	2: {chest = [5, 0, 0], legs = [0, 1, 0]},
	3: {chest = [5, 0, 0], hands = [5, 0, 0], legs = [0, 1, 0], feet = [0, 1, 0]},
	4: {chest = [5, 0, 0], hands = [5, 0, 0], legs = [0, 1, 0], feet = [0, 1, 0]},
	5: {chest = [5, 0, 0], hands = [5, 0, 0], legs = [0, 1, 0], feet = [0, 1, 0]},
	6: {chest = [5, 0, 0], hands = [5, 0, 0], legs = [0, 1, 0], feet = [0, 1, 0]},
	7: {chest = [5, 0, 0], legs = [0, 1, 0], feet = [0, 1, 0]},
	8: {chest = [5, 0, 0], hands = [5, 0, 0], legs = [0, 1, 0], feet = [0, 1, 0]},
	9: {chest = [5, 0, 0], hands = [5, 0, 0]},
	10: {chest = [0, 0, 25], hands = [5, 0, 0], legs = [0, 1, 0], feet = [0, 1, 0]},
}


static func basic_worn() -> Array:
	## AR-5: [energy, recovery pips, health] from the basic armor of the pieces you wear (a stand-in counts; a slot you
	## took the piece off of doesn't).
	var out := [0, 0, 0]
	var table: Dictionary = BASIC_PIECE.get(Game.profession(), {})
	for slot in table:
		if not worn(slot).is_empty():
			for k in 3:
				out[k] += int(table[slot][k])
	return out
var max_energy := 25.0
var energy := max_energy
var energy_pips := 3
var net_energy_pips := 0.0  # BS-1: the energy pips after upkeep, as last applied (the energy bar shows them)
var overcast := 0.0  # EX-1: max energy exhaustion skills have taken away for now (skills.gd overcast)


var _hidden_energy := 0.0  # WS-5: energy a lower-energy equip took off, given back when the energy equipment returns


func refresh_energy_max(equip := false) -> void:
	## EN-1 profession pool and pips, plus PA-1 Energy Storage (profession 6: +3 max energy per rank); energy is kept
	## within the new maximum (an attribute change in town). WS-5 (wiki "Weapon swap", Energy: swapping down "hides"
	## energy foes can't destroy; swapping back brings it): an equipment change (equip true) moves current energy with
	## the maximum: a drop takes it off (into _hidden_energy), a rise gives back what was hidden (no more).
	var bw := basic_worn()  # AR-5: the worn pieces' basic armor, not the whole suit's
	var en := [Content.knob("energy_base") + bw[0], mini(Content.knob_min1("energy_pips_cap"), int(Content.knob("energy_base_pips")) + bw[1])]
	var was := max_energy
	max_energy = dp_scaled(en[0] + Skills.ENERGY_STORAGE * Skills.primary_rank(self, 6) + offhand_energy() + Mods.max_energy(self)) \
		+ morale_bonus(en[0] + Skills.ENERGY_STORAGE * Skills.primary_rank(self, 6)) + preload("res://runes.gd").energy() + Insignias.energy() + effects.energy_max_bonus()  # DP-1 death penalty too; WP-3 focus; MO-1 base + Energy Storage only; EM-1e
	energy_pips = en[1]
	if equip and max_energy < was:
		var off := minf(energy, was - max_energy)
		energy -= off
		_hidden_energy += off
		if off > 0.0:
			print("opengw items: max energy %.0f -> %.0f: %.0f energy hidden (%.0f in all)" % [was, max_energy, off, _hidden_energy])
	elif equip and max_energy > was and _hidden_energy > 0.0:
		var back := minf(_hidden_energy, max_energy - was)
		_hidden_energy -= back
		energy += back
		print("opengw items: max energy %.0f -> %.0f: %.0f hidden energy back (%.0f still hidden)" % [was, max_energy, back, _hidden_energy])
	energy = minf(energy, energy_cap())  # EX-1: less any overcast


static func energy_for(prof: int) -> Array:
	## EN-1: [max energy, regeneration pips] for a primary profession (pips capped at 10, CR-1); unknown: the Ranger's.
	var p: int = prof if Content.has_knob("armor_energy_max_p%d" % prof) else 2
	return [Content.knob("energy_base") + int(Content.knob("armor_energy_max_p%d" % p)), mini(Content.knob_min1("energy_pips_cap"), int(Content.knob("energy_base_pips")) + int(Content.knob("armor_energy_pips_p%d" % p)))]
# Skill bar: numbers from skills.json (Content.data), behaviour per id in use_skill / _finish_cast / _shoot.
var bar: Array = []  # skill ids in slots 1-8, 0 = empty slot (from Game.me.learned; set_slot in outposts)
var kit_bar = null  # the bar at the run's first start (bridge_node.gd _kit): each new run and act gets it back; goes through a portal by carry (runtime only, not saved)
var kit_learned = null  # the learned skills then, the same way (author: learned skills are per run)
var _recharge := {}  # skill id -> seconds left
var _casting := 0.0  # cast time left
var _after := 0.0  # aftercast left (AC-1): no skill or attack until it ends
var _queued := -1  # bar slot pressed during the aftercast, used when it ends
var active_set := -1  # UI-L12 (wiki "User interface", Weapon sets): the set last taken with F1-F4 (this session), or -1
var _queued_set := -1  # WS-2 (wiki "Weapon swap": queued like any other action): a weapon set pressed while busy
var _cast_id := 0  # skill being cast
var _steady := false  # GY-1: Glyph of Concentration: this cast can't be interrupted
var _cast_on = null  # its target (skill 411)
var _touch := -1  # TR-1: bar slot of a touch skill waiting until you reach its target (_touch_on)
var _touch_on = null
var _reach := 0.0  # UI-L2: the range _touch waits for (touch range, or casting range for a spell out of range)
var _close_last := 0
var _close_since := 0  # milestone: msec she last moved while closing in on a melee foe
var _next := 0  # bow attack skill waiting for the next arrow
var _swing := 0  # IR-2: the attack skill swing in its first half (a counter; an interrupt bumps it, so its hit is cancelled)
var _swing_id := 0  # IR-2: that attack skill's id while its hit is pending (0: none; -1: a basic attack, IR-3)
var _los_blocked := false  # LOS-2: the last ready shot had no clear line (walk closer, look again)
var pet = null  # actor.gd animal companion (skill 411), or null
var _chain := {}  # last attack chain step that landed: {target, combo, at (ms)}
var adrenaline := {}  # adrenal skill id -> strikes gained (constants.json adrenaline_*)
var _adr_idle := 0.0  # seconds since the last hit landed (adrenaline drains when out of the fight)
var foe = null  # targeted actor
var attacking := false
var _cooldown := 0.0
var _storage = preload("res://storage.gd").new()  # ST-1: shared storage (in towns and outposts)
signal charmed(animal)
signal picked(item)
signal talked(npc)
signal used_skill(id)  # QS-2: a skill used (quest use_skill objectives)
var _talk_to = null  # NPC we walk up to
var _edge_quiet := 0.0
var _traps := {}  # game y bucket -> PackedFloat32Array of walkable trapezoids (yt, yb, xtl, xtr, xbl, xbr)
const BUCKET := 512.0  # game units
var outpost := false  # outpost rules: no combat
var _target = null  # click-to-move destination (Vector3) or null
var _route = preload("res://nav.gd").Route.new()  # walks to _target along the pathing


func energy_cap() -> float:
	## EX-1: the energy you can have now: your maximum less any overcast (never below 0).
	return maxf(max_energy + Mods.energy_now(self) + preload("res://bundle.gd").max_energy(self) - overcast, 0.0)  # WP-4d: energy while ... (inscriptions); BU-1 held


func _init() -> void:
	max_health = base_health_now()
	health = max_health
	vit = Game.me.vit  # the saved character's store
	weapon_type = "unarmed"  # swing_kind with no weapon


func _ready() -> void:
	for id in Game.me.morale_spent:  # MO-4: still spent from an earlier explorable (an outpost clears the list)
		_recharge[int(id)] = preload("res://generic_skill.gd").MORALE_SPENT
	add_child(effects)
	migrate_slot_upgrades()  # RN-5: a save's slot upgrades onto the worn pieces (nothing dropped)
	sync_upgrades()
	refresh_energy_max()  # EN-1, PA-1
	energy = max_energy
	if not _rules_logged:  # LD-1: these walk the whole skill table (60-120 ms): once per session, not per zone
		_rules_logged = true
		print("opengw combat: adrenaline %d points per hit (GUESS, unsourced: AD-1); costs in the skill table's points, shown as ceil(points/25) strikes" % points_per_hit())
		print("opengw skills: %d approximate buffs go on an ally (the skill table's target byte 3, inferred: AB-1)" % Generic.ally_buff_count())
		print("opengw skills: approximate (from description), DS-1 rules from your skill text: %s" % str(preload("res://desc_rules.gd").counts()))
		print("opengw skills: DS-7 generic spells the description turns around (from description): %s" % str(Generic.heal_flips()))
		print("opengw skills: %d foe-targeted approximate buffs act on your foe instead (FT-1, from description)" % Generic.foe_buff_count())
	Hooks.ask("mount_attach", [self, ""])  # mounts module: sets self.mount
	var cs := CollisionShape3D.new()
	cs.shape = capsule()
	cs.position.y = unit_height() * 0.5
	add_child(cs)
	set_look(Game.me.look.get("sex", "male"), int(Game.me.look.get("head", 0)), int(Game.me.look.get("hair", 0)))
	add_to_group("player")  # the locally controlled one
	add_to_group("players")  # every player character: what foes aggro (actor.gd nearest_player)
	collision_layer = 4  # nothing stands on the player (nav.gd glide rays use layer 1)
	name = "Player"
	_storage.setup(self)
	add_child(_storage)
	print("opengw move: run speed %.0f units/s (constants.json run_speed)" % (run_speed / Game.SCALE))


func set_paths(p: PackedFloat32Array) -> void:
	for i in range(0, p.size(), 6):
		for k in range(floori(p[i + 1] / BUCKET), floori(p[i] / BUCKET) + 1):
			if not _traps.has(k):
				_traps[k] = PackedFloat32Array()
			_traps[k].append_array(p.slice(i, i + 6))
	print("opengw move: %d walkable trapezoids" % (p.size() / 6))


func walkable(pos: Vector3) -> bool:
	## True if pos lies on some pathing trapezoid (any plane; height ignored). No data = everything walkable.
	if _traps.is_empty():
		return true
	var x := pos.x / Game.SCALE
	var y := -pos.z / Game.SCALE  # game y, north (Game.to_ref)
	var t: PackedFloat32Array = _traps.get(floori(y / BUCKET), PackedFloat32Array())
	for i in range(0, t.size(), 6):
		if y <= t[i] and y >= t[i + 1]:
			var f := (y - t[i + 1]) / maxf(t[i] - t[i + 1], 0.001)
			if x >= lerpf(t[i + 4], t[i + 2], f) and x <= lerpf(t[i + 5], t[i + 3], f):
				return true
	return false


static func bend_speed(c: float) -> float:
	## MV-7 (exe 0x81b6d0, RULES.md; 0.01 = double at 0x948e80, max 1.0 at 0x93e1e0, min 0.33 = double at 0xa9b588): a keyboard move the pathing bends runs at cos(bend) + 0.01 of its speed, held to 0.33..1.
	return clampf(c + 0.01, Content.knob("move_bend_speed_min"), 1.0)


func intent() -> Dictionary:
	## The controller's request this frame; no controller = stand still.
	if controller:
		return controller.intent()
	Hooks.ask("idle_intent", [self])  # control_party: keep up with whoever you play
	return {fwd = 0.0, strafe = 0.0, turn = 0.0, look = false, view_yaw = rotation.y, auto_run = false, moving = false}


func walk_to(pos: Vector3) -> void:
	## Click-to-move (a controller asks).
	_target = pos
	attacking = false
	_loot_to = null  # LP-1: walking somewhere else drops the pick-up


var _loot_to = null  # LP-1: the drop you clicked (or pressed Space on): walk to it, then pick it up


func go_pick_up(d) -> void:
	## LP-1: pick up an item on the ground on purpose (a click on it, or Space on an item target): walk to it, then it
	## is picked up (the original's way). Walking over drops only picks them up with the walk-over option on.
	walk_to(d.global_position)
	_loot_to = d
	d.remove_meta("full_said")  # on purpose: a full bag says so again
	print("opengw loot: walking to %s" % d.label())
	following = null


var following = null  # TG-2: the ally Space follows; a movement key, a click or another target stops it


func call_target(and_attack := true) -> void:
	## TG-2 (CONTROLS.md): Ctrl+Space calls your target: the party attacks it, the HUD marks it, the log says so.
	## UI-L1 (wiki "Target", called targets): Ctrl+Space also attacks it; Shift+Ctrl+Space (call_target_only) only calls.
	if foe == null or not is_instance_valid(foe) or not foe.alive() or not foe.hostile:
		_notice("Target a foe to call it")
		return
	Game.called = foe
	print("opengw target: called %s%s" % [foe.display_name, " and attacking" if and_attack else ""])
	preload("res://chatlog.gd").post("call", "You call: %s %s" % ["attack" if and_attack else "target", foe.display_name])
	if and_attack:
		attack()


func clear_target() -> void:
	## UI-L1 (wiki "Target": a "Clear Target" hotkey, unbound by default): nothing selected; auto-attack stops.
	foe = null
	item_target = null
	attacking = false
	print("opengw target: cleared")


func call_skill(slot: int, only_call := false) -> void:
	## CS-1: Ctrl+click a bar slot: tell the party about that skill (engine wording): using it (on your target), how long
	## until it recharges, or what it is short of. UI-L1 (wiki "Target", how to call a target): a ready skill with a
	## target is then used, and a foe target is called; Shift+Ctrl+click (only_call) calls your foe target, nothing used.
	if only_call:
		call_target(false)
		return
	if slot >= bar.size() or int(bar[slot]) == 0:
		return
	var id: int = bar[slot]
	var sk: Dictionary = skill(id)
	var strikes := adrenaline_points(sk)
	var text := ""
	if _recharge.get(id, 0.0) > 0.0:
		text = "%s recharges in %d s" % [sk.name, ceili(_recharge[id])]
	elif strikes and adrenaline.get(id, 0) < strikes:
		text = "%s needs adrenaline (%d of %d strikes)" % [sk.name, strikes_of(adrenaline.get(id, 0)), strikes_of(strikes)]
	elif energy < skill_cost(id):
		text = "%s needs %d energy (I have %d)" % [sk.name, skill_cost(id), int(energy)]
	elif foe != null and is_instance_valid(foe) and foe.alive():
		text = "using %s on %s" % [sk.name, foe.display_name]
	else:
		text = "%s is ready" % sk.name
	print("opengw skills: call: %s" % text)
	preload("res://chatlog.gd").post("call", "You call: %s" % text)
	if text.begins_with("using "):
		if foe.hostile:
			Game.called = foe
		use_skill(slot)


func call_bar(which: String) -> void:
	## CS-2: Ctrl+click your health or energy bar: tell the party how much you have (engine wording).
	var text := "my %s is %d of %d" % [which, int(health if which == "health" else energy), int(max_health if which == "health" else max_energy)]
	print("opengw skills: call: %s" % text)
	preload("res://chatlog.gd").post("call", "You call: %s" % text)


func turn_around() -> void:
	## Instant 180 (cancels a skill being activated).
	rotation.y += PI
	_casting = 0.0
	preload("res://skillmon.gd").ended(self, "")  # CL-1: cancelled
	Glyph.cancelled(self)  # GY-1


static var tick_usec := 0  # tests: time spent in the player's _physics_process


func _physics_process(dt: float) -> void:
	_since_res += dt  # DP-1
	var t0 := Time.get_ticks_usec()
	_tick(dt)
	tick_usec += Time.get_ticks_usec() - t0


func _tick(dt: float) -> void:
	if Game.in_world:  # SL-2: not while the character select screen is up
		Game.me.played_s += dt  # CI-2: /age
	untouchable = maxf(untouchable - dt, 0.0)
	var want := intent()
	if _dead:
		return
	if following != null:  # TG-2: keep move_follow_gap behind; your own movement stops it
		if not is_instance_valid(following) or not following.alive() or want.get("moving", false):
			print("opengw target: stopped following")
			following = null
			_target = null
		else:
			if dist(following) <= Content.knob("move_follow_gap"):
				_target = null
			elif _target == null or (_target as Vector3).distance_to(following.global_position) > Content.knob("move_follow_arrive_m"):
				_target = following.global_position  # re-aim only when it has moved on (a new target re-plans the route)
	if _talk_to != null:
		if _talk_to.dist(self) < Content.knob("npc_talk_range"):
			var npc = _talk_to
			_target = null
			_talk_to = null  # before the signal: a listener may start the next talk
			if not Hooks.ask("npc_talk", [npc, self], false):  # a module may answer for this NPC (true: handled)
				talked.emit(npc)
		else:
			_target = _talk_to.global_position
	_cooldown -= dt
	if _after > 0.0:
		_after = maxf(_after - dt, 0.0)
		if _after <= 0.0 and _queued >= 0:
			var q := _queued
			_queued = -1
			print("opengw skills: aftercast over: starting the queued skill")
			use_skill(q)
	if _queued_set >= 0 and _casting <= 0.0 and _after <= 0.0:  # WS-2: the swap waits for the skill (and its aftercast)
		var k := _queued_set
		_queued_set = -1
		print("opengw items: weapon set %d: the skill is over: swapping" % (k + 1))
		use_weapon_set(k)
	var walk_over: bool = Settings.get_value("interface", "walk_over_pickup")  # LP-1: off = only drops you chose
	if _loot_to != null and not (is_instance_valid(_loot_to) and _loot_to.is_in_group("loot")):
		_loot_to = null  # gone (someone else's pick, or picked on the way)
	var pickup := Content.knob("loot_pickup_range")  # game units: walk this close to a drop to pick it up
	var walk_off := pickup * Content.knob("loot_walk_off_range_mult")
	for d in get_tree().get_nodes_in_group("loot"):
		var chosen: bool = d == _loot_to
		if dist(d) < pickup and (walk_over or chosen):
			if chosen:
				_loot_to = null
				_target = null  # there: stop on it
			if not d.free_for_you():  # LT-1: a henchman's drop
				if chosen or not d.get_meta("reserved_said", false):
					d.set_meta("reserved_said", true)
					_notice("Reserved for %s" % d.reserved.display_name)
					print("opengw loot: %s is reserved for %s" % [d.item if d.item else "%d gold" % d.amount, d.reserved.display_name])
			elif chosen or not d.get_meta("dropped_here", false):  # one you dropped: only on purpose
				pick_up(d)
		elif d.get_meta("dropped_here", false) and dist(d) > walk_off:
			d.set_meta("dropped_here", false)  # walked off: walking back over it picks it up again
	overcast = maxf(overcast - dt / Content.knob("energy_overcast_recovery_s"), 0.0)  # EX-1: 1 back per 3 s, alive or dead
	if not _dead:
		net_energy_pips = Generic.upkeep(self, energy, energy_pips + effects.energy_regen() + Mods.energy_pips(self), dt)  # UK-1: less upkeep; WP-4 weapon pips
		energy = clampf(energy + net_energy_pips / Content.knob("energy_pip_interval_s") * dt, 0.0, energy_cap())
	for k in _recharge:
		_recharge[k] = maxf(_recharge[k] - dt, 0.0)
		if _recharge[k] > 0.0 and adrenaline.get(k, 0) > 0:
			adrenaline[k] = 0  # AD-3: a recharging adrenal skill holds no adrenaline
	_adr_idle += dt
	if adrenaline.values().any(func(v): return v > 0) and _adr_idle > Content.knob("adrenaline_drain_after_s"):  # out of the fight: drains
		adrenaline.clear()
		print("opengw combat: adrenaline drained (no hits for %.0f s)" % _adr_idle)
	if effects.knocked_down():  # no moving, attacking or casting while down
		velocity.x = 0.0
		velocity.z = 0.0
		preload("res://nav.gd").glide(self, dt)  # stays on the ground
		return
	if _casting > 0.0:
		_casting -= dt
		if want.moving or _target != null:
			_casting = 0.0
			preload("res://skillmon.gd").ended(self, "")  # CL-1: cancelled by moving (no monitor state for it)
			print("opengw skills: %s interrupted by moving%s" % [skill(_cast_id).name, ", queued skill dropped" if _queued >= 0 else ""])
			_queued = -1  # UI-L2: as an interrupt (IR-1); the skill queue page doesn't say (GUESSES)
			Glyph.cancelled(self)  # GY-1
		elif _casting <= 0.0:
			_finish_cast(_cast_id)
			if _after <= 0.0 and _queued >= 0:  # UI-L2 (wiki "Skill queue"): no aftercast: the queued one starts now
				var q := _queued
				_queued = -1
				use_skill(q)
	if foe != null and is_instance_valid(foe) and foe != self and foe.hostile and not foe.alive() \
			and Settings.get_value("interface", "next_target"):
		_next_target()  # CB-1: Options > Interface; only the target (Space attacks), within weapon range
	if attacking and (foe == null or not foe.alive()):
		attacking = false
	if not attacking:
		_los_blocked = false
	if attacking:
		if not _swing_reach(weapon().range_inches * preload("res://skill_defs.gd").attack_reach(_next)):  # SK-P2: a bow skill's script may shorten its reach
			if _casting <= 0.0:  # UI-L2: walking would cancel the activation; the attack walks on once it is done
				if int(Content.knob("click_autorun")) == 1:
					_target = foe.global_position  # walk into range
				else:
					_target = null  # click_autorun off: hold position until in range
		else:
			if weapon().range_inches > Content.knob("combat_ranged_min_reach") and _attack_ready() and _casting <= 0.0:  # LOS-2: about to shoot
				_los_blocked = foe.dist(self) > Content.knob("ai_point_blank_range") and _blocked_to(foe)  # point blank: shoot (as AI-4)
				if _los_blocked:
					_cooldown = Content.knob("ai_los_retry_s")  # look again then, while walking closer
			if _los_blocked:
				_target = foe.global_position  # no clear shot from here: walk closer until there is one
			else:
				_target = null
				var d: Vector3 = foe.global_position - global_position
				rotation.y = atan2(-d.x, -d.z)
				if _attack_ready() and _casting <= 0.0 and not effects.cannot("attack"):  # no arrows while casting; CA-1
					_shoot(_next)
					_next = 0
	if _touch >= 0:  # TR-1: walking up to use a touch skill
		if foe != _touch_on or not is_instance_valid(foe) or foe.alive() == ("resurrect" in Skills.purpose(bar[_touch], [])):  # RV-T: a resurrect's target is dead
			_touch = -1
		elif Game.reaches(self, foe, _reach):
			var slot := _touch
			_touch = -1
			_target = null
			_route.clear()
			use_skill(slot)
		elif _target == null:  # the walk stopped short (walled off, no route): give up instead of retrying
			print("opengw skills: %s: can't reach %s" % [skill(bar[_touch]).name, foe.display_name])
			_notice("Can't reach the target", _touch)
			_touch = -1
		else:
			_target = foe.global_position
	var turn: float = want.turn
	var fwd: float = want.fwd
	var strafe: float = want.strafe
	if fwd or strafe or (turn and not want.auto_run):
		if _target != null or attacking:
			_target = null
			_talk_to = null
			_loot_to = null
			attacking = false
			_touch = -1
	if want.look and _target == null and not attacking:
		rotation.y = want.view_yaw
	_turn_held = _turn_held + dt if turn else 0.0
	var ramp := 1.0  # M05: turning while moving eases in over the first second
	if fwd or strafe:
		for st in Content.value("turn_ramp", [[0.5, 0.425], [0.75, 0.565], [1.0, 0.752]]):
			if _turn_held < float(st[0]):
				ramp = clampf(float(st[1]), 0.0, 100.0)
				break
	rotation.y += turn * ramp * Content.knob("turn_rate") * Settings.get_value("camera", "turn_rate") * dt
	var dir := (global_basis * Vector3(strafe * Content.knob("strafe_factor"), 0, -fwd)).limit_length(1.0)
	if fwd < 0.0:
		dir *= Content.knob("backward_factor")  # walking backwards, diagonals too
	if _target != null:
		var to: Vector3 = _target - global_position
		to.y = 0
		if to.length() < HEIGHT * Content.knob("move_arrive_height_frac"):
			_target = null
			_route.clear()
		else:
			var step: Vector3 = _route.steer(global_position, _target, dt, plane) - global_position
			plane = _route.plane
			step.y = 0
			if attacking and _route.pts.is_empty() and _route.gap > 0.0 and _route.gap <= Content.knob("move_attack_gap_cells") * preload("res://nav.gd").cell():
				dir = to.normalized()  # a foe standing just off the open grid: the last step into melee reach, straight at it
			elif Hooks.ask("blocked", [self, to.length(), dt], false):  # a module walking off the pathing: walled off just short of it: stop pushing
				print("opengw move: can't get closer, stopped %.1f m short (off the pathing)" % to.length())
				_target = null
				_talk_to = null
				_route.clear()
			elif _route.pts.is_empty() and _route.gap > 0.0 and Game.nav and not free_roam():  # the route ends short of an unreachable target:
				print("opengw move: can't get closer, stopped %.0f units short" % _route.gap)  # stop there (no straight
				_target = null  # walk off the end, which in a town left by its edge and zoned you out); once per click:
				_talk_to = null  # a talk-to would set the target again every frame
				_route.clear()
			else:
				dir = step.normalized() if step.length() > 0.01 else to.normalized()
				rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(dt * Content.knob("move_path_turn_rate"), 1.0))  # turn into the path, no snap
	dir = dir.limit_length(1.0) * effects.speed_mult()  # crippled: slower
	var move_mult: float = Hooks.ask("speed_mult", [self, dir, dt], 1.0)  # sprint module: faster while it costs energy
	dir *= move_mult
	var speed: float = run_speed * Hooks.ask("mount_mult", [self], 1.0)  # mounts module: its own hook, sprint answers speed_mult
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if _after > 0.0:  # UI-L2 (wiki "Aftercast"): no moving until the aftercast ends
		velocity.x = 0.0
		velocity.z = 0.0
	var routed: bool = _target != null and not _route.pts.is_empty()  # waypoints lie on the pathing already
	if dir and not routed and not free_roam() and walkable(global_position) and not walkable(global_position + velocity * dt * Content.knob("move_edge_lookahead")):
		# pathing edge: keep whichever axis of the move stays walkable (slide), else stop
		var vx := Vector3(velocity.x, 0, 0)
		var vz := Vector3(0, 0, velocity.z)
		var keep := Vector3.ZERO
		for v in ([vx, vz] if absf(vx.x) >= absf(vz.z) else [vz, vx]):  # larger axis first
			if v.length() > 0.01 and walkable(global_position + v * dt * Content.knob("move_edge_lookahead")):
				keep = v
				break
		if keep and _target == null:  # MV-7: a keyboard move bent by the pathing (the kept axis alone was cos of the bend)
			var full := Vector2(velocity.x, velocity.z).length()
			keep = keep.normalized() * full * bend_speed(keep.length() / full)
		velocity.x = keep.x
		velocity.z = keep.z
		if _edge_quiet <= 0.0:
			print("opengw move: %s at walkable edge, (%.0f, %.0f)" % ["sliding" if keep else "stopped",
				Game.to_ref(global_position).x, Game.to_ref(global_position).y])
		_edge_quiet = 1.0  # one log line per contact
	_edge_quiet -= dt
	if not Hooks.ask("move_step", [self, dt, routed], false):  # a module may walk anywhere; else the ground walk
		preload("res://nav.gd").glide(self, dt)
	if sitting:
		_emote_s += dt
		var why := "moved" if dir else "attack" if attacking else "cast" if _casting > 0.0 else "died" if _dead \
			else "mount" if Hooks.ask("mounted", [self, true], false) \
			else "done" if emote in EMOTE_ONCE and _emote_s >= Content.knob("emote_once_seconds") else ""
		if why:
			stand(why)


func sit() -> String:
	## E-1 (/sit): sit down where you stand; "" or why not.
	return start_emote("sit")


func start_emote(clip: String) -> String:
	## E-1/E-3/E-4: hold an emote (sit, kneel, dance: loops) or play it once (EMOTE_ONCE: you stand by yourself after
	## the emote_once_seconds knob); "" or why not; an id not in EMOTES is refused. Moving, fighting, casting,
	## mounting, a hit or death stands you up (as /sit).
	var why := "you're dead" if _dead else "you're mounted" if Hooks.ask("mounted", [self, true], false) \
		else "you're moving" if Vector2(velocity.x, velocity.z).length() > Content.knob("move_moving_speed_min") else "you're fighting" if attacking \
		else "you're casting" if _casting > 0.0 else ("no %s pose" % clip) if not clip in EMOTES else ""
	if why:
		print("opengw move: can't %s: %s" % [clip, why])
		return why
	sitting = true
	emote = clip
	_emote_s = 0.0  # from its start, even if it played before
	_target = null
	preload("res://events.gd").emit("animate", self, {clip = clip})
	print("opengw move: sitting" if clip == "sit" else "opengw move: emote %s" % clip)
	return ""


func stand(why: String) -> void:
	## Up from a pose or emote; the animate fact says why ("done": a one-shot emote ended by itself).
	sitting = false
	emote = ""
	preload("res://events.gd").emit("animate", self, {clip = "idle", why = why})
	print("opengw move: stood up (%s)" % why)


func set_foe(a) -> void:
	if a != following:
		following = null  # TG-2: another target stops following
	foe = a
	item_target = null
	_loot_to = null
	print("opengw target: %s (L%d, %d/%d hp) at %.0f units" % [a.display_name, a.level, a.health, a.max_health, dist(a)])


var item_target = null  # TG-1: an item on the ground picked with the nearest-item key (Space walks onto it)
var plane := 0  # pathing plane (nav_mesh.gd); set at spawn
var hostile := false  # TG-1: you as a target (F): read like an actor's (target frame, skill checks)
var display_name: String:  # TG-1: you as a target (F): the target frame and log name you as actors are named
	get: return Content.txt(Game.me.look.get("name", "")) if Game.me.look.get("name", "") else "You"


func _cands(group: String, keep: Callable, kind: String) -> Array:
	## TG-1 (parity batch 4): [score, node] per eligible node in group order; score = distance + class_weight x class +
	## facing_weight x angle off your heading (0..PI); eligible when score <= select_range. The class comes from the
	## target_class data table by kind (default 0 for all: the client's class mapping is not known).
	var cls: float = float(Content.value("target_class", {}).get(kind, 0))
	var cw := Content.knob("class_weight") * cls
	var fw := Content.knob("facing_weight")
	var rng := Content.knob("select_range")
	var out := []
	for a in get_tree().get_nodes_in_group(group):
		if a == self or not a.visible or not keep.call(a):
			continue
		var d: Vector3 = a.global_position - global_position
		var sc := dist(a) + cw + fw * absf(wrapf(atan2(-d.x, -d.z) - rotation.y, -PI, PI))
		if sc <= rng:
			out.append([sc, a])
	return out


func _in_reach(group: String, keep: Callable, kind := "foe") -> Array:
	## TG-1: the group's nodes that pass keep() and the score gate, lowest score first (earliest index wins a tie).
	var c := _cands(group, keep, kind)
	var idx := range(c.size())
	idx.sort_custom(func(i, j): return c[i][0] < c[j][0] or (c[i][0] == c[j][0] and i < j))
	return idx.map(func(i): return c[i][1])


var _visited: Array = []  # TG-1: the nodes this selector has stepped through, oldest first; one list per filter kind
var _visited_kind := ""


func _pick(group: String, keep: Callable, kind: String, step: int):
	## TG-1: step 0 = lowest score; 1 = lowest-score node not yet visited; -1 = highest-score unvisited; none left =
	## replay from the oldest visited. A changed filter kind clears the list; dead or gone nodes drop out of it.
	var c := _cands(group, keep, kind)
	if kind != _visited_kind:
		_visited.clear()
		_visited_kind = kind
	var live := c.map(func(x): return x[1])
	_visited = _visited.filter(func(n): return n in live)
	var best = null
	var bs := 0.0
	for x in c:
		var fresh: bool = not (x[1] in _visited)
		if step == 0:
			if best == null or x[0] < bs:
				best = x[1]; bs = x[0]
		elif fresh and (best == null or (x[0] <= bs if step > 0 else x[0] > bs)):
			best = x[1]; bs = x[0]
	if best == null and step != 0 and not _visited.is_empty():
		best = _visited[0]
	if best != null:
		_visited.erase(best)
		_visited.append(best)
	return best


func _no_target(what: String) -> void:
	print("opengw target: no %s in range" % what)
	_notice("No %s in range" % what)


func target_foe(step: int) -> void:
	## TG-1 (CONTROLS.md): step 1 = next foe (Tab), -1 = previous (Shift+Tab), 0 = the lowest-score foe (C), whatever is
	## targeted. Next/previous walk outward/inward by score through a visited list (see _pick).
	var f = _pick("actors", func(a): return a.hostile and a.alive(), "foe", step)
	if f == null:
		_no_target("foe")
		return
	set_foe(f)


func target_ally() -> void:
	## TG-1: the nearest ally, pet or NPC (V).
	var f = _pick("actors", func(a): return not a.hostile and a.alive(), "ally", 0)
	if f == null:
		_no_target("ally or NPC")
		return
	set_foe(f)


func target_self() -> void:
	## TG-1: yourself (F): the target frame shows you; Space does nothing with it.
	set_foe(self)


func target_item() -> void:
	## TG-1: the nearest item on the ground (;): the target frame names it, Space walks onto it (and picks it up).
	var near := _in_reach("loot", func(_d): return true, "item")
	if near.is_empty():
		_no_target("item")
		return
	foe = null
	attacking = false
	item_target = near[0]
	print("opengw target: item %s at %.0f units" % [item_target.label(), dist(item_target)])


func target_party() -> void:
	## TG-1: the party's target (T): the called one (TG-2), else the foe most party members are fighting.
	var c = Game.called
	if c != null and is_instance_valid(c) and c.alive() and c.hostile:
		set_foe(c)
		return
	var votes := {}
	for a in get_tree().get_nodes_in_group("party"):
		var f = a.get("foe")
		if a != self and f and is_instance_valid(f) and f.alive() and f.hostile:
			votes[f] = votes.get(f, 0) + 1
	if votes.is_empty():
		_no_target("party target")
		return
	set_foe(votes.keys().reduce(func(x, y): return x if votes[x] >= votes[y] else y))




func _swing_reach(reach: float) -> bool:
	## milestone: the swing's reach. A melee weapon closes in to the melee stand (as a melee foe does, milestone), not to the reach edge 3.6 m out; a foe she cannot get closer to (standing still half a second) is hit from the reach.
	var now := Time.get_ticks_msec()
	var fresh: bool = now - _close_last > 200  # first look of this approach
	_close_last = now
	if not Game.reaches(self, foe, reach):
		return false
	if reach > Content.knob("melee_event_reach") or Game.reaches(self, foe, Content.knob("melee_stand")):
		return true
	if fresh or _casting > 0.0 or Vector2(velocity.x, velocity.z).length() > Content.knob("move_moving_speed_min"):  # a cast stands her still: not a stall
		_close_since = now
	return now - _close_since > 500


func _next_target() -> void:
	## CB-1: your foe died: the nearest living foe within your weapon's range becomes the target (none: it stays).
	var reach: float = weapon().range_inches
	var near := _in_reach("actors", func(a): return a.hostile and a.alive() and a != foe and Game.reaches(self, a, reach))
	if near.is_empty():
		return
	print("opengw target: %s died, next foe" % foe.display_name)
	set_foe(near[0])


func target_nearest() -> void:
	var f = _pick("actors", func(a): return a.hostile and a.alive(), "foe", 0)
	if f:
		set_foe(f)


func talk(npc) -> void:
	_talk_to = npc
	attacking = false
	_loot_to = null


func attack() -> void:
	if preload("res://bundle.gd").holding(self) and foe and foe.alive() and foe.hostile:
		_notice("Your hands are full (drop the bundle to attack)")  # BU-1: no attacks while holding one
		print("opengw target: holding a bundle: no attack")
		return
	if foe == null and item_target and is_instance_valid(item_target) and item_target.is_in_group("loot"):
		go_pick_up(item_target)  # TG-1: Space on an item target walks to it and picks it up (LP-1)
		return
	if foe == self:
		return  # TG-1: yourself targeted: nothing to attack or talk to
	if foe and foe.alive() and not foe.hostile and (foe.is_in_group("party") or foe == pet):
		following = foe  # TG-2: Space on a party member or your pet follows it (NPCs: talk, below)
		attacking = false
		print("opengw target: following %s" % foe.display_name)
		return
	if foe and foe.alive() and foe.hostile and not outpost:
		Hooks.ask("dismount", [self, "attack"])
	if foe and foe.alive() and not foe.hostile:
		talk(foe)
	elif outpost:
		print("opengw zone: no combat in an outpost")
	elif foe and foe.alive():
		attacking = true
		print("opengw target: auto-attacking %s" % foe.display_name)


func grant_skills(ids: Array) -> void:
	## Learn skills; each goes into the first empty bar slot, if there is one.
	for id in ids.map(func(i): return int(i)):
		if not Game.me.learned.has(id) or id == 3:  # CAP-2: Signet of Capture: one entry per copy
			Game.me.learned.append(id)
		if bar.has(id):
			continue
		if Content.elite(id) and elite_on_bar() >= 0:
			print("opengw skills: learned %s (elite; not put on the bar: it has one)" % skill(id).name)
			continue  # EL-2: one elite per bar
		var slot := bar.find(0)
		if slot < 0 and bar.size() < 8:
			slot = bar.size()
			bar.append(0)
		if slot >= 0:
			bar[slot] = id
		print("opengw skills: learned %s (%s)" % [skill(id).name, "slot %d" % (slot + 1) if slot >= 0 else "bar full"])


const PET_MODES := ["attack", "guard", "heel"]  # PT-1: Attack also goes for foes on its own; Heel fights nothing


func set_pet_mode(mode: String) -> void:
	## PT-1 (party window): the animal companion's behaviour, kept with it (saved).
	if Game.me.pet == null or mode not in PET_MODES:
		return
	Game.me.pet.mode = mode
	print("opengw pet: %s set to %s" % [pet_name(), mode])


func release_pet() -> bool:
	## K panel "Release": let the animal companion go for good, in a town or outpost (the pet only follows you in
	## explorable zones). skill 411 works again: the way out after charming the wrong animal.
	if Game.me.pet == null:
		return false
	if not outpost:
		print("opengw pet: an animal companion can only be released in a town or outpost")
		return false
	if pet != null:
		pet.queue_free()
	pet = null
	print("opengw pet: released %s (id %s); skill 411 can take a new one" % [pet_name(), Game.me.pet.id])
	Game.me.pet = null
	return true


static func pet_name() -> String:
	var f: Array = Content.data("foes").filter(func(f): return Game.me.pet != null and f.id == Game.me.pet.id)
	return String(f[0].name) if f else "pet"


func swap_slots(a: int, b: int) -> bool:
	## SB-3: two bar slots trade places (a skill dragged onto another slot), in a town or outpost.
	if not outpost:
		print("opengw skills: skills can only be changed in a town or outpost")
		_notice("Skills can only be changed in a town or outpost")
		return false
	if a == b or a < 0 or b < 0 or a > 7 or b > 7:
		return false
	while bar.size() <= maxi(a, b):
		bar.append(0)
	var t: int = bar[a]
	bar[a] = bar[b]
	bar[b] = t
	print("opengw skills: slots %d and %d swapped (bar %s)" % [a + 1, b + 1, bar])
	return true


static func one_elite(ids: Array) -> Array:
	## EL-2: a bar with one elite: CAP-2 (wiki "Signet of Capture": on zoning "the game will drop any extra elites on the
	## left side of the skill bar") the rightmost stays, the others are emptied (0); on save load and on zoning (carry).
	var seen := false
	var out: Array = []
	for k in range(ids.size() - 1, -1, -1):
		var e: bool = int(ids[k]) != 0 and Content.elite(int(ids[k]))
		out.push_front(0 if e and seen else int(ids[k]))
		seen = seen or e
	return out


func elite_on_bar() -> int:
	## EL-2: the slot of the elite skill on your bar, -1 if none.
	return _elite_on(bar)


static func _elite_on(of: Array) -> int:
	for i in of.size():
		if of[i] and Content.elite(of[i]):
			return i
	return -1


func set_slot(slot: int, id: int, who = null, known = null) -> bool:
	## Skill bar editing (K panel): only in a town or outpost (wiki Skill bar). id 0 empties the slot; a skill already
	## on the bar moves. who: the bar's holder, you (null) or a hero of your party (spec: her bar from the same window); a skill
	## must be learned this run (or already on her bar; known: what counts mid-edit) and, hers, of her primary or secondary (T6's rule, author 12 Nov).
	var of: Array = bar if who == null else who.bar
	var learned: Array = Game.me.learned
	if known == null:
		known = learned if who == null else learned + of
	if not outpost:
		print("opengw skills: skills can only be changed in a town or outpost")
		return false
	if id != 0 and not known.has(id):
		print("opengw skills: %s is not learned" % skill(id).get("name", str(id)))
		return false
	if id != 0 and who != null and not Skills.profession_ok(who, skill(id)):
		print("opengw skills: %s is not of %s's professions" % [skill(id).get("name", str(id)), who.display_name])
		return false
	var e := _elite_on(of)
	if id != 0 and Content.elite(id) and e >= 0 and of[e] != id and e != slot:
		print("opengw skills: %s is elite and %s already is (one elite per bar)" % [skill(id).name, skill(of[e]).name])
		_notice("Only one elite skill fits on the bar")
		return false  # EL-2
	while of.size() <= slot:
		of.append(0)
	var old := of.find(id) if id != 0 else -1
	const SIGNET := 3  # CAP-2: Signet of Capture: each copy you have (learned once per copy) can go on the bar, up to three
	if id == SIGNET and of[slot] != SIGNET and of.count(SIGNET) < mini(int(Content.knob("skill_copies_bar_max")), learned.count(SIGNET)):
		old = -1  # another copy, not a move
	if old >= 0:
		of[old] = 0
	of[slot] = id
	print("opengw skills: slot %d = %s; bar %s" % [slot + 1, skill(id).name if id else "empty",
		of.map(func(i): return skill(i).name if i else "-")])
	return true


func _notice(text: String, slot := -1) -> void:
	## SK-1: why a skill didn't start, briefly above the skill bar; SB-1: that slot's border flashes red.
	preload("res://events.gd").emit("message", self, {text = text, slot = slot})  # the client shows it above the skill bar and flashes the slot


func skill_cost(id: int) -> int:
	## The energy a skill takes from you (SB-1: one expression for use_skill and the tooltip).
	return Skills.effective_energy(self, skill(id))  # formulas.json expertise: attacks, rituals and Ranger skills only (EX-1)


func weapon_fits(id: int, sk: Dictionary) -> bool:
	## WD-1: whether the weapon you hold can use this skill (use_skill's two weapon refusals); the skill bar dims it if not.
	if preload("res://skill_defs.gd").bow_ride(id) and weapon().get("weapon_type") != "bow":
		return false
	if Generic.kind(sk) == "attack" and int(sk.get("weapon_req", 0)) > 0:  # the skill table's weapon requirement (WB-1)
		return int(Skills.weapon_bits().get(String(weapon().get("weapon_type", "")), 0)) & int(sk.weapon_req) != 0
	return true


func use_skill(slot: int) -> void:
	if slot >= bar.size() or _dead:
		return
	if outpost:
		print("opengw zone: no skills in an outpost")
		_notice("No skills in a town or outpost", slot)
		return
	var id: int = bar[slot]
	if id == 0:
		return
	var sk: Dictionary = skill(id)
	if effects.knocked_down() and not Skills.usable_while_down(sk):  # KD-3: instant skills still work
		print("opengw skills: %s: knocked down" % sk.name)
		_notice("Knocked down", slot)
		return
	var cost := skill_cost(id)
	var strikes := adrenaline_points(sk)  # adrenal skill: adrenaline points, not energy (AD-1)
	var mid: bool = _casting > 0.0 and Skills.outside_queue(sk)  # UI-L2 (wiki "Activation time"): a shout or stance, now
	if (_after > 0.0 or _casting > 0.0) and not mid:  # AC-1; UI-L2 (wiki "Skill queue"): one queued skill, the newest
		_queued = slot
		print("opengw skills: %s queued (%s %.2f s left)" % [sk.name, "activation" if _casting > 0.0 else "aftercast", _casting if _casting > 0.0 else _after])
		return
	if _recharge.get(id, 0.0) > 0.0 or energy < cost or adrenaline.get(id, 0) < strikes:
		print("opengw skills: %s not ready (energy %d, recharge %.1f s%s)" % [sk.name, energy, _recharge.get(id, 0.0),
			", adrenaline %d/%d strikes" % [strikes_of(adrenaline.get(id, 0)), strikes_of(strikes)] if strikes else ""])
		_notice("Recharging" if _recharge.get(id, 0.0) > 0.0 else
			"Not enough adrenaline" if strikes else "Not enough energy", slot)
		return
	if preload("res://skill_defs.gd").bow_ride(id) and weapon().get("weapon_type") != "bow":
		print("opengw skills: %s needs a bow" % sk.name)
		_notice("Needs a bow", slot)
		return
	var cant := Generic.cannot_use(self, sk, foe)  # CA-1
	if cant:
		print("opengw skills: %s: %s" % [sk.name, cant])
		_notice(cant.capitalize(), slot)
		return
	if preload("res://well.gd").silenced(self, sk):  # NW-2: a well that keeps shouts and chants off
		print("opengw skills: %s: can't use shouts or chants here (a well)" % sk.name)
		_notice("Can't use that here", slot)
		return
	var gk := Generic.kind(sk)  # a skill with no hand-written effect: approximate, from the skill table
	if gk == "attack" and int(sk.get("weapon_req", 0)) > 0:  # the skill table's weapon requirement
		var bit := int(Skills.weapon_bits().get(String(weapon().get("weapon_type", "")), 0))  # WB-1
		if bit & int(sk.weapon_req) == 0:
			print("opengw skills: %s needs a different weapon (requirement %d, holding %s)" % [sk.name, sk.weapon_req, weapon().get("weapon_type")])
			_notice("Needs a different weapon", slot)
			return
	var chain := chain_why(sk) if gk == "attack" else ""
	if chain:
		_notice(chain, slot)
		return
	var aim := int(Content._ref("skills").get(str(id), {}).get("target", 0))  # the table's target byte (3/4 ally, 5 foe)
	var R: float = Content.range_in("casting", Content.value("party_ai", {}).get("cast_range", 1000))
	var other: bool = foe != null and is_instance_valid(foe) and foe != self and foe.alive()
	if effects.skill_type(id) == 15 and aim in [3, 4, 5] and other \
			and foe.dist(self) > R:  # UI-L2b (wiki "Range", "Skill queue"): a targeted shout out of range fails, no closing in
		print("opengw skills: %s: target out of range" % sk.name)
		_notice("Target is out of range", slot)
		return
	if (preload("res://skill_defs.gd").bow_ride(id) or gk == "attack") and preload("res://bundle.gd").holding(self):
		print("opengw skills: %s: your hands are full (a bundle)" % sk.name)
		_notice("Your hands are full", slot)  # BU-1: no attack skills while holding a bundle
		return
	if preload("res://skill_defs.gd").bow_ride(id) or gk == "attack":
		if foe == null or not foe.alive() or not foe.hostile:
			print("opengw skills: %s needs a foe" % sk.name)
			_notice("Target a foe first", slot)
			return
		if not _swing_reach(weapon().range_inches):  # as in the original game: you close in, the skill fires with the next attack
			print("opengw skills: %s: closing in on %s" % [sk.name, foe.display_name])
		attacking = true
		_next = id  # fires with the next attack (respects the attack interval)
	elif (gk == "hex" or gk == "foe" or (gk == "spell" and not Generic.heals(sk) and not "resurrect" in Skills.purpose(id, []) and effects.skill_type(id) != Generic.TRAP_TYPE)) and (foe == null or not foe.alive() or not foe.hostile):  # RG-1; TR-5: a trap needs no target
		print("opengw skills: %s needs a foe" % sk.name)
		_notice("Target a foe first", slot)
		return
	elif (gk == "hex" or gk == "foe" or (gk == "spell" and not Generic.heals(sk) and not "resurrect" in Skills.purpose(id, []) and effects.skill_type(id) != Generic.TRAP_TYPE)) and foe.dist(self) > Content.range_in("casting", Content.value("party_ai", {}).get("cast_range", 1000)):
		_walk_in(slot, R, sk)  # UI-L2 (wiki "Range", "Skill queue"): it queues; you walk at the foe and it starts once in range
		return
	elif aim in [3, 4] and other and not foe.hostile and foe.dist(self) > R:
		_walk_in(slot, R, sk)  # UI-L2b: the same for a skill aimed at a selected ally (a heal on a party member)
		return
	elif not preload("res://skill_defs.gd").refusal(id, self).is_empty():
		var why: Array = preload("res://skill_defs.gd").refusal(id, self)  # a script skill's own refusal: [log line, notice]
		print("opengw skills: %s" % why[0])
		_notice(why[1], slot)
		return
	elif gk == "minion" and preload("res://minion.gd").refusal(self, sk):
		var why: String = preload("res://minion.gd").refusal(self, sk)  # MN-4: no corpse, or at your minion cap
		print("opengw skills: %s: %s" % [sk.name, why.to_lower()])
		_notice(why, slot)
		return
	elif Content.touch(id) and foe != null and foe != self and is_instance_valid(foe) \
			and not Game.reaches(self, foe, Content.range_in("touch", 144.0)):  # TR-1: a touch skill starts in touch range
		_touch = slot
		_touch_on = foe
		_reach = Content.range_in("touch", 144.0)
		_target = foe.global_position  # walk up to it (_physics_process uses it once in reach)
		print("opengw skills: %s: closing in on %s (touch)" % [sk.name, foe.display_name])
		return
	elif not mid:
		_casting = float(sk.activation_time) if sk.get("activation_time") != null else 0.0
		_steady = Glyph.steady(self, sk)  # GY-1 Concentration: unaffected by dazed, can't be interrupted
		if Generic.is_spell(sk) and not _steady:
			_casting *= effects.cast_mult()  # CR-1 dazed
		if effects.skill_type(id) == Skills.SIGNET_TYPE:
			_casting *= effects.signet_mult()  # EL-2: Rust
		_casting *= Skills.cast_mult(self, sk, foe)  # PA-1 Fast Casting; EM-1 the target's ("Help!", Accelerated Growth)
		_casting *= Content.knob("skill_halved_cast_mult") if Mods.halves_cast(self, sk) else 1.0  # WP-4
		_casting = Glyph.cast_time(self, sk, _casting)  # GY-1 Sacrifice, Essence
		_casting = preload("res://cost_mod.gd").cast_time(self, sk, _casting)  # SC-1 #24 Jaundiced Gaze
		_cast_id = id
		_cast_on = foe
		preload("res://skillmon.gd").started(self, id, _casting)  # CL-1 skill monitor
		preload("res://actor.gd").skill_aggro(self, foe, _casting)  # AG-2: a cast on a foe aggroes it
		if _casting > 0.0:
			_target = null  # UI-L2: a skill takes over from a click-move (wiki "Activation time": it overwrites queued movement)
			_route.clear()
		preload("res://skill_defs.gd").started(id, self, foe)  # a script skill reacts to the start (skill 411 angers its animal)
	Hooks.ask("dismount", [self, "skill"])  # SB-1: only once the skill starts (a refused one leaves you mounted)
	if strikes:
		adrenaline[id] = 0  # using it spends all of its adrenaline (SB-1: not on a refusal)
		for k in adrenaline:  # RULES.md: and every other adrenal skill loses one strike
			if k != id:
				adrenaline[k] = maxi(adrenaline[k] - points_per_hit(), 0)
	energy -= cost
	Generic.self_disable(self, id, Skills.rank(self, sk.get("attribute")))  # SC-6
	var oc := 0 if Glyph.no_overcast(self, sk) else preload("res://spirit.gd").extra_overcast(self, Skills.overcast(sk))  # GY-1 Glyph of Energy; NR-1 Equinox
	if oc > 0:  # EX-1: exhaustion, from the start of the activation
		overcast += oc
		energy = minf(energy, energy_cap())
		print("opengw skills: %s: exhaustion, %d overcast (max energy %.0f of %.0f)" % [sk.name, oc, energy_cap(), max_energy])
	Skills.sacrifice(self, sk)  # HS-1: its health cost, once it activates
	preload("res://events.gd").emit("cast_start", self, {skill_id = id, target = foe})  # FX-2
	preload("res://generic_skill.gd").used_skill(self, id)  # PR-1: a "next time you use a ..." charge
	_recharge[id] = float(sk.recharge_time) if sk.recharge_time != null else 0.0  # skill 411 has none
	_recharge[id] = Skills.fast_recharge(self, sk, _recharge[id])  # PA-1 Fast Casting
	_recharge[id] = Generic.near_spirit_recharge(self, sk, _recharge[id])  # RT-2 Ghostly Haste
	Generic.next_attr_start(self, sk)  # RT-2b Ritual Lord
	_recharge[id] = Glyph.recharge(self, sk, _recharge[id], Content.knob("skill_halved_recharge_mult") if Mods.halves_recharge(self, sk) else 1.0)  # GY-1 Renewal, Sacrifice, Swiftness; WP-4 halving; RC-1 cap
	_recharge[id] = preload("res://cost_mod.gd").recharge(self, sk, _recharge[id])  # SC-1 #24 Soul Twisting
	_recharge[id] = preload("res://generic_skill.gd").next_recharge(self, id, _recharge[id])  # NT-1
	_recharge[id] = preload("res://generic_skill.gd").morale_lock(self, id, _recharge[id])  # MO-4
	Glyph.cast_start(self, sk)  # GY-1: the glyph is in use (or spent, or ended by a non-spell)
	preload("res://cost_mod.gd").cast_start(self, sk)  # SC-1 #24: uses spent
	Generic.attuned_use(self, sk)  # TG-3: attunements
	var tt := int(sk.get("target_type", 0))  # TG-2: a skill that targets a foe (5) or an ally (3), and that target
	effects.on_action(["skill", "id:%d" % id] + (["spell"] if Generic.is_spell(sk) else []) + (["attack"] if preload("res://skill_defs.gd").bow_ride(id) or gk == "attack" else [])
		+ (["skill_foe"] if tt == 5 else (["skill_ally"] if tt == 3 else [])) + (["ally_attr:" + Content.txt(sk.get("attribute", "")).to_lower()] if tt == 3 and sk.get("attribute") != null else []) + Generic.use_kinds(sk), foe if tt == 5 else (Generic.ally_for(self, foe) if tt in Generic.ALLY_TARGETS else null))  # TG-1: once per skill (an attack skill is its attack too); TG-5 B
	used_skill.emit(id)  # QS-2
	Mods.attr_roll(self, sk)  # WP-4d: the item's attribute +1 for this skill, by chance
	if tt == 5 and foe != null and is_instance_valid(foe) and foe.get("effects") != null and int(sk.get("profession", 0)) == 5 and not Generic.kind(sk) in ["hex"]:
		foe.effects.on_action(["mesmer_target"], self)  # TG-5 H: Mind Wrack ("the target of any of your non-hex Mesmer skills")
	print("opengw skills: %s used (-%d energy, %.0f s recharge, %s %d -> %s)%s" % [sk.name, cost, _recharge[id],
		sk.attribute if sk.attribute else "no attribute", combat_rank(sk.attribute), "/".join(range(sk.scaling.size()).map(func(i): return str(scaled(sk, i)))) if sk.get("scaling") else "no scaling",
		" [approximate: %s]" % ("heal" if gk == "spell" and Generic.heals(sk) else gk) if gk else ""])
	if mid:
		Skills.finish(self, id, foe)  # UI-L2: a shout or stance mid-activation; the activation runs on
	elif gk and gk != "attack" and _casting <= 0.0:
		_finish_cast(id)  # instant


func _walk_in(slot: int, reach: float, sk: Dictionary) -> void:
	## UI-L2: the skill waits (_touch) while you walk at the target; _physics_process uses it once within reach.
	_touch = slot
	_touch_on = foe
	_reach = reach
	_target = foe.global_position
	print("opengw skills: %s: closing in on %s (out of range)" % [sk.name, foe.display_name])


func clear_queue() -> bool:
	## UI-L2: drop every queued action: the queued skill (aftercast/activation) and a skill walking to its target.
	## True if anything was queued. The one entry point for clearing the queue (WS-3: Esc; queued actions go here).
	var had: bool = _queued >= 0 or _touch >= 0 or _queued_set >= 0
	if _queued_set >= 0:
		print("opengw items: weapon set %d: queued swap cleared" % (_queued_set + 1))  # WS-3
	_queued = -1
	_queued_set = -1  # WS-2's queued weapon swap
	if _touch >= 0:
		_touch = -1
		_target = null
		_route.clear()
	return had


func _finish_cast(id: int) -> void:
	preload("res://skillmon.gd").ended(self, "completed")  # CL-1
	Glyph.before_finish(self, skill(id), _cast_on)  # GY-1 Immolation, Restoration
	Skills.finish(self, id, _cast_on)  # the one resolver (skills.gd), same as allies
	Generic.next_attr_end(self, id)  # RT-2b: Ritual Lord's boost goes with that skill
	Glyph.after_finish(self, skill(id), _cast_on)  # GY-1: the charge is used (GY-2: not on a target that died)
	effects.on_action(["skill_done"])  # GP-2 Panic: "successfully uses a skill" (the use completed)
	Generic.auspicious_after(self, id)  # EM-2e
	set_meta("attr_plus", "")  # WP-4d
	_after = Skills.aftercast(skill(id))
	_cooldown = maxf(_cooldown, _after)  # no attack during it either

func chain_mark(t) -> String:
	## UM-1b (wiki "User interface", Target display; "Dagger attack"): the chain step that last landed on t, shown on
	## your target frame to you only, while the chain is open (combo_window_s): "lead", "off-hand", "dual" or "".
	if t == null or _chain.get("target") != t or preload("res://actor.gd").game_s() - float(_chain.get("at", -INF)) >= float(Content.knob("combo_window_s")):  # RV-9b: game seconds
		return ""
	return {1: "lead", 2: "off-hand", 3: "dual"}.get(int(_chain.get("combo", 0)), "")


func chain_why(sk: Dictionary, quiet := false) -> String:
	## Assassin chains (skill table combo_req): an off-hand needs a lead attack on this target first (bit 2), a dual
	## attack an off-hand (bit 4), within constants.json combo_window_s. Other requirement bits: treated as met.
	## "" when it may start, else the notice (SB-1).
	var req := int(sk.get("combo_req", 0))
	var need := 1 if req & 2 else (2 if req & 4 else 0)
	if need == 0:
		return ""
	var fresh: bool = _chain.get("target") == foe and preload("res://actor.gd").game_s() - float(_chain.get("at", -INF)) < float(Content.knob("combo_window_s"))  # RV-9b
	if fresh and int(_chain.get("combo", 0)) == need:
		return ""
	if not quiet:  # UI-L6: the skill bar asks every frame
		print("opengw skills: %s needs %s on this target first" % [sk.name, "a lead attack" if need == 1 else "an off-hand attack"])
	return "Needs a lead attack first" if need == 1 else "Needs an off-hand attack first"


func interrupt(why: String, real := true) -> void:
	if real and (_casting > 0.0 or _swing_id) and Generic.shield_interrupt(self, why):
		return  # EM-2f Mantra of Concentration
	## IR-1 (wiki "Interrupt"): the skill being used ends; its recharge (started when it began) runs on, so it can't be
	## used again until recharged; any queued skill is un-queued. Its energy and adrenaline stay spent (the page doesn't
	## say: a GAP). real = false: a knockdown or the like stops it, which isn't an interrupt (RV-4: Concentration can't
	## prevent it).
	if real and preload("res://bundle.gd").steady(self):
		print("opengw skills: you can't be interrupted (%s): Tranquil Was Tanasen" % why)
		return
	if real and _casting > 0.0 and get_meta("nx_steady", -1) == _cast_id:  # NX-2: Song of Concentration (any skill)
		print("opengw skills: %s can't be interrupted (%s): its next-skill charge" % [skill(_cast_id).name, why])
		return
	if real and _casting > 0.0 and Generic.pay_steady(self):
		return  # TG-5 E: Mantra of Resolve / Pious Concentration paid for it
	if real and _casting > 0.0 and _steady and Generic.is_spell(skill(_cast_id)):
		print("opengw skills: %s can't be interrupted (%s): Glyph of Concentration" % [skill(_cast_id).name, why])
		return
	if _casting > 0.0 and real and not effects.boosts.get("interrupt_recharge", {}).is_empty() and Generic.is_spell(skill(_cast_id)):
		_recharge[_cast_id] = 0.0  # EM-2 Persistence of Memory: "that spell is instantly recharged"
		print("opengw skills: %s recharged at once (Persistence of Memory)" % skill(_cast_id).name)
	var hit_skill: bool = _casting > 0.0 or _swing_id > 0
	if real and (_casting > 0.0 or _swing_id):
		effects.on_action(["interrupted"] + (["skill_interrupted"] if hit_skill else []))  # HX-2c Frustration
	if _casting > 0.0:
		_casting = 0.0
		Glyph.cancelled(self)  # GY-1
		preload("res://skillmon.gd").ended(self, "interrupted")  # CL-1
		print("opengw skills: %s interrupted (%s), recharging %.0f s%s" % [skill(_cast_id).name, why, _recharge.get(_cast_id, 0.0),
			", queued skill dropped" if _queued >= 0 else ""])
		_queued = -1
	if _swing_id:  # IR-2 (wiki "Interrupt": all attacks; "Attack skill": the attack occurs halfway): its hit is cancelled
		print("opengw skills: %s interrupted (%s) before it hit%s%s" % [skill(_swing_id).name if _swing_id > 0 else "your attack", why,
			", recharging %.0f s" % _recharge.get(_swing_id, 0.0) if _swing_id > 0 else "", ", queued skill dropped" if _queued >= 0 else ""])
		_swing += 1
		_swing_id = 0
		_queued = -1
	_next = 0


func _attack_ready() -> bool:
	## The next attack can start: the attack time is over, or AS-2 (wiki "Attack speed": "The second half of that
	## duration can be bypassed by activating an attack skill with an activation time") an attack skill with an
	## activation time waits only for the current attack's hit (IR-3: halfway), not its second half.
	if _cooldown <= 0.0:
		return true
	if not _next or _swing_id != 0:
		return false
	var act = skill(_next).get("activation_time")
	return act != null and float(act) > 0.0


func casting_spell() -> bool:
	## IR-1: using a spell right now (dazed interrupts it when applied).
	return _casting > 0.0 and Generic.is_spell(skill(_cast_id))


static func points_per_hit() -> int:
	return Skills.points_per_hit()


static func adrenaline_points(sk: Dictionary) -> int:
	return Skills.adrenaline_points(sk)


static func strikes_of(points: int) -> int:
	return Skills.strikes_of(points)


func gain_adrenaline(points := -1) -> void:
	## A hit landed, or damage taken (points given, RULES.md): every adrenal skill on the bar gains points, up to its cost.
	if not effects.boosts.get("no_adrenaline", {}).is_empty():
		return  # EM-2d Soothing Images
	## AD-3 (RULES.md): one that is recharging gains none (an adrenal attack refills from its own hit only without a recharge).
	_adr_idle = 0.0
	for id in bar:
		var c := adrenaline_points(skill(id)) if id else 0
		if c > 0 and _recharge.get(id, 0.0) <= 0.0:
			adrenaline[id] = mini(adrenaline.get(id, 0) + Generic.adrenaline_gain(self, points if points >= 0 else points_per_hit()), c)  # TG-5 G


func _blocked_to(t: Node3D) -> bool:
	## LOS-2: whether your line to t is blocked (actor.gd line_hit, the foes' rule). Cast once when a ranged attack
	## is ready; logs when the answer changes.
	var hit: Dictionary = Actor.line_hit(self, t)
	var now := not hit.is_empty()
	if now != _los_blocked:
		print("opengw target: %s" % ("no clear shot at %s (%s), walking closer" % [t.display_name, Actor.blocker(hit)]) if now \
			else "clear shot at %s" % t.display_name)
	return now


func _shoot(attack_id := 0) -> void:
	var w := weapon()
	# RULES.md attack skills (AS-1): an activation replaces the weapon's attack time, both scaled by attack speed (DS-2),
	# and the skill's hit lands halfway through it
	var act_v = skill(attack_id).get("activation_time") if attack_id else null
	var act: float = float(act_v) if act_v != null else 0.0
	_cooldown = (act if act > 0.0 else w.attack_interval_s) * effects.attack_interval_mult()
	var t = foe
	if not attack_id:
		effects.on_action(["attack"])  # TG-1: "whenever target attacks" (an attack skill counted when used)
	_swing += 1  # IR-3 (wiki "Attack speed": attacks hit halfway through their duration window; "Attack skill" the same)
	var mine := _swing
	_swing_id = attack_id if attack_id else -1
	if float(w.arrow_flight_time_s) > 0.0:  # a shot: the bridge draws it from the start of the swing
		emit_swing_start(self, t, w.get("weapon_type"), float(w.arrow_flight_time_s), _cooldown * Content.knob("proj_launch_fraction") + float(w.arrow_flight_time_s))
	elif not attack_id:  # protocol notes: a melee swing's 0xA0 [4] goes at its start, the hit later
		emit_swing_start(self, t, "melee", 0.0, _cooldown * Content.knob("combat_hit_fraction_melee"))
	await get_tree().create_timer(_cooldown * (Content.knob("proj_launch_fraction") if float(w.arrow_flight_time_s) > 0.0 else Content.knob("combat_hit_fraction_melee")), false).timeout  # parity: a ranged attack launches at 0.5 of the action time
	if mine != _swing:
		return  # IR-2/IR-3: interrupted before the hit (interrupt() logged it)
	_swing_id = 0
	if _dead or effects.knocked_down() or not is_instance_valid(t) or not t.alive():
		print("opengw %s: %s doesn't land (%s)" % ["skills" if attack_id else "target", skill(attack_id).name if attack_id else "your attack",
			"down" if _dead or effects.knocked_down() else "target gone"])
		return
	if not attack_id and Generic.illusion_weapon(self, t):  # GP-2b: no hit or miss, a fixed amount instead, to each target
		for a in cleave_targets(t, w):
			Generic.illusion_weapon(self, a)
		return
	# FX-2: the attack starts (before the arrow is made): a subscriber may change the shot's numbers
	var atk_data := {attacker = self, target = t, skill_id = attack_id, bonus = 0, arrows = 1, flight_mult = 1.0, dmg_mult = 1.0, splash = 0, hit_mult = 1.0}
	preload("res://skill_defs.gd").attack_start(attack_id, self, atk_data)  # SK-P2: the attack skill's own script sets its shot's numbers (no script: nothing)
	preload("res://events.gd").emit("attack_start", self, atk_data)  # FX-2: the attacker only
	var atk_hit: float = float(atk_data.get("hit_mult", 1.0))  # SK-P2: a per-hit base factor, applied before the damage multiplier
	var atk_bonus: int = int(atk_data.get("bonus", 0))  # a flat damage for this attack
	var atk_arrows: int = int(atk_data.get("arrows", 1))  # how many arrows it flies
	var atk_flight: float = float(atk_data.get("flight_mult", 1.0))  # its flight-time multiplier
	var atk_dmg: float = float(atk_data.get("dmg_mult", 1.0))  # its damage multiplier
	var atk_splash: int = int(atk_data.get("splash", 0))  # how many foes next to the target it reaches too
	var bow: bool = w.get("weapon_type") == "bow"
	var mm := combat_rank(Generic.attack_attr(self, w.get("attribute")))  # the weapon's attribute (bows: Marksmanship; stand-ins: none); RT-1: Weapon of Mastery
	var strike := weapon_strike_level(level, mm)  # formulas.json strike_level_weapon
	# "+N damage" from attack skills and skill 432 is added after armor (formulas.json armor_ignoring)
	var bonus := scaled(skill(attack_id)) if Generic.kind(skill(attack_id)) == "attack" else 0  # SK-P2: a bow skill's bonus comes from its script (atk_bonus, below)
	if Generic.kind(skill(attack_id)) == "attack":
		bonus = Generic.desc_damage(skill(attack_id), bonus, combat_rank(skill(attack_id).get("attribute")), self, t)  # DS-1
	bonus += atk_bonus  # FX-2: what the attack_start subscriber added
	var fly: float = w.arrow_flight_time_s * (preload("res://spirit.gd").arrow_fly_mult(self) if bow else 1.0)  # NR-3 Favorable Winds
	if attack_id and preload("res://skill_defs.gd").rules(attack_id).get("arrow_fast", false):
		fly *= Content.knob("skill_fast_arrow_fly_mult")  # EM-1d Quick Shot: "an arrow that moves twice as fast"
	fly *= atk_flight  # FX-2: what the attack_start subscriber set
	var tag: String = skill(attack_id).name if attack_id else {"bow": "arrow", "melee": "strike", "hammer": "strike", "axe": "strike", "sword": "strike", "caster": "bolt",
		"daggers": "stab", "scythe": "swing", "spear": "spear"}.get(w.get("weapon_type"), "attack")
	var c: int = int(skill(attack_id).get("combo", 0)) if attack_id else 0
	if c > 0:  # an Assassin chain step lands on this target (skill table combo: 1 lead, 2 off-hand, 3 dual)
		_chain = {target = t, combo = c, at = preload("res://actor.gd").game_s()}  # RV-9b: game seconds
	var str_pen := Skills.strength_pen(self, skill(attack_id) if attack_id else {})  # PA-1 Strength
	for a in cleave_targets(t, w):  # scythe: up to cleave-1 more foes next to the target take a hit too
		# RV-4 (wiki "Scythe": every bonus and penalty per successful hit): its own blind, block and critical rolls
		var roll2: String = preload("res://combat.gd").roll_hit(self, a, attack_id, Content.txt(w.get("weapon_type", "")))  # FX-3
		if roll2 == "miss":
			print("opengw target: %s misses %s (blind)" % [tag, a.display_name])
			continue
		if roll2 == "blocked":
			print("opengw combat: %s blocks your %s" % [a.display_name, tag])
			continue
		var rq := preload("res://requirement.gd").weapon_mult(self, w)  # WP-2, as the main hit
		var h2: Array = weapon_hit(w.damage_min * rq, w.damage_max * rq, strike, a.armor_vs(a, _wtype(w), -1.0, attack_pen(w, str_pen, false)),  # as the main hit (RV-5b)
			effective_crit_chance(a, mm), float(w.get("crit_armor", Content.knob("combat_crit_armor_default"))))
		if h2[1]:
			print("opengw target: critical hit on %s" % a.display_name)
			Skills.on_crit(self, a)  # PA-1
		var d2: int = roundi(h2[0] * effects.damage_mult() * Mods.damage_mult(self, a)) + bonus  # weakness: the weapon part only (WA-1); WP-4
		print("opengw target: %s also hits %s for %d" % [tag, a.display_name, d2])
		Generic.attack_damage(a, d2, self)  # RD-1: an attack's damage
		Generic.attack_landed(a)  # TR-4
		Mods.on_hit(self, a)  # WP-4
	var hits := weapon_hits(w)
	if hits == 2 and w.has("double_strike"):
		print("opengw target: double strike")
	var forked: bool = attack_id and preload("res://skill_defs.gd").rules(attack_id).get("two_arrows", false) and not (effects.enchanted() or effects.hexed())  # EM-1d Forked Arrow
	var n: int = 2 if forked else hits  # a script's arrows count (atk_arrows, below) takes the second arrow
	n = maxi(n, atk_arrows)  # FX-2: what the attack_start subscriber set
	for k in n:  # skill 396: two arrows, 25% less each; Forked Arrow: two (one when enchanted or hexed)
		var pen := attack_pen(w, str_pen)  # the weapon's, PA-1 Strength's, WP-4's chance; MK-1b Judge's Insight
		var req := preload("res://requirement.gd").weapon_mult(self, w)  # WP-2: 1/3 of the stated damage when the requirement isn't met
		var wdt: String = preload("res://spirit.gd").hit_dtype(self, t, effects.attack_dtype() if effects.attack_dtype() != "" else _wtype(w), String(w.get("weapon_type", "")))  # NR-3
		var hit: Array = weapon_hit(w.damage_min * req, w.damage_max * req, strike, t.armor_vs(t, wdt, -1.0, pen),  # MK-1 Judge's Insight
			effective_crit_chance(t, mm), float(w.get("crit_armor", Content.knob("combat_crit_armor_default"))))  # formulas.json critical_hit_chance / _damage; PA-1 Critical Strikes; SW-1 scythe
		var base: int = hit[0]
		if hit[1]:
			print("opengw target: critical hit on %s" % t.display_name)
			Skills.on_crit(self, t)  # PA-1
		var dmg: int = maxi(0, roundi(roundi(base * atk_hit) * effects.damage_mult() * Mods.damage_mult(self, t) * atk_dmg) - effects.deal_less()) + bonus + preload("res://spirit.gd").hit_bonus(self, wdt, String(w.get("weapon_type", "")))  # NR-3  # weakness: the weapon part only (WA-1); WP-4 inscriptions; PS-1 Empathy
		var roll: String = preload("res://combat.gd").roll_hit(self, t, attack_id, Content.txt(w.get("weapon_type", "")))  # FX-3: blind; SN-1; DS-4; UB-1
		var missed := roll == "miss"
		var blocked: bool = roll == "blocked"
		print("opengw target: %s at %s (%.0f units)" % [tag, t.display_name, dist(t)])
		var aim: Vector3 = Flight.nudged(global_position, Actor.lead_point(t, fly)) if fly > 0.0 else t.global_position + Vector3.UP * Actor.chest_height(t)  # PJ-1: leads a moving target
		var land := func():
			if not is_instance_valid(t):
				return  # the target was removed while the arrow flew
			var dodged: bool = fly > 0.0 and t.alive() and not blocked and not missed and Actor.dodges(t, aim)  # PJ-1
			var frac0: float = float(t.health) / maxf(float(t.max_health), 1.0)  # SC-6 1b: the foe's Health as it lands
			preload("res://events.gd").emit("arrow_landing", self, {attacker = self, target = t, skill_id = attack_id, dodged = dodged, bow = bow})  # FX-2: before the damage (a bow's preparation burns here)
			if dodged:
				print("opengw combat: %s dodges your %s" % [t.display_name, tag])
				preload("res://chatlog.gd").post("combat", "%s dodges your %s" % [t.display_name, tag])
			elif t.alive() and blocked:
				print("opengw combat: %s blocks your %s" % [t.display_name, tag])
				if attack_id:  # DM-2: what the skill's "if this attack is blocked" clause gives
					Generic.on_blocked(self, skill(attack_id), t, combat_rank(skill(attack_id).get("attribute")))
			elif t.alive() and missed:
				print("opengw combat: %s misses %s (blind)" % [tag, t.display_name])
				preload("res://chatlog.gd").post("combat", "Your %s misses %s" % [tag, t.display_name])
			elif t.alive():
				gain_adrenaline(points_per_hit() * Mods.adrenaline_mult(self))  # WP-4: double, by chance
				var hit_app: int = Generic.begin_application()  # EF-2: this hit's writers share one application (one effect_start each)
				if Generic.kind(skill(attack_id)) == "attack":  # DS-1: the condition its description names (DS-2: energy, speed)
					Generic.hit_crit = hit[1]  # GC-4: "if you land a critical hit"
					Generic.desc_condition(self, skill(attack_id), t, combat_rank(skill(attack_id).get("attribute")))
					preload("res://skill_defs.gd").land(attack_id, self, t, combat_rank(skill(attack_id).get("attribute")))  # the record's landed-hit effects (the row's on_hit)
					Generic.hit_crit = false
					Generic.desc_extras(self, skill(attack_id), t, combat_rank(skill(attack_id).get("attribute")))
					Generic.end_application(hit_app)
					Generic.on_skill_hit(self, skill(attack_id), t, combat_rank(skill(attack_id).get("attribute")))  # SN-1
				else:
					Generic.end_application(hit_app)
				print("opengw %s: %s hits %s for %d (%s, armor %.0f)" % ["skills" if attack_id or bonus else "target", tag, t.display_name, dmg,
					_wtype(w) if _wtype(w) else "typeless", t.armor_vs(t, _wtype(w))])  # DT-1: the type and the armor it met
				preload("res://chatlog.gd").post("combat", "Your %s hits %s for %d" % [tag, t.display_name, dmg])
				Generic.attack_damage(t, dmg, self)  # RD-1: an attack's damage
				if atk_splash > 0:  # FX-2: the attack reaches this many foes next to the target too
					var n_splash := 0
					for a in get_tree().get_nodes_in_group("actors"):
						if n_splash >= atk_splash:
							break
						if a == t or not a.hostile or not a.alive() or a.dist(t) > Content.knob("adjacent_to_target"):
							continue
						Generic.attack_damage(a, dmg, self)  # RD-1: the splash is the same attack
						n_splash += 1
				effects.on_action((["hit", "bow"] if bow else ["hit"]) + (["hit_melee"] if float(w.get("range_inches", 0)) <= Content.knob("melee_event_reach") else []) + (["skill_hit"] if attack_id else []), t)  # TG-1: "whenever target hits with an attack"; NX-1: the target; MS-1; TG-5 B
				Generic.attack_landed(t)  # TR-4
				emit_attack_hit(self, t, attack_id, dmg, hit[1])  # FX-2: both sides
				Mods.on_hit(self, t)  # WP-4: life drain, energy on hit
			if t.alive() and (dodged or blocked or missed):  # MS-1: this attack failed to hit
				emit_attack_miss(self, t, attack_id, blocked)  # FX-2: both sides
				effects.on_action(["miss", "bow"] if bow else ["miss"], t)
			if attack_id and k == 0:  # SC-6 1b: what the skill does when it hits or misses (its own text)
				Generic.on_attack(self, attack_id, t, t.alive() and not dodged and not blocked and not missed, combat_rank(skill(attack_id).get("attribute")), frac0)
			if attack_id:
				Skills.wipe_adrenaline(self, attack_id)  # AD-4: after its own strike, hit or not
		launch(t, aim, fly, "arrow" if bow else "bolt", land)


func _immune(amount: int) -> bool:
	if amount > 0 and untouchable > 0.0 and not _dead:
		print("opengw death: untouchable (%.1f s left): %d damage ignored" % [untouchable, amount])
		return true
	return _dead or (Game.god and amount > 0)  # dev menu god mode


func _hit_stand(amount: int) -> void:
	if sitting and amount > 0:  # the hit itself stands you up (E-1; a lethal one too: you never respawn sitting)
		stand("hit" if health > amount else "died")


func _hit_note(by_skill: int, amount: int, loss: bool) -> void:
	if amount > 0 and not loss:
		preload("res://dmgmon.gd").note(by_skill)  # CL-1 damage monitor (yours)


func _gain_adrenaline_pct(pct: int) -> void:
	gain_adrenaline(pct)


func _die(_from: Node3D) -> void:
	_dead = true
	attacking = false
	_casting = 0.0
	preload("res://skillmon.gd").ended(self, "")  # CL-1: cancelled
	_after = 0.0
	_queued = -1
	_queued_set = -1  # WS-2
	_hidden_energy = 0.0  # foil RV-5: hidden energy is gone with a death (a zone change rebuilds the player)
	_next = 0
	_cast_id = 0
	energy = 0.0  # formulas.json death: all energy and adrenaline lost, no energy regen while dead
	adrenaline.clear()
	effects.clear_on_death()
	Generic.end_maintained(self)  # MT-1: what you maintained on others ends too
	print("opengw death: player dies")
	_death_penalty()
	Skills.soul_reaping(self)  # PA-1: you are a creature too (a hero necromancer gains)
	preload("res://events.gd").emit("death", self, {by = null})  # FX-2
	died.emit()


func nearest_walkable(at: Vector3) -> Vector3:
	## Closest point on the pathing to `at` (rings of 50 game units), dropped onto the ground by a ray. F-2 round 3: a point within one ring
	## step of the pathing takes the mesh's exact nearest point (nav.snap) first: a ring step threw a report 0-2 u off a slanted side 50 u
	## (146's stair head, rev out-fs3: 7743 -> 7693), and the client stands there. A point on a corner goes 1 u in.
	var p := at
	var step := float(Content.knob("move_nearest_walkable_step"))
	if not walkable(at) and Game.nav != null and Game.nav.mesh != null:
		var s: Vector3 = Game.nav.snap(at)
		var off := Vector2(s.x - at.x, s.z - at.z)
		if off.length() > 0.0 and off.length() < step * Game.SCALE:
			var c := s + Vector3(off.x, 0, off.y).normalized() * Game.SCALE  # 1 u on past the side: inside, not on its line
			if walkable(c):
				return _ground(c)
			if walkable(s):
				return _ground(s)
		elif off.length() == 0.0:  # on the mesh's edge or corner but just off walkable's floats (t5660's corner, rev out-f2sw-a1): 1 u in
			for i in 8:
				var c := at + Vector3(Game.SCALE, 0, 0).rotated(Vector3.UP, i * TAU / 8.0)
				if walkable(c):
					return _ground(c)
	for r in range(0, int(Content.knob("move_nearest_walkable_radius")), int(step)):
		var found := false
		for k in maxi(1, r / 25):
			var c := at + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * k / maxi(1, r / 25)) * Game.SCALE
			if walkable(c):
				p = c
				found = true
				break
		if found:
			break
	return _ground(p)


func _ground(p: Vector3) -> Vector3:
	## p dropped onto the ground by a ray (nearest_walkable's end).
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 50.0, p + Vector3.DOWN * 50.0, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position if hit else p) + Vector3.UP * 0.3


var untouchable := 0.0  # seconds left after a shrine respawn (formulas.json death: untouchable for 5 s)


func invulnerable() -> bool:
	return Game.god or untouchable > 0.0  # effects.gd: no degeneration either


func set_level(n: int) -> void:
	## Dev menu: this level now (1 to max_level). Up: the XP to reach it, as kills would give it (gain_xp). Down: XP,
	## level and health set back (attribute points may then be overspent; lower ranks in an outpost).
	n = clampi(n, 1, max_level())
	var need: int = Content.data("progression").levels[n].total_xp
	if n >= level:
		if need > Game.me.xp:
			gain_xp(need - Game.me.xp, "dev menu")
		return
	Game.me.xp = need
	level = n
	effects.level_health(base_health_now(), false)  # DS-8: keeps a skill's bonus
	print("opengw xp: level %d (dev menu), xp %d, max health %d, attribute points %d free" % [level, Game.me.xp, max_health,
		points_free(level)])


func revive(hp: int) -> void:
	_since_res = 0.0  # DP-1: the grace starts
	## A resurrection skill (an ally's PartyAI): back up where you fell.
	if not _dead:
		return
	_dead = false
	health = maxi(hp, 1)
	preload("res://events.gd").emit("hp", self, {hp = health, max = max_health, delta = health, by = null})
	print("opengw death: player resurrected (%d/%d)" % [health, max_health])


func respawn(at: Vector3) -> void:
	_since_res = 0.0  # DP-1: the grace starts
	untouchable = Content.knob("combat_untouchable_s")  # formulas.json death: back at the shrine, untouchable for 5 s
	global_position = at
	plane = Game.nav.plane_at(at) if Game.nav else 0
	reset_physics_interpolation()  # no smear from where you fell
	velocity = Vector3.ZERO
	health = max_health
	if pet:  # the animal companion comes back with you
		pet.global_position = at + Vector3(1, 0, 1)
		pet.revive(pet.max_health)
	energy = energy_cap()  # EX-1: overcast stays through death
	_dead = false
	sitting = false  # E-1: whatever killed you, you come back standing
	foe = null
	attacking = false
	for sid in effects.sources.keys():
		if sid is int:
			preload("res://events.gd").emit("effect_end", self, {skill_id = sid, early = true})  # FX-2: all of them end
	effects.sources.clear()
	effects.conditions.clear()
	adrenaline.clear()
	_target = null
	_talk_to = null
	if controller:
		controller.stop_autorun()
	_casting = 0.0
	preload("res://skillmon.gd").ended(self, "")  # CL-1: cancelled
	preload("res://events.gd").emit("spawn", self, {kind = "respawn"})


var body_state := {}  # modules' per-body state, keys prefixed by the module (vy, air ...): core never reads it


func free_roam() -> bool:
	## Walking off the pathing: on while a module answers move_step.
	return Hooks.has("move_step")


func set_look(sex: String, _head: int, _hair := 0) -> void:
	## The body's size for a sex (body_sizes.json; the look itself is the client's).
	body_radius = Actor.body_size(Actor.profession_body_key(Game.profession(), Game.base_sex(sex)))[0] * Content.knob("unit_scale")  # PJ-1b


static func unit_height() -> float:
	## The body's height with the unit_scale knob (a package's small or large units): collision and camera pivot follow it.
	return HEIGHT * Content.knob("unit_scale")


static func capsule() -> CapsuleShape3D:
	var cap := CapsuleShape3D.new()
	cap.radius = unit_height() * 0.2
	cap.height = unit_height()
	return cap


func carry() -> Dictionary:
	## State that goes with the player through a portal (Game.me.carry). Health and energy don't: game fills both on map load.
	var b: Array = one_elite(bar.duplicate())  # CAP-2: captures can leave several elites; zoning keeps the rightmost
	if b != bar:
		print("opengw skills: zoning drops extra elites: bar %s" % [b.map(func(i): return skill(i).name if i else "-")])
	return {bar = b, recharge = _recharge.duplicate(), kit_bar = kit_bar, kit_learned = kit_learned}


func apply(c: Dictionary) -> void:
	bar = c.bar
	_recharge = c.get("recharge", {})
	kit_bar = c.get("kit_bar")
	kit_learned = c.get("kit_learned")
	_target = c.get("target")


static func max_level() -> int:
	return Content.max_level()  # LV-2


static func level_for(xp: int) -> int:
	var l := 1
	var top := max_level()
	while l < top and xp >= Content.data("progression").levels[l + 1].total_xp:
		l += 1
	return l


static func skill_points_earned(xp: int) -> int:
	## SP-1: skill points for a character's xp: skill_points_per_level per level gained, and past the top level one per
	## xp_per_skill_point (rule constants with these defaults; a module may change them). Derived, not stored, so an
	## old save without the field has its points.
	var lv := level_for(xp)
	var n := (lv - 1) * int(Content.knob("skill_points_per_level"))
	var past := int(Content.knob("xp_per_skill_point"))
	if lv >= max_level() and past > 0:
		n += maxi(0, xp - int(Content.data("progression").levels[lv].total_xp)) / past
	return n


static func skill_points() -> int:
	## SP-1: unspent skill points.
	return skill_points_earned(Game.me.xp) - Game.me.skill_points_spent


static func rank(attr) -> int:
	return Game.me.attrs.get(attr, 0)  # null attribute (skill 396) = 0 (skills.gd rank for the player)


func combat_rank(attr) -> int:
	## CR-1: the rank a skill uses: yours with weakness's -1 (the panel and point costs keep rank()). This character's
	## own conditions (the "player" group is whoever you play: with control_party a hero's weakness leaked in).
	return maxi(0, rank(attr) + (effects.attr_penalty() if effects else 0)) + Glyph.attr_bonus(self, attr) + Mods.attr_plus(self, attr)  # RV-4: GY-1 elemental bonus; WP-4d


static func skill(id: int) -> Dictionary:
	return Skills.skill(id)


func scaled(sk: Dictionary, i := 0) -> int:
	return Skills.scaled_at(sk, combat_rank(sk.get("attribute")), i)


static func points_free(lvl: int) -> int:
	var spent := 0
	for a in ATTRS:
		spent += 0 if rank(a) == 0 else int(Content.data("progression").attribute_costs[rank(a) - 1].total)
	return int(Content.data("progression").levels[lvl].attribute_points) - spent


static func xp_for_kill(foe_level: int, char_level: int) -> int:
	## formulas.json xp_per_kill (wiki "Experience" table; single player, no party split): 100 at the same level, 120 at
	## +1, then +16 a level up to 280 (+11); 80 at -1, -16 a level down to 0 (-6). XP-3: was 100 + 16 x d above (4 short).
	if foe_level == 0:
		return int(Content.knob("xp_zero_level_coeff")) * (int(Content.knob("xp_zero_level_base")) - char_level) if char_level <= int(Content.knob("xp_zero_level_max_level")) else 0
	var d := foe_level - char_level
	return int(Content.knob("xp_kill_same_level")) if d == 0 else mini(int(Content.knob("xp_kill_cap")), int(Content.knob("xp_kill_up_base")) + int(Content.knob("xp_kill_up_step")) * d) if d > 0 else maxi(0, int(Content.knob("xp_kill_down_base")) + int(Content.knob("xp_kill_down_step")) * d)


func kill_share(xp: int) -> int:
	## XP-4 (wiki "Experience": kill XP depends on the number of nearby party members, its table halves it between two;
	## wiki "Henchman": henchmen take their share): your heroes and henchmen within compass range split it with you,
	## alike. Pets and mission allies aren't party members (wiki "Party"). GUESS (GUESSES.md): an even split past two,
	## rounded down; "nearby" as compass range from you; a dead member still counts.
	var reach := Content.range_in("compass_visibility", 5000.0)
	var n := 1
	for a in get_tree().get_nodes_in_group("party"):
		var ai = a.get_node_or_null("PartyAI")
		if ai != null and ai.kind in ["hero", "henchman"] and a.get("master") == self \
				and dist(a) <= reach:  # game units (ranges are in game inches)
			n += 1
	return xp / n


func pet_gain_xp(amount: int) -> void:
	## PX-1 (RULES.md "Pets"): your animal companion earns the XP you earn for a kill, double while it is below your
	## level, up to level 20; a level up gives it the companion's health and armor for that level (actor.gd make_pet).
	if pet == null or not is_instance_valid(pet) or not pet.alive() or not Game.me.pet is Dictionary:
		return
	var lv: Array = Content.data("progression").levels
	var p: Dictionary = Game.me.pet
	var old := int(p.level)
	var gain := amount * (int(Content.knob("pet_xp_below_level_mult")) if old < level else 1)
	p.xp = int(p.get("xp", lv[maxi(old, 1)].total_xp)) + gain
	var to := maxi(old, mini(level_for(p.xp), int(Content.knob("pet_max_level"))))
	print("opengw pet: +%d XP%s (total %d, L%d)" % [gain, " (double: below your level)" if old < level else "", p.xp, to])
	if to > old:
		p.level = to
		pet.level = to
		pet.max_health = to * int(Content.knob("combat_pet_health_per_level")) + int(Content.knob("combat_pet_health_base"))
		pet.health = mini(pet.health + int(Content.knob("pet_heal_per_level")) * (to - old), pet.max_health)
		pet.armor = to * int(Content.knob("combat_pet_armor_per_level")) + int(Content.knob("combat_pet_armor_base"))
		print("opengw pet: %s is now level %d (%d/%d hp, armor %d)" % [pet_name(), to, pet.health, pet.max_health, pet.armor])
		preload("res://chatlog.gd").post("xp", "Your animal companion is now level %d" % to)


static func morale_bonus(base: float) -> int:
	## MO-1 (wiki "Morale Boost"): +N% of base max health or energy (and Energy Storage's), not armor's or a weapon set's.
	return roundi(base * Game.me.vit.morale / 100.0)


func base_health_now() -> int:
	## Base max health at this level with the death penalty off and the morale boost on (DP-1, MO-1).
	var b: float = Content.data("progression").levels[level].base_health
	return maxi(1, scaled_health(b, vit) + preload("res://runes.gd").health() + Insignias.health() + basic_worn()[2])  # RN-1: runes aren't scaled by either; at least 1 (GUESSES); AR-5 the dervish chest


func set_rune(slot: int, key: String) -> bool:
	## RN-1 / RN-5: put a rune on the armor piece worn at slot ("" takes it off the piece); the piece carries it.
	return _set_piece_upgrade(slot, key, true)


func _set_piece_upgrade(slot: int, key: String, rune: bool) -> bool:
	## RN-5: the worn piece becomes its variant with this rune / insignia (a stand-in becomes an item); no piece there
	## (taken off): refused. Max health and energy follow (sync_upgrades).
	var AU := preload("res://armor_upg.gd")
	if slot < 0 or slot >= ARMOR_SLOTS.size():
		return false
	if key != "" and not (preload("res://runes.gd").fits(key) if rune else Insignias.fits(key)):
		return false
	var w := worn(ARMOR_SLOTS[slot])
	if w.is_empty():
		print("opengw items: no armor on your %s for it" % ARMOR_SLOTS[slot])
		return false
	var v := AU.variant(AU.plain(w), key if rune else AU.rune_of(w), AU.insignia_of(w) if rune else key)
	if v.get("stand_in", false):
		Game.me.equipped.erase(ARMOR_SLOTS[slot])  # back to the stand-in (nothing really worn)
	else:
		Game.me.equipped[ARMOR_SLOTS[slot]] = String(v.id)
	print("opengw items: your %s: %s" % [ARMOR_SLOTS[slot], v.name])
	sync_upgrades()
	return true


func sync_upgrades() -> void:
	## RN-5: Game.me.runes / insignias from the worn pieces (still saved: an older build reads them), then max health
	## and energy.
	var AU := preload("res://armor_upg.gd")
	for i in ARMOR_SLOTS.size():
		var w := worn(ARMOR_SLOTS[i])
		Game.me.runes[i] = AU.rune_of(w)
		Game.me.insignias[i] = AU.insignia_of(w)
	effects.level_health(base_health_now(), false)
	refresh_energy_max()
	energy = minf(energy, max_energy)


func migrate_slot_upgrades() -> void:
	## RN-5: a save's slot upgrades (RN-1..4 builds, or an older build that changed them) onto the worn pieces: the
	## saved slot wins; a piece's own different upgrade goes into the bag; one on an empty slot goes into the bag as an
	## item (bag full: kept in the save's list, GUESSES). Nothing is dropped.
	var AU := preload("res://armor_upg.gd")
	var R := preload("res://runes.gd")
	var keep_r: Array = Game.me.runes.duplicate()
	var keep_i: Array = Game.me.insignias.duplicate()
	for i in ARMOR_SLOTS.size():
		var w := worn(ARMOR_SLOTS[i])
		for part in ["rune", "insignia"]:
			var want := String((keep_r if part == "rune" else keep_i)[i])
			var have := AU.rune_of(w) if part == "rune" else AU.insignia_of(w)
			if want == have or want == "":
				continue
			if w.is_empty():
				var itm: Dictionary = R.item_for(want) if part == "rune" else Insignias.item_for(want)
				if add_item(itm.name):
					print("opengw items: (save) %s from your empty %s into the bag" % [itm.name, ARMOR_SLOTS[i]])
				continue
			if have != "":
				var old: Dictionary = R.item_for(have) if part == "rune" else Insignias.item_for(have)
				add_item(old.name)
			_set_piece_upgrade(i, want, part == "rune")
			w = worn(ARMOR_SLOTS[i])
			print("opengw items: (save) your %s's %s moved onto the piece" % [ARMOR_SLOTS[i], part])


func set_insignia(slot: int, key: String) -> bool:
	## RN-2 / RN-5: put an insignia on the armor piece worn at slot ("" takes it off the piece); the piece carries it.
	return _set_piece_upgrade(slot, key, false)


static func dp_scaled(full: float) -> int:
	## DP-1: a max health or energy with the death penalty taken off.
	return roundi(full * (100 - Game.me.vit.dp) / 100.0)


func _on_boost(_pct: int) -> void:
	preload("res://generic_skill.gd").morale_clear(self)  # MO-4: a morale boost recharges the signets that waited for one


func _on_vit(old_dp: int, _old_morale: int, why: String) -> void:
	## DP-1, MO-1: the store (body.gd) changed: max health and energy follow, and it is told.
	if vit.dp != old_dp:
		if vit.dp == 0:
			Game.me.dp_xp = 0
		effects.level_health(base_health_now(), false)
		refresh_energy_max()  # EN-1 + PA-1 Energy Storage, death penalty scaled
		energy = minf(energy, max_energy)
		print("opengw death: death penalty %d%% (%s): max health %d, max energy %d" % [vit.dp, why, max_health, max_energy])
		preload("res://chatlog.gd").post("xp", "Death penalty: -%d%%" % vit.dp if vit.dp else "Death penalty removed")
	else:
		effects.level_health(base_health_now(), false)
		refresh_energy_max()
		print("opengw death: morale boost %d%% (%s): max health %d, max energy %d" % [vit.morale, why, max_health, max_energy])
		preload("res://chatlog.gd").post("xp", "Morale boost: +%d%%" % vit.morale)


func _death_penalty() -> void:
	## DP-1 (formulas.json death, constants death_penalty_*): off the core's maps a death costs 15% more, up to the cap;
	## dying again within 14 s of a resurrection costs nothing.
	if dp_free:
		print("opengw death: no death penalty in this region")
	elif not effects.boosts.get("no_dp", {}).is_empty() or has_meta("no_dp_once"):  # MK-2 Vengeance
		if has_meta("no_dp_once"):
			remove_meta("no_dp_once")
		print("opengw death: no death penalty (Vengeance)")
	elif _since_res < Content.knob("combat_res_grace_s"):  # game time, as every other timer here
		print("opengw death: no death penalty (died again within 14 s of a resurrection)")
	else:
		var hit := int(Content.knob("death_penalty_per_death"))
		var used := mini(hit, Game.me.morale)  # MO-1: a boost counters it first (GUESSES: the pages state the other way round)
		if used > 0:
			Game.me.morale -= used
			print("opengw death: morale boost -%d%% (died)" % used)
		set_dp(Game.me.dp + hit - used, "died")
		if used > 0 and hit - used == 0:  # no penalty change: set_dp didn't refresh
			effects.level_health(base_health_now(), false)
			refresh_energy_max()


func gain_xp(amount: int, why: String) -> void:
	var sp_was := skill_points_earned(Game.me.xp)
	if Game.me.dp > 0 and amount > 0:  # DP-1: every 75 XP takes 1% off
		Game.me.dp_xp += amount
		var per := int(Content.knob("death_penalty_xp_per_percent"))
		var off := mini(Game.me.dp_xp / per, Game.me.dp)
		Game.me.dp_xp -= off * per
		if off > 0:
			set_dp(Game.me.dp - off, "+%d XP" % amount)
	Game.me.xp += amount
	print("opengw xp: +%d for %s (total %d)" % [amount, why, Game.me.xp])
	preload("res://chatlog.gd").post("xp", "+%d experience (%s)" % [amount, why])
	Hooks.ask("hero_xp", [get_tree(), amount])  # heroes module: heroes earn it too
	var was := level
	while level < level_for(Game.me.xp):
		level += 1
		var hp: int = base_health_now()
		effects.level_health(hp)  # DS-8: health rises by the level's step; a skill's bonus stays on top
		print("opengw xp: level %d, max health %d, attribute points %d free" % [level, max_health, points_free(level)])
	if level > was:  # LV-1: on screen and in the log window
		var lv: Array = Content.data("progression").levels
		var pts := int(lv[level].attribute_points) - int(lv[was].attribute_points)
		var sp := skill_points_earned(Game.me.xp) - sp_was  # SP-1
		preload("res://chatlog.gd").post("xp", "You are now level %d (+%d attribute points, +%d skill point%s)" % [level, pts, sp,
			"" if sp == 1 else "s"])
		preload("res://events.gd").emit("xp", self, {level = level, xp = Game.me.xp})  # the client shows the level-up
	elif skill_points_earned(Game.me.xp) > sp_was:  # SP-1: past the top level
		preload("res://chatlog.gd").post("xp", "You gained a skill point (%d unspent)" % skill_points())
	if skill_points_earned(Game.me.xp) > sp_was:
		print("opengw xp: skill points %d unspent (%d earned, %d spent)" % [skill_points(), skill_points_earned(Game.me.xp),
			Game.me.skill_points_spent])


func set_rank(attr: String, r: int) -> void:
	## Raise/lower an attribute (0-12) if the points allow; logs the new rank.
	var old := rank(attr)
	if r < old and not outpost:  # wiki Attribute points: outside towns/outposts you may only spend unused points
		print("opengw xp: attributes can only be lowered in a town or outpost")
		return
	Game.me.attrs[attr] = clampi(r, 0, int(Content.knob("attr_rank_max")))
	if points_free(level) < 0:
		Game.me.attrs[attr] = old
		print("opengw xp: not enough attribute points for %s %d" % [attr, r])
	else:
		print("opengw xp: %s %d (%d points free)" % [attr, rank(attr), points_free(level)])
	refresh_energy_max()  # PA-1 Energy Storage


static func item(item_name: String) -> Dictionary:
	return Content.resolve_item(item_name, true)  # WP-6: customized copies too


static func item_by_id(id: String) -> Dictionary:
	return Content.resolve_item(id, false)  # WP-6: customized copies too


static func usable_by_you(it: Dictionary) -> bool:
	## WP-6: an item customized for another character can't be used (you and your heroes can use yours).
	return Content.txt(it.get("customized_for", "")) in ["", Content.txt(Game.me.look.get("name", ""))]


static func worn(slot: String) -> Dictionary:
	## AR-1: the armor piece worn there (Game.me.equipped[slot] = items.json id), else that slot's base armor piece.
	## EQ-1: "" there = taken off: nothing worn ({}), never the stand-in again.
	if String(Game.me.equipped.get(slot, "-")) == "":
		return {}
	var it := item_by_id(String(Game.me.equipped.get(slot, "")))
	if it:
		return it
	return starter_piece(slot)


static func starter_piece(slot: String) -> Dictionary:
	## SA-1: the slot's stand-in piece at the profession's starter rating (RN-5: also an upgraded starter piece's base).
	var it := item_by_id(String(STARTER_ARMOR.get(slot, ""))).duplicate()
	var r = Content.knob("starter_armor_rating_%d" % Game.profession()) if Content.has_knob("starter_armor_rating_%d" % Game.profession()) else null
	if r != null and it:
		it.armor = int(r)
		if Game.profession() != 2:  # the base armor pieces are the ranger's suit; others' are stand-ins at their rating
			it.name = "%s piece" % slot.capitalize()
			it.erase("armor_bonus")
			it.stand_in = true  # not an item: equipping over it puts nothing in the bag
	return it


static func armor_at(slot: String) -> int:
	return int(worn(slot).get("armor", 0))


func pieces() -> Dictionary:
	## The worn pieces' armor, slot -> rating (AR-1).
	var d := {}
	for sl in ARMOR_SLOTS:
		d[sl] = armor_at(sl)
	return d


# WP-3 (docs/RULES.md "Off-hand items"): Game.me.equipped.offhand = items.json id of a shield or a focus item (slot
# "offhand", offhand_type). The off-hand slot is disabled while the weapon is two-handed (wiki "Equipment").
func weapon_rec() -> Dictionary:
	return weapon()


func offhand() -> Dictionary:
	return item_by_id(Content.txt(Game.me.equipped.get("offhand", "")))


func piece_vs(dtype: String, from_hit: bool) -> float:
	## AR-6 (wiki "Basic armor": the bonus is on each piece; "Armor rating": each piece protects only its part): the
	## basic armor's "vs" bonus of the piece hit (a basic attack's location), else the five pieces averaged (as the
	## rating itself). A piece's own armor_bonus (the base armor suit's) stands for its bonus; none: your profession's
	## (actor.gd ARMOR_VS); a slot you took the piece off of gives none.
	if from_hit and _hit_piece >= 0:
		return float(_piece_vs_at(ARMOR_SLOTS[_hit_piece], dtype))
	return ARMOR_SLOTS.reduce(func(t, sl): return t + _piece_vs_at(sl, dtype), 0) / float(ARMOR_SLOTS.size())


func _piece_vs_at(slot: String, dtype: String) -> int:
	var w := worn(slot)
	if w.is_empty():
		return 0
	var A := preload("res://actor.gd")
	var own: Dictionary = w.get("armor_bonus", {})
	if not own.is_empty():
		var out := 0
		for grp in own:
			if dtype == grp or (grp == "physical" and dtype in A.PHYSICAL) or (grp == "elemental" and dtype in A.ELEMENTAL):
				out += int(own[grp])
		return out
	var vs: Array = A.ARMOR_VS.get(A.wearer_profession(self), [[], 0])  # as armor_vs always read it (look.profession; none: 0)
	return int(Content.knob("armor_vs_bonus_p%d" % A.wearer_profession(self))) if dtype in vs[0] else 0


static func _wtype(w: Dictionary) -> String:
	## DT-1: a weapon's damage type (items.json damage_type); the caster stand-in's "magic" is typeless here.
	var t := Mods.damage_type(w)  # WP-4: an elemental prefix's type
	return "" if t == "magic" else t


static func weapon() -> Dictionary:
	## The equipped weapon (Game.me.equipped.weapon = items.json id); none, or an id no longer in the data: the
	## starter weapon for the character's profession (constants.json starter_weapon).
	var w := item_by_id(Content.txt(Game.me.equipped.get("weapon", "")))
	if w and String(w.get("slot", "")) == "weapon" and w.has("range_inches"):
		return w
	var by: Dictionary = Content.value("starter_weapon", {})
	return item_by_id(String(by.get(str(int(Game.me.look.get("profession", 2))), by.get("default", "starter_bow"))))


func equip(item_name: String) -> bool:
	## Equip a weapon or (AR-1) an armor piece from the bag (I panel: click it); the one worn goes back into that bag slot.
	## A slot with nothing really worn (the starter piece or weapon stands in) gives its stand-in back only when you equip
	## a different item: armor_hands onto the stand-in gloves gives nothing (no free copy); a found spear over the
	## starter bow leaves the bow in the bag, so you can switch back.
	var i := Game.me.bag.find_custom(func(s): return s[0] == item_name)
	var slot := String(item(item_name).get("slot", ""))
	if not usable_by_you(item(item_name)):  # WP-6
		print("opengw items: %s is customized for another character" % item_name)
		_notice("Customized for another character")
		return false
	if i < 0 or slot not in ["weapon", "offhand"] + ARMOR_SLOTS:
		print("opengw items: %s can't be equipped" % item_name)
		return false
	if slot in ARMOR_SLOTS and int(item(item_name).get("profession", 0)) not in [0, Game.profession()]:  # AR-4: your primary profession's armor only
		print("opengw items: %s is another profession's armor" % item_name)
		_notice("Another profession's armor")
		return false
	var real := not item_by_id(String(Game.me.equipped.get(slot, ""))).is_empty()  # in the save, not a stand-in
	var now: Dictionary = (worn(slot) if slot != "offhand" else offhand()) if slot != "weapon" else weapon()
	var back: String = "" if now.is_empty() else (now.name if real or (now.get("id") != item(item_name).id and not now.get("stand_in", false)) else "")
	var oh := offhand() if slot == "weapon" and item(item_name).get("two_handed", false) else {}  # WP-3b: it goes to the bag
	if oh and back and not add_item(oh.name):  # the weapon's bag slot stays taken (the old one goes there): needs room first
		_notice("Inventory full")
		print("opengw items: no room in the bag for %s, so %s (two-handed) isn't equipped" % [oh.name, item_name])
		return false
	if back:
		Game.me.bag[i] = [back, 1]
	else:
		Game.me.bag.remove_at(i)
	if slot == "offhand":  # WP-3
		Game.me.equipped.offhand = item(item_name).id
		refresh_energy_max(true)  # WS-5
		print("opengw items: off-hand %s (%s%s): armor %d on average, max energy %.0f; %s back in the bag" % [item_name,
			offhand().get("offhand_type", "?"), ", disabled: the weapon is two-handed" if not offhand_active() else "", armor,
			max_energy, back if back else "nothing"])
		return true
	if slot != "weapon":
		var was := back if back else "nothing"
		Game.me.equipped[slot] = item(item_name).id
		sync_upgrades()  # RN-5: its rune and insignia come with it
		print("opengw items: wearing %s on %s (armor %d there, %d on average); %s back in the bag" % [item_name, slot,
			armor_at(slot), armor, was])
		return true
	var old := back if back else "nothing"
	Game.me.equipped.weapon = item(item_name).id  # the bag holds names; the equipment slot holds the id
	if oh:  # WP-3b: a two-handed weapon moves the off-hand item to the bag (as the original does)
		if not back:
			add_item(oh.name)  # the weapon's bag slot was freed: room
		Game.me.equipped.offhand = ""
		print("opengw items: %s goes to the bag (%s is two-handed)" % [oh.name, item_name])
	refresh_energy_max(true)  # WP-3: a focus's energy follows the off-hand; WS-5 energy moves with it
	var w := weapon()
	print("opengw items: equipped %s (%s, %d-%d %s, %.3f s attacks, range %d%s); %s back in the bag" % [w.name,
		w.get("bow_type", w.get("weapon_type")), w.damage_min, w.damage_max, w.damage_type, w.attack_interval_s, w.range_inches,
		", %d%% armor penetration" % roundi(w.armor_penetration * 100) if w.has("armor_penetration") else "", old])
	return true




func take_off(slot: String) -> bool:
	## EQ-1: a worn armor piece back into the bag; the slot is then empty (armor 0). A stand-in (never equipped) or an
	## empty slot has nothing to take off; weapons change by equipping another (click, F1-F4).
	if slot not in ARMOR_SLOTS + ["offhand"]:  # WP-3: the off-hand item too
		return false
	var id := String(Game.me.equipped.get(slot, ""))
	if id == "" or item_by_id(id).is_empty():
		_notice("Nothing to take off there")
		return false
	if not add_item(item_by_id(id).name):
		_notice("Inventory full")
		print("opengw items: no room in the bag to take off %s" % item_by_id(id).name)
		return false
	Game.me.equipped[slot] = ""
	if slot == "offhand":
		refresh_energy_max(true)  # WS-5
	else:
		sync_upgrades()  # RN-5: and its upgrades go with it
	print("opengw items: took off %s (%s armor %d, %d on average)" % [item_by_id(id).name, slot, armor_at(slot), armor])
	return true


func use_weapon_set(k: int) -> bool:
	## WS-1: take weapon set k's weapon (F1-F4) out of the bag; the one in hand goes back in, as a click on it would.
	## WS-2: while a skill is being used (or in its aftercast) the swap waits for it; weapon spells and adrenaline stay.
	## WS-4 (wiki "Weapon set"): a set is a weapon and an off-hand; its off-hand (or none) comes with it.
	if effects.knocked_down():  # KD-5 (wiki "Knockdown": knocked down characters cannot switch weapons)
		_notice("You can't switch weapons while knocked down")
		return false
	preload("res://bundle.gd").drop(self, "weapon swap")  # BU-1 (wiki "Bundle": switching weapon sets drops it)
	var id := String(Game.me.weapon_sets[k])
	if id == "":
		print("opengw items: weapon set %d is empty" % (k + 1))
		_notice("Weapon set %d is empty" % (k + 1))
		return false
	var oh := String(Game.me.weapon_set_offhands[k])
	var need_w: bool = weapon().id != id
	var need_o: bool = Content.txt(Game.me.equipped.get("offhand", "")) != oh
	if not need_w and not need_o:
		active_set = k  # UI-L12
		return true
	var it := item_by_id(id)
	if need_w and (it.is_empty() or not Game.me.bag.any(func(s): return s[0] == it.name)):
		print("opengw items: weapon set %d: %s is not in the bag" % [k + 1, it.get("name", id)])
		_notice("Weapon set %d: not in your bag" % (k + 1))
		return false
	var oit := item_by_id(oh)
	if need_o and oh != "" and (oit.is_empty() or not Game.me.bag.any(func(s): return s[0] == oit.name)):
		print("opengw items: weapon set %d: off-hand %s is not in the bag" % [k + 1, oit.get("name", oh)])
		_notice("Weapon set %d: off-hand not in your bag" % (k + 1))
		return false
	active_set = k  # UI-L12: the set taken (or queued) is the active one
	if _casting > 0.0 or _after > 0.0:  # WS-2 (wiki "Weapon swap"): queued like any other action, after the skill
		_queued_set = k
		print("opengw items: weapon set %d queued (using a skill)" % (k + 1))
		return true
	print("opengw items: weapon set %d" % (k + 1))
	var ok: bool = equip(it.name) if need_w else true
	if ok and Content.txt(Game.me.equipped.get("offhand", "")) != oh:  # again: a two-handed weapon may have bagged it (WP-3b)
		ok = equip(oit.name) if oh != "" else take_off("offhand")  # WS-4: a set with no off-hand leaves the hand free
	return ok


var _upgrading := ""  # WP-4b: the component picked in the bag, waiting for a weapon
var _salvaging := ""  # KT-1: the salvage kit picked in the bag, waiting for a weapon
var _salvage_target := ""  # KT-1: the weapon whose part is being chosen (a row in the bag)
var _identifying := ""  # IK-1: the identification kit picked in the bag, waiting for an item
var _armor_upgrading := ""  # RN-3: the rune or insignia picked in the bag, waiting for an armor piece


func bag_click(item_name: String) -> void:
	## A bag item clicked: an upgrade component is picked (click it again to put it down); with one picked, a weapon
	## gets it; anything else equips.
	var it := item(item_name)
	if _identifying and it.get("unidentified", false):  # IK-1: the kit picked: identify this one
		identify_item(_identifying, item_name)
		return
	if it.get("kit") == "identify":  # IK-1: pick the identification kit (again: put it down)
		_identifying = "" if _identifying == item_name else item_name
		_salvaging = ""
		_upgrading = ""
		_notice("Click an unidentified item in your bag" if _identifying else "Identification kit put down")
		print("opengw items: %s %s" % [item_name, "picked: click an unidentified item" if _identifying else "put down"])
		return
	_identifying = ""
	if it.get("slot") == "kit":  # KT-1: pick the kit (again: put it down)
		_salvaging = "" if _salvaging == item_name else item_name
		_upgrading = ""
		_salvage_target = ""
		_notice("Click a weapon in your bag to salvage an upgrade from it" if _salvaging else "Salvage kit put down")
		print("opengw items: %s %s" % [item_name, "picked: click a weapon" if _salvaging else "put down"])
		return
	if _salvaging and it.get("slot") in ["weapon", "offhand"] + ARMOR_SLOTS:  # RN-5: an armor piece in the bag too
		if it.get("unidentified", false):  # IK-1: components become salvageable once identified
			_notice("Identify it first")
			return
		var AU := preload("res://armor_upg.gd")
		var parts := (["rune", "insignia"].filter(func(pt): return (AU.rune_of(it) if pt == "rune" else AU.insignia_of(it)) != "")) if it.get("slot") in ARMOR_SLOTS \
			else ["prefix", "suffix", "inscription"].filter(func(pt): return not Mods.component_for(it, pt).is_empty())
		if parts.is_empty():
			_notice("Nothing to salvage on %s" % item_name)
			print("opengw items: %s has no upgrade to salvage" % item_name)
		elif parts.size() == 1:
			salvage_upgrade(_salvaging, item_name, parts[0])
		else:
			_salvage_target = item_name  # the bag shows a row: which one
		return
	_salvaging = ""
	_salvage_target = ""
	if _armor_upgrading and it.get("slot") in ARMOR_SLOTS:  # RN-6: the picked rune or insignia onto this piece in the bag
		apply_upgrade_to_piece(_armor_upgrading, item_name)
		return
	if it.get("slot") == "armor_upgrade":  # RN-3: pick it; the bag shows the five armor pieces to put it on
		_armor_upgrading = "" if _armor_upgrading == item_name else item_name
		_upgrading = ""
		_notice("Pick an armor piece for it" if _armor_upgrading else "Put down")
		return
	_armor_upgrading = ""
	if it.get("slot") == "upgrade":
		_upgrading = "" if _upgrading == item_name else item_name
		_notice("Click a weapon in your bag to apply %s" % item_name if _upgrading else "Upgrade put down")
		print("opengw items: %s %s" % [item_name, "picked: click a weapon" if _upgrading else "put down"])
		return
	if _upgrading and it.get("slot") in ["weapon", "offhand"]:  # WP-4c: a shield or focus too
		var comp := _upgrading
		_upgrading = ""
		apply_upgrade(comp, item_name)
		return
	_upgrading = ""
	if equip(item_name) and active_set >= 0 and it.get("slot") in ["weapon", "offhand"]:
		bind_to_set(active_set, item_name)  # UI-L12: an item equipped from the inventory joins the active set


func bind_to_set(k: int, item_name: String) -> void:
	## UI-L12 (wiki "User interface", Weapon sets: dragging a weapon or off-hand onto a set, or equipping it from the
	## inventory while that set is active, binds it to the set): a weapon is the set's weapon (a two-handed one leaves
	## the set no off-hand), an off-hand the set's off-hand.
	var it := item(item_name)
	match Content.txt(it.get("slot", "")):
		"weapon":
			Game.me.weapon_sets[k] = String(it.id)
			if it.get("two_handed", false):
				Game.me.weapon_set_offhands[k] = ""
		"offhand":
			Game.me.weapon_set_offhands[k] = String(it.id)
		_:
			return
	print("opengw items: weapon set %d gets %s" % [k + 1, item_name])


func apply_upgrade(comp_name: String, weapon_name: String) -> bool:
	## WP-4b (wiki "Weapon upgrade"): the component goes into its slot on the weapon in the bag (the one there is
	## replaced and gone); the component is used up and the weapon becomes the upgraded item in the same bag slot.
	var comp := item(comp_name)
	var w := item(weapon_name)
	var i := Game.me.bag.find_custom(func(s): return s[0] == weapon_name)
	var c := Game.me.bag.find_custom(func(s): return s[0] == comp_name)
	var why := Mods.fits(comp, w) if i >= 0 and c >= 0 else "not in your bag"
	if why:
		print("opengw items: %s can't go on %s: %s" % [comp_name, weapon_name, why])
		_notice("Can't apply: %s" % why)
		return false
	var old = Mods.slots_of(w).get(comp.part)
	var up := Mods.apply(comp, w)
	Game.me.bag[i] = [up.name, 1]
	Game.me.bag[c][1] -= 1
	if Game.me.bag[c][1] <= 0:
		Game.me.bag.remove_at(c)
	print("opengw items: %s applied to %s -> %s%s" % [comp_name, weapon_name, up.name,
		" (the old %s, %s, is gone)" % [comp.part, Mods.LABELS.get(old, old)] if old else ""])
	return true


func apply_armor_upgrade(item_name: String, piece: int, who = null) -> bool:
	## RN-3 (wiki "Rune": "runes can overwrite each other"; "Insignia": "applying a new insignia will overwrite the
	## existing ones"): the rune or insignia from the bag goes on armor piece (ARMOR_SLOTS order); the one there is gone.
	var it := item(item_name)
	var c := Game.me.bag.find_custom(func(s): return s[0] == item_name)
	_armor_upgrading = ""
	if c < 0 or it.get("slot") != "armor_upgrade":
		_notice("Not in your bag")
		return false
	var rune: bool = it.upgrade == "rune"
	var hero: bool = who != null and is_instance_valid(who) and who != self  # RN-4: onto a hero's armor (the party window)
	var R := preload("res://runes.gd")
	var was := String((R.slots_of(who) if rune else Insignias.slot_list(who))[piece])
	var put: bool
	if hero:
		put = R.set_slot(piece, String(it.key), who) if rune else Insignias.set_slot(piece, String(it.key), who)
		if put:
			who.refresh_upgrades()
	else:
		put = set_rune(piece, String(it.key)) if rune else set_insignia(piece, String(it.key))
	if not put:
		_notice("It doesn't fit your armor")
		print("opengw items: %s doesn't fit your armor" % item_name)
		return false
	Game.me.bag[c][1] -= 1
	if Game.me.bag[c][1] <= 0:
		Game.me.bag.remove_at(c)
	print("opengw items: %s on %s %s%s" % [item_name, "%s's" % who.display_name if hero else "your", ARMOR_SLOTS[piece], " (the old one is gone)" if was != "" else ""])
	return true


func apply_upgrade_to_piece(upg_name: String, piece_name: String) -> bool:
	## RN-6 (as WP-4b's weapon upgrade): the rune or insignia goes onto the armor piece in the bag (replacing the one of
	## its kind there, which is gone); the upgrade is used up and the piece becomes its variant in the same bag slot.
	var AU := preload("res://armor_upg.gd")
	var up := item(upg_name)
	var w := item(piece_name)
	var c := Game.me.bag.find_custom(func(s): return s[0] == upg_name)
	var i := Game.me.bag.find_custom(func(s): return s[0] == piece_name)
	_armor_upgrading = ""
	if c < 0 or i < 0 or up.get("slot") != "armor_upgrade" or not AU.is_armor(w):
		_notice("Not in your bag")
		return false
	var rune: bool = up.upgrade == "rune"
	if not (preload("res://runes.gd").fits(String(up.key)) if rune else Insignias.fits(String(up.key))):
		_notice("It doesn't fit your armor")
		print("opengw items: %s doesn't fit your armor" % upg_name)
		return false
	var v := AU.variant(AU.plain(w), String(up.key) if rune else AU.rune_of(w), AU.insignia_of(w) if rune else String(up.key))
	Game.me.bag[i] = [String(v.name), 1]
	Game.me.bag[c][1] -= 1
	if Game.me.bag[c][1] <= 0:
		Game.me.bag.remove_at(c)
	print("opengw items: %s applied to %s -> %s" % [upg_name, piece_name, v.name])
	return true


func salvage_hero_upgrade(kit_name: String, hero, piece: int, part: String) -> bool:
	## RN-6 (wiki "Salvage" notes: hero armor can't be destroyed): one use of the kit takes the rune or insignia off the
	## hero's armor piece into your bag (one free slot needed); it never breaks.
	var R := preload("res://runes.gd")
	var k := Game.me.bag.find_custom(func(s): return s[0] == kit_name)
	var key := String((R.slots_of(hero) if part == "rune" else Insignias.slot_list(hero))[piece]) if hero != null and is_instance_valid(hero) else ""
	if k < 0 or key == "":
		_notice("Nothing to salvage there")
		return false
	var it: Dictionary = R.item_for(key) if part == "rune" else Insignias.item_for(key)
	if not add_item(it.name):
		_notice("Inventory full")
		return false
	if part == "rune":
		R.set_slot(piece, "", hero)
	else:
		Insignias.set_slot(piece, "", hero)
	hero.refresh_upgrades()
	_use_kit(Game.me.bag.find_custom(func(s): return s[0] == kit_name))
	print("opengw items: salvaged %s from %s's %s" % [it.name, hero.display_name, ARMOR_SLOTS[piece]])
	_notice("Salvaged %s" % it.name)
	return true


func _use_kit(k: int) -> void:
	## KT-1: one use of the kit at bag index k; a kit at 0 uses is gone (and put down). RN-3 shares it.
	Game.me.bag[k][1] -= 1
	if Game.me.bag[k][1] <= 0:
		Game.me.bag.remove_at(k)
		_salvaging = ""


func salvage_upgrade(kit_name: String, weapon_name: String, part: String, roll := -1.0) -> bool:
	## KT-1 (wiki "Salvage"): one use of the kit; the part's component goes into the bag (one free slot needed), the
	## weapon stays without it or (50%) is destroyed. A kit's bag count is its uses left; at 0 it is gone.
	var k := Game.me.bag.find_custom(func(s): return s[0] == kit_name)
	var i := Game.me.bag.find_custom(func(s): return s[0] == weapon_name)
	_salvage_target = ""
	if k < 0 or i < 0:
		_notice("Not in your bag")
		return false
	var w := item(weapon_name)
	var out := preload("res://armor_upg.gd").salvage(w, part, Game.roll() if roll < 0.0 else roll) if part in ["rune", "insignia"] \
		else Mods.salvage(w, part, Game.roll() if roll < 0.0 else roll)  # RN-5: a rune or insignia off an armor piece
	if out.is_empty():
		_notice("Nothing to salvage there")
		return false
	if Game.me.bag.size() >= Content.knob_min1("bag_slots") and out.item:
		_notice("Inventory full")
		return false
	if out.item:
		Game.me.bag[i] = [out.item.name, 1]
	else:
		Game.me.bag.remove_at(i)
		if k > i:
			k -= 1
	Game.me.bag.append([out.component.name, 1])
	_use_kit(k)
	print("opengw items: salvaged %s from %s%s; %s" % [out.component.name, weapon_name, "" if out.item else " (destroyed)",
		"kit used up" if _salvaging == "" else "%d use(s) left" % Game.me.bag[Game.me.bag.find_custom(func(s): return s[0] == kit_name)][1]])
	_notice("Salvaged %s%s" % [out.component.name, "" if out.item else "; the item was destroyed"])
	return true


func identify_item(kit_name: String, item_name: String) -> bool:
	## IK-1 (wiki "Identification"): one use of the kit reveals the item (same bag slot); a kit at 0 uses is gone.
	var k := Game.me.bag.find_custom(func(s): return s[0] == kit_name)
	var i := Game.me.bag.find_custom(func(s): return s[0] == item_name)
	var it := item(item_name)
	if k < 0 or i < 0 or not it.get("unidentified", false):
		_notice("Nothing to identify")
		return false
	var known := Mods.identify(it)
	Game.me.bag[i] = [known.name, Game.me.bag[i][1]]
	Game.me.bag[k][1] -= 1
	if Game.me.bag[k][1] <= 0:
		Game.me.bag.remove_at(k)
		_identifying = ""
	print("opengw items: identified %s" % known.name)
	_notice("Identified: %s" % known.name)
	return true


func identify_all() -> int:
	## IK-1 (wiki "Identification": the inventory's Identify All button): kits in the bag on every unidentified item
	## until they run out; how many it identified.
	var n := 0
	for s in Game.me.bag.duplicate():
		if not item(String(s[0])).get("unidentified", false):
			continue
		var kit := Game.me.bag.filter(func(b): return item(String(b[0])).get("kit") == "identify")
		if kit.is_empty():
			break
		if identify_item(String(kit[0][0]), String(s[0])):
			n += 1
	print("opengw items: identify all: %d item(s)" % n)
	return n


func set_weapon_set(k: int) -> void:
	## WS-1: weapon set k holds the weapon in hand now; WS-4: and the off-hand worn now (or none).
	Game.me.weapon_sets[k] = String(weapon().id)
	Game.me.weapon_set_offhands[k] = Content.txt(Game.me.equipped.get("offhand", ""))
	print("opengw items: weapon set %d = %s%s" % [k + 1, weapon().name, " + %s" % offhand().name if not offhand().is_empty() else ""])


static func add_item(item: String) -> bool:
	## Into the bag: stackable items (inventory.json) fill a stack up to 250, everything else takes a slot.
	var inv: Dictionary = Content.data("inventory")
	if item in inv.stackable:
		for s in Game.me.bag:
			if s[0] == item and s[1] < inv.stack_max:
				s[1] += 1
				return true
	if Game.me.bag.size() >= Content.knob_min1("bag_slots"):
		return false
	Game.me.bag.append([item, int(Mods.KIT_USES.get(item, 1))])  # IK-1: a kit's bag count is its uses
	return true


func pick_up(d) -> void:
	if d.item == "":  # LO-1 (wiki "Loot"): divided evenly among the party; heroes' and henchmen's share is gone
		var share: int = int(d.amount / d.party_size(self))  # rounded down (GUESS)
		Game.me.gold += share
		if share != d.amount:
			print("opengw loot: %d gold split %d ways: your share %d" % [d.amount, d.party_size(self), share])
	else:
		var took := 0
		while d.amount > 0 and add_item(d.item):  # a dropped stack comes back whole, as far as the bag allows
			d.amount -= 1
			took += 1
		if d.amount > 0:
			if took:
				picked.emit(d.item)
			if not d.get_meta("full_said", false):  # it stays on the ground; say so once per drop
				d.set_meta("full_said", true)
				say("Inventory full: %s stays on the ground" % d.item)
			return
	d.remove_from_group("loot")
	d.queue_free()
	print("opengw loot: picked up %s (gold %d, %d/%d slots)" % [d.label(), Game.me.gold, Game.me.bag.size(), Content.knob_min1("bag_slots")])
	preload("res://chatlog.gd").post("loot", "You picked up %s" % d.label())
	if d.item:
		picked.emit(d.item)


func say(text: String) -> void:
	## A short message for the client and the same line in the log.
	print("opengw ui: %s" % text)
	preload("res://events.gd").emit("message", self, {text = text})


func move_item(from: int, to: int) -> void:
	## BG-1: an item dragged onto another bag slot. The same stackable item merges (up to the stack size, the rest stays);
	## another item swaps places; an empty slot takes it to the end (the bag keeps no gaps).
	var bag: Array = Game.me.bag
	if from == to or from < 0 or from >= bag.size() or to < 0:
		return
	var inv: Dictionary = Content.data("inventory")
	if to >= bag.size():
		bag.append(bag.pop_at(from))
		print("opengw items: moved %s to the end of the bag" % bag[-1][0])
	elif bag[to][0] == bag[from][0] and bag[from][0] in inv.get("stackable", []):
		var room := int(inv.get("stack_max", 250)) - int(bag[to][1])
		var n := mini(room, int(bag[from][1]))
		bag[to][1] += n
		bag[from][1] -= n
		print("opengw items: stacked %d %s (now %d)" % [n, bag[to][0], bag[to][1]])
		if bag[from][1] <= 0:
			bag.remove_at(from)
	else:
		var t: Array = bag[to]
		bag[to] = bag[from]
		bag[from] = t
		print("opengw items: swapped %s and %s" % [bag[from][0], bag[to][0]])


func sort_bag() -> void:
	## BG-1: weapons, then armor (head to feet), then everything else; by name within each; same items stacked.
	var bag: Array = Game.me.bag
	var inv: Dictionary = Content.data("inventory")
	var merged := []
	for s in bag:
		var into = null
		for m in merged:
			if m[0] == s[0] and s[0] in inv.get("stackable", []) and m[1] < int(inv.get("stack_max", 250)):
				into = m
				break
		if into == null:
			merged.append([s[0], s[1]])
		else:
			var n := mini(int(inv.get("stack_max", 250)) - int(into[1]), int(s[1]))
			into[1] += n
			if s[1] - n > 0:
				merged.append([s[0], s[1] - n])
	var rank_of := func(s: Array) -> int:
		var slot := String(item(s[0]).get("slot", ""))
		return 0 if slot == "weapon" else (1 if slot == "offhand" else (2 + ARMOR_SLOTS.find(slot) if slot in ARMOR_SLOTS else 9))
	merged.sort_custom(func(a, b): return rank_of.call(a) < rank_of.call(b) if rank_of.call(a) != rank_of.call(b) else a[0] < b[0])
	Game.me.bag = merged
	print("opengw items: sorted the bag: %s" % ", ".join(merged.map(func(s): return "%s x%d" % s)))


func drop(i: int, n := 0) -> void:
	## Bag slot i onto the ground at your feet: the whole stack, or n of it (SS-1: Shift+Drop drops one); not picked
	## up again until you walk off and back.
	var s: Array = Game.me.bag[i]
	if n <= 0 or n >= int(s[1]):
		n = int(s[1])
		Game.me.bag.remove_at(i)
	else:
		s[1] -= n
	var d := Node3D.new()
	d.set_script(preload("res://loot.gd"))
	d.item = s[0]
	d.amount = n
	d.set_meta("dropped_here", true)
	get_parent().add_child(d)
	d.global_position = global_position
	print("opengw loot: dropped %s x%d (%d/%d slots)" % [s[0], n, Game.me.bag.size(), Content.knob_min1("bag_slots")])


func split_stack(i: int, n: int) -> bool:
	## SS-1: n off bag stack i into a new slot right after it.
	if i < 0 or i >= Game.me.bag.size():
		return false
	var s: Array = Game.me.bag[i]
	if int(s[1]) < 2:
		_notice("Only one: nothing to split")
		return false
	if Game.me.bag.size() >= Content.knob_min1("bag_slots"):
		_notice("Inventory full")
		print("opengw items: no free slot to split %s into" % s[0])
		return false
	n = clampi(n, 1, int(s[1]) - 1)
	s[1] -= n
	Game.me.bag.insert(i + 1, [s[0], n])
	print("opengw items: split %d %s off (%d left)" % [n, s[0], s[1]])
	return true


func drop_gold(n: int) -> bool:
	## IN-2: n gold onto the ground at your feet (a normal gold drop: walk off and back to pick it up).
	n = mini(n, Game.me.gold)
	if n <= 0:
		_notice("No gold to drop")
		return false
	Game.me.gold -= n
	var d := Node3D.new()
	d.set_script(preload("res://loot.gd"))
	d.item = ""
	d.amount = n
	d.set_meta("dropped_here", true)
	get_parent().add_child(d)
	d.global_position = global_position
	print("opengw loot: dropped %d gold (%d left)" % [n, Game.me.gold])
	return true


func destroy(i: int) -> void:
	var s: Array = Game.me.bag[i]
	Game.me.bag.remove_at(i)
	print("opengw loot: destroyed %s x%d (%d/%d slots)" % [s[0], s[1], Game.me.bag.size(), Content.knob_min1("bag_slots")])


func switch_secondary(prof: int) -> void:
	## SEC-2: the K panel's picker: an unlocked secondary, in a town or outpost only; the panel and energy follow.
	if not Game.can_switch_secondary(prof, outpost):
		return
	Game.set_secondary(prof)
	refresh_energy_max()


func save_build(name: String) -> void:
	## TP-1: the bar and attribute ranks under a name (anywhere); the same name is replaced; at most builds_max.
	name = name.strip_edges().left(int(Content.knob("player_name_max_chars")))
	if name == "":
		name = "Build %d" % (Game.me.builds.size() + 1)
	var b := {name = name, bar = bar.duplicate(), attrs = Game.me.attrs.duplicate()}
	var i := Game.me.builds.find_custom(func(x): return x.name == name)
	if i >= 0:
		Game.me.builds[i] = b
	elif Game.me.builds.size() >= Content.knob_min1("builds_max"):
		_notice("At most %d builds: remove one first" % Content.knob_min1("builds_max"))
		return
	else:
		Game.me.builds.append(b)
	print("opengw skills: build '%s' saved: bar %s, attributes %s" % [name, b.bar, b.attrs])


func load_build(i: int) -> bool:
	## TP-1: a saved build back onto the bar and attributes, in a town or outpost only (as bar edits); skills you no
	## longer have leave their slot empty, ranks are set high to low until the points run out.
	if i < 0 or i >= Game.me.builds.size():
		return false
	if not outpost:
		_notice("Builds load in a town or outpost")
		print("opengw skills: builds load in a town or outpost")
		return false
	return apply_build(Game.me.builds[i])


func apply_build(b: Dictionary) -> bool:
	## TP-1's load (TM-1: a template too): the bar from learned skills (one elite), ranks high to low within the points.
	var missing := 0
	bar = []
	for id in b.bar:
		var ok: bool = id != 0 and Game.me.learned.has(id)
		missing += 1 if id != 0 and not ok else 0
		if ok and Content.elite(id) and elite_on_bar() >= 0:
			ok = false  # EL-2: a build from before the rule with two elites keeps the first
			print("opengw skills: build '%s': %s left off (one elite per bar)" % [b.name, skill(id).name])
		bar.append(id if ok else 0)
	var want := {}  # TM-2 (wiki "Skill template": a lower level character's "attribute points reduced proportionately")
	for a in b.attrs:
		if a in ATTRS:
			want[a] = int(b.attrs[a])
	var short := 0
	for step in range(100, -1, -1):  # the largest scale (in 1% steps) whose ranks, rounded down, fit your points (GUESS)
		for a in ATTRS:
			Game.me.attrs[a] = int(floor(float(want.get(a, 0)) * step / 100.0))
		if points_free(level) >= 0:
			break
	for a in want:
		short += int(want[a]) - int(Game.me.attrs[a])
	print("opengw skills: build '%s' loaded: bar %s, attributes %s (%d skills not learned, %d ranks short of points)" % [
		b.name, bar, Game.me.attrs, missing, short])
	if missing or short:
		_notice("%s%s" % ["%d skill%s not learned" % [missing, "" if missing == 1 else "s"] if missing else "",
			("; " if missing else "") + "%d rank%s short of points" % [short, "" if short == 1 else "s"] if short else ""])
	refresh_energy_max()  # RV-2: Energy Storage's max energy follows the loaded ranks
	return true


func export_template() -> String:
	## TM-1 (wiki "Skill template format"): your professions, attribute ranks and bar as the original's template code.
	var T := preload("res://template.gd")
	var ids := {}
	for a in Game.me.attrs:
		if int(Game.me.attrs[a]) > 0 and T.attr_id(String(a)) >= 0:
			ids[T.attr_id(String(a))] = int(Game.me.attrs[a])
	var code := T.encode(Game.profession(), Game.secondary(), ids, bar)
	print("opengw skills: template %s" % code)
	return code


static var clip_text = null  # TM-4: tests set this; then the OS clipboard is never read or written


static func clip_get() -> String:
	return String(clip_text) if clip_text != null else DisplayServer.clipboard_get()


static func clip_set(t: String) -> void:
	if clip_text != null:
		clip_text = t
	else:
		DisplayServer.clipboard_set(t)


const TEMPLATE_DIR := "user://templates/skills"  # TM-2 (wiki "Skill template": one .txt per template, shared by your characters)


static func designed_secondary(t: Dictionary) -> int:
	## TM-2 (wiki "Skill template": designed for a secondary "when it contains any skill points or skills for that
	## profession"): that profession, or 0.
	var sec := int(t.get("secondary", 0))
	if sec == 0:
		return 0
	for id in t.attrs:
		var a = Content._ref("attributes").get(str(int(id)))
		if a and int(a.profession) == sec and int(t.attrs[id]) > 0:
			return sec
	for id in t.skills:
		var r = Content._ref("skills").get(str(int(id)))
		if int(id) != 0 and r is Dictionary and int(r.get("profession", 0)) == sec:
			return sec
	return 0


func template_legal(t: Dictionary) -> String:
	## TM-2: "" when this character may load t, else why ("A Template is grayed out for loading when it is illegal").
	if t.is_empty():
		return "not a skill template"
	if int(t.primary) != Game.profession():
		return "a template for another primary profession"
	var sec := designed_secondary(t)
	if sec != 0 and sec != Game.secondary() and not Game.can_switch_secondary(sec, true):
		return "a secondary profession you can't switch to"
	return ""


static func _template_path(name: String) -> String:
	## TM-2: a template's file ("Warrior/runner" -> a sub-folder); "" for a name that isn't allowed.
	name = name.strip_edges()
	if name == "" or ".." in name or name.begins_with("/") or not RegEx.create_from_string("^[A-Za-z0-9 _\\-/]+$").search(name):
		return ""
	return TEMPLATE_DIR.path_join(name + ".txt")


func save_template(name: String) -> bool:
	## TM-2: your bar and ranks as a template file (replacing one of the same name).
	var path := _template_path(name)
	if path == "":
		_notice("Template names: letters, digits, spaces, - _ and / for folders")
		return false
	preload("res://save.gd").put_text(path, export_template())  # "only the code, not a trailing EOL"; QA: a run without saving keeps it in memory
	print("opengw skills: template '%s' saved (%s)" % [name, ProjectSettings.globalize_path(path)])
	return true


static func templates() -> Array:
	## TM-2: [{name, code}] of every template file (sub-folders too), sorted by name.
	var S := preload("res://save.gd")  # QA: through save.gd (memory in a run without saving)
	var out := []
	for rel in S.files_under(TEMPLATE_DIR, ".txt"):
		out.append({name = String(rel).trim_suffix(".txt"), code = S.text(TEMPLATE_DIR.path_join(rel)).strip_edges()})
	return out


func load_template(name: String) -> bool:
	var path := _template_path(name)
	if path == "" or not preload("res://save.gd").exists(path):
		return false
	return import_template(preload("res://save.gd").text(path))


func rename_template(old: String, name: String) -> bool:
	var a := _template_path(old)
	var b := _template_path(name)
	if a == "" or b == "" or not preload("res://save.gd").exists(a):
		_notice("Can't rename that template")
		return false
	preload("res://save.gd").move(a, b)
	return not preload("res://save.gd").exists(a) and preload("res://save.gd").exists(b)


func delete_template(name: String) -> bool:
	var path := _template_path(name)
	var ok := path != "" and preload("res://save.gd").exists(path)
	if ok:
		preload("res://save.gd").remove(path)
	return ok


func import_template(code: String) -> bool:
	## TM-1: a template code onto your bar and attributes, as a build loads (towns and outposts; learned skills only;
	## ranks within your points). Another primary profession: refused; another secondary: its attributes left out
	## (GUESSES: the page gives the format, not the load rules).
	var T := preload("res://template.gd")
	var t := T.decode(code)
	if t.is_empty():
		_notice("Not a skill template")
		print("opengw skills: '%s' is not a skill template" % code)
		return false
	var why := template_legal(t)
	if why != "":
		_notice("Can't load: %s" % why)
		print("opengw skills: template refused: %s" % why)
		return false
	if not outpost:
		_notice("Templates load in a town or outpost")
		return false
	var sec := designed_secondary(t)
	if sec != 0 and sec != Game.secondary():
		switch_secondary(sec)  # TM-2: "A character's secondary profession can change when loading a template"
	var names := {}
	for id in t.attrs:
		var k := T.attr_key(int(id))
		if k != "":
			names[k] = int(t.attrs[id])
	return apply_build({name = "template", bar = t.skills, attrs = names})


func remove_build(i: int) -> void:
	if i >= 0 and i < Game.me.builds.size():
		print("opengw skills: build '%s' removed" % Game.me.builds[i].name)
		Game.me.builds.remove_at(i)

