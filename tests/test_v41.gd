extends TestCase
## 0.41: fair early game — early Difficulty ramp, Wanderer second wind, Retry health, Jörg/class balance targets,
## story-foe aggro and green range rules (including no-loop), and gp_cave / lw_camp placement fixes.

const JORY_RUNS := 150
const SIM_RUNS := 100
const FAST_RUNS := 50


static func _avg_choose(eng: BattleEngine, actor: Fighter, rng: RandomNumberGenerator) -> String:
	if actor.hp_frac() < 0.35 and eng.can_use(actor, "use_potion")["ok"]:
		return "use_potion"
	if rng.randf() < 0.5:
		return AutoPilot.choose(eng, actor)
	return "strike"


static func _reset_fighter(f: Fighter, start_hp: int, start_res: float, start_cons: Dictionary) -> void:
	f.hp = start_hp
	f.resource = start_res
	f.charges = 0
	f.momentum = 0.0
	f.shots = f.shots_max
	f.cooldowns.clear()
	f.statuses.clear()
	f.used_once.clear()
	f.turns_taken = 0
	f.taken_log = [0, 0]
	f.consumables = start_cons.duplicate()
	f.consumable_uses = 0
	f.casting.clear()
	f.intent = ""
	f.phases_triggered.clear()


static func _sim_win_rate(c: CharacterData, enemy_id: String, enemy_level: int, runs: int,
		policy: String = "avg", seed_base: int = 4100) -> float:
	var db := GameDB.get_db()
	var wins := 0
	var p := c.to_fighter()
	var p_hp := p.hp
	var p_res := p.resource
	var p_cons := p.consumables.duplicate()
	var e := Fighter.from_enemy(db.get_enemy(enemy_id), 1, "e1", enemy_level)
	Difficulty.apply(e, "normal")
	var e_hp := e.max_hp
	var e_res := e.resource
	var prng := RandomNumberGenerator.new()
	for r: int in runs:
		_reset_fighter(p, p_hp, p_res, p_cons)
		_reset_fighter(e, e_hp, e_res, {})
		var eng := BattleEngine.new([p, e], seed_base + r)
		prng.seed = seed_base * 13 + r
		eng.start()
		var guard := 0
		while not eng.over and guard < 1000:
			eng.advance()
			if eng.awaiting != null:
				if eng.awaiting.is_player:
					var act := _avg_choose(eng, eng.awaiting, prng) if policy == "avg" else AutoPilot.choose(eng, eng.awaiting)
					eng.act(act)
				else:
					eng.ai_act()
			guard += 1
		if eng.winner_team == 0:
			wins += 1
	return 100.0 * float(wins) / float(runs)


static func _sim_wolves_b2b(c: CharacterData, runs: int, seed_base: int = 5100) -> Dictionary:
	var db := GameDB.get_db()
	var wolf_wins := 0
	var wins := 0
	c.hp_frac = 1.0
	c.mana_frac = 1.0
	c.inventory["health_potion"] = 3
	var p := c.to_fighter()
	var p_max := p.max_hp
	var p_res := p.resource
	var e1 := Fighter.from_enemy(db.get_enemy("grey_wolf"), 1, "e1", 2)
	Difficulty.apply(e1, "normal")
	var e1_res := e1.resource
	var e2 := Fighter.from_enemy(db.get_enemy("burrowkin_digger"), 1, "e1", 2)
	Difficulty.apply(e2, "normal")
	var e2_res := e2.resource
	var prng := RandomNumberGenerator.new()
	for r: int in runs:
		prng.seed = seed_base * 13 + r
		_reset_fighter(p, p_max, p_res, {"health_potion": 3})
		_reset_fighter(e1, e1.max_hp, e1_res, {})
		var eng1 := BattleEngine.new([p, e1], seed_base + r * 2)
		eng1.start()
		var guard := 0
		while not eng1.over and guard < 1000:
			eng1.advance()
			if eng1.awaiting != null:
				if eng1.awaiting.is_player:
					eng1.act(_avg_choose(eng1, eng1.awaiting, prng))
				else:
					eng1.ai_act()
			guard += 1
		if eng1.winner_team != 0:
			continue
		wolf_wins += 1
		var pots_left := int(p.consumables.get("health_potion", 0))
		c.keep_after_battle(p, true)
		var next_hp := clampi(roundi(p_max * c.hp_frac), 1, p_max)
		_reset_fighter(p, next_hp, p_res, {"health_potion": pots_left})
		_reset_fighter(e2, e2.max_hp, e2_res, {})
		var eng2 := BattleEngine.new([p, e2], seed_base + r * 2 + 1)
		eng2.start()
		guard = 0
		while not eng2.over and guard < 1000:
			eng2.advance()
			if eng2.awaiting != null:
				if eng2.awaiting.is_player:
					eng2.act(_avg_choose(eng2, eng2.awaiting, prng))
				else:
					eng2.ai_act()
			guard += 1
		if eng2.winner_team == 0:
			wins += 1
	c.hp_frac = 1.0
	c.mana_frac = 1.0
	return {"wolf": 100.0 * float(wolf_wins) / float(runs), "b2b": 100.0 * float(wins) / float(runs)}


