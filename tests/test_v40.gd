extends TestCase
## 0.40: Dornfeld/Eichwald and Wild Coast hubs, Dornfell & Ashen Cantor rares, general goal/reward/spacing
## validation across all zones, save migration/repair, XP trim limits, and real-XP level-curve simulation.

const DOOR_SPACING_EXCEPTIONS := ["mine_mouth"]   # 0.38: old_greyjaw stands beside the mine_gallery door


func _hero(cls: String = "warrior", lvl: int = 5) -> CharacterData:
	var c := CharacterData.create("H", cls)
	c.level = lvl
	return c


func _reachable_maps(db: GameDB) -> Dictionary:
	var seen := {String(db.world_start["map"]): true}
	var queue: Array = seen.keys()
	while not queue.is_empty():
		var mid: String = String(queue.pop_back())
		for e: Dictionary in db.maps[mid].get("exits", []):
			var to_id: String = String(e["to"])
			if not seen.has(to_id):
				seen[to_id] = true
				queue.append(to_id)
	return seen


func _floor_rect(m: Dictionary) -> Rect2:
	var fl: Array = m.get("floor", [40, 640, 1240, 790])
	return Rect2(float(fl[0]), float(fl[1]), float(fl[2]) - float(fl[0]), float(fl[3]) - float(fl[1]))


func _door_foot(e: Dictionary, fl: Rect2) -> Vector2:
	var r: Array = e["rect"]
	var fx: float = float(r[0]) + float(r[2]) * 0.5
	var fy: float = clampf(float(r[1]) + float(r[3]) + 14.0, fl.position.y + 10.0, fl.end.y - 10.0)
	return Vector2(fx, fy)


func _enemy_matches(db: GameDB, candidate: String, target: String) -> bool:
	if candidate == target:
		return true
	return String(db.get_enemy(candidate).get("base_enemy", "")) == target


## General check across EVERY zone: goal foes roam (or are fought) on the goal's maps with enough spawns or respawn,
## search/visit maps exist and are reachable, and search spots lie inside the walkable floor.
func test_all_goal_foes_maps_and_spots() -> void:
	var db := GameDB.get_db()
	var reachable := _reachable_maps(db)
	var battle_foes := {}   # map_id -> Array[String]
	for q: Dictionary in db.quests:
		for st: Dictionary in q.get("steps", []):
			if String(st.get("type", "")) == "battle":
				var mid: String = String(st.get("map", ""))
				if not battle_foes.has(mid):
					battle_foes[mid] = []
				(battle_foes[mid] as Array).append(String(st["enemy"]))
	for q: Dictionary in db.quests:
		var qid: String = String(q["id"])
		for st: Dictionary in q.get("steps", []):
			if String(st.get("type", "")) != "goals":
				continue
			for g: Dictionary in st.get("goals", []):
				var kind: String = String(g.get("kind", ""))
				match kind:
					"kill", "collect":
						var targets: Array = [String(g["enemy"])] if kind == "kill" else (g.get("from", []) as Array)
						check(not targets.is_empty(), "%s: %s goal has targets" % [qid, kind])
						for raw_eid: Variant in targets:
							check(db.enemies.has(String(raw_eid)), "%s: unknown enemy %s" % [qid, String(raw_eid)])
						var goal_maps: Array = g.get("maps", [])
						var check_maps: Array = goal_maps if not goal_maps.is_empty() else db.maps.keys()
						for raw_mid: Variant in goal_maps:
							var mid: String = String(raw_mid)
							check(db.maps.has(mid) and reachable.has(mid), "%s: goal map %s exists and reachable" % [qid, mid])
						var need: int = int(g.get("count", 1))
						var static_count := 0
						var has_respawn := false
						for raw_mid: Variant in check_maps:
							var mid: String = String(raw_mid)
							if not db.maps.has(mid):
								continue
							for f: Dictionary in db.maps[mid].get("foes", []):
								var fid: String = String(f["enemy"])
								if targets.any(func(t: Variant) -> bool: return _enemy_matches(db, fid, String(t))):
									static_count += 1
									if int(f.get("respawn", 90)) > 0:
										has_respawn = true
							for bfid: Variant in battle_foes.get(mid, []):
								if targets.any(func(t: Variant) -> bool: return _enemy_matches(db, String(bfid), String(t))):
									static_count += 1
						check(static_count >= need or (static_count >= 1 and has_respawn),
							"%s: %s targets %s have spawns/respawn on %s" % [qid, kind, str(targets), str(goal_maps)])
					"search":
						var spots: Array = g.get("spots", [])
						check(not spots.is_empty(), "%s: search goal has spots" % qid)
						for sp: Dictionary in spots:
							var mid: String = String(sp.get("map", ""))
							check(db.maps.has(mid) and reachable.has(mid), "%s: search map %s reachable" % [qid, mid])
							if db.maps.has(mid):
								var at: Array = sp.get("at", [])
								check(at.size() == 2, "%s: search spot has [x,y]" % qid)
								if at.size() == 2:
									var pt := Vector2(float(at[0]), float(at[1]))
									check(_floor_rect(db.maps[mid]).grow(0.5).has_point(pt),
										"%s: search spot %s inside %s floor" % [qid, str(at), mid])
					"visit":
						var mid: String = String(g.get("map", ""))
						check(db.maps.has(mid) and reachable.has(mid), "%s: visit map %s reachable" % [qid, mid])
					_:
						check(false, "%s: unknown goal kind %s" % [qid, kind])


