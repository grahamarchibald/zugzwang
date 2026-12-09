extends SceneTree
## Renders every Scenery backdrop to PNG (needs a display, e.g. xvfb-run). Output: SHOT_DIR env or user://shots.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_environment("SHOT_DIR")
	if out == "":
		out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	var only := OS.get_environment("SCENES")
	for scene in Scenery.SCENES:
		if only != "" and not only.split(",").has(scene):
			continue
		var s := Scenery.new(scene)
		root.add_child(s)
		var paper := UiKit.paper_overlay()
		root.add_child(paper)
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png(out.path_join("scene_%s.png" % scene))
		print("saved ", scene)
		s.queue_free()
		paper.queue_free()
		await process_frame
	quit(0)
