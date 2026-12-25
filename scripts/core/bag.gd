class_name Bag
extends RefCounted
## 0.65: what the bag can do beyond holding things (docs/PLAN_BAG_TIPS.md).
## - Locks: a locked item is never dropped, never offered in "make room" lists and never sold by a sell-all button.
##   Heirlooms (legendary) and set pieces are locked without asking.
## - Filters and sorting for the bag grid, remembered per hero (CharacterData.bag_view).
## - Outgrown gear: worse than what you wear in everything that counts, or gear your class can never wear.
## - Buyback: what you sold at a shop this visit can be bought back at the price you got.
## - The stash (die Truhe): 40 slots in a chest at the Tatzelwurm and in Eisenfurt, one store shared by every hero on
##   the computer (stash.json beside the saves).
## - The key ring: quest pickups in progress (seals, pelts, lamp oil), which never take bag slots.

const FILTERS := ["all", "gear", "mine", "upgrades", "other"]
const FILTER_NAMES := {"all": "All", "gear": "Gear", "mine": "For me", "upgrades": "Upgrades", "other": "Junk & other"}
const SORTS := ["slot", "ilvl", "value", "newest"]
const SORT_NAMES := {"slot": "Slot", "ilvl": "Item level", "value": "Value", "newest": "Newest"}
## Rarities you are asked about before dropping.
const CONFIRM_RARITIES := ["rare", "epic", "legendary"]
const STASH_SLOTS := 40
const BUYBACK_MAX := 10


static func db() -> GameDB:
	return GameDB.get_db()


static func is_gear(item: Dictionary) -> bool:
	return String(item.get("slot", "")) in CharacterData.SLOTS


# --------------------------------------------------------------------------- locks

## Heirlooms and set pieces lock themselves when they come into the bag (CharacterData.add_item); you can unlock them.
static func auto_locked(item: Dictionary) -> bool:
	return String(item.get("rarity", "")) == "legendary" or String(item.get("set", "")) != ""


static func is_locked(c: CharacterData, item_id: String) -> bool:
	return c.locked.has(item_id)


## Locks or unlocks; returns the new state.
static func toggle_lock(c: CharacterData, item_id: String) -> bool:
	if c.locked.has(item_id):
		c.locked.erase(item_id)
		return false
	c.locked[item_id] = true
	return true


## Whether asking first is wise before dropping this (blue and better).
static func needs_confirm(item: Dictionary) -> bool:
	return String(item.get("rarity", "common")) in CONFIRM_RARITIES


# --------------------------------------------------------------------------- filters and sorting

static func matches(c: CharacterData, item_id: String, filter: String) -> bool:
	var item := db().get_item(item_id)
	match filter:
		"gear":
			return is_gear(item)
		"mine":
			if not is_gear(item):
				return false
			var r := String(c.can_equip(item_id)["reason"])
			return bool(c.can_equip(item_id)["ok"]) or r.begins_with("Requires level") or r.begins_with("Your weapon")
		"upgrades":
			return is_gear(item) and Loot.upgrade_sign(c, item) > 0 and not is_outgrown(c, item_id)
		"other":
			return not is_gear(item)
	return true


