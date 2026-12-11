class_name Prop
extends Node2D
## A y-sorted overworld object drawn in 3/4 view. Origin = bottom centre of its footprint.
## kind: tree, cypress, bush, deadtree, rock, house, hall, barn, mill, chapel, warehouse, windmill, tower, lighthouse,
## well, casks, crates, wagon, tent, campfire, logs, lantern, sign, banner, haystack, scarecrow, stall, fence, cave_mouth,
## column, arch, stairs, statue, candles, sarcophagus, iron_door, ship, boat, bollard, nets, gulls (drawn above everything).
## Buildings take "roof" (a colour: warm terracotta or blue slate), "lit" and "sign".

## Footprint size in tiles for kinds that block movement (others are walkable decoration).
const BLOCKING := {"tree": [1, 1], "cypress": [1, 1], "bush": [1, 1], "deadtree": [1, 1], "rock": [1, 1], "well": [1, 1],
	"casks": [1, 1], "crates": [1, 1], "wagon": [2, 1], "tent": [2, 1], "campfire": [1, 1], "logs": [1, 1], "haystack": [1, 1],
	"stall": [2, 1], "column": [1, 1], "statue": [1, 1], "sarcophagus": [2, 1], "scarecrow": [1, 1]}
const BUILDINGS := ["house", "hall", "barn", "mill", "chapel", "warehouse", "windmill", "tower", "lighthouse", "iron_door"]
const ANIMATED := ["windmill", "mill", "campfire", "candles", "lighthouse", "ship", "boat", "gulls"]

var kind := "tree"
var data: Dictionary = {}
var T := 48
var fw := 1
var fh := 1
var _angle := 0.0
var _seed := 0


func _init(p_kind: String, p_data: Dictionary, tile: int) -> void:
	kind = p_kind
	data = p_data
	T = tile
	fw = int(p_data.get("w", BLOCKING.get(kind, [1, 1])[0]))
	fh = int(p_data.get("h", BLOCKING.get(kind, [1, 1])[1]))
	var at: Array = p_data.get("at", [0, 0])
	_seed = int(at[0]) * 7919 + int(at[1]) * 104729 + kind.hash()
	set_process(kind in ANIMATED)
	if kind == "gulls":
		z_index = 10


## Tiles this prop blocks, as Rect2i in tile coordinates (empty if walkable).
func blocked_rect() -> Rect2i:
	var d := data.duplicate()
	d["kind"] = kind
	return footprint(d)


## Tiles a prop entry from maps.json blocks (empty Rect2i if it is walkable decoration).
static func footprint(p: Dictionary) -> Rect2i:
	var k: String = p.get("kind", "")
	if not (k in BUILDINGS or BLOCKING.has(k)):
		return Rect2i()
	var at: Array = p.get("at", [0, 0])
	var size: Array = BLOCKING.get(k, [1, 1])
	return Rect2i(int(at[0]), int(at[1]), int(p.get("w", size[0])), int(p.get("h", size[1])))


func _process(delta: float) -> void:
	var speed := 6.0
	match kind:
		"windmill", "mill":
			speed = 0.6
		"ship", "boat", "lighthouse":
			speed = 1.4
		"gulls":
			speed = 0.5
	_angle += delta * speed
	queue_redraw()


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = _seed
	return r


