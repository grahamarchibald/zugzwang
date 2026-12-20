extends TestCase
## 0.42: distinct masculine/feminine body proportions, 10 new hairstyles, fallback, save persistence, and AGGRO_GRACE.

const ARMORS := ["homespun", "cloak", "cloth", "leather", "plate"]
const UNSTRETCHED_CHILDREN := ["head", "hair", "hair_back", "beard", "headgear", "front_hand", "back_hand",
	"weapon", "offhand", "front_boot", "back_boot"]


func test_builds_have_distinct_shoulder_and_waist_widths_for_every_armor() -> void:
	var was_lib := ArtFigure.use_library
	for use_lib: bool in [true, false]:
		ArtFigure.use_library = use_lib
		var tag := "painted" if use_lib else "drawn"
		for armor: String in ARMORS:
			var fm := ArtFigure.humanoid({"build": "m", "armor": armor, "tier": 1, "main": "sword", "off": "shield"})
			var ff := ArtFigure.humanoid({"build": "f", "armor": armor, "tier": 1, "main": "sword", "off": "shield"})
			var fd := ArtFigure.humanoid({"armor": armor, "tier": 1, "main": "sword", "off": "shield"})
			fm._build()
			ff._build()
			fd._build()
			var m_sh := fm.drawn_width_at("torso", -86.0)
			var f_sh := ff.drawn_width_at("torso", -86.0)
			var m_wa := fm.drawn_width_at("torso", -24.0)
			var f_wa := ff.drawn_width_at("torso", -24.0)
			var d_sh := fd.drawn_width_at("torso", -86.0)
			check(m_sh > f_sh * 1.25, "%s/%s: m shoulders (%.2f) clearly broader than f (%.2f)" % [tag, armor, m_sh, f_sh])
			check(m_wa > f_wa * 1.15, "%s/%s: m waist (%.2f) wider than f (%.2f)" % [tag, armor, m_wa, f_wa])
			check_near(d_sh, m_sh, 0.01, "%s/%s: missing build defaults to m" % [tag, armor])
			# Feminine is about 3% shorter; feet stay on the ground line.
			check(ff.height() < fm.height() and ff.height() > fm.height() * 0.93,
				"%s/%s: f height (%.1f) ~3%% shorter than m (%.1f)" % [tag, armor, ff.height(), fm.height()])
			check(absf(fm.bottom()) <= 3.0, "%s/%s: m feet stay on ground (bottom=%.2f)" % [tag, armor, fm.bottom()])
			check(absf(ff.bottom()) <= 3.0, "%s/%s: f feet stay on ground (bottom=%.2f)" % [tag, armor, ff.bottom()])
			fm.free()
			ff.free()
			fd.free()
	ArtFigure.use_library = was_lib


