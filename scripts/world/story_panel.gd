class_name StoryPanel
extends Control
## Dialogue box shown over the overworld. Plays a quest's steps (dialogue, choice, reward, battle intro) for as long
## as they can play from where the player is, then closes. Also shows one-line chatter for townsfolk.
##
## play(quest_id, source): source is the NPC speaker id the player talked to, "@spot" (the player reached a battle
## spot) or "auto" (resuming right after a won battle). Steps owned by someone else end the conversation.

signal closed
signal battle_requested(enemy_id: String, level: int, quest_id: String, scene: String)

## The tip for the class or spec choice on screen ("class_choice", "spec_choice"), "" otherwise.
var choice_tip := ""
var c: CharacterData
var quest: Dictionary = {}
var source := ""
var _box: PanelContainer
var _box_name: Label
var _box_text: RichTextLabel
var _fmt := ""   # the current reader text, for redrawing it (see _set_reader)
var _raw := ""
var _portrait: Portrait
var _buttons: HBoxContainer
var _gap: Control
var _lines: Array = []
var _line_i := 0
var _after_lines: Callable
var _portrait_speaker := ""
var _portrait_color := Color("#8a6a4a")
var _showed_anything := false
## 0.73: a chessboard over the text box. A line's "board" (a FEN) puts one up and "" takes it away; "move" plays on it;
## "ask" {moves, any, show, wrong, replies} waits for the player to play. "card" {title, sub} ends a chapter.
var board: ChessBoard
var _ask: Dictionary = {}
var _card: Control


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	c = Game.character
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var col := UiKit.vbox(0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	_gap = gap
	_box = UiKit.framed_panel(14)
	_box.custom_minimum_size.y = 196
	col.add_child(_box)
	var row := UiKit.hbox(16)
	_box.add_child(row)
	_portrait = Portrait.new()
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_portrait)
	var v := UiKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	_box_name = UiKit.label("", 21, UiKit.ACCENT)
	_box_name.add_theme_font_override("font", UiKit.font("title"))
	v.add_child(_box_name)
	_box_text = RichTextLabel.new()
	_box_text.bbcode_enabled = true
	_box_text.fit_content = true
	_box_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for k in ["normal_font_size", "italics_font_size", "bold_font_size"]:
		_box_text.add_theme_font_size_override(k, 19)
	v.add_child(_box_text)
	WordCard.attach(_box_text, c, _redraw_reader)
	_buttons = UiKit.hbox(10)
	_buttons.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(_buttons)


# --------------------------------------------------------------------------- entry points

## Plays a quest from `p_source`. Returns false (and closes at once) if nothing could play from there.
func play(quest_id: String, p_source: String) -> bool:
	quest = GameDB.get_db().get_quest(quest_id)
	source = p_source
	_showed_anything = false
	if quest.is_empty():
		_close()
		return false
	_play_current_step()
	return _showed_anything


## One-off line from a townsperson. `look` is their figure's look, for townsfolk who are not story speakers.
func chatter(name_text: String, speaker_id: String, col: Color, text: String, look: Dictionary = {}) -> void:
	quest = {}
	var line := {"speaker": speaker_id, "text": text, "name": name_text}
	if not look.is_empty():
		line["look"] = look
	_show_lines([line], _close)


func _close() -> void:
	closed.emit()
	queue_free()


# --------------------------------------------------------------------------- portraits

## The speaker's name above the line and their portrait: their own figure (Portrait.look_for, or `src` when given),
## else a letter medallion; the quill for the narrator.
func _set_portrait(speaker_id: String, name_text := "", col := Color("#8a6a4a"), src: Dictionary = {}) -> void:
	_portrait_speaker = speaker_id
	if speaker_id != "" and speaker_id != "narrator":
		var sp := GameDB.get_db().get_speaker(speaker_id)
		name_text = sp.get("name", name_text)
		col = Color(sp.get("color", "#8a6a4a"))
	_portrait_color = col
	_box_name.text = name_text
	_box_name.add_theme_color_override("font_color", UiKit.ink_tone(col) if speaker_id != "narrator" else UiKit.MUTED)
	var letter := name_text.replace("\"", "").substr(0, 1)
	if speaker_id == "narrator" or (letter == "" and src.is_empty()):
		_portrait.show_quill()
		return
	_portrait.show_source(src if not src.is_empty() else Portrait.look_for(speaker_id), letter, col)


