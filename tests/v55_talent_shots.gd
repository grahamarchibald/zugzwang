extends SceneTree
## 0.55.3 check shots: the hero screen's Talents tab (icon tree and detail panel) for each class.
## Output: SHOT_DIR/55t_<class>.png.

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	game.persist = false
	for cls: String in ["warrior", "paladin", "mage"]:
		var c := Playtest.build(cls, 6, "", "story", "auto", "normal")
		game.character = c
		var j: Control = load("res://scripts/ui/journal.gd").new("hero")
		j.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(j)
		for _i in 4:
			await process_frame
		j.call("show_tab", "Talents")
		for _i in 10:
			await process_frame
		root.get_texture().get_image().save_png(out_dir.path_join("55t_%s.png" % cls))
		print("saved ", cls)
		j.queue_free()
		await process_frame
	quit()
