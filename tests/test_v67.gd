extends TestCase
## 0.67: the level cap goes from 10 to 15 for Chapter 2. A fifth talent row (opens at level 11) and level-15 capstones,
## a level-12 ability and a level-14 row for every spec, tier-3 gear, Chapter 2 foes at 11-15. The level-10 loop
## (delves, bounties, boss sets) stays open from 10 and scales with your level; renown waits for 15.

var db := GameDB.get_db()


func _dummy() -> Fighter:
	var def := {
		"name": "Dummy", "level": 12, "hp": 5000, "iron": 5, "tide": 1, "flame": 5, "salt": 0,
		"armor": 0, "ward": 0, "weapon": {"damage": 5, "stat": "iron"},
		"resource": {"max": 100, "start": 100, "regen": 0}, "skills": ["strike", "defend"],
	}
	return Fighter.from_enemy(def, 1, "e1")


func _bulwark_to(c: CharacterData) -> void:
	for id in ["w_shield_wall", "w_shield_wall", "w_toughness", "w_toughness", "w_toughness", "w_shield_mastery",
			"w_shield_mastery", "w_intimidating_shout", "w_intimidating_shout", "wk_unbroken"]:
		check(c.learn_talent(id), "learn " + id)


func test_the_cap_is_fifteen() -> void:
	check_eq(CharacterData.MAX_LEVEL, 15, "the cap")
	check_eq(CharacterData.ENDGAME_LEVEL, 10, "the level-10 loop still opens at 10")
	var c := CharacterData.create("H", "warrior")
	c.level = 10
	check(c.xp_to_next() > 0, "level 10 is no longer the top")
	c.add_xp(1000000)
	check_eq(c.level, 15, "XP stops at 15")
	check(c.renown_xp > 0, "and what is left over starts renown")
	check_eq(c.talent_points_total(), 12, "12 talent points at 15")


func test_old_level_ten_saves_keep_their_renown() -> void:
	var c := CharacterData.create("Old", "mage")
	c.level = 10
	c.renown_xp = 900
	var d := c.to_dict()
	var back := CharacterData.from_dict(d)
	check_eq(back.level, 10, "the hero stays level 10")
	check_eq(back.xp, 0, "with no XP towards 11")
	check_eq(back.renown_xp, 900, "and keeps the renown earned")
	var ranks := Renown.rank_of(back)
	back.add_xp(200)
	check_eq(back.renown_xp, 900, "below 15, new XP levels the hero instead of adding renown")
	check_eq(Renown.rank_of(back), ranks, "the ranks earned stay")


func test_row_five_waits_for_eleven_and_skips_the_keystone_row() -> void:
	check_eq(int(db.talents["warrior"]["tier_requirements"][4]), 8, "row V needs 8 points in the tree (level 11)")
	var c := CharacterData.create("H", "warrior")
	c.level = 12
	for id in ["w_shield_wall", "w_shield_wall", "w_toughness", "w_toughness", "w_toughness", "w_shield_mastery",
			"w_shield_mastery", "w_intimidating_shout"]:
		check(c.learn_talent(id), "learn " + id)
	check_eq(c.gate_tier("bulwark", 4), 2, "row V is gated by row III (row IV is keystones only)")
	check(c.can_learn_talent("w_iron_hide")["ok"], "row V opens: %s" % str(c.can_learn_talent("w_iron_hide")))
	check(not c.can_learn_talent("w_war_banner")["ok"], "but only in a column you have points in")
	var node: Array = db.talents["warrior"]["nodes"].filter(func(n): return n["id"] == "w_iron_hide")
	check_eq(int(node[0].get("min_level", 0)), 11, "row V waits for 11")


func test_capstones_need_fifteen_and_only_one() -> void:
	var c := CharacterData.create("H", "warrior")
	c.level = 14
	_bulwark_to(c)
	check(c.learn_talent("w_iron_hide"), "row V")
	check(not c.can_learn_talent("wc_living_fortress")["ok"], "no capstone at 14")
	c.level = 15
	check(c.learn_talent("wc_living_fortress"), "a capstone at 15")
	check_eq(c.talent_points_total(), c.talents.values().reduce(func(a, b): return a + b, 0), "all 12 points spent")
	c.talents["w_toughness"] = 1   # free a point (the veteran takes one)
	c.talents["w_veteran"] = 1
	var r: Dictionary = c.can_learn_talent("wc_field_marshal")
	check(not r["ok"] and String(r.get("reason", "")).contains("capstone"), "only one capstone: %s" % str(r))


func test_every_tree_has_row_five_and_three_capstones() -> void:
	for cid in ["warrior", "paladin", "mage"]:
		var tree: Dictionary = db.talents[cid]
		check_eq(tree["tier_requirements"].size(), 6, "%s has six rows" % cid)
		for th: Dictionary in tree["themes"]:
			var row5: Array = tree["nodes"].filter(func(n): return int(n["tier"]) == 4 and n["theme"] == th["id"])
			var caps: Array = tree["nodes"].filter(func(n): return int(n["tier"]) == 5 and n["theme"] == th["id"])
			check_eq(row5.map(func(n): return n["kind"]).filter(func(k): return k == "ability").size(), 1, "%s %s: one ability" % [cid, th["id"]])
			check_eq(row5.map(func(n): return n["kind"]).filter(func(k): return k == "passive").size(), 1, "%s %s: one passive" % [cid, th["id"]])
			check(caps.size() == 1 and bool(caps[0].get("capstone", false)) and int(caps[0]["min_level"]) == 15, "%s %s: a capstone" % [cid, th["id"]])
			for n: Dictionary in row5:
				for rk: Dictionary in n["ranks"]:
					for m: Dictionary in rk.get("mods", []):
						if m["type"] == "grant_skill":
							check(db.skills.has(String(m["skill"])), "%s grants a real skill" % n["id"])


