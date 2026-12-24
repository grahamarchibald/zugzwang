extends SceneTree
## 0.44 check shots:
##   44_miss            A missed attack in battle ("Miss" floating text, weapon/trail passing target, Hit < 95% shown)
##   44_stun_foe        A stunned foe (slumped pose, circling stars, STUNNED 1t badge, "Stunned: loses its turn")
##   44_frozen_foe      A frozen foe (icy tint, ice around feet, FROZEN 1t badge, "Frozen: loses its turn")
##   44_stun_hero       A stunned hero during the lost-turn beat ("<Name> is stunned and loses the turn!")
##   44_two_foes_stun   Two foes in battle with one stunned (plus quest-foe nameplate badge & tooltip)
##   44_quest_foes      Quest foes in the world beside a quest giver and a noticing quest foe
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


func _shot_miss() -> void:
	var c := Playtest.build("warrior", 5, "shieldwall", "story", "auto", "normal")
	c.char_name = "Gerd"
	var battle := await _open_battle(c, "bandit_captain", 8, "lw_camp")
	battle._show_skill_info("strike")
	var actor_sp: ArtFigure = battle._sprites[battle.player.id]
	var target_sp: ArtFigure = battle._sprites[battle.enemy.id]
	var k := absf(actor_sp.scale.y)
	actor_sp.position.x = target_sp.position.x - 62.0 * k
	actor_sp.pose_clip(AnimLib.clip_name("@attack", actor_sp.family()), 0.24)
	var pass_at: Vector2 = battle._fx.to_local(target_sp.chest_point()) + Vector2(48.0 * k, -8.0 * k)
	var streak := BattleFx.impact(battle._fx, pass_at, "pierce", {"color": "#e8dcc4", "core": "#fffaf0", "size": 0.9}, k, 1.0, 1.0)
	streak.advance(0.06)
	battle._log_line("Gerd uses Strike.", battle.LOG_COLORS["skill"], true)
	battle._log_line("Gerd's Strike misses Red Lantern Captain.", battle.LOG_COLORS["faded"])
	battle._float_text(battle.enemy.id, "Miss", Color("#dfd3be"), 26)
	await _shot("44_miss")


func _shot_stunned_foe() -> void:
	var c := Playtest.build("paladin", 6, "donar", "story", "auto", "normal")
	c.char_name = "Brunhild"
	var battle := await _open_battle(c, "bandit_captain", 6, "tf_tull")
	battle.engine.add_status(battle.enemy, "stun", 1, 0.0, battle.player)
	battle.engine._flush()
	battle._update_all()
	var tsp: ArtFigure = battle._sprites[battle.enemy.id]
	var burst := BattleFx.impact(battle._fx, battle._fx.to_local(tsp.head_point()), "stun",
		{"color": "#ffd85a", "core": "#fff6c8", "big": true}, absf(tsp.scale.y), 1.0)
	burst.advance(0.12)
	battle._log_line("Brunhild uses Hammer of Justice.", battle.LOG_COLORS["skill"], true)
	battle._log_line("Red Lantern Captain is now Stunned.", battle.LOG_COLORS["debuff"], true)
	battle._float_text(battle.enemy.id, "STUNNED!", Color("#ffd85a"), 34)
	await _shot("44_stun_foe")


func _shot_frozen_foe() -> void:
	var c := Playtest.build("mage", 7, "frost", "story", "auto", "normal")
	c.char_name = "Sibylle"
	var battle := await _open_battle(c, "rod_troll", 7, "lw_den")
	battle.engine.add_status(battle.enemy, "frozen", 1, 0.0, battle.player)
	battle.engine._flush()
	battle._update_all()
	var tsp: ArtFigure = battle._sprites[battle.enemy.id]
	var burst := BattleFx.impact(battle._fx, battle._fx.to_local(tsp.head_point()), "frost",
		{"color": "#7fd8ff", "core": "#ebfbff", "big": true}, absf(tsp.scale.y), 1.0)
	burst.advance(0.10)
	battle._log_line("Sibylle uses Frost Nova.", battle.LOG_COLORS["skill"], true)
	battle._log_line("A Troll Named Rod is now Frozen.", battle.LOG_COLORS["debuff"], true)
	battle._float_text(battle.enemy.id, "FROZEN!", Color("#9fe8ff"), 34)
	await _shot("44_frozen_foe")


