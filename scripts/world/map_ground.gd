class_name MapGround
extends Node2D
## Draws a map's ground tiles (from the ASCII rows in data/maps.json) in the storybook ink style.
## Trees, bushes and buildings are separate y-sorted Props; this layer is everything flat.

const SOLID := "~^TYBXWsr "
const OUTDOOR_BASE := {
	".": "#a3b86c", ",": "#a3b86c", "\"": "#a3b86c", "=": "#a3b86c", "#": "#a3b86c", ":": "#a3b86c", "w": "#a3b86c",
	"d": "#c8b77e", "~": "#a3b86c", "b": "#a3b86c", "^": "#8fa75c", "T": "#97ae63", "Y": "#97ae63", "B": "#a3b86c",
	"s": "#4b8597", "p": "#4b8597", "q": "#b9ad92", "r": "#b8a27c", "n": "#c4b79a",
}
## Harbour colours: sea from the shallows out to deep water, quay stone, sandstone terrace walls.
const SEA_SHALLOW := Color("#79b2ad")
const SEA_MID := Color("#4f8a9a")
const SEA_DEEP := Color("#2d5873")
const FOAM := Color("#eef1e6")
const QUAY := Color("#bcae90")
const QUAY_DARK := Color("#968a70")
const WALL_STONE := Color("#bba47b")
const WALL_COPING := Color("#ddd0ad")
const MORTAR := Color(0.24, 0.19, 0.13, 0.45)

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
	# 1b. Soft glazes of light and shade over the open ground, so big fields read as painted rather than flat.
	_washes()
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
					# Brush-stroke tufts: a dark stroke with a lit one beside it.
					for i in 2:
						var p := o + Vector2(r.randf_range(6, T - 6), r.randf_range(10, T - 4))
						var tc := Color("#6f8a45") if not dry else Color("#a08c52")
						var lc := Color("#c2c983") if not dry else Color("#ddc995")
						for k in 3:
							var tip := p + Vector2((k - 1) * 3 + r.randf_range(-1, 1), -r.randf_range(4, 9))
							draw_line(p, tip, tc, 1.4, true)
						draw_line(p + Vector2(2, 0), p + Vector2(4, -r.randf_range(3, 6)), lc, 1.1, true)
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
	# 4. Water with an inked shoreline, then bridges / fords on top; the sea over the brook's mouth; piers.
	_water()
	for y in h:
		for x in w:
			if at(x, y) == "b":
				_bridge(x, y)
			elif at(x, y) == "q":
				_quay(x, y, _rng(x, y, 1))
	_sea()
	for y in h:
		for x in w:
			if at(x, y) == "p":
				_pier(x, y)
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
			elif c == "r":
				_retaining(x, y)
			elif c == "n":
				_stairs(x, y)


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


static var _soft: GradientTexture2D


## A white disc that fades to nothing at its rim; tinted and stretched for each glaze.
static func soft_disc() -> GradientTexture2D:
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.width = 64
		_soft.height = 64
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.5, Color(1, 1, 1, 0.6))
		_soft.gradient = g
	return _soft


func _washes() -> void:
	var r := _rng(w, h, 9)
	var tex := soft_disc()
	for i in int(w * h / 4.0):
		var rad := T * r.randf_range(1.6, 4.0)
		var sz := Vector2(rad * r.randf_range(1.6, 2.4), rad * r.randf_range(1.2, 1.8))
		sz = sz.min(Vector2(w * T, h * T))
		# Kept inside the map, so nothing shows past its edge when zoomed out.
		var c := Vector2(r.randf_range(sz.x * 0.5, w * T - sz.x * 0.5), r.randf_range(sz.y * 0.5, h * T - sz.y * 0.5))
		var light := r.randf() < 0.5
		var col := Color(1.0, 0.94, 0.7) if light else Color(0.12, 0.16, 0.06)
		col.a = r.randf_range(0.1, 0.18) if light else r.randf_range(0.07, 0.14)
		draw_texture_rect(tex, Rect2(c - sz * 0.5, sz), false, col)


