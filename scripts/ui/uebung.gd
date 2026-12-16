class_name Uebung
extends PopupPanel
## Übung: a short practice round over German words the hero has met. Shows a German word (with its article,
## in its colour) and four English meanings; a right answer counts as extra sightings, a wrong one pulls the word
## back to "learning" (Deutsch.practice_answer). Opened from the Journal's Words tab and the battle victory screen
## (`prefer`: the words from that fight).
##
## Rast (`rast` = true, opened from the world HUD when hurt): the same round as a rest. Each right answer restores
## health and mana (CharacterData.rast_gain, more on a streak); a wrong one restores nothing. Ends early once rested.

const QUESTIONS := 5

var c: CharacterData
var on_done: Callable
var _round: Array = []
var _at := 0
var _score := 0
var rast := false
var _streak := 0
var _healed := 0
var _box: VBoxContainer
var _rng := RandomNumberGenerator.new()


static func open(parent: Node, p_c: CharacterData, prefer: Array = [], p_on_done: Callable = Callable()) -> Uebung:
	var u := Uebung.new()
	u.c = p_c
	u.on_done = p_on_done
	parent.add_child(u)
	u.start(prefer)
	return u


static func open_rast(parent: Node, p_c: CharacterData, p_on_done: Callable = Callable()) -> Uebung:
	var u := Uebung.new()
	u.c = p_c
	u.on_done = p_on_done
	u.rast = true
	parent.add_child(u)
	u.start()
	return u


func _init() -> void:
	add_theme_stylebox_override("panel", UiKit._box(UiKit.PANEL, UiKit.BORDER, 10, 18, 2))
	_box = UiKit.vbox(10)
	_box.custom_minimum_size = Vector2(440, 0)
	add_child(_box)
	popup_hide.connect(func():
		if on_done.is_valid():
			on_done.call()
		queue_free())


func start(prefer: Array = []) -> void:
	_rng.randomize()
	_round = Deutsch.rast_round(c, QUESTIONS, _rng) if rast else Deutsch.practice_round(c, QUESTIONS, _rng, prefer)
	_at = 0
	_score = 0
	_streak = 0
	_healed = 0
	_show_question()


func _clear() -> void:
	for child in _box.get_children():
		child.queue_free()


func _title() -> void:
	var t := UiKit.label("Rast" if rast else "Übung", 26, UiKit.ACCENT)
	t.add_theme_font_override("font", UiKit.font("body"))
	_box.add_child(t)
	if rast:
		_box.add_child(UiKit.wrap_label("Sit down, breathe, and go over your words. Each right answer restores health and mana, more for every right answer in a row. A wrong answer restores nothing.", 14, UiKit.MUTED))
		_box.add_child(_vitals())


## Rast: the hero's health (and mana) as they recover.
func _vitals() -> Control:
	var s := c.final_stats()
	var max_hp := int(s["max_hp"])
	var hp := UiKit.bar(Color("#4f8f2e"), 22)
	UiKit.set_bar(hp, roundi(max_hp * c.hp_frac), max_hp, "%d / %d HP" % [roundi(max_hp * c.hp_frac), max_hp])
	var box := UiKit.vbox(4)
	box.add_child(hp)
	if c.uses_mana():
		var mx := int(s["resource_max"])
		var mana := UiKit.bar(Color("#3a6fb0"), 14)
		UiKit.set_bar(mana, roundi(mx * c.mana_frac), mx, "")
		box.add_child(mana)
	if _streak > 1:
		box.add_child(UiKit.label("Streak: %d  ·  next right answer restores %d%%" % [_streak, roundi(CharacterData.rast_gain(_streak + 1) * 100)], 13, UiKit.GOLD))
	return box


