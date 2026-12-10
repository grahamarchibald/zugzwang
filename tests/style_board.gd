extends SceneTree
## Renders the art style test (art/style_test, written by tools/make_style_test.py): each variant as a battle
## mock-up (backdrop, hero and wolf rigged from SVG parts, nameplates, icon row), a close-up line-up of the three
## heroes, and a board with everything side by side. Needs a display (e.g. xvfb-run at 1280x720).
## Output dir: SHOT_DIR env or user://shots.

const ROOT := "res://art/style_test/"
const VARIANTS := ["a_gilded_ink", "b_oil", "c_engraving"]
const FEET_Y := 598.0

var out_dir := ""
var _tex := {}


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String) -> Image:
	await _frames(4)
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)
	return img


## Rasterizes an SVG at `k` pixels per unit (cached).
func _svg(path: String, k: float) -> Texture2D:
	var key := "%s@%.3f" % [path, k]
	if not _tex.has(key):
		var img := Image.new()
		if img.load_svg_from_string(FileAccess.get_file_as_string(path), k) != OK:
			push_error("could not load " + path)
		_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]


func _manifest(key: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ROOT + key + "/manifest.json"))


## Builds a rigged figure: one Node2D per joint, one sprite per part, drawn in the manifest's order.
func _rig(dir: String, parts: Array, k: float, back_tint: Color, flip := false) -> Node2D:
	var figure := Node2D.new()
	figure.scale = Vector2(-k if flip else k, k)
	var nodes := {}
	var rs := 2.0 * k   # rasterize at twice the display size so the parts stay crisp
	for p in parts:
		var n := Node2D.new()
		n.position = Vector2(p["at"][0], p["at"][1])
		n.rotation_degrees = p["rot"]
		(nodes[p["parent"]] if p["parent"] != "" else figure).add_child(n)
		nodes[p["name"]] = n
		if p["file"] != "":
			var sp := Sprite2D.new()
			sp.texture = _svg(dir + p["file"], rs)
			sp.centered = false
			sp.offset = Vector2(p["origin"][0], p["origin"][1]) * rs
			sp.scale = Vector2.ONE / rs
			sp.z_index = int(p["z"])
			sp.z_as_relative = false
			if p["back"]:
				sp.modulate = back_tint
			n.add_child(sp)
	return figure


func _shadow(at: Vector2, rx: float) -> Polygon2D:
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * rx * 0.18))
	poly.polygon = pts
	poly.color = Color(0, 0, 0, 0.45)
	poly.z_index = -50
	poly.z_as_relative = false
	return poly


func _label(text: String, size: int, col: Color, kind := "title") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiKit.font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#0a0706"))
	l.add_theme_constant_override("outline_size", 5)
	return l


func _plate(hud: Control, dir: String, at: Vector2, who: String, level: int, hp: String, flip: bool) -> void:
	var t := TextureRect.new()
	t.texture = _svg(dir + "nameplate.svg", 1.0)
	t.flip_h = flip
	t.position = at
	hud.add_child(t)
	var lv := _label(str(level), 30, Color("#f2d48a"))
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lv.position = at + Vector2(338 if flip else 8, 12)
	lv.size = Vector2(84, 80)
	hud.add_child(lv)
	var nm := _label(who, 20, Color("#efe3cc"))
	nm.position = at + Vector2(24 if flip else 104, 16)
	nm.size = Vector2(302, 28)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if flip else HORIZONTAL_ALIGNMENT_LEFT
	hud.add_child(nm)
	var hl := _label(hp, 13, Color("#fbf3df"), "bold")
	hl.position = at + Vector2(24 if flip else 104, 47)
	hl.size = Vector2(302, 20)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(hl)


