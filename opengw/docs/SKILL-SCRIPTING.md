# Skill scripting: skill rows and records

Design CP0, 2026-10-22 (notes, 9f48076d). Its inventory, conversion plan, batches, line estimates and
questions for author are in git history (`git show 3a17722b:opengw/docs/SKILL-SCRIPTING.md`). Ids and numbers only; no
skill names or description text.

## 1. What runs today (measured 2026-10-29)

- `skills/records.json` has 1,018 rows. Each names exactly one run: `rules` 970 (generic_skill.gd casts from the rule
  keys), `effects` 37 (skill_run.gd casts from the row's effects), `script` 11 (`skills/s<id>.gd`). A skill id with no
  row is cast by generic_skill.gd from the client table fields and desc_rules.gd.
- Every consumer reads `SkillDefs.rules(id)`. The 44 keys in skill_vocab.json `rule_keys` come from the row's rules
  block (any text language). Every other key still comes from `desc_rules.gd` (2,891 lines, English text only). A key
  moves to data by joining `rule_keys`; the census (`tests/rules_dump.gd`, leansuite row `rulesdump`) checks that the
  rows equal desc_rules key by key.
- CP0's end state (no desc_rules caller left, desc_rules.gd deleted) is not reached. The long tail stays on the old
  path (the coverage-gate rule in assistant.md).

## 2. Records

### 2.1 Principle

An `effects` row is a **record**: an ordered list of effects, optional hooks, optional end effects. It is pure data
(ids, numbers, vocabulary tokens). One interpreter turns it into `fx.gd` calls and `events.gd` subscriptions; there is
no per-skill branch. A script is only for a true exception. Records and not scripts, because a `/mod` builder must
write skills a validator can check without running them, and because many skills share one mechanism.

### 2.2 Record shape and vocabulary

The row keys, effect and hook keys and value kinds are in `skill_validate.gd` (RECORD_KEYS, EFFECT_KEYS, HOOK_KEYS,
VALUE_KEYS). Every token a record may use (verbs and their arguments, events, gates, selectors, buff kinds,
conditions) is in `skill_vocab.json`. A `{"pair": n}` value is the
client table's scale, bonus or duration pair at the caster's rank: those numbers are read at run time and never enter
git. New vocabulary is a builder task (code), never a mod.

### 2.3 Rules the design keeps

The same rules for all sides: a record has no side selector; an exception carries a `source` token. No skill names or
description text in a record: the validator refuses any string that is not a vocabulary token. GDScript only for the
engine and the validator. Balance numbers stay in the table or carry a `source`.

### 2.4 Loader and interpreter

`skill_defs.gd` loads the rows (`res://skills/*.json`, then each enabled module's `skills.json`; a later row with the
same id replaces an earlier one) and checks each with `skill_validate.gd` as it is read. `SkillDefs.cast(id)` dispatches
on the run. `skill_run.gd` is the interpreter and `skill_eval.gd` resolves values, selectors and gates.

### 2.5 Module skills (/mod)

A module adds skills in `skills.json`, as `effects` rows. A module skill takes an id from 9000 up
(`skill_validate.gd CUSTOM_MIN`); client ids (0..3494) are never reused. It must carry `name` (1..40 characters),
`profession` (1..10), `energy_cost` (0..50) and `recharge_time` (0..60); the optional table keys are TABLE_KEYS. It has
no icon of its own. `Content.skill_name` and `Content.profession_skills` read custom rows through skill_defs. The example
is `docs/mod-examples/skills.json` (`--do=skilltest --ids=...` casts its skills through skill_run). Not verified (P2-1, 2026-10-22): the
skill UI and bar placement of a custom skill, and its custom rows in the layered core table against every consumer.

## 3. Static validator (author: skills are not tested one by one)

`skill_validate.gd` (run headless by `opengw skill validate` and `opengw check`; the module loader calls it too, so a
bad module record is refused before it runs) checks without client data:

1. **Parses:** valid JSON, ids unique, exactly one run per row.
2. **Shape:** required fields present, no unknown keys at any level.
3. **Vocabulary only:** every verb, argument (type and range), event, gate, buff kind and selector is in
   `skill_vocab.json`, and each selector is valid for its slot.
4. **No text:** every string is a vocabulary token. Numbers only as value kinds within the verb's range.
5. **Same rules for all sides:** the vocabulary has no side selector, so a side token is refused as unknown; `source`
   is a vocabulary token.
6. **Pairs:** `pair` is 1, 2 or 3 (not checked against the skill's own table).
7. **Hooks:** each needs `for` (a lifetime or `until_used`); at most `max_hooks`.
8. **Count:** `skillcheck: rows N (runs), scripts M, table-only K`.

Verb behaviour is proven where the verb is written, and per skill with `opengw skill test <id>` (the game's
`--do=skilltest`, three ranks). The leansuite runs `allskilltest`, `skill_derive` and `rulesdump`.
