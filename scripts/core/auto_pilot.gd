class_name AutoPilot
extends RefCounted
## A reasonable "average player" policy for the balance simulator (and a future auto-battle option).


const INTERRUPTS := ["pummel", "rebuke", "counterspell", "hammer_of_justice", "shield_bash"]
const DEFENSIVES := ["shield_wall", "divine_protection", "ice_block", "frost_barrier"]


## Spends a character's talent points the way an average player might: first an interrupt and a defensive (tier I
## abilities), then every other ability as tiers open, then upgrades and passives, deepest tier first.
static func spend_talents(c: CharacterData) -> void:
	var nodes: Array = c.talent_tree().get("nodes", [])
	var score := func(n: Dictionary) -> int:
		var rank := c.talent_rank(n["id"])
		var s := 0
		if n.get("skill", "") != "" and rank == 0:
			var skill := GameDB.get_db().get_skill(n["skill"])
			s = 300 - 10 * int(n.get("tier", 0))
			if INTERRUPTS.has(n["skill"]) or DEFENSIVES.has(n["skill"]) or "defensive" in skill.get("tags", []):
				s += 50
			if "heal" in skill.get("tags", []) and not c.known_skills().any(func(k: String) -> bool:
					return "heal" in GameDB.get_db().get_skill(k).get("tags", [])):
				s += 60   # the first heal matters most over a long run
		else:
			s = 100 + 10 * int(n.get("tier", 0)) - 5 * rank
		return s
	while c.talent_points_unspent() > 0:
		var best: Dictionary = {}
		var best_score := -1
		for n: Dictionary in nodes:
			if not c.can_learn_talent(n["id"])["ok"]:
				continue
			var sc: int = score.call(n)
			if sc > best_score:
				best_score = sc
				best = n
		if best.is_empty() or not c.learn_talent(best["id"]):
			return


static func choose(engine: BattleEngine, actor: Fighter) -> String:
	var target := engine.first_opponent(actor)
	if target != null and target.cornered:
		return "defend"   # 0.73: the only move that wins is a quiet one
	var usable := func(sid: String) -> bool:
		if target != null and target.listens and target.heard_skill == sid:   # 0.68: Zark would turn it back
			return false
		return actor.action_ids().has(sid) and engine.can_use(actor, sid)["ok"]

	# 1. Finisher as soon as it's ready.
	if actor.finisher != "" and usable.call(actor.finisher):
		return actor.finisher

	# 2. Enemy is winding up: interrupt it, else stun, else brace.
	if target != null and not target.casting.is_empty():
		for sid in INTERRUPTS:
			if usable.call(sid):
				return sid
		for sid: String in actor.action_ids():
			if "interrupt" in GameDB.get_db().get_skill(sid).get("tags", []) and usable.call(sid):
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
	if hp < 0.45 and actor.charges >= 3 and usable.call("mending_light"):   # else Verdict (0.36)
		return "mending_light"
	if hp < 0.35:
		if actor.charges >= 2 and usable.call("mending_light"):
			return "mending_light"
		for sid in ["flash_of_light", "frost_barrier", "use_potion"]:
			if usable.call(sid) and not (sid == "frost_barrier" and actor.has_status("frost_barrier")):
				return sid
	if actor.class_id == "mage" and hp < 0.75 and usable.call("frost_barrier") and not actor.has_status("frost_barrier"):
		return "frost_barrier"

	# 3a. Spec skills say when they are worth it (skills.json "ai": hp_below, hp_above, self_missing, target_missing,
	# self_debuffed); heals with a "when" (Holy Shock) are used once they would heal and we are hurt.
	var hinted := _hinted(engine, actor, target, usable)
	if hinted != "":
		return hinted

	# 3b. A proc is up: spend it (Divine Purpose only when a heal is useful).
	for sid in actor.action_ids():
		if engine.proc_for(actor, sid).is_empty() or not usable.call(sid):
			continue
		if sid == "mending_light" and actor.hp_frac() > 0.5:
			continue
		return sid

	# 3c. A heavy hit is announced: use a defensive cooldown (a free one at once, one that costs the turn only when hurt).
	if target != null and target.intent != "" and target.habits_known:   # 0.69: only a move it can read
		var est := engine.estimate_damage(target, actor, target.intent)
		if est >= BattleEngine.HEAVY_INTENT_FRAC * actor.max_hp:
			var brace := _defensive(actor, usable)
			if brace != "" and (GameDB.get_db().get_skill(brace).get("free_action", false) or actor.hp_frac() < 0.6):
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

	# 5b. Shots: the opening volley, flying foes, and foes whose thorns would throw a melee blow back.
	if target != null and usable.call("shot"):
		var top := EnemyAI.best_damage_skill(engine, actor, target)
		var ratio := engine.estimate_damage(actor, target, "shot") / maxf(engine.estimate_damage(actor, target, top), 1.0)
		if target.airborne or target.has_status_kind("reflect") or (not actor.used_once.has("volley") and ratio >= 0.8):
			return "shot"

	# 6. Interrupts and Momentum side-skills are wasted as plain attacks; keep them for wind-ups or their hint.
	var best := EnemyAI.best_damage_skill(engine, actor, target)
	if not usable.call(best):   # 0.68: the best hit is the one Zark heard: take the next best
		var alt_v := -1.0
		best = "defend"
		for sid: String in actor.action_ids():
			var v := engine.estimate_damage(actor, target, sid)
			if usable.call(sid) and v > alt_v:
				alt_v = v
				best = sid
	var db := GameDB.get_db()
	var hold := func(sid: String) -> bool:
		var sk := db.get_skill(sid)
		return sid in INTERRUPTS or "interrupt" in sk.get("tags", []) or (sk.has("momentum_cost") and sid != actor.finisher)
	if hold.call(best):
		for sid: String in actor.action_ids():
			if not hold.call(sid) and engine.estimate_damage(actor, target, sid) > 0.0 and usable.call(sid):
				return sid
	return best


