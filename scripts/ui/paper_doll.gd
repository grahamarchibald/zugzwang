class_name PaperDoll
extends Node2D
## Paper-doll / cutout character rig. Each body piece is its own node with a pivot (hip, shoulder, neck), so
## animation is just rotating pieces, and equipping gear swaps the piece drawn in the hand, on the arm, the head
## or the body. Pieces are drawn with primitives for now; each DollPart can later be swapped for a Sprite2D texture
## without touching the rig or the animations.
##
## Origin = feet. Drawn facing right; set scale.x = -1 to face left.
##
## appearance keys: skin, hair, armor (plate|leather|cloth), body, trim, helm (helm|crown_helm|hood|hat|none),
##                  main (sword|mace|staff|wand|club|dagger|scythe|none), main_color, main_rarity,
##                  off (shield|tome|dagger|none), off_color

const FRONT_ARM_REST := -0.45
const BACK_ARM_REST := 0.25

var appearance: Dictionary = {}
var is_boss: bool = false
var flash: float = 0.0:
	set(v):
		flash = v
		modulate = Color(1.0 + v * 1.5, 1.0 + v * 1.5, 1.0 + v * 1.5, modulate.a)
var casting: bool = false:
	set(v):
		casting = v
		queue_redraw()

var torso: DollPart
var head: DollPart
var arm_front: DollPart
var arm_back: DollPart
var leg_front: DollPart
var leg_back: DollPart
var weapon: DollPart
var offhand: DollPart
var _time := 0.0
var _idle_tween: Tween


func _init(p_appearance: Dictionary = {}) -> void:
	appearance = p_appearance


func _ready() -> void:
	_build()
	_start_idle()


func set_appearance(look: Dictionary) -> void:
	appearance = look
	for part in [torso, head, arm_front, arm_back, leg_front, leg_back, weapon, offhand]:
		if part != null:
			part.queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if casting:
		queue_redraw()


# --------------------------------------------------------------------------- rig

func _build() -> void:
	leg_back = _part(self, Vector2(-6, -40), _draw_leg.bind(true))
	leg_front = _part(self, Vector2(6, -40), _draw_leg.bind(false))
	torso = _part(self, Vector2(0, -40), _draw_torso)
	arm_back = _part(torso, Vector2(-10, -46), _draw_arm.bind(true))
	arm_back.show_behind_parent = true
	arm_back.rotation = BACK_ARM_REST
	offhand = _part(arm_back, Vector2(0, 28), _draw_offhand)
	offhand.z_index = 2
	head = _part(torso, Vector2(2, -58), _draw_head)
	arm_front = _part(torso, Vector2(10, -46), _draw_arm.bind(false))
	arm_front.rotation = FRONT_ARM_REST
	weapon = _part(arm_front, Vector2(0, 28), _draw_weapon)
	weapon.rotation = 1.0
	weapon.z_index = 1


func _part(parent: Node2D, pos: Vector2, fn: Callable) -> DollPart:
	var p := DollPart.new()
	p.position = pos
	p.draw_fn = fn
	parent.add_child(p)
	return p


func _c(key: String, fallback: String) -> Color:
	var v: Variant = appearance.get(key, fallback)
	return Color(v) if v is String or v is Color else Color(fallback)


# --------------------------------------------------------------------------- drawing

func _draw() -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a) * 40, 2 + sin(a) * 8))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
	if casting:
		var pulse := 0.5 + 0.5 * sin(_time * 8.0)
		draw_arc(Vector2(0, -70), 72 + pulse * 8, 0, TAU, 48, Color(1.0, 0.6, 0.2, 0.35 + 0.3 * pulse), 4.0)


func _draw_leg(p: DollPart, back: bool) -> void:
	var col := _c("body", "#555555").darkened(0.45 if back else 0.3)
	if appearance.get("armor", "") == "plate":
		col = _c("body", "#888888").darkened(0.25 if back else 0.1)
	p.draw_line(Vector2.ZERO, Vector2(-2 if back else 2, 38), col, 8)
	p.draw_rect(Rect2(-5 if back else -1, 34, 11, 6), Color("#3a2a1a").darkened(0.3 if back else 0.0))


