extends TestCase
## Loot, prices, shops and haggling (scripts/core/loot.gd).


func _hero(cls: String = "warrior", lvl: int = 5) -> CharacterData:
	var c := CharacterData.create("Ana", cls)
	c.level = lvl
	return c


func _rng(seed_value: int = 3) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func test_german_numbers() -> void:
	var cases := {0: "null", 1: "eins", 7: "sieben", 12: "zwölf", 17: "siebzehn", 21: "einundzwanzig", 30: "dreißig",
		42: "zweiundvierzig", 99: "neunundneunzig", 100: "hundert", 101: "hunderteins", 112: "hundertzwölf",
		230: "zweihundertdreißig", 1000: "tausend", 1350: "tausenddreihundertfünfzig", 2024: "zweitausendvierundzwanzig"}
	for n in cases:
		check_eq(Deutsch.number_word(n), cases[n], "%d in German" % n)


func test_prices() -> void:
	var db := GameDB.get_db()
	check_eq(Loot.value(db.get_item("health_potion")), 12, "a potion costs 12")
	check(Loot.value(db.get_item("worn_longsword")) < Loot.value(db.get_item("bandit_cutlass")), "rares cost more than commons")
	check(Loot.value(db.get_item("bandit_cutlass")) < Loot.value(db.get_item("ironbark_blade")), "higher level costs more")
	check(Loot.value(db.get_item("ironbark_blade")) < Loot.value(db.get_item("lindwurm_scale")), "epics cost most")
	var sword := db.get_item("captains_mace")
	check_eq(Loot.sell_value(sword), int(round(Loot.value(sword) * Loot.SELL_SHARE)), "shops pay 30%")


func test_rolled_bonus_stats() -> void:
	var c := _hero()
	var rng := _rng()
	var id := c.gain_item("iron_shield", rng)
	check(id.begins_with("iron_shield#"), "a rare drops as a rolled instance")
	check_eq(int(c.inventory.get(id, 0)), 1, "in the bag")
	var item := GameDB.get_db().get_item(id)
	var bonus: Dictionary = item["bonus"]
	check(bonus.size() >= 1 and bonus.size() <= 2, "one or two bonus stats")
	var base: Dictionary = GameDB.get_db().get_item("iron_shield")["stats"]
	for k in bonus:
		check_near(float(item["stats"][k]), float(base.get(k, 0)) + float(bonus[k]), 0.01, "bonus %s added" % k)
	check(String(item["name"]).begins_with("Banded Iron Shield of the"), "a suffix on the name")
	check(Loot.value(item) > Loot.value(GameDB.get_db().get_item("iron_shield")), "bonus stats raise the value")
	check_eq(c.gain_item("wooden_shield", rng), "wooden_shield", "commons don't roll")
	for i in 30:
		var inst := Loot.roll("wardens_greatblade", rng)
		check_eq((inst["bonus"] as Dictionary).size(), 2, "epics roll two")
		check(not (inst["bonus"] as Dictionary).has("block"), "only shields roll block")


func test_rolled_items_save_and_count() -> void:
	var c := _hero()
	var id := c.gain_item("iron_shield", _rng(11))
	var before := c.final_stats()
	check(c.equip(id), "wear the rolled shield")
	var worn := c.final_stats()
	var copy := CharacterData.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check_eq(copy.equipped["off_hand"], id, "still worn after loading")
	check_eq(copy.rolled.keys(), [id], "the roll is saved")
	check_eq(copy.final_stats()["max_hp"], worn["max_hp"], "same stats after loading")
	check(worn["armor"] > before["armor"], "the shield counts")


func test_battle_loot_rolls_rares() -> void:
	var c := _hero("warrior", 4)
	var fighter := c.to_fighter()
	var rng := _rng(5)
	var got_rolled := false
	for i in 40:
		var r := c.apply_battle_result("bandit_captain", true, fighter, rng, 4)
		for id: String in r["loot"]:
			if id.contains("#"):
				got_rolled = true
				check(c.rolled.has(id), "rolled loot is remembered")
	check(got_rolled, "rares from battle come with bonus stats")


