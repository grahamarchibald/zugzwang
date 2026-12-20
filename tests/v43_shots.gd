extends SceneTree
## 0.43 check shots:
##   43_item_skill     Equipment screen showing item details, comparison and tooltip with "Grants: <name>"
##   43_action_bar     1280x720 battle action bar in the 19-button worst case, hotkeys included
##   43_saved_builds   Journal Talents screen showing Saved Builds with filled and empty slots
##   43_refused_load   Saved Builds screen showing a plain-English refused load banner
## Needs a display. Output: SHOT_DIR or user://shots.

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i: int in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await _frames(8)
	var path := out_dir.path_join(shot_name + ".png")
	root.get_texture().get_image().save_png(path)
	print("saved ", path)


func _shot_item_skill() -> void:
	var game: Node = root.get_node("Game")
	var c := Playtest.build("warrior", 8, "shieldwall", "story", "auto", "normal")
	c.inventory.clear()
	c.new_items.clear()
	c.equipped["main_hand"] = "ironbark_blade"
	c.equipped["off_hand"] = "lindwurm_scale"
	c.equipped["ranged"] = "storm_crossbow"
	c.add_item("wardens_greatblade", 1)
	c.add_item("captains_mace", 1)
	c.add_item("wild_hunt_bow", 1)
	c.add_item("health_potion", 5)
	c.new_items.append("wardens_greatblade")
	game.character = c
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(10)

	var world: Node = current_scene
	world._toggle_journal()
	await _frames(4)
	var j: Node = world._journal
	j._tabs.current_tab = 3   # Equipment
	await _frames(4)
	var ev: Node = j.equipment_view
	var blade_btn: Button = null
	for btn: Button in ev.bag_buttons:
		if String(btn.get("item_id")) == "wardens_greatblade":
			blade_btn = btn
			break
	if blade_btn != null:
		blade_btn.pressed.emit()
		await _frames(4)
		var tip: Control = blade_btn._make_custom_tooltip(blade_btn.tooltip_text)
		if tip != null:
			j.add_child(tip)
			await _frames(2)
			var rect: Rect2 = blade_btn.get_global_rect()
			var vp: Vector2 = j.get_viewport_rect().size
			tip.position = Vector2(maxf(24.0, rect.position.x - tip.size.x - 14.0),
				clampf(rect.position.y - 8.0, 16.0, vp.y - tip.size.y - 16.0))
			await _frames(4)
	await _shot("43_item_skill")


func _shot_action_bar_worst_case() -> void:
	var game: Node = root.get_node("Game")
	var c := CharacterData.create("Sibylle", "mage")
	c.level = 10
	c.auto_allocate()
	c.choose_spec("frost")
	c.add_item("holle_snowglass", 1)
	c.equip("holle_snowglass")
	for nid: String in ["m_frost_barrier", "m_fireball", "m_fire_blast", "m_counterspell",
			"m_ice_block", "m_evocation", "m_arcane_missiles"]:
		c.learn_talent(nid)
	c.pick_spec_option(6, "fr_frozen_orb")
	c.pick_spec_option(8, "fr_glacial")
	c.pick_spec_option(10, String(GameDB.get_db().get_spec("frost")["rows"][2]["options"][0]["id"]))
	c.add_item("wardens_staff", 1)
	c.add_item("irrlicht_wand", 1)
	c.equip("wardens_staff")
	c.equip("irrlicht_wand")
	c.restore()
	game.character = c
	game.duel = {}
	game.dungeon = {}
	game.current_adds = []
	game.current_enemy_id = "grave_warden"
	game.current_enemy_level = 8
	game.current_quest_id = ""
	game.current_scene = "gp_hold"
	change_scene_to_file("res://scenes/battle.tscn")
	await _frames(18)
	var battle: Node = current_scene
	battle._show_skill_info("grabeshauch")
	await _shot("43_action_bar")


func _shot_saved_builds_and_refused_load() -> void:
	var game: Node = root.get_node("Game")
	var c := CharacterData.create("Alaric", "mage")
	c.level = 8
	c.credits = 320
	c.choose_spec("frost")
	c.add_item("holle_snowglass", 1)
	c.add_item("magus_staff", 1)
	c.add_item("acolyte_wand", 1)
	c.add_item("irrlicht_wand", 1)
	c.equip("holle_snowglass")
	c.equip("magus_staff")
	c.equip("irrlicht_wand")
	c.auto_allocate()
	c.learn_talent("m_frost_barrier")
	c.learn_talent("m_counterspell")
	c.learn_talent("m_ice_block")
	c.learn_talent("m_winters_chill")
	c.learn_talent("m_cold_snap")
	c.pick_spec_option(6, "fr_frozen_orb")
	c.pick_spec_option(8, "fr_glacial")
	c.save_build(0)   # Slot 1: Frost-Arcane (filled)

	# Switch spec to Hearthfire and save Slot 2 (filled), leaving Slot 3 empty.
	c.pay_talent_reset()
	c.choose_spec("hearthfire")
	c.add_item("ember_brazier", 1)
	c.equip("ember_brazier")
	c.equip("acolyte_wand")
	c.learn_talent("m_fireball")
	c.learn_talent("m_fire_blast")
	c.learn_talent("m_ignite")
	c.learn_talent("m_ignite")
	c.learn_talent("m_critical_mass")
	c.pick_spec_option(6, "hf_ignite")
	c.pick_spec_option(8, "hf_living_ember")
	c.save_build(1, "Cinder Pyre")   # Slot 2: Cinder Pyre (filled); Slot 3 stays empty.

	c.map_id = "mb_square"
	c.map_pos = Vector2(640, 720)
	game.character = c
	game.dungeon = {}
	game.duel = {}
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(10)

	var world: Node = current_scene
	world._toggle_journal()
	await _frames(4)
	var j: Node = world._journal
	j._tabs.current_tab = 2   # Talents (with Saved Builds panel)
	await _frames(4)
	await _shot("43_saved_builds")

	# Click Load on Slot 1 ("Frost-Arcane", saved for Holle's Frost while hero is now Hearthfire) -> refused load!
	var load_btn: Button = j.find_child("LoadBuild1", true, false) as Button
	if load_btn != null:
		load_btn.pressed.emit()
		await _frames(4)
	await _shot("43_refused_load")


func _run() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	game.persist = false
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	await _frames(6)
	await _shot_item_skill()
	await _shot_action_bar_worst_case()
	await _shot_saved_builds_and_refused_load()
	quit()
