extends SceneTree
## 0.51 check shots: 51_rod (A Troll Named Rod in Old Bruin's den), 51_god (the Golden God on its throne).
## Output: SHOT_DIR.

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


func _run() -> void:
	await process_frame
	game = root.get_node("Game")
	game.persist = false
	var c := Playtest.build("paladin", 7, "donar", "story", "auto", "normal")
	c.char_name = "Gerd"
	game.character = c
	game.start_battle("rod_troll", 7, "", "lw_den")
	await _frames(50)
	await _shot("51_rod")
	game.current_adds = [["burrowkin_digger", 5]]
	game.start_battle("copper_king", 7, "", "mine_vein")
	await _frames(50)
	await _shot("51_god")
	quit()