static func _make_wanderer(lvl: int, with_gambeson: bool, spend_stats: bool) -> CharacterData:
	var c := CharacterData.create("W", CharacterData.WANDERER)
	c.level = lvl
	if spend_stats:
		c.auto_allocate()
	if with_gambeson:
		c.add_item("watch_gambeson")
		c.equip("watch_gambeson")
	c.inventory["health_potion"] = 3
	return c


static func _make_class_l3(cid: String, after_keeper: bool, spend_stats: bool) -> CharacterData:
	var c := CharacterData.create("H", cid)
	c.level = 3
	if spend_stats:
		c.auto_allocate()
	AutoPilot.spend_talents(c)
	for iid: String in ["watch_gambeson", "burrow_lantern", "adventurers_cloak"]:
		c.add_item(iid)
		c.equip(iid)
	if after_keeper:
		var qk := {"warrior": "wooden_shield", "paladin": "squires_mace", "mage": "novice_tome"}
		c.add_item(qk[cid])
		c.equip(qk[cid])
	c.inventory["health_potion"] = 5
	return c


func test_difficulty_ramp_shape_and_boundaries() -> void:
	var db := GameDB.get_db()
	var prev_hp := 0.0
	var prev_dmg := 0.0
	for lvl: int in range(1, 6):
		var n := Difficulty.multipliers("normal", lvl, true, false)
		var h := Difficulty.multipliers("hardcore", lvl, true, false)
		var s := Difficulty.multipliers("story", lvl, true, false)
		check_eq(h, n, "Hardcore matches Normal at level %d" % lvl)
		check(float(s["hp"]) <= float(n["hp"]) and float(s["damage"]) <= float(n["damage"]),
			"Story is at least as gentle as Normal at level %d" % lvl)
		if lvl < 5:
			check(float(n["hp"]) < 1.1 and float(n["damage"]) < 1.5, "level %d is softer than full Normal" % lvl)
		else:
			check(is_equal_approx(float(n["hp"]), 1.1) and is_equal_approx(float(n["damage"]), 1.5),
				"level 5 reaches exact full Normal numbers")
		if lvl > 1:
			check(float(n["hp"]) > prev_hp and float(n["damage"]) > prev_dmg, "ramp strictly rises to level %d" % lvl)
			check(float(n["hp"]) - prev_hp <= 0.12 and float(n["damage"]) - prev_dmg <= 0.30,
				"no sudden jump into level %d" % lvl)
		prev_hp = float(n["hp"])
		prev_dmg = float(n["damage"])
	for lvl: int in [5, 6, 8, 10]:
		var n := Difficulty.multipliers("normal", lvl, true, false)
		check(is_equal_approx(float(n["hp"]), 1.1) and is_equal_approx(float(n["damage"]), 1.5),
			"level %d unchanged" % lvl)
	# Early mini-boss (tunnel-boss) and q_grain captain ramp; real boss (Jörg) keeps full tuning.
	var tb := Fighter.from_enemy(db.get_enemy("burrowkin_tunnelboss"), 1, "e1", 3)
	Difficulty.apply(tb, "normal")
	check(tb.mod("difficulty_damage_pct") < 0.49, "tunnel-boss uses early ramp")
	var cap := Fighter.from_enemy(db.get_enemy("bandit_captain"), 1, "e1", 3)
	Difficulty.apply(cap, "normal")
	check(cap.mod("difficulty_damage_pct") < 0.49, "q_grain captain uses early ramp")
	var jory := Fighter.from_enemy(db.get_enemy("two_knife_jory"), 1, "e1", 3)
	Difficulty.apply(jory, "normal")
	check(is_equal_approx(jory.mod("difficulty_damage_pct"), 0.5), "Jörg keeps full Normal damage")
	# Dungeons do not ramp (even level 4 dungeon minions).
	var dg_foe := Fighter.from_enemy(db.get_enemy("burrowkin_digger"), 1, "e1", 4)
	Difficulty.apply(dg_foe, "normal", true)
	check(is_equal_approx(dg_foe.mod("difficulty_damage_pct"), 0.5), "dungeon foes keep full Normal damage")


