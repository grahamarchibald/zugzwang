extends SceneTree
## Screenshots for 0.29 (needs a display; e.g. xvfb-run): Eisenfurt, the Duel Hall, its ladder board and
## quartermaster, and a duel. Output dir: SHOT_DIR env or user://shots.

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(10)
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved " + name)


func _run() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	game.persist = false
	var c := Playtest.build("warrior", 10, "hunter", "shop", "auto", "normal", 1)
	c.char_name = "Aldric"
	c.appearance = {"skin": "#c99872", "hair": "#a0622c", "beard": "short"}
	c.map_id = "ef_quay"
	c.map_pos = Vector2(640, 730)
	game.character = c
	game.playtest = false
	game.arrived = true
	game.goto_world()
	await _frames(6)
	await _shot("29_eisenfurt")
	game.travel("ef_hall", [330, 740])
	await _frames(6)
	await _shot("29_hall")
	# A Springer part-way up: the Bauer tier cleared, two Springer challengers beaten, Falk's first bout waiting.
	DuelHall.join(c)
	var t := 1765152000.0 + 2 * 7 * 86400.0
	for id in DuelHall.tier(0)["challengers"]:
		DuelHall.finish(c, {"kind": "ladder", "id": id}, true, t)
	DuelHall.finish(c, {"kind": "ladder", "id": DuelHall.tier(0)["holder"]}, true, t)
	for id in (DuelHall.tier(1)["challengers"] as Array).slice(0, 2):
		DuelHall.finish(c, {"kind": "ladder", "id": id}, true, t)
	var world: Node = current_scene
	world._open_hall("ladder")
	await _frames(4)
	await _shot("29_ladder")
	var hall: DuelHallPanel = null
	for ch in world._ui.get_children():
		if ch is DuelHallPanel:
			hall = ch
	c.duel["marken"] = 120
	hall.tab = "quartermaster"
	hall.refresh()
	await _shot("29_quartermaster")
	game.start_duel({"kind": "ladder", "id": DuelHall.tier(1)["challengers"][2]})
	await _frames(6)
	var battle: Node = current_scene
	battle.speed = 6.0
	var frames := 0
	while frames < 900 and battle.engine.round_num < 3:
		if battle._waiting_input:
			battle._on_action_pressed(AutoPilot.choose(battle.engine, battle.player))
		await process_frame
		frames += 1
	await _shot("29_duel")
	quit(0)
