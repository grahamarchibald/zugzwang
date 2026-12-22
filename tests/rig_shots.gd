extends SceneTree
## 0.47 rig preview: the placeholder rig (both builds) at rest and in battle poses, beside today's figure for scale, with
## a stick weapon on the main-hand grip. Needs a display. Output: SHOT_DIR or user://shots; rig_poses.png.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out_dir := OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var bg := ColorRect.new()
	bg.color = Color("#eadcb8")
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var old := ArtFigure.humanoid({"armor": "homespun", "main": "sword", "off": "none", "hair_style": "short"})
	old.position = Vector2(80, 330)
	root.add_child(old)
	var poses := [["", 0.0], ["slash", 0.28], ["bash", 0.3], ["cast_raise", 0.5], ["hit_heavy", 0.3], ["block", 0.5]]
	var y := 330.0
	for set_name: String in ["placeholder_m", "placeholder_f"]:
		var x := 190.0
		for p: Array in poses:
			var f := RigFigure.create(set_name, 210.0)
			f.position = Vector2(x, y)
			root.add_child(f)
			var stick := Line2D.new()
			stick.points = PackedVector2Array([Vector2(0, 120), Vector2(0, -420)])
			stick.width = 22.0
			stick.default_color = Color("#5a5f66")
			f.sockets["grip_f"].add_child(stick)
			stick.rotation = deg_to_rad(100.0)
			if String(p[0]) != "":
				f.pose_clip(String(p[0]), float(p[1]))
			x += 200.0
		y += 330.0
	for i in 8:
		await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("rig_poses.png"))
	print("saved rig_poses")
	quit()
