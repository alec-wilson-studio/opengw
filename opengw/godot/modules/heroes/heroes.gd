## Heroes module (modules/heroes/module.json, feature generated_party): the roster's heroes and generated henchmen, their attributes,
## XP, secondary profession, gear and dismissal. Core (party_ai.gd, party.gd, player.gd) reaches these through
## Hooks.ask; with the module off the hooks return their defaults. The party engine (recruit, respawn, AI) stays in core.

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const SkillUser := preload("res://skill_user.gd")
const Generic := preload("res://generic_skill.gd")
const Skills := preload("res://skills.gd")
const PartyAI := preload("res://party_ai.gd")
const Mods := preload("res://mods.gd")
const MODES := ["guard", "aggressive", "avoid"]  # PARTY.md behaviour modes


static func hero_professions(m: Dictionary) -> Array:
	## SEC-3: a generated hero's primary, then its secondary when it has one (record "secondary", 0 none).
	var p := int(m.get("profession", 0))
	var s := int(m.get("secondary", 0))
	return [p] + ([s] if s > 0 and s != p else [])


static func hero_attr_names(m: Dictionary) -> Array:
	## SEC-3 (wiki "Secondary profession": no access to the secondary's primary attribute): the hero's attributes.
	var pr := hero_professions(m)
	return Content.attributes(pr[0]) + (Content.attributes(pr[1]).slice(1) if pr.size() > 1 else [])


static func hero_skills(m: Dictionary) -> Array:
	## SEC-3: the skills a hero's bar can take: its primary's and its secondary's.
	var out: Array = []
	for pr in hero_professions(m):
		out += Content.profession_skills(pr).map(func(i): return int(i))
	return out


static func set_hero_secondary(m: Dictionary, prof: int) -> void:
	## SEC-3 (wiki: "Heroes can switch to any secondary profession"): prof (0 or the primary: none). The old secondary's
	## attribute ranks go (their points come back) and its skills leave the hero's bar.
	if prof == int(m.get("profession", 0)):
		prof = 0
	var old: int = hero_professions(m)[1] if hero_professions(m).size() > 1 else 0
	if old == prof:
		return
	if old > 0:
		var keep: Array = Content.profession_skills(int(m.get("profession", 0))).map(func(i): return int(i))
		for a in Content.attributes(old).slice(1):
			m.get("attrs", {}).erase(a)
		m.bar = m.get("bar", []).filter(func(i): return int(i) == 0 or keep.has(int(i)) or not Content.profession_skills(old).has(int(i)))
	m.secondary = maxi(prof, 0)
	print("opengw party: %s's secondary profession: %s" % [m.get("name", "?"), Content.profession_name(prof) if prof > 0 else "none"])


static func points_free(attrs: Dictionary, lvl: int) -> int:
	## A hero's unspent attribute points: progression attribute_points at its level minus attribute_costs (player.gd rule).
	var pr: Dictionary = Content.data("progression")
	var spent := 0
	for a in attrs:
		spent += 0 if int(attrs[a]) == 0 else int(pr.attribute_costs[int(attrs[a]) - 1].total)
	return int(pr.levels[clampi(lvl, 1, Content.max_level())].attribute_points) - spent


static func auto_attrs(m: Dictionary) -> Dictionary:
	## Spend a generated hero's free points: one rank at a time on the lowest of its bar's attributes (the most used
	## first), while affordable, up to 12. Ranks already set stay. A hero marked attrs_own is left as she is.
	var attrs: Dictionary = {}
	for a in m.get("attrs", {}):
		attrs[a] = int(m.attrs[a])
	if m.get("attrs_own", false):  # spec: a hero the player has driven spends her own points (the client's window, bridge ally.gd spend)
		return attrs if points_free(attrs, int(m.get("level", 1))) >= 0 else {}  # a run's start takes her level back: her ranks go, as the player's do
	var use := {}
	for id in m.get("bar", []):
		var at = SkillUser.skill(int(id)).get("attribute")
		if at:
			use[at] = use.get(at, 0) + 1
	var order: Array = use.keys()
	order.sort_custom(func(x, y): return use[x] > use[y])
	while order:
		order.sort_custom(func(x, y): return attrs.get(x, 0) < attrs.get(y, 0) or (attrs.get(x, 0) == attrs.get(y, 0) and use[x] > use[y]))
		var raised := false
		for a in order:
			var r: int = attrs.get(a, 0)
			if r < 12:
				attrs[a] = r + 1
				if points_free(attrs, int(m.get("level", 1))) >= 0:
					raised = true
					break
				attrs[a] = r
		if not raised:
			break
	return attrs


