extends TestCase
## Specialisations: data, choosing one in the story, kit, skills by level, masteries, row picks and the new mechanics.

var db := GameDB.get_db()


func _dummy(overrides: Dictionary = {}) -> Fighter:
	var def := {
		"name": "Dummy", "level": 5, "hp": 2000, "iron": 5, "tide": 1, "flame": 5, "salt": 0,
		"armor": 0, "ward": 0, "weapon": {"damage": 5, "stat": "iron"},
		"resource": {"max": 100, "start": 100, "regen": 0}, "skills": ["strike", "defend"],
	}
	def.merge(overrides, true)
	return Fighter.from_enemy(def, 1, "e1")


func _specced(cid: String, sid: String, lvl: int = 5) -> CharacterData:
	var c := CharacterData.create("Hero", cid)
	c.level = lvl
	check(c.choose_spec(sid), "%s can take %s" % [cid, sid])
	c.add_item(c.spec_def()["kit"])
	c.equip(c.spec_def()["kit"])
	return c


func _engine(p: Fighter, e: Fighter, seed_value: int = 7) -> BattleEngine:
	p.stats["tide"] = 200.0   # always acts first
	var eng := BattleEngine.new([p, e], seed_value)
	eng.start()
	eng.advance()
	return eng


func test_every_class_has_three_specs() -> void:
	for cid in ["warrior", "paladin", "mage"]:
		check_eq(db.specs.values().filter(func(x): return x["class"] == cid).size(), 3, "%s specs" % cid)
	check_eq(db.specs_for("warrior").size(), 4, "the Hunter's two paths are listed apart")
	check_eq(db.spec_keys().size(), 10, "nine specs, ten spec keys")
	for sid: String in db.spec_keys():
		var sp: Dictionary = db.get_spec_variant(sid)
		check(db.items.has(sp["kit"]), "%s kit exists" % sid)
		check_eq(db.get_item(sp["kit"]).get("spec", ""), sid.get_slice(":", 0), "%s kit is tied to the spec" % sid)
		check_eq(sp["skills"].size(), 2, "%s has its signature at once and one more at level 12" % sid)
		check_eq(int(sp["skills"][1]["level"]), 12, "%s: the second comes at level 12 (0.67)" % sid)
		var granting: Array = []
		for r in sp["rows"]:
			for o in r["options"]:
				if o.has("skill"):
					granting.append(int(r["level"]))
		check(granting.has(8) and granting.has(10), "%s: a skill to choose at 8 and a capstone at 10" % sid)
		check_eq(sp["rows"].size(), 4, "%s has four rows (the fourth at level 14 since 0.67)" % sid)
		for e in sp["skills"]:
			check(db.skills.has(e["id"]), "%s skill %s exists" % [sid, e["id"]])
			check(db.get_skill(e["id"]).has("icon"), "%s skill %s has an icon" % [sid, e["id"]])
		for r in sp["rows"]:
			check_eq(r["options"].size(), 3, "%s row %d offers three" % [sid, r["level"]])
			for o in r["options"]:
				if o.has("skill"):
					check(db.skills.has(o["skill"]), "%s option %s grants a real skill" % [sid, o["id"]])
				for m in o.get("mods", []):
					if m.has("skill"):
						check(db.skills.has(m["skill"]), "%s option %s modifies a real skill %s" % [sid, o["id"], m["skill"]])
		check(not CharacterData.format_mastery(sp, 6).contains("{"), "%s mastery text fills in" % sid)


func test_second_piece_offers_your_class_specs() -> void:
	var q := db.get_quest("q_kit")
	check(not q.is_empty(), "The Second Piece exists")
	check(q.get("requires", []).has("q_jory"), "it follows Two-Knife Jörg")
	for cid in ["warrior", "paladin", "mage"]:
		var c := CharacterData.create("Hero", cid)
		c.level = 5
		c.quests_done.append("q_jory")
		check_eq(c.quest_status("q_kit"), "available", "%s: the second piece waits after Jörg" % cid)
		while c.current_step("q_kit").get("type", "") != "choice":
			c.advance_quest("q_kit")
		var opts := c.visible_options(c.current_step("q_kit"))
		check_eq(opts.size(), 4 if cid == "warrior" else 3, "%s sees its pieces (the Hunter's bow and blade apart)" % cid)
		var shown := c.visible_lines(db.get_quest("q_kit")["steps"][0]["lines"])
		check_eq(shown.size(), 4, "%s sees one table description" % cid)
		c.choose_option("q_kit", 2)
		check_eq(c.spec_id, String(opts[2]["set_spec"]), "%s took the third piece" % cid)
		var res := c.claim_reward("q_kit")
		var kit: String = c.spec_def()["kit"]
		check(res["loot"].has(kit), "%s is handed the kit" % cid)
		check(c.equipped.values().has(kit), "%s puts the kit on" % cid)
		check(c.known_skills().has(c.spec_def()["skills"][0]["id"]), "%s knows the signature at once" % cid)


