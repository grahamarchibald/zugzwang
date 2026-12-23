class_name DuelHall
extends RefCounted
## The Duel Hall in Eisenfurt (data/duel_hall.json; design in docs/ROADMAP.md, rules in docs/DESIGN.md §16).
## A ladder of duellists who are heroes like you (class, spec, talents, gear; built with Playtest.build) and fight with
## the AutoPilot plus a personality. Ranks are chess pieces: everyone joins as a Bauer. In each tier beat two of the
## three challengers, then the rank-holder, to be promoted; the last tier is one bout against the Großmeister. Falk, the
## rival, has one bout per tier. Bouts start at full health with one potion from the hall, cost nothing when lost, and
## never kill (not even on Hardcore). Wins pay Marken, spent at the quartermaster. A weekly modifier (by the real date)
## changes the rules of every bout.
##
## A bout is {"kind": "ladder" | "rival" | "practice", "id": duellist id ("falk" for the rival)}.

const RIVAL_ID := "falk"
## The ladder is cleared once the hero holds the Großmeister title (rank = number of tiers).
const STYLES := ["aggressive", "turtle", "burst", "control", "balanced"]


static func data() -> Dictionary:
	return GameDB.get_db().duel


static func tiers() -> Array:
	return data().get("tiers", [])


static func tier(i: int) -> Dictionary:
	var t := tiers()
	return t[clampi(i, 0, t.size() - 1)]


static func duellist(id: String) -> Dictionary:
	return data().get("duellists", {}).get(id, {})


static func joined(c: CharacterData) -> bool:
	return bool(c.duel.get("joined", false))


static func join(c: CharacterData) -> void:
	c.duel["joined"] = true
	for k in ["rank", "rival", "marken", "wins", "losses", "week"]:
		if not c.duel.has(k):
			c.duel[k] = -1 if k == "week" else 0
	if not c.duel.has("beaten"):
		c.duel["beaten"] = {}


## Tier index the hero is fighting in (0 = Bauer); tiers().size() once they are Großmeister.
static func rank(c: CharacterData) -> int:
	return int(c.duel.get("rank", 0))


static func marken(c: CharacterData) -> int:
	return int(c.duel.get("marken", 0))


static func cleared(c: CharacterData) -> bool:
	return rank(c) >= tiers().size()


## The rank the hero holds: the piece of the tier they fight in (Großmeister once the ladder is cleared).
static func rank_name(c: CharacterData) -> String:
	return String(tier(mini(rank(c), tiers().size() - 1))["de"])


## "Springer of Eisenfurt", or "" before joining the hall.
static func title(c: CharacterData) -> String:
	if not joined(c):
		return ""
	return "%s of Eisenfurt" % rank_name(c)


static func beaten(c: CharacterData, id: String) -> int:
	return int((c.duel.get("beaten", {}) as Dictionary).get(id, 0))


## Can this bout be fought now? {"ok": bool, "why": String}
static func can_fight(c: CharacterData, bout: Dictionary) -> Dictionary:
	var id := String(bout.get("id", ""))
	match String(bout.get("kind", "ladder")):
		"rival":
			var i := rival_bout(c)
			if i < 0:
				return {"ok": false, "why": "Falk has no bout for you right now."}
			return {"ok": true, "why": ""}
		"practice":
			if beaten(c, id) <= 0:
				return {"ok": false, "why": "Beat them on the ladder first."}
			return {"ok": true, "why": ""}
	var d := duellist(id)
	if d.is_empty():
		return {"ok": false, "why": "No such duellist."}
	var t := int(d["tier"])
	if t > rank(c):
		return {"ok": false, "why": "Reach %s first." % tier(t)["de"]}
	if beaten(c, id) > 0:
		return {"ok": false, "why": "Already beaten: fight them again in the practice ring."}
	if d.get("holder", false):
		if t < rank(c):
			return {"ok": false, "why": "You hold this rank already."}
		var need := challengers_needed(t)
		if challengers_beaten(c, t) < need:
			return {"ok": false, "why": "Beat %d of the %d challengers first." % [need, (tier(t)["challengers"] as Array).size()]}
	return {"ok": true, "why": ""}


