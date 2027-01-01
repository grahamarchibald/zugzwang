extends TestCase
## 0.44: level-gap misses, stuns you can feel, quest foe markers, Learn buttons, and 0.43 follow-ups.


func _dummy(overrides: Dictionary = {}) -> Fighter:
	var def := {
		"id": "bandit_thug", "name": "Dummy", "level": 5, "hp": 3000, "iron": 12, "tide": 1, "flame": 10, "salt": 6,
		"armor": 20, "ward": 20, "weapon": {"damage": 10, "stat": "iron"},
		"resource": {"max": 100, "start": 100, "regen": 10}, "skills": ["strike", "defend", "stone_slam"],
	}
	def.merge(overrides, true)
	return Fighter.from_enemy(def, 1, "e1", int(def["level"]))


func _start_fight(p: Fighter, e: Fighter, seed_val: int = 44) -> BattleEngine:
	p.stats["tide"] = 100.0
	e.stats["tide"] = 0.0
	var eng := BattleEngine.new([p, e], seed_val)
	eng.start()
	eng.advance()
	return eng


func test_miss_function_level_gaps_minus_10_to_plus_10() -> void:
	check(BattleEngine.MISS_TABLE.has("base") and BattleEngine.MISS_TABLE.has("above")
		and BattleEngine.MISS_TABLE.has("below") and BattleEngine.MISS_TABLE.has("min")
		and BattleEngine.MISS_TABLE.has("max") and BattleEngine.MISS_TABLE.has("refund"),
		"MISS_TABLE holds all miss and refund numbers")
	var expected := {
		-10: 1.0, -9: 1.0, -8: 1.0, -7: 1.0, -6: 1.0, -5: 1.0, -4: 1.0, -3: 1.0, -2: 1.0, -1: 2.0,
		0: 3.0,
		1: 6.0, 2: 9.0, 3: 12.0, 4: 15.0, 5: 18.0, 6: 21.0, 7: 24.0, 8: 25.0, 9: 25.0, 10: 25.0,
	}
	for gap: int in range(-10, 11):
		var atk_lvl := 12
		var tgt_lvl := atk_lvl + gap
		var got := BattleEngine.miss_chance(atk_lvl, tgt_lvl)
		check_near(got, float(expected[gap]), 0.001, "miss_chance at gap %+d should be %.1f%% (got %.1f%%)" % [gap, float(expected[gap]), got])
	# Hit chance threshold check (< 95% once target is at least 1 level above).
	var c := CharacterData.create("Hero", "warrior")
	c.level = 5
	var p := c.to_fighter()
	var eq_foe := _dummy({"level": 5})
	var hi_foe := _dummy({"level": 6})
	var eng_eq := _start_fight(p, eq_foe, 1)
	check_near(eng_eq.hit_chance(p, eq_foe, GameDB.get_db().get_skill("strike")), 97.0, 0.001, "equal level hit chance is 97%")
	var eng_hi := _start_fight(c.to_fighter(), hi_foe, 1)
	check_near(eng_hi.hit_chance(eng_hi.fighters[0], hi_foe, GameDB.get_db().get_skill("strike")), 94.0, 0.001, "+1 level hit chance is 94% (< 95%)")