func _is_sea(x: int, y: int) -> bool:
	var c := at(x, y)
	return c == "s" or c == "p"


## Distance in tiles (1..4) from a sea tile to the nearest ground that isn't sea; 0 for ground.
func _depth(x: int, y: int) -> float:
	if not _is_sea(x, y):
		return 0.0
	for d in range(1, 5):
		for yy in range(y - d, y + d + 1):
			for xx in range(x - d, x + d + 1):
				if (absi(xx - x) == d or absi(yy - y) == d) and xx >= 0 and yy >= 0 and xx < w and yy < h and not _is_sea(xx, yy):
					return float(d)
	return 5.0


func _sea_col(d: float) -> Color:
	if d <= 1.5:
		return SEA_SHALLOW.lerp(SEA_MID, clampf(d - 0.5, 0.0, 1.0))
	return SEA_MID.lerp(SEA_DEEP, clampf((d - 1.5) / 3.0, 0.0, 1.0))


## The sea: shaded by depth with smooth corners (each corner takes the mean depth of the tiles around it), waves,
## a sea wall under the quay, piles under the piers, foam where it meets the shore.
func _sea() -> void:
	var depth := {}
	for y in h:
		for x in w:
			if _is_sea(x, y):
				depth[Vector2i(x, y)] = _depth(x, y)
	if depth.is_empty():
		return
	var corner := func(cx: int, cy: int) -> float:
		var sum := 0.0
		var n := 0
		for v in [Vector2i(cx - 1, cy - 1), Vector2i(cx, cy - 1), Vector2i(cx - 1, cy), Vector2i(cx, cy)]:
			if depth.has(v):
				sum += depth[v]
				n += 1
		return sum / n if n > 0 else 1.0
	for v: Vector2i in depth.keys():
		var o := Vector2(v.x * T, v.y * T)
		var pts := PackedVector2Array([o, o + Vector2(T, 0), o + Vector2(T, T), o + Vector2(0, T)])
		var cols := PackedColorArray([_sea_col(corner.call(v.x, v.y)), _sea_col(corner.call(v.x + 1, v.y)),
			_sea_col(corner.call(v.x + 1, v.y + 1)), _sea_col(corner.call(v.x, v.y + 1))])
		draw_polygon(pts, cols)
	for v: Vector2i in depth.keys():
		var r := _rng(v.x, v.y, 4)
		var o := Vector2(v.x * T, v.y * T)
		var d: float = depth[v]
		# Loose wave crests: a lit stroke over a shadowed one, not on every tile.
		for i in (2 if d > 1.5 else 1):
			if r.randf() < 0.4:
				continue
			var p := o + Vector2(r.randf_range(10, T - 10), r.randf_range(14, T - 2))
			var rad := r.randf_range(9.0, 16.0)
			var a0 := PI * r.randf_range(1.22, 1.32)
			var a1 := PI * r.randf_range(1.68, 1.78)
			draw_arc(p + Vector2(0, 2.5), rad, a0, a1, 7, Color(SEA_DEEP.darkened(0.25), 0.3), 1.6, true)
			draw_arc(p, rad, a0, a1, 7, Color(FOAM, 0.22 + 0.08 * minf(d, 3.0)), 1.5, true)
		if r.randf() < 0.25:
			draw_circle(o + Vector2(r.randf_range(6, T - 6), r.randf_range(6, T - 6)), 1.3, Color(1, 1, 1, 0.55))
	# What stands over the water's north edge: a sea wall, piles, a rocky or sandy shore.
	for v: Vector2i in depth.keys():
		if at(v.x, v.y) == "p":
			continue
		var o := Vector2(v.x * T, v.y * T)
		var r := _rng(v.x, v.y, 5)
		var above := at(v.x, v.y - 1)
		if above == "q":
			_sea_wall(o, r)
		elif above == "p":
			for px: float in [7.0, T - 7.0]:
				draw_rect(Rect2(o + Vector2(px - 3, 0), Vector2(6, T * 0.34)), Ink.WOOD_DARK)
				draw_rect(Rect2(o + Vector2(px - 3, T * 0.34), Vector2(6, 3)), Color(FOAM, 0.7))
		elif v.y > 0 and not _is_sea(v.x, v.y - 1) and above != "~" and above != "^":
			_foam(o, Vector2(1, 0), r)
		var left := at(v.x - 1, v.y)
		if v.x > 0 and not _is_sea(v.x - 1, v.y) and left != "~" and left != "q":
			_foam(o, Vector2(0, 1), r)
		var right := at(v.x + 1, v.y)
		if v.x + 1 < w and not _is_sea(v.x + 1, v.y) and right != "~" and right != "q":
			_foam(o + Vector2(T, 0), Vector2(0, 1), r, -1.0)


