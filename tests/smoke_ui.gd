extends SceneTree
## Headless UI smoke test: builds every screen and plays one full battle per class through the real battle scene.
##   godot --headless --path . -s res://tests/smoke_ui.gd

var _errors: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var game := root.get_node("Game")
	game.persist = false

	# Main menu.
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(3)
	menu._show_new_game()
	menu._select_class("mage")
	await _frames(2)
	menu.queue_free()

	for cid in ["warrior", "paladin", "mage"]:
		game.character = CharacterData.create("Smoke", cid)
		game.character.level = 5
		game.character.add_item("iron_shield")
		# Hub: exercise every handler.
		var hub: Control = load("res://scenes/hub.tscn").instantiate()
		root.add_child(hub)
		await _frames(3)
		hub._on_allocate(GameDB.get_db().get_class_def(cid)["stat_priority"][0])
		hub._on_learn(game.character.talent_tree()["nodes"][0]["id"])
		hub._on_equip("iron_shield")
		hub._on_unequip("trinket")
		for i in 5:
			hub._tabs.current_tab = i
			await _frames(2)
		hub.queue_free()
		await _frames(2)

		# Battle: AutoPilot presses the buttons.
		game.current_enemy_id = "bandit_thug"
		var battle: Control = load("res://scenes/battle.tscn").instantiate()
		root.add_child(battle)
		battle.speed = 40.0
		var frames := 0
		while not battle.engine.over and frames < 6000:
			if battle._waiting_input:
				battle._on_action_pressed(AutoPilot.choose(battle.engine, battle.player))
			await process_frame
			frames += 1
		await _frames(30)
		if not battle.engine.over:
			_errors.append("%s battle did not finish" % cid)
		if battle._overlay == null:
			_errors.append("%s results overlay missing" % cid)
		print("%s: battle finished=%s winner_team=%d rounds=%d frames=%d" % [cid, battle.engine.over, battle.engine.winner_team, battle.engine.round_num, frames])
		battle.queue_free()
		await _frames(2)

	for e in _errors:
		printerr("SMOKE FAIL: ", e)
	print("smoke test: %s" % ("OK" if _errors.is_empty() else "FAILED"))
	quit(0 if _errors.is_empty() else 1)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