func _mockup(key: String) -> Node:
	var dir := ROOT + key + "/"
	var m := _manifest(key)
	var tint := Color(m["back_tint"][0], m["back_tint"][1], m["back_tint"][2])
	var stage := Node2D.new()
	var bd := Sprite2D.new()
	bd.texture = _svg(dir + m["backdrop"], 1.0)
	bd.centered = false
	bd.z_index = -100
	bd.z_as_relative = false
	stage.add_child(bd)
	stage.add_child(_shadow(Vector2(440, FEET_Y), 80))
	stage.add_child(_shadow(Vector2(860, FEET_Y), 150))
	var hero := _rig(dir, m["hero"], 1.0, tint)
	hero.position = Vector2(430, FEET_Y)
	stage.add_child(hero)
	var wolf := _rig(dir, m["wolf"], 1.1, tint, true)
	wolf.position = Vector2(870, FEET_Y)
	stage.add_child(wolf)

	var layer := CanvasLayer.new()
	stage.add_child(layer)
	var hud := Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud)
	_plate(hud, dir, Vector2(14, 14), "Aldric · Warrior", 10, "378 / 378", false)
	_plate(hud, dir, Vector2(1280 - 14 - 430, 14), "Grey Wolf", 9, "212 / 280", true)
	var title := _label(m["title"], 26, Color("#f2d48a"))
	title.position = Vector2(440, 130)
	title.size = Vector2(400, 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(title)
	var icons: Array = m["icons"]
	var x0 := 640.0 - icons.size() * 41.0
	for i in icons.size():
		var ic := TextureRect.new()
		ic.texture = _svg(dir + "icons/" + icons[i] + ".svg", 76.0 / 64.0)
		ic.position = Vector2(x0 + i * 82, 720 - 92)
		hud.add_child(ic)
		var key_l := _label(str(i + 1), 15, Color("#f2d48a"), "bold")
		key_l.position = ic.position + Vector2(5, 0)
		hud.add_child(key_l)
	var blurb := _label(m["blurb"], 14, Color("#d8ccb6"), "body")
	blurb.position = Vector2(14, 694)
	blurb.size = Vector2(380, 20)
	blurb.autowrap_mode = TextServer.AUTOWRAP_OFF
	blurb.visible = false
	hud.add_child(blurb)
	return stage


## The three heroes and wolves big, side by side, on a plain dark ground.
func _lineup() -> Node:
	var stage := Node2D.new()
	var bg := Polygon2D.new()
	bg.polygon = PackedVector2Array([Vector2(0, 0), Vector2(1280, 0), Vector2(1280, 720), Vector2(0, 720)])
	bg.vertex_colors = PackedColorArray([Color("#1d1814"), Color("#1d1814"), Color("#0c0a08"), Color("#0c0a08")])
	bg.z_index = -100
	bg.z_as_relative = false
	stage.add_child(bg)
	var layer := CanvasLayer.new()
	stage.add_child(layer)
	for i in VARIANTS.size():
		var key: String = VARIANTS[i]
		var dir := ROOT + key + "/"
		var m := _manifest(key)
		var tint := Color(m["back_tint"][0], m["back_tint"][1], m["back_tint"][2])
		var cx := 213.0 + i * 427.0
		stage.add_child(_shadow(Vector2(cx - 10, 560), 70))
		var hero := _rig(dir, m["hero"], 1.42, tint)
		hero.position = Vector2(cx - 30, 560)
		stage.add_child(hero)
		var wolf := _rig(dir, m["wolf"], 0.62, tint, true)
		wolf.position = Vector2(cx + 30, 690)
		stage.add_child(wolf)
		var t := _label(m["title"], 22, Color("#f2d48a"))
		t.position = Vector2(cx - 200, 14)
		t.size = Vector2(400, 30)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		layer.add_child(t)
	return stage


func _run() -> void:
	await process_frame
	var shots: Array[Image] = []
	for key in VARIANTS:
		var scene := _mockup(key)
		root.add_child(scene)
		shots.append(await _shot("style_" + key))
		scene.queue_free()
		await _frames(2)
	var line := _lineup()
	root.add_child(line)
	shots.append(await _shot("style_heroes"))
	line.queue_free()
	# Board: A | B over C | heroes, each at half size.
	var board := Image.create(1920, 1080, false, Image.FORMAT_RGBA8)
	for i in shots.size():
		var img: Image = shots[i]
		img.convert(Image.FORMAT_RGBA8)
		img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		board.blit_rect(img, Rect2i(0, 0, 960, 540), Vector2i((i % 2) * 960, (i / 2) * 540))
	board.save_png(out_dir.path_join("style_board.png"))
	print("saved style_board")
	quit()