func _draw() -> void:
	var r := _rng()
	var W := fw * T
	match kind:
		"tree":
			_shadow(T * 0.5)
			Ink.tree_round(self, Vector2(0, -2), T * 2.1, r, Ink.LEAF.lerp(Ink.LEAF_DARK, r.randf() * 0.4))
		"cypress":
			_shadow(T * 0.35)
			Ink.cypress(self, Vector2(0, -2), T * 2.4, r)
		"bush":
			_shadow(T * 0.4)
			Ink.blob(self, [[Vector2(-10, -14), 13.0], [Vector2(9, -15), 12.0], [Vector2(0, -22), 13.0]], Ink.LEAF.darkened(0.05), 1.6)
			draw_circle(Vector2(5, -12), 6, Color(Ink.LEAF_DARK, 0.5))
		"deadtree":
			_shadow(T * 0.3)
			_deadtree(r)
		"rock":
			Ink.rock(self, Vector2(0, -6), T * 0.42, r)
		"house", "hall", "barn", "mill", "chapel", "warehouse":
			_building(W, r)
		"lighthouse":
			_lighthouse(W, r)
		"ship":
			_ship(W, r)
		"boat":
			_boat()
		"bollard":
			_shadow(8)
			Ink.shape(self, Ink.rect_pts(Rect2(-5, -20, 10, 18)), Color("#3c3a3e"), 1.4)
			draw_set_transform(Vector2(0, -20), 0, Vector2(1, 0.45))
			draw_circle(Vector2.ZERO, 7.5, Ink.INK)
			draw_circle(Vector2.ZERO, 6, Color("#55525a"))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			draw_arc(Vector2(0, -8), 8, 0.2, PI - 0.2, 8, Color("#c9a96a"), 2.5, true)
		"nets":
			_nets(r)
		"gulls":
			for i in 3:
				var a := _angle * (1.0 + i * 0.17) + i * 2.1
				var c := Vector2(cos(a) * T * (2.2 + i * 0.6), -T * 3.0 + sin(a) * T * (0.9 + i * 0.3))
				var flap := sin(_angle * 9.0 + i) * 4.0
				draw_set_transform(c + Vector2(6, T * 2.6), 0, Vector2(1, 0.4))
				draw_circle(Vector2.ZERO, 7, Color(0, 0, 0, 0.1))
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
				var wing := PackedVector2Array([c + Vector2(-17, -1 - flap), c + Vector2(-8, -6), c, c + Vector2(8, -6), c + Vector2(17, -1 - flap)])
				draw_polyline(wing, Ink.INK, 5.5, true)
				draw_polyline(wing, Color("#f4f1e6"), 3.2, true)
				draw_circle(c + Vector2(0, -1), 3.0, Color("#f4f1e6"))
		"windmill":
			_windmill(W)
		"tower":
			_shadow(W * 0.45)
			Ink.tower(self, Vector2(0, 0), W * 0.85, fh * T + T * 1.6, r, -1.0, data.get("lit", false))
		"well":
			_well()
		"casks":
			for i in 2:
				var c := Vector2(-9 + i * 18, -4 - (i % 2) * 6)
				Ink.shape(self, Ink.rect_pts(Rect2(c.x - 9, c.y - 24, 18, 24)), Color("#8a5a30"), 1.6)
				draw_line(Vector2(c.x - 9, c.y - 18), Vector2(c.x + 9, c.y - 18), Ink.INK, 1.5)
				draw_line(Vector2(c.x - 9, c.y - 6), Vector2(c.x + 9, c.y - 6), Ink.INK, 1.5)
				draw_circle(Vector2(c.x, c.y - 24), 8, Color("#a06a3a"))
				draw_arc(Vector2(c.x, c.y - 24), 8, 0, TAU, 14, Ink.INK, 1.4, true)
		"crates":
			Ink.shape(self, Ink.rect_pts(Rect2(-18, -30, 24, 26)), Color("#a07a4a"), 1.6)
			Ink.shape(self, Ink.rect_pts(Rect2(0, -22, 18, 18)), Color("#8f6a3e"), 1.6)
			draw_line(Vector2(-18, -30), Vector2(6, -4), Color(Ink.INK, 0.6), 1.2)
		"wagon":
			_wagon(W)
		"tent":
			_tent(W)
		"campfire":
			_campfire()
		"logs":
			for i in 3:
				var y := -6 - i * 9
				Ink.shape(self, Ink.rect_pts(Rect2(-20 + i * 4, y - 8, 40 - i * 8, 9)), Color("#7a5530"), 1.4)
				draw_circle(Vector2(20 - i * 4, y - 3.5), 4.5, Color("#c9a070"))
		"lantern":
			Ink.shape(self, Ink.rect_pts(Rect2(-2, -62, 4, 62)), Ink.WOOD, 1.2)
			draw_line(Vector2(0, -58), Vector2(12, -58), Ink.INK, 2.0)
			Ink.lantern(self, Vector2(12, -44), Color(data.get("color", "#f5c76a")))
		"sign":
			Ink.shape(self, Ink.rect_pts(Rect2(-2, -38, 4, 38)), Ink.WOOD, 1.2)
			Ink.shape(self, Ink.rect_pts(Rect2(-18, -44, 36, 16)), Color("#b08a58"), 1.5)
			draw_line(Vector2(-12, -38), Vector2(12, -38), Color(Ink.INK, 0.5), 1.0)
			draw_line(Vector2(-12, -34), Vector2(8, -34), Color(Ink.INK, 0.5), 1.0)
		"banner":
			Ink.shape(self, Ink.rect_pts(Rect2(-2, -80, 4, 80)), Ink.WOOD_DARK, 1.2)
			Ink.shape(self, PackedVector2Array([Vector2(2, -76), Vector2(26, -76), Vector2(26, -40), Vector2(14, -48), Vector2(2, -40)]),
				Color("#3d6b9a"), 1.5)
			draw_circle(Vector2(14, -62), 5, Color("#e0b85a"))
		"haystack":
			Ink.blob(self, [[Vector2(0, -16), 20.0], [Vector2(-12, -8), 12.0], [Vector2(12, -8), 12.0]], Ink.WHEAT, 1.6)
			for i in 6:
				var x := r.randf_range(-16, 16)
				draw_line(Vector2(x, -4), Vector2(x + r.randf_range(-3, 3), -r.randf_range(16, 30)), Ink.WHEAT_DARK, 1.2)
		"scarecrow":
			_scarecrow()
		"stall":
			_stall(W)
		"fence":
			var to: Array = data.get("to", data.get("at"))
			var at: Array = data.get("at")
			var d := Vector2((int(to[0]) - int(at[0])) * T, (int(to[1]) - int(at[1])) * T)
			Ink.fence(self, Vector2(-T * 0.5, -T * 0.5), Vector2(-T * 0.5, -T * 0.5) + d, r)
		"cave_mouth":
			_cave_mouth(W)
		"column":
			_shadow(T * 0.4)
			Ink.column(self, Vector2(0, -2), 26, T * (1.2 if data.get("broken", false) else 2.0), r, data.get("broken", false))
		"arch":
			Ink.arch(self, Vector2(0, -2), W, T * 2.6, Ink.STONE, Color(0, 0, 0, 0))
		"stairs":
			_stairs(W)
		"statue":
			_statue()
		"candles":
			_candles(r)
		"sarcophagus":
			Ink.shape(self, Ink.rect_pts(Rect2(-W * 0.45, -T * 0.9, W * 0.9, T * 0.85)), Color("#6a6370"), 2.0)
			Ink.shape(self, Ink.rect_pts(Rect2(-W * 0.45, -T * 0.9, W * 0.9, T * 0.4)), Color("#8a8392"), 2.0)
			draw_line(Vector2(-W * 0.2, -T * 0.7), Vector2(W * 0.2, -T * 0.7), Color(Ink.INK, 0.6), 1.5)
		"iron_door":
			_iron_door(W)
		_:
			draw_circle(Vector2(0, -10), 10, Color.MAGENTA)