## General check across EVERY map: roaming foes (rares included) and story battle spots keep clear horizontal
## spacing from each other, stay clear of exits (edge signs and doors), and never cover a search spot or trap it
## inside a yellow aggro ring.
func test_roamer_spacing_exits_and_search_spots() -> void:
	var db := GameDB.get_db()
	var spots_by_map := {}   # map_id -> Array[{quest, pos}]
	var battles_by_map := {} # map_id -> Array[{quest, enemy, pos}]
	for q: Dictionary in db.quests:
		for st: Dictionary in q.get("steps", []):
			if String(st.get("type", "")) == "battle":
				var bmid: String = String(st.get("map", ""))
				var bat: Array = st.get("at", [])
				if bmid != "" and bat.size() == 2:
					if not battles_by_map.has(bmid):
						battles_by_map[bmid] = []
					(battles_by_map[bmid] as Array).append({"quest": String(q["id"]), "enemy": String(st["enemy"]), "pos": Vector2(float(bat[0]), float(bat[1]))})
				continue
			if String(st.get("type", "")) != "goals":
				continue
			for g: Dictionary in st.get("goals", []):
				if String(g.get("kind", "")) != "search":
					continue
				for sp: Dictionary in g.get("spots", []):
					var mid: String = String(sp.get("map", ""))
					if not spots_by_map.has(mid):
						spots_by_map[mid] = []
					var at: Array = sp["at"]
					(spots_by_map[mid] as Array).append({"quest": String(q["id"]), "pos": Vector2(float(at[0]), float(at[1]))})
	for raw_mid: Variant in db.maps.keys():
		var mid: String = String(raw_mid)
		var m: Dictionary = db.maps[mid]
		var fl := _floor_rect(m)
		var foes: Array = m.get("foes", [])
		var battles: Array = battles_by_map.get(mid, [])
		var actors: Array = []   # roamers + story battle spots
		for fi: Dictionary in foes:
			actors.append({"label": String(fi["enemy"]), "quest": "", "pos": Vector2(float(fi["at"][0]), float(fi["at"][1]))})
		for bi: Dictionary in battles:
			actors.append({"label": "%s(%s)" % [String(bi["enemy"]), String(bi["quest"])], "quest": String(bi["quest"]), "pos": bi["pos"]})
		for i: int in actors.size():
			var ai: Dictionary = actors[i]
			var pi: Vector2 = ai["pos"]
			for j: int in range(i + 1, actors.size()):
				var aj: Dictionary = actors[j]
				if String(ai["quest"]) != "" and String(ai["quest"]) == String(aj["quest"]):
					continue   # sequential steps of the same quest are never on screen together
				var pj: Vector2 = aj["pos"]
				check(absf(pi.x - pj.x) >= 150.0,
					"%s: %s (%s) and %s (%s) overlap horizontally (dx=%.0f)" % [mid, ai["label"], str(pi), aj["label"], str(pj), absf(pi.x - pj.x)])
			for e: Dictionary in m.get("exits", []):
				var side: String = String(e["side"])
				if side == "left":
					check(pi.x >= fl.position.x + 220.0, "%s: %s too close to left exit (%s)" % [mid, ai["label"], str(pi)])
				elif side == "right":
					check(pi.x <= fl.end.x - 220.0, "%s: %s too close to right exit (%s)" % [mid, ai["label"], str(pi)])
				elif side == "door" and not DOOR_SPACING_EXCEPTIONS.has(mid):
					var foot := _door_foot(e, fl)
					check(pi.distance_to(foot) >= 160.0, "%s: %s too close to door %s (dist=%.0f)" % [mid, ai["label"], e["to"], pi.distance_to(foot)])
			for s: Dictionary in spots_by_map.get(mid, []):
				var sp: Vector2 = s["pos"]
				var dist: float = pi.distance_to(sp)
				var aware: float = Aggro.aware_dist(pi, sp)
				check(dist >= 105.0 and aware >= 150.0,
					"%s: %s (%s) overlaps or aggros search spot %s of %s (dist=%.0f, aware=%.0f)" % [mid, ai["label"], str(pi), str(sp), s["quest"], dist, aware])


