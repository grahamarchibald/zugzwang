extends TestCase
## The ranged slot (Shot), stat thresholds and flying foes (0.34).


func _dummy(overrides: Dictionary = {}) -> Fighter:
	var def := {
		"name": "Dummy", "level": 1, "hp": 900, "iron": 5, "tide": 1, "flame": 5, "salt": 0,
		"armor": 0, "ward": 0, "weapon": {"damage": 5, "stat": "iron"},
		"resource": {"max": 100, "start": 100, "regen": 0}, "skills": ["strike", "defend"],
	}
	def.merge(overrides, true)
	return Fighter.from_enemy(def, 1, "e1")


func _engine(p: Fighter, e: Fighter, seed_value: int = 42) -> BattleEngine:
	p.stats["tide"] = 100.0
	var eng := BattleEngine.new([p, e], seed_value)
	eng.start()
	eng.advance()
	return eng


func test_every_hero_starts_with_a_ranged_weapon() -> void:
	for cid in ["wanderer", "warrior", "paladin", "mage"]:
		var c := CharacterData.create("Hero", cid)
		check(c.equipped.get("ranged", "") != "", "%s starts with a ranged weapon" % cid)
		var f := c.to_fighter()
		check_eq(f.skills[1], "shot", "%s: Shot sits right after Strike" % cid)
		check_eq(f.shots, CharacterData.BASE_SHOTS, "%s: three shots" % cid)
	check_eq(CharacterData.create("M", "mage").to_fighter().ranged_kind, "magic", "a wand's bolt is magic")


func test_shots_run_out_and_the_first_is_a_volley() -> void:
	var c := CharacterData.create("Hero", "warrior")
	var p := c.to_fighter()
	var e := _dummy()
	var eng := _engine(p, e)
	var first := eng.estimate_damage(p, e, "shot")
	eng.act("shot")
	check_eq(p.shots, 2, "a shot is spent")
	check(p.used_once.has("volley"), "the volley is used")
	var later := eng.estimate_damage(p, e, "shot")
	check_near(first / later, 1.25, 0.01, "the opening volley hits +25%")
	p.shots = 0
	check(not eng.can_use(p, "shot")["ok"], "no shots left")
	c.equipped["ranged"] = ""
	check(not c.to_fighter().skills.has("shot"), "no ranged weapon, no Shot")


func test_thorns_spare_shots_and_flyers_resist_melee() -> void:
	var p := CharacterData.create("Hero", "warrior").to_fighter()
	var e := _dummy({"airborne": true})
	var eng := _engine(p, e)
	check(e.airborne, "the foe flies")
	var melee := eng.estimate_damage(p, e, "strike")
	var e2 := _dummy()
	var eng2 := _engine(CharacterData.create("Hero", "warrior").to_fighter(), e2)
	check_near(melee / eng2.estimate_damage(eng2.fighters[0], e2, "strike"), 0.5, 0.01, "melee does half to a flyer")
	# A spiked shield throws melee back but not shots.
	eng.add_status(e, "spiked", 3, 0.0, e)
	var hp := p.hp
	p.used_once["volley"] = true
	eng.act("shot")
	check_eq(p.hp, hp, "no thorns from a shot")


func test_thresholds_follow_the_stats() -> void:
	var low := StatThresholds.reached({"iron": 14, "salt": 15, "flame": 31, "tide": 45})
	var names: Array = low.map(func(t: Dictionary) -> String: return t["name"])
	check(not names.has("Heavy Hand"), "Strength 14 reaches nothing")
	check(names.has("Hardy"), "Constitution 15 reaches the first step")
	check(names.has("Searing") and not names.has("Wildfire"), "Intellect 31: two steps")
	check(names.has("Light-footed"), "Agility 45: all three")
	check_eq(StatThresholds.next_for("iron", 14.0).get("at", 0), 15, "next Strength step")
	for st in CharacterData.CORE_STATS:
		check_eq((StatThresholds.TABLE[st] as Array).size(), 3, "%s has three steps" % st)


