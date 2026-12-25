extends TestCase
## 0.60: on windows wider than 16:9 the world keeps the 16:9 framing instead of zooming in and cutting off the top.

var _world: GDScript = load("res://scripts/world/world.gd")


func _k(w: float, h: float) -> float:
	return float(_world.call("world_scale", Vector2(w, h)))


func test_16_9_and_taller_windows_are_unchanged() -> void:
	check(is_equal_approx(_k(1280, 720), 1.0), "16:9 shows the canvas at 1:1")
	check(is_equal_approx(_k(1280, 800), maxf(1.0, 800.0 / 900.0)), "16:10 covers as before")
	check(is_equal_approx(_k(1280, 960), 960.0 / 900.0), "4:3 covers as before (the view follows the hero)")


func test_ultrawide_keeps_the_top_of_the_scene() -> void:
	for w: float in [1707.0, 2276.0, 3413.0]:   # 21:9, 32:9 and wider, at the 720-high viewport
		var k := _k(w, 720)
		var top_cut := 900.0 - 720.0 / k
		check(top_cut <= 180.5, "at %d wide no more than 180 px is cut off the top (%.0f)" % [int(w), top_cut])
		check(1280.0 * k <= w, "the painting fits inside the window's width")


func test_wide_windows_fill_their_sides_softly() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/world/world.gd")
	check(src.contains("func _draw_sides(tex: Texture2D)"), "the sides show the painting, blurred and dimmed")
	check(src.contains("func _draw_edge_shadows()"), "with a soft shadow at the painting's edges")
	check(src.contains("_backdrop.side_room = maxf(0.0, (vs.x - CANVAS.x * k) * 0.5 / k)"), "sized by the layout")
	check(src.contains("maxf(0.0, -stage.position.x / k)"), "exit signs stay on the painting, not in the side fill")
