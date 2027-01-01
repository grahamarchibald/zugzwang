class_name BattleEngine
extends RefCounted
## Turn-based battle rules. Pure logic: no nodes, no rendering.
##
## Usage (see scenes/battle.gd or tests/sim_balance.gd):
##   var engine := BattleEngine.new([player_fighter, enemy_fighter], seed)
##   events = engine.start()
##   while not engine.over:
##       events = engine.advance()          # next fighter's start-of-turn; sets engine.awaiting if they must act
##       if engine.awaiting: events = engine.act(skill_id) or engine.ai_act()
## Every call returns an Array of event Dictionaries ({type, text, ...}) for the UI to play back.

const CRIT_MULT := 1.5
const BLOCK_MULT := 0.5
const DEFLECT_MULT := 0.5
## Defend (Abwehr): half damage until your next turn, about a third of your resource back, and Riposte.
const DEFEND_REDUCTION := 0.5
const CHANCE_CAP := 35.0
const CRIT_CAP := 40.0
const MOMENTUM_ON_HIT := 8.0
const MOMENTUM_ON_CRIT := 4.0
const MOMENTUM_ON_TAKEN := 5.0
const MAX_CONSUMABLE_USES := 2
## An enemy's planned move is flagged "heavy" when it is expected to take this share of the target's max HP.
const HEAVY_INTENT_FRAC := 0.2
## The Berserker's overheal absorb (statuses from data/specs.json) and its cap as a share of max HP.
const BLOOD_SHIELD := "blood_shield"
const BLOOD_SHIELD_CAP := 0.25
## Ranged slot: the first shot of a fight is an opening volley (+25%); melee attacks on airborne foes deal half.
const OPENING_VOLLEY := 0.25
const AIRBORNE_MELEE := 0.5
## Constitution 30 (Second Wind): once a fight, dropping below this share of HP raises a shield.
## 0.50 boss mechanics: a guard's damage cut on its lord, and the breakable shell's status id.
const GUARD_CUT := 0.6
const SHELL_STATUS := "iron_shell"
const SALT_CRUST_AT := 0.35
## Direct-attack miss chance in % by level gap (target_level - attacker_level), plus resource refund share on a miss.
const MISS_TABLE := {
	"base": 3.0,
	"above": 3.0,
	"below": 1.0,
	"min": 1.0,
	"max": 25.0,
	"refund": 0.5,
}

var db: GameDB
var fighters: Array = []
var rng := RandomNumberGenerator.new()
var round_num: int = 0
var turn_queue: Array = []
var awaiting: Fighter = null
var over: bool = false
var winner_team: int = -1
var _events: Array = []
## While planning an AI fighter's next move, can_use() looks one turn ahead for it
## (cooldowns one tick lower, one turn of resource regen added).
var _lookahead: Fighter = null
## How summoned foes are toughened (0.45): the battle's difficulty id ("" = raw numbers) and whether it is a dungeon.
var difficulty_id: String = ""
var in_dungeon: bool = false
## At most this many foes on a side, summoned ones included (the battle screen has room for three).
const MAX_FOES := 3


func _init(p_fighters: Array, seed_value: int = 0) -> void:
	db = GameDB.get_db()
	fighters = p_fighters
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.seed = randi()  # from the global generator: random in play, fixed per test


# --------------------------------------------------------------------------- public API

func _invalid_fighters_reason() -> String:
	if fighters.size() < 2:
		return "BattleEngine: missing fighter (need at least 2, got %d)." % fighters.size()
	var teams: Dictionary = {}
	for i: int in fighters.size():
		var entry: Variant = fighters[i]
		if entry == null or not (entry is Fighter):
			return "BattleEngine: fighter %d is missing." % i
		if (entry as Fighter).is_alive():
			teams[(entry as Fighter).team] = true
	if teams.size() < 2:
		return "BattleEngine: battle needs two living opposing sides."
	return ""


func _abort_battle(reason: String) -> void:
	push_error(reason)
	over = true
	awaiting = null
	turn_queue.clear()
	winner_team = -1
	_emit({"type": "battle_end", "winner_team": -1, "error": reason, "text": reason})


func start() -> Array:
	_events = []
	var bad := _invalid_fighters_reason()
	if bad != "":
		_abort_battle(bad)
		return _flush()
	var names: Array = []
	for f: Fighter in fighters:
		names.append(f.display_name)
	_emit({"type": "battle_start", "text": "The battle begins: %s." % " vs ".join(names)})
	for f: Fighter in fighters.duplicate():
		if f.mod("start_resource") > 0.0:   # Simmering Rage (keystone)
			f.resource = minf(f.resource_max, f.resource + f.mod("start_resource"))
		for st: Dictionary in f.start_statuses:   # 0.68: the Feuermann walks in burning
			add_status(f, String(st.get("status", "")), int(st.get("duration", 99)), float(st.get("magnitude", 0.0)), f, 1, false)
		for call: Dictionary in f.escort:   # 0.68: a boss brings its helpers (Zark's singers)
			_summon_call(f, call)
		_read_habits(f)
		_knows_you(f)
		_plan_intent(f)
	return _flush()


## Moves to the next fighter and runs their start-of-turn. Afterwards either:
## - `awaiting` is set: that fighter must choose an action (player input, or call ai_act()), or
## - the turn was consumed automatically (stunned / wind-up resolved / died to a DoT), or
## - the battle is over.
## While a fighter is still to act (after a free action such as Shield Wall) it does nothing: they act first.
func advance() -> Array:
	_events = []
	if awaiting != null and awaiting.is_alive() and not over:
		return _flush()
	awaiting = null
	if over:
		return _flush()
	for i: int in fighters.size():
		var entry: Variant = fighters[i]
		if entry == null or not (entry is Fighter):
			_abort_battle("BattleEngine: fighter %d is missing." % i)
			return _flush()
	_check_end()
	if over:
		return _flush()
	var steps := 0
	var max_steps := maxi(8, fighters.size() * 2 + 4)
	while not over and steps < max_steps:
		steps += 1
		if turn_queue.is_empty():
			_new_round()
			if turn_queue.is_empty():
				_check_end()
				if not over:
					_abort_battle("BattleEngine: no living fighters able to act.")
				break
		var actor: Fighter = turn_queue.pop_front()
		if actor == null or not actor.is_alive():
			continue
		var can_act := _start_turn(actor)
		if over or not actor.is_alive():
			break
		if actor.cornered:   # 0.73: it waits for your move, or has to make its own
			_cornered_turn(actor)
			_end_turn(actor)
			break
		if not can_act:
			if actor.listens and actor.heard_skill != "":
				actor.heard_skill = ""   # stunned: it hears nothing this turn
				_emit({"type": "read", "actor": actor.id, "skill": "", "text": "%s is dazed and hears nothing." % actor.display_name})
			_end_turn(actor, false)
			break
		if not actor.casting.is_empty():
			_resolve_cast(actor)
			_end_turn(actor)
			break
		awaiting = actor
		break
	return _flush()


## The awaiting fighter performs `skill_id` against `target_id` (default: first living opponent).
func act(skill_id: String, target_id: String = "") -> Array:
	_events = []
	var actor := awaiting
	if actor == null or over:
		return _flush()
	skill_id = actor.resolve_skill(skill_id)   # Righteous Strike at 3 Holy Power is Verdict
	var check := can_use(actor, skill_id)
	if not check["ok"]:
		push_warning("%s cannot use %s: %s" % [actor.display_name, skill_id, check["reason"]])
		return _flush()
	var skill := db.get_skill(skill_id)
	var target := _pick_target(actor, skill, target_id)
	awaiting = null
	var hostile: bool = target != actor and target.team != actor.team and skill.get("target", "enemy") == "enemy"
	if hostile and target.cornered:   # 0.73: nothing aimed at a cornered boss works; the move costs only the turn
		_turned_back(actor, skill, target)
		_end_turn(actor)
		return _flush()
	if not hostile and not skill.get("free_action", false):
		for f: Fighter in opponents_of(actor):
			f.quiet_heard = f.cornered
	var heard := _heard(actor, skill_id, skill, target)
	if hostile:
		actor.last_used = skill_id if target.listens else ""   # what a listening boss hears: moves used on him (0.68)
	if not actor.shell.is_empty() and skill_id == String(actor.shell["then"]) and int(actor.shell["turns"]) <= 0:
		actor.shell = {}
		actor.remove_status(SHELL_STATUS)
		_emit({"type": "phase", "target": actor.id, "text": "%s sheds its shell!" % actor.display_name})

	var ctx := _pay_cost(actor, skill)
	var cd := maxi(0, int(skill.get("cooldown", 0)) + int(actor.mod("skill_cooldown", skill_id)))
	if cd > 0:
		actor.cooldowns[skill_id] = cd + 1  # +1 because cooldowns tick at the start of the owner's next turn
	if skill.get("once_per_fight", false):
		actor.used_once[skill_id] = true

	if heard:
		_counter(actor, skill, target)
	elif skill.get("wind_up", false):
		actor.casting = {"skill": skill_id, "target": target.id, "ctx": ctx}
		_emit({"type": "cast_start", "actor": actor.id, "target": target.id, "skill": skill_id,
			"text": "%s begins %s! (%s)" % [actor.display_name, skill.get("name", skill_id), skill.get("desc", "")]})
	else:
		_execute(actor, skill, target, ctx)
	# Free actions (class defensives) do not use the turn: the same fighter acts again.
	if skill.get("free_action", false) and not skill.get("wind_up", false) and not over and actor.is_alive():
		_check_end()
		if not over:
			awaiting = actor
			return _flush()
	_end_turn(actor)
	return _flush()


