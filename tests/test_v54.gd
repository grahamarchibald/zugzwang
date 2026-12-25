extends TestCase
## 0.54: skinned bodies (ArtFigure "skinned bodies", tools/cut_rig.py). Every armour and build has a body set; a figure
## swaps its torso, skirt, arms and legs for the set's meshes; the meshes are well formed; posing bends them without
## tearing; the fist stays on the weapon grip and the feet on the ground; Settings can switch them off.

const ARMORS := ["homespun", "cloak", "cloth", "leather", "plate"]
const CLIPS := ["slash", "bash", "cleave", "kick", "cast_raise", "hit_heavy", "block", "shoot", "drink", "victory"]


func _look(armor: String, build: String) -> Dictionary:
	return {"armor": armor, "build": build, "main": "sword", "off": "shield", "helm": "none"}


func test_every_armour_and_build_has_a_body_set() -> void:
	ArtFigure.skins_setting = true
	for armor: String in ARMORS:
		for build: String in ["m", "f"]:
			for tier in 3:
				var look := _look(armor, build)
				look["tier"] = tier
				var sname := ArtFigure.skin_set_for(look)
				# a painted sheet of the other build (narrowed or widened) comes before an old composed set
				check(sname != "" and sname.begins_with(armor) and (sname.ends_with("_" + build) or "_t" in sname),
					"%s %s t%d has a body set (got %s)" % [armor, build, tier, sname])
	ArtFigure.skins_setting = false
	check_eq(ArtFigure.skin_set_for(_look("plate", "m")), "", "switched off: no body set")
	ArtFigure.skins_setting = true


func test_body_sets_are_well_formed() -> void:
	for armor: String in ARMORS:
		for build: String in ["m", "f"]:
			var s := ArtFigure.load_skin("%s_%s" % [armor, build])
			check_eq((s["layers"] as Dictionary).size(), 5, "%s_%s: five layers" % [armor, build])
			for ln: String in s["layers"]:
				var ld: Dictionary = s["layers"][ln]
				var n: int = (ld["v"] as PackedVector2Array).size()
				var wb: PackedInt32Array = ld["wb"]
				var ww: PackedFloat32Array = ld["ww"]
				var bad := 0
				for i in n:
					if absf(ww[2 * i] + ww[2 * i + 1] - 1.0) > 0.01 or wb[2 * i] >= (ld["bones"] as Array).size():
						bad += 1
				check_eq(bad, 0, "%s_%s/%s: weights sum to 1 on known joints" % [armor, build, ln])
				var tris := 0
				for jn: String in ld["chunks"]:
					var c: PackedInt32Array = ld["chunks"][jn]
					tris += c.size() / 3
					for k: int in c:
						if k >= n:
							bad += 1
				check(tris > 20 and bad == 0, "%s_%s/%s: a mesh of %d triangles on its own vertices" % [armor, build, ln, tris])
				check(ResourceLoader.exists(String(ld["png"])), "%s_%s/%s: picture exists" % [armor, build, ln])


func test_figures_wear_the_mesh_instead_of_parts() -> void:
	ArtFigure.skins_setting = true
	var f := ArtFigure.humanoid(_look("leather", "f"))
	f._build()
	check(f.skin_name in ["leather_f", "leather_t0_f"], "the leather rogue wears a leather mesh (painted leather_t0_f since 0.55): %s" % f.skin_name)
	var names: Array = []
	for it: Dictionary in f._items:
		names.append(String(it["name"]))
	for jn in ["torso", "tabard", "front_upper", "front_fore", "front_hand", "back_thigh", "front_boot"]:
		check(not names.has(jn), "%s is no longer a separate part" % jn)
	for jn in ["head", "hair", "weapon", "offhand"]:
		check(names.has(jn), "%s stays a separate part" % jn)
	# the forearm's mesh is drawn under the weapon and the fist over it, as the parts were
	var z := {}
	for it: Dictionary in f._items:
		z[String(it["name"])] = int(it["z"])
	check(z.get("skin_front_fore", 99) < z["weapon"] and z["weapon"] < z.get("skin_front_hand", -1), "weapon between forearm and fist")
	f.free()


func test_height_and_feet_match_the_part_figure() -> void:
	for armor: String in ARMORS:
		ArtFigure.skins_setting = false
		var a := ArtFigure.humanoid(_look(armor, "m"))
		var ha := a.height()
		ArtFigure.skins_setting = true
		var b := ArtFigure.humanoid(_look(armor, "m"))
		check_near(b.height(), ha, ha * 0.04, "%s: same height skinned" % armor)
		var low := -INF
		for ln: String in ["back_leg", "front_leg"]:
			for q: Vector2 in b.skin_points(ln):
				low = maxf(low, q.y)
		check(absf(low) < 6.0, "%s: the feet stand on the ground (lowest %.1f)" % [armor, low])
		a.free()
		b.free()


