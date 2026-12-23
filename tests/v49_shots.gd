extends SceneTree
## 0.49 check shots: 49_board (the Wardens' board), 49_elite (an elite and emboldened wolves in the den), 49_delve (the
## tier picker), 49_renown (the hero screen's Renown), 49_results (a tier clear's results). Output: SHOT_DIR.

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


func _shot(n: String) -> void:
	await _frames(6)
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("saved ", n)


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
	var c := Playtest.build("warrior", 10, "shieldwall", "story", "auto", "normal")
	c.char_name = "Gerd"
	c.add_xp(Renown.cost(0) + Renown.cost(1) + Renown.cost(2) + 900)
	c.flags["dungeon_kupferberg_cleared"] = true
	c.delve_best["kupferberg"] = 2
	game.character = c
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	Bounties.refresh(c, rng)
	for id in ["b_grimmzahn", "b_wolves"]:
		if not Bounties.posted(c).has(id):
			Bounties.posted(c)[0 if id == "b_grimmzahn" else 1] = id
	Bounties.take(c, "b_grimmzahn")
	Bounties.take(c, "b_wolves")
	c.bounty["taken"]["b_wolves"] = 3
	var world := await _world(c, "mb_square", Vector2(620, 720))
	world._open_board()
	await _frames(10)
	await _shot("49_board")
	for ch in world._ui.get_children():
		if ch is BountyPanel:
			ch.closed.emit()
	await _frames(4)
	world = await _world(c, "lw_den", Vector2(200, 720))
	await _frames(20)
	await _shot("49_elite")
	world = await _world(c, "mine_vein", Vector2(900, 720))
	world._open_dungeon("kupferberg", "Old Hartmut")
	await _frames(10)
	await _shot("49_delve")
	world = await _world(c, "mb_square", Vector2(620, 720))
	world._toggle_journal("hero")
	await _frames(10)
	await _shot("49_renown")
	world._toggle_journal("hero")
	await _frames(4)
	# A tier III clear: the last room won at once.
	game.dungeon = {"id": "kupferberg", "room": 3, "tier": 3}
	game.current_adds = Delve.room_foes("kupferberg", 3, 3).slice(1)
	var boss: Array = Delve.room_foes("kupferberg", 3, 3)[0]
	game.start_battle(String(boss[0]), int(boss[1]), "", "mine_vein")
	await _frames(40)
	var b := current_scene
	for f: Fighter in b.enemies:
		f.hp = 1
	b._start_auto() if b.can_auto() else null
	b.engine.over = true
	b.engine.winner_team = 0
	b._show_results(true)
	await _frames(20)
	await _shot("49_results")
	quit()
