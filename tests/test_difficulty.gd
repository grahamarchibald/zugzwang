extends TestCase
## Difficulty (Story / Normal / Hardcore), the smarter enemy AI, permanent death, and the playtest helpers.


func _enemy(overrides: Dictionary = {}) -> Fighter:
	var def := {
		"name": "Dummy", "level": 3, "hp": 200, "iron": 8, "tide": 1, "flame": 5, "salt": 0,
		"armor": 0, "ward": 0, "weapon": {"damage": 6, "stat": "iron"},
		"resource": {"max": 100, "start": 100, "regen": 0}, "skills": ["strike", "defend", "stone_slam"],
	}
	def.merge(overrides, true)
	return Fighter.from_enemy(def, 1, "e1")


func _hero(class_id: String = "warrior", lvl: int = 3) -> Fighter:
	var c := CharacterData.create("Hero", class_id)
	c.level = lvl
	return c.to_fighter()


func test_difficulty_scales_enemies() -> void:
	for id in Difficulty.IDS:
		check(Difficulty.display_name(id) != "", "a name for " + id)
		check(String(Difficulty.def(id).get("blurb", "")) != "", "a blurb for " + id)
	var story := _enemy()
	var normal := _enemy()
	Difficulty.apply(story, "story")
	Difficulty.apply(normal, "normal")
	check(story.max_hp < normal.max_hp, "Story enemies have less health (%d vs %d)" % [story.max_hp, normal.max_hp])
	check_eq(story.hp, story.max_hp, "and start at full health")
	check(story.mod("difficulty_damage_pct") < normal.mod("difficulty_damage_pct"), "and hit softer")
	check(not story.ai_smart and normal.ai_smart, "Normal enemies think; Story ones do not")
	check(story.ai_careless > 0.0 and normal.ai_careless == 0.0, "Story enemies sometimes waste a turn")
	var hard := _enemy()
	Difficulty.apply(hard, "hardcore")
	check_eq(hard.max_hp, normal.max_hp, "Hardcore fights like Normal")
	check(Difficulty.permadeath("hardcore") and not Difficulty.permadeath("normal") and not Difficulty.permadeath("story"),
		"only Hardcore is permanent")
	check_eq(Difficulty.def("nonsense"), Difficulty.def(Difficulty.DEFAULT), "an unknown id falls back to Normal")


func test_difficulty_damage_reaches_the_hit() -> void:
	var p := _hero()
	var soft := _enemy()
	var hard := _enemy()
	Difficulty.apply(soft, "story")
	Difficulty.apply(hard, "normal")
	var eng := BattleEngine.new([p, soft], 1)
	var lo := eng.estimate_damage(soft, p, "strike")
	var eng2 := BattleEngine.new([p, hard], 1)
	var hi := eng2.estimate_damage(hard, p, "strike")
	check(hi > lo, "the damage multiplier is applied (%.1f vs %.1f)" % [hi, lo])


func test_smart_enemy_takes_the_kill() -> void:
	var p := _hero()
	var e := _enemy()
	e.ai_smart = true
	var eng := BattleEngine.new([p, e], 3)
	p.hp = 1
	var pick := EnemyAI.smart_choice(eng, e, p)
	check(pick != "" and eng.estimate_damage(e, p, pick) >= 1, "goes for a finishing blow: " + pick)


func test_smart_enemy_waits_out_a_wall() -> void:
	var p := _hero()
	var e := _enemy()
	e.ai_smart = true
	var eng := BattleEngine.new([p, e], 3)
	eng.add_status(p, "shield_wall", 2, 0.0, p, 1, false)
	var pick := EnemyAI.smart_choice(eng, e, p)
	check_eq(pick, "defend", "does not hit into Shield Wall; braces instead")
	check(not EnemyAI._walled(_hero()), "no wall, no waiting")


