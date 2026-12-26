extends "res://tests/v73_shots.gd"
## 0.73.1: the hero screen with the chessmen beside the stats, each stat's card in turn, then the Equipment tab.
## SHOT_DIR=... godot --path . -s res://tests/v731_shots.gd


func _run() -> void:
	await _frames(5)
	game = root.get_node("Game")
	game.persist = false
	for cid: String in ["warrior", "mage"]:
		var c := CharacterData.create("Sam", cid)
		c.level = 12
		c.stat_alloc = {"iron": 6, "salt": 12, "flame": 2, "tide": 4}
		var w: Node = await _open("mb_square", c)
		w._toggle_sheet()
		await _secs(1.2)
		for st: String in (CharacterData.CORE_STATS if cid == "warrior" else ["flame"]):
			for r: Node in w._journal.find_children("*", "StatRose", true, false):
				(r as StatRose).focused.emit(st)
				(r as StatRose).focus_stat = st
				(r as StatRose).queue_redraw()
			await _secs(0.3)
			var book: Control = w._journal
			for p: Node in book.find_children("*", "PanelContainer", true, false):
				if (p as Control).size.x > 1000.0:
					print("BOOK %s %s" % [st, (p as Control).get_global_rect()])
					break
			await _shot("731_%s_%s" % [cid, CharacterData.stat_name(st)])
	quit()
