extends SceneTree
## 0.35 check shots: the Journal's Character tab (threshold pips), Equipment (item level, coloured comparison) and
## Settings (Sound + Visuals). Needs a display (xvfb-run). Output: SHOT_DIR or user://shots.

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await process_frame
	var game := root.get_node("Game")
	game.persist = false
	var c := CharacterData.create("Aldric", "warrior")
	c.level = 9
	c.stat_alloc = {"iron": 14, "salt": 10}
	for id in ["wardens_greatblade", "iron_shield", "bearded_axe", "moewenfeder", "hunting_shortbow", "worn_longsword"]:
		c.add_item(id)
	c.equipped["off_hand"] = "wooden_shield"
	c.equipped["back"] = "adventurers_cloak"
	c.add_item("kupfer_spaulders")
	c.add_item("gravewatch_helm")
	for t in ["w_shield_wall", "w_rend", "w_charge", "w_brutal_swings"]:
		c.learn_talent(t)
	game.character = c
	c.map_id = "mb_quay"
	c.map_pos = Vector2(560, 740)
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(12)
	var world := current_scene
	world._toggle_journal()
	await _frames(4)
	for pair in [[1, "35_character"], [2, "36_talents"], [3, "35_equipment"], [6, "35_settings"]]:
		world._journal._tabs.current_tab = pair[0]
		await _frames(5)
		root.get_texture().get_image().save_png(out_dir.path_join(String(pair[1]) + ".png"))
		print("saved ", pair[1])
	quit()