func test_second_wind_and_retry_health() -> void:
	# Second wind applies only to Wanderer wins.
	var w := CharacterData.create("W", CharacterData.WANDERER)
	var wf := w.to_fighter()
	wf.hp = roundi(wf.max_hp * 0.4)
	w.keep_after_battle(wf, true)
	check(absf(w.hp_frac - (0.4 + CharacterData.SECOND_WIND)) < 0.02,
		"Wanderer win grants second wind (got %.2f)" % w.hp_frac)
	wf.hp = 0
	w.keep_after_battle(wf, false)
	check(absf(w.hp_frac - 0.25) < 0.02, "Wanderer loss gets no second wind")
	for cid: String in ["warrior", "paladin", "mage"]:
		var h := CharacterData.create("H", cid)
		var hf := h.to_fighter()
		hf.hp = roundi(hf.max_hp * 0.4)
		h.keep_after_battle(hf, true)
		check(absf(h.hp_frac - 0.4) < 0.02, "%s gets no second wind after choosing a path" % cid)
	# Retry health rules.
	var m := CharacterData.create("M", "mage")
	m.difficulty = "normal"
	m.hp_frac = 0.25
	m.mana_frac = 0.1
	check(m.prepare_retry(Vector2(0.45, 0.35), false, false), "Normal world retry allowed")
	check(is_equal_approx(m.hp_frac, 1.0) and is_equal_approx(m.mana_frac, 1.0), "Normal world retry starts full")
	check(m.prepare_retry(Vector2(0.45, 0.35), false, true), "Dungeon retry allowed")
	check(is_equal_approx(m.hp_frac, 0.45) and is_equal_approx(m.mana_frac, 0.35), "Dungeon retry keeps battle-start vitals")
	check(m.prepare_retry(Vector2(0.6, 0.5), true, false), "Duel Hall retry allowed")
	check(is_equal_approx(m.hp_frac, 0.6) and is_equal_approx(m.mana_frac, 0.5), "Duel Hall retry keeps outside vitals")
	m.difficulty = "hardcore"
	check(not m.prepare_retry(Vector2(0.5, 0.5), false, false), "Hardcore world has no retry")
	check(m.prepare_retry(Vector2(0.5, 0.5), true, false), "Hardcore Duel Hall retry still allowed")


