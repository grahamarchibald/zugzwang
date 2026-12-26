class_name Loot
extends RefCounted
## Item value, rolled bonus stats, shop stock and haggling (pure logic, no nodes).
##
## Rolled items: a rare or epic that drops (or sits in a shop's specials) gets one or two bonus stats ("affixes") and a
## name suffix ("Banded Iron Shield of the Oak"). Each is an *instance*: its own id "<base>#<hex>", stored on the
## character (CharacterData.rolled) and registered in GameDB.items under that id, so everything that looks items up
## by id (equipping, the bag, the character sheet) works unchanged.

const RARITY_VALUE := {"common": 6, "uncommon": 9, "rare": 14, "epic": 45, "legendary": 80}
const SELL_SHARE := 0.3
const HAGGLE_OFF := 0.15
const BONUS_VALUE := 0.3          # each bonus stat adds 30% to an item's value
const SPECIALS := 2               # rolled rares in each shop's stock, new after every quest

## stat -> [suffix, amount at level 1, extra per level]
const AFFIXES := {
	"iron": ["of the Rook", 1.0, 0.34], "salt": ["of the King", 1.0, 0.34], "flame": ["of the Bishop", 1.0, 0.34],
	"tide": ["of the Knight", 1.0, 0.34], "crit": ["of the Falcon", 1.0, 0.25], "max_hp": ["of the Oak", 6.0, 3.0],
	"block": ["of the Wall", 2.0, 0.25], "resource_regen": ["of the Spring", 1.0, 0.2],
}

## Suffixes from before 0.73.1, still written on items in older saves -> their names now.
const OLD_SUFFIXES := {"of the Anvil": "of the Rook", "of the Shore": "of the King", "of the Hearth": "of the Bishop",
	"of the Tide": "of the Knight"}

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
	v *= 1.0 + 0.25 * int(item.get("hone", 0))
	return int(round(v))


## What a shop pays for an item (junk: its full worth, that is what it is for).
static func sell_value(item: Dictionary) -> int:
	if String(item.get("slot", "")) == "junk":
		return int(item.get("price", 1))
	return maxi(1, int(round(value(item) * SELL_SHARE)))


static func haggled(price: int) -> int:
	return int(round(price * (1.0 - HAGGLE_OFF)))


static func is_rollable(item: Dictionary) -> bool:
	return String(item.get("rarity", "")) in ["rare", "epic"] and String(item.get("slot", "")) in CharacterData.SLOTS \
		and not item.has("spec") and not item.has("set")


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
	for k in inst.get("bonus", {}):
		stats[k] = float(stats.get(k, 0)) + float(inst["bonus"][k])
	var hone := int(inst.get("hone", 0))
	if hone > 0:   # Hiltrud's honing: +10% damage / armour / ward a step, and a little of the right stat
		for k in ["damage", "armor", "ward"]:
			if item.has(k) and float(item[k]) > 0.0:
				var v0 := float(item[k])
				item[k] = int(maxf(v0 + hone, round(v0 * (1.0 + 0.1 * hone))))
		if item.has("damage"):
			var st := String(item.get("scaling", "iron"))
			stats[st] = float(stats.get(st, 0)) + hone
		else:
			stats["max_hp"] = float(stats.get("max_hp", 0)) + 5 * hone
		item["hone"] = hone
	item["stats"] = stats
	item["bonus"] = (inst.get("bonus", {}) as Dictionary).duplicate()
	item["base"] = inst["base"]
	var suffix := String(inst.get("suffix", ""))
	suffix = String(OLD_SUFFIXES.get(suffix, suffix))
	item["name"] = String(item["name"]) + (" " + suffix if suffix != "" else "") + (" +%d" % hone if hone > 0 else "")
	return item


## Makes instances look-up-able by id (GameDB.items), e.g. after loading a save.
static func register(instances: Dictionary) -> void:
	for id in instances:
		db().items[id] = merged(instances[id])


static func base_of(item_id: String) -> String:
	return item_id.get_slice("#", 0)


# --------------------------------------------------------------------------- heirlooms (0.50)

