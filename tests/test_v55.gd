extends TestCase
## 0.55.2: figures match the Gemini paintings. Each screen carries a figure scale ("fig_scale" in data/maps.json), the
## world figures take it on top of their depth scale, and the painted wolf body has its painted head cut away.


func _maps() -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps.json"))
	return data["maps"]


func test_every_screen_has_a_figure_scale() -> void:
	for mid: String in _maps():
		var m: Dictionary = _maps()[mid]
		check(m.has("fig_scale"), "%s has a figure scale" % mid)
		var k := float(m.get("fig_scale", 0.0))
		check(k >= 0.9 and k <= 2.0, "%s: figure scale %.2f is between 0.9 and 2" % [mid, k])


func test_close_framed_rooms_scale_figures_up() -> void:
	var m := _maps()
	for mid: String in ["abbey_cellar", "gp_hold", "mb_inn"]:   # barrels, chests and tables painted near the camera
		check(float(m[mid]["fig_scale"]) >= 1.4, "%s scales its figures up" % mid)


func test_depth_scale_takes_the_screen_scale() -> void:
	var actor: GDScript = load("res://scripts/world/screen_actor.gd")
	var keep: float = actor.get("map_scale")
	actor.set("map_scale", 1.0)
	var plain: float = actor.call("depth_scale", 700.0)
	actor.set("map_scale", 1.5)
	var big: float = actor.call("depth_scale", 700.0)
	actor.set("map_scale", keep)
	check(absf(big - plain * 1.5) < 0.001, "depth scale x1.5 on a 1.5 screen (%.3f vs %.3f)" % [big, plain])


func test_the_wolf_body_has_no_painted_head() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/art/painted/lib/wolf_body.png"))
	var w := img.get_width()
	var h := img.get_height()
	var solid := 0
	var total := 0
	for y: int in range(0, h / 2, 3):   # the top-right corner, where the painted head was
		for x: int in range(int(w * 0.85), w, 3):
			total += 1
			if img.get_pixel(x, y).a > 0.5:
				solid += 1
	check(solid < total / 10, "the wolf body's top-right corner is empty (%d of %d solid)" % [solid, total])
