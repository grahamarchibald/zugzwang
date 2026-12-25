class_name TipHost
extends Control
## Shows first-time tips (Tips, data/tips.json) in a scene: one parchment card at a time with an arrow at what it
## explains, a German word to hear, "Got it" and "Turn tips off". The scene sets `scene` (world, battle), `blocked`
## (true while a dialogue, a menu or the foe's turn is up; then nothing new shows) and `anchor_rect` (where an
## anchor such as "bag" is on screen, or an empty Rect2). Fills its parent; only the card takes clicks.

## Where this host shows tips: "world" or "battle". The world also shows "choice" tips over a class or spec choice.
var scene := "world"
## () -> bool: no new card while this is true.
var blocked: Callable
## () -> String: the choice on screen in a story panel ("class_choice", "spec_choice" or "").
var choice_open: Callable
## (anchor: String) -> Rect2 on screen; Rect2() for none.
var anchor_rect: Callable
var card: PanelContainer = null
var tip: Dictionary = {}
var _poll := 0.0
var _arrow_to := Vector2.ZERO
var _arrow_from := Vector2.ZERO

const CARD_W := 360.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.make_theme()


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.25
	if card != null:
		_place()
		return
	if Game.character == null or Tips.queue.is_empty():
		return
	var ch: String = String(choice_open.call()) if choice_open.is_valid() else ""
	if ch != "" and Tips.queue.has(ch):
		_show(Tips.pop_ready(Game.character, "choice"))
		return
	if blocked.is_valid() and bool(blocked.call()):
		return
	_show(Tips.pop_ready(Game.character, scene))


## Shows the next tip right away if one is ready (tests).
func poll_now() -> void:
	_poll = 0.0
	_process(0.0)


func _show(t: Dictionary) -> void:
	if t.is_empty():
		return
	tip = t
	card = PanelContainer.new()
	card.name = "TipCard"
	var sb := UiKit._box(Color("#f3e6c4"), Color("#8a6a3a"), 6, 14, 2)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(2, 4)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size.x = CARD_W
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := UiKit.vbox(6)
	card.add_child(v)
	var head := UiKit.hbox(8)
	v.add_child(head)
	var tl := UiKit.label(String(t.get("title", "")), 19, UiKit.ACCENT)
	tl.add_theme_font_override("font", UiKit.font("title"))
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tl)
	head.add_child(UiKit.label("Tip", 12, UiKit.MUTED))
	var body := UiKit.wrap_label(String(t.get("text", "")), 15, UiKit.TEXT)
	body.custom_minimum_size.x = CARD_W - 28
	v.add_child(body)
	var de := String(t.get("de", ""))
	if de != "":
		var wrow := UiKit.hbox(6)
		v.add_child(wrow)
		var col := Color(String(Deutsch.GENDER_COLORS.get(String(t.get("g", "")), Deutsch.GENDER_COLORS[""])))
		var wb := UiKit.button("▶ " + de, func() -> void: Speech.say(de), 0)
		wb.name = "Word"
		wb.flat = true
		wb.add_theme_color_override("font_color", col)
		wb.add_theme_color_override("font_hover_color", col.lightened(0.2))
		wb.add_theme_font_override("font", UiKit.font("bold"))
		wb.tooltip_text = "Hear it"
		wrow.add_child(wb)
		wrow.add_child(UiKit.label("· " + String(t.get("en", "")), 14, UiKit.MUTED))
	var btns := UiKit.hbox(8)
	v.add_child(btns)
	var got := UiKit.button("Got it", dismiss, 110)
	got.name = "GotIt"
	btns.add_child(got)
	btns.add_child(UiKit.spacer())
	var off := UiKit.button("Turn tips off", turn_off, 0)
	off.name = "TurnOff"
	off.flat = true
	off.add_theme_color_override("font_color", UiKit.MUTED)
	off.tooltip_text = "Settings, Help turns them back on"
	btns.add_child(off)
	add_child(card)
	if Game.character != null and Game.persist:
		Game.save()
	if not is_inside_tree():
		return
	card.modulate.a = 0.0
	create_tween().tween_property(card, "modulate:a", 1.0, 0.25)
	Sfx.play("click", -10.0)
	_place.call_deferred()


func dismiss() -> void:
	if card != null:
		card.queue_free()
	card = null
	tip = {}
	queue_redraw()


func turn_off() -> void:
	if Game.character != null:
		Tips.set_on(Game.character, false)
		Game.save()
	dismiss()


## Puts the card next to its anchor (above it, or beside it near the screen's edge) with the arrow pointing there; a
## tip without an anchor sits at the top middle.
func _place() -> void:
	if card == null or not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	var sz := card.get_combined_minimum_size()
	card.size = sz
	var r: Rect2 = Rect2()
	var anchor := String(tip.get("anchor", ""))
	if anchor != "" and anchor_rect.is_valid():
		r = anchor_rect.call(anchor)
	if r.size == Vector2.ZERO:
		card.position = Vector2((vp.x - sz.x) / 2.0, 150.0)
		_arrow_to = Vector2.ZERO
		queue_redraw()
		return
	var target := r.get_center()
	var pos := Vector2(target.x - sz.x / 2.0, r.position.y - sz.y - 28.0)
	if pos.y < 10.0:   # no room above: below it
		pos.y = r.end.y + 28.0
	pos.x = clampf(pos.x, 12.0, vp.x - sz.x - 12.0)
	pos.y = clampf(pos.y, 12.0, vp.y - sz.y - 12.0)
	card.position = pos
	_arrow_to = Vector2(target.x, r.position.y - 4.0 if pos.y < r.position.y else r.end.y + 4.0)
	_arrow_from = Vector2(clampf(target.x, pos.x + 24.0, pos.x + sz.x - 24.0), pos.y + sz.y if pos.y < r.position.y else pos.y)
	queue_redraw()


func _draw() -> void:
	if card == null or _arrow_to == Vector2.ZERO:
		return
	var dir := (_arrow_to - _arrow_from).normalized()
	var side := Vector2(-dir.y, dir.x)
	var ink := Color("#8a6a3a")
	draw_line(_arrow_from, _arrow_to - dir * 8.0, ink, 3.0, true)
	draw_colored_polygon(PackedVector2Array([_arrow_to, _arrow_to - dir * 14.0 + side * 8.0, _arrow_to - dir * 14.0 - side * 8.0]), ink)
