class_name WorldHud
extends Control
## Exploration HUD: a bar along the bottom of the screen (portrait, name and level, health and mana, the current
## objective, and round buttons for Character / Journal / Map / Menu), plus the screen-name banner and toasts.
## Lives on a CanvasLayer above the screen.

signal journal_pressed
signal menu_pressed
signal character_pressed
signal map_pressed
signal rast_pressed
signal bag_pressed
## 0.68: a quest name on the tracker was clicked (its id; "" for a bounty line or the log hint).
signal quest_clicked(quest_id: String)

const BAR_H := 104.0
const IRON := Color("#15100c")
const GILT := Color("#b8904a")
const LIGHT := Color("#efe3cc")
const DIM := Color("#a89a86")
const HP_GREEN := Color("#4f8f2e")
const MANA_BLUE := Color("#3a6fb0")

var c: CharacterData
## "Abbey Yard · Saint Wendel's Abbey", shown in the bar.
var screen_name := ""
var _portrait: Control
var _figure: ArtFigure
var _name_l: Label
var _level_badge: Control
var _hp: ProgressBar
var _mana: ProgressBar
var _xp: ProgressBar
var _place_l: Label
var _obj_l: RichTextLabel
## The tracker's height: what the 104-pixel bar leaves under the place name (two lines of 14-point text); the rest scrolls.
const TRACKER_H := 42.0
var _purse_l: Label
var _char_btn: RoundButton
var _journal_btn: RoundButton
var _rast_btn: RoundButton
var _bag_btn: RoundButton
var _map_btn: RoundButton
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _toast: PanelContainer
var _toast_l: Label
var _toast_tw: Tween
var _banner_tw: Tween


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	c = Game.character
	Game.saved.connect(_on_saved)

	var bar := PanelContainer.new()
	var sb := UiKit._box(Color(IRON, 0.94), GILT, 0, 8, 0)
	sb.border_width_top = 3
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 10
	bar.add_theme_stylebox_override("panel", sb)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -BAR_H
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bar)
	var row := UiKit.hbox(14)
	bar.add_child(row)

	# Portrait: the character's own figure, cropped to head and shoulders.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit._box(Color("#2a2018"), GILT, 6, 0, 2))
	row.add_child(frame)
	_portrait = Control.new()
	_portrait.custom_minimum_size = Vector2(84, 84)
	_portrait.clip_contents = true
	frame.add_child(_portrait)
	_figure = ArtFigure.humanoid(c.doll_appearance())
	_figure.scale = Vector2(1.5, 1.5)
	_figure.position = Vector2(36, 214)
	_portrait.add_child(_figure)

	# Name, level, health, mana, experience.
	var vit := UiKit.vbox(3)
	vit.custom_minimum_size.x = 300
	vit.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(vit)
	var name_row := UiKit.hbox(8)
	vit.add_child(name_row)
	_level_badge = Control.new()
	_level_badge.custom_minimum_size = Vector2(28, 28)
	_level_badge.draw.connect(_draw_level_badge)
	name_row.add_child(_level_badge)
	_name_l = UiKit.label("", 20, UiKit.GOLD)
	_name_l.add_theme_font_override("font", UiKit.font("title"))
	name_row.add_child(_name_l)
	_hp = UiKit.bar(HP_GREEN, 18)
	vit.add_child(_hp)
	_mana = UiKit.bar(MANA_BLUE, 16)
	vit.add_child(_mana)
	_xp = UiKit.bar(Color("#6b4f9a"), 8)
	(_xp.get_child(0) as Label).visible = false
	_xp.tooltip_text = "Experience"
	vit.add_child(_xp)

	# The message strip: where you are, what to do next, purse.
	var mid := PanelContainer.new()
	mid.add_theme_stylebox_override("panel", UiKit._box(Color("#241a12"), Color("#4a3a2a"), 4, 8, 1))
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	var mv := UiKit.vbox(2)
	mid.add_child(mv)
	var top_row := UiKit.hbox(10)
	mv.add_child(top_row)
	_place_l = UiKit.label("", 15, UiKit.GOLD)
	_place_l.add_theme_font_override("font", UiKit.font("bold"))
	_place_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_place_l)
	_purse_l = UiKit.label("", 14, DIM)
	top_row.add_child(_purse_l)
	_obj_l = RichTextLabel.new()
	_obj_l.bbcode_enabled = true
	# 0.68: a fixed height (two lines) that scrolls with the wheel, so a long tracker never pushes the bar off
	# the bottom of the screen; quest names are links that open the log at that quest.
	_obj_l.fit_content = false
	_obj_l.scroll_active = true
	_obj_l.scroll_following = false
	_obj_l.custom_minimum_size = Vector2(200, TRACKER_H)
	_obj_l.meta_underlined = false
	_obj_l.meta_clicked.connect(func(meta: Variant) -> void: quest_clicked.emit(String(meta)))
	_obj_l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_obj_l.add_theme_font_override("normal_font", UiKit.font("body"))
	_obj_l.add_theme_font_override("bold_font", UiKit.font("bold"))
	_obj_l.add_theme_font_size_override("normal_font_size", 14)
	_obj_l.add_theme_font_size_override("bold_font_size", 14)
	_obj_l.add_theme_color_override("default_color", LIGHT)
	_obj_l.mouse_filter = Control.MOUSE_FILTER_STOP
	_obj_l.tooltip_text = "Click a quest to open it in your log. Scroll for more."
	mv.add_child(_obj_l)

	# Round buttons.
	var btns := UiKit.hbox(6)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(btns)
	_char_btn = RoundButton.new("helm", "T", "Character & talents (T)", func(): character_pressed.emit())
	btns.add_child(_char_btn)
	_rast_btn = RoundButton.new("rast", "R", "Rast (R): rest over a few German words. Right answers restore health and mana, faster on a streak; wrong ones restore nothing.", func(): rast_pressed.emit())
	btns.add_child(_rast_btn)
	_journal_btn = RoundButton.new("book", "J", "Journal (J)", func(): journal_pressed.emit())
	btns.add_child(_journal_btn)
	_bag_btn = RoundButton.new("bag", "B", "Bag (B)", func(): bag_pressed.emit())
	_bag_btn.name = "BagButton"
	btns.add_child(_bag_btn)
	_map_btn = RoundButton.new("map", "M", "Map (M)", func(): map_pressed.emit())
	btns.add_child(_map_btn)
	btns.add_child(RoundButton.new("cog", "Esc", "Menu (Esc)", func(): menu_pressed.emit()))

	# Screen-name banner.
	_banner = UiKit.vbox(0)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 70)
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

	# Toast, near the top under the screen-name banner (0.59: it used to sit just above the bar, over the name plates
	# of anyone standing at the front of the screen). Placed by hand in toast().
	_toast = UiKit.framed_panel(12)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	add_child(_toast)
	_toast_l = UiKit.label("", 17)
	_toast_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_l.custom_minimum_size.x = 460
	_toast.add_child(_toast_l)
	refresh()


