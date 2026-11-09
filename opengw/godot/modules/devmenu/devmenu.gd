## Dev menu module (modules/devmenu/module.json, feature devmenu): core calls the fan-out hook zone_ui once the zone
## is up; the verb node joins the zone and is returned (core keeps it for the test harness). It also runs the dev
## verbs (dev.gd) for /dev in chat.

const Content := preload("res://content.gd")

var menu  # this zone's verb dispatcher (dev.gd)


func dev_build() -> bool:
	return true


func zone_ui(main):
	menu = preload("res://modules/devmenu/dev.gd").new()  # the verb dispatcher
	menu.main = main
	main.add_child(menu)
	var id := pending(OS.get_cmdline_user_args())  # --scenario=<id>: the row's steps, once the client is up
	if id != "":
		_scenario.call_deferred(main, id)
	return menu


static var _scenario_ran := false  # static: it outlives the zone reloads of one launch


static func pending(args: Array) -> String:
	## The scenario this launch still owes, once: a zone hop reloads the scene and this hook runs again, the scenario does not.
	for a in args:
		if String(a).begins_with("--scenario=") and not _scenario_ran:
			_scenario_ran = true
			return String(a).get_slice("=", 1)
	return ""


func _scenario(main, id: String) -> void:
	var b = main.get_node_or_null("Bridge")
	while Content.feature("bridge") and (b == null or not b.is_ready):
		await main.get_tree().create_timer(0.5).timeout
		b = main.get_node_or_null("Bridge")
	await main.get_tree().create_timer(3.0).timeout
	menu.run("scenario", [id])


func chat_cmd(cmd: String, arg: String) -> String:
	## Hook (chatlog.gd): /dev <verb> [args] runs a row of dev_verbs.json, /dev alone lists them.
	return menu.chat(arg) if cmd == "dev" and is_instance_valid(menu) else ""