## The bag's squares for the grid: [{"id", "count"}] in the hero's chosen order, only those the filter keeps.
## Potions are not in the grid (they take no slot; the line under the bag counts them).
static func cells(c: CharacterData, filter: String = "all", sort: String = "slot") -> Array[Dictionary]:
	var ids: Array[String] = []
	for raw: Variant in c.inventory.keys():
		var id := String(raw)
		if int(c.inventory[raw]) > 0 and String(db().get_item(id).get("slot", "")) != "consumable" and matches(c, id, filter):
			ids.append(id)
	var slot_rank := func(it: Dictionary) -> int:
		var s := CharacterData.SLOTS.find(String(it.get("slot", "")))
		return s if s >= 0 else 100 + (0 if String(it.get("slot", "")) == "bag" else 1)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ia := db().get_item(a)
		var ib := db().get_item(b)
		var ka: Array
		var kb: Array
		match sort:
			"ilvl":
				ka = [-Loot.item_level(ia), slot_rank.call(ia)]
				kb = [-Loot.item_level(ib), slot_rank.call(ib)]
			"value":
				ka = [-Loot.sell_value(ia) * int(c.inventory[a]), slot_rank.call(ia)]
				kb = [-Loot.sell_value(ib) * int(c.inventory[b]), slot_rank.call(ib)]
			"newest":
				ka = [-int(c.acquired.get(a, 0)), slot_rank.call(ia)]
				kb = [-int(c.acquired.get(b, 0)), slot_rank.call(ib)]
			_:
				ka = [slot_rank.call(ia), -Loot.item_level(ia)]
				kb = [slot_rank.call(ib), -Loot.item_level(ib)]
		for i in ka.size():
			if ka[i] != kb[i]:
				return ka[i] < kb[i]
		return a < b)
	var out: Array[Dictionary] = []
	for id: String in ids:
		var st := int(CharacterData.STACKS.get(String(db().get_item(id).get("slot", "")), 1))
		var rem := int(c.inventory[id])
		while rem > 0:
			out.append({"id": id, "count": mini(rem, st)})
			rem -= st
	return out


static func view(c: CharacterData) -> Dictionary:
	var f := String(c.bag_view.get("filter", "all"))
	var s := String(c.bag_view.get("sort", "slot"))
	return {"filter": f if f in FILTERS else "all", "sort": s if s in SORTS else "slot"}


static func next_sort(c: CharacterData) -> String:
	var s := String(view(c)["sort"])
	c.bag_view["sort"] = SORTS[(SORTS.find(s) + 1) % SORTS.size()]
	return c.bag_view["sort"]


# --------------------------------------------------------------------------- outgrown gear

## Gear your class can never wear, or worse than what you wear now in every way that counts: no stat goes up, at
## least one goes down (or its item level is lower), and it brings no effect or ability you don't already have.
## Gear for a higher level or for a slot you keep empty is never outgrown; nor is anything locked.
static func is_outgrown(c: CharacterData, item_id: String) -> bool:
	var item := db().get_item(item_id)
	if not is_gear(item) or is_locked(c, item_id):
		return false
	var chk: Dictionary = c.can_equip(item_id)
	var reason := String(chk["reason"])
	if reason.ends_with("cannot use this") or reason.begins_with("Only for"):
		return c.class_id != CharacterData.WANDERER
	if int(item.get("level", 1)) > c.level:
		return false
	var reps := Loot.replaced(c, item)
	if reps.is_empty():
		return false
	var rows := Loot.compare_rows(c, item)
	if rows.any(func(r: Array) -> bool: return float(r[1]) > 0.0):
		return false
	if item.has("effect") and not reps.any(func(x: Dictionary) -> bool: return x.has("effect")):
		return false
	var sid := String(item.get("skill", ""))
	if sid != "" and not reps.any(func(x: Dictionary) -> bool: return String(x.get("skill", "")) == sid):
		return false
	return not rows.is_empty() or Loot.upgrade_sign(c, item) < 0


## Credits "Sell junk and outgrown" would bring, and the ids it would sell (locked things never).
static func junk_and_outgrown(c: CharacterData) -> Dictionary:
	var gain := 0
	var ids: Array = []
	for raw: Variant in c.inventory.keys():
		var id := String(raw)
		var item := db().get_item(id)
		if is_locked(c, id):
			continue
		if String(item.get("slot", "")) == "junk" or is_outgrown(c, id):
			gain += Loot.sell_value(item) * int(c.inventory[raw])
			ids.append(id)
	return {"credits": gain, "ids": ids}


## Sells all of it, each into the buyback list. Returns the credits gained.
static func sell_junk_and_outgrown(c: CharacterData, buyback: Array) -> int:
	var gain := 0
	for id: String in junk_and_outgrown(c)["ids"]:
		var n := int(c.inventory.get(id, 0))
		for i in n:
			gain += sell(c, id, buyback)
	return gain


# --------------------------------------------------------------------------- selling and buyback