func _clear_buttons() -> void:
	for b in _buttons.get_children():
		b.queue_free()


# --------------------------------------------------------------------------- step playback

func _play_current_step() -> void:
	var qid: String = quest["id"]
	if c.quest_status(qid) == "done":
		_close()
		return
	var i := int(c.quest_steps.get(qid, 0))
	var step := c.current_step(qid)
	var who := CharacterData.step_npc(quest, i)
	if c.quest_status(qid) == "offered":
		if source != String(quest.get("giver", "")):
			_close()
		elif i == 0 and step.get("type", "") == "dialogue":
			_show_lines(c.visible_lines(step.get("lines", [])), _show_offer)
		else:
			_show_offer()   # an abandoned quest: the giver offers it again, progress kept
		return
	match step.get("type", ""):
		"battle":
			if source == "@spot":
				_show_battle_intro(step)
			else:
				_close()
		"dialogue":
			if who == "auto" or who == source:
				_show_lines(c.visible_lines(step.get("lines", [])), _finish_step)
			else:
				_close()
		"choice":
			_show_choice(step)
		"reward":
			_show_reward()
		_:
			_close()


## Side quests are offered: take it on, or leave it with the giver for now (it stays on the map with a "!").
func _show_offer() -> void:
	_showed_anything = true
	_lines = []
	var qid: String = quest["id"]
	var resume := int(c.quest_steps.get(qid, 0)) > 0
	_set_portrait(String(quest.get("giver", "narrator")))
	_box_name.text = "%s  ·  Side quest  ·  Lv %d" % [Deutsch.weave(c, String(quest.get("name", "")), false), int(quest.get("level", 1))]
	var text := "[i]%s[/i]" % Deutsch.weave(c, String(quest.get("summary", "")), true)
	if resume:
		text += "\n[color=#6e5a42]You dropped this one before; what you've done so far still counts.[/color]"
	var reward := _reward_text()
	if reward != "":
		text += "\n[color=#6e5a42]Reward: %s[/color]" % reward
	_fmt = ""
	_box_text.text = text
	_box_text.visible_ratio = 1.0
	_clear_buttons()
	_buttons.add_child(UiKit.button("Not now", _close, 140))
	_buttons.add_child(UiKit.button("Take it up again" if resume else "Accept", _accept_offer, 180))


func _accept_offer() -> void:
	var qid: String = quest["id"]
	c.accept_quest(qid)
	Sfx.play("click", -4.0)
	Game.save()
	if int(c.quest_steps.get(qid, 0)) == 0:
		_finish_step()   # the giver's opening lines are done: on to the first goal
	else:
		source = "auto"
		_play_current_step()


## The quest's reward step in a few words ("70 XP · 6 coins · a choice of 2 items").
func _reward_text() -> String:
	for st: Dictionary in quest.get("steps", []):
		if st.get("type", "") != "reward":
			continue
		var parts: Array = []
		if int(st.get("xp", 0)) > 0:
			parts.append("%d XP" % int(st["xp"]))
		if int(st.get("credits", 0)) > 0:
			parts.append("%d coins" % int(st["credits"]))
		var choose: Array = st.get("choose", [])
		if not choose.is_empty():
			parts.append("a choice of %d items" % choose.size())
		for it in st.get("items", []):
			parts.append(String(GameDB.get_db().get_item(String(it)).get("name", it)))
		return " · ".join(parts)
	return ""


func _finish_step() -> void:
	c.advance_quest(quest["id"])
	# Once a conversation is under way, the steps that follow it play on.
	if source != "@spot":
		source = "auto"
	Game.save()
	_play_current_step()


func _show_lines(lines: Array, then: Callable) -> void:
	_lines = lines
	_line_i = 0
	_after_lines = then
	if _lines.is_empty():
		then.call()
		return
	_showed_anything = true
	_show_line()


