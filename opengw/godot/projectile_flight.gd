extends RefCounted
## Parity batch 5 (client 0x7e93a0, 0x7fdc10): where a shot is aimed. Every number is a constants.json knob.
const Game := preload("res://game.gd")
const Content := preload("res://content.gd")


static func aim_above() -> float:
	## Aim height above the target's ground, world units (client 0x7fdc10: terrain height minus 24.0, z down).
	return Content.knob("proj_aim_above") * Game.SCALE


static func nudged(from: Vector3, to: Vector3) -> Vector3:
	## Shooter and target on the same XY: the target moves +1.0 in game x and y (client 0x7e93a0).
	if is_equal_approx(from.x, to.x) and is_equal_approx(from.z, to.z):
		var n: float = Content.knob("proj_same_xy_nudge") * Game.SCALE
		to += Vector3(n, 0.0, -n)
	return to
