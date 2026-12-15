extends Control
## Title screen: Continue / New Game (name and looks; the class is chosen in the story) / Quit.

var _name_edit: LineEdit
var _menu_box: VBoxContainer
var _new_game_box: VBoxContainer
var _title_box: VBoxContainer
var _menu_panel: PanelContainer
var _new_panel: PanelContainer
var _preview: ArtFigure
const SKINS := ["#f1d2b6", "#e8c39e", "#d9b08c", "#c99872", "#9a6a46", "#7a5236", "#5a3a26"]
const HAIRS := ["#2a1d14", "#5a3a22", "#7a4a2a", "#a0622c", "#c0803a", "#d8b468", "#ecd9a0", "#8a2a1e", "#9a9a9a", "#e8e4dc"]
const BUILDS := [["m", "Masculine"], ["f", "Feminine"]]
const STYLES := [["short", "Short"], ["cropped", "Cropped"], ["long", "Long"], ["ponytail", "Ponytail"], ["braid", "Braid"],
	["braids", "Two braids"], ["bun", "Bun"], ["curly", "Curly"]]
const BEARDS := [["none", "None"], ["stubble", "Stubble"], ["short", "Short beard"], ["full", "Full beard"], ["moustache", "Moustache"]]
## Option rows: label, appearance key, choices ([value, name] pairs or colours).
const LOOK_ROWS := [["Build", "build", BUILDS], ["Hairstyle", "hair_style", STYLES], ["Hair colour", "hair", HAIRS],
	["Beard", "beard", BEARDS], ["Skin", "skin", SKINS]]
var _pick := {"build": 0, "hair_style": 0, "hair": 1, "beard": 0, "skin": 1}
var _value_labels := {}
var _german := {"level": 1, "pace": 1, "help": 1, "colors": 0}


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(Scenery.new("menu"))
	Music.play("title", "surf", 0.45)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var root := UiKit.vbox(18)
	center.add_child(root)

	_title_box = UiKit.vbox(2)
	root.add_child(_title_box)
	var title := UiKit.label("Duel RPG", 64, Color("#f8ecd0"))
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
	if SaveSystem.has_save():
		var existing := SaveSystem.load_character()
		var label_text := "Continue"
		if existing != null:
			label_text = "Continue — %s, Lv %d %s" % [existing.char_name, existing.level, existing.class_def().get("name", "")]
		_menu_box.add_child(UiKit.button(label_text, func(): Game.continue_game(), 360))
	_menu_box.add_child(UiKit.button("New Game", _show_new_game, 360))
	var sound := SoundSettings.new()
	sound.visible = false
	_menu_box.add_child(UiKit.button("Sound", func(): sound.visible = not sound.visible, 360))
	_menu_box.add_child(sound)
	_menu_box.add_child(UiKit.button("Quit", func(): get_tree().quit(), 360))

	_new_panel = UiKit.framed_panel(14)
	root.add_child(_new_panel)
	_build_new_game(_new_panel)
	_new_panel.visible = false
	add_child(UiKit.paper_overlay())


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
		v.custom_minimum_size.x = 120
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
	if SaveSystem.has_save():
		row.add_child(UiKit.label("Starting a new game replaces your save.", 13, UiKit.WARN))
	row.add_child(UiKit.spacer())
	row.add_child(UiKit.button("Back", _show_menu, 140))
	row.add_child(UiKit.button("Begin adventure", _start, 220))
	_update_preview()


func _cycle_look(which: String, dir: int) -> void:
	var choices: Array = []
	for spec: Array in LOOK_ROWS:
		if spec[1] == which:
			choices = spec[2]
	_pick[which] = posmod(int(_pick[which]) + dir, choices.size())
	if which == "build":
		# A sensible start for the new build; both can still pick any hairstyle or beard.
		_pick["hair_style"] = 2 if _pick["build"] == 1 else 0
		_pick["beard"] = 0
	_update_preview()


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


func _show_new_game() -> void:
	_menu_panel.visible = false
	_title_box.visible = false
	_new_panel.visible = true
	_name_edit.grab_focus()


func _start() -> void:
	var n := _name_edit.text.strip_edges()
	Game.new_game(n if n != "" else "Hero", CharacterData.WANDERER, _look(), _german)