func _show_line() -> void:
	var line: Dictionary = _lines[_line_i]
	var sp: String = line.get("speaker", "narrator")
	var src: Dictionary = {"look": line["look"]} if line.get("look", null) is Dictionary else {}
	if line.has("name"):
		_set_portrait(sp, line["name"], _portrait_color, src)
	else:
		_set_portrait(sp, "", Color("#8a6a4a"), src)
	var raw: String = line.get("text", "")
	_set_reader("[i]%s[/i]" if sp == "narrator" else "%s", raw)
	_box_text.visible_ratio = 0.0
	var tw := create_tween()
	tw.tween_property(_box_text, "visible_ratio", 1.0, clampf(raw.length() / 90.0, 0.2, 1.2))
	_show_board(line)
	if line.has("card"):
		_show_card(line["card"])
	_clear_buttons()
	_ask = line.get("ask", {}) if line.get("ask", null) is Dictionary else {}
	if board != null:
		board.ask = not _ask.is_empty()
	if not _ask.is_empty():
		_buttons.add_child(UiKit.button("Show me", _ask_play.bind(String(_ask.get("show", ""))), 140))
		return
	_buttons.add_child(UiKit.button(Deutsch.ui(c, "Continue ▸"), _next_line, 160))


# --------------------------------------------------------------------------- the Prior's chessboard (0.73)

func _show_board(line: Dictionary) -> void:
	if line.has("board"):
		var fen := String(line["board"])
		if fen == "":
			if board != null:
				board.queue_free()
				board = null
			return
		if board == null:
			board = ChessBoard.create(44.0)
			board.tried.connect(_ask_tried)
			var center := CenterContainer.new()
			center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			center.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_gap.add_child(center)
			center.add_child(board)
		board.fen = fen
	if line.has("move") and board != null:
		for m: String in String(line["move"]).split(" ", false):
			board.play(m)


## The player tried a move on the board: play it if it is one of the moves asked for, or say what's wrong with it.
func _ask_tried(move: String) -> void:
	if _ask.is_empty() or board == null:
		return
	var legal := ChessRules.moves(board.pos)
	var ok: bool = legal.has(move) if _ask.get("any", false) else (_ask.get("moves", []) as Array).has(move)
	if ok:
		_ask_play(move)
		return
	var wrong: Dictionary = _ask.get("wrong", {})
	var why := String(wrong.get(move.substr(2, 2), wrong.get("*", "")))
	if why != "":
		_set_reader("%s", why)
		_box_text.visible_ratio = 1.0


func _ask_play(move: String) -> void:
	if _ask.is_empty() or board == null:
		return
	var replies: Dictionary = _ask.get("replies", {})
	var reply := String(replies.get(move, replies.get("*", "")))
	_ask = {}
	board.ask = false
	board.play(move)
	if reply != "":
		_lines.insert(_line_i + 1, {"speaker": _lines[_line_i].get("speaker", "narrator"), "text": reply})
	_clear_buttons()
	_box_text.visible_ratio = 1.0
	_next_line()


## The end of a chapter: its title over the map, behind the text.
func _show_card(card: Dictionary) -> void:
	if _card != null:
		_card.queue_free()
	_card = Control.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.modulate.a = 0.0
	add_child(_card)
	move_child(_card, 0)
	var map := TextureRect.new()
	map.texture = load(Brand.DIR + "atlas.jpg")
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.add_child(map)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_bottom = -200
	_card.add_child(center)
	var p := Brand.panel("panel")
	center.add_child(p)
	var v := UiKit.vbox(4)
	v.custom_minimum_size.x = 460
	p.add_child(v)
	var over := UiKit.label(String(card.get("over", "")), 18, Brand.VERMILION)
	over.add_theme_font_override("font", UiKit.font("title"))
	var title := Brand.title(String(card.get("title", "")), 64)
	var under := UiKit.label(String(card.get("sub", "")), 20, Brand.SOOT)
	for l: Label in [over, title, under]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	Sfx.play("bell", -6.0)
	create_tween().tween_property(_card, "modulate:a", 1.0, 0.8)