func test_aggro_story_foes_green_range_and_no_loop() -> void:
	# Green foes have a modest usable range; grey still ignores.
	var g_rng := Aggro.notice_range(1, 2, "normal")
	var y_rng := Aggro.notice_range(2, 2, "normal")
	check(g_rng > Aggro.CONTACT_DIST + 20.0 and g_rng < y_rng, "green range %.0f is modest and usable" % g_rng)
	check_eq(Aggro.notice_range(1, 5, "normal"), 0.0, "grey foes still ignore the hero")
	# Story foe notices, steps toward hero without chasing across screen, and engages on contact.
	var home := Vector2(760, 720)
	var st := {"chasing": 0.0, "cooldown": 0.0, "calm": false}
	var near := Aggro.step(st, {"foe_pos": home, "home": home, "hero_pos": Vector2(570, 720),
		"foe_level": 1, "hero_level": 1, "difficulty": "normal", "is_spot": true, "grace": 0.0, "overlay_open": false}, 0.05)
	check_eq(String(near["action"]), "none", "outside range does not trigger yet")
	check(float(near["ring_alpha"]) > 0.3, "story foe shows notice ring as hero nears")
	# Blocked while any panel or dialogue is open.
	var blocked := Aggro.step(st, {"foe_pos": home, "home": home, "hero_pos": Vector2(650, 720),
		"foe_level": 1, "hero_level": 1, "difficulty": "normal", "is_spot": true, "grace": 0.0, "overlay_open": true}, 0.05)
	check_eq(String(blocked["action"]), "none", "no noticing while a panel/dialogue is open")
	# Enters range -> notice, then steps towards hero, then engages on contact.
	var noticed := Aggro.step(st, {"foe_pos": home, "home": home, "hero_pos": Vector2(640, 720),
		"foe_level": 1, "hero_level": 1, "difficulty": "normal", "is_spot": true, "grace": 0.0, "overlay_open": false}, 0.05)
	check_eq(String(noticed["action"]), "notice", "story foe notices hero inside range")
	st = noticed["state"]
	var stepping := Aggro.step(st, {"foe_pos": Vector2(700, 720), "home": home, "hero_pos": Vector2(640, 720),
		"foe_level": 1, "hero_level": 1, "difficulty": "normal", "is_spot": true, "grace": 0.0, "overlay_open": false}, 0.05)
	check_eq(String(stepping["action"]), "chase", "story foe steps towards hero")
	var runaway := Aggro.step(st, {"foe_pos": Vector2(700, 720), "home": home, "hero_pos": Vector2(400, 720),
		"foe_level": 1, "hero_level": 1, "difficulty": "normal", "is_spot": true, "grace": 0.0, "overlay_open": false}, 0.05)
	check_eq(String(runaway["action"]), "give_up", "story foe does not chase across the screen")
	var contact := Aggro.step(st, {"foe_pos": Vector2(670, 720), "home": home, "hero_pos": Vector2(640, 720),
		"foe_level": 1, "hero_level": 1, "difficulty": "normal", "is_spot": true, "grace": 0.0, "overlay_open": false}, 0.05)
	check_eq(String(contact["action"]), "engage", "story foe starts fight on contact")
	# No-loop rule: returning inside range starts calm until hero leaves range once.
	var rng := Aggro.notice_range(1, 1, "normal")
	check(Aggro.should_start_calm(home, Vector2(680, 720), rng), "returning inside range starts calm")
	var calm_st := {"chasing": 0.0, "cooldown": 0.0, "calm": true}
	var still_in := Aggro.step(calm_st, {"foe_pos": home, "home": home, "hero_pos": Vector2(680, 720),
		"foe_level": 1, "hero_level": 1, "difficulty": "normal", "is_spot": true, "grace": 0.0, "overlay_open": false}, 0.5)
	check_eq(String(still_in["action"]), "none", "calm foe stays calm while hero remains inside range")
	check(bool(still_in["state"]["calm"]), "calm flag stays set until hero leaves")
	var left := Aggro.step(still_in["state"], {"foe_pos": home, "home": home, "hero_pos": Vector2(560, 720),
		"foe_level": 1, "hero_level": 1, "difficulty": "normal", "is_spot": true, "grace": 0.0, "overlay_open": false}, 0.05)
	check(not bool(left["state"]["calm"]), "leaving range once clears calm")
	var reenter := Aggro.step(left["state"], {"foe_pos": home, "home": home, "hero_pos": Vector2(640, 720),
		"foe_level": 1, "hero_level": 1, "difficulty": "normal", "is_spot": true, "grace": 0.0, "overlay_open": false}, 0.05)
	check_eq(String(reenter["action"]), "notice", "re-entering range notices again")