## General check across EVERY zone: every choose reward offers >=1 usable item for every choosable class,
## no side quest awards shoulders, golem_core appears at most once, and all item/enemy/speaker ids exist.
func test_all_choose_rewards_and_references() -> void:
	var db := GameDB.get_db()
	var classes: Array = []
	for cid: Variant in db.classes.keys():
		if bool(db.classes[cid].get("choosable", true)):
			classes.append(String(cid))
	var golem_core_count := 0
	for q: Dictionary in db.quests:
		var qid: String = String(q["id"])
		var is_side: bool = bool(q.get("side", false))
		check(db.story["speakers"].has(String(q.get("giver", ""))), "%s: giver exists" % qid)
		for st: Dictionary in q.get("steps", []):
			if String(st.get("type", "")) == "battle":
				check(db.enemies.has(String(st["enemy"])), "%s: battle enemy exists" % qid)
			for raw_id: Variant in st.get("items", []):
				check(db.items.has(String(raw_id)), "%s: reward item %s exists" % [qid, String(raw_id)])
			var ci: Dictionary = st.get("class_items", {})
			for k: Variant in ci.keys():
				for raw_id: Variant in ci[k]:
					check(db.items.has(String(raw_id)), "%s: class_item %s exists" % [qid, String(raw_id)])
			var choose: Array = st.get("choose", [])
			for raw_id: Variant in choose:
				var iid: String = String(raw_id)
				check(db.items.has(iid), "%s: choose item %s exists" % [qid, iid])
				if iid == "golem_core":
					golem_core_count += 1
				if is_side:
					check(String(db.get_item(iid).get("slot", "")) != "shoulder", "%s: side quest does not award shoulder %s" % [qid, iid])
			if not choose.is_empty():
				for cid: String in classes:
					var usable := choose.any(func(raw_id: Variant) -> bool:
						var item: Dictionary = db.get_item(String(raw_id))
						var cls: Array = item.get("classes", [])
						return not item.is_empty() and (cls.is_empty() or cls.has(cid)))
					check(usable, "%s: choose reward usable by %s" % [qid, cid])
			var lines: Array = (st.get("lines", []) as Array).duplicate()
			for o: Dictionary in st.get("options", []):
				lines.append_array(o.get("lines", []))
			for l: Dictionary in lines:
				check(db.story["speakers"].has(String(l.get("speaker", ""))), "%s: speaker %s exists" % [qid, String(l.get("speaker", ""))])
	check(golem_core_count <= 1, "golem_core offered at most once (%d)" % golem_core_count)


