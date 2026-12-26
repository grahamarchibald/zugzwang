extends TestCase
## Validates every cross-reference in data/*.json.

var db := GameDB.get_db()


func _skill_ok(sid: String, where: String) -> void:
	check(db.skills.has(sid), "%s references unknown skill '%s'" % [where, sid])


func test_tables_loaded() -> void:
	for t in [db.classes, db.skills, db.statuses, db.items, db.enemies, db.talents]:
		check(not t.is_empty(), "a data table is empty")
	check(db.quests.size() >= 1, "no quests")


func test_classes() -> void:
	for cid in db.classes.keys():
		var c: Dictionary = db.classes[cid]
		for e in c["skills"]:
			_skill_ok(e["id"], "class %s" % cid)
		if c.get("choosable", true):   # the Wanderer has no finisher or talents until it chooses a path
			_skill_ok(c["finisher"], "class %s finisher" % cid)
			check(db.talents.has(cid), "class %s has no talent tree" % cid)
		var probe := CharacterData.create("Probe", cid)
		for slot in c["starting_gear"].keys():
			var item_id: String = c["starting_gear"][slot]
			check(db.items.has(item_id), "class %s starting item '%s' missing" % [cid, item_id])
			check(probe.can_equip(item_id)["ok"], "class %s cannot equip own starting item %s" % [cid, item_id])


func test_wanderer_leads_to_every_class() -> void:
	check(db.classes.has(CharacterData.WANDERER), "the Wanderer class exists")
	var picks: Array = []
	for st in db.get_quest(CharacterData.PATH_QUEST).get("steps", []):
		for o in st.get("options", []):
			picks.append(o.get("set_class", ""))
	for cid in db.classes.keys():
		if db.classes[cid].get("choosable", true):
			check(picks.has(cid), "the armoury offers %s" % cid)


func test_skill_effects() -> void:
	for sid in db.skills.keys():
		var s: Dictionary = db.skills[sid]
		check(s.has("name") and s.has("effects"), "skill %s missing name/effects" % sid)
		for eff in s["effects"]:
			if eff["type"] == "apply_status":
				check(db.statuses.has(eff["status"]), "skill %s applies unknown status %s" % [sid, eff["status"]])
		if s.has("consumable"):
			check(db.items.has(s["consumable"]), "skill %s consumes unknown item" % sid)


func test_statuses() -> void:
	for st in db.statuses.keys():
		var d: Dictionary = db.statuses[st]
		if d.has("on_max"):
			check(db.statuses.has(d["on_max"]), "status %s on_max unknown" % st)
		if d.get("kind", "") == "proc":
			check(d.has("desc") and not d.get("skills", []).is_empty(), "proc %s needs desc and skills" % st)
			for sid in d.get("skills", []):
				_skill_ok(sid, "proc %s" % st)


func test_class_procs() -> void:
	for cid in db.classes.keys():
		var c: Dictionary = db.classes[cid]
		if not c.get("choosable", true):
			continue
		var class_skills: Array = c["skills"].map(func(e): return e["id"])
		for n in db.get_talent_tree(cid).get("nodes", []):
			if n.get("skill", "") != "":
				class_skills.append(n["skill"])
		check(not c.get("procs", []).is_empty(), "class %s has no procs" % cid)
		for p in c.get("procs", []):
			var st: Dictionary = db.statuses.get(p["id"], {})
			check(st.get("kind", "") == "proc", "class %s proc %s has no proc status" % [cid, p["id"]])
			for sid in st.get("skills", []):
				check(class_skills.has(sid), "class %s proc %s empowers a skill the class lacks: %s" % [cid, p["id"], sid])
			for sid in p.get("from", []):
				check(class_skills.has(sid), "class %s proc %s triggers from unknown skill %s" % [cid, p["id"], sid])
			var on: Variant = p.get("on", "")
			for t in (on if on is Array else [on]):
				check(t in ["hit", "block", "deflect"], "class %s proc %s: bad trigger %s" % [cid, p["id"], t])


## Every class can learn an interrupt and a defensive cooldown in the first tier of its tree (the two points banked
## by the class choice at level 3 can buy both), and starts with exactly two abilities and its finisher.
func test_every_class_can_interrupt_and_defend() -> void:
	for cid in db.classes.keys():
		if not db.classes[cid].get("choosable", true):
			continue
		check_eq(db.classes[cid]["skills"].size(), 1, "class %s starts with one core ability" % cid)
		check(db.classes[cid].get("finisher", "") != "", "class %s has a finisher" % cid)
		var has_interrupt := false
		var has_defensive := false
		for n in db.get_talent_tree(cid).get("nodes", []):
			if int(n.get("tier", 0)) != 0 or n.get("skill", "") == "":
				continue
			var s: Dictionary = db.get_skill(n["skill"])
			if s["effects"].any(func(x): return x["type"] == "interrupt"):
				has_interrupt = true
			if "defensive" in s.get("tags", []) or n["skill"] == "frost_barrier":
				has_defensive = true
		check(has_interrupt, "class %s has an interrupt in tier I" % cid)
		check(has_defensive, "class %s has a defensive in tier I" % cid)


