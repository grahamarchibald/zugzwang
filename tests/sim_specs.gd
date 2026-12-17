extends SceneTree
## Spec and talent-option balance: every specialisation with every combination of its three pick-one rows (27 builds a
## spec), played by the AutoPilot.
##   godot --headless --path . -s res://tests/sim_specs.gd
## Env:
##   SIM_MODE=pve|pvp|both (default both)
##   SIM_RUNS   fights per build and enemy (PvE, default 6) or per pairing and side (PvP, default 1)
##   SIM_PVE_MIN_LEVEL  PvE uses the story battles at this level and above (default 8), each at its own level, with the
##              gear the story has given by then, on SIM_DIFFICULTY (default normal)
##   SIM_RING=0 turns the Duel Hall's ring tuning off for PvP (default on: the hall as it plays)
## PvP: each build at level 10 with shop gear against a pool of 27 (each spec with all rows at option 1, 2 or 3), both
## sides of every pairing, the AutoPilot on one side and the duellist AI ("balanced") on the other.
## Prints win rates per class, per spec, per row option (averaged over every build that takes it), and spec × spec.

var runs := 0


func _initialize() -> void:
	var mode := OS.get_environment("SIM_MODE") if OS.get_environment("SIM_MODE") != "" else "both"
	if OS.get_environment("SIM_RING") == "0":
		GameDB.get_db().duel["ring_class"] = {}
		GameDB.get_db().duel["ring_spec"] = {}
	if mode in ["pve", "both"]:
		runs = int(OS.get_environment("SIM_RUNS")) if OS.get_environment("SIM_RUNS") != "" else 6
		_pve()
	if mode in ["pvp", "both"]:
		runs = int(OS.get_environment("SIM_RUNS")) if OS.get_environment("SIM_RUNS") != "" else 1
		_pvp()
	quit(0)


## Every combination of a spec's rows: [[i6, i8, i10], ...]
static func combos() -> Array:
	var out: Array = []
	for a in 3:
		for b in 3:
			for c in 3:
				out.append([a, b, c])
	return out


static func build(spec_id: String, combo: Array, level: int, gear: String, difficulty: String) -> CharacterData:
	var sp := GameDB.get_db().get_spec_variant(spec_id)
	var c := Playtest.build(String(sp["class"]), level, spec_id, gear, "auto", difficulty, 0)
	c.spec_picks.clear()
	var rows: Array = sp["rows"]
	for i in rows.size():
		if level >= int(rows[i]["level"]):
			c.spec_picks[str(int(rows[i]["level"]))] = String(rows[i]["options"][combo[i]]["id"])
	return c


func _pve() -> void:
	var db := GameDB.get_db()
	var diff := OS.get_environment("SIM_DIFFICULTY") if OS.get_environment("SIM_DIFFICULTY") != "" else "normal"
	var min_level := int(OS.get_environment("SIM_PVE_MIN_LEVEL")) if OS.get_environment("SIM_PVE_MIN_LEVEL") != "" else 8
	var fights: Array = []
	for b: Dictionary in Playtest.story_battles():
		if int(b["level"]) >= min_level:
			fights.append(b)
	var names: Array = fights.map(func(b): return "%s (%d)" % [b["enemy"], b["level"]])
	print("\n=== PvE on %s: %s; %d fights per build and enemy ===" % [diff, ", ".join(names), runs])
	var tally := _Tally.new()
	for sid: String in db.spec_keys():
		for combo: Array in combos():
			var w := 0
			var n := 0
			for b: Dictionary in fights:
				var c := build(sid, combo, int(b["level"]), "story", diff)
				var r := Playtest.quick_sim(c, String(b["enemy"]), int(b["level"]), diff, runs, 4000)
				w += int(r["wins"])
				n += int(r["runs"])
			tally.add(sid, combo, 100.0 * w / n)
		print("  %s done" % sid)
	tally.report()


