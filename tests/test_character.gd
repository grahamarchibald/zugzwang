extends TestCase
## Character progression, equipment, talents, saving.


func test_create_has_starting_kit() -> void:
	var c := CharacterData.create("Ana", "warrior")
	check_eq(c.equipped["main_hand"], "worn_longsword", "a warrior made directly starts with the armoury sword")
	check_eq(int(c.inventory.get("health_potion", 0)), 3, "starting potions")
	check(c.known_skills().has("heavy_blow") and not c.known_skills().has("charge"), "one core ability; Charge is a talent")
	check(not c.known_skills().has("rend"), "rend unlocks at 2")


func test_wanderer_start() -> void:
	var c := CharacterData.create("Ana", CharacterData.WANDERER)
	check(c.is_wanderer(), "a new game starts as a Wanderer")
	check_eq(c.equipped["main_hand"], "knotted_club", "with a knotted club")
	check_eq(c.equipped["chest"], "homespun_clothes", "and homespun clothes")
	check_eq(c.equipped["off_hand"], "", "and nothing else")
	check(c.known_skills().has("wanderer_bash"), "Bash from level 1")
	check_eq(c.doll_appearance()["main"], "club", "the club shows on the figure")
	check_eq(c.doll_appearance()["armor"], "homespun", "homespun clothes show on the figure")
	c.level = 3
	check_eq(c.talent_points_unspent(), 0, "talent points wait until a path is chosen")
	check(c.talent_tree().get("nodes", []).is_empty(), "no talent tree yet")


func test_choosing_a_path() -> void:
	var picks := {"warrior": ["worn_longsword", "main_hand"], "paladin": ["wooden_shield", "off_hand"], "mage": ["apprentice_staff", "main_hand"]}
	var options := ["warrior", "paladin", "mage"]
	for i in options.size():
		var cid: String = options[i]
		var c := CharacterData.create("Ana", CharacterData.WANDERER)
		for qid in ["q_cellar", "q_wolves", "q_letter"]:
			c.quests_done.append(qid)
		check_eq(c.quest_status("q_path"), "locked", "the armoury waits until the Tunnel-boss is beaten")
		c.quests_done.append("q_copper")
		c.level = 3
		c.auto_allocate()
		check_eq(c.quest_status("q_path"), "available", "the armoury opens after Kupferberg")
		c.advance_quest("q_path")
		c.choose_option("q_path", i)
		check_eq(c.class_id, cid, "option %d makes a %s" % [i, cid])
		check_eq(c.stat_points_unspent(), c.stat_points_total(), "%s: attribute points come back to spend again" % cid)
		check_eq(c.talent_points_unspent(), 1, "%s: one talent point on choosing a class, no backlog" % cid)
		var res := c.claim_reward("q_path")
		check(res["loot"].has(picks[cid][0]), "%s takes up the %s" % [cid, picks[cid][0]])
		check_eq(c.equipped[picks[cid][1]], picks[cid][0], "%s wears it at once" % cid)
		check_eq(c.equipped["back"], "adventurers_cloak", "%s: the pocketed cloak goes on the back" % cid)
		check_eq(c.doll_appearance()["cape"], "cloak", "%s: the cloak shows on the figure" % cid)
		check_eq(c.to_fighter().consumable_max, BattleEngine.MAX_CONSUMABLE_USES + 1, "%s: the cloak's pockets hold one more potion" % cid)
		check_eq(c.quest_status("q_keeper"), "available", "%s: the story goes on to Möwenspitz" % cid)
		if cid == "paladin":
			check_eq(c.equipped["main_hand"], "knotted_club", "the paladin keeps the club")


func test_warrior_level1_hp() -> void:
	var c := CharacterData.create("Ana", "warrior")
	check_eq(int(c.final_stats()["max_hp"]), 120 + 2 * 12, "hp = base + 2*might")


