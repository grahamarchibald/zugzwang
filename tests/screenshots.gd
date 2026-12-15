extends SceneTree
## Renders screenshots of each screen (needs a display; e.g. xvfb-run). Output dir: SHOT_DIR env or user://shots.
## SHOT_ENEMY / SHOT_LEVEL pick the battle opponent (default: Two-Knife Jörg, a paper-doll boss).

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


## Loads the world on screen `map_id` with the player standing at `at` (canvas pixels), and waits for it to settle.
func _world(c: CharacterData, map_id: String, at: Vector2, arrived := false) -> Node:
	c.map_id = map_id
	c.map_pos = at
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
	menu._cycle_look("hair", 2)
	menu._cycle_look("beard", 2)
	await _shot("02_new_game")
	menu.queue_free()
	await _frames(2)

	# A fresh start in the Abbey yard: the screen banner, and Prior Benedikt waiting with a new quest.
	var c := CharacterData.create("Aldric", CharacterData.WANDERER)
	c.appearance = {"skin": "#c99872", "hair": "#a0622c", "beard": "short"}
	c.german["level"] = 1   # the German reader at A1, as a new game starts
	game.character = c
	var world := await _world(c, "abbey_yard", Vector2(520, 720), true)
	await create_timer(0.7).timeout  # let the banner fade in
	await _shot("03_world_abbey")
	world._interact(_actor(world, func(a): return a.speaker == "benet"))
	await _frames(100)
	await _shot("04_world_dialogue")

	# The old armoury: after the Tunnel-boss, Benedikt lets the Wanderer choose a path.
	for qid in ["q_cellar", "q_wolves", "q_letter", "q_copper"]:
		_complete(c, qid)
	c.advance_quest("q_path")
	world = await _world(c, "abbey_yard", Vector2(560, 720))
	await _frames(10)
	await _shot("03b_world_armoury")
	_complete(c, "q_path", 1)   # the shield: a Paladin

	# Further along: Mühlbach quay, a little hurt after a fight, and the Journal.
	c.add_item("iron_shield")
	c.equip("iron_shield")
	c.auto_allocate()
	for t in ["p_divine_strength", "p_devotion"]:
		c.learn_talent(t)
	c.hp_frac = 0.62
	c.mana_frac = 0.45
	world = await _world(c, "mb_quay", Vector2(560, 740))
	await _shot("05_world_quay")
	# A whole line in German, coloured word by word (known green, learning orange, new purple), and a word's card.
	var sp: StoryPanel = world._new_panel()
	var idx := Deutsch.word_index()
	Deutsch.set_status(c, idx["Mauer|wall"], "learning")
	Deutsch.set_status(c, idx["kommen|to come"], "learning")
	sp._show_lines([{"speaker": "hedwig", "text": "You're the one who cleared the cellar? Then come and look at my wall."}], func(): pass)
	await _frames(90)
	await _shot("05b_world_german_line")
	var card: WordCard = sp._box_text.get_child(0) if sp._box_text.get_child_count() > 0 else null
	for ch in sp._box_text.get_children(true):
		if ch is WordCard:
			card = ch
	card.show_word(idx["Keller|cellar"], Vector2i(300, 380))
	await _shot("05c_word_card")
	card.hide()
	sp._close()
	await _frames(3)
	# Words met along the way, as if each line had been read.
	for qid in c.quests_done:
		for st: Dictionary in GameDB.get_db().get_quest(qid).get("steps", []):
			for ln: Dictionary in st.get("lines", []):
				Deutsch.weave(c, ln["text"], true, true)
	world._toggle_journal()
	await _frames(3)
	world._journal._tabs.current_tab = 5
	await _shot("06b_journal_words")
	var quiz := Uebung.open(world._journal, c)
	await _frames(4)
	quiz._answer(int(quiz._round[0]["answer"]), [])
	await _shot("06d_uebung")
	quiz.hide()
	world._journal._tabs.current_tab = 6
	await _shot("06c_journal_sound")
	var names := ["06_journal_quests", "07_journal_character", "08_journal_talents", "09_journal_equipment", "10_journal_abilities"]
	for i in names.size():
		world._journal._tabs.current_tab = i
		await _shot(names[i])
	world._toggle_journal()

	# Möwenspitz: the lookout waits below the dark lighthouse; confronting him plays the scene, then the fight intro.
	c.restore()
	c.advance_quest("q_keeper")  # Ubbo's briefing
	world = await _world(c, "gp_cliffs", Vector2(560, 730))
	await _shot("11_world_spot")
	world._interact(_actor(world, func(a): return a.kind == "spot"))
	await _frames(10)
	while _panel(world) != null and not _panel(world)._lines.is_empty():
		_panel(world)._next_line()
		await _frames(3)
	await _frames(10)
	await _shot("12_world_battle_intro")

	# Eichwald: after beating Jörg, the choice plays on its own when you come back to the screen.
	_complete(c, "q_keeper")
	while c.current_step("q_jory").get("type", "") != "choice":
		c.advance_quest("q_jory")
	world = await _world(c, "lw_path", Vector2(760, 730))
	await _frames(10)
	await _shot("13_world_choice")

	# The map of every screen, then the dark sea cave.
	_complete(c, "q_jory")
	world = await _world(c, "mb_square", Vector2(400, 730))
	world._toggle_map()
	await _frames(6)
	await _shot("14_world_map")
	world._toggle_map()
	for qid in ["q_feud", "q_scarecrows", "q_gleaners", "q_camp"]:
		_complete(c, qid)
	world = await _world(c, "gp_cave", Vector2(300, 730))
	await _shot("14_world_cave")

	var enemy := OS.get_environment("SHOT_ENEMY")
	game.current_enemy_id = enemy if enemy != "" else "two_knife_jory"
	game.current_enemy_level = int(OS.get_environment("SHOT_LEVEL")) if OS.get_environment("SHOT_LEVEL") != "" else 0
	game.current_quest_id = ""
	game.current_scene = "lw_path"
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
