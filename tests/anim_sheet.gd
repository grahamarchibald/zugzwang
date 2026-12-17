extends SceneTree
## Contact sheets of the battle animations (data/anims.json): each row is one figure playing one clip, posed at the
## clip's keyframes (and hits, marked in gold) from left to right. A gold dot marks the weapon tip (trails start there).
## Needs a display (xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 -s ...).
##
## ANIM_ROWS = "look:clip,look:clip,..." (up to 4 rows per sheet; more rows make more sheets). Looks: see LOOKS, plus
##   creature rigs (wolf, bear, golem, warden, burrowkin, scarecrow, jackal). Default: every clip on a fitting look.
## SHOT_DIR = output folder (default user://shots); files anim_sheet_N.png.

const LOOKS := {
	"sword": {"armor": "plate", "body": "#8a8f9a", "trim": "#c05030", "helm": "helm", "main": "sword", "off": "shield", "off_color": "#5a3020"},
	"mace": {"armor": "plate", "body": "#c8ccd4", "trim": "#e0b85a", "helm": "crown_helm", "main": "mace", "main_color": "#e8d080", "off": "shield"},
	"hammer": {"armor": "plate", "body": "#7a8090", "trim": "#4a70c0", "helm": "none", "main": "warhammer", "off": "none"},
	"axe": {"armor": "leather", "body": "#5a2a20", "trim": "#c04040", "helm": "none", "main": "axe", "off": "none"},
	"staff": {"armor": "cloth", "body": "#2e3f8a", "trim": "#c0d0ff", "helm": "hat", "main": "staff", "main_color": "#8fd0ff", "off": "tome"},
	"wand": {"armor": "cloth", "body": "#5a2a6a", "trim": "#d0a0ff", "helm": "hood", "main": "wand", "off": "root"},
	"dagger": {"armor": "leather", "body": "#4a2a2a", "trim": "#c04040", "helm": "none", "main": "dagger", "off": "dagger"},
	"bow": {"armor": "leather", "body": "#4a5a2a", "trim": "#a08040", "helm": "hood", "main": "bow", "off": "none"},
	"hirsch": {"armor": "leather", "body": "#5a4a2a", "trim": "#a08040", "helm": "none", "main": "hirschfanger", "off": "none"},
	"scythe": {"armor": "leather", "body": "#8a6a3a", "trim": "#5a4a2a", "helm": "straw", "main": "scythe", "off": "none"},
	"club": {"armor": "homespun", "body": "#6a5a40", "trim": "#3a3020", "helm": "none", "main": "club", "off": "none"},
	"fists": {"armor": "cloth", "body": "#4a4a4a", "trim": "#a0a0a0", "helm": "bald", "main": "none", "off": "none"},
}
const DEFAULT_ROWS := [
	"sword:slash", "mace:bash", "sword:cleave", "dagger:thrust",
	"sword:flurry", "sword:whirl", "scythe:sweep", "club:kick",
	"sword:shield_bash", "bow:shoot", "bow:shoot_aimed", "bow:shoot_volley",
	"staff:cast_push", "wand:point", "staff:cast_raise", "staff:channel",
	"club:throw", "sword:buff", "mace:heal", "sword:guard",
	"sword:drink", "sword:evade", "sword:hit_heavy", "staff:charge",
	"wolf:bite@quad", "wolf:pounce@quad", "bear:maul@quad", "wolf:howl@quad",
	"golem:cleave", "burrowkin:bash", "scarecrow:sweep", "sword:victory",
]
const COLS := 8
const CELL := Vector2(140, 176)

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _figure(look: String) -> ArtFigure:
	if LOOKS.has(look):
		var l: Dictionary = LOOKS[look].duplicate()
		l.merge({"skin": "#c99872", "hair": "#3a2a1a"})
		return ArtFigure.humanoid(l)
	return ArtFigure.creature(look, Color("#7d8590"))


func _label(parent: Node, text: String, at: Vector2, color: Color, size: int = 11) -> void:
	var l := Label.new()
	l.text = text
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)


## The times to show: rest, every key, every hit (at most COLS).
func _times(clip: Dictionary) -> Array:
	var ts := {0.0: false}
	for k: Dictionary in clip.get("keys", []):
		ts[snappedf(float(k["t"]), 0.001)] = false
	for h: Variant in clip.get("hits", []):
		ts[snappedf(float(h), 0.001)] = true
	if not bool(clip.get("hold", false)):
		var last := 0.0
		for t: float in ts:
			last = maxf(last, t)
		ts[snappedf((last + float(clip["len"])) * 0.5, 0.001)] = false
	var keys := ts.keys()
	keys.sort()
	if keys.size() > COLS:
		var picked := []
		for i in COLS:
			picked.append(keys[int(round(i * (keys.size() - 1) / float(COLS - 1)))])
		keys = picked
	var out := []
	for t: float in keys:
		out.append([t, bool(ts[t])])
	return out


func _run() -> void:
	await process_frame
	var spec := OS.get_environment("ANIM_ROWS")
	var rows: Array = Array(spec.split(",", false)) if spec != "" else DEFAULT_ROWS
	var sheet := 0
	var i := 0
	while i < rows.size():
		var stage := Node2D.new()
		var bg := ColorRect.new()
		bg.color = Color("#1c1814")
		bg.size = Vector2(1280, 720)
		stage.add_child(bg)
		root.add_child(stage)
		var figs: Array = []
		for r in 4:
			if i + r >= rows.size():
				break
			var parts: PackedStringArray = String(rows[i + r]).strip_edges().split(":")
			var clip_name: String = parts[1]
			var clip := AnimLib.clip(clip_name)
			var y := 8.0 + r * CELL.y
			_label(stage, "%s\n%s\n%.2fs" % [clip_name, parts[0], float(clip.get("len", 0))], Vector2(8, y + 50), Color("#e8dcc0"), 13)
			var c := 0
			for tm: Array in _times(clip):
				var fig := _figure(parts[0])
				fig.position = Vector2(150 + c * CELL.x + CELL.x * 0.5, y + CELL.y - 22)
				stage.add_child(fig)
				figs.append([fig, clip_name, float(tm[0])])
				_label(stage, ("HIT " if tm[1] else "") + "%.2f" % tm[0], Vector2(150 + c * CELL.x + 50, y + CELL.y - 18),
					Color("#f2c14e") if tm[1] else Color("#9a8c70"))
				c += 1
		await process_frame
		await process_frame
		var dots := Node2D.new()
		stage.add_child(dots)
		for f: Array in figs:
			(f[0] as ArtFigure).pose_clip(f[1], f[2])
		await process_frame
		for f: Array in figs:
			var tip := (f[0] as ArtFigure).weapon_tip()
			var dot := Polygon2D.new()
			dot.polygon = PackedVector2Array([Vector2(-3, 0), Vector2(0, -3), Vector2(3, 0), Vector2(0, 3)])
			dot.color = Color("#ffd040")
			dot.position = tip
			dots.add_child(dot)
		for _k in 6:
			await process_frame
		var path := out_dir.path_join("anim_sheet_%d.png" % sheet)
		root.get_texture().get_image().save_png(path)
		print("saved ", path)
		stage.queue_free()
		sheet += 1
		i += 4
	quit()
