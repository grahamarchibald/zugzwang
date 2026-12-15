class_name WordCard
extends PopupPanel
## A small card for one German word, opened by clicking the word in any reader text: the word with its article,
## the English, how often you've met it, and buttons to mark it Known, Learning or New (its colour in the text).
## Attach one to a RichTextLabel whose text comes from Deutsch (links "w<id>").

var c: CharacterData
var on_change: Callable
var _box: VBoxContainer


static func attach(rtl: RichTextLabel, p_c: CharacterData, p_on_change: Callable = Callable()) -> WordCard:
	var card := WordCard.new()
	card.c = p_c
	card.on_change = p_on_change
	rtl.meta_underlined = false
	rtl.add_child(card)
	rtl.meta_clicked.connect(card._on_meta)
	return card


func _init() -> void:
	add_theme_stylebox_override("panel", UiKit._box(UiKit.PANEL, UiKit.BORDER, 8, 14, 2))
	_box = UiKit.vbox(6)
	add_child(_box)


func _on_meta(meta: Variant) -> void:
	var s := String(meta)
	if c == null or not s.begins_with("w") or not s.substr(1).is_valid_int():
		return
	var e := Deutsch.entry(int(s.substr(1)))
	if e.is_empty():
		return
	show_word(e, Vector2i(get_parent().get_viewport().get_mouse_position()))


func show_word(e: Dictionary, at: Vector2i) -> void:
	for child in _box.get_children():
		child.queue_free()
	var st := Deutsch.status(c, e)
	var title := UiKit.label(Deutsch.with_article(c, e), 26, Color(Deutsch.STATUS_COLORS[st]))
	title.add_theme_font_override("font", UiKit.font("body"))   # keep German capitals (nouns) as written
	_box.add_child(title)
	_box.add_child(UiKit.label(String(e["gloss"]), 18))
	var info := "%s  ·  met %d×" % [e.get("cefr", "A1"), int(c.de_seen.get(Deutsch.key(e), 0))]
	if e.has("sg"):
		info += "  ·  one: %s" % e["sg"]
	_box.add_child(UiKit.label(info, 14, UiKit.MUTED))
	var row := UiKit.hbox(6)
	_box.add_child(row)
	for s: String in Deutsch.STATUSES:
		var b := UiKit.button(("✓ " if s == st else "") + Deutsch.STATUS_NAMES[s], _mark.bind(e, s), 104)
		b.add_theme_color_override("font_color", Color(Deutsch.STATUS_COLORS[s]).lightened(0.45))
		b.add_theme_color_override("font_hover_color", Color(Deutsch.STATUS_COLORS[s]).lightened(0.65))
		row.add_child(b)
	_box.add_child(UiKit.label("Click any German word to look it up.", 13, UiKit.MUTED))
	var vp := get_parent().get_viewport().get_visible_rect().size
	reset_size()
	var size_now := Vector2i(get_contents_minimum_size()) + Vector2i(28, 28)
	var pos := at + Vector2i(14, 14)
	pos.x = clampi(pos.x, 4, maxi(4, int(vp.x) - size_now.x - 4))
	pos.y = clampi(pos.y, 4, maxi(4, int(vp.y) - size_now.y - 4)) if pos.y + size_now.y < int(vp.y) else maxi(4, at.y - size_now.y - 8)
	popup(Rect2i(pos, size_now))


func _mark(e: Dictionary, s: String) -> void:
	Deutsch.set_status(c, e, s)
	hide()
	if c == Game.character:
		Game.save()
	if on_change.is_valid():
		on_change.call()
