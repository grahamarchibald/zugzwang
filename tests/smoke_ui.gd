extends SceneTree
## Headless UI smoke test: builds every screen and plays real quests (dialogue, battles, a choice, rewards)
## through the actual scenes for each class.
##   godot --headless --path . -s res://tests/smoke_ui.gd

var _errors: Array = []
var game: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	game = root.get_node("Game")
	game.persist = false

	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(3)
	menu._show_new_game()
	menu._select_class("mage")
	menu._cycle_look("hair", 1)
	await _frames(2)
	menu.queue_free()

	for cid in ["warrior", "paladin", "mage"]:
		var c := CharacterData.create("Smoke", cid)
		game.character = c
		# Story: first quest start to finish, then the Jory branch (has a choice).
		for qid in ["q_priory", "q_dig_site", "q_hollowdeep", "q_report", "q_jory"]:
			await _play_quest(qid)
			if c.quest_status(qid) != "done":
				_errors.append("%s: quest %s not completed (status %s)" % [cid, qid, c.quest_status(qid)])
				break
		if not (c.has_flag("jory_captured") or c.has_flag("jory_bounty")):
			_errors.append("%s: Jory choice flag not set" % cid)
		print("%s: level %d, quests done %s, patrols %d" % [cid, c.level, str(c.quests_done), c.patrols().size()])

		# Hub: every tab and handler.
		c.add_item("iron_shield")
		var hub: Control = load("res://scenes/hub.tscn").instantiate()
		root.add_child(hub)
		await _frames(3)
		hub._on_allocate(GameDB.get_db().get_class_def(cid)["stat_priority"][0])
		hub._on_learn(c.talent_tree()["nodes"][0]["id"])
		hub._on_equip("iron_shield")
		hub._on_unequip("trinket")
		for i in 6:
			hub._tabs.current_tab = i
			await _frames(2)
		hub.queue_free()
		await _frames(2)

	for e in _errors:
		printerr("SMOKE FAIL: ", e)
	print("smoke test: %s" % ("OK" if _errors.is_empty() else "FAILED"))
	quit(0 if _errors.is_empty() else 1)


## Drives the story scene (and battle scenes for battle steps) until the quest is done.
func _play_quest(qid: String) -> void:
	var c: CharacterData = game.character
	var guard := 0
	while c.quest_status(qid) != "done" and guard < 40:
		guard += 1
		var step := c.current_step(qid)
		if step.get("type", "") == "battle":
			await _play_battle(step["enemy"], int(step.get("level", 0)), qid)
			continue
		game.current_quest_id = qid
		var story: Control = load("res://scenes/story.tscn").instantiate()
		root.add_child(story)
		await _frames(2)
		var inner := 0
		while inner < 60:
			inner += 1
			var st := c.current_step(qid)
			if c.quest_status(qid) == "done" or st.get("type", "") == "battle":
				break
			if not story._lines.is_empty() and story._line_i < story._lines.size():
				story._next_line()  # first press completes the typewriter text
				story._next_line()
			elif st.get("type", "") == "choice":
				story._choose(0)
			await _frames(1)
		story.queue_free()
		await _frames(2)


func _play_battle(enemy_id: String, level: int, qid: String) -> void:
	game.current_enemy_id = enemy_id
	game.current_enemy_level = level
	game.current_quest_id = qid
	var battle: Control = load("res://scenes/battle.tscn").instantiate()
	root.add_child(battle)
	battle.speed = 40.0
	var frames := 0
	var opened_book := false
	while not battle.engine.over and frames < 6000:
		if battle._waiting_input and not opened_book:
			opened_book = true
			battle._toggle_spellbook()
			await _frames(3)
			if battle._spellbook == null:
				_errors.append("spellbook did not open vs %s" % enemy_id)
			battle._toggle_spellbook()
		if battle._waiting_input:
			battle._on_action_pressed(AutoPilot.choose(battle.engine, battle.player))
		await process_frame
		frames += 1
	await _frames(30)
	if not battle.engine.over:
		_errors.append("battle vs %s did not finish" % enemy_id)
	if battle._overlay == null:
		_errors.append("results overlay missing vs %s" % enemy_id)
	battle.queue_free()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
