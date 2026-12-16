class_name Loot
extends RefCounted
## Item value, rolled bonus stats, shop stock and haggling (pure logic, no nodes).
##
## Rolled items: a rare or epic that drops (or sits in a shop's specials) gets one or two bonus stats ("affixes") and a
## name suffix ("Banded Iron Shield of the Oak"). Each is an *instance*: its own id "<base>#<hex>", stored on the
## character (CharacterData.rolled) and registered in GameDB.items under that id, so everything that looks items up
## by id (equipping, the bag, the character sheet) works unchanged.

const RARITY_VALUE := {"common": 6, "uncommon": 9, "rare": 14, "epic": 45}
const SELL_SHARE := 0.3
const HAGGLE_OFF := 0.15
const BONUS_VALUE := 0.3          # each bonus stat adds 30% to an item's value
const SPECIALS := 2               # rolled rares in each shop's stock, new after every quest

## stat -> [suffix, amount at level 1, extra per level]
const AFFIXES := {
	"iron": ["of the Anvil", 1.0, 0.34], "salt": ["of the Shore", 1.0, 0.34], "flame": ["of the Hearth", 1.0, 0.34],
	"tide": ["of the Tide", 1.0, 0.34], "crit": ["of the Falcon", 1.0, 0.25], "max_hp": ["of the Oak", 6.0, 3.0],
	"block": ["of the Wall", 2.0, 0.25], "resource_regen": ["of the Spring", 1.0, 0.2],
}

const SHOPS := {
	"smith": {"name": "Hiltrud's Forge", "keeper": "Hiltrud", "greeting": "Steel for the road, {name}? Look, don't lick."},
	"market": {"name": "Udo's Wares", "keeper": "Udo", "greeting": "Charms, potions, sticks that go bang. Well, fizz."},
}


static func db() -> GameDB:
	return GameDB.get_db()


## What an item is worth in credits (what a shop asks).
static func value(item: Dictionary) -> int:
	if item.has("price"):
		return int(item["price"])
	var base := float(RARITY_VALUE.get(String(item.get("rarity", "common")), 6))
	var v := base * (int(item.get("level", 1)) + 3)
	v *= 1.0 + BONUS_VALUE * (item.get("bonus", {}) as Dictionary).size()
	return int(round(v))


## What a shop pays for an item.
static func sell_value(item: Dictionary) -> int:
	return maxi(1, int(round(value(item) * SELL_SHARE)))


static func haggled(price: int) -> int:
	return int(round(price * (1.0 - HAGGLE_OFF)))


static func is_rollable(item: Dictionary) -> bool:
	return String(item.get("rarity", "")) in ["rare", "epic"] and String(item.get("slot", "")) in CharacterData.SLOTS \
		and not item.has("spec")


## Affixes that suit an item: shields can roll block, mana users' gear can roll mana regeneration.
static func affix_pool(item: Dictionary) -> Array:
	var pool: Array = ["iron", "salt", "flame", "tide", "crit", "max_hp"]
	if String(item.get("type", "")) == "shield":
		pool.append("block")
	var classes: Array = item.get("classes", [])
	if classes.is_empty() or classes.has("mage") or classes.has("paladin"):
		pool.append("resource_regen")
	return pool


static func affix_amount(stat: String, level: int) -> int:
	var a: Array = AFFIXES[stat]
	return maxi(1, int(floor(float(a[1]) + float(a[2]) * (level - 1))))


## Rolls bonus stats for a base item: {"base", "bonus": {stat: amount}, "suffix"}. Rares get one (30%: two),
## epics two.
static func roll(base_id: String, rng: RandomNumberGenerator) -> Dictionary:
	var item := db().get_item(base_id)
	var pool := affix_pool(item)
	var n := 2 if item.get("rarity", "") == "epic" or rng.randf() < 0.3 else 1
	var bonus := {}
	var suffix := ""
	for i in n:
		var stat: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		bonus[stat] = affix_amount(stat, int(item.get("level", 1)))
		if suffix == "":
			suffix = AFFIXES[stat][0]
	return {"base": base_id, "bonus": bonus, "suffix": suffix}


## A new instance id for a base item.
static func new_id(base_id: String, rng: RandomNumberGenerator) -> String:
	return "%s#%06x" % [base_id, rng.randi() & 0xffffff]