func test_children_not_stretched_and_helpers_stay_accurate() -> void:
	var was_lib := ArtFigure.use_library
	ArtFigure.use_library = true
	for bid: String in ["m", "f"]:
		var fig := ArtFigure.humanoid({"build": bid, "armor": "plate", "tier": 1, "helm": "helm",
			"hair_style": "waves", "main": "sword", "off": "shield", "cape": "cloak", "pauldron": "plate"})
		fig._build()
		# Every joint Node2D remains unscaled so animation rotations never shear children.
		for jn: String in fig._joints:
			var j: Node2D = fig._joints[jn]
			check_near(j.scale.x, 1.0, 0.001, "%s: joint %s node scale.x is 1" % [bid, jn])
			check_near(j.scale.y, 1.0, 0.001, "%s: joint %s node scale.y is 1" % [bid, jn])
		# Child parts (hands, weapons, shields, head, hair, helmet, boots) have no part scale or warp.
		for it: Dictionary in fig._items:
			var jn := String(it["name"])
			if jn in UNSTRETCHED_CHILDREN:
				var sc: Vector2 = it["scale"]
				check_near(sc.x, 1.0, 0.001, "%s: %s part not stretched in x" % [bid, jn])
				check_near(sc.y, 1.0, 0.001, "%s: %s part not stretched in y" % [bid, jn])
				check((it["warp"] as Dictionary).is_empty(), "%s: %s part not warped" % [bid, jn])
		# Helper points remain sensible and ordered vertically.
		check(fig.head_point().y < fig.chest_point().y, "%s: head_point above chest_point" % bid)
		check(fig.chest_point().y < 0.0, "%s: chest_point above feet" % bid)
		var tip := fig.weapon_tip()
		var base := fig.weapon_base()
		check(tip.distance_to(base) > 30.0, "%s: weapon_tip extends past weapon_base (%.1f)" % [bid, tip.distance_to(base)])
		check(fig.hand_point().y < 0.0, "%s: hand_point above feet" % bid)
		fig.free()
	# Creatures and custom painted sets stay unaffected.
	var wolf := ArtFigure.creature("wolf", Color("#777777"))
	wolf._build()
	for it: Dictionary in wolf._items:
		check_eq(it["scale"], Vector2.ONE, "creature parts unscaled")
		check((it["warp"] as Dictionary).is_empty(), "creature parts unwarped")
	wolf.free()
	var pset := ArtFigure.humanoid({"build": "f", "armor": "plate", "painted": "paladin"})
	pset._build()
	for it: Dictionary in pset._items:
		check_eq(it["scale"], Vector2.ONE, "painted set parts unscaled")
		check((it["warp"] as Dictionary).is_empty(), "painted set parts unwarped")
	pset.free()
	ArtFigure.use_library = was_lib


func test_all_styles_exist_and_fallback_works() -> void:
	var menu_script: Script = load("res://scripts/ui/main_menu.gd")
	var styles: Array = menu_script.get("STYLES")
	check(styles.size() >= 16, "at least 16 total hairstyles (got %d)" % styles.size())
	var parts: Dictionary = ArtFigure.data()["parts"]
	var seen := {}
	for entry: Array in styles:
		var sid := String(entry[0])
		var label := String(entry[1])
		check(not seen.has(sid), "unique style id: " + sid)
		seen[sid] = true
		check(label.strip_edges() != "", "style %s has a plain name" % sid)
		check(parts.has("humanoid/hair_" + sid), "style %s has humanoid/hair_%s" % [sid, sid])
	# Unknown style falls back to "short" in both drawn and painted modes.
	var was_lib := ArtFigure.use_library
	for use_lib: bool in [false, true]:
		ArtFigure.use_library = use_lib
		var fig := ArtFigure.humanoid({"build": "f", "hair_style": "nonexistent_style_xyz"})
		fig._build()
		check_eq(fig._humanoid_part("hair"), "humanoid/hair_short", "unknown style falls back to short")
		var has_hair := false
		for it: Dictionary in fig._items:
			if String(it["name"]) == "hair":
				has_hair = true
		check(has_hair, "fallback hair renders (use_library=%s)" % str(use_lib))
		fig.free()
	ArtFigure.use_library = was_lib


func test_save_keeps_build_and_hair_style() -> void:
	var c := CharacterData.create("Hilda", "warrior")
	c.appearance = {"build": "f", "hair_style": "crown_braid", "hair": "#c0803a", "skin": "#e8c39e", "beard": "none"}
	var saved := c.to_dict()
	var loaded := CharacterData.from_dict(saved)
	check_eq(loaded.appearance.get("build", ""), "f", "save preserves build")
	check_eq(loaded.appearance.get("hair_style", ""), "crown_braid", "save preserves new hair_style")
	var doll := loaded.doll_appearance()
	check_eq(doll.get("build", ""), "f", "doll_appearance preserves build")
	check_eq(doll.get("hair_style", ""), "crown_braid", "doll_appearance preserves hair_style")
	# Old save without build or hair_style defaults cleanly.
	var old_dict := c.to_dict()
	old_dict["appearance"] = {"skin": "#d9b08c", "hair": "#5a3a22"}
	var old_loaded := CharacterData.from_dict(old_dict)
	check_eq(old_loaded.doll_appearance().get("build", ""), "m", "old save defaults build to m")
	check_eq(old_loaded.doll_appearance().get("hair_style", ""), "short", "old save defaults hair_style to short")