## Lets the built-in AI act for the awaiting fighter: it follows its announced intent when it still can.
func ai_act() -> Array:
	if awaiting == null:
		return []
	var f := awaiting
	var sid := f.intent
	if sid == "" or not can_use(f, sid)["ok"]:
		sid = EnemyAI.choose(self, f)
	f.intent = ""
	return act(sid)


## Active proc (a buff of kind "proc") that empowers `skill_id` for `actor`, as its status definition; empty if none.
func proc_for(actor: Fighter, skill_id: String) -> Dictionary:
	for s in actor.statuses:
		var def := db.get_status(s["id"])
		if def.get("kind", "") == "proc" and skill_id in def.get("skills", []):
			return def
	return {}


## Returns { ok: bool, reason: String } describing whether `actor` may use `skill_id` right now.
func can_use(actor: Fighter, skill_id: String) -> Dictionary:
	skill_id = actor.resolve_skill(skill_id)
	var skill := db.get_skill(skill_id)
	if skill.is_empty():
		return _no("Unknown skill")
	if not actor.is_alive():
		return _no("Defeated")
	var proc := proc_for(actor, skill_id)
	var ahead := _lookahead == actor
	var cd := actor.cooldown_left(skill_id) - (1 if ahead else 0)
	if cd > 0 and not proc.get("reset_cooldown", false):
		return _no("Cooldown: %d turn%s" % [cd, "" if cd == 1 else "s"])
	if skill.get("once_per_fight", false) and actor.used_once.has(skill_id):
		return _no("Once per fight")
	if skill.get("first_turn_only", false) and actor.turns_taken > 0:
		return _no("Opening move only")
	if "spell" in skill.get("tags", []) and actor.has_status_kind("silence"):
		return _no("Silenced")
	var cost: Dictionary = skill.get("cost", {})
	if cost.has("resource"):
		var need := resource_cost(actor, skill)
		var have := actor.resource
		if ahead:
			have = minf(actor.resource_max, have + actor.resource_regen + actor.mod("resource_regen"))
		if have + 0.001 < need:
			return _no("Needs %d %s" % [int(need), actor.resource_name])
	if cost.has("charges") and not proc.has("as_charges"):
		var min_c := int(cost.get("min_charges", 1)) if cost["charges"] is String else int(cost["charges"])
		if actor.charges < min_c:
			return _no("Needs %d %s" % [min_c, actor.charges_name])
	if skill.has("momentum_cost") and actor.momentum + 0.001 < float(skill["momentum_cost"]):
		return _no("Momentum %d/%d" % [int(actor.momentum), int(skill["momentum_cost"])])
	if skill.has("consumable"):
		if int(actor.consumables.get(skill["consumable"], 0)) <= 0:
			return _no("None left")
		if actor.consumable_uses >= actor.consumable_max:
			return _no("Max %d items per fight" % actor.consumable_max)
	var req: Dictionary = skill.get("requires", {})
	if req.has("target_hp_below") and not proc.get("ignore_requires", false):
		var t := first_opponent(actor)
		if t == null or t.hp_frac() >= float(req["target_hp_below"]):
			return _no("Target must be below %d%% HP" % int(float(req["target_hp_below"]) * 100))
	if req.has("offhand") and actor.offhand_type != req["offhand"]:
		return _no("Requires a %s" % req["offhand"])
	if req.get("ranged", false) and actor.ranged_type == "":
		return _no("No ranged weapon")
	if cost.has("shots") and actor.shots < int(cost["shots"]):
		return _no("No shots left")
	return {"ok": true, "reason": ""}


func resource_cost(actor: Fighter, skill: Dictionary) -> float:
	var cost: Dictionary = skill.get("cost", {})
	if not cost.has("resource"):
		return 0.0
	if _is_empowered(actor, skill) or proc_for(actor, skill.get("id", "")).get("free", false):
		return 0.0
	return maxf(0.0, float(cost["resource"]) + actor.mod("skill_cost", skill.get("id", "")))


func get_fighter(fid: String) -> Fighter:
	for f: Variant in fighters:
		if f is Fighter and (f as Fighter).id == fid:
			return f as Fighter
	return null


func opponents_of(f: Fighter) -> Array:
	if f == null:
		return []
	return fighters.filter(func(o: Variant) -> bool: return o is Fighter and (o as Fighter).team != f.team and (o as Fighter).is_alive())


func first_opponent(f: Fighter) -> Fighter:
	var opp := opponents_of(f)
	return opp[0] if not opp.is_empty() else null


## Expected (average, non-crit, unblocked) damage of a skill: used by the AI and the AutoPilot.
func estimate_damage(actor: Fighter, target: Fighter, skill_id: String) -> float:
	skill_id = actor.resolve_skill(skill_id)
	var skill := db.get_skill(skill_id)
	if target == null or skill.is_empty():
		return 0.0
	var total := 0.0
	for eff in skill.get("effects", []):
		if not effect_applies(actor, eff, target):
			continue
		if eff.get("type", "") == "damage":
			var raw := _raw_damage(actor, eff, skill, {"charges_spent": maxi(actor.charges, 1)}, target)
			total += _mitigate(raw, damage_kind(actor, eff), target, _pierce(actor, eff)) * int(eff.get("hits", 1))
		elif eff.get("type", "") == "apply_status":
			var sdef := db.get_status(eff.get("status", ""))
			if sdef.get("kind", "") == "dot":
				total += _status_magnitude(actor, eff, skill) * int(eff.get("duration", 1)) * float(eff.get("chance", 1.0)) * 0.8
	if skill.get("wind_up", false):
		total *= 0.5
	return total


## Expected healing of a skill on its user, for display: the part that will really land, never past full health.
func estimate_heal(actor: Fighter, skill_id: String) -> int:
	var skill := db.get_skill(actor.resolve_skill(skill_id))
	var total := 0.0
	for eff: Dictionary in skill.get("effects", []):
		if eff.get("type", "") == "heal":
			total += _raw_heal(actor, actor, eff, skill, {"charges_spent": maxi(actor.charges, 1)})
	return mini(roundi(total * (1.0 + actor.mod("heal_taken_pct"))), actor.max_hp - actor.hp)


# --------------------------------------------------------------------------- turn flow

func _new_round() -> void:
	round_num += 1
	var alive := fighters.filter(func(f: Variant) -> bool: return f is Fighter and (f as Fighter).is_alive())
	alive.sort_custom(func(a, b):
		var fa: float = a.get_stat("tide") + a.mod("initiative") + (1000.0 if round_num == 1 and a.mod("first_wave") > 0.0 else 0.0)
		var fb: float = b.get_stat("tide") + b.mod("initiative") + (1000.0 if round_num == 1 and b.mod("first_wave") > 0.0 else 0.0)
		if is_equal_approx(fa, fb):
			return a.team < b.team
		return fa > fb)
	turn_queue = alive
	_emit({"type": "round_start", "round": round_num, "text": "— Round %d —" % round_num})
	for f: Fighter in alive:
		if f.enrage_round > 0 and round_num == f.enrage_round:
			add_status(f, "frenzied", 99, 0.0, f, 1, false)
			_emit({"type": "phase", "target": f.id, "text": "%s is frenzied! The fight has dragged on: +50%% damage." % f.display_name})


## Returns true if the actor may act this turn.
func _start_turn(actor: Fighter) -> bool:
	_emit({"type": "turn_start", "actor": actor.id, "text": ""})
	actor.taken_log = [int(actor.taken_log[-1]), 0]
	var regen := actor.resource_regen + actor.mod("resource_regen")
	if regen > 0.0:
		_gain_resource(actor, regen, false)
	for k in actor.cooldowns.keys():
		actor.cooldowns[k] = maxi(0, int(actor.cooldowns[k]) - 1)

	# Damage over time.
	for s in actor.statuses.duplicate():
		var def := db.get_status(s["id"])
		if def.get("kind", "") != "dot":
			continue
		# Constitution hardens you against poison, bleeding and burns: -1% per 1.5 Constitution, at most -30%.
		var salt_resist := clampf(actor.get_stat("salt") / 150.0, 0.0, 0.3) + actor.mod("dot_resist")
		var src := get_fighter(s.get("source", ""))
		# Walpurgisnacht and the like: the source's DoTs burn harder while it lasts.
		var amp := 1.0 + (src.status_sum("dot_amp", "pct") if src != null else 0.0)
		var amount := int(round(float(s["magnitude"]) * int(s["stacks"]) * (1.0 - salt_resist) * amp))
		var lost := _apply_damage(src, actor, amount, def.get("damage_kind", "physical"),
			{"source_name": def.get("name", s["id"]), "dot": true, "status": s["id"]})
		# Draining DoTs (and the Root-witch's mastery) heal their source.
		if src != null and src != actor and src.is_alive() and lost > 0:
			var drain := float(def.get("drain", 0.0)) + src.mod("dot_drain")
			if drain > 0.0:
				_heal(src, src, int(round(lost * drain)), {"source_name": def.get("name", s["id"])})
		if not actor.is_alive():
			return false

	var skip_id := ""
	var skip_status := ""
	for s in actor.statuses:
		if db.get_status(s["id"]).get("kind", "") == "skip":
			skip_id = String(s["id"])
			skip_status = String(db.get_status(s["id"]).get("name", s["id"]))
	if skip_status != "":
		_emit({"type": "skip", "actor": actor.id, "status": skip_id,
			"text": "%s is %s and loses the turn!" % [actor.display_name, skip_status.to_lower()]})

	# Durations tick down.
	for s in actor.statuses:
		s["turns"] = int(s["turns"]) - 1
		if int(s["turns"]) <= 0:
			_emit({"type": "status_expired", "target": actor.id, "status": s["id"],
				"text": "%s: %s fades." % [actor.display_name, db.get_status(s["id"]).get("name", s["id"])]})
	actor.statuses = actor.statuses.filter(func(s): return int(s["turns"]) > 0)
	return skip_status == ""


