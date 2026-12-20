extends SceneTree
## 0.42 check shots:
##   42_bodies      both builds side by side in cloth, leather and plate at battle size (painted top, drawn bottom)
##   42_poses       both builds mid-attack, hit and cast
##   42_hair        labelled sheet of every style (old + new) on both builds with painted library on
##   42_hair_drawn  the same sheet with painted library off
##   42_hair_zoom   all 18 styles zoomed ~3.6x head-only on both builds (painted library on)
##   42_helms       the longest / tallest styles under every helm type
##   42_creation    the new-hero character creation screen
## Needs a display. Output: SHOT_DIR or user://shots.

var out_dir := ""
const OLD_STYLES := ["short", "cropped", "long", "ponytail", "braid", "braids", "bun", "curly"]


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i: int in n:
		await process_frame


func _clear() -> void:
	for ch in root.get_children():
		if ch.name.begins_with("Stage"):
			ch.free()


func _stage(bg: Color) -> Node2D:
	_clear()
	var s := Node2D.new()
	s.name = "Stage"
	var r := ColorRect.new()
	r.color = bg
	r.size = Vector2(1280, 720)
	s.add_child(r)
	root.add_child(s)
	return s


func _lbl(parent: Node, text: String, pos: Vector2, size_px: int = 14, col: Color = Color("#24160e"), w: float = 200.0) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.custom_minimum_size.x = w
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)


func _line(parent: Node, y: float) -> void:
	var c := ColorRect.new()
	c.color = Color(0.2, 0.14, 0.1, 0.45)
	c.position = Vector2(24, y)
	c.size = Vector2(1232, 2)
	parent.add_child(c)


func _shot(shot_name: String) -> void:
	await _frames(8)
	var path := out_dir.path_join(shot_name + ".png")
	root.get_texture().get_image().save_png(path)
	print("saved ", path)


func _shot_bodies() -> void:
	var stage := _stage(Color("#eadcb8"))
	var outfits := [
		["Cloth", {"armor": "cloth", "tier": 1, "body": "#2e3f8a", "trim": "#d0a040", "main": "staff", "main_color": "#5aa0ff", "off": "none"}],
		["Leather", {"armor": "leather", "tier": 1, "body": "#5a4a2a", "trim": "#a08040", "main": "sword", "main_color": "#c8ccd4", "off": "none"}],
		["Plate", {"armor": "plate", "tier": 1, "body": "#9aa3ad", "trim": "#c05030", "pauldron": "plate", "pauldron_tier": 1,
			"main": "sword", "main_color": "#c8ccd4", "off": "shield", "off_color": "#2a4a8a", "off_tier": 1}],
	]
	for row: int in 2:
		ArtFigure.use_library = row == 0
		var y := 320.0 if row == 0 else 665.0
		_line(stage, y)
		_lbl(stage, "Painted library ON" if row == 0 else "Drawn woodcut (PAINTED=off)", Vector2(20, y - 285), 16, Color("#4a2d1b"), 280)
		for i: int in outfits.size():
			var base_x := 175.0 + i * 400.0
			_lbl(stage, String(outfits[i][0]) + "  (M / F)", Vector2(base_x - 30, y + 12), 16, Color("#24160e"), 220)
			for b_idx: int in 2:
				var bid := "m" if b_idx == 0 else "f"
				var lk: Dictionary = (outfits[i][1] as Dictionary).duplicate()
				lk["build"] = bid
				lk["skin"] = "#e8c39e"
				lk["hair"] = "#5a3a22"
				lk["hair_style"] = "short" if bid == "m" else "long"
				var fig := ArtFigure.humanoid(lk)
				fig.position = Vector2(base_x + b_idx * 150.0, y)
				fig.scale = Vector2(1.75, 1.75)
				stage.add_child(fig)
	await _shot("42_bodies")