## The item an instance stands for: the base item with its bonus stats added and its suffix on the name.
static func merged(inst: Dictionary) -> Dictionary:
	var item := db().get_item(String(inst["base"])).duplicate(true)
	var stats: Dictionary = item.get("stats", {}).duplicate()
	for k in inst["bonus"]:
		stats[k] = float(stats.get(k, 0)) + float(inst["bonus"][k])
	item["stats"] = stats
	item["bonus"] = inst["bonus"].duplicate()
	item["base"] = inst["base"]
	item["name"] = "%s %s" % [item["name"], inst["suffix"]]
	return item


## Makes instances look-up-able by id (GameDB.items), e.g. after loading a save.
static func register(instances: Dictionary) -> void:
	for id in instances:
		db().items[id] = merged(instances[id])


static func base_of(item_id: String) -> String:
	return item_id.get_slice("#", 0)


# --------------------------------------------------------------------------- battle drops

const DROP_CHANCE := 0.3        # a fight sometimes leaves a piece of gear the hero could use
const BOSS_DROP_CHANCE := 0.75
const DROP_WEIGHTS := {"common": 6, "uncommon": 3, "rare": 1}


## A piece of shop gear (smith or market, not potions) the hero's class can wear, of the enemy's level or a little
## below, or "" (most fights). Rarer pieces are rarer.
static func battle_drop(c: CharacterData, enemy_level: int, boss: bool, rng: RandomNumberGenerator) -> String:
	if rng.randf() >= (BOSS_DROP_CHANCE if boss else DROP_CHANCE):
		return ""
	var pool: Array = []
	var total := 0
	var ids: Array = db().items.keys()
	ids.sort()
	for id: String in ids:
		var item: Dictionary = db().items[id]
		if id.contains("#") or String(item.get("shop", "")) == "" or item.get("slot", "") == "consumable":
			continue
		var classes: Array = item.get("classes", [])
		if c.is_wanderer() or (not classes.is_empty() and not classes.has(c.class_id)):
			continue
		var lv := int(item.get("level", 1))
		if lv > enemy_level or lv < enemy_level - 3:
			continue
		var w := int(DROP_WEIGHTS.get(String(item.get("rarity", "common")), 0))
		if w > 0:
			pool.append([id, w])
			total += w
	if total == 0:
		return ""
	var pick := rng.randi_range(1, total)
	for e: Array in pool:
		pick -= int(e[1])
		if pick <= 0:
			return e[0]
	return ""


# --------------------------------------------------------------------------- shops

## A shop's offers for this hero: [{id, price, special, rolled (instance dict, for specials)}].
## Regular stock: the shop's items that the hero's class can use, up to two levels ahead. Specials: SPECIALS rolled
## rares, new after each finished quest; bought ones are gone until then.
static func stock(c: CharacterData, shop: String) -> Array:
	var out: Array = []
	var regular: Array = []
	var rares: Array = []
	for id in db().items:
		var item: Dictionary = db().items[id]
		if String(item.get("shop", "")) != shop or String(id).contains("#"):
			continue
		var classes: Array = item.get("classes", [])
		if not classes.is_empty() and not classes.has(c.class_id):
			continue
		if int(item.get("level", 1)) > c.level + 2:
			continue
		regular.append(id)
		if item.get("rarity", "") == "rare" and is_rollable(item):
			rares.append(id)
	regular.sort_custom(func(a: String, b: String) -> bool: return _order(a) < _order(b))
	rares.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%d|%s" % [c.char_name, shop, c.quests_done.size(), c.class_id])
	var sold: Array = c.shop_state.get("sold", []) if int(c.shop_state.get("restock", -1)) == c.quests_done.size() else []
	var pool := rares.duplicate()
	for i in mini(SPECIALS, rares.size()):
		var base: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))   # two different items
		var inst := roll(base, rng)
		var id := new_id(base, rng)
		if id in sold:
			continue
		out.append({"id": id, "price": value(merged(inst)), "special": true, "rolled": inst})
	for id in regular:
		out.append({"id": id, "price": value(db().get_item(id)), "special": false})
	return out


static func _order(id: String) -> String:
	var item := db().get_item(id)
	var slot_rank := {"consumable": 0, "main_hand": 1, "off_hand": 2, "armor": 3, "trinket": 4}
	return "%d%03d%s" % [int(slot_rank.get(item.get("slot", ""), 5)), int(item.get("level", 1)), id]