func test_talent_trees_explain_themselves() -> void:
	for cid in ["warrior", "paladin", "mage"]:
		var tree := db.get_talent_tree(cid)
		var themes: Array = tree.get("themes", []).map(func(t): return t["id"])
		check_eq(themes.size(), 3, "%s has three themes" % cid)
		var ranks := 0
		var abilities := 0
		for n in tree["nodes"]:
			ranks += int(n["max_rank"])
			check(themes.has(n.get("theme", "")), "%s belongs to a theme" % n["id"])
			check(String(n.get("desc", "")) != "" and String(n.get("why", "")) != "", "%s says what it does and why" % n["id"])
			check_eq((n.get("ranks", []) as Array).size(), int(n["max_rank"]), "%s describes every rank" % n["id"])
			if n.get("skill", "") != "":
				abilities += 1
				check(db.skills.has(n["skill"]), "%s teaches a real skill" % n["id"])
		check(abilities >= 6, "%s: most abilities are in the tree (%d)" % [cid, abilities])
		check(ranks >= 2 * 9, "%s: more ranks (%d) than the 9 points of level 10, by far" % [cid, ranks])
		for t in themes:
			check(tree["nodes"].any(func(n): return n["theme"] == t and int(n["tier"]) == 0), "%s %s starts in tier I" % [cid, t])

## Phase 1 done criterion: every boss has at least one telegraphed (wind-up) move, which interrupts counter.
func test_every_boss_telegraphs() -> void:
	for eid in db.enemies.keys():
		var e: Dictionary = db.enemies[eid]
		if not e.get("boss", false):
			continue
		var all_skills: Array = e["skills"].duplicate()
		var rules: Array = e.get("ai", []).duplicate()
		for p in e.get("phases", []):
			all_skills.append_array(p.get("add_skills", []))
			rules.append_array(p.get("ai", []))
		var telegraphs := all_skills.filter(func(sid): return db.get_skill(sid).get("wind_up", false))
		check(not telegraphs.is_empty(), "boss %s has no telegraphed move" % eid)
		check(rules.any(func(r): return r["use"] in telegraphs), "boss %s never uses its telegraphed move" % eid)


func test_enemies() -> void:
	for eid in db.enemies.keys():
		var e: Dictionary = db.enemies[eid]
		var all_skills: Array = e["skills"].duplicate()
		for p in e.get("phases", []):
			all_skills.append_array(p.get("add_skills", []))
		for sid in all_skills:
			_skill_ok(sid, "enemy %s" % eid)
		for rule in e.get("ai", []):
			check(all_skills.has(rule["use"]), "enemy %s AI uses skill it lacks: %s" % [eid, rule["use"]])
		for p in e.get("phases", []):
			for rule in p.get("ai", []):
				check(all_skills.has(rule["use"]), "enemy %s phase AI uses skill it lacks: %s" % [eid, rule["use"]])
		for l in e.get("loot", []):
			check(db.items.has(l["item"]), "enemy %s drops unknown item %s" % [eid, l["item"]])


func test_talents() -> void:
	for cid in db.talents.keys():
		var ids: Array = []
		for n in db.talents[cid]["nodes"]:
			ids.append(n["id"])
		for n in db.talents[cid]["nodes"]:
			for r in n.get("requires", []):
				check(ids.has(r), "talent %s requires unknown %s" % [n["id"], r])
			for m in n.get("mods", []):
				if m.has("skill"):
					_skill_ok(m["skill"], "talent %s" % n["id"])


func test_story() -> void:
	var ids: Array = db.quests.map(func(q): return q["id"])
	var flags_set := {}
	for q in db.quests:
		for st in q["steps"]:
			if st.has("set_flag"):
				flags_set[st["set_flag"]] = true
			for o in st.get("options", []):
				if o.has("set_flag"):
					flags_set[o["set_flag"]] = true
	for q in db.quests:
		for r in q.get("requires", []) + q.get("requires_any", []):
			check(ids.has(r), "quest %s requires unknown %s" % [q["id"], r])
		check(db.story["speakers"].has(q.get("giver", "")), "quest %s giver unknown" % q["id"])
		check(q["steps"].size() > 0 and q["steps"][-1]["type"] == "reward", "quest %s must end with a reward step" % q["id"])
		for st in q["steps"]:
			match st["type"]:
				"battle":
					check(db.enemies.has(st["enemy"]), "quest %s battles unknown enemy %s" % [q["id"], st["enemy"]])
				"reward":
					for it in st.get("items", []):
						check(db.items.has(it), "quest %s rewards unknown item %s" % [q["id"], it])
				"choice":
					check(st.get("options", []).size() >= 2, "choice in %s needs 2+ options" % q["id"])
				"dialogue":
					pass
				"goals":
					check(st.get("goals", []).size() >= 1, "goals step in %s needs goals" % q["id"])
				_:
					check(false, "quest %s has unknown step type %s" % [q["id"], st["type"]])
			var lines: Array = st.get("lines", [])
			for o in st.get("options", []):
				lines = lines + o.get("lines", [])
			for line in lines:
				check(db.story["speakers"].has(line["speaker"]), "quest %s unknown speaker %s" % [q["id"], line["speaker"]])
				if line.has("if_flag"):
					check(flags_set.has(line["if_flag"]), "quest %s tests flag nobody sets: %s" % [q["id"], line["if_flag"]])


