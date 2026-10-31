## DS-1: what an approximate skill's numbers mean, read at runtime from the user's own skill description (the template
## TT-2 fills: %str1% the scale pair, %str2% the bonus pair, %str3% the duration pair). Only generic match words live
## here; nothing of the text is kept. English text only (Game.lang 0): other languages get no rules, and the skill
## keeps the plain approximation (generic_skill.gd). A rule read two ways in one description is dropped (lead: no
## guessing). Every effect it drives logs "approximate (from description)".
##   condition - "<condition> for %strN% second": the seconds (pair N) of a condition the skill table says it causes
##               (CT-3, DR-2: the text no longer decides whether it causes one)
##   degen     - "%strN% Health degeneration": a hex's pips
##   regen     - "%strN% Health regeneration": a buff's pips
##   damage    - "%strN% ... damage": which pair is a spell's or attack's damage
##   energy    - "gain %strN% Energy": the caster gains it when the skill lands (any condition on it read as met once)
##   move      - "move %strN%% faster": the bearer moves that much faster for the skill's duration (DS-2)
##   attack    - "attack %strN%% faster": the bearer's attack interval shrinks to match, for the duration (DS-2)
##   armor     - "+%strN% armor": the bearer has that much more armor for the duration (DS-3)
##   block     - "%strN%% chance to block": the bearer blocks that share of attacks for the duration (DS-4); BL-2:
##               block_flat - a fixed "N% chance to block"; block_projectile - "... block (incoming) projectiles": only those
##   next_spell / next_recharge - NT-1: a hex that acts on the foe's next spell (fails, the caster steals) or next skill
##               (+N s recharge), once ({side, steal, pair} / pair)
##   block_next - BL-3: "block the next [melee] attack [skill] against you": one block while it lasts ({melee, skill, gate})
##   steal     - "steal %strN% Health": the target loses it and the caster gains it when the skill lands (DS-4)
##   area_foes - with damage, a condition or degeneration: every other foe that close to the target gets it too. The
##               skill table's radius (skills.json area 156/240/312/1000, AR-2) when it is one of those; with area 0,
##               "foes adjacent / nearby / in the area" (formulas.json ranges adjacent 156, nearby 240, in_the_area
##               312) (DS-5); any other area number: none
##   area_dot  - area_foes with damage and "each/every second": the damage repeats once a second for the duration on
##               everyone in the area around the spot it was cast at (a ground effect; AO-1); dot_secs: a plain
##               "for N seconds" in the text is its duration (else the duration pair)
##   area_party - "allies/party members ... earshot", "party members" or "each ally / party member within earshot" (PW-1):
##               a buff goes on every party member in earshot
##   heal      - "heals ... for %strN%" (pair 1 or 2, no if/when): a generic spell heals for that pair, and heal or
##               damage alone in the text decides which a spell does, over the profession guess (DS-7)
##   drain     - "target foe loses %strN% energy" (no if/when/the next time): the foe target loses that much (DS-8)
##   energy_steal - "steal %strN% energy" (no if/when): up to that much of the foe's energy moves to the caster (DS-8)
##   max_health - "+%strN% maximum health" (no if/when): the bearer's max health rises for the duration, and its health
##               is clamped to the restored max when it ends (effects.gd "health" boost; not on maintained or ritual
##               skills, which have no timed end here) (DS-8)
##   self_heal - "you ... gain %strN% health" (no if/when; not regeneration): the caster heals that much, up to its max,
##               when the skill lands (an attack on its hit) (DS-9)
##   (interrupt and knockdown: from the skill table since DR-2: skills.json purpose "interrupt", causes "knockdown")
##   cure / unhex - "remove/cure/lose ... condition / hex": the bearer loses one (all with "all") (DS-6)
##   strip     - "remove/lose ... enchantment": the foe target loses one approximate enchantment (DS-6)
##   minion    - "exploit nearest corpse to animate a level %strN%": the nearest unused corpse becomes a minion of that
##               level (minion.gd) (MN-1)
##   dtype     - DT-1: "%strN% <type> damage" with one damage type word (docs/RULES.md "Damage types"): the skill's
##               damage type; "%strN% damage" (not "+%strN%": an attack's bonus) with no type word: "typeless"; two types: none (the
##               armor formula, as before)
##   penetration - DT-1: "N% armor penetration" (written "N%%"): the target's armor counts as (1 - N/100) of itself
##   gates     - CT-3: {condition id or "knockdown": gate} for one the skill table lists as caused, when every sentence
##               naming it is conditional ("if this attack hits" aside): ["has", <condition id>] when its if/when clause
##               names another condition (only on a foe that has it), else ["skip"] (a gate this engine can't judge)
##   unblockable - UB-1: "this attack / <name> cannot be blocked" or "is unblockable" (no duration): the skill's own attack
##               can't be blocked: "always", or when its if-clause holds ("self_enchanted", "target_enchanted",
##               "target_weakness", "no_stance"); another if-clause: "gap" (blockable, RULES.md "Unblockable attacks")
##   unblock   - UB-1: "for %strN% seconds, your [melee|dagger|next %strM%] attacks / arrows cannot be blocked" (or "target
##               [other] ally's attacks", "the next attack [skill] by/used by each ... ally / party member"): {who: "self"|"ally",
##               kind: ""|"melee"|"daggers"|"bow"|"skill" (attack skills only), count: M (pair) or 0, next: 1 for a plain
##               "next attack" (one attack), else 0}

const Content := preload("res://content.gd")
const Game := preload("res://game.gd")
const CONDITIONS := {"bleeding": "bleeding", "poison": "poisoned", "disease": "disease", "burning": "burning",
	"crippled": "crippled", "blind": "blind", "weakness": "weakness", "deep wound": "deep_wound",
	"cracked armor": "cracked_armor", "daze": "dazed", "set on fire": "burning"}  # CR-1; DR-6: "set on fire"  # word -> constants.json id
const AREA_RADII := {156: "adjacent", 240: "nearby", 312: "in_the_area", 1000: "earshot_aggro"}  # AR-2: skills.json area -> range
const PARTY_WIDE := "(?:allies|party members|members of your party)[^.]{0,20}(?:in |within )?earshot|\\bparty members\\b" \
	+ "|(?<!for )\\beach (?:ally|party member) within earshot\\b"  # PW-1: the singular too ("for each ...": a count, not a buff)
const LATER := "\\bthe next (?:time\\b|(?:%str\\d% )?(?:skill|attack|spell|signet|shout|chant))"  # PW-1: a trigger on a later
	# action ("the next time each ally uses a signet, that ally loses 1 condition"), not the skill's own effect now
const PAIRS := {1: ["scale0", "scale15"], 2: ["bonus0", "bonus15"], 3: ["duration0", "duration15"]}

const OVERRIDES_PATH := "res://opengw-core/skill_rule_overrides.json"

static var _rules := {}  # skill id -> {condition: [id, pair], degen: pair, regen: pair, damage: pair} (absent: none)
static var _overrides := {}  # skill id -> structured JSON IR override dictionary (loaded once from OVERRIDES_PATH)
static var _overrides_loaded := false


static func _ints(v):
	if v is Dictionary:
		for k in v:
			v[k] = _ints(v[k])
	elif v is Array:
		for i in v.size():
			v[i] = _ints(v[i])
	elif v is float and is_finite(v) and v == floor(v):
		return int(v)
	return v


static func _load_overrides() -> Dictionary:
	if not _overrides_loaded:
		_overrides_loaded = true
		_overrides = {}
		if FileAccess.file_exists(OVERRIDES_PATH):
			var raw = JSON.parse_string(FileAccess.get_file_as_string(OVERRIDES_PATH))
			if raw is Dictionary:
				for k in raw:
					var ks := str(k)
					if ks.is_valid_int() and raw[k] is Dictionary:
						_overrides[int(ks)] = _ints(raw[k].duplicate(true))
			else:
				push_warning("desc_rules: %s is not a JSON object" % OVERRIDES_PATH)
	return _overrides


static func reload_overrides() -> void:
	_overrides_loaded = false
	_overrides.clear()
	_rules.clear()
	preload("res://skill_defs.gd")._merged.clear()


static func _merge_override_dict(dst: Dictionary, src: Dictionary) -> void:
	for k in src:
		var v = src[k]
		if v == null:
			dst.erase(k)
		elif v is Dictionary and dst.get(k) is Dictionary:
			_merge_override_dict(dst[k], v)
		else:
			dst[k] = v.duplicate(true) if (v is Dictionary or v is Array) else v


static func _apply_override(id: int, out: Dictionary) -> void:
	## Structured JSON IR override seam: deep-merges skill-ID overrides from skill_rule_overrides.json
	## on top of runtime-parsed rules. A null value erases a key (including nested keys).
	var ov: Dictionary = _load_overrides().get(id, {})
	if ov.is_empty():
		return
	_merge_override_dict(out, ov)


static func dtype(id: int) -> String:
	## DT-1: a skill's damage type from its description ("" = typeless).
	return String(rules(id).get("dtype", ""))


static func penetration(id: int) -> float:
	## DT-1: a skill's armor penetration from its description (0..1).
	return int(rules(id).get("penetration", 0)) / 100.0


static func _named_conditions(t: String, out: Dictionary) -> void:
	## SC-8 (each skill's own text): conditions it names on its own user or its allies, not on a target: "cleanse yourself
	## of <list>, and one additional condition" (Antidote Signet), "you are no longer <condition>" (Illusion of Haste),
	## "all allies within earshot lose the <condition> condition" ("Charge!") -> out.cure_list {conds, extra, who};
	## "you suffer from <condition> for N seconds" (Signet of Agony) -> out.self_cond [id, pair, secs].
	const IDS := {"poison": "poisoned", "disease": "disease", "blindness": "blind", "crippled": "crippled", "bleeding": "bleeding",
		"burning": "burning", "weakness": "weakness", "dazed": "dazed", "deep wound": "deep_wound", "cracked armor": "cracked_armor"}
	var words := "poison|disease|blindness|crippled|bleeding|burning|weakness|dazed|deep wound|cracked armor"
	var cl := RegEx.create_from_string("cleanse yourself of ([a-z, ]+?)(,? and one additional condition)?\\.").search(t)
	var cn := RegEx.create_from_string("you are no longer (" + words + ")\\b").search(t)
	var ce := RegEx.create_from_string("all allies within earshot lose the (" + words + ") condition").search(t)
	if cl:
		var ids: Array = RegEx.create_from_string(words).search_all(cl.get_string(1)).map(func(m): return IDS[m.get_string()])
		out.cure_list = {conds = ids, extra = 1 if cl.get_string(2) != "" else 0, who = "self"}
	elif cn:
		out.cure_list = {conds = [IDS[cn.get_string(1)]], extra = 0, who = "self"}
	elif ce:
		out.cure_list = {conds = [IDS[ce.get_string(1)]], extra = 0, who = "allies_earshot"}
	var sc := RegEx.create_from_string("(?:^|\\. )you suffer from (" + words + ") for (?:%str(\\d)%|(\\d+)) second").search(t)
	if sc:
		out.self_cond = [IDS[sc.get_string(1)], int(sc.get_string(2)) if sc.get_string(2) else 0, int(sc.get_string(3)) if sc.get_string(3) else 0]


static func _disable_kind(phrase: String) -> String:
	## SC-6 r1: what "your <phrase> are disabled" names: "" for one the engine can't tell apart (left out).
	var fixed := {"skills": "all", "spells": "spell", "signets": "signet", "attack skills": "attack", "other attack skills": "other_attack",
		"non-attack skills": "non_attack", "other non-attack skills": "other_non_attack", "non-spear attack skills": "non_spear_attack",
		"non-dagger attack skills": "non_dagger_attack", "stances and enchantments": "stance_ench"}
	if fixed.has(phrase):
		return fixed[phrase]
	var np := RegEx.create_from_string("^non-([a-z]+) skills$").search(phrase)
	if np:
		for p in range(1, 11):
			if Content.profession_name(p).to_lower() == np.get_string(1):
				return "non_prof:%d" % p
	if phrase.ends_with(" prayers") or phrase.ends_with(" magic"):
		return "attr:" + phrase  # an attribute's skills (Protection Prayers, ...): matched by the user's attribute name
	return ""


static func rules(id: int) -> Dictionary:
	if not _rules.has(id):
		_rules[id] = _read(id)
		_instead(id, _rules[id])  # PR-3
		_sn1(id, _rules[id])  # SN-1
		_av1(id, _rules[id])  # AV-1
		_sn2(id, _rules[id])  # SN-2
		_sn3(id, _rules[id])  # SN-3
		_cf1(id, _rules[id])  # CF-1
		_em1(id, _rules[id])  # EM-1
		_em2(id, _rules[id])  # EM-2
		_hx2(id, _rules[id])  # HX-2a (first: its ticks aren't strikes)
		_hx1(id, _rules[id])  # HX-1
		_apply_override(id, _rules[id])
	return _rules[id]


static func _sn1(id: int, out: Dictionary) -> void:
	## SN-1 (Assassin, each skill's own text; 978's dual-attack knockdown is its script, skills/s978.gd): "for N seconds,
	## you cannot be blocked by Blinded foes" (unblock_blind: its seconds
	## pair); "if you are not under the effects of an enchantment, this skill misses. If it hits, <it> deals +N damage and
	## all adjacent foes take N damage" (miss_unless enchanted, damage, adjacent_hit; the two-pair conflict goes).
	if Game.lang != 0 or not Content._ref("skills").has(str(id)):
		return
	var t := Content.text_id(Content.skill_desc_tid(Content._ref("skills")[str(id)])).to_lower()
	var ub := RegEx.create_from_string("for %str(\\d)% second(?:\\[s\\])?, you cannot be blocked by blinded foes").search(t)
	if ub:
		out.unblock_blind = int(ub.get_string(1))
	if t.contains("if you are not under the effects of an enchantment, this skill misses"):
		out.miss_unless = "enchanted"
		var bd := RegEx.create_from_string("deals \\+%str(\\d)% damage and all adjacent foes take %str(\\d)% damage").search(t)
		if bd:
			out.damage = int(bd.get_string(1))
			out.adjacent_hit = int(bd.get_string(2))
			out.erase("conflict")


static func _hx2(id: int, out: Dictionary) -> void:
	## HX-2a (each skill's own text): a hex's damage each second: "takes N damage each second while suffering from a
	## condition" (hex_tick, gate cond: Seeping Wound); "suffers / takes N damage each second" (hex_tick: Renewing Surge,
	## Illusion of Pain), "when this hex ends, you gain N energy" (end_energy); "take(s) N damage (each second) while
	## moving" (move_dot_hex, as SN-2's move_dot; on nearby foes too when the text says so: Binding Chains, Weaken Knees).
	if Game.lang != 0 or not Content._ref("skills").has(str(id)):
		return
	var sk: Dictionary = Content._ref("skills")[str(id)]
	if int(sk.get("type", -1)) != 4:
		return
	var t := Content.text_id(Content.skill_desc_tid(sk)).to_lower()
	var sw := RegEx.create_from_string("takes %str(\\d)% damage each second while suffering from a condition").search(t)
	var es := RegEx.create_from_string("(?:suffers|takes) %str(\\d)% damage each second").search(t)
	var mv := RegEx.create_from_string("takes? %str(\\d)% damage (?:each second )?while moving").search(t)
	if sw:
		out.hex_tick = {pair = int(sw.get_string(1)), gate = "cond"}
	elif es:
		out.hex_tick = {pair = int(es.get_string(1)), gate = ""}
	if mv:
		out.move_dot_hex = {pair = int(mv.get_string(1)), area = "nearby" if t.contains("target foe and all nearby foes") else ""}
	# HX-2b: strikes when the hex ends (its table time is the text's "after N seconds"): end_strike {pair, dtype, area,
	# pct (of the target's damage on the area), cond [name, pair], knockdown, per_second, cancel_on_skill}
	var m: RegExMatch
	m = RegEx.create_from_string("after \\d+ seconds?, target foe takes %str(\\d)% damage and all adjacent foes take (\\d+)%%+ of that damage\\. if that foe successfully uses a skill, [^.]* ends prematurely and does no damage").search(t)
	if m:  # Wastrel's Worry
		out.end_strike = {pair = int(m.get_string(1)), dtype = "", area = "adjacent", pct = int(m.get_string(2)), cancel_on_skill = true}
	m = RegEx.create_from_string("after %str\\d% seconds?, target foe and all nearby foes are struck for %str(\\d)% (\\w+) damage and are set on fire for %str(\\d)% second").search(t)
	if m:  # Incendiary Bonds
		out.end_strike = {pair = int(m.get_string(1)), dtype = m.get_string(2), area = "nearby", pct = 100, cond = ["burning", int(m.get_string(3))]}
	m = RegEx.create_from_string("after \\d+ seconds?, target foe is knocked down, struck for %str(\\d)% (\\w+) damage, and has cracked armor for %str(\\d)% second").search(t)
	if m:  # Lightning Surge
		out.end_strike = {pair = int(m.get_string(1)), dtype = m.get_string(2), area = "", pct = 0, cond = ["cracked_armor", int(m.get_string(3))], knockdown = true}
	m = RegEx.create_from_string("when [^.]* ends, that foe and all foes in the area take %str(\\d)% damage for each second [^.]* was in effect").search(t)
	if m:  # Rising Bile
		out.end_strike = {pair = int(m.get_string(1)), dtype = "", area = "in_the_area", pct = 100, per_second = true}
	m = RegEx.create_from_string("when shatterstone ends, that foe and all nearby foes are struck for %str(\\d)% (\\w+) damage").search(t)
	if m:  # Shatterstone (its cast strike is HX-1's)
		out.end_strike = {pair = int(m.get_string(1)), dtype = m.get_string(2), area = "nearby", pct = 100}
	m = RegEx.create_from_string("if you are overcast, that foe is hexed with [^.]* for %str\\d% seconds? and takes %str(\\d)% additional (\\w+) damage each second").search(t)
	if m:  # Smoldering Embers: the tick only when you're Overcast
		out.hex_tick = {pair = int(m.get_string(1)), gate = "", overcast = true}
	m = RegEx.create_from_string("if target foe dies all nearby foes are struck for %str(\\d)% (\\w+) damage").search(t)
	if m:  # Icy Veins
		out.death_strike = {pair = int(m.get_string(1)), dtype = m.get_string(2)}
	var ee := RegEx.create_from_string("when this hex ends, you gain %str(\\d)% energy").search(t)
	if ee:
		out.end_energy = int(ee.get_string(1))
	if (out.has("hex_tick") and not out.hex_tick.get("overcast", false)) or out.has("move_dot_hex") or (out.has("end_strike") and not t.begins_with("target foe is struck")):
		out.erase("damage")  # its damage is the tick's or the end's, not a strike (Shatterstone keeps its cast strike)


static func _hx1(id: int, out: Dictionary) -> void:
	## HX-1: a hex (table type 4) whose damage pair sits in a plain sentence (no "each second", "whenever", "each time",
	## "next", "after", "when", "while", "for each", no "-N" damage, nor an "if" other than "if it hits") strikes at once on its cast
	## (hex_strike): Ice Spikes, Icicles, Mind Freeze ... Delayed, triggered and gated damage stays where it is.
	if Game.lang != 0 or not out.has("damage") or out.has("overcast_hex") or not Content._ref("skills").has(str(id)):
		return
	var sk: Dictionary = Content._ref("skills")[str(id)]
	if int(sk.get("type", -1)) != 4:
		return
	var t := Content.text_id(Content.skill_desc_tid(sk)).to_lower()
	var hold := RegEx.create_from_string("\\b(each second|whenever|each time|next|after|when|while|for each)\\b|-%str")  # "next" spell / time; "-N damage": a reduction (Siphon Strength)
	for sentence in t.split("."):
		if not sentence.contains("%%str%d%%" % int(out.damage)) or not sentence.contains("damage"):
			continue
		var plain := sentence.replace("if it hits", "")
		if hold.search(plain) == null and not RegEx.create_from_string("\\bif\\b").search(plain):
			out.hex_strike = true
		return


static func _em2(id: int, out: Dictionary) -> void:
	## EM-2 (each skill's own text; skills with no rule, table conditions or purpose): "you run N% faster" (move, as DS-2's); "target
	## foe cannot be the target of enchantments" (no_enchant); "spells cast by the target foe and all adjacent foes take
	## 100% longer to cast" (cast_slow); "whenever a spell you cast is interrupted, that spell is instantly recharged"
	## (interrupt_recharge); "if target foe is using a skill, that foe and other foes in the area are interrupted and you
	## steal N energy from all foes in the area" (tease).
	if Game.lang != 0 or not Content._ref("skills").has(str(id)):
		return
	var t := Content.text_id(Content.skill_desc_tid(Content._ref("skills")[str(id)])).to_lower()
	var run := RegEx.create_from_string("\\byou run %str(\\d)%%+ faster").search(t)
	if run and not out.has("move"):
		out.move = int(run.get_string(1))
	if t.contains("target foe cannot be the target of enchantments"):
		out.no_enchant = true
	if t.contains("spells cast by the target foe and all adjacent foes take 100%% longer to cast"):
		out.cast_slow = 2.0
	if t.contains("whenever a spell you cast is interrupted, that spell is instantly recharged"):
		out.interrupt_recharge = true
	if t.contains("the next time you would be interrupted, you are not interrupted"):
		out.interrupt_shield = true  # EM-2f Mantra of Concentration
	if t.contains("if you are overcast, this spell strikes nearby foes instead of adjacent ones"):
		out.overcast_area = "nearby"  # EM-2f Lava Font
	var oh := RegEx.create_from_string("if you are overcast, that foe is hexed with [^.]* for %str(\\d)% second[^.]*\\. when this hex ends, that foe is struck again for %str(\\d)% (\\w+) damage").search(t)
	if oh:  # EM-2f Lightning Strike
		out.overcast_hex = {secs = int(oh.get_string(1)), pair = int(oh.get_string(2)), dtype = oh.get_string(3)}
	var ai := RegEx.create_from_string("the next spell you cast is disabled for an additional %str(\\d)% second[^,]*, and you gain %str(\\d)%%+ of that spell's energy cost").search(t)
	if ai:  # EM-2e Auspicious Incantation
		out.auspicious = {secs = int(ai.get_string(1)), pct = int(ai.get_string(2))}
	if t.contains("target foe and all adjacent foes cannot gain adrenaline"):
		out.no_adrenaline = true  # EM-2d Soothing Images
	if t.contains("all of your signets use your fast casting attribute instead of their normal attributes"):
		out.signet_fc = true  # EM-2d Symbolic Celerity
	if t.contains("whenever you take or deal elemental or physical damage, that damage is converted to earth damage"):
		out.stone_striker = true  # EM-2d Stone Striker
	var chs := RegEx.create_from_string("your entire party has %str(\\d)%%+ fast casting and all skills recharge %str(\\d)%%+ faster").search(t)
	if chs:  # EM-2c Celestial Haste
		out.party_haste = {cast = int(chs.get_string(1)), recharge = int(chs.get_string(2))}
	var pp := RegEx.create_from_string("the next time target foe uses an elite skill, that foe loses %str(\\d)% energy").search(t)
	if pp:  # EM-2c Price of Pride
		out.elite_drain = int(pp.get_string(1))
	var mp := RegEx.create_from_string("any illusion magic hex you cast lasts %str(\\d)%%+ longer").search(t)
	if mp:  # EM-2c Mantra of Persistence
		out.hex_longer = int(mp.get_string(1))
	var lf := RegEx.create_from_string("you have an additional %str(\\d)%%+ chance to double strike while using daggers").search(t)
	if lf:  # EM-2b Locust's Fury
		out.double_strike = int(lf.get_string(1))
	if t.begins_with("spread all negative conditions and their remaining durations from target foe to all foes adjacent to your target"):
		out.cond_copy = {reach = "adjacent", pct = 0}  # EM-2b Epidemic
	var ec := RegEx.create_from_string("^spread all conditions from target foe to all foes near your target\\. the durations of those conditions are increased by %str(\\d)%%+ \\(maximum (\\d+) seconds\\)").search(t)
	if ec:  # EM-2b Extend Conditions
		out.cond_copy = {reach = "nearby", pct = int(ec.get_string(1)), cap = int(ec.get_string(2))}
	if t.begins_with("transfer all conditions from all foes in the area to target foe"):
		out.cond_gather = "in_the_area"  # EM-2b Hypochondria
	var ts := RegEx.create_from_string("^if target foe is using a skill, that foe and other foes in the area are interrupted and you steal %str(\\d)% energy from all foes in the area").search(t)
	if ts:
		out.tease = int(ts.get_string(1))


static func _em1(id: int, out: Dictionary) -> void:
	## EM-1: a spell with no rule read from its text, whose text never says "damage", deals no base damage (no_hit), not
	## the table's scaled number (Tease's energy pair hit for 4).
	if Game.lang != 0 or not Content._ref("skills").has(str(id)) or not out.keys().filter(func(x): return x != "dtype").is_empty():
		return
	var sk: Dictionary = Content._ref("skills")[str(id)]
	if int(sk.get("type", -1)) != 5:
		return  # the table's spell type only (the generic hit is a spell's)
	var t := Content.text_id(Content.skill_desc_tid(sk)).to_lower()
	if t.strip_edges() != "" and not t.contains("damage"):
		out.no_hit = true


static func _cf1(id: int, out: Dictionary) -> void:
	## CF-1 (each skill's own text): skills whose several damage pairs the generic read flagged as a conflict (so they
	## did nothing), read here sentence by sentence: the unconditional pair is the damage; the gated one a damage_bonus
	## (DM-1's [pair, gate]); a Sandstorm a ground area. Those already read by their own rules just lose the flag.
	if not out.get("conflict", false) or Game.lang != 0 or not Content._ref("skills").has(str(id)):
		return
	if out.has("cure_wave") or out.has("trigger"):  # EL-2 Crystal Wave; TG-1 Empathy, TG-5 Mind Wrack: their own rules
		out.erase("conflict")
		return
	var sk: Dictionary = Content._ref("skills")[str(id)]
	var t := Content.text_id(Content.skill_desc_tid(sk)).to_lower()
	var radius: String = AREA_RADII.get(int(sk.get("area", 0.0)), "")
	var m: RegExMatch
	m = RegEx.create_from_string("target foe and all adjacent foes take %str(\\d)% (\\w+) damage\\. burning foes struck by [^.]* take an additional %str(\\d)% damage and are interrupted").search(t)
	if m:  # Teinai's Wind
		out.merge({damage = int(m.get_string(1)), dtype = m.get_string(2), area_foes = "adjacent", damage_bonus = [int(m.get_string(3)), ["has", "burning"]], interrupt_text = ["has", "burning"],
			drop_causes = ["knockdown"]}, true)  # the table's knockdown: not in its text nor its wiki page (GUESSES)
	m = RegEx.create_from_string("deals %str(\\d)% (\\w+) damage if it hits\\. [^.]* deals \\+%str(\\d)% damage if it hits an attacking foe").search(t)
	if m:  # Spear of Light
		out.merge({damage = int(m.get_string(1)), dtype = m.get_string(2), damage_bonus = [int(m.get_string(3)), ["attacking"]]}, true)
	m = RegEx.create_from_string("^target foe takes %str(\\d)% damage\\. all hostile summoned creatures in the area of that foe take %str(\\d)% damage").search(t)
	if m:  # Spiritual Pain
		out.merge({damage = int(m.get_string(1)), summon_splash = int(m.get_string(2))}, true)
	m = RegEx.create_from_string("create a sandstorm at target foe's location\\. for %str(\\d)% second[^,]*, nearby foes are struck for %str(\\d)% (\\w+) damage each second and attacking foes are struck for an additional %str(\\d)%").search(t)
	if m:  # Sandstorm (as MS-3's Mystic Sandstorm, at the foe)
		out.merge({damage = int(m.get_string(2)), dtype = m.get_string(3), area_foes = "nearby", area_dot = true, attacking_tick = int(m.get_string(4))}, true)
	m = RegEx.create_from_string("^all foes in the area take %str(\\d)% damage, are knocked down, and then take an additional %str(\\d)% damage").search(t)
	if m:  # Jade Fury: both hits on every foe in the area, and the knockdown
		out.merge({damage = int(m.get_string(1)), damage_bonus = [int(m.get_string(2)), []], area_foes = radius if radius != "" else "in_the_area", knockdown_text = []}, true)
	m = RegEx.create_from_string("^if it hits, [^.]* deals \\+%str(\\d)% damage plus an additional %str(\\d)% damage if you are in a stance").search(t)
	if m:  # Standing Slash
		out.merge({damage = int(m.get_string(1)), damage_bonus = [int(m.get_string(2)), ["self_stance"]]}, true)
	m = RegEx.create_from_string("^if this attack hits, you strike for \\+%str(\\d)% damage\\. if you land a critical hit").search(t)
	if m:  # Keen Arrow: its +damage (the critical-hit bonus is a GUESSES gap)
		out.damage = int(m.get_string(1))
	if out.has("damage") or out.has("summon_splash"):
		out.erase("conflict")