func test_dornfell_and_aschekantor_rares() -> void:
	var db := GameDB.get_db()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	# Dornfell (Eichwald)
	var d := db.get_enemy("dornfell")
	check(not d.is_empty() and bool(d.get("rare", false)), "dornfell is rare")
	check_eq(String(d.get("base_enemy", "")), "grey_wolf", "dornfell counts as grey_wolf")
	check(db.items.has("dornfell_fang") and String(d["loot"][0]["item"]) == "dornfell_fang" and float(d["loot"][0]["chance"]) >= 1.0, "dornfell drops dornfell_fang")
	check((db.maps["lw_path"].get("foes", []) as Array).any(func(f: Dictionary) -> bool:
		return String(f.get("enemy", "")) == "dornfell" and f.has("rare_chance")), "dornfell placed on lw_path")
	var c := _hero("warrior", 5)
	c.quests_done.append_array(["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper", "q_grain", "q_feud"])
	c.advance_quest("sq_wolves_wood")
	c.credit_kill("dornfell", "lw_path", rng)
	check_eq(c.goal_count("sq_wolves_wood", 0), 1, "dornfell credits sq_wolves_wood")
	# Ashen Cantor (Sea Cave)
	var a := db.get_enemy("aschekantor")
	check(not a.is_empty() and bool(a.get("rare", false)), "aschekantor is rare")
	check_eq(String(a.get("base_enemy", "")), "cult_acolyte", "aschekantor counts as cult_acolyte")
	check(db.items.has("kantor_shroud") and String(a["loot"][0]["item"]) == "kantor_shroud" and float(a["loot"][0]["chance"]) >= 1.0, "aschekantor drops kantor_shroud")
	check_eq(int(db.get_item("kantor_shroud").get("pockets", 0)), 1, "kantor_shroud keeps a potion pocket")
	check((db.maps["gp_cave"].get("foes", []) as Array).any(func(f: Dictionary) -> bool:
		return String(f.get("enemy", "")) == "aschekantor" and f.has("rare_chance")), "aschekantor placed on gp_cave")
	var c2 := _hero("mage", 7)
	c2.quests_done.append_array(["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper", "q_grain", "q_feud", "q_scarecrows", "q_gleaners", "q_camp"])
	c2.advance_quest("sq_choir")
	c2.credit_kill("aschekantor", "gp_cave", rng)
	check_eq(c2.goal_count("sq_choir", 0), 1, "aschekantor credits sq_choir kill goal")


func _drive_quest(c: CharacterData, qid: String, choice_idx: int, rng: RandomNumberGenerator) -> void:
	var guard := 0
	while c.quest_status(qid) != "done" and guard < 40:
		guard += 1
		var st := c.current_step(qid)
		check(not st.is_empty(), "%s has active step (guard %d)" % [qid, guard])
		match String(st.get("type", "")):
			"dialogue", "battle":
				c.advance_quest(qid)
			"choice":
				c.choose_option(qid, choice_idx)
			"reward":
				var picks := c.reward_choices(qid)
				c.claim_reward(qid, String(picks[0]) if not picks.is_empty() else "")
			"goals":
				var goals: Array = st.get("goals", [])
				for gi: int in goals.size():
					var g: Dictionary = goals[gi]
					match String(g.get("kind", "")):
						"visit":
							c.visit(String(g["map"]))
						"search":
							var spots: Array = g.get("spots", [])
							for si: int in spots.size():
								c.search(qid, gi, si)
						"kill":
							var maps: Array = g.get("maps", [])
							var mid: String = String(maps[0]) if not maps.is_empty() else "lw_path"
							for _k: int in int(g.get("count", 1)):
								c.credit_kill(String(g["enemy"]), mid, rng)
						"collect":
							var maps: Array = g.get("maps", [])
							var mid: String = String(maps[0]) if not maps.is_empty() else "tf_lane"
							var foe_id: String = String((g.get("from", []) as Array)[0])
							var tries := 0
							while c.current_step(qid).get("type", "") == "goals" and c.goal_count(qid, gi) < int(g.get("count", 1)) and tries < 60:
								tries += 1
								c.credit_kill(foe_id, mid, rng)