func _end_turn(actor: Fighter, acted: bool = true) -> void:
	actor.turns_taken += 1
	awaiting = null
	_check_end()
	if acted and actor.listens and actor.is_alive() and not actor.cornered and not over:
		_listen(actor)
	if not actor.shell.is_empty() and actor.is_alive() and not over:
		actor.shell["turns"] = int(actor.shell["turns"]) - 1
		if int(actor.shell["turns"]) <= 0 and String(actor.shell["then"]) != "":
			actor.intent = String(actor.shell["then"])
			var target := first_opponent(actor)
			var est := estimate_damage(actor, target, actor.intent)
			_emit({"type": "intent", "actor": actor.id, "skill": actor.intent, "heavy": true, "estimate": int(round(est)), "text": ""})
			return
	if actor.intent == "" or not _usable_next_turn(actor, actor.intent):
		_plan_intent(actor)


## AI fighters announce their next move (shown to the player as an intent) and then follow it. Duellists (heroes
## with an ai_style) do not telegraph: they choose when their turn comes, as you do.
func _plan_intent(f: Fighter) -> void:
	if f.is_player or over or not f.is_alive() or f.cornered:
		return
	if f.ai_style != "":
		f.intent = ""
		return
	if not f.casting.is_empty():
		f.intent = ""
		return
	_lookahead = f
	var sid := EnemyAI.choose(self, f)
	_lookahead = null
	f.intent = sid
	var target := first_opponent(f)
	var skill := db.get_skill(sid)
	var est := estimate_damage(f, target, sid) * (2.0 if skill.get("wind_up", false) else 1.0)
	var heavy := target != null and est >= HEAVY_INTENT_FRAC * target.max_hp
	_emit({"type": "intent", "actor": f.id, "skill": sid, "heavy": heavy, "estimate": int(round(est)), "text": ""})


func _usable_next_turn(f: Fighter, sid: String) -> bool:
	_lookahead = f
	var ok: bool = can_use(f, sid)["ok"]
	_lookahead = null
	return ok


func _resolve_cast(actor: Fighter) -> void:
	var cast := actor.casting
	actor.casting = {}
	var skill := db.get_skill(cast["skill"])
	var target := get_fighter(cast["target"])
	if target == null or not target.is_alive():
		target = first_opponent(actor)
	if target == null:
		return
	if target.cornered and target.team != actor.team and skill.get("target", "enemy") == "enemy":
		_turned_back(actor, skill, target)
		return
	_execute(actor, skill, target, cast.get("ctx", {}))


func _check_end() -> void:
	if over:
		return
	var teams_alive := {}
	for f: Variant in fighters:
		if f is Fighter and (f as Fighter).is_alive():
			teams_alive[(f as Fighter).team] = true
	if teams_alive.size() <= 1:
		over = true
		awaiting = null
		winner_team = teams_alive.keys()[0] if teams_alive.size() == 1 else -1
		var player_won := winner_team == 0
		_emit({"type": "battle_end", "winner_team": winner_team,
			"text": "Victory!" if player_won else "Defeat..."})


# --------------------------------------------------------------------------- action resolution

func _pick_target(actor: Fighter, skill: Dictionary, target_id: String) -> Fighter:
	if skill.get("target", "enemy") == "self":
		return actor
	if target_id != "":
		var t := get_fighter(target_id)
		if t != null and t.is_alive():
			return t
	var opp := first_opponent(actor)
	return opp if opp != null else actor


func _pay_cost(actor: Fighter, skill: Dictionary) -> Dictionary:
	var ctx := {"charges_spent": 0, "resource_spent": 0.0, "empower": 1.0}
	var proc := proc_for(actor, skill.get("id", ""))
	var cost: Dictionary = skill.get("cost", {})
	if cost.has("resource"):
		var before := actor.resource
		actor.resource = maxf(0.0, actor.resource - resource_cost(actor, skill))
		ctx["resource_spent"] = before - actor.resource
	if cost.has("charges") and proc.has("as_charges"):
		ctx["charges_spent"] = int(proc["as_charges"])
	elif cost.has("charges"):
		var spend := actor.charges if cost["charges"] is String else int(cost["charges"])
		actor.charges -= spend
		ctx["charges_spent"] = spend
	if skill.has("momentum_cost"):
		actor.momentum = maxf(0.0, actor.momentum - float(skill["momentum_cost"]))
	if cost.has("shots"):
		actor.shots = maxi(0, actor.shots - int(cost["shots"]))
	if skill.has("consumable"):
		var item_id: String = skill["consumable"]
		actor.consumables[item_id] = int(actor.consumables.get(item_id, 0)) - 1
		actor.consumable_uses += 1
	if _is_empowered(actor, skill):
		var st := actor.get_status("arcane_surge")
		ctx["empower"] = 1.0 + float(db.get_status("arcane_surge").get("pct", 0.5))
		st["stacks"] = int(st["stacks"]) - 1
		if int(st["stacks"]) <= 0:
			actor.remove_status("arcane_surge")
	if not proc.is_empty():
		ctx["empower"] = float(ctx["empower"]) * (1.0 + float(proc.get("damage_pct", 0.0)))
		ctx["proc"] = proc.get("name", "")
		actor.remove_status(proc["id"])
	return ctx


func _is_empowered(actor: Fighter, skill: Dictionary) -> bool:
	return "spell" in skill.get("tags", []) and actor.has_status_kind("spell_empower")


func _execute(actor: Fighter, skill: Dictionary, target: Fighter, ctx: Dictionary) -> void:
	var verb := "unleashes" if skill.get("wind_up", false) else "uses"
	var text := "%s %s %s." % [actor.display_name, verb, skill.get("name", "?")]
	if ctx.has("proc"):
		text = "%s %s %s (%s)!" % [actor.display_name, verb, skill.get("name", "?"), ctx["proc"]]
	elif ctx.get("empower", 1.0) > 1.0:
		text = "%s %s an empowered %s!" % [actor.display_name, verb, skill.get("name", "?")]
	_emit({"type": "use_skill", "actor": actor.id, "target": target.id, "skill": skill.get("id", ""), "proc": ctx.get("proc", ""),
		"melee": "attack" in skill.get("tags", []) and not "ranged" in skill.get("tags", []) and skill.get("target", "enemy") == "enemy",
		"ranged_type": actor.ranged_type if "ranged" in skill.get("tags", []) else "", "text": text})
	if _roll_miss(actor, target, skill, ctx):
		return
	var applied_riposte := false
	for eff in skill.get("effects", []):
		if over:
			break
		if not effect_applies(actor, eff, target):
			if eff.has("else_text"):   # 0.68: "You declined his request: it does nothing."
				_emit({"type": "phase", "target": target.id, "text": String(eff["else_text"])})
			continue
		var eff_target := actor if (skill.get("target", "enemy") == "self" or eff.get("target", "") == "self") else target
		if eff.get("target", "") == "leader":   # 0.68: a helper's hymn heals the one it serves
			var lead := get_fighter(actor.summoned_by)
			eff_target = lead if lead != null and lead.is_alive() else actor
		match eff.get("type", ""):
			"damage":
				_effect_damage(actor, eff_target, eff, skill, ctx)
			"heal":
				_effect_heal(actor, eff_target, eff, skill, ctx)
			"apply_status":
				_effect_status(actor, eff_target, eff, skill)
				if eff_target == actor and db.get_status(String(eff.get("status", ""))).get("kind", "") == "riposte":
					applied_riposte = true
			"resource":
				_gain_resource(actor, float(eff.get("amount", 0)), true)
			"resource_pct":
				_gain_resource(actor, actor.resource_max * float(eff.get("pct", 0)), true)
			"defend_regain":
				_gain_resource(actor, actor.defend_gain, false)
			"charges":
				_gain_charges(actor, int(eff.get("amount", 1)))
			"momentum":   # 0.67: War Banner
				if actor.uses_momentum:
					_gain_momentum(actor, float(eff.get("amount", 0)))
			"interrupt":
				_effect_interrupt(actor, eff_target, eff)
			"cleanse":
				_effect_cleanse(eff_target, eff.get("what", "debuff"))
			"self_damage":
				_effect_self_damage(actor, skill, float(eff.get("pct", 0.1)))
			_:
				push_warning("Unknown effect type: %s" % eff.get("type", ""))
	if "ranged" in skill.get("tags", []):
		actor.used_once["volley"] = true
	# Deep Winter (keystone): every n-th use of a skill freezes the target.
	var every := int(actor.mod("freeze_every", skill.get("id", "")))
	if every > 0 and target != actor and target.is_alive():
		var n := int(actor.used_once.get("count_" + String(skill.get("id", "")), 0)) + 1
		actor.used_once["count_" + String(skill.get("id", ""))] = n
		if n % every == 0:
			add_status(target, "frozen", 1, 0.0, actor)
	# Constitution 15 (Hardy): Defend also heals.
	if skill.get("id", "") == "defend" and actor.mod("defend_heal") > 0.0 and actor.is_alive():
		_heal(actor, actor, int(round(actor.max_hp * actor.mod("defend_heal"))), {"source_name": "Hardy"})
	_check_end()
	if ctx.get("hit", false):
		_trigger_procs(actor, "hit", skill, ctx.get("crit", false))
		if actor.has_status_kind("riposte") and not applied_riposte and skill.get("id", "") != "defend":
			actor.remove_status("riposte")