func test_hardcore_death_is_permanent() -> void:
	var c := CharacterData.create("Ana", "warrior")
	c.difficulty = "hardcore"
	check(not c.is_fallen(), "alive to start")
	c.fall("Grave Warden", 9)
	check(c.is_fallen(), "fallen after the fall")
	var back := CharacterData.from_dict(c.to_dict())
	check(back.is_fallen(), "the fall is saved")
	check_eq(String(back.fallen.get("enemy", "")), "Grave Warden", "with who did it")
	check_eq(back.difficulty, "hardcore", "and the difficulty")
	check(SaveSystem.describe(back).begins_with("Fell at level"), "the title screen remembers: " + SaveSystem.describe(back))
	var d := c.to_dict()
	d["difficulty"] = "impossible"
	check_eq(CharacterData.from_dict(d).difficulty, Difficulty.DEFAULT, "a bad value falls back to Normal")
	var old := CharacterData.create("Bo", "mage").to_dict()
	old.erase("difficulty")
	check_eq(CharacterData.from_dict(old).difficulty, "normal", "saves from before difficulty play on Normal")


func test_fallen_heroes_cannot_be_continued() -> void:
	var real := SaveSystem.slot_dir
	SaveSystem.slot_dir = "user://test_fallen"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SaveSystem.slot_dir))
	for s in range(1, SaveSystem.SLOTS + 1):
		SaveSystem.delete_save(SaveSystem.slot_path(s))
	var alive := CharacterData.create("Ana", "warrior")
	SaveSystem.save(alive, SaveSystem.slot_path(1))
	var dead := CharacterData.create("Bo", "mage")
	dead.difficulty = "hardcore"
	dead.fall("Dire Bear", 8)
	SaveSystem.save(dead, SaveSystem.slot_path(2))   # written last, so "most recent"
	check_eq(SaveSystem.last_played_slot(), 1, "Continue skips a fallen hero")
	for s in range(1, SaveSystem.SLOTS + 1):
		SaveSystem.delete_save(SaveSystem.slot_path(s))
	SaveSystem.slot_dir = real


func test_playtest_build() -> void:
	var c := Playtest.build("paladin", 7, "", "story", "auto", "story")
	check_eq(c.level, 7, "the level asked for")
	check_eq(c.difficulty, "story", "and difficulty")
	check_eq(c.talent_points_unspent(), 0, "talents spent automatically")
	check(c.stat_points_unspent() == 0, "stats spent")
	check(c.quests_done.size() > 0, "the story moved on to that level")
	check(c.equipped["main_hand"] != "", "wearing story gear")
	var spec: Dictionary = GameDB.get_db().specs_for("mage")[0]
	var m := Playtest.build("mage", 6, spec["id"], "shop", "none")
	check_eq(m.spec_id, spec["id"], "with a specialisation from level 5")
	check(m.talent_points_unspent() > 0, "talents left to spend by hand")
	var low := Playtest.build("mage", 3, spec["id"])
	check_eq(low.spec_id, "", "no specialisation before level 5")
	var start := Playtest.build("warrior", 4, "", "start")
	check(int(start.inventory.get("health_potion", 0)) >= 5, "potions to test with")
	check(PlaytestPanel.summary(c).begins_with("Level 7 Paladin"), "a summary: " + PlaytestPanel.summary(c))


func test_playtest_quick_sim() -> void:
	var c := Playtest.build("warrior", 3)
	var r := Playtest.quick_sim(c, "grey_wolf", 2, "story", 4)
	check_eq(int(r["runs"]), 4, "four fights")
	check(int(r["wins"]) >= 3, "a level 3 warrior beats a wolf on Story: %d/4" % int(r["wins"]))
	check(float(r["rounds"]) > 1.0, "fights take a few rounds")
	check_eq(c.hp_frac, 1.0, "the hero is left as they were")
	check(PlaytestPanel.sim_text(r).contains("% wins"), PlaytestPanel.sim_text(r))
	var rep := {"enemy": "Wolf", "level": 2, "won": true, "rounds": 6, "hp_left": 0.5, "potions": 1, "dealt": 100,
		"taken": 40, "by_skill": {"Strike": 60, "Damage over time": 40}}
	var txt := PlaytestPanel.report_text(rep)
	check(txt.begins_with("Won against Wolf") and txt.contains("Strike: 60 (60%)"), txt)
