extends SceneTree
## Renders screenshots of each screen (needs a display; e.g. xvfb-run). Output dir: SHOT_DIR env or user://shots.

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _shot(name: String) -> void:
	await _frames(4)
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func _run() -> void:
	await process_frame
	var game := root.get_node("Game")
	game.persist = false
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	await _shot("01_menu")
	menu._show_new_game()
	menu._select_class("paladin")
	await _shot("02_new_game")
	menu.queue_free()

	var c := CharacterData.create("Aldric", "paladin")
	c.level = 6
	c.victories = {"bandit_thug": 2, "grey_wolf": 1, "cult_acolyte": 1, "bandit_captain": 1, "bog_lurker": 1}
	c.add_item("captains_mace")
	c.add_item("iron_shield")
	c.add_item("lurkerhide_vest")
	c.add_item("wolf_fang_charm")
	c.learn_talent("p_divine_strength")
	c.learn_talent("p_divine_strength")
	c.learn_talent("p_devotion")
	c.learn_talent("p_healing_light")
	game.character = c
	var hub: Control = load("res://scenes/hub.tscn").instantiate()
	root.add_child(hub)
	var names := ["03_hub_adventure", "04_hub_character", "05_hub_talents", "06_hub_equipment", "07_hub_abilities"]
	for i in names.size():
		hub._tabs.current_tab = i
		await _shot(names[i])
	hub.queue_free()

	c.equip("captains_mace")
	c.equip("iron_shield")
	c.level = 9
	game.current_enemy_id = OS.get_environment("SHOT_ENEMY") if OS.get_environment("SHOT_ENEMY") != "" else "grave_warden"
	var battle: Control = load("res://scenes/battle.tscn").instantiate()
	root.add_child(battle)
	battle.speed = 6.0
	var actions := 0
	var shot_taken := false
	var frames := 0
	while not battle.engine.over and frames < 20000:
		if battle._waiting_input:
			actions += 1
			if actions == 7 and not shot_taken:
				shot_taken = true
				battle._show_skill_info("judgment")
				await _shot("08_battle")
			battle._on_action_pressed(AutoPilot.choose(battle.engine, battle.player))
		await process_frame
		frames += 1
	await _frames(60)
	await _shot("09_results")
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame
