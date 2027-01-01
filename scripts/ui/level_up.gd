class_name LevelUp
extends Node2D
## The level-up moment (0.73.5). Light gathers at the hero's feet, a compass rose opens on the ground, and a shaft of
## gold goes up through them with sparks winding round it; rays turn behind, and the new level stands over it in
## blackletter with what it brings. About three seconds, with its own sound (tools/make_sounds.py: level_up).
##
## LevelUp.play(hero, height, c, from_level) works wherever the hero stands: in the world it takes no input; in
## battle `skippable` lets a click or a key cut it short, and the results wait for `done`.

signal done

const LENGTH := 3.3
const BURST := 0.38     ## when the light goes up
const FADE := 2.45      ## when it starts to fade
const PALE := Color("#fff4cf")
const GOLD := Color("#ffc95e")
const DEEP := Color("#e08a2c")

var skippable := false
var t := 0.0
var _h := 180.0
var _hero: Node2D
var _hero_light := Color.WHITE
var _hero_z := 0
var _layers: Array[Paint] = []
var _title: Control
var _sparks: Array = []   # [angle, start, speed, radius, size]
static var _column: GradientTexture2D
static var _disc: GradientTexture2D


static func play(hero: Node2D, height: float, c: CharacterData, from_level: int) -> LevelUp:
	var n := LevelUp.new()
	n._hero = hero
	n._h = height
	hero.get_parent().add_child(n)
	n.position = hero.position
	n._build_title(c, from_level)
	Sfx.play("level_up", -3.0, 0.0)
	return n


## What levels from + 1 to c.level brought, in short lines.
static func gains(c: CharacterData, from_level: int) -> Array[String]:
	var out: Array[String] = []
	var stats := (c.level - from_level) * CharacterData.STAT_POINTS_PER_LEVEL
	out.append("+%d attribute points" % stats)
	var tal := c.talent_points_total() - maxi(1, from_level - CharacterData.TALENT_FREE_LEVELS)
	if tal > 0 and not c.is_wanderer():
		out.append("+%d talent point%s" % [tal, "" if tal == 1 else "s"])
	for e: Dictionary in c.skill_schedule():
		var lv := int(e["level"])
		if lv > from_level and lv <= c.level and not e.has("talent") and not e.has("weapon") and c.known_skills().has(e["id"]):
			out.append("New skill: %s" % GameDB.get_db().get_skill(e["id"]).get("name", e["id"]))
	for r: Dictionary in c.spec_rows():
		if int(r["level"]) > from_level and int(r["level"]) <= c.level:
			out.append("%s: choose 1 of 3" % c.spec_def().get("name", ""))
	return out


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 46:
		_sparks.append([rng.randf() * TAU, rng.randf_range(0.0, 1.7), rng.randf_range(0.5, 1.0), rng.randf_range(0.18, 0.62), rng.randf_range(2.0, 5.0)])
	_hero_light = _hero.modulate
	_hero_z = _hero.z_index
	_hero.z_index = 57
	for def: Array in [["veil", 55, false], ["back", 56, true], ["front", 58, true]]:
		var p := Paint.new()
		p.host = self
		p.kind = def[0]
		p.z_index = def[1]
		if def[2]:
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			p.material = m
		add_child(p)
		_layers.append(p)


func _exit_tree() -> void:
	_restore()


func _restore() -> void:
	if is_instance_valid(_hero) and _hero != null:
		_hero.modulate = _hero_light
		_hero.z_index = _hero_z
	_hero = null


func _process(delta: float) -> void:
	t += delta
	if is_instance_valid(_hero) and _hero != null:
		position = _hero.position
		var lit := 0.22 * _glow()
		_hero.modulate = _hero_light * Color(1.0 + lit, 1.0 + lit * 0.85, 1.0 + lit * 0.5)
	_title.modulate.a = smoothstep(BURST, BURST + 0.25, t) * (1.0 - smoothstep(LENGTH - 0.45, LENGTH, t))
	for p in _layers:
		p.queue_redraw()
	if t >= LENGTH:
		finish()


func finish() -> void:
	if is_queued_for_deletion():
		return
	_restore()
	done.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not skippable or t < 0.3:
		return
	var mb := event as InputEventMouseButton
	var k := event as InputEventKey
	if (mb != null and mb.pressed) or (k != null and k.pressed and not k.echo):
		get_viewport().set_input_as_handled()
		finish()


## 0 to 1: how strongly the light burns now.
func _glow() -> float:
	return smoothstep(BURST - 0.06, BURST + 0.14, t) * (1.0 - smoothstep(FADE, LENGTH - 0.1, t))


