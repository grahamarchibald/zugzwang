extends TestCase
## Battle animation data (data/anims.json) and the clip player (ArtFigure.play_clip / pose_clip).

const CHANNELS := ["x", "y", "lean", "flip", "aim"]
const EASES := ["smooth", "in", "out", "lin"]


func _all_skills() -> Dictionary:
	var db := GameDB.get_db()
	var out := {}
	for sid: String in JSON.parse_string(FileAccess.get_file_as_string("res://data/skills.json")):
		out[sid] = db.get_skill(sid)
	var specs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/specs.json"))
	for sid: String in specs["skills"]:
		out[sid] = db.get_skill(sid)
	return out


func _joint_names() -> Dictionary:
	var out := {}
	for rig: Dictionary in ArtFigure.data()["rigs"].values():
		for j: Dictionary in rig.get("joints", []):
			out[j["name"]] = true
	return out


func _check_fx(fx: Dictionary, where: String) -> void:
	var styles := {"proj": BattleFx.PROJ_SHAPES, "beam": BattleFx.BEAM_STYLES, "sky": BattleFx.SKY_STYLES,
		"ground": BattleFx.GROUND_STYLES, "ground_at_actor": BattleFx.GROUND_STYLES, "self": BattleFx.SELF_STYLES,
		"impact": BattleFx.IMPACT_STYLES}
	for key: String in styles:
		if fx.has(key):
			check(String(fx[key]) in styles[key], "%s: %s %s is not a known style" % [where, key, fx[key]])
	if fx.has("melee"):
		check(String(fx["melee"]) == "auto" or String(fx["melee"]) in BattleFx.IMPACT_STYLES, "%s: melee %s" % [where, fx["melee"]])
	for key: String in ["color", "core", "flash"]:
		if fx.has(key):
			check(String(fx[key]).begins_with("#"), "%s: %s should be a #colour" % [where, key])


func test_clips_are_well_formed() -> void:
	var joints := _joint_names()
	var clips: Dictionary = AnimLib.data()["clips"]
	check(clips.size() >= 30, "a full set of clips")
	for name: String in clips:
		var c: Dictionary = clips[name]
		var length := float(c.get("len", 0.0))
		check(length > 0.0 and length < 2.0, name + ": length")
		var last := 0.0
		for k: Dictionary in c.get("keys", []):
			var t := float(k.get("t", -1.0))
			check(t > last - 0.0001 and t <= length + 0.0001, "%s: key at %s out of order or past the end" % [name, t])
			last = t
			check(String(k.get("ease", "smooth")) in EASES, "%s: ease %s" % [name, k.get("ease")])
			for ch: String in k:
				if ch in ["t", "ease"]:
					continue
				check(ch in CHANNELS or joints.has(ch), "%s: unknown channel %s" % [name, ch])
		for h: Variant in c.get("hits", []):
			check(float(h) > 0.0 and float(h) < length, "%s: hit at %s inside the clip" % [name, h])
		var tr: Array = c.get("trail", [])
		check(tr.is_empty() or (tr.size() == 2 and float(tr[0]) < float(tr[1]) and float(tr[1]) <= length), name + ": trail window")
	for kind: String in AnimLib.REACTIONS:
		check(clips.has(kind), "reaction clip " + kind)


func test_families_cover_every_weapon_and_rig() -> void:
	var d := AnimLib.data()
	for part: String in ArtFigure.data()["parts"]:
		if part.begins_with("humanoid/weapon_") and not RegEx.create_from_string("_t\\d$").search(part):
			var kind := part.trim_prefix("humanoid/weapon_")
			check(d["weapons"].has(kind), "weapon %s has an animation family" % kind)
	for fam: String in d["families"]:
		for role: String in ["@attack", "@heavy", "@multi", "@stab", "@cast"]:
			var clip := AnimLib.clip_name(role, fam)
			check(d["clips"].has(clip), "%s %s → %s exists" % [fam, role, clip])
	check_eq(AnimLib.family("", "wolf"), "quad", "wolves are four-legged")
	check_eq(AnimLib.family("pick", "burrowkin"), "blunt", "a burrowkin swings its pick")


