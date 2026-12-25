extends TestCase
## 0.37: a limited bag (stacks, bigger bags, full-bag looting), junk, Hiltrud's honing and reforging, paid talent
## resets, and roaming foes that notice the hero by level ("con" colours).


func _hero(cls := "warrior", lvl := 6) -> CharacterData:
	var c := CharacterData.create("H", cls)
	c.level = lvl
	c.inventory.clear()
	return c


func test_bag_slots_and_stacks() -> void:
	var c := _hero()
	check_eq(c.bag_slots, CharacterData.BAG_START, "starting bag")
	c.add_item("health_potion", 25)
	check_eq(c.bag_used(), 0, "0.65: potions ride in the belt, not the bag")
	c.add_item("torn_pelt", 3)
	check_eq(c.bag_used(), 1, "junk stacks")
	c.add_item("worn_longsword", 2)
	check_eq(c.bag_used(), 3, "gear does not stack")
	check(c.has_room_for("torn_pelt"), "room in the pelt stack")


func test_full_bag_blocks_loot() -> void:
	var c := _hero()
	c.add_item("worn_longsword", c.bag_slots)
	check_eq(c.bag_free(), 0, "full")
	check(not c.has_room_for("bearded_axe"), "no room for gear")
	c.unclaimed = {"coins": 5, "items": ["bearded_axe"]}
	check(not c.take_loot("bearded_axe"), "can't take into a full bag")
	var left := c.take_all_loot()
	check_eq(left, ["bearded_axe"], "left behind")
	check_eq(c.credits, 5, "coins always fit")
	c.drop_item("worn_longsword")
	check(c.has_room_for("bearded_axe"), "dropping makes room")


func test_bigger_bag_from_the_market() -> void:
	var c := _hero()
	c.credits = 1000
	var offer: Dictionary = {}
	for o: Dictionary in Loot.stock(c, "market"):
		if o["id"] == "leather_satchel":
			offer = o
	check(not offer.is_empty(), "satchel for sale")
	check_eq(Loot.buy(c, offer), "", "bought")
	check_eq(c.bag_slots, 20, "20 slots")
	check(not c.inventory.has("leather_satchel"), "the bag is worn, not carried")
	check(Loot.stock(c, "market").all(func(o: Dictionary) -> bool: return o["id"] != "leather_satchel"), "not sold again")
	var c2 := CharacterData.from_dict(c.to_dict())
	check_eq(c2.bag_slots, 20, "saved")


func test_junk_drops_and_sells() -> void:
	var c := _hero()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var got := 0
	for i in 40:
		got += Loot.junk_drop(GameDB.get_db().get_enemy("grey_wolf"), rng).size()
	check(got > 15 and got < 40, "wolves usually leave something (%d of 40)" % got)
	c.add_item("torn_pelt", 4)
	c.add_item("chipped_dice")
	var gain := Loot.sell_junk(c)
	check_eq(gain, 4 * 3 + 4, "junk sells at full price")
	check(c.inventory.is_empty(), "all sold")


func test_hone_plain_item_worn() -> void:
	var c := _hero()
	c.credits = 1000
	var before := GameDB.get_db().get_item(c.equipped["main_hand"])
	var cost := Loot.hone_cost(before)
	check(cost >= 15, "honing costs")
	check_eq(Loot.hone(c, c.equipped["main_hand"]), "", "honed")
	var after := GameDB.get_db().get_item(c.equipped["main_hand"])
	check(String(c.equipped["main_hand"]).contains("#"), "became an instance")
	check(int(after["damage"]) > int(before["damage"]), "more damage")
	check_eq(Loot.item_level(after), Loot.item_level(before) + 2, "+2 iLvl")
	check(String(after["name"]).ends_with("+1"), "named +1")
	check(Loot.hone_cost(after) > cost, "the next step costs more")
	var spent := cost
	for i in 2:
		var k := Loot.hone_cost(GameDB.get_db().get_item(c.equipped["main_hand"]))
		spent += k
		Loot.hone(c, c.equipped["main_hand"])
	check_eq(Loot.hone_cost(GameDB.get_db().get_item(c.equipped["main_hand"])), 0, "+3 is the most")
	check_eq(c.credits, 1000 - spent, "paid")
	var c2 := CharacterData.from_dict(c.to_dict())
	check_eq(int(GameDB.get_db().get_item(c2.equipped["main_hand"]).get("hone", 0)), 3, "honing is saved")


func test_hone_and_reforge_rolled() -> void:
	var c := _hero("warrior", 8)
	c.credits = 5000
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var id := c.gain_item("captains_mace", rng)
	var item := GameDB.get_db().get_item(id)
	check(not (item.get("bonus", {}) as Dictionary).is_empty(), "rolled")
	check_eq(Loot.hone(c, id), "", "honed in the bag")
	check(c.inventory.has(id), "same instance")
	check_eq(int(GameDB.get_db().get_item(id)["hone"]), 1, "hone 1")
	check(Loot.reforge_cost(GameDB.get_db().get_item(id)) > 0, "can reforge")
	check_eq(Loot.reforge(c, id, rng), "", "reforged")
	check_eq(int(GameDB.get_db().get_item(id)["hone"]), 1, "honing kept")
	check_eq(Loot.reforge_cost(GameDB.get_db().get_item("worn_longsword")), 0, "commons can't be reforged")


func test_talent_reset_costs_after_the_first() -> void:
	var c := _hero("paladin", 7)
	c.credits = 500
	check(c.learn_talent("p_mending_light"), "learned")
	check_eq(c.talent_reset_cost(), 0, "first reset free")
	check_eq(c.pay_talent_reset(), "", "reset")
	c.learn_talent("p_mending_light")
	check_eq(c.talent_reset_cost(), 42, "then 6 a level")
	check_eq(c.pay_talent_reset(), "", "paid")
	check_eq(c.credits, 458, "credits taken")
	c.learn_talent("p_mending_light")
	check_eq(c.talent_reset_cost(), 84, "more each time")
	c.credits = 10
	check(c.pay_talent_reset() != "", "can't afford")


func test_con_colours_and_awareness() -> void:
	check_eq(Aggro.con(3, 6), "grey", "3 below")
	check_eq(Aggro.con(5, 6), "green", "1 below")
	check_eq(Aggro.con(6, 6), "yellow", "same")
	check_eq(Aggro.con(7, 6), "orange", "1 above")
	check_eq(Aggro.con(9, 6), "red", "3 above")
	check_eq(float(Aggro.CON["grey"]["range"]), 0.0, "grey foes never notice")
	check(not bool(Aggro.CON["green"]["chase"]), "green foes don't chase")
	check(float(Aggro.CON["red"]["speed"]) > 300.0, "red foes outrun the hero")
	check(Aggro.aware_dist(Vector2(500, 760), Vector2(500, 660)) > float(Aggro.CON["yellow"]["range"]),
		"slipping past along the back of the floor stays out of a yellow foe's notice")
	check(Aggro.aware_dist(Vector2(500, 700), Vector2(620, 700)) < float(Aggro.CON["yellow"]["range"]), "but not straight past")


func test_duel_hall_respects_the_bag() -> void:
	var c := _hero()
	c.add_item("worn_longsword", c.bag_slots)
	for s: Dictionary in DuelHall.stock(c):
		if String(s["item"]) != "health_potion":
			check(not s["ok"], "full bag: %s" % s["item"])