## An effect's "when" condition (Holy Shock heals below 60% HP and strikes above it): true if it applies now.
func effect_applies(actor: Fighter, eff: Dictionary, tgt: Fighter = null) -> bool:
	var w: Dictionary = eff.get("when", {})
	if w.has("target_has_flag") and (tgt == null or not tgt.flags.get(String(w["target_has_flag"]), false)):
		return false
	if w.has("target_lacks_flag") and tgt != null and tgt.flags.get(String(w["target_lacks_flag"]), false):
		return false
	if w.has("self_hp_below") and actor.hp_frac() >= float(w["self_hp_below"]):
		return false
	if w.has("self_hp_at_least") and actor.hp_frac() < float(w["self_hp_at_least"]):
		return false
	if w.has("target_casting") and (tgt == null or tgt.casting.is_empty() == bool(w["target_casting"])):
		return false
	return true


## True if any of the status ids (a String or an Array) is on `f`.
static func _has_any(f: Fighter, ids: Variant) -> bool:
	for sid in (ids if ids is Array else [ids]):
		if f.has_status(sid):
			return true
	return false


## Damage kind of an effect; "ranged" means the kind of the actor's ranged weapon (a wand's bolt is magic).
static func damage_kind(src: Fighter, eff: Dictionary) -> String:
	var k: String = eff.get("kind", "physical")
	return src.ranged_kind if k == "ranged" else k


## Armour ignored: the effect's own pierce, plus Strength 45 (Unstoppable) on physical hits.
static func _pierce(src: Fighter, eff: Dictionary) -> float:
	var p := float(eff.get("pierce", 0.0))
	if damage_kind(src, eff) == "physical":
		p += src.mod("armor_pierce")
	return p


func _raw_damage(src: Fighter, eff: Dictionary, skill: Dictionary, ctx: Dictionary, tgt: Fighter = null) -> float:
	var ranged: bool = eff.get("ranged", false)
	var stat_name: String = eff.get("stat", "")
	if stat_name == "weapon":
		stat_name = src.weapon_stat
	elif stat_name == "ranged":
		stat_name = src.ranged_stat
	var raw := float(eff.get("base", 0)) + (src.ranged_damage if ranged else src.weapon_damage) * float(eff.get("weapon", 0))
	if stat_name != "":
		raw += src.get_stat(stat_name) * float(eff.get("scale", 0))
	var mult := 1.0 + src.mod("skill_damage_pct", skill.get("id", "")) + src.mod("damage_kind_pct", eff.get("kind", "physical"))
	mult += src.mod("difficulty_damage_pct")
	for s in src.statuses_of_kind("damage_dealt_mod"):
		mult += float(db.get_status(s["id"]).get("pct", 0.0))
	# Spec masteries: Frenzy (more damage as you are hurt), First Strike (the opening turn), Shatter (frozen targets).
	mult += src.mod("low_hp_damage") * (1.0 - src.hp_frac())
	if src.turns_taken == 0:
		mult += src.mod("opening_damage_pct")
	if ranged and not src.used_once.has("volley"):
		mult += OPENING_VOLLEY + src.mod("volley_pct")
	if tgt != null:
		if tgt.has_status("frozen"):
			mult += src.mod("shatter_pct") * 2.0
		elif tgt.has_status("chill"):
			mult += src.mod("shatter_pct")
		# Alpdruck and the like: stronger for every damage-over-time effect on the target.
		if eff.has("per_dot_pct"):
			mult += float(eff["per_dot_pct"]) * dot_count(tgt)
		var bonus: Dictionary = eff.get("bonus_vs", {})
		if not bonus.is_empty() and _has_any(tgt, bonus.get("statuses", [])):
			mult += float(bonus.get("pct", 0.0))
	raw *= maxf(mult, 0.1) * float(ctx.get("empower", 1.0))
	if tgt != null and tgt.airborne and not ranged and "attack" in skill.get("tags", []) and not "spell" in skill.get("tags", []):
		raw *= AIRBORNE_MELEE
	if eff.get("per_charge", false):
		raw *= int(ctx.get("charges_spent", 1))
	return raw


## Distinct damage-over-time effects on `f`.
func dot_count(f: Fighter) -> int:
	return f.statuses.filter(func(s): return db.get_status(s["id"]).get("kind", "") == "dot").size()


## `pierce` (0..1) ignores that share of the armour or ward (the Hunter's broadheads).
func _mitigate(amount: float, kind: String, target: Fighter, pierce: float = 0.0) -> float:
	var reduction := (target.get_stat("armor") if kind == "physical" else target.get_stat("ward")) * (1.0 - clampf(pierce, 0.0, 1.0))
	return amount * 100.0 / (100.0 + maxf(reduction, 0.0)) * (1.0 + float(target.weaknesses.get(kind, 0.0)))


## Pure level-gap miss chance in % (1..25) for a direct attack (`target_level - attacker_level`).
static func miss_chance(attacker_level: int, target_level: int) -> float:
	var gap := target_level - attacker_level
	if gap >= 0:
		return minf(float(MISS_TABLE["base"]) + float(MISS_TABLE["above"]) * float(gap), float(MISS_TABLE["max"]))
	return maxf(float(MISS_TABLE["base"]) + float(MISS_TABLE["below"]) * float(gap), float(MISS_TABLE["min"]))


## True if `skill` used by `actor` on `target` now is a direct attack that can miss.
func can_skill_miss(actor: Fighter, target: Fighter, skill: Dictionary) -> bool:
	if actor == null or target == null or actor == target or skill.is_empty():
		return false
	if skill.get("target", "enemy") == "self":
		return false
	if actor.class_id == CharacterData.WANDERER:
		return false
	var tags: Array = skill.get("tags", [])
	if "finisher" in tags or (actor.finisher != "" and String(skill.get("id", "")) == actor.finisher):
		return false
	if bool(skill.get("unblockable", false)):
		return false
	if not target.casting.is_empty():
		if "interrupt" in tags:
			return false
		for eff: Dictionary in skill.get("effects", []):
			if eff.get("type", "") == "interrupt" and effect_applies(actor, eff, target):
				return false
	var has_direct_damage := false
	for eff: Dictionary in skill.get("effects", []):
		if not effect_applies(actor, eff, target):
			continue
		if eff.get("target", "") == "self":
			continue
		if eff.get("type", "") == "damage":
			if bool(eff.get("unblockable", false)):
				return false
			has_direct_damage = true
	return has_direct_damage


## Effective miss chance in % (0 when `skill` cannot miss, else `miss_chance(actor.level, target.level)`).
func skill_miss_chance(actor: Fighter, target: Fighter, skill: Dictionary) -> float:
	if not can_skill_miss(actor, target, skill):
		return 0.0
	return miss_chance(actor.level, target.level)


## Effective hit chance in % (75..100) for `actor` using `skill` against `target`.
func hit_chance(actor: Fighter, target: Fighter, skill: Dictionary) -> float:
	return 100.0 - skill_miss_chance(actor, target, skill)


## Rolls once per skill use for a miss; refunds half of any resource spent and emits a "miss" event.
func _roll_miss(src: Fighter, tgt: Fighter, skill: Dictionary, ctx: Dictionary, eff: Dictionary = {}) -> bool:
	if bool(ctx.get("miss_rolled", false)):
		return bool(ctx.get("missed", false))
	ctx["miss_rolled"] = true
	var chance := 0.0
	if bool(eff.get("unblockable", false)):
		chance = 0.0
	elif not skill.get("effects", []).is_empty():
		chance = skill_miss_chance(src, tgt, skill)
	elif src != null and tgt != null and src != tgt and src.class_id != CharacterData.WANDERER:
		chance = miss_chance(src.level, tgt.level)
	if chance <= 0.0 or rng.randf() * 100.0 >= chance:
		ctx["missed"] = false
		return false
	ctx["missed"] = true
	var refund := float(ctx.get("resource_spent", 0.0)) * float(MISS_TABLE["refund"])
	if refund > 0.0:
		_gain_resource(src, refund, false)
	_emit({"type": "miss", "actor": src.id, "source": src.id, "target": tgt.id, "skill": skill.get("id", ""),
		"refund": refund, "text": "%s's %s misses %s." % [src.display_name, skill.get("name", "attack"), tgt.display_name]})
	return true


