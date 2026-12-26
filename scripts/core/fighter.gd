class_name Fighter
extends RefCounted
## Runtime battle copy of a player character or an enemy.
## Built by CharacterData.to_fighter() or Fighter.from_enemy(); mutated only by BattleEngine.

var id: String = ""
var enemy_id: String = ""
var display_name: String = ""
var team: int = 0
var is_player: bool = false
var level: int = 1
var class_id: String = ""
var spec_id: String = ""
var shape: String = "humanoid"
var color: Color = Color.WHITE
var is_boss: bool = false
## Called into the fight by a boss phase (0.45): the id of the boss that called it, "" for everyone else. Summoned foes
## give no rewards and flee when their summoner falls.
var summoned_by: String = ""
## Whether early-game difficulty ramping applies to this enemy (normal foes and early mini-bosses, not real bosses).
var early_ramp: bool = true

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
var weapon_stat: String = "iron"
var offhand_type: String = ""
## Ranged slot (0.34): its own basic attack, Shot, with a few shots per fight. "" = no ranged weapon.
var ranged_type: String = ""
var ranged_damage: float = 0.0
var ranged_stat: String = "tide"
var ranged_kind: String = "physical"
## A status the ranged weapon's shots apply: {status, duration, base, stat, scale} (the witch-bow's hex), or empty.
var ranged_on_hit: Dictionary = {}
var shots: int = 0
var shots_max: int = 0
## Flying foes (bats, wisps): melee attacks deal half damage to them; shots and spells hit in full.
var airborne := false
## Bosses with an enrage timer: from this round on they are Frenzied (+50% damage). 0 = never.
var enrage_round: int = 0

var skills: Array = []
var finisher: String = ""
## Aggregated talent modifiers (see CharacterData.talent_mods()).
var mods: Dictionary = {}

var cooldowns: Dictionary = {}
## Each status: { id, turns, stacks, magnitude, source }
var statuses: Array = []
var used_once: Dictionary = {}
var turns_taken: int = 0
## Damage taken (HP lost plus absorbed) since the start of this fighter's turn before last: [older, current].
## Wergeld (Berserker) heals a share of it.
var taken_log: Array = [0, 0]
var consumables: Dictionary = {}
var consumable_uses: int = 0
## How many consumables this fighter may use in one fight (more with a pocketed cloak).
var consumable_max: int = BattleEngine.MAX_CONSUMABLE_USES
## Pending wind-up: { skill, target, ctx } or empty.
var casting: Dictionary = {}

## Proc triggers this fighter can roll (classes.json "procs" entries unlocked at its level).
var procs: Array = []
## AI fighters: the move announced for their next turn (shown to the player), or "" while winding up.
var intent: String = ""

