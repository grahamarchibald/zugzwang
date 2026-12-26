extends Control
## Title screen (0.72.1: kept bare). The atlas of the game's lands, the Locked Knights crest, the name, and the wax seal
## Spielen, which continues the character played last (or makes the first). Under it the other characters (up to
## SaveSystem.SLOTS heroes in all) and New character while a slot is free. Along the foot: the Chronik (what the newest
## update brought, data/chronik.json, made from docs/DEVNOTES.md by tools/make_chronik.py), Settings and Quit. The
## Chronik and Settings open as windows of their own, only when asked for.

var _name_edit: LineEdit
var _new_game_box: VBoxContainer
## Everything of the bare title but the map and the version.
var _home: Control
var _new_panel: PanelContainer
var _settings_panel: PanelContainer
var _chronik_panel: PanelContainer
var _preview: ArtFigure
var _slots_box: HBoxContainer
var _play: SealButton
var _crest: TextureRect
var _logo: TextureRect
var _paper: Control
## The buttons along the foot.
var _foot: HBoxContainer
## Holds the paper slip under the seal: whom it continues, and that hero's small Delete.
var _last_row: HBoxContainer
var _slot_label: Label
var _tips_box: CheckBox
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
	_home = Control.new()
	_home.set_anchors_preset(Control.PRESET_FULL_RECT)
	_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_home)
	_build_home()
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
	head.add_child(UiKit.button("Play the opening", play_intro, 150))
	head.add_child(UiKit.button("Close", func(): _show_settings(false), 110))
	sv.add_child(SettingsView.new(UiKit.TEXT, true))
	_settings_panel.visible = false
	add_child(_settings_panel)

	_chronik_panel = chronik_card(chronik(), func(): _show_chronik(false))
	_chronik_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_chronik_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_chronik_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_chronik_panel.visible = false
	add_child(_chronik_panel)

	_new_panel = Brand.panel()
	center.add_child(_new_panel)
	_build_new_game(_new_panel)
	_new_panel.visible = false
	_paper = UiKit.paper_overlay()
	add_child(_paper)
	if Game.open_playtest:
		Game.open_playtest = false
		toggle_playtest()
	elif MapIntro.due():
		play_intro()


## 0.72.5: the opening over the map (once by itself; again from Settings), then crest, name and seal come down on it.
func play_intro() -> void:
	_show_settings(false)
	_home.visible = false
	var intro := MapIntro.new()
	add_child(intro)
	move_child(intro, _paper.get_index())   # under the paper grain, like the map, so the change-over does not show
	await intro.finished
	_home.visible = true
	_reveal_home()


func _reveal_home() -> void:
	for c: CanvasItem in [_crest, _logo, _play, _last_row, _slots_box, _foot]:
		c.modulate.a = 0.0
	await get_tree().process_frame   # the boxes lay themselves out first
	_play.pivot_offset = _play.size * 0.5
	_play.scale = Vector2(2.1, 2.1)
	var tw := create_tween()
	tw.tween_property(_crest, "modulate:a", 1.0, 0.7)
	tw.parallel().tween_property(_logo, "modulate:a", 1.0, 0.7).set_delay(0.35)
	tw.tween_property(_play, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(_play, "modulate:a", 1.0, 0.1)
	tw.tween_callback(func() -> void: Sfx.play("stamp", 0.0, 0.0))
	tw.tween_property(_play, "scale", Vector2(1.05, 0.97), 0.05)
	tw.tween_property(_play, "scale", Vector2.ONE, 0.12)
	for c: CanvasItem in [_last_row, _slots_box, _foot]:
		tw.parallel().tween_property(c, "modulate:a", 1.0, 0.5)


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


## Crest, name, the wax seal, the other characters; three small buttons along the foot.
func _build_home() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_bottom = -64.0   # clear of the buttons at the foot
	center.offset_top = 20.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home.add_child(center)
	var v := UiKit.vbox(0)
	center.add_child(v)
	var crest := TextureRect.new()
	crest.texture = Brand.texture("crest")
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	crest.custom_minimum_size = Vector2(0, 214)
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(crest)
	_crest = crest
	var logo := TextureRect.new()   # 0.72.3: drawn letters (tools/make_logo.py), not a font
	logo.name = "Logo"
	logo.texture = Brand.texture("logo")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.custom_minimum_size = Vector2(404, 116)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(logo)
	_logo = logo
	_play = SealButton.new("Spielen")
	_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_play.pressed.connect(_on_play)
	v.add_child(_play)
	_last_row = UiKit.hbox(8)
	_last_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_last_row)
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	v.add_child(gap)
	_slots_box = UiKit.hbox(12)
	_slots_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_slots_box)

	var foot := UiKit.hbox(10)
	foot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	foot.grow_horizontal = Control.GROW_DIRECTION_BOTH
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_home.add_child(foot)
	_foot = foot
	# 0.57: Settings open as their own window over the title (they used to unfold inside the menu and ran off
	# the bottom of a 720-high screen, hiding Visuals and Quit).
	for b: Button in [UiKit.button("Die Chronik", func(): _show_chronik(true), 130),
			UiKit.button("Settings", func(): _show_settings(true), 130), UiKit.button("Quit", func(): get_tree().quit(), 130)]:
		b.add_theme_font_size_override("font_size", 15)
		foot.add_child(b)
	(foot.get_child(0) as Button).tooltip_text = "What the newest update brought"


