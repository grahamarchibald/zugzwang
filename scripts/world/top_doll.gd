class_name TopDoll
extends Node2D
## Top-down (3/4 view) walking character for the overworld. Origin is at the feet.
## Uses the same appearance dictionary as PaperDoll (skin, hair, armor, body, trim, helm, main, main_color, off,
## off_color), so gear shows on the map too. Extra helm types for townsfolk: "straw" (hat), "scarf", "bald".
## facing: "down" | "up" | "left" | "right". Set `moving` to animate the walk cycle.

const INK := Color("#2a1f15")

var appearance: Dictionary = {}
var facing := "down":
	set(v):
		if v != facing:
			facing = v
			queue_redraw()
var moving := false
var phase := 0.0
var bob_scale := 1.0


func _init(look: Dictionary = {}) -> void:
	appearance = look


func set_appearance(look: Dictionary) -> void:
	appearance = look
	queue_redraw()


func _process(delta: float) -> void:
	if moving:
		phase += delta * 10.0
		queue_redraw()
	elif phase != 0.0:
		phase = 0.0
		queue_redraw()


func _c(key: String, fallback: String) -> Color:
	var v: Variant = appearance.get(key, fallback)
	return Color(v) if v is String or v is Color else Color(fallback)


func _box(r: Rect2, fill: Color, w := 1.5) -> void:
	draw_rect(r, fill)
	draw_rect(r, INK, false, w)


func _round_box(r: Rect2, fill: Color, rad: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _draw() -> void:
	var skin := _c("skin", "#e8c39e")
	var body := _c("body", "#8a7a6a")
	var trim := _c("trim", "#d0c080")
	var armor: String = appearance.get("armor", "cloth")
	var step := sin(phase)
	var bob := absf(cos(phase)) * 2.0 if moving else 0.0
	var side := facing == "left" or facing == "right"
	var flip := -1.0 if facing == "left" else 1.0

	# Shadow.
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.35))
	draw_circle(Vector2.ZERO, 15, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2(0, -bob), 0, Vector2.ONE)

	# Weapon on the back when walking away.
	if facing == "up":
		_weapon(Vector2(6, -34), -0.5)

	# Legs.
	var leg_col := body.darkened(0.45) if armor != "plate" else body.darkened(0.2)
	if side:
		_box(Rect2(-4 + step * 4 * flip, -18, 8, 18), leg_col)
		_box(Rect2(-4 - step * 4 * flip, -18, 8, 18), leg_col.darkened(0.15))
	else:
		_box(Rect2(-9, -18 + maxf(step, 0) * -3, 8, 18 - maxf(step, 0) * -3), leg_col)
		_box(Rect2(1, -18 + maxf(-step, 0) * -3, 8, 18 - maxf(-step, 0) * -3), leg_col)
	draw_rect(Rect2(-9 if not side else -5, -3, 18 if not side else 11, 3), Color("#3a2a1c"))

	# Off-hand shield behind the body when facing up / away side.
	var off: String = appearance.get("off", "none")
	if off == "shield" and (facing == "up" or facing == "left"):
		_shield(Vector2(-13 if facing == "up" else 4, -30), true)

	# Torso (robe reaches the ankles for cloth).
	var torso := Rect2(-12, -42, 24, 26)
	if side:
		torso = Rect2(-9, -42, 18, 26)
	if armor == "cloth":
		var robe := PackedVector2Array([Vector2(torso.position.x + 2, torso.position.y), Vector2(torso.end.x - 2, torso.position.y),
			Vector2(torso.end.x + 4, -4), Vector2(torso.position.x - 4, -4)])
		draw_colored_polygon(robe, body)
		robe.append(robe[0])
		draw_polyline(robe, INK, 2.0, true)
		draw_line(Vector2(0, torso.position.y + 4), Vector2(0, -6), trim, 2.0, true)
	else:
		_round_box(torso, body, 5)
		if armor == "plate":
			draw_line(Vector2(torso.position.x + 3, -30), Vector2(torso.end.x - 3, -30), body.darkened(0.25), 2.0)
			if not side:
				draw_rect(Rect2(-3, -40, 6, 22), trim)
		else:
			draw_line(Vector2(torso.position.x + 4, torso.position.y + 2), Vector2(torso.end.x - 4, torso.end.y - 6), body.darkened(0.3), 2.0)
	draw_rect(Rect2(torso.position.x + 1, -21, torso.size.x - 2, 4), Color("#4a3320"))   # belt
	draw_rect(Rect2(-2, -21, 4, 4), trim)

	# Arms swing opposite the legs.
	var arm_col := body.darkened(0.1) if armor != "plate" else body.lightened(0.1)
	if side:
		_box(Rect2(-3 - step * 3 * flip, -40, 7, 17), arm_col)
		draw_circle(Vector2(0.5 - step * 3 * flip, -22), 3.5, skin)
	else:
		_box(Rect2(-18, -40 + step * 2, 7, 17), arm_col)
		_box(Rect2(11, -40 - step * 2, 7, 17), arm_col)
		draw_circle(Vector2(-14.5, -22 + step * 2), 3.5, skin)
		draw_circle(Vector2(14.5, -22 - step * 2), 3.5, skin)
		if armor == "plate":
			draw_circle(Vector2(-15, -40), 6, body.lightened(0.15))
			draw_arc(Vector2(-15, -40), 6, PI, TAU, 10, INK, 1.5, true)
			draw_circle(Vector2(15, -40), 6, body.lightened(0.15))
			draw_arc(Vector2(15, -40), 6, PI, TAU, 10, INK, 1.5, true)

	# Head.
	_head(skin, side, flip)

	# Weapon and shield in front.
	match facing:
		"down":
			_weapon(Vector2(-15, -24 + step * 2), 0.0)
			if off == "shield":
				_shield(Vector2(15, -27 - step * 2), false)
			elif off == "tome":
				_box(Rect2(10, -30, 10, 12), _c("off_color", "#7a3a2a"))
		"right":
			_weapon(Vector2(2 - step * 3, -24), 0.35)
		"left":
			_weapon(Vector2(-2 + step * 3, -24), -0.35)
			if off == "shield":
				pass
		"up":
			if off == "shield":
				pass
	if off == "shield" and facing == "right":
		_shield(Vector2(-6, -29), false)


