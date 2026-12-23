extends SceneTree
## 0.50 check shots: 50_shell (the Copper King's shell and countdown), 50_guard (the Grave Warden's guard, targeted),
## 50_set (the Equipment tab in the full Ore-Watch set). Output: SHOT_DIR.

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


func _battle(enemy: String, lvl: int, map_id: String) -> Node:
	game.start_battle(enemy, lvl, "", map_id)
	await _frames(40)
	return current_scene


func _run() -> void:
	await process_frame
	game = root.get_node("Game")
	game.persist = false
	var c := Playtest.build("warrior", 10, "shieldwall", "story", "auto", "normal")
	c.char_name = "Gerd"
	for id in ["erzwacht_helm", "erzwacht_pauldrons", "erzwacht_cuirass", "erzwacht_cloak"]:
		c.add_item(id)
		c.equip(id)
	game.character = c
	var b := await _battle("copper_king", 7, "mine_vein")
	var king: Fighter = b.enemies[0]
	king.hp = int(king.max_hp * 0.68)
	b.engine._events = []
	b.engine._check_phases(king)
	await b._play(b.engine._flush())
	b._update_all()
	await _shot("50_shell")
	b = await _battle("grave_warden", 8, "mine_vein")
	var warden: Fighter = b.enemies[0]
	warden.hp = int(warden.max_hp * 0.72)
	b.engine._events = []
	b.engine._check_phases(warden)
	await b._play(b.engine._flush())
	b._update_all()
	await _frames(20)
	await _shot("50_guard")
	c.map_id = "mb_square"
	c.map_pos = Vector2(620, 720)
	game.arrived = false
	change_scene_to_file(WORLD)
	await _frames(14)
	current_scene._toggle_journal("hero")
	await _frames(6)
	current_scene._journal.show_tab("Equipment")
	await _frames(6)
	current_scene._journal.equipment_view.select_slot("head")
	await _frames(10)
	await _shot("50_set")
	quit()