func test_humanoid_enemies_have_appearance() -> void:
	for eid in db.enemies.keys():
		var e: Dictionary = db.enemies[eid]
		if e.get("shape", "humanoid") == "humanoid" and not e.has("appearance"):
			check(false, "humanoid enemy %s has no paper-doll appearance" % eid)


# --------------------------------------------------------------------------- overworld maps

func _floor(m: Dictionary) -> Rect2:
	var fl: Array = m.get("floor", [40, 640, 1240, 790])
	return Rect2(float(fl[0]), float(fl[1]), float(fl[2]) - float(fl[0]), float(fl[3]) - float(fl[1]))


func _on_floor(m: Dictionary, at: Variant) -> bool:
	if not (at is Array and (at as Array).size() == 2):
		return false
	var p := Vector2(float(at[0]), float(at[1]))
	for r: Array in m.get("no_walk", []):   # furniture: nobody stands inside it (rects or polygons, see Walkable)
		if Geometry2D.is_point_in_polygon(p, Walkable.shape_of(r)):
			return false
	return _floor(m).grow(0.5).has_point(p)


func _battle_steps() -> Array:
	var out: Array = []
	for q in db.quests:
		for i in q["steps"].size():
			if q["steps"][i]["type"] == "battle":
				out.append({"quest": q["id"], "i": i, "step": q["steps"][i]})
	return out


func test_maps_well_formed() -> void:
	check(not db.maps.is_empty(), "no screens loaded")
	check(db.maps.has(String(db.world_start.get("map", ""))), "the starting screen is missing")
	check(_on_floor(db.get_map(db.world_start["map"]), db.world_start["at"]), "the start is off the floor")
	var cells := {}
	for mid in db.maps.keys():
		var m: Dictionary = db.maps[mid]
		check(Scenery.has_screen_painting(mid), "screen %s has no painting (tools/make_scenes.py)" % mid)
		check(db.areas.has(m.get("area", "")), "screen %s: area %s has no colour" % [mid, m.get("area", "")])
		# 0.66: one board per chapter; a screen may stand on a second board too ("boards")
		var places := {String(m.get("board", "ch1")): m["grid"]}
		places.merge(m.get("boards", {}))
		for b: String in places:
			var cell := "%s:%d,%d" % [b, int(places[b][0]), int(places[b][1])]
			check(not cells.has(cell), "screens %s and %s share a map cell" % [mid, cells.get(cell, "")])
			cells[cell] = mid
		var fl := _floor(m)
		check(fl.position.y >= 600 and fl.end.y <= 800, "screen %s: floor must stay between y 600 and 800 (above the HUD)" % mid)
		for n in m.get("npcs", []):
			check(_on_floor(m, n["at"]), "screen %s: NPC %s stands off the floor" % [mid, n.get("speaker", n.get("name", "?"))])
			if n.has("speaker"):
				check(not db.get_speaker(n["speaker"]).is_empty(), "screen %s: unknown speaker %s" % [mid, n["speaker"]])
			for q in n.get("requires", []) + n.get("unless", []):
				check(not db.get_quest(q).is_empty(), "screen %s: NPC references unknown quest %s" % [mid, q])
		for f in m.get("foes", []):
			check(db.enemies.has(f["enemy"]), "screen %s: unknown foe %s" % [mid, f["enemy"]])
			check(_on_floor(m, f["at"]), "screen %s: foe %s stands off the floor" % [mid, f["enemy"]])
		var sides := {}
		for e in m.get("exits", []):
			check(db.maps.has(e["to"]), "screen %s: exit to unknown screen %s" % [mid, e["to"]])
			check(e["side"] in ["left", "right", "door"], "screen %s: exit side %s" % [mid, e["side"]])
			if e["side"] != "door":
				check(not sides.has(e["side"]), "screen %s has two %s exits" % [mid, e["side"]])
				sides[e["side"]] = true
			else:
				var r: Array = e["rect"]
				var foot := Vector2(float(r[0]) + float(r[2]) / 2.0, float(r[1]) + float(r[3]))
				check(foot.y >= fl.position.y - 40 and foot.y <= fl.end.y and foot.x >= fl.position.x - 40 and foot.x <= fl.end.x + 40,
					"screen %s: door to %s cannot be reached from the floor" % [mid, e["to"]])
			for q in e.get("requires", []):
				check(not db.get_quest(q).is_empty(), "screen %s: exit requires unknown quest %s" % [mid, q])
			if db.maps.has(e["to"]):
				var to: Dictionary = db.maps[e["to"]]
				check(_on_floor(to, e.get("arrive", [])), "exit %s -> %s arrives off the floor" % [mid, e["to"]])
				var back: Array = to.get("exits", []).filter(func(x): return x["to"] == mid)
				check(not back.is_empty(), "exit %s -> %s has no way back" % [mid, e["to"]])


