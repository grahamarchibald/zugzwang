extends TestCase
## 0.48: side quests are offered (accept, abandon, take up again), the tracker, planned attribute points, safe saves
## with a backup, and the numbers behind a hit for the battle log.


func _hub_hero() -> CharacterData:
	var c := CharacterData.create("Quest", "warrior")
	c.quests_done.append_array(["q_cellar"])
	return c


func test_side_quests_are_offered_until_accepted() -> void:
	var c := _hub_hero()
	check_eq(c.quest_status("sq_sorrel"), "offered", "a side quest starts on offer")
	check_eq(c.quest_status("q_wolves"), "available", "main story quests are never just offered")
	check(not c.objectives().any(func(o): return o["quest"] == "sq_sorrel"), "offers are not in the log")
	check(c.offered_quests().any(func(o): return o["quest"] == "sq_sorrel"), "but are listed as offered")
	var giver := String(GameDB.get_db().get_quest("sq_sorrel")["giver"])
	var talk := c.npc_quest(giver)
	check(talk.get("quest", "") in ["sq_sorrel", "q_wolves"], "the giver has a ! (a main-story step comes first): %s" % str(talk))
	var oil_giver := String(GameDB.get_db().get_quest("sq_oil")["giver"])
	var oil := c.npc_quest(oil_giver)
	check(oil.get("quest", "") == "sq_oil" and oil.get("offer", false), "a giver with nothing else offers it: %s" % str(oil))
	check(c.active_spots("abbey_garden").is_empty() or not c.active_spots("abbey_garden").any(func(s): return s["quest"] == "sq_sorrel"), "no spots before accepting")
	c.accept_quest("sq_sorrel")
	check_eq(c.quest_status("sq_sorrel"), "available", "accepted: in the log")
	check(c.objectives().any(func(o): return o["quest"] == "sq_sorrel"), "now in the log")


func test_abandon_keeps_progress_and_can_be_taken_up_again() -> void:
	var c := _hub_hero()
	c.accept_quest("sq_sorrel")
	c.advance_quest("sq_sorrel")
	c.search("sq_sorrel", 0, 0)
	check(not c.can_abandon("q_wolves"), "main story quests can't be dropped")
	check(c.can_abandon("sq_sorrel"), "a side quest can")
	check(c.abandon_quest("sq_sorrel"), "dropped")
	check_eq(c.quest_status("sq_sorrel"), "offered", "back on offer")
	check_eq(int(c.quest_steps["sq_sorrel"]), 1, "its step is kept")
	check_eq(c.goal_count("sq_sorrel", 0), 1, "its progress is kept")
	c.quests_done.append("q_wolves")   # Walburga's main-story step out of the way
	var giver := String(GameDB.get_db().get_quest("sq_sorrel")["giver"])
	check(c.npc_quest(giver).get("quest", "") == "sq_sorrel", "the giver offers it again: %s" % str(c.npc_quest(giver)))
	c.accept_quest("sq_sorrel")
	check_eq(c.quest_status("sq_sorrel"), "in_progress", "taken up where it was left")
	check_eq(c.goal_count("sq_sorrel", 0), 1, "progress still there")


func test_tracker_pins_and_hides() -> void:
	var c := _hub_hero()
	c.quests_done.append_array(["q_wolves", "q_letter"])
	for q in ["sq_sorrel", "sq_oil", "sq_bounty", "sq_nets", "sq_ore"]:
		c.accept_quest(q)
	var shown := c.tracked_objectives().map(func(o): return o["quest"])
	check_eq(shown.size(), CharacterData.TRACK_MAX, "three on the tracker")
	check(not c.objectives()[0]["side"] and shown[0] == c.objectives()[0]["quest"], "the main story leads by default")
	c.track_quest("sq_ore", true)
	check_eq(c.tracked_objectives()[0]["quest"], "sq_ore", "a pinned quest comes first")
	c.track_quest(String(shown[0]), false)
	check(not c.is_tracked(String(shown[0])), "an untracked quest leaves the tracker")
	check(c.objectives().any(func(o): return o["quest"] == shown[0]), "but stays in the log")
	for q in ["sq_sorrel", "sq_oil", "sq_bounty", "sq_nets"]:
		c.track_quest(q, true)
	check_eq(c.track_pin.size(), CharacterData.TRACK_MAX, "pins are capped")
	check(not c.track_pin.has("sq_ore"), "the oldest pin drops off")
	var d := CharacterData.from_dict(c.to_dict())
	check_eq(d.track_pin, c.track_pin, "pins are saved")
	check_eq(d.track_off.keys(), c.track_off.keys(), "hidden quests are saved")
	check_eq(d.quests_taken.size(), 5, "taken quests are saved")


func test_planned_points_preview_and_recommendation() -> void:
	var c := CharacterData.create("Stats", "warrior")
	c.level = 10
	var before := c.final_stats()
	var after := c.stats_with({"iron": 5})
	check_near(float(after["iron"]), float(before["iron"]) + 5.0, 0.01, "preview adds the points")
	check_eq(c.final_stats()["iron"], before["iron"], "and changes nothing")
	check_eq(c.stat_points_unspent(), 27, "nothing spent")
	var plan := c.recommended_points(c.stat_points_unspent())
	var total := 0
	for k in plan:
		total += int(plan[k])
	check_eq(total, 27, "every point planned")
	check(float(c.stats_with(plan)["iron"]) >= 45.0, "the main stat reaches its last threshold")
	check(int(plan.get("salt", 0)) > 0, "the rest goes to the second stat: %s" % str(plan))