func _head(skin: Color, side: bool, flip: float) -> void:
	var hair := _c("hair", "#5a3a22")
	var helm: String = appearance.get("helm", "none")
	var hc := Vector2(0, -53)
	draw_circle(hc, 12.5, INK)
	draw_circle(hc, 11, skin)
	# Hair or headgear.
	match helm:
		"helm", "crown_helm":
			var metal := _c("body", "#9aa3ad").lightened(0.15)
			draw_circle(hc + Vector2(0, -1), 12.5, INK)
			draw_circle(hc + Vector2(0, -1), 11.5, metal)
			if facing == "down":
				draw_rect(Rect2(hc.x - 8, hc.y - 1, 16, 4), INK)
			elif side:
				draw_rect(Rect2(hc.x + 2 * flip - (8 if flip < 0 else 0), hc.y - 1, 8, 3), INK)
			if helm == "crown_helm":
				draw_rect(Rect2(hc.x - 10, hc.y - 12, 20, 4), Color("#e0b85a"))
				draw_rect(Rect2(hc.x - 10, hc.y - 12, 20, 4), INK, false, 1.0)
		"hood":
			var hood := _c("body", "#5a4a3a").darkened(0.1)
			draw_circle(hc + Vector2(0, -1), 14, INK)
			draw_circle(hc + Vector2(0, -1), 12.5, hood)
			if facing != "up":
				var face_off := Vector2(4 * flip, 2) if side else Vector2(0, 2)
				draw_circle(hc + face_off, 8, skin)
				_eyes(hc + face_off, side, flip)
		"hat":
			_hair_back(hc, hair, side, flip)
			if facing != "up":
				_eyes(hc, side, flip)
			var hat := _c("body", "#3a4a7a")
			var brim := PackedVector2Array([hc + Vector2(-17, -6), hc + Vector2(17, -6), hc + Vector2(12, -2), hc + Vector2(-12, -2)])
			draw_colored_polygon(brim, hat.darkened(0.1))
			var cone := PackedVector2Array([hc + Vector2(-10, -6), hc + Vector2(3, -34), hc + Vector2(10, -6)])
			draw_colored_polygon(cone, hat)
			cone.append(cone[0])
			draw_polyline(cone, INK, 1.5, true)
			brim.append(brim[0])
			draw_polyline(brim, INK, 1.5, true)
		"straw":
			_hair_back(hc, hair, side, flip)
			if facing != "up":
				_eyes(hc, side, flip)
			draw_set_transform(Vector2(0, hc.y - 8), 0, Vector2(1, 0.35))
			draw_circle(Vector2.ZERO, 19, INK)
			draw_circle(Vector2.ZERO, 17.5, Color("#d9b86a"))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			draw_circle(hc + Vector2(0, -11), 8, Color("#cfa955"))
			draw_arc(hc + Vector2(0, -11), 8, PI, TAU, 10, INK, 1.5, true)
		"scarf":
			if facing == "up":
				draw_circle(hc, 11.5, _c("trim", "#a04a3a"))
			else:
				_eyes(hc, side, flip)
			var scarf := _c("trim", "#a04a3a")
			draw_arc(hc, 11, PI * 0.95, TAU + 0.05, 16, scarf, 7.0, true)
			draw_arc(hc, 14.5, PI * 0.95, TAU + 0.05, 16, INK, 1.5, true)
		"bald":
			if facing != "up":
				_eyes(hc, side, flip)
			draw_arc(hc, 9, PI * 0.2, PI * 0.8, 8, hair, 3.0, true)
		_:
			_hair_back(hc, hair, side, flip)
			if facing != "up":
				_eyes(hc, side, flip)