func test_all_never_miss_cases() -> void:
	var db := GameDB.get_db()
	# 1. Wanderer (hero before choosing a class) never misses; foes attacking the Wanderer still can.
	var wand := CharacterData.create("Newcomer", CharacterData.WANDERER)
	wand.level = 1
	var wf := wand.to_fighter()
	wf.resource = 100.0
	var high_foe := _dummy({"level": 10})
	var w_eng := _start_fight(wf, high_foe, 10)
	for sid: String in ["strike", "wanderer_bash"]:
		check(not w_eng.can_skill_miss(wf, high_foe, db.get_skill(sid)), "Wanderer %s never misses" % sid)
		check_near(w_eng.hit_chance(wf, high_foe, db.get_skill(sid)), 100.0, 0.001, "Wanderer %s hit chance 100%%" % sid)
	check(w_eng.can_skill_miss(high_foe, wf, db.get_skill("strike")), "foe attacking Wanderer can still miss")
	for seed_i: int in 80:
		var wf_i := wand.to_fighter()
		var foe_i := _dummy({"level": 10})
		var eng_i := _start_fight(wf_i, foe_i, 200 + seed_i)
		var evs := eng_i.act("strike")
		check(not evs.any(func(ev: Dictionary) -> bool: return ev.get("type", "") == "miss"), "Wanderer strike never emits miss")

	# 2. Heals (including Holy Shock below 60% HP) and buffs never miss.
	var pal := CharacterData.create("Healer", "paladin")
	pal.level = 5
	pal.choose_spec("hospitaller")
	pal.learn_talent("p_flash_of_light")
	var pf := pal.to_fighter()
	pf.hp = int(pf.max_hp * 0.4)
	pf.charges = 2
	var e_hi := _dummy({"level": 15})
	var p_eng := _start_fight(pf, e_hi, 30)
	for sid: String in ["flash_of_light", "mending_light", "use_potion", "defend", "holy_shock"]:
		check(not p_eng.can_skill_miss(pf, e_hi, db.get_skill(sid)), "heal/buff %s never misses" % sid)
	pf.hp = pf.max_hp
	check(p_eng.can_skill_miss(pf, e_hi, db.get_skill("holy_shock")), "Holy Shock above 60% HP is a direct attack and can miss")

	var war := CharacterData.create("Brawler", "warrior")
	war.level = 6
	war.choose_spec("hunter:blade")
	war.learn_talent("w_battle_shout")
	war.learn_talent("w_pummel")
	war.learn_talent("w_shield_wall")
	var wrf := war.to_fighter()
	var wr_eng := _start_fight(wrf, _dummy({"level": 15}), 40)
	for sid: String in ["battle_shout", "shield_wall", "defend"]:
		check(not wr_eng.can_skill_miss(wrf, wr_eng.fighters[1], db.get_skill(sid)), "buff %s never misses" % sid)

	# 3. Damage over time (pure DoT skills and DoT turn-start ticks) never misses.
	for sid: String in ["living_ember", "walpurgisnacht", "saupacker"]:
		check(not wr_eng.can_skill_miss(wrf, wr_eng.fighters[1], db.get_skill(sid)), "pure DoT skill %s never misses" % sid)
	for seed_i: int in 40:
		var dp := war.to_fighter()
		var de := _dummy({"level": 15})
		var deng := _start_fight(dp, de, 400 + seed_i)
		deng.add_status(de, "bleed", 2, 12.0, dp)
		deng.act("defend")
		var tick_evs := deng.advance()
		check(tick_evs.any(func(ev: Dictionary) -> bool: return ev.get("type", "") == "damage" and bool(ev.get("dot", false))),
			"DoT tick always deals damage")
		check(not tick_evs.any(func(ev: Dictionary) -> bool: return ev.get("type", "") == "miss"), "DoT tick never misses")

	# 4. Finishers never miss (including multi-hit Bladestorm).
	for fin_id: String in ["bladestorm", "divine_shield", "arcane_surge"]:
		check(not wr_eng.can_skill_miss(wrf, wr_eng.fighters[1], db.get_skill(fin_id)), "finisher %s never misses" % fin_id)
	for seed_i: int in 60:
		var fp := war.to_fighter()
		fp.momentum = 100.0
		var fe := _dummy({"level": 15})
		var feng := _start_fight(fp, fe, 600 + seed_i)
		var fevs := feng.act("bladestorm")
		check(not fevs.any(func(ev: Dictionary) -> bool: return ev.get("type", "") == "miss"), "Bladestorm never misses")
		check_eq(fevs.filter(func(ev: Dictionary) -> bool: return ev.get("type", "") == "damage").size(), 3, "Bladestorm lands all 3 hits")

	# 5. Unblockable hits never miss.
	for unb_id: String in ["freischutz", "saufeder", "schachgebot"]:
		check(not wr_eng.can_skill_miss(wrf, wr_eng.fighters[1], db.get_skill(unb_id)), "unblockable %s never misses" % unb_id)
	for seed_i: int in 60:
		var up := war.to_fighter()
		if not up.skills.has("saufeder"):
			up.skills.append("saufeder")
		up.resource = 100.0
		var ue := _dummy({"level": 15})
		var ueng := _start_fight(up, ue, 700 + seed_i)
		var uevs := ueng.act("saufeder")
		check(not uevs.any(func(ev: Dictionary) -> bool: return ev.get("type", "") == "miss"), "unblockable Saufeder never misses")

	# 6. Interrupts against a wind-up never miss (but CAN miss when target is not winding up).
	var int_foe := _dummy({"level": 15})
	var int_eng := _start_fight(wrf, int_foe, 80)
	check(int_eng.can_skill_miss(wrf, int_foe, db.get_skill("pummel")), "interrupt skill can miss when target is idle")
	int_foe.casting = {"skill": "stone_slam", "target": wrf.id, "ctx": {}}
	for int_id: String in ["pummel", "rebuke", "counterspell", "sturmglocke", "donnerbolzen"]:
		check(not int_eng.can_skill_miss(wrf, int_foe, db.get_skill(int_id)), "%s never misses against a wind-up" % int_id)
	for seed_i: int in 60:
		var ip := war.to_fighter()
		ip.resource = 100.0
		var ie := _dummy({"level": 15})
		var ieng := _start_fight(ip, ie, 800 + seed_i)
		ie.casting = {"skill": "stone_slam", "target": ip.id, "ctx": {}}
		var ievs := ieng.act("pummel")
		check(not ievs.any(func(ev: Dictionary) -> bool: return ev.get("type", "") == "miss"), "Pummel never misses a wind-up")
		check(ie.casting.is_empty(), "Pummel always interrupts the wind-up")


