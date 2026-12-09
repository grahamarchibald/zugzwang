extends SceneTree
## Headless UI smoke test: plays the opening quests through the real scenes for each class, the way a player
## would: walk (click-to-move pathing) to the quest giver or battle spot, talk through the StoryPanel, fight in the
## battle scene, come back to the map. Also fights a roaming foe, and opens the Journal (every tab) and the menu.
##   godot --headless --path . -s res://tests/smoke_ui.gd

const QUESTS := ["q_priory", "q_dig_site", "q_hollowdeep", "q_report", "q_jory"]

var _errors: Array = []
var game: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	game = root.get_node("Game")
	game.persist = false
	Engine.time_scale = 4.0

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
		game.defeated_roamers.clear()
		game.arrived = true
		game.goto_world()
		await _frames(4)
		for qid in QUESTS:
			await _play_quest(qid)
			if c.quest_status(qid) != "done":
				_errors.append("%s: quest %s not completed (status %s, step %d)" % [cid, qid, c.quest_status(qid), c._step_index(qid)])
				break
		if not (c.has_flag("jory_captured") or c.has_flag("jory_bounty")):
			_errors.append("%s: Jory choice flag not set" % cid)
		print("%s: level %d, map %s, quests done %s" % [cid, c.level, c.map_id, str(c.quests_done)])
		if cid == "warrior":
			await _fight_roamer()
		await _journal_and_menu(cid)

	Engine.time_scale = 1.0
	for e in _errors:
		printerr("SMOKE FAIL: ", e)
	print("smoke test: %s" % ("OK" if _errors.is_empty() else "FAILED"))
	quit(0 if _errors.is_empty() else 1)


func _is_world(n: Node) -> bool:
	return n != null and n.get_script() != null and String(n.get_script().resource_path).ends_with("world/world.gd")


func _is_battle(n: Node) -> bool:
	return n != null and n.get_script() != null and String(n.get_script().resource_path).ends_with("ui/battle.gd")


func _panel(world: Node) -> Node:
	for ch in world._ui.get_children():
		if ch.has_method("chatter") and not ch.is_queued_for_deletion():
			return ch
	return null


## Plays one quest to completion from wherever the character is.
func _play_quest(qid: String) -> void:
	var c: CharacterData = game.character
	var guard := 0
	while c.quest_status(qid) != "done" and guard < 400:
		guard += 1
		var scene := current_scene
		if OS.get_environment("SMOKE_DEBUG") != "":
			print("  [%s] guard %d scene %s busy %s step %d" % [qid, guard, scene.name if scene else "null", str(scene._busy) if _is_world(scene) else "-", c._step_index(qid)])
		if _is_battle(scene):
			await _drive_battle(scene)
			continue
		if not _is_world(scene) or not scene.is_node_ready():
			await _frames(2)
			continue
		var world := scene
		if world._busy:
			var panel := _panel(world)
			if panel != null:
				_press_last_button(panel)
			await _frames(2)
			continue
		var q := GameDB.get_db().get_quest(qid)
		var who := CharacterData.step_npc(q, c._step_index(qid))
		var target: Node2D = null
		var want_map := ""
		if who == "" or who == "@spot":
			for s in c.active_spots(world.map_id):
				if s["quest"] == qid:
					want_map = world.map_id
			if want_map == "":
				want_map = _spot_map(qid)
			if want_map == world.map_id:
				for a in world._actors:
					if a.kind == "spot" and a.data["quest"] == qid:
						target = a
		elif who == "auto":
			world._check_auto_story()
			await _frames(2)
			continue
		else:
			want_map = c.find_npc(who).get("map", "")
			if want_map == world.map_id:
				for a in world._actors:
					if a.kind == "npc" and a.speaker == who:
						target = a
		if OS.get_environment("SMOKE_DEBUG") != "":
			print("     who=%s map=%s want=%s target=%s spots=%s" % [who, world.map_id, want_map, str(target), str(c.active_spots(world.map_id))])
		if want_map == "":
			_errors.append("%s: nowhere to go for step %d (%s)" % [qid, c._step_index(qid), who])
			return
		if want_map != world.map_id:
			game.travel(want_map)
			await _frames(4)
			continue
		if target == null:
			_errors.append("%s: target for step %d not on %s" % [qid, c._step_index(qid), want_map])
			return
		await _walk_to(world, target)


