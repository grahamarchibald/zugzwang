extends "res://tests/v73_shots.gd"
## 0.73.4: the battle's text strip, readable costs, a stunned foe, and a walk on the keyboard past someone's plate.


func _hover(b: Node, n: int) -> void:
	(b._buttons[n] as Button).mouse_entered.emit()
	await _frames(3)


func _run() -> void:
	game = root.get_node("Game")
	game.persist = false
	var c := CharacterData.create("BlkPally", "paladin")
	c.level = 6
	game.character = c
	game.current_enemy_id = "burrowkin_digger"
	game.current_enemy_level = 5
	game.current_quest_id = ""
	game.current_scene = "mine_gallery"
	game.current_adds = [["burrowkin_digger", 4]]
	change_scene_to_file("res://scenes/battle.tscn")
	await _secs(3.0)
	var b: Node = current_scene
	for n in b._buttons.size():
		await _hover(b, n)
		print(b._info.get_parsed_text(), " | h=", b._info.get_content_height())
		if n in [0, 1, 2, 3, 4]:
			await _shot("bar_%d" % n)
	b._play([{"type": "stagger", "target": b.enemies[0].id, "text": "x"},
		{"type": "skip", "actor": b.enemies[0].id, "status": "stun", "text": "Kobold Digger is stunned and loses the turn!"}])
	await _secs(0.5)
	await _shot("stun")
	quit()
