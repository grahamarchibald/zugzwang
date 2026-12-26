extends SceneTree
## Balance simulator: every class vs every story battle, at the battle's level.
##   godot --headless --path . -s res://tests/sim_balance.gd
## Env: SIM_RUNS (default 200), SIM_DIFFICULTY=story|normal|hardcore (default: raw enemy numbers), SIM_GEAR=start|drops (default both), SIM_ONLY=enemy_id,enemy_id (subset),
##   SIM_CLASSES=wanderer,warrior (default warrior,paladin,mage),
##   SIM_SPECS=all (or frost,donar,...: one column per specialisation, from The Second Piece on), SIM_PICK=0|1|2 (row option)
##
## Simulated players use AutoPilot, auto-spend stat points by class priority, spend talents with AutoPilot.spend_talents,
## and (in "drops" mode) equip the best usable drops from earlier story battles.


func _initialize() -> void:
	var runs := int(OS.get_environment("SIM_RUNS")) if OS.get_environment("SIM_RUNS") != "" else 200
	var modes: Array = ["start", "drops"]
	if OS.get_environment("SIM_GEAR") != "":
		modes = [OS.get_environment("SIM_GEAR")]
	var db := GameDB.get_db()
	var classes: Array = ["warrior", "paladin", "mage"]
	if OS.get_environment("SIM_CLASSES") != "":
		classes = Array(OS.get_environment("SIM_CLASSES").split(",", false))
	if OS.get_environment("SIM_SPECS") != "":
		var want := OS.get_environment("SIM_SPECS")
		classes = []
		for sid: String in db.spec_keys():
			if want == "all" or sid in want.split(","):
				classes.append("%s:%s" % [db.get_spec_variant(sid)["class"], sid])
	for mode in modes:
		print("\n=== gear: %s, %d runs each (win%% | avg rounds | avg HP left | avg potions) ===" % [mode, runs])
		var header := "%-18s" % "enemy (lvl)"
		for cid in classes:
			header += " | %-26s" % cid.substr(cid.find(":") + 1)
		print(header)
		var battles := story_battles()
		var only := OS.get_environment("SIM_ONLY").split(",", false)
		for i in battles.size():
			var b: Dictionary = battles[i]
			if not only.is_empty() and not String(b["enemy"]) in only:
				continue
			var row := "%-18s" % ("%s (%d)%s" % [String(b["enemy"]).substr(0, 13 if (b.get("adds", []) as Array).is_empty() else 11), int(b["level"]), "" if (b.get("adds", []) as Array).is_empty() else "+%d" % (b["adds"] as Array).size()])
			for cid in classes:
				var c := _make_character(cid, int(b["level"]), battles, i, mode == "drops")
				row += " | %-26s" % _run(c, b["enemy"], int(b["level"]), runs, b.get("adds", []))
			print(row)
	quit(0)


## Every story battle in order: [{enemy, level, quest}]
static func story_battles() -> Array:
	var out: Array = []
	for q in GameDB.get_db().quests:
		for st in q["steps"]:
			if st["type"] == "battle":
				out.append({"enemy": st["enemy"], "level": int(st["level"]), "quest": q["id"], "adds": st.get("adds", [])})
	return out