func _draw_torso(p: DollPart) -> void:
	var body := _c("body", "#666666")
	var trim := _c("trim", "#d0c080")
	match appearance.get("armor", "cloth"):
		"plate":
			p.draw_rect(Rect2(-17, -54, 34, 54), body)
			p.draw_rect(Rect2(-17, -54, 34, 54), body.darkened(0.4), false, 2.0)
			p.draw_line(Vector2(-14, -30), Vector2(14, -30), body.darkened(0.3), 2)
			p.draw_circle(Vector2(-14, -50), 9, body.lightened(0.15))  # pauldron
			p.draw_rect(Rect2(-17, -8, 34, 6), trim)
			p.draw_rect(Rect2(-4, -48, 8, 36), trim.darkened(0.1))  # tabard stripe
		"leather":
			p.draw_rect(Rect2(-16, -54, 32, 54), body)
			p.draw_rect(Rect2(-16, -14, 32, 6), Color("#3a2a1a"))  # belt
			p.draw_rect(Rect2(-3, -14, 6, 6), trim)
		_:
			# Robe: flares over the legs.
			p.draw_colored_polygon(PackedVector2Array([Vector2(-15, -54), Vector2(15, -54), Vector2(22, 34), Vector2(-22, 34)]), body)
			p.draw_line(Vector2(0, -50), Vector2(0, 34), trim, 3)
			p.draw_rect(Rect2(-15, -14, 30, 5), trim.darkened(0.2))


func _draw_arm(p: DollPart, back: bool) -> void:
	var body := _c("body", "#666666")
	var col := body.darkened(0.35) if back else body.darkened(0.05)
	p.draw_line(Vector2.ZERO, Vector2(0, 26), col, 8)
	p.draw_circle(Vector2(0, 28), 5, _c("skin", "#e8c39e").darkened(0.2 if back else 0.0))


func _draw_head(p: DollPart) -> void:
	var skin := _c("skin", "#e8c39e")
	var hair := _c("hair", "#5a3a22")
	p.draw_rect(Rect2(-5, -4, 10, 8), skin.darkened(0.1))  # neck
	p.draw_circle(Vector2(0, -12), 13, skin)
	p.draw_circle(Vector2(7, -14), 2, Color("#1a1a1a"))  # eye
	match appearance.get("helm", "none"):
		"helm":
			p.draw_rect(Rect2(-14, -28, 28, 13), Color("#9aa0a8"))
			p.draw_rect(Rect2(6, -18, 4, 10), Color("#9aa0a8"))  # nose guard
		"crown_helm":
			p.draw_rect(Rect2(-14, -28, 28, 12), Color("#e8e2d0"))
			p.draw_rect(Rect2(-14, -20, 28, 4), _c("trim", "#e0b85a"))
		"hood":
			p.draw_colored_polygon(PackedVector2Array([Vector2(-16, -2), Vector2(-16, -22), Vector2(-4, -32), Vector2(12, -28), Vector2(15, -18), Vector2(6, -22), Vector2(-6, -16), Vector2(-8, -2)]), _c("body", "#444444").darkened(0.2))
		"hat":
			p.draw_colored_polygon(PackedVector2Array([Vector2(-20, -20), Vector2(20, -20), Vector2(4, -56)]), _c("body", "#3e5aa8").darkened(0.1))
			p.draw_rect(Rect2(-20, -22, 40, 4), _c("trim", "#c0d0ff"))
			p.draw_colored_polygon(PackedVector2Array([Vector2(-14, -20), Vector2(-16, -6), Vector2(-10, -16)]), hair)
		_:
			p.draw_colored_polygon(PackedVector2Array([Vector2(-14, -10), Vector2(-13, -22), Vector2(-4, -27), Vector2(9, -25), Vector2(13, -18), Vector2(2, -20), Vector2(-8, -16), Vector2(-10, -6)]), hair)


