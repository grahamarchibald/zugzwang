extends Control
## Title screen (0.72: the atlas of the game's lands under a broadsheet). Left: the Locked Knights crest, the name and
## the wax seal Spielen, which continues the character played last (or makes the first). Middle: the character list (up to
## SaveSystem.SLOTS heroes, each with Play and Delete; an empty slot offers New character: name and looks; the class is
## chosen in the story), the last hero's map and gear, Settings, Quit. Right: the Chronik, what the newest update
## brought (data/chronik.json, made from docs/DEVNOTES.md by tools/make_chronik.py).

var _name_edit: LineEdit
var _menu_box: VBoxContainer
var _new_game_box: VBoxContainer
## The three columns: the crest and seal, the characters, the Chronik.
var _home: HBoxContainer
var _new_panel: PanelContainer
var _settings_panel: PanelContainer
var _preview: ArtFigure
var _slots_box: VBoxContainer
var _play: SealButton
var _play_sub: Label
var _last_btns: Array[Button] = []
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
	theme = Brand.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop())
	Music.play("title", "surf", 0.45)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	# 0.62: the build's version in the corner, so you can tell which download you are playing.
	var ver := UiKit.label(version_text(), 14, Brand.SOOT)
	ver.name = "Version"
	ver.add_theme_color_override("font_outline_color", Brand.VELLUM)
	ver.add_theme_constant_override("outline_size", 6)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ver)
	_home = UiKit.hbox(20)
	center.add_child(_home)
	_home.add_child(_build_title())
	_home.add_child(_build_menu())
	_home.add_child(chronik_card(chronik()))
	_refresh_slots()

	_settings_panel = Brand.panel()
	_settings_panel.name = "SettingsPanel"
	_settings_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_settings_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_settings_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sv := UiKit.vbox(12)
	_settings_panel.add_child(sv)
	var head := UiKit.hbox(10)
	sv.add_child(head)
	head.add_child(Brand.title("Einstellungen", 32, UiKit.ACCENT))
	head.add_child(UiKit.label("Settings", 16, UiKit.MUTED))
	head.add_child(UiKit.spacer())
	head.add_child(UiKit.button("Close", func(): _show_settings(false), 110))
	sv.add_child(SettingsView.new(UiKit.TEXT, true))
	_settings_panel.visible = false
	add_child(_settings_panel)

	_new_panel = Brand.panel()
	center.add_child(_new_panel)
	_build_new_game(_new_panel)
	_new_panel.visible = false
	add_child(UiKit.paper_overlay())
	if Game.open_playtest:
		Game.open_playtest = false
		toggle_playtest()


## The atlas, filling the window.
static func backdrop() -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/art/ui/brand/atlas.jpg")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	return t


## Crest, name, ribbon and the wax seal.
func _build_title() -> Control:
	var v := UiKit.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size.x = 288
	var crest := TextureRect.new()
	crest.texture = Brand.texture("crest")
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	crest.custom_minimum_size = Vector2(0, 204)
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(crest)
	var logo := Brand.title("Zugzwang", 66)
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_color_override("font_outline_color", Brand.RAG)
	logo.add_theme_constant_override("outline_size", 14)
	v.add_child(logo)
	var rib := Brand.panel("ribbon")
	rib.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sub := UiKit.label("A tale in duels", 17)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rib.add_child(sub)
	v.add_child(rib)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	v.add_child(gap)
	_play = SealButton.new("Spielen")
	_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_play.pressed.connect(_on_play)
	v.add_child(_play)
	_play_sub = UiKit.label("", 16)
	_play_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_play_sub.add_theme_color_override("font_outline_color", Brand.RAG)
	_play_sub.add_theme_constant_override("outline_size", 8)
	v.add_child(_play_sub)
	return v


## The character list and the smaller buttons.
func _build_menu() -> Control:
	var p := Brand.panel("sheet")
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_menu_box = UiKit.vbox(10)
	p.add_child(_menu_box)
	_slots_box = UiKit.vbox(6)
	_menu_box.add_child(_slots_box)
	_menu_box.add_child(Brand.Rule.new())
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	_menu_box.add_child(g)
	for spec: Array in [["Weltkarte · Map", "map", "The world map"], ["Rüstkammer · Gear", "bag", "Bag and equipment"]]:
		var b := UiKit.button(spec[0], _play_last.bind(spec[1]), 220)
		b.set_meta("what", spec[2])
		_last_btns.append(b)
		g.add_child(b)
	# 0.57: Settings open as their own window over the title (they used to unfold inside the menu and ran off
	# the bottom of a 720-high screen, hiding Visuals and Quit).
	g.add_child(UiKit.button("Einstellungen · Settings", func(): _show_settings(true), 220))
	g.add_child(UiKit.button("Beenden · Quit", func(): get_tree().quit(), 220))
	return p


## The seal: on with the last hero, or make the first one.
func _on_play() -> void:
	if SaveSystem.last_played_slot() > 0:
		_play_last("")
	else:
		_show_new_game()


