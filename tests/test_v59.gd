extends TestCase
## 0.59: the people on Mühlbach Quay stand apart, and toasts appear near the top of the screen, clear of name plates.


func _maps() -> Dictionary:
	return GameDB.get_db().maps


func test_the_quay_is_not_crowded() -> void:
	var npcs: Array = _maps()["mb_quay"]["npcs"]
	var k := float(_maps()["mb_quay"].get("fig_scale", 1.0))
	for i in npcs.size():
		for j in range(i + 1, npcs.size()):
			var a: Array = npcs[i]["at"]
			var b: Array = npcs[j]["at"]
			var dx := absf(float(a[0]) - float(b[0]))
			var dy := absf(float(a[1]) - float(b[1]))
			check(dx >= 110.0 * k or dy >= 40.0, "%s and %s stand apart (%.0f, %.0f)" % [
				npcs[i].get("speaker", npcs[i].get("name")), npcs[j].get("speaker", npcs[j].get("name")), dx, dy])


func test_nobody_stands_so_far_forward_their_name_hides_under_the_bar() -> void:
	for mid: String in _maps():
		for n: Dictionary in _maps()[mid].get("npcs", []):
			check(float(n["at"][1]) <= 770.0, "%s on %s has room for a name plate above the bar" % [
				n.get("speaker", n.get("name")), mid])


func test_toasts_sit_near_the_top() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/world/world_hud.gd")
	check(src.contains("const TOAST_Y := 150.0"), "a toast's place is under the screen-name banner")
	check(src.contains("_toast.position = Vector2(roundf((size.x - _toast.size.x) / 2.0), TOAST_Y)"), "centred there")
	check(not src.contains("PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, BAR_H + 16"), "no longer just above the bar")
