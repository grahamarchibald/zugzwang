class_name Scenery
extends Control
## Painted side-view backdrop (battles, menus). Set `scene` to one of SCENES.
##
## Each scene is a painting in the game's art style (assets/art/backdrops.json, written by tools/make_backdrops.py;
## editor runs prefer res://art/backdrops/<scene>.svg so hand edits show up at once). It is scaled to cover the area
## and shifted so its stand line (where the road is painted) meets `stand_ratio`, where the fighters' feet are, then
## rasterized at the size it is shown. Without a painting, the scene falls back to the older Ink drawing below.

const SCENES := ["menu", "meadow", "town", "forest", "cave", "fields", "ruins", "crypt"]
const ZONE_SCENES := {"thornvale": "meadow", "dustreach": "fields"}

## A battle scene name from SCENES, or an exploration screen id (its painting from assets/art/scenes.json).
var scene := "meadow":
	set(v):
		# 0.66: or a battle backdrop that is only a Gemini painting (Chapter 2's bridge, cellar, kilns...)
		scene = v if v in SCENES or has_screen_painting(v) or painted_path(v) != "" else "meadow"
		queue_redraw()
const PAINTINGS := "res://assets/art/backdrops.json"
const PAINTING_SRC := "res://art/backdrops/"
## Exploration screens (tools/make_scenes.py): same canvas, their own stand line.
const SCREENS := "res://assets/art/scenes.json"
const SCREEN_SRC := "res://art/scenes/"
## Gemini paintings (0.54, tools/cut_scene.py): a <scene>.jpg here, on the same 1280 x 900 canvas with the same stand
## line, replaces that scene's vector painting.
const PAINTED_DIR := "res://assets/art/painted_scenes/"
## Scenes without a painting of their own that borrow one.
const PAINTING_ALIAS := {"menu": "town"}

static var _paintings: Dictionary = {}
static var _screens: Dictionary = {}
static var _raster_cache: Dictionary = {}   # "scene@scale" -> ImageTexture

var seed_value := 7
var ground_ratio := 0.72
## Where the fighters stand (the worn path is drawn here), as a fraction of the height.
var stand_ratio := 0.84
## Pixels a painted backdrop reaches past each edge (0.56: the battle screen shakes its field by up to this much).
var bleed := 0.0
## 0.70.1: how a battle frames an exploration screen's painting. `zoom` (> 0) is the painting's scale, so the fighters
## stand as tall against its doors and barrels as people do on that screen; `frame_stand` is the canvas row of the
## painted floor their feet are put on (the front of the screen's walkable floor); `frame_cx` is the canvas column
## the view centres on. `cover_to` is how far down the painting must reach (the battle's opaque action bar hides the
## rest), so the floor can sit at the fighters' feet instead of under the bar. Unset (0 / -1): cover the whole area
## and use the painting's own stand line, as before.
var zoom := 0.0
var frame_stand := -1.0
var frame_cx := 640.0
var cover_to := -1.0
var _tex: Texture2D   # held: a draw call keeps no reference to its texture


func _init(p_scene := "meadow") -> void:
	scene = p_scene
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


## Picks the backdrop for a story battle: the step's `scene`, else the quest's zone default.
static func for_battle(quest_id: String, step: Dictionary) -> String:
	if step.has("scene"):
		return step["scene"]
	var q := GameDB.get_db().get_quest(quest_id)
	return ZONE_SCENES.get(q.get("zone_id", ""), "meadow")


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(scene) + seed_value
	var w := size.x
	var h := size.y
	if w < 10 or h < 10:
		return
	if _draw_painting(w, h):
		return
	var gy := h * ground_ratio
	match scene:
		"menu":
			_menu(rng, w, h)
		"town":
			_town(rng, w, h, gy)
		"forest":
			_forest(rng, w, h, gy)
		"cave":
			_cave(rng, w, h, gy)
		"fields":
			_fields(rng, w, h, gy)
		"ruins":
			_ruins(rng, w, h, gy)
		"crypt":
			_crypt(rng, w, h, gy)
		_:
			_meadow(rng, w, h, gy)


# --------------------------------------------------------------------------- paintings

static func paintings() -> Dictionary:
	if _paintings.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PAINTINGS)) if FileAccess.file_exists(PAINTINGS) else null
		_paintings = parsed if parsed is Dictionary else {"scenes": {}}
	return _paintings