## How many of a rank's challengers you must beat before its holder will fight you (two of three: a challenger who
## counters your class can be left for later; they stay open, and still pay their first win, after promotion).
static func challengers_needed(t: int) -> int:
	return mini(int(data().get("challengers_needed", 2)), (tier(t).get("challengers", []) as Array).size())


static func challengers_beaten(c: CharacterData, t: int) -> int:
	var n := 0
	for ch in tier(t).get("challengers", []):
		if beaten(c, ch) > 0:
			n += 1
	return n


## Which rival bout is open (0..tiers-1), or -1: one per tier, open once you have beaten a challenger of that tier
## (at once in the last tier). A bout you skipped stays open after you are promoted.
static func rival_bout(c: CharacterData) -> int:
	var done := int(c.duel.get("rival", 0))
	if done >= tiers().size():
		return -1
	if done < rank(c):
		return done
	if done > rank(c):
		return -1
	var t := tier(done)
	if (t.get("challengers", []) as Array).is_empty():
		return done
	for ch in t["challengers"]:
		if beaten(c, ch) > 0:
			return done
	return -1


## Falk's class is never the hero's; his specialisation is fixed for his class.
static func rival_def(c: CharacterData) -> Dictionary:
	var r: Dictionary = data().get("rival", {})
	var cls := String(r.get("class_for", {}).get(c.class_id, "warrior"))
	var bout := clampi(int(c.duel.get("rival", 0)), 0, tiers().size() - 1)
	var line: Dictionary = r.get("bouts", [])[bout]
	return {"name": r.get("name", "Falk"), "tier": bout, "holder": false, "class": cls,
		"spec": String(r.get("spec_for", {}).get(cls, "")), "pick": int(r.get("pick_for", {}).get(cls, 0)), "style": r.get("style", "balanced"), "look": r.get("look", {}),
		"de": line["de"], "en": line["en"], "intro": line.get("intro", ""), "win": line["win"], "lose": line["lose"]}


## The duellist behind a bout (the rival's definition is built for the hero).
## A duellist with "build_for" (the Großmeister) picks a build against the hero's class.
static func def_for(c: CharacterData, bout: Dictionary) -> Dictionary:
	if String(bout.get("kind", "")) == "rival" or String(bout.get("id", "")) == RIVAL_ID:
		return rival_def(c)
	var d := duellist(String(bout.get("id", "")))
	var b: Array = d.get("build_for", {}).get(c.class_id, [])
	if b.size() == 3:
		d = d.duplicate()
		d["class"] = b[0]
		d["spec"] = b[1]
		d["pick"] = b[2]
	return d


## Health and damage multiplier for a duellist: the tier's power, a holder's or the rival's bonus.
static func power(def: Dictionary, rival: bool) -> float:
	var p := float(tier(int(def.get("tier", 0)))["power"])
	if def.get("holder", false):
		p += float(data().get("holder_power", 0.0))
	if rival:
		p += float(data().get("rival_power", 0.0))
	return p


## A duellist as a hero: their class, spec, gear for their tier and talents, at the hero's level plus the tier's.
static func make_hero(c: CharacterData, def: Dictionary) -> CharacterData:
	if c == null or def.is_empty():
		return null
	var cls := String(def.get("class", ""))
	if cls == "" or GameDB.get_db().get_class_def(cls).is_empty():
		return null
	var t := tier(int(def.get("tier", 0)))
	var lvl := clampi(c.level + int(t["level"]), 1, CharacterData.MAX_LEVEL)
	var pick := int(def["pick"]) if def.has("pick") else absi(hash(String(def.get("name", "")))) % 3
	var h := Playtest.build(cls, lvl, String(def.get("spec", "")), String(t["gear"]), "auto", c.difficulty, pick)
	h.char_name = String(def.get("name", "Duellist"))
	for k in (def.get("look", {}) as Dictionary).keys():
		h.appearance[k] = def["look"][k]
	return h