func _shot_poses() -> void:
	ArtFigure.use_library = true
	var stage := _stage(Color("#eadcb8"))
	var poses := [
		["Mid-attack (slash)", "slash", 0.24, {"armor": "plate", "tier": 1, "body": "#9aa3ad", "trim": "#c05030",
			"pauldron": "plate", "pauldron_tier": 1, "main": "sword", "off": "shield", "off_tier": 1}],
		["Hit (hit_heavy)", "hit_heavy", 0.26, {"armor": "leather", "tier": 1, "body": "#5a4a2a", "trim": "#a08040",
			"pauldron": "leather", "pauldron_tier": 1, "main": "sword", "off": "none"}],
		["Cast (cast_raise)", "cast_raise", 0.45, {"armor": "cloth", "tier": 1, "body": "#2e3f8a", "trim": "#d0a040",
			"main": "staff", "main_color": "#5aa0ff", "off": "none"}],
	]
	var figs: Array = []
	for row: int in 2:
		var bid := "m" if row == 0 else "f"
		var y := 325.0 if row == 0 else 665.0
		_line(stage, y)
		_lbl(stage, "Masculine" if row == 0 else "Feminine", Vector2(20, y - 285), 16, Color("#4a2d1b"), 140)
		for i: int in poses.size():
			var x := 220.0 + i * 410.0
			if row == 0:
				_lbl(stage, String(poses[i][0]), Vector2(x - 110, 12), 16, Color("#24160e"), 220)
			var lk: Dictionary = (poses[i][3] as Dictionary).duplicate()
			lk["build"] = bid
			lk["skin"] = "#e8c39e"
			lk["hair"] = "#5a3a22"
			lk["hair_style"] = "swept_back" if bid == "m" else "waves"
			var fig := ArtFigure.humanoid(lk)
			fig.position = Vector2(x, y)
			fig.scale = Vector2(1.75, 1.75)
			stage.add_child(fig)
			figs.append([fig, poses[i][1], poses[i][2]])
	await _frames(3)
	for entry: Array in figs:
		var fig: ArtFigure = entry[0]
		fig.set_process(false)
		fig.pose_clip(String(entry[1]), float(entry[2]))
		fig.queue_redraw()
	await _shot("42_poses")


func _shot_hair(use_lib: bool, shot_name: String) -> void:
	ArtFigure.use_library = use_lib
	var stage := _stage(Color("#eadcb8"))
	var menu_script: Script = load("res://scripts/ui/main_menu.gd")
	var styles: Array = menu_script.get("STYLES")
	var cols := 6
	var cell_w := 1240.0 / float(cols)
	var cell_h := 226.0
	_lbl(stage, "Hairstyles — Painted library ON (old 8 + new)" if use_lib else "Hairstyles — Drawn woodcut (PAINTED=off)",
		Vector2(340, 6), 17, Color("#24160e"), 600)
	for idx: int in styles.size():
		var sid := String(styles[idx][0])
		var sname := String(styles[idx][1])
		var col := idx % cols
		var row := idx / cols
		var x0 := 20.0 + col * cell_w
		var y0 := 34.0 + row * cell_h
		var box := Control.new()
		box.position = Vector2(x0 + 4, y0 + 2)
		box.size = Vector2(cell_w - 8, cell_h - 26)
		box.clip_contents = true
		var bg := ColorRect.new()
		bg.color = Color("#e3d5b3")
		bg.size = box.size
		box.add_child(bg)
		stage.add_child(box)
		for b_idx: int in 2:
			var bid := "m" if b_idx == 0 else "f"
			var lk := {"build": bid, "hair_style": sid, "hair": "#6a4020", "skin": "#e8c39e",
				"armor": "homespun", "body": "#cdbf9e", "trim": "#8a5a3a", "helm": "none", "main": "none", "off": "none"}
			var fig := ArtFigure.humanoid(lk)
			fig.scale = Vector2(2.55, 2.55)
			fig.position = Vector2(54.0 + b_idx * 94.0, 368.0 if bid == "m" else 358.0)
			box.add_child(fig)
		var tag := "" if sid in OLD_STYLES else " [new]"
		_lbl(stage, sname + tag, Vector2(x0, y0 + cell_h - 24), 13, Color("#24160e"), cell_w)
	await _shot(shot_name)