static func set_hero_rank(m: Dictionary, attr: String, r: int) -> String:
	## The party window's +/- on a hero (outposts): "" or why not.
	var attrs: Dictionary = m.get("attrs", {}).duplicate()
	attrs[attr] = clampi(r, 0, int(Content.knob("attr_rank_max")))
	if points_free(attrs, int(m.get("level", 1))) < 0:
		return "Not enough attribute points"
	m.attrs = attrs
	print("opengw party: %s %s %d (%d points free)" % [m.get("name", m.id), attr, attrs[attr], points_free(attrs, int(m.get("level", 1)))])
	return ""


static func _level_for(xp: int) -> int:
	## player.gd level_for (no preload: player.gd loads this file).
	var lv: Array = Content.data("progression").levels
	var l := 1
	while l < Content.max_level() and xp >= lv[l + 1].total_xp:  # LV-2
		l += 1
	return l


static func hero_xp(tree: SceneTree, amount: int) -> void:
	## Heroes module: every hero in the party earns the XP you earn (kills by anyone, quests) and levels up on the
	## progression table: health from it; a generated hero's armor from member_armor (HN-1). Henchmen stay.
	if amount <= 0:
		return
	var nodes := tree.get_nodes_in_group("party").filter(func(a):
		var ai = a.get_node_or_null("PartyAI")
		return ai != null and ai.kind == "hero")
	var lv: Array = Content.data("progression").levels
	if nodes.is_empty():  # in an outpost the party is records only
		for m in Game.me.party:
			if m.get("kind") == "hero":
				var l := clampi(int(m.get("level", 1)), 1, Content.max_level())
				m.xp = int(m.get("xp", lv[l].total_xp)) + amount
				m.level = maxi(l, _level_for(m.xp))
				if m.level > l:
					if m.has("profession"):
						m.attrs = auto_attrs(m)  # the new points go where the bar needs them
					print("opengw party: %s reaches level %d (xp %d)" % [m.name, m.level, m.xp])
		return
	for a in nodes:
		var xp: int = int(a.get_meta("xp", lv[clampi(a.level, 1, Content.max_level())].total_xp)) + amount
		set_hero_level(a, maxi(a.level, _level_for(xp)), xp, Game.me.party)


static func set_hero_level(a, n: int, xp: int, party: Array) -> void:
	## Hero a, walking with you, to level n with xp: up a level at a time as hero_xp earns it, or down at a run's or act's
	## start (bridge ally kit; author: every run and act starts at level 1). Health and armor follow each level; party (its
	## player's, by the caller) is the save's copy, so a quit out here keeps it.
	var lv: Array = Content.data("progression").levels
	var up: bool = n > a.level
	a.set_meta("xp", xp)
	while a.level != n:
		a.level += 1 if up else -1
		var hp: int = a.scaled_health(lv[a.level].base_health, a.vit) + int(a.get_meta("upg_health", 0)) \
			if a.has_meta("profession") else a.max_health - a.effects.health_bonus()  # DP-2, MO-2
		a.effects.level_health(hp, up)  # DS-8: health rises by the level's step (down: only clamped); a skill's bonus stays on top
		if a.has_meta("profession"):
			a.armor = PartyAI.member_armor(a.level, int(a.get_meta("profession")))  # HN-1
			a.armors["piercing"] = a.armor
		print("opengw party: %s %s level %d (%d hp, xp %d)" % [a.display_name, "reaches" if up else "back to", a.level, a.max_health, xp])
	for m in party:
		if m.get("record") == a.get_meta("record", ""):
			var moved: bool = a.level != int(m.get("level", 1))
			m.xp = xp
			m.level = a.level
			if moved and m.has("profession"):
				m.attrs = auto_attrs(m)  # the points go where the bar needs them
				a.set_meta("attrs", m.attrs)


