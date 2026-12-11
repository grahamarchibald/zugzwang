extends SceneTree
## Renders every skill icon glyph (art/icons/*.svg through SkillIcon) as a sheet: each glyph large, at the action-bar
## size, dimmed and on cooldown. Needs a display (xvfb-run). Output: SHOT_DIR env or user://shots, icons.png.

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var bg := ColorRect.new()
	bg.color = Color("#1b1511")
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var glyphs: Array = []
	for g in SkillIcon.TINTS.keys():
		if not glyphs.has(g):
			glyphs.append(g)
	var cols := 8
	var cell := Vector2(158, 168)
	var font := UiKit.font("bold")
	for i in glyphs.size():
		var g: String = glyphs[i]
		var o := Vector2(14 + (i % cols) * cell.x, 12 + int(i / cols) * cell.y)
		var big := SkillIcon.new("", 72)
		big.glyph_override = g
		big.position = o
		big.size = Vector2(72, 72)
		bg.add_child(big)
		var small := SkillIcon.new("", 44)
		small.glyph_override = g
		small.position = o + Vector2(80, 0)
		small.size = Vector2(44, 44)
		bg.add_child(small)
		var dim := SkillIcon.new("", 28)
		dim.glyph_override = g
		dim.dim = true
		dim.position = o + Vector2(80, 48)
		dim.size = Vector2(28, 28)
		bg.add_child(dim)
		var cd := SkillIcon.new("", 28)
		cd.glyph_override = g
		cd.cooldown = 2
		cd.position = o + Vector2(112, 48)
		cd.size = Vector2(28, 28)
		bg.add_child(cd)
		var lbl := Label.new()
		lbl.text = g
		lbl.position = o + Vector2(0, 76)
		lbl.add_theme_font_override("font", font)
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color("#e8dcc8"))
		bg.add_child(lbl)
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("icons.png"))
	print("saved icons")
	quit(0)