## Where a first-time tip's arrow points (0.65): a bar button or the quest tracker, in screen coordinates.
func anchor_rect(anchor: String) -> Rect2:
	var n: Control = {"bag": _bag_btn, "hero": _char_btn, "journal": _journal_btn, "rast": _rast_btn, "map": _map_btn,
		"tracker": _obj_l}.get(anchor, null)
	return n.get_global_rect() if n != null and n.is_visible_in_tree() else Rect2()


func refresh() -> void:
	_name_l.text = c.char_name
	_level_badge.queue_redraw()
	_figure.set_appearance(c.doll_appearance())
	_place_l.text = screen_name
	_purse_l.text = "%d credits  ·  %d potions" % [c.credits, int(c.inventory.get("health_potion", 0))]
	if DuelHall.joined(c):
		_purse_l.text += "  ·  %d Marken  ·  %s" % [DuelHall.marken(c), DuelHall.title(c)]
	if c.level >= CharacterData.MAX_LEVEL:
		UiKit.set_bar(_xp, 1, 1, "")
	else:
		UiKit.set_bar(_xp, c.xp, c.xp_to_next(), "")
	_xp.tooltip_text = "Experience %d / %d" % [c.xp, c.xp_to_next()]
	var points := c.stat_points_unspent() + c.talent_points_unspent()
	_char_btn.badge = points > 0
	_char_btn.tooltip_text = "Character & talents (T)" + ("  ·  points to spend" if points > 0 else "")
	var fresh := c.new_items.filter(func(id): return c.inventory.has(id)).size()
	_journal_btn.badge = fresh > 0
	_journal_btn.tooltip_text = "Journal (J)" + ("  ·  %d new item%s in your bag (Equipment)" % [fresh, "" if fresh == 1 else "s"] if fresh > 0 else "")
	var used := c.bag_used()
	var free := c.bag_slots - used
	_bag_btn.key_text = "B %d/%d" % [used, c.bag_slots]
	_bag_btn.key_color = UiKit.BAD.lightened(0.25) if free <= 0 else (Color("#e0a040") if free <= 2 else Color("#a89a86"))
	_bag_btn.badge = fresh > 0
	_bag_btn.tooltip_text = "Bag (B): %d of %d slots used%s" % [used, c.bag_slots,
		"  ·  full: new loot won't fit" if free <= 0 else ("  ·  nearly full" if free <= 2 else "")]
	var objs := c.objectives()
	if objs.is_empty():
		_obj_l.text = "[i]%s[/i]" % _after_chapter_text()
	else:
		# Up to three quests (pinned first; WoW-style tracker); the rest of the log is in the Journal.
		var shown := c.tracked_objectives()
		var lines: Array = []
		for o: Dictionary in shown:
			lines.append("[url=%s][b][color=#e7c56f]◆ %s[/color][/b][/url]  %s" % [o["quest"], Deutsch.weave(c, o["name"], false), Deutsch.weave(c, o["text"], false)])
		var rest := objs.size() - shown.size()
		if lines.is_empty():
			lines.append("[color=#a89a86]Nothing tracked: pick quests to follow in the Journal (J).[/color]")
		elif rest > 0:
			lines.append("[url=][color=#a89a86]+%d more in your log (J)[/color][/url]" % rest)
		_obj_l.text = "\n".join(lines)
	# Bounties you hold (0.49), under the quests.
	var bl: Array = []
	for b: Dictionary in Bounties.summary(c).slice(0, 2):
		bl.append(("[color=#9fd18a]✔ Bounty done: %s[/color]  [color=#a89a86](collect at a Wardens' board)[/color]" % b["title"]) if b["ready"]
			else "[color=#e0a860]⚑ %s[/color]  %d/%d" % [b["title"], int(b["progress"]), int(b["target"])])
	if not bl.is_empty():
		_obj_l.text += "\n" + "\n".join(bl)
	refresh_vitals()