## Legendary heirlooms that beating `enemy_id` may drop (data/heirlooms.json "drops"): each once per hero, never again
## once owned. Returns the base ids won.
static func heirloom_drops(c: CharacterData, enemy_id: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var base := String(db().get_enemy(enemy_id).get("base_enemy", enemy_id))
	for d: Dictionary in db().heirloom_drops:
		var id := String(d.get("item", ""))
		if id == "" or db().get_item(id).is_empty() or c.owns_item(id):
			continue
		if String(d.get("enemy", "")) in [enemy_id, base] and int(d.get("min_level", 1)) <= c.level and rng.randf() < float(d.get("chance", 0.0)):
			out.append(id)
	return out


# --------------------------------------------------------------------------- battle drops

const DROP_CHANCE := 0.2        # a fight sometimes leaves a piece of gear the hero could use
const BOSS_DROP_CHANCE := 0.6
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
		if id.contains("#") or String(item.get("shop", "")) == "" or not String(item.get("slot", "")) in CharacterData.SLOTS:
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


# --------------------------------------------------------------------------- junk

## What a kind of foe leaves to sell (items with slot "junk"): by enemy shape, or the enemy's own "junk" list.
const JUNK_BY_SHAPE := {
	"beast": ["torn_pelt", "yellowed_fang"], "humanoid": ["frayed_rope", "chipped_dice", "bent_spoon"],
	"burrowkin": ["rusty_pick_head", "stub_of_candle"], "golem": ["cracked_runestone"],
	"robed": ["ash_stained_rag", "cracked_vial"], "scarecrow": ["rotten_straw"],
}
const JUNK_CHANCE := 0.65


## Junk from a beaten foe: usually one bit, a boss two.
static func junk_drop(enemy: Dictionary, rng: RandomNumberGenerator) -> Array:
	var pool: Array = enemy.get("junk", JUNK_BY_SHAPE.get(String(enemy.get("shape", "")), []))
	var out: Array = []
	if pool.is_empty():
		return out
	for i in (2 if enemy.get("boss", false) else 1):
		if rng.randf() < JUNK_CHANCE:
			var id: String = pool[rng.randi_range(0, pool.size() - 1)]
			if db().items.has(id):
				out.append(id)
	return out


## Sells every piece of junk in the bag. Returns the credits gained.
static func sell_junk(c: CharacterData) -> int:
	var gain := 0
	for id: String in c.inventory.keys():
		var item := db().get_item(id)
		if String(item.get("slot", "")) == "junk" and not c.locked.has(id):
			gain += sell_value(item) * int(c.inventory[id])
			c.remove_item(id, int(c.inventory[id]))
			c.new_items.erase(id)
	c.credits += gain
	return gain


# --------------------------------------------------------------------------- Hiltrud's services

const MAX_HONE := 3


static func can_service(item: Dictionary) -> bool:
	return String(item.get("slot", "")) in CharacterData.SLOTS and not item.is_empty()


## What honing an item one step more costs (0 if it can't be honed further).
static func hone_cost(item: Dictionary) -> int:
	var h := int(item.get("hone", 0))
	if not can_service(item) or h >= MAX_HONE:
		return 0
	var base := db().get_item(String(item.get("base", ""))) if item.has("base") else item
	return maxi(15, int(round(value(base) * 0.6 * (h + 1))))


## Hones an item (worn or in the bag) one step: it becomes (or stays) an instance with "hone". Returns "" or why not.
static func hone(c: CharacterData, item_id: String) -> String:
	var item := db().get_item(item_id)
	var cost := hone_cost(item)
	if cost <= 0:
		return "It can't be honed any further"
	if c.credits < cost:
		return "Needs %d credits" % cost
	var slot := ""
	for s: String in c.equipped:
		if c.equipped[s] == item_id:
			slot = s
	if slot == "" and int(c.inventory.get(item_id, 0)) <= 0:
		return "You don't have it"
	c.credits -= cost
	if c.rolled.has(item_id) and int(c.inventory.get(item_id, 0)) <= 1:
		c.rolled[item_id]["hone"] = int(c.rolled[item_id].get("hone", 0)) + 1
		register({item_id: c.rolled[item_id]})
		return ""
	# A plain item (or one of several): a new instance replaces it.
	var inst: Dictionary = (c.rolled[item_id] as Dictionary).duplicate(true) if c.rolled.has(item_id) \
		else {"base": item_id, "bonus": {}, "suffix": ""}
	inst["hone"] = int(inst.get("hone", 0)) + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()  # from the global generator: random in play, fixed per test
	var id := new_id(String(inst["base"]), rng)
	c.rolled[id] = inst
	register({id: inst})
	if slot != "":
		c.equipped[slot] = id
	else:
		c.remove_item(item_id)
		c.add_item(id)
	return ""


## Reforging re-rolls a rare or epic's bonus stats (its honing stays).
static func reforge_cost(item: Dictionary) -> int:
	if not is_rollable(db().get_item(String(item.get("base", "")))) or (item.get("bonus", {}) as Dictionary).is_empty():
		return 0
	return maxi(20, int(round(value(item) * 0.5)))


static func reforge(c: CharacterData, item_id: String, rng: RandomNumberGenerator) -> String:
	var item := db().get_item(item_id)
	var cost := reforge_cost(item)
	if cost <= 0 or not c.rolled.has(item_id):
		return "Only rare and epic pieces with bonus stats can be reforged"
	if c.credits < cost:
		return "Needs %d credits" % cost
	c.credits -= cost
	var fresh := roll(String(item["base"]), rng)
	var inst: Dictionary = c.rolled[item_id]
	inst["bonus"] = fresh["bonus"]
	inst["suffix"] = fresh["suffix"]
	register({item_id: inst})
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
		if String(item.get("slot", "")) == "bag" and int(item.get("bag_slots", 0)) + Renown.bag_bonus_for(Renown.rank_of(c)) <= c.bag_slots:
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
	var slot_rank := {"bag": -1, "consumable": 0, "main_hand": 1, "off_hand": 2, "ranged": 3, "head": 4, "shoulder": 5, "chest": 6, "back": 7, "trinket": 8}
	return "%d%03d%s" % [int(slot_rank.get(item.get("slot", ""), 9)), int(item.get("level", 1)), id]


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
	var bought := db().get_item(base_of(String(offer["id"])))
	if String(bought.get("slot", "")) == "bag":   # a bigger bag: the hero swaps to it at once
		c.credits -= price
		c.bag_slots = maxi(c.bag_slots, int(bought.get("bag_slots", c.bag_slots)) + Renown.bag_bonus_for(Renown.rank_of(c)))
		return ""
	if not c.has_room_for(base_of(String(offer["id"]))):
		return "Your bag is full"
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
	if item.is_empty() or item.get("slot", "") == "consumable" or item.get("quest", false) or c.locked.has(item_id):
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


## Item level (0.35): one number for how strong a piece of gear is, like WoW's. 5 per required level, plus rarity
## (uncommon +2, rare +4, epic +8) and +2 for each rolled bonus stat. 0 for anything that is not gear.
const RARITY_ILVL := {"common": 0, "uncommon": 2, "rare": 4, "epic": 8, "legendary": 10}

static func item_level(item: Dictionary) -> int:
	if not String(item.get("slot", "")) in CharacterData.SLOTS:
		return 0
	return 5 * int(item.get("level", 1)) + int(RARITY_ILVL.get(String(item.get("rarity", "common")), 0)) \
		+ 2 * (item.get("bonus", {}) as Dictionary).size() + 2 * int(item.get("hone", 0))


## What equipping an item would take off: the piece in its slot, and the off-hand too for a two-handed weapon.
static func replaced(c: CharacterData, item: Dictionary) -> Array:
	var slot := String(item.get("slot", ""))
	var out: Array = []
	var cur := db().get_item(c.equipped.get(slot, ""))
	if not cur.is_empty():
		out.append(cur)
	if slot == "main_hand" and bool(item.get("two_handed", false)):
		var off := db().get_item(c.equipped.get("off_hand", ""))
		if not off.is_empty():
			out.append(off)
	return out


## Stat changes from equipping an item instead of what it replaces: [[label, delta]] in a fixed order (damage,
## armor, ward, then stats), zero changes left out. Empty if it is not gear.
static func compare_rows(c: CharacterData, item: Dictionary) -> Array:
	if not String(item.get("slot", "")) in CharacterData.SLOTS:
		return []
	var diffs := {}
	var order: Array = ["damage", "armor", "ward"]
	var add := func(it: Dictionary, mul: float) -> void:
		for k in ["damage", "armor", "ward"]:
			diffs[k] = float(diffs.get(k, 0.0)) + mul * float(it.get(k, 0))
		var st: Dictionary = it.get("stats", {})
		for k in st:
			if not k in order:
				order.append(k)
			diffs[k] = float(diffs.get(k, 0.0)) + mul * float(st[k])
	add.call(item, 1.0)
	for r: Dictionary in replaced(c, item):
		add.call(r, -1.0)
	var out: Array = []
	for k in order:
		var v := float(diffs.get(k, 0.0))
		if absf(v) >= 0.01:
			out.append([{"damage": "Damage", "armor": "Armor", "ward": "Ward"}.get(k, UiKit.stat_nice(k)), v])
	return out


## How an item compares with what the hero wears in its slot: "+4 Damage, +6 Armor, −2 Salt" ("" if nothing changes
## or it is not gear).
static func compare(c: CharacterData, item: Dictionary) -> String:
	var parts: Array = []
	for r: Array in compare_rows(c, item):
		parts.append("%s%s %s" % ["+" if float(r[1]) > 0 else "−", UiKit.num(absf(float(r[1]))), r[0]])
	var reps := replaced(c, item)
	if item.has("effect") and not reps.any(func(x: Dictionary) -> bool: return x.has("effect")):
		parts.append("an effect")
	var sid := String(item.get("skill", ""))
	if sid != "" and not reps.any(func(x: Dictionary) -> bool: return String(x.get("skill", "")) == sid):
		var sk := db().get_skill(sid)
		if not sk.is_empty():
			parts.append("+ Grants: %s" % sk.get("name", sid))
	for rep: Dictionary in reps:
		var rsid := String(rep.get("skill", ""))
		if rsid != "" and rsid != sid and db().skills.has(rsid):
			parts.append("loses %s" % db().get_skill(rsid).get("name", rsid))
	return ", ".join(parts)


## The same comparison as BBCode for a RichTextLabel, WoW-style: what it replaces and its item level, then each
## change green (gain) or red (loss), and an Upgrade / Downgrade verdict by item level.
static func compare_bbcode(c: CharacterData, item: Dictionary) -> String:
	if not String(item.get("slot", "")) in CharacterData.SLOTS:
		return ""
	var good := UiKit.GOOD.to_html(false)
	var bad := UiKit.BAD.to_html(false)
	var muted := UiKit.MUTED.to_html(false)
	var reps := replaced(c, item)
	var il := item_level(item)
	var out := ""
	if reps.is_empty():
		out = "[color=#%s]Slot empty[/color]  [color=#%s][font_size=17]▲[/font_size] fills it[/color]" % [muted, good]
	else:
		var names: Array = reps.map(func(r: Dictionary) -> String: return "%s (iLvl %d)" % [r["name"], item_level(r)])
		var cur_il := 0
		for r: Dictionary in reps:
			cur_il = maxi(cur_il, item_level(r))
		var d := il - cur_il
		var verdict := "[color=#%s]= same level[/color]" % muted
		if d > 0:
			verdict = "[color=#%s][font_size=17]▲[/font_size] Upgrade +%d iLvl[/color]" % [good, d]
		elif d < 0:
			verdict = "[color=#%s][font_size=17]▼[/font_size] %d iLvl[/color]" % [bad, d]
		out = "[color=#%s]vs %s[/color]  %s" % [muted, " + ".join(names), verdict]
	var parts: Array = []
	for r: Array in compare_rows(c, item):
		var v := float(r[1])
		parts.append("[color=#%s]%s%s %s[/color]" % [good if v > 0 else bad, "+" if v > 0 else "−", UiKit.num(absf(v)), r[0]])
	if item.has("effect") and not reps.any(func(x: Dictionary) -> bool: return x.has("effect")):
		parts.append("[color=#%s]+ an effect[/color]" % good)
	elif not item.has("effect") and reps.any(func(x: Dictionary) -> bool: return x.has("effect")):
		parts.append("[color=#%s]− loses an effect[/color]" % bad)
	var sid := String(item.get("skill", ""))
	var extra_lines: Array[String] = []
	if sid != "" and not reps.any(func(x: Dictionary) -> bool: return String(x.get("skill", "")) == sid):
		var sk := db().get_skill(sid)
		if not sk.is_empty():
			extra_lines.append("[color=#%s]+ Grants: %s[/color]" % [good, sk.get("name", sid)])
	for rep: Dictionary in reps:
		var rsid := String(rep.get("skill", ""))
		if rsid != "" and rsid != sid and db().skills.has(rsid):
			parts.append("[color=#%s]− loses %s[/color]" % [bad, db().get_skill(rsid).get("name", rsid)])
	if not parts.is_empty():
		out += "\n" + "   ".join(parts)
	elif not reps.is_empty() and extra_lines.is_empty():
		out += "\n[color=#%s]No stat change[/color]" % muted
	for line: String in extra_lines:
		out += "\n" + line
	return out


## A rough ▲ / ▼ for a bag or loot row: 1 better item level (or an empty slot), -1 worse, 0 same or not gear.
static func upgrade_sign(c: CharacterData, item: Dictionary) -> int:
	if not String(item.get("slot", "")) in CharacterData.SLOTS:
		return 0
	var reps := replaced(c, item)
	if reps.is_empty():
		return 1
	var cur_il := 0
	for r: Dictionary in reps:
		cur_il = maxi(cur_il, item_level(r))
	return signi(item_level(item) - cur_il)
