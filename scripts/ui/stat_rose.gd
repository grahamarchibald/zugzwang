class_name StatRose
extends Control
## The four attributes as a compass rose (0.72): Strength north, Constitution east, Intellect south, Agility west. Each point reaches as
## far as its stat, across the three milestone rings (15, 30 and 45: StatThresholds), where a wax seal is pressed once
## the stat gets there. Points you have planned but not sealed show in red ahead of the inked point.
## Click a point (or its +) to plan one, right-click (or −) to take it back; pointing at one emits `focused`.

signal add(stat: String)
signal remove(stat: String)
signal focused(stat: String)

const DIRS := {"iron": Vector2(0, -1), "salt": Vector2(1, 0), "flame": Vector2(0, 1), "tide": Vector2(-1, 0)}
## Radii of the milestone rings as fractions of the dial, as tools/make_brand.py draws them.
const RINGS := [0.30, 0.55, 0.80]
const DIAL_SMALL := 284.0   ## on a 720-high screen, where the whole Character page must show at once (0.73.5)
const DIAL_BIG := 344.0
## Half the width of a compass point where it leaves the hub, as a fraction of the dial.
const ARM := 0.078
const LABEL := Vector2(126, 60)

## How wide the dial is, from the height of the screen it opens on.
var dial := DIAL_BIG
var now: Dictionary = {}
var after: Dictionary = {}
var pending: Dictionary = {}
var points_left := 0
var editable := true
var focus_stat := "iron"
var initial := ""
## Drawn lengths, eased towards the real ones: stat -> value. Hand the last rose's `shown` in to animate from it.
var shown: Dictionary = {}
var _ghost: Dictionary = {}
## Seals being stamped: "stat@at" -> progress 0..1.
var _stamp: Dictionary = {}


## How far out (0..1 of the dial) a stat of `v` points reaches: evenly to each ring, then ever slower past 45.
static func radius_of(v: float) -> float:
	var prev_v := 0.0
	var prev_r := 0.09
	for i in RINGS.size():
		var at := float(StatThresholds.STEPS[i])
		if v <= at:
			return lerpf(prev_r, float(RINGS[i]), clampf((v - prev_v) / (at - prev_v), 0.0, 1.0))
		prev_v = at
		prev_r = float(RINGS[i])
	return prev_r + 0.10 * (1.0 - exp(-(v - prev_v) / 22.0))


static func create(p_now: Dictionary, p_after: Dictionary, p_pending: Dictionary, p_left: int, p_focus: String,
		p_initial: String, p_editable: bool = true, from: Dictionary = {}, stamps: Array = [], screen_h: float = 900.0) -> StatRose:
	var r := StatRose.new()
	r.dial = clampf(DIAL_SMALL + screen_h - 720.0, DIAL_SMALL, DIAL_BIG)
	r.now = p_now
	r.after = p_after
	r.pending = p_pending
	r.points_left = p_left
	r.focus_stat = p_focus
	r.initial = p_initial
	r.editable = p_editable
	for st: String in DIRS:
		r.shown[st] = float(from.get(st, p_now.get(st, 0.0)))
		r._ghost[st] = float(from.get(st + "_plan", p_after.get(st, 0.0)))
	for k: String in stamps:
		r._stamp[k] = 0.0
	r._build()
	return r


## What to hand the next rose as `from`.
func state() -> Dictionary:
	var out := shown.duplicate()
	for st: String in _ghost:
		out[st + "_plan"] = _ghost[st]
	return out


func _build() -> void:
	name = "StatRose"
	custom_minimum_size = Vector2(dial + LABEL.x * 2.0 + 16.0, dial + LABEL.y * 2.0 + 4.0)
	mouse_filter = Control.MOUSE_FILTER_PASS
	for st: String in DIRS:
		add_child(_label_for(st))
	resized.connect(_place)
	_place()


func _centre() -> Vector2:
	return size.max(custom_minimum_size) * 0.5