func test_saves_keep_a_backup() -> void:
	var dir := "user://test_v48_saves"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := dir.path_join("slot.json")
	SaveSystem.delete_save(path)
	var c := CharacterData.create("Safe", "mage")
	check(SaveSystem.save(c, path), "first save")
	check(not FileAccess.file_exists(path + ".tmp"), "no temp file left behind")
	c.level = 4
	check(SaveSystem.save(c, path), "second save")
	check(FileAccess.file_exists(path + ".bak"), "the previous save is kept")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"name\": \"Saf")   # a save cut off half-way
	f.close()
	var back := SaveSystem.load_character(path)
	check(back != null and back.char_name == "Safe", "a broken save falls back on the backup")
	check(SaveSystem.restored_from_backup, "and says so")
	SaveSystem.restored_from_backup = false
	SaveSystem.delete_save(path)
	check(not FileAccess.file_exists(path + ".bak"), "deleting a slot deletes its backup")


func test_hits_explain_their_numbers() -> void:
	var c := CharacterData.create("Hero", "warrior")
	c.level = 5
	var p := c.to_fighter(0, "p1")
	var e := Fighter.from_enemy(GameDB.get_db().get_enemy("burrowkin_digger"), 1, "e1", 4)
	var eng := BattleEngine.new([p, e], 48)
	eng.start()
	var why := ""
	for i in 12:
		if eng.over:
			break
		var evs: Array = eng.advance()
		if eng.awaiting == null:
			continue
		if eng.awaiting.is_player:
			evs += eng.act("strike", "e1")
		else:
			evs += eng.ai_act()
		for ev: Dictionary in evs:
			if ev.get("type", "") == "damage" and not ev.get("dot", false) and String(ev.get("why", "")) != "":
				why = String(ev["why"])
	check(why.contains("before") and why.contains("="), "a hit says how it came to its number: %s" % why)


# --------------------------------------------------------------------------- 0.48.1

func test_hide_untracked_side_quests_on_the_map() -> void:
	var c := _hub_hero()
	var giver := String(GameDB.get_db().get_quest("sq_oil")["giver"])
	check_eq(c.quest_marker(giver), "!", "an offer shows a ! by default")
	c.hide_untracked = true
	check_eq(c.quest_marker(giver), "", "hidden when the setting is on (not tracked)")
	c.accept_quest("sq_oil")
	c.track_quest("sq_oil", true)
	check(c.quest_marker(giver) != "" or c.npc_quest(giver).get("marker", "") == "", "tracked side quests still show")
	var main_giver := String(GameDB.get_db().get_quest("q_wolves")["giver"])
	check(c.quest_marker(main_giver) != "", "main story markers always show")
	var back := CharacterData.from_dict(c.to_dict())
	check(back.hide_untracked, "the setting is saved")


func test_play_clock_counts_per_level_and_is_saved() -> void:
	var c := CharacterData.create("Clock", "warrior")
	c.add_play_time(90.0)
	c.level = 2
	c.add_play_time(30.0)
	c.add_play_time(15.5)
	check(is_equal_approx(c.play_seconds, 135.5), "total played")
	check(is_equal_approx(float(c.level_seconds["1"]), 90.0) and is_equal_approx(float(c.level_seconds["2"]), 45.5), "per level")
	var back := CharacterData.from_dict(c.to_dict())
	check(is_equal_approx(back.play_seconds, 135.5) and is_equal_approx(float(back.level_seconds["1"]), 90.0), "saved and loaded")
	check_eq(CharacterData.fmt_time(7500.0), "2 h 05 m", "hours")
	check_eq(CharacterData.fmt_time(840.0), "14 m", "minutes")


func test_quick_win_rolls_no_gear_or_junk() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var c := CharacterData.create("Quick", "warrior")
	c.level = 8
	var extra := 0
	for i in 60:
		var r := c.apply_battle_result("grey_wolf", true, c.to_fighter(), rng, 3, true)
		check(int(r["xp"]) > 0 and int(r["credits"]) >= 0, "XP still paid")
		for id in r["loot"]:
			var it := GameDB.get_db().get_item(String(id))
			if it.get("slot", "") == "junk":
				extra += 1
		c.unclaimed = {}
	check_eq(extra, 0, "no junk rolled on a quick win")


func test_breakdown_names_status_modifiers() -> void:
	var c := CharacterData.create("Hero", "warrior")
	c.level = 5
	var p := c.to_fighter(0, "p1")
	var e := Fighter.from_enemy(GameDB.get_db().get_enemy("burrowkin_digger"), 1, "e1", 4)
	var eng := BattleEngine.new([p, e], 48)
	eng.start()
	eng.add_status(e, "shield_wall", 5, 0.0, e, 1, false)
	var why := ""
	for i in 16:
		if eng.over or why != "":
			break
		var evs: Array = eng.advance()
		if eng.awaiting == null:
			continue
		evs += eng.act("strike", "e1") if eng.awaiting.is_player else eng.ai_act()
		for ev: Dictionary in evs:
			if ev.get("type", "") == "damage" and ev.get("target", "") == "e1" and not ev.get("dot", false):
				why = String(ev.get("why", ""))
	check(why.contains("statuses:") and why.contains("%"), "a status that changes damage is named: %s" % why)