func test_story_spots_safe_from_arrivals_npcs_and_low_labels() -> void:
	var db := GameDB.get_db()
	# Every arrival point (except exits locked behind the spot's own quest) must be outside every story foe's Normal range.
	for q: Dictionary in db.quests:
		var qid := String(q["id"])
		var qlvl := int(q.get("level", 1))
		for st: Dictionary in q.get("steps", []):
			if String(st.get("type", "")) != "battle":
				continue
			var mid := String(st["map"])
			var pos := Vector2(float(st["at"][0]), float(st["at"][1]))
			var rng := Aggro.notice_range(int(st.get("level", qlvl)), qlvl, "normal")
			for src_mid: Variant in db.maps.keys():
				for e: Dictionary in db.maps[String(src_mid)].get("exits", []):
					if String(e["to"]) != mid:
						continue
					# Skip exits from a screen that is still locked behind this quest (e.g. gp_hold -> gp_cave during q_lamp).
					var back_locked := false
					for be: Dictionary in db.maps[mid].get("exits", []):
						if String(be["to"]) == String(src_mid) and (be.get("requires", []) as Array).has(qid):
							back_locked = true
					if back_locked:
						continue
					var arr: Array = e["arrive"]
					var d := Aggro.aware_dist(pos, Vector2(float(arr[0]), float(arr[1])))
					check(d > rng, "%s arrival from %s (%s) inside %s range (%.0f <= %.0f)" % [mid, String(src_mid), str(arr), qid, d, rng])
			for n: Dictionary in db.maps[mid].get("npcs", []):
				var nat: Array = n["at"]
				var left_talk := Vector2(float(nat[0]) - 96.0, float(nat[1]))
				var right_talk := Vector2(float(nat[0]) + 96.0, float(nat[1]))
				var clear := Aggro.aware_dist(pos, left_talk) > rng or Aggro.aware_dist(pos, right_talk) > rng
				check(clear, "%s NPC %s blocked by story spot %s" % [mid, String(n.get("speaker", n.get("name", "?"))), qid])
	# Part 3: gp_cave aschekantor separated from q_lamp stone_golem; lw_camp and gp_cave search spots raised above HUD bar.
	var kantor_x := 0.0
	for f: Dictionary in db.maps["gp_cave"].get("foes", []):
		if String(f["enemy"]) == "aschekantor":
			kantor_x = float(f["at"][0])
	var golem_x := 0.0
	for st: Dictionary in db.get_quest("q_lamp")["steps"]:
		if String(st.get("type", "")) == "battle" and String(st.get("enemy", "")) == "stone_golem":
			golem_x = float(st["at"][0])
	check(absf(kantor_x - golem_x) >= 150.0, "gp_cave aschekantor (%.0f) separated from stone_golem (%.0f)" % [kantor_x, golem_x])
	for q: Dictionary in db.quests:
		for st: Dictionary in q.get("steps", []):
			if String(st.get("type", "")) != "goals":
				continue
			for g: Dictionary in st.get("goals", []):
				if String(g.get("kind", "")) != "search":
					continue
				for sp: Dictionary in g.get("spots", []):
					if String(sp["map"]) in ["lw_camp", "gp_cave"]:
						check(float(sp["at"][1]) <= 755.0, "%s search spot %s raised clear of bottom bar" % [String(sp["map"]), str(sp["at"])])