func _place() -> void:
	var c := _centre()
	for st: String in DIRS:
		var l: Control = get_node(st)
		var d: Vector2 = DIRS[st]
		var off := Vector2(d.x * (dial * 0.5 + LABEL.x * 0.5 + 6.0), d.y * (dial * 0.5 + LABEL.y * 0.5 + 1.0))
		l.position = c + off - LABEL * 0.5
		l.size = LABEL
	queue_redraw()


func _label_for(st: String) -> Control:
	var v := UiKit.vbox(0)
	v.name = st
	v.custom_minimum_size = LABEL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.mouse_entered.connect(_focus_on.bind(st))
	var nm := UiKit.label(CharacterData.stat_name(st), 19, Brand.STAT_INK[st])
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_constant_override("line_spacing", 0)
	var head := UiKit.hbox(1)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(Brand.stat_mark(st, 22))
	head.add_child(nm)
	v.add_child(head)
	var row := UiKit.hbox(7)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(row)
	var plan := int(pending.get(st, 0))
	row.add_child(_knob("−", remove.emit.bind(st), st, not editable or plan <= 0))
	var val := UiKit.label("%d" % int(after.get(st, 0)), 24, UiKit.GOOD if plan > 0 else Brand.SOOT)
	val.custom_minimum_size.x = 40
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.tooltip_text = StatThresholds.tip(st, float(after.get(st, 0)))
	val.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(val)
	row.add_child(_knob("+", add.emit.bind(st), st, not editable or points_left <= 0))
	return v


## A small round brass knob.
func _knob(text: String, on_press: Callable, st: String, off: bool) -> Button:
	var b := UiKit.button(text, on_press, 27)
	b.custom_minimum_size.y = 27
	b.disabled = off
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.mouse_entered.connect(_focus_on.bind(st))
	b.tooltip_text = ("Plan a point in %s." if text == "+" else "Take a planned point back from %s.") % CharacterData.stat_name(st)
	for look: Array in [["normal", Brand.BRASS, Brand.SOOT], ["hover", Color("#e0b65e"), Brand.SOOT], ["pressed", Brand.VERMILION, Brand.SOOT],
			["disabled", Color(Brand.BRASS, 0.16), Color(Brand.SOOT, 0.25)]]:
		var sb := UiKit._box(look[1], look[2], 14, 0, 2)
		sb.anti_aliasing = true
		b.add_theme_stylebox_override(look[0], sb)
	b.add_theme_font_override("font", UiKit.font("bold"))
	b.add_theme_font_size_override("font_size", 18)
	for col: String in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(col, Brand.SOOT)
	b.add_theme_color_override("font_disabled_color", Color(Brand.SOOT, 0.28))
	return b


func _focus_on(st: String) -> void:
	if st == focus_stat:
		return
	focus_stat = st
	queue_redraw()
	focused.emit(st)