func test_every_spec_has_a_level_twelve_skill_and_a_level_fourteen_row() -> void:
	for sid: String in db.spec_keys():
		var sp: Dictionary = db.get_spec_variant(sid)
		var late: Array = sp["skills"].filter(func(e): return int(e["level"]) == 12)
		check_eq(late.size(), 1, "%s: one skill at 12" % sid)
		var row: Array = sp["rows"].filter(func(r): return int(r["level"]) == 14)
		check(row.size() == 1 and row[0]["options"].size() == 3, "%s: three options at 14" % sid)
		if late.size() == 1:
			var cid: String = db.specs[sid.get_slice(":", 0)]["class"]
			var c := CharacterData.create("H", cid)
			c.level = 11
			c.choose_spec(sid)
			check(not c.known_skills().has(late[0]["id"]), "%s: not before 12" % sid)
			c.level = 12
			check(c.known_skills().has(late[0]["id"]), "%s: %s at 12" % [sid, late[0]["id"]])


func test_new_skills_are_drawn_and_animated() -> void:
	var anims: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anims.json"))
	for id in ["rallying_cry", "bloodbath", "war_banner", "holy_wrath", "chains_of_light", "beacon_of_dawn", "cone_of_cold",
			"flamestrike", "arcane_barrage", "shield_charge", "blood_oath", "arrow_storm", "wolfs_dance", "thunderclap",
			"sanctuary", "solar_flare", "wild_hunt", "falling_star", "blizzard"]:
		check(db.skills.has(id), id + " exists")
		check(String(db.get_skill(id).get("icon", "")) != "", id + " has an icon")
		check(anims["skills"].has(id), id + " is mapped to a clip and fx")


func test_war_banner_fills_momentum() -> void:
	var c := CharacterData.create("H", "warrior")
	c.level = 12
	var p := c.to_fighter()
	p.uses_momentum = true
	p.momentum = 0.0
	p.skills.append("war_banner")
	p.stats["tide"] = 200.0   # acts first
	var eng := BattleEngine.new([p, _dummy()], 1)
	eng.start()
	eng.advance()
	var rage := p.resource
	eng.act("war_banner")
	check(p.momentum >= 30.0, "War Banner: +35 Momentum (%s)" % p.momentum)
	check(p.resource > rage, "and Rage")


func test_armor_and_ward_percent_mods() -> void:
	var c := CharacterData.create("H", "mage")
	c.level = 15
	var plain := float(c.final_stats()["ward"])
	c.talents["m_permafrost"] = 2
	var more := float(c.final_stats()["ward"])
	check(more > plain * 1.15, "Permafrost raises Ward (%s -> %s)" % [plain, more])
	var w := CharacterData.create("H", "warrior")
	w.level = 15
	var a0 := float(w.final_stats()["armor"])
	w.talents["w_iron_hide"] = 2
	check(float(w.final_stats()["armor"]) > a0 * 1.12, "Iron Hide raises Armor")


func test_delves_scale_past_ten() -> void:
	var c := CharacterData.create("H", "paladin")
	c.level = 10
	check_eq(Delve.lift(c, 1), 0, "no lift at 10")
	c.level = 14
	check_eq(Delve.lift(c, 1), 4, "four levels of lift at 14")
	check_eq(Delve.lift(c, 0), 0, "the plain mine never lifts")


func test_tier_three_gear_and_chapter_two_levels() -> void:
	var per_class := {"warrior": 0, "paladin": 0, "mage": 0}
	for id: String in db.items:
		var it: Dictionary = db.items[id]
		if int(it.get("level", 0)) >= 11 and String(it.get("shop", "")) != "":
			for cid in per_class:
				if it.get("classes", []).is_empty() or it["classes"].has(cid):
					per_class[cid] += 1
	for cid in per_class:
		check(per_class[cid] >= 6, "%s has tier-3 gear to buy and find (%d)" % [cid, per_class[cid]])
	var c := CharacterData.create("H", "warrior")
	c.level = 13
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var found := false
	for i in 400:
		var drop := Loot.battle_drop(c, 13, true, rng)
		if drop != "" and int(db.get_item(drop).get("level", 0)) >= 11:
			found = true
			break
	check(found, "level-13 foes drop tier-3 gear")
	for mid in ["ew_toll", "ew_kiln", "ew_burned"]:
		for f: Dictionary in db.maps[mid].get("foes", []):
			check(int(f["level"]) >= 11 and int(f["level"]) <= 13, "%s foes are 11-13" % mid)
	for mid in ["ab_road", "ab_gate", "ab_hall", "ab_pit", "ab_crater"]:
		for f: Dictionary in db.maps[mid].get("foes", []):
			check(int(f["level"]) >= 13 and int(f["level"]) <= 15, "%s foes are 13-15" % mid)