## Text that stands on the map itself gets a rim of paper, so the engraving behind it does not run into the letters.
static func _on_map(l: Control, rim: int = 8) -> void:
	l.add_theme_color_override("font_outline_color", Brand.RAG)
	l.add_theme_constant_override("outline_size", rim)


## The seal: on with the last hero, or make the first one.
func _on_play() -> void:
	var last := SaveSystem.last_played_slot()
	if last > 0:
		Game.continue_game(last)
	else:
		_show_new_game()


## What the newest update brought: {version, title, intro, items: [[lead, text], ...]}.
static func chronik() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/chronik.json"))
	return d if d is Dictionary else {}


## The broadsheet: masthead, a woodcut of the update, its headline and the first few things it brought.
static func chronik_card(d: Dictionary, on_close: Callable = Callable()) -> PanelContainer:
	var p := Brand.panel("sheet")
	p.name = "Chronik"
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := UiKit.vbox(5)
	v.custom_minimum_size.x = 440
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
		pic.custom_minimum_size.y = 190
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
		r.add_theme_font_size_override("normal_font_size", 15)
		r.add_theme_font_size_override("bold_font_size", 15)
		r.add_theme_color_override("default_color", UiKit.TEXT)
		r.text = "[b]%s[/b] %s" % [it[0], it[1]]
		v.add_child(r)
	if on_close.is_valid():
		var b := UiKit.button("Close", on_close, 130)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(b)
	return p


func _show_settings(on: bool) -> void:
	_settings_panel.visible = on
	_home.visible = not on


func _show_chronik(on: bool) -> void:
	_chronik_panel.visible = on
	_home.visible = not on


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE and _settings_panel.visible:
		_show_settings(false)
		get_viewport().set_input_as_handled()
		return
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE and _chronik_panel.visible:
		_show_chronik(false)
		get_viewport().set_input_as_handled()
		return
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_F9 and Playtest.available() and not is_instance_valid(_playtest):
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
	_tips_box = CheckBox.new()
	_tips_box.name = "TipsAsk"
	_tips_box.text = "Show tips as I play"
	_tips_box.add_theme_font_size_override("font_size", 15)
	_tips_box.tooltip_text = "A small card the first time something new comes up: the bag, a shop, a glowing ability... You can switch it any time in the Journal's settings."
	row.add_child(_tips_box)
	row.add_child(UiKit.button("Back", _show_menu, 120))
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


