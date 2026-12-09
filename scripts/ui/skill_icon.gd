class_name SkillIcon
extends Control
## A small framed tile with an inked glyph for a skill (sword, flame, snowflake, sun, shield, flask...).
## Set `skill_id`; `cooldown` > 0 draws a dark veil with the turns left; `dim` greys it out.

const GLYPHS := {
	"strike": "sword", "charge": "charge", "heavy_blow": "axe", "rend": "bleed", "battle_shout": "horn",
	"execute": "skull", "intimidating_shout": "horn", "bladestorm": "whirl", "righteous_strike": "hammer",
	"mending_light": "heal", "judgment": "scales", "hammer_of_justice": "hammer", "consecration": "sun",
	"flash_of_light": "heal", "divine_shield": "halo", "fireball": "flame", "frostbolt": "snow",
	"frost_barrier": "barrier", "fire_blast": "burst", "evocation": "mana", "arcane_missiles": "missiles",
	"arcane_surge": "star", "defend": "shield", "use_potion": "flask",
}
const TINTS := {
	"sword": "#cfd3d6", "charge": "#e0a060", "axe": "#cfd3d6", "bleed": "#c0392b", "horn": "#e0b070", "skull": "#ece3cf",
	"whirl": "#e7c56f", "hammer": "#e7c56f", "heal": "#8fd17f", "scales": "#f0d27a", "sun": "#f5c75a", "halo": "#f8e7a0",
	"flame": "#ef7b3a", "snow": "#a8d8f0", "barrier": "#9fd3e8", "burst": "#f39a4a", "mana": "#6fa8e8",
	"missiles": "#c59cf0", "star": "#d6a8ff", "shield": "#d0b58a", "flask": "#e0574a", "magic": "#b48cf0",
}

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


func _init(p_skill := "", p_size := 44) -> void:
	skill_id = p_skill
	custom_minimum_size = Vector2(p_size, p_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func glyph_for(sid: String) -> String:
	if GLYPHS.has(sid):
		return GLYPHS[sid]
	var skill := GameDB.get_db().get_skill(sid)
	for e in skill.get("effects", []):
		if e.get("type", "") == "heal":
			return "heal"
		if e.get("type", "") == "damage":
			return {"holy": "sun", "magic": "magic"}.get(e.get("kind", "physical"), "sword")
	return "star"


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) / 2.0
	var r := Rect2(o, Vector2(s, s))
	draw_rect(r, Color("#2a1d12"))
	draw_rect(r.grow(-2), Color("#3d2a19"))
	draw_rect(r, Color("#a07a3a"), false, 2.0)
	var g := glyph_for(skill_id)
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
		_:
			draw_circle(c, k * 0.6, col)
