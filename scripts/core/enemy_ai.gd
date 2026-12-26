class_name EnemyAI
extends RefCounted
## Rule-list AI: the first rule whose skill is usable and whose conditions all pass wins.
## Fallback: the usable skill with the best expected damage.
##
## Rule format (enemies.json): { "use": "skill_id", "if": [ { "cond": "...", ... }, ... ] }


static func choose(engine: BattleEngine, actor: Fighter) -> String:
	var target := engine.first_opponent(actor)
	if actor.ai_careless > 0.0 and engine.rng.randf() < actor.ai_careless:
		var pool: Array = actor.action_ids().filter(func(sid: String) -> bool: return sid != "defend" and engine.can_use(actor, sid)["ok"])
		if not pool.is_empty():
			return pool[engine.rng.randi_range(0, pool.size() - 1)]
	if actor.ai_style != "":
		return DuelHall.ai_choose(engine, actor)
	if actor.ai_smart and target != null:
		var smart := smart_choice(engine, actor, target)
		if smart != "":
			return smart
	for rule in actor.ai_rules:
		var sid: String = rule.get("use", "")
		if sid == "" or not actor.action_ids().has(sid):
			continue
		if not engine.can_use(actor, sid)["ok"]:
			continue
		if conditions_met(engine, actor, target, rule.get("if", [])):
			return sid
	return best_damage_skill(engine, actor, target)


## What a smart enemy (Normal and Hardcore) does before its rule list, or "" to follow the rules:
## 1. Take the kill: a move that is expected to finish you.
## 2. Wait out a wall: while you are immune or behind Shield Wall / Divine Protection / a big barrier, use a move that
##    does no direct damage (a buff, a heal, a curse, Defend) instead of hitting into it.
## 3. Time the big one: wind up a telegraphed move when your interrupt will not be ready in time (half the time).
static func smart_choice(engine: BattleEngine, actor: Fighter, target: Fighter) -> String:
	var db := GameDB.get_db()
	var usable: Array = actor.action_ids().filter(func(sid: String) -> bool: return engine.can_use(actor, sid)["ok"])
	var kill := ""
	var kill_val := 0.0
	for sid: String in usable:
		if db.get_skill(sid).get("wind_up", false):
			continue
		var v := engine.estimate_damage(actor, target, sid)
		if v >= target.hp and v > kill_val:
			kill = sid
			kill_val = v
	if kill != "":
		return kill
	if _walled(target):
		for sid: String in usable:
			if sid != "strike" and not _deals_damage(db.get_skill(sid)):
				return sid
	for sid: String in usable:
		if db.get_skill(sid).get("wind_up", false) and not _can_interrupt_soon(engine, target) and engine.rng.randf() < 0.5:
			return sid
	return ""


static func _walled(target: Fighter) -> bool:
	if target.has_status_kind("immune"):
		return true
	var db := GameDB.get_db()
	for s in target.statuses_of_kind("damage_taken_mod"):
		if float(db.get_status(s["id"]).get("pct", 0.0)) <= -0.35 and int(s["turns"]) >= 1:
			return true
	var soak := 0
	for s in target.statuses_of_kind("absorb"):
		soak += int(s["magnitude"])
	return soak >= 0.15 * target.max_hp


static func _deals_damage(skill: Dictionary) -> bool:
	for eff in skill.get("effects", []):
		if eff.get("type", "") == "damage":
			return true
	return false


## True if the target has an interrupt it can use on its next turn.
static func _can_interrupt_soon(engine: BattleEngine, target: Fighter) -> bool:
	var db := GameDB.get_db()
	for sid in target.action_ids():
		for eff in db.get_skill(sid).get("effects", []):
			if eff.get("type", "") == "interrupt" and target.cooldown_left(sid) <= 1:
				return true
	return false


static func best_damage_skill(engine: BattleEngine, actor: Fighter, target: Fighter) -> String:
	var best := ""
	var best_val := 0.0
	for sid in actor.action_ids():
		if not engine.can_use(actor, sid)["ok"]:
			continue
		var v := engine.estimate_damage(actor, target, sid)
		if v > best_val:
			best_val = v
			best = sid
	if best != "":
		return best
	if actor.action_ids().has("strike"):
		return "strike"
	return "defend"


static func conditions_met(engine: BattleEngine, actor: Fighter, target: Fighter, conds: Array) -> bool:
	for c in conds:
		if not _check(engine, actor, target, c):
			return false
	return true


static func _check(engine: BattleEngine, actor: Fighter, target: Fighter, c: Dictionary) -> bool:
	var value: float = float(c.get("value", 0))
	match c.get("cond", ""):
		"self_hp_below":
			return actor.hp_frac() < value
		"self_hp_above":
			return actor.hp_frac() > value
		"target_hp_below":
			return target != null and target.hp_frac() < value
		"target_has_status":
			return target != null and target.has_status(c.get("status", ""))
		"target_lacks_status":
			return target != null and not target.has_status(c.get("status", ""))
		"self_has_status":
			return actor.has_status(c.get("status", ""))
		"self_lacks_status":
			return not actor.has_status(c.get("status", ""))
		"target_casting":
			return target != null and not target.casting.is_empty()
		"self_resource_above":
			return actor.resource > value
		"turn_at_least":
			return actor.turns_taken >= int(value)
		"chance":
			return engine.rng.randf() < value
		"leader_hp_below":   # 0.68: a helper heals the one it serves
			var lead := engine.get_fighter(actor.summoned_by)
			return lead != null and lead.is_alive() and lead.hp_frac() < value
		"target_has_flag":
			return target != null and target.flags.get(String(c.get("flag", "")), false)
		"target_lacks_flag":
			return target != null and not target.flags.get(String(c.get("flag", "")), false)
		_:
			push_warning("Unknown AI condition: %s" % c.get("cond", ""))
			return false
