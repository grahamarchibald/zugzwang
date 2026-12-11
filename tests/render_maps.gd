extends SceneTree
## Renders every overworld map: a whole-map overview (camera zoomed out) and a normal view at the spawn point.
## Needs a display (xvfb-run). Output dir: SHOT_DIR env or user://shots. MAPS env = comma list to limit.
## Story progress: QUESTS_DONE env = how many quests to mark done first (so gated NPCs, exits and roamers show).
## POS env = "x,y" in tiles to stand somewhere other than the spawn for the normal view.

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var game := root.get_node("Game")
	game.persist = false
	var db := GameDB.get_db()
	var only := OS.get_environment("MAPS")
	var ids: Array = db.maps.keys() if only == "" else Array(only.split(","))
	var done_n := int(OS.get_environment("QUESTS_DONE")) if OS.get_environment("QUESTS_DONE") != "" else 0
	for mid in ids:
		var c := CharacterData.create("Aldric", "paladin")
		c.appearance = {"skin": "#c99872", "hair": "#a0622c"}
		for i in mini(done_n, db.quests.size()):
			c.quests_done.append(db.quests[i]["id"])
		c.map_id = mid
		var pos := OS.get_environment("POS")
		if pos != "":
			c.map_pos = Vector2(float(pos.get_slice(",", 0)), float(pos.get_slice(",", 1)))
		game.character = c
		game.arrived = false
		change_scene_to_file("res://scenes/world.tscn")
		await _frames(6)
		var world := current_scene
		await _frames(20)
		await _shot("map_%s_view" % mid)
		# Overview: zoom out to fit the whole map.
		var cam: Camera2D = world.camera
		var vp := root.get_visible_rect().size
		var size := Vector2(world.w * world.T, world.h * world.T)
		var z := minf(vp.x / size.x, vp.y / size.y)
		cam.limit_left = -100000
		cam.limit_top = -100000
		cam.limit_right = 100000
		cam.limit_bottom = 100000
		cam.position_smoothing_enabled = false
		cam.zoom = Vector2(z, z)
		cam.offset = Vector2.ZERO
		cam.global_position = size / 2.0
		cam.reparent(world)
		cam.global_position = size / 2.0
		world.hud.visible = false
		await _frames(6)
		await _shot("map_%s_overview" % mid)
	quit(0)


func _shot(shot_name: String) -> void:
	await _frames(3)
	root.get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