static func screens() -> Dictionary:
	if _screens.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCREENS)) if FileAccess.file_exists(SCREENS) else null
		_screens = parsed if parsed is Dictionary else {"scenes": {}}
	return _screens


static func has_screen_painting(screen_id: String) -> bool:
	# 0.66: Chapter 2's screens are only Gemini paintings, with no vector painting behind them
	return screens()["scenes"].has(screen_id) or (painted_path(screen_id) != "" and GameDB.get_db().maps.has(screen_id))


## The painting's SVG for a scene or screen ("" if it has none).
static func painting_svg(scene_name: String) -> String:
	var key: String = PAINTING_ALIAS.get(scene_name, scene_name)
	if screens()["scenes"].has(key):
		var spath := SCREEN_SRC + key + ".svg"
		if FileAccess.file_exists(spath):
			return FileAccess.get_file_as_string(spath)
		return String(screens()["scenes"][key])
	var path := PAINTING_SRC + key + ".svg"
	if FileAccess.file_exists(path):
		return FileAccess.get_file_as_string(path)
	return String(paintings()["scenes"].get(key, ""))


## The Gemini painting of a scene or screen, if one is cut in ("" if not).
static func painted_path(scene_name: String) -> String:
	var path := PAINTED_DIR + String(PAINTING_ALIAS.get(scene_name, scene_name)) + ".jpg"
	return path if ResourceLoader.exists(path) else ""


## The painting rasterized at `raster` pixels per canvas pixel (cached), or null.
static var _tint_cache: Dictionary = {}
static var _painted_cache: Dictionary = {}


## The light of a painting, to tint the figures standing in it: the average colour of its upper part (sky and
## middle distance), pulled mostly back to white, a little darker in dim scenes (mines, cellars, night).
static func light_tint(scene_name: String) -> Color:
	if _tint_cache.has(scene_name):
		return _tint_cache[scene_name]
	var out := Color.WHITE
	var svg := painting_svg(scene_name)
	var img := Image.new()
	var ok := false
	if painted_path(scene_name) != "":
		img = (load(painted_path(scene_name)) as Texture2D).get_image()
		if img != null:
			img.resize(80, 56, Image.INTERPOLATE_BILINEAR)
			ok = true
	elif svg != "":
		ok = img.load_svg_from_string(svg, 0.0625) == OK
	if ok:
		var sum := Vector3.ZERO
		var n := 0
		for y in int(img.get_height() * 0.65):
			for x in img.get_width():
				var px := img.get_pixel(x, y)
				sum += Vector3(px.r, px.g, px.b)
				n += 1
		if n > 0:
			var avg := sum / float(n)
			var m := maxf(maxf(avg.x, avg.y), maxf(avg.z, 0.001))
			var hue := Color(avg.x / m, avg.y / m, avg.z / m)
			var lum := 0.3 * avg.x + 0.59 * avg.y + 0.11 * avg.z
			var v := clampf(0.55 + lum * 0.9, 0.78, 1.0)
			out = Color.WHITE.lerp(hue, 0.22) * Color(v, v, v)
			out.a = 1.0
	_tint_cache[scene_name] = out
	return out


static func painting_texture(scene_name: String, raster: float) -> Texture2D:
	var painted := painted_path(scene_name)
	if painted != "":
		# Held here: a draw call keeps no reference, so a texture nothing holds is freed and draws blank.
		if not _painted_cache.has(painted):
			if _painted_cache.size() > 8:
				_painted_cache.clear()
			_painted_cache[painted] = load(painted)
		return _painted_cache[painted]
	var svg := painting_svg(scene_name)
	if svg == "":
		return null
	var key := "%s@%.3f@%d" % [scene_name, raster, svg.hash()]
	if not _raster_cache.has(key):
		if _raster_cache.size() > 8:
			_raster_cache.clear()
		var img := Image.new()
		if img.load_svg_from_string(svg, raster) != OK:
			push_error("Scenery: cannot rasterize the %s painting" % scene_name)
			return null
		_raster_cache[key] = ImageTexture.create_from_image(img)
	return _raster_cache[key]


