extends RefCounted
## M1: the per-skill table of Py4GW_Reforged HeroAI (custom_skill_src/*.py, commit 8aac606, see THIRD-PARTY.md), read in its own format with a plain line reader: no schema of ours, no converter.
## A block is `skill = CustomSkill()` .. `skill_data[skill.SkillID] = skill`; each `skill.<Field> = <value>` and `skill.Conditions.<Field> = <value>` line inside it sets a field over CastConditions' defaults.
## The value is a number, True/False, a string, an enum read (SkillType.X.value, Skilltarget.X.value, SkillNature.X.value, Range.X.value), GLOBAL_CACHE.Skill.GetID("Name") (with an optional `or <id>`),
## or a list of those. The enums are HeroAI's types.py; GetID is the skill's name with underscores for spaces.

const Content := preload("res://content.gd")

const FILES := ["warrior", "ranger", "monk", "necromancer", "mesmer", "elementalist", "assassin", "ritualist", "paragon", "dervish", "pve"]
const TARGET := ["Enemy", "EnemyCaster", "EnemyMartial", "EnemyMartialMelee", "EnemyMartialRanged", "Ally", "AllyCaster", "AllyMartial", "AllyMartialMelee", "AllyMartialRanged", "OtherAlly", "DeadAlly", "Self", "Corpse", "Minion", "Spirit", "Pet", "AllyNPCByModel", "MinionOrAllyNonEnchanted", "MinionNonEnchanted", "AllyNonEnchanted", "ExploitableCorpse", "EnemyClustered", "EnemyAttacking", "EnemyCasting", "EnemyCastingSpell", "EnemyInjured", "EnemyConditioned", "EnemyHexed", "EnemyDegenHexed", "EnemyEnchanted", "EnemyMoving", "EnemyKnockedDown", "EnemyBleeding", "EnemyPoisoned", "EnemyCrippled", "EnemyHealthy", "EnemyCastingSpellOrChant", "AllyWeaponSpell", "NonWeaponSpelledAlly", "ResurrectionAlly", "HexedAlly", "EnemyNotNearby", "", "SplinterWeapon"]
const NATURE := ["Offensive", "Enchantment_Removal", "Healing", "Hex_Removal", "Condi_Cleanse", "Buff", "EnergyBuff", "Neutral", "SelfTargeted", "Resurrection", "Interrupt", "CustomA", "CustomB", "CustomC", "CustomD", "CustomE", "CustomF", "CustomG", "CustomH", "CustomI", "CustomJ", "CustomK", "CustomL", "CustomM", "CustomN", "OffensiveA", "OffensiveB", "OffensiveC"]
const TYPE := {"Bounty": 1, "Scroll": 2, "Stance": 3, "Hex": 4, "Spell": 5, "Enchantment": 6, "Signet": 7, "Condition": 8, "Well": 9, "Skill": 10, "Ward": 11, "Glyph": 12, "Title": 13, "Attack": 14, "Shout": 15, "Skill2": 16, "Passive": 17, "Environmental": 18, "Preparation": 19, "PetAttack": 20, "Trap": 21, "Ritual": 22, "EnvironmentalTrap": 23, "ItemSpell": 24, "WeaponSpell": 25, "Form": 26, "Chant": 27, "EchoRefrain": 28, "Disguise": 29}
const RANGE := {"Touch": 144.0, "Adjacent": 166.0, "Nearby": 252.0, "Area": 322.0, "Earshot": 1012.0, "Spellcast": 1248.0, "Spirit": 2500.0, "SafeCompass": 4800.0, "Compass": 5000.0}

static var _table := {}
static var _unresolved := []


static func conditions_default() -> Dictionary:
	## HeroAI's CastConditions.__init__ (custom_skill_src/skill_types.py).
	return {"IsAlive": true, "HasCondition": false, "HasBleeding": false, "HasBlindness": false, "HasBurning": false, "HasCrackedArmor": false, "HasCrippled": false, "HasDazed": false, "HasDeepWound": false,
		"HasDisease": false, "HasPoison": false, "HasWeakness": false, "HasWeaponSpell": false, "WeaponSpellList": [], "AllowOverlapWeaponSpell": false, "HasEnchantment": false, "EnchantmentList": [],
		"HasDervishEnchantment": false, "HasHex": false, "HexList": [], "HasChant": false, "ChantList": [], "IsCasting": false, "CastingSkillList": [], "IsKnockedDown": false, "IsMoving": false,
		"IsAttacking": false, "IsHoldingItem": false, "RequiresSpiritInEarshot": false, "SharedEffects": [], "RequireWeapon": "", "TargetingStrict": true, "SelfFirst": false, "ModelIDFilter": 0,
		"LessLife": 0.0, "MoreLife": 0.0, "LessEnergy": 0.0, "LessSelfEnergyPercentage": 0.0, "Overcast": 0.0, "SacrificeHealth": 0.0, "SacrificePercent": 0.0, "MinHealthAfterSacrificePercent": 0.0,
		"MinHealthAfterSacrificeAbsolute": 0, "IsPartyWide": false, "PartyWideArea": 0, "UniqueProperty": false, "IsOutOfCombat": false, "AllowRecastAtLife": 0.0, "CloseToAggro": false,
		"EnemiesInRange": RANGE.Area, "EnemyCount": 0, "AlliesInRange": 0, "AlliesInRangeArea": RANGE.Area, "SpiritsInRange": 0, "SpiritsInRangeArea": RANGE.Area, "MinionsInRange": 0, "MinionsInRangeArea": RANGE.Area}