func _effect_damage(src: Fighter, tgt: Fighter, eff: Dictionary, skill: Dictionary, ctx: Dictionary) -> void:
	if _roll_miss(src, tgt, skill, ctx, eff):
		return
	var kind := damage_kind(src, eff)
	var ranged: bool = eff.get("ranged", false)
	for i in int(eff.get("hits", 1)):
		if not tgt.is_alive() or over:
			return
		var amount := _raw_damage(src, eff, skill, ctx, tgt) * rng.randf_range(0.9, 1.1)
		var info := {"source_name": skill.get("name", ""), "ranged": ranged,
			"mark_mult": float(eff.get("mark_mult", 1.0)) + src.mod("mark_mult", skill.get("id", "")), "mods": _mod_notes(src, "damage_dealt_mod")}
		# Evasion (the Hunter's blade path): a nimble target may dodge a direct hit outright.
		var evade := tgt.status_sum("evasion", "pct") * 100.0 + tgt.mod("evade")
		if not eff.get("unblockable", false) and evade > 0.0 and rng.randf() * 100.0 < minf(evade, CHANCE_CAP):
			_emit({"type": "dodge", "target": tgt.id, "source": src.id,
				"text": "%s dodges %s." % [tgt.display_name, skill.get("name", "the attack")]})
			continue
		# Critical hit.
		var crit_chance := clampf(5.0 + (src.get_stat("flame") - tgt.get_stat("salt")) / 4.0 + src.get_stat("crit") + src.mod("crit")
			+ src.status_sum("crit_mod", "crit") + float(eff.get("crit_bonus", 0)), 0.0, CRIT_CAP + float(eff.get("crit_bonus", 0)))
		var forced: bool = eff.get("always_crit", false) or (eff.has("crit_if_target_status") and _has_any(tgt, eff["crit_if_target_status"]))
		if forced or rng.randf() * 100.0 < crit_chance:
			amount *= CRIT_MULT + src.mod("crit_damage")
			info["crit"] = true
		# Block (physical) / deflect (holy, magic). Some shots cannot be stopped.
		var defending := tgt.has_status_kind("defend")
		# Riposte (after Defend): the next attack hits harder.
		var riposte := src.status_sum("riposte", "pct")
		if riposte > 0.0:
			riposte += src.mod("riposte_bonus")   # 0.73: the quiet move, learned from Prior Benedikt
			amount *= 1.0 + riposte
			info["riposte"] = true
		if eff.get("unblockable", false):
			pass
		elif kind == "physical":
			var block := 5.0 + (tgt.get_stat("tide") - src.get_stat("iron")) / 3.0 + tgt.get_stat("block") + tgt.mod("block")
			block = clampf(block, 0.0, CHANCE_CAP)
			if tgt.has_status_kind("guaranteed_block") or rng.randf() * 100.0 < block:
				amount *= maxf(0.15, BLOCK_MULT - tgt.mod("block_strength"))
				info["blocked"] = true
		else:
			var deflect := clampf(5.0 + (tgt.get_stat("flame") - src.get_stat("flame")) / 3.0 + tgt.get_stat("deflect") + tgt.mod("deflect"), 0.0, CHANCE_CAP)
			if rng.randf() * 100.0 < deflect:
				amount *= DEFLECT_MULT
				info["deflected"] = true
		info["pre_mit"] = amount
		amount = _mitigate(amount, kind, tgt, _pierce(src, eff))
		info["post_mit"] = amount
		if defending:
			amount *= 1.0 - DEFEND_REDUCTION
			info["defending"] = true
		var dealt := _apply_damage(src, tgt, int(round(amount)), kind, info)
		ctx["hit"] = true
		# A coated blade (Wolfsbane) poisons with every physical hit.
		if kind == "physical" and tgt.is_alive():
			for s in src.statuses_of_kind("imbue"):
				var idef := db.get_status(s["id"])
				add_status(tgt, idef.get("apply", ""), int(idef.get("apply_turns", 3)), float(s["magnitude"]), src, 1, false)
		if info.get("crit", false):
			ctx["crit"] = true
			# Strength 30 (Sunder): physical crits crack armour; Intellect 30 (Searing): crits set the target burning.
			if tgt.is_alive() and kind == "physical" and src.mod("sunder_on_crit") > 0.0:
				add_status(tgt, "sundered", 2, 0.0, src)
			if tgt.is_alive() and src.mod("burn_on_crit") > 0.0 and dealt > 0:
				add_status(tgt, "burn", 3, maxf(1.0, round(dealt * src.mod("burn_on_crit"))), src, 1, false)
		# A ranged weapon's own touch (the witch-bow's hex).
		if ranged and tgt.is_alive() and not src.ranged_on_hit.is_empty():
			var oh := src.ranged_on_hit
			var mag := float(oh.get("base", 2)) + src.get_stat(String(oh.get("stat", "flame"))) * float(oh.get("scale", 0.1))
			add_status(tgt, String(oh["status"]), int(oh.get("duration", 3)), roundf(mag), src)
		if info.get("blocked", false):
			_trigger_procs(tgt, "block", {}, false)
		elif info.get("deflected", false):
			_trigger_procs(tgt, "deflect", {}, false)
		var steal := float(eff.get("lifesteal", 0.0)) + src.mod("lifesteal") + src.status_sum("", "lifesteal")
		if steal > 0.0 and dealt > 0 and src.is_alive():
			_heal(src, src, int(round(dealt * steal)), {"source_name": skill.get("name", "")})


## How a hit came to its number (0.48, for the battle log's hover): before armour, what armour or ward took off,
## Defend, and what a shield soaked.
## "Rallied +20%" notes for the breakdown: the statuses of `kind` on `f` that change damage, with their size.
func _mod_notes(f: Fighter, kind: String) -> Array:
	var out: Array = []
	for s in f.statuses_of_kind(kind):
		var sd := db.get_status(s["id"])
		var pct := float(sd.get("pct", 0.0))
		if not is_zero_approx(pct):
			out.append("%s %+d%%" % [String(sd.get("name", s["id"])), roundi(pct * 100.0)])
	return out


func _breakdown(info: Dictionary, kind: String, total: int, absorbed: int) -> String:
	if not info.has("pre_mit"):
		return ""
	var pre := float(info["pre_mit"])
	var post := float(info.get("post_mit", pre))
	var tags: Array = []
	for k: String in ["crit", "riposte", "blocked", "deflected"]:
		if info.get(k, false):
			tags.append({"crit": "critical", "riposte": "Riposte", "blocked": "blocked", "deflected": "deflected", "exposed": "exposed"}[k])
	var parts: Array = ["%d before %s%s" % [roundi(pre), "armour" if kind == "physical" else "ward", (" (" + ", ".join(tags) + ")") if not tags.is_empty() else ""]]
	parts.append("%s −%d" % ["armour" if kind == "physical" else "ward", roundi(pre - post)])
	if info.get("defending", false):
		parts.append("Defend −%d%%" % roundi(DEFEND_REDUCTION * 100.0))
	var mods: Array = info.get("mods", [])
	if not mods.is_empty():
		parts.append("statuses: " + ", ".join(mods))
	parts.append("= %d" % total)
	if absorbed > 0:
		parts.append("%d soaked by a shield" % absorbed)
	return " · ".join(parts)