func test_every_skill_has_a_clip_and_an_effect() -> void:
	var clips: Dictionary = AnimLib.data()["clips"]
	var presets: Dictionary = AnimLib.data()["fx"]
	var skills := _all_skills()
	for sid: String in skills:
		for wr: Array in [["sword", "humanoid"], ["staff", "humanoid"], ["bow", "humanoid"], ["", "wolf"], ["pick", "burrowkin"]]:
			var look := AnimLib.for_skill(sid, skills[sid], wr[0], wr[1])
			check(clips.has(look["clip"]), "%s with %s: clip %s" % [sid, wr, look["clip"]])
			check(presets.has(look["fx"]["name"]), "%s: effect %s" % [sid, look["fx"]["name"]])
			check(int(look["count"]) >= 1, sid + ": count")
	for sid: String in AnimLib.data()["skills"]:
		check(skills.has(sid), "anims.json names a real skill: " + sid)
		var entry: Dictionary = AnimLib.data()["skills"][sid]
		if entry.has("fx"):
			check(presets.has(entry["fx"]), "%s: effect %s exists" % [sid, entry["fx"]])
		if entry.has("anim") and not String(entry["anim"]).begins_with("@"):
			check(clips.has(entry["anim"]) or clips.has(String(entry["anim"]) + "@quad"), "%s: clip %s exists" % [sid, entry["anim"]])


func test_every_class_and_spec_skill_is_mapped_by_hand() -> void:
	# Player skills deserve a chosen clip and effect, not the defaults.
	var mapped: Dictionary = AnimLib.data()["skills"]
	var db := GameDB.get_db()
	var player := {}
	for cid: String in ["warrior", "paladin", "mage", "wanderer"]:
		for s: Dictionary in db.get_class_def(cid).get("skills", []):
			player[s["id"]] = true
	var specs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/specs.json"))
	for sid: String in specs["skills"]:
		player[sid] = true
	for sid: String in player:
		check(mapped.has(sid), "anims.json maps player skill " + sid)


func test_effect_presets_and_dots_are_valid() -> void:
	var presets: Dictionary = AnimLib.data()["fx"]
	for name: String in presets:
		_check_fx(presets[name], "fx " + name)
	var statuses := GameDB.get_db()
	for sid: String in AnimLib.data()["dots"]:
		check(not statuses.get_status(sid).is_empty(), "dot effect for a real status: " + sid)
		check(String(AnimLib.dot_fx(sid)["impact"]) in BattleFx.IMPACT_STYLES, sid + ": impact style")


func test_roles_resolve_by_weapon() -> void:
	var skills := _all_skills()
	check_eq(AnimLib.for_skill("strike", skills["strike"], "sword", "humanoid")["clip"], "slash", "a sword slashes")
	check_eq(AnimLib.for_skill("strike", skills["strike"], "dagger", "humanoid")["clip"], "thrust", "a dagger stabs")
	var bow := AnimLib.for_skill("strike", skills["strike"], "bow", "humanoid")
	check_eq(bow["clip"], "shoot", "a bow shoots")
	check_eq(bow["fx"]["name"], "arrow", "and its strike flies as an arrow")
	check_eq(AnimLib.for_skill("strike", skills["strike"], "", "wolf")["clip"], "bite@quad", "a wolf bites")
	check_eq(AnimLib.for_skill("howl", skills["howl"], "", "wolf")["clip"], "howl@quad", "a wolf howls")
	check_eq(AnimLib.for_skill("fireball", skills["fireball"], "staff", "humanoid")["clip"], "cast_push", "a staff casts")
	check_eq(AnimLib.for_skill("fireball", skills["fireball"], "wand", "humanoid")["clip"], "point", "a wand points")
	check_eq(AnimLib.for_skill("arcane_missiles", skills["arcane_missiles"], "staff", "humanoid")["count"], 3, "three missiles")


