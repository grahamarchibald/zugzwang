extends SceneTree
## Screenshots of 0.73 (needs a display): the Prior's board, the Aschenberg with its people, König Zark's last stand,
## the morning after and the end card. Output: SHOT_DIR. SHOT_ONLY picks some: story,world,finale.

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


func _secs(s: float) -> void:
	await create_timer(s).timeout


func _shot(shot_name: String) -> void:
	await _frames(4)
	root.get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)


## The next line of a story panel, without waiting for this one's text to write itself out.
func _next(p: Node) -> void:
	p._box_text.visible_ratio = 1.0
	p._next_line()


func _wants(what: String) -> bool:
	var only := OS.get_environment("SHOT_ONLY")
	return only == "" or only.split(",").has(what)


func _hero(before: String) -> CharacterData:
	var c := CharacterData.create("Sam", "warrior")
	c.level = 15
	c.auto_allocate()
	AutoPilot.spend_talents(c)
	for q: Dictionary in GameDB.get_db().quests:
		if q["id"] == before:
			break
		c.quests_done.append(q["id"])
	for id: String in ["ash_steel_greatsword", "ash_steel_cuirass"]:
		c.add_item(id)
		c.equip(id)
	c.flags["quiet_move"] = true
	c.flags["zark_friend"] = true
	c.inventory["health_potion"] = 3
	return c


func _open(map_id: String, c: CharacterData) -> Node:
	c.map_id = map_id
	game.character = c
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(12)
	return current_scene


func _story(qid: String, mid: String, c: CharacterData) -> Node:
	var w := await _open(mid, c)
	if not w._story_open():   # a story in the middle of a talk goes on by itself on arrival
		w._open_story(qid, "benet")
	await _frames(4)
	for ch: Node in w._ui.get_children():
		if ch.has_method("_ask_play"):
			return ch
	return null


func _run() -> void:
	game = root.get_node("Game")
	game.persist = false
	if _wants("story"):
		var p: Node = await _story("q_ab_prior", "abbey_yard", _hero("q_ab_prior"))
		for i in 4:
			_next(p)
		await _secs(1.4)
		await _shot("73_board_ask")
		p.board._picked = "d8"
		p.board.queue_redraw()
		p._ask_tried("d8c8")
		await _shot("73_board_wrong")
		p._ask_play("d8c7")
		await _secs(1.3)
		await _shot("73_board_moved")
		for i in 8:
			_next(p)
		await _secs(0.6)
		await _shot("73_board_choice")
		var c := _hero("q_ab_home")
		c.quest_steps["q_ab_home"] = 2
		var h: Node = await _story("q_ab_home", "abbey_yard", c)
		for i in 2:
			_next(h)
		await _secs(1.2)
		await _shot("73_new_game")
		h._ask_play("g1f3")
		await _secs(0.8)
		for i in 3:
			_next(h)
		await _secs(1.6)
		await _shot("73_end_card")
	if _wants("world"):
		for m: Array in [["ab_road", "q_ab_road"], ["ab_gate", "q_ab_gate"], ["ab_gate", "q_ab_hall"], ["ab_hall", "q_ab_hall"], ["ab_pit", "q_ab_pit"], ["ab_pit", "q_ab_zark"],
				["ab_crater", "q_ab_zark"], ["ab_crater", "q_ab_home"], ["ef_guild", "q_ab_home"]]:
			await _open(m[0], _hero(m[1]))
			await _shot("73_%s_%s" % [m[0], m[1]])
	if _wants("finale"):
		game.character = _hero("q_ab_zark")
		game.current_enemy_id = "koenig_zark"
		game.current_enemy_level = 15
		game.current_quest_id = ""
		game.current_scene = "ab_crater"
		change_scene_to_file("res://scenes/battle.tscn")
		await _frames(6)
		var b: Node = current_scene
		b.speed = 3.0
		await _input(b)
		var eng: BattleEngine = b.engine
		eng._events = []
		eng._apply_damage(b.player, b.enemy, 999999, "physical", {})
		await b._play(eng._flush())
		await _shot("73_cornered")
		for i in 3:
			b.action_chosen.emit("strike")
			await _input(b)
		await _shot("73_hint")
		b.speed = 1.0
		b.action_chosen.emit("defend")
		for i in 14:
			await _secs(0.5)
			await _shot("73_fall_%02d" % i)
	quit(0)


func _input(b: Node) -> void:
	var guard := 0
	await _frames(3)
	while not b._waiting_input and not b.engine.over and guard < 4000:
		await process_frame
		guard += 1
