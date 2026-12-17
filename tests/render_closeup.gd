extends SceneTree
## Close-ups of battle figures for art work: a row of heroes at about twice battle size, on paper and on dark ground.
## Needs a display (xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 -s ...).
## SHOT_DIR = output folder (default user://shots). CLOSE_SET = heroes (default) | tiers | painted (the drawn paladin
## beside the painted pilot set, at rest and mid-swing) | library (phase-1 looks drawn, then from the painted part
## library, and the painted ones mid-move).

const HEROES := [
	{"armor": "homespun", "body": "#cdbf9e", "trim": "#d0c080", "helm": "none", "main": "club", "off": "none", "hair_style": "curly", "hair": "#6a4020"},
	{"armor": "plate", "body": "#9aa3ad", "trim": "#c05030", "helm": "helm", "main": "sword", "off": "shield", "off_color": "#2a4a8a", "tier": 2, "off_tier": 2, "main_tier": 2},
	{"armor": "cloth", "body": "#2e3f8a", "trim": "#d0a040", "helm": "hat", "main": "staff", "main_color": "#5aa0ff", "off": "none", "beard": "full", "hair": "#d8d0c0", "hair_style": "long", "tier": 2, "main_tier": 2},
	{"armor": "plate", "body": "#c8ccd4", "trim": "#e0b85a", "helm": "crown_helm", "main": "mace", "main_color": "#e8d080", "off": "shield", "off_color": "#8a2020", "tier": 1, "off_tier": 1},
	{"armor": "leather", "body": "#5a4a2a", "trim": "#a08040", "helm": "hood", "main": "bow", "off": "none", "tier": 1},
	{"armor": "cloak", "body": "#cdbf9e", "trim": "#2a4a3a", "helm": "none", "main": "sword", "off": "none", "beard": "short", "tier": 0},
]

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _stage(col: Color) -> Node2D:
	for c in root.get_children():
		if c.name.begins_with("Stage"):
			c.free()
	var stage := Node2D.new()
	stage.name = "Stage"
	var bg := ColorRect.new()
	bg.color = col
	bg.size = Vector2(1280, 720)
	stage.add_child(bg)
	root.add_child(stage)
	return stage


func _shot(shot_name: String) -> void:
	for i in 8:
		await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)


func _looks() -> Array:
	var set_name := OS.get_environment("CLOSE_SET")
	if set_name == "tiers":
		var out := []
		for armor: String in ["plate", "leather", "cloth"]:
			for t in 3:
				out.append({"armor": armor, "tier": t, "body": {"plate": "#9aa3ad", "leather": "#6a4a30", "cloth": "#2e3f8a"}[armor],
					"trim": "#a83a2a", "helm": "none", "main": "sword", "off": "shield" if armor == "plate" else "none"})
		return out
	return HEROES


func _painted() -> void:
	var look := {"armor": "plate", "tier": 1, "body": "#c8ccd4", "trim": "#e0b85a", "helm": "crown_helm", "main": "mace",
		"main_color": "#c8ccd4", "off": "shield", "off_color": "#2a4a8a", "off_tier": 1, "skin": "#d8a882", "hair": "#6a4020"}
	var poses := [["", 0.0], ["bash", 0.3], ["cast_raise", 0.5], ["hit_heavy", 0.3]]
	for bg: Color in [Color("#eadcb8"), Color("#1c1814")]:
		var stage := _stage(bg)
		var figs: Array = []
		for row in 2:
			for i in poses.size():
				var l := look.duplicate()
				if row == 1:
					l["painted"] = "paladin"
				var fig := ArtFigure.humanoid(l)
				fig.position = Vector2(150 + i * 320, 340 + row * 350)
				fig.scale = Vector2(1.9, 1.9)
				stage.add_child(fig)
				figs.append([fig, poses[i]])
		for i in 3:
			await process_frame
		for f: Array in figs:
			var p: Array = f[1]
			if p[0] != "":
				var fig: ArtFigure = f[0]
				fig.set_process(false)
				fig.pose_clip(p[0], p[1])
				fig.queue_redraw()
		await _shot("painted_" + ("paper" if bg.r > 0.5 else "dark"))
	quit()


