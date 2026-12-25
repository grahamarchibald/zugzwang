extends Control
## Title screen: Continue (the character played last), the character list (up to SaveSystem.SLOTS heroes, each with
## Play and Delete; an empty slot offers New character: name and looks; the class is chosen in the story), Sound, Quit.

var _name_edit: LineEdit
var _menu_box: VBoxContainer
var _new_game_box: VBoxContainer
var _title_box: VBoxContainer
var _menu_panel: PanelContainer
var _new_panel: PanelContainer
var _settings_panel: PanelContainer
var _preview: ArtFigure
var _slots_box: VBoxContainer
var _continue_btn: Button
var _slot_label: Label
## The slot a new character will be saved in.
var _new_slot := 1
## The slot whose Delete was pressed once (press again to confirm), or 0.
var _confirm_delete := 0
var _difficulty := Difficulty.DEFAULT
var _diff_buttons := {}
var _diff_blurb: Label
var _playtest: PlaytestPanel
const SKINS := ["#f1d2b6", "#e8c39e", "#d9b08c", "#c99872", "#9a6a46", "#7a5236", "#5a3a26"]
const HAIRS := ["#2a1d14", "#5a3a22", "#7a4a2a", "#a0622c", "#c0803a", "#d8b468", "#ecd9a0", "#8a2a1e", "#9a9a9a", "#e8e4dc"]
const BUILDS := [["m", "Masculine"], ["f", "Feminine"]]
const STYLES := [["short", "Short"], ["cropped", "Cropped"], ["long", "Long"], ["ponytail", "Ponytail"], ["braid", "Braid"],
	["braids", "Two braids"], ["bun", "Bun"], ["curly", "Curly"],
	["bob", "Shoulder bob"], ["low_bun", "Low bun"], ["topknot", "Topknot"], ["half_up", "Half-up"],
	["crown_braid", "Crown braid"], ["warrior_braids", "Warrior braids"], ["waves", "Loose waves"],
	["long_curls", "Long curls"], ["swept_back", "Swept back"], ["tousled", "Tousled"]]
const DEFAULT_STYLE := {"m": "short", "f": "long"}
const BEARDS := [["none", "None"], ["stubble", "Stubble"], ["short", "Short beard"], ["full", "Full beard"], ["moustache", "Moustache"]]
## Option rows: label, appearance key, choices ([value, name] pairs or colours).
const LOOK_ROWS := [["Build", "build", BUILDS], ["Hairstyle", "hair_style", STYLES], ["Hair colour", "hair", HAIRS],
	["Beard", "beard", BEARDS], ["Skin", "skin", SKINS]]
var _pick := {"build": 0, "hair_style": 0, "hair": 1, "beard": 0, "skin": 1}
var _value_labels := {}
var _german := {"level": 1, "pace": 1, "help": 1, "colors": 0}