static func _norm(n: String) -> String:
	## A name as HeroAI writes it (underscores for spaces) and the user's text writes it (spaces, apostrophes, a "!") meet at its letters and digits.
	var out := ""
	for c in n.to_lower():
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
	return out


static func _names() -> Dictionary:
	## HeroAI's GetID(name): the skill whose name, spaces for underscores, matches; the lowest id when a name repeats.
	var out := {}
	for k in Content._ref("skills").keys():
		var n := Content.skill_name(int(k))
		if n.begins_with("Skill "):
			continue
		var key := _norm(n)
		if not out.has(key) or int(k) < out[key]:
			out[key] = int(k)
	return out


static func _value(txt: String, names: Dictionary):
	var t := txt.strip_edges()
	var cut := t.find("  #")
	if cut >= 0:
		t = t.substr(0, cut).strip_edges()
	elif t.find(" #") >= 0:
		t = t.substr(0, t.find(" #")).strip_edges()
	if t == "True" or t == "False":
		return t == "True"
	if t.begins_with("\""):
		return t.trim_prefix("\"").trim_suffix("\"")
	if t.begins_with("["):
		var out := []
		var inner := t.trim_prefix("[").trim_suffix("]").strip_edges()
		if inner != "":
			for p in inner.split(","):
				out.append(_value(p, names))
		return out
	if t.contains(" or "):
		var parts := t.split(" or ")
		var first = _value(parts[0], names)
		return first if first != 0 else _value(parts[1], names)
	if t.begins_with("GLOBAL_CACHE.Skill.GetID("):
		var nm := t.trim_prefix("GLOBAL_CACHE.Skill.GetID(\"").trim_suffix("\")")
		if not names.has(_norm(nm)):
			_unresolved.append(nm)
			return 0
		return names[_norm(nm)]
	for pre in ["SkillType.", "Skilltarget.", "SkillNature.", "Range."]:
		if t.begins_with(pre):
			var nm := t.trim_prefix(pre).trim_suffix(".value")
			match pre:
				"SkillType.": return TYPE[nm]
				"Skilltarget.": return TARGET.find(nm)
				"SkillNature.": return NATURE.find(nm)
				"Range.": return RANGE[nm]
	return float(t) if t.contains(".") else int(t)


static func load_all() -> Dictionary:
	## {skill id: {SkillID, SkillType, TargetAllegiance, Nature, Conditions: {...}, SkillLock, ...}}, built once.
	if not _table.is_empty():
		return _table
	var names := _names()
	for f in FILES:
		var cur := {}
		for raw in FileAccess.get_file_as_string("res://opengw-core/heroai/%s.py" % f).split("\n"):
			var l := raw.strip_edges()
			if l.begins_with("#"):
				continue
			if l == "skill = CustomSkill()":
				cur = {"SkillID": 0, "SkillType": TYPE.Skill, "TargetAllegiance": 0, "Nature": 0, "Conditions": conditions_default(), "SkillLock": false, "SkillLockAftercastMs": 0, "SpikeLock": false, "CoordinatesViaWhiteboard": false}
			elif l.begins_with("skill_data[skill.SkillID]"):
				if int(cur.SkillID) > 0:
					_table[int(cur.SkillID)] = cur
				cur = {}
			elif l.begins_with("skill.") and not cur.is_empty():
				var eq := l.find(" = ")
				var key := l.substr(6, eq - 6)
				var v = _value(l.substr(eq + 3), names)
				if key.begins_with("Conditions."):
					cur.Conditions[key.substr(11)] = v
				else:
					cur[key] = v
	return _table


static func unresolved() -> Array:
	return _unresolved
