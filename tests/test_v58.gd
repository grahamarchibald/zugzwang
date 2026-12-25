extends TestCase
## 0.58: dialogue portraits show the speaker's own painted figure, and the title screen has no separate New Game
## button (each empty slot has its own New character).


func _story_speakers() -> Array:
	var used := {}
	var walk := func(o: Variant, me: Callable) -> void:
		if o is Dictionary:
			if (o as Dictionary).has("speaker"):
				used[String((o as Dictionary)["speaker"])] = true
			for v: Variant in (o as Dictionary).values():
				me.call(v, me)
		elif o is Array:
			for v: Variant in o:
				me.call(v, me)
	walk.call(GameDB.get_db().story.get("chapters", []), walk)
	return used.keys()


func test_every_speaker_has_a_portrait() -> void:
	var speakers := _story_speakers()
	check(speakers.size() > 15, "the story has its speakers (%d)" % speakers.size())
	for sid: String in speakers:
		if sid == "narrator":
			check(Portrait.look_for(sid).is_empty(), "the narrator keeps the quill")
			continue
		var src := Portrait.look_for(sid)
		check(not src.is_empty(), "%s has a figure for the portrait" % sid)
		var fig := Portrait.figure_for(src)
		check(fig != null, "%s's figure can be built" % sid)
		if fig != null:
			fig.free()


func test_speakers_off_the_map_get_a_look_or_their_foe() -> void:
	check(Portrait.look_for("venn").get("look", null) is Dictionary, "Captain Venn has her own look")
	check_eq(String(Portrait.look_for("jory").get("enemy", "")), "two_knife_jory", "Jörg is drawn as the foe you fight")
	check_eq(String(Portrait.look_for("blackplaguez").get("enemy", "")), "blackplaguez", "Blackplaguez as his foe")
	check(Portrait.look_for("hester").get("look", null) is Dictionary, "a townsperson is drawn as they stand in the world")
	check(Portrait.look_for("nobody_at_all").is_empty(), "an unknown speaker has no figure")


func test_the_portrait_modes() -> void:
	var p := Portrait.new()
	p.show_quill()
	check_eq(p.mode, "quill", "the narrator's quill")
	p.show_source({}, "H", Color.RED)
	check_eq(p.mode, "letter", "no figure: the letter medallion")
	check_eq(p.letter, "H", "with the first letter of the name")
	p.show_source({"look": {"build": "f", "hair_style": "braid"}}, "W", Color.BLUE)
	check_eq(p.mode, "figure", "a look: the painted figure")
	check(p.figure != null, "the figure is built")
	var first := p.figure
	p.show_source({"look": {"build": "f", "hair_style": "braid"}}, "W", Color.BLUE)
	check(p.figure == first, "the same speaker's next line keeps the same figure")
	check(p.find_child("View", false, false) is SubViewport, "the figure is painted offscreen and cut into a circle")
	p.free()


func test_the_dialogue_box_uses_the_portraits() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/world/story_panel.gd")
	check(src.contains("_portrait = Portrait.new()"), "the dialogue box has a Portrait")
	check(src.contains("Portrait.look_for(speaker_id)"), "a speaker's line shows their figure")
	check(src.contains('{"enemy": String(step["enemy"])}'), "a battle intro shows the foe")
	check(src.contains('{"look": c.doll_appearance()}'), "a choice shows your hero")
	var world := FileAccess.get_file_as_string("res://scripts/world/world.gd")
	check(world.contains('chatter(a.display_name, a.speaker, col, text, a.data.get("look", {})'),
		"townsfolk who are not story speakers show their own figure too")


func test_the_title_screen_has_no_separate_new_game_button() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	check(not src.contains('UiKit.button("New Game"'), "no New Game button")
	check(not src.contains("_new_btn"), "and nothing left that refers to it")
	check(src.contains('UiKit.button("New character", _show_new_game.bind(s), 150)'), "each empty slot starts a new character")
	check(src.contains("delete one to make room"), "with every slot full, the heading says how to make room")
