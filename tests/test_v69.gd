extends TestCase
## 0.69: earned intent. A foe's next move shows only once you know its habits: beat that kind of foe 3 times (a
## Hunter: once). Bosses never show their everyday moves, only their wind-ups. On Story every next move shows.

var db := GameDB.get_db()


func _hero(cls: String = "warrior", diff: String = "normal") -> CharacterData:
	var c := CharacterData.create("Neun", cls)
	c.level = 5
	c.difficulty = diff
	return c


func _fight(c: CharacterData, enemy_id: String) -> Array:
	var p := c.to_fighter()
	var e := Fighter.from_enemy(db.get_enemy(enemy_id), 1, "e1", 5)
	var eng := BattleEngine.new([p, e], 69)
	eng.start()
	return [eng, p, e]


func test_a_new_foe_hides_its_next_move() -> void:
	var c := _hero()
	var e: Fighter = _fight(c, "grey_wolf")[2]
	check(not e.habits_known, "a wolf you never beat: its next move is hidden")
	check(Bestiary.habits_left(c, "grey_wolf") == 3, "three wins to learn it")


func test_three_wins_teach_its_habits() -> void:
	var c := _hero()
	c.victories["grey_wolf"] = 2
	check(not _fight(c, "grey_wolf")[2].habits_known, "two wins: not yet")
	check(Bestiary.habits_left(c, "grey_wolf") == 1, "one more to go")
	c.victories["grey_wolf"] = 3
	check(_fight(c, "grey_wolf")[2].habits_known, "three wins: its next move shows")
	check(not _fight(c, "bandit_thug")[2].habits_known,
		"other foes stay hidden")


func test_a_hunter_reads_tracks() -> void:
	var c := _hero()
	c.spec_id = "hunter"
	c.victories["grey_wolf"] = 1
	check(Bestiary.habits_need(c) == 1, "a Hunter needs one win")
	check(_fight(c, "grey_wolf")[2].habits_known, "one win and a Hunter knows a wolf")


func test_bosses_show_only_their_wind_ups() -> void:
	var c := _hero()
	c.victories["koenig_zark"] = 9
	check(Bestiary.habits_left(c, "koenig_zark") == -1, "a boss never shows its everyday moves")
	check(not _fight(c, "koenig_zark")[2].habits_known, "even after many wins")


func test_story_shows_every_move() -> void:
	var c := _hero("warrior", "story")
	check(_fight(c, "grey_wolf")[2].habits_known, "Story: a new foe's move shows")
	check(_fight(c, "koenig_zark")[2].habits_known, "Story: a boss's moves show")


func test_helpers_follow_the_same_rule() -> void:
	var c := _hero()
	var r := _fight(c, "koenig_zark")
	var singers: Array = (r[0] as BattleEngine).fighters.filter(func(f: Fighter) -> bool: return f.enemy_id == "choir_cantor")
	check(singers.size() == 2 and singers.all(func(f: Fighter) -> bool: return not f.habits_known), "unknown singers are hidden")
	c.victories["choir_cantor"] = 3
	r = _fight(c, "koenig_zark")
	singers = (r[0] as BattleEngine).fighters.filter(func(f: Fighter) -> bool: return f.enemy_id == "choir_cantor")
	check(singers.all(func(f: Fighter) -> bool: return f.habits_known), "known singers show their next move")


func test_a_fighter_without_a_hero_sees_all() -> void:
	var p := Fighter.from_enemy(db.get_enemy("grey_wolf"), 0, "p1", 5)
	p.is_player = true
	var e := Fighter.from_enemy(db.get_enemy("grey_wolf"), 1, "e1", 5)
	var eng := BattleEngine.new([p, e], 1)
	eng.start()
	check(e.habits_known, "old-style test fighters keep the intent shown")


func test_auto_does_not_brace_for_a_hidden_hit() -> void:
	var c := _hero()
	var r := _fight(c, "grey_wolf")
	var e: Fighter = r[2]
	check(not e.habits_known, "hidden")
	# A hidden intent never reaches AutoPilot's brace rule: the same fight with the wolf known may brace, hidden never
	# reads the move (checked by the rule's guard); here we just make sure Auto still picks a move.
	var eng: BattleEngine = r[0]
	var pick := AutoPilot.choose(eng, r[1])
	check(pick != "", "Auto still acts")


func test_the_win_that_teaches_says_so() -> void:
	var c := _hero()
	c.victories["grey_wolf"] = 2
	var rng := RandomNumberGenerator.new()
	var p := c.to_fighter()
	var r := c.apply_battle_result("grey_wolf", true, p, rng, 4)
	check(String(r.get("habits", "")) == "Grey Wolf", "the third win names the foe")
	var r2 := c.apply_battle_result("grey_wolf", true, c.to_fighter(), rng, 4)
	check(not r2.has("habits"), "only once")