func test_one_roll_per_skill_no_effects_and_half_refund() -> void:
	# Multi-hit skill (Arcane Missiles, 3 hits, 30 Mana) vs +8 level foe (25% miss):
	# - On miss: 1 "miss" event, 0 "damage" events, half resource refunded (15 Mana spent instead of 30).
	# - On hit: 0 "miss" events, all 3 "damage" events land.
	var mage := CharacterData.create("Mira", "mage")
	mage.level = 5
	mage.learn_talent("m_fireball")
	mage.learn_talent("m_frost_barrier")
	mage.learn_talent("m_counterspell")
	mage.learn_talent("m_ice_block")
	mage.learn_talent("m_arcane_missiles")
	var misses := 0
	var trials := 240
	for s_idx: int in trials:
		var mp := mage.to_fighter()
		mp.procs = []
		var start_mana := mp.resource
		var me := _dummy({"level": 13})
		var meng := _start_fight(mp, me, 1000 + s_idx)
		var evs := meng.act("arcane_missiles")
		var miss_evs := evs.filter(func(ev: Dictionary) -> bool: return ev.get("type", "") == "miss")
		var dmg_evs := evs.filter(func(ev: Dictionary) -> bool: return ev.get("type", "") == "damage")
		if not miss_evs.is_empty():
			misses += 1
			check_eq(miss_evs.size(), 1, "at most one miss event per multi-hit skill")
			check_eq(dmg_evs.size(), 0, "missed multi-hit skill deals 0 hits")
			check(not evs.any(func(ev: Dictionary) -> bool: return ev.get("type", "") == "dodge"), "miss is separate from dodge")
			check_near(mp.resource, start_mana - 15.0, 0.01, "missed 30-Mana skill refunds half (15 Mana)")
		else:
			check_eq(dmg_evs.size(), 3, "non-missed 3-hit skill lands all 3 hits")
			check_near(mp.resource, start_mana - 30.0, 0.01, "hit 30-Mana skill spends full 30 Mana")
	check(misses >= 35 and misses <= 85, "25%% miss rate over %d multi-hit casts (got %d, proving 1 roll per skill)" % [trials, misses])

	# No damage, no status (even pre-damage status like Grabeshauch's poison!), and no on-hit proc on miss.
	var proc_mage := CharacterData.create("Sibylle", "mage")
	proc_mage.level = 8
	proc_mage.learn_talent("m_fireball")
	proc_mage.add_item("wardens_staff", 1)
	proc_mage.equip("wardens_staff")
	var saw_frost_miss := false
	var saw_grabe_miss := false
	for s_idx: int in 120:
		var fp := proc_mage.to_fighter()
		fp.mods["proc_chance"] = {"brain_freeze": 1.0, "clearcasting": 1.0}
		var fe := _dummy({"level": 16})
		var feng := _start_fight(fp, fe, 2200 + s_idx)
		var mana0 := fp.resource
		var evs := feng.act("frostbolt")
		if evs.any(func(ev: Dictionary) -> bool: return ev.get("type", "") == "miss"):
			saw_frost_miss = true
			check_eq(fe.hp, fe.max_hp, "missed Frostbolt deals 0 damage")
			check(not fe.has_status("chill"), "missed Frostbolt applies no Chill status")
			check(not fp.has_status("brain_freeze") and not fp.has_status("clearcasting"), "missed Frostbolt triggers no on-hit proc")
			check_near(fp.resource, mana0 - 7.5, 0.01, "missed 15-Mana Frostbolt refunds 7.5 Mana")
			break
	for s_idx: int in 120:
		var gp := proc_mage.to_fighter()
		var ge := _dummy({"level": 16})
		var geng := _start_fight(gp, ge, 2500 + s_idx)
		var mana0 := gp.resource
		var evs := geng.act("grabeshauch")
		if evs.any(func(ev: Dictionary) -> bool: return ev.get("type", "") == "miss"):
			saw_grabe_miss = true
			check_eq(ge.hp, ge.max_hp, "missed Grabeshauch deals 0 damage")
			check(not ge.has_status("poison"), "missed Grabeshauch applies no pre-damage Poison")
			check_near(gp.resource, mana0 - 10.0, 0.01, "missed 20-Mana Grabeshauch refunds 10 Mana")
			break
	check(saw_frost_miss and saw_grabe_miss, "observed misses for Frostbolt and Grabeshauch")