func _spot_map(qid: String) -> String:
	var c: CharacterData = game.character
	var q := GameDB.get_db().get_quest(qid)
	var steps: Array = q["steps"]
	for i in range(c._step_index(qid), steps.size()):
		if steps[i].get("type", "") == "battle":
			return steps[i].get("map", "")
	return ""


## Clicks on a target and waits until the player has walked there and the conversation opened.
func _walk_to(world: Node, target: Node2D) -> void:
	world._click_to(target.position)
	var frames := 0
	while frames < 4000:
		await process_frame
		frames += 1
		if current_scene != world or world._busy:
			return
		if world._path.is_empty() and world._pending_target == null:
			break
	if current_scene == world and not world._busy:
		var label: String = target.display_name if target is WorldActor else str(target)
		_errors.append("could not reach %s on %s from %s" % [label, world.map_id, str(world._tile_of(world.player.position))])
		# Unstick: interact directly so the rest of the run can continue.
		world._interact(target)


func _press_last_button(panel: Node) -> void:
	var btns: Array = panel._buttons.get_children().filter(func(b): return not b.is_queued_for_deletion())
	if btns.is_empty():
		return
	(btns[-1] as Button).pressed.emit()


func _drive_battle(battle: Node) -> void:
	battle.speed = 40.0
	var frames := 0
	var opened_book := false
	while not battle.engine.over and frames < 6000:
		if battle._waiting_input and not opened_book:
			opened_book = true
			battle._toggle_spellbook()
			await _frames(3)
			if battle._spellbook == null:
				_errors.append("spellbook did not open vs %s" % battle.enemy_id)
			battle._toggle_spellbook()
		if battle._waiting_input:
			battle._on_action_pressed(AutoPilot.choose(battle.engine, battle.player))
		await process_frame
		frames += 1
	await _frames(30)
	if not battle.engine.over:
		_errors.append("battle vs %s did not finish" % battle.enemy_id)
	if battle._overlay == null:
		_errors.append("results overlay missing vs %s" % battle.enemy_id)
	var lost: bool = battle.engine.winner_team != 0
	if lost:
		game.retry_battle()
	else:
		game.goto_world()
	await _frames(4)


## Teleports next to a roaming foe on Ashford and lets it start a battle.
func _fight_roamer() -> void:
	game.travel("ashford")
	await _frames(4)
	var world := current_scene
	if not _is_world(world) or world._roamers.is_empty():
		_errors.append("no roamers on Ashford")
		return
	var key: String = world._roamers.keys()[0]
	var r: WorldActor = world._roamers[key]
	world._grace = 0.0
	world.player.position = r.position + Vector2(18, 0)
	var frames := 0
	while not _is_battle(current_scene) and frames < 120:
		await process_frame
		frames += 1
	if not _is_battle(current_scene):
		_errors.append("touching a roamer did not start a battle")
		return
	await _drive_battle(current_scene)
	if not game.defeated_roamers.has(key):
		_errors.append("roamer %s not marked defeated (lost?)" % key)
	elif _is_world(current_scene) and current_scene._roamers.has(key):
		_errors.append("defeated roamer %s still on the map" % key)


func _journal_and_menu(cid: String) -> void:
	var c: CharacterData = game.character
	var world := current_scene
	if not _is_world(world):
		game.goto_world()
		await _frames(4)
		world = current_scene
	while world._busy and _panel(world) != null:
		_press_last_button(_panel(world))
		await _frames(2)
	c.add_item("iron_shield")
	world._toggle_journal()
	await _frames(3)
	var j: Node = world._journal
	if j == null:
		_errors.append("%s: journal did not open" % cid)
		return
	j._on_allocate(GameDB.get_db().get_class_def(cid)["stat_priority"][0])
	j._on_learn(c.talent_tree()["nodes"][0]["id"])
	j._on_equip("iron_shield")
	j._on_unequip("trinket")
	for i in j._tabs.get_tab_count():
		j._tabs.current_tab = i
		await _frames(2)
	j.closed.emit()
	await _frames(2)
	if world._journal != null or world._busy:
		_errors.append("%s: journal did not close" % cid)
	world._toggle_menu()
	await _frames(2)
	world._toggle_menu()
	await _frames(2)
	if world._busy:
		_errors.append("%s: menu left the world busy" % cid)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