## Health and mana (cheap; called several times a second while they recover).
func refresh_vitals() -> void:
	var s := c.final_stats()
	var max_hp := int(s["max_hp"])
	var hp := roundi(max_hp * c.hp_frac)
	UiKit.set_bar(_hp, hp, max_hp, "%d / %d HP" % [hp, max_hp])
	if c.uses_mana():
		var mx := int(s["resource_max"])
		UiKit.set_bar(_mana, roundi(mx * c.mana_frac), mx, "%d / %d Mana" % [roundi(mx * c.mana_frac), mx])
	else:
		UiKit.set_bar(_mana, 0, 1, "Rage builds in battle")
	_rast_btn.visible = not c.is_rested()


func _draw_level_badge() -> void:
	var ctr := _level_badge.size / 2.0
	_level_badge.draw_circle(ctr, 14, Color("#2a1f15"))
	_level_badge.draw_circle(ctr, 12, Color("#d9a441"))
	_level_badge.draw_circle(ctr + Vector2(-3, -4), 5, Color(1, 1, 1, 0.25))
	var f := UiKit.font("title")
	var t := str(c.level)
	var sz := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	_level_badge.draw_string(f, ctr + Vector2(-sz.x / 2.0, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#2a1f15"))


func show_banner(title: String, sub: String) -> void:
	_banner_title.text = title
	_banner_sub.text = sub
	# Placed by hand each time: a container sized while empty can otherwise sit too high and clip the title.
	_banner.reset_size()
	_banner.position = Vector2((size.x - _banner.size.x) / 2.0, 70.0)
	if _banner_tw != null:
		_banner_tw.kill()
	_banner_tw = create_tween()
	_banner_tw.tween_property(_banner, "modulate:a", 1.0, 0.5)
	_banner_tw.tween_interval(2.0)
	_banner_tw.tween_property(_banner, "modulate:a", 0.0, 0.9)


## "✓ Saved" in the top-right corner (0.48.1): at most once a minute, since the game saves after most things you do.
const SAVED_EVERY_MS := 60000
var _saved_l: Label
var _saved_ms := -SAVED_EVERY_MS


func _on_saved() -> void:
	var now := Time.get_ticks_msec()
	if now - _saved_ms < SAVED_EVERY_MS or not is_inside_tree():
		return
	_saved_ms = now
	if _saved_l == null:
		_saved_l = UiKit.label("✓ Saved", 14, UiKit.GOOD.lightened(0.45))
		_saved_l.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_saved_l.position = Vector2(get_viewport_rect().size.x - 96, 10)
		_saved_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		_saved_l.add_theme_constant_override("outline_size", 4)
		_saved_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_saved_l)
	_saved_l.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(_saved_l, "modulate:a", 0.0, 0.8)


## Where a toast's top edge sits: under the screen-name banner (y 70, about 70 px tall), over the sky and rooftops of
## every scene, clear of figures, their name plates and the exit signs.
const TOAST_Y := 150.0


func toast(text: String, seconds := 2.8) -> void:
	_toast_l.text = text
	_toast.reset_size()
	_toast.position = Vector2(roundf((size.x - _toast.size.x) / 2.0), TOAST_Y)
	if _toast_tw != null:
		_toast_tw.kill()
	_toast.modulate.a = 1.0
	_toast_tw = create_tween()
	_toast_tw.tween_interval(seconds)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.6)


