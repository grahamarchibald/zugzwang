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


# ---------------------------------------------------------------- 0.66: Chapter 2's maps

const CH2_MAPS := ["ef_bridge", "ef_dom", "ef_guild", "ef_faces", "ef_cellars", "ew_toll", "ew_kiln", "ew_burned",
	"ew_grotto", "ab_road", "ab_gate", "ab_hall", "ab_pit", "ab_crater"]


func test_chapter2_screens_stand_on_their_own_board() -> void:
	var db := GameDB.get_db()
	for sid: String in CH2_MAPS:
		check(db.maps.has(sid), "%s is built" % sid)
		check_eq(WorldMapView.board_of(db.get_map(sid)), "ch2", "%s is on the Chapter 2 board" % sid)
	for sid: String in ["ef_quay", "ef_hall"]:
		check_eq(WorldMapView.board_of(db.get_map(sid)), "ch1", "%s stays on Chapter 1's board" % sid)
		check(db.get_map(sid).get("boards", {}).has("ch2"), "and is drawn on Chapter 2's too, to join them up")
	for sid: String in db.maps:
		if WorldMapView.board_of(db.maps[sid]) == "ch1":
			check(not CH2_MAPS.has(sid), "nothing of Chapter 2 on Chapter 1's board")


func test_every_chapter2_screen_is_reached_from_eisenfurt_quay() -> void:
	var db := GameDB.get_db()
	var seen := {"ef_quay": true}
	var todo := ["ef_quay"]
	while not todo.is_empty():
		var sid: String = todo.pop_back()
		for e: Dictionary in db.get_map(sid)["exits"]:
			if not seen.has(e["to"]):
				seen[e["to"]] = true
				todo.append(e["to"])
	for sid: String in CH2_MAPS:
		check(seen.has(sid), "%s can be walked to" % sid)


func test_the_bridge_opens_once_chapter1_is_done() -> void:
	var db := GameDB.get_db()
	var gate: Dictionary = {}
	for e: Dictionary in db.get_map("ef_quay")["exits"]:
		if e["to"] == "ef_bridge":
			gate = e
	check_eq(gate.get("requires", []), ["q_venn"], "the quay's bridge waits for Captain Venn's quest")
	check(String(gate.get("locked", "")).contains("Chapter 2"), "and the Watch says why")
	var c := Playtest.build("warrior", 10, "", "story", "auto", "normal")
	check(c.quests_done.has("q_venn"), "a level-10 playtest hero can cross")


func test_liesl_and_ruprecht_move_to_cathedral_square() -> void:
	var db := GameDB.get_db()
	for sid: String in ["mb_square", "ef_dom"]:
		for n: Dictionary in db.get_map(sid)["npcs"]:
			if ["tamsin", "rob"].has(n.get("speaker", "")):
				if sid == "mb_square":
					check_eq(n.get("unless", []), ["q_venn"], "%s leaves Mühlbach after Chapter 1" % n["speaker"])
				else:
					check_eq(n.get("requires", []), ["q_venn"], "%s waits in Eisenfurt after it" % n["speaker"])


func test_chapter2_foes_are_known_and_have_pages() -> void:
	var db := GameDB.get_db()
	var pages := {}
	for e: Dictionary in Bestiary.entries():
		pages[e["id"]] = e
	for eid: String in ["bridge_thief", "face_guard", "choir_cantor", "ash_hound", "coal_golem", "bell_gargoyle"]:
		check(db.enemies.has(eid), "%s is defined" % eid)
		check(pages.has(eid), "%s has a Bestiary page" % eid)
		var rig := String(db.enemies[eid].get("rig", ""))
		if rig != "":
			check(ArtFigure.CREATURE_KITS.has(rig), "%s wears its Chapter 2 creature kit" % eid)
	for sid: String in CH2_MAPS:
		for f: Dictionary in db.get_map(sid).get("foes", []):
			check(int(f["level"]) >= 10, "%s's foes start at level 10" % sid)


func test_chapter2_screens_have_music_and_battle_backdrops() -> void:
	var db := GameDB.get_db()
	for sid: String in CH2_MAPS:
		check(Music.MAPS.has(sid), "%s has a tune" % sid)
		var scene := String(db.get_map(sid).get("battle_scene", sid))
		if scene == "none":
			continue
		var s := Scenery.new()
		s.scene = scene
		check_eq(s.scene, scene, "%s fights in front of the %s painting" % [sid, scene])
		s.free()


func test_the_map_shows_the_chapter_you_are_in() -> void:
	var c := Playtest.build("warrior", 10, "", "story", "auto", "normal")
	var db := GameDB.get_db()
	var v := WorldMapView.new(c, "ef_dom")
	check_eq(v.board, "ch2", "in the cathedral square the map opens on Chapter 2")
	check_eq(v.boards_here(), ["ch1", "ch2"], "with Chapter 1 a click away")
	check(v.grid_of(db.get_map("ef_quay")) != null, "with the quay at its edge")
	check(v.grid_of(db.get_map("mb_square")) == null, "and Mühlbach off it")
	v.free()
	var fresh := CharacterData.create("Ana", CharacterData.WANDERER)
	fresh.visit("ef_quay")
	var w := WorldMapView.new(fresh, "ef_quay")
	check_eq(w.boards_here(), ["ch1"], "before the bridge, the quay shows only Chapter 1")
	w.free()
	var q := WorldMapView.new(c, "ef_quay")
	check_eq(q.boards_here(), ["ch1", "ch2"], "after it, both chapters")
	q.board = "ch1"
	check(q.grid_of(db.get_map("ef_bridge")) == null, "Chapter 1's board leaves the bridge off")
	q.free()


func test_each_board_draws_without_screens_from_the_other() -> void:
	var c := Playtest.build("warrior", 10, "", "story", "auto", "normal")
	for b: String in ["ch1", "ch2"]:
		var v := WorldMapView.new(c, "ef_quay")
		v.board = b
		var board: Control = WorldMapView.Board.new(v)
		board.size = Vector2(1140, 470)
		var shown := 0
		for sid: String in GameDB.get_db().maps:
			if v.screen_state(sid) != "":
				shown += 1
				var r: Rect2 = board.call("_card", GameDB.get_db().get_map(sid), board.call("_origin"))
				check(Rect2(Vector2.ZERO, board.size).encloses(r), "%s's card fits the %s board" % [sid, b])
		check(shown >= 3, "the %s board shows the screens you know (%d)" % [b, shown])
		board.free()
		v.free()