static func hero(r: Dictionary, level: int, kind := "hero") -> Dictionary:
	## H-1: a hero (editable bar, behaviour, flag) from its roster row (constants.json roster; a test's {id, profession}):
	## the row's profession, sex, bar and weapon; with no bar the client exe table's (auto_bar: the starter kit is TBD by
	## author), with no weapon its profession's starter. A henchman (AI-only, fixed bar) is the same with kind "henchman".
	var pr := int(r.profession)
	var label := Content.profession_name(pr) if Content.profession_name(pr) else "Profession %d" % pr
	var ap: Array = Content.value("roster", {}).get("appearances", []).filter(func(a): return a.id == r.get("appearance"))
	var m := {id = r.id, record = r.id, kind = kind, profession = pr, sex = ("female" if int(ap[0].sex) == 1 else "male") if ap else ("male" if pr % 2 else "female"),
		mode = "guard", bar = r.bar.map(func(i): return int(i)) if r.has("bar") else auto_bar(pr), disabled = [], name = "%s %s" % [label, kind], level = level}
	if r.has("weapon"):
		m.weapon = r.weapon
	m.attrs = auto_attrs(m)  # its ranks (skills.gd rank); a hero's are yours to change in the party window
	return m


static func auto_bar(pr: int) -> Array:
	## Up to 8 of profession pr's skills the AI can use (ai_tags), heals first (at most gen.heals), then animate skills
	## (at most gen.minions, MN-2), then attacks, then
	## buffs, by id (up to generated_party.adrenal adrenal attacks after the first energy one); no elites or chains, and weapon skills only for its starter weapon's type.
	var g: Dictionary = Content.value("generated_party", {})
	var weapons: Dictionary = Content.value("starter_weapon", {})
	var wid: String = weapons.get(str(pr), weapons.get("default", ""))
	var wt: Array = Content.data("items").filter(func(it): return it.id == wid).map(func(it): return Content.txt(it.get("weapon_type", "")))
	var bit := int(Skills.weapon_bits().get(wt[0] if wt else "", 0))  # WB-1
	var heals := []
	var rest := []
	var control := []  # CT-3: attacks that only knock down or hinder (no damage), after the damage ones
	var buffs := []
	var prots := []  # AT-3: ally protections, at most generated_party.prots (after the heals)
	var minions := []  # MN-2: animate skills, at most generated_party.minions (after the heals)
	var tools := []  # AI-7: a trap, glyph, block stance, next-attack charge or well, at most generated_party.tools (1)
	var adrenal := []  # AD-2: adrenal attacks, used once charged (skill_user.gd)
	var ids: Array = Content.profession_skills(pr)
	ids.sort()
	for id in ids:
		var sk := SkillUser.skill(id)
		if sk.get("elite", false) or int(sk.get("combo_req", 0)) or (int(sk.get("weapon_req", 0)) and not int(sk.weapon_req) & bit) \
				or SkillUser.tags(id).get("bow", false) or SkillUser.tags(id).get("pet_only", false) \
				or float(sk.get("energy_cost", 0) if sk.get("energy_cost") != null else 0) > float(preload("res://player.gd").energy_for(pr)[0]):  # EN-2: its own pool
			continue
		var tl := PartyAI.ai_tags(id)
		if "trap" in tl or "defend" in tl or "well" in tl or int(sk.get("type", -1)) == preload("res://glyph.gd").TYPE \
				or preload("res://skill_defs.gd").rules(id).has("next"):
			tools.append(id)  # AI-7 (GUESSES.md: the generated bar rule)
		elif "heal" in tl or "res" in tl:
			heals.append(id)
		elif "prot" in tl:
			prots.append(id)
		elif ("attack" in tl or "cond" in tl) and Skills.adrenaline_points(sk) > 0:
			adrenal.append(id)
		elif "attack" in tl or "cond" in tl:
			(control if control_only(id) else rest).append(id)
		elif "buff" in tl:
			buffs.append(id)
		elif "minion" in tl:
			minions.append(id)
	var a := int(g.get("adrenal", 2))  # AD-2: up to this many after the first energy attack (a foe's single skill stays it)
	return (heals.slice(0, int(g.get("heals", 2))) + prots.slice(0, int(g.get("prots", 1))) + minions.slice(0, int(g.get("minions", 1))) + tools.slice(0, int(g.get("tools", 1))) + rest.slice(0, 1) + adrenal.slice(0, a) + rest.slice(1) + control + buffs).slice(0, 8)


