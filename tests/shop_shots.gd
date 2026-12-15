extends SceneTree
## Screenshots of the Mühlbach shops (needs a display; e.g. xvfb-run): the smith by the gate, her stock, haggling
## and the sell tab. Output dir: SHOT_DIR env or user://shots.

const WORLD := "res://scenes/world.tscn"

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await _frames(6)
	root.get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)


func _run() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	game.persist = false
	var c := CharacterData.create("Aldric", "warrior")
	c.level = 7
	c.auto_allocate()
	c.credits = 340
	for id in ["ironbark_blade", "iron_shield", "golemstone_plate"]:
		c.add_item(id)
		c.equip(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	c.gain_item("bandit_cutlass", rng)
	c.gain_item("captains_mace", rng)
	c.add_item("wooden_shield")
	c.appearance = {"skin": "#c99872", "hair": "#a0622c"}
	game.character = c
	c.map_id = "mb_road"
	c.map_pos = Vector2(420, 720)
	game.arrived = false
	change_scene_to_file(WORLD)
	await _frames(12)
	var world: Node = current_scene
	await _shot("s1_smith")
	world._open_shop("smith")
	await _frames(4)
	await _shot("s2_shop")
	var shop: ShopPanel = null
	for ch in world._ui.get_children():
		if ch is ShopPanel:
			shop = ch
	var offer: Dictionary = Loot.stock(c, "smith").filter(func(o): return not o["special"])[2]
	shop._haggle(offer)
	await _shot("s3_haggle")
	for ch in shop.get_children():
		if ch is PopupPanel:
			ch.hide()
	shop._tab = "sell"
	shop.refresh()
	await _shot("s4_sell")
	quit(0)
