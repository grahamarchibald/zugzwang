class_name Bounties
extends RefCounted
## The Wardens' bounty board (0.49), in Mühlbach's market square and on the Eisenfurt quay. From level 10 it posts
## three contracts (four from Renown rank 5) drawn from data/bounties.json:
##   hunt  – kill N of a kind on some screens; while you hold it, those foes are emboldened (your level − 1),
##   rare  – the same for one rare, which then always shows,
##   elite – a named, much tougher foe appears on one screen until you beat it,
##   rule  – win N fights against level 7+ foes under a rule (no potion / barely hurt / in four rounds),
##   delve – clear the Deep Goldberg at a tier.
## Take a contract at the board, do it anywhere, and come back to either board to be paid (coins, Marken, renown).
## Contracts you haven't taken are replaced after `refresh_minutes` of play. State lives in CharacterData.bounty:
## {"posted": [ids], "posted_at": play seconds, "taken": {id: progress}, "recent": [ids], "claimed": n}.

const PATH := "res://data/bounties.json"
static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var v: Variant = JSON.parse_string(f.get_as_text())
			_data = v if v is Dictionary else {}
	return _data


static func def(id: String) -> Dictionary:
	for b: Dictionary in data().get("contracts", []):
		if String(b["id"]) == id:
			return b
	return {}


static func open_for(c: CharacterData) -> bool:
	return c.level >= int(data().get("min_level", 10))


static func posted(c: CharacterData) -> Array:
	return c.bounty.get("posted", [])


static func taken(c: CharacterData) -> Dictionary:
	return c.bounty.get("taken", {})


static func is_taken(c: CharacterData, id: String) -> bool:
	return taken(c).has(id)


static func target(id: String) -> int:
	return maxi(1, int(def(id).get("count", 1)))


static func progress(c: CharacterData, id: String) -> int:
	return int(taken(c).get(id, 0))


static func is_ready(c: CharacterData, id: String) -> bool:
	return is_taken(c, id) and progress(c, id) >= target(id)


## Fills the board (and swaps out untaken contracts after refresh_minutes of play). Call when the board is opened.
static func refresh(c: CharacterData, rng: RandomNumberGenerator) -> void:
	if not open_for(c):
		return
	if not c.bounty.has("posted"):
		c.bounty = {"posted": [], "posted_at": c.play_seconds, "taken": {}, "recent": [], "claimed": 0}
	var board: Array = c.bounty["posted"]
	if c.play_seconds - float(c.bounty.get("posted_at", 0.0)) >= float(data().get("refresh_minutes", 30)) * 60.0:
		for id in board.duplicate():
			if not is_taken(c, String(id)):
				board.erase(id)
				_remember(c, String(id))
		c.bounty["posted_at"] = c.play_seconds
	var pool: Array = []
	for b: Dictionary in data().get("contracts", []):
		var id := String(b["id"])
		if not (b.get("requires", []) as Array).all(func(q: String) -> bool: return c.quests_done.has(q)):
			continue   # 0.73: a contract for a place the hero hasn't reached yet
		if not board.has(id) and not (c.bounty.get("recent", []) as Array).has(id):
			pool.append(id)
	while board.size() < Renown.board_size(c) and not pool.is_empty():
		var pick: String = pool[rng.randi_range(0, pool.size() - 1)]
		pool.erase(pick)
		board.append(pick)


static func _remember(c: CharacterData, id: String) -> void:
	var recent: Array = c.bounty.get("recent", [])
	recent.append(id)
	while recent.size() > 4:
		recent.pop_front()
	c.bounty["recent"] = recent


static func take(c: CharacterData, id: String) -> bool:
	if not posted(c).has(id) or is_taken(c, id):
		return false
	if not c.bounty.has("taken"):
		c.bounty["taken"] = {}
	c.bounty["taken"][id] = 0
	return true


## Gives the contract up: its progress is lost and it leaves the board.
static func drop(c: CharacterData, id: String) -> void:
	taken(c).erase(id)
	posted(c).erase(id)
	_remember(c, id)


## What a contract pays this hero: {credits, marken, renown}.
static func pay(c: CharacterData, id: String) -> Dictionary:
	var p: Dictionary = data().get("pay", {}).get(String(def(id).get("type", "hunt")), {})
	return {"credits": roundi(int(p.get("credits", 0)) * Renown.coin_mult(c)),
		"marken": roundi(int(p.get("marken", 0)) * Renown.marken_mult(c)), "renown": int(p.get("renown", 0))}


## Pays a finished contract and takes it off the board. Returns the pay, or {} if it isn't finished.
static func claim(c: CharacterData, id: String, rng: RandomNumberGenerator = null) -> Dictionary:
	if not is_ready(c, id):
		return {}
	var p := pay(c, id)
	c.credits += int(p["credits"])
	c.duel["marken"] = DuelHall.marken(c) + int(p["marken"])
	c.add_xp(int(p["renown"]))
	p["ranks"] = c.renown_gained
	p["set_item"] = GearSets.grant(c, rng, GearSets.elite_chance()) if rng != null and String(def(id).get("type", "")) == "elite" else ""
	taken(c).erase(id)
	posted(c).erase(id)
	_remember(c, id)
	c.bounty["claimed"] = int(c.bounty.get("claimed", 0)) + 1
	return p


