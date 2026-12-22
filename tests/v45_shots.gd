extends SceneTree
## 0.45 check shots:
##   45_summon   The Copper King at half health has called a digger in: it runs in from the right with a nameplate.
##   45_flee     The King falls and his helper flees.
## Needs a display. Output: SHOT_DIR or user://shots.

var out_dir := ""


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
	var path := out_dir.path_join(shot_name + ".png")
	root.get_texture().get_image().save_png(path)
	print("saved ", path)


func _open_battle(c: CharacterData, foe_id: String, foe_level: int, scene_id: String, adds: Array = []) -> Node:
	var game: Node = root.get_node("Game")
	c.restore()
	game.character = c
	game.duel = {}
	game.dungeon = {}
	game.arena = false
	game.current_adds = adds
	game.current_enemy_id = foe_id
	game.current_enemy_level = foe_level
	game.current_quest_id = ""
	game.current_scene = scene_id
	change_scene_to_file("res://scenes/battle.tscn")
	await _frames(20)
	return current_scene


func _run() -> void:
	await process_frame
	var c := Playtest.build("warrior", 7, "shieldwall", "story", "auto", "normal")
	c.char_name = "Gerd"
	var battle := await _open_battle(c, "copper_king", 7, "mine_gallery")
	var king: Fighter = battle.enemy
	var evs: Array = []
	battle.engine._apply_damage(battle.player, king, int(king.max_hp * 0.55), "physical", {})
	evs = battle.engine._flush()
	await battle._play(evs)
	await _frames(40)
	await _shot("45_summon")
	battle.engine._apply_damage(battle.player, king, king.max_hp, "physical", {})
	evs = battle.engine._flush()
	await battle._play(evs)
	await _frames(20)
	await _shot("45_flee")
	quit()