## Sells one, remembering it (and its rolled bonus stats) so it can be bought back this visit. Locked: refused (0).
static func sell(c: CharacterData, item_id: String, buyback: Array) -> int:
	if is_locked(c, item_id):
		return 0
	var inst: Variant = (c.rolled[item_id] as Dictionary).duplicate(true) if c.rolled.has(item_id) else null
	var gain := Loot.sell(c, item_id)
	if gain <= 0:
		return 0
	if not c.inventory.has(item_id):
		c.locked.erase(item_id)
	buyback.push_front({"id": item_id, "price": gain, "rolled": inst})
	while buyback.size() > BUYBACK_MAX:
		buyback.pop_back()
	return gain


## Buys back entry i of the buyback list at the price it fetched. Returns "" or why not.
static func buy_back(c: CharacterData, buyback: Array, i: int) -> String:
	if i < 0 or i >= buyback.size():
		return "Nothing there"
	var e: Dictionary = buyback[i]
	var id := String(e["id"])
	if c.credits < int(e["price"]):
		return "Not enough credits"
	if not c.has_room_for(id):
		return "Bag full"
	if e["rolled"] != null:
		c.rolled[id] = (e["rolled"] as Dictionary).duplicate(true)
		Loot.register({id: c.rolled[id]})
	c.credits -= int(e["price"])
	c.add_item(id)
	buyback.remove_at(i)
	return ""


# --------------------------------------------------------------------------- the stash (shared by every hero)

## Where the stash lives: beside the save slots (tests point SaveSystem.slot_dir elsewhere).
static func stash_path() -> String:
	return SaveSystem.slot_dir.path_join("stash.json")


static var _stash: Dictionary = {}
static var _stash_from := ""


## {"items": {id: count}, "rolled": {id: instance}}; read once per path.
static func stash() -> Dictionary:
	if _stash_from != stash_path():
		_stash_from = stash_path()
		_stash = {"items": {}, "rolled": {}}
		if FileAccess.file_exists(_stash_from):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(_stash_from))
			if d is Dictionary:
				for k: Variant in (d.get("rolled", {}) as Dictionary):
					_stash["rolled"][String(k)] = d["rolled"][k]
				Loot.register(_stash["rolled"])
				for k: Variant in (d.get("items", {}) as Dictionary):
					if not db().get_item(String(k)).is_empty() and int(d["items"][k]) > 0:
						_stash["items"][String(k)] = int(d["items"][k])
	return _stash


static func _save_stash() -> void:
	var f := FileAccess.open(stash_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_stash, " "))


static func stash_used() -> int:
	var n := 0
	for id: String in stash()["items"]:
		var st := int(CharacterData.STACKS.get(String(db().get_item(id).get("slot", "")), 1))
		n += ceili(float(stash()["items"][id]) / float(st))
	return n


static func stash_room_for(item_id: String) -> bool:
	var have := int(stash()["items"].get(item_id, 0))
	var st := int(CharacterData.STACKS.get(String(db().get_item(item_id).get("slot", "")), 1))
	return stash_used() - ceili(float(have) / st) + ceili(float(have + 1) / st) <= STASH_SLOTS


## Bag → chest, one (or the whole stack for junk). Returns "" or why not.
static func to_stash(c: CharacterData, item_id: String) -> String:
	var n := int(c.inventory.get(item_id, 0))
	if n <= 0:
		return "Not in your bag"
	var item := db().get_item(item_id)
	if String(item.get("slot", "")) == "consumable":
		return "Potions stay with you"
	var move := n if String(item.get("slot", "")) == "junk" else 1
	for i in move:
		if not stash_room_for(item_id):
			return "The chest is full" if i == 0 else ""
		c.remove_item(item_id)
		stash()["items"][item_id] = int(stash()["items"].get(item_id, 0)) + 1
	if c.rolled.has(item_id):
		stash()["rolled"][item_id] = (c.rolled[item_id] as Dictionary).duplicate(true)
		if not c.inventory.has(item_id) and not c.equipped.values().has(item_id):
			c.rolled.erase(item_id)
	if not c.inventory.has(item_id):
		c.new_items.erase(item_id)
	_save_stash()
	return ""


