extends SceneTree
## Close-ups of the back slot (cloaks) and the head and shoulder slots (0.36): drawn figures (top row) and the painted
## part library (bottom row), standing and mid-swing. Needs a display (xvfb-run). SHOT_DIR = output folder.

const LOOKS := [
	{"armor": "homespun", "body": "#cdbf9e", "trim": "#d0c080", "helm": "none", "main": "sword", "off": "none",
		"cape": "cloak", "cape_color": "#5a6b4a", "pauldron": "none"},
	{"armor": "plate", "tier": 1, "body": "#c8ccd4", "trim": "#e0b85a", "helm": "crown_helm", "main": "mace", "off": "shield",
		"off_color": "#7a5530", "cape": "cloak", "cape_color": "#c8a040", "pauldron": "plate", "pauldron_tier": 1},
	{"armor": "cloth", "tier": 1, "body": "#2e3f8a", "trim": "#c0d0ff", "helm": "hat", "main": "staff", "off": "none",
		"cape": "cloak", "cape_tier": 2, "cape_color": "#2a2a30", "pauldron": "cloth"},
	{"armor": "leather", "tier": 1, "body": "#6a4a30", "trim": "#a08040", "helm": "helm", "main": "sword", "off": "none",
		"cape": "none", "pauldron": "leather", "pauldron_tier": 1},
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_environment("SHOT_DIR")
	if out == "":
		out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	var bg := ColorRect.new()
	bg.color = Color("#2a241c")
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var figs: Array = []
	for row in 2:
		ArtFigure.use_library = row == 1
		for i in LOOKS.size():
			var fig := ArtFigure.humanoid(LOOKS[i])
			fig.position = Vector2(170 + i * 310, 330 + row * 360)
			fig.scale = Vector2(1.45, 1.45)
			root.add_child(fig)
			figs.append(fig)
	for i in 10:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("capes_rest.png"))
	for f: ArtFigure in figs:
		f.play_clip("bash", 1.0)
	for i in 12:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join("capes_swing.png"))
	print("saved capes")
	quit()