## Where each triangle edge ends up, against its length at rest: no edge stretches badly in any battle clip.
func test_clips_bend_without_tearing() -> void:
	ArtFigure.skins_setting = true
	for armor: String in ["plate", "cloth"]:
		var f := ArtFigure.humanoid(_look(armor, "m"))
		f._build()
		var rest := {}
		for ln: String in f._skin["layers"]:
			rest[ln] = f.skin_points(ln).duplicate()
		for clip: String in CLIPS:
			for t in [0.12, 0.25, 0.4]:
				f.pose_clip(AnimLib.clip_name(clip, f.family()), t)
				for ln: String in f._skin["layers"]:
					var now := f.skin_points(ln)
					var before: PackedVector2Array = rest[ln]
					var worst := 1.0
					for jn: String in f._skin["layers"][ln]["chunks"]:
						var c: PackedInt32Array = f._skin["layers"][ln]["chunks"][jn]
						for i in range(0, c.size(), 3):
							for e in 3:
								var p := c[i + e]
								var q := c[i + (e + 1) % 3]
								var r := before[p].distance_to(before[q])
								if r > 0.5:
									worst = maxf(worst, now[p].distance_to(now[q]) / r)
					# 0.66: 2.75, not 2.5: the profile robe's long sleeve folds at the elbow in the reach poses (no tear shows)
					check(worst < 2.75, "%s %s @%.2f %s: edges stretch at most 2.75x (got %.2f)" % [armor, clip, t, ln, worst])
		f.free()


## The fist (the hand's mesh) stays where the weapon is gripped, in every pose.
func test_the_fist_stays_on_the_grip() -> void:
	ArtFigure.skins_setting = true
	for build: String in ["m", "f"]:
		var f := ArtFigure.humanoid(_look("plate", build))
		f._build()
		for clip: String in CLIPS:
			f.pose_clip(AnimLib.clip_name(clip, f.family()), 0.2)
			var grip: Vector2 = (f._joints["weapon"] as Node2D).get_relative_transform_to_parent(f).origin
			var near := INF
			for q: Vector2 in f.skin_points("front_arm"):
				near = minf(near, q.distance_to(grip))
			check(near < 6.0, "%s %s: the fist is on the grip (%.1f px away)" % [build, clip, near])
		f.free()


## A set painted for one build dresses the other, a little narrower or wider (Gemini sheets come masculine first).
func test_a_set_dresses_the_other_build() -> void:
	ArtFigure.skins_setting = true
	var m := ArtFigure.humanoid(_look("cloth", "m"))
	m._build()
	var f := ArtFigure.humanoid(_look("cloth", "f"))
	f._build()
	var fm: Dictionary = f._skin_binds(m._skin["layers"]["body"], m._skin)
	var mm: Dictionary = m._skin_binds(m._skin["layers"]["body"], m._skin)
	var wf := (fm["torso"] as Transform2D).basis_xform(Vector2.RIGHT).length()
	var wm := (mm["torso"] as Transform2D).basis_xform(Vector2.RIGHT).length()
	check(wf < wm * 0.95, "the masculine robe is narrower on a feminine figure (%.3f < %.3f)" % [wf, wm])
	m.free()
	f.free()


func test_settings_switch_the_skinned_bodies() -> void:
	var vs := VisualSettings.new()
	check(vs.get_node_or_null("rig_bodies") is CheckBox, "Settings > Visuals has the skinned-figures switch")
	vs.free()
	ArtFigure.skins_setting = true


## The pipeline is ready for Gemini: templates for every new sheet, and scenes fall back to the vector painting.
func test_gemini_pipeline_is_ready() -> void:
	for sheet in ["blades", "hafts", "offhands", "headgear_b", "capes", "pauldrons",
			"wolf", "jackal", "bear", "bat", "golem", "warden", "burrowkin", "scarecrow"]:
		check(FileAccess.file_exists("res://art/painted/templates/%s.png" % sheet), "template %s.png" % sheet)
		check(FileAccess.file_exists("res://art/painted/templates/%s.json" % sheet), "template %s.json" % sheet)
	check(FileAccess.file_exists("res://docs/art/GEMINI_OVERHAUL.md"), "the prompt pack")
	check(FileAccess.file_exists("res://art/rig/sheets.json"), "outfit sheet config")
	# a creature part takes its painted twin by the library name wolf_front_leg (painted since 0.55)
	check_eq(ArtFigure.library_twin("wolf/front_leg"), "wolf_front_leg", "the painted wolf's leg replaces the drawn one")
	for sid in ["tf_orchard", "abbey_yard", "meadow", "crypt"]:
		if Scenery.painted_path(sid) == "":
			check(Scenery.painting_svg(sid) != "", "%s keeps its vector painting until Gemini's is cut in" % sid)
		else:
			check(Scenery.painting_texture(sid, 1.0) != null, "%s's Gemini painting loads" % sid)
