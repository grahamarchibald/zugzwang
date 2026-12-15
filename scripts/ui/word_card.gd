class_name WordCard
extends PopupPanel
## Looking up German words in any reader text (links "w<id>" from Deutsch), like a subtitle reader:
## - left-click a word: a card with the word and its article, gender, pronunciation (IPA, and "Hear it" when the
##   computer has a German voice), the English, how common it is, how often you've met it, and buttons to mark it
##   Known, Learning or New;
## - right-click a word: cycle its colour, green (known) -> orange (learning) -> purple (new) -> green.
## Attach one to each RichTextLabel; `on_change` redraws the text after a word's status changes.

var c: CharacterData
var on_change: Callable
var _box: VBoxContainer
var _hover := ""   # the word link under the mouse, for right-clicks
static var _voice: Variant = null   # the German voice, looked up once


static func attach(rtl: RichTextLabel, p_c: CharacterData, p_on_change: Callable = Callable()) -> WordCard:
	var card := WordCard.new()
	card.c = p_c
	card.on_change = p_on_change
	rtl.meta_underlined = false
	rtl.add_child(card)
	rtl.meta_clicked.connect(card._on_meta)
	rtl.meta_hover_started.connect(func(m: Variant): card._hover = String(m))
	rtl.meta_hover_ended.connect(func(m: Variant):
		if card._hover == String(m):
			card._hover = "")
	rtl.gui_input.connect(card._on_rtl_input.bind(rtl))
	return card


## A German voice for "Hear it", or "" when the computer has none.
static func german_voice() -> String:
	if _voice == null:
		_voice = ""
		if ProjectSettings.get_setting("audio/general/text_to_speech", false) and DisplayServer.get_name() != "headless":
			var voices := DisplayServer.tts_get_voices_for_language("de")
			if voices.size() > 0:
				_voice = voices[0]
	return _voice


func _init() -> void:
	add_theme_stylebox_override("panel", UiKit._box(UiKit.PANEL, UiKit.BORDER, 8, 14, 2))
	_box = UiKit.vbox(5)
	add_child(_box)


static func _entry_for(meta: String) -> Dictionary:
	if not meta.begins_with("w") or not meta.substr(1).is_valid_int():
		return {}
	return Deutsch.entry(int(meta.substr(1)))


func _on_meta(meta: Variant) -> void:
	var e := _entry_for(String(meta))
	if c != null and not e.is_empty():
		show_word(e, Vector2i(get_parent().get_viewport().get_mouse_position()))


func _on_rtl_input(event: InputEvent, rtl: RichTextLabel) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_RIGHT:
		return
	var e := _entry_for(_hover)
	if c == null or e.is_empty():
		return
	rtl.accept_event()
	Deutsch.cycle_status(c, e)
	_changed()


func show_word(e: Dictionary, at: Vector2i) -> void:
	for child in _box.get_children():
		child.queue_free()
	var st := Deutsch.status(c, e)
	var shown := Deutsch.with_article(c, e)
	var title := UiKit.label(shown, 26, Color(Deutsch.STATUS_COLORS[st]))
	title.add_theme_font_override("font", UiKit.font("body"))   # keep German capitals (nouns) as written
	_box.add_child(title)
	var g := String(e.get("g", ""))
	if Deutsch.female(c) and e.has("de_f"):
		g = "f"
	if Deutsch.GENDER_NAMES.has(g):
		var art: String = "die" if g == "pl" else Deutsch.ARTICLES[g]
		_box.add_child(UiKit.label("%s  ·  %s" % [Deutsch.GENDER_NAMES[g], art], 15, Color(Deutsch.GENDER_COLORS[g])))
	var say := UiKit.hbox(10)
	_box.add_child(say)
	var ipa := Deutsch.ipa(c, e)
	if ipa != "":
		var l := UiKit.label("/%s/" % ipa, 18, UiKit.TEXT)
		l.add_theme_font_override("font", UiKit.font("body"))
		say.add_child(l)
	var voice := german_voice()
	if voice != "":
		say.add_child(UiKit.button("▶ Hear it", func(): DisplayServer.tts_speak(shown, voice, 70, 1.0, 0.85), 100))
	_box.add_child(UiKit.label(String(e["gloss"]), 19))
	var facts: Array = []
	var r := int(e.get("freq", 0))
	facts.append(("common: #%s" % _thousands(r)) if r > 0 else "rare word")
	facts.append(String(e.get("cefr", "A1")))
	facts.append("met %d×" % int(c.de_seen.get(Deutsch.key(e), 0)))
	if e.has("sg"):
		facts.append("one: %s" % e["sg"])
	_box.add_child(UiKit.label("  ·  ".join(facts), 14, UiKit.MUTED))
	var row := UiKit.hbox(6)
	_box.add_child(row)
	for s: String in Deutsch.STATUSES:
		var b := UiKit.button(("✓ " if s == st else "") + Deutsch.STATUS_NAMES[s], _mark.bind(e, s), 104)
		b.add_theme_color_override("font_color", Color(Deutsch.STATUS_COLORS[s]).lightened(0.45))
		b.add_theme_color_override("font_hover_color", Color(Deutsch.STATUS_COLORS[s]).lightened(0.65))
		row.add_child(b)
	_box.add_child(UiKit.label("Right-click any German word to change its colour.", 13, UiKit.MUTED))
	var vp := get_parent().get_viewport().get_visible_rect().size
	reset_size()
	var size_now := Vector2i(get_contents_minimum_size()) + Vector2i(28, 28)
	var pos := at + Vector2i(14, 14)
	pos.x = clampi(pos.x, 4, maxi(4, int(vp.x) - size_now.x - 4))
	pos.y = clampi(pos.y, 4, maxi(4, int(vp.y) - size_now.y - 4)) if pos.y + size_now.y < int(vp.y) else maxi(4, at.y - size_now.y - 8)
	popup(Rect2i(pos, size_now))


static func _thousands(n: int) -> String:
	var s := str(n)
	return s if s.length() <= 3 else s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3)


func _mark(e: Dictionary, s: String) -> void:
	Deutsch.set_status(c, e, s)
	hide()
	_changed()


func _changed() -> void:
	if c == Game.character:
		Game.save()
	if on_change.is_valid():
		on_change.call()
