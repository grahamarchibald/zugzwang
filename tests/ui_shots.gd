extends SceneTree
## Screenshots of the character & talents screen (T) and the map (Area and Region tabs, M).
## Needs a display (e.g. xvfb-run). Output dir: SHOT_DIR env or user://shots. SHOT_CLASS (default paladin).

const WORLD := "res://scenes/world.tscn"

var out_dir := ""
var game: Node


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _shot(shot_name: String) -> void:
	await _frames(6)
	root.get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)
	await _frames(2)


func _run() -> void:
	await process_frame
	game = root.get_node("Game")
	game.persist = false
	var cid := OS.get_environment("SHOT_CLASS") if OS.get_environment("SHOT_CLASS") != "" else "paladin"
	var c := CharacterData.create("Aldric", cid)
	c.level = 6
	c.auto_allocate()
	# Mid-chapter kit rather than the homespun starting clothes.
	var kit: Dictionary = {"warrior": ["golemstone_plate", "ironbark_blade", "iron_shield"],
		"paladin": ["golemstone_plate", "captains_mace", "iron_shield"], "mage": ["acolyte_robe", "magus_staff", "bog_orb"]}
	for item_id: String in kit.get(cid, []):
		c.add_item(item_id)
		c.equip(item_id)
	c.appearance = {"skin": "#c99872", "hair": "#a0622c"}
	# Spend a few talent points so the tree shows learned, partial and open nodes.
	for i in 3:
		for t in c.talent_tree().get("nodes", []):
			if c.can_learn_talent(t["id"])["ok"]:
				c.learn_talent(t["id"])
				break
	var spec_id := OS.get_environment("SHOT_SPEC")   # e.g. donar: level 10, that spec, its kit and the first two rows
	if spec_id != "" and c.choose_spec(spec_id):
		c.level = 10
		c.auto_allocate()
		c.add_item(c.spec_def()["kit"])
		c.equip(c.spec_def()["kit"])
		for r in c.spec_rows().slice(0, 2):
			c.pick_spec_option(r["level"], r["options"][0]["id"])
	game.character = c
	c.map_id = "mb_square"
	c.map_pos = Vector2(600, 730)
	game.arrived = false
	change_scene_to_file(WORLD)
	await _frames(12)
	var world: Node = current_scene

	await _key(KEY_T)
	if world._sheet == null:
		push_error("T did not open the character sheet")
	await _shot("20_character_sheet")
	await _key(KEY_T)
	if world._sheet != null:
		push_error("T did not close the character sheet")

	await _key(KEY_M)
	if world._mapview == null:
		push_error("M did not open the map")
	await _shot("21_map")
	await _key(KEY_ESCAPE)
	if world._mapview != null:
		push_error("Esc did not close the map")

	# In battle, T opens the same screen, view only.
	game.current_enemy_id = "grey_wolf"
	game.current_enemy_level = c.level
	game.current_quest_id = ""
	game.current_scene = "lw_path"
	change_scene_to_file("res://scenes/battle.tscn")
	await _frames(30)
	var battle: Node = current_scene
	await _key(KEY_T)
	if not battle._spellbook is CharacterSheet:
		push_error("T did not open the sheet in battle")
	await _shot("23_battle_sheet")
	await _key(KEY_T)
	if battle._spellbook != null:
		push_error("T did not close the sheet in battle")
	quit()
