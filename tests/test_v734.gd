extends TestCase
## 0.73.4: legs that walk on the keyboard, plates and signs that stay put, one place for what an action does, and no
## jolt when someone is stunned.

const BATTLE := "res://scripts/ui/battle.gd"
const WORLD := "res://scripts/world/world.gd"


func _src(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func test_a_step_reached_within_the_frame_still_walks() -> void:
	var a := ScreenActor.create("player", "Hero", ArtFigure.new(), Vector2(400, 700))
	a.goal = Vector2(404, 700)   # what the keyboard sets each frame: less than one step away
	a._process(0.016)
	check_eq(a.position, Vector2(404, 700), "the step is taken")
	check(a.figure.walking, "and the legs move with it")
	a._process(0.016)
	check(not a.figure.walking, "they rest once the key is let go")
	a.figure.free()
	a.free()


func test_signs_and_plates_do_not_follow_the_hero() -> void:
	var src := _src(WORLD)
	check(not src.contains("_lift_tags"), "no sign rises over the hero's head")
	check(src.contains("tag.position = Vector2(_tag_x(tag), tag.home.y)"), "a sign keeps its height")
	var body := src.substr(src.find("func _spread_plates"), 1500)
	check(body.contains("r.position += a.home"), "plates are laid out from where people stand")
	check(body.contains("_actors + _foes.values():"), "without the hero")


func test_an_action_says_what_it_does_in_one_place() -> void:
	var src := _src(BATTLE)
	check(not src.contains("\tb.tooltip_text"), "no tooltip on an action")
	check(not src.contains("qmark.tooltip_text"), "nor on the quest mark, which the strip explains too")
	var b := load(BATTLE) as GDScript
	check_eq(b.call("battle_desc", "A basic weapon attack. Scales with your weapon's stat."), "A basic weapon attack.",
		"the strip shows the damage, not the stat it comes from")
	check_eq(b.call("battle_desc", "Take 50% less damage. Uses your turn."), "Take 50% less damage. Uses your turn.", "the rest stays")
	check(src.contains('Color("#ff7a5a") if heard != "" else UiKit.GOLD'), "costs are gold, not ink on black")


func test_every_description_fits_the_strip() -> void:
	# 1232 px across at 1280 wide, one line under the name, at the smallest size the strip goes down to (11).
	for id: String in GameDB.get_db().skills:
		var d: String = (load(BATTLE) as GDScript).call("battle_desc", String(GameDB.get_db().get_skill(id).get("desc", "")))
		var w := UiKit.font("body").get_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		check(w < 1220.0, "%s is too long for one line (%.0f px)" % [id, w])


func test_losing_a_turn_never_shakes_the_field() -> void:
	var b := load(BATTLE) as GDScript
	check(b.call("loses_turn", [{"type": "damage", "crit": true}, {"type": "status_applied", "status": "stun"}]), "a critical hit that stuns")
	check(b.call("loses_turn", [{"type": "status_applied", "status": "frozen"}]), "a freeze")
	for t: String in ["skip", "stagger", "interrupted"]:
		check(b.call("loses_turn", [{"type": t}]), t)
	check(not b.call("loses_turn", [{"type": "damage", "crit": true}, {"type": "status_applied", "status": "bleed"}]), "a plain critical hit may shake")
	var src := _src(BATTLE)
	check(src.contains("hang.add_child(_skip_banner)"), "and the lost-turn banner takes no room in the top row")


func test_the_strip_shows_the_healing_that_lands() -> void:
	var c := CharacterData.create("Ada", "warrior")
	c.inventory["health_potion"] = 1
	var p := c.to_fighter()
	var eng := BattleEngine.new([p, Fighter.from_enemy(GameDB.get_db().get_enemy("burrowkin_digger"), 1, "e1", 1)], 1)
	eng.start()
	p.hp = p.max_hp
	check_eq(eng.estimate_heal(p, "use_potion"), 0, "nothing at full health")
	p.hp = 1
	check(eng.estimate_heal(p, "use_potion") > 5, "a real number when hurt")
