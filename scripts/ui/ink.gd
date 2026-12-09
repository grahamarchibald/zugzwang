class_name Ink
extends RefCounted
## Hand-inked drawing kit: wobbly outlines, washes and stock scenery pieces (clouds, hills, cliffs, trees, towers,
## houses, rocks). Every function takes a CanvasItem and draws in its local space, so it works from any _draw().
## Colours follow the storybook palette (parchment, ink, terracotta roofs, pale stone, muted teal sky).

const INK := Color("#2e2318")
const INK_SOFT := Color(0.18, 0.137, 0.094, 0.55)
const PAPER := Color("#efe2c2")
const ROOF := Color("#c4602f")
const ROOF_DARK := Color("#94401f")
const STONE := Color("#ddd4bd")
const STONE_SHADE := Color("#b6aa8e")
const STONE_DARK := Color("#8d816a")
const PLASTER := Color("#ecdfc0")
const WOOD := Color("#6b4a2a")
const WOOD_DARK := Color("#47301b")
const LEAF := Color("#768f47")
const LEAF_LIGHT := Color("#97ad5e")
const LEAF_DARK := Color("#4d6532")
const CYPRESS := Color("#57703a")
const GRASS := Color("#a3b86c")
const GRASS_DARK := Color("#7f9850")
const SKY_TOP := Color("#86afbb")
const SKY_LOW := Color("#ebe4cc")
const CLOUD := Color("#f7f2e3")
const CLOUD_SHADE := Color("#d9dccf")
const WATER := Color("#6f9fb0")
const WATER_DARK := Color("#4f7f93")
const WHEAT := Color("#d9b86a")
const WHEAT_DARK := Color("#b8933f")
const DIRT := Color("#c9a874")
const WINDOW := Color("#3a2c22")
const GLOW := Color("#f5c76a")


# --------------------------------------------------------------------------- primitives

## Subdivides the outline and jitters the new points so straight edges look hand drawn.
static func wobble(points: PackedVector2Array, amp: float, rng: RandomNumberGenerator, closed := true, step := 16.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	if n < 2:
		return points
	var segs := n if closed else n - 1
	for i in segs:
		var a := points[i]
		var b := points[(i + 1) % n]
		var count := maxi(1, int(a.distance_to(b) / step))
		for k in count:
			var p := a.lerp(b, float(k) / count)
			if k > 0:
				p += Vector2(rng.randf_range(-amp, amp), rng.randf_range(-amp, amp))
			out.append(p)
	if not closed:
		out.append(points[n - 1])
	return out


## Filled polygon with an ink outline.
static func shape(ci: CanvasItem, pts: PackedVector2Array, fill: Color, width := 2.0, ink := INK) -> void:
	if pts.size() < 3:
		return
	if fill.a > 0.0:
		if Geometry2D.triangulate_polygon(pts).is_empty():
			ci.draw_colored_polygon(Geometry2D.convex_hull(pts), fill)
		else:
			ci.draw_colored_polygon(pts, fill)
	if width > 0.0:
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, ink, width, true)


static func line(ci: CanvasItem, a: Vector2, b: Vector2, rng: RandomNumberGenerator, width := 1.5, col := INK, amp := 1.2) -> void:
	ci.draw_polyline(wobble(PackedVector2Array([a, b]), amp, rng, false, 10.0), col, width, true)


