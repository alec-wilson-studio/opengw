extends RefCounted
## FX-2: the one named event list rules subscribe to (with fx.gd, the API a spell-scripting layer builds on: names and
## data stay stable and plain). emit(name, who, data) delivers to the subscriptions on who; a two-sided event (an
## attack) is emitted on both sides. Every side gets the same events (you, allies, foes).
## Names and data: cast_start / cast_finish {skill_id, target}; attack_start {attacker, target, skill_id, bonus,
## arrows, flight_mult, dmg_mult, splash} (the attacker only: a subscriber may change the attack's numbers);
## swing_start {attacker, target, wt, fly, hit_in} (a ranged swing begins: the release is half the action time away, the hit fly later, hit_in seconds from now);
## attack_hit {attacker, target, skill_id, amount}; arrow_landing {attacker, target, skill_id, dodged, bow} (a shot lands,
## before its damage: the bow's own fire is at this point);
## attack_miss / attack_blocked {attacker, target, skill_id}; damage_taken {amount, by, dtype}; effect_start {skill_id, by};
## effect_end {skill_id, early}; condition_added {condition, seconds}; knocked_down {by}; tick {seconds}; death {by}.

const NAMES := ["cast_start", "cast_finish", "attack_start", "swing_start", "attack_hit", "arrow_landing", "attack_miss", "attack_blocked", "damage_taken",
	"effect_start", "effect_end", "condition_added", "knocked_down", "tick", "death"]
static var tap := Callable()  # the bridge module's ear: tap(name, who, data) hears every emit, subscribers or not
const META := "fx_subs"  # on the bearer: {key: {names, until, handler, skill}}; key = skill id, or "skill:hook" for a record hook


## Subscribes skill skill_id to the named events on who for seconds (handler(name, who, data, ...bound)). hook = the
## record's hook index (-1: the skill's own subscription); a skill can hold several hooks, each its own entry.
static func subscribe(who, skill_id: int, names: Array, seconds: float, handler: Callable, hook := -1) -> void:
	## Skill skill_id hears these events on who for seconds (INF: until it unsubscribes); handler(name, who, data, ...bound).
	## Keyed by skill id (and hook index) on the bearer: the same skill and hook again (any caster) replaces it, as a recast
	## renews an effect.
	if who == null or not is_instance_valid(who):
		return
	var subs: Dictionary = who.get_meta(META) if who.has_meta(META) else {}
	var key = skill_id if hook < 0 else "%d:%d" % [skill_id, hook]
	subs[key] = {names = names, until = load("res://actor.gd").game_s() + seconds, handler = handler, skill = skill_id}
	who.set_meta(META, subs)


## Removes every subscription of skill skill_id on who (its events stop reaching it).
static func unsubscribe(who, skill_id: int) -> void:
	## Every entry of skill skill_id on who goes (its effect ended, or it no longer applies).
	if who != null and is_instance_valid(who) and who.has_meta(META):
		var subs: Dictionary = who.get_meta(META)
		for key in subs.keys():
			if subs[key].skill == skill_id:
				subs.erase(key)
		if subs.is_empty():
			who.remove_meta(META)


## Removes one record hook (skill skill_id's hook index) on who; its other hooks keep listening.
static func unsubscribe_hook(who, skill_id: int, hook: int) -> void:
	if who != null and is_instance_valid(who) and who.has_meta(META):
		var subs: Dictionary = who.get_meta(META)
		subs.erase("%d:%d" % [skill_id, hook])
		if subs.is_empty():
			who.remove_meta(META)


## Delivers the event name about who to the subscriptions on it (data as the event lists it).
static func emit(name: String, who, data := {}) -> void:
	## Deliver event name about who to its subscriptions (cheap when there are none: the common case).
	if tap.is_valid():
		tap.call(name, who, data)
	if who == null or not is_instance_valid(who) or not who.has_meta(META):
		return
	var subs: Dictionary = who.get_meta(META)
	var now: float = load("res://actor.gd").game_s()
	for key in subs.keys():
		var s: Dictionary = subs.get(key, {})
		if s.is_empty():
			continue
		if now > float(s.until):
			subs.erase(key)
			continue
		if name in s.names and s.handler.is_valid():
			s.handler.call(name, who, data)
	if subs.is_empty() and who.has_meta(META):
		who.remove_meta(META)