## A line for the German reader: the whole line in German (with the English under it while help is on), or the
## English with German words woven in. Unchanged when the reader is off.
## Words are counted the first time a text is shown; `again` redraws it (after marking a word) without counting.
func _reader_text(raw: String, again: bool = false) -> String:
	if c == null or not Deutsch.is_on(c):
		return raw
	var de := Deutsch.line_for(c, raw)
	if de == "":
		return Deutsch.weave(c, raw, true, not again, again)
	de = Deutsch.colour_line(c, de, not again, again)
	if int(c.german.get("help", 1)) == 1:
		return "%s\n[color=%s][font_size=15]%s[/font_size][/color]" % [de, Deutsch.GLOSS_COLOR, raw]
	return "[hint=\"%s\"]%s[/hint]" % [raw.replace("\"", "'"), de]


## Shows `raw` through the reader inside `fmt` (a "%s" format), remembering both so the text can be redrawn.
func _set_reader(fmt: String, raw: String) -> void:
	_fmt = fmt
	_raw = raw
	_box_text.text = fmt.replace("%s", _reader_text(raw).replace("{name}", c.char_name if c != null else ""))


## Redraws the current text after a word's status changed in the word card.
func _redraw_reader() -> void:
	if _fmt == "":
		return
	_box_text.text = _fmt.replace("%s", _reader_text(_raw, true).replace("{name}", c.char_name if c != null else ""))
	_box_text.visible_ratio = 1.0


func _next_line() -> void:
	if _box_text.visible_ratio < 1.0:
		_box_text.visible_ratio = 1.0
		return
	_line_i += 1
	if _line_i < _lines.size():
		_show_line()
	else:
		_lines = []
		_after_lines.call()


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo:
		return
	if ke.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E] and not _lines.is_empty() and _line_i < _lines.size():
		if not _ask.is_empty():   # the board waits for a move, not for a key
			get_viewport().set_input_as_handled()
			return
		_next_line()
		get_viewport().set_input_as_handled()


func _show_battle_intro(step: Dictionary) -> void:
	_showed_anything = true
	_lines = []
	var enemy := GameDB.get_db().get_enemy(step["enemy"])
	# 0.58: the foe you are about to fight looks out of the portrait.
	_set_portrait("", String(enemy.get("name", "?")), Color("#8a3a2a"), {"enemy": String(step["enemy"])})
	var lvl := int(step.get("level", enemy.get("level", 1)))
	_box_name.text = "%s  ·  Level %d%s" % [Deutsch.weave(c, String(enemy.get("name", "?")), false), lvl, "  ·  Boss" if enemy.get("boss", false) else ""]
	_box_name.add_theme_color_override("font_color", UiKit.BAD)
	var warn := ""
	if lvl > c.level:
		warn = "\n[color=#a5621a]This foe is above your level. Roaming foes in the area can help you catch up.[/color]"
	_set_reader("[i]%s[/i]" + warn, step.get("intro", ""))
	_box_text.visible_ratio = 1.0
	_clear_buttons()
	_buttons.add_child(UiKit.button(Deutsch.ui(c, "Not yet"), _close, 120))
	_buttons.add_child(UiKit.button(Deutsch.ui(c, "Fight!"), _fight.bind(step, lvl), 160))


func _fight(step: Dictionary, lvl: int) -> void:
	battle_requested.emit(step["enemy"], lvl, quest["id"], step.get("scene", ""))


func _show_choice(step: Dictionary) -> void:
	_showed_anything = true
	_lines = []
	# 0.58: your own hero looks out of the portrait when the choice is yours.
	_set_portrait("", c.char_name, Color("#5a7a9a"), {"look": c.doll_appearance()})
	_box_name.text = Deutsch.ui(c, "Your choice")
	_box_name.add_theme_color_override("font_color", UiKit.ACCENT)
	_set_reader("[i]%s[/i]", step.get("prompt", ""))
	_box_text.visible_ratio = 1.0
	_ask = {}
	_show_board(step)
	_clear_buttons()
	var opts: Array = c.visible_options(step)
	# 0.65: the first class or spec choice brings its tip, which may show over this panel (TipHost.choice_open).
	choice_tip = "class_choice" if opts.any(func(o: Dictionary) -> bool: return o.has("set_class")) else (
		"spec_choice" if opts.any(func(o: Dictionary) -> bool: return o.has("set_spec")) else "")
	if choice_tip != "":
		Tips.trigger(c, choice_tip)
	for i in opts.size():
		var btn := UiKit.button(Deutsch.weave(c, opts[i]["text"], false), _choose.bind(i))
		if opts[i].has("set_spec"):
			btn.tooltip_text = _spec_tip(opts[i]["set_spec"])
		_buttons.add_child(btn)


