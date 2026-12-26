extends TestCase
## 0.72.4: heads sit in their collars and arms hang from the painted shoulders, on every painted outfit.


func _sets() -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at("res://art/rig/src_profile"):
		if f.get_extension() == "png":
			out.append(f.get_basename())
	return out


func _figure(set_name: String) -> ArtFigure:
	var fig := ArtFigure.humanoid({"outfit": set_name, "armor": "leather", "tier": 0, "build": set_name.right(1),
		"main": "none", "off": "none", "hair_style": "short"})
	fig._build()
	return fig


func test_every_painted_outfit_is_measured() -> void:
	var sets := _sets()
	check(sets.size() >= 34, "the painted sheets are there (%d)" % sets.size())
	for n: String in sets:
		var fit: Dictionary = ArtFigure.load_skin(n).get("fit", {})
		for k: String in ["shoulder", "chest", "neck_x", "rim"]:
			check(fit.has(k), "%s: the cutter measured its %s" % [n, k])


func test_heads_sit_in_their_collars() -> void:
	ArtFigure.skins_setting = true
	for n: String in _sets():
		var fig := _figure(n)
		check_eq(fig.skin_name, n, "%s is worn" % n)
		var fit: Dictionary = ArtFigure.load_skin(n)["fit"]
		var bind: Transform2D = fig._skin_bind["body"]["torso"]
		var head := fig.joint("head")
		var neck_end := head.position.y + 14.0 * head.scale.y   # the painted neck reaches this far down
		var chin := head.position.y - ArtFigure.CHIN_ABOVE * head.scale.y
		var rim: Array = fit["rim"]
		for i: int in rim.size():
			if rim[i] == null:
				continue
			var y := (bind * Vector2(float(fit["neck_x"]), float(rim[i]))).y
			if i <= 1:
				check(neck_end > y + 1.0, "%s: the neck goes down inside the collar (%.1f, rim %.1f)" % [n, neck_end, y])
			elif i == 3:
				check(chin < y + 6.0, "%s: the chin is clear of the collar (%.1f, rim %.1f)" % [n, chin, y])
		check(absf(head.position.x) <= 8.0, "%s: the head is over the body (x %.1f)" % [n, head.position.x])
		var z_head := 0
		for it: Dictionary in fig._items:
			if String(it.get("name", "")) == "head":
				z_head = int(it["z"])
		check(z_head < ArtFigure.SKIN_BODY_Z, "%s: the collar is drawn over the neck" % n)
		fig.free()
	ArtFigure.skins_setting = null


func test_arms_hang_from_the_painted_shoulder() -> void:
	ArtFigure.skins_setting = true
	for n: String in _sets():
		var fig := _figure(n)
		var fit: Dictionary = ArtFigure.load_skin(n)["fit"]
		var bind: Transform2D = fig._skin_bind["body"]["torso"]
		var row := float(fit["shoulder"][1])
		var x0 := (bind * Vector2(fit["chest"][0], row)).x
		var x1 := (bind * Vector2(fit["chest"][1], row)).x
		var near := fig.joint("front_upper").position
		check(near.x > x0 + 4.0 and near.x < x1 - 4.0, "%s: the near arm is on the body (%.1f in %.1f..%.1f)" % [n, near.x, x0, x1])
		check(absf(near.y - (bind * Vector2(x0, row)).y) < 6.0, "%s: at the height of the painted shoulder" % n)
		check(fig.joint("back_upper").position.x < x1 - 6.0, "%s: the far shoulder stays behind the chest" % n)
		fig.free()
	ArtFigure.skins_setting = null


func test_the_repaint_template_asks_for_no_armhole() -> void:
	var py := FileAccess.get_file_as_string("res://tools/make_rig_templates.py")
	check(not py.contains('"arm socket"'), "no socket label on the template")
	var md := FileAccess.get_file_as_string("res://docs/art/GEMINI_OVERHAUL.md")
	check(md.contains("ONE UNBROKEN SURFACE"), "the prompt asks for a closed shoulder")
	check(not md.contains("dark-green ring"), "and names no ring")