func _make_character(cls: String, lvl: int, battles: Array, battle_index: int, with_drops: bool) -> CharacterData:
	var cid := cls.get_slice(":", 0)
	var sid := cls.substr(cid.length() + 1) if ":" in cls else ""   # "warrior:hunter:blade" -> "hunter:blade"
	var c := CharacterData.create("Sim", cid)
	c.level = lvl
	c.auto_allocate()
	AutoPilot.spend_talents(c)
	if with_drops:
		var db := GameDB.get_db()
		var loot: Array = []
		var quests_before := {}
		for j in battle_index:
			quests_before[battles[j]["quest"]] = true
			for l in db.get_enemy(battles[j]["enemy"]).get("loot", []):
				if not l.has("class") or l["class"] == cid:
					loot.append(l["item"])
		# Rewards of every quest earlier in the story than this battle's (quests without battles too).
		for q in db.quests:
			if q["id"] == battles[battle_index]["quest"]:
				break
			quests_before[q["id"]] = true
		for q in db.quests:
			if quests_before.has(q["id"]):
				loot.append_array(q["steps"][-1].get("items", []))
				loot.append_array(q["steps"][-1].get("class_items", {}).get(cid, []))
		for item_id in loot:
			if db.get_item(item_id).get("slot", "") == "consumable":
				continue
			c.add_item(item_id)
			if c.can_equip(item_id)["ok"]:
				c.equip(item_id)  # later drops are better, so last one wins
	# A specialisation from The Second Piece on (its kit goes on last, as in the story; rows by SIM_PICK).
	if sid != "" and _after_kit_quest(battles, battle_index):
		c.choose_spec(sid)
		var kit: String = c.spec_def()["kit"]
		c.add_item(kit)
		c.equip(kit)
		var pick := int(OS.get_environment("SIM_PICK")) if OS.get_environment("SIM_PICK") != "" else 0
		for r in c.spec_rows():
			c.pick_spec_option(r["level"], r["options"][pick]["id"])
	return c


static func _after_kit_quest(battles: Array, battle_index: int) -> bool:
	var order: Array = GameDB.get_db().quests.map(func(q): return q["id"])
	return order.find(battles[battle_index]["quest"]) > order.find("q_kit")


## 0.71: a quest battle's "adds" fight alongside the first foe, as in the game.
func _run(c: CharacterData, enemy_id: String, enemy_level: int, runs: int, adds: Array = []) -> String:
	var wins := 0
	var rounds := 0
	var hp_left := 0.0
	var potions := 0
	var db := GameDB.get_db()
	for r in runs:
		var p := c.to_fighter()
		var e := Fighter.from_enemy(db.get_enemy(enemy_id), 1, "e1", enemy_level)
		if OS.get_environment("SIM_DIFFICULTY") != "":
			Difficulty.apply(e, OS.get_environment("SIM_DIFFICULTY"))
			if OS.get_environment("SIM_HP") != "":   # tuning: try other numbers without editing Difficulty
				e.max_hp = roundi(e.max_hp / float(Difficulty.def(OS.get_environment("SIM_DIFFICULTY"))["hp"]) * float(OS.get_environment("SIM_HP")))
				e.hp = e.max_hp
			if OS.get_environment("SIM_DMG") != "":
				e.mods["difficulty_damage_pct"] = float(OS.get_environment("SIM_DMG")) - 1.0
		var side: Array = [p, e]
		for ai in adds.size():
			var a := Fighter.from_enemy(db.get_enemy(String(adds[ai][0])), 1, "e%d" % (ai + 2), int(adds[ai][1]))
			a.make_minion()   # as Battle does
			if OS.get_environment("SIM_DIFFICULTY") != "":
				Difficulty.apply(a, OS.get_environment("SIM_DIFFICULTY"))
			side.append(a)
		var eng := BattleEngine.new(side, 1000 + r)
		eng.difficulty_id = OS.get_environment("SIM_DIFFICULTY")
		eng.start()
		var guard := 0
		while not eng.over and guard < 1000:
			eng.advance()
			if eng.awaiting != null:
				if eng.awaiting.is_player:
					eng.act(AutoPilot.choose(eng, eng.awaiting), AutoPilot.aim(eng, eng.awaiting).id)
				else:
					eng.ai_act()
			guard += 1
		if eng.winner_team == 0:
			wins += 1
			hp_left += p.hp_frac()
		rounds += eng.round_num
		potions += p.consumable_uses
	var avg_hp := (hp_left / wins * 100.0) if wins > 0 else 0.0
	return "%3d%% | %4.1f r | %3d%% hp | %.1f pot" % [int(100.0 * wins / runs), float(rounds) / runs, int(avg_hp), float(potions) / runs]
