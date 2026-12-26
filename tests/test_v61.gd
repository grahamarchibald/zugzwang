extends TestCase
## 0.61: Captain Venn dresses as a ship's captain, heads are 10% smaller, and nobody stands on props, ropes or water.


func _maps() -> Dictionary:
	return GameDB.get_db().maps


func test_venn_wears_a_captains_bicorne() -> void:
	var look: Dictionary = GameDB.get_db().get_speaker("venn").get("look", {})
	check(String(look.get("helm", "")) == "captain", "Venn wears the captain's hat")
	check(String(look.get("body", "")) == "#1f2a40", "in a navy coat")
	check(not ArtFigure.library_twin("humanoid/gear_captain").is_empty(), "the hat has a painted twin")
	check(ArtFigure.data()["parts"].has("humanoid/gear_captain"), "and a drawn one")
	var f := ArtFigure.humanoid(look)
	check(f._humanoid_part("headgear") == "humanoid/gear_captain", "the headgear slot shows it")
	f.free()


func test_heads_are_ten_percent_smaller() -> void:
	for b: String in ["m", "f"]:
		check(ArtFigure.painted_head_scale(b) < 0.97, "%s: smaller than the 1.07 before 0.61" % b)


func test_npcs_stand_clear_of_quest_spots_and_arrivals() -> void:
	var marks: Array = []   # [map, at]
	for mid: String in _maps():
		for e: Dictionary in _maps()[mid].get("exits", []):
			if e.has("arrive"):
				marks.append([String(e["to"]), e["arrive"]])
	_walk_spots(GameDB.get_db().story, marks)
	for m: Array in marks:
		var mp: Dictionary = _maps().get(m[0], {})
		var k := float(mp.get("fig_scale", 1.0))
		var at: Array = m[1]
		var fl: Array = mp.get("floor", [0, 0, 1280, 900])
		check(float(at[1]) >= float(fl[1]) and float(at[1]) <= float(fl[3]), "%s %s is on the floor" % [m[0], at])
		for n: Dictionary in mp.get("npcs", []):
			var a: Array = n["at"]
			check(absf(float(a[0]) - float(at[0])) >= 60.0 * k or absf(float(a[1]) - float(at[1])) >= 30.0,
				"%s does not stand on %s %s" % [n.get("speaker", n.get("name")), m[0], at])


func _walk_spots(o: Variant, out: Array) -> void:
	if o is Dictionary:
		var d: Dictionary = o
		if d.has("map") and d.get("at") is Array:
			out.append([String(d["map"]), d["at"]])
		for v: Variant in d.values():
			_walk_spots(v, out)
	elif o is Array:
		for v: Variant in o:
			_walk_spots(v, out)


func test_the_quay_keeps_off_the_water() -> void:
	var q: Dictionary = _maps()["mb_quay"]
	check(float(q["floor"][1]) >= 710.0, "the quay's floor starts at the pier's edge, not on the water")
	for n: Dictionary in q["npcs"]:
		var a: Array = n["at"]
		check(float(a[1]) >= 720.0, "%s stands on the stones" % n.get("speaker", n.get("name")))
		check(not (float(a[0]) > 820.0 and float(a[0]) < 1000.0), "%s keeps off the rope coil" % n.get("speaker", n.get("name")))
	check(float(_maps()["gp_cliffs"]["floor"][1]) >= 660.0, "the cliff top keeps out of the sea")