func _foam(o: Vector2, along: Vector2, r: RandomNumberGenerator, side := 1.0) -> void:
	var across := Vector2(along.y, along.x) * side
	draw_rect(Rect2(o, along * T + across * 7).abs(), Color(SEA_SHALLOW.lightened(0.25), 0.8))
	var pts := PackedVector2Array()
	for i in 7:
		pts.append(o + along * (T * i / 6.0) + across * (6 + r.randf_range(-2, 3)))
	draw_polyline(pts, FOAM, 2.0, true)


func _sea_wall(o: Vector2, r: RandomNumberGenerator) -> void:
	var fh := T * 0.56
	var face := Color("#958870")
	for j in 2:
		var yy := o.y + j * fh / 2.0
		var off := 0.0 if (j + int(o.x / T)) % 2 == 0 else T * 0.5
		var xs: Array = [o.x - T + off, o.x - T * 0.5 + off, o.x + off, o.x + T * 0.5 + off, o.x + T + off]
		for k in xs.size() - 1:
			var x0 := maxf(float(xs[k]), o.x)
			var x1 := minf(float(xs[k + 1]), o.x + T)
			if x1 - x0 < 1:
				continue
			draw_rect(Rect2(x0, yy, x1 - x0, fh / 2.0), face.lightened(r.randf_range(-0.1, 0.06)).darkened(0.08 * j))
			if x0 > o.x + 0.5:
				draw_line(Vector2(x0, yy), Vector2(x0, yy + fh / 2.0), Color(0.2, 0.16, 0.1, 0.6), 1.2)
		draw_line(Vector2(o.x, yy), Vector2(o.x + T, yy), Color(0.2, 0.16, 0.1, 0.6), 1.2)
	draw_rect(Rect2(o, Vector2(T, 4)), Color(0, 0, 0, 0.28))
	draw_rect(Rect2(o + Vector2(0, fh - 7), Vector2(T, 7)), Color("#3f5a3a", 0.8))
	draw_line(o + Vector2(0, fh), o + Vector2(T, fh), Ink.INK, 1.6)
	_foam(o + Vector2(0, fh - 2), Vector2(1, 0), r)