func test_spec_skills_are_choices() -> void:
	var c := _specced("mage", "frost", 4)
	check(c.known_skills().has("frost_nova"), "signature even below level 5")
	c.level = 10
	check(not c.known_skills().has("ice_lance") and not c.known_skills().has("absolute_zero"), "nothing else comes free")
	check(c.pick_spec_option(8, "fr_ice_lance"), "Ice Lance is a level 8 choice")
	check(c.known_skills().has("ice_lance"), "picking it teaches it")
	check(c.pick_spec_option(10, "fr_absolute_zero"), "the capstone is a level 10 choice")
	check(c.known_skills().has("absolute_zero"), "capstone learned")
	check(c.skill_schedule().any(func(e): return e["id"] == "absolute_zero" and e.get("spec", false)), "schedule lists spec skills")


func test_rows_open_by_level_and_grant() -> void:
	var c := _specced("mage", "frost", 5)
	check(not c.pick_spec_option(6, "fr_frozen_orb"), "row 6 is closed at level 5")
	c.level = 6
	check(c.pick_spec_option(6, "fr_frozen_orb"), "row 6 opens at 6")
	check(c.known_skills().has("frozen_orb"), "the pick grants Frozen Orb")
	check(c.pick_spec_option(6, "fr_bitter"), "a pick can be changed")
	check(not c.known_skills().has("frozen_orb"), "changing it takes the skill away")
	check_near(c.talent_mods().get("skill_damage_pct", {}).get("frostbolt", 0.0), 0.3, 0.001, "Bitter Cold adds Frostbolt damage")
	check(not c.pick_spec_option(6, "sw_iron_rim"), "another spec's option is refused")


func test_mastery_grows_with_level() -> void:
	var c := _specced("warrior", "shieldwall", 5)
	var at5 := float(c.talent_mods().get("block", 0.0))
	c.level = 9
	var at9 := float(c.talent_mods().get("block", 0.0))
	check(at5 > 0.0 and at9 > at5, "Bulwark grows (%s -> %s)" % [at5, at9])
	check(c.mastery_text().contains("%d" % roundi(at9)), "mastery text shows today's number")


func test_kit_rules_and_two_hands() -> void:
	var c := CharacterData.create("Hero", "paladin")
	c.level = 5
	c.add_item("donars_hammer")
	check(not c.can_equip("donars_hammer")["ok"], "a spec's kit needs the spec")
	c.choose_spec("donar")
	check(c.equipped["off_hand"] != "", "the paladin starts with a shield")
	check(c.equip("donars_hammer"), "Donar's Hammer goes on")
	check_eq(c.equipped["off_hand"], "", "a two-handed hammer takes the shield off")
	check(int(c.inventory.get("wooden_shield", 0)) > 0, "the shield goes to the bag")
	check(not c.can_equip("wooden_shield")["ok"], "no shield while both hands are full")
	check(not c.choose_spec("frost"), "a paladin cannot take a mage spec")


func test_choosing_a_new_class_clears_the_spec() -> void:
	var c := _specced("warrior", "berserker")
	c.choose_class("mage")
	check_eq(c.spec_id, "", "spec cleared with the class")


func test_save_round_trip() -> void:
	var c := _specced("paladin", "sunpriest", 8)
	c.pick_spec_option(6, "sp_penance")
	var back := CharacterData.from_dict(c.to_dict())
	check_eq(back.spec_id, "sunpriest", "spec saved")
	check_eq(back.spec_picks.get("6", ""), "sp_penance", "row pick saved")
	check(back.known_skills().has("penance"), "granted skill after load")


func test_holy_shock_heals_or_strikes() -> void:
	var p := _specced("paladin", "hospitaller").to_fighter()
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("holy_shock")
	check(e.hp < e.max_hp, "at full HP Holy Shock strikes")
	var p2 := _specced("paladin", "hospitaller").to_fighter()
	p2.hp = int(p2.max_hp * 0.3)
	var e2 := _dummy()
	var eng2 := _engine(p2, e2)
	var before := p2.hp
	eng2.act("holy_shock")
	check(p2.hp > before, "hurt, Holy Shock heals")
	check_eq(e2.hp, e2.max_hp, "and does not strike")
	check_eq(p2.charges, 1, "either way it gives Holy Power")


