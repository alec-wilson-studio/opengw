## MOD-1: the seam from core to module code. An enabled module that ships modules/<id>/<id>.gd (a plain RefCounted
## script, GDScript only, acting through the same shared calls as the skill scripts) answers named hooks; core asks
## with Hooks.ask(hook, args, default) and gets the default when no enabled module has that method.
## (Named ask: Object.call is taken; not mods.gd: that is the weapon-upgrade table.)

const Content := preload("res://content.gd")  # the module cache and code guard live in Content.kit (addons/modkit)


static func has(hook: String) -> bool:
	return Content.kit.has(hook)


static func ask(hook: String, args := [], default = null):
	return Content.kit.ask(hook, args, default)


static func each(hook: String, args := []) -> Array:
	return Content.kit.each(hook, args)
