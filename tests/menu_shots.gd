extends SceneTree
## Screenshot of the title screen's character list (needs a display; e.g. xvfb-run): two saved heroes and an empty
## slot, kept in a separate folder so real saves are never touched. Output dir: SHOT_DIR env or user://shots.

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


func _run() -> void:
	await process_frame
	root.get_node("Game").persist = false
	SaveSystem.slot_dir = "user://shot_slots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SaveSystem.slot_dir))
	for s in range(1, SaveSystem.SLOTS + 1):
		SaveSystem.delete_save(SaveSystem.slot_path(s))
	var a := CharacterData.create("Aldric", "warrior")
	a.level = 6
	a.map_id = "mb_quay"
	for id in ["ironbark_blade", "iron_shield", "golemstone_plate"]:
		a.add_item(id)
		a.equip(id)
	a.appearance = {"skin": "#c99872", "hair": "#a0622c"}
	SaveSystem.save(a, SaveSystem.slot_path(1))
	var b := CharacterData.create("Hilde", "mage")
	b.level = 3
	b.map_id = "abbey_yard"
	b.appearance = {"build": "f", "hair_style": "braid", "hair": "#d8b468", "skin": "#e8c39e"}
	SaveSystem.save(b, SaveSystem.slot_path(3))
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(10)
	root.get_texture().get_image().save_png(out_dir.path_join("26_characters.png"))
	print("saved 26_characters")
	for s in range(1, SaveSystem.SLOTS + 1):
		SaveSystem.delete_save(SaveSystem.slot_path(s))
	quit(0)