func test_same_seed_same_battle() -> void:
	var runs: Array[String] = []
	for _k: int in 2:
		var c := CharacterData.create("Hilda", "warrior")
		c.level = 4
		c.auto_allocate()
		AutoPilot.spend_talents(c)
		var p := c.to_fighter()
		var e := _dummy({"level": 9, "hp": 260, "skills": ["strike", "dirty_kick", "crushing_blow"]})
		var eng := BattleEngine.new([p, e], 44044)
		var trace: Array[String] = []
		for ev: Dictionary in eng.start():
			trace.append("%s:%s" % [ev.get("type", ""), ev.get("text", "")])
		var guard := 0
		while not eng.over and guard < 200:
			guard += 1
			for ev: Dictionary in eng.advance():
				trace.append("%s:%s" % [ev.get("type", ""), ev.get("text", "")])
			if eng.awaiting != null:
				var sid := AutoPilot.choose(eng, eng.awaiting) if eng.awaiting.is_player else ""
				var aevs := eng.act(sid) if eng.awaiting.is_player else eng.ai_act()
				for ev: Dictionary in aevs:
					trace.append("%s:%s" % [ev.get("type", ""), ev.get("text", "")])
		trace.append("end:%d/%d:%.1f" % [p.hp, e.hp, p.resource])
		runs.append("\n".join(trace))
	check_eq(runs[0], runs[1], "same seed produces the exact same battle log and final state")
	check(runs[0].contains("miss:"), "seeded high-gap battle exercised miss events deterministically")