static func _sn2(id: int, out: Dictionary) -> void:
	## SN-2 (Assassin, each skill's own text; the generic reads of these sentences they replace go):
	## "+N damage (maximum bonus N) for each recharging dagger attack" (per_dagger {pair, max});
	## "if it hits a foe that was Crippled, that foe and all adjacent foes take N damage" (cripple_splash: pair);
	## "for each second, if that foe is moving, that foe takes N damage" (move_dot: pair; no cast damage);
	## "you gain N damage reduction for each Assassin enchantment on you. You cannot deal more than N damage with a single
	## skill or attack" (ench_reduce, deal_cap: pairs; no cast damage); "for each skill disabled in this way, target touched
	## foe loses 1 additional enchantment" (strip_per_disabled); "half-ranged spells cast N% faster and recharge N% faster"
	## (half_haste {cast, recharge}: a half-ranged spell is one whose text says "this spell has half the normal range").
	if Game.lang != 0 or not Content._ref("skills").has(str(id)):
		return
	var t := Content.text_id(Content.skill_desc_tid(Content._ref("skills")[str(id)])).to_lower()
	var pd := RegEx.create_from_string("\\+%str(\\d)% damage \\(maximum bonus %str(\\d)%\\) for each recharging dagger attack").search(t)
	if pd:
		out.per_dagger = {pair = int(pd.get_string(1)), max = int(pd.get_string(2))}
		out.erase("damage")
	var ks := RegEx.create_from_string("for %str(\\d)% seconds?, the next %str(\\d)% time(?:\\[s\\])? you use a signet that targets a foe, all other foes adjacent to your target take %str(\\d)% damage and are interrupted").search(t)
	if ks:  # GP-5 Keystone Signet: a charge on you, not damage on the cast
		out.keystone = {secs = int(ks.get_string(1)), uses = int(ks.get_string(2)), pair = int(ks.get_string(3))}
		for k in ["damage", "dtype", "area_foes"]:
			out.erase(k)
	var ru := RegEx.create_from_string("if you are overcast, foes struck with rust have their signets interrupted and disabled for %str(\\d)% second").search(t)
	if ru:  # GP-5 Rust: overcast part
		out.overcast_signet_lock = int(ru.get_string(1))
	var iwr := RegEx.create_from_string("your melee attacks neither hit nor fail to hit\\. instead, illusionary weaponry deals %str(\\d)% damage to your targets for each melee attack\\. you have \\+%str(\\d)% armor for each equipped illusion magic skill").search(t)
	if iwr:  # GP-2b Illusionary Weaponry: a fixed hit per melee attack; armor per Illusion Magic skill on your bar
		out.iweapon = int(iwr.get_string(1))
		out.iw_armor = int(iwr.get_string(2))
		for k in ["damage", "armor", "dtype"]:
			out.erase(k)
	var cs := RegEx.create_from_string("if it hits a foe that was crippled, that foe and all adjacent foes take %str(\\d)% damage").search(t)
	if cs:
		out.cripple_splash = int(cs.get_string(1))
		for k in ["damage_bonus", "area_foes", "gates"]:
			out.erase(k)
	var ri := RegEx.create_from_string("each foe you hit loses 1 condition\\. for each foe who loses a condition, all foes adjacent to that target foe take %str(\\d)% holy damage").search(t)
	if ri:  # GP-3 Reap Impurities: per foe hit: it loses a condition; if it did, its adjacent foes take N holy
		out.reap_splash = int(ri.get_string(1))
		for k in ["foe_cure", "area_foes"]:
			out.erase(k)
	var cvx := RegEx.create_from_string("for each foe hit who has less health than you, that foe and all adjacent foes are struck for %str(\\d)% cold damage").search(t)
	if cvx:  # GP-3 Chilling Victory: per foe hit with less health than you: it and its adjacent foes take N cold
		out.chill_splash = int(cvx.get_string(1))
		out.erase("area_foes")
	var sst := RegEx.create_from_string("create a sandstorm at your location that lasts %str(\\d)% second[^.]*\\. each second, foes nearby this location take %str(\\d)% earth damage").search(t)
	if sst:  # MS-3 Mystic Sandstorm: a ground area at your location (its second pair, the attacking bonus, is attacking_tick)
		out.damage = int(sst.get_string(2))
		out.dtype = "earth"
		out.area_foes = "nearby"
		out.area_dot = true
		out.at_you = true
		out.double_if_enchanted = t.contains("if you are enchanted when you cast this spell, it lasts twice as long")
		out.erase("conflict")
	var asb := RegEx.create_from_string("attacking foes take an additional %str(\\d)% damage").search(t)
	if asb:  # GP-3 Mystic Sandstorm: each tick, an attacking foe in it takes N more
		out.attacking_tick = int(asb.get_string(1))
	var md := RegEx.create_from_string("for each second, if that foe is moving, that foe takes %str(\\d)% damage").search(t)
	if md:
		out.move_dot = int(md.get_string(1))
		out.erase("damage")
		out.erase("dtype")
	var er := RegEx.create_from_string("you gain %str(\\d)% damage reduction for each assassin enchantment on you").search(t)
	var dc := RegEx.create_from_string("you cannot deal more than %str(\\d)% damage with a single skill or attack").search(t)
	if er and dc:
		out.ench_reduce = int(er.get_string(1))
		out.deal_cap = int(dc.get_string(1))
		out.erase("damage")
		out.erase("dtype")
	if t.contains("for each skill disabled in this way, target touched foe loses 1 additional enchantment"):
		out.strip_per_disabled = true
	var hh := RegEx.create_from_string("half-ranged spells cast %str(\\d)%%+ faster and recharge %str(\\d)%%+ faster").search(t)
	if hh:
		out.half_haste = {cast = int(hh.get_string(1)), recharge = int(hh.get_string(2))}


static func half_ranged(id: int) -> bool:
	## SN-2: a spell whose own text says "this spell has half the normal range" (Deadly Haste's "half-ranged spells").
	if Game.lang != 0 or not Content._ref("skills").has(str(id)):
		return false
	return Content.text_id(Content.skill_desc_tid(Content._ref("skills")[str(id)])).to_lower().contains("this spell has half the normal range")


static func exploits_corpse(id: int) -> bool:
	## RN-7: the skill's own text exploits a corpse ("exploit nearest corpse", "corpses ... are exploited").
	if Game.lang != 0 or not Content._ref("skills").has(str(id)):  # English text, as half_ranged
		return false
	var t := Content.text_id(Content.skill_desc_tid(Content._ref("skills")[str(id)])).to_lower()
	return "exploit" in t and "corpse" in t


static func _sn3(id: int, out: Dictionary) -> void:
	## SN-3 (Assassin shadow steps, each skill's own text): "the next time you and target foe are more than 75' apart, you
	## Shadow Step to that foe and that foe is knocked down" (wire: 75' = 900", the wiki page's note); "when Recall ends, you
	## Shadow Step to the ally you targeted when you activated this skill, and all of your skills are disabled for N
	## seconds" (recall: its pair); "the next time damage would drop target foe's Health below N%, you inflict a Deep Wound
	## for N seconds and Shadow Step to that foe" (augury {pct, secs}: the cast's own Deep Wound read goes).
	if Game.lang != 0 or not Content._ref("skills").has(str(id)):
		return
	var t := Content.text_id(Content.skill_desc_tid(Content._ref("skills")[str(id)])).to_lower()
	if t.contains("the next time you and target foe are more than 75' apart, you shadow step to that foe and that foe is knocked down"):
		out.wire = 900.0
	var rc := RegEx.create_from_string("shadow step to the ally you targeted when you activated this skill, and all of your skills are disabled for %str(\\d)% second").search(t)
	if rc:
		out.recall = int(rc.get_string(1))
	var au := RegEx.create_from_string("the next time damage would drop target foe's health below %str(\\d)%%+, you inflict a deep wound for %str(\\d)% second").search(t)
	if au:
		out.augury = {pct = int(au.get_string(1)), secs = int(au.get_string(2))}
		out.erase("condition")


static func _av1(id: int, out: Dictionary) -> void:
	## AV-1 (Dervish, each skill's own text): "whenever you use a Dervish attack skill, you lose 1 hex" (attack_unhex,
	## while the skill lasts); "if this enchantment ends prematurely, you lose N condition(s)" (early_cure: its pair).
	if Game.lang != 0 or not Content._ref("skills").has(str(id)):
		return
	var t := Content.text_id(Content.skill_desc_tid(Content._ref("skills")[str(id)])).to_lower()
	if t.contains("whenever you use a dervish attack skill, you lose 1 hex"):
		out.attack_unhex = true
	var ec := RegEx.create_from_string("if this enchantment ends prematurely, you lose %str(\\d)% condition").search(t)
	if ec:
		out.early_cure = int(ec.get_string(1))


static func _instead(id: int, out: Dictionary) -> void:
	## PR-3 (each skill's own text): effects held on an ally until something happens to it, not cast-time effects (the
	## generic damage / party reads of these sentences go): "the next time target other ally would be knocked down, all
	## nearby foes take N damage instead" (knock_instead); "any time target other ally takes more than N damage per second,
	## that ally is healed for any damage over that amount" (dps_cap); "the next N touch skill(s) used against allies within
	## earshot fail" (touch_fail, on each party member in earshot).
	if Game.lang != 0 or not Content._ref("skills").has(str(id)):
		return
	var t := Content.text_id(Content.skill_desc_tid(Content._ref("skills")[str(id)])).to_lower()
	var kd := RegEx.create_from_string("the next time target other ally would be knocked down, all nearby foes take %str(\\d)% damage instead").search(t)
	var dps := RegEx.create_from_string("takes more than %str(\\d)% damage per second, that ally is healed for any damage over that amount").search(t)
	var tf := RegEx.create_from_string("the next %str(\\d)% touch skill(?:\\[s\\])? used against allies within earshot fail").search(t)
	var hb := RegEx.create_from_string("the next time you are the target of a hex, that hex fails and the caster takes %str(\\d)% damage").search(t)  # GP-2: Hex Breaker
	if hb:
		out.hex_break = int(hb.get_string(1))
	elif kd:
		out.knock_instead = int(kd.get_string(1))
	elif dps:
		out.dps_cap = int(dps.get_string(1))
	elif tf:
		out.touch_fail = int(tf.get_string(1))
	else:
		return
	for k in ["damage", "dtype", "area_foes", "area_party"]:
		out.erase(k)


static func unblockable(id: int) -> String:
	## UB-1: when skill id's own attack can't be blocked ("" = it can; see the header).
	return String(rules(id).get("unblockable", ""))


## SC-1 #3 per - "<amount> for each <thing>": {what, pair | fixed, count, max (pair, optional), share (nearby, optional),
##               dtype, secs (pair, regen)}; what: damage (the target; each foe the area reaches counts its own),
##               heal_self, heal_target, energy (the caster gains it), regen_self (pips for secs). count:
##               energy_lost (the drain's result, DS-8), ench_target, ench_hex_target, adrenal_target (adrenaline
##               skills on its bar), ench_self, cond_self; phase 2: cond_target (after the skill's own cure),
##               ench_self_lost (yours before DV-1 removed them: Contemplation heals per one, then cures that many hexes
##               and conditions up to max), necro_hex_removed (armor_target: +N armor for secs per Necromancer hex its
##               unhex took), dead_allies (avenge: 10 s per dead ally of +pair regeneration and share faster attacks),
##               foes_earshot (adrenaline: one strike per foe within earshot, up to max); phase 3: allies_earshot
##               (Leader's Comfort, max_flat on the per part), ench_self with count_max (Mystic Regeneration),
##               ench_self_other (block_extra: Mirage Cloak's extra block per other enchantment on top of block_flat, max_flat).
##   convert   - SC-1 #19: the bearer's next damage or life steal heals it instead, up to pair N, for the duration
##   balance   - SC-1 #19: half the health difference goes from whichever of you and the foe has more to the other
##               (no_hit: the spell deals no base damage)
##               per_only: the per part is the skill's only damage or heal.
const PER := [
	["heal_self", "energy_lost", "you are healed %str(\\d)% for each point of energy lost"],
	["damage", "energy_lost", "(?:and )?takes %str(\\d)% damage for each point of energy lost"],
	["damage", "energy_lost", "for each point of energy lost, that foe takes %str(\\d)% damage and all nearby foes take (\\d+)%+ of that damage"],
	["energy", "energy_lost", "you gain (\\d+) energy for each point of energy lost"],
	["damage", "ench_target", "and %str(\\d)% (?:([a-z]+) )?damage for each enchantment on them"],
	["damage", "adrenal_target", "and \\+%str(\\d)% (?:([a-z]+) )?damage for each adrenaline skill that foe has"],
	["damage", "ench_self", "takes %str(\\d)% (?:([a-z]+) )?damage for each enchantment on you \\(maximum %str(\\d)% (?:[a-z]+ )?damage\\)"],
	["heal_target", "ench_hex_target", "and an additional %str(\\d)% health for each enchantment or hex on that ally"],
	["heal_target", "cond_target", "for each remaining condition, that ally is healed for %str(\\d)% health"],
	["contemplation", "ench_self_lost", "for each one lost, you gain %str(\\d)% health, lose one hex, and lose one condition \\(maximum %str(\\d)% hex[^)]*\\)"],
	["armor_target", "necro_hex_removed", "for %str(\\d)% second[^,]*, that ally gains \\+(\\d+) armor for each necromancer hex that was removed"],
	["avenge", "dead_allies", "for each dead ally, you gain 10 seconds of \\+%str(\\d)% health regeneration and your attack speed increases by (\\d+)%+"],
	["adrenaline", "foes_earshot", "for each foe within earshot \\(maximum %str(\\d)%\\), you gain one strike of adrenaline"],
	["heal_self", "allies_earshot", "for each ally within earshot, you also gain \\+%str(\\d)% health \\(maximum (\\d+) health\\)"],
	["regen_self", "ench_self", "you have \\+%str(\\d)% health regeneration for each enchantment \\(maximum of (\\d+)\\) on you"],
	["block_extra", "ench_self_other", "and an extra %str(\\d)%%+ for each additional enchantment \\(max (\\d+)%+\\)"],
	["burn_self", "cond_removed_all", "you are set on fire for (\\d+) second[^.]*? for each condition removed in this way"],
	["heal_energy_self", "cond_target", "you gain %str(\\d)% health and %str(\\d)% energy for each condition suffered by target foe"],
	["energy", "allies_nearby", "for each nearby ally, you gain %str(\\d)% energy \\(maximum %str(\\d)% energy\\)"],
	["energy", "foes_earshot", "^you gain %str(\\d)% energy for each foe within earshot, maximum %str(\\d)% energy"],
	["heal_target", "ench_self", "target touched ally is healed for %str(\\d)% health for each enchantment on you \\(maximum %str(\\d)%\\)"],
	["adrenaline", "allies_earshot", "you gain 2 strikes of adrenaline for each party member within earshot \\(maximum %str(\\d)% adrenaline\\)"],
	["regen_self", "cond_self", "gain %str(\\d)% health regen for each condition you are suffering from"],
	["armor_self", "signets_bar", "you have \\+%str(\\d)% armor for each signet you have equipped"],
	["heal_target", "cond_removed_all", "for each condition removed, that ally is healed for %str(\\d)% health"],
	["strip_target", "hex_target", "for each hex on target foe, that foe loses one enchantment"],
	["cure_self", "cond_target", "for each condition suffered by target foe, you lose one condition"],
	["energy", "maintained_self", "for each enchantment you are maintaining, you gain (\\d+) energy\\. you cannot gain more than %str(\\d)% energy in this way"],  # MK-2: Blessed Signet
	["energy_loss", "hex_cond_removed", "you lose (\\d+) energy for each hex and each condition removed"],  # MK-2: Purge Signet
	["cure_target", "spirits_earshot", "that ally loses (one) condition for each spirit within earshot"],  # RT-2: Mend Body and Soul
	["heal_self", "cond_moved", "for each condition acquired, you gain %str(\\d)% health"],  # MK-1b: Draw Conditions (counted before they move)
	["regen_self", "cond_self", "you gain \\+(\\d+) health regeneration for each condition you are suffering\\. this regeneration expires after %str(\\d)% second"],
]


static func _per(t: String, out: Dictionary) -> String:
	## SC-1 #3: the first "for each" clause this reads (one per skill), cut out of the text; t as it was otherwise.
	for row in PER:
		var m := RegEx.create_from_string(row[2]).search(t)
		if m == null:
			continue
		var per := {what = row[0], count = row[1]}
		var g := m.get_string(0)
		var amt := 2 if row[0] == "armor_target" else 1  # Convert Hexes: its duration pair comes first
		var n1 := m.get_string(amt)
		if m.get_start(amt) >= 4 and t.substr(m.get_start(amt) - 4, 4) == "%str":  # the amount itself is a pair, not a number
			per.pair = int(n1)
		else:
			per.fixed = int(n1)
		if row[1] == "allies_earshot":  # Leader's Comfort: the per part is capped at a plain number
			per.max_flat = int(m.get_string(2))
		elif row[1] == "ench_self" and row[0] == "regen_self":  # Mystic Regeneration: at most N enchantments count
			per.count_max = int(m.get_string(2))
			var sm := RegEx.create_from_string("for %str(\\d)% second").search(t)
			per.secs = int(sm.get_string(1)) if sm else 3
		elif row[0] == "block_extra":  # Mirage Cloak: on top of its fixed block, up to the max
			per.max_flat = int(m.get_string(2))
		if row[0] == "heal_energy_self":  # "Victory Is Mine!": health pair 1 and energy pair 2, each per condition
			per.pair2 = int(m.get_string(2))
		elif row[1] in ["allies_nearby", "foes_earshot", "maintained_self"] or (row[0] == "heal_target" and row[1] == "ench_self"):
			per.max = int(m.get_string(2))  # Leader's Zeal, Eremite's Zeal, Dwayna's Touch: "(maximum %strN% ...)"
		elif row[0] == "regen_self" and row[1] == "cond_self" and not m.get_string(0).contains("this regeneration expires"):
			var sm2 := RegEx.create_from_string("for %str(\\d)% second").search(t)  # Conviction: the skill's own duration pair
			per.secs = int(sm2.get_string(1)) if sm2 else 3
		elif row[0] == "armor_self":
			var sm3 := RegEx.create_from_string("for %str(\\d)% second").search(t)
			per.secs = int(sm3.get_string(1)) if sm3 else 3
		elif row[0] == "strip_target" or row[0] == "cure_self" or row[0] == "cure_target":
			per.fixed = 1
		if row[0] == "adrenaline" and row[1] == "allies_earshot":  # "Make Your Time!": 2 strikes each, at most pair N
			per.erase("pair")
			per.fixed = 2
			per.max = int(n1)
		elif row[0] == "adrenaline":  # "(maximum %strN%)": one strike each, up to pair N
			per.erase("pair")
			per.fixed = 1
			per.max = int(n1)
		elif row[0] == "armor_target":
			per.secs = int(m.get_string(1))
		elif row[0] == "contemplation":
			per.max = int(m.get_string(2))
		elif row[0] == "avenge":
			per.share = int(m.get_string(2)) / 100.0  # its attack speed
		if row[1] == "ench_self" and row[0] == "damage":  # Signet of Mystic Wrath (not the other "per enchantment on you" rows)
			per.max = int(m.get_string(3))
			per.dtype = m.get_string(2)
		elif row[1] in ["ench_target", "adrenal_target"]:
			per.dtype = m.get_string(2)
		elif row[0] == "damage" and row[1] == "energy_lost" and m.get_group_count() >= 2 and m.get_string(2) != "":
			per.share = int(m.get_string(2)) / 100.0
		if row[0] == "regen_self":
			per.secs = int(m.get_string(2))
		if row[0] == "contemplation" and not t.contains("lose all enchantments"):
			continue  # only after "lose all enchantments" (DV-1 removes them)
		out.per = per
		var rest := t.replace(g, "")
		var base_hit := RegEx.create_from_string("%str\\d% (?:[a-z]+ )?damage").search(rest) != null
		var base_heal := RegEx.create_from_string("\\bheal[^.]*%str\\d%").search(rest) != null
		out.per_only = (row[0] == "damage" and not base_hit) or (row[0] in ["heal_self", "heal_target"] and not base_heal and not base_hit)
		return rest
	return t


## BU-1 item - an item spell's "hold <name>'s ashes for (up to) %str3% second[s]" (bundle.gd): {armor, max_health,
##               max_energy (pairs while held), drop: {heal_self, heal_party, cure_self (pairs), foes: {area (nearby |
##               in_the_area), damage, dtype, steal, condition, secs, knockdown}}}. Other held / drop clauses: GUESSES.
static func _item(t: String, out: Dictionary) -> void:
	if not RegEx.create_from_string("\\bhold [a-z']+ ashes for (?:up to )?%str3% second").search(t):
		return
	var it := {}
	var held := t
	var dm := RegEx.create_from_string("when you drop (?:his|her) ashes,? (.*)$").search(t)
	var dt := ""
	if dm:
		dt = dm.get_string(1)
		held = t.substr(0, dm.get_start(0))
	var a := RegEx.create_from_string("you (?:gain|have) \\+?%str(\\d)% armor").search(held)
	if a:
		it.armor = int(a.get_string(1))
	var me := RegEx.create_from_string("\\+%str(\\d)% maximum energy").search(held)
	if me:
		it.max_energy = int(me.get_string(1))
	var mh := RegEx.create_from_string("\\+%str(\\d)% maximum health").search(held)
	if mh:
		it.max_health = int(mh.get_string(1))
	if held.contains("cannot be interrupted"):  # BU-2 Tranquil Was Tanasen ("you have +N armor and cannot be interrupted")
		it.steady = true
	var pn := RegEx.create_from_string("all ritualist skills have %str(\\d)%%+ armor penetration").search(held)
	if pn:  # BU-2 Cruel / Destructive
		it.pen = int(pn.get_string(1))
	var hc := RegEx.create_from_string("you cannot lose more than %str(\\d)%%+ of your max health from a single hit").search(held)
	if hc:  # BU-2 Defiant Was Xinrae
		it.hit_cap = int(hc.get_string(1))
	var ss := RegEx.create_from_string("whenever a foe strikes you in combat while you are holding [a-z']+ ashes, you steal %str(\\d)% health from that foe").search(held)
	if ss:  # BU-2 Vengeful Was Khanhei
		it.steal_struck = int(ss.get_string(1))
	var rp := RegEx.create_from_string("for each hex or condition you are suffering from while holding (?:his|her) ashes, you gain \\+%str(\\d)% health regeneration").search(held)
	if rp:  # BU-2 Resilient Was Xiko
		it.regen_per = int(rp.get_string(1))
	var cp := RegEx.create_from_string("your spells and binding rituals cost -%str(\\d)%%+ of the base energy").search(held)
	if cp:  # BU-2 Attuned Was Songkai
		it.cost = {kind = "pct_spell_binding", pct = int(cp.get_string(1))}
	var ch := RegEx.create_from_string("your ritualist hexes cost %str(\\d)% less energy").search(held)
	if ch:  # BU-2 Anguished Was Lingwah (its "last N% longer": GUESSES)
		it.cost = {kind = "rit_hex", less = int(ch.get_string(1))}
	var d := {}
	if dt:
		if dt.contains("all your ritualist hexes are recharged"):  # BU-2 Anguished
			d.recharge_rit_hexes = true
		var rz := RegEx.create_from_string("all party members in the area are resurrected with %str(\\d)%%+ health and zero energy").search(dt)
		if rz:  # BU-2 Lively Was Naomei (3 s after the drop: wiki "Bundle" and its own page's notes)
			d.res_party = int(rz.get_string(1))
		var hs := RegEx.create_from_string("^you gain %str(\\d)% health").search(dt)
		if hs:
			d.heal_self = int(hs.get_string(1))
		var hp := RegEx.create_from_string("all party members are healed for %str(\\d)% health").search(dt)
		if hp:
			d.heal_party = int(hp.get_string(1))
		var cs := RegEx.create_from_string("you lose %str(\\d)% condition").search(dt)
		if cs:
			d.cure_self = int(cs.get_string(1))
		var f := {}
		var fa := RegEx.create_from_string("all (nearby foes|foes in the area) (?:are|is) struck for %str(\\d)% (?:([a-z]+) )?damage( and knocked down)?").search(dt)
		if fa:
			f = {area = "nearby" if fa.get_string(1) == "nearby foes" else "in_the_area", damage = int(fa.get_string(2)),
				dtype = fa.get_string(3) if fa.get_string(3) else "typeless", knockdown = fa.get_string(4) != ""}
		var fb := RegEx.create_from_string("all nearby foes are blinded for %str(\\d)% second").search(dt)
		if fb:
			f = {area = "nearby", condition = "blind", secs = int(fb.get_string(1))}  # DR-4: the condition its text states
		var fs := RegEx.create_from_string("you steal %str(\\d)% health from all nearby foes").search(dt)
		if fs:
			f = {area = "nearby", steal = int(fs.get_string(1))}
		if f:
			d.foes = f
	it.drop = d
	out.item = it


