class_name VisualSettings
extends VBoxContainer
## The Visuals half of Settings (0.35): painted or drawn figures, fullscreen, screen shake and the battle speed you
## last chose, saved in user://settings.cfg [visuals] (the figures stay under [art], see ArtFigure.set_library).

const CFG := "user://settings.cfg"
const SPEEDS := [1.0, 2.0, 4.0]


static func get_value(key: String, default: Variant) -> Variant:
	var cfg := ConfigFile.new()
	return cfg.get_value("visuals", key, default) if cfg.load(CFG) == OK else default


static func set_value(key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CFG)
	cfg.set_value("visuals", key, value)
	cfg.save(CFG)


static func shake_on() -> bool:
	return bool(get_value("shake", true))


## 0.48: play the foes' turns (and your own) faster than the battle speed.
static func fast_foes() -> bool:
	return bool(get_value("fast_foes", false))


static func fast_self() -> bool:
	return bool(get_value("fast_self", false))


## The speed battles start at: whatever you last picked with the Speed button.
static func battle_speed() -> float:
	var v := float(get_value("battle_speed", 1.0))
	return v if v in SPEEDS else 1.0


func _init(text_color: Color = UiKit.TEXT) -> void:
	add_theme_constant_override("separation", 6)
	_check("painted", "Painted figures (off shows the drawn woodcut figures)", ArtFigure.use_library, text_color,
		func(on: bool): ArtFigure.set_library(on))
	var full := _check("fullscreen", "Fullscreen (also F11)", _is_fullscreen(), text_color,
		func(on: bool):
			if on != _is_fullscreen():
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_MAXIMIZED))
	full.disabled = DisplayServer.get_name() == "headless"
	_check("shake", "Screen shake on heavy hits", shake_on(), text_color, func(on: bool): set_value("shake", on))
	_check("fast_foes", "Quick enemy turns (foes' moves play 4× faster)", fast_foes(), text_color, func(on: bool): set_value("fast_foes", on))
	_check("fast_self", "Quick own actions (your moves play 3× faster)", fast_self(), text_color, func(on: bool): set_value("fast_self", on))
	add_child(UiKit.label("Battle speed to start at", 15, text_color))
	var pick := OptionButton.new()
	pick.name = "battle_speed"
	for sp: float in SPEEDS:
		pick.add_item("%dx" % int(sp))
	pick.selected = SPEEDS.find(battle_speed())
	pick.item_selected.connect(func(i: int): set_value("battle_speed", SPEEDS[i]))
	pick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(pick)
	var hint := UiKit.label("The Speed button in a fight changes this too.", 13, UiKit.MUTED)
	add_child(hint)


func _check(id: String, text: String, on: bool, text_color: Color, cb: Callable) -> CheckBox:
	var box := CheckBox.new()
	box.name = id
	box.text = text
	box.button_pressed = on
	box.add_theme_color_override("font_color", text_color)
	box.toggled.connect(cb)
	add_child(box)
	return box


static func _is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
