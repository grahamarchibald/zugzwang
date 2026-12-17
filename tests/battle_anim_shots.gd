extends SceneTree
## Filmstrips of skills played in a real battle screen: each row is one skill (clip, dash, trail, projectile, impact),
## four frames from wind-up to impact. Needs a display (xvfb-run, see tests/anim_sheet.gd).
##
## ANIM_SKILLS = "skill,skill,..." used by the hero (a skill prefixed "e:" is used by the enemy on the hero).
## SHOT_CLASS / SHOT_SPEC / SHOT_LEVEL pick the hero (default mage, no spec, 10); SHOT_ENEMY the foe (default
## burrowkin_tunnelboss). SHOT_DIR = output folder; SHOT_NAME = file prefix (default anim_battle) → <name>_N.png.

const BATTLE := "res://scenes/battle.tscn"
const CROP := Rect2(250, 110, 780, 434)
const FRAME := Vector2(320, 178)

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _env(key: String, fallback: String) -> String:
	var v := OS.get_environment(key)
	return v if v != "" else fallback


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _grab() -> Image:
	var img := root.get_texture().get_image()
	var crop := img.get_region(Rect2i(CROP))
	crop.resize(int(FRAME.x), int(FRAME.y), Image.INTERPOLATE_BILINEAR)
	return crop


func _run() -> void:
	var game: Node = root.get_node("Game")
	game.persist = false
	var cid := _env("SHOT_CLASS", "mage")
	var lvl := int(_env("SHOT_LEVEL", "10"))
	var c := CharacterData.create("Aldric", cid)
	c.level = lvl
	c.auto_allocate()
	var spec_id := OS.get_environment("SHOT_SPEC")
	if spec_id != "" and c.choose_spec(spec_id):
		c.add_item(c.spec_def()["kit"])
		c.equip(c.spec_def()["kit"])
	game.character = c
	game.current_enemy_id = _env("SHOT_ENEMY", "burrowkin_tunnelboss")
	game.current_enemy_level = lvl
	game.current_quest_id = ""
	game.current_scene = "cave"
	change_scene_to_file(BATTLE)
	await _frames(6)
	var battle: Node = current_scene
	battle.speed = 1.0
	var guard := 0
	while not battle._waiting_input and guard < 2000:
		await process_frame
		guard += 1
	var p: Fighter = battle.player
	var e: Fighter = battle.enemy
	var skills: Array = Array(_env("ANIM_SKILLS", "strike,fireball,frostbolt,arcane_missiles").split(",", false))
	var rows: Array = []
	for raw: String in skills:
		var by_enemy := raw.begins_with("e:")
		var sid := raw.substr(2) if by_enemy else raw
		var actor: Fighter = e if by_enemy else p
		var foe: Fighter = p if by_enemy else e
		var skill := GameDB.get_db().get_skill(sid)
		var self_t := String(skill.get("target", "enemy")) == "self"
		var tgt: Fighter = actor if self_t else foe
		var evs: Array = [{"type": "use_skill", "actor": actor.id, "target": tgt.id, "skill": sid, "proc": "",
			"melee": "attack" in skill.get("tags", []) and not self_t, "text": "%s uses %s." % [actor.display_name, skill.get("name", sid)]}]
		if not self_t:
			evs.append({"type": "damage", "source": actor.id, "target": tgt.id, "amount": 18, "hp_loss": 18, "absorbed": 0,
				"kind": "physical", "crit": false, "blocked": false, "deflected": false, "dot": false, "status": "", "text": "hit"})
		var fig: ArtFigure = battle._sprites[actor.id]
		var look := AnimLib.for_skill(sid, skill, fig.weapon_kind(), fig.rig_id)
		var clip := AnimLib.clip(look["clip"])
		var hits: Array = clip.get("hits", [0.3])
		var first: float = float(hits[0]) if not hits.is_empty() else 0.3
		var proj_t := float(look["fx"].get("time", 0.0)) if look["fx"].has("proj") else 0.0
		var times: Array = [first * 0.55, first + proj_t * 0.5, first + proj_t + 0.06, first + proj_t + 0.22]
		var frames: Array = []
		var start := Time.get_ticks_msec()
		battle._play(evs)
		for tm: float in times:
			while (Time.get_ticks_msec() - start) / 1000.0 < tm:
				await process_frame
			frames.append(_grab())
		rows.append([raw + "  (" + String(look["clip"]) + ", " + String(look["fx"]["name"]) + ")", frames])
		await _frames(50)
		battle._update_all()
	var per := 4
	var sheet := 0
	var name := _env("SHOT_NAME", "anim_battle")
	var i := 0
	while i < rows.size():
		var img := Image.create(int(FRAME.x) * 4, int(FRAME.y + 16) * per, false, Image.FORMAT_RGBA8)
		img.fill(Color("#1c1814"))
		for r in per:
			if i + r >= rows.size():
				break
			var row: Array = rows[i + r]
			for f in (row[1] as Array).size():
				img.blit_rect(row[1][f], Rect2i(0, 0, int(FRAME.x), int(FRAME.y)), Vector2i(int(FRAME.x) * f, int(FRAME.y + 16) * r + 16))
			print("row %d: %s" % [i + r, row[0]])
		var path := out_dir.path_join("%s_%d.png" % [name, sheet])
		img.save_png(path)
		print("saved ", path)
		sheet += 1
		i += per
	quit()