func test_leveling_grants_points() -> void:
	var c := CharacterData.create("Ana", "mage")
	var gained := c.add_xp(CharacterData.xp_for_level(1) + CharacterData.xp_for_level(2))
	check_eq(gained, 2, "two levels")
	check_eq(c.level, 3, "level 3")
	check_eq(c.stat_points_unspent(), 6, "3 stat points per level")
	check_eq(c.talent_points_unspent(), 1, "one point until level 4, then one per level")
	check(c.allocate_stat("flame"), "allocate works")
	check_eq(c.stat_points_unspent(), 5, "point spent")


func test_level_cap() -> void:
	var c := CharacterData.create("Ana", "warrior")
	c.add_xp(1000000)
	check_eq(c.level, CharacterData.MAX_LEVEL, "capped")
	check_eq(c.xp, 0, "xp zero at cap")


func test_finisher_comes_with_the_class() -> void:
	var c := CharacterData.create("Ana", "paladin")
	check_eq(c.to_fighter().finisher, "divine_shield", "the finisher comes with the class")
	check(c.to_fighter().uses_momentum, "and the Momentum bar with it")
	var w := CharacterData.create("Ana", CharacterData.WANDERER)
	check_eq(w.to_fighter().finisher, "", "the Wanderer has no finisher")
	check(not w.to_fighter().uses_momentum, "and no Momentum bar")


func test_talent_tiers_and_requirements() -> void:
	var c := CharacterData.create("Ana", "warrior")
	c.level = 10
	check(not c.can_learn_talent("w_execute")["ok"], "tier III locked at 0 points")
	check(not c.can_learn_talent("w_brutal_swings")["ok"], "tier II locked")
	check(not c.known_skills().has("pummel"), "Pummel is not given: it is learned")
	check(c.learn_talent("w_pummel"), "learn Pummel")
	check(c.known_skills().has("pummel"), "an ability node teaches its skill")
	check(c.learn_talent("w_pummel"), "rank 2 upgrades it")
	check(not c.learn_talent("w_pummel"), "max rank")
	check_near(float(c.talent_mods()["skill_cooldown"]["pummel"]), -1.0, 0.001, "Quick Pommel: cooldown -1")
	check(not c.can_learn_talent("w_shield_mastery")["ok"], "tier II needs 3 points first")
	check(c.learn_talent("w_toughness"), "toughness rank 1")
	check(c.can_learn_talent("w_shield_mastery")["ok"], "tier II open after 3 points, and Toughness learned")
	check(c.learn_talent("w_toughness") and c.learn_talent("w_toughness"), "toughness ranks 2 and 3")
	check(not c.learn_talent("w_toughness"), "max rank 3")
	var mods := c.talent_mods()
	check_near(float(mods["stat_pct"]["max_hp"]), 0.15, 0.001, "3 ranks of toughness = 15%")
	var themes := c.theme_points()
	check_eq(themes.get("bulwark", 0), 3, "three points in Bulwark")
	check_eq(themes.get("warlord", 0), 2, "two in Warlord")
	c.reset_talents()
	check_eq(c.talent_points_spent(), 0, "reset")
	check(not c.known_skills().has("pummel"), "reset forgets tree abilities")


func test_old_saves_get_their_points_back() -> void:
	var c := CharacterData.create("Ana", "warrior")
	c.level = 6
	var d := c.to_dict()
	d["version"] = 9
	d["talents"] = {"w_toughness": 3, "w_deep_wounds": 2}
	var back := CharacterData.from_dict(d)
	check_eq(back.talent_points_spent(), 0, "every point is refunded")
	check_eq(back.talent_points_unspent(), 3, "level 6: three to spend")


func test_talents_affect_stats() -> void:
	var c := CharacterData.create("Ana", "mage")
	c.level = 4
	var before: float = c.final_stats()["flame"]
	c.learn_talent("m_arcane_mind")
	check_near(c.final_stats()["flame"], before + 2.0, 0.001, "arcane mind +2 arcana")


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


