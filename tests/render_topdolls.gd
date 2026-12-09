extends SceneTree
## Renders TopDoll in four directions for each class and a few townsfolk looks (needs a display).

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_environment("SHOT_DIR")
	if out == "":
		out = ProjectSettings.globalize_path("user://shots")
	var bg := ColorRect.new()
	bg.color = Color("#a3b86c")
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var looks: Array = []
	for cid in ["warrior", "paladin", "mage"]:
		var c := CharacterData.create("X", cid)
		looks.append(c.doll_appearance())
	looks.append({"skin": "#e8c39e", "hair": "#8a8a8a", "armor": "cloth", "body": "#5a6e8a", "trim": "#d0c080", "helm": "none"})
	looks.append({"skin": "#c99872", "hair": "#5a3a22", "armor": "leather", "body": "#7a5a3a", "helm": "straw"})
	looks.append({"skin": "#e8c39e", "hair": "#5a3a22", "armor": "cloth", "body": "#9a6a4a", "trim": "#a04a3a", "helm": "scarf"})
	var dirs := ["down", "left", "right", "up"]
	for i in looks.size():
		for j in dirs.size():
			var d := TopDoll.new(looks[i])
			d.facing = dirs[j]
			d.position = Vector2(80 + j * 90 + (i / 3) * 420, 130 + (i % 3) * 200)
			d.scale = Vector2(1.5, 1.5)
			d.moving = j == 1
			d.phase = 1.0
			root.add_child(d)
	for k in 4:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("topdolls.png"))
	print("saved topdolls")
	quit(0)
