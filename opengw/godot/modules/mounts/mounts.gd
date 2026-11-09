## Mounts module (modules/mounts/module.json, feature mount): the hooks core asks. The rider's mount is a node
## (mount.gd, next to this file; rules only) on player.gd / actor.gd `mount`; with the module off there is none and every answer
## below is the default (on foot, speed x1). Mounted speed has its own hook `mount_mult`: the sprint module answers
## `speed_mult` and the first module wins on a hook name, so the two never share one.

const Content := preload("res://content.gd")


func mount_attach(a, kind: String) -> void:
	## kind "" = the local player (key, summon time); an actor's ai.kind otherwise (followers; pets don't ride).
	if a.mount != null or kind == "pet":
		return
	a.mount = load(Content.module_dir("mounts").path_join("mount.gd")).new()
	a.add_child(a.mount)
	if kind == "":
		a.mount.setup(a)
	else:
		a.mount.follow(a)


func mount_mult(a) -> float:
	var m = a.get("mount") if a != null else null
	return m.mult() if m else 1.0


func mounted(a, summoning := false) -> bool:
	return a.mount != null and (a.mount.on or (summoning and a.mount._summon > 0.0))


func dismount(a, why: String) -> void:
	if a.mount:
		a.mount.dismount(why)


func mount_toggle(a) -> void:
	a.mount.toggle()
