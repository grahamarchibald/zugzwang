extends SceneTree
## 0.52 check shots: 52_pally (the Blk Pally in the Abbey yard), 52_plaguez (Deadlyplaguez and Gauss at the gate),
## 52_quay (Ediccar and Möbius), 52_black (the Blackplaguez fight), 52_hall (Leibniz and the Duel Hall). Output: SHOT_DIR.

const WORLD := "res://scenes/world.tscn"
var out_dir := ""
var game: Node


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
	await _frames(6)
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("saved ", n)


func _world(c: CharacterData, map_id: String, at: Vector2) -> Node:
	c.map_id = map_id
	c.map_pos = at
	game.arrived = false
	change_scene_to_file(WORLD)
	await _frames(14)
	return current_scene


func _run() -> void:
	await process_frame
	game = root.get_node("Game")
	game.persist = false
	var c := Playtest.build("paladin", 6, "donar", "story", "auto", "normal")
	c.char_name = "Gerd"
	game.character = c
	await _world(c, "abbey_yard", Vector2(380, 720))
	await _shot("52_pally")
	await _world(c, "mb_road", Vector2(600, 720))
	await _shot("52_plaguez")
	await _world(c, "mb_quay", Vector2(400, 720))
	await _shot("52_quay")
	await _world(c, "ef_hall", Vector2(450, 720))
	await _shot("52_hall")
	var w := Playtest.build("warrior", 6, "berserker", "story", "auto", "normal")
	w.char_name = "Gerd"
	game.character = w
	game.start_battle("blackplaguez", 6, "", "mine_vein")
	await _frames(50)
	await _shot("52_black")
	quit()
