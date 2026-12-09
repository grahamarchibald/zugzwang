extends TestCase
## Character progression, equipment, talents, saving.


func test_create_has_starting_kit() -> void:
	var c := CharacterData.create("Ana", "warrior")
	check_eq(c.equipped["main_hand"], "worn_longsword", "starting weapon")
	check_eq(int(c.inventory.get("health_potion", 0)), 3, "starting potions")
	check(c.known_skills().has("charge") and c.known_skills().has("heavy_blow"), "level 1 kit")
	check(not c.known_skills().has("rend"), "rend unlocks at 2")


func test_warrior_level1_hp() -> void:
	var c := CharacterData.create("Ana", "warrior")
	check_eq(int(c.final_stats()["max_hp"]), 120 + 2 * 12, "hp = base + 2*might")


func test_leveling_grants_points() -> void:
	var c := CharacterData.create("Ana", "mage")
	var gained := c.add_xp(CharacterData.xp_for_level(1) + CharacterData.xp_for_level(2))
	check_eq(gained, 2, "two levels")
	check_eq(c.level, 3, "level 3")
	check_eq(c.stat_points_unspent(), 6, "3 stat points per level")
	check_eq(c.talent_points_unspent(), 2, "1 talent point per level")
	check(c.allocate_stat("arcana"), "allocate works")
	check_eq(c.stat_points_unspent(), 5, "point spent")


func test_level_cap() -> void:
	var c := CharacterData.create("Ana", "warrior")
	c.add_xp(1000000)
	check_eq(c.level, CharacterData.MAX_LEVEL, "capped")
	check_eq(c.xp, 0, "xp zero at cap")


func test_finisher_unlocks_at_5() -> void:
	var c := CharacterData.create("Ana", "paladin")
	check_eq(c.to_fighter().finisher, "", "no finisher at 1")
	c.level = 5
	check_eq(c.to_fighter().finisher, "divine_shield", "finisher at 5")


func test_talent_tiers_and_requirements() -> void:
	var c := CharacterData.create("Ana", "warrior")
	c.level = 10
	check(not c.can_learn_talent("w_battle_trance")["ok"], "tier 3 locked at 0 points")
	check(not c.can_learn_talent("w_shield_wall")["ok"], "tier 2 locked")
	for i in 3:
		check(c.learn_talent("w_toughness"), "toughness rank %d" % (i + 1))
	check(not c.learn_talent("w_toughness"), "max rank 3")
	check(c.can_learn_talent("w_shield_wall")["ok"], "tier 2 + requirement met")
	var mods := c.talent_mods()
	check_near(float(mods["stat_pct"]["max_hp"]), 0.15, 0.001, "3 ranks of toughness = 15%")
	c.reset_talents()
	check_eq(c.talent_points_spent(), 0, "reset")


func test_talents_affect_stats() -> void:
	var c := CharacterData.create("Ana", "mage")
	c.level = 4
	var before: float = c.final_stats()["arcana"]
	c.learn_talent("m_arcane_mind")
	check_near(c.final_stats()["arcana"], before + 2.0, 0.001, "arcane mind +2 arcana")


func test_equipment_rules() -> void:
	var c := CharacterData.create("Ana", "mage")
	c.add_item("worn_longsword")
	check(not c.can_equip("worn_longsword")["ok"], "mage can't use swords")
	c.add_item("magus_staff")
	check(not c.can_equip("magus_staff")["ok"], "level requirement")
	c.level = 6
	check(c.equip("magus_staff"), "equip after level")
	check_eq(c.equipped["main_hand"], "magus_staff", "equipped")
	check_eq(int(c.inventory.get("apprentice_staff", 0)), 1, "old weapon returned to bag")
	check(c.unequip("trinket") == false, "nothing to unequip")


func test_battle_rewards() -> void:
	var c := CharacterData.create("Ana", "warrior")
	var f := c.to_fighter()
	f.consumables["health_potion"] = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var r := c.apply_battle_result("bandit_thug", true, f, rng)
	check(r["xp"] > 0, "xp awarded")
	check(c.victories.get("bandit_thug", 0) == 1, "victory recorded")
	check(int(c.inventory.get("health_potion", 0)) >= 1, "potions synced from fighter")
	check(c.is_encounter_unlocked(1), "next encounter unlocked")
	check(not c.is_encounter_unlocked(2), "later encounter still locked")


func test_save_roundtrip() -> void:
	var c := CharacterData.create("Ana", "paladin")
	c.add_xp(500)
	c.allocate_stat("focus")
	c.learn_talent("p_devotion")
	c.add_item("iron_shield")
	var path := "user://test_save.json"
	check(SaveSystem.save(c, path), "save ok")
	var c2 := SaveSystem.load_character(path)
	check(c2 != null, "load ok")
	check_eq(c2.to_dict(), c.to_dict(), "roundtrip identical")
	SaveSystem.delete_save(path)
	check(not SaveSystem.has_save(path), "deleted")
