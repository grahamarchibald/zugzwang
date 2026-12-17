class_name SoundSettings
extends VBoxContainer
## Three volume sliders (music, ambience, effects) and the German voice for "Hear it" (see Speech), saved in
## user://settings.cfg. Used on the main menu and in the Journal's Sound tab.

const ROWS := [["music", "Music"], ["ambience", "Ambience (surf, wind, birds)"], ["effects", "Sound effects"]]


func _init(text_color: Color = UiKit.TEXT) -> void:
	Music.load_settings()
	add_theme_constant_override("separation", 6)
	for row: Array in ROWS:
		var which: String = row[0]
		add_child(UiKit.label(row[1], 15, text_color))
		var line := UiKit.hbox(10)
		add_child(line)
		var s := HSlider.new()
		s.name = which
		s.min_value = 0
		s.max_value = 100
		s.step = 5
		s.custom_minimum_size = Vector2(240, 22)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.value = _volume(which) * 100.0
		var pct := UiKit.label("%d%%" % int(s.value), 14, text_color)
		pct.custom_minimum_size.x = 44
		s.value_changed.connect(func(v: float):
			Music.set_volume(which, v / 100.0)
			Music.save_settings()
			pct.text = "%d%%" % int(v))
		if which == "effects":
			s.drag_ended.connect(func(_changed: bool): Sfx.play("click"))
		line.add_child(s)
		line.add_child(pct)
	_voice_rows(text_color)
	var look := CheckBox.new()
	look.name = "painted"
	look.text = "Painted figures (new art; off shows the drawn figures)"
	look.button_pressed = ArtFigure.use_library
	look.add_theme_color_override("font_color", text_color)
	look.toggled.connect(func(on: bool): ArtFigure.set_library(on))
	add_child(look)


func _voice_rows(text_color: Color) -> void:
	Speech.load_settings()
	add_child(UiKit.label("German voice (\"Hear it\")", 15, text_color))
	var line := UiKit.hbox(10)
	add_child(line)
	var pick := OptionButton.new()
	pick.name = "voice"
	var sys := Speech.computer_voice()
	pick.add_item("Built-in German recordings")
	pick.add_item(("This computer's voice: %s" % sys["name"]) if not sys.is_empty() else "This computer's voice (none in German)")
	pick.set_item_disabled(1, sys.is_empty())
	pick.selected = 1 if Speech.mode == "computer" and not sys.is_empty() else 0
	pick.item_selected.connect(func(i: int): Speech.set_mode(Speech.MODES[i]))
	line.add_child(pick)
	line.add_child(UiKit.button("▶ Test", func(): Speech.say(Speech.TEST), 90))
	var hint := UiKit.label("A Mac can speak German more naturally: System Settings → Accessibility → Spoken Content → " +
		"System Voice → Manage Voices → German → Anna (or Petra), then restart the game and pick it here.", 13, UiKit.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 300
	add_child(hint)


func _volume(which: String) -> float:
	match which:
		"music":
			return Music.music_volume
		"ambience":
			return Music.ambience_volume
	return Music.effects_volume