## Applies final damage (after mitigation). Handles immunity, shields, vulnerability, resources,
## momentum, death and boss phases. Returns HP actually lost.
func _apply_damage(src: Fighter, tgt: Fighter, amount: int, kind: String, info: Dictionary) -> int:
	var is_dot: bool = info.get("dot", false)
	if tgt.cornered:
		return 0   # 0.73: the rest of a flurry, or an old wound: force is no use any more
	if tgt.has_status_kind("immune"):
		_emit({"type": "immune", "target": tgt.id, "text": "%s is immune! (%s)" % [tgt.display_name, info.get("source_name", "")]})
		return 0
	var amt := float(amount)
	if not is_dot:
		for s in tgt.statuses_of_kind("vulnerable"):
			var vpct := float(db.get_status(s["id"]).get("pct", 0.0)) * float(info.get("mark_mult", 1.0))
			amt *= 1.0 + vpct
			info["mods"] = (info.get("mods", []) as Array) + ["%s %+d%%" % [String(db.get_status(s["id"]).get("name", s["id"])), roundi(vpct * 100.0)]]
			tgt.remove_status(s["id"])
			info["exposed"] = true
	var after_mods: Array = info.get("mods", [])
	for s in tgt.statuses_of_kind("damage_taken_mod"):
		amt *= 1.0 + float(db.get_status(s["id"]).get("pct", 0.0))
	after_mods.append_array(_mod_notes(tgt, "damage_taken_mod"))
	# 0.71: the Moss-Wives' charm softens every blow from something ash-born.
	if src != null and src.ashen and tgt.mod("ash_ward") > 0.0:
		var ward := clampf(tgt.mod("ash_ward"), 0.0, 0.6)
		amt *= 1.0 - ward
		after_mods.append("Moss-Ward −%d%%" % roundi(ward * 100.0))
	var guard := guard_of(tgt)
	if guard != null:
		amt *= 1.0 - GUARD_CUT
		after_mods.append("guarded by %s −%d%%" % [guard.display_name, roundi(GUARD_CUT * 100.0)])
	# A mirror shield (0.68, the Face Guard Captain) turns part of every spell back at its caster.
	var mirrored := 0
	if not is_dot and kind != "physical" and src != null and src != tgt:
		for s in tgt.statuses_of_kind("mirror"):
			var mpct := clampf(float(db.get_status(s["id"]).get("pct", 0.5)), 0.0, 1.0)
			mirrored += int(round(amt * mpct))
			amt *= 1.0 - mpct
			after_mods.append("%s −%d%%" % [String(db.get_status(s["id"]).get("name", s["id"])), roundi(mpct * 100.0)])
	info["mods"] = after_mods
	var total_dmg := maxi(1, int(round(amt)))

	var absorbed := 0
	for s in tgt.statuses_of_kind("absorb"):
		var soak := mini(total_dmg - absorbed, int(s["magnitude"]))
		s["magnitude"] = float(s["magnitude"]) - soak
		absorbed += soak
		if float(s["magnitude"]) <= 0.0:
			tgt.remove_status(s["id"])
			_emit({"type": "status_expired", "target": tgt.id, "status": s["id"],
				"text": "%s's %s shatters." % [tgt.display_name, db.get_status(s["id"]).get("name", "")]})
			if s["id"] == SHELL_STATUS and not tgt.shell.is_empty():
				_stagger(tgt)
	var hp_loss := mini(total_dmg - absorbed, tgt.hp - _zugzwang_floor(tgt))
	tgt.hp -= hp_loss
	tgt.taken_log[-1] = int(tgt.taken_log[-1]) + hp_loss + absorbed

	var tags: Array = []
	if info.get("crit", false): tags.append("critical")
	if info.get("blocked", false): tags.append("blocked")
	if info.get("deflected", false): tags.append("deflected")
	if info.get("exposed", false): tags.append("judged")
	if absorbed > 0: tags.append("%d absorbed" % absorbed)
	var text := ""
	if is_dot:
		text = "%s takes %d %s damage from %s." % [tgt.display_name, total_dmg, kind, info.get("source_name", "")]
	else:
		text = "%s hits %s for %d %s damage" % [info.get("source_name", "Attack"), tgt.display_name, total_dmg, kind]
		if not tags.is_empty():
			text += " (%s)" % ", ".join(tags)
		text += "."
	_emit({"type": "damage", "source": src.id if src != null else "", "target": tgt.id, "amount": total_dmg,
		"hp_loss": hp_loss, "absorbed": absorbed, "kind": kind, "crit": info.get("crit", false),
		"blocked": info.get("blocked", false), "deflected": info.get("deflected", false), "dot": is_dot,
		"status": info.get("status", ""), "text": text, "why": _breakdown(info, kind, total_dmg, absorbed)})

	if mirrored > 0 and src.is_alive():
		_apply_damage(tgt, src, mirrored, kind, {"source_name": "the mirror", "dot": true})
	# An aura (0.68, the Feuermann's embers) catches whoever strikes it in melee: physical blows, not shots or spells.
	if not is_dot and kind == "physical" and not info.get("ranged", false) and src != null and src != tgt and src.is_alive() and total_dmg > 0:
		for s in tgt.statuses_of_kind("aura"):
			var on: Dictionary = db.get_status(s["id"]).get("on_hit_apply", {})
			if not on.is_empty():
				add_status(src, String(on.get("status", "")), int(on.get("duration", 2)), float(s["magnitude"]), tgt, 1, false)
				_emit({"type": "status_applied", "target": src.id, "status": String(on.get("status", "")),
					"text": "%s's %s catch %s." % [tgt.display_name, String(db.get_status(s["id"]).get("name", "")).to_lower(), src.display_name]})
	# Thorns and spiked shields throw part of a direct hit back (never a reflection of a reflection, never at a shot).
	if not is_dot and not info.get("ranged", false) and src != null and src != tgt and src.is_alive() and total_dmg > 0:
		for s in tgt.statuses_of_kind("reflect"):
			var back := int(round(total_dmg * float(db.get_status(s["id"]).get("pct", 0.0))))
			if back > 0:
				_apply_damage(tgt, src, back, kind, {"source_name": db.get_status(s["id"]).get("name", ""), "dot": true})

	# Resources and momentum.
	if not is_dot and src != null:
		# Spec charges built by hitting (the Hunter's Fährte).
		if src != tgt and src.charges_max > 0 and src.mod("charges_on_hit") > 0.0:
			_gain_charges(src, int(src.mod("charges_on_hit")) + (int(src.mod("charges_on_crit")) if info.get("crit", false) else 0))
		if src.resource_type == "rage":
			_gain_resource(src, src.rage_on_hit + src.mod("rage_on_hit"), false)
		if src.uses_momentum:
			var gain := MOMENTUM_ON_HIT + (MOMENTUM_ON_CRIT if info.get("crit", false) else 0.0)
			_gain_momentum(src, gain * (2.0 if info.get("riposte", false) else 1.0))
	if tgt.resource_type == "rage" and total_dmg > 0:
		_gain_resource(tgt, minf(total_dmg * tgt.rage_taken_pct, tgt.rage_taken_cap), false)
	if tgt.uses_momentum and not is_dot:
		_gain_momentum(tgt, MOMENTUM_ON_TAKEN)

	# Constitution 30 (Second Wind): once a fight, falling low raises a shield of 15% of max HP.
	if tgt.hp > 0 and tgt.mod("low_hp_shield") > 0.0 and tgt.hp_frac() < SALT_CRUST_AT and not tgt.used_once.has("salt_crust"):
		tgt.used_once["salt_crust"] = true
		add_status(tgt, "salt_crust", 3, roundf(tgt.max_hp * tgt.mod("low_hp_shield")), tgt)
	if tgt.hp <= 0:
		_fall(tgt)
	else:
		_check_phases(tgt)
		if not tgt.zugzwang.is_empty() and tgt.hp <= _zugzwang_floor(tgt):
			_corner(tgt)
	return hp_loss


## `f` is out of the fight: its last words, its guard's post, its helpers' flight, and perhaps the end of the battle.
func _fall(f: Fighter) -> void:
	f.hp = 0
	f.casting = {}
	_emit({"type": "defeated", "target": f.id, "text": f.defeat_text if f.defeat_text != "" else "%s is defeated!" % f.display_name})
	if f.guard:
		var lord := get_fighter(f.summoned_by)
		if lord != null and lord.is_alive() and guard_of(lord) == null:
			_emit({"type": "phase", "target": lord.id, "text": "%s is no longer guarded!" % lord.display_name})
	_summons_flee(f)
	_check_end()


# --------------------------------------------------------------------------- zugzwang (0.73)

## The health a boss with "zugzwang" can't be forced below (0 for everyone else).
func _zugzwang_floor(f: Fighter) -> int:
	return 0 if f.zugzwang.is_empty() else maxi(1, ceili(f.max_hp * float(f.zugzwang.get("at", 0.1))))


## It has nothing left but its waiting: helpers run, spells and wounds fall away on both sides, and it stands still.
func _corner(f: Fighter) -> void:
	f.cornered = true
	f.quiet_heard = false
	f.casting = {}
	f.shell = {}
	f.intent = ""
	f.heard_skill = ""
	f.statuses = []
	for o: Fighter in opponents_of(f):
		o.casting = {}
		o.statuses = o.statuses.filter(func(s: Dictionary) -> bool: return not bool(db.get_status(String(s["id"])).get("debuff", false)))
	_summons_flee(f)
	_emit({"type": "corner", "target": f.id, "text": _to_you(f, String(f.zugzwang.get("text", "%s stands still and waits for your move." % f.display_name)))})


## What a boss says to the hero it is fighting: "{name}" is the hero's.
func _to_you(f: Fighter, text: String) -> String:
	var foes := opponents_of(f)
	return text.replace("{name}", foes[0].display_name if not foes.is_empty() else "")


## A move aimed at a cornered boss: it saw it coming. It bites (never fatally), and the hint grows plainer.
func _turned_back(actor: Fighter, skill: Dictionary, boss: Fighter) -> void:
	boss.quiet_heard = false
	boss.cornered_tries += 1
	_emit({"type": "counter", "actor": boss.id, "target": actor.id, "skill": skill.get("id", ""),
		"text": "%s hears %s coming and turns it aside." % [boss.display_name, skill.get("name", "it")]})
	var bite := mini(roundi(actor.max_hp * float(boss.zugzwang.get("bite", 0.06))), actor.hp - 1)
	if bite > 0:
		_apply_damage(boss, actor, bite, "physical", {"source_name": boss.display_name, "dot": true})


## A cornered boss's turn. If your last move was a quiet one, it is the one who has to move.
func _cornered_turn(f: Fighter) -> void:
	if f.quiet_heard:
		_emit({"type": "zugzwang", "target": f.id, "text": String(f.zugzwang.get("move", "%s has to move, and every move is a bad one." % f.display_name))})
		_fall(f)
		return
	var tries: Array = f.zugzwang.get("tries", [])
	var hint := String(tries[mini(f.cornered_tries, tries.size()) - 1]) if f.cornered_tries > 0 and not tries.is_empty() else ""
	_emit({"type": "waits", "actor": f.id, "hint": hint, "text": hint if hint != "" else "%s doesn't move. He is waiting for yours." % f.display_name})


## What a heal effect is worth before its random spread and crit (also the number the battle's text strip shows).
func _raw_heal(src: Fighter, tgt: Fighter, eff: Dictionary, skill: Dictionary, ctx: Dictionary) -> float:
	var amount := float(eff.get("base", 0)) + tgt.max_hp * float(eff.get("pct_max_hp", 0))
	# Wergeld: a share of the damage taken over your last two turns comes back.
	amount += tgt.recent_taken() * float(eff.get("recent_taken_pct", 0))
	if eff.has("stat"):
		amount += src.get_stat(eff["stat"]) * float(eff.get("scale", 0))
	if eff.get("per_charge", false):
		amount *= int(ctx.get("charges_spent", 1))
	var mult := 1.0 + src.mod("skill_heal_pct", skill.get("id", "")) + src.mod("low_hp_heal") * (1.0 - tgt.hp_frac())
	if skill.has("consumable"):
		mult += src.mod("potion_pct")
	else:
		mult += src.mod("heal_done_pct")
	return amount * maxf(mult, 0.0)


func _effect_heal(src: Fighter, tgt: Fighter, eff: Dictionary, skill: Dictionary, ctx: Dictionary) -> void:
	var amount := _raw_heal(src, tgt, eff, skill, ctx)
	var info := {"source_name": skill.get("name", "")}
	if not skill.has("consumable"):
		var crit_chance := clampf(5.0 + src.get_stat("flame") / 4.0 + src.get_stat("crit") + src.mod("crit")
			+ src.status_sum("crit_mod", "crit"), 0.0, CRIT_CAP)
		if rng.randf() * 100.0 < crit_chance:
			amount *= CRIT_MULT
			info["crit"] = true
	_heal(src, tgt, int(round(amount)), info)