func _quay(x: int, y: int, r: RandomNumberGenerator) -> void:
	var o := Vector2(x * T, y * T)
	draw_rect(Rect2(o, Vector2(T, T)), QUAY)
	# Two courses of big flagstones, joints staggered from row to row.
	for j in 2:
		var yy := o.y + j * T / 2.0
		var off := (T * 0.33) if (y * 2 + j) % 2 == 1 else 0.0
		var xs: Array = [o.x - off, o.x - off + T * 0.62, o.x - off + T, o.x - off + T * 1.62]
		for k in xs.size() - 1:
			var x0 := maxf(float(xs[k]), o.x)
			var x1 := minf(float(xs[k + 1]), o.x + T)
			if x1 - x0 < 2:
				continue
			draw_rect(Rect2(x0 + 1, yy + 1, x1 - x0 - 2, T / 2.0 - 2), QUAY.lightened(r.randf_range(-0.07, 0.06)))
			if x0 > o.x + 0.5:
				draw_line(Vector2(x0, yy), Vector2(x0, yy + T / 2.0), MORTAR, 1.0)
		draw_line(Vector2(o.x, yy), Vector2(o.x + T, yy), MORTAR, 1.0)
	if r.randf() < 0.3:
		draw_line(o + Vector2(r.randf_range(6, 20), r.randf_range(6, 40)), o + Vector2(r.randf_range(24, 42), r.randf_range(6, 40)), Color(0.24, 0.19, 0.13, 0.25), 1.0)
	# Coping along an edge over water, and an inked kerb where the quay meets softer ground.
	for e in [[Vector2i(0, -1), Rect2(0, 0, T, 6)], [Vector2i(0, 1), Rect2(0, T - 6, T, 6)], [Vector2i(-1, 0), Rect2(0, 0, 6, T)],
			[Vector2i(1, 0), Rect2(T - 6, 0, 6, T)]]:
		var d: Vector2i = e[0]
		var n := at(x + d.x, y + d.y)
		var rr: Rect2 = e[1]
		if n == "s" or n == "~":
			draw_rect(Rect2(o + rr.position, rr.size), WALL_COPING)
		if n != "q" and n != "r" and n != "n" and n != "p" and n != " ":
			var a := o + Vector2(maxf(d.x, 0) * T, maxf(d.y, 0) * T)
			var b := a + (Vector2(0, T) if d.x != 0 else Vector2(T, 0))
			draw_line(a, b, Ink.INK, 1.8)


func _pier(x: int, y: int) -> void:
	var o := Vector2(x * T, y * T)
	var deck := Color("#a07a4c")
	draw_rect(Rect2(o, Vector2(T, T)), deck)
	var r := _rng(x, y, 6)
	for i in 6:
		var yy := o.y + i * T / 6.0
		draw_rect(Rect2(o.x, yy + 1, T, T / 6.0 - 2), deck.lightened(r.randf_range(-0.1, 0.06)))
		draw_line(Vector2(o.x, yy), Vector2(o.x + T, yy), Color("#5c4128"), 1.2)
	if at(x - 1, y) != "p":
		draw_rect(Rect2(o, Vector2(5, T)), Ink.WOOD_DARK)
		draw_line(o, o + Vector2(0, T), Ink.INK, 1.8)
		if y % 2 == 0:
			draw_circle(o + Vector2(3, 4), 4, Ink.WOOD_DARK)
	if at(x + 1, y) != "p":
		draw_rect(Rect2(o + Vector2(T - 5, 0), Vector2(5, T)), Ink.WOOD_DARK)
		draw_line(o + Vector2(T, 0), o + Vector2(T, T), Ink.INK, 1.8)
		if y % 2 == 0:
			draw_circle(o + Vector2(T - 3, 4), 4, Ink.WOOD_DARK)
	if at(x, y + 1) != "p" and at(x, y + 1) != "q":
		draw_line(o + Vector2(0, T), o + Vector2(T, T), Ink.INK, 2.0)


