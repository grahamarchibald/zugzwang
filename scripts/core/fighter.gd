class_name Fighter
extends RefCounted
## Runtime battle copy of a player character or an enemy.
## Built by CharacterData.to_fighter() or Fighter.from_enemy(); mutated only by BattleEngine.

var id: String = ""
var display_name: String = ""
var team: int = 0
var is_player: bool = false
var level: int = 1
var class_id: String = ""
var shape: String = "humanoid"
var color: Color = Color.WHITE
var is_boss: bool = false

## Base values before status effects: might, finesse, arcana, focus, armor, ward, crit, block, deflect.
var stats: Dictionary = {}
var max_hp: int = 1
var hp: int = 1

var resource_type: String = "energy"
var resource_name: String = "Energy"
var resource: float = 0.0
var resource_max: float = 0.0
var resource_regen: float = 0.0
var rage_on_hit: float = 0.0
var rage_taken_pct: float = 0.0
var rage_taken_cap: float = 0.0
var defend_gain: float = 0.0

var charges: int = 0
var charges_max: int = 0
var charges_name: String = ""

var uses_momentum: bool = false
var momentum: float = 0.0

var weapon_damage: float = 3.0
var weapon_stat: String = "might"
var offhand_type: String = ""

var skills: Array = []
var finisher: String = ""
## Aggregated talent modifiers (see CharacterData.talent_mods()).
var mods: Dictionary = {}

var cooldowns: Dictionary = {}
## Each status: { id, turns, stacks, magnitude, source }
var statuses: Array = []
var used_once: Dictionary = {}
var turns_taken: int = 0
var consumables: Dictionary = {}
var consumable_uses: int = 0
## Pending wind-up: { skill, target, ctx } or empty.
var casting: Dictionary = {}

var ai_rules: Array = []
var phases: Array = []
var phases_triggered: Dictionary = {}


func is_alive() -> bool:
	return hp > 0


func hp_frac() -> float:
	return float(hp) / float(maxi(max_hp, 1))


func resource_frac() -> float:
	return resource / resource_max if resource_max > 0.0 else 0.0


## Effective stat including status modifiers (Battle Shout, Chill, ...).
func get_stat(stat_name: String) -> float:
	var value: float = float(stats.get(stat_name, 0.0))
	var pct := 0.0
	var db := GameDB.get_db()
	for s in statuses:
		var def: Dictionary = db.get_status(s["id"])
		if def.get("kind", "") == "stat_mod" and def.get("stat", "") == stat_name:
			value += float(def.get("per_stack", 0.0)) * int(s["stacks"])
			pct += float(def.get("pct", 0.0))
	return maxf(value * (1.0 + pct), 0.0)


func has_status(status_id: String) -> bool:
	return not get_status(status_id).is_empty()


func get_status(status_id: String) -> Dictionary:
	for s in statuses:
		if s["id"] == status_id:
			return s
	return {}


func has_status_kind(kind: String) -> bool:
	return not statuses_of_kind(kind).is_empty()


func statuses_of_kind(kind: String) -> Array:
	var db := GameDB.get_db()
	var out: Array = []
	for s in statuses:
		if db.get_status(s["id"]).get("kind", "") == kind:
			out.append(s)
	return out


func remove_status(status_id: String) -> void:
	statuses = statuses.filter(func(s): return s["id"] != status_id)


## Flat talent modifier, or a keyed one when `key` is given (e.g. mod("skill_damage_pct", "rend")).
func mod(mod_type: String, key: String = "") -> float:
	if key == "":
		var v: Variant = mods.get(mod_type, 0.0)
		return float(v) if (v is float or v is int) else 0.0
	var d: Variant = mods.get(mod_type, {})
	if d is Dictionary:
		return float(d.get(key, 0.0))
	return 0.0


func cooldown_left(skill_id: String) -> int:
	return int(cooldowns.get(skill_id, 0))


## All actions this fighter could pick: skills plus the finisher.
func action_ids() -> Array:
	var out: Array = skills.duplicate()
	if finisher != "" and not out.has(finisher):
		out.append(finisher)
	return out


static func from_enemy(def: Dictionary, p_team: int, fighter_id: String) -> Fighter:
	var f := Fighter.new()
	f.id = fighter_id
	f.display_name = def.get("name", "Enemy")
	f.team = p_team
	f.is_player = false
	f.level = int(def.get("level", 1))
	f.shape = def.get("shape", "humanoid")
	f.color = Color(def.get("color", "#999999"))
	f.is_boss = bool(def.get("boss", false))
	f.stats = {
		"might": float(def.get("might", 5)),
		"finesse": float(def.get("finesse", 5)),
		"arcana": float(def.get("arcana", 5)),
		"focus": float(def.get("focus", 5)),
		"armor": float(def.get("armor", 0)),
		"ward": float(def.get("ward", 0)),
		"crit": 0.0, "block": 0.0, "deflect": 0.0,
	}
	f.max_hp = int(def.get("hp", 100))
	f.hp = f.max_hp
	var res: Dictionary = def.get("resource", {})
	f.resource_type = "energy"
	f.resource_name = res.get("name", "Energy")
	f.resource_max = float(res.get("max", 50))
	f.resource = float(res.get("start", f.resource_max))
	f.resource_regen = float(res.get("regen", 10))
	f.defend_gain = 10.0
	var weapon: Dictionary = def.get("weapon", {})
	f.weapon_damage = float(weapon.get("damage", 5))
	f.weapon_stat = weapon.get("stat", "might")
	f.skills = (def.get("skills", ["strike"]) as Array).duplicate()
	f.ai_rules = (def.get("ai", []) as Array).duplicate(true)
	f.phases = (def.get("phases", []) as Array).duplicate(true)
	return f