func test_skipped_turn_emits_event_with_fighter_name_for_hero_and_foe() -> void:
	var c := CharacterData.create("Brunhild", "paladin")
	c.level = 5
	# 1. Stunned foe emits skip event naming the foe.
	var p1 := c.to_fighter()
	var e1 := _dummy({"name": "Grey Wolf", "level": 5})
	var eng1 := _start_fight(p1, e1, 51)
	eng1.add_status(e1, "stun", 1, 0.0, p1)
	eng1.act("defend")
	var foe_evs := eng1.advance()
	var foe_skips := foe_evs.filter(func(ev: Dictionary) -> bool: return ev.get("type", "") == "skip")
	check_eq(foe_skips.size(), 1, "stunned foe emits one skip event")
	if not foe_skips.is_empty():
		var sk: Dictionary = foe_skips[0]
		check_eq(String(sk.get("actor", "")), e1.id, "foe skip names foe id")
		check_eq(String(sk.get("status", "")), "stun", "foe skip carries stun status id")
		check(String(sk.get("text", "")).contains("Grey Wolf") and String(sk.get("text", "")).to_lower().contains("stunned"),
			"foe skip text names Grey Wolf and stunned: " + String(sk.get("text", "")))
	check(eng1.awaiting == null and not e1.has_status("stun"), "stunned foe loses its turn and stun clears")

	# 2. Frozen foe emits skip event naming the foe and frozen.
	var p2 := c.to_fighter()
	var e2 := _dummy({"name": "Stone Golem", "level": 6})
	var eng2 := _start_fight(p2, e2, 52)
	eng2.add_status(e2, "frozen", 1, 0.0, p2)
	eng2.act("defend")
	var fr_evs := eng2.advance()
	var fr_skips := fr_evs.filter(func(ev: Dictionary) -> bool: return ev.get("type", "") == "skip")
	check_eq(fr_skips.size(), 1, "frozen foe emits one skip event")
	if not fr_skips.is_empty():
		check_eq(String(fr_skips[0].get("status", "")), "frozen", "frozen skip carries frozen status id")
		check(String(fr_skips[0].get("text", "")).contains("Stone Golem") and String(fr_skips[0].get("text", "")).to_lower().contains("frozen"),
			"frozen skip text names Stone Golem and frozen")

	# 3. Stunned hero emits skip event naming the hero and consumes the hero's turn.
	var p3 := c.to_fighter()
	p3.stats["tide"] = 100.0
	var e3 := _dummy({"name": "Red Lantern Thug", "level": 5})
	e3.stats["tide"] = 0.0
	var eng3 := BattleEngine.new([p3, e3], 53)
	eng3.start()
	eng3.add_status(p3, "stun", 1, 0.0, e3)
	var hero_evs := eng3.advance()
	var hero_skips := hero_evs.filter(func(ev: Dictionary) -> bool: return ev.get("type", "") == "skip")
	check_eq(hero_skips.size(), 1, "stunned hero emits one skip event")
	if not hero_skips.is_empty():
		check_eq(String(hero_skips[0].get("actor", "")), p3.id, "hero skip carries hero id")
		check(String(hero_skips[0].get("text", "")).contains("Brunhild") and String(hero_skips[0].get("text", "")).to_lower().contains("stunned"),
			"hero skip text names Brunhild and stunned: " + String(hero_skips[0].get("text", "")))
	check(eng3.awaiting == null and not p3.has_status("stun"), "hero turn was consumed and stun cleared")

	# 4. Multi-foe fight: one stunned foe skips while the second foe acts; cleanse and death clear skip_state.
	var p4 := c.to_fighter()
	p4.stats["tide"] = 100.0
	var m1 := _dummy({"name": "First Guard", "level": 5})
	m1.id = "e1"
	m1.stats["tide"] = 20.0
	var m2 := _dummy({"name": "Second Guard", "level": 5})
	m2.id = "e2"
	m2.stats["tide"] = 10.0
	var eng4 := BattleEngine.new([p4, m1, m2], 54)
	eng4.start()
	eng4.advance()
	eng4.add_status(m1, "stun", 1, 0.0, p4)
	eng4.act("defend")
	var m1_evs := eng4.advance()
	check(m1_evs.any(func(ev: Dictionary) -> bool: return ev.get("type", "") == "skip" and String(ev.get("text", "")).contains("First Guard")),
		"first foe skips with its name")
	eng4.advance()
	check_eq(eng4.awaiting, m2, "second foe still gets its turn normally")
	eng4.add_status(p4, "frozen", 2, 0.0, m2)
	check(p4.has_status("frozen"), "hero frozen applied")
	eng4._effect_cleanse(p4, "debuff")
	check(not p4.has_status("frozen"), "cleanse removes frozen cleanly")
	var fig := ArtFigure.for_fighter(p4)
	fig.skip_state = "stun"
	check_eq(fig.skip_state, "stun", "figure enters stun skip_state")
	fig.skip_state = "frozen"
	check_eq(fig.skip_state, "frozen", "figure switches to frozen skip_state")
	fig.skip_state = ""
	check_eq(fig.skip_state, "", "figure clears skip_state cleanly")
	fig.free()


