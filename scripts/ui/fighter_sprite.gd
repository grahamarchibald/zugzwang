class_name FighterSprite
extends Node2D
## Placeholder figure drawn with primitives. Origin = feet. Always drawn facing right;
## set `scale.x = -1` to face left. Replace with real sprites/animation later.

var body_color: Color = Color.WHITE
var shape: String = "humanoid"
var class_id: String = ""
var is_boss: bool = false
var flash: float = 0.0:
	set(v):
		flash = v
		queue_redraw()
var casting: bool = false:
	set(v):
		casting = v
		queue_redraw()
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	if casting:
		queue_redraw()


func _draw() -> void:
	var c := body_color.lerp(Color.WHITE, flash)
	var dark := c.darkened(0.35)
	var s := 1.35 if is_boss else 1.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	_ellipse(Vector2(0, 2), Vector2(46, 9), Color(0, 0, 0, 0.35))
	match shape:
		"beast":
			_draw_beast(c, dark)
		"golem":
			_draw_golem(c, dark)
		"robed":
			_draw_robed(c, dark)
		_:
			_draw_humanoid(c, dark)
	if casting:
		var pulse := 0.5 + 0.5 * sin(_time * 8.0)
		draw_arc(Vector2(0, -70), 70 + pulse * 8, 0, TAU, 48, Color(1.0, 0.6, 0.2, 0.35 + 0.3 * pulse), 4.0)


func _ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, color)


func _draw_humanoid(c: Color, dark: Color) -> void:
	var skin := Color("#e8c39e").lerp(Color.WHITE, flash)
	# legs
	draw_line(Vector2(-8, -40), Vector2(-12, 0), dark, 7)
	draw_line(Vector2(8, -40), Vector2(12, 0), dark, 7)
	# torso
	draw_rect(Rect2(-17, -92, 34, 54), c)
	draw_rect(Rect2(-17, -48, 34, 8), dark)
	# back arm
	draw_line(Vector2(-14, -86), Vector2(-24, -56), dark, 6)
	# head
	draw_circle(Vector2(0, -106), 13, skin)
	match class_id:
		"warrior":
			draw_rect(Rect2(-14, -122, 28, 10), Color("#9aa0a8"))  # helm
			draw_line(Vector2(14, -84), Vector2(30, -62), c, 6)
			draw_line(Vector2(30, -62), Vector2(62, -118), Color("#d8dde3"), 5)  # sword
			draw_line(Vector2(22, -70), Vector2(38, -54), Color("#6b5130"), 5)
			_ellipse(Vector2(-22, -64), Vector2(12, 22), Color("#7a5530"))  # shield
			_ellipse(Vector2(-22, -64), Vector2(5, 9), Color("#9aa0a8"))
		"paladin":
			draw_rect(Rect2(-14, -122, 28, 9), Color("#e0c060"))
			draw_line(Vector2(14, -84), Vector2(30, -62), c, 6)
			draw_line(Vector2(30, -62), Vector2(48, -112), Color("#7a5a30"), 5)  # mace
			draw_circle(Vector2(50, -116), 9, Color("#e0c060"))
			_ellipse(Vector2(-22, -64), Vector2(13, 23), Color("#e8e2d0"))
			draw_line(Vector2(-22, -80), Vector2(-22, -48), Color("#e0b85a"), 4)
			draw_line(Vector2(-31, -66), Vector2(-13, -66), Color("#e0b85a"), 4)
		"mage":
			draw_colored_polygon(PackedVector2Array([Vector2(-16, -114), Vector2(16, -114), Vector2(2, -146)]), c.darkened(0.1))
			draw_line(Vector2(14, -84), Vector2(32, -70), c, 6)
			draw_line(Vector2(36, -4), Vector2(36, -132), Color("#7a5a30"), 4)  # staff
			draw_circle(Vector2(36, -138), 8, Color("#8fd0ff"))
			draw_circle(Vector2(36, -138), 13, Color(0.55, 0.8, 1.0, 0.3))
		_:
			draw_line(Vector2(14, -84), Vector2(30, -62), c, 6)
			draw_line(Vector2(30, -62), Vector2(56, -100), Color("#b0b4ba"), 4)  # generic blade


func _draw_robed(c: Color, dark: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-28, 0), Vector2(28, 0), Vector2(14, -96), Vector2(-14, -96)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(-16, -96), Vector2(16, -96), Vector2(10, -124), Vector2(0, -134), Vector2(-10, -124)]), dark)
	draw_circle(Vector2(3, -108), 7, Color(1.0, 0.55, 0.2, 0.9))  # glowing eyes in hood
	draw_line(Vector2(10, -80), Vector2(38, -66), dark, 6)
	draw_circle(Vector2(42, -66), 9, Color(1.0, 0.5, 0.2, 0.6))


func _draw_beast(c: Color, dark: Color) -> void:
	for x in [-34, -18, 22, 36]:
		draw_line(Vector2(x, -30), Vector2(x, 0), dark, 8)
	_ellipse(Vector2(0, -42), Vector2(52, 24), c)
	_ellipse(Vector2(52, -58), Vector2(20, 16), c)  # head
	draw_colored_polygon(PackedVector2Array([Vector2(44, -72), Vector2(50, -88), Vector2(56, -72)]), dark)  # ear
	draw_colored_polygon(PackedVector2Array([Vector2(64, -56), Vector2(84, -50), Vector2(64, -46)]), dark)  # snout
	draw_circle(Vector2(60, -62), 3, Color("#ffdd55"))
	draw_line(Vector2(-50, -46), Vector2(-72, -62), dark, 6)  # tail


func _draw_golem(c: Color, dark: Color) -> void:
	draw_rect(Rect2(-30, -44, 22, 44), dark)
	draw_rect(Rect2(8, -44, 22, 44), dark)
	draw_rect(Rect2(-40, -120, 80, 80), c)
	draw_rect(Rect2(-62, -116, 22, 70), dark)
	draw_rect(Rect2(40, -116, 22, 70), dark)
	draw_rect(Rect2(-20, -150, 40, 32), c.lightened(0.1))
	draw_rect(Rect2(-12, -140, 8, 6), Color("#7fe0ff"))
	draw_rect(Rect2(4, -140, 8, 6), Color("#7fe0ff"))
	draw_line(Vector2(-30, -100), Vector2(-5, -70), dark, 3)  # cracks
	draw_line(Vector2(20, -110), Vector2(5, -85), dark, 3)
