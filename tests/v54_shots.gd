extends SceneTree
## 0.54 check shots: 54_bodies (each armour: the part figure, then the skinned body, at rest and in three clip poses),
## 54_battle (a fight with skinned bodies). Output: SHOT_DIR.

const LOOKS := [
	{"armor": "plate", "build": "m", "body": "#c8b88a", "trim": "#8a2a20", "skin": "#d8a07a", "hair": "#4a3020", "hair_style": "short", "main": "sword", "off": "shield"},
	{"armor": "leather", "build": "f", "body": "#6a4a30", "trim": "#3a5a2a", "skin": "#e8b896", "hair": "#2a1a10", "hair_style": "ponytail", "main": "dagger", "off": "dagger"},
	{"armor": "cloth", "build": "m", "body": "#3f5a8a", "trim": "#d4a83a", "skin": "#c99872", "hair": "#e6c66a", "hair_style": "long", "main": "staff", "off": "none"},
	{"armor": "homespun", "build": "f", "body": "#8a7a5a", "trim": "#5a3a2a", "skin": "#f0c8a8", "hair": "#a04a20", "hair_style": "braid", "main": "club", "off": "none"},
]
const POSES := [["", 0.0], ["slash", 0.17], ["cast_raise", 0.3], ["hit_heavy", 0.12]]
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


func _run() -> void:
	await process_frame
	var bg := ColorRect.new()
	bg.color = Color("#3a4a3a")
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var y := 170.0
	for look: Dictionary in LOOKS:
		var x := 60.0
		for skinned: bool in [false, true]:
			ArtFigure.skins_setting = skinned
			for p: Array in POSES:
				var f := ArtFigure.humanoid(look)
				f.position = Vector2(x, y)
				f.scale = Vector2.ONE * 1.25
				root.add_child(f)
				if String(p[0]) != "":
					f.pose_clip(AnimLib.clip_name(String(p[0]), f.family()), float(p[1]))
				x += 150.0
			x += 20.0
		y += 175.0
	await _frames(8)
	root.get_texture().get_image().save_png(out_dir.path_join("54_bodies.png"))
	print("saved 54_bodies")
	for ch: Node in root.get_children():
		if ch is ArtFigure:
			ch.queue_free()
	await _frames(2)
	# close-up: the plate knight and the leather rogue mid-swing and in a crouch, parts vs skinned
	var x := 170.0
	for look: Dictionary in [LOOKS[0], LOOKS[1]]:
		for skinned: bool in [false, true]:
			ArtFigure.skins_setting = skinned
			var f := ArtFigure.humanoid(look)
			f.position = Vector2(x, 690)
			f.scale = Vector2.ONE * 2.6
			root.add_child(f)
			f.pose_clip(AnimLib.clip_name("kick" if look == LOOKS[0] else "cleave", f.family()), 0.22)
			x += 310.0
	await _frames(8)
	root.get_texture().get_image().save_png(out_dir.path_join("54_closeup.png"))
	print("saved 54_closeup")
	quit()