## The duellist's battle fighter: team 1, played by DuelHall.ai_choose, scaled by power and the hero's difficulty,
## with one potion and this week's modifier.
static func make_fighter(c: CharacterData, bout: Dictionary, unix_time: float = -1.0) -> Fighter:
	if c == null:
		return null
	var def := def_for(c, bout)
	var hero := make_hero(c, def)
	if hero == null:
		return null
	var rival := String(bout.get("kind", "")) == "rival" or String(bout.get("id", "")) == RIVAL_ID
	var f := hero.to_fighter(1, "e1")
	f.is_player = false
	f.ai_style = String(def.get("style", "balanced"))
	var t := tier(int(def.get("tier", 0)))
	var p := power(def, rival)
	var diff := Difficulty.def(c.difficulty)
	var hp_mult := p * (float(diff["hp"]) if c.difficulty == "story" else 1.0)
	f.max_hp = maxi(1, roundi(f.max_hp * hp_mult))
	f.hp = f.max_hp
	var dmg := p - 1.0
	if c.difficulty == "story":
		dmg += float(diff["damage"]) - 1.0
	f.mods["difficulty_damage_pct"] = float(f.mods.get("difficulty_damage_pct", 0.0)) + dmg
	f.ai_careless = float(t.get("careless", 0.0)) + (float(diff["careless"]) if c.difficulty == "story" else 0.0)
	f.is_boss = bool(def.get("holder", false))
	_ring_rules(f, unix_time)
	return f


## The hero's fighter for a bout: full health and resource, one potion from the hall, this week's modifier.
static func prepare_player(c: CharacterData, unix_time: float = -1.0) -> Fighter:
	if c == null:
		return null
	var keep := Vector2(c.hp_frac, c.mana_frac)
	c.hp_frac = 1.0
	c.mana_frac = 1.0
	var f := c.to_fighter(0, "p1")
	c.hp_frac = keep.x
	c.mana_frac = keep.y
	_ring_rules(f, unix_time)
	return f


## Ring rules for both sides: one potion, this week's modifier, and the ring's tuning (data "ring_class" and
## "ring_spec", added together): hero against hero plays differently from hero against monster, so each class and
## specialisation gets a health / damage / healing adjustment that applies only in the hall, to the hero and to
## duellists alike.
static func _ring_rules(f: Fighter, unix_time: float) -> void:
	var tune := {"hp": 0.0, "damage": 0.0, "heal": 0.0}
	for ct: Dictionary in [data().get("ring_class", {}).get(f.class_id, {}), data().get("ring_spec", {}).get(f.spec_id, {})]:
		for k in tune.keys():
			tune[k] += float(ct.get(k, 0.0))
	f.max_hp = maxi(1, roundi(f.max_hp * (1.0 + tune["hp"])))
	f.hp = f.max_hp
	f.mods["difficulty_damage_pct"] = float(f.mods.get("difficulty_damage_pct", 0.0)) + tune["damage"]
	f.mods["heal_done_pct"] = float(f.mods.get("heal_done_pct", 0.0)) + tune["heal"]
	var m := modifier(unix_time)
	f.consumables = {"health_potion": 1}
	f.consumable_max = int(m.get("potions", 1))
	for k in (m.get("mods", {}) as Dictionary).keys():
		var v: Variant = m["mods"][k]
		if v is Dictionary:
			var into: Dictionary = (f.mods.get(k, {}) as Dictionary).duplicate()
			for sk in (v as Dictionary).keys():
				into[sk] = float(into.get(sk, 0.0)) + float(v[sk])
			f.mods[k] = into
		else:
			f.mods[k] = float(f.mods.get(k, 0.0)) + float(v)