func _shadow(rx: float) -> void:
	draw_set_transform(Vector2(0, -2), 0, Vector2(1, 0.32))
	draw_circle(Vector2.ZERO, rx, Color(0, 0, 0, 0.18))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


## Building in 3/4 view: front wall at the bottom of the footprint, roof rising above it.
func _building(W: float, r: RandomNumberGenerator) -> void:
	var H := fh * T
	var wall_h := T * 1.35
	var left := -W * 0.5
	var wall_top := -wall_h
	var wall_col := Color("#ead9b4")
	match kind:
		"hall", "chapel":
			wall_col = Ink.STONE
		"warehouse":
			wall_col = Color("#cdbb94")
		"barn":
			wall_col = Color("#8a5a34")
	draw_rect(Rect2(left + 4, -6, W, 10), Color(0, 0, 0, 0.15))
	# Front wall.
	var wall := Rect2(left, wall_top, W, wall_h)
	Ink.shape(self, Ink.wobble(Ink.rect_pts(wall), 0.6, r), wall_col, 2.0)
	if kind == "barn":
		for i in int(W / 12):
			draw_line(Vector2(left + i * 12, wall_top + 2), Vector2(left + i * 12, -2), Color(0.2, 0.12, 0.05, 0.5), 1.2)
	elif kind in ["hall", "chapel", "warehouse"]:
		for j in 4:
			var yy := wall_top + 10 + j * 12
			for i in int(W / 26):
				var xx := left + 6 + i * 26 + (13 if j % 2 == 1 else 0)
				if xx < left + W - 16:
					draw_line(Vector2(xx, yy), Vector2(xx + 12, yy), Color(Ink.INK, 0.3), 1.0)
	else:
		draw_line(Vector2(left, wall_top + wall_h * 0.42), Vector2(left + W, wall_top + wall_h * 0.42), Ink.WOOD_DARK, 2.0)
		for i in fw + 1:
			var xx := left + i * W / fw
			draw_line(Vector2(xx, wall_top), Vector2(xx, wall_top + wall_h * 0.42), Ink.WOOD_DARK, 2.0)
	# Door and windows.
	var door_w := T * (0.9 if kind in ["barn", "warehouse"] else 0.5)
	var door := Rect2(-door_w * 0.5, -T * 0.85, door_w, T * 0.85)
	Ink.shape(self, Ink.rect_pts(door), Ink.WOOD if kind != "barn" else Color("#5a3a20"), 1.8)
	if kind == "warehouse":
		draw_line(Vector2(0, door.position.y), Vector2(0, door.end.y), Ink.INK, 1.5)
		Ink.shape(self, Ink.rect_pts(Rect2(-T * 0.22, wall_top + 6, T * 0.44, T * 0.36)), Ink.WOOD_DARK, 1.5)
	if kind in ["hall", "chapel", "warehouse"]:
		draw_circle(Vector2(0, door.position.y), door_w * 0.5, Ink.WOOD)
		draw_arc(Vector2(0, door.position.y), door_w * 0.5, PI, TAU, 12, Ink.INK, 1.8, true)
	if kind == "barn":
		draw_line(door.position, door.end, Ink.INK, 1.2)
		draw_line(Vector2(door.position.x, door.end.y), Vector2(door.end.x, door.position.y), Ink.INK, 1.2)
	elif kind == "chapel":
		# Tall lancet windows.
		for i in fw:
			var cx := left + (i + 0.5) * W / fw
			if absf(cx) < door_w:
				continue
			var lw := T * 0.22
			var lr := Rect2(cx - lw * 0.5, wall_top + 12, lw, wall_h * 0.48)
			var gl := Color("#f2c56a") if data.get("lit", false) else Ink.WINDOW
			Ink.shape(self, PackedVector2Array([lr.position + Vector2(0, lr.size.y), lr.position + Vector2(0, 6), Vector2(cx, lr.position.y - 4),
				lr.position + Vector2(lw, 6), lr.end]), gl, 1.6)
			draw_line(Vector2(cx, lr.position.y + 2), Vector2(cx, lr.end.y), Color(Ink.INK, 0.6), 1.0)
	elif kind != "warehouse":
		var lit: bool = data.get("lit", false)
		for i in fw:
			var cx := left + (i + 0.5) * W / fw
			if absf(cx) < door_w:
				continue
			Ink._window(self, Vector2(cx, wall_top + wall_h * 0.5), T * 0.2, lit)
	# Roof: front slope from the eaves up to the ridge, a darker back slope above it.
	var eave := 10.0
	var roof_top := -H - T * 0.5
	var ridge := lerpf(wall_top, roof_top, 0.62)
	var roof_col := Color(data.get("roof", "#b4573a"))
	if kind in ["hall", "chapel", "warehouse"]:
		roof_col = Color(data.get("roof", "#4e5a74"))
	if kind == "barn":
		roof_col = Color(data.get("roof", "#94401f"))
	var front := PackedVector2Array([Vector2(left - eave, wall_top + 4), Vector2(left + 6, ridge), Vector2(left + W - 6, ridge),
		Vector2(left + W + eave, wall_top + 4)])
	var back := PackedVector2Array([Vector2(left + 6, ridge), Vector2(left + 14, roof_top), Vector2(left + W - 14, roof_top), Vector2(left + W - 6, ridge)])
	Ink.shape(self, back, roof_col.darkened(0.25), 2.0)
	Ink.shape(self, Ink.wobble(front, 0.6, r), roof_col, 2.0)
	# Light on the upper slope, shade at the eaves, then courses of tiles (round pantiles, or flat slates).
	var slate := roof_col.b > roof_col.r
	var lit_band := PackedVector2Array([Vector2(left + 2, lerpf(wall_top + 4, ridge, 0.6)), Vector2(left + 6, ridge),
		Vector2(left + W - 6, ridge), Vector2(left + W - 2, lerpf(wall_top + 4, ridge, 0.6))])
	draw_colored_polygon(lit_band, Color(roof_col.lightened(0.18), 0.55))
	draw_colored_polygon(PackedVector2Array([Vector2(left - eave + 2, wall_top + 2), Vector2(left - eave * 0.6, wall_top - 6),
		Vector2(left + W + eave * 0.6, wall_top - 6), Vector2(left + W + eave - 2, wall_top + 2)]), Color(roof_col.darkened(0.3), 0.6))
	var rows_n := 5
	for i in rows_n:
		var t := (i + 1.0) / (rows_n + 1.0)
		var y := lerpf(wall_top + 4, ridge, t)
		var lx := lerpf(left - eave, left + 6, t)
		var rx := lerpf(left + W + eave, left + W - 6, t)
		draw_line(Vector2(lx + 4, y), Vector2(rx - 4, y), Ink.INK_SOFT, 1.0, true)
		var step := 13.0 if slate else 8.0
		var y2 := lerpf(wall_top + 4, ridge, (i + 2.0) / (rows_n + 1.0))
		var xx := lx + 6 + (step * 0.5 if i % 2 == 1 else 0.0)
		while xx < rx - 6:
			if slate:
				draw_line(Vector2(xx, y), Vector2(xx, y2), Color(Ink.INK, 0.28), 1.0)
			else:
				draw_arc(Vector2(xx, y - 1), step * 0.5, 0.15, PI - 0.15, 4, Color(roof_col.lightened(0.22), 0.7), 1.2, true)
			xx += step
	draw_line(Vector2(left + 6, ridge), Vector2(left + W - 6, ridge), Ink.INK, 2.5, true)
	# Chimney or bell-cote.
	if kind == "hall":
		var bx := 0.0
		Ink.shape(self, Ink.rect_pts(Rect2(bx - 12, roof_top - 34, 24, 36)), Ink.STONE, 2.0)
		draw_arc(Vector2(bx, roof_top - 18), 6, PI, TAU, 10, Ink.INK, 1.5, true)
		Ink.shape(self, PackedVector2Array([Vector2(bx - 16, roof_top - 34), Vector2(bx, roof_top - 52), Vector2(bx + 16, roof_top - 34)]), roof_col.darkened(0.1), 2.0)
	elif kind == "chapel":
		_spire(left + W * 0.16, wall_top, roof_top, roof_col)
	elif kind == "warehouse":
		# A hoist beam over the loft door.
		draw_line(Vector2(0, wall_top - 4), Vector2(0, wall_top - T * 0.5), Ink.WOOD_DARK, 4.0)
		draw_line(Vector2(0, wall_top - T * 0.5), Vector2(T * 0.4, wall_top - T * 0.5), Ink.WOOD_DARK, 4.0)
		draw_line(Vector2(T * 0.36, wall_top - T * 0.5), Vector2(T * 0.36, wall_top + T * 0.1), Color("#c9a96a"), 1.4)
	elif kind != "barn":
		var cx := left + W * 0.72
		Ink.shape(self, Ink.rect_pts(Rect2(cx, roof_top - 14, 14, (ridge - roof_top) * 0.6 + 14)), Ink.STONE_SHADE, 1.5)
	if kind == "mill":
		var wc := Vector2(left + W + 6, -T * 0.7)
		draw_circle(wc, T * 0.75, Ink.INK)
		draw_circle(wc, T * 0.72, Color("#7a5530"))
		for i in 8:
			var a := _angle + TAU * i / 8.0
			draw_line(wc, wc + Vector2(cos(a), sin(a)) * T * 0.72, Ink.INK, 2.0, true)
		draw_circle(wc, 6, Ink.INK)
	if data.has("sign"):
		Ink.shape(self, Ink.rect_pts(Rect2(left + W * 0.62, wall_top + 6, T * 0.7, 14)), Color("#c9a86a"), 1.5)