## Where a painting goes in an area of `size`: Vector3(scale, x offset, y offset). It covers the area's width and
## reaches from above the top down to `low` (bleeding `bleed` past each edge); its canvas row `stand` meets the
## fighters' feet as far as that allows. With `zoom` > 0 it is shown at least that large, centred on canvas column
## `cx` as far as its edges allow.
static func layout(size: Vector2, canvas: Vector2, stand: float, feet: float, low: float, p_zoom: float, cx: float, p_bleed: float) -> Vector3:
	var k := maxf((size.x + 2.0 * p_bleed) / canvas.x, (low + 2.0 * p_bleed) / canvas.y)
	if p_zoom > 0.0:
		k = maxf(maxf(p_zoom, (size.x + 2.0 * p_bleed) / canvas.x), maxf((feet + p_bleed) / stand, (low + p_bleed - feet) / (canvas.y - stand)))
	var oy := clampf(feet - stand * k, low + p_bleed - canvas.y * k, -p_bleed)
	var ox := clampf(size.x * 0.5 - cx * k, size.x + p_bleed - canvas.x * k, -p_bleed)
	return Vector3(k, ox, oy)


func _draw_painting(w: float, h: float) -> bool:
	if painting_svg(scene) == "" and painted_path(scene) == "":
		return false
	var data := screens() if has_screen_painting(scene) else paintings()
	var canvas := Vector2(1280, 900)
	if data.has("size"):
		canvas = Vector2(data["size"][0], data["size"][1])
	var stand := float(data.get("stand", canvas.y * 0.7)) if frame_stand < 0.0 else frame_stand
	var low := h if cover_to < 0.0 else minf(cover_to, h)
	var fit := layout(Vector2(w, h), canvas, stand, h * stand_ratio, low, zoom, frame_cx, bleed)
	var k := fit.x
	var ox := fit.y
	var oy := fit.z
	var shown := k * absf(get_screen_transform().get_scale().y)
	var raster := clampf(snappedf(shown, 0.125), 0.25, 4096.0 / canvas.x)
	var tex := painting_texture(scene, raster)
	if tex == null:
		return false
	_tex = tex
	draw_texture_rect(tex, Rect2(ox, oy, canvas.x * k, canvas.y * k), false)
	return true


# --------------------------------------------------------------------------- shared layers (Ink fallback)

func _sky_and_clouds(rng: RandomNumberGenerator, w: float, gy: float, top := Ink.SKY_TOP, low := Ink.SKY_LOW, clouds := 4) -> void:
	Ink.sky(self, Rect2(0, 0, w, gy + 4), top, low)
	for i in clouds:
		Ink.cloud(self, Vector2(rng.randf_range(0.05, 0.95) * w, rng.randf_range(0.1, 0.38) * gy), rng.randf_range(110, 220), rng)


func _ground(rng: RandomNumberGenerator, w: float, h: float, gy: float, col := Ink.GRASS, path := Ink.DIRT, tuft_col := Ink.GRASS_DARK) -> void:
	var pts := PackedVector2Array()
	var x := -10.0
	while x <= w + 30:
		pts.append(Vector2(x, gy + rng.randf_range(-3, 3)))
		x += 30.0
	pts.append(Vector2(w + 30, h + 10))
	pts.append(Vector2(-10, h + 10))
	Ink.shape(self, pts, col, 2.0)
	# A worn path across the fighting line.
	var py := h * stand_ratio
	var path_pts := PackedVector2Array([Vector2(-10, py - 16), Vector2(w * 0.3, py - 22), Vector2(w * 0.7, py - 18), Vector2(w + 10, py - 24),
		Vector2(w + 10, py + 20), Vector2(w * 0.65, py + 16), Vector2(w * 0.35, py + 22), Vector2(-10, py + 18)])
	Ink.shape(self, Ink.wobble(path_pts, 2.0, rng), path, 1.5)
	for i in int(w / 60):
		var p := Vector2(rng.randf_range(0, w), py + rng.randf_range(-14, 14))
		draw_circle(p, rng.randf_range(1.5, 3), Color(Ink.INK, 0.25))
	Ink.tufts(self, Rect2(0, gy + 8, w, h - gy - 8), int(w / 18), rng, tuft_col)


# --------------------------------------------------------------------------- scenes