func _draw_weapon(p: DollPart) -> void:
	var col := _c("main_color", "#c0c0c0")
	var wood := Color("#6b4a2a")
	var glow: bool = appearance.get("main_rarity", "common") == "epic"
	match appearance.get("main", "none"):
		"sword":
			p.draw_line(Vector2(0, 6), Vector2(0, -6), wood, 5)
			p.draw_line(Vector2(-8, -6), Vector2(8, -6), Color("#8a7a5a"), 4)
			p.draw_line(Vector2(0, -6), Vector2(0, -58), col, 6)
			p.draw_line(Vector2(0, -58), Vector2(0, -64), col.lightened(0.3), 3)
		"mace":
			p.draw_line(Vector2(0, 8), Vector2(0, -42), wood, 5)
			p.draw_circle(Vector2(0, -46), 10, col)
			for a in [0.0, 1.57, 3.14, 4.71]:
				p.draw_line(Vector2(0, -46), Vector2(0, -46) + Vector2(cos(a), sin(a)) * 14, col.darkened(0.2), 3)
		"club":
			p.draw_line(Vector2(0, 8), Vector2(0, -40), Color("#7a5a3a"), 8)
		"dagger":
			p.draw_line(Vector2(0, 4), Vector2(0, -4), wood, 4)
			p.draw_line(Vector2(0, -4), Vector2(0, -26), col, 4)
		"scythe":
			p.draw_line(Vector2(0, 30), Vector2(0, -60), wood, 4)
			p.draw_polyline(PackedVector2Array([Vector2(0, -60), Vector2(18, -64), Vector2(34, -56), Vector2(40, -44)]), Color("#b0b4ba"), 4)
		"staff":
			p.draw_line(Vector2(0, 46), Vector2(0, -70), wood, 4)
			p.draw_circle(Vector2(0, -76), 8, col)
			p.draw_circle(Vector2(0, -76), 13, Color(col, 0.3))
		"wand":
			p.draw_line(Vector2(0, 4), Vector2(0, -30), Color("#3a2a2a"), 3)
			p.draw_circle(Vector2(0, -32), 5, col)
	if glow:
		p.draw_circle(Vector2(0, -40), 20, Color(col, 0.15))


func _draw_offhand(p: DollPart) -> void:
	var col := _c("off_color", "#7a5530")
	match appearance.get("off", "none"):
		"shield":
			var pts := PackedVector2Array()
			for i in 20:
				var a := TAU * i / 20.0
				pts.append(Vector2(6 + cos(a) * 13, sin(a) * 22))
			p.draw_colored_polygon(pts, col)
			p.draw_polyline(pts + PackedVector2Array([pts[0]]), col.darkened(0.4), 2)
			p.draw_circle(Vector2(6, 0), 5, _c("trim", "#c0c0c0"))
		"tome":
			p.draw_rect(Rect2(-2, -10, 18, 22), col)
			p.draw_rect(Rect2(0, -8, 14, 18), Color("#e8e0c8"), false, 1.0)
		"dagger":
			p.draw_line(Vector2(0, 4), Vector2(6, -22), Color("#c0c4ca"), 4)


# --------------------------------------------------------------------------- animation

func _start_idle() -> void:
	_idle_tween = create_tween().set_loops()
	_idle_tween.tween_property(torso, "position:y", -42.0, 0.9).set_trans(Tween.TRANS_SINE)
	_idle_tween.tween_property(torso, "position:y", -40.0, 0.9).set_trans(Tween.TRANS_SINE)


func play_attack(speed: float = 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(arm_front, "rotation", -2.7, 0.10 / speed)
	tw.tween_property(arm_front, "rotation", 0.2, 0.09 / speed)
	tw.tween_property(arm_front, "rotation", FRONT_ARM_REST, 0.2 / speed)


func play_cast(speed: float = 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(arm_front, "rotation", -1.7, 0.12 / speed)
	tw.parallel().tween_property(self, "flash", 0.4, 0.12 / speed)
	tw.tween_property(arm_front, "rotation", FRONT_ARM_REST, 0.25 / speed)
	tw.parallel().tween_property(self, "flash", 0.0, 0.25 / speed)


func play_hit(speed: float = 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(torso, "rotation", -0.18, 0.05 / speed)
	tw.parallel().tween_property(self, "flash", 0.8, 0.05 / speed)
	tw.tween_property(torso, "rotation", 0.0, 0.2 / speed)
	tw.parallel().tween_property(self, "flash", 0.0, 0.2 / speed)


func play_death(speed: float = 1.0) -> void:
	if _idle_tween:
		_idle_tween.kill()
	var tw := create_tween()
	tw.tween_property(torso, "rotation", -1.3, 0.4 / speed)
	tw.parallel().tween_property(torso, "position", Vector2(-30, -10), 0.4 / speed)
	tw.parallel().tween_property(self, "modulate:a", 0.35, 0.6 / speed)


class DollPart:
	extends Node2D
	var draw_fn: Callable

	func _draw() -> void:
		if draw_fn.is_valid():
			draw_fn.call(self)
