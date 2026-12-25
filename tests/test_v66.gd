extends TestCase
## 0.66: Chapter 2's paintings in the game: 19 scenes and battle backdrops, the profile outfits, the tier-3 and NPC
## outfits, Chapter 2's painted pieces (kits) and the four new creatures.

const SCENES := ["ef_bridge", "ef_guild", "ef_dom", "ef_faces", "ef_cellars", "ew_toll", "ew_kiln", "ew_burned",
	"ew_grotto", "ab_road", "ab_gate", "ab_hall", "ab_pit", "ab_crater", "bridge", "cellar", "kilns", "ashslope",
	"mirrorhall"]
const OUTFITS := ["zark_m", "faceguard_m", "founder_m", "crier_m", "burner_m", "mosswife_f", "cloth_t3_m", "cloth_t3_f",
	"leather_t3_m", "leather_t3_f", "plate_t3_m", "plate_t3_f"]


func _lib() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/painted/lib.json"))
	return (parsed as Dictionary).get("parts", {}) if parsed is Dictionary else {}


func _looks() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/looks_ch2.json"))
	return parsed if parsed is Dictionary else {}


func test_every_chapter2_scene_is_cut() -> void:
	for s: String in SCENES:
		var path := "res://assets/art/painted_scenes/%s.jpg" % s
		check(FileAccess.file_exists(path), "%s is cut" % s)
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		check(img != null and img.get_width() == 1280 and img.get_height() == 900, "%s fills the 1280 x 900 canvas" % s)


func test_tier3_and_npc_outfits_are_body_sets() -> void:
	var was: Variant = ArtFigure.skins_setting
	ArtFigure.skins_setting = true
	for o: String in OUTFITS:
		var s := ArtFigure.load_skin(o)
		check(not s.is_empty(), "%s is a body set" % o)
		check(s.get("layers", {}).size() == 5, "%s has its five layers" % o)
	ArtFigure.skins_setting = was


func test_level_11_gear_wears_the_tier3_outfit() -> void:
	var was: Variant = ArtFigure.skins_setting
	ArtFigure.skins_setting = true
	check_eq(ArtFigure.gear_tier({"level": 12, "rarity": "common"}), 3, "Chapter 2 gear is tier 3")
	check_eq(ArtFigure.gear_tier({"level": 9, "rarity": "epic"}), 2, "Chapter 1's best stays tier 2")
	check_eq(ArtFigure.skin_set_for({"armor": "plate", "build": "m", "tier": 3}), "plate_t3_m", "ash-steel plate")
	check_eq(ArtFigure.skin_set_for({"armor": "cloth", "build": "f", "tier": 3}), "cloth_t3_f", "ash-silk robe")
	check_eq(ArtFigure.skin_set_for({"armor": "leather", "build": "m", "tier": 2}), "leather_t2_m", "tier 2 unchanged")
	check_eq(ArtFigure.skin_set_for({"armor": "plate", "build": "m", "outfit": "zark_m"}), "zark_m", "a named outfit wins")
	check_eq(ArtFigure.skin_set_for({"armor": "plate", "build": "m", "tier": 1, "outfit": "no_such"}), "plate_t1_m",
		"an unpainted outfit falls back to the armour")
	ArtFigure.skins_setting = was


func test_chapter2_pieces_are_in_the_library() -> void:
	var lib := _lib()
	for p: String in ["head_ch2", "head_f_ch2", "hair_curly_ch2", "hair_back_long_ch2", "gear_crown_helm_t2_ch2",
			"gear_helm_ch2", "gear_helm_t2_ch2", "gear_hood_t2_ch2", "gear_hat_t2_ch2", "gear_scarf_ch2", "gear_straw_ch2",
			"weapon_sword_t2_ch2", "weapon_warhammer_ch2", "weapon_scythe_ch2", "weapon_branch_ch2", "off_shield_t2_ch2",
			"off_censer_ch2", "off_brazier_ch2", "cape_plate_t2_ch2", "pauldron_plate_t2_ch2"]:
		check(lib.has(p), "%s is cut" % p)
	for c: String in ArtFigure.CREATURE_KITS:
		var base: String = ArtFigure.CREATURE_KITS[c]
		var n := 0
		for p: String in lib:
			if p.begins_with(c + "_"):
				n += 1
				check(lib.has(base + p.substr(c.length())), "%s stands in for a %s piece" % [p, base])
		check(n >= 3, "%s has its pieces (%d)" % [c, n])


func test_kits_pick_chapter2_pieces_joint_by_joint() -> void:
	var looks := _looks()
	var f := ArtFigure.humanoid(looks["zark"])
	check_eq(f._kit_twin("weapon_sword_t2", "weapon"), "weapon_sword_t2_ch2", "Zark's own sword")
	check_eq(f._kit_twin("head", "head"), "head_ch2", "Zark's own head")
	check(f._open_headgear(), "his crown leaves the curls showing")
	check_eq(f._humanoid_part("hair"), "humanoid/hair_curly", "curls under the crown")
	var g := ArtFigure.humanoid({"armor": "plate", "helm": "helm", "kit": {"headgear": "ch2"}})
	check_eq(g._kit_twin("gear_helm", "headgear"), "gear_helm_ch2", "a kit on one joint")
	check_eq(g._kit_twin("head", "head"), "head", "and not on the others")
	check(not g._open_headgear(), "a closed helm still flattens hair")
	var plain := ArtFigure.humanoid({"armor": "plate", "main": "sword"})
	check_eq(plain._kit_twin("weapon_sword", "weapon"), "weapon_sword", "no kit, no change")
	f.free()
	g.free()
	plain.free()


func test_creature_kits_ride_on_existing_rigs() -> void:
	for c: String in ArtFigure.CREATURE_KITS:
		var f := ArtFigure.creature(c, Color.GRAY)
		check_eq(f.rig_id, ArtFigure.CREATURE_KITS[c], "%s uses the %s skeleton" % [c, ArtFigure.CREATURE_KITS[c]])
		check_eq(f.creature_kit, c, "%s wears its own pieces" % c)
		check_eq(f._kit_twin(f.rig_id + "_head", "head"), c + "_head", "%s head" % c)
		f.free()
	var w := ArtFigure.creature("wolf", Color.GRAY)
	check_eq(w._kit_twin("wolf_head", "head"), "wolf_head", "a plain wolf stays a wolf")
	w.free()


func test_chapter2_looks_are_complete() -> void:
	var looks := _looks()
	check(looks.size() >= 8, "eight Chapter 2 looks")
	for k: String in looks:
		if k.begins_with("_"):
			continue
		var l: Dictionary = looks[k]
		if l.has("outfit"):
			check(not ArtFigure.load_skin(String(l["outfit"])).is_empty(), "%s's outfit is painted" % k)
		check(l.has("kit"), "%s wears Chapter 2's pieces" % k)