## DE-1 if_removed - what a Dervish skill adds "if (you lose) an enchantment (was removed / lost) in this way": {damage
##               (pair: an extra hit after the base one), strip_stance, recharge_pct ({pair} or {flat}: its own recharge
##               N% faster), adjacent_damage (pair), unhex (pair), area_strip {n, damage (pair), dtype}, strip_hit (1)}.
static func _if_removed(t: String, out: Dictionary) -> void:
	var m := RegEx.create_from_string("\\bif (?:you lose an enchantment|an enchantment (?:was|is) (?:removed|lost)|a dervish enchantment was removed)(?: in this way)?,? (.*)$").search(t)
	if m == null:
		return
	var c := m.get_string(1)
	var ir := {}
	var d := RegEx.create_from_string("deals? \\+%str(\\d)% additional damage").search(c)
	if d:
		ir.damage = int(d.get_string(1))
	if c.contains("removes a stance"):
		ir.strip_stance = true
	var rc := RegEx.create_from_string("(?:this skill|this signet|it) recharges (?:%str(\\d)%|(\\d+))%+ faster").search(c)
	if rc:
		ir.recharge_pct = {pair = int(rc.get_string(1))} if rc.get_string(1) != "" else {flat = int(rc.get_string(2))}
	var ad := RegEx.create_from_string("adjacent foes take %str(\\d)% damage").search(c)
	if ad:
		ir.adjacent_damage = int(ad.get_string(1))
	var uh := RegEx.create_from_string("you also lose %str(\\d)% hex").search(c)
	if uh:
		ir.unhex = int(uh.get_string(1))
	var ar := RegEx.create_from_string("all nearby foes lose (\\d+) enchantments? and take %str(\\d)% (?:([a-z]+) )?damage").search(c)
	if ar:
		ir.area_strip = {n = int(ar.get_string(1)), damage = int(ar.get_string(2)), dtype = ar.get_string(3) if ar.get_string(3) else "typeless"}
	if c.contains("remove an enchantment from each foe you hit"):
		ir.strip_hit = 1
	if ir:
		out.if_removed = ir


static func _unblockable(t: String, out: Dictionary) -> void:
	## UB-1 (the skill's own text): "cannot be blocked" / "unblockable" sentences into out.unblockable / out.unblock.
	const IFS := {"if you are under the effects of an enchantment": "self_enchanted",
		"if your target is under the effects of an enchantment": "target_enchanted",
		"if target foe is suffering from weakness": "target_weakness", "if you are not using a stance": "no_stance"}
	for sentence in t.split("."):
		if not (sentence.contains("cannot be blocked") or sentence.contains("unblockable")):
			continue
		if sentence.contains("blinded foes") or sentence.contains("animal companion") or sentence.contains("chance"):
			continue  # by blinded foes only; a pet's attacks; a chance (an item mod): gaps (RULES.md)
		if RegEx.create_from_string("^\\s*for (%str\\d%|\\d+) second").search(sentence) or sentence.contains("next attack"):  # the
			# duration leads ("this attack ... cause a deep wound for N seconds" is the attack's own)
			var next := RegEx.create_from_string("next %str(\\d)% attack").search(sentence)
			var kind := "melee" if sentence.contains("melee attacks") else ("daggers" if sentence.contains("dagger attacks")
				else ("bow" if sentence.contains("arrows") else ("skill" if sentence.contains("next attack skill") else "")))
			out.unblock = {who = "ally" if RegEx.create_from_string("ally's|\\bally\\b|party member").search(sentence) else "self",
				kind = kind, count = int(next.get_string(1)) if next else 0, next = 1 if sentence.contains("next attack") else 0}
			continue
		var when := "always"
		if sentence.strip_edges().begins_with("if "):
			when = "gap"
			for clause in IFS:
				if sentence.strip_edges().begins_with(clause):
					when = IFS[clause]
		out.unblockable = when


static func _heals2(t: String, out: Dictionary) -> void:
	## HE-2 (each skill's own text): heal_mod - "gains only two-thirds health from healing" (-1/3), "receive %strN%%
	## less benefit from healing" (-pair), "gains %strN%% more health when healed" (+pair): {pair, flat (a fraction)};
	## heal_if - "if that ally is suffering from a condition / under the effects of an enchantment / a condition is
	## removed, ... healed for (an additional) %strN%": {pair, gate: GC-2 state}; fatal_save - "the next time ... would
	## take fatal damage / receives damage that would be fatal, the damage is negated and that ally is healed for %strN%".
	if t.contains("only two-thirds health from healing"):
		out.heal_mod = {pair = 0, flat = -1.0 / 3.0}
	var less := RegEx.create_from_string("%str(\\d)%%+ less benefit from healing").search(t)
	var less_flat := RegEx.create_from_string("(?<!%str)(?<!\\d)(\\d+)%+ less benefit from healing").search(t)  # HE-3: a fixed one (122)
	if less_flat and not less:
		out.heal_mod = {pair = 0, flat = -int(less_flat.get_string(1)) / 100.0}
	var more := RegEx.create_from_string("gains? %str(\\d)%%+ more health when healed").search(t)
	if less:
		out.heal_mod = {pair = -int(less.get_string(1)), flat = 0.0}
	elif more:
		out.heal_mod = {pair = int(more.get_string(1)), flat = 0.0}
	for sentence in t.split("."):
		var g := ""
		if RegEx.create_from_string("if (?:that|target) ally is suffering from a condition").search(sentence):
			g = "condition"
		elif RegEx.create_from_string("if (?:that|target) ally is (?:under the effects of an enchantment|enchanted)").search(sentence):
			g = "enchanted"
		elif sentence.contains("if a condition is removed"):
			g = "cond_removed"
		var h := RegEx.create_from_string("healed for (?:an additional )?%str(\\d)%|an additional %str(\\d)% health").search(sentence)
		if g != "" and h:
			out.heal_if = {pair = int(h.get_string(1) if h.get_string(1) != "" else h.get_string(2)), gate = g}
	if RegEx.create_from_string("heal yourself and party members within earshot for %str(\\d)%").search(t):
		out.heal_party = {pair = int(RegEx.create_from_string("earshot for %str(\\d)%").search(t).get_string(1)), gate = "", self_too = true}  # HE-3 (279)
	var hp_en := RegEx.create_from_string("you are healed for %str(\\d)% health\\.\\s*also heals all enchanted party members for %str(\\d)%").search(t)
	if hp_en:
		out.self_heal = int(hp_en.get_string(1))  # HE-3 (1527): you, then every enchanted party member
		out.heal_party = {pair = int(hp_en.get_string(2)), gate = "enchanted", self_too = false}
	var fm := RegEx.create_from_string("if that foe has more health than you, you are healed for %str(\\d)%").search(t)
	if fm:
		out.heal_if = {pair = int(fm.get_string(1)), gate = "foe_more_health"}  # HE-3 (952)
	var lw := RegEx.create_from_string("the next time damage drops target ally's health below %str(\\d)%%+, that ally is healed for %str(\\d)%").search(t)
	if lw:
		out.low_save = {below = int(lw.get_string(1)), pair = int(lw.get_string(2))}  # HE-3 (1504)
	var fs := RegEx.create_from_string("the next time [^,]*?(?:would take fatal damage|receives damage that would be fatal), (?:the|that) damage is negated and that ally is healed for %str(\\d)%").search(t)
	if fs:
		out.fatal_save = int(fs.get_string(1))


static func _removals(t: String, out: Dictionary) -> void:
	## DS-6 / RM-1: interrupts and removals as this skill's own effect (the if / later / "for each" sentences aside),
	## then RM-1's gated removals. Also for a description with no attribute pair (most removals have none).
	var ifs := RegEx.create_from_string("\\b(if|when|whenever|while|unless|each time)\\b")
	var later := RegEx.create_from_string(LATER)
	for raw in t.split("."):  # DS-6: interrupts and removals, as this skill's own effect (no condition word)
		var sentence := RegEx.create_from_string("^\\s*if (?:it|this attack) hits,\\s*").sub(raw, "")  # RM-2: the landing, not a gate (1634, 1485)
		if ifs.search(sentence) or later.search(sentence) or sentence.contains("for each") or sentence.contains("dervish enchantment"):
			continue  # RM-2: a Dervish enchantment is your own (DV-1), not the foe's
		var all := sentence.contains(" all ")
		var foe_side := RegEx.create_from_string("\\b(each foe|foes?)\\b[^.]*\\b(los|cured)").search(sentence) != null and not sentence.contains("enchantment")
		if RegEx.create_from_string("\\b(remov|cure|lose)[a-z]* [^.]{0,30}\\bconditions?\\b").search(sentence):
			if foe_side:  # RM-1: "each foe you hit loses 1 condition", "foes ... are cured of": the foes', not yours
				out.foe_cure = {n = 99 if all or sentence.contains("any") else _count(sentence, "condition"), area = "adjacent_you" if sentence.contains("adjacent to you") else "target"}
			else:
				out.cure = 99 if all else _count(sentence, "condition")
				if sentence.contains("all party members"):
					out.cure_party = true  # RM-1: every party member in earshot
		if RegEx.create_from_string("\\b(remov|lose)[a-z]* [^.]{0,30}\\bhex(es)?\\b").search(sentence):
			out.unhex = 99 if all else _count(sentence, "hex")
		if RegEx.create_from_string("\\b(remov|lose)[a-z]* [^.]{0,30}\\benchantments?\\b").search(sentence):
			out.strip = 99 if all else _count(sentence, "enchantment")
		if sentence.contains("party members also lose that same enchantment"):
			out.strip_party = true  # RM-1: the target's party members lose the same one(s)
	_removal_gates(t, out)  # RM-1
	var named := RegEx.create_from_string("removes the (blindness|poison|disease|bleeding|crippled|burning|weakness|dazed|deep wound|cracked armor) condition").search(t)
	if named:  # RM-2 (1513): that one condition, off the bearer
		out.cure_named = {"blindness": "blind", "deep wound": "deep_wound", "cracked armor": "cracked_armor"}.get(named.get_string(1), named.get_string(1))


static func _count(sentence: String, noun: String) -> int:
	## RM-1: "up to 2 hexes", "two conditions", "1 condition", "a / one hex" before noun -> the number (1 if none).
	var m := RegEx.create_from_string("\\b(?:up to )?(\\d+|one|two|three|four|a|an)(?: additional)? (?:negative )?%s" % noun).search(sentence)
	if m == null:
		return 1
	var w := m.get_string(1)
	return int(w) if w.is_valid_int() else {"one": 1, "a": 1, "an": 1, "two": 2, "three": 3, "four": 4}.get(w, 1)


static func _removal_gates(t: String, out: Dictionary) -> void:
	## RM-1 (each skill's own text; the DS-6 loop skips if-sentences): "if target ally is under the effects of an
	## enchantment, that ally loses one hex and one condition" (gate "enchanted"); "if target foe has more than %strN%%
	## health, that foe loses all enchantments" (gate ["above", pair]); "if you have more enchantments than target foe,
	## this skill has no effect" (remove_unless "fewer_enchantments").
	for sentence in t.split("."):
		var g = null
		if RegEx.create_from_string("^\\s*if (?:that|target) ally is (?:under the effects of an enchantment|enchanted), ").search(sentence):
			g = "enchanted"
		if RegEx.create_from_string("^\\s*if target (?:touched )?foe is knocked down, ").search(sentence):
			g = "foe:knocked_down"  # RM-2 (1645)
		var above := RegEx.create_from_string("^\\s*if target foe has more than %str(\\d)%%+ health, ").search(sentence)
		if above:
			g = ["above", int(above.get_string(1))]
		if g == null:
			continue
		var did := false
		if RegEx.create_from_string("\\blos[a-z]* [^.]{0,30}\\bconditions?\\b").search(sentence):
			out.cure = 99 if sentence.contains(" all ") else _count(sentence, "condition")
			did = true
		if RegEx.create_from_string("\\blos[a-z]* [^.]{0,30}\\bhex(es)?\\b").search(sentence):
			out.unhex = 99 if sentence.contains(" all ") else _count(sentence, "hex")
			did = true
		if RegEx.create_from_string("\\blos[a-z]* [^.]{0,30}\\benchantments?\\b").search(sentence):
			out.strip = 99 if sentence.contains(" all ") else _count(sentence, "enchantment")
			did = true
		if did:
			out.remove_gate = g
	if t.contains("if you have more enchantments than target foe, this skill has no effect"):
		out.remove_unless = "fewer_enchantments"


static func _blocks4(t: String, out: Dictionary) -> void:
	## BL-4 (each skill's own text): block_adrenaline - "if it / this attack is blocked, you gain N strikes worth of
	## adrenaline"; block_react - a chance block's "whenever you block a melee attack / a projectile / an attack this way":
	## {kind: melee|projectile|"", attacker: pair, adjacent: pair, energy: +N / -pair, adrenaline: bool};
	## no_block - "target foe cannot block"; block_skills - "you block any attack skills used against you".
	var ba := RegEx.create_from_string("if (?:it|this attack|[a-z' ]+) is blocked,? you gain (\\d+) strikes? (?:worth )?of adrenaline").search(t)
	if ba:
		out.block_adrenaline = int(ba.get_string(1))
	var rx := {}
	for sentence in t.split("."):
		var w := RegEx.create_from_string("(?:whenever you block (a melee attack|a projectile|an attack)[^,]*|for each successful (melee attack )?block(?:ed)?)").search(sentence)
		if w == null and not sentence.contains("for each successful melee attack blocked"):
			continue
		var what := w.get_string(1) if w else ""
		rx.kind = "melee" if what == "a melee attack" or sentence.contains("melee attack blocked") or (w and w.get_string(2) != "") else ("projectile" if what == "a projectile" else "")
		var att := RegEx.create_from_string("the attacker suffers %str(\\d)% damage").search(sentence)
		if att:
			rx.attacker = int(att.get_string(1))
		var adj := RegEx.create_from_string("adjacent foes take %str(\\d)% damage").search(sentence)
		if adj:
			rx.adjacent = int(adj.get_string(1))
		var eg := RegEx.create_from_string("gain (?:adrenaline and )?(\\d+) energy").search(sentence)
		if eg:
			rx.energy = int(eg.get_string(1))
		var el := RegEx.create_from_string("you lose %str(\\d)% energy").search(sentence)
		if el:
			rx.energy_loss = int(el.get_string(1))
		if sentence.contains("you gain adrenaline"):
			rx.adrenaline = true
	if rx.size() > 1 or (rx.size() == 1 and not rx.has("kind")):
		out.block_react = rx
	if t.contains("target foe cannot block"):
		out.no_block = true
	if t.contains("you block any attack skills used against you"):
		out.block_skills = true


static func _speeds(t: String, out: Dictionary) -> void:
	## SS-1 (each skill's own text): a fixed "move / attack N% faster" (no pair: the DS-2 rule reads only pairs) into
	## move_flat / attack_flat; "move(s) / attack(s) N% slower" (pair or fixed) into slow_move / slow_attack =
	## {pair, flat, who: "foe" (the target) | "self"}. Sentences with if/when/while, or about a pet, spirits or foes in
	## general ("all nearby foes", "foes in this area"), are left out (GUESSES.md).
	var gate := RegEx.create_from_string("\\b(if|when|whenever|while|unless)\\b")
	for sentence in t.split("."):
		var s := RegEx.create_from_string("\\bif (?:it|this attack) hits\\b,?\\s*").sub(sentence.strip_edges(), "", true)  # SS-2: the landing, not a gate (213)
		var gm := gate.search(s)
		var sgate: Array = []
		if gm and gm.get_start() > 0:
			s = s.substr(0, gm.get_start()).strip_edges()  # SS-2: the speed before a gate clause still counts (950, 455)
		elif gm:
			var lead := RegEx.create_from_string("^if ([^,]+), (.*)$").search(s)  # EL-1: a leading "if <state>," the GC gates know (Mind Freeze)
			sgate = state_gate(lead.get_string(1)) if lead else []
			if sgate.is_empty():
				continue
			s = lead.get_string(2)
		var area := RegEx.create_from_string("^(?:for [^,]+, )?target (?:foe )?and (?:all )?(adjacent foes|foes in the area|nearby foes)").search(s)  # AS-3; SS-2: "target foe and all nearby foes" (1236), "target and adjacent foes"
		var around := RegEx.create_from_string("(?:^|, )(?:all nearby foes|all foes in this area|they)\\b").search(s)  # SS-2: 173, 212 (you); 234 (the target's area)
		if s == "" or (area == null and around == null and RegEx.create_from_string("companion|\\bpet\\b|spirit|nearby foes|foes in (this|the) area|foes within|blasphemy").search(s)):
			continue
		if RegEx.create_from_string("\\b(companion|pet|spirit|blasphemy|snowball)").search(s):
			continue
		for kind in ["move", "attack"]:
			var fast := RegEx.create_from_string("\\b(?:you|target ally|these allies)[^,;]*?\\b%ss? (\\d+)%%+ faster" % kind).search(s)
			if fast and not out.has(kind) and not out.has(kind + "_flat"):
				out[kind + "_flat"] = int(fast.get_string(1))
			var ffast := RegEx.create_from_string("\\btarget foe %ss (%%str(\\d)%%|\\d+)%%+ faster" % kind).search(s)
			if ffast and kind == "move":  # SS-2 (927): the foe moves faster (a hex)
				out.foe_fast = {pair = int(ffast.get_string(2)) if ffast.get_string(2) != "" else 0, flat = int(ffast.get_string(1)) if ffast.get_string(2) == "" else 0}
			var slow := RegEx.create_from_string("\\b%ss?(?:,? and (?:move|attack)s?)*(?:,? and uses skills)? (?:up to )?(%%str(\\d)%%|\\d+)%%+ slower" % kind).search(s)
			if slow and not out.has("slow_" + kind):
				var who := "self" if RegEx.create_from_string("^(?:for [^,]+, )?you ").search(s) else "foe"
				var ar := ""
				if area:
					ar = {"adjacent foes": "adjacent", "foes in the area": "in_the_area", "nearby foes": "nearby"}[area.get_string(1)]
				elif around and around.get_string(0).contains("nearby"):
					who = "area_you"  # SS-2: every foe near you (173, 212)
					ar = "nearby"
				elif around:
					ar = "in_the_area"  # SS-2 (234): the target and the foes in its area
				out["slow_" + kind] = {pair = int(slow.get_string(2)) if slow.get_string(2) != "" else 0,
					flat = int(slow.get_string(1)) if slow.get_string(2) == "" else 0, who = who, area = ar, gate = sgate}  # AS-3: and those foes; EL-1 gate
	var gm2 := RegEx.create_from_string("gains %str(\\d)%%+ movement").search(t)
	if gm2 and not out.has("move"):
		out.move = int(gm2.get_string(1))  # SS-2 (1788): "gains N% movement" = moves N% faster
	var ms := RegEx.create_from_string("your movement is slowed by (\\d+)%").search(t)
	if ms and not out.has("slow_move"):
		out.slow_move = {pair = 0, flat = int(ms.get_string(1)), who = "self", area = ""}  # SS-2 (361)
	var mr := RegEx.create_from_string("if a condition was removed in this way, that ally moves %str(\\d)%%+ faster").search(t)
	if mr:
		out.move_if_removed = int(mr.get_string(1))  # SS-2 (1599): after the cure, only if it removed one
	var rh := RegEx.create_from_string("while hexed, they attack (\\d+)%+ faster").search(t)
	if rh:  # AS-3: Reckless Haste: the hexed foes attack faster (its miss chance is SC-13's)
		out.foe_attack_fast = {pct = int(rh.get_string(1)), area = "adjacent" if t.contains("target foe and all adjacent foes are hexed") else ""}
	if RegEx.create_from_string("when you (?:activate|cast) this (?:enchantment|spell|skill), all adjacent foes are interrupted").search(t):
		out.cast_interrupt_adjacent = true  # DR-8: Lyssa's Haste (foes adjacent to you)
	if RegEx.create_from_string("when this enchantment ends, all adjacent foes are interrupted").search(t):
		out.end_interrupt_adjacent = true  # DR-8
	var st := RegEx.create_from_string("anyone striking target ally with an attack is knocked down(?: and suffers %str(\\d)% (\\w+) damage)?").search(t)
	if st:  # SJ-1: Shield of Judgment, Ice Breaker: the attacker is knocked down (and takes the pair as that type)
		out.struck = {pair = int(st.get_string(1)) if st.get_string(1) else 0, dtype = st.get_string(2)}
	var sh := {}  # SP-2: what a ritual's spirit does when its attack lands (spirit.gd stand-in; actor._land -> spirit_hit)
	if RegEx.create_from_string("anyone struck by (?:its|this spirit's) attacks? is interrupted").search(t):
		sh.interrupt = true  # Dissonance
	var wl := RegEx.create_from_string("whenever this spirit's attack hits a stationary foe, that foe is knocked down and the spirit loses %str(\\d)% health").search(t)
	if wl:
		sh.knockdown_still = int(wl.get_string(1))  # Wanderlust: the spirit's health cost (a pair)
	if not sh.is_empty():
		out.spirit_hit = sh
	if RegEx.create_from_string("^\\s*for (?:%str\\d%|\\d+) second(?:\\[s\\]|s)?, you [^.]*?cannot be knocked down").search(t) \
			or RegEx.create_from_string("\\.\\s*for (?:%str\\d%|\\d+) second(?:\\[s\\]|s)?, you [^.]*?cannot be knocked down").search(t):
		out.no_knockdown = true  # IM-1: Dolyak Signet, Balanced Stance, Ice Fort, Fleeting Stability (the user, for its duration)
	var imm := RegEx.create_from_string("\\byou are immune to (conditions|disease|bleeding|poison|blindness|burning|weakness)\\b").search(t)
	if imm:  # IM-1: Ice Fort ("conditions"), Avatar of Grenth ("disease")
		out.immune = {"conditions": "all", "disease": "disease", "bleeding": "bleeding", "poison": "poisoned", "blindness": "blind",
			"burning": "burning", "weakness": "weakness"}[imm.get_string(1)]
	var ci := RegEx.create_from_string("\\b(you and target ally|you)\\b[^.]*? (?:are|is) immune to critical (?:hits|attacks)|you do not suffer extra damage from a critical attack").search(t)
	if ci:  # IM-1: Stone Sheath (you and target ally), Stoneflesh Aura; Balanced Stance (no extra critical damage: read as no critical hit)
		out.crit_immune = {ally = ci.get_string(1) == "you and target ally"}
	if t.contains("one foe in that area is interrupted"):
		out.interrupt_tick = true  # EL-2: Lightning Storm (each tick)
	var ep := RegEx.create_from_string("when [^,]+ ends, you lose %str(\\d)% health for each point of energy you have").search(t)
	if ep:
		out.end_health_per_energy = int(ep.get_string(1))  # EL-2: Ether Prodigy
	var er := RegEx.create_from_string("each time you cast a spell, you gain %str(\\d)% energy and %str(\\d)% health for each enchantment on you").search(t)
	if er:
		out.spell_renew = {energy = int(er.get_string(1)), health = int(er.get_string(2))}  # EL-2: Ether Renewal
	if t.contains("take twice as long to activate signets"):
		out.signet_slow = 2.0  # EL-2: Rust (target and adjacent foes)
	var cw := RegEx.create_from_string("foes adjacent to you are struck for %str(\\d)% damage but are cured of any negative conditions\\. each condition removed deals %str(\\d)% damage").search(t)
	if cw:
		out.cure_wave = {damage = int(cw.get_string(1)), per = int(cw.get_string(2))}  # EL-2: Crystal Wave
	if RegEx.create_from_string("all incoming damage is reduced to 0").search(t):
		out.reduce_all = true  # EL-1: Ice Fort
	if RegEx.create_from_string("\\bends if you move\\b").search(t):
		out.end_on_move = true  # EL-1: Ice Fort (the user's own effect ends when the user moves)
	var oh := RegEx.create_from_string("if you are overcast, allies in the blast radius are healed for %str(\\d)% health").search(t)
	if oh:
		out.overcast_area_heal = int(oh.get_string(1))  # EL-1: Phoenix
	var sdm := RegEx.create_from_string("(?:this spirit|this spirit's attacks) deals? %str(\\d)% damage").search(t)
	if sdm:
		out.spirit_damage = int(sdm.get_string(1))  # GQ-1: a ritual's "this spirit (its attacks) deals N damage" (6 rituals)
	if RegEx.create_from_string("\\byou and target (?:other )?ally\\b").search(t):
		out.doublecast = true  # PA-10: an enchantment on you and the target ally (Double Dragon, Stone Sheath, Energy Boon, Gust)
	if t.contains("this echo is reapplied every time a chant or shout ends"):
		out.refrain = true  # PA-11: a Refrain (heroes keep "They're on Fire!" going out of combat for it)
	if RegEx.create_from_string("ends if you use a skill").search(t):
		out.end_on_skill = true  # AS-3: Berserker Stance
	if RegEx.create_from_string("ends if (?:any of )?(?:you|your attacks) fails? to hit|ends the next time you fail to hit").search(t):
		out.end_on_miss = true  # MS-1: Tiger Stance, Seeking Arrows, Fox's Promise
	var wg := RegEx.create_from_string("you gain %str(\\d)% energy whenever your arrows hit, but lose (\\d+) energy whenever your arrows fail to (?:hit|strike)").search(t)
	if wg:
		out.arrow_wager = {pair = int(wg.get_string(1)), lose = int(wg.get_string(2))}  # MS-1: Marksman's Wager


static func _reduction(t: String, out: Dictionary) -> void:
	## RED-1 (wiki "Damage reduction", "Order of damage modifiers"; each skill's own text): damage the bearer takes, less
	## a percentage (reduce_pct {pair, type: "" = all}: "all damage you take is reduced by N%", "takes N% less damage")
	## or a fixed amount (reduce_flat: pair, "damage you receive is reduced by N"). Clauses with a condition on the
	## attacker ("from foes ...", "from spells") are left out (GAPs). Mantras: _self_trigger.
	for sentence in t.split("."):
		if RegEx.create_from_string("\\bfrom (foes|spells|attacks)\\b|\\bwhenever\\b|\\bif\\b|next time|spirits|minions").search(sentence):
			continue
		var pct := RegEx.create_from_string("(?:all damage you take is reduced by|damage dealt to target (?:other )?ally is reduced by|takes?) %str(\\d)%%+(?: less damage)?").search(sentence)  # TG-5 E: Life Barrier's
		if pct and (sentence.contains("less damage") or sentence.contains("is reduced by")) and not out.has("reduce_pct"):
			out.reduce_pct = {pair = int(pct.get_string(1)), type = ""}
		var flat := RegEx.create_from_string("damage (?:you receive|(?:and life steal )?received by target ally) is reduced by %str(\\d)%(?!%)").search(sentence)  # PS-1: Shielding Hands
		if flat and not out.has("reduce_flat"):
			out.reduce_flat = int(flat.get_string(1))
		var early := RegEx.create_from_string("you take -%str(\\d)% less damage").search(sentence)
		if early:  # Defy Pain: before the percentage group ("Order of damage modifiers")
			out.reduce_first = int(early.get_string(1))


## RED-2 reduce_from - "<who> take(s) %strN%[%] less damage from <attackers>": {pair, pct (bool), from: condition |
##               burning | spell | less_health | water_hex, party (party members within earshot, else the bearer)}
const REDUCE_FROM := [
	["condition", "less damage from foes suffering from a condition"],
	["burning", "less damage from foes suffering from burning"],
	["spell", "less damage from spells"],
	["less_health", "less damage from foes with less health than you"],
	["water_hex", "less damage from foes under the effect of water magic hexes"],
]


