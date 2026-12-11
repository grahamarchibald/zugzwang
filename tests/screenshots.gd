extends SceneTree
## Renders screenshots of each screen (needs a display; e.g. xvfb-run). Output dir: SHOT_DIR env or user://shots.
## SHOT_ENEMY / SHOT_LEVEL pick the battle opponent (default: Two-Knife Jory, a paper-doll boss).

const WORLD := "res://scenes/world.tscn"
const BATTLE := "res://scenes/battle.tscn"

var out_dir := ""
var game: Node


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _shot(shot_name: String) -> void:
	await _frames(4)
	root.get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)


## Fast-forwards a quest through the data API (no scenes), picking `choice` at choice steps.
func _complete(c: CharacterData, qid: String, choice: int = 0) -> void:
	while c.quest_status(qid) != "done":
		match c.current_step(qid).get("type", ""):
			"choice":
				c.choose_option(qid, choice)
			"reward":
				c.claim_reward(qid)
			_:
				c.advance_quest(qid)


## Loads the world on `map_id` with the player standing on tile `at` (feet), and waits for it to settle.
func _world(c: CharacterData, map_id: String, at: Vector2, arrived := false) -> Node:
	c.map_id = map_id
	c.map_pos = Vector2(at.x + 0.5, at.y + 0.62)
	game.arrived = arrived
	change_scene_to_file(WORLD)
	await _frames(12)
	return current_scene


func _actor(world: Node, pred: Callable) -> Node:
	for a in world._actors:
		if pred.call(a):
			return a
	return null


func _panel(world: Node) -> Node:
	for ch in world._ui.get_children():
		if ch.has_method("chatter") and not ch.is_queued_for_deletion():
			return ch
	return null


func _run() -> void:
	await process_frame
	game = root.get_node("Game")
	game.persist = false
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	await _shot("01_menu")
	menu._show_new_game()
	menu._select_class("paladin")
	menu._cycle_look("hair", 2)
	await _shot("02_new_game")
	menu.queue_free()
	await _frames(2)

	# A fresh start on Millbrook's quay: the map banner, and Hale waiting with a new quest.
	var c := CharacterData.create("Aldric", "paladin")
	c.appearance = {"skin": "#c99872", "hair": "#a0622c"}
	game.character = c
	var world := await _world(c, "millbrook", Vector2(24, 25), true)
	await create_timer(0.7).timeout  # let the map-name banner fade in
	await _shot("03_world_ashford")
	world._interact(_actor(world, func(a): return a.speaker == "hale"))
	await _frames(100)
	await _shot("04_world_dialogue")

	# Further along: Millbrook, the Journal.
	for qid in ["q_priory", "q_dig_site", "q_hollowdeep", "q_report", "q_seed", "q_road_east", "q_greyfield"]:
		_complete(c, qid)
	c.add_item("iron_shield")
	c.equip("captains_mace")
	c.equip("iron_shield")
	c.auto_allocate()
	for t in ["p_divine_strength", "p_divine_strength", "p_devotion", "p_healing_light"]:
		c.learn_talent(t)
	world = await _world(c, "millbrook", Vector2(24, 23))
	await _shot("05_world_millbrook")
	world._toggle_journal()
	await _frames(3)
	var names := ["06_journal_quests", "07_journal_character", "08_journal_talents", "09_journal_equipment", "10_journal_abilities"]
	for i in names.size():
		world._journal._tabs.current_tab = i
		await _shot(names[i])
	world._toggle_journal()

	# Greyfield: a raider waits at his battle spot; confronting him shows the battle intro.
	_complete(c, "q_hollowmen")
	c.advance_quest("q_raiders")  # Edda's briefing
	world = await _world(c, "greyfield", Vector2(24, 17))
	await _shot("11_world_spot")
	world._interact(_actor(world, func(a): return a.kind == "spot"))
	await _frames(10)
	await _shot("12_world_battle_intro")
	# After the fight, the choice plays on its own when you return to the map.
	c.advance_quest("q_raiders")
	world = await _world(c, "greyfield", Vector2(24, 17))
	var guard := 0
	while guard < 40 and c.current_step("q_raiders").get("type", "") == "choice" and _panel(world) != null \
			and not _panel(world)._lines.is_empty():
		_panel(world)._next_line()
		guard += 1
		await _frames(2)
	await _frames(10)
	await _shot("13_world_choice")

	# The Choir Crypt: a dark map lit by candles and the player's lantern.
	_complete(c, "q_raiders")
	_complete(c, "q_ruins")
	world = await _world(c, "choir_crypt", Vector2(14, 14))
	await _shot("14_world_crypt")

	var enemy := OS.get_environment("SHOT_ENEMY")
	game.current_enemy_id = enemy if enemy != "" else "two_knife_jory"
	game.current_enemy_level = int(OS.get_environment("SHOT_LEVEL")) if OS.get_environment("SHOT_LEVEL") != "" else 0
	game.current_quest_id = ""
	game.current_scene = "forest"
	change_scene_to_file(BATTLE)
	await _frames(4)
	var battle: Node = current_scene
	battle.speed = 6.0
	var actions := 0
	var frames := 0
	while not battle.engine.over and frames < 20000:
		if battle._waiting_input:
			actions += 1
			if actions == 3:
				battle._show_skill_info("judgment")
				await _shot("15_battle")
				battle._toggle_spellbook()
				await _shot("16_spellbook_abilities")
				var tabs: TabContainer = battle._spellbook.find_children("*", "TabContainer", true, false)[0]
				tabs.current_tab = 1
				await _shot("17_spellbook_talents")
				battle._toggle_spellbook()
			battle._on_action_pressed(AutoPilot.choose(battle.engine, battle.player))
		await process_frame
		frames += 1
	await _frames(60)
	await _shot("18_results")
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