func _heal(src: Fighter, tgt: Fighter, amount: int, info: Dictionary) -> void:
	amount = int(round(amount * (1.0 + tgt.mod("heal_taken_pct"))))   # Constitution 45 (Unyielding)
	var healed := mini(amount, tgt.max_hp - tgt.hp)
	tgt.hp += healed
	var text := "%s restores %d HP to %s%s." % [info.get("source_name", "Heal"), healed, tgt.display_name,
		" (critical)" if info.get("crit", false) else ""]
	_emit({"type": "heal", "source": src.id, "target": tgt.id, "amount": healed, "crit": info.get("crit", false), "text": text})
	# Blood Shield (the Berserker's mastery): healing past full HP hardens into an absorb, up to 25% of max HP.
	var shield_pct := tgt.mod("overheal_shield") if src == tgt else 0.0
	if shield_pct > 0.0 and amount > healed and not db.get_status(BLOOD_SHIELD).is_empty():
		var add := float(amount - healed) * shield_pct
		var cap := tgt.max_hp * BLOOD_SHIELD_CAP
		var st := tgt.get_status(BLOOD_SHIELD)
		if st.is_empty():
			add_status(tgt, BLOOD_SHIELD, 3, minf(add, cap), tgt, 1, false)
		else:
			st["magnitude"] = minf(float(st["magnitude"]) + add, cap)
			st["turns"] = maxi(int(st["turns"]), 3)


func _status_magnitude(src: Fighter, eff: Dictionary, skill: Dictionary) -> float:
	var magnitude := float(eff.get("base", 0))
	if eff.has("stat"):
		# "weapon" scales with the weapon's own stat (the Hunter's hound bites with Agility, like the bow).
		var stat_name: String = src.weapon_stat if eff["stat"] == "weapon" else eff["stat"]
		magnitude += src.get_stat(stat_name) * float(eff.get("scale", 0))
	var def := db.get_status(eff.get("status", ""))
	if def.get("kind", "") == "imbue":
		def = db.get_status(def.get("apply", ""))   # a coated blade: its poison scales like a DoT
	if def.get("kind", "") == "dot":
		magnitude *= 1.0 + src.mod("skill_damage_pct", skill.get("id", "")) + src.mod("damage_kind_pct", def.get("damage_kind", "")) \
			+ src.mod("dot_pct")
	return magnitude


func _effect_status(src: Fighter, tgt: Fighter, eff: Dictionary, skill: Dictionary) -> void:
	if not tgt.is_alive():
		return
	var chance := float(eff.get("chance", 1.0)) + src.mod("skill_status_chance", skill.get("id", ""))
	if chance < 1.0 and rng.randf() >= chance:
		return
	var def := db.get_status(eff.get("status", ""))
	if def.get("debuff", false) and tgt != src and tgt.has_status_kind("immune"):
		_emit({"type": "immune", "target": tgt.id, "text": "%s is immune to %s." % [tgt.display_name, def.get("name", "")]})
		return
	var turns := int(eff.get("duration", 1))
	if def.get("kind", "") == "dot" and tgt != src:
		turns += int(src.mod("dot_turns"))
	add_status(tgt, eff["status"], turns, _status_magnitude(src, eff, skill), src, int(eff.get("stacks", 1)))


func add_status(tgt: Fighter, status_id: String, duration: int, magnitude: float, src: Fighter, stacks: int = 1, announce: bool = true) -> void:
	var def := db.get_status(status_id)
	if def.is_empty():
		return
	if tgt.immune_to.has(status_id) and def.get("debuff", false):
		if announce:
			_emit({"type": "immune", "target": tgt.id, "text": "%s is immune to %s." % [tgt.display_name, String(def.get("name", status_id)).to_lower()]})
		return
	var existing := tgt.get_status(status_id)
	var max_stacks := int(def.get("max_stacks", 99))
	if existing.is_empty():
		existing = {"id": status_id, "turns": duration, "stacks": mini(stacks, max_stacks), "magnitude": magnitude,
			"source": src.id if src != null else ""}
		tgt.statuses.append(existing)
	else:
		existing["turns"] = maxi(int(existing["turns"]), duration)
		existing["magnitude"] = maxf(float(existing["magnitude"]), magnitude)
		if def.get("stacking", "refresh") == "stack":
			existing["stacks"] = mini(int(existing["stacks"]) + stacks, max_stacks)
		else:
			existing["stacks"] = maxi(int(existing["stacks"]), stacks)
	var label: String = def.get("name", status_id)
	if int(existing["stacks"]) > 1:
		label += " x%d" % int(existing["stacks"])
	var verb := "is now" if def.get("debuff", false) else "gains"
	if announce:
		_emit({"type": "status_applied", "target": tgt.id, "status": status_id, "debuff": def.get("debuff", false),
			"text": "%s %s %s." % [tgt.display_name, verb, label]})

	if def.has("on_max") and int(existing["stacks"]) >= max_stacks:
		tgt.remove_status(status_id)
		add_status(tgt, def["on_max"], int(def.get("on_max_duration", 1)), 0.0, src)
		return
	if def.get("kind", "") == "skip" and not tgt.casting.is_empty():
		_interrupt(tgt)
		_plan_intent(tgt)


## Cancels `tgt`'s wind-up. Returns the id of the interrupted skill.
func _interrupt(tgt: Fighter) -> String:
	var cast_id: String = tgt.casting.get("skill", "")
	tgt.casting = {}
	_emit({"type": "interrupted", "target": tgt.id, "skill": cast_id,
		"text": "%s's %s is interrupted!" % [tgt.display_name, db.get_skill(cast_id).get("name", "")]})
	return cast_id


func _effect_interrupt(src: Fighter, tgt: Fighter, eff: Dictionary) -> void:
	if tgt == src or not tgt.is_alive() or tgt.casting.is_empty():
		return
	var cast_id := _interrupt(tgt)
	var lockout := int(eff.get("lockout", 0))
	if lockout > 0:
		tgt.cooldowns[cast_id] = tgt.cooldown_left(cast_id) + lockout
	if eff.has("silence"):
		add_status(tgt, "silenced", int(eff["silence"]), 0.0, src)
	_plan_intent(tgt)


## Bloodrage and the like: the actor pays a share of its max HP (never the last point).
func _effect_self_damage(actor: Fighter, skill: Dictionary, pct: float) -> void:
	var loss := mini(int(round(actor.max_hp * pct)), actor.hp - 1)
	if loss <= 0:
		return
	actor.hp -= loss
	_emit({"type": "damage", "source": actor.id, "target": actor.id, "amount": loss, "hp_loss": loss, "absorbed": 0,
		"kind": "physical", "crit": false, "blocked": false, "deflected": false, "dot": true,
		"text": "%s pays %d HP for %s." % [actor.display_name, loss, skill.get("name", "")]})


## Removes debuffs from `tgt`: what = "dot" (damage over time only) or "debuff" (every debuff).
func _effect_cleanse(tgt: Fighter, what: String) -> void:
	var removed: Array = []
	var keep: Array = []
	for s in tgt.statuses:
		var def := db.get_status(s["id"])
		if def.get("debuff", false) and (what != "dot" or def.get("kind", "") == "dot"):
			removed.append(def.get("name", s["id"]))
		else:
			keep.append(s)
	tgt.statuses = keep
	if not removed.is_empty():
		_emit({"type": "cleanse", "target": tgt.id, "text": "%s is cleansed of %s." % [tgt.display_name, ", ".join(removed)]})


## Rolls `f`'s procs for a trigger: "hit" (one of f's skills dealt direct damage), "block" or "deflect" (f did).
func _trigger_procs(f: Fighter, trigger: String, skill: Dictionary, crit: bool) -> void:
	if over or not f.is_alive():
		return
	var sid: String = skill.get("id", "")
	for p in f.procs:
		var on: Variant = p.get("on", "")
		var triggers: Array = on if on is Array else [on]
		if trigger not in triggers:
			continue
		if p.has("from") and sid not in p["from"]:
			continue
		if sid in p.get("exclude", []):
			continue
		if p.has("tags"):
			var tagged := false
			for t in p["tags"]:
				tagged = tagged or t in skill.get("tags", [])
			if not tagged:
				continue
		var chance := float(p.get("crit_chance", p.get("chance", 1.0))) if crit else float(p.get("chance", 1.0))
		chance += f.mod("proc_chance", p.get("id", ""))
		if chance < 1.0 and rng.randf() >= chance:
			continue
		var def := db.get_status(p["id"])
		add_status(f, p["id"], int(p.get("duration", 3)), 0.0, f, 1, false)
		_emit({"type": "proc", "target": f.id, "status": p["id"], "skills": def.get("skills", []),
			"text": "%s! %s" % [def.get("name", p["id"]), def.get("desc", "")]})


func _gain_resource(f: Fighter, amount: float, announce: bool) -> void:
	var cap := f.resource_max
	var before := f.resource
	f.resource = clampf(f.resource + amount, 0.0, cap)
	if announce and f.resource > before:
		_emit({"type": "resource", "target": f.id, "amount": f.resource - before,
			"text": "%s gains %d %s." % [f.display_name, int(f.resource - before), f.resource_name]})


func _gain_charges(f: Fighter, amount: int) -> void:
	if f.charges_max <= 0:
		return
	var before := f.charges
	f.charges = clampi(f.charges + amount, 0, f.charges_max)
	if f.charges != before:
		_emit({"type": "charges", "target": f.id, "amount": f.charges - before,
			"text": "%s: %s %d/%d." % [f.display_name, f.charges_name, f.charges, f.charges_max]})


