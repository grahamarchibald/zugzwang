extends TestCase
## 0.57 audit: name plates no longer print over each other, check boxes read the same ticked or not, Settings carry
## a Controls list and fit a 720-high title screen, the map centres what you know, exit signs stay on screen in a
## narrow window, the Equipment tab lists what you wear, and a level-10 battle bar fits a 1280-wide screen.

const WORLD := "res://scripts/world/world.gd"
const BATTLE := "res://scripts/ui/battle.gd"


func _world() -> GDScript:
	return load(WORLD) as GDScript


func test_name_plates_of_figures_standing_close_do_not_overlap() -> void:
	var w := _world()
	# Three plates on top of one another (three thugs in a row) and one off by itself.
	var r := Rect2(-110, 7, 220, 36)
	var rects: Array[Rect2] = [r, Rect2(r.position + Vector2(30, -8), r.size), Rect2(r.position + Vector2(60, -16), r.size),
		Rect2(r.position + Vector2(900, 0), r.size)]
	var shifts: Array[Vector2] = w.call("spread_plates", rects)
	check_eq(shifts.size(), 4, "a shift per plate")
	check_eq(shifts[0], Vector2.ZERO, "the nearest figure keeps its plate under its feet")
	check_eq(shifts[3], Vector2.ZERO, "a plate with room stays where it is")
	var placed: Array[Rect2] = []
	for i in rects.size():
		placed.append(Rect2(rects[i].position + shifts[i], rects[i].size))
	for i in placed.size():
		for j in range(i + 1, placed.size()):
			check(not placed[i].intersects(placed[j]), "plates %d and %d no longer overlap" % [i, j])
	for s: Vector2 in shifts:
		check(absf(s.x) <= 100.0 and absf(s.y) <= 2.0 * (r.size.y + 2.0), "a plate stays by its own figure (%s)" % s)


func test_a_screen_actor_draws_its_plate_where_it_was_moved() -> void:
	var a := ScreenActor.new()
	a.display_name = "Schläger der Roten Laterne"
	a.sub_text = "Level 3"
	var r := a.plate_rect()
	check(r.size.x > 150.0 and r.size.y == 36.0, "the plate covers the name and the line under it (%s)" % r)
	a.sub_text = ""
	check_eq(a.plate_rect().size.y, 21.0, "a plate with one line is one line high")
	a.plate_shift = Vector2(24, 23)
	check_eq(a.plate_shift, Vector2(24, 23), "the shift is kept")
	var src := FileAccess.get_file_as_string("res://scripts/world/screen_actor.gd")
	check(src.contains("var y := 22.0 + plate_shift.y"), "the plate is drawn lower by the shift")
	check(src.contains("var text_x := px - w / 2.0"), "and across by it")
	check(FileAccess.get_file_as_string(WORLD).contains("_spread_plates()"), "the world spreads the plates on its tick")
	a.free()


func test_side_exit_signs_stay_on_screen_in_a_narrow_window() -> void:
	var w := _world()
	# The shown part of a 1920-wide painting in a 4:3 window: x 180..1620.
	var right: float = w.call("tag_x", 1850.0, "right", 60.0, 180.0, 1620.0)
	check(right + 60.0 <= 1620.0, "the right-hand sign slides in from the edge (%.0f)" % right)
	var left: float = w.call("tag_x", 70.0, "left", 60.0, 180.0, 1620.0)
	check(left - 60.0 >= 180.0, "the left-hand sign slides in (%.0f)" % left)
	check_eq(w.call("tag_x", 1780.0, "right", 60.0, 0.0, 1920.0), 1780.0, "in a wide window a sign hangs where it always did")
	check_eq(w.call("tag_x", 900.0, "door", 60.0, 1000.0, 1900.0), 900.0, "a door's sign stays over its door")


func test_check_boxes_look_the_same_ticked_or_not() -> void:
	var t := UiKit.make_theme()
	check_eq(t.get_stylebox("normal", "CheckBox"), t.get_stylebox("pressed", "CheckBox"), "one plaque, ticked or not")
	check_eq(t.get_color("font_color", "CheckBox"), t.get_color("font_pressed_color", "CheckBox"), "one colour of lettering")
	check_eq(t.get_color("font_color", "CheckBox"), UiKit.BUTTON_TEXT, "light lettering on the dark plaque")
	check(t.has_icon("unchecked", "CheckBox"), "an empty box with a light rim, not Godot's dark one")
	var vs := VisualSettings.new()
	for box: Node in vs.get_children():
		if box is CheckBox:
			check(not (box as CheckBox).has_theme_color_override("font_color"), "%s takes the theme's colours" % box.name)
			check((box as CheckBox).text.length() <= 26, "%s has a short name (%s)" % [box.name, (box as CheckBox).text])
			check((box as CheckBox).tooltip_text != "", "%s says what it does when hovered" % box.name)
	vs.free()


