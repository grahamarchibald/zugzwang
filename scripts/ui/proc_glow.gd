class_name ProcGlow
extends Control
## Pulsing glow drawn around an action button: gold when a proc empowers the skill,
## ember-red when the enemy is winding up and the skill can interrupt it.

const COLORS := {"proc": Color("#ffd65a"), "interrupt": Color("#ff6a3a")}

var mode := "":
	set(v):
		if v != mode:
			mode = v
			_t = 0.0
			visible = v != ""
			set_process(visible)
			queue_redraw()

var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = mode != ""
	set_process(visible)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if mode == "":
		return
	var col: Color = COLORS.get(mode, COLORS["proc"])
	var pulse := 0.5 + 0.5 * sin(_t * 6.0)
	# A just-lit glow flares brighter for a moment.
	var flare := clampf(1.0 - _t * 1.5, 0.0, 1.0)
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r.grow(-3.0), Color(col, 0.08 + 0.1 * pulse + flare * 0.2))
	for i in 4:
		var grow := 1.0 + i * 2.5 + flare * 4.0
		var a := (0.55 - i * 0.12) * (0.55 + 0.45 * pulse) + flare * 0.3
		draw_rect(r.grow(grow), Color(col, clampf(a, 0.0, 1.0)), false, 3.0 if i == 0 else 2.0)
	# Sparks travelling around the frame.
	var perim := 2.0 * (r.size.x + r.size.y)
	for k in 2:
		var d := fmod(_t * 160.0 + k * perim / 2.0, perim)
		draw_circle(_point_on_frame(r.grow(2.0), d), 3.5, Color(col.lightened(0.5), 0.9))


func _point_on_frame(r: Rect2, d: float) -> Vector2:
	var w := r.size.x
	var h := r.size.y
	if d < w:
		return r.position + Vector2(d, 0)
	d -= w
	if d < h:
		return r.position + Vector2(w, d)
	d -= h
	if d < w:
		return r.position + Vector2(w - d, h)
	d -= w
	return r.position + Vector2(0, h - d)