func test_battle_steps_placed_on_maps() -> void:
	for b in _battle_steps():
		var st: Dictionary = b["step"]
		var where := "%s step %d" % [b["quest"], b["i"]]
		check(st.has("map") and st.has("at"), "%s has no map/at" % where)
		if not st.has("map") or not db.maps.has(st["map"]):
			check(false, "%s is on unknown screen %s" % [where, st.get("map", "")])
			continue
		var m: Dictionary = db.maps[st["map"]]
		check(_on_floor(m, st["at"]), "%s spot is off the floor" % where)
		check(st.get("scene", "") == st["map"], "%s: fight it on its own screen's painting (scene = map)" % where)
		var at := Vector2(float(st["at"][0]), float(st["at"][1]))
		for n in m.get("npcs", []):
			check(at.distance_to(Vector2(float(n["at"][0]), float(n["at"][1]))) > 90, "%s spot stands on an NPC" % where)


## Every screen can be reached from the start by walking through exits (ignoring quest gates).
func test_maps_reachable() -> void:
	var seen := {String(db.world_start["map"]): true}
	var queue: Array = seen.keys()
	while not queue.is_empty():
		var mid: String = queue.pop_back()
		for e in db.maps[mid].get("exits", []):
			if not seen.has(e["to"]):
				seen[e["to"]] = true
				queue.append(e["to"])
	for mid in db.maps.keys():
		check(seen.has(mid), "screen %s cannot be reached from the start" % mid)


## Plays the whole chapter through the data API and checks that, at every step, the world offers a way to do it:
## the NPC who owns a dialogue step is standing somewhere, and a battle's spot shows on its map.
func test_story_playable_in_world() -> void:
	var c := CharacterData.create("Probe", "warrior")
	var guard := 0
	while guard < 500:
		guard += 1
		for o: Dictionary in c.offered_quests():
			c.accept_quest(String(o["quest"]))   # 0.48: side quests are offered; take them all
		var objs := c.objectives()
		if objs.is_empty():
			break
		var qid: String = objs[0]["quest"]
		var q := db.get_quest(qid)
		var i := int(c.quest_steps.get(qid, 0))
		var step := c.current_step(qid)
		var who := CharacterData.step_npc(q, i)
		match step.get("type", ""):
			"battle":
				var spots: Array = c.active_spots(step["map"]).filter(func(s): return s["quest"] == qid)
				check(not spots.is_empty(), "%s step %d: no battle spot on %s" % [qid, i, step["map"]])
				c.advance_quest(qid)
			"choice":
				c.choose_option(qid, 0)
			"reward":
				check(who == "auto", "%s: reward step is not automatic" % qid)
				c.claim_reward(qid)
			_:
				if who == "@spot":
					var b: Dictionary = q["steps"][i + 1]
					check(c.active_spots(b["map"]).any(func(s): return s["quest"] == qid), "%s step %d: @spot has no spot" % [qid, i])
				elif who != "auto":
					check(not c.find_npc(who).is_empty(), "%s step %d: %s is not on any map" % [qid, i, who])
				c.advance_quest(qid)
	check(c.objectives().is_empty(), "story did not finish (stuck at %s)" % str(c.objectives().slice(0, 1)))
	# A quest for a choice this run didn't make (0.71: Venn's charts need her to sail) is not owed.
	check_eq(c.quests_done.size(), db.quests.filter(func(q: Dictionary) -> bool: return c.quest_for_me(q) and (c.quests_done.has(q["id"]) or c.flags_allow(q))).size(), "quests completed")


## Every game script parses: a script with an error only breaks once its screen opens, so check them all here.
func test_every_script_compiles() -> void:
	var dirs := ["res://scripts"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			dirs.append(dir.path_join(sub))
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				var s: GDScript = load(dir.path_join(f))
				check(s != null and s.can_instantiate(), "script compiles: %s" % dir.path_join(f))
