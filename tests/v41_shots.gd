extends SceneTree
## 0.41 check shots: Abbey cellar (kobold's notice ring visible), Abbey garden (wolf spot + sorrel + Walburga),
## and Sea Cave (Stone Golem separated from rare Ashen Cantor, raised search spots clear of the HUD bar).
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

	# 1. Abbey cellar: hero approaching the kobold so its yellow notice ring is clearly visible.
	var c1 := CharacterData.create("Hero", CharacterData.WANDERER)
	c1.difficulty = "normal"
	c1.advance_quest("q_cellar")
	c1.visit("abbey_cellar")
	c1.map_id = "abbey_cellar"
	c1.map_pos = Vector2(675, 720)
	game.character = c1
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(30)
	_shot("41_cellar")

	# 2. Abbey garden: wolf story spot with ring, Sister Walburga, and wild sorrel search spots.
	var c2 := CharacterData.create("Hero", CharacterData.WANDERER)
	c2.level = 2
	c2.difficulty = "normal"
	c2.quests_done = ["q_cellar"]
	c2.advance_quest("q_wolves")
	c2.advance_quest("sq_sorrel")
	c2.visit("abbey_garden")
	c2.map_id = "abbey_garden"
	c2.map_pos = Vector2(730, 705)
	game.character = c2
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(30)
	_shot("41_garden")

	# 3. Sea Cave: q_lamp Stone Golem separated from forced rare Ashen Cantor, search spot labels clear of bottom bar.
	var kantor_chance := _force_rare(db, "gp_cave", "aschekantor")
	var c3 := Playtest.build("paladin", 7, "donar", "story", "auto", "normal")
	c3.quests_done = ["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper",
		"q_grain", "q_jory", "q_kit", "q_feud", "q_scarecrows", "q_gleaners", "q_camp"]
	c3.advance_quest("q_lamp")
	c3.advance_quest("sq_salvage")
	c3.visit("gp_cave")
	c3.map_id = "gp_cave"
	c3.map_pos = Vector2(260, 735)
	game.character = c3
	game.defeated_roamers.clear()
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(30)
	_shot("41_cave")
	_restore_rare(db, "gp_cave", "aschekantor", kantor_chance)
	quit()
