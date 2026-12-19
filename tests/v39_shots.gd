extends SceneTree
## 0.39 check shots: the Journal Equipment tab with hero + 8 slots + bag grid, selected bag item, custom rich tooltip
## placed on screen, and a full 28-slot bag. Needs a display (xvfb-run). Output: SHOT_DIR or user://shots.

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


func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("saved ", n)


func _run() -> void:
	await process_frame
	var game: Node = root.get_node("Game")
	game.persist = false
	var c := Playtest.build("warrior", 5, "berserker", "story", "auto", "normal")
	c.inventory.clear()
	c.new_items.clear()
	c.bag_slots = 20
	c.equipped["main_hand"] = "bandit_cutlass"
	c.equipped["off_hand"] = "iron_shield"
	c.equipped["ranged"] = "shepherds_sling"
	c.equipped["head"] = "kupferknopf_cap"
	c.equipped["shoulder"] = ""
	c.equipped["chest"] = "golemstone_plate"
	c.equipped["back"] = "adventurers_cloak"
	c.equipped["trinket"] = "wolf_fang_charm"
	# Mixed bag: upgrades, downgrades, too-high-level (dimmed), stacks, junk, NEW marks.
	c.add_item("captains_mace", 1)
	c.add_item("wardens_greatblade", 1)
	c.add_item("bearded_axe", 1)
	c.add_item("knotted_club", 1)
	c.add_item("wooden_shield", 1)
	c.add_item("fishwife_shawl", 1)
	c.add_item("health_potion", 25)
	c.add_item("torn_pelt", 12)
	c.add_item("chipped_dice", 3)
	c.new_items.append_array(["captains_mace", "wardens_greatblade"])
	c.map_id = "mb_square"
	c.map_pos = Vector2(640, 720)
	game.character = c
	change_scene_to_file("res://scenes/world.tscn")
	await _frames(12)

	var world: Node = current_scene
	world._toggle_journal()
	await _frames(4)
	var j: Node = world._journal
	j._tabs.current_tab = 3   # Equipment
	await _frames(4)

	# 1. Gear worn, mixed bag, main_hand slot selected.
	var ev: Node = j.equipment_view
	(ev.slot_buttons["main_hand"] as Button).pressed.emit()
	await _frames(4)
	_shot("39_equipment")

	# 2. Bag item selected (shows comparison, Equip and Drop).
	var mace_btn: Button = null
	for btn: Button in ev.bag_buttons:
		if String(btn.get("item_id")) == "captains_mace":
			mace_btn = btn
			break
	if mace_btn != null:
		mace_btn.pressed.emit()
		await _frames(4)
	_shot("39_equipment_item")

	# 3. Custom rich tooltip placed on screen beside the hovered item.
	if mace_btn != null:
		var tip: Control = mace_btn._make_custom_tooltip(mace_btn.tooltip_text)
		if tip != null:
			j.add_child(tip)
			await _frames(2)
			var rect: Rect2 = mace_btn.get_global_rect()
			var vp: Vector2 = j.get_viewport_rect().size
			var tx: float = minf(rect.end.x + 12.0, vp.x - tip.size.x - 16.0)
			var ty: float = clampf(rect.position.y, 16.0, vp.y - tip.size.y - 16.0)
			tip.position = Vector2(tx, ty)
			await _frames(4)
			_shot("39_equipment_tooltip")
			tip.queue_free()
			await _frames(2)

	# 4. 28-slot bag, completely full, main_hand selected (Unequip & 2H blocked with reasons).
	c.bag_slots = 28
	while c.bag_free() > 0:
		c.add_item("knotted_club", 1)
	j.refresh()
	await _frames(4)
	ev = j.equipment_view
	(ev.slot_buttons["main_hand"] as Button).pressed.emit()
	await _frames(4)
	_shot("39_equipment_full")

	# 5. Real 1280x720 logical view: rebuild the Journal and check vertical fit.
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	await _frames(8)
	world._toggle_journal()
	await _frames(4)
	world._toggle_journal()
	await _frames(4)
	j = world._journal
	j._tabs.current_tab = 3   # Equipment
	await _frames(4)
	ev = j.equipment_view
	(ev.slot_buttons["main_hand"] as Button).pressed.emit()
	await _frames(6)
	var eq_scroll: ScrollContainer = j._tabs.get_node("Equipment")
	var needs_vscroll: bool = ev.get_combined_minimum_size().y > eq_scroll.size.y + 0.5
	print("39_equipment_720: visible_rect=%s tab_scroll=%s content_min=%s needs_vscroll=%s" % [
		str(root.get_visible_rect().size), str(eq_scroll.size), str(ev.get_combined_minimum_size()), str(needs_vscroll)])
	_shot("39_equipment_720")
	quit()