func _pvp() -> void:
	var db := GameDB.get_db()
	var t := 1765152000.0 + 5 * 7 * 86400.0   # a quiet week (Stille Woche)
	var pool: Array = []
	for sid: String in db.spec_keys():
		for pk in 3:
			pool.append(build(sid, [pk, pk, pk], 10, "shop", "normal"))
	print("\n=== PvP (Duel Hall rules%s), level 10, shop gear; %d builds vs a pool of %d, both sides, %d run(s) ===" % [
		"" if OS.get_environment("SIM_RING") != "0" else ", ring tuning OFF", 27 * db.spec_keys().size(), pool.size(), runs])
	var tally := _Tally.new()
	var vs := {}
	for sid: String in db.spec_keys():
		for combo: Array in combos():
			var c := build(sid, combo, 10, "shop", "normal")
			DuelHall.join(c)
			var w := 0
			var n := 0
			for o: CharacterData in pool:
				for r in runs:
					for side in 2:
						var won := _duel(c, o, side == 0, t, 7000 + r * 2 + side)
						w += 1 if won else 0
						n += 1
						var key := "%s>%s" % [sid, o.spec_key()]
						var a: Array = vs.get(key, [0, 0])
						vs[key] = [a[0] + (1 if won else 0), a[1] + 1]
			tally.add(sid, combo, 100.0 * w / n)
		print("  %s done" % sid)
	tally.report()
	var specs: Array = db.spec_keys()
	var head := "%-12s" % "spec vs"
	for s: String in specs:
		head += " %6s" % s.replace("hunter:", "hu.").substr(0, 6)
	print("\nspec × spec (row beats column, %):")
	print(head)
	for a: String in specs:
		var line := "%-12s" % a
		for b: String in specs:
			var v: Array = vs.get("%s>%s" % [a, b], [0, 1])
			line += " %6d" % roundi(100.0 * v[0] / v[1])
		print(line)


## One duel under hall rules; `as_hero` puts `a` on the AutoPilot side. True if `a` wins.
static func _duel(a: CharacterData, b: CharacterData, as_hero: bool, t: float, seed: int) -> bool:
	var x := DuelHall.prepare_player(a, t)
	var y := DuelHall.prepare_player(b, t)
	var hero := x if as_hero else y
	var ai := y if as_hero else x
	ai.team = 1
	ai.id = "e1"
	ai.is_player = false
	ai.ai_style = "balanced"
	var eng := BattleEngine.new([hero, ai], seed)
	eng.start()
	var guard := 0
	while not eng.over and guard < 1000:
		eng.advance()
		if eng.awaiting != null:
			if eng.awaiting == hero:
				eng.act(AutoPilot.choose(eng, hero))
			else:
				eng.ai_act()
		guard += 1
	return (eng.winner_team == 0) == as_hero


class _Tally:
	var per_build := {}   # spec -> Array of [combo, pct]

	func add(sid: String, combo: Array, pct: float) -> void:
		if not per_build.has(sid):
			per_build[sid] = []
		per_build[sid].append([combo, pct])

	func report() -> void:
		var db := GameDB.get_db()
		var by_class := {}
		print("\nper spec: average win %  (worst build .. best build)")
		for sid: String in per_build:
			var arr: Array = per_build[sid]
			var avg := 0.0
			var lo := 101.0
			var hi := -1.0
			for e: Array in arr:
				avg += float(e[1]) / arr.size()
				lo = minf(lo, e[1])
				hi = maxf(hi, e[1])
			var cls := String(db.get_spec_variant(sid)["class"])
			var cv: Array = by_class.get(cls, [0.0, 0])
			by_class[cls] = [cv[0] + avg, cv[1] + 1]
			print("  %-12s %-8s %3d%%   (%d .. %d)" % [sid, cls, roundi(avg), roundi(lo), roundi(hi)])
		print("per class:")
		for cls: String in by_class:
			print("  %-8s %3d%%" % [cls, roundi(by_class[cls][0] / by_class[cls][1])])
		print("per row option (average over the 9 builds that take it):")
		for sid: String in per_build:
			var rows: Array = db.get_spec_variant(sid)["rows"]
			for i in rows.size():
				var line := "  %-12s L%-2d" % [sid, int(rows[i]["level"])]
				for k in 3:
					var s := 0.0
					var n := 0
					for e: Array in per_build[sid]:
						if int(e[0][i]) == k:
							s += float(e[1])
							n += 1
					line += "  %-18s %3d%%" % [String(rows[i]["options"][k]["name"]).substr(0, 18), roundi(s / maxi(n, 1))]
				print(line)