func _available_ids(c: CharacterData) -> Array:
	var db := GameDB.get_db()
	return db.quests.filter(func(q: Dictionary) -> bool: return c.quest_status(String(q["id"])) in ["available", "offered"]).map(func(q: Dictionary) -> String: return String(q["id"]))


func test_thornfield_hubs_and_chain() -> void:
	var db := GameDB.get_db()
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	var tf_ids: Array = []
	for z: Dictionary in db.zones():
		if String(z["id"]) == "thornfield":
			for q: Dictionary in z["quests"]:
				tf_ids.append(String(q["id"]))
	for branch_choice: int in [0, 1]:
		var c := _hero("mage", 5)
		c.quests_done.append_array(["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper"])
		var open1 := _available_ids(c)
		for qid: String in ["q_grain", "q_jory", "sq_sacks", "sq_jackals"]:
			check(open1.has(qid), "Dornfeld hub 1 offers %s" % qid)
		check(not bool(c.objectives()[0]["side"]), "main quest leads tracker in hub 1")
		check_eq(String(c.npc_quest("henning").get("marker", "")), "!", "henning shows ! in Dornfeld")
		for qid: String in ["q_grain", "sq_sacks", "sq_jackals", "q_jory", "q_kit", "q_feud"]:
			_drive_quest(c, qid, branch_choice, rng)
			check_eq(c.quest_status(qid), "done", "branch %d: %s done" % [branch_choice, qid])
		var open2 := _available_ids(c)
		for qid: String in ["q_scarecrows", "sq_ash_marks", "sq_wolves_wood", "sq_wood_road"]:
			check(open2.has(qid), "Dornfeld hub 2 offers %s" % qid)
		check(not bool(c.objectives()[0]["side"]), "main quest leads tracker in hub 2")
		for qid: String in ["q_scarecrows", "sq_ash_marks", "sq_wolves_wood", "sq_wood_road", "q_gleaners"]:
			_drive_quest(c, qid, branch_choice, rng)
			check_eq(c.quest_status(qid), "done", "branch %d: %s done" % [branch_choice, qid])
		for qid: String in tf_ids:
			check(c.quests_done.has(qid), "branch %d completed %s" % [branch_choice, qid])
		if branch_choice == 0:
			check(c.has_flag("feud_peace") and c.has_flag("garrick_spared"), "choice 0 flags set")
		else:
			check(c.has_flag("feud_eloped") and c.has_flag("garrick_jailed"), "choice 1 flags set")


