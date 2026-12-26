class_name GearSets
extends RefCounted
## Boss gear sets (0.50, data/sets.json): one four-piece set per class. Two pieces worn give a stat bonus, all four an
## effect. Pieces never drop at random: they come from delve tier clears and bounty elites, missing pieces first.

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open("res://data/sets.json", FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_data = parsed
	return _data


static func def(set_id: String) -> Dictionary:
	return (data().get("sets", {}) as Dictionary).get(set_id, {})


## The set of `item` ("" if none).
static func set_of(item: Dictionary) -> String:
	return String(item.get("set", ""))


## The set for the hero's class ("" for a Wanderer).
static func for_class(c: CharacterData) -> String:
	var sets: Dictionary = data().get("sets", {})
	for id: String in sets:
		if String(sets[id].get("class", "")) == c.class_id:
			return id
	return ""


## Pieces of `set_id` the hero wears.
static func worn(c: CharacterData, set_id: String) -> int:
	var n := 0
	for slot in CharacterData.SLOTS:
		var id := String(c.equipped.get(slot, ""))
		if id != "" and set_of(GameDB.get_db().get_item(id)) == set_id:
			n += 1
	return n


## The bonuses in force: [{"set", "pieces", "stats", "mods", "text"}].
static func active(c: CharacterData) -> Array:
	var out: Array = []
	var sets: Dictionary = data().get("sets", {})
	for id: String in sets:
		var n := worn(c, id)
		if n < 2:
			continue
		var bonuses: Dictionary = sets[id].get("bonuses", {})
		for k: String in bonuses:
			if n >= int(k):
				var b: Dictionary = (bonuses[k] as Dictionary).duplicate()
				b["set"] = id
				b["pieces"] = int(k)
				out.append(b)
	return out


## Base ids of the set's pieces the hero has (worn or in the bag).
static func owned(c: CharacterData, set_id: String) -> Array:
	var have: Array = []
	var ids: Array = c.inventory.keys() + c.equipped.values()
	for id: Variant in ids:
		var base := Loot.base_of(String(id))
		if set_of(GameDB.get_db().get_item(base)) == set_id and not have.has(base):
			have.append(base)
	return have


static func missing(c: CharacterData, set_id: String) -> Array:
	var have := owned(c, set_id)
	return (def(set_id).get("pieces", []) as Array).filter(func(p: Variant) -> bool: return not have.has(p))


## Rolls `chance` for a piece of the hero's set; on a hit, a piece they lack goes into the bag. Returns its id or "".
static func grant(c: CharacterData, rng: RandomNumberGenerator, chance: float) -> String:
	var sid := for_class(c)
	if sid == "" or c.level < CharacterData.ENDGAME_LEVEL:
		return ""
	var pool := missing(c, sid)
	if pool.is_empty() or rng.randf() >= chance:
		return ""
	return c.gain_item(String(pool[rng.randi_range(0, pool.size() - 1)]), rng)


static func delve_chance(tier: int) -> float:
	var d: Dictionary = data().get("drops", {})
	return clampf(float(d.get("delve_base", 0.5)) + float(d.get("delve_per_tier", 0.15)) * (tier - 1), 0.0, 1.0) if tier > 0 else 0.0


static func elite_chance() -> float:
	return float((data().get("drops", {}) as Dictionary).get("elite", 0.5))


## Tooltip lines for a set piece: the set's name and count, each bonus (✓ when in force). Plain text.
static func summary(item: Dictionary, c: CharacterData) -> String:
	var sid := set_of(item)
	if sid == "":
		return ""
	var d := def(sid)
	var n := worn(c, sid) if c != null else 0
	var pieces: Array = d.get("pieces", [])
	var lines: Array = ["Set: %s (%d/%d worn)" % [d.get("name", sid), n, pieces.size()]]
	var bonuses: Dictionary = d.get("bonuses", {})
	for k: String in bonuses:
		lines.append("%s %s pieces: %s" % ["✓" if n >= int(k) else "·", k, bonuses[k].get("text", "")])
	return "\n".join(lines)
