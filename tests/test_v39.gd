extends TestCase
## 0.39: equipment screen core helpers (bag cells, slot item picker, full-bag equip/unequip checks, 8 gear slots).


func _hero(cls: String = "warrior", lvl: int = 5) -> CharacterData:
	var c := CharacterData.create("H", cls)
	c.level = lvl
	c.inventory.clear()
	return c


func test_slots_has_exactly_eight() -> void:
	check_eq(CharacterData.SLOTS.size(), 8, "exactly 8 gear slots")
	check_eq(CharacterData.SLOTS, ["main_hand", "off_hand", "ranged", "head", "shoulder", "chest", "back", "trinket"],
		"the 8 gear slots in order")


func test_bag_cells_stack_split_and_bag_used() -> void:
	var c := _hero()
	c.add_item("health_potion", 25)
	c.add_item("torn_pelt", 13)
	c.add_item("worn_longsword", 2)
	var cells: Array[Dictionary] = c.bag_cells()
	check_eq(cells.size(), c.bag_used(), "cells.size() equals bag_used()")
	check_eq(cells.size(), 6, "2 swords + 2 potion stacks + 2 pelt stacks")
	check_eq(cells[0], {"id": "worn_longsword", "count": 1}, "first non-stacking gear cell")
	check_eq(cells[1], {"id": "worn_longsword", "count": 1}, "second non-stacking gear cell")
	check_eq(cells[2], {"id": "health_potion", "count": 20}, "first potion stack is 20")
	check_eq(cells[3], {"id": "health_potion", "count": 5}, "second potion stack is 5")
	check_eq(cells[4], {"id": "torn_pelt", "count": 10}, "first junk stack is 10")
	check_eq(cells[5], {"id": "torn_pelt", "count": 3}, "second junk stack is 3")


func test_bag_cells_order_and_determinism() -> void:
	var c := _hero()
	# Add in scrambled order: junk, consumable, off_hand, lower/higher/tied main_hand
	c.add_item("torn_pelt", 2)
	c.add_item("health_potion", 3)
	c.add_item("chipped_dice", 1)
	c.add_item("wooden_shield", 1)
	c.add_item("iron_shield", 1)
	c.add_item("worn_longsword", 1)
	c.add_item("knotted_club", 1)
	c.add_item("ironbark_blade", 1)
	var cells: Array[Dictionary] = c.bag_cells()
	check_eq(cells.size(), c.bag_used(), "cells match bag_used")
	var ids: Array[String] = []
	for cell: Dictionary in cells:
		ids.append(String(cell["id"]))
	check_eq(ids, [
		"ironbark_blade",
		"knotted_club",
		"worn_longsword",
		"iron_shield",
		"wooden_shield",
		"chipped_dice",
		"health_potion",
		"torn_pelt",
	], "gear by SLOTS then iLvl desc then id, then non-gear by id")
	check_eq(c.bag_cells(), cells, "deterministic across calls")


func test_bag_items_for_slot_and_unequippable() -> void:
	var c := _hero("warrior", 1)
	c.add_item("worn_longsword", 2)
	c.add_item("knotted_club", 1)
	c.add_item("ironbark_blade", 1)   # level 6: too high for level 1 hero
	c.add_item("wooden_shield", 1)
	c.add_item("health_potion", 5)
	var mains: Array[String] = c.bag_items_for("main_hand")
	check_eq(mains, ["ironbark_blade", "knotted_club", "worn_longsword"],
		"distinct ids, best iLvl first, ties by id, includes too-high-level item")
	check(not bool(c.can_equip("ironbark_blade")["ok"]), "ironbark_blade is too high level")
	check_eq(c.bag_items_for("off_hand"), ["wooden_shield"], "off_hand matches")
	check_eq(c.bag_items_for("ranged"), [], "empty when none in bag")
	check_eq(c.bag_items_for("unknown_slot"), [], "empty for unknown slot")
	check_eq(c.bag_items_for("consumable"), [], "empty for non-gear slot")


func test_full_bag_one_for_one_swap() -> void:
	var c := _hero("warrior", 5)
	c.equipped["main_hand"] = "worn_longsword"
	c.equipped["off_hand"] = "wooden_shield"
	c.add_item("bandit_cutlass", 1)
	c.add_item("knotted_club", c.bag_slots - 1)
	check_eq(c.bag_free(), 0, "bag is full")
	var chk: Dictionary = c.equip_check("bandit_cutlass")
	check(bool(chk["ok"]), "1-for-1 swap allowed on full bag: %s" % String(chk["reason"]))
	check(c.equip("bandit_cutlass"), "equip succeeds")
	check_eq(c.equipped["main_hand"], "bandit_cutlass", "swapped in")
	check_eq(c.bag_used(), c.bag_slots, "bag stays at limit")


func test_full_bag_two_hander_refusal() -> void:
	var c := _hero("warrior", 5)
	c.spec_id = "berserker"
	c.equipped["main_hand"] = "worn_longsword"
	c.equipped["off_hand"] = "wooden_shield"
	c.add_item("bearded_axe", 1)   # two-handed berserker axe
	c.add_item("knotted_club", c.bag_slots - 1)
	check_eq(c.bag_free(), 0, "bag is full")
	check(bool(c.can_equip("bearded_axe")["ok"]), "can_equip itself still allows it")
	var chk: Dictionary = c.equip_check("bearded_axe")
	check(not bool(chk["ok"]), "equip_check refuses 2H over main+off when bag is full")
	check(String(chk["reason"]) != "", "refusal includes a reason")
	c.drop_item("knotted_club", 1)
	check_eq(c.bag_free(), 1, "one free slot now")
	check(bool(c.equip_check("bearded_axe")["ok"]), "2H allowed once 1 slot is free")


func test_full_bag_can_unequip_refusal() -> void:
	var c := _hero("warrior", 5)
	c.equipped["main_hand"] = "worn_longsword"
	c.equipped["trinket"] = ""
	c.add_item("knotted_club", c.bag_slots)
	check_eq(c.bag_free(), 0, "bag is full")
	var chk: Dictionary = c.can_unequip("main_hand")
	check(not bool(chk["ok"]), "can_unequip refuses on full bag")
	check(String(chk["reason"]) != "", "refusal gives a reason")
	check(not bool(c.can_unequip("trinket")["ok"]), "empty slot cannot be unequipped")
	check(not bool(c.can_unequip("boots")["ok"]), "unknown slot cannot be unequipped")
	c.drop_item("knotted_club", 1)
	check(bool(c.can_unequip("main_hand")["ok"]), "can_unequip succeeds once a slot is free")