func test_wergeld_heals_what_you_took() -> void:
	var p := _specced("warrior", "berserker").to_fighter()
	p.resource = 100.0
	var eng := _engine(p, _dummy())
	p.hp = p.max_hp - 120
	p.taken_log = [80, 40]
	var before := p.hp
	eng.act("wergeld")
	var healed := p.hp - before
	var floor_heal := int(p.max_hp * 0.06)
	check(healed >= floor_heal + 30, "Wergeld heals the floor plus 30%% of 120 taken (healed %d)" % healed)
	var q := _specced("warrior", "berserker").to_fighter()
	q.resource = 100.0
	var eng2 := _engine(q, _dummy())
	q.hp = q.max_hp - 120
	var b2 := q.hp
	eng2.act("wergeld")
	check(q.hp - b2 < healed, "less when nothing was taken")


func test_damage_taken_is_remembered_two_turns() -> void:
	var p := _specced("warrior", "berserker").to_fighter()
	var e := _dummy({"iron": 30})
	var eng := _engine(p, e)
	eng.act("defend")
	eng.advance()
	eng.act("strike")
	check(p.recent_taken() > 0, "the enemy's hit is remembered")
	var taken := p.recent_taken()
	eng.advance()   # the hero's turn: last turn's damage is the older half now
	check_eq(p.recent_taken(), taken, "still counted on the next turn")


func test_blood_shield_from_overheal() -> void:
	var c := _specced("warrior", "berserker", 8)
	var p := c.to_fighter()
	check(p.mod("overheal_shield") > 0.0 and p.mod("lifesteal") > 0.0, "Wolf's Blood: lifesteal and blood shield")
	var eng := _engine(p, _dummy())
	eng._heal(p, p, 100, {})
	var st := p.get_status("blood_shield")
	check(not st.is_empty(), "healing at full HP raises a Blood Shield")
	check(float(st.get("magnitude", 0)) > 40.0 and float(st.get("magnitude", 0)) <= p.max_hp * 0.25, "a share of the overflow, capped")


func test_bloodletting_drains() -> void:
	var c := _specced("warrior", "berserker", 8)
	check(c.pick_spec_option(8, "be_aderlass"), "Bloodletting is a level 8 choice")
	var p := c.to_fighter()
	p.resource = 100.0
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("aderlass")
	check(e.has_status("let_blood"), "the enemy bleeds")
	p.hp = int(p.max_hp * 0.5)
	var before := p.hp
	eng.advance()   # the enemy's turn starts: the bleed ticks and drains
	check(p.hp > before, "the bleed heals the Berserker")


func test_red_mist_hits_harder_when_hurt() -> void:
	var c := _specced("warrior", "berserker", 10)
	c.pick_spec_option(10, "bz_red_mist")
	var p := c.to_fighter()
	var e := _dummy()
	var eng := BattleEngine.new([p, e], 1)
	var eff: Dictionary = db.get_skill("heavy_blow")["effects"][0]
	var full := eng._raw_damage(p, eff, db.get_skill("heavy_blow"), {}, e)
	p.hp = int(p.max_hp * 0.2)
	var hurt := eng._raw_damage(p, eff, db.get_skill("heavy_blow"), {}, e)
	check(hurt > full * 1.2, "Red Mist: %s -> %s" % [full, hurt])


func test_shatter_and_ice_lance_vs_frozen() -> void:
	var p := _specced("mage", "frost", 7).to_fighter()
	var e := _dummy()
	var eng := BattleEngine.new([p, e], 1)
	var lance: Dictionary = db.get_skill("ice_lance")
	var plain := eng._raw_damage(p, lance["effects"][0], lance, {}, e)
	e.statuses.append({"id": "chill", "turns": 2, "stacks": 1, "magnitude": 0.0, "source": p.id})
	var chilled := eng._raw_damage(p, lance["effects"][0], lance, {}, e)
	e.statuses = [{"id": "frozen", "turns": 1, "stacks": 1, "magnitude": 0.0, "source": p.id}]
	var frozen := eng._raw_damage(p, lance["effects"][0], lance, {}, e)
	check(chilled > plain, "Shatter adds damage to Chilled targets")
	check(frozen > chilled * 2.0, "Ice Lance triples against Frozen (%s vs %s)" % [frozen, plain])


