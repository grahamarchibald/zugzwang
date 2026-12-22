extends TestCase
## 0.45: bosses call helpers into the fight at a health threshold; helpers flee when their summoner falls.


func _boss_fight(enemy_id: String, level: int = 0) -> BattleEngine:
	var c := CharacterData.create("Hero", "warrior")
	c.level = 8
	var p := c.to_fighter(0, "p1")
	var e := Fighter.from_enemy(GameDB.get_db().get_enemy(enemy_id), 1, "e1", level)
	var eng := BattleEngine.new([p, e], 45)
	eng.start()
	return eng


func _types(events: Array) -> Array:
	return events.map(func(ev: Dictionary) -> String: return String(ev.get("type", "")))


func test_phase_summons_a_helper() -> void:
	var eng := _boss_fight("burrowkin_tunnelboss")
	var boss := eng.get_fighter("e1")
	eng._apply_damage(eng.get_fighter("p1"), boss, int(boss.max_hp * 0.3), "physical", {})
	check_eq(eng.fighters.size(), 2, "no helper above half health")
	eng._apply_damage(eng.get_fighter("p1"), boss, int(boss.max_hp * 0.25), "physical", {})
	var evs := eng._flush()
	check(_types(evs).has("summon"), "a summon event: %s" % str(_types(evs)))
	check_eq(eng.fighters.size(), 3, "a helper joins")
	var s := eng.get_fighter("s1")
	check(s != null and s.team == boss.team and s.summoned_by == "e1", "on the boss's side, marked as summoned")
	check_eq(s.enemy_id, "burrowkin_digger", "a digger")
	check(s.max_hp < Fighter.from_enemy(GameDB.get_db().get_enemy("burrowkin_digger"), 1, "x", 2).max_hp, "a minion: less health")
	eng._apply_damage(eng.get_fighter("p1"), boss, 1, "physical", {})
	check_eq(eng.fighters.size(), 3, "each phase summons once")


func test_boss_falls_helpers_flee_and_battle_ends() -> void:
	var eng := _boss_fight("burrowkin_tunnelboss")
	var boss := eng.get_fighter("e1")
	eng._apply_damage(eng.get_fighter("p1"), boss, int(boss.max_hp * 0.6), "physical", {})
	eng._flush()
	var s := eng.get_fighter("s1")
	check(s != null and s.is_alive(), "helper standing")
	eng._apply_damage(eng.get_fighter("p1"), boss, boss.max_hp, "physical", {})
	var t := _types(eng._flush())
	check(t.has("flee") and t.find("defeated") < t.find("flee") and t.find("flee") < t.find("battle_end"), "defeated, flee, victory: %s" % str(t))
	check(not s.is_alive(), "the helper is gone")
	check(eng.over and eng.winner_team == 0, "victory")


func test_summon_cap_power_and_difficulty() -> void:
	var eng := _boss_fight("copper_king")
	var boss := eng.get_fighter("e1")
	var a := eng.summon(boss, "burrowkin_digger", 5)
	var b := eng.summon(boss, "burrowkin_digger", 5, 0.5)
	check(a != null and b != null and a.id != b.id, "two helpers, unique ids")
	check_eq(b.max_hp, roundi(a.max_hp * 0.5), "power 0.5 halves health")
	check(eng.summon(boss, "burrowkin_digger", 5) == null, "no more than %d foes" % BattleEngine.MAX_FOES)
	check(eng.summon(boss, "no_such_enemy") == null, "unknown enemy: nothing")
	var eng2 := _boss_fight("copper_king")
	eng2.difficulty_id = "story"
	var c := eng2.summon(eng2.get_fighter("e1"), "burrowkin_digger", 5)
	check(c.max_hp < a.max_hp, "the battle's difficulty applies to helpers (%d < %d)" % [c.max_hp, a.max_hp])


func test_auto_pilot_aims_at_the_weakest() -> void:
	var eng := _boss_fight("copper_king")
	var s := eng.summon(eng.get_fighter("e1"), "burrowkin_digger", 5)
	check(AutoPilot.aim(eng, eng.get_fighter("p1")) == s, "the helper first")


func test_whole_fights_finish() -> void:
	for id in ["burrowkin_tunnelboss", "copper_king", "grave_warden"]:
		var summoned := 0
		for r in 6:
			var c := Playtest.build("warrior", 8)
			var p := c.to_fighter(0, "p1")
			var e := Fighter.from_enemy(GameDB.get_db().get_enemy(id), 1, "e1", 0)
			var eng := BattleEngine.new([p, e], 450 + r)
			eng.difficulty_id = "story"
			eng.start()
			var guard := 0
			while not eng.over and guard < 2000:
				eng.advance()
				if eng.awaiting != null:
					if eng.awaiting.is_player:
						eng.act(AutoPilot.choose(eng, eng.awaiting), AutoPilot.aim(eng, eng.awaiting).id)
					else:
						eng.ai_act()
				guard += 1
			check(eng.over, "%s fight %d ends" % [id, r])
			if eng.fighters.size() > 2:
				summoned += 1
		check(summoned > 0, "%s called for help at least once" % id)


func test_summon_data() -> void:
	var db := GameDB.get_db()
	var bosses := 0
	for id: String in db.enemies:
		for ph: Dictionary in db.get_enemy(id).get("phases", []):
			check(ph.has("below") and String(ph.get("message", "")) != "", "%s phase has a threshold and a message" % id)
			for call: Dictionary in ph.get("summon", []):
				bosses += 1
				check(not db.get_enemy(String(call["enemy"])).is_empty(), "%s summons a real foe" % id)
				check(float(call.get("power", 1.0)) > 0.0, "%s summon power" % id)
	check(bosses >= 3, "three bosses call for help")
