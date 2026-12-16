extends SceneTree
## Headless UI smoke test: plays the opening quests through the real scenes for each class, the way a player
## would: click the quest giver or battle spot (the player walks there), talk through the StoryPanel, fight in the
## battle scene, come back to the screen. Also walks off a screen edge, rests with a healer, fights a roaming foe,
## and opens the Journal (every tab), the map and the menu.
##   godot --headless --path . -s res://tests/smoke_ui.gd

const QUESTS := ["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper", "q_jory", "q_kit"]
const PICK := {"warrior": "sword", "paladin": "shield", "mage": "staff"}
var _want_class := ""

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
	menu._cycle_look("hair", 1)
	await _frames(2)
	menu.queue_free()

	for cid in ["warrior", "paladin", "mage"]:
		var c := CharacterData.create("Smoke", CharacterData.WANDERER)
		c.difficulty = "story"   # this walks the UI, it does not test balance; the scripted hero must not lose
		_want_class = cid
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
		if c.class_id != cid:
			_errors.append("chose %s in the armoury but became %s" % [cid, c.class_id])
		if not (c.has_flag("jory_captured") or c.has_flag("jory_bounty")):
			_errors.append("%s: Jörg choice flag not set" % cid)
		if c.spec_id == "" or not c.equipped.values().has(c.spec_def().get("kit", "?")):
			_errors.append("%s: no specialisation (or its kit) after The Second Piece" % cid)
		print("%s: level %d, spec %s, map %s, quests done %s" % [cid, c.level, c.spec_id, c.map_id, str(c.quests_done)])
		if cid == "warrior":
			await _walk_off_edge()
			await _rest_with_healer()
			await _rast()
			await _fight_roamer()
			await _visit_shop()
			await _duel_hall()
		await _journal_and_menu(cid)

	await _playtest()
	Engine.time_scale = 1.0
	for e in _errors:
		printerr("SMOKE FAIL: ", e)
	print("smoke test: %s" % ("OK" if _errors.is_empty() else "FAILED"))
	quit(0 if _errors.is_empty() else 1)


## Playtest mode: the F9 screen opens and runs a sim, a playtest hero explores (tools on F9) and comes back.
func _playtest() -> void:
	var game: Node = root.get_node("Game")
	game.goto_menu()
	await _frames(4)
	var menu: Node = root.get_tree().current_scene
	menu.toggle_playtest()
	await _frames(3)
	var panel: PlaytestPanel = menu._playtest
	if panel == null or panel.hero == null:
		_errors.append("playtest: the F9 screen did not open")
		return
	panel._sim("grey_wolf", 2)
	if not String(panel._sim_labels["grey_wolf"].text).contains("wins"):
		_errors.append("playtest: Sim x20 showed nothing")
	game.start_playtest(Playtest.build("mage", 6))
	await _frames(6)
	var world: Node = root.get_tree().current_scene
	if not _is_world(world) or not String(world.hud.screen_name).begins_with("PLAYTEST"):
		_errors.append("playtest: the world did not open as a playtest")
		return
	world._toggle_tools()
	await _frames(2)
	world._tool_level(1)
	if game.character.level != 7:
		_errors.append("playtest: Level +1 did not work")
	world._toggle_tools()
	game.back_to_playtest()
	await _frames(6)
	if not is_instance_valid(root.get_tree().current_scene._playtest):
		_errors.append("playtest: did not come back to the playtest screen")
	print("playtest: ok")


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
		c.restore()   # the smoke test does not wait for health to come back between fights
		AutoPilot.spend_talents(c)
		if world._busy:
			var panel := _panel(world)
			if panel != null:
				if not _press_button_with(panel, PICK.get(_want_class, "?")):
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
	world.click_at(target.position + Vector2(0, -40))
	var frames := 0
	while frames < 4000:
		await process_frame
		frames += 1
		if current_scene != world or world._busy:
			return
		if world.player.goal == null and world._pending.is_empty():
			break
	if current_scene == world and not world._busy:
		_errors.append("could not reach %s on %s from %s" % [target.display_name, world.map_id, str(world.player.position)])
		# Unstick: interact directly so the rest of the run can continue.
		world._interact(target)


## Clicks the right edge of the Abbey yard and checks that the player walks over to Mühlbach's gate.
func _walk_off_edge() -> void:
	game.travel("abbey_yard")
	await _frames(4)
	var world := current_scene
	world.click_at(Vector2(1260, 720))
	var frames := 0
	while frames < 3000 and current_scene == world:
		await process_frame
		frames += 1
	await _frames(4)
	if not _is_world(current_scene) or current_scene.map_id != "mb_road":
		_errors.append("walking off the yard's right edge did not reach mb_road")
	elif current_scene.player.position.x > 300:
		_errors.append("arrived at mb_road away from its left edge (%s)" % str(current_scene.player.position))


