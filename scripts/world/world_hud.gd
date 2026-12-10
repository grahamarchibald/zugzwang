class_name WorldHud
extends Control
## Overworld HUD: character plate (top left), objective tracker (top right), map-name banner, interaction prompt,
## toasts, and the Journal / Menu buttons. Lives on a CanvasLayer above the map.

signal journal_pressed
signal menu_pressed
signal character_pressed
signal map_pressed

var c: CharacterData
var _medallion: Control
var _name_l: Label
var _class_l: Label
var _xp: ProgressBar
var _points: Label
var _tracker_box: VBoxContainer
var _tracker: PanelContainer
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _prompt: PanelContainer
var _prompt_l: Label
var _toast: PanelContainer
var _toast_l: Label
var _toast_tw: Tween
var _banner_tw: Tween


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	c = Game.character

	# Character plate.
	var plate := UiKit.framed_panel(10)
	plate.position = Vector2(14, 14)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	var row := UiKit.hbox(10)
	plate.add_child(row)
	_medallion = Control.new()
	_medallion.custom_minimum_size = Vector2(62, 62)
	_medallion.draw.connect(_draw_medallion)
	row.add_child(_medallion)
	var v := UiKit.vbox(2)
	row.add_child(v)
	_name_l = UiKit.label("", 22)
	v.add_child(_name_l)
	_class_l = UiKit.label("", 14, UiKit.MUTED)
	v.add_child(_class_l)
	_xp = UiKit.bar(Color("#6b4f9a"), 14)
	_xp.custom_minimum_size.x = 210
	v.add_child(_xp)
	_points = UiKit.label("", 13, UiKit.GOOD)
	v.add_child(_points)

	# Objective tracker.
	_tracker = UiKit.panel(Color(UiKit.PANEL, 0.93), 12)
	_tracker.custom_minimum_size.x = 330
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	_tracker.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(_tracker)
	_tracker_box = UiKit.vbox(4)
	_tracker.add_child(_tracker_box)

	# Map banner.
	_banner = UiKit.vbox(0)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 110)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	add_child(_banner)
	_banner_title = UiKit.label("", 40, UiKit.GOLD)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_color_override("font_outline_color", Color("#2a1f15"))
	_banner_title.add_theme_constant_override("outline_size", 9)
	_banner.add_child(_banner_title)
	_banner_sub = UiKit.label("", 17, Color("#f6ead0"))
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.add_theme_color_override("font_outline_color", Color("#2a1f15"))
	_banner_sub.add_theme_constant_override("outline_size", 6)
	_banner.add_child(_banner_sub)

	# Buttons, bottom right.
	var btns := UiKit.hbox(8)
	btns.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	btns.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	btns.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(btns)
	btns.add_child(UiKit.button("Character (T)", func(): character_pressed.emit(), 160))
	btns.add_child(UiKit.button("Map (M)", func(): map_pressed.emit(), 110))
	btns.add_child(UiKit.button("Journal (J)", func(): journal_pressed.emit(), 140))
	btns.add_child(UiKit.button("Menu (Esc)", func(): menu_pressed.emit(), 140))

	# Interaction prompt, bottom centre.
	_prompt = UiKit.panel(Color(UiKit.PANEL, 0.95), 8)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 22)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.visible = false
	add_child(_prompt)
	_prompt_l = UiKit.label("", 17)
	_prompt.add_child(_prompt_l)

	# Toast.
	_toast = UiKit.framed_panel(12)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 92)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	add_child(_toast)
	_toast_l = UiKit.label("", 17)
	_toast_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_l.custom_minimum_size.x = 460
	_toast.add_child(_toast_l)
	refresh()


func refresh() -> void:
	var cd := c.class_def()
	_name_l.text = c.char_name
	_name_l.add_theme_color_override("font_color", UiKit.ink_tone(Color(cd["color"])))
	_class_l.text = "Level %d %s  ·  %d credits  ·  %d potions" % [c.level, cd["name"], c.credits, int(c.inventory.get("health_potion", 0))]
	if c.level >= CharacterData.MAX_LEVEL:
		UiKit.set_bar(_xp, 1, 1, "Max level")
	else:
		UiKit.set_bar(_xp, c.xp, c.xp_to_next(), "XP %d / %d" % [c.xp, c.xp_to_next()])
	var pts: Array = []
	if c.stat_points_unspent() > 0:
		pts.append("%d attribute" % c.stat_points_unspent())
	if c.talent_points_unspent() > 0:
		pts.append("%d talent" % c.talent_points_unspent())
	_points.text = ("Points to spend: %s  (J)" % ", ".join(pts)) if not pts.is_empty() else ""
	_points.visible = not pts.is_empty()
	_medallion.queue_redraw()
	_fill_tracker()


func _fill_tracker() -> void:
	for ch in _tracker_box.get_children():
		ch.queue_free()
	var title := UiKit.label("Objectives", 22, UiKit.ACCENT)
	_tracker_box.add_child(title)
	var objs := c.objectives()
	if objs.is_empty():
		_tracker_box.add_child(UiKit.wrap_label("The chapter is complete. More to come.", 14))
	for i in mini(objs.size(), 3):
		var o: Dictionary = objs[i]
		var n := UiKit.label(("◆ " if o["status"] == "in_progress" else "◇ ") + o["name"], 15, UiKit.TEXT)
		n.add_theme_font_override("font", UiKit.font("bold"))
		_tracker_box.add_child(n)
		var t := UiKit.wrap_label(o["text"], 14, UiKit.MUTED)
		t.custom_minimum_size.x = 300
		_tracker_box.add_child(t)
	if objs.size() > 3:
		_tracker_box.add_child(UiKit.label("+%d more in your Journal" % (objs.size() - 3), 13, UiKit.MUTED))


func _draw_medallion() -> void:
	var cd := c.class_def()
	UiKit.draw_medallion(_medallion, _medallion.size / 2.0, 30, String(cd["name"]).substr(0, 1), Color(cd["color"]))


func show_banner(title: String, sub: String) -> void:
	_banner_title.text = title
	_banner_sub.text = sub
	if _banner_tw != null:
		_banner_tw.kill()
	_banner_tw = create_tween()
	_banner_tw.tween_property(_banner, "modulate:a", 1.0, 0.5)
	_banner_tw.tween_interval(2.2)
	_banner_tw.tween_property(_banner, "modulate:a", 0.0, 0.9)


func set_prompt(text: String) -> void:
	_prompt.visible = text != ""
	if text != "" and _prompt_l.text != text:
		_prompt_l.text = text
		_prompt.reset_size()


func toast(text: String, seconds := 2.8) -> void:
	_toast_l.text = text
	_toast.reset_size()
	if _toast_tw != null:
		_toast_tw.kill()
	_toast.modulate.a = 1.0
	_toast_tw = create_tween()
	_toast_tw.tween_interval(seconds)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.6)