func test_kit_on_the_way() -> void:
	var w := CharacterData.create("Ana", CharacterData.WANDERER)
	w.quest_steps["q_letter"] = w.db().get_quest("q_letter")["steps"].size() - 1
	w.claim_reward("q_letter")
	check_eq(w.equipped["chest"], "watch_gambeson", "the Reeve's gambeson goes straight on")
	check_eq(w.doll_appearance()["helm"], "none", "no hood on the Wanderer")
	for cid in ["warrior", "paladin", "mage"]:
		var c := CharacterData.create("Ana", cid)
		var q: Dictionary = c.db().get_quest("q_keeper")
		c.quest_steps["q_keeper"] = q["steps"].size() - 1
		var got: Array = c.claim_reward("q_keeper")["loot"]
		check_eq(got.size(), 1, "%s finds a second piece of kit at Möwenspitz" % cid)
		check(c.equipped.values().has(got[0]), "%s wears %s straight away" % [cid, got[0]])
		check_eq(c.visible_lines(q["steps"][-2]["lines"]).size(), 3, "%s sees only their own line about the stolen goods" % cid)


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
	check(up.max_hp > base.max_hp and up.get_stat("iron") > base.get_stat("iron"), "scaled up")


func test_quest_flow() -> void:
	var c := CharacterData.create("Ana", "paladin")
	check_eq(c.quest_status("q_cellar"), "available", "first quest available")
	check_eq(c.quest_status("q_wolves"), "locked", "second locked")
	check_eq(c.current_step("q_cellar")["type"], "dialogue", "starts with dialogue")
	c.advance_quest("q_cellar")
	check_eq(c.quest_status("q_cellar"), "in_progress", "in progress")
	check_eq(c.current_step("q_cellar")["type"], "battle", "then a battle")
	c.advance_quest("q_cellar")
	c.advance_quest("q_cellar")
	var r := c.claim_reward("q_cellar")
	check(r["xp"] > 0, "quest xp")
	check_eq(c.quest_status("q_cellar"), "done", "quest done")
	check_eq(c.quest_status("q_wolves"), "available", "next unlocked")
	check_eq(c.objectives()[0]["quest"], "q_wolves", "objective moves on to the next quest")


func test_branches_and_flags() -> void:
	var c := CharacterData.create("Ana", "mage")
	for q in ["q_cellar", "q_wolves", "q_letter", "q_copper", "q_keeper"]:
		c.quests_done.append(q)
	check_eq(c.quest_status("q_grain"), "available", "branch A open")
	check_eq(c.quest_status("q_jory"), "available", "branch B open")
	check_eq(c.quest_status("q_feud"), "locked", "the feud needs a branch")
	# Play Jörg's quest up to its choice.
	while c.current_step("q_jory")["type"] != "choice":
		c.advance_quest("q_jory")
	var lines := c.choose_option("q_jory", 0)
	check(c.has_flag("jory_captured"), "choice sets flag")
	check(lines.size() > 0, "choice returns follow-up lines")
	c.claim_reward("q_jory")
	check_eq(c.quest_status("q_feud"), "available", "either branch opens the feud")
	var shown := c.visible_lines(c.current_step("q_feud")["lines"])
	var texts: String = "".join(shown.map(func(l): return l["text"]))
	check(not texts.contains("{name}"), "name substituted")
	# The eloping lovers turn up in Mühlbach only if you helped them run.
	check_eq(c.find_npc("tamsin").get("map", ""), "tf_orchard", "Liesl waits in the orchard during the feud")
	c.flags["feud_eloped"] = true
	c.quests_done.append("q_feud")
	check_eq(c.find_npc("tamsin").get("map", ""), "mb_square", "after eloping she lives in Mühlbach")