func _meadow(rng: RandomNumberGenerator, w: float, h: float, gy: float) -> void:
	_sky_and_clouds(rng, w, gy)
	Ink.ridge(self, w, gy - 70, gy + 10, 50, Color("#a9c0b4"), rng, 1.2)
	# Priory on a cliff to the right.
	var cl := Rect2(w * 0.68, gy - h * 0.48, w * 0.34, h * 0.48 + 10)
	Ink.cliff(self, cl, rng)
	Ink.house(self, Vector2(cl.position.x + cl.size.x * 0.35, cl.position.y + 4), 90, 60, rng)
	Ink.tower(self, Vector2(cl.position.x + cl.size.x * 0.68, cl.position.y + 6), 46, 130, rng)
	Ink.cypress(self, Vector2(cl.position.x + 10, cl.position.y + 8), 70, rng)
	Ink.ridge(self, w, gy - 18, gy + 10, 26, Color("#93ad6a"), rng, 1.5)
	for i in 5:
		var x := rng.randf_range(0.02, 0.62) * w
		if rng.randf() < 0.5:
			Ink.cypress(self, Vector2(x, gy + 4), rng.randf_range(70, 110), rng)
		else:
			Ink.tree_round(self, Vector2(x, gy + 4), rng.randf_range(70, 100), rng)
	_ground(rng, w, h, gy)
	Ink.fence(self, Vector2(w * 0.03, gy + 26), Vector2(w * 0.2, gy + 22), rng)
	Ink.rock(self, Vector2(w * 0.9, h * 0.95), 22, rng)
	Ink.rock(self, Vector2(w * 0.06, h * 0.96), 16, rng)


func _town(rng: RandomNumberGenerator, w: float, h: float, gy: float) -> void:
	_sky_and_clouds(rng, w, gy)
	Ink.ridge(self, w, gy - 60, gy + 10, 40, Color("#a9c0b4"), rng, 1.2)
	Ink.tower(self, Vector2(w * 0.58, gy - 6), 40, 150, rng)
	var x := 20.0
	while x < w:
		var hw := rng.randf_range(80, 120)
		Ink.house(self, Vector2(x + hw * 0.5, gy + rng.randf_range(-6, 2)), hw, rng.randf_range(55, 80), rng, false,
			Ink.ROOF if rng.randf() < 0.7 else Ink.ROOF_DARK)
		if rng.randf() < 0.4:
			Ink.tree_round(self, Vector2(x + hw + 10, gy + 4), rng.randf_range(60, 80), rng)
			x += 30
		x += hw + rng.randf_range(10, 40)
	_ground(rng, w, h, gy, Color("#b7b39a"), Color("#d8c9a2"), Color("#8f8a70"))
	Ink.lantern(self, Vector2(w * 0.12, gy + 2))


func _forest(rng: RandomNumberGenerator, w: float, h: float, gy: float) -> void:
	_sky_and_clouds(rng, w, gy, Color("#7fa3a6"), Color("#dfdcc2"), 3)
	Ink.ridge(self, w, gy - 40, gy + 10, 40, Color("#8faa8c"), rng, 1.2)
	for layer in 2:
		var x := -20.0
		while x < w + 40:
			var th := rng.randf_range(110, 170) if layer == 0 else rng.randf_range(80, 130)
			var col := Color("#5f7a44") if layer == 0 else Ink.LEAF
			if rng.randf() < 0.45:
				Ink.cypress(self, Vector2(x, gy + 6), th, rng, col.darkened(0.1))
			else:
				Ink.tree_round(self, Vector2(x, gy + 6), th, rng, col)
			x += rng.randf_range(50, 90)
	_ground(rng, w, h, gy, Color("#8fa65c"), Color("#c3a072"))
	# A red lantern on a post: the gang's mark.
	var post := Vector2(w * 0.5, gy + 30)
	Ink.shape(self, Ink.rect_pts(Rect2(post.x - 3, post.y - 70, 6, 70)), Ink.WOOD, 1.5)
	draw_line(post + Vector2(0, -66), post + Vector2(18, -66), Ink.INK, 2.0)
	Ink.lantern(self, post + Vector2(18, -50), Color("#e0533a"))


