class_name SkillIcon
extends Control
## A small framed tile with a painted glyph for a skill (sword, flame, snowflake, sun, shield, flask...).
## Set `skill_id`; `cooldown` > 0 draws a dark veil with the turns left; `dim` greys it out.
## The icons are SVGs in style B (tools/make_icons.py writes art/icons/<glyph>.svg and bundles them into
## assets/art/icons.json); a glyph with no SVG falls back to the inked vector glyph drawn below.

const ICONS_PATH := "res://assets/art/icons.json"
const ICONS_SRC := "res://art/icons/"

const GLYPHS := {
	"strike": "sword", "shot": "spear", "charge": "charge", "heavy_blow": "axe", "rend": "bleed", "battle_shout": "horn",
	"execute": "skull", "intimidating_shout": "horn", "bladestorm": "whirl", "righteous_strike": "hammer", "verdict": "scales",
	"mending_light": "heal", "judgment": "scales", "hammer_of_justice": "hammer", "consecration": "sun",
	"flash_of_light": "heal", "divine_shield": "halo", "fireball": "flame", "frostbolt": "snow",
	"frost_barrier": "barrier", "fire_blast": "burst", "evocation": "mana", "arcane_missiles": "missiles",
	"arcane_surge": "star", "defend": "shield", "use_potion": "flask",
	"pummel": "fist", "shield_wall": "tower", "rebuke": "holy_bolt", "divine_protection": "aegis",
	"counterspell": "counter", "ice_block": "ice", "wanderer_bash": "fist", "catch_breath": "heal",
	# Enemy moves (shown in the intent row).
	"cave_in": "rocks", "rock_toss": "rocks", "pick_slam": "pick", "twin_slash": "daggers", "knife_flurry": "daggers",
	"envenom": "daggers", "savage_bite": "claw", "maul": "claw", "stone_slam": "rocks", "crushing_blow": "hammer",
}
const TINTS := {
	"sword": "#cfd3d6", "charge": "#e0a060", "axe": "#cfd3d6", "bleed": "#c0392b", "horn": "#e0b070", "skull": "#ece3cf",
	"whirl": "#e7c56f", "hammer": "#e7c56f", "heal": "#8fd17f", "scales": "#f0d27a", "sun": "#f5c75a", "halo": "#f8e7a0",
	"flame": "#ef7b3a", "snow": "#a8d8f0", "barrier": "#9fd3e8", "burst": "#f39a4a", "mana": "#6fa8e8",
	"missiles": "#c59cf0", "star": "#d6a8ff", "shield": "#d0b58a", "flask": "#e0574a", "magic": "#b48cf0",
	"fist": "#e3c39c", "tower": "#b9a27a", "holy_bolt": "#f5d76e", "aegis": "#f0d27a", "counter": "#c59cf0",
	"ice": "#b8e4f5", "rocks": "#a89a8a", "daggers": "#cfd3d6", "pick": "#bfc4c8", "claw": "#ece0c8",
	"moon": "#dfe6f2", "hex": "#9fe070", "spear": "#cfd3d6",
}

static var _icons: Dictionary = {}       # glyph -> SVG text from the bundle
static var _svg_cache: Dictionary = {}   # glyph -> SVG text as found (file or bundle), "" if none
static var _tex_cache: Dictionary = {}   # "glyph@px" -> texture

var skill_id := "":
	set(v):
		skill_id = v
		queue_redraw()
var cooldown := 0:
	set(v):
		cooldown = v
		queue_redraw()
var dim := false:
	set(v):
		dim = v
		queue_redraw()
## Draw this glyph instead of the skill's own (talent nodes use it).
var glyph_override := "":
	set(v):
		glyph_override = v
		queue_redraw()


func _init(p_skill := "", p_size := 44) -> void:
	skill_id = p_skill
	custom_minimum_size = Vector2(p_size, p_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func glyph_for(sid: String) -> String:
	if GLYPHS.has(sid):
		return GLYPHS[sid]
	var skill := GameDB.get_db().get_skill(sid)
	if skill.has("icon"):
		return skill["icon"]   # spec skills name their glyph in data/specs.json
	for e in skill.get("effects", []):
		if e.get("type", "") == "heal":
			return "heal"
		if e.get("type", "") == "damage":
			return {"holy": "sun", "magic": "magic"}.get(e.get("kind", "physical"), "sword")
	return "star"


## The glyph's SVG: art/icons/<glyph>.svg when it is there (so edits show without re-bundling), else the bundle.
static func icon_svg(g: String) -> String:
	if not _svg_cache.has(g):
		var path := ICONS_SRC + g + ".svg"
		var svg := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
		if svg == "":
			if _icons.is_empty() and FileAccess.file_exists(ICONS_PATH):
				var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ICONS_PATH))
				if parsed is Dictionary:
					_icons = (parsed as Dictionary).get("icons", {})
			svg = String(_icons.get(g, ""))
		_svg_cache[g] = svg
	return _svg_cache[g]


