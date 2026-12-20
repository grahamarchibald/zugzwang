extends SceneTree
## 0.40 check shots: Dornfeld hub, Eschbach Orchard, Eichwald with Dornfell, Dornfeld pick-one reward,
## Wild Coast hub (Mühlbach), Wreckers' Camp, Sea Cave with Ashen Cantor, and Wild Coast pick-one reward.
## Needs a display (xvfb-run). Output: SHOT_DIR or user://shots.

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i: int in n:
		await process_frame


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("saved ", n)


func _force_rare(db: GameDB, map_id: String, enemy_id: String) -> float:
	var saved := 0.35
	for f: Dictionary in db.maps[map_id].get("foes", []):
		if String(f.get("enemy", "")) == enemy_id:
			saved = float(f.get("rare_chance", 0.35))
			f["rare_chance"] = 1.0
	return saved


func _restore_rare(db: GameDB, map_id: String, enemy_id: String, chance: float) -> void:
	for f: Dictionary in db.maps[map_id].get("foes", []):
		if String(f.get("enemy", "")) == enemy_id:
			f["rare_chance"] = chance


func _run() -> void:
	await process_frame
	var game := root.get_node("Game")
	game.persist = false
	var db := GameDB.get_db()
	var rng := RandomNumberGenerator.new()
	rng.seed = 40

	# 1. Dornfeld hub: Acker Farm with ! markers and several quests in the tracker.
	var c := Playtest.build("warrior", 4, "", "story", "auto", "normal")
	c.quests_done = ["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper"]
	c.advance_quest("q_grain")
	c.advance_quest("sq_jackals")
	c.visit("tf_tull")
	game.character = c
	c.map_id = "tf_tull"
	c.map_pos = Vector2(700, 735)
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(30)
	_shot("40_dornfeld_hub")

	# 2. Eschbach Orchard with Hedwig, ash-mark glints and roaming jackals.
	c.quests_done.append_array(["q_grain", "q_feud"])
	c.advance_quest("sq_ash_marks")
	c.visit("tf_orchard")
	c.map_id = "tf_orchard"
	c.map_pos = Vector2(500, 725)
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(30)
	_shot("40_orchard")

	# 3. Eichwald with rare Dornfell forced to spawn.
	var dorn_chance := _force_rare(db, "lw_path", "dornfell")
	game.defeated_roamers.clear()
	c.visit("lw_path")
	c.map_id = "lw_path"
	c.map_pos = Vector2(580, 720)
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(30)
	_shot("40_eichwald_rare")
	_restore_rare(db, "lw_path", "dornfell", dorn_chance)

	# 4. Dornfeld pick-one reward (Hides for the Fence).
	var tries := 0
	while c.current_step("sq_jackals").get("type", "") == "goals" and tries < 40:
		tries += 1
		c.credit_kill("dust_jackal", "tf_orchard", rng)
	c.advance_quest("sq_jackals")
	current_scene._open_story("sq_jackals", "npc")
	await _frames(8)
	_shot("40_dornfeld_reward")

	# 5. Wild Coast hub: Mühlbach Quay with quests on offer and in the tracker.
	var c2 := Playtest.build("paladin", 7, "donar", "story", "auto", "normal")
	c2.quests_done = ["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper",
		"q_grain", "q_jory", "q_kit", "q_feud", "q_scarecrows", "q_gleaners", "q_camp"]
	c2.advance_quest("q_lamp")
	c2.advance_quest("sq_choir")
	c2.visit("mb_quay")
	game.character = c2
	c2.map_id = "mb_quay"
	c2.map_pos = Vector2(640, 735)
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(30)
	_shot("40_coast_hub")

	# 6. The Wreckers' Camp with roamers and crate search glints.
	var c3 := Playtest.build("paladin", 6, "donar", "story", "auto", "normal")
	c3.quests_done = ["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper",
		"q_grain", "q_jory", "q_kit", "q_feud", "q_scarecrows", "q_gleaners"]
	c3.advance_quest("q_camp")
	c3.advance_quest("sq_crates")
	c3.visit("lw_camp")
	game.character = c3
	c3.map_id = "lw_camp"
	c3.map_pos = Vector2(520, 735)
	game.defeated_roamers.clear()
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(30)
	_shot("40_camp")

	# 7. The Sea Cave with rare Ashen Cantor forced to spawn.
	var kantor_chance := _force_rare(db, "gp_cave", "aschekantor")
	game.character = c2
	game.defeated_roamers.clear()
	c2.advance_quest("sq_salvage")
	c2.visit("gp_cave")
	c2.map_id = "gp_cave"
	c2.map_pos = Vector2(520, 725)
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(30)
	_shot("40_cave_rare")
	_restore_rare(db, "gp_cave", "aschekantor", kantor_chance)

	# 8. Wild Coast pick-one reward (The Grey Hoods).
	tries = 0
	while c2.current_step("sq_choir").get("type", "") == "goals" and tries < 40:
		tries += 1
		c2.credit_kill("cult_acolyte", "gp_cave", rng)
	c2.advance_quest("sq_choir")
	current_scene._open_story("sq_choir", "npc")
	await _frames(8)
	_shot("40_coast_reward")
	quit()