func _gain_momentum(f: Fighter, amount: float) -> void:
	var before := f.momentum
	# Agility keeps the rhythm of a fight: +1% Momentum gained per point.
	f.momentum = clampf(f.momentum + amount * (1.0 + f.mod("momentum_pct") + f.get_stat("tide") / 100.0), 0.0, 100.0)
	if before < 100.0 and f.momentum >= 100.0 and f.finisher != "":
		_emit({"type": "momentum_full", "target": f.id,
			"text": "%s's Momentum is full! %s is ready." % [f.display_name, db.get_skill(f.finisher).get("name", "")]})


func _check_phases(f: Fighter) -> void:
	for i in f.phases.size():
		var phase: Dictionary = f.phases[i]
		if f.phases_triggered.has(i) or f.hp_frac() > float(phase.get("below", 0)):
			continue
		f.phases_triggered[i] = true
		for sid in phase.get("add_skills", []):
			if not f.skills.has(sid):
				f.skills.append(sid)
		if phase.has("ai"):
			f.ai_rules = (phase["ai"] as Array).duplicate(true)
		if phase.get("listen", false):   # 0.68: Zark rings the Ash Bell and starts listening
			f.listens = true
		if phase.has("heal_pct"):   # 0.68: the Feuermann's coals flare up
			_heal(f, f, roundi(f.max_hp * float(phase["heal_pct"])), {"source_name": phase.get("heal_name", "a second wind")})
		var company := _company(f) if phase.has("with_company") else []
		_emit({"type": "phase", "target": f.id, "text": phase.get("message", "%s grows desperate!" % f.display_name) if company.is_empty() else phase["with_company"]})
		if company.is_empty():
			for call: Dictionary in phase.get("summon", []):
				_summon_call(f, call)
		else:   # 0.73.3: whoever came with it is all the help it gets
			for ally: Fighter in company:
				if ally.is_alive():
					ally.summoned_by = f.id
					_post_guard(ally, f)
					break
		if phase.has("shield"):
			raise_shell(f, phase["shield"])


## A boss hardens (a phase's "shield": {"pct", "turns", "then"}): an absorbing shell of `pct` of its max health. Break
## it within `turns` of its own turns and it staggers (stunned, then takes +25% for two turns); otherwise it sheds the
## shell and uses `then` (shown as its intent the turn before).
func raise_shell(f: Fighter, sh: Dictionary) -> void:
	var then := String(sh.get("then", ""))   # not added to its moves: it only comes when the shell holds
	var amount := roundf(f.max_hp * float(sh.get("pct", 0.15)))
	f.shell = {"turns": int(sh.get("turns", 2)), "then": then}
	add_status(f, SHELL_STATUS, 99, amount, f, 1, false)
	_emit({"type": "shell", "target": f.id, "amount": int(amount),
		"text": "%s %s (%d). Break it within %d turns, or %s!" % [f.display_name, String(sh.get("text", "hardens into a shell")), int(amount),
			int(f.shell["turns"]), "it unleashes %s" % db.get_skill(then).get("name", then) if then != "" else "it holds"]})


func _stagger(f: Fighter) -> void:
	f.shell = {}
	_emit({"type": "stagger", "target": f.id, "text": "%s's shell breaks and it staggers! It loses its next turn and takes more damage." % f.display_name})
	add_status(f, "staggered", 2, 0.0, null, 1, false)
	add_status(f, "stun", 1, 0.0, null, 1, false)
	if f.intent != "" and not _usable_next_turn(f, f.intent):
		_plan_intent(f)


## The living guard standing for `f` (a helper it summoned with "guard"), or null.
func guard_of(f: Fighter) -> Fighter:
	for x: Variant in fighters:
		var g := x as Fighter
		if g != null and g.guard and g.summoned_by == f.id and g.is_alive():
			return g
	return null


## A boss calls a helper into the fight (from a phase's "summon" list). The helper is a minion of `enemy_id` at
## `at_level` (0: two below the boss), toughened like the battle's other foes, its health and damage scaled by `power`,
## and joins the boss's side from the next round. Returns the new fighter, or null when the side already has MAX_FOES
## living foes.
func summon(by: Fighter, enemy_id: String, at_level: int = 0, power: float = 1.0) -> Fighter:
	var def := db.get_enemy(enemy_id)
	if def.is_empty() or over:
		return null
	var side := fighters.filter(func(x: Variant) -> bool: return x is Fighter and (x as Fighter).team == by.team and (x as Fighter).is_alive())
	if side.size() >= MAX_FOES:
		return null
	var n := 1
	while get_fighter("s%d" % n) != null:
		n += 1
	var f := Fighter.from_enemy(def, by.team, "s%d" % n, at_level if at_level > 0 else maxi(1, by.level - 2))
	f.make_minion()
	if power != 1.0:
		f.max_hp = maxi(1, roundi(f.max_hp * power))
		f.hp = f.max_hp
		f.weapon_damage *= power
		for k in ["iron", "flame"]:
			f.stats[k] = roundf(float(f.stats.get(k, 0)) * power)
	if difficulty_id != "":
		Difficulty.apply(f, difficulty_id, in_dungeon)
	f.summoned_by = by.id
	fighters.append(f)
	_read_habits(f)
	_plan_intent(f)
	_emit({"type": "summon", "target": f.id, "by": by.id,
		"text": "%s joins the fight at %s's call!" % [f.display_name, by.display_name]})
	return f


## 0.70: an enemy with "listens_if_flag" listens from turn 1 when the hero facing it has that story flag (König Zark
## and the Freundesring: he already knows you).
func _knows_you(f: Fighter) -> void:
	if f.is_player or f.listens_if_flag == "":
		return
	for p: Fighter in fighters:
		if p.is_player and p.team != f.team and bool(p.flags.get(f.listens_if_flag, false)):
			f.listens = true
			_emit({"type": "phase", "target": f.id, "text": "%s smiles. \"We're friends, aren't we? I already know you.\" Alle hören mit: he hears your moves from the start!" % f.display_name})
			return


## 0.69 earned intent: can the hero facing `f` read its next move? (Wind-ups always show.)
func _read_habits(f: Fighter) -> void:
	if f.is_player:
		return
	for p: Fighter in fighters:
		if p.is_player and p.team != f.team:
			f.habits_known = p.sees_all or (not f.is_boss and p.known_foes.has(f.enemy_id))
			return


## One helper from a phase's "summon" list or an enemy's "escort": {enemy, level, power, guard}.
func _summon_call(f: Fighter, call: Dictionary) -> Fighter:
	var add := summon(f, String(call.get("enemy", "")), int(call.get("level", 0)), float(call.get("power", 1.0)))
	if add != null and call.get("guard", false):
		_post_guard(add, f)
	return add


## `ally` steps in front of `lord`, who takes less damage for as long as it stands.
func _post_guard(ally: Fighter, lord: Fighter) -> void:
	ally.guard = true
	_emit({"type": "phase", "target": ally.id, "text": "%s guards %s: %s takes %d%% less damage while it stands. Bring it down first!" % [
		ally.display_name, lord.display_name, lord.display_name, roundi(GUARD_CUT * 100.0)]})


## Whoever walked into the fight at `f`'s side, standing or not (not the helpers it called later).
func _company(f: Fighter) -> Array:
	return fighters.filter(func(x: Variant) -> bool:
		return x is Fighter and x != f and (x as Fighter).team == f.team and (x as Fighter).summoned_by == "")


## "Alle hören mit" (0.68): true if `target` is listening for exactly this move from `actor`.
func _heard(actor: Fighter, skill_id: String, skill: Dictionary, target: Fighter) -> bool:
	return target != null and target != actor and target.listens and target.is_alive() and target.heard_skill != "" \
		and target.heard_skill == skill_id and skill.get("target", "enemy") == "enemy"


## After its turn a listening boss hears the move you last used on it (not Defend or a potion).
func _listen(f: Fighter) -> void:
	var opp := first_opponent(f)
	var sid := opp.last_used if opp != null else ""
	if sid in ["", "defend", "use_potion"]:
		sid = ""
	f.heard_skill = sid
	if sid != "":
		_emit({"type": "read", "actor": f.id, "target": opp.id, "skill": sid,
			"text": "Alle hören mit! %s heard your %s. Use it on him next turn and he turns it back on you." % [
				f.display_name, db.get_skill(sid).get("name", sid)]})


## The heard move comes to nothing, and the boss answers with its counter.
func _counter(actor: Fighter, skill: Dictionary, boss: Fighter) -> void:
	boss.heard_skill = ""
	_emit({"type": "counter", "actor": boss.id, "target": actor.id, "skill": skill.get("id", ""),
		"text": "%s heard %s coming and turns it back on %s!" % [boss.display_name, skill.get("name", "it"), actor.display_name]})
	if boss.counter_skill != "" and not db.get_skill(boss.counter_skill).is_empty():
		_execute(boss, db.get_skill(boss.counter_skill), actor, {})


## When a summoner falls, the helpers it called lose heart and run.
func _summons_flee(fallen: Fighter) -> void:
	for x: Variant in fighters:
		var f := x as Fighter
		if f != null and f.summoned_by == fallen.id and f.is_alive():
			f.hp = 0
			f.casting = {}
			_emit({"type": "flee", "target": f.id, "text": "%s flees!" % f.display_name})


# --------------------------------------------------------------------------- helpers

func _emit(e: Dictionary) -> void:
	_events.append(e)


func _flush() -> Array:
	var out := _events
	_events = []
	return out


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}
