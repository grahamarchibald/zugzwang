extends TestCase
## Validates every cross-reference in data/*.json.

var db := GameDB.get_db()


func _skill_ok(sid: String, where: String) -> void:
	check(db.skills.has(sid), "%s references unknown skill '%s'" % [where, sid])


func test_tables_loaded() -> void:
	for t in [db.classes, db.skills, db.statuses, db.items, db.enemies, db.talents]:
		check(not t.is_empty(), "a data table is empty")
	check(db.encounters.size() >= 1, "no encounters")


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


func test_encounters() -> void:
	for enc in db.encounters:
		check(db.enemies.has(enc["enemy"]), "encounter references unknown enemy %s" % enc["enemy"])