func test_pose_clip_moves_and_returns_to_rest() -> void:
	var fig := ArtFigure.humanoid({"armor": "plate", "main": "sword", "off": "shield"})
	fig._build()
	var arm := fig.joint("front_upper")
	var rest := arm.rotation
	fig.pose_clip("slash", 0.17)
	check(absf(arm.rotation - rest) > deg_to_rad(90.0), "the wind-up raises the sword arm")
	fig.pose_clip("slash", float(AnimLib.clip("slash")["len"]))
	check_near(arm.rotation, rest, 0.001, "back at rest when the clip ends")
	# Aim: at the thrust's hit the sword points forward (+x), whatever its rest angle in the hand.
	fig.pose_clip("thrust", 0.26)
	var w := fig.joint("weapon")
	var xf := w.get_relative_transform_to_parent(fig)
	var tip_dir := (xf * ArtFigure._far_point(ArtFigure.part_box("humanoid/weapon_sword")) - xf.origin).normalized()
	check(tip_dir.x > 0.95, "the thrust points the blade at the enemy (dir %s)" % tip_dir)
	fig.free()


func test_hold_clips_stay_until_released() -> void:
	var fig := ArtFigure.humanoid({"armor": "cloth", "main": "staff"})
	fig._build()
	var arm := fig.joint("front_upper")
	var rest := arm.rotation
	var info := fig.play_clip("charge", 1.0)
	check(float(info["len"]) > 0.0, "charge plays")
	fig._step_clip(1.0)
	fig._step_clip(0.1)
	check(absf(arm.rotation - rest) > deg_to_rad(60.0), "the charge pose holds after the clip ends")
	check(not fig.is_playing(), "nothing plays while only holding")
	var hit := fig.play_clip("hit", 2.0)
	check_near(float(hit["len"]), float(AnimLib.clip("hit")["len"]) / 2.0, 0.001, "speed scales the timing")
	fig.free()


func test_effects_run_their_course() -> void:
	var layer := Node2D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(layer)
	var proj := BattleFx.projectile(layer, Vector2.ZERO, Vector2(300, 0), "orb", AnimLib.fx("fire_bolt"), 1.0, 1.0)
	var got := [false]
	proj.arrived.connect(func() -> void: got[0] = true)
	proj.advance(0.5)
	check(got[0], "a projectile arrives")
	for style: String in BattleFx.IMPACT_STYLES:
		var n := BattleFx.impact(layer, Vector2(10, 10), style, {"color": "#ffffff"}, 1.0, 1.0)
		n.advance(0.05)
		check(n.t > 0.0, "impact " + style + " runs")
	layer.queue_free()


func test_gear_tiers_pick_finer_parts() -> void:
	check_eq(ArtFigure.gear_tier({"level": 1, "rarity": "common"}), 0, "starting gear is plain")
	check_eq(ArtFigure.gear_tier({"level": 5, "rarity": "common"}), 1, "level 4+ is trimmed")
	check_eq(ArtFigure.gear_tier({"level": 2, "rarity": "rare"}), 1, "a rare is trimmed")
	check_eq(ArtFigure.gear_tier({"level": 3, "rarity": "epic"}), 2, "an epic is ornate")
	check_eq(ArtFigure._tiered("humanoid/torso_plate", 2), "humanoid/torso_plate_t2", "ornate surcoat drawn")
	check_eq(ArtFigure._tiered("humanoid/thigh_cloth", 2), "humanoid/thigh_cloth", "falls back to the plain part")
	check_eq(ArtFigure._tiered("humanoid/hand_leather", 2), "humanoid/hand_leather_t1", "falls back one tier")
	var plain := ArtFigure.humanoid({"armor": "plate", "tier": 0})
	var fine := ArtFigure.humanoid({"armor": "plate", "tier": 2})
	check_eq(plain._humanoid_part("cape"), "humanoid/cape_plate", "plain mail asks for a cape that is not drawn")
	check(not ArtFigure.data()["parts"].has(plain._humanoid_part("cape")), "so a mail shirt has no cape")
	check(ArtFigure.data()["parts"].has(fine._humanoid_part("cape")), "ornate plate has a cape")
	plain.free()
	fine.free()
	var c := CharacterData.create("Test", "warrior")
	check_eq(int(c.doll_appearance().get("tier", 0)), 0, "starting clothes are plain")
	c.level = 10
	c.add_item("wreckers_coat")
	c.equip("wreckers_coat")
	check_eq(int(c.doll_appearance()["tier"]), 2, "the epic coat is ornate")
	var foe := Fighter.from_enemy(JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))["cinder_magus"], 7, "cinder_magus")
	check_eq(int(foe.appearance["tier"]), 1, "a level-7 foe wears trimmed gear")


