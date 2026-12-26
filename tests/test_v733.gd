extends TestCase
## 0.73.3: the bug report, tips asked for at the start, playtest mode, and a captain who came with his guard.


func test_a_report_says_who_and_where() -> void:
	var c := CharacterData.create("Ada", "warrior")
	c.level = 7
	c.map_id = "mb_square"
	var t := BugReport.text(c)
	for want: String in ["Version " + BugReport.version(), "Hero: Ada, level 7 warrior", "mb_square", "q_cellar (step 0)", "What went wrong"]:
		check(t.contains(want), "the report has '%s'" % want)
	check(BugReport.text(null).contains("No hero yet"), "it works without a hero")


func test_errors_are_picked_from_the_log() -> void:
	var log_text := "Godot Engine\nERROR: Parameter \"synth\" is null.\n   at: x (y.cpp:1)\nSCRIPT ERROR: Bad thing.\n          at: f (res://a.gd:3)\nWARNING: dull\nERROR: Other.\nSCRIPT ERROR: Bad thing.\n          at: f (res://a.gd:3)\n"
	var e := BugReport.errors_in(log_text)
	check_eq(e.size(), 2, "two different errors, no noise and no warnings")
	check_eq(String(e[0]), "ERROR: Other.", "in order of when they last happened")
	check_eq(String(e[1]), "SCRIPT ERROR: Bad thing. at: f (res://a.gd:3) (x2)", "with the place, counted once")
	check_eq(BugReport.errors_in("").size(), 0, "an empty log")


func test_the_report_leaves_the_home_folder_out() -> void:
	check_eq(BugReport.without_home("C:\\Users\\Ada\\x and C:/Users/Ada/y", "C:\\Users\\Ada"), "~\\x and ~/y", "both ways Windows writes it")
	check_eq(BugReport.without_home("a/b", "/"), "a/b", "a home of / changes nothing")


func test_playtest_is_there_in_the_project() -> void:
	check(Playtest.available(), "F9 works when the game runs from the project")


func _captain(adds: Array) -> BattleEngine:
	var p := CharacterData.create("Ada", "warrior").to_fighter()
	var e := Fighter.from_enemy(GameDB.get_db().get_enemy("faceguard_captain"), 1, "e1", 14)
	var side: Array = [p, e]
	for i in adds.size():
		var a := Fighter.from_enemy(GameDB.get_db().get_enemy(String(adds[i])), 1, "e%d" % (i + 2), 13)
		a.make_minion()
		side.append(a)
	var eng := BattleEngine.new(side, 1)
	eng.start()
	return eng


func test_a_captain_alone_calls_a_guard() -> void:
	var eng := _captain([])
	var cap := eng.get_fighter("e1")
	cap.hp = cap.max_hp / 3
	eng._check_phases(cap)
	check_eq(eng.fighters.size(), 3, "one guard comes")
	check(eng.guard_of(cap) != null, "and covers him")


func test_a_captain_with_a_guard_calls_nobody() -> void:
	var eng := _captain(["face_guard"])
	var cap := eng.get_fighter("e1")
	cap.hp = cap.max_hp / 3
	eng._check_phases(cap)
	check_eq(eng.fighters.size(), 3, "nobody new")
	check(eng.guard_of(cap) == eng.get_fighter("e2"), "the guard he brought covers him")
	var late := _captain(["face_guard"])
	var cap2 := late.get_fighter("e1")
	late.get_fighter("e2").hp = 0
	cap2.hp = cap2.max_hp / 3
	late._check_phases(cap2)
	check_eq(late.fighters.size(), 3, "nobody new when that guard has already fallen")
	check(late.guard_of(cap2) == null, "and nobody covers him")
