class_name MapGround
extends Node2D
## Draws a map's ground tiles (from the ASCII rows in data/maps.json) in the storybook ink style.
## Trees, bushes and buildings are separate y-sorted Props; this layer is everything flat.

const SOLID := "~^TYBXW "
const OUTDOOR_BASE := {
	".": "#a3b86c", ",": "#a3b86c", "\"": "#a3b86c", "=": "#a3b86c", "#": "#a3b86c", ":": "#a3b86c", "w": "#a3b86c",
	"d": "#c8b77e", "~": "#a3b86c", "b": "#a3b86c", "^": "#8fa75c", "T": "#97ae63", "Y": "#97ae63", "B": "#a3b86c",
}

var rows: PackedStringArray = []
var T := 48
var w := 0
var h := 0
var dry := false


func setup(p_rows: Array, tile: int, p_dry := false) -> void:
	rows = PackedStringArray(p_rows)
	T = tile
	h = rows.size()
	w = rows[0].length() if h > 0 else 0
	dry = p_dry
	queue_redraw()


func at(x: int, y: int) -> String:
	if x < 0 or y < 0 or y >= h or x >= w:
		return " "
	return rows[y][x]


static func is_solid(c: String) -> bool:
	return SOLID.contains(c)


## Everything static that blocks movement on a map, as a w*h grid (1 = blocked): solid ground tiles, prop
## footprints and straight horizontal fences. The world adds people, battle spots and locked exits on top.
static func static_solid(m: Dictionary) -> PackedByteArray:
	var rows: Array = m.get("rows", [])
	var gh := rows.size()
	var gw := String(rows[0]).length() if gh > 0 else 0
	var g := PackedByteArray()
	g.resize(gw * gh)
	g.fill(0)
	for y in gh:
		var row: String = rows[y]
		for x in gw:
			if is_solid(row[x]):
				g[y * gw + x] = 1
	for p in m.get("props", []):
		var r := Prop.footprint(p)
		var cells: Array = []
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				cells.append(Vector2i(x, y))
		if p.get("kind", "") == "fence":
			var a: Array = p["at"]
			var b: Array = p.get("to", a)
			if int(a[1]) == int(b[1]):
				for x in range(mini(int(a[0]), int(b[0])), maxi(int(a[0]), int(b[0]))):
					cells.append(Vector2i(x, int(a[1])))
		for t in cells:
			if t.x >= 0 and t.y >= 0 and t.x < gw and t.y < gh:
				g[t.y * gw + t.x] = 1
	return g