## The stat whose quarter of the dial holds this point ("" outside the dial or at its hub).
func stat_at(p: Vector2) -> String:
	var d := p - _centre()
	if d.length() > dial * 0.5 or d.length() < dial * 0.06:
		return ""
	if absf(d.x) > absf(d.y):
		return "salt" if d.x > 0.0 else "tide"
	return "flame" if d.y > 0.0 else "iron"


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over := stat_at((event as InputEventMouseMotion).position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if over != "" and editable and points_left > 0 else Control.CURSOR_ARROW
		if over != "":
			_focus_on(over)
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or not editable:
		return
	var st := stat_at(mb.position)
	if st == "":
		return
	if mb.button_index == MOUSE_BUTTON_LEFT and points_left > 0:
		accept_event()
		Sfx.play("click", -4.0)
		add.emit(st)
	elif mb.button_index == MOUSE_BUTTON_RIGHT and int(pending.get(st, 0)) > 0:
		accept_event()
		Sfx.play("click", -4.0)
		remove.emit(st)


func _process(delta: float) -> void:
	var moving := false
	for st: String in DIRS:
		for pair: Array in [[shown, now], [_ghost, after]]:
			var to := float((pair[1] as Dictionary).get(st, 0.0))
			var at := float(pair[0][st])
			if not is_equal_approx(at, to):
				at = lerpf(at, to, 1.0 - exp(-delta * 11.0))
				pair[0][st] = to if absf(at - to) < 0.05 else at
				moving = true
	for k: String in _stamp:
		if float(_stamp[k]) < 1.0:
			_stamp[k] = minf(1.0, float(_stamp[k]) + delta * 3.2)
			moving = true
	if moving:
		queue_redraw()


## One compass point: a long kite, its left half inked and its right half light, as on an old rose.
func _point(c: Vector2, dir: Vector2, length: float, dark: Color, lite: Color, line: Color, width: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	var w := dial * ARM
	var tip := c + dir * length
	var l := c + dir * w - side * w
	var r := c + dir * w + side * w
	if length > w * 1.2:
		draw_colored_polygon(PackedVector2Array([c, l, tip]), dark)
		draw_colored_polygon(PackedVector2Array([c, r, tip]), lite)
		draw_line(c, tip, line, width * 0.7, true)
	draw_polyline(PackedVector2Array([c, l, tip, r, c]), line, width, true)


func _draw() -> void:
	var c := _centre()
	var half := dial * 0.5
	draw_circle(c + Vector2(3, 4), half * 0.985, Color(0, 0, 0, 0.16), true, -1.0, true)
	draw_texture_rect(Brand.texture("rose_card"), Rect2(c - Vector2(half, half), Vector2(dial, dial)), false)
	# the quarter you are pointing at, washed in its colour
	var fd: Vector2 = DIRS[focus_stat]
	var wedge := PackedVector2Array([c])
	for i in 25:
		wedge.append(c + fd.rotated(lerpf(-PI / 4.0, PI / 4.0, i / 24.0)) * half * 0.9)
	draw_colored_polygon(wedge, Color(Brand.STAT_COLORS[focus_stat], 0.10))
	for st: String in DIRS:
		var d: Vector2 = DIRS[st]
		var col: Color = Brand.STAT_COLORS[st]
		if float(_ghost[st]) > float(shown[st]) + 0.05:   # planned, not sealed yet
			var tip := radius_of(float(_ghost[st])) * half
			_point(c, d, tip, Color(Brand.VERMILION, 0.55), Color(Brand.VERMILION, 0.25), Brand.VERMILION, 2.0)
		_point(c, d, radius_of(float(shown[st])) * half, col.darkened(0.12), col.lightened(0.66), Brand.SOOT, 1.6)
	for st: String in DIRS:
		for i in RINGS.size():
			var at := float(StatThresholds.STEPS[i])
			var pos := c + (DIRS[st] as Vector2) * half * float(RINGS[i])
			var earned := float(now.get(st, 0.0)) >= at
			var soon := not earned and float(after.get(st, 0.0)) >= at
			var k := float(_stamp.get("%s@%d" % [st, int(at)], 1.0))
			var rad := 12.0
			if earned and k < 1.0:   # the stamp comes down
				Brand.draw_seal(self, pos, rad, st, false)
				var e := 1.0 - pow(1.0 - k, 3.0)
				Brand.draw_seal(self, pos, rad * lerpf(2.6, 1.0, e), st, true, clampf(k * 2.5, 0.0, 1.0))
				continue
			Brand.draw_seal(self, pos, rad, st, false)
			if earned:
				Brand.draw_seal(self, pos, rad, st, true)
			elif soon:
				Brand.draw_seal(self, pos, rad, st, true, 0.5)
				draw_arc(pos, rad + 3.0, 0, TAU, 32, Brand.VERMILION, 1.8, true)
	# the hub: points left to place, or the class initial
	var hub := dial * 0.066
	draw_circle(c, hub + 2.0, Brand.SOOT, true, -1.0, true)
	draw_circle(c, hub, Brand.VERMILION if points_left > 0 else Brand.BRASS, true, -1.0, true)
	draw_arc(c, hub * 0.82, 0, TAU, 40, Color(Brand.RAG, 0.8), 1.2, true)
	var f := UiKit.font("bold") if points_left > 0 else UiKit.font("black")
	var txt := str(points_left) if points_left > 0 else initial
	var fs := 22
	var sz := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(f, c + Vector2(-sz.x * 0.5, (f.get_ascent(fs) - f.get_descent(fs)) * 0.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		Brand.RAG if points_left > 0 else Brand.SOOT)
