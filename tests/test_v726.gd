extends TestCase
## 0.72.6: every painted body faces right, and the feminine figure is slighter than the masculine one.


func _sets() -> Array:
	var out: Array = []
	for f: String in DirAccess.get_files_at("res://assets/art/rig"):
		if f.ends_with(".json") and JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/rig/" + f)).has("fit"):
			out.append(f.get_basename())
	return out


func _picture(n: String, layer: String) -> Image:
	return (load("res://assets/art/rig/%s/%s.png" % [n, layer]) as Texture2D).get_image()


## The first painted row between two columns (the median of them).
func _top(im: Image, x0: float, x1: float) -> float:
	var t: Array = []
	for x in range(maxi(0, int(x0)), mini(im.get_width(), int(x1))):
		for y in im.get_height():
			if im.get_pixel(x, y).a > 0.5:
				t.append(y)
				break
	t.sort()
	return float(t[t.size() / 2]) if not t.is_empty() else 0.0


func _width(im: Image, y: float) -> float:
	var row := clampi(int(y), 0, im.get_height() - 1)
	var a := -1
	var b := -1
	for x in im.get_width():
		if im.get_pixel(x, row).a > 0.5:
			a = x if a < 0 else a
			b = x
	return (b - a + 1) / 4.0


func test_no_body_was_painted_facing_left() -> void:
	var sets := _sets()
	check(sets.size() >= 30, "the painted outfits are there (%d)" % sets.size())
	for n: String in sets:
		var fit: Dictionary = ArtFigure.load_skin(n)["fit"]
		var im := _picture(n, "body")
		var mid := float(fit["neck_x"])
		var nape := _top(im, mid - 28.0, mid - 12.0)
		var throat := _top(im, mid + 12.0, mid + 28.0)
		check(nape <= throat + 4.0, "%s: the collar is higher at the back (%.0f) than at the throat (%.0f)" % [n, nape, throat])


func test_the_feet_point_forward() -> void:
	for n: String in _sets():
		var im := _picture(n, "front_leg")
		var h := im.get_height()
		var shin := Vector2i.ZERO
		var foot := Vector2i.ZERO
		for part in 2:
			var a := im.get_width()
			var b := 0
			var rows: Array = [int(h * 0.7)] if part == 0 else range(int(h * 0.92), h)
			for y: int in rows:
				for x in im.get_width():
					if im.get_pixel(x, y).a > 0.5:
						a = mini(a, x)
						b = maxi(b, x)
			if part == 0:
				shin = Vector2i(a, b)
			else:
				foot = Vector2i(a, b)
		check(foot.y - shin.y > shin.x - foot.x, "%s: the toe leads" % n)


func test_women_are_slighter_than_men() -> void:
	for n: String in _sets():
		if not n.ends_with("_f") or not n.contains("_t"):
			continue
		var m := n.trim_suffix("_f") + "_m"
		if ArtFigure.load_skin(m).is_empty():
			continue
		for part: Array in [["body", "torso", 0.62, 0.90], ["front_arm", "front_upper", 0.55, 0.92], ["front_leg", "front_thigh", 0.6, 0.95]]:
			var w: Array = []
			for s: String in [n, m]:
				var seg: Array = ArtFigure.load_skin(s)["layers"][part[0]]["seg"][part[1]]
				# a torso's bone runs up from the hip: measured at the waist
				var y := lerpf(float(seg[3]), float(seg[1]), part[2]) if part[0] == "body" else lerpf(float(seg[1]), float(seg[3]), part[2])
				w.append(_width(_picture(s, part[0]), y))
			check(w[0] < w[1] * float(part[3]), "%s: %s %.1f, his %.1f" % [n, part[1], w[0], w[1]])