func test_painted_set_dresses_the_rig() -> void:
	var ps := ArtFigure.painted_set("paladin")
	check(not ps.is_empty(), "the painted paladin set loads")
	for role: String in (ps["parts"] as Dictionary):
		check(ResourceLoader.exists(String(ps["parts"][role]["png"])), "painted %s has its picture" % role)
	var fig := ArtFigure.humanoid({"armor": "plate", "painted": "paladin"})
	fig._build()
	var painted := 0
	for it: Dictionary in fig._items:
		var part := String(it["part"])
		check(not part.begins_with("humanoid/hair"), "painted set hides the drawn hair")
		if part.begins_with("painted:"):
			painted += 1
	check(painted >= 12, "most of the figure is painted (%d parts)" % painted)
	fig.free()
	check(ArtFigure.painted_set("no_such_set").is_empty(), "an unknown set is ignored")


func test_paint_templates_match_drawn_parts() -> void:
	var dir := DirAccess.open("res://art/painted/templates")
	check(dir != null, "template folder exists")
	if dir == null:
		return
	var sheets := 0
	for f: String in dir.get_files():
		if not f.ends_with(".json"):
			continue
		sheets += 1
		var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/painted/templates/" + f))
		for part: String in (t["parts"] as Dictionary):
			var p: Dictionary = t["parts"][part]
			check(ArtFigure.data()["parts"].has("humanoid/" + part), "%s: %s is a drawn part" % [f, part])
			for alias: String in p.get("also", []):
				check(ArtFigure.data()["parts"].has("humanoid/" + alias), "%s stands in for a drawn part" % alias)
			var b: Array = p["tbox"]
			var sd: Array = p["seed"]
			check(sd[0] >= b[0] and sd[0] < b[2] and sd[1] >= b[1] and sd[1] < b[3], "%s seed lies in its outline" % part)
	check(sheets >= 12, "phase-1 sheets: %d" % sheets)
	check(not ArtFigure._library().is_empty(), "the painted part library is cut")
	check_eq(ArtFigure.library_twin("humanoid/torso_plate_t1"), "torso_plate_t1", "a painted twin replaces its part")
	check_eq(ArtFigure.library_twin("humanoid/torso_plate_t2"), "torso_plate_t1", "ornate gear borrows the painted finish")
	check_eq(ArtFigure.library_twin("humanoid/torso_cloak"), "torso_cloak", "the cloak wears the homespun pieces")
	check_eq(ArtFigure.library_twin("humanoid/weapon_sword"), "", "weapons stay drawn for now")
	for part: String in ArtFigure._library():
		var e: Dictionary = ArtFigure._library()[part]
		check(ArtFigure.data()["parts"].has("humanoid/" + part), "painted %s replaces a drawn part" % part)
		if e.has("png"):
			check(ResourceLoader.exists(String(e["png"])), "%s picture exists" % part)
		for k: String in (e.get("layers", {}) as Dictionary):
			check(ResourceLoader.exists(String(e["layers"][k])), "%s %s layer exists" % [part, k])
	var fig := ArtFigure.humanoid({"armor": "leather", "tier": 1, "hair_style": "long", "beard": "full", "helm": "none"})
	var was := ArtFigure.use_library
	ArtFigure.use_library = true
	fig._build()
	var painted := 0
	for it: Dictionary in fig._items:
		if String(it["part"]).begins_with("painted:lib/"):
			painted += 1
	check(painted >= 14, "a leather hero is painted head to toe but the weapon (%d parts)" % painted)
	check(not fig._painted_layers("painted:lib/hair_long").is_empty(), "painted hair takes the hair colour")
	ArtFigure.use_library = was
	fig.free()