func test_effect_epics() -> void:
	var c := _hero("warrior", 9)
	c.add_item("wardens_greatblade")
	c.equip("wardens_greatblade")
	check_near(float(c.talent_mods().get("crit_damage", 0.0)), 0.3, 0.001, "Heartseeker: +30% crit damage")
	c.add_item("moewenfeder")
	c.equip("moewenfeder")
	var f := c.to_fighter()
	check_near(f.mod("initiative"), 10.0, 0.001, "Gull Feather: act first")
	check_near(f.mod("opening_damage_pct"), 0.4, 0.001, "Gull Feather: opening hit")
	for id in GameDB.get_db().items:
		var it: Dictionary = GameDB.get_db().items[id]
		if it.get("rarity", "") == "epic" and not it.has("spec") and not it.has("set") and not String(id).contains("#"):
			check(it.has("effect") and it.has("mods"), "%s has an effect" % id)


func test_shop_stock() -> void:
	var c := _hero("warrior", 3)
	var smith := Loot.stock(c, "smith")
	var ids: Array = smith.map(func(o): return o["id"])
	check(ids.has("worn_longsword"), "the smith sells swords to warriors")
	check(not ids.has("ironbark_blade"), "nothing more than two levels ahead (level 7 blade at level 3)")
	check(not ids.any(func(i): return String(i).begins_with("apprentice_staff")), "no staves for warriors")
	var specials: Array = smith.filter(func(o): return o["special"])
	check_eq(specials.size(), Loot.SPECIALS, "two specials")
	check_eq(Loot.stock(c, "smith").map(func(o): return o["id"]), ids, "the same stock on a second look")
	c.quests_done.append("q_cellar")
	var later: Array = Loot.stock(c, "smith").filter(func(o): return o["special"]).map(func(o): return o["id"])
	check(later != specials.map(func(o): return o["id"]), "new specials after a quest")
	var mage := Loot.stock(_hero("mage", 3), "market").map(func(o): return o["id"])
	check(mage.has("health_potion") and mage.has("apprentice_staff"), "the peddler sells potions and staves")
	for id in GameDB.get_db().items:
		var shop := String(GameDB.get_db().items[id].get("shop", ""))
		check(shop == "" or Loot.SHOPS.has(shop), "%s: known shop" % id)
	var seen := {}
	for m in GameDB.get_db().maps.values():
		for n in m["npcs"]:
			if n.has("shop"):
				check(Loot.SHOPS.has(n["shop"]), "shopkeeper's shop exists")
				seen[n["shop"]] = true
	check_eq(seen.size(), Loot.SHOPS.size(), "every shop has a keeper in the world")


func test_buy_and_sell() -> void:
	var c := _hero("warrior", 3)
	var offers := Loot.stock(c, "smith")
	var special: Dictionary = offers.filter(func(o): return o["special"])[0]
	check_eq(Loot.buy(c, special), "Not enough credits", "credits needed")
	c.credits = 1000
	check_eq(Loot.buy(c, special), "", "bought")
	check_eq(c.credits, 1000 - int(special["price"]), "paid")
	check_eq(int(c.inventory.get(special["id"], 0)), 1, "in the bag")
	check(c.rolled.has(special["id"]), "its bonus stats are kept")
	check(not Loot.stock(c, "smith").map(func(o): return o["id"]).has(special["id"]), "a bought special is gone")
	var potions := int(c.inventory.get("health_potion", 0))
	var potion: Dictionary = Loot.stock(c, "market").filter(func(o): return o["id"] == "health_potion")[0]
	Loot.buy(c, potion)
	check_eq(int(c.inventory["health_potion"]), potions + 1, "a potion bought")
	var credits := c.credits
	var gain := Loot.sell(c, special["id"])
	check_eq(gain, Loot.sell_value(GameDB.get_db().get_item(special["id"])), "sold for 30%")
	check_eq(c.credits, credits + gain, "credits in")
	check(not c.rolled.has(special["id"]), "a sold roll is forgotten")
	check_eq(Loot.sell(c, "health_potion"), 0, "potions aren't sold back")