func test_wild_coast_hubs_and_chain() -> void:
	var db := GameDB.get_db()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var wc_ids: Array = []
	for z: Dictionary in db.zones():
		if String(z["id"]) == "wild_coast":
			for q: Dictionary in z["quests"]:
				wc_ids.append(String(q["id"]))
	for venn_choice: int in [0, 1]:
		var c := _hero("paladin", 7)
		c.quests_done.append_array(["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper",
			"q_grain", "q_jory", "q_kit", "q_feud", "q_scarecrows", "q_gleaners"])
		var open1 := _available_ids(c)
		for qid: String in ["q_camp", "sq_crates", "sq_stew"]:
			check(open1.has(qid), "Wild Coast hub 1 offers %s" % qid)
		check(not bool(c.objectives()[0]["side"]), "main quest leads tracker in Wild Coast hub 1")
		for qid: String in ["q_camp", "sq_crates", "sq_stew"]:
			_drive_quest(c, qid, venn_choice, rng)
			check_eq(c.quest_status(qid), "done", "wc branch %d: %s done" % [venn_choice, qid])
		var open2 := _available_ids(c)
		for qid: String in ["q_lamp", "q_bear", "sq_choir", "sq_salvage"]:
			check(open2.has(qid), "Wild Coast hub 2 offers %s" % qid)
		check(not bool(c.objectives()[0]["side"]), "main quest leads tracker in Wild Coast hub 2")
		for qid: String in ["q_bear", "sq_choir", "sq_salvage", "q_lamp", "q_venn"]:
			_drive_quest(c, qid, venn_choice, rng)
			check_eq(c.quest_status(qid), "done", "wc branch %d: %s done" % [venn_choice, qid])
		for qid: String in wc_ids:
			if c.quest_for_me(db.get_quest(qid)):
				check(c.quests_done.has(qid), "wc branch %d completed %s" % [venn_choice, qid])
		check(c.has_flag("chapter1_complete"), "chapter1_complete set")
		if venn_choice == 0:
			check(c.has_flag("venn_jailed"), "venn_jailed set")
		else:
			check(c.has_flag("venn_freed"), "venn_freed set")


func test_old_saves_mid_quest_and_repair() -> void:
	var db := GameDB.get_db()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var prereqs := {
		"q_grain": ["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper"],
		"q_feud": ["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper", "q_grain"],
		"q_camp": ["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper", "q_grain", "q_feud", "q_scarecrows", "q_gleaners"],
	}
	for qid: String in ["q_grain", "q_feud", "q_camp"]:
		var n: int = (db.get_quest(qid)["steps"] as Array).size()
		for i: int in n:
			var c := _hero("paladin", 6)
			c.quests_done.append_array(prereqs[qid])
			var d := c.to_dict()
			d["version"] = 13
			d.erase("quest_progress")
			d.erase("home_map")
			d.erase("duel")
			d["quest_steps"][qid] = i
			var loaded := CharacterData.from_dict(d)
			check_eq(int(loaded.quest_steps.get(qid, -1)), i, "%s step %d preserved on load" % [qid, i])
			_drive_quest(loaded, qid, 0, rng)
			check_eq(loaded.quest_status(qid), "done", "%s loaded at step %d completed" % [qid, i])
	# Out-of-range step index and mismatched progress are repaired; finished quests untouched.
	var broken := _hero("warrior", 5)
	broken.quests_done.append_array(["q_cellar", "q_wolves", "q_letter", "q_copper", "q_path", "q_keeper", "q_grain"])
	var bd := broken.to_dict()
	bd["version"] = 13
	bd.erase("quests_taken")   # a save from before 0.48: begun side quests count as taken
	bd["quest_steps"]["q_grain"] = 99
	bd["quest_steps"]["q_feud"] = 42
	bd["quest_steps"]["sq_sacks"] = 1
	bd["quest_progress"] = {
		"sq_sacks": {"counts": [1, 2, 3], "found": ["0:99"]},
		"q_feud": {"counts": [1], "found": []},
	}
	var fixed := CharacterData.from_dict(bd)
	check(fixed.quests_done.has("q_grain"), "finished quest stays done")
	check_eq(int(fixed.quest_steps["q_grain"]), 99, "finished quest step untouched")
	var feud_last: int = (db.get_quest("q_feud")["steps"] as Array).size() - 1
	check_eq(int(fixed.quest_steps["q_feud"]), feud_last, "out-of-range step clamped")
	check(not fixed.quest_progress.has("q_feud"), "progress on non-goals step cleared")
	check(not fixed.quest_progress.has("sq_sacks"), "mismatched goal progress cleared")
	_drive_quest(fixed, "sq_sacks", 0, rng)
	check_eq(fixed.quest_status("sq_sacks"), "done", "repaired sq_sacks completes")
	_drive_quest(fixed, "q_feud", 0, rng)
	check_eq(fixed.quest_status("q_feud"), "done", "repaired q_feud completes")


