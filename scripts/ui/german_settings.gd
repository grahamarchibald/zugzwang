class_name GermanSettings
extends VBoxContainer
## The German reader's settings as rows of < value > buttons: starting level, pace and help. Edits `settings`
## (a CharacterData.german dictionary) in place and calls `on_change` after each change.

const LEVEL_NAMES := ["Off (English only)", "Beginner (A0)", "A1 (default)", "A2", "B1"]
const LEVEL_HELP := [
	"The story stays in English.",
	"New to German: the first words arrive slowly as the story goes on.",
	"You know the basics: simple words are German from the start, more arrive as you play.",
	"You know everyday German: more words and whole lines from the start.",
	"Most of the German in Chapter 1 is there from the start.",
]
const PACE_NAMES := ["Gentle", "Normal", "Quick"]
const HELP_NAMES := ["Less (English once, on hover)", "More (English under German lines)"]
const COLOR_NAMES := ["Known · learning · new", "Gender: der · die · das"]

var settings: Dictionary
var on_change: Callable
var _values: Dictionary = {}
var _help_l: Label


func _init(p_settings: Dictionary, p_on_change: Callable = Callable(), font_size: int = 15) -> void:
	settings = p_settings
	on_change = p_on_change
	add_theme_constant_override("separation", 6)
	add_child(UiKit.label("Learn German as you play", font_size + 3))
	for spec: Array in [["German", "level", LEVEL_NAMES, -1], ["Pace", "pace", PACE_NAMES, 0], ["Help", "help", HELP_NAMES, 0],
			["Colours", "colors", COLOR_NAMES, 0]]:
		var r := UiKit.hbox(8)
		var l := UiKit.label(spec[0], font_size, UiKit.MUTED)
		l.custom_minimum_size.x = 72
		r.add_child(l)
		r.add_child(UiKit.button("<", _cycle.bind(spec[1], spec[2], spec[3], -1), 36))
		var v := UiKit.label("", font_size)
		v.custom_minimum_size.x = 250
		r.add_child(v)
		_values[spec[1]] = [v, spec[2], spec[3]]
		r.add_child(UiKit.button(">", _cycle.bind(spec[1], spec[2], spec[3], 1), 36))
		add_child(r)
	_help_l = UiKit.wrap_label("", font_size - 2, UiKit.MUTED)
	_help_l.custom_minimum_size.x = 380
	add_child(_help_l)
	_show()


func _cycle(k: String, names: Array, first: int, dir: int) -> void:
	var i := int(settings.get(k, first)) - first
	settings[k] = posmod(i + dir, names.size()) + first
	_show()
	if on_change.is_valid():
		on_change.call()


func _show() -> void:
	for k: String in _values:
		var entry: Array = _values[k]
		(entry[0] as Label).text = entry[1][clampi(int(settings.get(k, entry[2])) - int(entry[2]), 0, entry[1].size() - 1)]
	var colours := "German words are coloured by how well you know them: known green, learning orange, new purple."
	if int(settings.get("colors", 0)) == 1:
		colours = "German words are coloured by gender: der blue, die red, das green, plural brown."
	var lvl := int(settings.get("level", -1))
	var start := ""
	if lvl >= 0:
		start = " The %d most common German words start known, the next %d learning." % [Deutsch.KNOWN_RANK[lvl],
			Deutsch.LEARNING_RANK[lvl] - Deutsch.KNOWN_RANK[lvl]]
	_help_l.text = LEVEL_HELP[clampi(lvl + 1, 0, LEVEL_HELP.size() - 1)] + start \
		+ "  " + colours + " Click a word to look it up; right-click to change its colour."
