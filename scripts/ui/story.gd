extends Control
## Story screen: plays a quest's steps (dialogue, battle intro, choice, reward) for Game.current_quest_id.


var c: CharacterData
var quest: Dictionary
var _stage: Control
var _box_name: Label
var _box_text: RichTextLabel
var _portrait: Control
var _buttons: HBoxContainer
var _lines: Array = []
var _line_i := 0
var _after_lines: Callable
var _player_doll: PaperDoll
var _scenery: Scenery


func _ready() -> void:
	c = Game.character
	quest = GameDB.get_db().get_quest(Game.current_quest_id)
	if c == null or quest.is_empty():
		Game.goto_hub()
		return
	theme = UiKit.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_play_current_step()


func _build_ui() -> void:
	_scenery = Scenery.new(_scene_for_step())
	_scenery.ground_ratio = 0.6
	add_child(_scenery)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var root := UiKit.vbox(12)
	margin.add_child(root)
	var paper := UiKit.paper_overlay()
	paper.z_index = 20
	add_child(paper)

	var header := UiKit.hbox(14)
	root.add_child(header)
	var titles := UiKit.vbox(2)
	var title_panel := UiKit.panel(UiKit.PANEL, 12)
	title_panel.add_child(titles)
	titles.add_child(UiKit.label(quest["zone_name"], 15, UiKit.MUTED))
	titles.add_child(UiKit.label(quest["name"], 28, UiKit.ACCENT))
	header.add_child(title_panel)
	header.add_child(UiKit.spacer())
	header.add_child(UiKit.button("Back to camp", Game.goto_hub, 160))

	_stage = Control.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_stage)
	_player_doll = PaperDoll.new(c.doll_appearance())
	_stage.add_child(_player_doll)
	_stage.resized.connect(func(): _player_doll.position = Vector2(_stage.size.x * 0.2, _stage.size.y * 0.97))

	# Dialogue box.
	var box := UiKit.framed_panel(14)
	box.z_index = 5
	box.custom_minimum_size.y = 190
	root.add_child(box)
	var row := UiKit.hbox(16)
	box.add_child(row)
	_portrait = Control.new()
	_portrait.custom_minimum_size = Vector2(110, 110)
	_portrait.draw.connect(_draw_portrait)
	row.add_child(_portrait)
	var v := UiKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	_box_name = UiKit.label("", 20, UiKit.ACCENT)
	v.add_child(_box_name)
	_box_text = RichTextLabel.new()
	_box_text.bbcode_enabled = true
	_box_text.fit_content = true
	_box_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box_text.add_theme_font_size_override("normal_font_size", 19)
	_box_text.add_theme_font_size_override("italics_font_size", 19)
	_box_text.add_theme_font_size_override("bold_font_size", 19)
	v.add_child(_box_text)
	_buttons = UiKit.hbox(10)
	_buttons.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(_buttons)


var _portrait_speaker := ""


func _draw_portrait() -> void:
	var center := _portrait.size / 2.0
	if _portrait_speaker == "" or _portrait_speaker == "narrator":
		# A quill-and-scroll medallion for narration.
		_portrait.draw_circle(center, 50, Color("#e2cfa3"))
		_portrait.draw_arc(center, 50, 0, TAU, 48, UiKit.TEXT, 2.5, true)
		_portrait.draw_line(center + Vector2(-22, 24), center + Vector2(20, -26), UiKit.TEXT, 3.0, true)
		_portrait.draw_colored_polygon(PackedVector2Array([center + Vector2(20, -26), center + Vector2(2, -8), center + Vector2(26, -14)]), UiKit.ACCENT)
		return
	var sp := GameDB.get_db().get_speaker(_portrait_speaker)
	var col := Color(sp.get("color", "#8a6a4a"))
	_portrait.draw_circle(center, 54, UiKit.TEXT)
	_portrait.draw_circle(center, 51, Color("#c9a24f"))
	_portrait.draw_circle(center, 46, UiKit.TEXT)
	_portrait.draw_circle(center, 44, col.darkened(0.25))
	_portrait.draw_circle(center + Vector2(-10, -12), 20, Color(1, 1, 1, 0.12))
	var initial: String = String(sp.get("name", "?")).replace("\"", "").substr(0, 1)
	var f := UiKit.font("title")
	var fs := 46
	var sz := f.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	_portrait.draw_string_outline(f, center + Vector2(-sz.x / 2.0, sz.y * 0.32), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, UiKit.TEXT)
	_portrait.draw_string(f, center + Vector2(-sz.x / 2.0, sz.y * 0.32), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#f6ead0"))


## Backdrop: the next battle step's scene in this quest, else the zone's default.
func _scene_for_step() -> String:
	var steps: Array = quest.get("steps", [])
	var i := int(c.quest_steps.get(quest["id"], 0))
	for k in range(i, steps.size()):
		if steps[k].get("type", "") == "battle":
			return Scenery.for_battle(quest["id"], steps[k])
	for k in range(mini(i, steps.size()) - 1, -1, -1):
		if steps[k].get("type", "") == "battle":
			return Scenery.for_battle(quest["id"], steps[k])
	return Scenery.for_battle(quest["id"], {})


func _clear_buttons() -> void:
	for b in _buttons.get_children():
		b.queue_free()


func _set_speaker(speaker_id: String) -> void:
	_portrait_speaker = speaker_id
	var sp := GameDB.get_db().get_speaker(speaker_id)
	_box_name.text = sp.get("name", "")
	_box_name.add_theme_color_override("font_color", UiKit.ink_tone(Color(sp.get("color", "#6e5a42"))))
	_portrait.queue_redraw()


# --------------------------------------------------------------------------- step playback

func _play_current_step() -> void:
	if c.quest_status(quest["id"]) == "done":
		Game.goto_hub()
		return
	var step := c.current_step(quest["id"])
	match step.get("type", ""):
		"dialogue":
			_show_lines(c.visible_lines(step.get("lines", [])), _finish_step)
		"battle":
			_show_battle_intro(step)
		"choice":
			_show_choice(step)
		"reward":
			_show_reward()
		_:
			Game.goto_hub()


func _finish_step() -> void:
	c.advance_quest(quest["id"])
	Game.save()
	_play_current_step()


func _show_lines(lines: Array, then: Callable) -> void:
	_lines = lines
	_line_i = 0
	_after_lines = then
	if _lines.is_empty():
		then.call()
		return
	_show_line()


func _show_line() -> void:
	var line: Dictionary = _lines[_line_i]
	_set_speaker(line.get("speaker", "narrator"))
	var text: String = line.get("text", "")
	_box_text.text = "[i]%s[/i]" % text if line.get("speaker", "") == "narrator" else text
	_box_text.visible_ratio = 0.0
	var tw := create_tween()
	tw.tween_property(_box_text, "visible_ratio", 1.0, clampf(text.length() / 90.0, 0.2, 1.2))
	_clear_buttons()
	_buttons.add_child(UiKit.button("Continue ▸", _next_line, 160))


func _next_line() -> void:
	if _box_text.visible_ratio < 1.0:
		_box_text.visible_ratio = 1.0
		return
	_line_i += 1
	if _line_i < _lines.size():
		_show_line()
	else:
		_after_lines.call()


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo:
		return
	if ke.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] and _line_i < _lines.size() and not _lines.is_empty():
		_next_line()
		get_viewport().set_input_as_handled()