func _shot_hair_zoom() -> void:
	ArtFigure.use_library = true
	var stage := _stage(Color("#eadcb8"))
	var menu_script: Script = load("res://scripts/ui/main_menu.gd")
	var styles: Array = menu_script.get("STYLES")
	var cols := 6
	var cell_w := 1240.0 / float(cols)
	var cell_h := 226.0
	_lbl(stage, "Hairstyles — 3.6x head close-up (painted library ON)", Vector2(340, 6), 17, Color("#24160e"), 600)
	for idx: int in styles.size():
		var sid := String(styles[idx][0])
		var sname := String(styles[idx][1])
		var col := idx % cols
		var row := idx / cols
		var x0 := 20.0 + col * cell_w
		var y0 := 34.0 + row * cell_h
		var box := Control.new()
		box.position = Vector2(x0 + 4, y0 + 2)
		box.size = Vector2(cell_w - 8, cell_h - 26)
		box.clip_contents = true
		var bg := ColorRect.new()
		bg.color = Color("#e3d5b3")
		bg.size = box.size
		box.add_child(bg)
		stage.add_child(box)
		for b_idx: int in 2:
			var bid := "m" if b_idx == 0 else "f"
			var lk := {"build": bid, "hair_style": sid, "hair": "#6a4020", "skin": "#e8c39e",
				"armor": "homespun", "body": "#cdbf9e", "trim": "#8a5a3a", "helm": "none", "main": "none", "off": "none"}
			var fig := ArtFigure.humanoid(lk)
			fig.scale = Vector2(3.6, 3.6)
			fig.position = Vector2(56.0 + b_idx * 96.0, 520.0 if bid == "m" else 506.0)
			box.add_child(fig)
		var tag := "" if sid in OLD_STYLES else " [new]"
		_lbl(stage, sname + tag, Vector2(x0, y0 + cell_h - 24), 13, Color("#24160e"), cell_w)
	await _shot("42_hair_zoom")


func _shot_helms() -> void:
	ArtFigure.use_library = true
	var stage := _stage(Color("#eadcb8"))
	var helms := ["helm", "crown_helm", "hood", "hat", "straw", "scarf"]
	var styles := ["long", "bob", "low_bun", "topknot", "half_up", "crown_braid", "warrior_braids", "waves", "long_curls", "tousled"]
	_lbl(stage, "Longest / tallest styles under each helm type (painted library ON)", Vector2(240, 4), 16, Color("#24160e"), 800)
	var x_start := 120.0
	var dx := (1250.0 - x_start) / float(styles.size())
	var y_start := 44.0
	var dy := (710.0 - y_start) / float(helms.size())
	for c_idx: int in styles.size():
		_lbl(stage, styles[c_idx], Vector2(x_start + c_idx * dx, 24), 13, Color("#24160e"), dx)
	for r_idx: int in helms.size():
		var y := y_start + r_idx * dy
		_lbl(stage, helms[r_idx], Vector2(8, y + dy * 0.35), 14, Color("#4a2d1b"), 106)
		for c_idx: int in styles.size():
			var box := Control.new()
			box.position = Vector2(x_start + c_idx * dx + 3, y + 2)
			box.size = Vector2(dx - 6, dy - 4)
			box.clip_contents = true
			var bg := ColorRect.new()
			bg.color = Color("#dfd0aa")
			bg.size = box.size
			box.add_child(bg)
			stage.add_child(box)
			var fig := ArtFigure.humanoid({"build": "f", "hair_style": styles[c_idx], "hair": "#8a2a1e", "skin": "#e8c39e",
				"armor": "plate" if helms[r_idx] in ["helm", "crown_helm"] else "cloth", "tier": 1,
				"body": "#9aa3ad" if helms[r_idx] in ["helm", "crown_helm"] else "#3e4a7a", "trim": "#c05030",
				"helm": helms[r_idx], "helm_tier": 1, "main": "none", "off": "none"})
			fig.scale = Vector2(1.45, 1.45)
			fig.position = Vector2(box.size.x * 0.52, 214.0)
			box.add_child(fig)
	await _shot("42_helms")


func _shot_creation() -> void:
	_clear()
	ArtFigure.use_library = true
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	menu.name = "StageMenu"
	root.add_child(menu)
	await _frames(6)
	menu._show_new_game(1)
	menu._cycle_look("build", 1)   # Feminine
	menu._pick["hair_style"] = menu._style_index("crown_braid")
	menu._update_preview()
	await _frames(10)
	await _shot("42_creation")
	menu.free()


func _run() -> void:
	await process_frame
	var was_lib := ArtFigure.use_library
	await _shot_bodies()
	await _shot_poses()
	await _shot_hair(true, "42_hair")
	await _shot_hair(false, "42_hair_drawn")
	await _shot_hair_zoom()
	await _shot_helms()
	await _shot_creation()
	ArtFigure.use_library = was_lib
	quit()
