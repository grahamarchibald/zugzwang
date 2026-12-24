extends SceneTree
## Screenshots for 0.28 (needs a display; e.g. xvfb-run): a fallen Hardcore hero on the title screen, the difficulty
## picker, and the playtest screen with a sim and an arena report. Saves go to a separate folder.
## Output dir: SHOT_DIR env or user://shots.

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
	await _frames(8)
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved " + name)


func _run() -> void:
	await process_frame
	root.get_node("Game").persist = false
	SaveSystem.slot_dir = "user://shot_slots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SaveSystem.slot_dir))
	for s in range(1, SaveSystem.SLOTS + 1):
		SaveSystem.delete_save(SaveSystem.slot_path(s))
	var a := CharacterData.create("Aldric", "warrior")
	a.level = 6
	a.map_id = "mb_quay"
	a.difficulty = "hardcore"
	for id in ["ironbark_blade", "iron_shield", "golemstone_plate"]:
		a.add_item(id)
		a.equip(id)
	a.appearance = {"skin": "#c99872", "hair": "#a0622c"}
	SaveSystem.save(a, SaveSystem.slot_path(1))
	var b := CharacterData.create("Hilde", "mage")
	b.level = 8
	b.map_id = "lw_den"
	b.difficulty = "hardcore"
	b.appearance = {"build": "f", "hair_style": "braid", "hair": "#d8b468", "skin": "#e8c39e"}
	b.fall("Dire Bear", 8)
	SaveSystem.save(b, SaveSystem.slot_path(2))
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	await _shot("28_fallen")
	menu.call("_show_new_game")
	menu.call("_pick_difficulty", "hardcore")
	await _shot("28_difficulty")
	menu.call("_show_menu")
	PlaytestPanel.setup["class"] = "paladin"
	PlaytestPanel.setup["level"] = 8
	root.get_node("Game").arena_report = {"enemy": "Grave Warden", "level": 9, "won": true, "fled": false, "rounds": 14, "hp_left": 0.31,
		"potions": 1, "dealt": 1210, "taken": 905, "by_skill": {"Judgment": 402, "Righteous Strike": 318,
		"Consecration": 196, "Damage over time": 222, "Rebuke": 72}}
	menu.call("toggle_playtest")
	await _frames(4)
	var panel: PlaytestPanel = menu.get("_playtest")
	for id in ["grey_wolf", "two_knife_jory", "rod_troll"]:
		if panel._sim_labels.has(id):
			panel._sim(id, int(GameDB.get_db().enemies[id].get("level", 1)))
	await _shot("28_playtest")
	for s in range(1, SaveSystem.SLOTS + 1):
		SaveSystem.delete_save(SaveSystem.slot_path(s))
	quit(0)