## Continues the last hero; `first` is what to open on arrival ("map", "bag" or nothing).
func _play_last(first: String) -> void:
	Game.open_first = first
	if not Game.continue_game(SaveSystem.last_played_slot()):
		Game.open_first = ""


## What the newest update brought: {version, title, intro, items: [[lead, text], ...]}.
static func chronik() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/chronik.json"))
	return d if d is Dictionary else {}


## The broadsheet: masthead, a woodcut of the update, its headline and the first few things it brought.
static func chronik_card(d: Dictionary) -> Control:
	var p := Brand.panel("sheet")
	p.name = "Chronik"
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := UiKit.vbox(5)
	v.custom_minimum_size.x = 262
	p.add_child(v)
	var mast := Brand.title("Die Chronik", 34)
	mast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(mast)
	var dl := UiKit.label("What is new  ·  Version %s" % d.get("version", "?"), 13, UiKit.MUTED)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(dl)
	v.add_child(Brand.Rule.new())
	if ResourceLoader.exists("res://assets/art/ui/brand/chronik.jpg"):
		var pic := TextureRect.new()
		pic.texture = load("res://assets/art/ui/brand/chronik.jpg")
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.custom_minimum_size.y = 118
		v.add_child(pic)
	var head := UiKit.wrap_label(String(d.get("title", "")), 19, UiKit.ACCENT)
	head.add_theme_font_override("font", UiKit.font("title"))
	v.add_child(head)
	for it: Array in d.get("items", []):
		var r := RichTextLabel.new()
		r.bbcode_enabled = true
		r.fit_content = true
		r.scroll_active = false
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_theme_font_override("normal_font", UiKit.font("body"))
		r.add_theme_font_override("bold_font", UiKit.font("bold"))
		r.add_theme_font_size_override("normal_font_size", 14)
		r.add_theme_font_size_override("bold_font_size", 14)
		r.add_theme_color_override("default_color", UiKit.TEXT)
		r.text = "[b]%s[/b] %s" % [it[0], it[1]]
		v.add_child(r)
	return p


func _show_settings(on: bool) -> void:
	_settings_panel.visible = on
	_home.visible = not on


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
	_new_game_box.add_child(Brand.title("A new arrival at Saint Wendel's", 32, UiKit.ACCENT))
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
	row.add_child(Brand.dress(UiKit.button("Begin adventure", _start, 220)))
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
	_home.visible = true


## The character list: one row per slot, a saved hero (portrait, name, level, class, where they are; Play, Delete) or
## an empty slot (New character). Continue follows what is there.
func _refresh_slots() -> void:
	for ch in _slots_box.get_children():
		ch.queue_free()
	var chars := SaveSystem.characters()
	var last := SaveSystem.last_played_slot()
	var lc: CharacterData = chars.get(last, null)
	_play_sub.text = "Continue as %s, level %d" % [lc.char_name, lc.level] if lc != null else "Begin a new story"
	_play.tooltip_text = _play_sub.text
	for b in _last_btns:
		b.disabled = lc == null
		b.tooltip_text = "%s for %s." % [b.get_meta("what"), lc.char_name] if lc != null else "Needs a character."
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
	p.custom_minimum_size = Vector2(450, 0)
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
	info.add_child(UiKit.wrap_label(SaveSystem.describe(c), 13, UiKit.MUTED))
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
	_home.visible = false
	_new_panel.visible = true
	_name_edit.grab_focus()


func _start() -> void:
	var n := _name_edit.text.strip_edges()
	Game.new_game(n if n != "" else "Hero", CharacterData.WANDERER, _look(), _german, _new_slot, _difficulty)


## The big round button of red wax. The word is pressed into it.
class SealButton:
	extends Button
	const SIDE := 148.0
	var word := ""

	func _init(p_word: String) -> void:
		word = p_word
		custom_minimum_size = Vector2(SIDE, SIDE)
		for st: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for sig: Signal in [mouse_entered, mouse_exited, button_down, button_up, focus_entered, focus_exited]:
			sig.connect(queue_redraw)
		pressed.connect(func() -> void: Sfx.play("shield", -6.0))

	func _has_point(p: Vector2) -> bool:
		return p.distance_to(size * 0.5) < SIDE * 0.45

	func _draw() -> void:
		var st := "pressed" if button_pressed else ("hover" if is_hovered() or has_focus() else "normal")
		var r := Rect2(size * 0.5 - Vector2(SIDE, SIDE) * 0.5, Vector2(SIDE, SIDE))
		draw_circle(r.get_center() + Vector2(3, 5), SIDE * 0.43, Color(0, 0, 0, 0.22), true, -1.0, true)
		draw_texture_rect(Brand.texture("play_" + st), r, false)
		var f := UiKit.font("black")
		var fs := 32
		var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := r.get_center() + Vector2(-w * 0.5, fs * 0.32)
		draw_string(f, at + Vector2(1.2, 1.5), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#f3a08e", 0.7))
		draw_string(f, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#4a0f08"))