## "Version 0.62" from project.godot's application/config/version.
static func version_text() -> String:
	return "Version " + String(ProjectSettings.get_setting("application/config/version", "?"))


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(Scenery.new("menu"))
	Music.play("title", "surf", 0.45)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	# 0.62: the build's version in the corner, so you can tell which download you are playing.
	var ver := UiKit.label(version_text(), 14, Color("#f8ecd0", 0.8))
	ver.name = "Version"
	ver.add_theme_color_override("font_outline_color", Color("#2e2318"))
	ver.add_theme_constant_override("outline_size", 4)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ver)
	var root := UiKit.vbox(18)
	center.add_child(root)

	_title_box = UiKit.vbox(2)
	root.add_child(_title_box)
	var title := UiKit.label("Zugzwang", 64, Color("#f8ecd0"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color("#2e2318"))
	title.add_theme_constant_override("outline_size", 10)
	_title_box.add_child(title)
	var sub := UiKit.label("Chapter I · Lights on the Rocks", 22, Color("#f8ecd0"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_outline_color", Color("#2e2318"))
	sub.add_theme_constant_override("outline_size", 6)
	_title_box.add_child(sub)

	_menu_panel = UiKit.framed_panel(18)
	_menu_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(_menu_panel)
	_menu_box = UiKit.vbox(10)
	_menu_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu_panel.add_child(_menu_box)
	_continue_btn = UiKit.button("Continue", func(): Game.continue_game(SaveSystem.last_played_slot()), 360)
	_continue_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_menu_box.add_child(_continue_btn)
	_slots_box = UiKit.vbox(6)
	_menu_box.add_child(_slots_box)
	# 0.57: Settings open as their own window over the title (they used to unfold inside the menu and ran off
	# the bottom of a 720-high screen, hiding Visuals and Quit).
	_menu_box.add_child(UiKit.button("Settings", func(): _show_settings(true), 360))
	_menu_box.add_child(UiKit.button("Quit", func(): get_tree().quit(), 360))
	for b in _menu_box.get_children():
		if b is Button:
			b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_refresh_slots()

	_settings_panel = UiKit.framed_panel(16)
	_settings_panel.name = "SettingsPanel"
	_settings_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_settings_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_settings_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sv := UiKit.vbox(12)
	_settings_panel.add_child(sv)
	var head := UiKit.hbox(10)
	sv.add_child(head)
	head.add_child(UiKit.label("Settings", 26, UiKit.ACCENT))
	head.add_child(UiKit.spacer())
	head.add_child(UiKit.button("Close", func(): _show_settings(false), 110))
	sv.add_child(SettingsView.new(UiKit.TEXT, true))
	_settings_panel.visible = false
	add_child(_settings_panel)

	_new_panel = UiKit.framed_panel(14)
	root.add_child(_new_panel)
	_build_new_game(_new_panel)
	_new_panel.visible = false
	add_child(UiKit.paper_overlay())
	if Game.open_playtest:
		Game.open_playtest = false
		toggle_playtest()


func _show_settings(on: bool) -> void:
	_settings_panel.visible = on
	_menu_panel.visible = not on
	_title_box.visible = not on


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE and _settings_panel.visible:
		_show_settings(false)
		get_viewport().set_input_as_handled()
		return
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_F9 and not is_instance_valid(_playtest):
		toggle_playtest()
		get_viewport().set_input_as_handled()


## The playtest screen (F9): a developer's tool for trying any class at any level against any enemy.
func toggle_playtest() -> void:
	if is_instance_valid(_playtest):
		_playtest.close()
		_playtest = null
		return
	_playtest = PlaytestPanel.new()
	add_child(_playtest)


func _build_new_game(root: Control) -> void:
	_new_game_box = UiKit.vbox(12)
	root.add_child(_new_game_box)
	_new_game_box.add_child(UiKit.label("A new arrival at Saint Wendel's", 26, UiKit.ACCENT))
	var intro := UiKit.panel()
	intro.custom_minimum_size = Vector2(1000, 0)
	var iv := UiKit.vbox(6)
	intro.add_child(iv)
	iv.add_child(UiKit.wrap_label("You come up the cliff path to Saint Wendel's Abbey with homespun clothes on your back and a knotted club you found by the gate. You have no training to speak of - yet.", 16, UiKit.TEXT))
	iv.add_child(UiKit.wrap_label("Help the Abbey with its first troubles, and Prior Benedikt will let you choose your path from the old armoury: the sword (Warrior), the shield (Paladin) or the staff (Mage).", 15, UiKit.MUTED))
	_new_game_box.add_child(intro)

	var look_row := UiKit.hbox(18)
	_new_game_box.add_child(look_row)
	var holder := UiKit.panel(Color("#cfdcd3"), 6)
	holder.custom_minimum_size = Vector2(170, 230)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(160, 220)
	holder.add_child(stage)
	_preview = ArtFigure.humanoid({})
	_preview.position = Vector2(80, 206)
	_preview.scale = Vector2(1.35, 1.35)
	stage.add_child(_preview)
	look_row.add_child(holder)
	var look_opts := UiKit.vbox(6)
	look_row.add_child(look_opts)
	look_opts.add_child(UiKit.label("Appearance", 18))
	for spec: Array in LOOK_ROWS:
		var r := UiKit.hbox(8)
		var l := UiKit.label(spec[0], 15, UiKit.MUTED)
		l.custom_minimum_size.x = 92
		r.add_child(l)
		r.add_child(UiKit.button("<", _cycle_look.bind(spec[1], -1), 36))
		var v := UiKit.label("", 15)
		v.custom_minimum_size.x = 132
		r.add_child(v)
		_value_labels[spec[1]] = v
		r.add_child(UiKit.button(">", _cycle_look.bind(spec[1], 1), 36))
		look_opts.add_child(r)
	look_opts.add_child(UiKit.wrap_label("Your gear shows on your character as you find it.", 13))
	var de_box := UiKit.panel()
	de_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	de_box.add_child(GermanSettings.new(_german, Callable(), 15))
	look_row.add_child(de_box)

	var row := UiKit.hbox(10)
	_new_game_box.add_child(row)
	row.add_child(UiKit.label("Name:"))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Hero"
	_name_edit.max_length = 18
	_name_edit.custom_minimum_size.x = 260
	row.add_child(_name_edit)
	var drow := UiKit.hbox(8)
	_new_game_box.add_child(drow)
	drow.add_child(UiKit.label("Difficulty:"))
	for id: String in Difficulty.IDS:
		var b := UiKit.button(Difficulty.display_name(id), _pick_difficulty.bind(id), 120)
		b.toggle_mode = true
		_diff_buttons[id] = b
		drow.add_child(b)
	_diff_blurb = UiKit.wrap_label("", 14, UiKit.MUTED)
	_diff_blurb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drow.add_child(_diff_blurb)
	_pick_difficulty(_difficulty)
	_slot_label = UiKit.label("", 14, UiKit.MUTED)
	row.add_child(_slot_label)
	row.add_child(UiKit.spacer())
	row.add_child(UiKit.button("Back", _show_menu, 140))
	row.add_child(UiKit.button("Begin adventure", _start, 220))
	_update_preview()


func _pick_difficulty(id: String) -> void:
	_difficulty = id
	for k in _diff_buttons:
		(_diff_buttons[k] as Button).set_pressed_no_signal(k == id)
	_diff_blurb.text = String(Difficulty.def(id)["blurb"]) + ("  Story and Normal can be swapped later; Hardcore can't." if id != "hardcore" else "  Chosen for good.")
	_diff_blurb.add_theme_color_override("font_color", UiKit.BAD if id == "hardcore" else UiKit.MUTED)


func _cycle_look(which: String, dir: int) -> void:
	var choices: Array = []
	for spec: Array in LOOK_ROWS:
		if spec[1] == which:
			choices = spec[2]
	_pick[which] = posmod(int(_pick[which]) + dir, choices.size())
	if which == "build":
		# A sensible start for the new build; both can still pick any hairstyle or beard.
		var bid: String = String(BUILDS[int(_pick["build"])][0])
		_pick["hair_style"] = _style_index(String(DEFAULT_STYLE.get(bid, "short")))
		_pick["beard"] = 0
	_update_preview()


static func _style_index(style_id: String) -> int:
	for i in STYLES.size():
		if String(STYLES[i][0]) == style_id:
			return i
	return 0


func _choice(which: String) -> Variant:
	for spec: Array in LOOK_ROWS:
		if spec[1] == which:
			return spec[2][int(_pick[which])]
	return null


func _look() -> Dictionary:
	var out := {}
	for spec: Array in LOOK_ROWS:
		var ch: Variant = _choice(spec[1])
		out[spec[1]] = ch[0] if ch is Array else ch
	return out


func _update_preview() -> void:
	if _preview == null:
		return
	for spec: Array in LOOK_ROWS:
		var ch: Variant = _choice(spec[1])
		var l: Label = _value_labels[spec[1]]
		if ch is Array:
			l.text = ch[1]
		else:
			l.text = "■■■  %d / %d" % [int(_pick[spec[1]]) + 1, spec[2].size()]
			l.add_theme_color_override("font_color", Color(ch).darkened(0.1))
	var tmp := CharacterData.create("Preview", CharacterData.WANDERER)
	tmp.appearance = _look()
	_preview.set_appearance(tmp.doll_appearance())


func _show_menu() -> void:
	_new_panel.visible = false
	_menu_panel.visible = true
	_title_box.visible = true


## The character list: one row per slot, a saved hero (portrait, name, level, class, where they are; Play, Delete) or
## an empty slot (New character). Continue follows what is there.
func _refresh_slots() -> void:
	for ch in _slots_box.get_children():
		ch.queue_free()
	var chars := SaveSystem.characters()
	var last := SaveSystem.last_played_slot()
	_continue_btn.visible = last > 0
	if last > 0:
		var lc: CharacterData = chars[last]
		_continue_btn.text = "Continue — %s, Lv %d" % [lc.char_name, lc.level]
	# 0.58: no separate New Game button; each empty slot has its own "New character" (and with all slots full the
	# heading says how to make room).
	var full := SaveSystem.first_empty_slot() == 0
	var head := UiKit.label("Characters  %d / %d%s" % [chars.size(), SaveSystem.SLOTS, "  ·  delete one to make room" if full else ""],
		15, UiKit.MUTED)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slots_box.add_child(head)
	for s in range(1, SaveSystem.SLOTS + 1):
		_slots_box.add_child(_slot_row(s, chars.get(s, null)))


func _slot_row(s: int, c: CharacterData) -> Control:
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 6)
	p.custom_minimum_size = Vector2(520, 0)
	var h := UiKit.hbox(10)
	p.add_child(h)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(54, 70)
	stage.clip_contents = true
	h.add_child(stage)
	var info := UiKit.vbox(1)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(info)
	if c == null:
		info.add_child(UiKit.label("Empty slot", 17, UiKit.MUTED))
		info.add_child(UiKit.label("Slot %d" % s, 12, UiKit.MUTED))
		var nb := UiKit.button("New character", _show_new_game.bind(s), 150)
		nb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(nb)
		return p
	var fig := ArtFigure.humanoid(c.doll_appearance())
	fig.position = Vector2(27, 68)
	fig.scale = Vector2(0.55, 0.55)
	stage.add_child(fig)
	var fallen := c.is_fallen()
	if fallen:
		fig.modulate = Color(0.45, 0.42, 0.4, 0.8)
		p.modulate = Color(1, 1, 1, 0.85)
	info.add_child(UiKit.label(("† " if fallen else "") + c.char_name + ("  ☠ Hardcore" if c.difficulty == "hardcore" and not fallen else ""),
		18, UiKit.MUTED if fallen else UiKit.TEXT))
	info.add_child(UiKit.label(SaveSystem.describe(c), 13, UiKit.MUTED))
	if not fallen:
		var play := UiKit.button("Play", func(): Game.continue_game(s), 90)
		play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(play)
	var sure := _confirm_delete == s
	var del_text := ("Lay to rest" if fallen else "Delete")
	var del := UiKit.button(del_text + "?" if sure else del_text, _delete_slot.bind(s), 110 if fallen else 84)
	del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	del.tooltip_text = "Press again to delete %s for good." % c.char_name if sure else ("Free this slot for a new hero (asks first)." if fallen else "Delete this character (asks first).")
	if sure:
		del.add_theme_color_override("font_color", UiKit.BAD)
		del.add_theme_color_override("font_hover_color", UiKit.BAD)
	h.add_child(del)
	return p


## First press asks, second press deletes.
func _delete_slot(s: int) -> void:
	if _confirm_delete != s:
		_confirm_delete = s
	else:
		SaveSystem.delete_save(SaveSystem.slot_path(s))
		_confirm_delete = 0
	_refresh_slots()


func _show_new_game(slot: int = 0) -> void:
	if slot <= 0:
		slot = SaveSystem.first_empty_slot()
	if slot <= 0:
		return
	_new_slot = slot
	_confirm_delete = 0
	_slot_label.text = "Saved in slot %d of %d" % [slot, SaveSystem.SLOTS]
	_menu_panel.visible = false
	_title_box.visible = false
	_new_panel.visible = true
	_name_edit.grab_focus()


func _start() -> void:
	var n := _name_edit.text.strip_edges()
	Game.new_game(n if n != "" else "Hero", CharacterData.WANDERER, _look(), _german, _new_slot, _difficulty)
