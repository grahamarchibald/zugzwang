extends "res://tests/v73_shots.gd"
## 0.73.5: does every hero page, and the battle's Spellbook, show whole at 1280x720, without scrolling? Every class and
## specialisation, with saved builds and full talents; and does every explanation fit the Talents page's card?
## godot --headless --path . -s res://tests/fit_hero_screen.gd   (expect "hero screen: 0 problem(s)"; SHOT_DIR for pictures)
var bad := 0


func _run() -> void:
	await _frames(5)
	game = root.get_node("Game")
	game.persist = false
	root.size = Vector2i(1280, 720)
	var shots := OS.get_environment("SHOT_DIR") != ""
	var db := GameDB.get_db()
	var heroes: Array = [["wanderer", 1, ""]]
	for cl: String in ["warrior", "paladin", "mage"]:
		heroes.append_array([[cl, 1, ""], [cl, 7, ""]])
		for sp: Dictionary in db.specs_for(cl):
			heroes.append([cl, 15, sp["id"]])
	for row: Array in heroes:
		var c := CharacterData.create("Maximilian", row[0])
		c.level = row[1]
		c.spec_id = row[2]
		c.auto_allocate()
		if row[0] != "wanderer":
			AutoPilot.spend_talents(c)
		for lv: int in row[1]:
			c.level_seconds[str(lv)] = 4321.0 + lv * 60
		c.play_seconds = 400000.0
		for i in 2:
			c.save_build(i, "A rather long build name")
		game.character = c
		var who := "%s %d %s" % row
		var j: Control = load("res://scripts/ui/journal.gd").new("hero")
		root.add_child(j)
		await _frames(3)
		for t: String in ["Character", "Talents", "Equipment", "Abilities"]:
			j.show_tab(t)
			await _frames(3)
			_fits(who + " " + t, j._tabs.get_node(t))
			if t == "Talents":
				_cards(who, c, j._tabs.get_node(t))
			if shots:
				await _shot("%s_%s" % [who.replace(" ", "_").replace(":", "-"), t])
		j.queue_free()
		await _frames(1)
		if row[1] == 15:
			await _spellbook(who, shots)
	print("hero screen: %d problem(s)" % bad)
	quit(1 if bad > 0 else 0)


func _fits(what: String, s: ScrollContainer) -> void:
	var need: float = (s.get_child(0) as Control).get_combined_minimum_size().y
	if need > s.size.y or (s.get_child(0) as Control).get_combined_minimum_size().x > s.size.x:
		bad += 1
		print("SCROLLS %s: needs %d of %d" % [what, need, s.size.y])


func _cards(who: String, c: CharacterData, tab: Node) -> void:
	for card: Control in tab.find_children("TalentDetail", "", true, false):
		var check := func(what: String) -> void:
			var t: RichTextLabel = card._text
			if t.get_content_height() > t.size.y:
				bad += 1
				print("CUT OFF %s: %s needs %d of %d" % [who, what, t.get_content_height(), t.size.y])
		for n: Dictionary in c.talent_tree()["nodes"]:
			card.show_talent(c, n, func(_id: String) -> void: pass)
			check.call(n["name"])
		for r: Dictionary in c.spec_rows():
			for o: Dictionary in r["options"]:
				card.show_option(6, o["name"], "", o.get("desc", ""), "", "", false, c)
				check.call(o["name"])


func _spellbook(who: String, shots: bool) -> void:
	game.current_enemy_id = "grey_wolf"
	game.current_enemy_level = 15
	game.current_quest_id = ""
	game.current_adds = []
	change_scene_to_file("res://scenes/battle.tscn")
	await _frames(8)
	current_scene._toggle_spellbook()
	await _frames(4)
	for tabs: TabContainer in current_scene._spellbook.find_children("*", "TabContainer", true, false):
		for i in tabs.get_tab_count():
			tabs.current_tab = i
			await _frames(3)
			_fits("%s spellbook %s" % [who, tabs.get_child(i).name], tabs.get_child(i))
			if shots:
				await _shot("%s_book_%d" % [who.replace(" ", "_").replace(":", "-"), i])
	current_scene.queue_free()   # or the book covers the next hero's pictures
	await _frames(2)