func test_quest_foe_function_kill_collect_map_rare_finished_and_inactive() -> void:
	var c := CharacterData.create("Konrad", "warrior")
	c.level = 5
	c.quests_done = ["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper"]

	# 1. Inactive / available (not yet started) quests: foes do not count yet.
	check_eq(c.quest_status("q_grain"), "available", "q_grain is available but not started")
	check_eq(c.quest_status("sq_ore"), "offered", "sq_ore is offered but not taken (0.48)")
	check(not c.is_quest_foe("bandit_thug", "tf_lane"), "inactive kill quest does not mark bandit_thug")
	check(not c.is_quest_foe("burrowkin_digger", "mine_mouth"), "inactive collect quest does not mark burrowkin_digger")

	# 2. Active kill goal (q_grain step 1: kill 3 bandit_thug on tf_lane) + wrong map check.
	c.quest_steps["q_grain"] = 1
	check(c.is_quest_foe("bandit_thug", "tf_lane"), "active kill goal marks bandit_thug on allowed map")
	check(not c.is_quest_foe("bandit_thug", "gp_cliffs"), "kill goal does not mark bandit_thug on wrong map")
	check(not c.is_quest_foe("dust_jackal", "tf_lane"), "kill goal does not mark unrelated foe on same map")

	# 3. Active collect goal (sq_ore step 1: 5 Gold nuggets from burrowkin_digger on mine maps) + rare base_enemy.
	c.quest_steps["sq_ore"] = 1
	c.quests_taken["sq_ore"] = true
	c.quest_progress["sq_ore"] = {"counts": [2], "found": []}
	check(c.is_quest_foe("burrowkin_digger", "mine_mouth"), "active collect goal marks burrowkin_digger")
	check_eq(c.quest_foe_goals("burrowkin_digger", "mine_mouth"), ["Gold nuggets 2/5"], "returns goal and count text")
	check(not c.is_quest_foe("burrowkin_digger", "abbey_yard"), "collect goal rejects wrong map")
	check(not c.is_quest_foe("burrowkin_digger", ""), "collect goal with map list rejects empty map")
	# Rare foe kupferknopf has base_enemy = burrowkin_digger.
	check(c.is_quest_foe("kupferknopf", "mine_vein"), "rare foe kupferknopf counts via base_enemy")
	check_eq(c.quest_foe_goals("kupferknopf", "mine_vein"), ["Gold nuggets 2/5"], "rare foe shows same goal and count")

	# 4. Finished goal / finished quest clears immediately.
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for _i: int in 20:
		if not c.is_quest_foe("burrowkin_digger", "mine_mouth"):
			break
		c.credit_kill("burrowkin_digger", "mine_mouth", rng)
	check(not c.is_quest_foe("burrowkin_digger", "mine_mouth"), "collect marker disappears as soon as 5/5 nuggets are met")
	check(not c.is_quest_foe("kupferknopf", "mine_vein"), "rare marker disappears as soon as goal is met")

	for _i: int in 3:
		c.credit_kill("bandit_thug", "tf_lane", rng)
	check(not c.is_quest_foe("bandit_thug", "tf_lane"), "kill marker disappears as soon as 3/3 kills are met")
	c.quests_done.append("q_grain")
	check(not c.is_quest_foe("bandit_thug", "tf_lane"), "completed quest never marks foes")