var ai_rules: Array = []
## Difficulty (Difficulty.apply): smart enemies look for kills, time their wind-ups and wait out your walls; careless
## ones (Story) sometimes pick a move at random.
var ai_smart := false
var ai_careless := 0.0
## Duel Hall duellists are heroes played by the AutoPilot with a personality (DuelHall.ai_choose): aggressive,
## turtle, burst, control or balanced. "" for ordinary enemies.
var ai_style := ""
var phases: Array = []
var phases_triggered: Dictionary = {}
## Extra damage taken by kind, e.g. {"holy": 0.25} for undead; a negative value is a resistance ({"physical": -0.2}).
var weaknesses: Dictionary = {}
## Debuffs that never take hold (0.50: stone shrugs off bleeding and poison), e.g. ["bleed", "poison"].
var immune_to: Array = []
## A helper summoned with "guard": while it stands, the one who called it takes GUARD_CUT less damage (0.50).
var guard := false
## A boss's breakable shell (0.50, a phase's "shield"): {"turns": n, "then": skill_id}. Break the shell before the
## countdown ends and the boss staggers; otherwise it drops the shell and uses `then`.
var shell: Dictionary = {}
## Look for humanoids (see ArtFigure); empty for creatures.
var appearance: Dictionary = {}
## Creature rig for the battle figure (assets/art/figures.json), e.g. "wolf"; "" = humanoid or by shape.
var rig: String = ""
## 0.68 Chapter 2 bosses.
## The hero's story flags (from CharacterData.flags), so a boss can know what you chose (Zark's friend request).
var flags: Dictionary = {}
## 0.69 earned intent. On a foe: whether the hero can read its next move (set by BattleEngine at start/summon).
## On the hero: `sees_all` (Story difficulty, or a fighter built without a character) and `known_foes`, the enemy
## ids whose habits the hero has learned in the Bestiary.
var habits_known := true
var sees_all := true
var known_foes: Dictionary = {}
## Helpers a boss brings into the fight from the start: [{enemy, level, power, guard}] (an enemy's "escort").
var escort: Array = []
## "Alle hören mit" (a phase's "listen"): after each of its turns the boss listens for the move you used on it last;
## use that move again next turn and it is turned back on you with `counter_skill`.
var listens := false
## 0.70: listens from the start if the hero has this story flag (enemies.json "listens_if_flag").
var listens_if_flag: String = ""
## 0.71: ash-born (enemies.json "ashen"): its blows are softened by a hero's "ash_ward" mod (the Moss-Ward).
var ashen := false
var counter_skill: String = ""
var heard_skill: String = ""
## The last move this fighter used on an enemy (what a listening boss hears).
var last_used: String = ""
## Said instead of "X is defeated!" (Zark steps into his mirror).
var defeat_text: String = ""
## 0.73 Zugzwang (enemies.json "zugzwang": {at, bite, text, tries[], move, board, losing}): this boss cannot be brought below
## `at` of its health by force. There it stands and waits (`cornered`), turning back whatever is aimed at it, until its
## opponent makes a quiet move (Defend, a potion). Then it has to move itself, and every move it has loses.
var zugzwang: Dictionary = {}
var cornered := false
## How many moves it has turned back since (each brings a plainer hint), and whether the last one was a quiet move.
var cornered_tries := 0
var quiet_heard := false
## Statuses it starts the fight with: [{status, duration, magnitude}] (the Feuermann's ember aura).
var start_statuses: Array = []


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


## Damage taken over the last two of your turns (see taken_log).
func recent_taken() -> int:
	var total := 0
	for v in taken_log:
		total += int(v)
	return total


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


## Sum of a numeric field over this fighter's statuses of `kind` (e.g. crit from "crit_mod" buffs).
func status_sum(kind: String, field: String) -> float:
	var db := GameDB.get_db()
	var total := 0.0
	for s in statuses:
		var def: Dictionary = db.get_status(s["id"])
		if kind == "" or def.get("kind", "") == kind:
			total += float(def.get(field, 0.0))
	return total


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


## A skill that turns into another with enough charges (Righteous Strike becomes Verdict at 3 Holy Power).
func resolve_skill(skill_id: String) -> String:
	var b: Dictionary = GameDB.get_db().get_skill(skill_id).get("becomes", {})
	if not b.is_empty() and charges >= int(b.get("at_charges", 99)):
		for alt: String in b.get("prefer", []):   # a spec's own spender replaces the default (Donar: Thunder Verdict)
			if skills.has(alt):
				return alt
		return String(b["skill"])
	return skill_id


## A spender that a known skill turns into (see resolve_skill) gets no button of its own.
func _is_turn_target(sid: String) -> bool:
	for k: String in skills:
		var b: Dictionary = GameDB.get_db().get_skill(k).get("becomes", {})
		if (b.get("prefer", []) as Array).has(sid):
			return true
	return false


func cooldown_left(skill_id: String) -> int:
	return int(cooldowns.get(skill_id, 0))


## All actions this fighter could pick: skills plus the finisher.
func action_ids() -> Array:
	var out: Array = skills.filter(func(k: String) -> bool: return not _is_turn_target(k))
	if finisher != "" and not out.has(finisher):
		out.append(finisher)
	return out


## Per-level scaling used when an enemy is fought above or below its authored level.
const LEVEL_HP_SCALE := 0.12
const LEVEL_STAT_SCALE := 0.08