func ai_modes(kind: String) -> Array:
	return MODES if kind == "hero" else []


static func control_only(id: int) -> bool:
	## CT-3: an approximate skill aimed at a foe that hinders (knockdown, a condition) but deals no damage, by its
	## description and the skill table's purpose (a spell also by its scale pair, 0 at every rank): bars take damage
	## skills before these.
	var sk := SkillUser.skill(id)
	var k := Generic.kind(sk)
	if not sk.get("generic", false) or not k in ["foe", "spell"]:
		return false
	var row = Content._ref("skills").get(str(id))
	var p = row.get("purpose") if row is Dictionary else null
	if preload("res://skill_defs.gd").rules(id).has("damage") or (p is Array and "damage" in p):
		return false
	var sc: Array = sk.get("scaling", [])
	return k == "foe" or (not sc.is_empty() and float(sc[0].r0) == 0.0 and float(sc[0].r12) == 0.0)


static func generated_offers(level: int, map := {}) -> Array:
	## H-1 (heroes module, off by default): with no pack records here, a henchman per profession with a body size and
	## skills, then the roster's heroes open at the start (default_unlocked, no tbd). A map that names its "allows" (a
	## pack) gets only those kinds; opengw-core maps name none, so both.
	var out := []
	for pr in range(1, 11) if not map.has("allows") or "henchmen" in map.allows else []:
		if Content.data("body_sizes").has("prof%d_male" % pr) and not Content.profession_skills(pr).is_empty():
			out.append(hero({id = "gen_henchman_%d" % pr, profession = pr}, level, "henchman"))
	var open: Array = Content.value("roster", {}).get("heroes", []).filter(func(r): return r.get("default_unlocked") and not r.has("tbd"))
	return out + (open.map(func(r): return hero(r, level)) if not map.has("allows") or "heroes" in map.allows else [])


static func give_weapon(m: Dictionary, item_name: String) -> String:
	## H-3 (heroes module): a weapon from your bag to a generated hero ("" = back to its starter weapon); its old one
	## goes back to the bag. Returns "" or why not.
	var Player := load("res://player.gd")
	var w: Dictionary = Player.item(item_name) if item_name else {}
	if item_name and not w.get("weapon_type"):
		return "%s is not a weapon" % item_name
	if not Player.usable_by_you(w):  # WP-6: yours (customized for you) your heroes can use; another character's not
		return "%s is customized for another character" % item_name
	var stack: Array = Game.me.bag.filter(func(st): return st[0] == item_name)
	if item_name and stack.is_empty():
		return "No %s in your bag" % item_name
	var oh: Dictionary = Player.item_by_id(Content.txt(m.get("offhand", ""))) if w.get("two_handed", false) else {}
	var old: Dictionary = Player.item_by_id(String(m.weapon)) if m.get("weapon") else {}
	var room: int = Content.knob_min1("bag_slots") - Game.me.bag.size() + (1 if item_name and int(stack[0][1]) <= 1 else 0)
	if (1 if old else 0) + (1 if oh else 0) > room:  # WP-5: its old weapon and (two-handed) its off-hand come back
		return "Your bag is full"
	if item_name:  # out of the bag first, so its slot is free for what comes back
		stack[0][1] -= 1
		if stack[0][1] <= 0:
			Game.me.bag.erase(stack[0])
	if old:
		Player.add_item(old.name)
	if oh:  # WP-5 (as WP-3b): a two-handed weapon sends its off-hand item to your bag
		Player.add_item(oh.name)
	if item_name:
		m.weapon = w.id
	else:
		m.erase("weapon")
	if oh:
		m.erase("offhand")
		print("opengw party: %s's %s comes back to your bag (%s is two-handed)" % [m.get("name", m.id), oh.name, w.name])
	_refresh_hero(m)
	print("opengw party: %s now wields %s" % [m.get("name", m.id), w.get("name", "its starter weapon")])
	return ""


