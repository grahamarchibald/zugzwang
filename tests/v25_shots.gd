extends SceneTree
## Screenshots for 0.25 (needs a display; e.g. xvfb-run): the talent tree (T) and the Journal's Talents tab, the map
## showing only what you know, Rast, the voice setting, and the loot window after a fight.
## Output dir: SHOT_DIR env or user://shots.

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


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await _frames(6)
	root.get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)


func _run() -> void:
	await process_frame
	game = root.get_node("Game")
	game.persist = false
	var c := CharacterData.create("Aldric", "warrior")
	c.level = 7
	c.auto_allocate()
	for id in ["ironbark_blade", "iron_shield", "golemstone_plate"]:
		c.add_item(id)
		c.equip(id)
	c.appearance = {"skin": "#c99872", "hair": "#a0622c"}
	for id in ["w_rend", "w_rend", "w_brutal_swings", "w_pummel", "w_execute", "w_toughness"]:
		c.learn_talent(id)
	c.quests_done = ["q_cellar", "q_wolves"]
	c.explored = ["abbey_garden", "abbey_yard", "abbey_cellar", "mb_road", "mb_square", "mb_quay"]
	c.heard_of = ["mine_mouth"]
	game.character = c
	c.map_id = "mb_square"
	c.map_pos = Vector2(600, 730)
	game.arrived = false
	change_scene_to_file(WORLD)
	await _frames(12)
	var world: Node = current_scene

	world._toggle_sheet()
	await _frames(4)
	var sheet: Node = world._sheet
	if sheet.has_method("_show_talent"):
		sheet._show_talent("w_execute")
	await _shot("25_talents")
	world._toggle_sheet()

	world._toggle_journal()
	await _frames(4)
	world._journal._tabs.current_tab = 2
	await _shot("25_journal_talents")
	world._journal._tabs.current_tab = 6
	await _shot("25_voice")
	world._toggle_journal()

	world._toggle_map()
	await _frames(6)
	await _shot("25_map")
	world._toggle_map()

	c.hp_frac = 0.3
	c.de_seen = {}
	world.hud.refresh_vitals()
	await _frames(2)
	world.open_rast()
	await _frames(4)
	var u: Uebung = world._rast
	for i in 2:
		u._answer(int(u._round[u._at]["answer"]), [])
		if i == 0:
			u._next()
		await _frames(2)
	await _shot("25_rast")
	u.hide()
	await _frames(3)

	game.current_enemy_id = "bandit_captain"
	game.current_enemy_level = 5
	game.current_quest_id = ""
	game.current_scene = "mb_road"
	change_scene_to_file(BATTLE)
	await _frames(4)
	var battle: Node = current_scene
	battle.speed = 6.0
	var frames := 0
	while not battle.engine.over and frames < 20000:
		if battle._waiting_input:
			battle._on_action_pressed(AutoPilot.choose(battle.engine, battle.player))
		await process_frame
		frames += 1
	await _frames(60)
	if c.unclaimed.get("items", []).is_empty():   # make sure there is gear to show
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var id := ""
		while id == "":
			id = Loot.battle_drop(c, 6, true, rng)
		c.unclaimed["items"] = [id]
		battle._show_results(true)
		await _frames(10)
	await _shot("25_loot_button")
	battle._open_loot()
	await _frames(4)
	await _shot("25_loot")
	quit(0)