func _rng(x: int, y: int, salt := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	return r


func _draw() -> void:
	var grass := Color("#c8b77e") if dry else Color("#a3b86c")
	# 1. Base colour per tile, slightly mottled.
	for y in h:
		for x in w:
			var c := at(x, y)
			var col: Color
			match c:
				"f", "X":
					col = Color("#5c4e40")
				"k", "W":
					col = Color("#46404c")
				" ":
					col = Color("#1a1612")
				_:
					col = Color(OUTDOOR_BASE.get(c, "#a3b86c"))
					if dry:
						# The whole map is parched: dry-grass tiles blend in rather than standing out as patches.
						col = Color(OUTDOOR_BASE.get("." if c == "d" else c, "#a3b86c")).lerp(grass, 0.6)
			var r := _rng(x, y)
			col = col.lightened(r.randf_range(-0.03, 0.03))
			draw_rect(Rect2(x * T, y * T, T + 1, T + 1), col)
	# 2. Organic patches: dry grass, sand, wheat, path, cobbles (rim first, then fill, so the union has one edge).
	_blobs("\"", Color("#7f9850"), Color("#8fa75c"))
	if not dry:
		_blobs("d", Color("#b3a26a"), Color("#c8b77e"))
	_blobs(":", Color("#bfa36e"), Color("#dcc694"))
	_blobs("w", Color("#b8933f"), Color("#d9b86a"))
	_blobs("=", Color("#a8875a"), Color("#d2b484"))
	_blobs("#", Color("#8c8270"), Color("#c9c0aa"))
	_blobs("f", Color("#4a3e33"), Color("#6a5a4a"))
	_blobs("k", Color("#38333e"), Color("#57505e"))
	# 3. Details.
	for y in h:
		for x in w:
			var c := at(x, y)
			var r := _rng(x, y, 1)
			var o := Vector2(x * T, y * T)
			match c:
				".", "T", "Y", "B", "d":
					for i in 2:
						var p := o + Vector2(r.randf_range(6, T - 6), r.randf_range(10, T - 4))
						var tc := Color("#7f9850") if not dry else Color("#a8955a")
						for k in 3:
							draw_line(p, p + Vector2((k - 1) * 3, -r.randf_range(4, 8)), tc, 1.2, true)
				",":
					for i in 4:
						var p := o + Vector2(r.randf_range(6, T - 6), r.randf_range(6, T - 6))
						var fc: Color = [Color("#f2e8d0"), Color("#e8c25a"), Color("#d77a6a"), Color("#b9a0d8")][r.randi() % 4]
						draw_circle(p, 2.6, fc)
						draw_circle(p, 1.0, Color("#6b4a2a"))
				"\"":
					for i in 5:
						var p := o + Vector2(r.randf_range(4, T - 4), r.randf_range(12, T))
						draw_line(p, p + Vector2(r.randf_range(-5, 5), -r.randf_range(10, 16)), Color("#5d7a3a"), 2.0, true)
				"=":
					if r.randf() < 0.5:
						draw_circle(o + Vector2(r.randf_range(8, T - 8), r.randf_range(8, T - 8)), r.randf_range(1.5, 3), Color(0.35, 0.27, 0.19, 0.35))
				"#":
					_cobbles(o, r)
				"w":
					for i in 7:
						var p := o + Vector2(r.randf_range(3, T - 3), r.randf_range(10, T))
						draw_line(p, p + Vector2(r.randf_range(-2, 2), -r.randf_range(10, 18)), Color("#b8933f"), 1.6, true)
						draw_circle(p + Vector2(0, -16), 1.8, Color("#c9a04e"))
				":":
					for i in 3:
						draw_circle(o + Vector2(r.randf_range(4, T - 4), r.randf_range(4, T - 4)), 1.4, Color(0.35, 0.27, 0.19, 0.3))
				"f":
					if r.randf() < 0.4:
						Ink.rock(self, o + Vector2(r.randf_range(10, T - 10), r.randf_range(18, T - 6)), r.randf_range(4, 7), r, Color("#7a6a58"))
				"k":
					draw_rect(Rect2(o + Vector2(2, 2), Vector2(T - 4, T - 4)), Color(0, 0, 0, 0.18), false, 1.0)
	# 4. Water with an inked shoreline, then bridges / fords on top.
	_water()
	for y in h:
		for x in w:
			if at(x, y) == "b":
				_bridge(x, y)
	# 5. Raised ground: cliffs, cave walls, crypt walls.
	for y in h:
		for x in w:
			var c := at(x, y)
			if c == "^":
				_wall(x, y, "^", Color("#8fa75c") if not dry else Color("#b3a26a"), Ink.STONE, Ink.STONE_SHADE)
			elif c == "X":
				_wall(x, y, "X", Color("#3c332b"), Color("#6e5f4f"), Color("#54483c"))
			elif c == "W":
				_wall(x, y, "W", Color("#2a2630"), Color("#5a5364"), Color("#433d4c"))


func _blobs(c: String, rim: Color, fill: Color) -> void:
	var r0 := T * 0.78
	var r1 := T * 0.72
	for y in h:
		for x in w:
			if at(x, y) == c:
				draw_circle(Vector2((x + 0.5) * T, (y + 0.5) * T), r0, rim)
	for y in h:
		for x in w:
			if at(x, y) == c:
				var ctr := Vector2((x + 0.5) * T, (y + 0.5) * T)
				draw_circle(ctr, r1, fill)
				if at(x + 1, y) == c:
					draw_rect(Rect2(ctr.x, ctr.y - r1, T, r1 * 2), fill)
				if at(x, y + 1) == c:
					draw_rect(Rect2(ctr.x - r1, ctr.y, r1 * 2, T), fill)


func _cobbles(o: Vector2, r: RandomNumberGenerator) -> void:
	var s := T / 3.0
	for j in 3:
		for i in 3:
			var off := s * 0.5 if j % 2 == 1 else 0.0
			var rr := Rect2(o + Vector2(i * s + off - 2 + r.randf_range(-1, 1), j * s + 2), Vector2(s - 4, s - 4))
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("#d6ceb8").lightened(r.randf_range(-0.06, 0.04))
			sb.border_color = Color(0.3, 0.25, 0.2, 0.5)
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(4)
			draw_style_box(sb, rr)


func _water() -> void:
	var cells: Array = []
	for y in h:
		for x in w:
			if at(x, y) == "~" or at(x, y) == "b":
				cells.append(Vector2i(x, y))
	for v in cells:
		draw_circle(Vector2((v.x + 0.5) * T, (v.y + 0.5) * T), T * 0.8, Ink.INK)
	for v in cells:
		draw_circle(Vector2((v.x + 0.5) * T, (v.y + 0.5) * T), T * 0.76, Color("#d8c9a2"))
	for v in cells:
		var ctr := Vector2((v.x + 0.5) * T, (v.y + 0.5) * T)
		draw_circle(ctr, T * 0.68, Ink.WATER)
		var lc := at(v.x + 1, v.y)
		if lc == "~" or lc == "b":
			draw_rect(Rect2(ctr.x, ctr.y - T * 0.68, T, T * 1.36), Ink.WATER)
		var dc := at(v.x, v.y + 1)
		if dc == "~" or dc == "b":
			draw_rect(Rect2(ctr.x - T * 0.68, ctr.y, T * 1.36, T), Ink.WATER)
	for v in cells:
		var r := _rng(v.x, v.y, 2)
		for i in 2:
			var p := Vector2(v.x * T, v.y * T) + Vector2(r.randf_range(8, T - 8), r.randf_range(8, T - 8))
			draw_arc(p, 6, PI * 1.15, PI * 1.85, 6, Color("#e9eee6"), 1.5, true)


func _bridge(x: int, y: int) -> void:
	var o := Vector2(x * T, y * T)
	var horizontal := at(x - 1, y) == "=" or at(x + 1, y) == "=" or at(x - 1, y) == "b" or at(x + 1, y) == "b"
	draw_rect(Rect2(o, Vector2(T, T)), Color("#9a7448"))
	for i in 4:
		if horizontal:
			draw_line(o + Vector2(i * T / 4.0, 0), o + Vector2(i * T / 4.0, T), Color("#5c4128"), 1.5)
		else:
			draw_line(o + Vector2(0, i * T / 4.0), o + Vector2(T, i * T / 4.0), Color("#5c4128"), 1.5)
	if horizontal:
		draw_line(o + Vector2(0, 3), o + Vector2(T, 3), Ink.INK, 3.0)
		draw_line(o + Vector2(0, T - 3), o + Vector2(T, T - 3), Ink.INK, 3.0)
	else:
		draw_line(o + Vector2(3, 0), o + Vector2(3, T), Ink.INK, 3.0)
		draw_line(o + Vector2(T - 3, 0), o + Vector2(T - 3, T), Ink.INK, 3.0)


## A raised tile: plateau top, and a vertical face on its south side when the tile below is lower.
func _wall(x: int, y: int, c: String, top: Color, face: Color, face_dark: Color) -> void:
	var o := Vector2(x * T, y * T)
	var r := _rng(x, y, 3)
	var south_open := at(x, y + 1) != c and y + 1 < h
	var face_h := T * 0.62 if south_open else 0.0
	draw_rect(Rect2(o, Vector2(T, T - face_h)), top)
	if c == "^" and r.randf() < 0.5:
		var p := o + Vector2(r.randf_range(8, T - 8), r.randf_range(8, T - face_h - 2))
		for k in 3:
			draw_line(p, p + Vector2((k - 1) * 3, -6), Color("#6f8a45"), 1.2, true)
	if south_open:
		var fr := Rect2(o + Vector2(0, T - face_h), Vector2(T, face_h))
		draw_rect(fr, face)
		draw_rect(Rect2(fr.position + Vector2(T * 0.6, 0), Vector2(T * 0.4, face_h)), face_dark)
		if c == "W":
			for j in 2:
				var yy := fr.position.y + j * face_h / 2.0
				draw_line(Vector2(o.x, yy), Vector2(o.x + T, yy), Color(0, 0, 0, 0.35), 1.0)
				var xx := o.x + (T * 0.5 if j % 2 == 0 else T * 0.25)
				draw_line(Vector2(xx, yy), Vector2(xx, yy + face_h / 2.0), Color(0, 0, 0, 0.35), 1.0)
		else:
			for k in 2:
				var cx := o.x + r.randf_range(6, T - 6)
				Ink.line(self, Vector2(cx, fr.position.y + 4), Vector2(cx + r.randf_range(-3, 3), fr.end.y - 3), r, 1.2, Color(0.18, 0.137, 0.094, 0.7))
		draw_line(Vector2(o.x, fr.end.y), Vector2(o.x + T, fr.end.y), Ink.INK, 2.0)
		draw_line(Vector2(o.x, fr.position.y), Vector2(o.x + T, fr.position.y), Color(Ink.INK, 0.6), 1.5)
	# Ink edges where the raised ground meets lower ground.
	if at(x, y - 1) != c and y > 0:
		draw_line(o, o + Vector2(T, 0), Ink.INK, 2.0)
	if at(x - 1, y) != c and x > 0:
		draw_line(o, o + Vector2(0, T), Ink.INK, 2.0)
	if at(x + 1, y) != c and x + 1 < w:
		draw_line(o + Vector2(T, 0), o + Vector2(T, T), Ink.INK, 2.0)
