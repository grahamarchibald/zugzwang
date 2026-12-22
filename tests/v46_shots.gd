extends SceneTree
## 0.46 check shots:
##   46_target   Copper King and his digger: the digger is the target (ring, gold nameplate, target line), the King hovered,
##               and a skill tooltip showing damage and hit chance against the target.
## Needs a display. Output: SHOT_DIR or user://shots.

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


func _shot(shot_name: String) -> void:
	await _frames(6)
	var path := out_dir.path_join(shot_name + ".png")
	root.get_texture().get_image().save_png(path)
	print("saved ", path)


func _open_battle(c: CharacterData, foe_id: String, foe_level: int, scene_id: String, adds: Array = []) -> Node:
	var game: Node = root.get_node("Game")
	c.restore()
	game.character = c
	game.duel = {}
	game.dungeon = {}
	game.arena = false
	game.current_adds = adds
	game.current_enemy_id = foe_id
	game.current_enemy_level = foe_level
	game.current_quest_id = ""
	game.current_scene = scene_id
	change_scene_to_file("res://scenes/battle.tscn")
	await _frames(20)
	return current_scene


func _run() -> void:
	await process_frame
	var c := Playtest.build("warrior", 7, "shieldwall", "story", "auto", "normal")
	c.char_name = "Gerd"
	var battle := await _open_battle(c, "copper_king", 7, "mine_gallery", [["burrowkin_digger", 5]])
	await _frames(30)
	battle._set_target(battle.enemies[1])
	battle._set_hover(battle.enemies[0])
	battle._show_skill_info("strike")
	await _frames(30)
	await _shot("46_target")
	quit()