## Chest → bag, one (or the whole stack for junk, as much as fits). Returns "" or why not.
static func from_stash(c: CharacterData, item_id: String) -> String:
	var n := int(stash()["items"].get(item_id, 0))
	if n <= 0:
		return "Not in the chest"
	if not c.has_room_for(item_id):
		return "Your bag is full"
	var move := n if String(db().get_item(item_id).get("slot", "")) == "junk" else 1
	for i in move:
		if not c.has_room_for(item_id):
			break
		c.add_item(item_id)
		stash()["items"][item_id] = int(stash()["items"][item_id]) - 1
	if int(stash()["items"][item_id]) <= 0:
		stash()["items"].erase(item_id)
	if stash()["rolled"].has(item_id):
		c.rolled[item_id] = (stash()["rolled"][item_id] as Dictionary).duplicate(true)
		if not stash()["items"].has(item_id):
			stash()["rolled"].erase(item_id)
	_save_stash()
	return ""


## The chest's squares, like the bag's.
static func stash_cells() -> Array[Dictionary]:
	var ids: Array = stash()["items"].keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ia := db().get_item(a)
		var ib := db().get_item(b)
		var sa := CharacterData.SLOTS.find(String(ia.get("slot", "")))
		var sb := CharacterData.SLOTS.find(String(ib.get("slot", "")))
		sa = sa if sa >= 0 else 99
		sb = sb if sb >= 0 else 99
		return [sa, -Loot.item_level(ia), a] < [sb, -Loot.item_level(ib), b])
	var out: Array[Dictionary] = []
	for id: String in ids:
		var st := int(CharacterData.STACKS.get(String(db().get_item(id).get("slot", "")), 1))
		var rem := int(stash()["items"][id])
		while rem > 0:
			out.append({"id": id, "count": mini(rem, st)})
			rem -= st
	return out


## Forgets the stash read from disk (tests).
static func reset_stash_cache() -> void:
	_stash_from = ""
	_stash = {}


# --------------------------------------------------------------------------- the key ring

## Quest pickups in progress: [{"name", "have", "need", "quest"}]. They count toward their quests and take no slots.
static func key_ring(c: CharacterData) -> Array:
	var out: Array = []
	for qid: String in c._goal_quests():
		var goals: Array = c.current_step(qid).get("goals", [])
		for gi in goals.size():
			var g: Dictionary = goals[gi]
			if String(g.get("kind", "")) in ["collect", "search"]:
				out.append({"name": c.goal_name(g), "have": c.goal_count(qid, gi), "need": CharacterData.goal_target(g),
					"quest": String(db().get_quest(qid).get("name", qid))})
	return out


# --------------------------------------------------------------------------- the loot window

## Loot items that are upgrades for you (green arrow) and not outgrown.
static func loot_upgrades(c: CharacterData) -> Array:
	return (c.unclaimed.get("items", []) as Array).filter(func(id: String) -> bool:
		var it := db().get_item(id)
		return is_gear(it) and Loot.upgrade_sign(c, it) > 0 and bool(c.can_equip(id)["ok"]))


## Loot items that won't fit if you go on now (Take all, in order).
static func left_behind(c: CharacterData) -> Array:
	var sim := c.inventory.duplicate()
	var used := c.bag_used()
	var out: Array = []
	for id: String in c.unclaimed.get("items", []):
		var have := int(sim.get(id, 0))
		var more := c.slots_for(id, have + 1) - c.slots_for(id, have)
		if used + more <= c.bag_slots:
			used += more
			sim[id] = have + 1
		else:
			out.append(id)
	return out


## Swap: drop `bag_id` (one of it) and take `loot_id`. Returns "" or why not.
static func swap(c: CharacterData, loot_id: String, bag_id: String) -> String:
	if not (c.unclaimed.get("items", []) as Array).has(loot_id):
		return "Already taken"
	if int(c.inventory.get(bag_id, 0)) <= 0:
		return "Not in your bag"
	if is_locked(c, bag_id):
		return "That one is locked"
	# One slot's worth: a whole item, or the last (partial) stack of something that stacks.
	var n := int(c.inventory[bag_id])
	var st := int(CharacterData.STACKS.get(String(db().get_item(bag_id).get("slot", "")), 1))
	c.drop_item(bag_id, st if n % st == 0 else n % st)
	if not c.take_loot(loot_id):
		return "Still no room"
	return ""