func test_aggro_grace_updated() -> void:
	var world_script: Script = load("res://scripts/world/world.gd")
	check_near(float(world_script.get("AGGRO_GRACE")), 1.5, 0.001, "AGGRO_GRACE is 1.5s")


static func _avg_recolored_painted_hair(part_name: String, hair_hex: String) -> Color:
	var e: Dictionary = ArtFigure._library().get(part_name, {})
	var path: String = String((e.get("layers", {}) as Dictionary).get("hair", ""))
	var src: Texture2D = load(path) as Texture2D
	var img: Image = src.get_image()
	if img.is_compressed():
		img.decompress()
	var gain := float(e.get("gain", 1.0))
	var hc := Color(hair_hex)
	var mr := hc.r * gain
	var mg := hc.g * gain
	var mb := hc.b * gain
	var sr := 0.0
	var sg := 0.0
	var sb := 0.0
	var sw := 0.0
	var w := img.get_width()
	var h := img.get_height()
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var px := img.get_pixel(x, y)
			if px.a < 0.2:
				continue
			sr += clampf(px.r * mr, 0.0, 1.0) * px.a
			sg += clampf(px.g * mg, 0.0, 1.0) * px.a
			sb += clampf(px.b * mb, 0.0, 1.0) * px.a
			sw += px.a
	return Color(sr / sw, sg / sw, sb / sw, 1.0) if sw > 0.0 else Color.BLACK


func test_every_style_has_painted_part_matching_short_colour_and_flat_under_helm() -> void:
	var menu_script: Script = load("res://scripts/ui/main_menu.gd")
	var styles: Array = menu_script.get("STYLES")
	var lib := ArtFigure._library()
	var test_colours := ["#5a3a22", "#d8b468", "#8a2a1e"]
	var ref_cols := {}
	for hx: String in test_colours:
		ref_cols[hx] = _avg_recolored_painted_hair("hair_short", hx)
	for entry: Array in styles:
		var sid := String(entry[0])
		var part := "hair_" + sid
		check(lib.has(part), "STYLES entry %s has a painted part in lib.json" % sid)
		if not lib.has(part):
			continue
		var layers: Dictionary = lib[part].get("layers", {})
		check(layers.has("hair") and ResourceLoader.exists(String(layers["hair"])),
			"painted %s has its hair tone layer PNG" % part)
		for hx: String in test_colours:
			var got := _avg_recolored_painted_hair(part, hx)
			var ref: Color = ref_cols[hx]
			var diff := maxf(absf(got.r - ref.r), maxf(absf(got.g - ref.g), absf(got.b - ref.b)))
			check(diff < 0.14, "style %s recoloured with %s matches short (diff=%.3f, got=%s, ref=%s)" % [
				sid, hx, diff, str(got), str(ref)])
	# Crown-height styles flatten under headgear while keeping their back hair.
	var was_lib := ArtFigure.use_library
	ArtFigure.use_library = true
	for sid: String in ["topknot", "half_up", "long_curls", "crown_braid"]:
		for helm: String in ["helm", "crown_helm", "hood", "hat", "straw", "scarf"]:
			var fig := ArtFigure.humanoid({"build": "f", "hair_style": sid, "helm": helm})
			fig._build()
			check(fig._humanoid_part("hair") != "humanoid/hair_" + sid, "%s flattens front under %s" % [sid, helm])
			check(ArtFigure.library_twin(fig._humanoid_part("hair")) != "", "%s flat front under %s is painted" % [sid, helm])
			fig.free()
	ArtFigure.use_library = was_lib


