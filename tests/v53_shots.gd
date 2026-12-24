extends SceneTree
## 0.53 check shots: 53_alicia (Teacher Alicia in the Abbey garden), 53_quay (the new Ediccar on the quay), 53_ediccar
## (his spar). Output: SHOT_DIR.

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
	var c := Playtest.build("mage", 6, "", "story", "auto", "normal")
	c.char_name = "Gerd"
	for q: String in ["q_cellar", "q_wolves", "q_letter"]:
		if not c.quests_done.has(q):
			c.quests_done.append(q)
	game.character = c
	await _world(c, "abbey_garden", Vector2(760, 720))
	await _shot("53_alicia")
	await _world(c, "mb_quay", Vector2(700, 720))
	await _shot("53_quay")
	game.start_battle("ediccar_spar", 6, "", "abbey_cellar")
	await _frames(50)
	await _shot("53_ediccar")
	quit()