static func _reduction_from(t: String, out: Dictionary) -> void:
	## RED-2: RED-1's attacker-conditional clauses (it skips them).
	for row in REDUCE_FROM:
		var m := RegEx.create_from_string("\\btakes? %str(\\d)%(%*) " + row[1]).search(t)
		if m:
			out.reduce_from = {pair = int(m.get_string(1)), pct = m.get_string(2) != "", from = row[0],
				party = t.contains("party members within earshot take")}
			return


static func _trigger(t: String, out: Dictionary) -> void:
	## TG-1 (each skill's own text): "whenever / each time target [foe|ally] attacks / hits with an attack / casts a
	## spell / uses a skill, ..." on a hex or enchantment: out.trigger = {on: [attack|hit|spell|skill...], effect:
	## damage|energy_loss|heal|steal|caster_energy, pair (or amount: a literal), adjacent (that foe's adjacent allies too),
	## nearby (one nearby foe too)}. Its amount is then the trigger's, not an effect of the cast (those keys go).
	if _self_trigger(t, out):  # TG-2: the caster's own "whenever you ..." first
		return
	if _ench_trigger(t, out):  # TG-4b: dervish enchantments lost, renews
		return
	if _took_trigger(t, out):  # TG-4: on the bearer's damage taken
		return
	if _party_trigger(t, out):  # TG-5 C: "whenever a party member hits ..." (an Order on its caster)
		return
	if _shout_end_trigger(t, out):  # TG-5 F: the Finales, "Fall Back!"
		return
	var clum := RegEx.create_from_string("the next time each foe attacks, the attack is interrupted and that foe suffers %str(\\d)% damage").search(t)
	if clum:  # GP-2 Clumsiness: on each foe it hexed, once: its attack is interrupted and it takes the damage (not on the cast)
		out.trigger = {on = ["attack"], effect = "damage", pair = int(clum.get_string(1)), interrupt_self = true, once = true, each = true}
		out.erase("damage")
		return
	# HX-2c (each hex's own text): triggered damage on the hexed foe, not on the cast
	var inep := RegEx.create_from_string("the next time the target foe or any adjacent foe attacks, they take %str(\\d)% damage and are blinded for (\\d+) seconds").search(t)
	if inep:  # Ineptitude (each foe it hexed, once)
		out.trigger = {on = ["attack"], effect = "damage", pair = int(inep.get_string(1)), then_cond = ["blind", float(inep.get_string(2))], once = true, each = true}
		out.erase("damage")
		return
	var vis := RegEx.create_from_string("target foe and adjacent foes take %str(\\d)% damage whenever they use a skill and %str(\\d)% additional damage if not under the effects of another mesmer hex").search(t)
	if vis:  # Visions of Regret
		out.trigger = {on = ["skill"], effect = "damage", pair = int(vis.get_string(1)), bonus_not_mesmer = int(vis.get_string(2)), each = true}
		out.erase("damage")
		return
	var fru := RegEx.create_from_string("target foe casts spells %str(\\d)%%+ slower and takes %str(\\d)% damage whenever interrupted\\. if a skill is interrupted, frustration deals double damage").search(t)
	if fru:  # Frustration (actor/player interrupt fire "interrupted")
		out.cast_slower = int(fru.get_string(1))
		out.trigger = {on = ["interrupted"], effect = "damage", pair = int(fru.get_string(2)), double_on = "skill_interrupted"}
		out.erase("damage")
		return
	var mis := RegEx.create_from_string("the next spell that target foe casts on one of your allies fails and deals %str(\\d)% damage to that foe and 75%% of that damage to all nearby foes").search(t)
	if mis:  # Mistrust (once)
		out.trigger = {on = ["spell"], effect = "mistrust", pair = int(mis.get_string(1)), interrupt_self = true, once = true}
		out.erase("damage")
		out.erase("area_foes")  # its "75% to all nearby foes" is the splash, not more hexed foes
		return
	var sc := RegEx.create_from_string("each time target foe is the target of an enchantment, the caster of that enchantment takes %str(\\d)% damage").search(t)
	if sc:  # Scourge Enchantment
		out.trigger = {on = ["enchanted"], effect = "damage_other", pair = int(sc.get_string(1))}
		out.erase("damage")
		return
	var wi := RegEx.create_from_string("if target foe's energy reaches 0, that foe takes %str(\\d)% damage and wither ends").search(t)
	if wi:  # Wither (effects.gd tick)
		out.zero_energy_damage = int(wi.get_string(1))
		out.erase("damage")
	if t.contains("when a foe hexed with panic successfully uses a skill, all other nearby foes are interrupted"):
		out.trigger = {on = ["skill_done"], effect = "interrupt_near", amount = 0, each = true}  # GP-2 Panic: the bearer's nearby allies
		return
	var rx := RegEx.create_from_string("(?:whenever|each time) (?:target (?:foe|other ally|ally) |that foe |target )(attacks or uses a skill|attacks or casts a spell|hits with an attack|hits a foe|attacks|casts a spell|uses a skill)[^,]*,\\s*(.*)$")
	var alt := RegEx.create_from_string("^(.*) whenever that foe (attacks|casts a spell|fails to hit)(?: in combat)?$")  # DR-8: "fails to hit" (MS-1's miss)  # "target foe loses 5 energy whenever that foe attacks"
	for sentence in t.split("."):
		var on := ""
		var what := ""
		sentence = sentence.replace("on a creature with less health ", "on a creature with less health, ")  # TG-3: Spoil Victor has no comma there
		var m := rx.search(sentence)
		if m:
			on = m.get_string(1)
			what = m.get_string(2)
		else:
			var m2 := alt.search(sentence.strip_edges())
			var m3 := RegEx.create_from_string("^(.*) when an enchantment or hex is cast on that target$").search(sentence.strip_edges())
			if m2 == null and m3 == null:
				continue
			on = m2.get_string(2) if m2 else "hexed or enchanted"  # PS-1: Soul Barbs, on the bearer when either lands on it
			what = m2.get_string(1) if m2 else m3.get_string(1)
		var less := sentence.contains("on a creature with less health")  # TG-3: Spoil Victor (checked when it fires)
		if (sentence.contains("on a creature with") and not less) or sentence.contains("is hit by"):
			continue  # a condition on the creature it hits, or hits taken: not this rule (GAPs; TG-3 reads "is hit by a melee attack")
		var tr := {on = Array(on.replace("fails to hit", "miss").replace("hits with an attack", "hit").replace("hits a foe", "hit").replace("casts a spell", "spell").replace("uses a skill", "skill")
			.replace("attacks", "attack").split(" or "))}
		if less:
			tr.less_health = true  # TG-3: only on a creature with less health than its bearer
		var pair := RegEx.create_from_string("%str(\\d)%(?! second)").search(what)  # not the "for N seconds" lead
		var lit := RegEx.create_from_string("\\b(\\d+) (?:energy|health|damage)").search(what)
		if pair:
			tr.pair = int(pair.get_string(1))
		elif lit:
			tr.amount = int(lit.get_string(1))
		else:
			continue
		if what.contains("you steal") and what.contains("energy"):
			tr.effect = "energy_steal"
		elif what.contains("you steal"):
			tr.effect = "steal"
		elif what.contains("you gain") and what.contains("energy"):
			tr.effect = "caster_energy"
		elif what.contains("you gain") and what.contains("health"):
			tr.effect = "caster_heal"  # TG-5 C: Live Vicariously ("whenever target ally hits a foe, you gain N Health")
		elif what.contains("energy"):
			tr.effect = "energy_loss"
		elif what.contains("lose") and what.contains("health"):
			tr.effect = "damage"  # TG-3: "that foe loses N health" (raw, as the trigger's damage: no armor)
		elif what.contains("healed"):
			tr.effect = "heal"
		elif what.contains("damage"):
			tr.effect = "damage"
		else:
			continue
		tr.adjacent = what.contains("adjacent allies of that foe")
		tr.nearby = what.contains("one nearby foe")
		out.trigger = tr
		for k in {"damage": ["damage", "area_foes", "damage_bonus", "damage_gate"], "steal": ["steal"], "energy_steal": ["energy_steal"], "caster_energy": ["energy"],
				"heal": ["heal"], "energy_loss": ["drain"]}.get(tr.effect, []):
			out.erase(k)  # the trigger's amount, not the cast's
		return


static func _when_hit(t: String, out: Dictionary) -> void:
	## TG-3 (SC-1 #1 leftovers, each skill's own text): "whenever target ally is hit by a melee attack, all adjacent foes
	## lose all adrenaline and N energy" (Visages) -> out.melee_hit. (Whirling Defense's block trigger is BL-4's block_react.)
	var v := RegEx.create_from_string("whenever target ally is hit by a melee attack, all adjacent foes lose all adrenaline and (\\d+) energy").search(t)
	if v:
		out.melee_hit = {energy = int(v.get_string(1)), adrenaline = true}


static func _step(t: String, out: Dictionary) -> void:
	## SH-1 (SC-1 #21, each skill's own text): a shadow step / teleport when the skill is cast: to target foe ("shadow step
	## to target foe", "teleport to target foe's location"), to target (other) ally, to a nearby location directly away
	## from your target, to a corpse it exploits; "you return to your original location" when it ends. Triggered steps
	## ("the next time ...") and moving others (spirits, resurrections) are left out (gaps).
	if RegEx.create_from_string("\\bthe next time\\b").search(t):
		return
	if RegEx.create_from_string("shadow step to target foe|teleport to target foe's location").search(t):
		out.step = "foe"
	elif RegEx.create_from_string("shadow step to target (?:other )?ally").search(t):
		out.step = "ally"
	elif "directly away from your target" in t:
		out.step = "away"
	elif RegEx.create_from_string("teleport to that corpse's location").search(t):
		out.step = "corpse"
	elif RegEx.create_from_string("when [^,.]+ ends, you shadow step to your original location").search(t):
		out.step = "stay"  # TP-1: Shadow of Haste: no move now, back here when it ends
		out.step_back = true
	elif "shadow step to a random location in the area" in t:
		out.step = "random_area"  # TP-1: Side Step
	elif "you and target summoned creature shadow step to each other's location" in t:
		out.step = "swap"  # TP-1: Swap
	elif RegEx.create_from_string("^\\s*shadow step to target spirit").search(t):
		out.step = "spirit"  # TP-1: Spirit Walk
	if "teleport target allied spirit to your location" in t:
		out.pull = "spirit"  # TP-1: Draw Spirit
	elif "is teleported to your current location" in t:
		out.pull = "ally"  # TP-1: Rebirth (the resurrected ally)
	if out.has("step") and "return to your original location" in t:
		out.step_back = true


static func _armor(t: String, out: Dictionary) -> void:
	## AM-1 (SC-1 #20, each skill's own text): a fixed "+N armor" (DS-3 reads only pairs), "+N armor against physical /
	## elemental damage", "lose %strN% armor against ..." -> out.armor_fixed = [{pts (or pair), vs: "" | "physical" |
	## "elemental", gate: [] | ["self_not_moving"] | ["self_condition"]}], out.armor_who = "party" | "self". A ward's area
	## ("allies in this area") isn't modelled (a gap).
	var list := []
	var who := "self"
	for sentence in t.split("."):
		if "in this area" in sentence:
			continue  # a ward: its ground area isn't modelled
		if RegEx.create_from_string("party members within earshot|allies within earshot").search(sentence):
			who = "party"
		for m in RegEx.create_from_string("(\\+(\\d+)|lose %str(\\d)%) armor(?: against (physical|elemental) damage)?").search_all(sentence):
			var e := {vs = m.get_string(4), gate = []}
			if m.get_string(2) != "":
				e.pts = int(m.get_string(2))
			else:
				e.pair = int(m.get_string(3))
				e.lose = true
			if "when not moving" in sentence:
				e.gate = ["self_not_moving"]
			elif "if you have a condition" in sentence:
				e.gate = ["self_condition"]
			list.append(e)
	if list:
		out.armor_fixed = list
		out.armor_who = who


static func _next(t: String, out: Dictionary) -> void:
	## NX-1 (SC-1 #17, each skill's own text): "the next [N] attack skill(s) / attack(s) / skill(s) used by you / target
	## ally / each ally within earshot [for N seconds] deals +N damage [against foes with more than N% health] / deals N
	## damage to up to N adjacent foes / causes <condition> for N seconds / removes 1 condition" -> out.next = {on, count,
	## who, secs (pair, 0 = until used), damage, gate, splash, condition [id, pair], cure}. Its amounts are the charge's,
	## not the cast's (those keys go). NX-2: "cannot be interrupted" (steady), "the next signet you activate recharges
	## N% faster" (on signet, recharge). Other "next" effects (spells) stay gaps.
	for sentence in t.split("."):
		var sg := RegEx.create_from_string("\\bthe next signet you (?:activate|use) recharges %str(\\d)%%+ faster").search(sentence)
		if sg:  # NX-2: Symbolic Posture
			out.next = {on = "signet", count = ["fixed", 1], who = "self", secs = 0, recharge = int(sg.get_string(1))}
			var sl := RegEx.create_from_string("^\\s*for %str(\\d)% second").search(t)
			out.next.secs = int(sl.get_string(1)) if sl else 0
			return
		var m := RegEx.create_from_string("\\bnext (?:(%str(\\d)%|\\d+) )?(attack skills?|attacks?|skills?)\\b").search(sentence)
		if m == null or "spell" in sentence or "signet" in sentence or RegEx.create_from_string("animal companion|\\bpet\\b").search(sentence):
			continue  # NX-1: a pet's next attack (Pounce) isn't yours: a gap
		var nx := {on = "attack_skill" if m.get_string(3).begins_with("attack skill") else ("attack" if m.get_string(3).begins_with("attack") else "skill")}
		nx.count = ["pair", int(m.get_string(2))] if m.get_string(2) != "" else ["fixed", int(m.get_string(1)) if m.get_string(1) != "" else 1]
		nx.who = "party" if RegEx.create_from_string("each (?:ally|party member) within earshot").search(sentence) else ("ally" if "target ally" in sentence else "self")
		var secs := RegEx.create_from_string("^\\s*for %str(\\d)% second").search(sentence)
		if secs == null:  # "for N seconds, target ally has a Splinter Weapon. Target ally's next ..."
			secs = RegEx.create_from_string("^\\s*for %str(\\d)% second").search(t)
		nx.secs = int(secs.get_string(1)) if secs else 0
		var dmg := RegEx.create_from_string("\\+%str(\\d)% damage").search(sentence)
		var splash := RegEx.create_from_string("deals?(?:\\[[^\\]]*\\])? %str(\\d)% damage to up to \\d+ adjacent foes").search(sentence)
		var cond := RegEx.create_from_string("caus(?:es|ing) (crippl|burn|bleed|blind|poison|disease|weak|daz)[a-z]* for %str(\\d)% second").search(sentence)
		if dmg:
			nx.damage = int(dmg.get_string(1))
			var pct := RegEx.create_from_string("more than (\\d+)%+ health").search(sentence)
			if pct:
				nx.gate = ["above_pct", int(pct.get_string(1))]
		elif splash:
			nx.splash = int(splash.get_string(1))
		elif cond:
			nx.condition = [{"crippl": "crippled", "burn": "burning", "bleed": "bleeding", "blind": "blind", "poison": "poisoned",
				"disease": "disease", "weak": "weakness", "daz": "dazed"}[cond.get_string(1)], int(cond.get_string(2))]
		elif RegEx.create_from_string("remove(?:s)? (?:one|1) condition").search(sentence):
			nx.cure = true
		elif "cannot be interrupted" in sentence:
			nx.steady = true  # NX-2: Song of Concentration
		else:
			continue  # another "next" effect: a gap
		out.next = nx
		for k in ["damage", "area_foes", "condition", "dtype"]:
			out.erase(k)  # the charge's amounts, not the cast's
		return


static func _em1d_odds(t: String, out: Dictionary) -> void:
	## EM-1d slice 3 (each skill's own text): Quick Shot "an arrow that moves twice as fast" (arrow_fast); Forked Arrow
	## "shoot two arrows ... if you are under the effects of an enchantment or hex, you shoot only one" (two_arrows);
	## Archer's Signet "conditions you apply while wielding a bow last N% longer" (cond_longer_bow: the pair); Run as One
	## "you and your pet run N% faster" (pet_run); Wail of Doom "all of target foe's attributes are set to 0"
	## (attrs_zero); Scourge Sacrifice "target foe and adjacent foes sacrifice twice the normal amount" (sacrifice_twice).
	if t.contains("shoot an arrow that moves twice as fast"):
		out.arrow_fast = true
	if t.contains("shoot two arrows simultaneously at target foe. if you are under the effects of an enchantment or hex, you shoot only one arrow"):
		out.two_arrows = true
	var cl := RegEx.create_from_string("conditions you apply while wielding a bow last %str(\\d)%%+ longer").search(t)
	if cl:
		out.cond_longer_bow = int(cl.get_string(1))
	var ro := RegEx.create_from_string("you and your pet run (\\d+)%+ faster").search(t)
	if ro:
		out.pet_run = int(ro.get_string(1))
	if t.contains("all of target foe's attributes are set to 0"):
		out.attrs_zero = true
	if t.contains("target foe and adjacent foes sacrifice life, they sacrifice twice the normal amount"):
		out.sacrifice_twice = true


static func _em1d_self(t: String, out: Dictionary) -> void:
	## EM-1d slice 2 (each skill's own text): Taste of Pain / "You Will Die!" "if target foe is below N% health, you gain
	## <pair> health / strike(s) of adrenaline" (self_gain_if); Steady Stance "the next time you would be knocked down,
	## you gain <pair> strike(s) of adrenaline and <pair> energy instead" (kd_gain). (Rage of the Ntouka: no text in
	## the user's files: GUESSES.)
	var sg := RegEx.create_from_string("^if target foe is below (\\d+)%+ health, you gain %str(\\d)% (health|strike)").search(t)
	if sg:
		out.self_gain_if = {what = "adrenaline" if sg.get_string(3) == "strike" else "health", pair = int(sg.get_string(2)), below = int(sg.get_string(1))}
		out.erase("no_hit")
	var kg := RegEx.create_from_string("the next time you would be knocked down, you gain %str(\\d)% strike[^ ]* of adrenaline and %str(\\d)% energy instead").search(t)
	if kg:
		out.kd_gain = {adr = int(kg.get_string(1)), energy = int(kg.get_string(2))}


static func _em1d_monk(t: String, out: Dictionary) -> void:
	## EM-1d slice 1 (each skill's own text; wiki notes): Protective Spirit "cannot lose more than 10% max health due to
	## damage from a single attack or spell" (hit_cap_pct); Reversal of Damage "the next time target ally would take
	## damage, the foe dealing the damage takes that damage instead (maximum N)" (reverse_next: the pair); Balthazar's
	## Pendulum "the next time target ally would be knocked down by a foe, that foe is knocked down instead"
	## (knock_back); Spell Breaker "cannot be the target of enemy spells" (spell_break); Blessed Aura "monk enchantments
	## you cast last N% longer" (ench_longer: the pair). (Holy Haste: its text isn't in the user's files: GUESSES.)
	var hc := RegEx.create_from_string("cannot lose more than (\\d+)%+ max health due to damage from a single attack or spell").search(t)
	if hc:
		out.hit_cap_pct = int(hc.get_string(1))
	var rv := RegEx.create_from_string("the next time target ally would take damage, the foe dealing the damage takes that damage instead \\(maximum %str(\\d)%\\)").search(t)
	if rv:
		out.reverse_next = int(rv.get_string(1))
	if t.contains("the next time target ally would be knocked down by a foe, that foe is knocked down instead"):
		out.knock_back = true
	if t.contains("cannot be the target of enemy spells"):
		out.spell_break = true
	var el := RegEx.create_from_string("monk enchantments you cast last %str(\\d)%%+ longer").search(t)
	if el:
		out.ench_longer = int(el.get_string(1))


static func _kd_subject(s: String) -> Array:
	## KD-6 (each skill's own text): a knockdown sentence whose condition is in its subject: "attacking foes struck by
	## Whirlwind are knocked down", "all nearby foes that are moving ...", "any crippled foes ...", "foes struck by Gust
	## while attacking or moving ...", "any foe using a skill when struck is knocked down". [] when it isn't one.
	if not s.contains("knocked down") or s.begins_with("if ") or s.contains(" if "):
		return []
	if s.contains("while attacking or moving"):
		return ["attacking_or_moving"]
	if s.contains("using a skill when struck"):
		return ["using_skill"]
	var m := RegEx.create_from_string("^(?:all |any )?(?:nearby |adjacent )?(attacking|moving|crippled) foes\\b|\\bfoes that are (moving|attacking)\\b").search(s)
	if m == null:
		return []
	var w := m.get_string(1) + m.get_string(2)
	return ["has", "crippled"] if w == "crippled" else [w]


static func state_gate(clause: String) -> Array:
	## GC-1/2/4, DM-1: a gate clause's test on the target's (or, "you are ...", the caster's) state, as the engine knows it;
	## [] when unknown.
	var below := RegEx.create_from_string("less than %str(\\d)%%+ health").search(clause)
	var pct := RegEx.create_from_string("(above|below|less than|more than) (\\d+)%+ health|health is (above|below) (\\d+)%+").search(clause)
	if RegEx.create_from_string("\\b(?:is|was) blocked\\b").search(clause):
		return ["blocked"]  # DM-2: "if this attack is blocked"
	if "enchantment" in clause and ("removed" in clause or "is lost" in clause):
		return ["not_removed"] if "not removed" in clause else ["removed"]  # DV-1: "if an enchantment was removed"
	if RegEx.create_from_string("\\byou are (?:not )?(?:enchanted|under the effects of an enchantment)").search(clause):
		return ["self_not_enchanted"] if "you are not" in clause else ["self_enchanted"]  # DM-1: the caster's
	if RegEx.create_from_string("\\b(?:target )?foe is using a skill").search(clause):
		return ["using_skill"]  # HX-2c Overload
	if RegEx.create_from_string("\\b(?:target )?foe is not under the effects? of an enchantment").search(clause):
		return ["not_enchanted"]  # HX-2c Enchanter's Conundrum
	if RegEx.create_from_string("\\b(?:target )?foe is under the effects? of a water magic hex").search(clause):
		return ["water_hex"]  # HX-2c Freezing Gust
	if "you are within earshot of a spirit or corpse" in clause:
		return ["self_spirit_or_corpse"]  # HX-2c Lamentation
	if RegEx.create_from_string("\\byou are (?:currently )?not in a stance").search(clause):
		return ["self_no_stance"]  # RT-1: Barbarous Slice
	if "you are in a stance" in clause:
		return ["self_stance"]  # DM-1
	if RegEx.create_from_string("\\bhas two or more conditions\\b").search(clause):
		return ["two_conditions"]  # TG-6: Fevered Dreams
	if "you are under the effects of a weapon spell" in clause:
		return ["self_weapon_spell"]  # DM-1
	if "you are overcast" in clause:
		return ["self_overcast"]  # DM-1
	if "critical hit" in clause:
		return ["crit"]  # GC-4: "if you land a critical hit with this attack"
	if "more energy than" in clause:
		return ["more_energy"]  # GC-4: "if you have more energy than target foe"
	if "not adjacent to any allies" in clause:
		return ["isolated"]  # DR-8: Horns of the Ox
	if "not using a skill" in clause:
		return ["not_casting"]  # DR-7: Wastrel's Collapse
	if "casting a spell" in clause:
		return ["casting"]  # "if that foe was casting a spell"
	if "attacking" in clause:
		return ["attacking"]  # "if this attack hits an attacking foe", DM-1 "if attacking"
	if "moving or knocked down" in clause or "moving or knocked-down" in clause:
		return ["moving_or_knocked_down"]  # DR-4 (QA): Melandru's Shot
	if "non-moving" in clause:
		return ["not_moving"]  # GC-2: "if it hits a non-moving target"
	if "moving" in clause:
		return ["moving"]  # "if target foe is moving", GC-2: "a moving foe"
	if "a hex or condition" in clause or "a hex or a condition" in clause:
		return ["hexed_or_condition"]  # DR-4 (QA on DR-3): Iron Palm
	if "suffering from a hex" in clause or "is hexed" in clause:
		return ["hexed"]  # GC-2
	if "a condition" in clause:
		return ["condition"]  # GC-2: "already suffering from a condition"
	if "not enchanted" in clause:
		return ["not_enchanted"]  # GC-2
	if "knocked-down" in clause or "knocked down" in clause:
		return ["knocked_down"]  # GC-2: "hits a knocked-down foe"
	if "on fire" in clause or "burning" in clause:
		return ["has", "burning"]  # DM-1: "if target foe is on fire"
	if below:
		return ["below", int(below.get_string(1))]  # GC-2: "a foe with less than %strN%% health" (the pair)
	if pct:  # DM-1: a fixed "above / below N% health"
		var dir := pct.get_string(1) if pct.get_string(1) else pct.get_string(3)
		var n := int(pct.get_string(2) if pct.get_string(2) else pct.get_string(4))
		return ["above_pct", n] if dir in ["above", "more than"] else ["below_pct", n]
	return []


static func _damage(t: String, out: Dictionary) -> bool:
	## DM-1: per sentence, a damage pair with no gate is the base (out.damage); one behind a gate the engine knows is a
	## bonus (out.damage_bonus = [pair, gate]); "for each / per" scaling is left alone (SC-1 #3). True when it read any.
	var trigger := RegEx.create_from_string("^(if|when) [^,]*\\b(hits?|strikes?|triggered)\\s*$")
	var gate := RegEx.create_from_string("\\b(if|when|whenever|while|unless)\\b")
	var dmg := RegEx.create_from_string("%str(\\d)% (?:(?!less )[a-z]+ )?damage(?! reduction)")  # RED-4: "N less damage" is a reduction (RED-1..3), not a hit; "N more damage" stays (attack bonuses)  # TX-1: "N base damage reduction" (pet calls) isn't damage
	var base := {}
	var bonus := []
	var all := {}  # every damage pair named anywhere
	var any := false
	for sentence in t.split("."):
		var s := sentence.strip_edges()
		var found := dmg.search_all(s)
		if found.is_empty():
			continue
		any = true
		for m in found:
			all[int(m.get_string(1))] = true
		if RegEx.create_from_string("\\b(for each|per)\\b").search(s):
			continue
		var lead := RegEx.create_from_string("^(?:if|when) (?:this attack|it|[a-z' ]{2,30}?) (?:hits|strikes),? (?=you\\b)").search(s)
		if lead:  # DM-2: "if this attack hits you strike for ..." (no comma): the landing, not a gate
			s = s.substr(lead.get_end())
		var clause := ""
		var g := gate.search(s)
		while g:
			var end := s.find(",", g.get_start())
			clause = s.substr(g.get_start(), (end if end >= 0 else s.length()) - g.get_start()).strip_edges()
			if not trigger.search(clause):
				break
			s = s.substr(0, g.get_start()) + (s.substr(end + 1) if end >= 0 else "")
			clause = ""
			g = gate.search(s)
		for m in dmg.search_all(s):
			var pair := int(m.get_string(1))
			if clause == "" or m.get_start() < s.find(clause):
				base[pair] = true
			else:
				var sg := state_gate(clause)
				for word in CONDITIONS:
					if sg.is_empty() and word in clause:
						sg = ["has", CONDITIONS[word]]
				if sg == ["blocked"]:  # DM-2: damage that lands when the attack is blocked (no hit)
					out.block_damage = pair
					if "in the area" in s:
						out.block_area = "in_the_area"
					continue
				bonus.append([pair, sg])
	if base.size() == 1:
		out.damage = int(base.keys()[0])
	elif base.size() > 1:
		out.conflict = true
	elif all.size() == 1:  # one pair, but in a gated or "for each" sentence: that pair is the damage (as before DM-1)
		out.damage = int(all.keys()[0])
	elif all.size() > 1:
		out.conflict = true  # as before: several pairs, none unconditional
	# DM-1: gates the damage step can judge ("an enchantment was removed" is decided later, in the conditions step: a gap)
	var known := bonus.filter(func(b): return not b[1].is_empty() and not b[1][0] in ["removed", "not_removed"])
	if base.is_empty() and out.has("damage"):  # its only damage is conditional: none unless the gate holds
		var mine := known.filter(func(b): return b[0] == out.damage)
		if mine.size() == 1 and bonus.size() == 1:
			out.damage_gate = mine[0][1]
	elif known.size() == 1 and out.has("damage"):  # a bonus may repeat the base pair ("suffers %str1% more damage")
		out.damage_bonus = known[0]
	return any