## The price the hero pays for an offer now (after a won haggle).
static func price_for(c: CharacterData, offer: Dictionary) -> int:
	var p := int(offer["price"])
	return haggled(p) if haggle_result(c, offer["id"]) == "won" else p


static func haggle_result(c: CharacterData, offer_id: String) -> String:
	if int(c.shop_state.get("restock", -1)) != c.quests_done.size():
		return ""
	return String(c.shop_state.get("haggled", {}).get(offer_id, ""))


static func _touch_state(c: CharacterData) -> void:
	if int(c.shop_state.get("restock", -1)) != c.quests_done.size():
		c.shop_state = {"restock": c.quests_done.size(), "sold": [], "haggled": {}}


## Buys an offer. Returns "" or why not.
static func buy(c: CharacterData, offer: Dictionary) -> String:
	var price := price_for(c, offer)
	if c.credits < price:
		return "Not enough credits"
	_touch_state(c)
	c.credits -= price
	if offer.get("special", false):
		c.rolled[offer["id"]] = offer["rolled"].duplicate(true)
		register({offer["id"]: offer["rolled"]})
		c.add_item(offer["id"])
		(c.shop_state["sold"] as Array).append(offer["id"])
	else:
		c.add_item(offer["id"])
	return ""


## Sells one of an item from the bag. Returns the credits gained (0 if it can't be sold).
static func sell(c: CharacterData, item_id: String) -> int:
	if int(c.inventory.get(item_id, 0)) <= 0:
		return 0
	var item := db().get_item(item_id)
	if item.is_empty() or item.get("slot", "") == "consumable" or item.get("quest", false):
		return 0
	var gain := sell_value(item)
	c.remove_item(item_id)
	if not c.inventory.has(item_id) and c.rolled.has(item_id) and not c.equipped.values().has(item_id):
		c.rolled.erase(item_id)
	c.credits += gain
	return gain


# --------------------------------------------------------------------------- haggling in German numbers

## The keeper's counter-offer and four prices to pick from: the right one, its digits swapped (German says the units
## first: zweiundvierzig is 42, not 24), and ten either way.
static func haggle_question(price: int, rng: RandomNumberGenerator) -> Dictionary:
	var counter := haggled(price)
	var opts: Array = [counter]
	var tens := (counter / 10) % 10
	var units := counter % 10
	var swapped := counter - tens * 10 - units + units * 10 + tens
	for cand in [swapped, counter + 10, counter - 10, counter + 1, counter + 100, counter - 1]:
		if opts.size() >= 4:
			break
		if cand > 0 and not opts.has(cand):
			opts.append(cand)
	for i in range(opts.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = opts[i]
		opts[i] = opts[j]
		opts[j] = t
	return {"counter": counter, "words": Deutsch.number_word(counter), "options": opts, "answer": opts.find(counter)}


## Records a haggle: the right number wins the counter-offer for this restock; a wrong one ends haggling over it.
static func haggle(c: CharacterData, offer_id: String, right: bool) -> void:
	_touch_state(c)
	c.shop_state["haggled"][offer_id] = "won" if right else "lost"


## How an item compares with what the hero wears in its slot: "+4 Damage, +6 Armor, -2 Salt" ("" if nothing changes
## or it is not gear).
static func compare(c: CharacterData, item: Dictionary) -> String:
	var slot := String(item.get("slot", ""))
	if not slot in CharacterData.SLOTS:
		return ""
	var cur := db().get_item(c.equipped.get(slot, ""))
	var diffs := {}
	for k in ["damage", "armor", "ward"]:
		diffs[k] = float(item.get(k, 0)) - float(cur.get(k, 0))
	var a: Dictionary = item.get("stats", {})
	var b: Dictionary = cur.get("stats", {})
	for k in a:
		diffs[k] = float(diffs.get(k, 0.0)) + float(a[k])
	for k in b:
		diffs[k] = float(diffs.get(k, 0.0)) - float(b[k])
	var parts: Array = []
	for k in diffs:
		var v: float = diffs[k]
		if absf(v) < 0.01:
			continue
		var nice: String = {"damage": "Damage", "armor": "Armor", "ward": "Ward"}.get(k, UiKit.stat_nice(k))
		parts.append("%s%s %s" % ["+" if v > 0 else "−", UiKit.num(absf(v)), nice])
	if item.has("effect") and not cur.has("effect"):
		parts.append("an effect")
	return ", ".join(parts)
