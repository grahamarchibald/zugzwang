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
		_skill_ok(c["finisher"], "class %s finisher" % cid)
		check(db.talents.has(cid), "class %s has no talent tree" % cid)
		var probe := CharacterData.create("Probe", cid)
		for slot in c["starting_gear"].keys():
			var item_id: String = c["starting_gear"][slot]
			check(db.items.has(item_id), "class %s starting item '%s' missing" % [cid, item_id])
			check(probe.can_equip(item_id)["ok"], "class %s cannot equip own starting item %s" % [cid, item_id])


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
		var class_skills: Array = c["skills"].map(func(e): return e["id"])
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


## Phase 1 rule: by level 3 every class has an interrupt (level 2) and a defensive cooldown (level 3).
func test_every_class_can_interrupt_and_defend() -> void:
	for cid in db.classes.keys():
		var has_interrupt := false
		var has_defensive := false
		for e in db.classes[cid]["skills"]:
			var s: Dictionary = db.get_skill(e["id"])
			if int(e["level"]) <= 2 and s["effects"].any(func(x): return x["type"] == "interrupt"):
				has_interrupt = true
			if int(e["level"]) <= 3 and "defensive" in s.get("tags", []):
				has_defensive = true
		check(has_interrupt, "class %s has no interrupt by level 2" % cid)
		check(has_defensive, "class %s has no defensive by level 3" % cid)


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

func _rows_size(m: Dictionary) -> Vector2i:
	var rows: Array = m["rows"]
	return Vector2i(String(rows[0]).length(), rows.size())


func _walkable(m: Dictionary, grid: PackedByteArray, t: Variant) -> bool:
	var s := _rows_size(m)
	var v := Vector2i(int(t[0]), int(t[1])) if t is Array else t as Vector2i
	return v.x >= 0 and v.y >= 0 and v.x < s.x and v.y < s.y and grid[v.y * s.x + v.x] == 0


func _exit_tiles(m: Dictionary) -> Array:
	var out: Array = []
	for e in m.get("exits", []):
		for y in range(int(e["at"][1]), int(e["at"][1]) + int(e.get("h", 1))):
			for x in range(int(e["at"][0]), int(e["at"][0]) + int(e.get("w", 1))):
				out.append(Vector2i(x, y))
	return out


func _battle_steps() -> Array:
	var out: Array = []
	for q in db.quests:
		for i in q["steps"].size():
			if q["steps"][i]["type"] == "battle":
				out.append({"quest": q["id"], "i": i, "step": q["steps"][i]})
	return out


func test_maps_well_formed() -> void:
	check(not db.maps.is_empty(), "no maps loaded")
	check(db.maps.has("millbrook"), "the starting map 'millbrook' is missing")
	for mid in db.maps.keys():
		var m: Dictionary = db.maps[mid]
		var rows: Array = m["rows"]
		var s := _rows_size(m)
		for y in rows.size():
			check(String(rows[y]).length() == s.x, "map %s row %d has a different width" % [mid, y])
		var grid := MapGround.static_solid(m)
		check(_walkable(m, grid, m["spawn"]), "map %s spawn is blocked" % mid)
		for n in m.get("npcs", []):
			check(_walkable(m, grid, n["at"]), "map %s: NPC %s stands on a blocked tile" % [mid, n.get("speaker", n.get("name", "?"))])
			if n.has("speaker"):
				check(not db.get_speaker(n["speaker"]).is_empty(), "map %s: unknown speaker %s" % [mid, n["speaker"]])
			for q in n.get("requires", []) + n.get("unless", []):
				check(not db.get_quest(q).is_empty(), "map %s: NPC references unknown quest %s" % [mid, q])
		for r in m.get("roamers", []):
			check(db.enemies.has(r["enemy"]), "map %s: unknown roamer enemy %s" % [mid, r["enemy"]])
			check(_walkable(m, grid, r["at"]), "map %s: roamer %s starts on a blocked tile" % [mid, r["enemy"]])
		for e in m.get("exits", []):
			check(db.maps.has(e["to"]), "map %s: exit to unknown map %s" % [mid, e["to"]])
			for q in e.get("requires", []):
				check(not db.get_quest(q).is_empty(), "map %s: exit requires unknown quest %s" % [mid, q])
			if db.maps.has(e["to"]):
				var to: Dictionary = db.maps[e["to"]]
				var arrive: Array = e.get("arrive", to["spawn"])
				check(_walkable(to, MapGround.static_solid(to), arrive), "exit %s -> %s arrives on a blocked tile" % [mid, e["to"]])
				check(not _exit_tiles(to).has(Vector2i(int(arrive[0]), int(arrive[1]))),
					"exit %s -> %s arrives on an exit tile (would bounce back)" % [mid, e["to"]])