const ELEMENTAL := ["fire", "cold", "lightning", "earth"]  # TG-2: "elemental damage" (wiki "Elemental damage")


const PHYSICAL := ["slashing", "piercing", "blunt"]  # TG-4: "physical damage" (wiki "Physical damage")


static func _spirit_rules(t: String, out: Dictionary) -> void:
	## RT-2 (each Ritualist skill's own text): spirit_transfer {pair: health the nearest spirit loses, per: pair healed on
	## the ally for each point}; feast {pair: party heal per allied spirit destroyed nearby}; reclaim {pair: energy if any
	## of your spirits died}; spirit_ward {pair: % less damage your spirits within earshot take; crit immune};
	## near_spirit_recharge {pair: % faster recharge for spells cast within earshot of a spirit}.
	var st := RegEx.create_from_string("the spirit nearest you loses %str(\\d)% health\\. target ally is healed for %str(\\d)% for each point of health lost").search(t)
	if st:
		out.spirit_transfer = {pair = int(st.get_string(1)), per = int(st.get_string(2))}
		out.erase("heal")
	var fs := RegEx.create_from_string("destroy all nearby allies' spirits\\. for each spirit destroyed in this way, all party members are healed for %str(\\d)% health").search(t)
	if fs:
		out.feast = {pair = int(fs.get_string(1))}
		out.erase("heal")
		out.erase("area_party")
	var rc := RegEx.create_from_string("all of your spirits die\\. you gain %str(\\d)% energy and all of your binding rituals are recharged if a spirit died").search(t)
	if rc:
		out.reclaim = {pair = int(rc.get_string(1))}
		out.erase("energy")
	var sw := RegEx.create_from_string("your spirits within earshot take %str(\\d)%%+ less damage( and are immune to critical hits)?").search(t)
	if sw:
		out.spirit_ward = {pair = int(sw.get_string(1)), no_crit = sw.get_string(2) != ""}
	var gh := RegEx.create_from_string("spells you cast while within earshot of a spirit recharge %str(\\d)%%+ faster").search(t)
	if gh:
		out.near_spirit_recharge = {pair = int(gh.get_string(1))}


static func _own_mods(t: String, out: Dictionary) -> void:
	## TG-4d (each skill's own text): "you gain +N <attribute> and +M <attribute>" (attr_plus {name: N}), "your <attribute>
	## attribute increases by N%" (attr_pct {name: N}), "whenever you sacrifice health, you sacrifice N% more" (sacrifice_more),
	## "whenever you receive damage, your closest minion suffers N% of that damage for you" (minion_share), "whenever you
	## receive a condition, that condition is transferred to your closest minion instead" (minion_conditions).
	var plus := {}
	for m in RegEx.create_from_string("\\+(\\d+) ((?:blood magic|curses|death magic|soul reaping|fast casting|domination magic|illusion magic|inspiration magic|air magic|earth magic|fire magic|water magic|energy storage|healing prayers|protection prayers|smiting prayers|divine favor|strength|axe mastery|hammer mastery|swordsmanship|tactics|marksmanship|beast mastery|expertise|wilderness survival))\\b").search_all(t):
		plus[m.get_string(2)] = int(m.get_string(1))
	if plus and RegEx.create_from_string("\\byou gain \\+\\d+ ").search(t):
		out.attr_plus = plus
	var pct := RegEx.create_from_string("your ([a-z ]+?) attribute increases by (\\d+)%").search(t)
	if pct:
		out.attr_pct = {pct.get_string(1): int(pct.get_string(2))}
	var sac := RegEx.create_from_string("whenever you sacrifice health, you sacrifice (\\d+)%+ more").search(t)
	if sac:
		out.sacrifice_more = int(sac.get_string(1))
	var share := RegEx.create_from_string("whenever you receive damage, your closest minion suffers (\\d+)%+ of that damage").search(t)
	if share:
		out.minion_share = int(share.get_string(1))
	if t.contains("whenever you receive a condition, that condition is transferred to your closest minion"):
		out.minion_conditions = true


static func _ench_trigger(t: String, out: Dictionary) -> bool:
	## TG-4b (each skill's own text): on you, "whenever you lose a dervish enchantment" / "each time a dervish
	## enchantment is removed from you" (on lost_dervish_ench) -> all allies in earshot are healed for N (allies_heal),
	## steal N energy from all nearby foes (area_energy_steal), all nearby foes are struck for N damage (area_damage,
	## reach nearby); conditions it names need the table's causes (DR-2: none listed for these, GAPs). Renews: "<it> is
	## renewed for N seconds" whenever you cast a spell, "<it> renews whenever an enchantment on you ends" (effect renew).
	for sentence in t.split("."):
		var s := sentence.strip_edges()
		var tr := {}
		if s.contains("whenever you lose a dervish enchantment") or s.contains("each time a dervish enchantment is removed from you"):
			tr.on = ["lost_dervish_ench"]
			var heal := RegEx.create_from_string("all allies in earshot are healed for %str(\\d)% health").search(s)
			var steal := RegEx.create_from_string("steal %str(\\d)% energy from all nearby foes").search(s)
			var hit := RegEx.create_from_string("all nearby foes are struck for %str(\\d)% (?:\\w+ )?damage").search(s)
			var dis := RegEx.create_from_string("inflict disease on all adjacent foes for %str(\\d)% second").search(s)
			if dis:  # DE-3: Avatar of Grenth (its own text names Disease and its pair; DR-4)
				tr.effect = "area_condition"
				tr.condition = "disease"
				tr.pair = int(dis.get_string(1))
				tr.reach = "adjacent"
			elif s.contains("all party members in earshot lose 1 condition"):
				tr.effect = "party_cure"  # TG-5 F: Avatar of Melandru (was TG-5 E's DV-1 hook)
				tr.amount = 1
			elif heal:
				tr.effect = "allies_heal"
				tr.pair = int(heal.get_string(1))
			elif steal:
				tr.effect = "area_energy_steal"
				tr.pair = int(steal.get_string(1))
			elif hit:
				tr.effect = "area_damage"
				tr.pair = int(hit.get_string(1))
				tr.center = "self"
				tr.reach = "nearby"
			else:
				var cd := {}
				_conditions_text(s, [], cd)  # TG-4c: DR-4's strict parse ("nearby foes are set on fire for N seconds")
				if cd.get("cond_text", []).is_empty():
					continue  # another effect, or a condition DR-4 doesn't read (Avatar of Grenth's "inflict disease"): a GAP
				var c: Array = cd.cond_text[0]
				tr.effect = "area_condition"
				tr.condition = String(c[0])
				if int(c[2]):
					tr.pair = int(c[2])
				else:
					tr.amount = int(c[3])
				tr.reach = "nearby" if s.contains("nearby foes") else "adjacent"
		elif RegEx.create_from_string("whenever you cast a spell, you lose (\\d+) energy or [\\w' ]+ ends").search(s):
			tr.on = ["spell"]  # TG-4d: Mantra of Celerity
			tr.effect = "energy_or_end"
			tr.amount = int(RegEx.create_from_string("you lose (\\d+) energy").search(s).get_string(1))
		elif RegEx.create_from_string("whenever your arrows hit, they cause (\\w+) for %str(\\d)%").search(s):
			var mm := RegEx.create_from_string("whenever your arrows hit, they cause (\\w+) for %str(\\d)%").search(s)
			tr.on = ["bow"]  # TG-4d: Melandru's Arrows (the condition the table lists, DR-2)
			tr.effect = "hit_condition"
			tr.condition = mm.get_string(1)
			tr.pair = int(mm.get_string(2))
			var bonus := RegEx.create_from_string("under an enchantment, they do \\+%str(\\d)% damage").search(s)
			if bonus:
				tr.bonus_enchanted = int(bonus.get_string(1))
			out.erase("damage")
			out.erase("condition")
		elif RegEx.create_from_string("whenever you cast a spell, [\\w' ]+ is renewed").search(s):
			tr.on = ["spell"]
			tr.effect = "renew"
		elif RegEx.create_from_string("renews whenever an enchantment on you ends").search(s):
			tr.on = ["ench_ended"]
			tr.effect = "renew"
		else:
			continue
		tr["self"] = true
		out.trigger = tr
		if tr.effect == "area_damage":
			out.erase("damage")
			out.erase("area_foes")
		return true
	return false


static func _took_trigger(t: String, out: Dictionary) -> bool:
	## TG-4 (each skill's own text): a hex whose foe "takes N more damage when hit by <type> damage" (Barbs: N to the
	## bearer), "whenever target foe takes <type> damage, <skill> deals N <type> damage to adjacent foes" (Mark of Pain:
	## the bearer's adjacent allies, not the bearer), or an enchantment "whenever target ally sacrifices health, ... deals
	## N damage to adjacent foes, and you lose M health" (Dark Aura).
	for sentence in t.split("."):
		var s := sentence.strip_edges()
		var sc := RegEx.create_from_string("every time target foe is healed, the healer takes %str(\\d)% (?:\\w+ )?damage").search(s)
		if sc:  # MK-1 Scourge Healing: on its foe, when anyone heals it (target = the healer)
			out.trigger = {on = ["healed"], effect = "strike_back", pair = int(sc.get_string(1))}
			out.erase("damage")
			return true
		var barbs := RegEx.create_from_string("takes %str(\\d)% more damage when hit by (\\w+) damage").search(s)
		var mark := RegEx.create_from_string("whenever target foe takes (\\w+) damage, .*deals %str(\\d)% \\w* ?damage to adjacent foes").search(s)
		var aura := RegEx.create_from_string("whenever target ally sacrifices health, .*deals %str(\\d)% \\w* ?damage to adjacent foes(?:, and you lose %str(\\d)% health)?").search(s)
		var types := func(w: String) -> Array: return (PHYSICAL if w == "physical" else (ELEMENTAL if w == "elemental" else [w])).map(func(x): return "took:" + x)
		if barbs:
			out.trigger = {on = types.call(barbs.get_string(2)), effect = "damage", pair = int(barbs.get_string(1))}
		elif mark:
			out.trigger = {on = types.call(mark.get_string(1)), effect = "damage", pair = int(mark.get_string(2)), adjacent = true, others_only = true}
		elif aura:
			out.trigger = {on = ["sacrifice"], effect = "area_damage", pair = int(aura.get_string(1)), center = "self"}
			if aura.get_string(2) != "":
				out.trigger.caster_loss = int(aura.get_string(2))
		else:
			continue
		out.erase("damage")
		out.erase("area_foes")  # the trigger's amount, not the cast's
		return true
	return false


static func _phase_h(t: String, out: Dictionary) -> void:
	## TG-5 H (each skill's own text; DR-3: the text's own interrupts, which its reader leaves to triggers):
	## "whenever the <weapon> strikes an attacking foe, that foe is interrupted" (on the ally: hit -> interrupt_target,
	## gate attacking); "if you are wielding a hammer, ... your attack skills interrupt foes when they hit" (on you:
	## skill_hit -> interrupt_target, weapon hammer); the pet Calls ("your animal companions have a %strN% base damage
	## reduction, and gain %strN% Health when their attacks hit" / "attacks by your animal companions have a %strN%%% base
	## armor penetration and have a %strN%%% chance of interrupting spells when their attacks hit": pet_call); Mist Form
	## ("whenever you cast an elemental spell, all non-spirit allies in earshot are healed for %strN%%% of the Energy cost
	## of the spell": on elemental_spell -> party_heal_cost); Mind Wrack ("whenever this foe is the target of any of your
	## non-hex Mesmer skills, that foe loses 1 Energy and takes %strN% damage per point of Energy lost. If the target
	## foe's Energy drops to 0, Mind Wrack ends and that foe takes %strN% damage": on mesmer_target -> mind_wrack);
	## "if you are holding an item, you gain N energy" (energy_gate holding).
	if RegEx.create_from_string("whenever the [a-z ]+ strikes an attacking foe, that foe is interrupted").search(t):
		out.trigger = {on = ["hit"], effect = "interrupt_target", gate = "attacking", amount = 0}
	if t.contains("if you are wielding a hammer") and t.contains("your attack skills interrupt foes when they hit"):
		out.trigger = {on = ["skill_hit"], effect = "interrupt_target", weapon = "hammer", amount = 0}
		out.trigger["self"] = true
	var fd := RegEx.create_from_string("your animal companions have a %str(\\d)% base damage reduction, and gain %str(\\d)% health when their attacks hit").search(t)
	if fd:
		out.pet_call = {reduce_flat = int(fd.get_string(1)), heal_on_hit = int(fd.get_string(2))}
	var pc := RegEx.create_from_string("your animal companions have a %str(\\d)% base damage reduction and (?:gain %str(\\d)% armor against all elemental damage|\\+%str(\\d)% health|regenerate %str(\\d)% health each second)").search(t)
	if pc:  # PC-1: Call of Elemental Protection / Vitality / Healing
		out.pet_call = {reduce_flat = int(pc.get_string(1))}
		if pc.get_string(2) != "":
			out.pet_call.armor_elemental = int(pc.get_string(2))
		elif pc.get_string(3) != "":
			out.pet_call.max_health = int(pc.get_string(3))
		else:
			out.pet_call.regen_hp = int(pc.get_string(4))
	var su := RegEx.create_from_string("you and all party members within earshot gain \\+%str(\\d)% armor against incoming projectile attacks").search(t)
	if su:  # PC-1 "Shields Up!"
		out.party_armor_projectile = int(su.get_string(1))
	var dr := RegEx.create_from_string("attacks by your animal companions have a %str(\\d)%%+ base armor penetration and have a %str(\\d)%%+ chance of interrupting spells when their attacks hit").search(t)
	if dr:
		out.pet_call = {pen = int(dr.get_string(1)), interrupt_chance = int(dr.get_string(2))}
	var mf := RegEx.create_from_string("whenever you cast an elemental spell, all non-spirit allies in earshot are healed for %str(\\d)%%+ of the energy cost of the spell").search(t)
	if mf:
		out.trigger = {on = ["elemental_spell"], effect = "party_heal_cost", pair = int(mf.get_string(1))}
		out.trigger["self"] = true
	var mw := RegEx.create_from_string("whenever this foe is the target of any of your non-hex mesmer skills, that foe loses 1 energy and takes %str(\\d)% damage per point of energy lost\\. if the target foe's energy drops to 0, [^.]* ends and that foe takes %str(\\d)% damage").search(t)
	if mw:
		out.trigger = {on = ["mesmer_target"], effect = "mind_wrack", pair = int(mw.get_string(1)), pair2 = int(mw.get_string(2))}
		out.erase("damage")
	var sc := RegEx.create_from_string("you lose (\\d+) energy each time that ally casts a spell").search(t)
	if sc:  # TG-5 I: Succor: on the ally, its spells cost its caster N energy
		out.trigger = {on = ["spell"], effect = "caster_energy_loss", amount = int(sc.get_string(1))}
	var wr := RegEx.create_from_string("the next time target ally takes damage or life steal from a foe, that ally steals up to %str(\\d)% health from that foe and loses (\\d+) conditions").search(t)
	if wr:  # RT-1: Weapon of Remedy: once, on the ally, against the foe that hurt it
		out.erase("steal")
		out.on_damaged = {steal = int(wr.get_string(1)), cure = int(wr.get_string(2)), once = true}
	var wf := RegEx.create_from_string("target ally gains %str(\\d)%%+ more adrenaline and (\\d+) energy whenever that ally successfully hits with an attack").search(t)
	if wf:  # RT-1: Weapon of Fury: on the ally: more adrenaline (TG-5 G's boost) and N energy per hit
		out.ally_adrenaline_more = int(wf.get_string(1))
		out.trigger = {on = ["hit"], effect = "self_energy", amount = int(wf.get_string(2))}
	var am := RegEx.create_from_string("(?:^|[.,] )for %str\\d% seconds?, you gain %str(\\d)%%+ more adrenaline( while not under the effects of an enchantment)?").search(t)
	if am:  # EM-1 (each skill's own text): Focused Anger; Natural Temper (only while you aren't enchanted)
		out.self_adrenaline_more = {pair = int(am.get_string(1)), unenchanted = am.get_string(2) != ""}
	var ons := RegEx.create_from_string("you attack, move, and gain adrenaline %str(\\d)%%+ faster").search(t)
	if ons:  # EM-1: Onslaught
		out.onslaught = int(ons.get_string(1))
	if RegEx.create_from_string("for %str\\d% seconds?, you cannot be blinded").search(t):
		out.self_immune = "blind"  # EM-1: Sight Beyond Sight (TF-1's immune boost)
	var agg := RegEx.create_from_string("if you are under the effects of a shout or chant, you gain %str(\\d)% strikes? of adrenaline").search(t)
	if agg:  # EM-1: Signet of Aggression
		out.adrenaline_if_shout = int(agg.get_string(1))
	var xe := RegEx.create_from_string("for %str\\d% seconds?, your next dervish enchantment lasts %str(\\d)%%+ longer").search(t)
	if xe:  # EM-1: Extend Enchantments (once, generic_skill apply)
		out.ench_next_longer = int(xe.get_string(1))
	var eh := RegEx.create_from_string("for %str\\d% seconds?, chants and shouts last %str(\\d)%%+ longer on target non-spirit ally").search(t)
	if eh:  # EM-1: Enduring Harmony (on the ally: effects.shout_secs)
		out.shout_longer = int(eh.get_string(1))
	var vs := RegEx.create_from_string("for %str\\d% seconds?, all shouts and chants you use last %str(\\d)%%+ longer").search(t)
	if vs:  # EM-1: Vocal Was Sogolon (yours: generic_skill apply)
		out.shout_use_longer = int(vs.get_string(1))
	var ag := RegEx.create_from_string("for %str\\d% seconds?, your spells that target corpses and summoned creatures cast %str(\\d)%%+ faster").search(t)
	if ag:  # EM-1: Accelerated Growth (skills.gd target_cast_mult)
		out.summon_cast = int(ag.get_string(1))
	var hp := RegEx.create_from_string("for %str\\d% seconds?, other allies' spells targeting that ally cast %str(\\d)%%+ faster").search(t)
	if hp:  # EM-1: "Help!" (on the ally)
		out.helped_cast = int(hp.get_string(1))
		var hg := RegEx.create_from_string("target non-spirit ally gains %str(\\d)% health").search(t)
		if hg:
			out.ally_gains_health = int(hg.get_string(1))
	var dm := RegEx.create_from_string("strike target foe for %str(\\d)% lightning \\(maximum %str(\\d)%\\) damage for every recharging binding ritual you have").search(t)
	if dm:  # EM-1: Doom (its own damage step only: no_hit)
		out.doom = {per = int(dm.get_string(1)), max = int(dm.get_string(2))}
		out.no_hit = true
	if t.contains("if target ally attacks a foe who is not attacking, that foe is interrupted"):
		out.trigger = {on = ["hit"], effect = "interrupt_target", gate = "not_attacking", amount = 0}  # RT-1: Warmonger's Weapon (DR-3: the text's own)
	if t.contains("your attacks use channeling magic instead of your normal weapon attribute"):
		out.attack_attribute = true  # RT-1: Weapon of Mastery: this skill's own attribute
	var sb2 := RegEx.create_from_string("you lose %str(\\d)% health and take control of target enemy-controlled spirit").search(t)
	if sb2:  # RT-1: Signet of Binding
		out.bind_spirit = int(sb2.get_string(1))
	var wsb := RegEx.create_from_string("whenever that ally is struck by an attack, that ally's attacker becomes blinded for %str(\\d)% second").search(t)
	if wsb:  # RT-1: Weapon of Shadow (DR-4: the text's own condition, read strictly); its "next N hits" part is NX-1's
		out.struck_blind = int(wsb.get_string(1))
	if t.contains("this action is easily interrupted"):
		out.easily_interrupted = true  # RA-3: an attack skill's own "easily interrupted": any attack that hits you while you use it (TR-4's rule)
	if RegEx.create_from_string("if you are holding an item, you gain (?:\\d+|%str\\d%) energy").search(t):
		out.energy_gate = "holding"


static func _phase_g(t: String, out: Dictionary) -> void:
	## TG-5 G (each skill's own text): adrenaline_more ("whenever you gain adrenaline, you gain %strN%%% more"); a trigger
	## "take %strN% damage whenever hit by a spirit's attack" on every foe it hexes (each; on hit_by_spirit); a trigger
	## "whenever target foe enters a stance, you enter the same stance" (on stance: mirror_stance).
	var am := RegEx.create_from_string("whenever you gain adrenaline, you gain %str(\\d)%%+ more").search(t)
	if am:
		out.adrenaline_more = int(am.get_string(1))
	var pb := RegEx.create_from_string("take %str(\\d)% damage whenever hit by a spirit's attack").search(t)
	if pb:
		out.trigger = {on = ["hit_by_spirit"], effect = "damage", pair = int(pb.get_string(1)), each = true}
		out.erase("damage")
	if t.contains("whenever target foe enters a stance, you enter the same stance"):
		out.trigger = {on = ["stance"], effect = "mirror_stance", amount = 0}


static func _phase_e1(t: String, out: Dictionary) -> void:
	## TG-5 E (each skill's own text): steady_cost ("you cannot be interrupted, but each time you would have been
	## interrupted, you lose %strN% Energy / 1 Dervish enchantment or <it> ends"); cond_damage ("take %strN% damage each
	## time they suffer or recover from a new condition": the hexed foe and its adjacent allies); cond_spread ("whenever
	## target foe suffers from a new condition, all foes in the area suffer from that condition as well"); a trigger
	## "whenever each foe is struck for fire damage, that foe is set on fire for %strN% second" on every foe it hexes
	## (each). (Avatar of Melandru's "whenever you lose a Dervish enchantment" is TG-4b's trigger, party_cure.)
	var sc := RegEx.create_from_string("you cannot be interrupted, but each time you would have been interrupted, you lose (?:%str(\\d)% energy|1 dervish enchantment) or [^.]* ends").search(t)
	if sc:
		out.steady_cost = {pair = int(sc.get_string(1))} if sc.get_string(1) != "" else {dervish = true}
	var cd := RegEx.create_from_string("take %str(\\d)% damage each time they suffer or recover from a new condition").search(t)
	if cd:
		out.cond_damage = int(cd.get_string(1))
		out.erase("damage")
	if t.contains("whenever target foe suffers from a new condition, all foes in the area suffer from that condition as well"):
		out.cond_spread = true
	var fb := RegEx.create_from_string("whenever each foe is struck for fire damage, that foe is set on fire for %str(\\d)% second").search(t)
	if fb:
		out.trigger = {on = ["took:fire"], effect = "burn_self", pair = int(fb.get_string(1)), each = true}
		out.erase("condition")  # the burning is the trigger's, not the cast's


static func _ally_damage(t: String, out: Dictionary) -> void:
	## TG-5 D (each skill's own text): an enchantment on an ally that acts when that ally takes damage. out.on_damaged:
	## heal (pair; adjacent: its adjacent allies too), caster_energy (a number; types: only those damage types),
	## end_below (pair: ends when your Health % is below it), blind_attacker (pair seconds; an attack only). out.guard
	## (before the damage): heal_instead (max: pair), cap_pct (a single hit: at most N% of max Health; energy: pair you
	## lose each time, or it ends).
	var od := {}
	var h := RegEx.create_from_string("whenever target (?:other )?ally takes damage, that ally (and all adjacent allies )?(?:is healed for|gain) %str(\\d)% health").search(t)
	if h:
		od.heal = int(h.get_string(2))
		od.adjacent = h.get_string(1) != ""
	var bs := RegEx.create_from_string("target ally gains adrenaline and (?:(\\d+) )?energy after taking damage").search(t)
	if bs:  # MK-1 Balthazar's Spirit: its energy; the client text gives no number, wiki "Balthazar's Spirit" says 1 Energy (the adrenaline amount isn't stated: GAP)
		od.bearer_energy = int(bs.get_string(1)) if bs.get_string(1) != "" else 1
		od.bearer_adrenaline = 2  # BS-1: the amount "increases depending on your rank": the table's bonus pair (2..5), as adrenaline units (GUESSES)
	var e := RegEx.create_from_string("whenever target ally takes (physical or elemental |physical |elemental )?damage, you gain (\\d+) energy").search(t)
	if e:
		od.caster_energy = int(e.get_string(2))
		var w := e.get_string(1).strip_edges()
		if w != "":
			od.types = (PHYSICAL + ELEMENTAL) if w == "physical or elemental" else (PHYSICAL if w == "physical" else ELEMENTAL)
	var lb := RegEx.create_from_string("if your health is below %str(\\d)%%+ when that ally takes damage, [^.]* ends").search(t)
	if lb:
		od.end_below = int(lb.get_string(1))
	var bl := RegEx.create_from_string("whenever that ally is struck by an attack, that ally's attacker becomes blinded for %str(\\d)% second").search(t)
	if bl:
		od.blind_attacker = int(bl.get_string(1))
	if od:
		out.on_damaged = od
	var g := {}
	var mp := RegEx.create_from_string("whenever target ally would take damage, that ally is healed for that amount instead, maximum %str(\\d)%").search(t)
	if mp:
		g.heal_instead = int(mp.get_string(1))
	var pb := RegEx.create_from_string("cannot lose more than (\\d+)%+ max health due to damage from a single attack or spell[^.]*\\. when [^.]* prevents damage, you lose %str(\\d)% energy").search(t)
	if pb:
		g.cap_pct = int(pb.get_string(1))
		g.energy = int(pb.get_string(2))
	if g:
		out.guard = g