func _build_title(c: CharacterData, from_level: int) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	_title = Control.new()
	_title.theme = UiKit.make_theme()
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.modulate.a = 0.0
	layer.add_child(_title)
	var v := UiKit.vbox(-6)
	v.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	v.offset_top = 84
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(v)
	var big := Brand.title("%s %d" % ["Stufe" if Deutsch.is_on(c) else "Level", c.level], 92, Color("#ffe7a6"))
	_ink(big, 16)
	v.add_child(big)
	var line := UiKit.label("  ·  ".join(gains(c, from_level)), 20, Color("#fff4dc"))
	_ink(line, 7)
	v.add_child(line)


static func _ink(l: Label, px: int) -> void:
	l.add_theme_color_override("font_outline_color", Brand.SOOT)
	l.add_theme_constant_override("outline_size", px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func _soft(radial: bool) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1) if radial else Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	if radial:
		g.add_point(0.45, Color(1, 1, 1, 0.32))
	else:
		for s: Array in [[0.22, 0.12], [0.38, 0.55], [0.5, 1.0], [0.62, 0.55], [0.78, 0.12]]:
			g.add_point(s[0], Color(1, 1, 1, s[1]))
	var x := GradientTexture2D.new()
	x.gradient = g
	x.width = 128
	x.height = 128 if radial else 4
	if radial:
		x.fill = GradientTexture2D.FILL_RADIAL
		x.fill_from = Vector2(0.5, 0.5)
		x.fill_to = Vector2(1.0, 0.5)
	return x


