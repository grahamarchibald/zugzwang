class_name SoundSettings
extends VBoxContainer
## Three volume sliders (music, ambience, effects), saved in user://settings.cfg. Used on the main menu and in the
## Journal's Sound tab.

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


func _volume(which: String) -> float:
	match which:
		"music":
			return Music.music_volume
		"ambience":
			return Music.ambience_volume
	return Music.effects_volume
