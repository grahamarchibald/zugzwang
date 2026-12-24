extends SceneTree
## Painted outfit sheets: each armour at rest and in four clip poses, then a close-up kick and slash. Output: SHOT_DIR
## (55_outfits.png, 55_closeup.png). Run it before and after cutting new sheets to compare.

const LOOKS := [
	{"armor": "homespun", "build": "m", "body": "#8a7a5a", "trim": "#5a3a2a", "skin": "#d8a07a", "hair": "#4a3020", "hair_style": "short", "main": "club", "off": "none"},
	{"armor": "cloak", "build": "m", "body": "#4a5a3a", "trim": "#7a2a2a", "skin": "#c99872", "hair": "#2a1a10", "hair_style": "short", "main": "sword", "off": "none"},
	{"armor": "cloth", "build": "m", "body": "#3f5a8a", "trim": "#d4a83a", "skin": "#f0c8a8", "hair": "#e6c66a", "hair_style": "long", "main": "staff", "off": "none"},
]
const POSES := [["", 0.0], ["walk", 0.25], ["slash", 0.17], ["kick", 0.22], ["cast_raise", 0.3], ["hit_heavy", 0.12]]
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


func _figure(look: Dictionary, pos: Vector2, sc: float, clip: String, t: float) -> ArtFigure:
	var f := ArtFigure.humanoid(look)
	f.position = pos
	f.scale = Vector2.ONE * sc
	root.add_child(f)
	if clip != "":
		f.pose_clip(AnimLib.clip_name(clip, f.family()), t)
	return f


func _run() -> void:
	await process_frame
	ArtFigure.skins_setting = true
	var bg := ColorRect.new()
	bg.color = Color("#3a4a3a")
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var y := 215.0
	for look: Dictionary in LOOKS:
		var x := 110.0
		for p: Array in POSES:
			_figure(look, Vector2(x, y), 1.45, String(p[0]), float(p[1]))
			x += 200.0
		y += 230.0
	await _frames(8)
	root.get_texture().get_image().save_png(out_dir.path_join("55_outfits.png"))
	print("saved 55_outfits ", ArtFigure.skin_set_for(LOOKS[0]), " ", ArtFigure.skin_set_for(LOOKS[2]))
	for ch: Node in root.get_children():
		if ch is ArtFigure:
			ch.queue_free()
	await _frames(2)
	var x := 180.0
	for i: int in 3:
		_figure(LOOKS[i], Vector2(x, 660), 2.7, "kick" if i != 1 else "slash", 0.22 if i != 1 else 0.17)
		x += 420.0
	await _frames(8)
	root.get_texture().get_image().save_png(out_dir.path_join("55_closeup.png"))
	print("saved 55_closeup")
	quit()