func _cave(rng: RandomNumberGenerator, w: float, h: float, gy: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color("#3a312a"))
	# Back wall arches and pillars.
	for i in 4:
		Ink.arch(self, Vector2(w * (0.12 + 0.26 * i), gy + 8), rng.randf_range(120, 170), rng.randf_range(170, 230), Color("#5a4e42"), Color("#241e19"))
	# Stalactites.
	var x := 0.0
	while x < w:
		var sw := rng.randf_range(20, 50)
		var sh := rng.randf_range(30, 90)
		Ink.shape(self, PackedVector2Array([Vector2(x, -2), Vector2(x + sw * 0.5, sh), Vector2(x + sw, -2)]), Color("#4a3f35"), 1.5)
		x += sw + rng.randf_range(10, 40)
	for i in 3:
		Ink.lantern(self, Vector2(w * (0.2 + 0.3 * i), gy - rng.randf_range(60, 110)))
	_ground(rng, w, h, gy, Color("#5a4c3e"), Color("#7a6650"), Color("#3e342b"))
	for i in 5:
		Ink.rock(self, Vector2(rng.randf_range(0, w), rng.randf_range(gy + 20, h)), rng.randf_range(10, 22), rng, Color("#6e6152"))


func _fields(rng: RandomNumberGenerator, w: float, h: float, gy: float) -> void:
	_sky_and_clouds(rng, w, gy, Color("#9fb8b5"), Color("#f0dcae"), 3)
	Ink.ridge(self, w, gy - 30, gy + 10, 22, Color("#c9b98a"), rng, 1.2)
	# Windmill.
	var mill := Vector2(w * 0.78, gy - 4)
	Ink.shape(self, PackedVector2Array([mill + Vector2(-26, 0), mill + Vector2(-16, -110), mill + Vector2(16, -110), mill + Vector2(26, 0)]), Ink.PLASTER, 2.0)
	Ink.shape(self, PackedVector2Array([mill + Vector2(-22, -108), mill + Vector2(0, -140), mill + Vector2(22, -108)]), Ink.ROOF, 2.0)
	var hub := mill + Vector2(0, -112)
	for i in 4:
		var a := PI * 0.5 * i + 0.4
		var dir := Vector2(cos(a), sin(a))
		var side := Vector2(-dir.y, dir.x)
		Ink.shape(self, PackedVector2Array([hub + dir * 10, hub + dir * 70, hub + dir * 70 + side * 14, hub + dir * 14 + side * 14]), Color("#e8dcc0"), 1.5)
	draw_circle(hub, 5, Ink.INK)
	Ink.house(self, Vector2(w * 0.2, gy), 110, 60, rng)
	Ink.tree_round(self, Vector2(w * 0.36, gy + 4), 80, rng, Color("#9a9a55"))
	# Wheat band.
	_ground(rng, w, h, gy, Ink.WHEAT, Color("#d9c08c"), Ink.WHEAT_DARK)
	for i in int(w / 7):
		var p := Vector2(rng.randf_range(0, w), gy + rng.randf_range(4, 40))
		draw_line(p, p + Vector2(rng.randf_range(-3, 3), -rng.randf_range(10, 22)), Ink.WHEAT_DARK, 1.2, true)


func _ruins(rng: RandomNumberGenerator, w: float, h: float, gy: float) -> void:
	_sky_and_clouds(rng, w, gy, Color("#94b2b6"), Color("#e6e0c8"), 3)
	Ink.ridge(self, w, gy - 50, gy + 10, 40, Color("#a7b9a6"), rng, 1.2)
	Ink.cliff(self, Rect2(-10, gy - h * 0.4, w * 0.26, h * 0.4 + 10), rng)
	Ink.arch(self, Vector2(w * 0.55, gy + 4), 150, 200, Ink.STONE, Color("#8fa7a6"))
	for i in 4:
		Ink.column(self, Vector2(w * (0.32 + 0.16 * i), gy + 10), 28, rng.randf_range(70, 150), rng)
	Ink.cypress(self, Vector2(w * 0.9, gy + 6), 140, rng)
	Ink.cypress(self, Vector2(w * 0.95, gy + 6), 110, rng)
	_ground(rng, w, h, gy, Color("#a9b07a"), Color("#cdbb92"))
	for i in 4:
		Ink.rock(self, Vector2(rng.randf_range(0, w), rng.randf_range(gy + 30, h)), rng.randf_range(10, 20), rng)