func test_battle_steps_placed_on_maps() -> void:
	for b in _battle_steps():
		var st: Dictionary = b["step"]
		var where := "%s step %d" % [b["quest"], b["i"]]
		check(st.has("map") and st.has("at"), "%s has no map/at" % where)
		if not st.has("map") or not db.maps.has(st["map"]):
			check(false, "%s is on unknown map %s" % [where, st.get("map", "")])
			continue
		var m: Dictionary = db.maps[st["map"]]
		check(_walkable(m, MapGround.static_solid(m), st["at"]), "%s spot is on a blocked tile" % where)
		var t := Vector2i(int(st["at"][0]), int(st["at"][1]))
		check(not _exit_tiles(m).has(t), "%s spot is on an exit" % where)
		for n in m.get("npcs", []):
			check(Vector2i(int(n["at"][0]), int(n["at"][1])) != t, "%s spot is on an NPC" % where)


## Every NPC, battle spot and exit can be walked to from the map's spawn, even with every NPC and spot standing.
func test_maps_reachable() -> void:
	for mid in db.maps.keys():
		var m: Dictionary = db.maps[mid]
		var s := _rows_size(m)
		var grid := MapGround.static_solid(m)
		var targets: Array = []
		for n in m.get("npcs", []):
			targets.append([Vector2i(int(n["at"][0]), int(n["at"][1])), "NPC " + n.get("speaker", n.get("name", "?"))])
		for b in _battle_steps():
			if b["step"].get("map", "") == mid:
				targets.append([Vector2i(int(b["step"]["at"][0]), int(b["step"]["at"][1])), "spot %s/%d" % [b["quest"], b["i"]]])
		for tg in targets:
			grid[tg[0].y * s.x + tg[0].x] = 1
		var seen := {}
		var spawn := Vector2i(int(m["spawn"][0]), int(m["spawn"][1]))
		var queue: Array = [spawn]
		seen[spawn] = true
		while not queue.is_empty():
			var p: Vector2i = queue.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = p + d
				if not seen.has(n) and _walkable(m, grid, n):
					seen[n] = true
					queue.append(n)
		for tg in targets:
			var ok := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if seen.has(tg[0] + d):
					ok = true
			check(ok, "map %s: %s cannot be reached from the spawn" % [mid, tg[1]])
		for t in _exit_tiles(m):
			check(seen.has(t), "map %s: exit tile %s cannot be reached from the spawn" % [mid, str(t)])
		for r in m.get("roamers", []):
			check(seen.has(Vector2i(int(r["at"][0]), int(r["at"][1]))), "map %s: roamer %s is walled off" % [mid, r["enemy"]])


## Plays the whole chapter through the data API and checks that, at every step, the world offers a way to do it:
## the NPC who owns a dialogue step is standing somewhere, and a battle's spot shows on its map.
func test_story_playable_in_world() -> void:
	var c := CharacterData.create("Probe", "warrior")
	var guard := 0
	while guard < 500:
		guard += 1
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
	check_eq(c.quests_done.size(), db.quests.size(), "quests completed")
