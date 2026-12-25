extends TestCase
## 0.63: walkable ground. Props painted on each screen's floor are marked (maps.json "no_walk", rects or polygons);
## people walk round them, foes wander and chase round them, and nobody stands inside one.


func _maps() -> Dictionary:
	return GameDB.get_db().maps


func _marks() -> Array:
	var marks: Array = []   # [map, [x, y], what]
	for mid: String in _maps():
		var m: Dictionary = _maps()[mid]
		for e: Dictionary in m["exits"]:
			if e.has("arrive"):
				marks.append([String(e["to"]), e["arrive"], "arrival from " + mid])
		for n: Dictionary in m.get("npcs", []):
			marks.append([mid, n["at"], String(n.get("speaker", n.get("name", "?")))])
		for f: Dictionary in m.get("foes", []):
			marks.append([mid, f["at"], "foe " + String(f.get("enemy", "?"))])
	_walk(GameDB.get_db().story, marks)
	_walk(JSON.parse_string(FileAccess.get_file_as_string("res://data/bounties.json")), marks)
	return marks


func _walk(o: Variant, out: Array) -> void:
	if o is Dictionary:
		var d: Dictionary = o
		if d.has("map") and d.get("at") is Array:
			out.append([String(d["map"]), d["at"], "spot " + String(d.get("id", d.get("label", d.get("enemy", "?"))))])
		for v: Variant in d.values():
			_walk(v, out)
	elif o is Array:
		for v: Variant in o:
			_walk(v, out)


func _route_clear(g: Walkable, a: Vector2, path: PackedVector2Array) -> bool:
	var prev := a
	for q in path:
		if not g.clear(prev, q):
			return false
		prev = q
	return true


func test_busy_screens_mark_their_props() -> void:
	for mid: String in ["mb_quay", "mb_inn", "mb_square", "ef_quay", "lw_camp", "tf_lane", "tf_tull", "mine_gallery", "gp_hold"]:
		check(not (_maps()[mid].get("no_walk", []) as Array).is_empty(), "%s marks the props on its floor" % mid)
	var quay := Walkable.from_map(_maps()["mb_quay"])
	check(quay.blocked(Vector2(900, 735)), "the quay's rope coil")
	check(quay.blocked(Vector2(950, 780)), "the lobster pots in front")
	check(quay.blocked(Vector2(1030, 722)), "the bollard")
	check(not quay.blocked(Vector2(600, 750)), "open stones stay open")


func test_nobody_stands_in_a_prop() -> void:
	for m: Array in _marks():
		var g := Walkable.from_map(_maps()[m[0]])
		var p := Vector2(float(m[1][0]), float(m[1][1]))
		check(not g.blocked(p), "%s on %s at %s stands clear of the painted props" % [m[2], m[0], p])


func test_every_place_can_be_reached_from_every_arrival() -> void:
	for mid: String in _maps():
		var m: Dictionary = _maps()[mid]
		var g := Walkable.from_map(m)
		var mine := _marks().filter(func(x): return x[0] == mid)
		var targets: Array = mine.map(func(x): return Vector2(float(x[1][0]), float(x[1][1])))
		targets.append(Vector2(g.floor_rect.position.x, 760))
		targets.append(Vector2(g.floor_rect.end.x, 760))
		for e: Dictionary in m["exits"]:
			if e["side"] == "door":
				var r: Array = e["rect"]
				var f: Array = e.get("foot", [float(r[0]) + float(r[2]) / 2.0, float(r[1]) + float(r[3]) + 14.0])
				targets.append(Vector2(float(f[0]), float(f[1])))
		for a: Array in mine.filter(func(x): return String(x[2]).begins_with("arrival")):
			var from := Vector2(float(a[1][0]), float(a[1][1]))
			for t: Vector2 in targets:
				var path := g.route(from, t)
				check(_route_clear(g, from, path) and path[path.size() - 1].distance_to(g.free_point(t)) < 0.5,
					"%s: a clear way from the %s to %s" % [mid, a[2], t])


func test_the_way_round_a_prop_goes_round_it() -> void:
	var g := Walkable.from_map(_maps()["mb_quay"])
	var a := Vector2(760, 735)
	var b := Vector2(1100, 735)   # the coil and pots stand between
	check(not g.clear(a, b), "straight across is blocked")
	var path := g.route(a, b)
	check(path.size() >= 2 and _route_clear(g, a, path), "the route bends round them (%d legs)" % path.size())
	check(path[path.size() - 1].is_equal_approx(b), "and ends where you clicked")
	check(Walkable.length_of(a, path) < a.distance_to(b) * 1.6, "without a long detour")
	var inside := g.free_point(Vector2(900, 735))
	check(not g.blocked(inside) and inside.distance_to(Vector2(900, 735)) < 40.0, "a click on the coil walks you beside it")


func test_actors_follow_the_route_and_never_step_into_a_prop() -> void:
	var g := Walkable.from_map(_maps()["mb_quay"])
	ScreenActor.ground = g
	var a := ScreenActor.create("player", "Hero", null, Vector2(760, 735))
	a.goal = Vector2(1100, 735)
	var steps := 0
	var ok := true
	while a.goal != null and steps < 600:
		a._process(1.0 / 60.0)
		if g.blocked(a.position):
			ok = false
		steps += 1
	check(ok, "every step stays off the coil and the pots")
	check(a.goal == null and a.position.distance_to(Vector2(1100, 735)) < 1.0, "and it arrives (%d frames)" % steps)
	var foe := ScreenActor.create("foe", "Wolf", null, Vector2(700, 750))
	foe.wander = 400.0
	var hits := 0
	for i in 400:
		foe._process(0.1)
		hits += 1 if g.blocked(foe.position) else 0
	check(hits == 0, "a roaming foe wanders round the props too")
	a.free()
	foe.free()
	ScreenActor.ground = null


func test_keys_slide_along_a_prop() -> void:
	var g := Walkable.from_map(_maps()["mb_quay"])
	var at := Vector2(800, 735)   # just left of the coil
	var to := g.slide(at, at + Vector2(6, -3))
	check(not g.blocked(to), "a key step never ends in a prop")
	var stuck := g.slide(Vector2(808, 735), Vector2(900, 735))
	check(not g.blocked(stuck), "pushing into it leaves you beside it")


func test_gangway_foot_and_edges() -> void:
	var ef: Dictionary = _maps()["ef_quay"]
	var back: Dictionary = (ef["exits"] as Array).filter(func(e): return e["to"] == "mb_quay")[0]
	check(back.has("foot"), "the gangway back to Mühlbach is used from its foot, not halfway up the steps")
	var src := FileAccess.get_file_as_string("res://scripts/world/world.gd")
	check(src.contains("ground.slide(") and src.contains("var stuck :="), "keys slide along props and still leave by an edge")


func test_routes_are_cheap_enough_to_chase_with() -> void:
	var g := Walkable.from_map(_maps()["mb_square"])
	var t0 := Time.get_ticks_usec()
	for i in 50:
		g.route(Vector2(80 + i * 20, 780), Vector2(400, 650 + i % 3))
	var each := float(Time.get_ticks_usec() - t0) / 50.0
	check(each < 4000.0, "a route takes %.0f µs (foes replan every tenth of a second)" % each)