static func wield(m: Dictionary, weapon_id: String, room: int) -> Variant:
	## gauntlet warp (chests grant): give_weapon's swap for a weapon from no bag of the engine's (the caller's own bag takes what comes back): m wields
	## weapon_id at once; its old weapon and (two-handed, WP-5) its off-hand come off. Returns their ids for the caller's bag, or null (nothing done)
	## when room (the caller's free bag slots) can't hold them.
	var Player := load("res://player.gd")
	var w: Dictionary = Player.item_by_id(weapon_id)
	if not w.get("weapon_type"):
		return null
	var back := ([String(m.weapon)] if m.get("weapon") else []) + ([Content.txt(m.offhand)] if w.get("two_handed", false) and m.get("offhand") else [])
	if back.size() > room:
		return null
	m.weapon = String(w.id)
	if w.get("two_handed", false):
		m.erase("offhand")
	_refresh_hero(m)
	print("opengw party: %s now wields %s (%s back)" % [m.get("name", m.id), w.get("name", weapon_id), ", ".join(back) if back else "nothing"])
	return back


static func set_hero_mode(m: Dictionary, md: String) -> String:
	## HP-1: a hero's behaviour (MODES: guard / aggressive / avoid), on its record (saved with the party) and on the hero
	## walking with you. "" or why not.
	if m.get("kind") != "hero":
		return "Only heroes take a behaviour"
	if md not in MODES:
		return "No such behaviour"
	m.mode = md
	var tree := Engine.get_main_loop() as SceneTree
	for a in tree.get_nodes_in_group("party"):
		if a.get_meta("record", "") == m.get("record", "") and a.get_node_or_null("PartyAI"):
			a.get_node("PartyAI").set_mode(md)
	print("opengw party: %s behaviour %s" % [m.get("name", m.id), md])
	return ""


static func give_offhand(m: Dictionary, item_name: String) -> String:
	## WP-5: a shield or focus item from your bag to a hero's off-hand ("" = back to your bag); the one it had comes back.
	## WP-5b (as WP-3b, wiki "Equipment"): not while it wields a two-handed weapon (the item stays in your bag). "" or why not.
	var Player := load("res://player.gd")
	if m.get("kind") != "hero":
		return "Only heroes take an off-hand item"
	var it: Dictionary = Player.item(item_name) if item_name else {}
	if item_name and it.get("slot") != "offhand":
		return "%s is not an off-hand item" % item_name
	if item_name and PartyAI._body_record(m).get("weapon", {}).get("two_handed", false):
		return "%s wields a two-handed weapon" % m.get("name", m.id)
	var stack: Array = Game.me.bag.filter(func(st): return st[0] == item_name)
	if item_name and stack.is_empty():
		return "No %s in your bag" % item_name
	if not item_name and not m.get("offhand"):
		return "Nothing to take back there"
	if item_name:
		stack[0][1] -= 1
		if stack[0][1] <= 0:
			Game.me.bag.erase(stack[0])
	var was = m.get("offhand")
	if was and not Player.add_item(Player.item_by_id(String(was)).name):
		if item_name:
			Player.add_item(item_name)  # put it back: no room for the old one
		return "Your bag is full"
	if item_name:
		m.offhand = it.id
	else:
		m.erase("offhand")
	_refresh_hero(m)
	print("opengw party: %s's off-hand: %s" % [m.get("name", m.id), item_name if item_name else "none (back to your bag)"])
	return ""


static func hero_pieces(m: Dictionary) -> Dictionary:
	## HA-1: a hero's given armor as slot -> rating (items.json armor), from its record's armor_pieces (slot -> id).
	var Player := load("res://player.gd")
	var out := {}
	for slot in m.get("armor_pieces", {}):
		var it: Dictionary = Player.item_by_id(String(m.armor_pieces[slot]))
		if it:
			out[slot] = int(it.get("armor", 0))
	return out


