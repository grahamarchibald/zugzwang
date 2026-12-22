extends TestCase
## 0.46: limbs and grips seated into their parent's paint (the stopgap before the new rig), and the rig templates.


func _looks() -> Array:
	return load("res://tests/render_closeup.gd").LIBRARY_LOOKS


func _check_seats(f: ArtFigure, label: String) -> void:
	var by_joint: Dictionary = {}
	for it: Dictionary in f._items:
		by_joint[String(it.get("name", ""))] = it
	for jn: String in ArtFigure.SEAT_LIMBS:
		if not by_joint.has(jn):
			continue
		var joint: Node2D = f._joints[jn]
		var parent := joint.get_parent() as Node2D
		if not by_joint.has(String(parent.name)):
			continue
		var depth := ArtFigure.solid_inset(String(by_joint[String(parent.name)]["part"]), joint.position)
		check(depth >= 3.0, "%s: %s sits %.1f inside %s (need 3)" % [label, jn, depth, parent.name])


func test_limbs_are_seated_in_painted_and_drawn_figures() -> void:
	var was := ArtFigure.use_library
	for lib: bool in [true, false]:
		ArtFigure.use_library = lib
		for look: Dictionary in _looks():
			var f := ArtFigure.humanoid(look)
			f._build()
			_check_seats(f, "%s %s/%s" % ["painted" if lib else "drawn", look.get("armor"), look.get("main")])
			f.free()
	ArtFigure.use_library = was


func test_grips_sit_on_the_hand() -> void:
	var was := ArtFigure.use_library
	ArtFigure.use_library = true
	for look: Dictionary in _looks():
		var f := ArtFigure.humanoid(look)
		f._build()
		for it: Dictionary in f._items:
			if String(it.get("name", "")) != "weapon":
				continue
			var hand := (it["joint"] as Node2D).get_parent() as Node2D
			for h: Dictionary in f._items:
				if h["joint"] == hand:
					var d := ArtFigure.solid_distance(String(h["part"]), (it["joint"] as Node2D).position)
					check(d <= 1.0, "%s: the %s grip is on the hand (%.1f away)" % [look.get("armor"), look.get("main"), d])
		f.free()
	ArtFigure.use_library = was


func test_rig_templates() -> void:
	for build in ["m", "f"]:
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/rig/templates/base_%s.json" % build))
		check(meta is Dictionary, "base_%s.json reads" % build)
		var layers: Dictionary = meta.get("layers", {})
		for layer in ["back_arm", "back_leg", "body", "front_leg", "front_arm"]:
			check(layers.has(layer) and not (layers[layer]["bones"] as Array).is_empty(), "base_%s has %s bones" % [build, layer])
		check(int(meta.get("px_per_head", 0)) == 150, "150 px per head")
	var w: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/rig/templates/weapons.json"))
	check(w is Dictionary and (w["weapons"] as Dictionary).size() >= 8, "weapon sheet")
	check(FileAccess.file_exists("res://docs/art/CHARACTER_RIG.md"), "rig spec")
