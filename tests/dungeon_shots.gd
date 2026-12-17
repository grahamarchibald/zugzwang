extends SceneTree
## Screenshots of a Deep Kupferberg room: the pack on the field, compact nameplates, the target mark, and the result
## panel with Press on. SHOT_DIR, ROOM (0-3).

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out_dir := OS.get_environment("SHOT_DIR") if OS.get_environment("SHOT_DIR") != "" else ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var game: Node = root.get_node("Game")
	game.persist = false
	game.character = Playtest.build("warrior", 7, "hunter", "story", "auto", "normal")
	game.dungeon = {"id": "kupferberg", "room": int(OS.get_environment("ROOM"))}
	game.start_room()
	for i in 90:
		await process_frame
	var battle: Node = current_scene
	var guard := 0
	while not battle._waiting_input and guard < 3000:
		await process_frame
		guard += 1
	if battle.enemies.size() > 1:
		battle._set_target(battle.enemies[1])
	for i in 10:
		await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("dungeon_room.png"))
	print("saved dungeon_room")
	quit()
