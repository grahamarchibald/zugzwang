extends Control
## Title screen: Continue / New Game (class picker + name) / Quit.

var _selected_class := "warrior"
var _class_cards: Dictionary = {}
var _name_edit: LineEdit
var _menu_box: VBoxContainer
var _new_game_box: VBoxContainer


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiKit.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var root := UiKit.vbox(18)
	center.add_child(root)

	var title := UiKit.label("DUEL RPG", 56, UiKit.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)
	var sub := UiKit.label("Chapter 0 · The Westbrook Road (V1 prototype)", 18, UiKit.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(sub)

	_menu_box = UiKit.vbox(10)
	_menu_box.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(_menu_box)
	if SaveSystem.has_save():
		var existing := SaveSystem.load_character()
		var label_text := "Continue"
		if existing != null:
			label_text = "Continue — %s, Lv %d %s" % [existing.char_name, existing.level, existing.class_def().get("name", "")]
		_menu_box.add_child(UiKit.button(label_text, func(): Game.continue_game(), 360))
	_menu_box.add_child(UiKit.button("New Game", _show_new_game, 360))
	_menu_box.add_child(UiKit.button("Quit", func(): get_tree().quit(), 360))

	_build_new_game(root)
	_new_game_box.visible = false


func _build_new_game(root: VBoxContainer) -> void:
	_new_game_box = UiKit.vbox(14)
	root.add_child(_new_game_box)
	_new_game_box.add_child(UiKit.label("Choose your class", 24))
	var cards := UiKit.hbox(14)
	_new_game_box.add_child(cards)
	var db := GameDB.get_db()
	for cid in ["warrior", "paladin", "mage"]:
		var def := db.get_class_def(cid)
		var card := UiKit.panel()
		card.custom_minimum_size = Vector2(300, 260)
		var v := UiKit.vbox(8)
		card.add_child(v)
		var name_label := UiKit.label(def["name"], 24, Color(def["color"]))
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

	var row := UiKit.hbox(10)
	_new_game_box.add_child(row)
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
	_new_game_box.add_child(buttons)
	buttons.add_child(UiKit.button("Back", _show_menu, 160))
	buttons.add_child(UiKit.button("Begin adventure", _start, 240))
	_select_class("warrior")


func _show_menu() -> void:
	_new_game_box.visible = false
	_menu_box.visible = true


func _show_new_game() -> void:
	_menu_box.visible = false
	_new_game_box.visible = true
	_name_edit.grab_focus()


func _select_class(cid: String) -> void:
	_selected_class = cid
	for k in _class_cards.keys():
		var card: PanelContainer = _class_cards[k]
		var border := UiKit.ACCENT if k == cid else UiKit.BORDER
		var sb := UiKit._box(UiKit.PANEL_LIGHT if k == cid else UiKit.PANEL, border, 8, 12)
		sb.set_border_width_all(3 if k == cid else 1)
		card.add_theme_stylebox_override("panel", sb)


func _start() -> void:
	var n := _name_edit.text.strip_edges()
	Game.new_game(n if n != "" else "Hero", _selected_class)