## The glyph's icon rasterized at `px` pixels square, or null if it has no SVG.
static func icon_texture(g: String, px: int) -> Texture2D:
	var key := "%s@%d" % [g, px]
	if not _tex_cache.has(key):
		var svg := icon_svg(g)
		var tex: Texture2D = null
		if svg != "":
			var img := Image.new()
			if img.load_svg_from_string(svg, px / 64.0) == OK:
				tex = ImageTexture.create_from_image(img)
		if _tex_cache.size() > 300:
			_tex_cache.clear()
		_tex_cache[key] = tex
	return _tex_cache[key]


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) / 2.0
	var r := Rect2(o, Vector2(s, s))
	var g := glyph_override if glyph_override != "" else glyph_for(skill_id)
	var shown := s * absf(get_screen_transform().get_scale().y) if is_inside_tree() else s
	var tex := icon_texture(g, clampi(int(ceil(shown)), 16, 256))
	if tex != null:
		draw_texture_rect(tex, r, false, Color(0.46, 0.44, 0.42) if dim else Color.WHITE)
	else:
		draw_rect(r, Color("#2a1d12"))
		draw_rect(r.grow(-2), Color("#3d2a19"))
		draw_rect(r, Color("#a07a3a"), false, 2.0)
		var col := Color(TINTS.get(g, "#e0d0b0"))
		if dim:
			col = col.lerp(Color("#6d6458"), 0.7)
		_glyph(g, r.get_center(), s * 0.36, col)
	if cooldown > 0:
		draw_rect(r.grow(-2), Color(0, 0, 0, 0.6))
		var f := UiKit.font("bold")
		var txt := str(cooldown)
		var fs := int(s * 0.5)
		var ts := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(f, r.get_center() + Vector2(-ts.x / 2.0, ts.y * 0.32), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#f6ead0"))


func _poly(pts: Array, col: Color, c: Vector2, k: float) -> void:
	var p := PackedVector2Array()
	for v in pts:
		p.append(c + (v as Vector2) * k)
	draw_colored_polygon(p, col)
	p.append(p[0])
	draw_polyline(p, Color("#1a120b"), 1.5, true)


func _glyph(g: String, c: Vector2, k: float, col: Color) -> void:
	var ink := Color("#1a120b")
	match g:
		"sword":
			_poly([Vector2(-0.12, 0.35), Vector2(-0.12, -0.95), Vector2(0, -1.1), Vector2(0.12, -0.95), Vector2(0.12, 0.35)], col, c, k)
			_poly([Vector2(-0.5, 0.35), Vector2(0.5, 0.35), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)], Color("#c9a24f"), c, k)
			_poly([Vector2(-0.1, 0.5), Vector2(0.1, 0.5), Vector2(0.1, 1.0), Vector2(-0.1, 1.0)], Color("#6b4a2a"), c, k)
		"axe":
			_poly([Vector2(-0.08, -1.0), Vector2(0.08, -1.0), Vector2(0.08, 1.0), Vector2(-0.08, 1.0)], Color("#8a5a30"), c, k)
			_poly([Vector2(0.08, -0.85), Vector2(0.8, -1.0), Vector2(0.95, -0.4), Vector2(0.8, 0.1), Vector2(0.08, -0.1)], col, c, k)
		"hammer":
			_poly([Vector2(-0.08, -0.4), Vector2(0.08, -0.4), Vector2(0.08, 1.05), Vector2(-0.08, 1.05)], Color("#8a5a30"), c, k)
			_poly([Vector2(-0.6, -1.0), Vector2(0.6, -1.0), Vector2(0.6, -0.35), Vector2(-0.6, -0.35)], col, c, k)
		"charge":
			_poly([Vector2(-0.9, -0.25), Vector2(0.2, -0.25), Vector2(0.2, -0.6), Vector2(0.95, 0), Vector2(0.2, 0.6), Vector2(0.2, 0.25), Vector2(-0.9, 0.25)], col, c, k)
		"bleed":
			_poly([Vector2(0, -1.0), Vector2(0.55, 0.15), Vector2(0.4, 0.7), Vector2(0, 0.9), Vector2(-0.4, 0.7), Vector2(-0.55, 0.15)], col, c, k)
		"horn":
			_poly([Vector2(-0.9, -0.2), Vector2(0.2, -0.55), Vector2(0.2, 0.55), Vector2(-0.9, 0.2)], col, c, k)
			for i in 3:
				draw_arc(c + Vector2(0.25, 0) * k, k * (0.35 + 0.25 * i), -0.7, 0.7, 10, col, 2.0, true)
		"skull":
			draw_circle(c + Vector2(0, -0.2) * k, k * 0.7, ink)
			draw_circle(c + Vector2(0, -0.2) * k, k * 0.64, col)
			_poly([Vector2(-0.4, 0.3), Vector2(0.4, 0.3), Vector2(0.3, 0.85), Vector2(-0.3, 0.85)], col, c, k)
			draw_circle(c + Vector2(-0.27, -0.2) * k, k * 0.17, ink)
			draw_circle(c + Vector2(0.27, -0.2) * k, k * 0.17, ink)
		"whirl":
			for i in 3:
				draw_arc(c, k * (0.35 + 0.3 * i), i * 2.1, i * 2.1 + 3.6, 16, col, 3.0, true)
		"heal":
			_poly([Vector2(-0.25, -0.9), Vector2(0.25, -0.9), Vector2(0.25, -0.25), Vector2(0.9, -0.25), Vector2(0.9, 0.25), Vector2(0.25, 0.25),
				Vector2(0.25, 0.9), Vector2(-0.25, 0.9), Vector2(-0.25, 0.25), Vector2(-0.9, 0.25), Vector2(-0.9, -0.25), Vector2(-0.25, -0.25)], col, c, k)
		"scales":
			draw_line(c + Vector2(0, -0.9) * k, c + Vector2(0, 0.8) * k, col, 3.0, true)
			draw_line(c + Vector2(-0.8, -0.6) * k, c + Vector2(0.8, -0.6) * k, col, 3.0, true)
			for sx in [-0.6, 0.6]:
				draw_arc(c + Vector2(sx, 0.0) * k, k * 0.3, 0, PI, 10, col, 3.0, true)
			_poly([Vector2(-0.4, 0.8), Vector2(0.4, 0.8), Vector2(0.3, 1.0), Vector2(-0.3, 1.0)], col, c, k)
		"sun":
			for i in 8:
				var a := TAU * i / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * k * 0.55, c + Vector2(cos(a), sin(a)) * k * 1.0, col, 2.5, true)
			draw_circle(c, k * 0.45, ink)
			draw_circle(c, k * 0.4, col)
		"halo":
			draw_arc(c + Vector2(0, -0.75) * k, k * 0.45, 0, TAU, 20, col, 3.0, true)
			_poly([Vector2(-0.6, -0.3), Vector2(0.6, -0.3), Vector2(0.55, 0.4), Vector2(0, 1.0), Vector2(-0.55, 0.4)], Color("#d0b58a"), c, k)
		"flame":
			_poly([Vector2(0, -1.05), Vector2(0.35, -0.4), Vector2(0.7, 0.1), Vector2(0.55, 0.7), Vector2(0, 0.95), Vector2(-0.55, 0.7), Vector2(-0.7, 0.1),
				Vector2(-0.3, -0.2), Vector2(-0.2, -0.6)], col, c, k)
			_poly([Vector2(0, -0.2), Vector2(0.3, 0.35), Vector2(0, 0.75), Vector2(-0.3, 0.35)], Color("#f8d26a"), c, k)
		"snow":
			for i in 3:
				var a := PI * i / 3.0
				var d := Vector2(cos(a), sin(a)) * k
				draw_line(c - d, c + d, col, 3.0, true)
				for sgn in [-1.0, 1.0]:
					var tip: Vector2 = c + d * 0.65 * sgn
					var side := Vector2(-d.y, d.x) * 0.25
					draw_line(tip, tip + d * 0.25 * sgn + side, col, 2.0, true)
					draw_line(tip, tip + d * 0.25 * sgn - side, col, 2.0, true)
		"barrier":
			var hex: Array = []
			for i in 6:
				var a := TAU * i / 6.0 + PI / 6.0
				hex.append(Vector2(cos(a), sin(a)) * 0.95)
			_poly(hex, Color(col, 0.55), c, k)
			draw_arc(c, k * 0.5, 0, TAU, 18, col, 2.0, true)
		"burst":
			var pts: Array = []
			for i in 16:
				var a := TAU * i / 16.0
				pts.append(Vector2(cos(a), sin(a)) * (1.0 if i % 2 == 0 else 0.45))
			_poly(pts, col, c, k)
		"mana":
			_poly([Vector2(0, -1.0), Vector2(0.6, 0.1), Vector2(0.5, 0.65), Vector2(0, 0.95), Vector2(-0.5, 0.65), Vector2(-0.6, 0.1)], col, c, k)
			draw_circle(c + Vector2(-0.2, 0.3) * k, k * 0.15, Color(1, 1, 1, 0.6))
		"missiles":
			for i in 3:
				var p := c + Vector2(-0.6 + 0.6 * i, 0.5 - 0.5 * i) * k
				draw_line(p + Vector2(-0.5, 0.3) * k, p, Color(col, 0.6), 2.0, true)
				draw_circle(p, k * 0.22, ink)
				draw_circle(p, k * 0.18, col)
		"star", "magic":
			var pts: Array = []
			for i in 10:
				var a := TAU * i / 10.0 - PI / 2.0
				pts.append(Vector2(cos(a), sin(a)) * (1.0 if i % 2 == 0 else 0.42))
			_poly(pts, col, c, k)
		"shield":
			_poly([Vector2(-0.75, -0.9), Vector2(0.75, -0.9), Vector2(0.7, 0.2), Vector2(0, 1.0), Vector2(-0.7, 0.2)], col, c, k)
			_poly([Vector2(-0.12, -0.75), Vector2(0.12, -0.75), Vector2(0.12, 0.7), Vector2(-0.12, 0.7)], Color("#9c3f1c"), c, k)
		"flask":
			_poly([Vector2(-0.18, -1.0), Vector2(0.18, -1.0), Vector2(0.18, -0.4), Vector2(0.7, 0.3), Vector2(0.55, 0.9), Vector2(-0.55, 0.9),
				Vector2(-0.7, 0.3), Vector2(-0.18, -0.4)], Color("#e9e2cf"), c, k)
			_poly([Vector2(-0.6, 0.35), Vector2(0.6, 0.35), Vector2(0.5, 0.85), Vector2(-0.5, 0.85)], col, c, k)
		"fist":
			_poly([Vector2(-0.35, 0.55), Vector2(0.35, 0.55), Vector2(0.3, 1.0), Vector2(-0.3, 1.0)], Color("#8a5a30"), c, k)
			_poly([Vector2(-0.6, -0.5), Vector2(0.55, -0.5), Vector2(0.72, -0.3), Vector2(0.72, 0.35), Vector2(0.45, 0.62),
				Vector2(-0.4, 0.62), Vector2(-0.62, 0.35)], col, c, k)
			for x in [-0.3, 0.05, 0.4]:
				draw_line(c + Vector2(x, -0.5) * k, c + Vector2(x, -0.12) * k, ink, 1.5, true)
			_poly([Vector2(-0.62, 0.0), Vector2(0.12, 0.0), Vector2(0.22, 0.16), Vector2(0.1, 0.32), Vector2(-0.62, 0.32)], col.darkened(0.15), c, k)
			for i in 3:
				var a := -PI / 4.0 + (i - 1) * 0.45
				draw_line(c + Vector2(cos(a), sin(a)) * k * 0.95, c + Vector2(cos(a), sin(a)) * k * 1.25, Color("#f6ead0"), 2.0, true)
		"tower":
			_poly([Vector2(-0.62, -1.0), Vector2(0.62, -1.0), Vector2(0.62, 0.55), Vector2(0, 1.05), Vector2(-0.62, 0.55)], col, c, k)
			_poly([Vector2(-0.4, -0.8), Vector2(0.4, -0.8), Vector2(0.4, 0.45), Vector2(0, 0.8), Vector2(-0.4, 0.45)], col.darkened(0.25), c, k)
			draw_circle(c + Vector2(0, -0.1) * k, k * 0.22, ink)
			draw_circle(c + Vector2(0, -0.1) * k, k * 0.17, Color("#e7c56f"))
			for v in [Vector2(-0.5, -0.88), Vector2(0.5, -0.88), Vector2(-0.5, 0.45), Vector2(0.5, 0.45)]:
				draw_circle(c + v * k, k * 0.07, Color("#e7c56f"))
		"holy_bolt":
			_poly([Vector2(0.2, -1.05), Vector2(-0.5, 0.12), Vector2(-0.05, 0.12), Vector2(-0.3, 1.05), Vector2(0.55, -0.22),
				Vector2(0.1, -0.22), Vector2(0.45, -1.05)], col, c, k)
		"aegis":
			_poly([Vector2(-0.75, -0.9), Vector2(0.75, -0.9), Vector2(0.7, 0.2), Vector2(0, 1.0), Vector2(-0.7, 0.2)], col, c, k)
			_poly([Vector2(-0.1, -0.75), Vector2(0.1, -0.75), Vector2(0.1, 0.65), Vector2(-0.1, 0.65)], Color("#fff4d0"), c, k)
			_poly([Vector2(-0.5, -0.32), Vector2(0.5, -0.32), Vector2(0.5, -0.12), Vector2(-0.5, -0.12)], Color("#fff4d0"), c, k)
		"counter":
			var star: Array = []
			for i in 8:
				var a := TAU * i / 8.0 - PI / 2.0
				star.append(Vector2(cos(a), sin(a)) * (0.55 if i % 2 == 0 else 0.22))
			_poly(star, Color("#e9d8ff"), c, k)
			draw_arc(c, k * 0.88, 0, TAU, 30, ink, 6.0, true)
			draw_arc(c, k * 0.88, 0, TAU, 30, col, 4.0, true)
			draw_line(c + Vector2(-0.62, -0.62) * k, c + Vector2(0.62, 0.62) * k, ink, 6.0, true)
			draw_line(c + Vector2(-0.62, -0.62) * k, c + Vector2(0.62, 0.62) * k, col, 4.0, true)
		"ice":
			_poly([Vector2(0, -0.95), Vector2(0.82, -0.5), Vector2(0, -0.05), Vector2(-0.82, -0.5)], col.lightened(0.35), c, k)
			_poly([Vector2(-0.82, -0.5), Vector2(0, -0.05), Vector2(0, 0.98), Vector2(-0.82, 0.52)], col, c, k)
			_poly([Vector2(0, -0.05), Vector2(0.82, -0.5), Vector2(0.82, 0.52), Vector2(0, 0.98)], col.darkened(0.2), c, k)
			draw_line(c + Vector2(-0.55, -0.1) * k, c + Vector2(-0.3, 0.45) * k, Color(1, 1, 1, 0.7), 1.5, true)
		"rocks":
			_poly([Vector2(-0.95, 0.95), Vector2(-0.75, 0.3), Vector2(-0.15, 0.18), Vector2(0.2, 0.6), Vector2(0.1, 0.98)], col, c, k)
			_poly([Vector2(0.1, 0.98), Vector2(0.3, 0.4), Vector2(0.8, 0.32), Vector2(0.98, 0.95)], col.darkened(0.15), c, k)
			_poly([Vector2(-0.25, -0.92), Vector2(0.2, -1.02), Vector2(0.38, -0.62), Vector2(0.02, -0.45), Vector2(-0.3, -0.58)], col.lightened(0.12), c, k)
			for x in [-0.45, 0.55]:
				draw_line(c + Vector2(x, -0.75) * k, c + Vector2(x, -0.2) * k, Color(col, 0.7), 2.0, true)
		"daggers":
			for a in [-0.6, 0.6]:
				_poly(_rot([Vector2(-0.09, 0.25), Vector2(-0.09, -0.85), Vector2(0, -1.0), Vector2(0.09, -0.85), Vector2(0.09, 0.25)], a), col, c, k)
				_poly(_rot([Vector2(-0.3, 0.25), Vector2(0.3, 0.25), Vector2(0.3, 0.37), Vector2(-0.3, 0.37)], a), Color("#c9a24f"), c, k)
				_poly(_rot([Vector2(-0.07, 0.37), Vector2(0.07, 0.37), Vector2(0.07, 0.85), Vector2(-0.07, 0.85)], a), Color("#6b4a2a"), c, k)
		"pick":
			_poly(_rot([Vector2(-0.07, -0.55), Vector2(0.07, -0.55), Vector2(0.07, 1.05), Vector2(-0.07, 1.05)], 0.5), Color("#8a5a30"), c, k)
			_poly(_rot([Vector2(-0.95, -0.35), Vector2(-0.3, -0.72), Vector2(0.3, -0.72), Vector2(0.95, -0.35), Vector2(0.3, -0.55),
				Vector2(-0.3, -0.55)], 0.5), col, c, k)
		"claw":
			for i in 3:
				var x := -0.75 + 0.5 * i
				_poly([Vector2(x - 0.08, -0.95), Vector2(x + 0.08, -0.95), Vector2(x + 0.42, 0.9), Vector2(x + 0.3, 0.98)], col, c, k)
		_:
			draw_circle(c, k * 0.6, col)


static func _rot(pts: Array, a: float) -> Array:
	return pts.map(func(v): return (v as Vector2).rotated(a))