## Every talent's card as the hero screen's detail panel shows it (0.55.3: one card at a time, beside the icon tree).
func _all_talent_cards(c: CharacterData) -> Control:
	var box := VBoxContainer.new()
	for node: Dictionary in c.talent_tree().get("nodes", []):
		var card := CharacterViews.DetailCard.new()
		box.add_child(card)
		card.show_talent(c, node, func(_id: String) -> void: pass)
	return box


func test_learn_button_labels_and_tooltip_grants_dedup() -> void:
	var c := CharacterData.create("Roland", "paladin")
	c.level = 6   # 3 talent points
	var tree_box := _all_talent_cards(c)
	var learn_btns: Array[Button] = []
	for b: Node in tree_box.find_children("*", "Button", true, false):
		var btn := b as Button
		var t := btn.text
		if t.begins_with("Learn") or t.begins_with("Rank "):
			learn_btns.append(btn)
			check_eq(t, "Learn", "every rank-0 talent button (ability or passive) says just 'Learn', got '%s'" % t)
	check(learn_btns.size() >= 8, "found both ability and passive talent buttons (%d)" % learn_btns.size())
	tree_box.free()

	# Learn rank 1 of an ability with rank 2 ("p_judgment") and rank 1 of a multi-rank passive ("p_toughness"):
	# both must show "Rank 2" next, while unlearned abilities still show "Learn".
	check(c.learn_talent("p_judgment"), "learn rank 1 of ability Judgment")
	var multi_passive := ""
	for node: Dictionary in c.talent_tree().get("nodes", []):
		if String(node.get("skill", "")) == "" and int(node.get("max_rank", 1)) >= 2 and bool(c.can_learn_talent(String(node["id"]))["ok"]):
			multi_passive = String(node["id"])
			break
	check(multi_passive != "" and c.learn_talent(multi_passive), "learn rank 1 of multi-rank passive " + multi_passive)
	var tree_box2 := _all_talent_cards(c)
	var saw_rank_2 := 0
	var saw_plain_learn := 0
	for b: Node in tree_box2.find_children("*", "Button", true, false):
		var t := (b as Button).text
		if t.begins_with("Learn"):
			check_eq(t, "Learn", "unlearned nodes still say just 'Learn'")
			saw_plain_learn += 1
		elif t == "Rank 2":
			saw_rank_2 += 1
	check(saw_rank_2 >= 2 and saw_plain_learn >= 4, "learned nodes show 'Rank 2' (%d) while rank-0 nodes show 'Learn' (%d)" % [saw_rank_2, saw_plain_learn])
	tree_box2.free()

	# Item tooltip shows the granted skill's full description once (in summary), and comparison says only "+ Grants: <name>".
	var m := CharacterData.create("Alaric", "mage")
	m.level = 6
	var staff := GameDB.get_db().get_item("magus_staff")
	var glut := GameDB.get_db().get_skill("glutzeichen")
	var g_desc := String(glut.get("desc", ""))
	var tip := EquipmentView.build_item_tooltip(m, "magus_staff", true)
	check(tip != null, "magus_staff tooltip built")
	var full_text := ""
	for ch: Node in tip.find_children("*", "", true, false):
		if ch is Label:
			full_text += (ch as Label).text + "\n"
		elif ch is RichTextLabel:
			full_text += (ch as RichTextLabel).get_parsed_text() + "\n"
	check_eq(full_text.count(g_desc), 1, "granted skill description appears once in item tooltip")
	check(full_text.contains("+ Grants: Glutzeichen"), "comparison line says '+ Grants: Glutzeichen'")
	tip.free()