## One depth of the effect: the veil and the ground rose, the light behind the hero, the light in front.
class Paint:
	extends Node2D
	var host: LevelUp
	var kind := ""

	func _draw() -> void:
		if LevelUp._column == null:
			LevelUp._column = LevelUp._soft(false)
			LevelUp._disc = LevelUp._soft(true)
		match kind:
			"veil": _veil()
			"back": _back()
			"front": _front()

	func _veil() -> void:
		var k := smoothstep(0.0, LevelUp.BURST, host.t) * (1.0 - smoothstep(LevelUp.FADE, LevelUp.LENGTH, host.t))
		draw_rect(Rect2(-4000, -3000, 8000, 6000), Color(0.07, 0.045, 0.03, 0.5 * k))

	## The compass rose on the ground: it gathers inwards, then opens out.
	func _rose(r: float, a: float, turn: float) -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
		for ring: Array in [[1.0, 5.0], [0.9, 2.0], [0.5, 2.0]]:
			draw_arc(Vector2.ZERO, r * ring[0], 0, TAU, 72, Color(LevelUp.GOLD, a), ring[1], true)
		for i in 48:
			var d := Vector2.from_angle(TAU * i / 48.0 + turn)
			draw_line(d * r * 0.9, d * r * (0.96 if i % 4 else 1.0), Color(LevelUp.GOLD, a * 0.8), 2.0, true)
		for i in 16:
			var d := Vector2.from_angle(TAU * i / 16.0 + turn)
			var tip := r * (0.88 if i % 4 == 0 else (0.66 if i % 2 == 0 else 0.45))
			var side := d.orthogonal() * r * 0.07
			draw_colored_polygon(PackedVector2Array([d * tip, d * r * 0.16 + side, d * r * 0.16 - side]),
				Color(LevelUp.PALE if i % 4 == 0 else LevelUp.DEEP, a * 0.75))
		draw_set_transform(Vector2.ZERO)

	func _shaft(w: float, top: float, bottom: float, c: Color) -> void:
		var hw := w / 2.0
		var clear := Color(c, 0.0)
		var mid := lerpf(bottom, top, 0.45)
		for s: Array in [[bottom, mid, c, c], [mid, top, c, clear]]:
			draw_polygon(PackedVector2Array([Vector2(-hw, s[0]), Vector2(hw, s[0]), Vector2(hw, s[1]), Vector2(-hw, s[1])]),
				PackedColorArray([s[2], s[2], s[3], s[3]]),
				PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]), LevelUp._column)

	func _blob(at: Vector2, r: Vector2, c: Color) -> void:
		draw_texture_rect(LevelUp._disc, Rect2(at - r, r * 2.0), false, c)

	func _back() -> void:
		var t := host.t
		var h := host._h
		var g := host._glow()
		var gather := smoothstep(0.0, LevelUp.BURST, t) * (1.0 - smoothstep(LevelUp.BURST, LevelUp.BURST + 0.1, t))
		_rose(h * (1.15 - 0.55 * gather), gather * 0.8, -t * 1.5)
		var open := 1.0 - pow(1.0 - clampf((t - LevelUp.BURST) / 0.7, 0.0, 1.0), 3.0)
		_rose(h * (0.25 + 0.6 * open), g, t * 0.25)
		for i in 2:   # two rings of light run out over the ground
			var u := clampf((t - LevelUp.BURST - i * 0.22) / 0.9, 0.0, 1.0)
			if u > 0.0 and u < 1.0:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
				draw_arc(Vector2.ZERO, h * (0.3 + 1.9 * u), 0, TAU, 72, Color(LevelUp.PALE, 0.8 * (1.0 - u)), 10.0 * (1.0 - u) + 1.0, true)
				draw_set_transform(Vector2.ZERO)
		if g <= 0.0:
			return
		var chest := Vector2(0, -h * 0.55)
		_blob(chest, Vector2(h, h) * 1.25, Color(LevelUp.DEEP, 0.55 * g))
		for i in 16:   # the rays of the rose, standing up behind the hero
			var d := Vector2.from_angle(TAU * i / 16.0 + t * 0.22)
			var far := h * (1.7 if i % 2 == 0 else 1.15) * (0.6 + 0.4 * g)
			var side := d.orthogonal() * h * (0.075 if i % 2 == 0 else 0.045)
			draw_polygon(PackedVector2Array([chest, chest + d * far + side, chest + d * far - side]),
				PackedColorArray([Color(LevelUp.GOLD, 0.5 * g), Color(LevelUp.GOLD, 0.0), Color(LevelUp.GOLD, 0.0)]))
		var rise := clampf((t - LevelUp.BURST + 0.04) / 0.22, 0.0, 1.0)
		_shaft(h * 1.05, -h * 3.6 * rise, h * 0.07, Color(LevelUp.GOLD, 0.6 * g))

	func _front() -> void:
		var t := host.t
		var h := host._h
		var g := host._glow()
		if t < LevelUp.BURST:   # sparks are drawn in to the feet
			for i in 18:
				var u := fposmod(t / LevelUp.BURST + i * 0.37, 1.0)
				var d := Vector2.from_angle(TAU * i / 18.0) * Vector2(1.0, 0.34) * h * 1.3 * (1.0 - u)
				_spark(d + Vector2(0, -h * 0.05), 3.5, Color(LevelUp.PALE, u * smoothstep(0.0, 0.15, t)))
			return
		if g <= 0.0:
			return
		var flash := 1.0 - clampf((t - LevelUp.BURST) / 0.45, 0.0, 1.0)
		_blob(Vector2(0, -h * 0.5), Vector2(h, h) * (1.2 + flash), Color(LevelUp.PALE, 0.6 * flash * flash))
		_shaft(h * 0.34, -h * 3.2, h * 0.05, Color(LevelUp.PALE, 0.13 * g))
		_blob(Vector2(0, 0), Vector2(h * 0.75, h * 0.2), Color(LevelUp.PALE, 0.35 * g))
		for strand in 2:   # two threads of sparks wind up round the hero
			for i in 26:
				var u := fposmod(i / 26.0 + (t - LevelUp.BURST) * 0.55, 1.0)
				var ang := u * TAU * 1.9 + strand * PI + t * 1.4
				var near := 0.5 + 0.5 * sin(ang)
				var r := h * (0.5 - 0.16 * u)
				var at := Vector2(cos(ang) * r, -u * h * 1.75 + sin(ang) * r * 0.26)
				_spark(at, (2.2 + 3.4 * near) * (1.0 - 0.5 * u), Color(LevelUp.PALE.lerp(LevelUp.GOLD, u), g * (0.3 + 0.7 * near) * (1.0 - u * u)))
		for s: Array in host._sparks:
			var u := (t - LevelUp.BURST - float(s[1]) * 0.8) * float(s[2])
			if u > 0.0 and u < 1.0:
				var x := cos(float(s[0])) * h * float(s[3]) + sin(t * 2.0 + float(s[0])) * 4.0
				_spark(Vector2(x, -u * h * 2.1), float(s[4]) * (1.0 - u * 0.6), Color(LevelUp.GOLD, g * sin(u * PI)))

	## A four-pointed spark.
	func _spark(at: Vector2, r: float, c: Color) -> void:
		var w := r * 0.34
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r * 1.9), at + Vector2(w, -w), at + Vector2(r * 1.2, 0), at + Vector2(w, w),
			at + Vector2(0, r * 1.9), at + Vector2(-w, w), at + Vector2(-r * 1.2, 0), at + Vector2(-w, -w)]), c)