func test_early_balance_targets_wanderer() -> void:
	var w1 := _make_wanderer(1, false, true)
	var w2 := _make_wanderer(2, false, true)
	var w2u := _make_wanderer(2, false, false)
	var w3 := _make_wanderer(3, true, true)
	var w3u := _make_wanderer(3, true, false)
	var cellar := _sim_win_rate(w1, "burrowkin_digger", 1, FAST_RUNS, "avg", 4101)
	var w2_res := _sim_wolves_b2b(w2, SIM_RUNS, 4103)
	var wolf := float(w2_res["wolf"])
	var b2b := float(w2_res["b2b"])
	var b2b_u := float(_sim_wolves_b2b(w2u, SIM_RUNS, 4104)["b2b"])
	var tb := _sim_win_rate(w3, "burrowkin_tunnelboss", 3, FAST_RUNS, "avg", 4105)
	var tb_u := _sim_win_rate(w3u, "burrowkin_tunnelboss", 3, SIM_RUNS, "avg", 4106)
	var gj := _sim_win_rate(w3, "old_greyjaw", 3, FAST_RUNS, "avg", 4107)
	var gj_u := _sim_win_rate(w3u, "old_greyjaw", 3, SIM_RUNS, "avg", 4108)
	check(cellar >= 97.0, "q_cellar W1 %.1f%% >= 97%%" % cellar)
	check(wolf >= 97.0, "q_wolves wolf W2 %.1f%% >= 97%%" % wolf)
	check(b2b >= 95.0, "q_wolves b2b W2 %.1f%% >= 95%%" % b2b)
	check(b2b_u >= 90.0, "q_wolves b2b W2 unspent %.1f%% >= 90%%" % b2b_u)
	check(tb >= 97.0, "q_copper tunnelboss W3 %.1f%% >= 97%%" % tb)
	check(tb_u >= 90.0, "q_copper tunnelboss W3 unspent %.1f%% >= 90%%" % tb_u)
	check(gj >= 97.0, "mine_mouth old_greyjaw W3 %.1f%% >= 97%%" % gj)
	check(gj_u >= 90.0, "mine_mouth old_greyjaw W3 unspent %.1f%% >= 90%%" % gj_u)
	print("v41 wanderer (%d/%d runs): cellar=%.1f%% wolf=%.1f%% b2b=%.1f%%(u %.1f%%) tb=%.1f%%(u %.1f%%) greyjaw=%.1f%%(u %.1f%%)" % [
		SIM_RUNS, FAST_RUNS, cellar, wolf, b2b, b2b_u, tb, tb_u, gj, gj_u])


func test_early_balance_targets_classes_and_jory() -> void:
	var summary: Array = []
	for cid: String in ["warrior", "paladin", "mage"]:
		var c_keep := _make_class_l3(cid, false, true)
		var c := _make_class_l3(cid, true, true)
		var cu := _make_class_l3(cid, true, false)
		var thug := _sim_win_rate(c_keep, "bandit_thug", 3, FAST_RUNS, "avg", 4201)
		var cap := _sim_win_rate(c, "bandit_captain", 3, FAST_RUNS, "avg", 4202)
		var cap_u := _sim_win_rate(cu, "bandit_captain", 3, SIM_RUNS, "avg", 4203)
		var jory_avg := _sim_win_rate(c, "two_knife_jory", 3, JORY_RUNS, "avg", 4204)
		var jory_ap := _sim_win_rate(c, "two_knife_jory", 3, JORY_RUNS, "ap", 4205)
		check(thug >= 97.0, "%s q_keeper thug %.1f%% >= 97%%" % [cid, thug])
		check(cap >= 97.0, "%s q_grain captain %.1f%% >= 97%%" % [cid, cap])
		check(cap_u >= 90.0, "%s q_grain captain unspent %.1f%% >= 90%%" % [cid, cap_u])
		check(jory_avg >= 55.0 and jory_avg <= 80.0, "%s Jörg avg %.1f%% in 55-80%%" % [cid, jory_avg])
		check(jory_ap >= 85.0, "%s Jörg AutoPilot %.1f%% >= 85%%" % [cid, jory_ap])
		summary.append("%s[thug=%.0f%% cap=%.0f%%(u%.0f%%) jory=%.1f%%/AP%.1f%%]" % [cid.substr(0, 1).to_upper(), thug, cap, cap_u, jory_avg, jory_ap])
	print("v41 classes (%d/%d runs): %s" % [SIM_RUNS, FAST_RUNS, " ".join(summary)])
