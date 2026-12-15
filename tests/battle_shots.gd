extends SceneTree
## Screenshots of the combat feedback states (needs a display; e.g. xvfb-run):
## enemy intent, a telegraphed wind-up with the interrupt glowing, and a proc lighting up a button.
## Output dir: SHOT_DIR env or user://shots. SHOT_CLASS (default warrior), SHOT_LEVEL (default 10), SHOT_SPEC (optional),
## SHOT_GERMAN (optional reader level, e.g. 2: German reader on, then the results and an Übung round).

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
	await _frames(6)
	root.get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait_input(battle: Node) -> void:
	var guard := 0
	while not battle._waiting_input and not battle.engine.over and guard < 4000:
		await process_frame
		guard += 1


func _run() -> void:
	game = root.get_node("Game")
	game.persist = false
	var cid := OS.get_environment("SHOT_CLASS") if OS.get_environment("SHOT_CLASS") != "" else "warrior"
	var lvl := int(OS.get_environment("SHOT_LEVEL")) if OS.get_environment("SHOT_LEVEL") != "" else 10
	var c := CharacterData.create("Aldric", cid)
	c.level = lvl
	c.auto_allocate()
	var spec_id := OS.get_environment("SHOT_SPEC")   # e.g. frost: that spec, its kit and every row's first option
	if spec_id != "" and c.choose_spec(spec_id):
		c.add_item(c.spec_def()["kit"])
		c.equip(c.spec_def()["kit"])
		for r in c.spec_rows():
			c.pick_spec_option(r["level"], r["options"][0]["id"])
	if OS.get_environment("SHOT_GERMAN") != "":   # German reader on (A2, the whole chapter done): woven log and labels
		c.german["level"] = int(OS.get_environment("SHOT_GERMAN"))
		for q in GameDB.get_db().quests:
			c.quests_done.append(q["id"])
	game.character = c
	game.current_enemy_id = "burrowkin_tunnelboss"
	game.current_enemy_level = lvl
	game.current_quest_id = ""
	game.current_scene = "cave"
	change_scene_to_file(BATTLE)
	await _frames(4)
	var battle: Node = current_scene
	battle.speed = 6.0
	var eng: BattleEngine = battle.engine
	var e: Fighter = battle.enemy
	var p: Fighter = battle.player

	# 1. The enemy's announced move under its nameplate.
	await _wait_input(battle)
	await _shot("b1_intent")

	# 2. Force a telegraphed Cave-In: the warning banner names the counters and the interrupt glows.
	e.ai_rules = [{"use": "cave_in", "if": []}]
	e.cooldowns.erase("cave_in")
	e.intent = "cave_in"
	battle._update_all()
	battle._on_action_pressed("defend")
	await _frames(2)
	await _wait_input(battle)
	await _shot("b2_windup")

	# 3. Interrupt it.
	var interrupt := ""
	for sid in ["pummel", "rebuke", "counterspell"]:
		if p.action_ids().has(sid):
			interrupt = sid
	battle._on_action_pressed(interrupt)
	e.ai_rules = []
	await _frames(2)
	await _wait_input(battle)

	# 4. A proc lights up its skill.
	var proc_id: String = p.procs[0]["id"]
	eng.add_status(p, proc_id, 3, 0.0, p, 1, false)
	p.resource = p.resource_max
	battle._update_all()
	battle._float_text(p.id, GameDB.get_db().get_status(proc_id).get("name", "") + "!", Color("#ffd65a"), 26)
	await _frames(12)
	await _shot("b3_proc")
	if OS.get_environment("SHOT_GERMAN") != "":
		battle._show_results(true)
		await _frames(4)
		await _shot("b4_results")
		Uebung.open(battle, c, battle._de_counted.keys())
		await _frames(6)
		await _shot("b5_uebung")
	quit(0)
