extends TestCase
## Item level and the WoW-style gear comparison (0.35), and the Character tab's threshold pips.


func test_item_level_grows_with_level_and_rarity() -> void:
	var db := GameDB.get_db()
	check_eq(Loot.item_level(db.get_item("worn_longsword")), 5 * int(db.get_item("worn_longsword").get("level", 1)),
		"a common's item level is 5 per required level")
	check(Loot.item_level(db.get_item("wardens_greatblade")) > Loot.item_level(db.get_item("worn_longsword")),
		"an epic outranks the starting sword")
	check_eq(Loot.item_level(db.get_item("health_potion")), 0, "potions have no item level")
	var rolled := db.get_item("worn_longsword").duplicate(true)
	rolled["bonus"] = {"iron": 1, "salt": 1}
	check_eq(Loot.item_level(rolled), Loot.item_level(db.get_item("worn_longsword")) + 4, "+2 per rolled bonus stat")


func test_compare_rows_are_signed_and_ordered() -> void:
	var c := CharacterData.create("Hero", "warrior")
	var cur := GameDB.get_db().get_item(c.equipped["main_hand"])
	var epic := GameDB.get_db().get_item("wardens_greatblade")
	var rows := Loot.compare_rows(c, epic)
	check(not rows.is_empty(), "an epic changes something")
	check_eq(rows[0][0], "Damage", "damage comes first")
	check_eq(float(rows[0][1]), float(epic["damage"]) - float(cur["damage"]), "the damage delta")
	check_eq(Loot.compare_rows(c, cur), [], "the same item compares as no change")
	check_eq(Loot.upgrade_sign(c, epic), 1, "an epic is an upgrade")
	var code := Loot.compare_bbcode(c, epic)
	check(code.contains("Upgrade") and code.contains(UiKit.GOOD.to_html(false)), "green Upgrade verdict: " + code)
	check(code.contains(String(cur["name"])), "names what it replaces")


func test_two_handed_counts_the_off_hand() -> void:
	var c := CharacterData.create("Hero", "warrior")
	c.equipped["off_hand"] = "wooden_shield"
	var axe := {}
	for id: String in GameDB.get_db().items:
		if bool(GameDB.get_db().get_item(id).get("two_handed", false)):
			axe = GameDB.get_db().get_item(id)
			break
	check(not axe.is_empty(), "there is a two-handed weapon")
	check_eq(Loot.replaced(c, axe).size(), 2, "a two-handed weapon replaces weapon and shield")
	var shield := GameDB.get_db().get_item("wooden_shield")
	var armor_row: Array = Loot.compare_rows(c, axe).filter(func(r: Array) -> bool: return r[0] == "Armor")
	if int(shield.get("armor", 0)) > 0:
		check(not armor_row.is_empty() and float(armor_row[0][1]) < 0, "losing the shield shows as lost armor")
	check(Loot.compare_bbcode(c, axe).contains(String(shield["name"])), "the shield is named as replaced")


func test_empty_slot_fills() -> void:
	var c := CharacterData.create("Hero", "warrior")
	c.equipped.erase("trinket")
	var t := GameDB.get_db().get_item("moewenfeder")
	check_eq(Loot.upgrade_sign(c, t), 1, "an empty slot is always an upgrade")
	check(Loot.compare_bbcode(c, t).contains("fills it"), "says it fills the slot")


func test_threshold_pips_and_tip() -> void:
	check_eq(StatThresholds.pips("iron", 17.0), "◆◇◇", "one threshold at 17")
	check_eq(StatThresholds.pips("salt", 45.0), "◆◆◆", "all three at 45")
	var tip := StatThresholds.tip("flame", 31.0)
	check(tip.contains("◆ 30") and tip.contains("◇ 45"), "tip marks reached ones")


func test_visual_settings_defaults() -> void:
	check(VisualSettings.battle_speed() in VisualSettings.SPEEDS, "a valid starting battle speed")
