extends TestCase
## 0.72.5: the opening over the title's map.

const MENU := "res://scripts/ui/main_menu.gd"


func test_the_opening_ends_on_the_title_map() -> void:
	var cam := MapIntro.camera_at(MapIntro.LENGTH)
	check(cam.is_equal_approx(Vector3(1280, 720, 1)), "the last view is the whole map (%s)" % cam)
	check(is_equal_approx(MapIntro.lamp_at(MapIntro.LENGTH), 1.0), "with the lamp lit, as on the title")
	check(is_equal_approx(MapIntro.lamp_at(MapIntro.LAMP_OUT + 1.0), 0.0), "after it went out")
	var it := MapIntro.new()
	it.playing = false
	it._ready()
	it.size = Vector2(1280, 720)
	it.seek(MapIntro.LENGTH)
	check(is_equal_approx(it._whole.modulate.a, 1.0), "the lettered map is fully there")
	check(it._world.position.length() < 0.6 and is_equal_approx(it._world.scale.x, 0.5), "and fills the window")
	check(it._bars[0].size.y < 0.5 and is_equal_approx(it._black.color.a, 0.0), "without bars")
	for id: String in MapIntro.SHIPS:
		check((it._ships[id] as Sprite2D).position.distance_to(MapIntro.SHIPS[id][0]) < 0.5, "%s is where the map has it" % id)
	it.free()


func test_the_camera_never_jumps_or_leaves_the_map() -> void:
	var last := MapIntro.camera_at(0.0)
	for i in range(1, int(MapIntro.LENGTH * 20.0)):
		var c := MapIntro.camera_at(i / 20.0)
		check(Vector2(c.x - last.x, c.y - last.y).length() < 26.0, "%.2f s: smooth" % (i / 20.0))
		check(c.z >= 1.0 and c.z < 2.6 and Rect2(Vector2.ZERO, MapIntro.MAP).has_point(Vector2(c.x, c.y)), "%.2f s: on the map" % (i / 20.0))
		last = c


func test_lines_can_be_read_and_sounds_exist() -> void:
	var before := 0.0
	for l: Array in MapIntro.LINES:
		check(float(l[0]) >= before, "one line at a time: %s" % l[2])
		var words := String(l[2]).split(" ").size()
		check(float(l[1]) - float(l[0]) > 1.0 + words * 0.24, "time to read: %s" % l[2])
		before = float(l[1])
	check(before < MapIntro.LENGTH, "the last line goes before the end")
	for c: Array in MapIntro.CUES:
		check(ResourceLoader.exists("res://assets/sfx/%s.wav" % c[1]), "sound %s" % c[1])
	check(ResourceLoader.exists("res://assets/sfx/stamp.wav"), "the seal's stamp")


func test_it_never_plays_in_tests_and_can_be_seen_again() -> void:
	check(not MapIntro.due(), "never without a screen")
	var src := FileAccess.get_file_as_string(MENU)
	check(src.contains("Play the opening"), "Settings on the title plays it again")
	check(src.contains("MapIntro.due()"), "and the first start by itself")