func test_main_xp_within_limit() -> void:
	var db := GameDB.get_db()
	var old_xp := {
		"q_grain": 150,
		"q_jory": 150,
		"q_kit": 120,
		"q_feud": 300,
		"q_scarecrows": 400,
		"q_gleaners": 500,
		"q_camp": 600,
		"q_bear": 500,
		"q_lamp": 600,
		"q_venn": 800,
	}
	for qid: String in old_xp.keys():
		var q := db.get_quest(qid)
		var steps: Array = q["steps"]
		var xp: int = int(steps[steps.size() - 1].get("xp", 0))
		var was: int = int(old_xp[qid])
		var min_ok: int = int(ceil(float(was) * 0.75))
		check(xp >= min_ok and xp <= was, "%s XP %d within 25%% trim of %d (min %d)" % [qid, xp, was, min_ok])


func _roamer_for(db: GameDB, enemy_id: String, maps: Array) -> Dictionary:
	var search_maps: Array = maps if not maps.is_empty() else db.maps.keys()
	for raw_mid: Variant in search_maps:
		var mid: String = String(raw_mid)
		for f: Dictionary in db.maps.get(mid, {}).get("foes", []):
			if String(f.get("enemy", "")) == enemy_id and not f.has("rare_chance"):
				return {"map": mid, "level": int(f["level"])}
	return {"map": String(search_maps[0]) if not search_maps.is_empty() else "", "level": int(db.get_enemy(enemy_id).get("level", 1))}


func _sim_kill(c: CharacterData, enemy_id: String, on_map: String, at_level: int, rng: RandomNumberGenerator) -> void:
	c.map_id = on_map
	c.apply_battle_result(enemy_id, true, c.to_fighter(), rng, at_level)
	c.take_all_loot()


func _sim_step_quest(c: CharacterData, qid: String, rng: RandomNumberGenerator) -> void:
	var db := GameDB.get_db()
	var st := c.current_step(qid)
	match String(st.get("type", "")):
		"dialogue":
			c.advance_quest(qid)
		"choice":
			c.choose_option(qid, 0)
		"battle":
			_sim_kill(c, String(st["enemy"]), String(st.get("map", "")), int(st.get("level", 1)), rng)
			c.advance_quest(qid)
		"reward":
			var picks := c.reward_choices(qid)
			c.claim_reward(qid, String(picks[0]) if not picks.is_empty() else "")
		"goals":
			var goals: Array = st.get("goals", [])
			for gi: int in goals.size():
				var g: Dictionary = goals[gi]
				if c.goal_count(qid, gi) >= CharacterData.goal_target(g):
					continue
				match String(g.get("kind", "")):
					"visit":
						c.visit(String(g["map"]))
					"search":
						var spots: Array = g.get("spots", [])
						for si: int in spots.size():
							c.search(qid, gi, si)
					"kill":
						var info := _roamer_for(db, String(g["enemy"]), g.get("maps", []))
						while c.current_step(qid).get("type", "") == "goals" and c.goal_count(qid, gi) < CharacterData.goal_target(g):
							_sim_kill(c, String(g["enemy"]), String(info["map"]), int(info["level"]), rng)
					"collect":
						var foe_id: String = String((g.get("from", []) as Array)[0])
						var info := _roamer_for(db, foe_id, g.get("maps", []))
						var tries := 0
						while c.current_step(qid).get("type", "") == "goals" and c.goal_count(qid, gi) < CharacterData.goal_target(g) and tries < 60:
							tries += 1
							_sim_kill(c, foe_id, String(info["map"]), int(info["level"]), rng)
				if c.current_step(qid).get("type", "") != "goals":
					break


