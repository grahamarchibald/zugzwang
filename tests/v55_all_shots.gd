extends SceneTree
## Every painted outfit sheet on a figure, at rest, mid-slash and mid-kick: columns are outfits, rows poses.
## BUILD=m|f picks the build. Output: SHOT_DIR/55_all_<build>_<page>.png.

const OUTFITS := [["homespun", 0], ["cloak", 0], ["cloth", 0], ["cloth", 1], ["cloth", 2], ["leather", 0],
	["leather", 1], ["leather", 2], ["plate", 0], ["plate", 1], ["plate", 2]]
const COLOURS := {"homespun": ["#8a7a5a", "#5a3a2a"], "cloak": ["#4a5a3a", "#7a2a2a"], "cloth": ["#3f5a8a", "#d4a83a"],
	"leather": ["#6a4a30", "#3a5a2a"], "plate": ["#9aa0a8", "#8a2a20"]}
const WEAPON := {"homespun": "club", "cloak": "sword", "cloth": "staff", "leather": "dagger", "plate": "sword"}
const POSES := [["", 0.0], ["slash", 0.17], ["kick", 0.22]]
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
	ArtFigure.skins_setting = true
	var build := OS.get_environment("BUILD") if OS.get_environment("BUILD") != "" else "m"
	var bg := ColorRect.new()
	bg.color = Color("#3a4a3a")
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	for page: int in 2:
		var group: Array = OUTFITS.slice(page * 6, page * 6 + 6)
		var x := 110.0
		for o: Array in group:
			var armor := String(o[0])
			var look := {"armor": armor, "tier": int(o[1]), "build": build, "body": COLOURS[armor][0],
				"trim": COLOURS[armor][1], "skin": "#d8a07a", "hair": "#4a3020",
				"hair_style": "short" if build == "m" else "braid", "main": WEAPON[armor], "off": "none"}
			var y := 215.0
			for p: Array in POSES:
				var f := ArtFigure.humanoid(look)
				f.position = Vector2(x, y)
				f.scale = Vector2.ONE * 1.12
				root.add_child(f)
				if String(p[0]) != "":
					f.pose_clip(AnimLib.clip_name(String(p[0]), f.family()), float(p[1]))
				y += 236.0
			var l := Label.new()
			l.text = ArtFigure.skin_set_for(look)
			l.position = Vector2(x - 70, 4)
			root.add_child(l)
			x += 210.0
		await _frames(8)
		root.get_texture().get_image().save_png(out_dir.path_join("55_all_%s_%d.png" % [build, page]))
		for ch: Node in root.get_children():
			if ch is ArtFigure or ch is Label:
				ch.queue_free()
		await _frames(2)
	print("saved 55_all_", build)
	quit()