## A square bell tower with a slate spire, standing in front of the nave's west end.
func _spire(cx: float, wall_top: float, roof_top: float, roof_col: Color) -> void:
	var tw := T * 1.05
	var top := roof_top - T * 0.9
	var body := Rect2(cx - tw * 0.5, top, tw, -top - 2)
	Ink.shape(self, Ink.rect_pts(body), Ink.STONE, 2.0)
	draw_rect(Rect2(body.position + Vector2(tw * 0.62, 2), Vector2(tw * 0.38 - 2, body.size.y - 4)), Color(Ink.STONE_SHADE, 0.7))
	for j in int(body.size.y / 14):
		var yy := top + 10 + j * 14
		draw_line(Vector2(body.position.x + 3, yy), Vector2(body.end.x - 3, yy), Color(Ink.INK, 0.22), 1.0)
	var bell := Vector2(cx, top + T * 0.42)
	Ink.shape(self, PackedVector2Array([bell + Vector2(-8, 12), bell + Vector2(-8, -4), bell + Vector2(0, -12), bell + Vector2(8, -4), bell + Vector2(8, 12)]),
		Color("#2a2420"), 1.5)
	draw_circle(bell + Vector2(0, 4), 4, Color("#c9a24f"))
	Ink.shape(self, Ink.rect_pts(Rect2(cx - 8, wall_top + T * 0.5, 16, T * 0.5)), Ink.WOOD, 1.5)
	var tip := Vector2(cx, top - T * 1.7)
	Ink.shape(self, PackedVector2Array([Vector2(cx - tw * 0.6, top + 2), tip, Vector2(cx + tw * 0.6, top + 2)]), roof_col, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(cx + 1, top), tip + Vector2(1, 4), Vector2(cx + tw * 0.56, top)]), Color(roof_col.darkened(0.3), 0.6))
	draw_line(tip, tip + Vector2(0, -14), Ink.INK, 2.0)
	draw_line(tip + Vector2(-5, -9), tip + Vector2(5, -9), Ink.INK, 2.0)


