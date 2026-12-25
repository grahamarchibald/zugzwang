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


func test_front_arm_hangs_from_the_shoulder_not_the_chin() -> void:
	# 0.55.3: in profile the shoulders sit under the neck; the drawn rig had them either side of it.
	var f := ArtFigure.humanoid({"armor": "leather", "build": "m", "main": "club", "off": "none", "helm": "none"})
	f._build()
	var head := f.joint("head").position
	var front := f.joint("front_upper").position
	var back := f.joint("back_upper").position
	check(front.x - head.x <= 5.0, "front shoulder at most 5 units ahead of the neck (%.1f)" % (front.x - head.x))
	check(head.x - back.x <= 14.0, "back shoulder at most 14 units behind the neck (%.1f)" % (head.x - back.x))
	check(f.joint("pauldron").position.distance_to(front) < 2.0, "the pauldron sits on the front shoulder")
	# 0.55.5: the arm hangs from the socket painted on the torso, below and behind the collar, not from under the chin
	check(front.y - head.y >= 12.0, "the front shoulder is well below the neck (%.1f)" % (front.y - head.y))
	check(front.x < head.x, "the front shoulder is behind the throat (%.1f)" % (front.x - head.x))
	f.free()


func test_an_outfit_can_move_its_shoulder_to_its_painted_socket() -> void:
	ArtFigure.skins_setting = true
	var plain := ArtFigure.humanoid({"armor": "cloth", "tier": 1, "build": "m", "main": "none", "off": "none"})
	plain._build()
	var robe := ArtFigure.humanoid({"armor": "cloth", "tier": 2, "build": "m", "main": "none", "off": "none"})
	robe._build()
	check_eq(robe.skin_name, "cloth_t2_m", "the tier-2 robe is the painted set")
	# 0.66: the profile repaint of this robe has its socket in the usual place, so lend its set a shift for the test
	var robe_set := ArtFigure.load_skin("cloth_t2_m")
	var had: Variant = robe_set.get("joint_shift")
	robe_set["joint_shift"] = {"front_upper": [-10, 11]}
	var shift: Dictionary = robe_set["joint_shift"]
	robe.free()
	robe = ArtFigure.humanoid({"armor": "cloth", "tier": 2, "build": "m", "main": "none", "off": "none"})
	robe._build()
	var d := robe.joint("front_upper").position - plain.joint("front_upper").position
	check(d.distance_to(Vector2(shift["front_upper"][0], shift["front_upper"][1])) < 0.5,
		"the shift moves the shoulder of that outfit only (%s)" % d)
	if had == null:
		robe_set.erase("joint_shift")
	else:
		robe_set["joint_shift"] = had
	plain.free()
	robe.free()
	ArtFigure.skins_setting = null


func test_the_inn_tables_are_not_walkable() -> void:
	var inn: Dictionary = _maps()["mb_inn"]
	check(not (inn.get("no_walk", []) as Array).is_empty(), "the inn marks its tables as no-walk")
	var g := Walkable.from_map(inn)   # 0.63: the inn's tables are one of the screen's props
	var p := g.free_point(Vector2(200, 700))
	check(p.y > 758.0 or p.x > 438.0, "a step among the tables lands beside or in front of them (%s)" % p)
	check_eq(g.free_point(Vector2(600, 720)), Vector2(600, 720), "the open floor is untouched")


func test_talents_tab_is_an_icon_tree_with_a_detail_panel() -> void:
	var c := Playtest.build("warrior", 6, "", "story", "auto", "normal")
	c.talents.clear()
	CharacterViews.talent_pick = ""
	var learned: Array = []
	var board := CharacterViews.talent_board(c, func(id: String) -> void: learned.append(id))
	var tree: TalentTreeView = board.get_child(0)
	check(tree.select_mode, "the hero screen's tree picks, it does not learn on click")
	check(c.can_learn_talent(CharacterViews.talent_pick)["ok"], "it opens on a talent that can be learned now")
	tree._build()
	var first: Button = null
	for ch in tree.get_children():
		if ch is Button and ch.get_meta("node_id") != CharacterViews.talent_pick:
			first = ch
			break
	first.pressed.emit()
	check_eq(CharacterViews.talent_pick, String(first.get_meta("node_id")), "clicking an icon picks it for the panel")
	check(learned.is_empty(), "picking does not spend a point")
	board.free()