## Who a sensible player hits when there are several foes: a foe winding up a cast first, then the weakest (so a
## boss's summoned helpers go down quickly). Null when no foe is standing.
static func aim(engine: BattleEngine, actor: Fighter) -> Fighter:
	var living := engine.opponents_of(actor).filter(func(f: Fighter) -> bool: return f.is_alive())
	if living.is_empty():
		return null
	living.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.hp < b.hp)
	var caster := living.filter(func(f: Fighter) -> bool: return not f.casting.is_empty())
	return caster[0] if not caster.is_empty() else living[0]


static func _defensive(actor: Fighter, usable: Callable) -> String:
	for sid in DEFENSIVES:
		if usable.call(sid) and not actor.has_status(sid):
			return sid
	return ""



static func _hinted(engine: BattleEngine, actor: Fighter, target: Fighter, usable: Callable) -> String:
	var db := GameDB.get_db()
	for sid in actor.action_ids():
		var sk := db.get_skill(sid)
		if not usable.call(sid):
			continue
		var ai: Dictionary = sk.get("ai", {})
		if ai.is_empty():
			if actor.hp_frac() < 0.5 and sk.get("effects", []).any(func(e): return e.get("type", "") == "heal" \
					and e.has("when") and engine.effect_applies(actor, e)):
				return sid
			continue
		if ai.has("hp_below") and actor.hp_frac() >= float(ai["hp_below"]):
			continue
		if ai.has("hp_above") and actor.hp_frac() <= float(ai["hp_above"]):
			continue
		if ai.has("self_missing") and actor.has_status(ai["self_missing"]):
			continue
		if ai.has("target_missing") and (target == null or target.has_status(ai["target_missing"])):
			continue
		if ai.has("recent_taken_above") and actor.recent_taken() < float(ai["recent_taken_above"]) * actor.max_hp:
			continue
		if ai.has("charges_at_least") and actor.charges < int(ai["charges_at_least"]) \
				and not (target != null and target.hp_frac() < 0.2 and actor.charges > 0):
			continue
		if ai.has("target_dots_at_least") and (target == null or engine.dot_count(target) < int(ai["target_dots_at_least"])):
			continue
		if ai.get("self_debuffed", false) and not actor.statuses.any(func(st): return db.get_status(st["id"]).get("debuff", false)):
			continue
		return sid
	return ""
