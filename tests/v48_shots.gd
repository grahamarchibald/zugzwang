extends SceneTree
## 0.48 check shots: 48_offer (a side quest offered), 48_quests (the log: track, abandon, offers), 48_hero (T: planned
## points with a preview), 48_battle (status chips, foe inspect, "make short work of it"), 48_chronicle (the big log)
## and 48_report (the fight report). Needs a display. Output: SHOT_DIR or user://shots.

const WORLD := "res://scenes/world.tscn"
var out_dir := ""
var game: Node


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i: int in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await _frames(6)
	root.get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)


func _world(c: CharacterData, map_id: String, at: Vector2) -> Node:
	c.map_id = map_id
	c.map_pos = at
	game.arrived = false
	change_scene_to_file(WORLD)
	await _frames(14)
	return current_scene


func _run() -> void:
	await process_frame
	game = root.get_node("Game")
	game.persist = false
	var c := Playtest.build("warrior", 3, "", "story", "auto", "normal")
	c.char_name = "Gerd"
	c.quests_done = ["q_cellar", "q_wolves", "q_letter"]
	c.quest_steps.clear()
	c.quests_taken.clear()
	game.character = c
	# 1. An offer: Brother Anselm's stolen oil.
	var where := c.find_npc("anselm")
	var world := await _world(c, String(where.get("map", "abbey_yard")), Vector2(600, 720))
	var sp: Node = world._new_panel()
	sp.quest = GameDB.get_db().get_quest("sq_oil")
	sp.source = "anselm"
	sp._show_offer()
	await _shot("48_offer")
	sp._close()
	await _frames(4)
	# 2. The log: two side quests taken (one pinned), one abandoned with progress, more on offer.
	for q in ["sq_bounty", "sq_nets", "sq_sorrel"]:
		c.accept_quest(q)
		c.advance_quest(q)
	c.search("sq_sorrel", 0, 0)
	c.abandon_quest("sq_sorrel")
	c.track_quest("sq_nets", true)
	world = await _world(c, "mb_quay", Vector2(700, 720))
	await _frames(10)
	await _shot("48_tracker")
	world._toggle_journal()
	await _frames(6)
	await _shot("48_quests")
	# 3. The hero (T): six levels' points planned with Recommended.
	c.add_play_time(1500.0)
	c.level_seconds = {"1": 610.0, "2": 905.0, "3": 1320.0, "4": 1715.0, "5": 2140.0}
	c.level = 6
	c.reset_stats()
	world._journal.set_mode("hero", "Character")
	world._journal._on_recommend()
	await _frames(6)
	await _shot("48_hero")
	world._toggle_journal(world._journal.mode)
	await _frames(4)
	# 4. A battle far below the hero: statuses on both sides, the foe inspected, auto-finish offered.
	c.level = 7
	c.auto_allocate()
	c.restore()
	game.duel = {}
	game.dungeon = {}
	game.arena = false
	game.current_adds = [["burrowkin_digger", 3]]
	game.current_enemy_id = "burrowkin_digger"
	game.current_enemy_level = 3
	game.current_quest_id = ""
	game.current_scene = "mine_gallery"
	change_scene_to_file("res://scenes/battle.tscn")
	await _frames(40)
	var b := current_scene
	var eng: BattleEngine = b.engine
	eng.add_status(b.enemies[0], "bleed", 3, 6.0, b.player, 1, false)
	eng.add_status(b.enemies[0], "sundered", 2, 0.0, b.player, 1, false)
	eng.add_status(b.player, "riposte", 1, 0.4, b.player, 1, false)
	b._update_all()
	b._auto_btn.visible = b.can_auto()
	b._info.text = b._inspect_text(b.enemies[0])
	await _frames(10)
	await _shot("48_battle")
	b._toggle_sheet()
	await _frames(8)
	await _shot("48_battle_hero")
	b._toggle_sheet()
	await _frames(4)
	var t0 := Time.get_ticks_msec()
	b._start_auto()
	var guard := 0
	while b._overlay == null and guard < 3000:
		guard += 1
		await process_frame
	print("auto-finish took %d ms" % (Time.get_ticks_msec() - t0))
	await _frames(20)
	b._toggle_big_log()
	await _frames(6)
	await _shot("48_chronicle")
	b._toggle_big_log()
	await _frames(4)
	await _shot("48_report")
	quit()