func test_settings_list_the_controls() -> void:
	var keys: Array = []
	for group: Array in SettingsView.CONTROLS:
		for row: Array in group[1]:
			keys.append(String(row[0]))
	for k: String in ["J", "T", "M", "R", "H", "Esc", "F11", "Tab", "K", "L", "G"]:
		check(keys.has(k), "the Controls list has %s" % k)
	var sv := SettingsView.new()
	check(sv.find_child("Controls", true, false) != null, "Settings show the Controls")
	check_eq(sv.get_child_count(), 3, "Sound, Visuals, Controls side by side")
	sv.free()
	check(FileAccess.get_file_as_string("res://scripts/ui/journal.gd").contains("v.add_child(SettingsView.new())"), "the journal's Settings tab is the same page")


func test_title_screen_settings_open_as_their_own_window() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	check(src.contains("_show_settings(true)"), "Settings opens a window")
	check(src.contains("SettingsView.new(UiKit.TEXT, true)"), "with the shared page, compact")
	check(not src.contains("sound.visible = not sound.visible"), "no longer unfolding inside the menu (it ran off a 720 screen)")
	check(src.contains("KEY_ESCAPE and _settings_panel.visible"), "Esc closes it")


func test_the_map_centres_the_screens_you_know() -> void:
	var c := CharacterData.create("Ana", CharacterData.WANDERER)
	c.visit("abbey_yard")
	var view := WorldMapView.new(c, "abbey_yard")
	var board: Control = WorldMapView.Board.new(view)
	board.size = Vector2(1140, 470)
	var o: Vector2 = board.call("_origin")
	var lo := Vector2(INF, INF)
	var hi := -lo
	var db := GameDB.get_db()
	for sid: String in db.maps.keys():
		if view.screen_state(sid) != "":
			var g: Array = db.maps[sid]["grid"]
			lo = lo.min(Vector2(float(g[0]), float(g[1])))
			hi = hi.max(Vector2(float(g[0]), float(g[1])))
	var cell: Vector2 = WorldMapView.Board.CELL
	var mid := o + (lo + hi + Vector2.ONE) * cell / 2.0
	check(mid.distance_to(board.size / 2.0) <= 1.0, "what you know sits in the middle of the board (%s)" % mid)
	board.free()
	view.free()


func test_the_equipment_tab_lists_what_you_wear() -> void:
	var c := Playtest.build("paladin", 3, "", "shop", "auto", "normal", 0)
	var noop := func(_a: Variant = null) -> void: pass
	var ev := EquipmentView.new(c, noop, noop, noop)
	ev._build_ui()
	var worn: Node = ev.find_child("WornOverview", true, false)
	check(worn != null, "with nothing picked, the panel lists your gear")
	if worn != null:
		for slot: String in CharacterData.SLOTS:
			check(worn.find_child("worn_" + slot, true, false) != null, "a row for %s" % slot)
	check_eq(EquipmentView.BAG_COLS, 9, "the bag fills its panel")
	ev.free()


func test_a_level_10_action_bar_fits_a_1280_screen() -> void:
	var b := load(BATTLE) as GDScript
	for cols in range(5, 11):
		var gap := 5 if cols >= 9 else 6
		var px: int = b.call("bar_slot_px", 1280.0, cols, gap)
		var row := 220 + (2 * px + gap) + cols * px + (cols - 1) * gap + 132 + 4 * 12
		check(row + 24 + 16 <= 1280, "%d columns: %d px squares, the bar is %d px" % [cols, px, row + 40])
	check_eq(b.call("bar_slot_px", 1920.0, 8, 6), 80, "full-size squares on a wide screen")
	var src := FileAccess.get_file_as_string(BATTLE)
	check(src.contains('b.add_theme_stylebox_override("normal", UiKit._box(UiKit.WOOD, UiKit.WOOD_DARK, 3, 3, 1))'),
		"the Chronicle's little buttons are slim, so the log keeps its 220 px")
