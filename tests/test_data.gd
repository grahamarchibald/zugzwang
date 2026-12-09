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