func test_health_carries_between_fights() -> void:
	var c := CharacterData.create("Ana", "mage")
	var f := c.to_fighter()
	check_eq(f.hp, f.max_hp, "a fresh character starts at full health")
	f.hp = f.max_hp / 2
	f.resource = f.resource_max * 0.25
	c.keep_after_battle(f, true)
	check(absf(c.hp_frac - 0.5) < 0.02, "a won fight keeps the health it ended with")
	check(absf(c.mana_frac - 0.25) < 0.02, "and the mana")
	var f2 := c.to_fighter()
	check(absf(float(f2.hp) / f2.max_hp - 0.5) < 0.02, "the next fight starts from there")
	check(absf(f2.resource / f2.resource_max - 0.25) < 0.02, "with the mana left")
	var boost := 1.0 + float(c.final_stats()["salt"]) / 100.0
	c.regen(30.0)
	check(absf(c.hp_frac - 1.0) < 0.001, "30 s out of combat recovers half the health")
	check(absf(c.mana_frac - (0.25 + 0.5 * boost)) < 0.001, "and half the mana, a little more with Constitution")
	check(not c.is_rested(), "a mage is not rested until the mana is back too")
	c.regen(15.0)
	check(c.is_rested(), "full again")
	check(boost > 1.0, "Constitution speeds recovery")
	f2.hp = 0
	c.keep_after_battle(f2, false)
	check(absf(c.hp_frac - 0.25) < 0.001, "a lost fight leaves a quarter of your health")
	c.restore()
	check(c.is_rested(), "resting refills at once")
	var w := CharacterData.create("Bo", "warrior")
	check(not w.uses_mana(), "warriors use rage, which always starts empty")
	check_eq(w.to_fighter().resource, 0.0, "rage starts at 0")


func test_save_roundtrip() -> void:
	var c := CharacterData.create("Ana", "paladin")
	c.add_xp(500)
	c.allocate_stat("salt")
	c.learn_talent("p_devotion")
	c.add_item("iron_shield")
	c.flags["jory_captured"] = true
	c.quests_done.append("q_cellar")
	c.quest_steps["q_wolves"] = 2
	c.hp_frac = 0.5
	c.map_id = "mb_quay"
	c.map_pos = Vector2(700, 720)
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
	var cellar := c.db().get_quest("q_cellar")
	check_eq(CharacterData.step_npc(cellar, 0), "benet", "first step belongs to the giver")
	check_eq(CharacterData.step_npc(cellar, 1), "", "battles belong to their spot")
	check_eq(CharacterData.step_npc(cellar, 2), "benet", "after the fight you go back to Benedikt to hand it in")
	check_eq(c.npc_quest("benet").get("marker", ""), "!", "Benedikt offers a new quest")
	check(c.active_spots("abbey_cellar").is_empty(), "no battle spot before talking to Benedikt")
	c.advance_quest("q_cellar")
	check_eq(c.npc_quest("benet").get("marker", ""), "?-", "a grey ? over Benedikt until the fight is won")
	check(not c.npc_quest("benet").get("talk", true), "and nothing to play with him yet")
	var spots := c.active_spots("abbey_cellar")
	check_eq(spots.size(), 1, "the thief waits at its spot")
	check_eq(spots[0]["enemy"], "burrowkin_digger", "spot enemy")
	check(c.objective_text("q_cellar").begins_with("Face "), "objective points to the fight")
	c.advance_quest("q_cellar")
	check_eq(c.pending_auto_quest(), "", "nothing plays on its own after the fight")
	check_eq(c.npc_quest("benet").get("marker", ""), "?", "a gold ? where the quest is handed in")
	check(c.objective_text("q_cellar").begins_with("Return to "), "the objective says to hand it in")
	check_eq(c.find_npc("maren").get("map", ""), "mb_square", "Gerlinde is in the market square")
	check_eq(c.find_npc("corrie"), {}, "the keeper is missing until you free him")
	c.quests_done.append("q_lamp")
	check_eq(c.find_npc("corrie").get("map", ""), "gp_cliffs", "Knut is back at his lighthouse")