## Real-XP simulation through all three zones:
## 1) Main-only hero is never more than 1 level below any main quest's level.
## 2) Do-everything hero (all main + side quests, accepting hub quests together) stays below level 10 until q_venn opens.
func test_level_curve_main_only_and_completionist() -> void:
	var db := GameDB.get_db()
	# 1. Main-only hero
	var rng1 := RandomNumberGenerator.new()
	rng1.seed = 40
	var main_c := CharacterData.create("MainOnly", CharacterData.WANDERER)
	for q: Dictionary in db.quests:
		if bool(q.get("side", false)):
			continue
		var qid: String = String(q["id"])
		check_eq(main_c.quest_status(qid), "available", "main-only: %s available" % qid)
		var q_lvl: int = int(q.get("level", 1))
		check(main_c.level >= q_lvl - 1, "main-only: level %d for %s (level %d)" % [main_c.level, qid, q_lvl])
		var guard := 0
		while main_c.quest_status(qid) != "done" and guard < 40:
			guard += 1
			_sim_step_quest(main_c, qid, rng1)
		check_eq(main_c.quest_status(qid), "done", "main-only finished %s" % qid)
	# 2. Do-everything hero (accepts all available hub quests together so overlapping kills share credit)
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 40
	var full_c := CharacterData.create("Completionist", CharacterData.WANDERER)
	var lvl_before_venn := 0
	var guard2 := 0
	while full_c.quests_done.size() < db.quests.size() and guard2 < 400:
		guard2 += 1
		# Accept all currently available quests first (hub pickup).
		for q: Dictionary in db.quests:
			var qid: String = String(q["id"])
			if full_c.quest_status(qid) == "offered":
				full_c.accept_quest(qid)   # 0.48: side quests are offered first
			if full_c.quest_status(qid) == "available":
				if qid == "q_venn" and lvl_before_venn == 0:
					# Finish all other quests first (e.g. q_bear, sq_choir, sq_salvage) before checking q_venn!
					# (0.70: Chapter 2's quests open after q_venn, so only quests already open count.)
					var others_left := db.quests.any(func(o: Dictionary) -> bool:
						return String(o["id"]) != "q_venn" and full_c.quest_for_me(o) and not full_c.quest_status(String(o["id"])) in ["done", "locked"])
					if others_left:
						continue
					lvl_before_venn = full_c.level
				full_c.advance_quest(qid)
		# Progress an in-progress quest (non-q_venn first so every side quest finishes before q_venn).
		var picked := ""
		for q: Dictionary in db.quests:
			var qid: String = String(q["id"])
			if full_c.quest_status(qid) == "in_progress" and qid != "q_venn":
				picked = qid
				break
		if picked == "" and full_c.quest_status("q_venn") == "in_progress":
			picked = "q_venn"
		if picked == "":
			break
		_sim_step_quest(full_c, picked, rng2)
	var mine: int = db.quests.filter(func(q: Dictionary) -> bool: return full_c.quest_for_me(q) and (full_c.quests_done.has(q["id"]) or full_c.flags_allow(q))).size()   # 0.71: a quest for another choice (Venn sailed) is not left undone
	check_eq(full_c.quests_done.size(), mine, "completionist finished all %d quests" % mine)
	check(lvl_before_venn > 0 and lvl_before_venn < 10,
		"completionist level %d before q_venn (must be < 10; final level %d, main-only final level %d)" % [lvl_before_venn, full_c.level, main_c.level])
	print("v40 sim: main-only L%d (xp %d), do-everything pre-q_venn L%d / final L%d (xp %d)" % [main_c.level, main_c.xp, lvl_before_venn, full_c.level, full_c.xp])