static func from_enemy(def: Dictionary, p_team: int, fighter_id: String, at_level: int = 0) -> Fighter:
	var base_level := int(def.get("level", 1))
	var lvl := at_level if at_level > 0 else base_level
	var d := float(lvl - base_level)
	var hp_mult := maxf(0.4, 1.0 + LEVEL_HP_SCALE * d)
	var stat_mult := maxf(0.5, 1.0 + LEVEL_STAT_SCALE * d)
	var f := Fighter.new()
	f.id = fighter_id
	f.enemy_id = String(def.get("id", ""))
	f.display_name = def.get("name", "Enemy")
	f.team = p_team
	f.is_player = false
	f.level = lvl
	f.shape = def.get("shape", "humanoid")
	f.color = Color(def.get("color", "#999999"))
	f.is_boss = bool(def.get("boss", false))
	f.early_ramp = bool(def.get("early_ramp", not f.is_boss))
	f.rig = def.get("rig", "")
	f.stats = {"crit": 0.0, "block": 0.0, "deflect": 0.0}
	for k in ["iron", "tide", "flame", "salt", "armor", "ward"]:
		f.stats[k] = roundf(float(def.get(k, 5 if k in ["iron", "tide", "flame", "salt"] else 0)) * stat_mult)
	f.max_hp = int(round(float(def.get("hp", 100)) * hp_mult))
	f.hp = f.max_hp
	var res: Dictionary = def.get("resource", {})
	f.resource_type = "energy"
	f.resource_name = res.get("name", "Energy")
	f.resource_max = float(res.get("max", 50))
	f.resource = float(res.get("start", f.resource_max))
	f.resource_regen = float(res.get("regen", 10))
	f.defend_gain = 10.0
	var weapon: Dictionary = def.get("weapon", {})
	f.weapon_damage = float(weapon.get("damage", 5)) * stat_mult
	f.weapon_stat = weapon.get("stat", "iron")
	f.skills = (def.get("skills", ["strike"]) as Array).duplicate()
	f.ai_rules = (def.get("ai", []) as Array).duplicate(true)
	f.phases = (def.get("phases", []) as Array).duplicate(true)
	f.weaknesses = (def.get("weak_to", {}) as Dictionary).duplicate()
	f.immune_to = (def.get("immune_to", []) as Array).duplicate()
	f.airborne = bool(def.get("airborne", false))
	f.enrage_round = int(def.get("enrage_round", 0))
	f.escort = (def.get("escort", []) as Array).duplicate(true)
	f.counter_skill = String(def.get("counter_skill", ""))
	f.listens_if_flag = String(def.get("listens_if_flag", ""))
	f.ashen = bool(def.get("ashen", false))
	f.defeat_text = String(def.get("defeat_text", ""))
	f.zugzwang = (def.get("zugzwang", {}) as Dictionary).duplicate(true)
	f.start_statuses = (def.get("start_statuses", []) as Array).duplicate(true)
	f.appearance = (def.get("appearance", {}) as Dictionary).duplicate(true)
	if not f.appearance.is_empty():
		# Gear finery follows the foe's level unless the look says otherwise (see ArtFigure.gear_tier()).
		var lv := int(def.get("level", 1))
		for k: String in ["tier", "main_tier", "off_tier"]:
			if not f.appearance.has(k):
				f.appearance[k] = 2 if lv >= 8 else (1 if lv >= 4 else 0)
	return f


## Dungeon minions (every foe in a room after the first): lighter, so a pack is a fight, not three.
const MINION_HP := 0.6
const MINION_DAMAGE := 0.75


func make_minion() -> void:
	max_hp = maxi(1, int(round(max_hp * MINION_HP)))
	hp = max_hp
	weapon_damage *= MINION_DAMAGE
	stats["iron"] = roundf(float(stats.get("iron", 0)) * MINION_DAMAGE)
	stats["flame"] = roundf(float(stats.get("flame", 0)) * MINION_DAMAGE)


## XP and credits for beating `def` at `at_level` (scaled like the stats).
static func scaled_rewards(def: Dictionary, at_level: int) -> Dictionary:
	var d := float(at_level - int(def.get("level", 1))) if at_level > 0 else 0.0
	var mult := maxf(0.4, 1.0 + 0.25 * d)
	return {"xp": int(round(float(def.get("xp", 0)) * mult)), "credits": int(round(float(def.get("credits", 0)) * mult))}