static func give_armor(m: Dictionary, item_name: String) -> String:
	## HA-1: an armor piece from your bag to a hero; the piece it wore in that slot comes back to your bag. "" or why not.
	var Player := load("res://player.gd")
	var it: Dictionary = Player.item(item_name)
	var slot := Content.txt(it.get("slot", ""))
	if m.get("kind") != "hero":
		return "Only heroes take armor"
	if slot not in Player.ARMOR_SLOTS:
		return "%s is not armor" % item_name
	var stack: Array = Game.me.bag.filter(func(st): return st[0] == item_name)
	if stack.is_empty():
		return "No %s in your bag" % item_name
	stack[0][1] -= 1
	if stack[0][1] <= 0:
		Game.me.bag.erase(stack[0])
	var was = m.get("armor_pieces", {}).get(slot)
	if was and not Player.add_item(Player.item_by_id(String(was)).name):
		Player.add_item(item_name)  # put it back: no room for the old piece
		return "Your bag is full"
	if not m.has("armor_pieces"):
		m.armor_pieces = {}
	m.armor_pieces[slot] = it.id
	_refresh_hero(m)
	print("opengw party: %s now wears %s (%s)" % [m.get("name", m.id), item_name, slot])
	return ""


static func take_armor(m: Dictionary, slot: String) -> String:
	## HA-1: a hero's piece back to your bag. "" or why not.
	var Player := load("res://player.gd")
	var id = m.get("armor_pieces", {}).get(slot)
	if not id:
		return "Nothing to take back there"
	if not Player.add_item(Player.item_by_id(String(id)).name):
		return "Your bag is full"
	m.armor_pieces.erase(slot)
	_refresh_hero(m)
	print("opengw party: %s's %s comes back to your bag" % [m.get("name", m.id), slot])
	return ""


static func _refresh_hero(m: Dictionary) -> void:
	## HA-1: the hero walking with you wears it at once; HP-1: and wields its weapon at once (as at spawn).
	var tree := Engine.get_main_loop() as SceneTree
	var d := PartyAI._body_record(m) if m.has("profession") else {}
	for a in tree.get_nodes_in_group("party"):
		if a.get_meta("record", "") == m.get("record", ""):
			a.set_pieces(hero_pieces(m))
			a.dress(m.get("armor_pieces", {}))  # AM-1
			a.set_offhand(load("res://player.gd").item_by_id(Content.txt(m.get("offhand", ""))))  # WP-5
			if d.has("damage"):
				a.damage = d.damage
				a.attack_interval = float(d.attack_interval)
				a.melee = float(d.reach)
				a.weapon_type = String(d.weapon_type)
				a.damage_type = Content.txt(d.get("damage_type", ""))  # FW-1
				a.weapon = d.get("weapon", {})  # SW-2


static func dismiss_gear(record_id: String) -> void:
	for m in Game.me.party.filter(func(m): return m.get("record") == record_id and m.get("weapon")):
		give_weapon(m, "")  # its weapon comes back to your bag
	for m in Game.me.party.filter(func(m): return m.get("record") == record_id and m.get("offhand")):
		give_offhand(m, "")  # WP-5: its off-hand item too (no room: it stays with the record)
	for m in Game.me.party.filter(func(m): return m.get("record") == record_id and m.get("armor_pieces")):
		for slot in m.armor_pieces.keys():  # HA-1: its armor too; no room: at your feet, never lost
			if take_armor(m, slot) != "":
				var pl = (Engine.get_main_loop() as SceneTree).get_first_node_in_group("players")
				var d := Node3D.new()
				d.set_script(preload("res://loot.gd"))
				d.item = load("res://player.gd").item_by_id(String(m.armor_pieces[slot])).name
				pl.get_parent().add_child(d)
				d.global_position = pl.global_position
				d.set_meta("dropped_here", true)
				m.armor_pieces.erase(slot)
				print("opengw party: your bag is full: %s left at your feet" % d.item)
