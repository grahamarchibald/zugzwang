extends "res://tests/v73_shots.gd"
## 0.73.3: Settings with "Updates and bugs" (title and Journal) and the new-hero form with the tips box.
## SHOT_DIR=... godot --path . -s res://tests/v733_shots.gd


func _run() -> void:
	await _frames(5)
	game = root.get_node("Game")
	game.persist = false
	change_scene_to_file("res://scenes/main_menu.tscn")
	await _secs(1.0)
	var m: Node = current_scene
	m._show_settings(true)
	await _secs(0.5)
	await _shot("733_title_settings")
	print(m._settings_panel.get_global_rect())
	var row: Node = m._settings_panel.find_child("Support", true, false)
	row.copy_report()
	await _shot("733_copied")
	print("--- report\n", DisplayServer.clipboard_get(), "\n---")
	m._show_settings(false)
	m._show_new_game()
	await _secs(0.5)
	await _shot("733_new_game")
	print(m._new_panel.get_global_rect(), " tips ", m._tips_box.button_pressed)
	var c := CharacterData.create("Sam", "warrior")
	c.level = 12
	var w: Node = await _open("mb_square", c)
	w._toggle_journal()
	await _secs(0.5)
	var tabs: TabContainer = w._journal.find_children("*", "TabContainer", true, false)[0]
	for i in tabs.get_tab_count():
		if tabs.get_tab_title(i) == "Settings":
			tabs.current_tab = i
	await _secs(0.5)
	await _shot("733_journal_settings")
	quit()