static func _shout_end_trigger(t: String, out: Dictionary) -> bool:
	## TG-5 F (each skill's own text), on the ally it lands on: "whenever a chant or shout ends on target non-spirit ally,
	## that ally is healed for N / all foes adjacent to that ally are set on fire for N second", "target non-spirit ally
	## loses 1 condition whenever a chant or shout ends on that ally" (on shout_ended: effects.gd raises it when a shout
	## or chant, table types 15 / 27, ends on the bearer); "<it> ends on an ally affected by this shout when that ally
	## successfully hits with an attack" (on hit: end_self).
	var tr := {}
	var heal := RegEx.create_from_string("whenever a chant or shout ends on target non-spirit ally, that ally is healed for %str(\\d)% health").search(t)
	var fire := RegEx.create_from_string("whenever a chant or shout ends on target non-spirit ally, all foes adjacent to that ally are set on fire for %str(\\d)% second").search(t)
	if heal:
		tr = {on = ["shout_ended"], effect = "heal", pair = int(heal.get_string(1)), non_spirit = true}
	elif fire:
		tr = {on = ["shout_ended"], effect = "area_condition", condition = "burning", pair = int(fire.get_string(1)), reach = "adjacent", non_spirit = true}
	elif RegEx.create_from_string("whenever a (?:shout or chant|chant or shout) ends on target non-spirit ally, that ally gains %str(\\d)% energy").search(t):
		tr = {on = ["shout_ended"], effect = "energy", pair = int(RegEx.create_from_string("gains %str(\\d)% energy").search(t).get_string(1)), non_spirit = true}  # PR-2: Energizing Finale
	elif t.contains("target non-spirit ally loses 1 condition whenever a chant or shout ends on that ally"):
		tr = {on = ["shout_ended"], effect = "self_cure", amount = 1, non_spirit = true}
	elif t.contains("ends on an ally affected by this shout when that ally successfully hits with an attack"):
		tr = {on = ["hit"], effect = "end_self", amount = 0}
	else:
		return false
	out.trigger = tr
	for k in ["heal", "condition", "cure"]:
		out.erase(k)  # the trigger's, not the cast's
	return true


static func _party_trigger(t: String, out: Dictionary) -> bool:
	## TG-5 C (each skill's own text): "whenever a / any party member [who is not under the effects of another Necromancer
	## enchantment] hits [a foe] with physical damage / with an attack, that party member does +N damage / gains one hit
	## of adrenaline / steals up to N Health": out.trigger {on [hit], party, physical, not_other_necro, effect
	## party_damage / party_adrenaline / party_steal, pair}. It sits on the caster; effects.gd fires it for whichever
	## party member of that side hits.
	var rx := RegEx.create_from_string("whenever (?:a|any) party member (who is not under the effects of another necromancer enchantment )?hits (?:a foe )?(with physical damage|with an attack), that party member ([^.]*)")
	var m := rx.search(t)
	if m == null:
		return false
	var what := m.get_string(3)
	var tr := {on = ["hit"], party = true, physical = m.get_string(2) == "with physical damage",
		not_other_necro = m.get_string(1) != ""}
	tr["self"] = true  # on its caster (generic_skill.gd desc_trigger)
	var pair := RegEx.create_from_string("%str(\\d)%").search(what)
	if what.contains("one hit of adrenaline"):
		tr.effect = "party_adrenaline"
		tr.amount = 1
	elif pair and what.contains("steals"):
		tr.effect = "party_steal"
		tr.pair = int(pair.get_string(1))
	elif pair and what.contains("damage"):
		tr.effect = "party_damage"
		tr.pair = int(pair.get_string(1))
	else:
		return false
	out.trigger = tr
	for k in ["damage", "steal"]:
		out.erase(k)  # the trigger's amount, not the cast's
	return true


static func _self_trigger(t: String, out: Dictionary) -> bool:
	## TG-2 (each skill's own text): an effect on you with "whenever you take <type> damage / attack with a <weapon> /
	## score a critical hit / use a skill that targets a foe (an ally)": out.trigger as TG-1's, with on = took:<type>,
	## attack, crit, skill_foe, skill_ally; weapon (attack with a sword); effect caster_energy (you gain N energy) or
	## area_damage (N to the foes adjacent to you, or to that ally target: center), self_loss (you lose M energy).
	# SC-1 #3 (from build-impl3): "whenever you cast a spell, you gain N energy for each <thing>" (Channeling, Arcane Zeal)
	var zl := RegEx.create_from_string("whenever you cast a spell, you gain (%str(\\d)%|\\d+) energy for each (foe in the area|enchantment on you)(?: \\(maximum %str(\\d)% energy\\))?").search(t)
	if zl:
		var trz := {"on": ["spell"], "effect": "caster_energy", "self": true,
			"per_count": "foes_area" if zl.get_string(3) == "foe in the area" else "ench_self"}
		if zl.get_string(2) != "":
			trz.pair = int(zl.get_string(2))
		else:
			trz.amount = int(zl.get_string(1))
		if zl.get_string(4) != "":
			trz.per_max = int(zl.get_string(4))
		out.trigger = trz
		out.erase("energy")
		return true
	var mv := RegEx.create_from_string("every time you successfully hit with an attack, you gain %str(\\d)% health for each enchantment on you \\(maximum %str(\\d)% health\\)").search(t)
	if mv:  # GP-3 Mystic Vigor
		out.trigger = {"on": ["hit"], "effect": "caster_heal", "self": true, "per_count": "ench_self", "pair": int(mv.get_string(1)), "per_max": int(mv.get_string(2))}
		out.erase("heal")
		return true
	var lead := RegEx.create_from_string("(?:whenever|each time) you (take (\\w+) damage|attack with an? (\\w+)|attack a foe with your (\\w+)|score a critical hit|successfully land a critical hit|use a skill that targets (?:a foe|an ally)|use a signet|hit with a melee attack|hit a foe|cast a weapon spell on an ally|create a creature)")  # arrows hitting: MS-1 arrow_wager; TG-5 B: signet, melee hit, hit, weapon spell on an ally, creature, "attack a foe with your <weapon>"
	for sentence in t.split("."):
		var m := lead.search(sentence)
		if m == null:
			continue
		var mantra := RegEx.create_from_string("the damage is reduced by %str(\\d)%%+ and you gain (\\d+) energy").search(sentence)
		if mantra and m.get_string(2) != "":  # RED-1: mantras: that type's damage -N%, and +N energy each time
			out.reduce_pct = {pair = int(mantra.get_string(1)), type = m.get_string(2)}
			out.trigger = {"on": ["took:" + m.get_string(2)], "effect": "caster_energy", "amount": int(mantra.get_string(2)), "self": true}
			out.erase("energy")
			return true
		var what := sentence.substr(m.get_end()).trim_prefix(",").strip_edges()
		if what == "" or what.begins_with("it "):
			what = sentence.substr(0, m.get_start())  # "you gain N energy whenever you ..."
		var act := m.get_string(1)
		var on := []
		var tr := {}
		if m.get_string(2) != "":
			on = (ELEMENTAL if m.get_string(2) == "elemental" else [m.get_string(2)]).map(func(x): return "took:" + x)
		elif m.get_string(3) != "" or m.get_string(4) != "":
			on = ["attack"]
			tr.weapon = m.get_string(3) if m.get_string(3) != "" else m.get_string(4)
		elif act.contains("critical"):
			on = ["crit"]
		elif act == "use a signet":
			on = ["signet"]  # TG-5 B
		elif act == "hit with a melee attack":
			on = ["hit_melee"]
		elif act == "hit a foe":
			on = ["hit"]
		elif act == "cast a weapon spell on an ally":
			on = ["weapon_spell_ally"]
		elif act == "create a creature":
			on = ["create"]
		else:
			on = ["skill_foe"] if act.contains("a foe") else ["skill_ally"]
		tr.on = on
		var pairs := RegEx.create_from_string("%str(\\d)%(?! second)").search_all(what)
		var lit := RegEx.create_from_string("\\b(?:gain|loses?) (\\d+) (?:energy|health|conditions?)").search(what)  # TG-5 B: "you gain 3 energy", "loses 2 conditions"
		var cap := RegEx.create_from_string("cannot raise your energy above %str(\\d)%").search(t)  # (its own sentence)
		if pairs.is_empty() and lit == null:
			continue
		if lit != null and (pairs.is_empty() or cap != null):
			tr.amount = int(lit.get_string(1))
		else:
			tr.pair = int(pairs[0].get_string(1))
		if cap:
			tr.cap = int(cap.get_string(1))  # TG-5 B: Warrior's Endurance
		if on == ["create"] and what.contains("foes near that creature are struck for") and pairs.size() > 1:
			tr.effect = "creature_damage"  # TG-5 G: Explosive Growth: up to N foes near it take the damage (each read by its own words:
			var dtm := RegEx.create_from_string("struck for %str(\\d)% (\\w+) damage").search(what)  # the text names the count first)
			var upm := RegEx.create_from_string("up to %str(\\d)% foes").search(what)
			tr.pair = int(dtm.get_string(1)) if dtm else int(pairs[0].get_string(1))
			tr.pair2 = int(upm.get_string(1)) if upm else int(pairs[1].get_string(1))
			tr.dtype = dtm.get_string(2) if dtm else ""
		elif on == ["create"] and what.contains("allies near that creature gain") and what.contains("lose 1 condition"):
			tr.effect = "creature_allies"  # TG-5 G: Spirit's Gift: allies near it healed and 1 condition off
		elif what.contains("you gain") and what.contains("health") and what.contains("energy") and pairs.size() > 1:
			tr.effect = "caster_heal_energy"  # TG-5 B: Boon of Creation
			tr.pair2 = int(pairs[1].get_string(1))
		elif what.contains("you gain") and what.contains("health") and not what.contains("energy") and not what.contains("damage"):
			tr.effect = "caster_heal"  # TG-4: Way of Perfection; TG-5 B: Mantra of Signets
		elif what.contains("that ally loses") and what.contains("condition"):
			tr.effect = "target_cure"  # TG-5 B: Wielder's Remedy
		elif (what.contains("you gain") or what.contains(" and gain ")) and what.contains("energy") and not what.contains("damage"):
			tr.effect = "caster_energy"  # TG-5 B: "... and gain 1 energy whenever you hit a foe"
		elif what.contains("damage") and what.contains("adjacent"):
			tr.effect = "area_damage"
			tr.center = "target" if what.contains("adjacent to that target") else "self"
			tr.other = what.contains("other foes")  # Demonic Flesh: not the skill's own target
			if what.contains("you lose") and pairs.size() > 1:
				tr.self_loss = int(pairs[1].get_string(1))
		else:
			continue
		tr.self = true
		out.trigger = tr
		for k in ({"caster_energy": ["energy"], "caster_heal": ["self_heal"], "caster_heal_energy": ["energy", "self_heal"], "target_cure": ["cure"]}.get(tr.effect, ["damage", "area_foes"])):
			out.erase(k)  # the trigger's amount, not the cast's
		return true
	return false


static func _energy_phase3(t: String, out: Dictionary) -> void:
	## SC-2 phase 3 (each skill's own text): the condition on the caster's energy gain, from the "if" clause that opens
	## its sentence (energy_gate: a target state generic_skill.gd target_is judges; "if it hits" is no condition). A
	## resurrection's energy is _res_energy's ("... with N%% Health and %strN%%% / N%% / full / zero Energy").
	if out.has("energy"):
		for sentence in t.split("."):
			if not RegEx.create_from_string("gain[^.]*%str" + str(int(out.energy)) + "%\\s+energy").search(sentence):
				continue
			var s := sentence.strip_edges()
			if not s.begins_with("if "):
				break
			var clause := s.substr(0, s.find(",")) if "," in s else s
			if clause.contains("below 50%"):
				out.energy_gate = "below_half_health"
			elif clause.contains("suffering from a hex") or clause.contains("is hexed"):
				out.energy_gate = "hexed"
			elif clause.contains("knocked-down") or clause.contains("knocked down"):
				out.energy_gate = "knocked_down"
			elif clause.contains("is burning"):
				out.energy_gate = "burning"  # PR-2: Glowing Signet
			elif not RegEx.create_from_string("\\b(hits?|strikes?)\\s*$").search(clause):
				out.energy_gate_unread = clause  # a condition the engine can't judge: the gain stays as before (a gap)
			break


static func _cast_once(t: String, out: Dictionary) -> void:
	## TG-5 phase A (each skill's own text): what happens once, "when you cast this <skill>": nearby foes struck for a
	## pair of typed damage (cast_burst), nearby foes blinded (cast_blind: the table must list blind, DR-2), your named
	## condition and N others removed (cast_cure), an energy gain only near a spirit (energy_gate spirit_earshot); and two
	## "if ... when you cast this spell" switches: the party in earshot enchanted too while you are overcast
	## (party_if_overcast), twice as long while you are enchanted (double_if_enchanted).
	var b := RegEx.create_from_string("when you cast this [a-z]+, all nearby foes are struck for %str(\\d)% ([a-z]+) damage").search(t)
	if b:
		out.cast_burst = {pair = int(b.get_string(1)), dtype = b.get_string(2)}
	var bl := RegEx.create_from_string("when you cast this [a-z]+, all nearby foes are blinded for %str(\\d)% second").search(t)
	if bl:
		out.cast_blind = int(bl.get_string(1))
	var c := RegEx.create_from_string("when you cast this [a-z]+, you are relieved of ([a-z ]+?) and (\\d+) other conditions?").search(t)
	if c:
		var named := c.get_string(1).strip_edges()
		out.cast_cure = {named = {"cripple": "crippled", "blindness": "blind", "poison": "poisoned"}.get(named, named), more = int(c.get_string(2))}
	if RegEx.create_from_string("when you cast this [a-z]+, you gain %str\\d% energy if you are within earshot of a spirit").search(t):
		out.energy_gate = "spirit_earshot"
	if t.contains("if you are overcast when you cast this spell, all party members in earshot are also enchanted"):
		out.party_if_overcast = true
	if t.contains("if you are enchanted when you cast this spell, it lasts twice as long"):
		out.double_if_enchanted = true


static func _res_energy(t: String, out: Dictionary) -> void:
	## SC-2 phase 3: a resurrection's energy (before the no-pair return: "full" and "zero" name no pair).
	var re := RegEx.create_from_string("(?:returned to life|resurrect[a-z]*|back to life)[^.]*?\\b(?:and|with) (?:up to )?(?:%str(\\d)%%+|(\\d+)%+|(full|zero)) (?:maximum )?energy")  # SC-2: "N%% maximum Energy" (Death Pact Signet)
	var each := RegEx.create_from_string("with %str(\\d)%%+ health and %str(\\d)%%+ energy for each party member within earshot").search(t)
	if each:  # PR-2: Signet of Return: both shares per party member within earshot of you
		out.res_each = {health = int(each.get_string(1)), energy = int(each.get_string(2))}
		return
	var m := re.search(t)
	if m:
		if m.get_string(1) != "":
			out.res_energy = {pair = int(m.get_string(1))}
		elif m.get_string(2) != "":
			out.res_energy = {pct = int(m.get_string(2))}
		else:
			out.res_energy = {pct = 100 if m.get_string(3) == "full" else 0}


static func _energy_phase2(t: String, out: Dictionary, ifs: RegEx) -> void:
	## SC-2 phase 2 (each skill's own text): the effects behind "If target foe is casting a spell or chant, that skill is
	## interrupted and ...": they land only when that interrupt does (interrupt_drain, interrupt_foe_gain,
	## interrupt_energy_degen {who, pair | flat}). A plain "-N energy degeneration" is RG-1's (energy_degen_flat).
	var degen := RegEx.create_from_string("-(?:%str(\\d)%|(\\d+)) energy degeneration")
	var cast := RegEx.create_from_string("^\\s*if target foe is casting a spell or chant, that skill is interrupted and ")
	var foe := RegEx.create_from_string("\\bfoes?\\b")
	for sentence0 in t.split("."):
		var sentence := sentence0
		var c := cast.search(sentence)
		if c == null:
			continue
		sentence = sentence.substr(c.get_end())
		var d := degen.search(sentence)
		if d:
			var before := sentence.substr(0, d.get_start())
			var spec := {who = "target" if foe.search(before) else ("self" if before.contains("you") else "target")}
			if d.get_string(1) != "":
				spec.pair = int(d.get_string(1))
			else:
				spec.flat = int(d.get_string(2))
			out.interrupt_energy_degen = spec
		if true:
			var dr := RegEx.create_from_string("\\b(?:foe|target)\\b[^.%]{0,20}\\blos(?:e|es) %str([12])% energy").search(sentence)
			if dr:
				out.interrupt_drain = int(dr.get_string(1))
			var gn := RegEx.create_from_string("\\b(?:foe|target)\\b[^.%]{0,10}\\bgains %str([12])% energy").search(sentence)
			if gn:
				out.interrupt_foe_gain = int(gn.get_string(1))


static func _gates(t: String) -> Dictionary:
	## CT-3 (see gates above): per condition named in the text, its gate when every sentence naming it is conditional.
	## A clause that only says the skill lands ("if this attack hits", "when ... is triggered") is no gate; a condition
	## named only inside a gate clause is that clause's test, not an effect (skip).
	var trigger := RegEx.create_from_string("^(if|when|whenever) [^,]*\\b(hits?|strikes?|triggered)\\s*$")
	var gate := RegEx.create_from_string("\\b(if|when|whenever|while|unless|for each|per|already)\\b")
	var words := CONDITIONS.duplicate()
	words["knocked down"] = "knockdown"
	words["knocked-down"] = "knockdown"  # GC-4: "a knocked-down foe" (352, 1573) is the gate's test
	var free := {}  # named at least once as an effect with no gate
	var out := {}
	for sentence in t.split("."):
		var s := sentence.strip_edges()
		var clause := ""
		var g := gate.search(s)
		while g:
			var end := s.find(",", g.get_start())
			clause = s.substr(g.get_start(), (end if end >= 0 else s.length()) - g.get_start()).strip_edges()
			var cut := RegEx.create_from_string("\\b(foe|target)\\b(?= (you|your|that foe|target)\\b)").search(clause)
			if cut:  # GC-4: "if it hits a knocked-down foe you inflict ...": no comma, a new subject ends the clause
				clause = clause.substr(0, cut.get_end())
			if not trigger.search(clause):
				break
			s = s.substr(0, g.get_start()) + (s.substr(end + 1) if end >= 0 else "")  # a plain trigger: drop it
			clause = ""
			g = gate.search(s)
		for w in words:
			if not w in s:
				continue
			var id: String = words[w]
			if clause == "":
				free[id] = true
			elif w in clause:
				if not out.has(id):
					out[id] = ["skip"]  # the clause's own test
			else:
				var need := ""
				for w2 in words:
					if w2 in clause and words[w2] != "knockdown":
						need = words[w2]
				var gt := ["has", need] if need != "" and g.get_string(1) in ["if", "when", "whenever", "while"] else ["skip"]
				if need == "" and g.get_string(1) in ["if", "when", "whenever", "while"]:  # GC-1: a state of the target
					var sg := state_gate(clause)
					if sg:
						gt = sg
				if not out.has(id) or out[id][0] == "skip":
					out[id] = gt
	for id in free:
		out.erase(id)
	return out


static func _knock_interrupt(name: String, t: String, out: Dictionary) -> void:
	## DR-3 (lead: the skill's own client text is a source; DR-2's reason was false positives from mentions, so strict):
	## knockdown_text / interrupt_text = the GC gate ([] = always) when a sentence's MAIN clause says the target is
	## knocked down / interrupted. A leading "if this attack / it / <name> hits," is no condition (the effect comes with
	## the hit); another leading "if <state>," gives the gate (state_gate, or "suffering from <condition>"); an unknown
	## state, a duration-led buff or hex ("for N seconds, ..."), a trigger ("next time", "whenever", "when", "each
	## second") or a mention ("easily interrupted", "cannot be knocked down", "if knocked down") gives nothing (gaps).
	const SKIP := ["any foe", "you are knocked down", "spirit", "easily interrupt", "cannot be", "can't be", "not easily", "next time", "whenever", "each second", "while activating", "while you hold"]
	const CONDS := {"weakness": "weakness", "bleeding": "bleeding", "poison": "poisoned", "burning": "burning", "blindness": "blind",
		"crippled": "crippled", "deep wound": "deep_wound", "dazed": "dazed", "disease": "disease", "cracked armor": "cracked_armor"}
	for raw in t.split("."):
		var s := raw.strip_edges()
		var ks := _kd_subject(s)
		if not ks.is_empty():  # KD-6: the condition sits in the subject ("attacking foes struck by X are knocked down")
			out.knockdown_text = ks
			continue
		if s == "" or s.begins_with("any ") or SKIP.any(func(w): return s.contains(w)) or RegEx.create_from_string("^for (%str\\d%|\\d+) second").search(s):
			continue
		var gate: Array = []
		var main := s
		var lead := RegEx.create_from_string("^if ([^,]+), (.*)$").search(s)
		var trap_lead := RegEx.create_from_string("^when [^,]* (?:is|are) triggered, (.*)$").search(s)
		if trap_lead:  # TG-6: "when <trap> is triggered, ..." only says it goes off (trap.gd), as "if this attack hits"
			main = trap_lead.get_string(1)
		elif lead:
			var cond := lead.get_string(1)
			main = lead.get_string(2)
			if not RegEx.create_from_string("^(?:this attack|it|the attack|%s) (?:hits|strikes)$" % _re(name)).search(cond):
				gate = state_gate(cond)
				var c := RegEx.create_from_string("suffering from (weakness|bleeding|poison|burning|blindness|crippled|deep wound|dazed|disease|cracked armor)\\b").search(cond)
				if gate.is_empty() and c:
					gate = ["has", CONDS[c.get_string(1)]]
				if gate.is_empty():
					continue  # a state the engine can't test: a gap
		elif RegEx.create_from_string("\\b(when|while|if)\\b").search(s) and not RegEx.create_from_string("\\band if\\b").search(s):
			if not RegEx.create_from_string("^%s interrupts|interrupts (?:spell-casting|foes attempting to cast spells|attacking foes)|^this attack interrupts an action if it hits$" % _re(name)).search(s):
				continue  # a condition inside the sentence (not leading): left out
		if (not main.begins_with("you ") or RegEx.create_from_string("^you (?:also )?inflict").search(main)) \
				and not RegEx.create_from_string("\\b(when|whenever|next|after|additionally|for every|if)\\b").search(main):  # DR-4b: "you inflict X" is on the foe
			_conditions_text(main, gate, out)  # DR-4
		var inner := RegEx.create_from_string("\\band if ([^,]+?),? (?:that spell|that foe|the spell) (?:is|are) (interrupted|knocked down)").search(main)
		if inner:  # "..., and if target foe is casting a spell, that foe is interrupted"
			var g2 := state_gate(inner.get_string(1))
			if not g2.is_empty():
				out["interrupt_text" if inner.get_string(2) == "interrupted" else "knockdown_text"] = g2
			continue
		if RegEx.create_from_string("\\b(?:is|are|and|they are|gets?) knocked down\\b").search(main) and not main.contains("if "):  # DR-6: "get knocked down"
			out.knockdown_text = gate
		var ig := gate
		if main.contains("interrupts spell-casting") or main.contains("interrupts foes attempting to cast spells"):
			ig = ["casting"]
		elif main.contains("interrupts attacking foes"):
			ig = ["attacking"]
		if RegEx.create_from_string("\\binterrupts (?:target foe's action|the target foe's action|an action|spell-casting|foes attempting|attacking foes)|\\b(?:action|spell|foes?|target) (?:is|are) interrupted\\b|^struck foes are interrupted").search(main) \
				and not main.contains("signets interrupted"):
			out.interrupt_text = ig


static func _conditions_text(main: String, gate: Array, out: Dictionary) -> void:
	## DR-4: the conditions a main clause puts on its target ("is/are/become Blinded, Crippled, Poisoned, Diseased,
	## Dazed, Weakened", "suffer(s) from <list>", "set on fire", "begin(s) Bleeding", "and Bleeding", "have Cracked
	## Armor") -> out.cond_text += [condition id, gate, pair (or 0), fixed seconds (or 0)]; the seconds are the first
	## "for %strN% / N second" after it in the clause, else none (generic_skill.gd condition_secs).
	const IDS := {"blinded": "blind", "blind": "blind", "blindness": "blind", "crippled": "crippled", "poisoned": "poisoned",
		"poison": "poisoned", "diseased": "disease", "disease": "disease", "dazed": "dazed", "weakened": "weakness",
		"weakness": "weakness", "cracked armor": "cracked_armor", "bleeding": "bleeding", "deep wound": "deep_wound", "burning": "burning"}
	var words := "(blinded|crippled|poisoned|diseased|dazed|weakened)"
	var listw := "((?:cracked armor|weakness|bleeding|deep wound|poison|disease|blindness|burning)(?:(?:, | and | or )(?:cracked armor|weakness|bleeding|deep wound|poison|disease|blindness|burning))*)"
	var found: Array = []  # [id, position]
	for m in RegEx.create_from_string("\\b(?:is|are|become|becomes|get|gets) " + words + "(?: and " + words + ")?\\b").search_all(main):
		for g in [1, 2]:
			if m.get_string(g):
				found.append([IDS[m.get_string(g)], m.get_end()])
	for m in RegEx.create_from_string("\\bsuffers? from " + listw).search_all(main):
		for w in RegEx.create_from_string("cracked armor|weakness|bleeding|deep wound|poison|disease|blindness|burning").search_all(m.get_string(1)):
			found.append([IDS[w.get_string()], m.get_end()])
	for m in RegEx.create_from_string("\\binflicts? (?:a |an )?(cracked armor|weakness|bleeding|deep wound|poison|disease|blindness|burning)\\b").search_all(main):
		found.append([IDS[m.get_string(1)], m.get_end()])  # DR-4b: "you inflict bleeding / a deep wound ..."
	for m in RegEx.create_from_string("\\b(?:is|are|and) set on fire\\b|\\bbegins? bleeding\\b|\\band bleeding\\b|\\bhave cracked armor\\b|\\bsuffers? a deep wound\\b").search_all(main):
		var w := m.get_string()  # SC-8: Swift Chop "suffers a Deep Wound"
		found.append(["burning" if w.contains("fire") else ("cracked_armor" if w.contains("cracked") else ("deep_wound" if w.contains("deep wound") else "bleeding")), m.get_end()])
	if found.is_empty():
		return
	var list: Array = out.get("cond_text", [])
	for f in found:
		var rest := main.substr(int(f[1]))
		var sec := RegEx.create_from_string("^[^.]*?(?:\\bfor )?(?:%str(\\d)%|\\b(\\d+)) second").search(rest)  # DR-6: "Dazed %str3% second" (no "for")
		var e := [f[0], gate, int(sec.get_string(1)) if sec and sec.get_string(1) else 0, int(sec.get_string(2)) if sec and sec.get_string(2) else 0]
		if not list.any(func(x): return x[0] == e[0]):
			list.append(e)
	out.cond_text = list


static func _re(s: String) -> String:
	## A literal for a regex (a skill name may hold ' or ! or ").
	var o := ""
	for ch in s:
		o += ("\\" + ch) if ch in ".^$*+?()[]{}|\\" else ch
	return o


