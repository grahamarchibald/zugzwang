extends SceneTree
## 0.55 check shots: every world screen with the Gemini paintings, the hero placed at each door's arrival point (or
## mid-floor), so feet, floor and doors can be checked against the painting. Output: SHOT_DIR/55w_<map>.png.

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


func _run() -> void:
	await process_frame
	game = root.get_node("Game")
	game.persist = false
	var c := Playtest.build("warrior", 8, "", "story", "auto", "normal")
	c.char_name = "Gerd"
	game.character = c
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps.json"))
	for mid: String in data["maps"]:
		var m: Dictionary = data["maps"][mid]
		var fl: Array = m.get("floor", [40, 640, 1240, 790])
		var at := Vector2((float(fl[0]) + float(fl[2])) * 0.5, float(fl[1]) + 60.0)
		for e: Dictionary in m.get("exits", []):
			if e.get("side", "") == "door":
				var r: Array = e["rect"]
				at = Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) + 12.0)
				break
		c.map_id = mid
		c.map_pos = at
		game.arrived = false
		change_scene_to_file(WORLD)
		await _frames(16)
		root.get_texture().get_image().save_png(out_dir.path_join("55w_" + mid + ".png"))
		print("saved ", mid)
	quit()