func _show_question() -> void:
	_clear()
	_title()
	if _round.is_empty():
		_box.add_child(UiKit.wrap_label("Meet some German words first: they appear in the story and in battle once German reader mode is on.", 16, UiKit.TEXT))
		var db := UiKit.button(Deutsch.ui(c, "Done"), hide, 140)
		db.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_box.add_child(db)
		_center()
		return
	var q: Dictionary = _round[_at]
	var e: Dictionary = q["entry"]
	_box.add_child(UiKit.label("%d / %d  ·  What does this mean?" % [_at + 1, _round.size()], 14, UiKit.MUTED))
	var shown := Deutsch.with_article(c, e)
	var word := UiKit.label(shown, 30, Color(Deutsch.color(c, e)))
	word.add_theme_font_override("font", UiKit.font("body"))
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(word)
	var ipa := Deutsch.ipa(c, e)
	var say := UiKit.hbox(10)
	say.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(say)
	if ipa != "":
		var l := UiKit.label("/%s/" % ipa, 17, UiKit.MUTED)
		l.add_theme_font_override("font", UiKit.font("body"))
		say.add_child(l)
	if Speech.available():
		say.add_child(UiKit.button("▶ Hear it", func(): Speech.say(shown), 100))
		Speech.say(shown)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_box.add_child(grid)
	var buttons: Array = []
	for i in q["options"].size():
		var b := UiKit.button(String(q["options"][i]), _answer.bind(i, buttons), 210)
		b.custom_minimum_size.y = 40
		grid.add_child(b)
		buttons.append(b)
	_center()


func _answer(i: int, buttons: Array) -> void:
	var q: Dictionary = _round[_at]
	var right: bool = i == int(q["answer"])
	Deutsch.practice_answer(c, q["entry"], right)
	var gained := 0
	if right:
		_score += 1
	if rast:
		_streak = _streak + 1 if right else 0
		if right:
			gained = c.rest_by(CharacterData.rast_gain(_streak))
			_healed += gained
			Sfx.play("heal")
	for j in buttons.size():
		var b: Button = buttons[j]
		b.disabled = true
		if j == int(q["answer"]):
			b.add_theme_color_override("font_disabled_color", Color("#7fd18a"))
		elif j == i:
			b.add_theme_color_override("font_disabled_color", Color("#e07a6a"))
	var text := Deutsch.ui(c, "Right!") if right else "%s  %s" % [Deutsch.ui(c, "Not quite."), q["options"][q["answer"]]]
	if rast:
		text += ("   +%d HP" % gained) if right else "   (no rest from this one)"
	var fb := UiKit.label(text, 18, UiKit.GOOD if right else UiKit.BAD)
	_box.add_child(fb)
	var last := _at + 1 >= _round.size() or (rast and c.is_rested())
	var nb := UiKit.button(Deutsch.ui(c, "Done") if last else Deutsch.ui(c, "Next word"), _next, 180)
	nb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(nb)
	_center()


func _next() -> void:
	_at += 1
	if _at < _round.size() and not (rast and c.is_rested()):
		_show_question()
		return
	_clear()
	_title()
	_box.add_child(UiKit.label("%d of %d right." % [_score, _at], 22, UiKit.TEXT))
	if rast:
		var how := "You are fully rested." if c.is_rested() else ("You rested: +%d HP." % _healed if _healed > 0 else "Your mind would not settle: no health restored.")
		_box.add_child(UiKit.label(how, 18, UiKit.GOOD if _healed > 0 else UiKit.BAD))
	_box.add_child(UiKit.wrap_label("Right answers count as extra sightings; missed words go back to orange.", 14, UiKit.MUTED))
	var row := UiKit.hbox(8)
	_box.add_child(row)
	if not (rast and c.is_rested()):
		row.add_child(UiKit.button("Rest again" if rast else "Again", func(): start(), 120))
	row.add_child(UiKit.button(Deutsch.ui(c, "Done"), hide, 120))
	_center()


func _center() -> void:
	var vp := get_parent().get_viewport().get_visible_rect().size
	reset_size()
	var s := Vector2i(_box.get_combined_minimum_size()) + Vector2i(40, 40)
	s.y = maxi(s.y, 260)
	popup(Rect2i(Vector2i((Vector2i(vp) - s) / 2), s))