const LIBRARY_LOOKS := [
	{"armor": "homespun", "body": "#cdbf9e", "trim": "#8a5a3a", "helm": "none", "main": "club", "off": "none",
		"hair_style": "curly", "hair": "#6a4020", "beard": "short", "skin": "#e8c39e"},
	{"armor": "cloak", "body": "#cdbf9e", "trim": "#2a4a3a", "helm": "none", "main": "sword", "off": "none",
		"build": "f", "hair_style": "ponytail", "hair": "#d8b468", "skin": "#f1d2b6"},
	{"armor": "cloth", "tier": 1, "body": "#2e3f8a", "trim": "#d0a040", "helm": "hat", "main": "staff", "main_color": "#5aa0ff",
		"off": "none", "beard": "full", "hair": "#d8d0c0", "hair_style": "long", "skin": "#d9b08c"},
	{"armor": "leather", "tier": 1, "body": "#5a4a2a", "trim": "#4a6a3a", "helm": "hood", "main": "bow", "off": "none",
		"skin": "#9a6a46", "hair": "#2a1d14"},
	{"armor": "plate", "tier": 1, "body": "#9aa3ad", "trim": "#c05030", "helm": "helm", "main": "sword", "off": "shield",
		"off_color": "#2a4a8a", "off_tier": 1, "skin": "#c99872", "hair": "#2a1d14"},
	{"armor": "plate", "tier": 1, "body": "#c8ccd4", "trim": "#e0b85a", "helm": "crown_helm", "main": "mace",
		"main_color": "#c8ccd4", "off": "shield", "off_color": "#8a2020", "off_tier": 1, "build": "f", "hair_style": "braid",
		"hair": "#8a2a1e", "skin": "#e8c39e"},
]


func _library() -> void:
	var poses := [["bash", 0.3], ["slash", 0.35], ["cast_raise", 0.5], ["shoot", 0.5], ["hit_heavy", 0.3], ["block", 0.5]]
	for bg: Color in [Color("#eadcb8"), Color("#1c1814")]:
		var stage := _stage(bg)
		for row in 2:
			ArtFigure.use_library = row == 1
			for i in LIBRARY_LOOKS.size():
				var fig := ArtFigure.humanoid((LIBRARY_LOOKS[i] as Dictionary).duplicate())
				fig.position = Vector2(110 + i * 212, 330 + row * 350)
				fig.scale = Vector2(1.75, 1.75)
				stage.add_child(fig)
		await _shot("library_" + ("paper" if bg.r > 0.5 else "dark"))
	var stage := _stage(Color("#eadcb8"))
	ArtFigure.use_library = true
	var figs: Array = []
	for i in LIBRARY_LOOKS.size():
		var fig := ArtFigure.humanoid((LIBRARY_LOOKS[i] as Dictionary).duplicate())
		fig.position = Vector2(110 + i * 212, 560)
		fig.scale = Vector2(2.1, 2.1)
		stage.add_child(fig)
		figs.append(fig)
	for i in 3:
		await process_frame
	for i in figs.size():
		var fig: ArtFigure = figs[i]
		fig.set_process(false)
		fig.pose_clip(poses[i][0], poses[i][1])
		fig.queue_redraw()
	await _shot("library_poses")
	quit()


func _run() -> void:
	await process_frame
	if OS.get_environment("CLOSE_SET") == "library":
		await _library()
		return
	if OS.get_environment("CLOSE_SET") == "painted":
		await _painted()
		return
	var looks := _looks()
	for bg: Color in [Color("#eadcb8"), Color("#1c1814")]:
		var stage := _stage(bg)
		var per_row := 6 if looks.size() <= 6 else 9
		var k := 2.3 if per_row == 6 else 1.5
		for i in looks.size():
			var look: Dictionary = looks[i].duplicate()
			look.merge({"skin": "#d8a882", "hair": "#4a2d1b"})
			var fig := ArtFigure.humanoid(look)
			var col := i % per_row
			var row := i / per_row
			fig.position = Vector2(110 + col * (1180.0 / per_row), 690 if per_row == 6 else 230 + row * 235)
			fig.scale = Vector2(k, k)
			stage.add_child(fig)
		await _shot("closeup_" + ("paper" if bg.r > 0.5 else "dark"))
	if OS.get_environment("CLOSE_SET") == "":
		var stage := _stage(Color("#eadcb8"))
		var i := 0
		for rig: String in ["wolf", "bear", "golem", "burrowkin", "scarecrow", "warden"]:
			var fig := ArtFigure.creature(rig, Color({"wolf": "#7d8590", "bear": "#6a4a30", "golem": "#7f7a6e", "burrowkin": "#7a6a50",
				"scarecrow": "#6a5a3a", "warden": "#6a7080"}[rig]))
			fig.position = Vector2(170 + (i % 3) * 420, 330 + (i / 3) * 340)
			fig.scale = Vector2(1.5, 1.5)
			stage.add_child(fig)
			i += 1
		await _shot("closeup_foes")
	quit()