func test_haggling() -> void:
	var q := Loot.haggle_question(49, _rng())
	check_eq(q["counter"], 42, "15% off")
	check_eq(q["words"], "zweiundvierzig", "named in German")
	check_eq((q["options"] as Array).size(), 4, "four prices")
	check((q["options"] as Array).has(24), "the swapped digits are a choice (the classic mistake)")
	check_eq(q["options"][q["answer"]], 42, "the answer is the offer")
	var c := _hero("warrior", 3)
	var offer: Dictionary = Loot.stock(c, "smith").filter(func(o): return not o["special"])[0]
	Loot.haggle(c, offer["id"], true)
	check_eq(Loot.price_for(c, offer), Loot.haggled(int(offer["price"])), "a won haggle lowers the price")
	var other: Dictionary = Loot.stock(c, "smith").filter(func(o): return not o["special"])[1]
	Loot.haggle(c, other["id"], false)
	check_eq(Loot.price_for(c, other), int(other["price"]), "a lost haggle keeps the price")
	check_eq(Loot.haggle_result(c, other["id"]), "lost", "and no second try")
	c.quests_done.append("q_cellar")
	check_eq(Loot.haggle_result(c, other["id"]), "", "haggle again after a quest")


func test_loot_waits_on_the_enemy() -> void:
	var c := _hero("warrior", 4)
	var credits := c.credits
	var bag := c.inventory.duplicate()
	var rng := _rng(11)
	var r := {}
	for i in 30:
		r = c.apply_battle_result("bandit_captain", true, c.to_fighter(), rng, 4)
		if not (r["loot"] as Array).is_empty():
			break
	check(not (r["loot"] as Array).is_empty(), "the captain drops something")
	check_eq(c.unclaimed.get("items", []), r["loot"], "the loot lies on the enemy")
	check(c.unclaimed.get("coins", 0) > 0, "and some coins")
	var id: String = r["loot"][0]
	var had := int(c.inventory.get(id, 0))
	check(c.take_loot(id), "take one piece")
	check_eq(int(c.inventory.get(id, 0)), had + 1, "it goes to the bag")
	check(not c.equipped.values().has(id), "never straight onto the hero")
	check(c.new_items.has(id) or GameDB.get_db().get_item(id).get("slot", "") == "consumable", "and is marked new")
	check(not c.take_loot(id), "only once")
	var coins: int = c.unclaimed.get("coins", 0)
	var before := c.credits
	c.take_all_loot()
	check(c.unclaimed.is_empty(), "take all empties it")
	check(c.credits >= before + coins, "coins into the purse")
	check(c.credits > credits, "richer than before the fights")
	var back := CharacterData.from_dict(c.to_dict())
	check_eq(back.new_items, c.new_items.filter(func(x): return c.inventory.has(x)), "new marks are saved")
	check(bag.size() <= c.inventory.size(), "nothing left the bag")


func test_battle_drops_fit_the_class() -> void:
	var rng := _rng(2)
	for cid in ["warrior", "paladin", "mage"]:
		var c := _hero(cid, 6)
		var drops := 0
		for i in 60:
			var id := Loot.battle_drop(c, 6, false, rng)
			if id == "":
				continue
			drops += 1
			var item := GameDB.get_db().get_item(id)
			var classes: Array = item.get("classes", [])
			check(classes.is_empty() or classes.has(cid), "%s drop %s fits the class" % [cid, id])
			check(int(item.get("level", 1)) <= 6, "%s is not above the enemy's level" % id)
		check(drops > 5 and drops < 40, "%s: some fights drop gear (%d of 60)" % [cid, drops])
