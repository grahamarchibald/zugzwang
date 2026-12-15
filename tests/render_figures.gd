extends SceneTree
## Renders every battle figure (tools/make_art.py → assets/art/figures.json, drawn by ArtFigure): the three classes in
## their starting gear and in plate/leather/robe variants, every enemy, and a strip of animation poses.
## Needs a display (e.g. xvfb-run at 1280x720). Output dir: SHOT_DIR env or user://shots.

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await _frames(6)
	root.get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)


func _label(parent: Node, text: String, at: Vector2) -> void:
	var l := Label.new()
	l.text = text
	l.position = at - Vector2(70, 0)
	l.size = Vector2(140, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color("#d8cbb0"))
	parent.add_child(l)


func _stage() -> Node2D:
	for c in root.get_children():
		if c.name.begins_with("Stage"):
			c.queue_free()
	var stage := Node2D.new()
	stage.name = "Stage"
	var bg := ColorRect.new()
	bg.color = Color("#1c1814")
	bg.size = Vector2(1280, 720)
	stage.add_child(bg)
	root.add_child(stage)
	return stage


func _place(stage: Node2D, fig: ArtFigure, at: Vector2, label: String, k: float = 1.0) -> ArtFigure:
	fig.position = at
	fig.scale = Vector2(k, k)
	stage.add_child(fig)
	_label(stage, label, at + Vector2(0, 8))
	return fig


func _run() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	game.persist = false
	# 1. Heroes: each class in its starting gear, then the three armour types with other gear.
	var stage := _stage()
	var x := 90.0
	for cid: String in ["warrior", "paladin", "mage"]:
		var c := CharacterData.create("Test", cid)
		_place(stage, ArtFigure.humanoid(c.doll_appearance()), Vector2(x, 300), cid, 1.6)
		x += 150
	var looks := [
		{"armor": "plate", "body": "#8a2b2b", "trim": "#d0a040", "helm": "helm", "main": "sword", "off": "shield", "off_color": "#5a3020"},
		{"armor": "plate", "body": "#c8ccd4", "trim": "#e0b85a", "helm": "crown_helm", "main": "mace", "main_color": "#e8d080", "main_rarity": "epic", "off": "shield"},
		{"armor": "leather", "body": "#4a2a2a", "trim": "#c04040", "helm": "none", "hair": "#8a3a1a", "main": "dagger", "off": "dagger"},
		{"armor": "leather", "body": "#8a6a3a", "trim": "#5a4a2a", "helm": "hood", "main": "scythe", "off": "none"},
		{"armor": "cloth", "body": "#2e3f8a", "trim": "#c0d0ff", "helm": "hat", "main": "staff", "main_color": "#8fd0ff", "off": "tome"},
		{"armor": "cloth", "body": "#6a5a40", "trim": "#3a3020", "helm": "straw", "main": "club", "off": "none"},
		{"armor": "leather", "body": "#5a6a3a", "trim": "#a08040", "helm": "scarf", "main": "wand", "off": "none"},
		{"armor": "cloth", "body": "#4a4a4a", "trim": "#a0a0a0", "helm": "bald", "main": "none", "off": "none"},
	]
	for i in looks.size():
		var look: Dictionary = looks[i]
		look.merge({"skin": "#c99872", "hair": "#3a2a1a"})
		var at := Vector2(510 + (i % 5) * 150, 300) if i < 5 else Vector2(90 + (i - 5) * 150, 640)
		_place(stage, ArtFigure.humanoid(look), at, "%s / %s / %s" % [look["armor"], look["helm"], look["main"]], 1.6)
	await _shot("fig_heroes")

	# 1b. Each specialisation with its kit piece on (level 6, some armour on).
	stage = _stage()
	var n := 0
	for sid: String in GameDB.get_db().specs:
		var sp: Dictionary = GameDB.get_db().get_spec(sid)
		var c := CharacterData.create("Test", sp["class"])
		c.level = 6
		c.add_item("lurkerhide_vest")
		c.equip("lurkerhide_vest")
		c.choose_spec(sid)
		c.add_item(sp["kit"])
		c.equip(sp["kit"])
		_place(stage, ArtFigure.humanoid(c.doll_appearance()), Vector2(90 + (n % 5) * 270, 300 + (n / 5) * 340), sp["name"], 1.5)
		n += 1
	await _shot("fig_specs")

	# 2. Enemies, at battle-like size, bosses as in battle.
	stage = _stage()
	var defs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))
	var i := 0
	for eid: String in defs:
		var f := Fighter.from_enemy(defs[eid], 1, eid)
		var col := i % 5
		var row := i / 5
		var fig := ArtFigure.for_fighter(f)
		_place(stage, fig, Vector2(130 + col * 250, 215 + row * 235), eid, 1.25)
		i += 1
	await _shot("fig_enemies")

	# 3. Poses: rest, attack wind-up, strike, hit, death — for a warrior, a wolf and a golem.
	stage = _stage()
	var makers: Array[Callable] = [
		func() -> ArtFigure: return ArtFigure.humanoid({"armor": "plate", "body": "#8a8f9a", "trim": "#c05030", "helm": "helm",
			"main": "sword", "off": "shield", "skin": "#c99872"}),
		func() -> ArtFigure: return ArtFigure.creature("wolf", Color("#7d8590")),
		func() -> ArtFigure: return ArtFigure.creature("golem", Color("#7f7a6e")),
	]
	var figs: Array = []
	for s in makers.size():
		for p in 5:
			figs.append(_place(stage, makers[s].call(), Vector2(140 + p * 240, 215 + s * 235),
				["rest", "wind-up", "strike", "hit", "dead"][p], 1.2))
	await _frames(2)
	for s in makers.size():
		for p in range(1, 5):
			var fig: ArtFigure = figs[s * 5 + p]
			var atk: Array = ArtFigure.data()["rigs"][fig.rig_id]["attack"]
			match p:
				1, 2:
					fig.joint(atk[0]).rotation += deg_to_rad(float(atk[1] if p == 1 else atk[2]))
					if fig.rig_id == "humanoid":
						fig.joint("front_fore").rotation += deg_to_rad(40.0 if p == 1 else 30.0)
				3:
					if fig.rig_id == "humanoid":
						fig.joint("torso").rotation -= 0.18
					else:
						fig._rig.rotation = -0.08
				4:
					fig.play_death(1000.0)
	await _shot("fig_poses")
	quit()
