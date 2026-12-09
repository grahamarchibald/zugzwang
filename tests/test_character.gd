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
	var c2 := CharacterData.create("Bo", "warrior")
	var r2 := c2.apply_battle_result("bandit_thug", true, c2.to_fighter(), rng, 3)
	check(r2["xp"] > r["xp"], "higher-level version of an enemy gives more xp")


func test_enemy_level_scaling() -> void:
	var def := GameDB.get_db().get_enemy("bandit_thug")
	var base := Fighter.from_enemy(def, 1, "e")
	var up := Fighter.from_enemy(def, 1, "e", 4)
	check_eq(up.level, 4, "level override")
	check(up.max_hp > base.max_hp and up.get_stat("might") > base.get_stat("might"), "scaled up")


func test_quest_flow() -> void:
	var c := CharacterData.create("Ana", "paladin")
	check_eq(c.quest_status("q_priory"), "available", "first quest available")
	check_eq(c.quest_status("q_dig_site"), "locked", "second locked")
	check_eq(c.current_step("q_priory")["type"], "dialogue", "starts with dialogue")
	c.advance_quest("q_priory")
	check_eq(c.quest_status("q_priory"), "in_progress", "in progress")
	check_eq(c.current_step("q_priory")["type"], "battle", "then a battle")
	c.advance_quest("q_priory")
	c.advance_quest("q_priory")
	var r := c.claim_reward("q_priory")
	check(r["xp"] > 0, "quest xp")
	check_eq(c.quest_status("q_priory"), "done", "quest done")
	check_eq(c.quest_status("q_dig_site"), "available", "next unlocked")
	check_eq(c.objectives()[0]["quest"], "q_dig_site", "objective moves on to the next quest")


func test_branches_and_flags() -> void:
	var c := CharacterData.create("Ana", "mage")
	for q in ["q_priory", "q_dig_site", "q_hollowdeep", "q_report"]:
		c.quests_done.append(q)
	check_eq(c.quest_status("q_seed"), "available", "branch A open")
	check_eq(c.quest_status("q_jory"), "available", "branch B open")
	check_eq(c.quest_status("q_road_east"), "locked", "road east needs a branch")
	# Play Jory's quest up to its choice.
	var steps: Array = GameDB.get_db().get_quest("q_jory")["steps"]
	while c.current_step("q_jory")["type"] != "choice":
		c.advance_quest("q_jory")
	var lines := c.choose_option("q_jory", 0)
	check(c.has_flag("jory_captured"), "choice sets flag")
	check(lines.size() > 0, "choice returns follow-up lines")
	c.claim_reward("q_jory")
	check_eq(c.quest_status("q_road_east"), "available", "either branch unlocks the road east")
	var shown := c.visible_lines(c.current_step("q_road_east")["lines"])
	var texts: String = "".join(shown.map(func(l): return l["text"]))
	check(texts.contains("confession"), "flagged line shown")
	check(not texts.contains("barley"), "unflagged line hidden")
	check(not texts.contains("{name}"), "name substituted")


func test_save_roundtrip() -> void:
	var c := CharacterData.create("Ana", "paladin")
	c.add_xp(500)
	c.allocate_stat("focus")
	c.learn_talent("p_devotion")
	c.add_item("iron_shield")
	c.flags["jory_captured"] = true
	c.quests_done.append("q_priory")
	c.quest_steps["q_dig_site"] = 2
	c.appearance["hair"] = "#ff0000"
	var path := "user://test_save.json"
	check(SaveSystem.save(c, path), "save ok")
	var c2 := SaveSystem.load_character(path)
	check(c2 != null, "load ok")
	check_eq(c2.to_dict(), c.to_dict(), "roundtrip identical")
	SaveSystem.delete_save(path)
	check(not SaveSystem.has_save(path), "deleted")


func test_overworld_routing() -> void:
	var c := CharacterData.create("Ana", "warrior")
	var priory := c.db().get_quest("q_priory")
	check_eq(CharacterData.step_npc(priory, 0), "hale", "first step belongs to the giver")
	check_eq(CharacterData.step_npc(priory, 1), "", "battles belong to their spot")
	check_eq(CharacterData.step_npc(priory, 2), "auto", "the dialogue after a battle plays on its own")
	check_eq(c.npc_quest("hale").get("marker", ""), "!", "Hale offers a new quest")
	check(c.active_spots("ashford").is_empty(), "no battle spot before talking to Hale")
	c.advance_quest("q_priory")
	check_eq(c.npc_quest("hale"), {}, "Hale has nothing more to say until the fight")
	var spots := c.active_spots("ashford")
	check_eq(spots.size(), 1, "the thief waits at its spot")
	check_eq(spots[0]["enemy"], "burrowkin_digger", "spot enemy")
	check(c.objective_text("q_priory").begins_with("Face "), "objective points to the fight")
	c.advance_quest("q_priory")
	check_eq(c.pending_auto_quest(), "q_priory", "the follow-up plays automatically")
	check(c.find_npc("maren").get("map", "") == "millbrook", "Maren is in Millbrook")
	check_eq(c.find_npc("cael"), {}, "Cael only appears after you spare him")
	c.flags["spared_raider"] = true
	c.quests_done.append("q_raiders")
	check_eq(c.find_npc("cael").get("map", ""), "greyfield", "spared Cael stays at the steading")