func _lighthouse(W: float, r: RandomNumberGenerator) -> void:
	var H := T * 4.4
	_shadow(W * 0.42)
	Ink.shape(self, Ink.wobble(Ink.rect_pts(Rect2(-W * 0.44, -T * 0.5, W * 0.88, T * 0.5)), 0.6, r), Ink.STONE_SHADE, 2.0)
	var bw := W * 0.3
	var tw := W * 0.19
	var x_at := func(y: float, sgn: float) -> float: return sgn * lerpf(bw, tw, clampf((-y - T * 0.5) / (H - T * 0.5), 0.0, 1.0))
	var body := PackedVector2Array([Vector2(-bw, -T * 0.5), Vector2(-tw, -H), Vector2(tw, -H), Vector2(bw, -T * 0.5)])
	Ink.shape(self, body, Color("#ece3cc"), 2.0)
	# Red bands, a shaded side, small windows up the stair.
	for i in 3:
		var y0 := -T * 0.5 - (i * 2 + 1) * (H - T * 0.5) / 6.0
		var y1 := y0 - (H - T * 0.5) / 6.0
		draw_colored_polygon(PackedVector2Array([Vector2(x_at.call(y0, -1.0), y0), Vector2(x_at.call(y1, -1.0), y1),
			Vector2(x_at.call(y1, 1.0), y1), Vector2(x_at.call(y0, 1.0), y0)]), Color("#a8453a"))
	draw_colored_polygon(PackedVector2Array([Vector2(bw * 0.35, -T * 0.5), Vector2(tw * 0.35, -H), Vector2(tw, -H), Vector2(bw, -T * 0.5)]),
		Color(0.1, 0.08, 0.1, 0.18))
	draw_polyline(body, Ink.INK, 2.0, true)
	for i in 3:
		Ink._window(self, Vector2(-2, -T * 1.2 - i * T * 1.05), 7, false)
	# Gallery, lamp room, cap.
	var g := -H
	Ink.shape(self, Ink.rect_pts(Rect2(-tw - 9, g - 7, (tw + 9) * 2, 7)), Color("#3c3a3e"), 1.6)
	for i in 7:
		var xx := -tw - 7 + i * (tw + 7) * 2 / 6.0
		draw_line(Vector2(xx, g - 7), Vector2(xx, g - 17), Ink.INK, 1.2)
	draw_line(Vector2(-tw - 8, g - 17), Vector2(tw + 8, g - 17), Ink.INK, 1.5)
	var lamp := Rect2(-tw * 0.75, g - 7 - T * 0.6, tw * 1.5, T * 0.6)
	var pulse := 0.8 + 0.2 * sin(_angle * 2.0)
	Ink.glow(self, lamp.get_center(), T * 1.6 * pulse, Color("#ffd98a"))
	Ink.shape(self, Ink.rect_pts(lamp), Color("#fbe3a0"), 1.6)
	draw_line(Vector2(0, lamp.position.y), Vector2(0, lamp.end.y), Color(Ink.INK, 0.6), 1.2)
	var cap := lamp.position.y
	Ink.shape(self, PackedVector2Array([Vector2(-tw - 4, cap), Vector2(0, cap - T * 0.55), Vector2(tw + 4, cap)]), Color("#4e5a74"), 2.0)
	draw_line(Vector2(0, cap - T * 0.55), Vector2(0, cap - T * 0.75), Ink.INK, 2.0)
	# A slow sweep of light out over the water.
	var c := lamp.get_center()
	var a := _angle * 0.5
	var dir := Vector2(cos(a), sin(a) * 0.35)
	var side := Vector2(-dir.y, dir.x)
	var reach := T * 7.0
	draw_colored_polygon(PackedVector2Array([c, c + dir * reach + side * T * 1.3, c + dir * reach - side * T * 1.3]), Color(1.0, 0.92, 0.6, 0.09))