func _shot_stunned_hero() -> void:
	var c := Playtest.build("warrior", 6, "berserker", "story", "auto", "normal")
	c.char_name = "Hilda"
	var battle := await _open_battle(c, "burrowkin_tunnelboss", 6, "mine_vein")
	battle.engine.add_status(battle.player, "stun", 1, 0.0, battle.enemy)
	battle.engine._flush()
	battle._waiting_input = false
	battle._update_all()
	battle._skip_banner.add_theme_stylebox_override("panel", UiKit._box(Color("#2e200b", 0.94), Color("#ffd85a"), 4, 10, 2))
	battle._skip_banner_label.text = "Hilda is stunned and loses the turn!"
	battle._skip_banner_label.add_theme_color_override("font_color", Color("#ffd85a"))
	battle._skip_banner.visible = true
	battle._log_line("Hilda is stunned and loses the turn!", battle.LOG_COLORS["debuff"], true)
	battle._float_text(battle.player.id, "Loses turn!", Color("#ffd85a"), 24)
	await _shot("44_stun_hero")


func _shot_two_foes_one_stunned() -> void:
	var c := Playtest.build("paladin", 6, "hospitaller", "story", "auto", "normal")
	c.char_name = "Roland"
	c.map_id = "mine_gallery"
	c.quest_steps["sq_ore"] = 1
	c.quest_progress["sq_ore"] = {"counts": [2], "found": []}
	var battle := await _open_battle(c, "stone_golem", 6, "mine_gallery", [["burrowkin_digger", 6]])
	var foe1: Fighter = battle.enemies[0]
	var foe2: Fighter = battle.enemies[1]
	battle.engine.add_status(foe1, "stun", 1, 0.0, battle.player)
	battle.engine._flush()
	battle._update_all()
	var qmark: Control = battle._panels[foe2.id]["quest_mark"]
	if qmark != null and qmark.visible:
		battle._info.text = "[color=#f2c96a][b]Quest target:[/b][/color]  " + qmark.tooltip_text
	await _shot("44_two_foes_stun")


func _shot_world_quest_foes() -> void:
	var game: Node = root.get_node("Game")
	var c := Playtest.build("warrior", 4, "", "story", "auto", "normal")
	c.char_name = "Konrad"
	c.quests_done = ["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper", "q_grain"]
	# Hedwig Eschbach ("hester") offers q_feud ("available" -> quest-giver "!" over her head),
	# while sq_jackals is active on step 1 ("Jackal pelts" 1/3 -> both Dust Jackals get the quest-foe badge).
	c.quest_steps.erase("q_feud")
	c.quest_steps["sq_jackals"] = 1
	c.quest_progress["sq_jackals"] = {"counts": [1], "found": []}
	c.map_id = "tf_orchard"
	c.map_pos = Vector2(560, 725)
	game.character = c
	game.defeated_roamers.clear()
	game.duel = {}
	game.dungeon = {}
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(12)
	var world: Node = current_scene
	world._grace = 0.0
	var jackals: Array[ScreenActor] = []
	for a: ScreenActor in world._foes.values():
		a.wander = 0.0
		a.goal = null
		jackals.append(a)
	jackals.sort_custom(func(a: ScreenActor, b: ScreenActor) -> bool: return a.position.x < b.position.x)
	if jackals.size() >= 2:
		# First jackal notices the hero (red "!" over head + small gold quest-foe mark beside name label);
		# second jackal stays calm with its small gold quest-foe mark beside its name label.
		jackals[0].position = Vector2(580, 710)
		jackals[0].calm = false
		jackals[0].chasing = 3.0
		jackals[0].ring_alpha = 1.0
		jackals[0].marker = "!foe"
		jackals[0].face_towards(world.player.position)
		jackals[1].position = Vector2(855, 705)
		jackals[1].marker = ""
		world.player.position = Vector2(455, 722)
		world.player.goal = null
		world.player.face_towards(jackals[0].position)
	world._update_markers()
	await _shot("44_quest_foes")


func _run() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	game.persist = false
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	await _frames(6)
	await _shot_miss()
	await _shot_stunned_foe()
	await _shot_frozen_foe()
	await _shot_stunned_hero()
	await _shot_two_foes_one_stunned()
	await _shot_world_quest_foes()
	quit()