func _show_battle_intro(step: Dictionary) -> void:
	_lines = []
	var enemy := GameDB.get_db().get_enemy(step["enemy"])
	_set_speaker("narrator")
	var lvl := int(step.get("level", enemy.get("level", 1)))
	_box_name.text = "%s  ·  Level %d%s" % [enemy.get("name", "?"), lvl, "  ·  BOSS" if enemy.get("boss", false) else ""]
	_box_name.add_theme_color_override("font_color", UiKit.WARN if enemy.get("boss", false) else UiKit.BAD)
	var warn := ""
	if lvl > c.level:
		warn = "\n[color=#a5621a]This foe is above your level. Patrols in camp can help you catch up.[/color]"
	_box_text.text = "[i]%s[/i]%s" % [step.get("intro", ""), warn]
	_box_text.visible_ratio = 1.0
	_clear_buttons()
	_buttons.add_child(UiKit.button("Fight!", func(): Game.start_battle(step["enemy"], lvl, quest["id"], Scenery.for_battle(quest["id"], step)), 160))


func _show_choice(step: Dictionary) -> void:
	_lines = []
	_set_speaker("narrator")
	_box_name.text = "Your choice"
	_box_name.add_theme_color_override("font_color", UiKit.ACCENT)
	_box_text.text = "[i]%s[/i]" % step.get("prompt", "")
	_box_text.visible_ratio = 1.0
	_clear_buttons()
	var opts: Array = step.get("options", [])
	for i in opts.size():
		_buttons.add_child(UiKit.button(opts[i]["text"], _choose.bind(i)))


func _choose(i: int) -> void:
	var lines := c.choose_option(quest["id"], i)
	Game.save()
	_show_lines(lines, _play_current_step)


func _show_reward() -> void:
	_lines = []
	var result := c.claim_reward(quest["id"])
	Game.save()
	_set_speaker("narrator")
	_box_name.text = "Quest complete: %s" % quest["name"]
	_box_name.add_theme_color_override("font_color", UiKit.GOOD)
	var parts: Array = ["+%d XP" % int(result["xp"])]
	if int(result["credits"]) > 0:
		parts.append("+%d credits" % int(result["credits"]))
	var text := "  ".join(parts)
	var db := GameDB.get_db()
	for item_id in result["loot"]:
		var item := db.get_item(item_id)
		text += "\n[color=#%s]%s[/color]" % [UiKit.rarity_color(item).to_html(false), item.get("name", item_id)]
	if int(result["levels_gained"]) > 0:
		text += "\n[color=#3f6f2a][b]LEVEL UP! You are now level %d.[/b][/color]" % int(result["new_level"])
	var unlocked: Array = []
	for q in db.quests:
		if c.quest_status(q["id"]) == "available" and (q.get("requires", []).has(quest["id"]) or q.get("requires_any", []).has(quest["id"])):
			unlocked.append(q["name"])
	if not unlocked.is_empty():
		text += "\n[color=#6e5a42]New quests: %s[/color]" % ", ".join(unlocked)
	_box_text.text = text
	_box_text.visible_ratio = 1.0
	_clear_buttons()
	_buttons.add_child(UiKit.button("Return to camp", Game.goto_hub, 180))