static func rect_pts(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func ellipse_pts(c: Vector2, rx: float, ry: float, n := 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## Circles drawn as one inked blob: all outlines first (slightly larger), then all fills, so inner edges vanish.
static func blob(ci: CanvasItem, circles: Array, fill: Color, width := 2.0) -> void:
	for c in circles:
		ci.draw_circle(c[0], c[1] + width, INK)
	for c in circles:
		ci.draw_circle(c[0], c[1], fill)


## Vertical sky wash from top colour to horizon colour.
static func sky(ci: CanvasItem, r: Rect2, top := SKY_TOP, low := SKY_LOW) -> void:
	ci.draw_polygon(rect_pts(r), PackedColorArray([top, top, low, low]))


## Short parallel diagonal strokes inside a rect (shading).
static func hatch(ci: CanvasItem, r: Rect2, spacing: float, rng: RandomNumberGenerator, col := INK_SOFT, width := 1.0) -> void:
	var x := r.position.x
	while x < r.end.x:
		var ln := minf(r.size.y, rng.randf_range(0.5, 1.0) * r.size.y)
		var y0 := r.position.y + rng.randf_range(0.0, r.size.y - ln)
		ci.draw_line(Vector2(x, y0 + ln), Vector2(minf(x + ln * 0.5, r.end.x), y0), col, width, true)
		x += spacing


# --------------------------------------------------------------------------- scenery pieces (side view)

## A cumulus cloud with a flat base: the top edge is the envelope of a few bumps, inked; the base is shaded.
static func cloud(ci: CanvasItem, c: Vector2, w: float, rng: RandomNumberGenerator) -> void:
	var bumps: Array = []
	var n := 3 + rng.randi() % 3
	for i in n:
		var t := (i + 0.5) / n
		var r := w * rng.randf_range(0.16, 0.24) * (1.15 - absf(t - 0.5))
		bumps.append(Vector2((t - 0.5) * w * 0.75, r))
	var top := PackedVector2Array()
	var x := -w * 0.5
	while x <= w * 0.5:
		var y := 0.0
		for b in bumps:
			var dx: float = x - b.x
			var r: float = b.y
			if absf(dx) < r:
				y = minf(y, -sqrt(r * r - dx * dx) * 0.9)
		var edge := minf(1.0, (w * 0.5 - absf(x)) / (w * 0.08))
		top.append(c + Vector2(x, minf(y, -6.0 * edge)))
		x += 6.0
	var pts := top.duplicate()
	pts.append(c + Vector2(w * 0.5, 0))
	pts.append(c + Vector2(-w * 0.5, 0))
	ci.draw_colored_polygon(pts, CLOUD)
	ci.draw_polyline(top, INK, 1.4, true)
	ci.draw_rect(Rect2(c.x - w * 0.46, c.y - 7, w * 0.92, 7), CLOUD_SHADE)
	ci.draw_line(c + Vector2(-w * 0.5, 0), c + Vector2(w * 0.5, 0), INK_SOFT, 1.0, true)
	# A few interior bump lines.
	for b in bumps.slice(1):
		var bc: Vector2 = c + Vector2(b.x - b.y * 0.6, -b.y * 0.25)
		ci.draw_arc(bc, b.y * 0.45, PI * 1.05, PI * 1.6, 8, INK_SOFT, 1.0, true)


## A hill or ridge silhouette across the whole width.
static func ridge(ci: CanvasItem, width: float, base_y: float, bottom: float, amp: float, col: Color, rng: RandomNumberGenerator, line_w := 1.5) -> void:
	var pts := PackedVector2Array()
	var x := -20.0
	var phase := rng.randf() * TAU
	var freq := rng.randf_range(0.004, 0.009)
	while x <= width + 40.0:
		var y := base_y - amp * (0.5 + 0.5 * sin(x * freq + phase)) - rng.randf_range(0, amp * 0.15)
		pts.append(Vector2(x, y))
		x += 40.0
	pts.append(Vector2(width + 40.0, bottom))
	pts.append(Vector2(-20.0, bottom))
	shape(ci, pts, col, line_w)


## A pale stone cliff face with cracks and shading.
static func cliff(ci: CanvasItem, r: Rect2, rng: RandomNumberGenerator, col := STONE) -> void:
	var top := PackedVector2Array()
	var x := r.position.x
	while x <= r.end.x:
		top.append(Vector2(x, r.position.y + rng.randf_range(0, r.size.y * 0.06)))
		x += 30.0
	top.append(Vector2(r.end.x, r.position.y))
	var pts := top.duplicate()
	pts.append(Vector2(r.end.x, r.end.y))
	pts.append(Vector2(r.position.x, r.end.y))
	shape(ci, pts, col, 0.0)
	# Wash: darker toward the foot of the cliff.
	ci.draw_polygon(rect_pts(Rect2(r.position.x, r.position.y + r.size.y * 0.35, r.size.x, r.size.y * 0.65)),
		PackedColorArray([Color(STONE_SHADE, 0.0), Color(STONE_SHADE, 0.0), Color(STONE_DARK, 0.45), Color(STONE_DARK, 0.45)]))
	var bx := r.position.x + rng.randf_range(20, 60)
	while bx < r.end.x - 10:
		var bw := rng.randf_range(10, 26)
		ci.draw_rect(Rect2(bx, r.position.y + 12, bw, r.size.y - 12), Color(STONE_SHADE, 0.45))
		var y := r.position.y + rng.randf_range(10, 40)
		while y < r.end.y - 10:
			var seg := rng.randf_range(14, 40)
			line(ci, Vector2(bx + rng.randf_range(-2, 2), y), Vector2(bx + rng.randf_range(-3, 3), minf(y + seg, r.end.y)), rng, 1.3)
			y += seg + rng.randf_range(8, 24)
		bx += rng.randf_range(50, 110)
	# Ledges with shrubs.
	for i in int(r.size.x / 70):
		var lx := rng.randf_range(r.position.x, r.end.x - 40)
		var ly := rng.randf_range(r.position.y + 30, r.end.y - 20)
		line(ci, Vector2(lx, ly), Vector2(lx + rng.randf_range(20, 60), ly + rng.randf_range(-3, 3)), rng, 1.2)
		if rng.randf() < 0.6:
			var sc := Vector2(lx + rng.randf_range(4, 20), ly - 4)
			blob(ci, [[sc, rng.randf_range(5, 9)], [sc + Vector2(7, 2), rng.randf_range(4, 7)]], LEAF, 1.2)
	# Grass cap along the top edge, then the outline over everything.
	var cap := top.duplicate()
	for i in range(top.size() - 1, -1, -1):
		cap.append(top[i] + Vector2(rng.randf_range(-2, 2), rng.randf_range(8, 18)))
	shape(ci, cap, GRASS, 0.0)
	for i in range(0, top.size(), 2):
		ci.draw_line(top[i] + Vector2(0, 10), top[i] + Vector2(rng.randf_range(-3, 3), rng.randf_range(20, 34)), Color(LEAF_DARK, 0.7), 1.2, true)
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, INK, 2.0, true)


static func tree_round(ci: CanvasItem, base: Vector2, h: float, rng: RandomNumberGenerator, col := LEAF) -> void:
	var trunk_w := h * 0.09
	shape(ci, PackedVector2Array([base + Vector2(-trunk_w, 0), base + Vector2(-trunk_w * 0.6, -h * 0.5),
		base + Vector2(trunk_w * 0.6, -h * 0.5), base + Vector2(trunk_w, 0)]), WOOD, 1.5)
	var circles: Array = []
	var c := base + Vector2(0, -h * 0.62)
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf() * 0.5
		circles.append([c + Vector2(cos(a) * h * 0.2, sin(a) * h * 0.14), h * rng.randf_range(0.17, 0.23)])
	circles.append([c, h * 0.24])
	blob(ci, circles, col, 1.8)
	# Shade low right, light high left, leaf ticks.
	ci.draw_circle(c + Vector2(h * 0.1, h * 0.1), h * 0.16, Color(LEAF_DARK, 0.45))
	ci.draw_circle(c + Vector2(-h * 0.1, -h * 0.1), h * 0.1, Color(LEAF_LIGHT, 0.6))
	for i in 7:
		var p := c + Vector2(rng.randf_range(-h * 0.25, h * 0.25), rng.randf_range(-h * 0.2, h * 0.2))
		ci.draw_arc(p, 4, 0.2, 2.6, 5, INK_SOFT, 1.0, true)


static func cypress(ci: CanvasItem, base: Vector2, h: float, rng: RandomNumberGenerator, col := CYPRESS) -> void:
	var w := h * 0.16
	var pts := PackedVector2Array()
	var n := 18
	for i in n + 1:
		var t := float(i) / n
		var half := w * sin(t * PI) * (0.6 + 0.4 * t)
		pts.append(base + Vector2(-half + rng.randf_range(-1.5, 1.5), -h + t * h))
	for i in range(n, -1, -1):
		var t := float(i) / n
		var half := w * sin(t * PI) * (0.6 + 0.4 * t)
		pts.append(base + Vector2(half + rng.randf_range(-1.5, 1.5), -h + t * h))
	shape(ci, pts, col, 1.8)
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(0, -h * 0.9), base + Vector2(w * 0.7, -h * 0.35),
		base + Vector2(w * 0.3, -h * 0.08)]), Color(LEAF_DARK, 0.45))
	for i in 6:
		var y := base.y - h * rng.randf_range(0.15, 0.85)
		ci.draw_arc(Vector2(base.x + rng.randf_range(-w * 0.4, w * 0.4), y), 4, 0.3, 2.8, 5, INK_SOFT, 1.0, true)