## Weeks since 1970 counted from Mondays (1 January 1970 was a Thursday).
static func week_number(unix_time: float = -1.0) -> int:
	var t := Time.get_unix_time_from_system() if unix_time < 0.0 else unix_time
	return floori((t / 86400.0 + 3.0) / 7.0)


## This week's modifier (changes every Monday).
static func modifier(unix_time: float = -1.0) -> Dictionary:
	var mods: Array = data().get("modifiers", [])
	if mods.is_empty():
		return {}
	return mods[posmod(week_number(unix_time), mods.size())]


## Marken a win would pay: a first win pays the tier's (double for a holder), the rival a bonus, a rematch a little.
static func marken_for(c: CharacterData, bout: Dictionary) -> int:
	var kind := String(bout.get("kind", "ladder"))
	if kind == "practice":
		return int(data().get("practice_marken", 3))
	var def := def_for(c, bout)
	var base := int(tier(int(def.get("tier", 0)))["marken"])
	if kind == "rival":
		return base + int(data().get("rival_marken", 15))
	return base * (2 if def.get("holder", false) else 1)


## Records a bout. Returns {"won", "marken", "weekly", "promoted", "title", "line", "name"}.
static func finish(c: CharacterData, bout: Dictionary, won: bool, unix_time: float = -1.0) -> Dictionary:
	join(c)
	var def := def_for(c, bout)
	var kind := String(bout.get("kind", "ladder"))
	var out := {"won": won, "marken": 0, "weekly": 0, "promoted": false, "title": "", "name": def.get("name", ""),
		"line": def.get("lose", "") if won else def.get("win", "")}
	if not won:
		c.duel["losses"] = int(c.duel.get("losses", 0)) + 1
		return out
	c.duel["wins"] = int(c.duel.get("wins", 0)) + 1
	var gain := marken_for(c, bout)
	var week := week_number(unix_time)
	if int(c.duel.get("week", -1)) != week:
		c.duel["week"] = week
		out["weekly"] = int(data().get("weekly_marken", 20))
		gain += int(out["weekly"])
	match kind:
		"rival":
			c.duel["rival"] = int(c.duel.get("rival", 0)) + 1
			var b: Dictionary = c.duel["beaten"]
			b[RIVAL_ID] = int(b.get(RIVAL_ID, 0)) + 1
		"practice":
			var b: Dictionary = c.duel["beaten"]
			b[String(bout["id"])] = int(b.get(String(bout["id"]), 0)) + 1
		_:
			var b: Dictionary = c.duel["beaten"]
			b[String(bout["id"])] = int(b.get(String(bout["id"]), 0)) + 1
			if def.get("holder", false) and int(def["tier"]) == rank(c):
				c.duel["rank"] = rank(c) + 1
				out["promoted"] = true
				out["title"] = title(c)
	c.duel["marken"] = marken(c) + gain
	out["marken"] = gain
	return out


## The quartermaster's stock with what the hero can buy: [{item, marken, rank, ok, why}].
static func stock(c: CharacterData) -> Array:
	var out: Array = []
	for s: Dictionary in data().get("stock", []):
		var e := s.duplicate()
		e["marken"] = roundi(int(s["marken"]) * Renown.quartermaster_mult(c))   # Held der Marken: 10% off
		var why := ""
		if rank(c) < int(s["rank"]):
			why = "For %s and above." % tier(int(s["rank"]))["de"]
		elif marken(c) < int(e["marken"]):
			why = "Not enough Marken."
		elif String(s["item"]) != "health_potion" and (c.inventory.has(s["item"]) or c.equipped.values().has(s["item"])):
			why = "You have one."
		elif not c.has_room_for(String(s["item"])):
			why = "Your bag is full."
		e["ok"] = why == ""
		e["why"] = why
		out.append(e)
	return out


static func buy(c: CharacterData, item_id: String) -> bool:
	for s: Dictionary in stock(c):
		if String(s["item"]) == item_id and s["ok"]:
			c.duel["marken"] = marken(c) - int(s["marken"])
			c.add_item(item_id)
			if item_id != "health_potion" and not c.new_items.has(item_id):
				c.new_items.append(item_id)
			return true
	return false