func _crypt(rng: RandomNumberGenerator, w: float, h: float, gy: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color("#2b2730"))
	# Stone block wall.
	var y := 10.0
	while y < gy:
		var x := -rng.randf_range(0, 40)
		while x < w:
			var bw := rng.randf_range(50, 90)
			draw_rect(Rect2(x, y, bw - 3, 30), Color("#3c3743"))
			draw_rect(Rect2(x, y, bw - 3, 30), Color(Ink.INK, 0.6), false, 1.0)
			x += bw
		y += 32
	for i in 3:
		Ink.arch(self, Vector2(w * (0.2 + 0.3 * i), gy + 6), 120, 190, Color("#57505e"), Color("#17141b"))
	for i in 4:
		Ink.lantern(self, Vector2(w * (0.05 + 0.3 * i), gy - 120), Color("#9fd0c0"))
	_ground(rng, w, h, gy, Color("#4a4450"), Color("#5f5866"), Color("#35303b"))


## Title-screen vista: a tower on a cliff, a bridge, roofs below and the sea.
func _menu(rng: RandomNumberGenerator, w: float, h: float) -> void:
	Ink.sky(self, Rect2(0, 0, w, h), Color("#7fa8b8"), Color("#efe4c6"))
	for i in 6:
		Ink.cloud(self, Vector2(rng.randf_range(0.0, 1.0) * w, rng.randf_range(0.05, 0.5) * h), rng.randf_range(160, 300), rng)
	var sea_y := h * 0.8
	Ink.shape(self, Ink.rect_pts(Rect2(-10, sea_y, w + 20, h * 0.25)), Ink.WATER, 1.5)
	for i in 14:
		var p := Vector2(rng.randf_range(0, w), rng.randf_range(sea_y + 10, h))
		draw_arc(p, 8, PI * 1.1, PI * 1.9, 6, Color("#e9eee6"), 1.5, true)
	Ink.ridge(self, w, sea_y - 40, sea_y + 2, 30, Color("#a9c0b4"), rng, 1.2)
	# Right-hand cliff with the tower keep.
	var cl := Rect2(w * 0.74, h * 0.4, w * 0.28, h * 0.6)
	Ink.cliff(self, cl, rng)
	Ink.house(self, Vector2(cl.position.x + 70, cl.position.y + 4), 100, 70, rng, true)
	Ink.tower(self, Vector2(cl.position.x + cl.size.x * 0.62, cl.position.y + 6), 64, 210, rng, -1.0, true)
	Ink.tower(self, Vector2(cl.position.x + cl.size.x * 0.88, cl.position.y + 6), 40, 120, rng)
	Ink.tree_round(self, Vector2(cl.position.x + 20, cl.position.y + 10), 90, rng)
	Ink.cypress(self, Vector2(cl.position.x + cl.size.x * 0.4, cl.position.y + 8), 100, rng)
	Ink.cypress(self, Vector2(cl.end.x - 20, cl.position.y + 8), 80, rng)
	# Left cliff with a village.
	var lc := Rect2(-10, h * 0.6, w * 0.28, h * 0.4)
	Ink.cliff(self, lc, rng)
	Ink.house(self, Vector2(lc.position.x + 80, lc.position.y + 4), 90, 60, rng, true)
	Ink.house(self, Vector2(lc.position.x + 190, lc.position.y + 4), 80, 50, rng)
	Ink.cypress(self, Vector2(lc.position.x + 260, lc.position.y + 6), 110, rng)
	# Bridge between them.
	var by := h * 0.66
	var bridge := PackedVector2Array([Vector2(lc.end.x - 6, by), Vector2(cl.position.x + 6, by - 30), Vector2(cl.position.x + 6, by - 14),
		Vector2(lc.end.x - 6, by + 16)])
	Ink.shape(self, bridge, Ink.STONE, 2.0)
	var mid := (Vector2(lc.end.x, by + 16) + Vector2(cl.position.x, by - 14)) * 0.5
	draw_arc(mid + Vector2(0, 60), 70, PI * 1.15, PI * 1.85, 16, Ink.INK, 2.0, true)
	# Boat.
	var bp := Vector2(w * 0.42, h * 0.9)
	Ink.shape(self, PackedVector2Array([bp + Vector2(-26, 0), bp + Vector2(26, 0), bp + Vector2(18, 10), bp + Vector2(-18, 10)]), Ink.WOOD, 1.5)
	Ink.shape(self, PackedVector2Array([bp + Vector2(0, -2), bp + Vector2(0, -42), bp + Vector2(20, -8)]), Ink.ROOF, 1.5)