func _hair_back(hc: Vector2, hair: Color, side: bool, flip: float) -> void:
	if facing == "up":
		draw_circle(hc, 11.5, hair)
		draw_arc(hc, 12.5, 0, TAU, 20, INK, 1.5, true)
		return
	# Cap of hair over the top; side view shifts it to the back of the head.
	var shift := -4.0 * flip if side else 0.0
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		pts.append(hc + Vector2(shift, -1) + Vector2(cos(a) * 12.5, sin(a) * 12.0))
	pts.append(hc + Vector2(shift + 11, -2))
	pts.append(hc + Vector2(shift + 6, -5))
	pts.append(hc + Vector2(shift - 6, -5))
	pts.append(hc + Vector2(shift - 11, -2))
	draw_colored_polygon(pts, hair)
	if side:
		draw_circle(hc + Vector2(-7 * flip, 1), 6, hair)


func _eyes(hc: Vector2, side: bool, flip: float) -> void:
	if side:
		draw_circle(hc + Vector2(6 * flip, 1), 1.8, INK)
	else:
		draw_circle(hc + Vector2(-4, 1), 1.8, INK)
		draw_circle(hc + Vector2(4, 1), 1.8, INK)
		draw_line(hc + Vector2(-2, 6), hc + Vector2(2, 6), Color(INK, 0.5), 1.2)


func _weapon(at: Vector2, tilt: float) -> void:
	var kind: String = appearance.get("main", "none")
	if kind == "none":
		return
	var col := _c("main_color", "#c0c0c0")
	var wood := Color("#6b4a2a")
	draw_set_transform(at + Vector2(0, 0), tilt, Vector2.ONE)
	match kind:
		"sword", "dagger":
			var ln := 30.0 if kind == "sword" else 18.0
			draw_rect(Rect2(-1.5, 0, 3, 6), wood)
			draw_rect(Rect2(-5, -2, 10, 3), Color("#c9a24f"))
			var blade := PackedVector2Array([Vector2(-2.5, -2), Vector2(-2.5, -ln), Vector2(0, -ln - 4), Vector2(2.5, -ln), Vector2(2.5, -2)])
			draw_colored_polygon(blade, col)
			blade.append(blade[0])
			draw_polyline(blade, INK, 1.2, true)
		"mace", "club":
			draw_rect(Rect2(-1.5, -18, 3, 26), wood)
			draw_circle(Vector2(0, -20), 6 if kind == "mace" else 5, col if kind == "mace" else wood.lightened(0.15))
			draw_arc(Vector2(0, -20), 6, 0, TAU, 12, INK, 1.2, true)
		"staff":
			draw_rect(Rect2(-1.5, -40, 3, 50), wood)
			draw_circle(Vector2(0, -42), 5, col)
			draw_arc(Vector2(0, -42), 5, 0, TAU, 12, INK, 1.2, true)
		"wand":
			draw_rect(Rect2(-1.2, -14, 2.4, 18), wood)
			draw_circle(Vector2(0, -15), 3, col)
		"scythe":
			draw_rect(Rect2(-1.5, -40, 3, 50), wood)
			var blade := PackedVector2Array([Vector2(0, -40), Vector2(-20, -36), Vector2(-26, -28), Vector2(-14, -34)])
			draw_colored_polygon(blade, col)
		_:
			draw_rect(Rect2(-1.5, -20, 3, 26), col)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func _shield(at: Vector2, back: bool) -> void:
	var col := _c("off_color", "#7a5530")
	var pts := PackedVector2Array([at + Vector2(-7, -9), at + Vector2(7, -9), at + Vector2(7, 3), at + Vector2(0, 11), at + Vector2(-7, 3)])
	draw_colored_polygon(pts, col.darkened(0.15) if back else col)
	pts.append(pts[0])
	draw_polyline(pts, INK, 1.8, true)
	if not back:
		draw_circle(at + Vector2(0, -1), 2.5, Color("#e0b85a"))