func test_frost_nova_freezes() -> void:
	var p := _specced("mage", "frost").to_fighter()
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("frost_nova")
	check(e.has_status("frozen"), "the enemy is Frozen")


func test_hunter_goes_first_and_opens_hard() -> void:
	var c := _specced("warrior", "hunter")
	var p := c.to_fighter()
	check(p.mod("initiative") >= 100.0, "First Strike initiative")
	var e := _dummy({"tide": 60})
	var eng := BattleEngine.new([p, e], 3)
	eng.start()
	eng.advance()
	check(eng.awaiting == p, "the Hunter acts first even against a quicker foe")
	var shot: Dictionary = db.get_skill("volley")
	var opening := eng._raw_damage(p, shot["effects"][0], shot, {}, e)
	p.turns_taken = 1
	var later := eng._raw_damage(p, shot["effects"][0], shot, {}, e)
	check(opening > later * 1.3, "the opening turn hits harder")


func test_freischutz_always_crits_and_cannot_be_blocked() -> void:
	var p := _specced("warrior", "hunter", 9).to_fighter()
	p.resource = 100.0
	var e := _dummy({"tide": 0})
	e.statuses.append({"id": "shield_set", "turns": 5, "stacks": 1, "magnitude": 0.0, "source": e.id})
	var eng := _engine(p, e)
	var ev := eng.act("freischutz")
	var hits := ev.filter(func(x): return x["type"] == "damage" and x["target"] == e.id)
	check(not hits.is_empty() and hits[0]["crit"] and not hits[0]["blocked"], "a true, critical, unblocked shot")


func test_root_witch_hexes_drain_and_walpurgisnacht() -> void:
	var c := _specced("mage", "rootwitch", 10)
	check(c.pick_spec_option(8, "ro_alpdruck") and c.pick_spec_option(10, "ro_walpurgisnacht"), "Nightmare and the capstone")
	var p := c.to_fighter()
	p.resource = 200.0
	p.resource_max = 200.0
	var e := _dummy()
	var eng := BattleEngine.new([p, e], 5)
	var alp: Dictionary = db.get_skill("alpdruck")
	var bare := eng._raw_damage(p, alp["effects"][0], alp, {}, e)
	e.statuses.append({"id": "hexed", "turns": 3, "stacks": 1, "magnitude": 10.0, "source": p.id})
	e.statuses.append({"id": "nettles", "turns": 3, "stacks": 2, "magnitude": 4.0, "source": p.id})
	check_eq(eng.dot_count(e), 2, "two DoTs on the target")
	check(eng._raw_damage(p, alp["effects"][0], alp, {}, e) > bare * 1.4, "Nightmare: +25% per DoT")
	e.statuses.clear()
	var eng2 := _engine(p, e)
	eng2.act("hexenschuss")
	check(e.has_status("hexed"), "Witch-shot hexes")
	eng2.advance()
	var hp_e := e.hp
	p.hp = int(p.max_hp * 0.5)
	var hp_p := p.hp
	eng2.act("defend")
	eng2.advance()   # the hero's turn
	eng2.act("walpurgisnacht")
	check(p.has_status("walpurgisnacht"), "Walpurgisnacht on the witch")
	var tick_before := e.hp
	eng2.advance()   # the enemy's turn: DoTs tick double
	check(e.hp < tick_before, "the DoTs tick")
	check(p.hp > hp_p, "Wild Growth: the DoTs heal the witch")
	check(e.hp < hp_e, "and hurt the enemy")


func test_hunter_blade_path() -> void:
	var c := _specced("warrior", "hunter:blade", 10)
	check_eq(c.spec_id, "hunter", "the spec is the Hunter")
	check_eq(c.spec_key(), "hunter:blade", "on the blade path")
	check_eq(String(c.spec_def()["kit"]), "hirschfanger", "with the Hirschfänger")
	check(c.equipped.values().has("hirschfanger"), "in hand")
	check(c.known_skills().has("fangstoss") and not c.known_skills().has("aimed_shot"), "Killing Thrust, not Aimed Shot")
	var back := CharacterData.from_dict(c.to_dict())
	check_eq(back.spec_key(), "hunter:blade", "the path is saved")
	var bow := _specced("warrior", "hunter", 10)
	check_eq(bow.spec_key(), "hunter", "the bow is the default path")
	check(bow.known_skills().has("aimed_shot"), "with Aimed Shot")
	check_eq(bow.to_fighter().charges_max, 0, "the bow has no Spoor")
	var p := c.to_fighter()
	check_eq(p.charges_max, 5, "Spoor up to 5")
	check(p.mod("evade") > 0.0, "Fleet-foot dodges")
	var e := _dummy()
	var eng := _engine(p, e)
	p.resource = 100.0
	eng.act("heavy_blow")
	check_eq(p.charges, 1, "a hit leaves Spoor")
	p.charges = 5
	var thrust: Dictionary = db.get_skill("fangstoss")
	var five := eng._raw_damage(p, thrust["effects"][0], thrust, {"charges_spent": 5}, e)
	var one := eng._raw_damage(p, thrust["effects"][0], thrust, {"charges_spent": 1}, e)
	check(five > one * 4.5, "the Killing Thrust grows with Spoor")