func test_threshold_effects_in_battle() -> void:
	var c := CharacterData.create("Hero", "warrior")
	c.level = 10
	c.stat_alloc["tide"] = 30   # Agility 15 and 30: an extra shot, and first in round one
	c.stat_alloc["salt"] = 20
	var p := c.to_fighter()
	check_eq(p.shots, CharacterData.BASE_SHOTS + 1, "Quick Draw: one more shot")
	check(p.mod("first_wave") > 0.0, "First Move")
	var e := _dummy({"tide": 500})
	var eng := BattleEngine.new([p, e], 7)
	eng.start()
	eng.advance()
	check(eng.awaiting == p, "First Move beats a faster foe in round one")
	# Constitution 15: Defend heals; Constitution 30: the crust.
	p.hp = int(p.max_hp * 0.5)
	var before := p.hp
	eng.act("defend")
	check(p.hp > before, "Hardy: Defend heals")
	p.hp = int(p.max_hp * 0.4)
	eng._apply_damage(e, p, int(p.max_hp * 0.1), "physical", {})
	check(p.has_status("salt_crust"), "Second Wind rises below 35%")


func test_hunter_and_witch_bows() -> void:
	var c := CharacterData.create("Hero", "warrior")
	c.level = 6
	c.choose_spec("hunter")
	var f := c.to_fighter()
	var quick := 1 if float(f.stats["tide"]) >= 15.0 else 0   # Quick Draw (Agility 15) on top
	check_eq(f.shots, CharacterData.BASE_SHOTS + 1 + quick, "a Hunter carries one more shot")
	var w := CharacterData.create("Witch", "mage")
	w.level = 6
	w.choose_spec("rootwitch")
	w.add_item("hunting_shortbow")
	check(w.can_equip("hunting_shortbow")["ok"], "the Root-witch may use a shortbow")
	w.add_item("witch_bow")
	check(w.equip("witch_bow"), "and her own witch-bow")
	var wf := w.to_fighter()
	check_eq(wf.ranged_type, "bow", "a bow in the ranged slot")
	var e := _dummy()
	var eng := _engine(wf, e)
	eng.act("shot")
	check(e.has_status("hexed"), "the witch-bow's shot leaves a Hex")
	var m := CharacterData.create("Mage", "mage")
	m.level = 6
	m.add_item("hunting_shortbow")
	check(not m.can_equip("hunting_shortbow")["ok"], "other Mages may not")


func test_old_saves_get_a_sling() -> void:
	var c := CharacterData.create("Old", "paladin")
	var d := c.to_dict()
	d["version"] = 11
	(d["equipped"] as Dictionary).erase("ranged")
	var back := CharacterData.from_dict(d)
	check_eq(back.equipped.get("ranged", ""), "shepherds_sling", "a sling for an old save")


func test_kupferberg_dungeon_data() -> void:
	var db := GameDB.get_db()
	var d := db.get_dungeon("kupferberg")
	check(not d.is_empty(), "the Deep Kupferberg exists")
	var rooms: Array = d.get("rooms", [])
	check_eq(rooms.size(), 4, "four rooms")
	for i in rooms.size():
		var foes := db.room_foes("kupferberg", i)
		check(foes.size() >= 2, "room %d is a pack" % (i + 1))
		for f: Array in foes:
			check(not db.get_enemy(String(f[0])).is_empty(), "%s exists" % f[0])
	check(db.get_enemy("pit_bat").get("airborne", false), "pit bats fly")
	check(db.get_enemy(String(db.room_foes("kupferberg", 3)[0][0])).get("boss", false), "the last room has the boss")
	check(not db.get_map(String(d["map"])).is_empty(), "the entrance screen exists")
	var npcs: Array = db.get_map(String(d["map"])).get("npcs", [])
	check(npcs.any(func(n: Dictionary) -> bool: return n.get("dungeon", "") == "kupferberg"), "someone shows the way down")


func test_pack_fight_and_enrage() -> void:
	var db := GameDB.get_db()
	var c := Playtest.build("paladin", 7, "hospitaller", "story", "auto", "normal")
	var r := Playtest.dungeon_sim(c, "kupferberg", "normal", 2)
	check_eq((r["rooms"] as Array).size(), 4, "the sim walks every room")
	check(int(r["rooms"][0]) == 2, "the first room is won")
	var king := Fighter.from_enemy(db.get_enemy("copper_king"), 1, "e1", 6)
	var digger := Fighter.from_enemy(db.get_enemy("burrowkin_digger"), 1, "e2", 5)
	var full := digger.max_hp
	digger.make_minion()
	check(digger.max_hp < full, "a minion is lighter")
	var p := c.to_fighter()
	var eng := BattleEngine.new([p, king, digger], 5)
	eng.start()
	eng.round_num = king.enrage_round - 1
	eng.turn_queue = []
	eng.advance()
	check(king.has_status("frenzied"), "the Copper King is frenzied at his enrage round")
