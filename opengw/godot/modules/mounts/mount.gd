extends Node
## Mounts module (docs/MOUNTS.md): the rider's mount, rules only. Summon takes mount_summon seconds standing still;
## attacks, skills, damage, outposts, zone changes, death and knockdowns dismount (forced: mount_cooldown before the
## next). While mounted the speed is mount_speed (mult()). The model under the rider is the client's.
## MNT-4 (follow()): a hero or henchman (actor.gd) rides while it heels a mounted leader;
## a target, a knockdown, control or the leader dismounting puts it on foot. Its speed comes from actor.gd _keep_up.

const Game := preload("res://game.gd")  # by path, so a fresh checkout runs without an editor import
const Content := preload("res://content.gd")

var player
var on := false
var _summon := 0.0  # seconds left of a summon, 0 = none
var _cooldown := 0.0
var follower := false  # player is a party actor that rides with its leader (follow())


func setup(p) -> void:
	player = p


func follow(a) -> void:
	## Follower mode: no key, no summon time.
	player = a
	follower = true


func mult() -> float:
	return minf(Content.knob("mount_speed"), Content.knob("mount_max_speed")) if on else 1.0


func toggle() -> void:
	if on:
		dismount("key", false)  # your own choice: no cooldown (only forced dismounts have one)
	elif _summon <= 0.0:
		summon()


func summon() -> void:
	if player.outpost or player._dead or _cooldown > 0.0:
		print("opengw mount: can't mount now (%s)" % ("outpost" if player.outpost else "dead" if player._dead else "cooldown %.1f s" % _cooldown))
		return
	_summon = Content.knob("mount_summon")
	print("opengw mount: summoning (%.1f s)" % _summon)


func dismount(why: String, forced := true) -> void:
	if _summon > 0.0:
		_summon = 0.0
		print("opengw mount: summon cancelled (%s)" % why)
		return
	if not on:
		return
	on = false
	preload("res://events.gd").emit("spawn", player, {kind = "mount", on = false})
	if forced:
		_cooldown = Content.knob("mount_cooldown")
	print("opengw mount: %soff (%s)%s" % [player.display_name + " " if follower else "", why, ", cooldown %.0f s" % _cooldown if forced else ""])


func _mount() -> bool:
	on = true
	preload("res://events.gd").emit("spawn", player, {kind = "mount", on = true})
	if follower:
		print("opengw mount: %s rides with the leader" % player.display_name)
		return true
	print("opengw mount: on, speed %.0f u/s" % [player.run_speed * mult() / Game.SCALE])
	return true


func _physics_process(dt: float) -> void:
	_cooldown = maxf(_cooldown - dt, 0.0)
	if on and player.effects.knocked_down():
		dismount("knockdown")
	if follower:
		var lm = player._leader().get("mount") if player.alive() else null
		var lead_on: bool = lm != null and lm.on
		if lead_on and not on and player.target == null and player.controller == null and _cooldown <= 0.0:
			_mount()
		elif on and not (lead_on and player.target == null and player.controller == null):
			dismount("leader off" if not lead_on else "fighting" if player.target else "controlled", false)
		return
	if _summon > 0.0:
		if player.velocity.length() > 0.1 or player.attacking:
			dismount("moved")
			return
		_summon -= dt
		if _summon <= 0.0:
			_mount()
