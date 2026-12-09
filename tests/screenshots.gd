extends SceneTree
## Renders screenshots of each screen (needs a display; e.g. xvfb-run). Output dir: SHOT_DIR env or user://shots.
## SHOT_ENEMY / SHOT_LEVEL pick the battle opponent (default: Two-Knife Jory, a paper-doll boss).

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

	var c := CharacterData.create("Aldric", "paladin")
	c.appearance = {"skin": "#c99872", "hair": "#a0622c"}
	game.character = c
	for qid in ["q_priory", "q_dig_site", "q_hollowdeep", "q_report", "q_seed", "q_road_east", "q_greyfield"]:
		_complete(c, qid)
	c.add_item("iron_shield")
	c.equip("captains_mace")
	c.equip("iron_shield")
	c.auto_allocate()
	for t in ["p_divine_strength", "p_divine_strength", "p_devotion", "p_healing_light"]:
		c.learn_talent(t)

	var hub: Control = load("res://scenes/hub.tscn").instantiate()
	root.add_child(hub)
	var names := ["03_hub_story", "04_hub_patrols", "05_hub_character", "06_hub_talents", "07_hub_equipment", "08_hub_abilities"]
	for i in names.size():
		hub._tabs.current_tab = i
		await _shot(names[i])
	hub.queue_free()

	# Story scene: dialogue, then a choice (the raider at the Dustreach).
	_complete(c, "q_hollowmen")
	await _story_until(c, "q_raiders", "dialogue", "09_story_dialogue")
	await _story_until(c, "q_raiders", "choice", "10_story_choice")

	var enemy := OS.get_environment("SHOT_ENEMY")
	game.current_enemy_id = enemy if enemy != "" else "two_knife_jory"
	game.current_enemy_level = int(OS.get_environment("SHOT_LEVEL")) if OS.get_environment("SHOT_LEVEL") != "" else 0
	game.current_quest_id = ""
	var battle: Control = load("res://scenes/battle.tscn").instantiate()
	root.add_child(battle)
	battle.speed = 6.0
	var actions := 0
	var frames := 0
	while not battle.engine.over and frames < 20000:
		if battle._waiting_input:
			actions += 1
			if actions == 3:
				battle._show_skill_info("judgment")
				await _shot("11_battle")
				battle._toggle_spellbook()
				await _shot("13_spellbook_abilities")
				var tabs: TabContainer = battle._spellbook.find_children("*", "TabContainer", true, false)[0]
				tabs.current_tab = 1
				await _shot("14_spellbook_talents")
				battle._toggle_spellbook()
			battle._on_action_pressed(AutoPilot.choose(battle.engine, battle.player))
		await process_frame
		frames += 1
	await _frames(60)
	await _shot("12_results")
	quit(0)


## Opens the story scene on `qid` and screenshots once the first dialogue line is fully typed
## (mode "dialogue") or once the choice buttons are up (mode "choice").
func _story_until(c: CharacterData, qid: String, mode: String, shot_name: String) -> void:
	game.current_quest_id = qid
	var story: Control = load("res://scenes/story.tscn").instantiate()
	root.add_child(story)
	await _frames(3)
	var guard := 0
	while guard < 80:
		guard += 1
		var showing_lines: bool = not story._lines.is_empty() and story._line_i < story._lines.size()
		if mode == "dialogue" and showing_lines:
			await _frames(90)  # let the typewriter finish
			break
		if mode == "choice" and not showing_lines and c.current_step(qid).get("type", "") == "choice":
			break
		if showing_lines:
			story._next_line()
			story._next_line()
		else:
			c.advance_quest(qid)
			story.queue_free()
			story = load("res://scenes/story.tscn").instantiate()
			root.add_child(story)
		await _frames(1)
	await _shot(shot_name)
	story.queue_free()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
