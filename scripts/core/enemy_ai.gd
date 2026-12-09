class_name EnemyAI
extends RefCounted
## Rule-list AI: the first rule whose skill is usable and whose conditions all pass wins.
## Fallback: the usable skill with the best expected damage.
##
## Rule format (enemies.json): { "use": "skill_id", "if": [ { "cond": "...", ... }, ... ] }


static func choose(engine: BattleEngine, actor: Fighter) -> String:
	var target := engine.first_opponent(actor)
	for rule in actor.ai_rules:
		var sid: String = rule.get("use", "")
		if sid == "" or not actor.action_ids().has(sid):
			continue
		if not engine.can_use(actor, sid)["ok"]:
			continue
		if conditions_met(engine, actor, target, rule.get("if", [])):
			return sid
	return best_damage_skill(engine, actor, target)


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
		_:
			push_warning("Unknown AI condition: %s" % c.get("cond", ""))
			return false