## Hurt, then talk to Sister Walburga: health comes back at once.
func _rest_with_healer() -> void:
	var c: CharacterData = game.character
	game.travel("abbey_garden")
	await _frames(4)
	var world := current_scene
	c.hp_frac = 0.3
	var wenna: Node2D = null
	for a in world._actors:
		if a.speaker == "wenna":
			wenna = a
	if wenna == null:
		_errors.append("Sister Walburga is not in the garden")
		return
	await _walk_to(world, wenna)
	await _frames(2)
	if not c.is_rested():
		_errors.append("talking to the healer did not restore health (%.2f)" % c.hp_frac)
	while world._busy and _panel(world) != null:
		_press_last_button(_panel(world))
		await _frames(2)


## Rast: hurt, open it from the HUD, answer every question right (heals), then once more all wrong (heals nothing).
func _rast() -> void:
	var c: CharacterData = game.character
	var world := current_scene
	if not _is_world(world):
		_errors.append("Rast: not in the world")
		return
	c.hp_frac = 0.1
	world.hud.refresh_vitals()
	if not world.hud._rast_btn.visible:
		_errors.append("Rast button hidden while hurt")
	world.hud._rast_btn.pressed.emit()
	await _frames(2)
	var u: Uebung = world._rast
	if u == null:
		_errors.append("Rast did not open")
		return
	var start := c.hp_frac
	await _frames(30)
	if not is_equal_approx(c.hp_frac, start):
		_errors.append("health recovered on its own during Rast")
	for i in u._round.size():
		if c.is_rested():
			break
		var q: Dictionary = u._round[u._at]
		u._answer(int(q["answer"]), [])
		await _frames(1)
		u._next()
		await _frames(1)
	if not c.is_rested():
		_errors.append("five right answers did not rest the hero (%.2f)" % c.hp_frac)
	u.hide()
	await _frames(3)
	if world._rast != null or world._busy:
		_errors.append("closing Rast left the world busy")
	world.hud.refresh_vitals()
	if world.hud._rast_btn.visible:
		_errors.append("Rast button still shown when rested")
	c.hp_frac = 0.2
	world.open_rast()
	await _frames(2)
	u = world._rast
	for i in u._round.size():
		var q: Dictionary = u._round[u._at]
		u._answer((int(q["answer"]) + 1) % q["options"].size(), [])
		u._next()
		await _frames(1)
	if not is_equal_approx(c.hp_frac, 0.2):
		_errors.append("all wrong answers still healed (%.2f)" % c.hp_frac)
	u.hide()
	await _frames(3)


## Walk to Hiltrud by the gate, buy a potion and a special, wear it if possible, sell something, leave.
func _visit_shop() -> void:
	var c: CharacterData = game.character
	game.travel("mb_road")
	await _frames(4)
	var world := current_scene
	var smith: Node2D = null
	for a in world._actors:
		if a.data.get("shop", "") == "smith":
			smith = a
	if smith == null:
		_errors.append("Hiltrud is not at the gate")
		return
	await _walk_to(world, smith)
	await _frames(3)
	var shop: ShopPanel = null
	for ch in world._ui.get_children():
		if ch is ShopPanel:
			shop = ch
	if shop == null:
		_errors.append("talking to the smith did not open her shop")
		return
	c.credits += 500
	var special: Dictionary = Loot.stock(c, "smith").filter(func(o): return o["special"])[0]
	shop._buy(special)
	if not c.inventory.has(special["id"]):
		_errors.append("buying a special failed")
	shop._tab = "sell"
	shop.refresh()
	var before := c.credits
	if Loot.sell(c, special["id"]) <= 0 or c.credits <= before:
		_errors.append("selling failed")
	shop.closed.emit()
	await _frames(3)
	if world._busy:
		_errors.append("leaving the shop left the world busy")


