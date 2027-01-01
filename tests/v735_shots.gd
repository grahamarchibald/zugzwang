extends "res://tests/v73_shots.gd"
## 0.73.5 check shots and a click test that sends real mouse events. MODE=world|battle|signs.
## SHOT_DIR=... MODE=signs xvfb-run ... godot --path . -s res://tests/v735_shots.gd


func _run() -> void:
	await _frames(5)
	game = root.get_node("Game")
	game.persist = false
	match OS.get_environment("MODE"):
		"world":
			var w := await _open("abbey_yard", _hero("zzz"))
			w.player.position = Vector2(700, 800)
			await _secs(0.6)
			(game.character as CharacterData).level -= 1
			w._seen_level = game.character.level
			game.character.level += 1
			for k in 9:
				await _secs([0.28, 0.2, 0.2, 0.25, 0.4, 0.5, 0.5, 0.5, 0.4][k])
				await _shot("lw_%d" % k)
		"battle":
			var c := CharacterData.create("Sam", "mage")
			c.level = 5
			c.auto_allocate()
			c.spec_id = "frost"
			c.xp = c.xp_to_next() - 1
			game.character = c
			game.current_enemy_id = "grey_wolf"
			game.current_enemy_level = 5
			game.current_quest_id = ""
			game.current_adds = []
			change_scene_to_file("res://scenes/battle.tscn")
			await _secs(1.0)
			var b := current_scene
			for f: Fighter in b.enemies:
				f.hp = 1
			while not b._waiting_input:
				await process_frame
			b.action_chosen.emit("strike")
			while not b.get_children().any(func(n: Node) -> bool: return not n.find_children("*", "LevelUp", true, false).is_empty()):
				await process_frame
			for k in 8:
				await _secs([0.28, 0.2, 0.2, 0.4, 0.6, 0.6, 0.7, 0.9][k])
				await _shot("lb_%d" % k)
		"signs":
			await _signs()
	quit()


func _mouse(at: Vector2, press: bool) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	root.push_input(m, true)
	if press:
		for down in [true, false]:
			var b := InputEventMouseButton.new()
			b.button_index = MOUSE_BUTTON_LEFT
			b.pressed = down
			b.position = at
			b.global_position = at
			root.push_input(b, true)


## Every sign of every screen, clicked in the middle and near its corners: does it lead through its own exit?
func _signs() -> void:
	var maps: Dictionary = GameDB.get_db().maps
	var tried := 0
	var bad := 0
	var n := 0
	var part := OS.get_environment("PART").to_int()
	for m: String in maps:
		n += 1
		if n % 3 != part or (maps[m].get("exits", []) as Array).is_empty():
			continue
		var w := await _open(m, _hero("zzz"))
		w.c.tips_on = false
		w.set_process(false)
		for tag: Node2D in w._tags_node.get_children():
			var r: Rect2 = tag.hit_rect().grow(-3.0)
			for f: Vector2 in [Vector2(0.5, 0.5), Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
				w._pending = {}
				var at: Vector2 = w.stage.get_global_transform_with_canvas() * (r.position + r.size * f)
				if not Rect2(Vector2.ZERO, root.get_visible_rect().size).has_point(at):
					print("OFF SCREEN ", m, " ", tag.text, " ", at)
					bad += 1
				_mouse(at, true)
				tried += 1
				if not tag.hovered or (not tag.locked and w._pending.get("exit", {}) != tag.exit):
					bad += 1
					print("MISS ", m, " ", tag.text, " ", f, " hovered ", tag.hovered, " went ", w._pending.get("exit", {}).get("label", "nowhere"))
				w.player.goal = null
			_mouse(w.stage.get_global_transform_with_canvas() * (r.get_center()), false)
			await _frames(1)
		await _shot("sign_" + m)
	print("signs: %d clicks, %d bad" % [tried, bad])
