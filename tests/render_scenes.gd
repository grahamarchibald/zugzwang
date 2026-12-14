extends SceneTree
## Rasterizes every exploration screen painting (art/scenes/*.svg) to PNG, with the layout from data/maps.json drawn
## over it when SCENE_GUIDES=1 (floor band, door rectangles, NPCs, foes and story battle spots). Runs headless.
##   godot --headless --path . -s res://tests/render_scenes.gd     (SHOT_DIR, SCENE_SCALE=0.5, SCENE_ONLY=a,b)


func _initialize() -> void:
	var out_dir := OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var k := float(OS.get_environment("SCENE_SCALE")) if OS.get_environment("SCENE_SCALE") != "" else 0.5
	var guides := OS.get_environment("SCENE_GUIDES") == "1"
	var only := OS.get_environment("SCENE_ONLY").split(",", false)
	var db := GameDB.get_db()
	for sid: String in db.maps.keys():
		if not only.is_empty() and not sid in only:
			continue
		var img := Image.new()
		if img.load_svg_from_string(Scenery.painting_svg(sid), k) != OK:
			push_error("cannot rasterize " + sid)
			continue
		if guides:
			_guides(img, db.maps[sid], sid, k)
		img.save_png(out_dir.path_join("scene_%s.png" % sid))
		print("saved ", sid)
	quit(0)


func _guides(img: Image, m: Dictionary, sid: String, k: float) -> void:
	var fl: Array = m["floor"]
	_rect(img, Rect2(fl[0], fl[1], fl[2] - fl[0], fl[3] - fl[1]), k, Color(1, 1, 0, 0.8))
	for e: Dictionary in m["exits"]:
		if e["side"] == "door":
			var r: Array = e["rect"]
			_rect(img, Rect2(r[0], r[1], r[2], r[3]), k, Color(0, 1, 1))
	for n: Dictionary in m["npcs"]:
		_dot(img, n["at"], k, Color(0.3, 1, 0.3))
	for f: Dictionary in m["foes"]:
		_dot(img, f["at"], k, Color(1, 0.3, 0.3))
	for q in GameDB.get_db().quests:
		for st: Dictionary in q["steps"]:
			if st.get("map", "") == sid:
				_dot(img, st["at"], k, Color(1, 0.3, 1))


func _rect(img: Image, r: Rect2, k: float, col: Color) -> void:
	var s := Rect2(r.position * k, r.size * k)
	for x in range(int(s.position.x), int(s.end.x)):
		for y: int in [int(s.position.y), int(s.end.y) - 1]:
			if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
				img.set_pixel(x, y, col)
	for y in range(int(s.position.y), int(s.end.y)):
		for x: int in [int(s.position.x), int(s.end.x) - 1]:
			if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
				img.set_pixel(x, y, col)


func _dot(img: Image, at: Array, k: float, col: Color) -> void:
	var c := Vector2(float(at[0]), float(at[1])) * k
	img.fill_rect(Rect2i(int(c.x) - 4, int(c.y) - 4, 9, 9), col)