func test_appearance_choices() -> void:
	var c := CharacterData.create("Ana", CharacterData.WANDERER)
	c.appearance["build"] = "f"
	c.appearance["hair_style"] = "braid"
	c.appearance["beard"] = "none"
	var look := c.doll_appearance()
	check_eq(look["build"], "f", "build shows on the figure")
	check_eq(look["hair_style"], "braid", "hairstyle shows on the figure")
	var back := CharacterData.from_dict(c.to_dict())
	check_eq(back.appearance["hair_style"], "braid", "looks are saved")
	var parts: Dictionary = ArtFigure.data()["parts"]
	for style in ["short", "cropped", "long", "ponytail", "braid", "braids", "bun", "curly"]:
		check(parts.has("humanoid/hair_" + style), "hairstyle %s has art" % style)
	for beard in ["stubble", "short", "full", "moustache"]:
		check(parts.has("humanoid/beard_" + beard), "beard %s has art" % beard)
	check(parts.has("humanoid/head_f"), "the feminine face has art")


func test_map_shows_what_you_know() -> void:
	var c := CharacterData.create("Ana", CharacterData.WANDERER)
	check(not c.map_known("mb_square"), "a new hero knows nothing of the market")
	c.visit("abbey_yard")
	check(c.map_known("abbey_yard"), "walked onto")
	var view := WorldMapView.new(c, "abbey_yard")
	check_eq(view.screen_state("abbey_yard"), "known", "where you stand")
	check_eq(view.screen_state("mb_road"), "near", "the next screen shows as unexplored")
	check_eq(view.screen_state("mb_square"), "", "two screens away stays blank")
	check_eq(c.reveal(["mb_square", "nowhere"]), ["mb_square"], "a townsperson tells of the market")
	check(c.reveal(["mb_square"]).is_empty(), "only once")
	check_eq(view.screen_state("mb_square"), "known", "heard of shows in full")
	check(c.quest_places("q_grain").has("tf_tull"), "a quest's fights are its places")
	check(c.quest_places("q_letter").has("mb_square"), "and the people you talk to")
	check(not c.map_known("tf_tull"), "Acker Farm unknown before the quest")
	c.quests_done.append_array(["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper"])
	c.quest_steps["q_grain"] = 1
	check(c.map_known("tf_tull"), "a begun quest puts its places on the map")
	var back := CharacterData.from_dict(c.to_dict())
	check_eq(back.explored, c.explored, "explored is saved")
	check_eq(back.heard_of, c.heard_of, "heard of is saved")
	var old := c.to_dict()
	old.erase("explored")
	old.erase("heard_of")
	old["version"] = 9
	var migrated := CharacterData.from_dict(old)
	check(migrated.explored.has("abbey_cellar") and migrated.explored.has("mb_square"), "old saves: finished quests' places count as walked")
	view.free()
	var tells := 0
	for m: Dictionary in GameDB.get_db().maps.values():
		for n: Dictionary in m.get("npcs", []):
			if n.has("tells"):
				tells += 1
				for sid in n["tells"]["maps"]:
					check(GameDB.get_db().maps.has(sid), "%s tells of a real place" % sid)
	check(tells >= 6, "townsfolk tell of places (%d)" % tells)


func test_rast_heals_by_right_answers() -> void:
	var c := CharacterData.create("Ana", "mage")
	c.hp_frac = 0.0
	c.mana_frac = 0.0
	check_eq(c.rest_by(0.0), 0, "a wrong answer restores nothing")
	check_eq(c.hp_frac, 0.0, "still empty")
	var streak_total := 0.0
	for i in range(1, 6):
		streak_total += CharacterData.rast_gain(i)
	check(streak_total >= 1.0, "five right in a row is a full rest")
	check(CharacterData.rast_gain(3) > CharacterData.rast_gain(1), "a streak restores more")
	var mixed := CharacterData.rast_gain(1) * 3   # right, wrong, right, wrong, right
	check(mixed < 0.5, "missing words breaks the streak")
	var hp := c.rest_by(CharacterData.rast_gain(1))
	check(hp > 0 and is_equal_approx(c.hp_frac, 0.15), "+15% health on a first right answer")
	check(is_equal_approx(c.mana_frac, 0.15), "and mana")
	c.rest_by(5.0)
	check(c.is_rested(), "capped at full")