## A round stone tower with a conical terracotta roof. `base` is the bottom centre.
static func tower(ci: CanvasItem, base: Vector2, w: float, h: float, rng: RandomNumberGenerator, roof_h := -1.0, lit := false) -> void:
	if roof_h < 0:
		roof_h = w * 1.25
	var body := Rect2(base.x - w * 0.5, base.y - h, w, h)
	shape(ci, wobble(rect_pts(body), 1.0, rng), STONE, 2.0)
	ci.draw_rect(Rect2(body.end.x - w * 0.3, body.position.y + 2, w * 0.28, h - 4), Color(STONE_SHADE, 0.6))
	# Stones.
	for i in int(h / 14):
		var sx := rng.randf_range(body.position.x + 4, body.end.x - 12)
		var sy := rng.randf_range(body.position.y + 6, body.end.y - 6)
		ci.draw_line(Vector2(sx, sy), Vector2(sx + rng.randf_range(5, 10), sy), INK_SOFT, 1.0, true)
	# Windows.
	var wy := body.position.y + h * 0.18
	while wy < body.end.y - h * 0.2:
		_window(ci, Vector2(base.x + rng.randf_range(-w * 0.15, w * 0.1), wy), w * 0.13, lit)
		wy += rng.randf_range(h * 0.22, h * 0.32)
	# Eave + cone roof.
	var eave := Rect2(body.position.x - w * 0.12, body.position.y - 6, w * 1.24, 8)
	shape(ci, rect_pts(eave), STONE_SHADE, 1.5)
	var roof := PackedVector2Array([Vector2(eave.position.x - 2, eave.position.y + 2), Vector2(base.x, eave.position.y - roof_h),
		Vector2(eave.end.x + 2, eave.position.y + 2)])
	shape(ci, roof, ROOF, 2.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(base.x, eave.position.y - roof_h), Vector2(eave.end.x + 2, eave.position.y + 2),
		Vector2(base.x + w * 0.2, eave.position.y + 2)]), Color(ROOF_DARK, 0.55))
	for i in 5:
		var t := (i + 1) / 6.0
		var x := lerpf(eave.position.x, eave.end.x, t)
		ci.draw_line(Vector2(base.x, eave.position.y - roof_h + 6), Vector2(x, eave.position.y + 1), INK_SOFT, 1.0, true)
	# Finial + pennant.
	var tip := Vector2(base.x, eave.position.y - roof_h)
	ci.draw_line(tip, tip + Vector2(0, -14), INK, 1.5, true)
	shape(ci, PackedVector2Array([tip + Vector2(0, -14), tip + Vector2(12, -11), tip + Vector2(0, -8)]), Color("#6d8fa0"), 1.0)


