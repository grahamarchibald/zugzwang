extends TestCase
## 0.56: the monks wear a tonsure, empty hands hang at rest, painted heads sit back over the shoulders with smaller
## beards, the patched cloak hangs without its hood lump, and the Gemini "profile" repaint is set up.


func _part(fig: ArtFigure, joint_name: String) -> String:
	for it: Dictionary in fig._items:
		if String(it["name"]) == joint_name:
			return String(it["part"])
	return ""


func _speaker_look(speaker: String) -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps.json"))
	var found: Array = []
	var walk := func(o: Variant, me: Callable) -> void:
		if o is Dictionary:
			if String((o as Dictionary).get("speaker", "")) == speaker and (o as Dictionary).has("look"):
				found.append((o as Dictionary)["look"])
			for v: Variant in (o as Dictionary).values():
				me.call(v, me)
		elif o is Array:
			for v: Variant in o:
				me.call(v, me)
	walk.call(data, walk)
	return found[0] if not found.is_empty() else {}


func test_the_monks_wear_a_tonsure_and_no_cape() -> void:
	for who: String in ["anselm", "benet"]:
		var look := _speaker_look(who)
		check_eq(String(look.get("hair_style", "")), "tonsure", "%s has the tonsure" % who)
		check(not look.has("helm"), "%s is not drawn bald" % who)
		check_eq(String(look.get("cape", "")), "none", "%s wears no mage's cape over the habit" % who)
		var fig := ArtFigure.humanoid(look)
		fig._build()
		check_eq(_part(fig, "hair"), "painted:lib/hair_tonsure", "%s's hair is the painted tonsure ring" % who)
		check_eq(_part(fig, "hair_back"), "", "%s has no hair hanging behind" % who)
		check_eq(_part(fig, "cape"), "", "%s has no cape" % who)
		fig.free()


func test_a_bald_head_has_no_hair_lump() -> void:
	var fig := ArtFigure.humanoid({"armor": "cloth", "helm": "bald", "main": "none", "off": "none"})
	fig._build()
	check_eq(_part(fig, "hair"), "", "bald draws no hair at all")
	fig.free()


func test_empty_hands_hang_at_rest() -> void:
	var bare := ArtFigure.humanoid({"armor": "cloth", "main": "none", "off": "none"})
	bare._build()
	var armed := ArtFigure.humanoid({"armor": "cloth", "main": "sword", "off": "none"})
	armed._build()
	for jn: String in ArtFigure.RELAXED_ARMS:
		check(absf(rad_to_deg(bare.joint(jn).rotation) - float(ArtFigure.RELAXED_ARMS[jn])) < 0.01,
			"empty-handed %s rests at %s degrees" % [jn, ArtFigure.RELAXED_ARMS[jn]])
	check(rad_to_deg(armed.joint("front_fore").rotation) < -40.0, "an armed figure still holds its fist up")
	bare.free()
	armed.free()


func test_painted_heads_sit_back_and_beards_are_smaller() -> void:
	var fig := ArtFigure.humanoid({"armor": "leather", "beard": "full", "main": "sword", "off": "none"})
	fig._build()
	var head := fig.joint("head")
	var beard := fig.joint("beard")
	check(is_equal_approx(head.scale.x, ArtFigure.PAINTED_HEAD_SCALE), "the painted head takes the painted head scale (0.61: 0.96)")
	check(beard.scale.x < 0.9, "the painted beard is smaller")
	check(head.position.x < 0.0, "the head sits back of the torso's middle (x %.1f)" % head.position.x)
	check(fig.joint("front_upper").position.x < head.position.x, "the shoulder stays behind the neck")
	# the beard shrinks about the jaw line: that point of the beard stays where it was
	var jaw := beard.position + ArtFigure.BEARD_PIVOT * beard.scale.x
	check(jaw.distance_to(ArtFigure.BEARD_PIVOT) < 0.01, "the beard keeps its place at the jaw")
	fig.free()


func test_the_patched_cloak_wears_its_patches_in_the_cloak_colour() -> void:
	var lib: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/painted/lib.json"))
	var slots: Dictionary = lib["parts"]["cape_cloak"]["slots"]
	check_eq(String(slots["main"]), "cape", "the cloak takes the cape colour")
	check_eq(String(slots["accent"]), "cape", "its sewn-on patches too, not the body colour (they read as rags)")


func test_the_profile_repaint_is_set_up() -> void:
	for b: String in ["m", "f"]:
		check(FileAccess.file_exists("res://art/rig/templates/outfit_profile_%s.png" % b), "a profile template (%s)" % b)
	var doc := FileAccess.get_file_as_string("res://docs/art/GEMINI_OVERHAUL.md")
	check(doc.contains("### Batch 7 (0.56): profile repaint"), "the doc carries the profile batch")
	check(doc.contains("**`capes_p`**") and doc.contains("**`pauldrons_p`**"), "and the cloak and shoulder sheets")
	var tool := FileAccess.get_file_as_string("res://tools/gemini_paint.py")
	check(tool.contains('"profile"') and tool.contains("art/rig/src_profile/"), "gemini_paint.py paints the batch")
	check(FileAccess.get_file_as_string("res://tools/cut_rig.py").contains("SRC_PROFILE"), "the cutter prefers it")


func test_a_stun_does_not_shake_the_screen() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/ui/battle.gd")
	var a := src.find('var shout := "FROZEN!" if is_frozen else "STUNNED!"')
	var b := src.find("else:", src.find("_play_skip_sound(is_frozen, true)", a))
	check(a > 0 and b > a, "found the stun/freeze handling")
	var block := src.substr(a, b - a)
	check(not block.contains("_shake("), "stunned or frozen: no screen shake")
	check(not block.contains("_hit_stop("), "and no slow-motion pause")


func test_a_shake_moves_the_field_not_the_hud() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/ui/battle.gd")
	var body := src.substr(src.find("func _shake("), 1400)
	check(not body.contains('tween_property(self, "position"'), "the battle screen itself (and its HUD) never moves")
	check(body.contains("set_ignore_time_scale(true)"), "the shake runs on real time, through any hit-stop")
	check(body.contains("_shake_tween.kill()"), "a new shake replaces the one running")
	var battle: Control = (load("res://scripts/ui/battle.gd") as GDScript).new()
	var scen := Scenery.new("meadow")
	var arena := Control.new()
	battle.set("_scenery", scen)
	battle.set("_arena", arena)
	battle.call("_set_field_offset", Vector2(3, -4))
	check_eq(scen.position, Vector2(3, -4), "the backdrop moves")
	check_eq(arena.position, Vector2(3, -4), "the fighters and effects move with it")
	check_eq(battle.position, Vector2.ZERO, "the screen and its HUD stay put")
	var gain: float = battle.get("SHAKE_GAIN")
	var most: float = battle.get("SHAKE_MAX")
	check(14.0 * gain >= most and most <= 8.0, "the hardest shake is capped at %.0f px" % most)
	scen.free()
	arena.free()
	battle.free()


func test_the_battle_backdrop_bleeds_past_the_edges() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/ui/battle.gd")
	check(src.contains("_scenery.bleed = SHAKE_MAX + 1.0"), "the battle backdrop is painted past the screen edges")
	var scen := Scenery.new("meadow")
	check_eq(scen.bleed, 0.0, "other screens draw edge to edge as before")
	scen.free()
