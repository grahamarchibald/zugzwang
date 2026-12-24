extends SceneTree
## 0.55 check shots: the painted gear and creature parts. Page 0: every main-hand weapon at its tiers; page 1: every
## off-hand thing and the capes and shoulder pieces; page 2: the eight creature rigs at rest and mid-attack.
## Output: SHOT_DIR/55_gear_<page>.png.

const WEAPONS := [["sword", 0], ["sword", 1], ["sword", 2], ["training_sword", 0], ["hirschfanger", 0], ["dagger", 0],
	["scythe", 0], ["staff", 0], ["staff", 2], ["bow", 0], ["warhammer", 0], ["axe", 0], ["mace", 0], ["branch", 0],
	["club", 0], ["wand", 0]]
const OFFS := [["shield", 0], ["shield", 1], ["shield", 2], ["tome", 0], ["dagger", 0], ["brazier", 0], ["censer", 0],
	["root", 0], ["snowglass", 0]]
const CAPES := [["cloak", 2], ["cloth", 2], ["plate", 2], ["leather", 2]]
const HELMS := [["helm", 0], ["helm", 1], ["helm", 2], ["crown_helm", 2], ["hood", 2], ["hat", 2], ["scarf", 0],
	["straw", 0], ["hood", 1], ["hat", 1]]
const RIGS := ["wolf", "jackal", "bear", "bat", "golem", "warden", "burrowkin", "scarecrow"]
var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i: int in n:
		await process_frame


func _look(extra: Dictionary) -> Dictionary:
	var look := {"armor": "leather", "tier": 1, "build": "m", "body": "#6a4a30", "trim": "#3a5a2a", "skin": "#d8a07a",
		"hair": "#4a3020", "hair_style": "short", "main": "none", "off": "none", "main_color": "#3f5a8a", "off_color": "#8a2a2a"}
	look.merge(extra, true)
	return look


func _put(f: Node2D, at: Vector2, text: String, s: float) -> void:
	f.position = at
	f.scale = Vector2.ONE * s
	root.add_child(f)
	var l := Label.new()
	l.text = text
	l.position = at + Vector2(-60, 14)
	root.add_child(l)


func _clear() -> void:
	for ch: Node in root.get_children():
		if ch is ArtFigure or ch is Label:
			ch.queue_free()


func _save(n: int) -> void:
	await _frames(8)
	root.get_texture().get_image().save_png(out_dir.path_join("55_gear_%d.png" % n))
	print("saved 55_gear_%d" % n)
	_clear()
	await _frames(2)


func _run() -> void:
	await process_frame
	ArtFigure.skins_setting = true
	var bg := ColorRect.new()
	bg.color = Color("#3a4a3a")
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	for i: int in WEAPONS.size():
		var w: Array = WEAPONS[i]
		_put(ArtFigure.humanoid(_look({"main": w[0], "main_tier": w[1]})), Vector2(80 + (i % 8) * 160, 320 + (i / 8) * 350),
			"%s %d" % [w[0], w[1]], 0.95)
	await _save(0)
	for i: int in OFFS.size():
		var o: Array = OFFS[i]
		_put(ArtFigure.humanoid(_look({"main": "sword", "off": o[0], "off_tier": o[1]})),
			Vector2(80 + (i % 7) * 180, 320 + (i / 7) * 350), "%s %d" % [o[0], o[1]], 0.95)
	for i: int in CAPES.size():
		var c: Array = CAPES[i]
		_put(ArtFigure.humanoid(_look({"armor": c[0], "tier": c[1], "cape": c[0], "shoulder": c[0], "main": "sword"})),
			Vector2(80 + (i + 2) * 180, 670), "cape %s %d" % [c[0], c[1]], 0.95)
	await _save(1)
	for i: int in RIGS.size():
		var x := 110.0 + (i % 4) * 300.0
		var y := 300.0 + (i / 4) * 340.0
		_put(ArtFigure.creature(RIGS[i], Color("#8a7a6a")), Vector2(x - 60, y), RIGS[i], 0.85)
		var f := ArtFigure.creature(RIGS[i], Color("#8a7a6a"))
		_put(f, Vector2(x + 90, y), "", 0.85)
		f.pose_clip(AnimLib.clip_name("strike", f.family()), 0.2)
	await _save(2)
	for i: int in OFFS.size():   # close-ups of the off-hand things
		var o: Array = OFFS[i]
		_put(ArtFigure.humanoid(_look({"main": "none", "off": o[0], "off_tier": o[1]})),
			Vector2(150 + (i % 5) * 250, 330 + (i / 5) * 360), "%s %d" % [o[0], o[1]], 1.9)
	await _save(3)
	for i: int in HELMS.size():   # helmets and hats, plain and ornate, close up
		var h: Array = HELMS[i]
		var build := "f" if i % 2 == 1 else "m"
		_put(ArtFigure.humanoid(_look({"helm": h[0], "helm_tier": h[1], "build": build,
			"hair_style": "long" if build == "f" else "short"})),
			Vector2(150 + (i % 5) * 250, 330 + (i / 5) * 360), "%s %d" % [h[0], h[1]], 1.9)
	await _save(4)
	for page: int in 2:   # the creatures large: at rest, mid-attack and hit, four to a page
		for i: int in 4:
			var rig: String = RIGS[page * 4 + i]
			for j: int in 3:
				var f := ArtFigure.creature(rig, Color("#8a7a6a"))
				_put(f, Vector2(170 + j * 420, 200 + i * 170), rig if j == 0 else "", 0.62 if rig in ["golem", "warden"] else 0.8)
				f.scale *= 1.0
				if j == 1:
					f.pose_clip(AnimLib.clip_name("strike", f.family()), 0.2)
				elif j == 2:
					f.pose_clip(AnimLib.clip_name("hit", f.family()), 0.1)
		await _save(5 + page)
	quit()