## The seal's caption (whom it continues), then a card for every other hero, and New character while a slot is free.
## With no heroes yet, the seal itself makes the first one and nothing else is shown.
func _refresh_slots() -> void:
	for box: Node in [_slots_box, _last_row]:
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()
	var chars := SaveSystem.characters()
	var last := SaveSystem.last_played_slot()
	var lc: CharacterData = chars.get(last, null)
	var slip := Brand.panel("card")   # paper under the words: the map's trees ran into them
	var line := UiKit.hbox(8)
	slip.add_child(line)
	var words := "Begin a new story"
	if lc != null:
		words = "Continue as %s, level %d" % [lc.char_name, lc.level]
	elif SaveSystem.first_empty_slot() == 0:
		words = "Lay a fallen hero to rest to begin anew"
	line.add_child(UiKit.label(words, 17))
	_last_row.add_child(slip)
	_play.disabled = lc == null and SaveSystem.first_empty_slot() == 0
	_play.tooltip_text = SaveSystem.describe(lc) if lc != null else ""
	if lc != null:
		line.add_child(_delete_btn(last, lc))
	for s in range(1, SaveSystem.SLOTS + 1):
		if chars.has(s) and s != last:
			_slots_box.add_child(_slot_card(s, chars[s]))
	# 0.58: no separate New Game button; a free slot offers "New character" (with every slot full, the small Delete
	# says how to make room).
	var s := SaveSystem.first_empty_slot()
	if s > 0 and not chars.is_empty():
		var nb := UiKit.button("New character", _show_new_game.bind(s), 150)
		nb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_slots_box.add_child(nb)


## Another hero: figure, name, level and class; Play, and a small Delete.
func _slot_card(s: int, c: CharacterData) -> Control:
	var p := Brand.panel("card")
	p.tooltip_text = SaveSystem.describe(c)
	var h := UiKit.hbox(8)
	p.add_child(h)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(48, 62)
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(stage)
	var fig := ArtFigure.humanoid(c.doll_appearance())
	fig.position = Vector2(24, 60)
	fig.scale = Vector2(0.48, 0.48)
	stage.add_child(fig)
	var info := UiKit.vbox(0)
	info.custom_minimum_size.x = 104
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(info)
	var fallen := c.is_fallen()
	if fallen:
		fig.modulate = Color(0.45, 0.42, 0.4, 0.8)
	info.add_child(UiKit.label(("† " if fallen else "") + c.char_name + (" ☠" if c.difficulty == "hardcore" and not fallen else ""),
		17, UiKit.MUTED if fallen else UiKit.TEXT))
	info.add_child(UiKit.label("Level %d %s" % [c.level, c.class_def().get("name", "Wanderer")], 13, UiKit.MUTED))
	if not fallen:
		var play := UiKit.button("Play", func(): Game.continue_game(s), 72)
		play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(play)
	h.add_child(_delete_btn(s, c))
	return p


## A small cross that asks before it deletes.
func _delete_btn(s: int, c: CharacterData) -> Button:
	var sure := _confirm_delete == s
	var del := UiKit.button("Delete?" if sure else "×", _delete_slot.bind(s))
	for st: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		del.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	del.add_theme_font_size_override("font_size", 16 if sure else 20)
	for k: String in ["font_color", "font_focus_color"]:
		del.add_theme_color_override(k, UiKit.BAD if sure else UiKit.MUTED)
	for k: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		del.add_theme_color_override(k, UiKit.BAD)
	del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	del.tooltip_text = "Press again to delete %s for good." % c.char_name if sure \
		else ("Lay %s to rest (asks first)." if c.is_fallen() else "Delete %s (asks first).") % c.char_name
	if not sure and SaveSystem.first_empty_slot() == 0:
		del.tooltip_text += "\nEvery slot is full: delete one to make room for a new character."
	return del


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
	_tips_box.button_pressed = SaveSystem.characters().is_empty()   # 0.73.3: on for a first hero, off after that
	_name_edit.grab_focus()


func _start() -> void:
	var n := _name_edit.text.strip_edges()
	Game.new_game(n if n != "" else "Hero", CharacterData.WANDERER, _look(), _german, _new_slot, _difficulty, _tips_box.button_pressed)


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