static func _window(ci: CanvasItem, c: Vector2, w: float, lit: bool) -> void:
	var r := Rect2(c.x - w * 0.5, c.y, w, w * 1.5)
	ci.draw_rect(r, GLOW if lit else WINDOW)
	ci.draw_circle(Vector2(c.x, c.y), w * 0.5, GLOW if lit else WINDOW)
	ci.draw_arc(Vector2(c.x, c.y), w * 0.5 + 1, PI, TAU, 8, INK, 1.2, true)
	ci.draw_rect(r.grow(1), INK, false, 1.2)


## A half-timbered house with a terracotta roof. `base` is the bottom centre.
static func house(ci: CanvasItem, base: Vector2, w: float, h: float, rng: RandomNumberGenerator, lit := false, roof_col := ROOF) -> void:
	var wall := Rect2(base.x - w * 0.5, base.y - h, w, h)
	shape(ci, wobble(rect_pts(wall), 0.8, rng), PLASTER, 2.0)
	ci.draw_rect(Rect2(wall.end.x - w * 0.22, wall.position.y + 2, w * 0.2, h - 4), Color(STONE_SHADE, 0.45))
	# Timber frame.
	ci.draw_line(wall.position + Vector2(0, h * 0.45), Vector2(wall.end.x, wall.position.y + h * 0.45), WOOD_DARK, 2.0, true)
	for i in 3:
		var x := wall.position.x + w * (0.25 + 0.25 * i)
		ci.draw_line(Vector2(x, wall.position.y), Vector2(x, wall.position.y + h * 0.45), WOOD_DARK, 2.0, true)
	ci.draw_line(wall.position, wall.position + Vector2(w * 0.25, h * 0.45), WOOD_DARK, 1.5, true)
	ci.draw_line(Vector2(wall.end.x, wall.position.y), Vector2(wall.end.x - w * 0.25, wall.position.y + h * 0.45), WOOD_DARK, 1.5, true)
	# Door and windows.
	var door := Rect2(base.x - w * 0.1 + rng.randf_range(-w * 0.15, w * 0.15), base.y - h * 0.4, w * 0.18, h * 0.4)
	shape(ci, rect_pts(door), WOOD, 1.5)
	_window(ci, Vector2(wall.position.x + w * 0.16, wall.position.y + h * 0.58), w * 0.1, lit)
	_window(ci, Vector2(wall.end.x - w * 0.16, wall.position.y + h * 0.58), w * 0.1, lit)
	# Roof.
	var rh := h * rng.randf_range(0.65, 0.9)
	var roof := PackedVector2Array([Vector2(wall.position.x - w * 0.1, wall.position.y + 3), Vector2(wall.position.x + w * 0.12, wall.position.y - rh),
		Vector2(wall.end.x - w * 0.12, wall.position.y - rh), Vector2(wall.end.x + w * 0.1, wall.position.y + 3)])
	shape(ci, wobble(roof, 0.8, rng), roof_col, 2.0)
	for i in 4:
		var y := wall.position.y - rh * (i + 1) / 5.0
		var inset := w * 0.12 * (i + 1) / 5.0
		ci.draw_line(Vector2(wall.position.x - w * 0.1 + inset + 4, y), Vector2(wall.end.x + w * 0.1 - inset - 4, y), INK_SOFT, 1.0, true)
	# Chimney.
	var cx := wall.end.x - w * 0.3
	shape(ci, rect_pts(Rect2(cx, wall.position.y - rh - 4, w * 0.1, rh * 0.5)), STONE_SHADE, 1.5)


