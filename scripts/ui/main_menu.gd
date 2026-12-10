extends Control
## Title screen: Continue / New Game (class picker + name) / Quit.

var _selected_class := "warrior"
var _class_cards: Dictionary = {}
var _name_edit: LineEdit
var _menu_box: VBoxContainer
var _new_game_box: VBoxContainer
var _title_box: VBoxContainer
var _menu_panel: PanelContainer
var _new_panel: PanelContainer
var _preview: ArtFigure
var _skin_i := 0
var _hair_i := 0
const SKINS := ["#f1d2b6", "#e8c39e", "#c99872", "#9a6a46", "#6e4a30"]
const HAIRS := ["#2a1d14", "#5a3a22", "#a0622c", "#d8b468", "#e8e4dc", "#8a2a1e"]


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(Scenery.new("menu"))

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
	var sub := UiKit.label("Chapter I · Ash and Harvest", 22, Color("#f8ecd0"))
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
	_menu_box.add_child(UiKit.button("Quit", func(): get_tree().quit(), 360))

	_new_panel = UiKit.framed_panel(14)
	root.add_child(_new_panel)
	_build_new_game(_new_panel)
	_new_panel.visible = false
	add_child(UiKit.paper_overlay())


func _build_new_game(root: Control) -> void:
	_new_game_box = UiKit.vbox(12)
	root.add_child(_new_game_box)
	_new_game_box.add_child(UiKit.label("Choose your class", 26, UiKit.ACCENT))
	var cards := UiKit.hbox(14)
	_new_game_box.add_child(cards)
	var db := GameDB.get_db()
	for cid in ["warrior", "paladin", "mage"]:
		var def := db.get_class_def(cid)
		var card := UiKit.panel()
		card.custom_minimum_size = Vector2(300, 220)
		var v := UiKit.vbox(8)
		card.add_child(v)
		var name_label := UiKit.label(def["name"], 24, UiKit.ink_tone(Color(def["color"])))
		v.add_child(name_label)
		v.add_child(UiKit.label("Resource: %s" % def["resource"]["name"], 14, UiKit.MUTED))
		var desc := UiKit.wrap_label(def["description"], 14, UiKit.TEXT)
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(desc)
		var starts: Array = []
		for e in def["skills"]:
			if int(e["level"]) == 1:
				starts.append(db.get_skill(e["id"])["name"])
		v.add_child(UiKit.wrap_label("Starts with: " + ", ".join(starts), 13, UiKit.MUTED))
		v.add_child(UiKit.button("Select", _select_class.bind(cid)))
		cards.add_child(card)
		_class_cards[cid] = card

	var look_row := UiKit.hbox(10)
	_new_game_box.add_child(look_row)
	var holder := UiKit.panel(Color("#cfdcd3"), 6)
	holder.custom_minimum_size = Vector2(150, 170)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(140, 160)
	holder.add_child(stage)
	_preview = ArtFigure.humanoid({})
	_preview.position = Vector2(70, 152)
	stage.add_child(_preview)
	look_row.add_child(holder)
	var look_opts := UiKit.vbox(8)
	look_opts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	look_row.add_child(look_opts)
	look_opts.add_child(UiKit.label("Appearance", 18))
	for spec in [["Skin", "skin"], ["Hair", "hair"]]:
		var r := UiKit.hbox(8)
		var l := UiKit.label(spec[0], 15, UiKit.MUTED)
		l.custom_minimum_size.x = 50
		r.add_child(l)
		r.add_child(UiKit.button("<", _cycle_look.bind(spec[1], -1), 40))
		r.add_child(UiKit.button(">", _cycle_look.bind(spec[1], 1), 40))
		look_opts.add_child(r)
	look_opts.add_child(UiKit.wrap_label("Your gear shows on your character: equip a new weapon, shield or armor and your look changes.", 13))

	look_opts.add_child(UiKit.spacer())
	var row := UiKit.hbox(10)
	look_opts.add_child(row)
	row.add_child(UiKit.label("Name:"))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Hero"
	_name_edit.max_length = 18
	_name_edit.custom_minimum_size.x = 260
	row.add_child(_name_edit)
	row.add_child(UiKit.spacer())
	if SaveSystem.has_save():
		row.add_child(UiKit.label("Starting a new game replaces your save.", 13, UiKit.WARN))
	var buttons := UiKit.hbox(10)
	look_opts.add_child(buttons)
	buttons.add_child(UiKit.button("Back", _show_menu, 160))
	buttons.add_child(UiKit.button("Begin adventure", _start, 240))
	_select_class("warrior")


func _cycle_look(which: String, dir: int) -> void:
	if which == "skin":
		_skin_i = posmod(_skin_i + dir, SKINS.size())
	else:
		_hair_i = posmod(_hair_i + dir, HAIRS.size())
	_update_preview()


func _look() -> Dictionary:
	return {"skin": SKINS[_skin_i], "hair": HAIRS[_hair_i]}


func _update_preview() -> void:
	if _preview == null:
		return
	var tmp := CharacterData.create("Preview", _selected_class)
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


func _select_class(cid: String) -> void:
	_selected_class = cid
	for k in _class_cards.keys():
		var card: PanelContainer = _class_cards[k]
		var border := UiKit.ACCENT if k == cid else UiKit.BORDER
		var sb := UiKit._box(Color("#f7eedb") if k == cid else UiKit.PANEL_LIGHT, border, 4, 12)
		sb.set_border_width_all(3 if k == cid else 1)
		card.add_theme_stylebox_override("panel", sb)
	_update_preview()


func _start() -> void:
	var n := _name_edit.text.strip_edges()
	Game.new_game(n if n != "" else "Hero", _selected_class, _look())