func test_wolfsbane_poisons_and_sidestep_dodges() -> void:
	var c := _specced("warrior", "hunter:blade", 10)
	check(c.pick_spec_option(8, "hb_wolfsbane"), "Wolfsbane is a level 8 choice")
	var p := c.to_fighter()
	p.resource = 100.0
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("wolfsbane")
	check(p.has_status("wolfsbane_coat"), "the blade is coated")
	eng.advance()
	eng.act("defend")
	eng.advance()
	eng.act("strike")
	check(e.has_status("poison_wolfsbane"), "a hit poisons")
	var f := _dummy()
	f.statuses.append({"id": "sidestep", "turns": 5, "stacks": 1, "magnitude": 0.0, "source": f.id})
	var hero := CharacterData.create("Hero", "warrior").to_fighter()
	var eng2 := BattleEngine.new([hero, f], 3)
	var strike: Dictionary = db.get_skill("strike")
	var dodged := 0
	for i in 40:
		eng2._effect_damage(hero, f, strike["effects"][0], strike, {})
		dodged += eng2._flush().filter(func(x): return x["type"] == "dodge").size()
	check(dodged >= 8 and dodged <= 32, "Sidestep dodges about half (%d of 40)" % dodged)


func test_dot_mastery_and_longer_burns() -> void:
	var c := _specced("paladin", "sunpriest", 8)
	c.pick_spec_option(8, "sp_long_summer")
	var p := c.to_fighter()
	var e := _dummy()
	var eng := _engine(p, e)
	eng.act("searing_light")
	var burn := e.get_status("sun_burn")
	check_eq(int(burn.get("turns", 0)), 6, "Long Summer: Sunburn lasts 4 + 2 turns")
	var base_eff: Dictionary = db.get_skill("searing_light")["effects"][1]
	var plain := CharacterData.create("Plain", "paladin").to_fighter()
	plain.stats["flame"] = p.stats["flame"]
	check(eng._status_magnitude(p, base_eff, db.get_skill("searing_light")) > eng._status_magnitude(plain, base_eff, db.get_skill("searing_light")),
		"Midsummer makes holy fire burn harder")


func test_unbroken_blocks_everything() -> void:
	var p := _specced("warrior", "shieldwall", 9).to_fighter()
	var e := _dummy({"iron": 40})
	var eng := _engine(p, e)
	eng.act("unbroken")
	eng.advance()
	var ev := eng.act("strike")
	var hit := ev.filter(func(x): return x["type"] == "damage" and x["target"] == p.id)
	check(not hit.is_empty() and hit[0]["blocked"], "the hit is blocked")
	check(ev.any(func(x): return x["type"] == "damage" and x["target"] == e.id), "and part of it comes back")


func test_every_spec_fights_with_the_autopilot() -> void:
	for sid: String in db.spec_keys():
		var c := _specced(db.get_spec_variant(sid)["class"], sid, 10)
		c.auto_allocate()
		for r in c.spec_rows():
			c.pick_spec_option(r["level"], r["options"][0]["id"])
		var p := c.to_fighter()
		var e := _dummy({"hp": 400, "iron": 12, "level": 10})
		var eng := BattleEngine.new([p, e], 11)
		eng.start()
		var used := {}
		var guard := 0
		while not eng.over and guard < 200:
			guard += 1
			eng.advance()
			if eng.awaiting == null:
				continue
			if eng.awaiting.is_player:
				var sid2 := AutoPilot.choose(eng, p)
				used[sid2] = true
				eng.act(sid2)
			else:
				eng.ai_act()
		check(eng.over and eng.winner_team == 0, "%s beats a dummy" % sid)
		var spec_used := 0
		for e2 in c.spec_skill_schedule():
			if used.has(e2["id"]):
				spec_used += 1
		check(spec_used >= 1, "%s uses its spec skills (%s)" % [sid, str(used.keys())])