## Eisenfurt: talk to Gerlinde, fight a Bauer from the ladder board, come back to the hall, buy from Bertram.
func _duel_hall() -> void:
	var c: CharacterData = game.character
	game.travel("ef_hall")
	await _frames(4)
	var world := current_scene
	var gerlinde: Node2D = null
	for a in world._actors:
		if a.data.get("hall", "") == "ladder":
			gerlinde = a
	if gerlinde == null:
		_errors.append("Gerlinde is not in the Duel Hall")
		return
	await _walk_to(world, gerlinde)
	await _frames(3)
	var hall := _hall_panel(world)
	if hall == null:
		_errors.append("talking to Gerlinde did not open the Duel Hall")
		return
	if DuelHall.title(c) != "Bauer of Eisenfurt":
		_errors.append("joining the hall did not make the hero a Bauer (%s)" % DuelHall.title(c))
	var fight: Button = null
	for b in hall.find_children("*", "Button", true, false):
		if String(b.text) == "Fight" and not b.disabled and fight == null:
			fight = b
	if fight == null:
		_errors.append("the ladder board has no Fight button")
		return
	c.hp_frac = 0.5   # a bout is fought at full health in the ring and must leave this alone
	fight.pressed.emit()
	await _frames(6)
	var battle := current_scene
	if not _is_battle(battle) or game.duel.is_empty():
		_errors.append("Fight did not start a duel")
		return
	if battle.player.hp != battle.player.max_hp:
		_errors.append("the hero did not enter the ring at full health")
	await _drive_battle(battle)
	if _is_battle(current_scene):
		await _drive_battle(current_scene)   # lost once: the retry
	await _frames(6)
	world = current_scene
	if not _is_world(world) or _hall_panel(world) == null:
		_errors.append("after the bout the hall did not open again")
		return
	if int(c.duel.get("wins", 0)) < 1 or DuelHall.marken(c) <= 0:
		_errors.append("a duel win was not recorded (wins %d, Marken %d)" % [int(c.duel.get("wins", 0)), DuelHall.marken(c)])
	if c.hp_frac < 0.5 - 0.001:   # (it may have regenerated meanwhile, out of combat)
		_errors.append("a duel cost the hero health outside the ring (%.2f)" % c.hp_frac)
	hall = _hall_panel(world)
	hall.tab = "practice"
	hall.refresh()
	await _frames(2)
	hall.tab = "quartermaster"
	hall.refresh()
	await _frames(2)
	var pots := int(c.inventory.get("health_potion", 0))
	if not DuelHall.buy(c, "health_potion") or int(c.inventory.get("health_potion", 0)) != pots + 1:
		_errors.append("Bertram would not sell a potion for Marken")
	hall.closed.emit()
	await _frames(3)
	if world._busy:
		_errors.append("leaving the hall left the world busy")
	print("duel hall: ok, %s, %d Marken" % [DuelHall.title(c), DuelHall.marken(c)])


func _hall_panel(world: Node) -> DuelHallPanel:
	for ch in world._ui.get_children():
		if ch is DuelHallPanel and not ch.is_queued_for_deletion():
			return ch
	return null


## Presses the button whose text mentions `word` (the armoury choice); false if there is none.
func _press_button_with(panel: Node, word: String) -> bool:
	for b in panel._buttons.get_children():
		if b is Button and not b.is_queued_for_deletion() and word in String(b.text).to_lower():
			(b as Button).pressed.emit()
			return true
	return false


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
		if battle._loot_btn != null:
			battle._open_loot()
			await _frames(3)
			var lw: Node = null
			for ch in battle.get_children():
				if ch is LootWindow:
					lw = ch
			if lw == null:
				_errors.append("loot window did not open vs %s" % battle.enemy_id)
			else:
				var bag_before: int = game.character.inventory.size()
				lw.take_all()
				if not game.character.unclaimed.is_empty():
					_errors.append("Take all left loot behind vs %s" % battle.enemy_id)
				if game.character.inventory.size() < bag_before:
					_errors.append("the bag lost something while looting")
		battle._continue()
	await _frames(4)


## Clicks a roaming foe at the Kupferberg mine mouth: the player walks over and the fight starts.
func _fight_roamer() -> void:
	game.character.restore()
	game.travel("mine_mouth")
	await _frames(4)
	var world := current_scene
	if not _is_world(world) or world._foes.is_empty():
		_errors.append("no roaming foes at the mine mouth")
		return
	var key: String = world._foes.keys()[0]
	var r: Node2D = world._foes[key]
	world.click_at(r.position + Vector2(0, -40))
	var frames := 0
	while not _is_battle(current_scene) and frames < 3000:
		await process_frame
		frames += 1
	if not _is_battle(current_scene):
		_errors.append("clicking a roaming foe did not start a battle")
		return
	await _drive_battle(current_scene)
	if not game.defeated_roamers.has(key):
		_errors.append("roamer %s not marked defeated (lost?)" % key)
	elif _is_world(current_scene) and current_scene._foes.has(key):
		_errors.append("defeated roamer %s still on the screen" % key)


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
	world._toggle_map()
	await _frames(3)
	if world._mapview == null:
		_errors.append("%s: map did not open" % cid)
	world._toggle_map()
	await _frames(2)
	world._toggle_menu()
	await _frames(2)
	world._toggle_menu()
	await _frames(2)
	if world._busy:
		_errors.append("%s: menu left the world busy" % cid)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