static func rock(ci: CanvasItem, c: Vector2, r: float, rng: RandomNumberGenerator, col := STONE_SHADE) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var a := PI + PI * i / 8.0
		pts.append(c + Vector2(cos(a) * r * rng.randf_range(0.85, 1.1), sin(a) * r * 0.7 * rng.randf_range(0.8, 1.1)))
	shape(ci, pts, col, 1.6)
	ci.draw_line(c + Vector2(-r * 0.3, -r * 0.4), c + Vector2(r * 0.1, -r * 0.5), Color(1, 1, 1, 0.35), 2.0, true)


static func tufts(ci: CanvasItem, r: Rect2, count: int, rng: RandomNumberGenerator, col := GRASS_DARK) -> void:
	for i in count:
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		for k in 3:
			ci.draw_line(p, p + Vector2((k - 1) * 3 + rng.randf_range(-1, 1), -rng.randf_range(5, 9)), col, 1.2, true)


static func fence(ci: CanvasItem, a: Vector2, b: Vector2, rng: RandomNumberGenerator) -> void:
	var n := maxi(2, int(a.distance_to(b) / 26))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		shape(ci, rect_pts(Rect2(p.x - 2, p.y - 18, 4, 18)), WOOD, 1.0)
	line(ci, a + Vector2(0, -14), b + Vector2(0, -14), rng, 2.0, WOOD_DARK)
	line(ci, a + Vector2(0, -7), b + Vector2(0, -7), rng, 2.0, WOOD_DARK)