## A terrace wall of dressed sandstone: a capstone course on the top row, ashlar below, inked ends.
func _retaining(x: int, y: int) -> void:
	var o := Vector2(x * T, y * T)
	var top := at(x, y - 1) != "r"
	var bottom := at(x, y + 1) != "r"
	var y0 := o.y
	if top:
		draw_rect(Rect2(o, Vector2(T, T * 0.22)), WALL_COPING)
		draw_line(o, o + Vector2(T, 0), Ink.INK, 2.0)
		y0 = o.y + T * 0.22
		draw_line(Vector2(o.x, y0), Vector2(o.x + T, y0), Color(Ink.INK, 0.7), 1.6)
	draw_rect(Rect2(o.x, y0, T, o.y + T - y0), WALL_STONE.darkened(0.06 if not top else 0.0))
	var ch := T * 0.26
	var row0 := int(floor(y0 / ch))
	var row1 := int(ceil((o.y + T) / ch))
	for j in range(row0, row1):
		var cy0 := maxf(j * ch, y0)
		var cy1 := minf((j + 1) * ch, o.y + T)
		if cy1 - cy0 < 1:
			continue
		var bw := T * 0.55
		var off := bw * 0.5 if j % 2 == 1 else 0.0
		var k0 := int(floor((o.x - off) / bw))
		var k1 := int(ceil((o.x + T - off) / bw))
		for k in range(k0, k1):
			var bx0 := maxf(k * bw + off, o.x)
			var bx1 := minf((k + 1) * bw + off, o.x + T)
			var rb := _rng(k, j, 7)
			draw_rect(Rect2(bx0, cy0 + 1, bx1 - bx0, cy1 - cy0 - 1), WALL_STONE.lightened(rb.randf_range(-0.09, 0.07)))
			if k * bw + off >= o.x and k * bw + off < o.x + T:
				draw_line(Vector2(k * bw + off, cy0), Vector2(k * bw + off, cy1), MORTAR, 1.0)
		draw_line(Vector2(o.x, cy0), Vector2(o.x + T, cy0), MORTAR, 1.0)
	var r := _rng(x, y, 8)
	if top and r.randf() < 0.35:
		# Ivy spilling over the capstones.
		for i in 4:
			var p := o + Vector2(r.randf_range(4, T - 4), y0 + r.randf_range(0, T * 0.5))
			draw_circle(p, r.randf_range(3.5, 6.5), Color("#4d6532").lightened(r.randf_range(-0.05, 0.1)))
	if bottom:
		draw_rect(Rect2(o.x, o.y + T - 5, T, 5), Color(0.15, 0.12, 0.08, 0.35))
		draw_line(o + Vector2(0, T), o + Vector2(T, T), Ink.INK, 2.0)
		# Shade cast on the ground below.
		if y + 1 < h:
			var s0 := Color(0.1, 0.08, 0.04, 0.24)
			var s1 := Color(0.1, 0.08, 0.04, 0.0)
			draw_polygon(PackedVector2Array([o + Vector2(0, T), o + Vector2(T, T), o + Vector2(T, T * 1.4), o + Vector2(0, T * 1.4)]),
				PackedColorArray([s0, s0, s1, s1]))
	for side: int in [-1, 1]:
		var n := at(x + side, y)
		if n != "r":
			var ex := o.x + (0.0 if side < 0 else float(T))
			draw_line(Vector2(ex, o.y), Vector2(ex, o.y + T), Ink.INK, 2.0)


## Stone steps going down to the south, with cheeks where they meet a wall.
func _stairs(x: int, y: int) -> void:
	var o := Vector2(x * T, y * T)
	var n := 4
	var top := at(x, y - 1) != "n"
	for i in n:
		var yy := o.y + i * T / float(n)
		var shade := 0.04 * (i + (0 if top else n))
		draw_rect(Rect2(o.x, yy, T, T / float(n)), Color("#d3c7a8").darkened(shade))
		draw_rect(Rect2(o.x, yy + T / float(n) * 0.62, T, T / float(n) * 0.38), Color("#9a8d72").darkened(shade))
		draw_line(Vector2(o.x, yy + T / float(n)), Vector2(o.x + T, yy + T / float(n)), Color(Ink.INK, 0.55), 1.2)
	if top:
		draw_line(o, o + Vector2(T, 0), Ink.INK, 1.6)
	for side: int in [-1, 1]:
		if at(x + side, y) == "r":
			var ex := o.x + (0.0 if side < 0 else T - 7.0)
			draw_rect(Rect2(ex, o.y, 7, T), WALL_COPING.darkened(0.08))
			draw_line(Vector2(ex + (7.0 if side < 0 else 0.0), o.y), Vector2(ex + (7.0 if side < 0 else 0.0), o.y + T), Ink.INK, 1.6)