static func _load_lib_image(part_name: String, use_layer: String = "") -> Dictionary:
	var e: Dictionary = ArtFigure._library().get(part_name, {})
	if e.is_empty():
		return {}
	var path: String = String((e.get("layers", {}) as Dictionary).get(use_layer, "")) if use_layer != "" else String(e.get("png", ""))
	if path == "":
		return {}
	var src: Texture2D = load(path) as Texture2D
	if src == null:
		return {}
	var img: Image = src.get_image()
	if img.is_compressed():
		img.decompress()
	var r: Array = e["rect"]
	return {"img": img, "rect": Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))}


static func _sample_alpha(info: Dictionary, ux: float, uy: float) -> float:
	if info.is_empty():
		return 0.0
	var r: Rect2 = info["rect"]
	if ux < r.position.x or ux >= r.end.x or uy < r.position.y or uy >= r.end.y:
		return 0.0
	var img: Image = info["img"]
	var px := clampi(int(floorf((ux - r.position.x) / r.size.x * float(img.get_width()))), 0, img.get_width() - 1)
	var py := clampi(int(floorf((uy - r.position.y) / r.size.y * float(img.get_height()))), 0, img.get_height() - 1)
	return img.get_pixel(px, py).a


func test_no_bare_scalp_strip_between_crown_and_nape() -> void:
	var menu_script: Script = load("res://scripts/ui/main_menu.gd")
	var styles: Array = menu_script.get("STYLES")
	var lib := ArtFigure._library()
	var scalp_m := _load_lib_image("hair_scalp", "hair")
	var scalp_f := _load_lib_image("hair_scalp_f", "hair")
	check(not scalp_m.is_empty() and not scalp_f.is_empty(), "hair_scalp underlays exist in painted library")
	var head_m := _load_lib_image("head")
	var head_f := _load_lib_image("head_f")
	# Both scalp underlays must stay inside their head silhouettes and off the face and ear.
	for sc: Dictionary in [scalp_m, scalp_f]:
		check(_sample_alpha(sc, -5.0, -31.5) < 0.05, "hair_scalp stays clear of the ear")
		check(_sample_alpha(sc, 12.0, -38.0) < 0.05, "hair_scalp stays clear of the face")
		check(_sample_alpha(sc, -19.0, -40.0) < 0.05, "hair_scalp does not extend past back of skull")
		check(_sample_alpha(sc, -4.0, -58.0) < 0.05, "hair_scalp does not extend above crown")
	var was_lib := ArtFigure.use_library
	ArtFigure.use_library = true
	for entry: Array in styles:
		var sid := String(entry[0])
		if not lib.has("hair_back_" + sid):
			continue
		for bid: String in ["m", "f"]:
			var fig := ArtFigure.humanoid({"build": bid, "hair_style": sid, "helm": "none"})
			fig._build()
			var over_head: Array = []
			for it: Dictionary in fig._items:
				var jn := String(it["name"])
				if jn == "hair_scalp" or jn == "hair":
					var pname := String(it["part"]).trim_prefix("painted:lib/")
					over_head.append(_load_lib_image(pname, "hair"))
			var head_info: Dictionary = head_f if bid == "f" else head_m
			var checked := 0
			var bare := 0
			# Sample rear scalp strip from crown to nape behind the ear (excluding neck skin under the earlobe).
			for yi in range(-52, -25, 2):
				for xi in range(-15, -10):
					var ux := float(xi) + 0.5
					var uy := float(yi) + 0.5
					if _sample_alpha(head_info, ux, uy) < 0.9:
						continue
					checked += 1
					var covered := 0.0
					for layer_info: Dictionary in over_head:
						var a := _sample_alpha(layer_info, ux, uy)
						covered = 1.0 - (1.0 - covered) * (1.0 - a)
					if covered < 0.7:
						bare += 1
			check(checked > 20, "%s/%s: sampled rear scalp (%d pts)" % [sid, bid, checked])
			check(bare == 0, "%s/%s: no bare scalp strip between crown and nape (%d/%d exposed)" % [sid, bid, bare, checked])
			fig.free()
	ArtFigure.use_library = was_lib