## A round gilt button with a small drawn glyph (helm, book, map, cog) and its key under it.
class RoundButton:
	extends Button
	const R := 25.0
	var glyph := ""
	var key_text := ""
	var key_color := Color("#a89a86")
	## A gold dot: something to look at (unspent points, new loot in the bag).
	var badge := false:
		set(v):
			badge = v
			queue_redraw()

	func _init(p_glyph: String, p_key: String, tip: String, on_press: Callable) -> void:
		glyph = p_glyph
		key_text = p_key
		tooltip_text = tip
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(62, 76)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pressed.connect(on_press)
		pressed.connect(func(): Sfx.play("click"))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var ctr := Vector2(size.x / 2.0, R + 4)
		var hot := is_hovered()
		draw_circle(ctr + Vector2(0, 3), R, Color(0, 0, 0, 0.4))
		draw_circle(ctr, R, Color("#2a1f15"))
		draw_circle(ctr, R - 2, Color("#c9a24f") if hot else Color("#8a6a3a"))
		draw_circle(ctr, R - 5, Color("#3a2a1c") if not hot else Color("#4a3624"))
		draw_circle(ctr + Vector2(-7, -8), 8, Color(1, 1, 1, 0.07))
		var ink := Color("#f0dcae") if hot else Color("#d8c08a")
		match glyph:
			"helm":
				draw_arc(ctr + Vector2(0, 2), 11, PI, TAU, 16, ink, 3.0, true)
				draw_line(ctr + Vector2(-11, 2), ctr + Vector2(-11, 11), ink, 3.0)
				draw_line(ctr + Vector2(11, 2), ctr + Vector2(11, 11), ink, 3.0)
				draw_line(ctr + Vector2(-6, 4), ctr + Vector2(6, 4), ink, 2.5)
				draw_line(ctr + Vector2(0, 4), ctr + Vector2(0, 12), ink, 2.5)
			"book":
				draw_rect(Rect2(ctr + Vector2(-12, -9), Vector2(11, 18)), ink, false, 2.5)
				draw_rect(Rect2(ctr + Vector2(1, -9), Vector2(11, 18)), ink, false, 2.5)
				draw_line(ctr + Vector2(-9, -3), ctr + Vector2(-4, -3), ink, 1.5)
				draw_line(ctr + Vector2(4, -3), ctr + Vector2(9, -3), ink, 1.5)
				draw_line(ctr + Vector2(-9, 2), ctr + Vector2(-4, 2), ink, 1.5)
				draw_line(ctr + Vector2(4, 2), ctr + Vector2(9, 2), ink, 1.5)
			"map":
				var pts := PackedVector2Array([ctr + Vector2(-13, -8), ctr + Vector2(-4, -11), ctr + Vector2(4, -8), ctr + Vector2(13, -11),
					ctr + Vector2(13, 9), ctr + Vector2(4, 12), ctr + Vector2(-4, 9), ctr + Vector2(-13, 12), ctr + Vector2(-13, -8)])
				draw_polyline(pts, ink, 2.5, true)
				draw_line(ctr + Vector2(-4, -11), ctr + Vector2(-4, 9), ink, 1.5)
				draw_line(ctr + Vector2(4, -8), ctr + Vector2(4, 12), ink, 1.5)
			"bag":   # a tied sack
				var sack := PackedVector2Array([ctr + Vector2(-6, -7), ctr + Vector2(6, -7), ctr + Vector2(12, 3), ctr + Vector2(11, 10),
					ctr + Vector2(6, 13), ctr + Vector2(-6, 13), ctr + Vector2(-11, 10), ctr + Vector2(-12, 3), ctr + Vector2(-6, -7)])
				draw_polyline(sack, ink, 2.5, true)
				draw_line(ctr + Vector2(-7, -7), ctr + Vector2(7, -7), ink, 3.0)
				draw_line(ctr + Vector2(-4, -8), ctr + Vector2(-7, -13), ink, 2.0)
				draw_line(ctr + Vector2(4, -8), ctr + Vector2(7, -13), ink, 2.0)
			"rast":   # a small campfire: two crossed logs and a flame
				draw_line(ctr + Vector2(-12, 11), ctr + Vector2(10, 5), ink, 3.5)
				draw_line(ctr + Vector2(12, 11), ctr + Vector2(-10, 5), ink, 3.5)
				var flame := PackedVector2Array([ctr + Vector2(0, -13), ctr + Vector2(6, -3), ctr + Vector2(5, 4), ctr + Vector2(0, 6),
					ctr + Vector2(-5, 4), ctr + Vector2(-6, -3)])
				draw_colored_polygon(flame, Color("#e8a040") if hot else Color("#c8843a"))
				draw_circle(ctr + Vector2(0, 1), 2.5, Color("#f6e0a0"))
			_:
				for i in 8:
					var a := TAU * i / 8.0
					draw_line(ctr + Vector2(cos(a), sin(a)) * 8, ctr + Vector2(cos(a), sin(a)) * 13, ink, 4.0)
				draw_circle(ctr, 9, ink)
				draw_circle(ctr, 4, Color("#3a2a1c"))
		if badge:
			draw_circle(ctr + Vector2(R * 0.72, -R * 0.72), 6, Color("#2a1f15"))
			draw_circle(ctr + Vector2(R * 0.72, -R * 0.72), 4.5, UiKit.GOLD)
		var f := UiKit.font("bold")
		var sz := f.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		draw_string(f, Vector2((size.x - sz.x) / 2.0, R * 2 + 20), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, key_color)


## The objective line once Chapter 1's quests are done: point at the Duel Hall instead of a dead end.
func _after_chapter_text() -> String:
	if not c.quests_done.has("q_venn"):
		return "The chapter is complete. More to come."
	if c.has_flag("eichwald_done"):   # 0.71: the end of the Eichwald, until the Aschenberg's quests come
		return "The Eichwald is done for now. The Moss-Wives' old path from the grotto climbs the Aschenberg: its story comes in the next update."
	if c.has_flag("eisenfurt_done"):
		return "Eisenfurt is done. The forest road from Bell-Founders' Row leads into the deep Eichwald, to Zark's toll gate."
	if not DuelHall.joined(c):
		return "Chapter 1 is complete. Take the barge on Mühlbach Quay to Eisenfurt: the Duel Hall is there, and the bridge into the city is open (Chapter 2)."
	if DuelHall.cleared(c):
		return "Großmeister of Eisenfurt: the ladder is yours. Cross the bridge from Eisenfurt Quay and explore Chapter 2."
	return "Climb the Duel Hall ladder in Eisenfurt: you are %s." % DuelHall.title(c)
