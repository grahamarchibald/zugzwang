class_name SettingsView
extends HBoxContainer
## The Settings page (0.57), one for the journal's Settings tab and the title screen: Sound, Visuals and a Controls
## list of every key, so nothing has to be remembered from a tooltip.

## [key, what it does] rows, grouped. Keep in step with World._unhandled_key_input and Battle._unhandled_input.
const CONTROLS := [
	["Walking about", [
		["Click, WASD, arrows", "walk"],
		["E, Space, Enter", "talk, or use a door"],
		["J", "journal: quests, words, settings"],
		["T", "hero: stats, talents, gear, abilities"],
		["B", "bag (L locks the item under the mouse)"],
		["M", "map"],
		["R", "Rast: rest over German words"],
		["H", "hearth stone: home to your inn"],
		["Esc", "close a window, or open the menu"],
		["F11", "fullscreen on or off"],
	]],
	["In a fight", [
		["1 – 9, 0, -, =", "the action bar, left to right"],
		["Q W E R A S D F", "more actions on a long bar"],
		["Tab", "next foe to aim at"],
		["K", "spellbook (abilities and talents)"],
		["T", "your hero, to look at"],
		["L", "the big chronicle"],
		["G", "auto-finish an easy fight"],
	]],
]


func _init(text_color: Color = UiKit.TEXT, compact := false) -> void:
	add_theme_constant_override("separation", 28 if compact else 40)
	var snd := UiKit.vbox(10)
	snd.custom_minimum_size.x = 300
	add_child(snd)
	var head := UiKit.label("Sound", 22, UiKit.ACCENT)
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.tooltip_text = "Each area has its own tune and sounds: surf and gulls on the quay and the cliffs, birds in the fields and woods, the fire in the Tatzelwurm, dripping water underground. Fights have their own music, and bosses louder."
	snd.add_child(head)
	snd.add_child(SoundSettings.new())
	snd.add_child(SupportRow.new())
	var vis := UiKit.vbox(10)
	vis.custom_minimum_size.x = 240
	add_child(vis)
	vis.add_child(UiKit.label("Visuals", 22, UiKit.ACCENT))
	vis.add_child(VisualSettings.new(text_color))
	add_child(controls(text_color))


## The keys, as one aligned two-column list with a heading row per group.
static func controls(text_color: Color = UiKit.TEXT) -> Control:
	var v := UiKit.vbox(6)
	v.name = "Controls"
	v.add_child(UiKit.label("Controls", 22, UiKit.ACCENT))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 2)
	v.add_child(grid)
	for group: Array in CONTROLS:
		var head := UiKit.label(String(group[0]), 14, UiKit.MUTED)
		head.add_theme_font_override("font", UiKit.font("bold"))
		grid.add_child(head)
		grid.add_child(Control.new())
		for row: Array in group[1]:
			var key := UiKit.label(String(row[0]), 13, UiKit.ACCENT)
			key.add_theme_font_override("font", UiKit.font("bold"))
			grid.add_child(key)
			grid.add_child(UiKit.label(String(row[1]), 13, text_color))
	return v