static func _read(id: int) -> Dictionary:
	var out := {}
	if Game.lang != 0:
		return out
	var s = Content._ref("skills").get(str(id))
	if s == null or Content.skill_name(id) == "Skill %d" % id:
		return out
	var t := Content.text_id(Content.skill_desc_tid(s)).to_lower()
	t = t.replace("while you maintain this enchantment, ", "")  # MK-1: its duration (MT-1: the table marks it maintained), not a condition
	var ib := RegEx.create_from_string("\\s*that foe is struck for an additional %str(\\d)% (?:\\w+ )?damage if you are holding an item\\.?").search(t)
	var sr := RegEx.create_from_string(",? and damage is reduced by (\\d+) for each rank of (\\w+) \\(maximum %str(\\d)% damage reduction\\)").search(t)
	if sr:  # GP-1 Shield Stance: -N damage per rank of the attribute (cut, so its numbers aren't read as damage)
		out.reduce_per_rank = {per = int(sr.get_string(1)), attr = sr.get_string(2), max = int(sr.get_string(3))}
		t = t.replace(sr.get_string(0), "")
	if RegEx.create_from_string("while (?:using|wielding) a shield, you have").search(t):
		out.shield_gate = true  # GP-1: its block and reduction only while a shield is in the off-hand
	var da := RegEx.create_from_string("\\s*when [\\w' ]+ ends, you gain one strike of adrenaline for each melee attack skill you have \\(maximum %str(\\d)%\\)\\.?").search(t)
	if da:  # GP-1 Defensive Stance
		out.end_adrenaline_melee = int(da.get_string(1))
		t = t.replace(da.get_string(0), "")
	var fl := RegEx.create_from_string("\\s*you gain %str(\\d)% energy for each skill recharged by [\\w' ]+\\.?").search(t)
	if fl:  # GP-1 Flourish: energy per attack skill that was recharging
		out.recharged_energy = int(fl.get_string(1))
		t = t.replace(fl.get_string(0), "")
	var mr := RegEx.create_from_string("you gain \\+%str(\\d)% health regeneration and \\+(\\d+) energy regeneration for each condition and hex you are suffering").search(t)
	if mr:  # GP-1 Melandru's Resilience: both per condition and hex (live count)
		out.regen_per_cond = {regen = int(mr.get_string(1)), energy = int(mr.get_string(2))}
		t = t.replace(mr.get_string(0), "")
	var lich := RegEx.create_from_string("all corpses within earshot are exploited and you animate a level %str(\\d)% [a-z ]+? plus one for each corpse exploited in this way\\.?\\s*").search(t)
	if lich:  # GP-1b Aura of the Lich: one minion, plus one per corpse in earshot (all exploited)
		out.lich = int(lich.get_string(1))
		t = t.replace(lich.get_string(0), "")
	var ap := RegEx.create_from_string("for %str(\\d)% second[^,]*, your ([a-z ]+) attribute is increased by \\+%str(\\d)%").search(t)
	if ap:  # GP-1b: "your <attribute> attribute is increased by +N" (attr_plus with the pair)
		out.attr_plus_pair = {ap.get_string(2): int(ap.get_string(3))}
	var uh := RegEx.create_from_string("all of your undead allies are healed for %str(\\d)% health\\.\\s*you sacrifice an additional (\\d+)%+ maximum health per minion healed[^.]*\\.?").search(t)
	if uh:  # GP-1b Blood of the Master (wiki: every allied minion, other parties' too)
		out.undead_heal = {pair = int(uh.get_string(1)), extra = int(uh.get_string(2))}
		t = t.replace(uh.get_string(0), "")
	var rk := RegEx.create_from_string("\\s*this skill recharges %str(\\d)% second[^ ]* faster for each foe knocked down \\(maximum %str(\\d)% seconds?\\)\\.?").search(t)
	if rk:  # KD-6 "None Shall Pass!"
		out.recharge_per_kd = {per = int(rk.get_string(1)), max = int(rk.get_string(2))}  # (kept in t: its %str tokens keep the parse going)
	var kb := RegEx.create_from_string("\\s*knocked[- ]down foes are struck for %str(\\d)% additional (?:\\w+ )?damage\\.?").search(t)
	if kb:  # AS-4 Aftershock: "knocked down foes are struck for N additional damage" (DM-1's gated bonus; cut so it isn't a conflict)
		out.damage_bonus = [int(kb.get_string(1)), ["knocked_down"]]
		out.no_table_knockdown = true  # its text knocks nobody down: the table's knockdown flag is this mention (gw.db: no knockdown)
		t = t.replace(kb.get_string(0), "")
	_em1d_monk(t, out)
	_em1d_self(t, out)
	_em1d_odds(t, out)
	if ib:  # RT-2b Channeled Strike: its own damage, plus this pair while you hold an item (cut out so the damage isn't read twice)
		out.item_bonus = int(ib.get_string(1))
		t = t.replace(ib.get_string(0), "")
	var rl := RegEx.create_from_string("for %str(\\d)% second[^,]*, your (\\w+) attributes are boosted by %str(\\d)% for your next skill\\.\\s*if that skill is a binding ritual, it recharges %str(\\d)%%+ faster and [\\w ]+ recharges instantly").search(t)
	if rl:  # RT-2b Ritual Lord
		out.next_attr = {prof = rl.get_string(2), pair = int(rl.get_string(3)), faster = int(rl.get_string(4)), secs = int(rl.get_string(1))}
	var iw := RegEx.create_from_string("^you lose %str(\\d)% health\\. [^.]* ends if damage drops your health below (\\d+)%+ of your maximum").search(t)
	if iw:  # GP-2 Illusion of Weakness: the loss on the cast; it ends once damage leaves you below the share
		out.self_lose = int(iw.get_string(1))
		out.end_below = float(iw.get_string(2)) / 100.0
	t = _per(t, out)  # SC-1 #3: "for each ..." clauses become one per rule and leave the text the other passes read
	_unblockable(t, out)  # UB-1: some say it with no number in the text
	_knock_interrupt(Content.skill_name(id).to_lower(), t, out)  # DR-3
	for sentence in t.split("."):  # HE-1: "when ... ends, you gain / X is healed for %strN% (health)" and "X is healed for N when ... ends"
		var hw := RegEx.create_from_string("^\\s*when [^,]*? ends\\b,?\\s*(you gain|you are healed for|(?:that|target) ally is healed for|that ally gains|that foe is healed for|the caster is healed for) %str(\\d)%(?: health)?\\s*$").search(sentence)
		var hb := RegEx.create_from_string("^\\s*(the caster|that ally|you) (?:is|are) healed for %str(\\d)%(?: health)? when [^.]* ends\\s*$").search(sentence)
		if hw:
			out.heal_on_end = {pair = int(hw.get_string(2)), who = "caster" if hw.get_string(1).begins_with("the caster") else "bearer"}
		elif hb:
			out.heal_on_end = {pair = int(hb.get_string(2)), who = "caster" if hb.get_string(1) == "the caster" else "bearer"}
	var ce := RegEx.create_from_string("when [^,]*? ends, you are cured of %str(\\d)% conditions?").search(t)
	if ce:
		out.cure_on_end = int(ce.get_string(1))  # RM-2 (1540)
	for sentence in t.split("."):  # GC-3: "when this enchantment / <it> ends, ... <condition> ... for %strN% second"
		var w := RegEx.create_from_string("^\\s*when [^,]*? ends\\b,?(.*)$").search(sentence)
		if w == null:
			continue
		var rest := w.get_string(1)
		if RegEx.create_from_string("\\b(if|next|whenever)\\b").search(rest):
			continue  # DR-5: strict: a further condition or trigger inside the clause is not read
		for word in CONDITIONS:
			var c := RegEx.create_from_string(word + "[^.]*? for %str(\\d)% second").search(rest)
			if c:
				out.on_end = {condition = CONDITIONS[word], pair = int(c.get_string(1)),
					who = "nearby" if "nearby foes" in rest else "adjacent" if "adjacent foes" in rest else "bearer"}
				break
	for sentence in t.split("."):  # DV-1: a cost or effect when used: one of your Dervish enchantments ends ("all": every one)
		if RegEx.create_from_string("\\b(whenever|each time|every time)\\b").search(sentence):
			continue  # a trigger while something lasts (forms, stances): not this skill's own use
		var lose := RegEx.create_from_string("(?:\\byou |^\\s*)(?:lose|remove) (1|one|a|all) (?:dervish )?enchantments?\\b|\\bremoves (a) dervish enchantment\\b").search(sentence)  # RM-2: "Lose all Enchantments." (1501, 1492), "removes a Dervish enchantment" (1485)
		if lose == null:  # DE-1: mid-sentence "and lose 1 Dervish enchantment", "removes 1 Dervish enchantment", "remove 1 of your Dervish enchantments"
			lose = RegEx.create_from_string("\\b(?:lose|removes?) (1|one) (?:of your )?dervish enchantments?\\b").search(sentence)
		if lose:
			out.lose_enchantment = "all" if lose.get_string(1) == "all" else "dervish"
			break
	var idis := RegEx.create_from_string("if (?:that|the interrupted) action was a (skill|spell), (?:that skill|it) is disabled for (an additional )?(?:%str(\\d)%|(\\d+)) second").search(t)
	if idis:  # SC-6 (before the no-pair return: some say plain numbers): an interrupt's skill (or spell) stays disabled N more seconds (Disrupting Chop, Distracting Shot)
		out.interrupt_disable = {spell = idis.get_string(1) == "spell", pair = int(idis.get_string(3)) if idis.get_string(3) else 0,
			secs = int(idis.get_string(4)) if idis.get_string(4) else 0, add = idis.get_string(2) != "", gate = ""}  # r1: Disrupting Stab "disabled for N" (no more)
	var idis2 := RegEx.create_from_string("(if you are enchanted, any skill you interrupt|is interrupted and) is disabled for an additional (?:%str(\\d)%|(\\d+)) second").search(t)
	if idis2 and not out.has("interrupt_disable"):  # SC-6 r1: Disrupting Lunge; Lyssa's Assault (while you are enchanted)
		out.interrupt_disable = {spell = false, pair = int(idis2.get_string(2)) if idis2.get_string(2) else 0, secs = int(idis2.get_string(3)) if idis2.get_string(3) else 0,
			add = true, gate = "enchanted" if idis2.get_string(1).begins_with("if you are enchanted") else ""}
	var parts := []  # SC-6 (+ r1): "(all (of)) your <kind> are disabled for N seconds" (not an "if / when ..." sentence), each kind
	for sentence in t.split("."):
		if RegEx.create_from_string("^\\s*(if|when)\\b").search(sentence):
			continue
		for sd in RegEx.create_from_string("(?:all )?(?:of )?your ([a-z\\- ]+?) are disabled for (?:%str(\\d)%|(\\d+)) second").search_all(sentence):
			var what := _disable_kind(sd.get_string(1))
			if what != "":
				parts.append({what = what, pair = int(sd.get_string(2)) if sd.get_string(2) else 0, secs = int(sd.get_string(3)) if sd.get_string(3) else 0})
		var me := RegEx.create_from_string("^\\s*this skill is disabled for (\\d+) second").search(sentence)
		if me:  # SC-6 r1: the avatar forms
			parts.append({what = "self", pair = 0, secs = int(me.get_string(1))})
		var ur := RegEx.create_from_string("^\\s*all (?:of )?your (signets|attack skills)( except [^.]*?)? (?:are|become) recharged").search(sentence)
		if ur:  # SC-6 r1: on use (Keystone Signet, Flourish)
			out.on_use_recharge = {what = "signet" if ur.get_string(1) == "signets" else "attack", but_self = ur.get_string(2) != ""}
	if parts:
		out.self_disable = parts[0]
		out.self_disable_all = parts
	# RG-1 (before the no-pair return: some say plain numbers): a fixed "-N Health degeneration" on the target (not
	# "you suffer ...": that one is the caster's), "+N Health regeneration" (not "for each ...": that one counts), and
	# "-N Energy degeneration / regeneration"; a pair (out.degen / regen, read below) wins over these
	var fd := RegEx.create_from_string("(?<!you suffer )-(\\d+) health degeneration").search_all(t)
	if fd.size() == 1:
		out.degen_flat = int(fd[0].get_string(1))
	var sd := RegEx.create_from_string("you suffer -(\\d+) health degeneration").search(t)
	if sd:  # RG-1: Malaise: the caster's own degeneration while the hex lasts
		out.self_degen = int(sd.get_string(1))
	var fr := RegEx.create_from_string("\\+(\\d+) health (?:and \\+\\d+ energy )?regeneration(?! for each)").search_all(t)
	if fr.size() == 1:
		out.regen_flat = int(fr[0].get_string(1))
	var ed := RegEx.create_from_string("-(\\d+) energy (?:degeneration|regeneration)").search_all(t)
	if ed.size() == 1 and not t.contains("is casting a spell"):  # RG-1: a fixed energy degeneration (Power Flux's needs a cast: a gap)
		out.energy_degen_flat = int(ed[0].get_string(1))
	_res_energy(t, out)  # SC-2 phase 3: before the no-pair return
	if t.contains("transfer all conditions and their remaining durations from your allies to you"):
		out.draw_conditions_all = true  # MK-3 Martyr (no pair in its text: before the return)
	var rh := RegEx.create_from_string("(?:returned|back) to life (?:at|with) (full|%str(\\d)%%+|(\\d+)%+) health").search(t)
	if rh:  # MK-2: a resurrection's health ("with 25% Health", "at full Health", "with %strN%% Health")
		out.res_health = {pct = 100} if rh.get_string(1) == "full" else ({pair = int(rh.get_string(2))} if rh.get_string(2) != "" else {pct = int(rh.get_string(3))})
	var vg := RegEx.create_from_string("for (\\d+) seconds, that party member deals (\\d+)%+ more damage\\. when this enchantment ends, target party member dies").search(t)
	if vg:  # MK-2 Vengeance
		out.revenge = {secs = int(vg.get_string(1)), more = int(vg.get_string(2)), no_dp = t.contains("do not incur a death penalty")}
	var ho := RegEx.create_from_string("your (\\w+) spells heal for \\+%str(\\d)%%+ more health").search(t)
	if ho:  # MK-2 Unyielding Aura (monk)
		out.heal_out = {pair = int(ho.get_string(2)), prof = ho.get_string(1)}
	if t.contains("when this enchantment ends one random other party member is resurrected with full health and energy and teleported to your location"):
		out.end_res_random = true  # MK-2 Unyielding Aura
	var db := RegEx.create_from_string("whenever you cast a ([a-z ]+?) or ([a-z ]+?) spell that targets an ally, that ally is healed for %str(\\d)% health, and you lose (\\d+) energy").search(t)
	if db:  # MK-2 Divine Boon: your spells of those attributes on an ally
		out.trigger = {"on": ["ally_attr:" + db.get_string(1).replace("prayer", "prayers").replace("prayerss", "prayers"), "ally_attr:" + db.get_string(2)],
			"effect": "boon", "pair": int(db.get_string(3)), "lose": int(db.get_string(4)), "self": true}
	_cast_once(t, out)  # TG-5 phase A: before the no-pair return (some name plain numbers)
	_party_trigger(t, out)  # TG-5 C: before it too (Dark Fury names no pair)
	_ally_damage(t, out)  # TG-5 D: before it too (Essence Bond's "1 Energy")
	_phase_e1(t, out)  # TG-5 E: before it too (Pious Concentration names no pair)
	_phase_g(t, out)  # TG-5 G
	_phase_h(t, out)  # TG-5 H
	var rate := RegEx.create_from_string("\\byour attack rate is increased by (\\d+)%+").search(t)
	if rate and not out.has("attack") and not out.has("attack_flat"):
		out.attack_flat = int(rate.get_string(1))  # WAR-1: Flurry's "attack rate is increased by 33%" (no pair: before _read's no-pair return)
	var ph := RegEx.create_from_string("for (\\d+) seconds, your animal companion has a (\\d+)%+ faster attack speed and moves (\\d+)%+ faster").search(t)
	if ph:  # RA-3: Call of Haste (plain numbers: before the no-pair return)
		out.pet_attack_fast = {secs = int(ph.get_string(1)), pct = int(ph.get_string(2)), move = int(ph.get_string(3))}
	_step(t, out)  # SH-1: before the no-pair return (most steps name no number)
	var cant := []  # CA-1 (before the no-pair return): "<who> cannot <use signets / use shouts or chants / cast spells / attack>"
	for c in RegEx.create_from_string("(target foe and all nearby foes|target touched foe|target foe|adjacent foes|you)(?: have [^,.]*?)?,? (?:but )?cannot (use signets|use shouts or chants|cast spells|attack)").search_all(t):
		cant.append({who = {"target foe and all nearby foes": "foe_nearby", "adjacent foes": "adjacent", "you": "self"}.get(c.get_string(1), "foe"),
			what = {"use signets": "signet", "use shouts or chants": "shout", "cast spells": "spell", "attack": "attack"}[c.get_string(2)]})
	if RegEx.create_from_string("you gain [^.]*? but cannot attack").search(t) and not cant.any(func(e): return e.what == "attack"):
		cant.append({who = "self", what = "attack"})  # Obsidian Flesh: "you gain +20 armor and ..., but cannot attack"
	if cant and not t.contains("exploit target corpse"):  # a well's is NW-2's
		out.cannot = cant
	if RegEx.create_from_string("(?:this effect ends if the target takes damage|ends if that foe takes damage)").search(t):
		out.cannot_ends_on_damage = true  # CA-1: Pacifism, Amity
	var ut := RegEx.create_from_string("you (?:gain [^.]*? and )?cannot be the target of (enemy )?spells").search(t)
	if ut:  # CA-1: Obsidian Flesh (enemy spells), Vow of Silence (all spells)
		out.untargetable = "enemy" if ut.get_string(1) != "" else "all"
	var rd := RegEx.create_from_string("whenever target other ally takes damage from an attack, half the damage is redirected to you\\. the damage you receive this way is reduced by %str(\\d)%").search(t)
	if rd:  # RD-1: Life Bond
		out.redirect = {frac = 0.5, reduce = int(rd.get_string(1))}
	_when_hit(t, out)  # TG-3: same (Visages give fixed numbers)
	_named_conditions(t, out)  # SC-8
	var vgz := RegEx.create_from_string("if target hostile animated undead has a master, its bond to its master is broken.*?if it had no master, you become its master and heal it for %str(\\d)%").search(t)
	if vgz:  # NE-2 Verata's Gaze
		out.verata_gaze = int(vgz.get_string(1))
	if t.contains("all hostile animated undead in the area become bound to you") and t.contains("you lose your bond with any undead bound to you"):
		out.verata_aura = true  # NE-2 Verata's Aura: bound while it lasts (on_end frees them)
	var shv := RegEx.create_from_string("whenever target foe is struck for (\\w+) damage while using a skill, that foe is interrupted, and you lose %str(\\d)% energy or ").search(t)
	if shv:  # TG-6: Spinal Shivers: on the hexed foe; struck for that damage while it uses a skill: interrupted, then the caster pays N or it ends
		out.trigger = {"on": ["took:" + shv.get_string(1)], "effect": "shivers", "pair": int(shv.get_string(2))}
	var apr := RegEx.create_from_string("if target foe dies, you gain %str(\\d)% energy and all your skills are recharged").search(t)
	if apr:  # AS-2: Assassin's Promise: on the hexed foe; when it dies (in its time) its caster gains N and recharges all
		out.trigger = {"on": ["dies"], "effect": "promise", "pair": int(apr.get_string(1))}
		out.erase("energy")
	var dap := RegEx.create_from_string("every time you successfully land a critical hit, you remove one enchantment from your target\\. if you remove an enchantment in this way, you lose %str(\\d)% energy or ").search(t)
	if dap:  # AS-1: Dark Apostasy: on each critical hit, its target loses an enchantment; then N energy or it ends
		out.trigger = {"on": ["crit"], "effect": "crit_strip", "pair": int(dap.get_string(1)), "self": true}
		out.erase("strip")
		out.erase("energy")
	var edp := RegEx.create_from_string("for %str(\\d)% seconds?(?:\\[s\\])?, off-hand and dual attacks cost no energy").search(t)
	if edp:  # AS-1: Way of the Empty Palm: those attacks are free for its time (its "recharge N% faster" is SC-6's)
		out.cost_mod = {kind = "offhand_dual", secs = int(edp.get_string(1)), pct_flat = 100}
	var ctr := RegEx.create_from_string("transfer (all|%str(\\d)%) negative condition.*? from yourself to target (?:touched )?foe( and all adjacent foes)?").search(t)
	if ctr:  # NE-1: Plague Signet / Sending / Touch: your conditions move to the foe ("with P% of their remaining durations")
		var pc := RegEx.create_from_string("with %str(\\d)%%% of their remaining durations").search(t)
		out.cond_transfer = {count = int(ctr.get_string(2)) if ctr.get_string(2) != "" else 0,
			pct = int(pc.get_string(1)) if pc else 0, adjacent = ctr.get_string(3) != ""}
	var scs := RegEx.create_from_string("for each ([a-z]+) enchantment removed, you lose %str(\\d)% health").search(t)
	if scs:  # NE-1: Rend Enchantments: health lost per removed enchantment of that profession (by the user's names)
		for pn in range(1, 11):
			if Content.profession_name(pn).to_lower() == scs.get_string(1):
				out.strip_cost = {prof = pn, pair = int(scs.get_string(2))}
	var nsa := RegEx.create_from_string("the next spell you cast uses ([a-z ]+?) as its attribute").search(t)
	if nsa:  # ME-2: Signet of Illusions (the attribute by the user's own attribute names)
		for k in Content._ref("attributes"):
			var nm := Content.attr_name(int(k))
			if nm.to_lower() == nsa.get_string(1):
				out.next_spell_attr = nm
	var gates := _gates(t)  # GC-1: before the no-pair return (a description with plain numbers has gates too)
	if gates:
		out.gates = gates
	# SC-1 #19: Grenth's Balance (no pair in its text): the one with more health gives the other half the difference
	if t.contains("if target foe has more health than you, you gain half the difference") and t.contains("you lose half the difference"):
		out.balance = true
		out.no_hit = true
	# SC-1 #24: cost changes for other skills (cost_mod.gd); Renewing Memories ("while holding an item") is a gap
	var cm := RegEx.create_from_string("for %str(\\d)% second[^,]*, enchantments cast on target other ally cost %str(\\d)% less energy \\(minimum %str(\\d)% energy\\)").search(t)
	if cm:
		out.cost_mod = {kind = "ench_on", secs = int(cm.get_string(1)), less = int(cm.get_string(2)), min = int(cm.get_string(3))}
	cm = RegEx.create_from_string("for %str(\\d)% second[^,]*, your binding rituals cost %str(\\d)% less energy \\(minimum (\\d+)\\) and recharge instantly\\. [^.]*? ends after %str(\\d)% binding ritual").search(t)
	if cm:
		out.cost_mod = {kind = "binding", secs = int(cm.get_string(1)), less = int(cm.get_string(2)), min_flat = int(cm.get_string(3)),
			uses = int(cm.get_string(4)), instant = true}
	cm = RegEx.create_from_string("if an enchantment is removed, for the next %str(\\d)% second[^,]*, your next enchantment spell casts %str(\\d)% second[^ ]* faster and costs %str(\\d)% less energy").search(t)
	if cm:
		out.cost_mod = {kind = "ench_next", secs = int(cm.get_string(1)), faster = int(cm.get_string(2)), less = int(cm.get_string(3)),
			uses_flat = 1, gate = "stripped"}
	var lp := RegEx.create_from_string("\\b(you|target ally) deals? (\\d+)%+ less damage").search(t)  # RED-3: Flurry, Life
	if lp:  # Attunement (before the no-pair return: Flurry's text has no pair)
		out.deal_pct = {pct = int(lp.get_string(2)), who = "ally" if lp.get_string(1) == "target ally" else "self"}
	cm = RegEx.create_from_string("for %str(\\d)% second[^,]*, ([a-z]+) spells cost you (\\d+) less energy to cast\\. \\(minimum cost: (\\d+) energy\\.?\\)").search(t)
	if cm:  # SC-1 #24: Divine Spirit; the profession word matched against the user's own profession names
		var prof := 0
		for pi in range(1, 11):
			if Content.profession_name(pi).to_lower() == cm.get_string(2):
				prof = pi
		if prof > 0:
			out.cost_mod = {kind = "prof_spell", secs = int(cm.get_string(1)), prof = prof, less_flat = int(cm.get_string(3)),
				min_flat = int(cm.get_string(4))}
	cm = RegEx.create_from_string("for %str(\\d)% second[^,]*, the next shout or chant used by each ally within earshot costs %str(\\d)% less energy").search(t)
	if cm:  # SC-1 #24: Energizing Chorus
		out.cost_mod = {kind = "next_shout", secs = int(cm.get_string(1)), less = int(cm.get_string(2)), uses_flat = 1, party = true}
	var tf := RegEx.create_from_string("allies in the area are immune to (\\w+), and anyone striking those allies in melee becomes (\\w+) for %str(\\d)% second").search(t)
	var adj := {"diseased": "disease", "poisoned": "poison", "blinded": "blind", "crippled": "crippled", "dazed": "dazed", "weakened": "weakness"}
	var tcond := String(adj.get(tf.get_string(2), tf.get_string(2))) if tf else ""
	if tf and CONDITIONS.has(tcond):  # TF-1 Tainted Flesh ("becomes Diseased"; the table lists its disease)
		out.melee_struck = {immune = CONDITIONS.get(tf.get_string(1), tf.get_string(1)), condition = CONDITIONS[tcond], pair = int(tf.get_string(3))}
	_if_removed(t, out)  # DE-1
	# DE-2 (each skill's own text): Grenth's Grasp, Harrier's Grasp, Grenth's Fingers
	var gg := RegEx.create_from_string("your attack skills also cripple that foe for %str(\\d)% second[^.]*? and you transfer %str(\\d)% conditions? from yourself to that foe").search(t)
	if gg:
		out.atk_grasp = {secs = int(gg.get_string(1)), transfer = int(gg.get_string(2))}
	var hg := RegEx.create_from_string("attacks against moving foes also cripple those foes for %str(\\d)% second").search(t)
	if hg:
		var hu := RegEx.create_from_string("this enchantment ends after you apply cripple %str(\\d)% times").search(t)
		out.atk_moving = {secs = int(hg.get_string(1)), uses = int(hu.get_string(1)) if hu else 0}
	var gf := RegEx.create_from_string("when this enchantment ends, you transfer +%str(\\d)% conditions? to all nearby foes").search(t)
	if gf:
		out.end_transfer = {count = int(gf.get_string(1)), area = "nearby"}
	_item(t, out)  # BU-1
	var rmm := RegEx.create_from_string("for %str(\\d)% second[^,]*, while holding an item, any weapon and item spells you cast cost %str(\\d)%%+ less energy").search(t)
	if rmm:  # BU-2 Renewing Memories (cost_mod.gd, only while you hold a bundle)
		out.cost_mod = {kind = "holding_weapon_item", secs = int(rmm.get_string(1)), pct = int(rmm.get_string(2))}
	if "only recharges when you gain a morale boost" in t or "unless recharged by a morale boost" in t:
		out.morale_recharge = true  # MO-4 (its own text): spent until a morale boost recharges it (generic_skill morale_lock)
	if not "%str" in t and not out.has("per"):  # SC-1 #3: a cut "for each" clause took the text's pairs with it
		_removals(t, out)  # RM-1: removals need no number ("remove up to 2 hexes", "loses one hex and one condition")
		return out
	var conds := {}
	var away := RegEx.create_from_string("\\b(remov[a-z]*|cures?|lose|loses|ends?)\\b")
	for sentence in t.split("."):
		if away.search(sentence):
			continue  # takes a condition away, or a condition's end: not one this skill inflicts
		for word in CONDITIONS:
			var r := RegEx.create_from_string(word + "[a-z]*[^.]*? for %str(\\d)% second")  # GC-5: the nearest seconds later in the sentence ("a deep wound, lowering ... for")
			for m in r.search_all(sentence):
				conds[CONDITIONS[word] + ":" + m.get_string(1)] = true
	# DR-2: knockdown and interrupt come from the skill table (causes / purpose, CT-3 / AT-2), not the text
	var pairs := {}  # GC-5: conditions that share one pair ("weakness and a deep wound for %str2%") aren't a conflict
	for k in conds:
		pairs[int(String(k).split(":")[1])] = true
	if conds.size() >= 1 and pairs.size() == 1:
		var c: PackedStringArray = String(conds.keys()[0]).split(":")
		out.condition = [c[0], int(c[1])]
	elif conds.size() > 1 and not out.has("cond_text"):
		out.conflict = true  # DR-4: unless each condition's own seconds were read (cond_text)
	_damage(t, out)  # DM-1: base damage and a gated bonus (was: two damage pairs = a conflict)
	for rule in [["degen", "%str(\\d)% health degeneration"], ["regen", "%str(\\d)% health regeneration"], ["energy_regen", "%str(\\d)% energy regeneration"],
			["energy", "gain (?:%str\\d% health and |adrenaline and )?\\s*%str(\\d)%\\s+energy"],  # SC-2 phase 3: "gain N Health and N Energy", "gain adrenaline and N Energy", the text's double spaces
			["move", "moves? %str(\\d)%+ faster"], ["attack", "attack %str(\\d)%+ faster"], ["armor", "(?:\\+|\\bgain )%str(\\d)% armor\\b(?! penetration| against)"],
			["block", "%str(\\d)%+ chance to block"], ["steal", "steals? (?:up to )?%str(\\d)% health"]]:
		var seen := {}
		for m in RegEx.create_from_string(rule[1]).search_all(t):
			seen[int(m.get_string(1))] = true
		if seen.size() == 1:
			out[rule[0]] = int(seen.keys()[0])
		elif seen.size() > 1:
			out.conflict = true
	if RegEx.create_from_string("\\btarget ally gains [^.]*health regeneration").search(t):
		out.regen_ally = true  # the regen's bearer is the target ally (its own text: 288)
	_energy_phase3(t, out)  # SC-2 phase 3
	if not out.has("block"):  # BL-2: a fixed "N% chance to block" (no pair; skill 345 writes "75%%")
		var fb := RegEx.create_from_string("(?<!%str)(?<!\\d)(\\d+)%+ chance to block").search_all(t)
		if fb.size() == 1 and not RegEx.create_from_string("spirit allies[^.]*chance to block|chance to block melee attacks").search(t):
			out.block_flat = int(fb[0].get_string(1))  # dev-qa: spirit-only bearers and melee-only blocks aren't modelled (GUESSES.md)
	var ns := RegEx.create_from_string("the next time target foe casts a spell that targets (an ally|a foe)[^,]*, the spell fails and you steal up to %str(\\d)% (health|energy)").search(t)
	if ns:  # NT-1: the foe's next spell on that side fails and the hex's caster steals (then the hex ends)
		out.next_spell = {side = "ally" if ns.get_string(1) == "an ally" else "foe", steal = ns.get_string(3), pair = int(ns.get_string(2))}
	var on_attack := []  # SC-6 1b: "if <it> hits / misses / strikes a foe below N% health, ..." recharges and disables
	for sentence in t.split("."):
		var c := RegEx.create_from_string("^\\s*if [^,]*?\\b(hits|strikes|strike|misses|fails to hit)\\b").search(sentence)
		if c == null:
			continue
		var when := "hit" if c.get_string(1) in ["hits", "strikes", "strike"] else "miss"
		var below := RegEx.create_from_string("strikes? a foe (?:below|whose health is below) (\\d+)%+(?: health)?").search(sentence)
		var e := {when = when, below = float(below.get_string(1)) / 100.0 if below else 0.0}
		var dis := RegEx.create_from_string("all (?:of )?your (skills|non-attack skills|attack skills) (?:except [^.]*? )?are disabled for (?:%str(\\d)%|(\\d+)) second").search(sentence)
		var rch := RegEx.create_from_string("all (?:of )?your (skills|attack skills|other attack skills)( except [^.]*?)? are recharged").search(sentence)
		var more := RegEx.create_from_string("it takes an additional (\\d+) seconds to recharge").search(sentence)
		if dis:
			e.merge({effect = "disable", what = {"skills": "all", "non-attack skills": "non_attack", "attack skills": "attack"}[dis.get_string(1)],
				pair = int(dis.get_string(2)) if dis.get_string(2) else 0, secs = int(dis.get_string(3)) if dis.get_string(3) else 0})
		elif rch:
			e.merge({effect = "recharge", what = "all" if rch.get_string(1) == "skills" else "attack", but_self = rch.get_string(2) != "" or rch.get_string(1).begins_with("other")})
		elif more:  # SC-6 r1: Repeating Strike "if it misses, it takes an additional 15 seconds to recharge"
			e.merge({effect = "more", what = "self", secs = int(more.get_string(1))})
		elif sentence.contains("recharges instantly"):
			e.merge({effect = "recharge", what = "self", but_self = false})
		else:
			continue
		on_attack.append(e)
	if on_attack:
		out.on_attack = on_attack
	if RegEx.create_from_string("if that foe had more health than you, [^.]*recharges instantly").search(t):
		out.recharge_if_more_health = true  # SC-6 1b: Bitter Chill
	var rmv := RegEx.create_from_string("this spell recharges %str(\\d)%%+ faster if cast on a moving foe").search(t)
	if rmv:
		out.recharge_if_moving = int(rmv.get_string(1))  # AS-2: Siphon Speed
	var tds := []  # SC-6 r2: a target's skills disabled (Blackout's foe, Rebirth's ally, Signet of Humility's elite)
	for m in [["all of touched target foe's skills are disabled", "all"], ["all of target's skills are disabled for " + "(?:%str(\\d)%|(\\d+))", "all"],
			["target foe's elite skill is disabled for " + "(?:%str(\\d)%|(\\d+))", "elite"]]:
		var re := RegEx.create_from_string("for " + "(?:%str(\\d)%|(\\d+))" + " seconds?(?:\\[s\\])?, " + m[0] if m[0].begins_with("all of touched") else m[0]).search(t)
		if re:
			tds.append({what = m[1], pair = int(re.get_string(1)) if re.get_string(1) else 0, secs = int(re.get_string(2)) if re.get_string(2) else 0})
	if tds:
		out.target_disable = tds
	var pb := RegEx.create_from_string("that skill and all skills of the same attribute are disabled for " + "(?:%str(\\d)%|(\\d+))").search(t)
	if pb:  # SC-6 r2: Power Block, once its interrupt lands
		out.interrupt_attr_disable = {pair = int(pb.get_string(1)) if pb.get_string(1) else 0, secs = int(pb.get_string(2)) if pb.get_string(2) else 0}
	var rks := []  # SC-6 r2: "<kind> recharge N% faster" while it lasts, by kind
	for m in [["off-hand and dual attacks [^.]*?recharge ", "offhand_dual"], ["your ([a-z]+) skills activate and recharge ", "prof"],
			["your preparations recharge ", "type:19"], ["your air magic spells that target a foe activate and recharge ", "attr_foe:air magic"],
			["your ([a-z]+) enchantments recharge ", "prof_ench"], ["signets you successfully activate while in this stance recharge ", "signet"],
			["spells and binding rituals recharge ", "spell_or_binding"]]:
		var re := RegEx.create_from_string(m[0] + "(?:%str(\\d)%|(\\d+))" + "%+ faster").search(t)
		if re == null:
			continue
		var kind: String = m[1]
		if kind in ["prof", "prof_ench"]:
			var pid := 0
			for p in range(1, 11):
				if Content.profession_name(p).to_lower() == re.get_string(1):
					pid = p
			if pid == 0:
				continue
			kind = "%s:%d" % [kind, pid]
		var off := 1 if kind.begins_with("prof") else 0
		rks.append({kind = kind, pair = int(re.get_string(1 + off)) if re.get_string(1 + off) else 0, secs = 0,
			pct = int(re.get_string(2 + off)) if re.get_string(2 + off) else 0, ally = m[1] == "spell_or_binding"})
	if rks:
		out.recharge_kinds = rks
	var sb := RegEx.create_from_string("your animal companion gains %str(\\d)% health regeneration, and half of all damage dealt to your animal companion is redirected to you").search(t)
	if sb:  # RA-2: Symbiotic Bond
		out.pet_bond = {regen = int(sb.get_string(1)), frac = 0.5}
	var pf := RegEx.create_from_string("for (\\d+) seconds, [^.]*your animal companions attack (\\d+)%+ faster").search(t)
	if pf:  # RA-2: Call of Ferocity (its armor penetration is another family's)
		out.pet_attack_fast = {secs = int(pf.get_string(1)), pct = int(pf.get_string(2))}
	var rf := RegEx.create_from_string("recharge times for your skills are reduced by (\\d+)%|spells you cast recharge (\\d+)%+ faster").search(t)
	if rf:  # SC-6 2: a stance's recharge speed while it lasts (Serpent's Quickness all skills, Mantra of Recovery spells)
		out.recharge_faster = {pct = int(rf.get_string(1)) if rf.get_string(1) else int(rf.get_string(2)), kind = "all" if rf.get_string(1) else "spell"}
	var bd := RegEx.create_from_string("is blocked,[^.]*that skill is disabled for an additional (\\d+) second").search(t)
	if bd:  # SC-6 2: Shield Bash: the blocked attack skill stays disabled N more seconds
		out.block_disable = int(bd.get_string(1))
	if RegEx.create_from_string("when this enchantment ends, [^.]*?\\bis recharged").search(t):
		out.end_recharge = true  # SC-6 2: Pious Renewal recharges itself when it ends
	var eb := RegEx.create_from_string("ends if your health drops below (\\d+)%").search(t)
	if eb:  # SC-6 2: Serpent's Quickness
		out.ends_below = float(eb.get_string(1)) / 100.0
	var nr := RegEx.create_from_string("the next time target foe uses a skill, that skill takes an additional %str(\\d)% second").search(t)
	if nr:  # NT-1: the foe's next skill recharges that much longer (then the hex ends)
		out.next_recharge = int(nr.get_string(1))
	_speeds(t, out)  # SS-1
	var nu := RegEx.create_from_string("the next time each (?:ally|party member) within earshot (?:uses|casts) an? (attack skill|spell|signet|shout or chant), that ally (gains %str(\\d)% energy|is healed for %str(\\d)% health|loses (?:1|one) hex|loses (?:1|one) condition)").search(t)
	if nu:  # PR-1: a charge on each ally in earshot, spent by its next skill of that kind
		var eff := nu.get_string(2)
		out.next_use = {kind = nu.get_string(1).replace(" or chant", ""), energy = int(nu.get_string(3)) if eff.begins_with("gains") else 0,
			heal = int(nu.get_string(4)) if eff.begins_with("is healed") else 0, unhex = eff.contains("hex"), cure = eff.contains("condition")}
	var de := RegEx.create_from_string("for %str(\\d)% second(?:\\[s\\])? for each ally within earshot \\(maximum of %str(\\d)% second").search(t)
	if de:  # PR-2 "Lead the Way!": its time per ally within earshot of you, up to a maximum
		out.dur_each = {per = int(de.get_string(1)), cap = int(de.get_string(2))}
	var adjb := RegEx.create_from_string("allies adjacent to you have a (\\d+)%+ chance to block (?:incoming )?attacks").search(t)
	if adjb:  # WR-1 (810): a block aura on the allies next to you, until you move
		out.adjacent_block = int(adjb.get_string(1))
		out.erase("block_flat")
	_blocks4(t, out)  # BL-4
	var bn := RegEx.create_from_string("(?:you )?block the next (melee )?attack(?: skill)?(?: used)? against you|the next (melee )?attack( skill)?(?: used)? against you is blocked").search(t)
	if bn:  # BL-3: one block of the next (melee) attack (skill) while it lasts; "while wielding a shield / with a sword equipped"
		var gate := "shield" if t.contains("while wielding a shield") else ("sword" if t.contains("while you have a sword equipped") else "")
		out.block_next = {melee = bn.get_string(1) != "" or bn.get_string(2) != "", skill = bn.get_string(3) != "", gate = gate}
	if RegEx.create_from_string("chance to block (?:incoming )?projectiles").search(t):
		out.block_projectile = true  # BL-2: blocks projectile attacks only (melee ones hit)
	if not out.has("energy_regen"):  # PA-5: a fixed "+N energy regeneration" (no pair; skill 157 writes "+3")
		var flat := RegEx.create_from_string("\\+(\\d+) energy regeneration").search_all(t)
		if flat.size() == 1:
			out.energy_regen_flat = int(flat[0].get_string(1))
	var miss := RegEx.create_from_string("(?:target foe has a|those foes have a|but have a) (?:%str(\\d)%|(\\d+))%+ chance to miss").search(t)
	if miss:  # SC-13: a hex's "N% chance to miss with attacks" (a pair or a fixed figure); [pair, fixed]
		out.miss = [int(miss.get_string(1)) if miss.get_string(1) else 0, int(miss.get_string(2)) if miss.get_string(2) else 0]
	var types := {}  # DT-1: the damage type named right before "damage"
	for m in RegEx.create_from_string("%str\\d% (blunt|piercing|slashing|cold|earth|fire|lightning|chaos|dark|holy|shadow) damage").search_all(t):
		types[m.get_string(1)] = true
	if types.size() == 1:
		out.dtype = String(types.keys()[0])
	elif types.is_empty() and RegEx.create_from_string("(?<!\\+)%str\\d% damage").search(t):  # "+N damage" adds to a weapon hit
		out.dtype = "typeless"  # a skill's damage with no type named: armor-ignoring (wiki "Armor-ignoring damage")
	var pen := RegEx.create_from_string("(\\d+)%+ armor penetration").search(t)  # the text writes "25%%"
	if pen:
		out.penetration = int(pen.get_string(1))
	var ifs := RegEx.create_from_string("\\b(if|when|whenever|while|unless|each time)\\b")
	var later := RegEx.create_from_string(LATER)
	_removals(t, out)  # DS-6, RM-1
	var drains := {}  # DS-8: "target foe loses %strN% energy" and "+%strN% maximum health" as this skill's own effect
	var hps := {}
	var esteals := {}
	var flats := {}  # SC-2: "target foe loses 3 energy" (a fixed number, no pair)
	var hit := RegEx.create_from_string("^\\s*(if|when) [^,]*\\b(hits?|strikes?)\\s*,\\s*")  # SC-2: "If <this attack> hits, ..."
	for sentence0 in t.split("."):
		var sentence: String = hit.sub(sentence0, "")  # SC-2: a plain "it lands" clause is no condition (as _gates' trigger)
		if ifs.search(sentence) or sentence.contains("the next time") or sentence.contains("for each"):
			continue
		for m in RegEx.create_from_string("\\b(?:foe|foes|target)\\b[^.%]{0,20}(?<!you )\\blos(?:e|es) %str([12])% energy").search_all(sentence):
			drains[int(m.get_string(1))] = true
		for m in RegEx.create_from_string("\\b(?:foe|foes|target)\\b[^.%]{0,20}(?<!you )\\blos(?:e|es) (\\d+) energy").search_all(sentence):
			flats[int(m.get_string(1))] = true
		for m in RegEx.create_from_string("\\bsteals? (?:up to )?%str([12])% energy").search_all(sentence):
			esteals[int(m.get_string(1))] = true
		for m in RegEx.create_from_string("\\+%str([12])% maximum health").search_all(sentence):
			hps[int(m.get_string(1))] = true
	_energy_phase2(t, out, ifs)  # SC-2 phase 2
	if drains.size() == 1:
		out.drain = int(drains.keys()[0])
	elif drains.is_empty() and flats.size() == 1:
		out.drain_flat = int(flats.keys()[0])  # SC-2
	if esteals.size() == 1:
		out.energy_steal = int(esteals.keys()[0])
	if hps.size() == 1:
		out.max_health = int(hps.keys()[0])
	var hp2 := RegEx.create_from_string("your maximum health is increased by %str(\\d)%|you have an additional %str(\\d)% health").search(t)  # SC-1 #18 ("To the Limit!"); EM-1d Endure Pain
	if hp2 and not out.has("max_health"):
		out.max_health = int(hp2.get_string(1) if hp2.get_string(1) != "" else hp2.get_string(2))
	# SC-1 #19: "the next time <ally> would take damage or life steal, that ally gains that amount of health instead,
	# maximum %strN%" (Reversal of Fortune, Life Sheath): the next hit heals instead, up to pair N, for the duration
	var cv := RegEx.create_from_string("the next time (?:target ally|that ally) would take damage or life steal, that ally gains that amount of health instead,? \\(?maximum %str(\\d)%").search(t)
	if cv:
		out.convert = int(cv.get_string(1))

	var selfs := {}  # DS-9: "you ... gain %strN% health" (not regeneration, not an ally's or a spirit's), no if/when
	for sentence in t.split("."):
		if ifs.search(sentence) or sentence.contains("the next time") or sentence.contains("for each"):
			continue
		for m in RegEx.create_from_string("\\byou\\b[^.%]{0,50}?\\bgains? %str([12])% health(?! regeneration)").search_all(sentence):
			selfs[int(m.get_string(1))] = true
	if selfs.size() == 1:
		out.self_heal = int(selfs.keys()[0])
	_heals2(t, out)  # HE-2
	var heals := {}  # DS-7: "heals ... for %strN%" as this skill's own effect (no condition word); two values: no reading
	for sentence in t.split("."):
		if ifs.search(sentence) or later.search(sentence):
			continue
		for m in RegEx.create_from_string("\\bheal(?:s|ed|ing)?\\b[^.%]{0,40}?\\bfor %str([12])%(?! second)").search_all(sentence):
			heals[int(m.get_string(1))] = true
	if heals.size() == 1:
		out.heal = int(heals.keys()[0])
	var areas := {}  # DS-5: which foes around the target it also hits (formulas.json ranges)
	var field: String = AREA_RADII.get(int(s.get("area", 0.0)), "")  # AR-2: the skill table's radius decides when it's one
	if field != "":
		areas[field] = true
	elif int(s.get("area", 0.0)) == 0:  # no radius in the table (or an old cache): the description's words
		for a in [["adjacent", "(?:foes|all foes) adjacent|adjacent foes"], ["nearby", "(?:foes|all foes) nearby|nearby foes"],
				["in_the_area", "foes in the area"]]:
			if RegEx.create_from_string(a[1]).search(t):
				areas[a[0]] = true
	var caused: bool = s.get("causes") is Array and not s.causes.is_empty()  # DR-2: the table's conditions
	if areas.size() == 1 and (out.has("damage") or caused or out.has("degen")):
		out.area_foes = areas.keys()[0]
	if out.has("area_foes") and "if you are overcast" in t:
		out.area_if_overcast = true  # skill 194: the adjacent foes are hit only while the caster is Overcast
	if out.has("unhex") and "if a hex is removed" in t:
		out.removed_gate = true  # 27 Shatter Delusions: the damage and the splash wait on the removal
	if out.has("area_foes") and out.has("damage") and RegEx.create_from_string("\\b(?:each|every) second\\b").search(t):
		out.area_dot = true  # AO-1: the damage repeats each second at the spot (a ground effect, generic_skill.gd)
		var ad := RegEx.create_from_string("\\b(?:each|every) second\\b[^.]*\\blose %str(\\d)% energy").search(t)
		if ad:
			out.area_drain = int(ad.get_string(1))  # SC-2 phase 3: "Each second, foes ... lose %strN% Energy" (Chaos Storm)
		var fs := {}
		for m in RegEx.create_from_string("\\bfor (\\d+) seconds?\\b").search_all(t):
			fs[int(m.get_string(1))] = true
		if fs.size() == 1:
			out.dot_secs = int(fs.keys()[0])  # a plain number, not a %strN% pair: the effect lasts that long
	if RegEx.create_from_string(PARTY_WIDE).search(t):
		out.area_party = true
	var mn := RegEx.create_from_string("exploits? (?:the )?nearest corpse to animate (?:a |an |\\w+ )?level %str(\\d)%").search_all(t)
	if mn.size() == 1:  # MN-1
		out.minion = int(mn[0].get_string(1))
	_trigger(t, out)  # TG-1
	_next(t, out)  # NX-1
	_armor(t, out)  # AM-1
	_reduction(t, out)  # RED-1
	_own_mods(t, out)  # TG-4d
	_spirit_rules(t, out)  # RT-2
	var holy := RegEx.create_from_string("target ally's attacks deal (\\w+) damage").search(t)
	if holy:  # MK-1 Judge's Insight: the ally's attacks are that type while it lasts
		out.attack_dtype = holy.get_string(1)
	if t.contains("all negative conditions are transferred from target other ally to yourself"):
		out.draw_conditions = true  # MK-1 Draw Conditions
	var less := RegEx.create_from_string("\\bdeals? %str(\\d)% less damage").search(t)  # PS-1: Empathy, Dulled Weapon: the bearer's own hits
	if less and not t.contains("you deal"):
		out.deal_less = int(less.get_string(1))
	if out.has("deal_less") and t.contains("target foe and all adjacent foes"):  # RED-3: Dulled Weapon reaches the adjacent foes
		out.deal_less_adjacent = true
	if t.contains("cannot achieve a critical hit"):  # RED-3: Dulled Weapon
		out.no_crit = true
	_reduction_from(t, out)  # RED-2
	if out.get("conflict", false) and not out.has("cure_wave"):  # EL-2: Crystal Wave's two pairs are read by its own rule
		var kept := {conflict = true}  # read two ways: the plain approximation (TG-1: its trigger stands; PS-1: and "deals N less")
		for k in ["trigger", "deal_less", "deal_less_adjacent", "no_crit", "deal_pct", "cast_burst", "cast_blind", "cast_cure", "party_if_overcast"]:  # TG-5 A: the cast's one-shots don't hang on the conflict
			if out.has(k):
				kept[k] = out[k]
		return kept
	if out.has("on_damaged") and out.on_damaged.has("steal"):
		out.erase("steal")  # RT-1: Weapon of Remedy's steal is the ally's, from the foe that hurt it (the pair reader put it back)
	if out.has("damage") and "damage if you are within earshot of a spirit or corpse" in t:
		out.damage_gate = ["self_spirit_or_corpse"]  # HX-2c Lamentation (the gate follows the damage in its sentence)
	if out.has("damage_gate") and out.has("damage") and int(Content._ref("skills").get(str(id), {}).get("type", -1)) in [4, 8]:
		out.hex_strike = true  # HX-2c: a hex's gated damage strikes at the cast when its gate holds (desc_damage gives 0 when not)
	if RegEx.create_from_string("75%+ of that damage to all adjacent foes|all adjacent foes take 75%+ of that damage").search(t):
		out.area_share = 0.75  # HX-2c Overload, Enchanter's Conundrum: the adjacent foes take 75% of the target's damage (only that)
		out.area_foes = "adjacent"
	if out.has("slow_move") and RegEx.create_from_string("under the effects? of a water magic hex[^.]*\\. otherwise").search(t):
		out.slow_move.gate = ["not_water_hex"]  # HX-2c Freezing Gust: "Otherwise, that foe moves N% slower"
	var oc := RegEx.create_from_string("your animal companion gains \\+%str(\\d)% armor and cannot be blocked").search(t)
	if oc:  # RA-3: Otyugh's Cry: the armor is the pet's (DS-3's pair reader gave it to you)
		out.erase("armor")
		out.pet_cry = {armor = int(oc.get_string(1)), unblock = true}
	if out.has("next_spell"):  # NT-1: its "you steal up to N" belongs to the trigger, not to the cast
		out.erase("steal")
		out.erase("energy_steal")
	if String(out.get("trigger", {}).get("effect", "")) == "crit_strip":
		out.erase("strip")  # AS-1: Dark Apostasy removes on each critical hit (its trigger), not on cast
	if String(out.get("trigger", {}).get("effect", "")) == "promise":
		out.erase("energy")  # AS-2: Assassin's Promise's energy comes on its foe's death (its trigger), not on cast
	return out


