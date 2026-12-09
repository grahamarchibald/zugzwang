class_name FighterSprite
extends Node2D
## Placeholder creature figure (beasts, golems, robed casters, burrowkin, scarecrows) drawn with primitives.
## Humanoids with gear use PaperDoll instead. Origin = feet, drawn facing right; set `scale.x = -1` to face left.
## Shares the play_* animation API with PaperDoll so the battle screen treats both the same.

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
		"burrowkin":
			_draw_burrowkin(c, dark)
		"scarecrow":
			_draw_scarecrow(c, dark)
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


func _draw_burrowkin(c: Color, dark: Color) -> void:
	draw_line(Vector2(-7, -28), Vector2(-10, 0), dark, 6)
	draw_line(Vector2(7, -28), Vector2(10, 0), dark, 6)
	_ellipse(Vector2(0, -44), Vector2(18, 22), c)  # hunched body
	_ellipse(Vector2(10, -72), Vector2(15, 13), c.lightened(0.1))  # head
	draw_colored_polygon(PackedVector2Array([Vector2(0, -78), Vector2(-22, -96), Vector2(-4, -70)]), c.darkened(0.1))  # big ears
	draw_colored_polygon(PackedVector2Array([Vector2(16, -80), Vector2(30, -100), Vector2(20, -74)]), c.darkened(0.1))
	draw_circle(Vector2(18, -74), 3, Color("#ffe070"))  # eye
	draw_colored_polygon(PackedVector2Array([Vector2(22, -68), Vector2(34, -64), Vector2(22, -62)]), dark)  # snout
	if is_boss:
		draw_rect(Rect2(-6, -92, 30, 10), Color("#707880"))  # cooking-pot helmet
	draw_line(Vector2(14, -50), Vector2(30, -40), dark, 5)
	draw_line(Vector2(30, -40), Vector2(36, -86), Color("#6b4a2a"), 4)  # pick handle
	draw_line(Vector2(24, -86), Vector2(48, -82), Color("#9aa0a8"), 5)  # pick head
	draw_circle(Vector2(-16, -36), 6, Color(1.0, 0.85, 0.4, 0.8))  # stolen candle-lantern


func _draw_scarecrow(c: Color, dark: Color) -> void:
	draw_line(Vector2(0, 0), Vector2(0, -120), Color("#6b4a2a"), 6)  # post
	draw_line(Vector2(-46, -92), Vector2(46, -92), Color("#6b4a2a"), 5)  # cross-bar
	draw_colored_polygon(PackedVector2Array([Vector2(-20, -100), Vector2(20, -100), Vector2(28, -40), Vector2(-28, -40)]), Color("#5a5a48"))  # coat
	for x in [-24, -10, 6, 20]:
		draw_line(Vector2(x, -40), Vector2(x + 3, -24), Color("#8a8a70"), 3)  # grey straw
	for x in [-46, 46]:
		draw_line(Vector2(x, -92), Vector2(x + signf(x) * 8, -78), Color("#8a8a70"), 3)
	draw_circle(Vector2(0, -116), 15, c)  # sack head
	draw_circle(Vector2(5, -118), 3, Color("#90ff90"))  # glowing eyes
	draw_circle(Vector2(-4, -118), 3, Color("#90ff90"))
	draw_line(Vector2(-6, -108), Vector2(8, -108), dark, 2)  # stitched mouth
	draw_colored_polygon(PackedVector2Array([Vector2(-22, -126), Vector2(22, -126), Vector2(0, -146)]), dark)  # hat


# --------------------------------------------------------------------------- shared animation API

func play_attack(speed: float = 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(self, "rotation", 0.12 * signf(scale.x), 0.08 / speed)
	tw.tween_property(self, "rotation", 0.0, 0.15 / speed)


func play_cast(speed: float = 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(self, "flash", 0.5, 0.12 / speed)
	tw.tween_property(self, "flash", 0.0, 0.25 / speed)


func play_hit(speed: float = 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(self, "flash", 0.9, 0.05 / speed)
	tw.tween_property(self, "flash", 0.0, 0.2 / speed)


func play_death(speed: float = 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.25, 0.6 / speed)