# --------------------------------------------------------------------------- how duellists fight

## The AutoPilot's move, bent by the duellist's personality.
static func ai_choose(engine: BattleEngine, actor: Fighter) -> String:
	var base := AutoPilot.choose(engine, actor)
	var target := engine.first_opponent(actor)
	if target == null:
		return base
	var db := GameDB.get_db()
	var usable := func(sid: String) -> bool: return actor.action_ids().has(sid) and engine.can_use(actor, sid)["ok"]
	var r := engine.rng.randf()
	match actor.ai_style:
		"aggressive":
			# Rather hit than heal or brace while healthy.
			if actor.hp_frac() > 0.35 and not EnemyAI._deals_damage(db.get_skill(base)) and base != actor.finisher and r < 0.6:
				return EnemyAI.best_damage_skill(engine, actor, target)
		"turtle":
			# Hurt: brace for a Riposte, or put up a wall.
			if actor.hp_frac() < 0.55 and r < 0.4:
				var wall := AutoPilot._defensive(actor, usable)
				if wall != "":
					return wall
				if usable.call("defend"):
					return "defend"
		"burst":
			# Saves up, then spends on the biggest hit.
			if actor.resource_frac() >= 0.7 and r < 0.6:
				return EnemyAI.best_damage_skill(engine, actor, target)
		"control":
			# Prefers moves that leave a debuff on you.
			if r < 0.35:
				for sid in actor.action_ids():
					if usable.call(sid) and _debuffs(db.get_skill(sid)) and not _target_has_its_debuff(target, db.get_skill(sid)):
						return sid
	return base


static func _debuffs(skill: Dictionary) -> bool:
	if skill.get("target", "enemy") != "enemy":
		return false
	for eff in skill.get("effects", []):
		if eff.get("type", "") == "apply_status" and GameDB.get_db().get_status(String(eff.get("status", ""))).get("debuff", false):
			return true
	return false


static func _target_has_its_debuff(target: Fighter, skill: Dictionary) -> bool:
	for eff in skill.get("effects", []):
		if eff.get("type", "") == "apply_status" and target.has_status(String(eff.get("status", ""))):
			return true
	return false


## The words a duellist says before a bout: German (as reader words) with the English under it.
static func taunt(def: Dictionary) -> Dictionary:
	return {"de": String(def.get("de", "")), "en": String(def.get("en", ""))}


## Plays a bout out with the AutoPilot for the hero (balance checks and tests). {"wins", "runs", "rounds"}
static func quick_duel(c: CharacterData, bout: Dictionary, runs: int = 20, seed_base: int = 2000, unix_time: float = -1.0) -> Dictionary:
	var p0 := prepare_player(c, unix_time)
	var e0 := make_fighter(c, bout, unix_time)
	if p0 == null or e0 == null:
		var who := "hero" if p0 == null else "duellist '%s'" % String(bout.get("id", ""))
		var err := "DuelHall.quick_duel: missing fighter (%s)." % who
		push_error(err)
		return {"wins": 0, "runs": 0, "rounds": 0.0, "error": err}
	var wins := 0
	var rounds := 0
	for r in runs:
		var p := p0 if r == 0 else prepare_player(c, unix_time)
		var e := e0 if r == 0 else make_fighter(c, bout, unix_time)
		var eng := BattleEngine.new([p, e], seed_base + r)
		eng.start()
		if eng.over:
			break
		var guard := 0
		while not eng.over and guard < 1000:
			eng.advance()
			if eng.awaiting != null:
				if eng.awaiting == p:
					eng.act(AutoPilot.choose(eng, p))
				else:
					eng.ai_act()
			guard += 1
		if eng.winner_team == 0:
			wins += 1
		rounds += eng.round_num
	return {"wins": wins, "runs": runs, "rounds": float(rounds) / maxi(runs, 1)}
