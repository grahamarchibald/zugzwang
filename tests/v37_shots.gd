extends SceneTree
## 0.37 check shots: a roaming foe's notice ring (Dornfeld orchard, tinted figures, the two scarecrows), the smith's
## Hone & Reforge tab, the Journal bag with its slot count, and the loot window with a full bag. Needs a display
## (xvfb-run). Output: SHOT_DIR or user://shots.

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("saved ", n)


func _run() -> void:
	await process_frame
	var game := root.get_node("Game")
	game.persist = false
	var c := Playtest.build("warrior", 4, "", "story", "auto", "normal")
	c.bag_slots = 16
	c.add_item("torn_pelt", 3)
	c.add_item("chipped_dice")
	game.character = c
	c.map_id = "tf_orchard"
	c.map_pos = Vector2(520, 700)
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(10)
	var world := current_scene
	world._grace = 0.0
	for i in 20:   # stand near the jackal (level 4, yellow) without walking into it
		for a in world._foes.values():
			a.position = Vector2(700, 730)
			a.goal = null
		world.player.position = Vector2(530, 715)
		world._grace = 1.0   # just outside its notice: the ring shows, it doesn't come
		await process_frame
	_shot("37_aggro_ring")
	# Shops and bag (a fresh world screen in town).
	c.map_id = "mb_square"
	c.map_pos = Vector2(600, 730)
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(10)
	world = current_scene
	world._open_shop("smith")
	await _frames(4)
	var sp: ShopPanel
	for ch in world._ui.get_children():
		if ch is ShopPanel:
			sp = ch
	sp._tab = "forge"
	sp.refresh()
	await _frames(4)
	_shot("37_forge")
	sp.closed.emit()
	await _frames(3)
	while c.bag_free() > 0:
		c.add_item("worn_longsword")
	c.unclaimed = {"coins": 12, "items": ["captains_mace", "yellowed_fang"]}
	load("res://scripts/ui/loot_window.gd").open(world, c, "Bandit Thug")
	await _frames(5)
	_shot("37_loot_full")
	quit()
