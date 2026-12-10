class_name AutoPilot
extends RefCounted
## A reasonable "average player" policy for the balance simulator (and a future auto-battle option).


const INTERRUPTS := ["pummel", "rebuke", "counterspell", "hammer_of_justice"]
const DEFENSIVES := ["shield_wall", "divine_protection", "ice_block", "frost_barrier"]


static func choose(engine: BattleEngine, actor: Fighter) -> String:
	var target := engine.first_opponent(actor)
	var usable := func(sid: String) -> bool:
		return actor.action_ids().has(sid) and engine.can_use(actor, sid)["ok"]

	# 1. Finisher as soon as it's ready.
	if actor.finisher != "" and usable.call(actor.finisher):
		return actor.finisher

	# 2. Enemy is winding up: interrupt it, else stun, else brace.
	if target != null and not target.casting.is_empty():
		for sid in INTERRUPTS:
			if usable.call(sid):
				return sid
		if target.get_status("chill").get("stacks", 0) == 2 and usable.call("frostbolt"):
			return "frostbolt"  # third stack freezes and interrupts
		var cast := GameDB.get_db().get_skill(target.casting["skill"])
		if cast.get("target", "enemy") == "enemy":
			var brace := _defensive(actor, usable)
			if brace != "":
				return brace
			if usable.call("defend"):
				return "defend"

	# 3. Survival.
	var hp := actor.hp_frac()
	if actor.statuses.any(func(st): return GameDB.get_db().get_status(st["id"]).get("kind", "") == "dot") \
			and hp < 0.5 and usable.call("divine_protection"):
		return "divine_protection"
	if hp < 0.6 and actor.charges >= 3 and usable.call("mending_light"):
		return "mending_light"
	if hp < 0.35:
		if actor.charges >= 2 and usable.call("mending_light"):
			return "mending_light"
		for sid in ["flash_of_light", "frost_barrier", "use_potion"]:
			if usable.call(sid) and not (sid == "frost_barrier" and actor.has_status("frost_barrier")):
				return sid
	if actor.class_id == "mage" and hp < 0.75 and usable.call("frost_barrier") and not actor.has_status("frost_barrier"):
		return "frost_barrier"

	# 3b. A proc is up: spend it (Divine Purpose only when a heal is useful).
	for sid in actor.action_ids():
		if engine.proc_for(actor, sid).is_empty() or not usable.call(sid):
			continue
		if sid == "mending_light" and actor.hp_frac() > 0.75:
			continue
		return sid

	# 3c. A heavy hit is announced and we're hurt: use a defensive cooldown.
	if target != null and target.intent != "" and actor.hp_frac() < 0.6:
		var est := engine.estimate_damage(target, actor, target.intent)
		if est >= BattleEngine.HEAVY_INTENT_FRAC * actor.max_hp:
			var brace := _defensive(actor, usable)
			if brace != "":
				return brace

	# 4. Resource management.
	if actor.resource_type == "mana" and actor.resource_frac() < 0.25 and usable.call("evocation"):
		return "evocation"

	# 5. Opening / setup moves.
	if usable.call("charge"):
		return "charge"
	if target != null:
		if usable.call("execute"):
			return "execute"
		if usable.call("battle_shout") and not actor.has_status("battle_shout"):
			return "battle_shout"
		if usable.call("rend") and not target.has_status("bleed") and target.hp_frac() > 0.3:
			return "rend"
		if usable.call("judgment") and not target.has_status("judged"):
			return "judgment"
		if usable.call("consecration") and not target.has_status("consecrated"):
			return "consecration"
		if usable.call("fire_blast") and target.has_status("burn"):
			return "fire_blast"
		if usable.call("intimidating_shout") and hp < 0.6:
			return "intimidating_shout"

	# 6. Interrupts are wasted as plain attacks; keep them for wind-ups.
	var best := EnemyAI.best_damage_skill(engine, actor, target)
	if best in INTERRUPTS:
		for sid in actor.action_ids():
			if sid not in INTERRUPTS and engine.estimate_damage(actor, target, sid) > 0.0 and usable.call(sid):
				return sid
	return best


static func _defensive(actor: Fighter, usable: Callable) -> String:
	for sid in DEFENSIVES:
		if usable.call(sid) and not actor.has_status(sid):
			return sid
	return ""