## A moored cog: round hull, a stern castle, one mast with the sail half-furled.
func _ship(W: float, r: RandomNumberGenerator) -> void:
	draw_set_transform(Vector2(0, -T * 0.25), 0, Vector2(1, 0.3))
	draw_circle(Vector2.ZERO, W * 0.46, Color(0.05, 0.1, 0.15, 0.25))
	draw_set_transform(Vector2(0, sin(_angle) * 1.6), sin(_angle * 0.7) * 0.012, Vector2.ONE)
	var deck := -T * 1.15
	var keel := -T * 0.2
	var hull := PackedVector2Array()
	var n := 16
	# Gunwale from stern (left) to bow (right), then the curved bottom back.
	hull.append(Vector2(-W * 0.46, deck - T * 0.45))
	hull.append(Vector2(-W * 0.2, deck - T * 0.45))
	hull.append(Vector2(-W * 0.18, deck))
	hull.append(Vector2(W * 0.3, deck))
	hull.append(Vector2(W * 0.48, deck - T * 0.3))
	for i in n + 1:
		var t := float(i) / n
		var x := lerpf(W * 0.44, -W * 0.42, t)
		var y := keel - sin(t * PI) * T * 0.02 + (1.0 - sin(t * PI)) * -T * 0.55
		hull.append(Vector2(x, y))
	Ink.shape(self, hull, Color("#6e4c2c"), 2.2)
	for i in 3:
		var y := lerpf(deck + 6, keel - 6, (i + 1) / 4.0)
		draw_line(Vector2(-W * 0.4 + i * 6, y), Vector2(W * 0.4 - i * 8, y), Color(Ink.WOOD_DARK, 0.9), 1.4, true)
	draw_line(Vector2(-W * 0.42, keel - T * 0.12), Vector2(W * 0.4, keel - T * 0.12), Color("#3a2a1c", 0.8), 3.0, true)
	Ink.shape(self, Ink.rect_pts(Rect2(-W * 0.44, deck - T * 0.45, W * 0.24, 7)), Color("#8a5f36"), 1.5)
	for i in 5:
		draw_line(Vector2(-W * 0.43 + i * W * 0.055, deck - T * 0.45), Vector2(-W * 0.43 + i * W * 0.055, deck - T * 0.68), Ink.WOOD_DARK, 2.0)
	draw_line(Vector2(-W * 0.44, deck - T * 0.68), Vector2(-W * 0.2, deck - T * 0.68), Ink.WOOD_DARK, 2.0)
	# Mast, yard, sail, rigging, pennant.
	var mx := W * 0.04
	var top := deck - T * 3.3
	draw_line(Vector2(mx, deck), Vector2(mx, top), Ink.INK, 6.0)
	draw_line(Vector2(mx, deck), Vector2(mx, top), Color("#7a5530"), 3.5)
	var yard := top + T * 0.45
	draw_line(Vector2(mx - W * 0.26, yard), Vector2(mx + W * 0.26, yard), Ink.INK, 4.0)
	var sail := PackedVector2Array([Vector2(mx - W * 0.25, yard + 2), Vector2(mx + W * 0.25, yard + 2), Vector2(mx + W * 0.23, yard + T * 1.3),
		Vector2(mx, yard + T * 1.42), Vector2(mx - W * 0.23, yard + T * 1.3)])
	Ink.shape(self, sail, Color("#e9dcbb"), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(mx - W * 0.05, yard + 3), Vector2(mx + W * 0.05, yard + 3), Vector2(mx + W * 0.05, yard + T * 1.38),
		Vector2(mx - W * 0.05, yard + T * 1.38)]), Color("#a8453a"))
	for i in 3:
		draw_line(Vector2(mx - W * 0.22 + i * W * 0.2, yard + T * 0.5), Vector2(mx - W * 0.2 + i * W * 0.2, yard + T * 0.56), Color(Ink.INK, 0.35), 1.0)
	draw_line(Vector2(mx, top), Vector2(W * 0.46, deck - T * 0.3), Color(Ink.INK, 0.55), 1.2, true)
	draw_line(Vector2(mx, top), Vector2(-W * 0.44, deck - T * 0.68), Color(Ink.INK, 0.55), 1.2, true)
	var fl := sin(_angle * 3.0) * 3.0
	Ink.shape(self, PackedVector2Array([Vector2(mx, top), Vector2(mx + 22, top + 5 + fl), Vector2(mx, top + 10)]), Color("#3d6b9a"), 1.2)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func _boat() -> void:
	var beached: bool = data.get("beached", false)
	var bob := 0.0 if beached else sin(_angle + float(_seed % 7)) * 1.2
	draw_set_transform(Vector2(0, -T * 0.2), 0, Vector2(1, 0.3))
	draw_circle(Vector2.ZERO, T * 0.56, Color(0.05, 0.1, 0.15, 0.22))
	draw_set_transform(Vector2(0, -T * 0.32 + bob), -0.3 if beached else 0.0, Vector2.ONE)
	var hull := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		var x := cos(a) * T * 0.6
		var y := sin(a) * T * 0.2
		hull.append(Vector2(x, y - absf(x) * 0.12))
	Ink.shape(self, hull, Color("#7a5530"), 1.8)
	var inner := PackedVector2Array()
	for v in hull:
		inner.append(v * Vector2(0.82, 0.55) + Vector2(0, -1))
	draw_colored_polygon(inner, Color("#4a321c"))
	draw_line(Vector2(-4, -T * 0.11), Vector2(-4, T * 0.09), Color("#8a6038"), 3.0)
	draw_line(Vector2(-T * 0.35, -2), Vector2(T * 0.5, T * 0.06), Color("#c9a96a"), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func _nets(r: RandomNumberGenerator) -> void:
	_shadow(T * 0.4)
	Ink.blob(self, [[Vector2(-8, -9), 11.0], [Vector2(8, -8), 10.0], [Vector2(0, -15), 10.0]], Color("#7d7a58"), 1.5)
	for i in 5:
		var x := -14 + i * 7
		draw_line(Vector2(x, -20), Vector2(x + 6, -2), Color(Ink.INK, 0.35), 1.0)
		draw_line(Vector2(x + 6, -20), Vector2(x, -2), Color(Ink.INK, 0.35), 1.0)
	for i in 3:
		draw_circle(Vector2(-10 + i * 10, -6 - (i % 2) * 9), 3.2, Color("#e08a3a") if i != 1 else Color("#ece3cc"))
		draw_arc(Vector2(-10 + i * 10, -6 - (i % 2) * 9), 3.2, 0, TAU, 8, Ink.INK, 1.0, true)


func _windmill(W: float) -> void:
	var H := fh * T + T * 1.2
	_shadow(W * 0.45)
	Ink.shape(self, PackedVector2Array([Vector2(-W * 0.38, 0), Vector2(-W * 0.24, -H), Vector2(W * 0.24, -H), Vector2(W * 0.38, 0)]), Ink.PLASTER, 2.0)
	Ink.shape(self, PackedVector2Array([Vector2(-W * 0.3, -H + 2), Vector2(0, -H - T * 0.8), Vector2(W * 0.3, -H + 2)]), Ink.ROOF, 2.0)
	Ink.shape(self, Ink.rect_pts(Rect2(-10, -T * 0.8, 20, T * 0.8)), Ink.WOOD, 1.6)
	var hub := Vector2(0, -H + 8)
	for i in 4:
		var a := _angle + PI * 0.5 * i
		var dir := Vector2(cos(a), sin(a))
		var side := Vector2(-dir.y, dir.x)
		Ink.shape(self, PackedVector2Array([hub + dir * 10, hub + dir * T * 1.6, hub + dir * T * 1.6 + side * 14, hub + dir * 14 + side * 14]),
			Color("#e8dcc0"), 1.4)
	draw_circle(hub, 6, Ink.INK)


func _well() -> void:
	_shadow(T * 0.5)
	Ink.shape(self, Ink.rect_pts(Rect2(-T * 0.45, -T * 0.55, T * 0.9, T * 0.5)), Ink.STONE, 2.0)
	draw_set_transform(Vector2(0, -T * 0.55), 0, Vector2(1, 0.4))
	draw_circle(Vector2.ZERO, T * 0.45, Ink.INK)
	draw_circle(Vector2.ZERO, T * 0.38, Color("#3a4a52"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for sx in [-1.0, 1.0]:
		draw_line(Vector2(sx * T * 0.4, -T * 0.55), Vector2(sx * T * 0.4, -T * 1.4), Ink.WOOD_DARK, 3.0)
	Ink.shape(self, PackedVector2Array([Vector2(-T * 0.55, -T * 1.35), Vector2(0, -T * 1.75), Vector2(T * 0.55, -T * 1.35)]), Ink.ROOF, 2.0)


func _wagon(W: float) -> void:
	_shadow(W * 0.45)
	Ink.shape(self, Ink.rect_pts(Rect2(-W * 0.42, -T * 0.9, W * 0.84, T * 0.5)), Color("#8a5a30"), 2.0)
	for i in 3:
		Ink.blob(self, [[Vector2(-W * 0.28 + i * W * 0.28, -T * 1.0), 11.0]], Color("#d8c090"), 1.4)
	for sx in [-0.28, 0.28]:
		draw_circle(Vector2(W * sx, -T * 0.3), 13, Ink.INK)
		draw_circle(Vector2(W * sx, -T * 0.3), 11, Color("#6b4a2a"))
		draw_circle(Vector2(W * sx, -T * 0.3), 3, Ink.INK)


func _tent(W: float) -> void:
	_shadow(W * 0.45)
	var col := Color(data.get("color", "#b8a27a"))
	Ink.shape(self, PackedVector2Array([Vector2(-W * 0.45, -2), Vector2(0, -T * 1.6), Vector2(W * 0.45, -2)]), col, 2.0)
	Ink.shape(self, PackedVector2Array([Vector2(-W * 0.12, -2), Vector2(0, -T * 1.0), Vector2(W * 0.12, -2)]), Color("#3a2a1c"), 1.5)
	draw_line(Vector2(0, -T * 1.6), Vector2(0, -T * 1.85), Ink.INK, 2.0)


func _campfire() -> void:
	for i in 6:
		var a := TAU * i / 6.0
		Ink.rock(self, Vector2(cos(a) * 16, sin(a) * 7 - 6), 6, _rng(), Ink.STONE_SHADE)
	var f := 0.8 + 0.2 * sin(_angle)
	Ink.glow(self, Vector2(0, -16), 42 * f, Color("#f5a34a"))
	Ink.shape(self, PackedVector2Array([Vector2(-10, -6), Vector2(-4, -26 * f), Vector2(0, -14), Vector2(5, -30 * f), Vector2(10, -6)]), Color("#ef7b3a"), 1.4)
	Ink.shape(self, PackedVector2Array([Vector2(-4, -6), Vector2(1, -18 * f), Vector2(5, -6)]), Color("#f8d26a"), 1.0)


func _scarecrow() -> void:
	_shadow(T * 0.3)
	draw_line(Vector2(0, 0), Vector2(0, -T * 1.5), Ink.WOOD_DARK, 4.0)
	draw_line(Vector2(-T * 0.5, -T * 1.1), Vector2(T * 0.5, -T * 1.1), Ink.WOOD_DARK, 4.0)
	Ink.shape(self, Ink.rect_pts(Rect2(-12, -T * 1.2, 24, 26)), Color("#8a7a5a"), 1.6)
	draw_circle(Vector2(0, -T * 1.45), 11, Ink.INK)
	draw_circle(Vector2(0, -T * 1.45), 9.5, Color("#d8c9a2"))
	Ink.shape(self, PackedVector2Array([Vector2(-16, -T * 1.55), Vector2(0, -T * 1.95), Vector2(16, -T * 1.55)]), Color("#cfa955"), 1.4)


func _stall(W: float) -> void:
	var col := Color(data.get("color", "#b5532c"))
	Ink.shape(self, Ink.rect_pts(Rect2(-W * 0.45, -T * 0.6, W * 0.9, T * 0.55)), Color("#9a7448"), 1.8)
	for sx in [-0.42, 0.42]:
		draw_line(Vector2(W * sx, -T * 0.6), Vector2(W * sx, -T * 1.5), Ink.WOOD_DARK, 3.0)
	for i in 6:
		var x0 := -W * 0.5 + i * W / 6.0
		Ink.shape(self, Ink.rect_pts(Rect2(x0, -T * 1.7, W / 6.0, 22)), col if i % 2 == 0 else Color("#efe2c2"), 1.2)
	for i in 4:
		draw_circle(Vector2(-W * 0.3 + i * W * 0.2, -T * 0.68), 6, [Color("#d77a3a"), Color("#c8b04a"), Color("#8fb04a"), Color("#c0392b")][i])


func _cave_mouth(W: float) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		pts.append(Vector2(cos(a) * W * 0.45, sin(a) * T * 1.1))
	Ink.shape(self, pts, Color("#1e1712"), 2.5)
	for i in 4:
		var x := -W * 0.35 + i * W * 0.23
		draw_line(Vector2(x, -T * 0.9), Vector2(x + 4, -T * 0.6), Color("#5c4e40"), 3.0)


func _stairs(W: float) -> void:
	for i in 5:
		var y := -T * 0.95 + i * T * 0.19
		var inset := (4 - i) * 4.0
		Ink.shape(self, Ink.rect_pts(Rect2(-W * 0.5 + inset, y, W - inset * 2, T * 0.19)), Ink.STONE.darkened(0.1 * (4 - i)), 1.2)
	draw_rect(Rect2(-W * 0.5 + 18, -T * 0.95, W - 36, T * 0.2), Color(0.05, 0.04, 0.04, 0.8))


func _statue() -> void:
	_shadow(T * 0.4)
	Ink.shape(self, Ink.rect_pts(Rect2(-T * 0.4, -T * 0.4, T * 0.8, T * 0.4)), Ink.STONE_SHADE, 2.0)
	Ink.shape(self, PackedVector2Array([Vector2(-12, -T * 0.4), Vector2(-9, -T * 1.4), Vector2(9, -T * 1.4), Vector2(12, -T * 0.4)]), Ink.STONE, 2.0)
	draw_circle(Vector2(0, -T * 1.55), 10, Ink.INK)
	draw_circle(Vector2(0, -T * 1.55), 8.5, Ink.STONE)
	draw_line(Vector2(-14, -T * 1.2), Vector2(14, -T * 1.25), Ink.INK, 2.0)


func _candles(r: RandomNumberGenerator) -> void:
	var f := 0.85 + 0.15 * sin(_angle * 1.3)
	Ink.glow(self, Vector2(0, -14), 40 * f, Color("#f5c76a"))
	for i in 3:
		var x := -10 + i * 10
		var hgt := 10 + r.randi() % 10
		Ink.shape(self, Ink.rect_pts(Rect2(x - 3, -hgt, 6, hgt)), Color("#efe6cf"), 1.0)
		draw_circle(Vector2(x, -hgt - 4), 2.5 * f, Color("#f8b84a"))


func _iron_door(W: float) -> void:
	Ink.shape(self, Ink.rect_pts(Rect2(-W * 0.5, -T * 1.8, W, T * 1.8)), Color("#3a3a40"), 2.5)
	for i in 4:
		var x := -W * 0.5 + (i + 0.5) * W / 4.0
		draw_line(Vector2(x, -T * 1.75), Vector2(x, -4), Color("#202024"), 2.0)
	for j in 3:
		var y := -T * 1.6 + j * T * 0.6
		draw_line(Vector2(-W * 0.5, y), Vector2(W * 0.5, y), Color("#5a5a62"), 3.0)
	Ink.glow(self, Vector2(0, -T * 0.9), 30, Color("#9fd0c0"))


func _deadtree(r: RandomNumberGenerator) -> void:
	var base := Vector2(0, -2)
	Ink.shape(self, PackedVector2Array([base + Vector2(-6, 0), base + Vector2(-3, -T * 1.3), base + Vector2(3, -T * 1.3), base + Vector2(6, 0)]), Color("#6b5a48"), 1.6)
	for i in 4:
		var p := base + Vector2(0, -T * (0.7 + 0.18 * i))
		var d := Vector2((1 if i % 2 == 0 else -1) * r.randf_range(14, 24), -r.randf_range(10, 20))
		draw_line(p, p + d, Color("#4a3e33"), 3.0, true)
		draw_line(p + d, p + d + Vector2(d.x * 0.3, -8), Color("#4a3e33"), 2.0, true)