## Hover text for a specialisation option: what it is, its signature skill and its mastery.
func _spec_tip(sid: String) -> String:
	var db := GameDB.get_db()
	var sp := db.get_spec_variant(sid)
	var sig := db.get_skill(sp.get("skills", [{}])[0].get("id", ""))
	var ms: Dictionary = sp.get("mastery", {})
	return "%s\n\nSignature, at once: %s - %s\nMastery: %s - %s" % [sp.get("desc", ""), sig.get("name", ""), sig.get("desc", ""),
		ms.get("name", ""), CharacterData.format_mastery(sp, maxi(c.level, CharacterData.SPEC_LEVEL))]


func _choose(i: int) -> void:
	choice_tip = ""
	var lines := c.choose_option(quest["id"], i)
	source = "auto"
	Game.save()
	_show_lines(lines, _play_current_step)


func _show_reward(pick: String = "") -> void:
	_showed_anything = true
	_lines = []
	var choices := c.reward_choices(quest["id"])
	if pick == "" and choices.size() > 1:   # WoW-style: choose one of the rewards
		_set_portrait("narrator")
		_box_name.text = "%s: %s" % [Deutsch.ui(c, "Choose your reward"), Deutsch.weave(c, quest["name"], false)]
		_box_name.add_theme_color_override("font_color", UiKit.GOOD)
		_fmt = ""
		_box_text.text = "Pick one. Hover to compare with what you wear."
		_box_text.visible_ratio = 1.0
		_clear_buttons()
		for id: String in choices:
			var item := GameDB.get_db().get_item(id)
			var b := UiKit.button(String(item.get("name", id)), _show_reward.bind(id), 200)
			b.add_theme_color_override("font_color", UiKit.rarity_color(item).lightened(0.5))
			var cmp := Loot.compare(c, item)
			b.tooltip_text = UiKit.item_summary(item) + ("\nAgainst what you wear: " + cmp if cmp != "" else "")
			_buttons.add_child(b)
		return
	var result := c.claim_reward(quest["id"], pick)
	Game.save()
	_set_portrait("narrator")
	_box_name.text = "%s: %s" % [Deutsch.ui(c, "Quest complete"), Deutsch.weave(c, quest["name"], false)]
	_box_name.add_theme_color_override("font_color", UiKit.GOOD)
	var parts: Array = ["+%d XP" % int(result["xp"])]
	if int(result["credits"]) > 0:
		parts.append("+%d credits" % int(result["credits"]))
	var text := "  ".join(parts)
	var db := GameDB.get_db()
	for item_id in result["loot"]:
		var item := db.get_item(item_id)
		text += "\n[color=#%s]%s[/color]" % [UiKit.rarity_color(item).to_html(false), item.get("name", item_id)]
	var learned := String(c.last_learned)
	if learned != "":   # 0.73: something everyone learns from the story
		text += "\n[color=#7a2a1c][b]Learned:[/b] %s[/color]" % learned
	if int(result["levels_gained"]) > 0:
		text += "\n[color=#3f6f2a][b]Level up! You are now level %d. Press T to spend your points.[/b][/color]" % int(result["new_level"])
	var unlocked: Array = []
	for q in db.quests:
		if c.quest_status(q["id"]) in ["available", "offered"] and (q.get("requires", []).has(quest["id"]) or q.get("requires_any", []).has(quest["id"])):
			unlocked.append(q["name"])
	if not unlocked.is_empty():
		text += "\n[color=#6e5a42]New quests: %s[/color]" % ", ".join(unlocked)
	_fmt = ""
	_box_text.text = text
	_box_text.visible_ratio = 1.0
	_clear_buttons()
	_buttons.add_child(UiKit.button(Deutsch.ui(c, "Continue"), _close, 160))
