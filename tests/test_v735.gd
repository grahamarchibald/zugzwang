extends TestCase
## 0.73.5: the level-up moment, hero pages without scrolling, and signs you can click.


func test_level_up_lists_what_the_level_brought() -> void:
	var c := CharacterData.create("Sam", "warrior")
	c.level = 6
	var g := LevelUp.gains(c, 5)
	check(g.has("+3 attribute points"), "the attribute points (%s)" % [g])
	check(g.has("+1 talent point"), "and the talent point")
	check(LevelUp.gains(c, 4).has("+6 attribute points"), "two levels at once count together")
	c.spec_id = "berserker"
	check(LevelUp.gains(c, 5).any(func(s: String) -> bool: return s == "Berserker: choose 1 of 3"), "a new row of the specialisation is named")
	var w := CharacterData.create("Sam", "wanderer")
	w.level = 2
	check(not LevelUp.gains(w, 1).any(func(s: String) -> bool: return s.contains("talent")), "a Wanderer hears nothing of talents")


func test_level_up_has_its_own_sound_and_the_old_one_is_kept_for_ranks() -> void:
	var s: AudioStreamWAV = load("res://assets/sfx/level_up.wav")
	check(s != null and s.stereo and s.get_length() > LevelUp.LENGTH, "the sound rings on past the light")
	check(ResourceLoader.exists("res://assets/sfx/rank_up.wav"), "renown ranks and promotions keep the short one")


func test_level_up_gives_the_hero_back_as_they_were() -> void:
	var stage := Node2D.new()
	var hero := Node2D.new()
	hero.modulate = Color(0.9, 0.9, 0.9)
	hero.z_index = 3
	stage.add_child(hero)
	var c := CharacterData.create("Sam", "mage")
	c.level = 2
	var l := LevelUp.play(hero, 180.0, c, 1)
	l._ready()
	l._process(1.0)
	check(hero.modulate.r > 0.9 and hero.z_index > 50, "lit, and in front")
	l.finish()
	check_eq(hero.modulate, Color(0.9, 0.9, 0.9), "then as before")
	check_eq(hero.z_index, 3, "and back in the crowd")
	stage.free()


func _tag(text: String, side: String, at: Vector2) -> Node2D:
	var world: GDScript = load("res://scripts/world/world.gd")
	var t: Node2D = (world.get_script_constant_map()["ExitTag"] as GDScript).new()
	t.set("text", text)
	t.set("side", side)
	t.position = at
	return t


func test_the_whole_sign_is_the_button() -> void:
	var t := _tag("North road to Dornfeld", "door", Vector2(631, 482))
	var board: Rect2 = t.call("board")
	var hit: Rect2 = t.call("hit_rect")
	check(hit.encloses(Rect2(board.position + t.position, board.size)), "every corner of the board counts")
	check(hit.size.x > board.size.x, "with a little to spare")
	t.free()


func test_hero_pages_keep_their_short_texts() -> void:
	for r: Dictionary in Renown.RANKS:
		check(String(r["reward"]).length() <= 48, "%s fits its line on the Character page" % r["name"])
