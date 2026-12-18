extends TestCase
## 0.36: one talent point on choosing a class, column-gated tiers, keystones, one core ability (Verdict), head /
## shoulder / chest / back slots, and the slower level pace.


func _dummy() -> Fighter:
	var def := {"name": "Dummy", "level": 1, "hp": 5000, "iron": 5, "tide": 1, "flame": 5, "salt": 0, "armor": 0, "ward": 0,
		"weapon": {"damage": 5, "stat": "iron"}, "resource": {"max": 100, "start": 100, "regen": 0}, "skills": ["strike", "defend"]}
	return Fighter.from_enemy(def, 1, "e1")


func _engine(p: Fighter) -> BattleEngine:
	p.stats["tide"] = 100.0
	var eng := BattleEngine.new([p, _dummy()], 7)
	eng.start()
	eng.advance()
	return eng


func test_talent_points_start_at_one() -> void:
	var c := CharacterData.create("H", "paladin")
	for pair in [[1, 1], [3, 1], [4, 1], [5, 2], [10, 7]]:
		c.level = pair[0]
		check_eq(c.talent_points_total(), pair[1], "level %d" % pair[0])


func test_column_gating() -> void:
	var c := CharacterData.create("H", "paladin")
	c.level = 9
	check(c.learn_talent("p_divine_strength") and c.learn_talent("p_divine_strength"), "two Crusader points")
	check(c.learn_talent("p_judgment"), "a Justicar point")
	check(not c.can_learn_talent("p_healing_light")["ok"], "Lightbearer row II stays shut without a Lightbearer row I talent")
	check(not c.talent_open("p_healing_light"), "and is drawn locked")
	check(c.can_learn_talent("p_righteous_fury")["ok"], "Crusader row II opens after a Crusader row I talent")
	check(c.learn_talent("p_devotion"), "a Lightbearer row I talent")
	check(c.can_learn_talent("p_healing_light")["ok"], "now Lightbearer row II opens")


func test_keystones_need_level_ten_and_are_exclusive() -> void:
	var c := CharacterData.create("H", "mage")
	c.level = 10
	for id in ["m_frost_barrier", "m_fireball", "m_winters_chill", "m_ignite", "m_cold_snap", "m_critical_mass"]:
		check(c.learn_talent(id), "learn " + id)
	check(c.learn_talent("mk_deep_winter"), "a keystone at level 10")
	check(not c.can_learn_talent("mk_firestorm")["ok"], "only one keystone")
	c.level = 9
	c.talents.erase("mk_deep_winter")
	check(not c.can_learn_talent("mk_deep_winter")["ok"], "not before level 10")


func test_one_core_ability_each() -> void:
	for pair in [["warrior", "heavy_blow"], ["paladin", "righteous_strike"], ["mage", "frostbolt"]]:
		var c := CharacterData.create("H", pair[0])
		var own := c.known_skills().filter(func(k: String) -> bool: return not k in ["strike", "defend", "use_potion", "shot"])
		check_eq(own, [pair[1]], "%s starts with %s only" % pair)


func test_righteous_strike_becomes_verdict() -> void:
	var c := CharacterData.create("H", "paladin")
	var p := c.to_fighter()
	var eng := _engine(p)
	check_eq(p.resolve_skill("righteous_strike"), "righteous_strike", "a plain strike at 0 Holy Power")
	p.charges = 3
	check_eq(p.resolve_skill("righteous_strike"), "verdict", "Verdict at 3")
	var e: Fighter = eng.first_opponent(p)
	var hp := e.hp
	eng.act("righteous_strike")
	check_eq(p.charges, 0, "Verdict spends the Holy Power")
	check(hp - e.hp > 0, "and hits")


func test_verdict_doubles_the_mark() -> void:
	var dealt := []
	for marked in [false, true]:
		var c := CharacterData.create("H", "paladin")
		var p := c.to_fighter()
		var eng := _engine(p)
		var e: Fighter = eng.first_opponent(p)
		if marked:
			eng.add_status(e, "judged", 2, 0.0, p)
		p.charges = 3
		var hp := e.hp
		eng.act("righteous_strike")
		dealt.append(hp - e.hp)
	var ratio := float(dealt[1]) / float(dealt[0])
	check(ratio > 1.2 and ratio < 1.4, "Judged Verdict hits about +30%%, got x%.2f" % ratio)


func test_deep_winter_freezes_every_third_frostbolt() -> void:
	var c := CharacterData.create("H", "mage")
	c.level = 10
	c.talents["mk_deep_winter"] = 1
	var p := c.to_fighter()
	var eng := _engine(p)
	var e: Fighter = eng.first_opponent(p)
	var frozen := 0
	for i in 3:
		e.remove_status("frozen")
		eng.act("frostbolt")
		if e.has_status("frozen"):
			frozen += 1
		p.resource = p.resource_max
		while not eng.over and (eng.awaiting == null or not eng.awaiting.is_player):
			eng.advance()
			if eng.awaiting != null and not eng.awaiting.is_player:
				eng.act("defend")
	check(frozen >= 1, "the third Frostbolt freezes")


func test_simmering_rage_starts_with_rage() -> void:
	var c := CharacterData.create("H", "warrior")
	c.level = 10
	c.talents["wk_simmering"] = 1
	var p := c.to_fighter()
	_engine(p)
	check(p.resource >= 30.0, "30 Rage at the start")


func test_new_slots_and_old_saves() -> void:
	var c := CharacterData.create("H", "warrior")
	check_eq(c.equipped["chest"], "homespun_clothes", "homespun on the chest")
	check_eq(c.doll_appearance()["helm"], "none", "no helm until one is found")
	var d := c.to_dict()
	d["version"] = 12
	d["equipped"].erase("chest")
	d["equipped"]["armor"] = "adventurers_cloak"
	d["talents"] = {"w_toughness": 1}
	var back := CharacterData.from_dict(d)
	check_eq(back.equipped["back"], "adventurers_cloak", "an old cloak moves to the back")
	check_eq(back.equipped["chest"], "homespun_clothes", "with homespun beneath")
	check(back.talents.is_empty(), "talents refunded for the new trees")
	d["equipped"]["armor"] = "watch_gambeson"
	check_eq(CharacterData.from_dict(d).equipped["chest"], "watch_gambeson", "old armour becomes the chest")


func test_head_and_shoulders_come_late() -> void:
	var db := GameDB.get_db()
	var found := {"head": 0, "shoulder": 0}
	for id: String in db.items:
		var it := db.get_item(id)
		if found.has(it.get("slot", "")):
			found[it["slot"]] += 1
			check(int(it.get("level", 1)) >= 6, "%s is level 6 or more" % id)
			check(String(it.get("shop", "")) == "", "%s never sits in a shop" % id)
	check(found["head"] >= 3 and found["shoulder"] >= 3, "head and shoulder pieces exist")
	var c := CharacterData.create("H", "paladin")
	c.level = 8
	c.add_item("sunward_helm")
	c.add_item("kupfer_spaulders")
	check(c.equip("sunward_helm") and c.equip("kupfer_spaulders"), "a paladin can wear them at 8")
	var look := c.doll_appearance()
	check_eq(look["helm"], "crown_helm", "the helm shows")
	check_eq(look["pauldron"], "plate", "the spaulders show")


func test_slower_levels() -> void:
	check_eq(CharacterData.xp_for_level(1), 112, "level 1 to 2: 80 x 1.4")
	check_eq(CharacterData.xp_for_level(8), int(round((60 * 8 + 20 * 64) * 1.4)), "and so on")
