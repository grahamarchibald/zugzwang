extends SceneTree
## 0.38 check shots: the quest tracker with several quests, a search glint in the Abbey garden, the carter's travel
## list and a pick-one reward. Needs a display (xvfb-run). Output: SHOT_DIR or user://shots.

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
	var c := Playtest.build("warrior", 3, "", "story", "auto", "normal")
	c.quests_done = ["q_cellar"]
	for q in ["sq_sorrel", "sq_oil", "q_wolves"]:
		c.advance_quest(q)
	c.visit("abbey_garden")
	game.character = c
	c.map_id = "abbey_garden"
	c.map_pos = Vector2(640, 720)
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(40)
	_shot("38_tracker_search")
	for m in ["abbey_yard", "mb_square", "tf_tull", "ef_quay"]:
		c.visit(m)
	c.map_id = "abbey_yard"
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(10)
	current_scene._open_travel("carter")
	await _frames(5)
	_shot("38_travel")
	for ch in current_scene._ui.get_children():
		if ch is PopupPanel:
			ch.hide()
	c.quests_done.append_array(["q_wolves", "q_letter"])
	c.advance_quest("sq_bounty")
	var rng := RandomNumberGenerator.new()
	for i in 4:
		c.credit_kill("grey_wolf", "mine_mouth", rng)
	for i in 2:
		c.credit_kill("bandit_thug", "gp_cliffs", rng)
	c.advance_quest("sq_bounty")
	current_scene._open_story("sq_bounty", "npc")
	await _frames(8)
	_shot("38_reward_choice")
	quit()