static func glow(ci: CanvasItem, c: Vector2, r: float, col := GLOW) -> void:
	for i in 6:
		var t := 1.0 - i / 6.0
		ci.draw_circle(c, r * t, Color(col, 0.08 + 0.05 * i))


static func lantern(ci: CanvasItem, c: Vector2, col := GLOW) -> void:
	glow(ci, c, 34, col)
	shape(ci, rect_pts(Rect2(c.x - 5, c.y - 7, 10, 14)), col, 1.4)
	ci.draw_line(c + Vector2(-6, -8), c + Vector2(6, -8), INK, 2.0)
	ci.draw_line(c + Vector2(0, -8), c + Vector2(0, -16), INK, 1.2)


## A broken stone column.
static func column(ci: CanvasItem, base: Vector2, w: float, h: float, rng: RandomNumberGenerator, broken := true) -> void:
	var top_l := base.y - h + (rng.randf_range(0, h * 0.15) if broken else 0.0)
	var top_r := base.y - h + (rng.randf_range(0, h * 0.25) if broken else 0.0)
	var pts := PackedVector2Array([Vector2(base.x - w * 0.5, base.y), Vector2(base.x - w * 0.5, top_l),
		Vector2(base.x - w * 0.1, top_l - 4), Vector2(base.x + w * 0.15, top_r + 5), Vector2(base.x + w * 0.5, top_r), Vector2(base.x + w * 0.5, base.y)])
	shape(ci, pts, STONE, 2.0)
	ci.draw_rect(Rect2(base.x + w * 0.15, maxf(top_l, top_r) + 6, w * 0.3, base.y - maxf(top_l, top_r) - 6), Color(STONE_SHADE, 0.55))
	for i in 3:
		var x := base.x - w * 0.25 + w * 0.25 * i
		ci.draw_line(Vector2(x, maxf(top_l, top_r) + 8), Vector2(x, base.y - 6), INK_SOFT, 1.0, true)
	shape(ci, rect_pts(Rect2(base.x - w * 0.65, base.y - 8, w * 1.3, 8)), STONE_SHADE, 1.5)


## A round stone arch (ruin or crypt doorway). `base` is the bottom centre.
static func arch(ci: CanvasItem, base: Vector2, w: float, h: float, col := STONE, inner := Color("#2a2420")) -> void:
	var pts := PackedVector2Array()
	pts.append(base + Vector2(-w * 0.5, 0))
	pts.append(base + Vector2(-w * 0.5, -h + w * 0.5))
	for i in 13:
		var a := PI + PI * i / 12.0
		pts.append(base + Vector2(0, -h + w * 0.5) + Vector2(cos(a), sin(a)) * w * 0.5)
	pts.append(base + Vector2(w * 0.5, 0))
	shape(ci, pts, col, 2.0)
	var ip := PackedVector2Array()
	var iw := w * 0.62
	ip.append(base + Vector2(-iw * 0.5, 0))
	for i in 13:
		var a := PI + PI * i / 12.0
		ip.append(base + Vector2(0, -h + w * 0.5) + Vector2(cos(a), sin(a)) * iw * 0.5)
	ip.append(base + Vector2(iw * 0.5, 0))
	shape(ci, ip, inner, 1.5)