static func _active(c: CharacterData, type: String) -> Array:
	var out: Array = []
	for id: String in taken(c).keys():
		var b := def(id)
		if String(b.get("type", "")) == type and not is_ready(c, id):
			out.append(b)
	return out


## The level a roaming foe spawns at: a held hunt emboldens its kind on its screens (your level − 1).
static func foe_level(c: CharacterData, enemy_id: String, map_id: String, base_level: int) -> int:
	var base := String(GameDB.get_db().get_enemy(enemy_id).get("base_enemy", enemy_id))
	for type in ["hunt", "rare"]:
		for b: Dictionary in _active(c, type):
			if (String(b["enemy"]) == enemy_id or String(b["enemy"]) == base) and (b.get("maps", []) as Array).has(map_id):
				return maxi(base_level, c.level - 1)
	return base_level


## Whether a foe counts for a contract you hold (it wears the quest-foe crest).
static func is_target(c: CharacterData, enemy_id: String, map_id: String) -> bool:
	var base := String(GameDB.get_db().get_enemy(enemy_id).get("base_enemy", enemy_id)) if enemy_id != "" else ""
	for type in ["hunt", "rare"]:
		for b: Dictionary in _active(c, type):
			if (String(b["enemy"]) == enemy_id or (type == "hunt" and String(b["enemy"]) == base)) and (b.get("maps", []) as Array).has(map_id):
				return true
	return false


## Whether a rare must show (you hold its contract).
static func forces_rare(c: CharacterData, enemy_id: String, map_id: String) -> bool:
	return _active(c, "rare").any(func(b: Dictionary) -> bool:
		return String(b["enemy"]) == enemy_id and (b.get("maps", []) as Array).has(map_id))


## Elites waiting on a screen: [{key, enemy, name, level, at, bounty}].
static func elites_on(c: CharacterData, map_id: String) -> Array:
	var out: Array = []
	for b: Dictionary in _active(c, "elite"):
		if String(b["map"]) == map_id:
			out.append({"key": "bounty#" + String(b["id"]), "enemy": b["enemy"], "name": b["name"], "level": c.level,
				"at": b["at"], "bounty": b["id"], "wander": 40.0})
	return out


## The elite a roamer key belongs to ({} if none).
static func elite_for_key(key: String) -> Dictionary:
	return def(key.trim_prefix("bounty#")) if key.begins_with("bounty#") else {}


static func _bump(c: CharacterData, id: String) -> String:
	taken(c)[id] = mini(target(id), progress(c, id) + 1)
	var b := def(id)
	var note := ("Bounty done: %s. Collect your pay at a Wardens' board." % b["title"]) if is_ready(c, id) \
		else ("Bounty: %s %d/%d" % [b["title"], progress(c, id), target(id)])
	c.progress_notes.append(note)
	return note


## A kill on a screen: hunts and rares count it. Returns notes for the results screen.
static func credit_kill(c: CharacterData, enemy_id: String, map_id: String) -> Array:
	var notes: Array = []
	var base := String(GameDB.get_db().get_enemy(enemy_id).get("base_enemy", enemy_id))
	for b: Dictionary in _active(c, "hunt"):
		if (String(b["enemy"]) == enemy_id or String(b["enemy"]) == base) and (b.get("maps", []) as Array).has(map_id):
			notes.append(_bump(c, String(b["id"])))
	for b: Dictionary in _active(c, "rare"):
		if String(b["enemy"]) == enemy_id:
			notes.append(_bump(c, String(b["id"])))
	return notes


## A won fight: rule contracts and elites. `fight` = {foe_level, potions, hp_lost, rounds, roamer, quick}.
static func credit_fight(c: CharacterData, fight: Dictionary) -> Array:
	var notes: Array = []
	var key := String(fight.get("roamer", ""))
	if key.begins_with("bounty#") and is_taken(c, key.trim_prefix("bounty#")):
		notes.append(_bump(c, key.trim_prefix("bounty#")))
	if bool(fight.get("quick", false)) or int(fight.get("foe_level", 0)) < 7:
		return notes   # rules want a real fight against a real foe
	for b: Dictionary in _active(c, "rule"):
		var ok := false
		match String(b["rule"]):
			"no_potion":
				ok = int(fight.get("potions", 0)) == 0
			"unhurt":
				ok = float(fight.get("hp_lost", 1.0)) < 0.25
			"swift":
				ok = int(fight.get("rounds", 99)) <= 4
		if ok:
			notes.append(_bump(c, String(b["id"])))
	return notes


## A delve cleared at `tier`.
static func credit_delve(c: CharacterData, tier: int) -> Array:
	var notes: Array = []
	for b: Dictionary in _active(c, "delve"):
		if tier >= int(b.get("tier", 1)):
			notes.append(_bump(c, String(b["id"])))
	return notes


## Contracts for the journal and tracker: [{id, title, text, progress, target, ready}].
static func summary(c: CharacterData) -> Array:
	var out: Array = []
	for id: String in taken(c).keys():
		var b := def(id)
		if b.is_empty():
			continue
		out.append({"id": id, "title": b["title"], "text": b["text"], "progress": progress(c, id), "target": target(id),
			"ready": is_ready(c, id), "type": b["type"]})
	return out