static var _wipes := {}  # AD-4: skill id -> its description says "Lose all adrenaline" as its own sentence


static func failure(id: int) -> Array:
	## SC-13: the description's attribute failure chance -> [percent, the highest rank that can fail], else []:
	## "N% failure chance with <attribute> [of] N or less" or "N% failure chance unless <attribute> N or higher/more".
	var s = Content._ref("skills").get(str(id))
	if s == null or Game.lang != 0:
		return []
	var t := Content.text_id(Content.skill_desc_tid(s)).to_lower()
	var m := RegEx.create_from_string("(\\d+)%+ failure chance with [a-z' ]+? (?:of )?(\\d+) or less").search(t)
	if m:
		return [int(m.get_string(1)), int(m.get_string(2))]
	m = RegEx.create_from_string("(\\d+)%+ failure chance unless [a-z' ]+? (\\d+) or (?:higher|more)").search(t)
	if m:
		return [int(m.get_string(1)), int(m.get_string(2)) - 1]
	return []


static func wipes_adrenaline(id: int) -> bool:
	## AD-4 (RULES.md "Adrenaline"): the skill's description has the bare sentence "lose all adrenaline" (no if/when): the
	## user's adrenaline is all lost when it takes effect. English text only (Game.lang 0); others: none.
	if not _wipes.has(id):
		var yes := false
		var s = Content._ref("skills").get(str(id))
		if Game.lang == 0 and s != null and Content.skill_name(id) != "Skill %d" % id:
			for sentence in Content.text_id(Content.skill_desc_tid(s)).to_lower().split("."):
				if sentence.strip_edges() == "lose all adrenaline":
					yes = true
		_wipes[id] = yes
	return _wipes[id]


static func value(id: int, pair: int, rank: int) -> int:
	## Pair N at attribute rank (0..15+), rounded as TT-2 shows it.
	var s = Content._ref("skills").get(str(id))
	if s == null or not PAIRS.has(pair):
		return 0
	return ceili(lerpf(float(s[PAIRS[pair][0]]), float(s[PAIRS[pair][1]]), rank / 15.0) - 0.5)


static func counts() -> Dictionary:
	## For the startup line: player-profession skills each rule touches, and conflicts left on the plain approximation.
	var n := {condition = 0, degen = 0, regen = 0, damage = 0, energy = 0, energy_regen = 0, energy_regen_flat = 0, move = 0, attack = 0, armor = 0, block = 0, steal = 0, area_foes = 0, area_party = 0, heal = 0, self_heal = 0, drain = 0, energy_steal = 0, max_health = 0, cure = 0, unhex = 0, strip = 0, minion = 0, conflict = 0}
	if Game.lang != 0:
		return n
	for p in range(1, 11):
		for id in Content.profession_skills(p):
			var r := rules(id)
			for k in n:
				if r.has(k):
					n[k] += 1
	return n
