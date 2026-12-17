extends SceneTree
## Contact sheets of the battle effects (scripts/ui/battle_fx.gd): every projectile shape, beam, strike from above,
## ground effect, impact and caster effect, each frozen at a telling moment, in the colours of the first preset in
## data/anims.json that uses it. Needs a display (see tests/anim_sheet.gd). SHOT_DIR = output folder; fx_sheet_N.png.

const COLS := 6
const ROWS := 4
const CELL := Vector2(213, 180)

var out_dir := ""


func _initialize() -> void:
	out_dir = OS.get_environment("SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


## [kind, style, preset] for every style, with the first preset that uses it (or a plain one).
func _entries() -> Array:
	var presets: Dictionary = AnimLib.data()["fx"]
	var out: Array = []
	var lists := {"proj": BattleFx.PROJ_SHAPES, "beam": BattleFx.BEAM_STYLES, "sky": BattleFx.SKY_STYLES,
		"ground": BattleFx.GROUND_STYLES, "impact": BattleFx.IMPACT_STYLES, "self": BattleFx.SELF_STYLES}
	for kind: String in lists:
		for st: String in lists[kind]:
			var found := ""
			for pname: String in presets:
				var p: Dictionary = presets[pname]
				var key := kind if kind != "impact" else "impact"
				if String(p.get(key, "")) == st or (kind == "impact" and String(p.get("melee", "")) == st):
					found = pname
					break
			if found == "":
				for dname: String in AnimLib.data()["dots"]:
					if String(AnimLib.data()["dots"][dname].get("impact", "")) == st:
						found = "dot:" + dname
						break
			out.append([kind, st, found])
	return out


func _run() -> void:
	await process_frame
	var entries := _entries()
	var per := COLS * ROWS
	var sheet := 0
	var i := 0
	while i < entries.size():
		var stage := Control.new()
		stage.size = Vector2(1280, 720)
		var bg := ColorRect.new()
		bg.color = Color("#1c1814")
		bg.size = Vector2(1280, 720)
		stage.add_child(bg)
		root.add_child(stage)
		var fxs: Array = []
		for j in per:
			if i + j >= entries.size():
				break
			var en: Array = entries[i + j]
			var cell := Control.new()
			cell.clip_contents = true
			cell.position = Vector2((j % COLS) * CELL.x, (j / COLS) * CELL.y)
			cell.size = CELL - Vector2(4, 4)
			stage.add_child(cell)
			var cbg := ColorRect.new()
			cbg.color = Color("#2a241e")
			cbg.size = cell.size
			cell.add_child(cbg)
			var layer := Node2D.new()
			cell.add_child(layer)
			var l := Label.new()
			l.text = "%s %s  (%s)" % [en[0], en[1], en[2]]
			l.position = Vector2(6, 4)
			l.add_theme_font_size_override("font_size", 11)
			l.add_theme_color_override("font_color", Color("#e8dcc0"))
			cell.add_child(l)
			var preset_name: String = en[2]
			var fx: Dictionary = {}
			if preset_name.begins_with("dot:"):
				fx = AnimLib.dot_fx(preset_name.substr(4))
			elif preset_name != "":
				fx = AnimLib.fx(preset_name)
			else:
				fx = {"color": "#ffd080", "core": "#ffffff"}
			var feet := Vector2(150, 160)
			var chest := Vector2(150, 105)
			var n: BattleFx
			var at := 0.0
			match String(en[0]):
				"proj":
					n = BattleFx.projectile(layer, Vector2(20, 100), Vector2(190, 100), en[1], fx, 1.0, 1.0)
					at = n.hit_at * 0.55
				"beam":
					n = BattleFx.beam(layer, Vector2(30, 100), Vector2(180, 100), en[1], fx, 1.0, 1.0)
					at = n.life * 0.45
				"sky":
					n = BattleFx.sky(layer, feet, chest, en[1], fx, 1.0, 1.0)
					at = n.hit_at * 0.75 if en[1] == "hammer" else (0.34 if en[1] == "rockfall" else n.hit_at + 0.08)
				"ground":
					n = BattleFx.ground(layer, Vector2(106, 150), Vector2(106, 95), en[1], fx, 1.0, 1.0)
					at = 0.28
				"impact":
					var anchor := Vector2(106, 110) if en[1] not in ["embers", "bubbles"] else Vector2(106, 140)
					n = BattleFx.impact(layer, anchor, en[1], fx, 1.0, 1.0, 1.0)
					at = 0.09 if en[1] not in ["embers", "bubbles", "hex", "stun"] else 0.3
				"self":
					n = BattleFx.on_self(layer, Vector2(106, 165), Vector2(106, 100), en[1], fx, 1.0, 1.0, 1.0)
					at = 0.38 if en[1] == "gather" else 0.3
			n.set_process(false)
			fxs.append([n, at])
		await process_frame
		for f: Array in fxs:
			var n: BattleFx = f[0]
			n.advance(float(f[1]))
			n.queue_redraw()
		for _k in 4:
			await process_frame
		var path := out_dir.path_join("fx_sheet_%d.png" % sheet)
		root.get_texture().get_image().save_png(path)
		print("saved ", path)
		stage.queue_free()
		sheet += 1
		i += per
	quit()