func test_three_save_slots() -> void:
	var real := SaveSystem.slot_dir
	SaveSystem.slot_dir = "user://test_slots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SaveSystem.slot_dir))
	for s in range(1, SaveSystem.SLOTS + 1):
		SaveSystem.delete_save(SaveSystem.slot_path(s))
	check_eq(SaveSystem.characters().size(), 0, "no characters yet")
	check_eq(SaveSystem.first_empty_slot(), 1, "the first slot is free")
	check_eq(SaveSystem.last_played_slot(), 0, "nothing to continue")
	var names := ["Ana", "Bo", "Cyd"]
	for i in 3:
		var c := CharacterData.create(names[i], ["warrior", "paladin", "mage"][i])
		c.level = i + 2
		check(SaveSystem.save(c, SaveSystem.slot_path(i + 1)), "save slot %d" % (i + 1))
	var chars := SaveSystem.characters()
	check_eq(chars.size(), 3, "three characters side by side")
	check_eq((chars[2] as CharacterData).char_name, "Bo", "each slot keeps its own hero")
	check_eq(SaveSystem.first_empty_slot(), 0, "all slots full")
	check(SaveSystem.describe(chars[3]).begins_with("Level 4 Mage"), "a line for the title screen: " + SaveSystem.describe(chars[3]))
	SaveSystem.delete_save(SaveSystem.slot_path(2))
	check_eq(SaveSystem.first_empty_slot(), 2, "deleting frees that slot")
	check_eq(SaveSystem.characters().size(), 2, "the others stay")
	check(SaveSystem.load_character(SaveSystem.slot_path(3)).char_name == "Cyd", "slot 3 untouched")
	for s in range(1, SaveSystem.SLOTS + 1):
		SaveSystem.delete_save(SaveSystem.slot_path(s))
	SaveSystem.slot_dir = real
	check_eq(SaveSystem.slot_path(1), SaveSystem.SAVE_PATH, "slot 1 is the old single save, so it carries over")


func test_saves_follow_the_rename() -> void:
	var base := ProjectSettings.globalize_path("user://rename_test")
	var old := base.path_join("Old Name")
	var here := base.path_join("New Name")
	for d in [old, here]:
		DirAccess.make_dir_recursive_absolute(d)
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
	var c := CharacterData.create("Ana", "warrior")
	SaveSystem.save(c, old.path_join("save_slot_2.json"))
	var cfg := FileAccess.open(old.path_join("settings.cfg"), FileAccess.WRITE)
	cfg.store_string("[audio]\nmusic=0.3\n")
	cfg.close()
	FileAccess.open(old.path_join("other.txt"), FileAccess.WRITE).store_string("x")
	check_eq(SaveSystem.migrate_old_folder("Old Name", here), 2, "the save and the settings come along")
	check_eq(SaveSystem.load_character(here.path_join("save_slot_2.json")).char_name, "Ana", "the hero is in the new folder")
	check(not FileAccess.file_exists(here.path_join("other.txt")), "only saves and settings")
	check(FileAccess.file_exists(old.path_join("save_slot_2.json")), "the old files stay where they were")
	check_eq(SaveSystem.migrate_old_folder("Old Name", here), 0, "only once: the new folder has its own saves now")
	check_eq(SaveSystem.migrate_old_folder("Missing Name", base.path_join("Third")), 0, "no old folder, nothing to do")
	for d in [old, here]:
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
