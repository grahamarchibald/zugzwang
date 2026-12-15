class_name CharacterSheet
extends Control
## Character & Talents screen (T): stats on the left, the character large in the middle, the talent tree on the right.
## `editable` (on the map) allows spending attribute and talent points; in battle it is view-only.

signal closed
signal changed

const BG := Color("#14100d")
const PANEL := Color("#211a15")
const PANEL_2 := Color("#2b221b")
const EDGE := Color("#6b5233")
const TEXT := Color("#e8dcc8")
const MUTED := Color("#a89a86")
const BONUS := Color("#8fd17f")
const GOLD := UiKit.GOLD

var c: CharacterData
var editable := false
var _body: Control
var _detail: RichTextLabel


func _init(p_char: CharacterData, p_editable: bool = true) -> void:
	c = p_char
	editable = p_editable


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rebuild()


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode in [KEY_T, KEY_ESCAPE]:
		closed.emit()
		get_viewport().set_input_as_handled()


func _rebuild() -> void:
	if _body != null:
		_body.queue_free()
	_body = Control.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_body)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.02, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.add_child(center)
	var frame := PanelContainer.new()
	var sb := UiKit._box(BG, EDGE, 6, 14, 3)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 18
	frame.add_theme_stylebox_override("panel", sb)
	frame.custom_minimum_size = Vector2(1220, 650)
	center.add_child(frame)
	var outer := UiKit.vbox(8)
	frame.add_child(outer)

	var head := UiKit.hbox(12)
	outer.add_child(head)
	var title := UiKit.label(c.char_name, 30, GOLD)
	title.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(title)
	head.add_child(UiKit.label("Level %d %s" % [c.level, c.class_def().get("name", "")], 17, MUTED))
	head.add_child(UiKit.spacer())
	if not editable:
		head.add_child(UiKit.label("View only during battle", 14, UiKit.WARN))
	head.add_child(UiKit.button("Close (T)", func(): closed.emit(), 120))

	var cols := UiKit.hbox(14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(cols)
	cols.add_child(_stats_column())
	cols.add_child(_stage())
	cols.add_child(_talent_column())


# --------------------------------------------------------------------------- left: stats

func _stats_column() -> Control:
	var p := _dark_panel(12)
	p.custom_minimum_size.x = 340
	var v := UiKit.vbox(3)
	p.add_child(v)
	var s := c.final_stats()
	var cd := c.class_def()
	var res: Dictionary = cd["resource"]
	var wins := 0
	for k in c.victories.keys():
		wins += int(c.victories[k])
	_row(v, "Character", "Level %d %s" % [c.level, cd.get("name", "")])
	_row(v, "Experience", "%d / %d" % [c.xp, c.xp_to_next()] if c.level < CharacterData.MAX_LEVEL else "Max level")
	_row(v, "Victories", str(wins))
	_rule(v)
	_row(v, "Health", "%d" % int(s["max_hp"]))
	var regen := float(s["resource_regen"]) + float(c.talent_mods().get("resource_regen", 0.0))
	_row(v, res["name"], "%d%s" % [int(s["resource_max"]), ("  +%d/turn" % int(regen)) if res["type"] == "mana" else "  builds in combat"])
	var gear := _gear_bonus()
	var unspent := c.stat_points_unspent()
	for stat in CharacterData.CORE_STATS:
		var base := int(s[stat]) - int(gear.get(stat, 0))
		var row := _row(v, stat.capitalize(), str(base), int(gear.get(stat, 0)))
		row.tooltip_text = UiKit.STAT_INFO[stat]
		if editable:
			var plus := UiKit.button("+", _allocate.bind(stat), 30)
			plus.disabled = unspent <= 0
			row.add_child(plus)
	if editable:
		var pts := UiKit.hbox(8)
		pts.add_child(UiKit.label("Attribute points: %d" % unspent, 14, BONUS if unspent > 0 else MUTED))
		pts.add_child(UiKit.spacer())
		pts.add_child(UiKit.button("Reset", _reset_stats, 70))
		v.add_child(pts)
	_rule(v)
	var weapon := GameDB.get_db().get_item(c.equipped.get("main_hand", ""))
	var off := GameDB.get_db().get_item(c.equipped.get("off_hand", ""))
	_row(v, "Main hand", "%d dmg (%s)" % [int(s["weapon_damage"]), String(s["weapon_stat"]).capitalize()])
	_row(v, "", weapon.get("name", "Bare hands"), 0, 13)
	_row(v, "Off hand", off.get("name", "None"))
	var armor_pct := 100.0 - 10000.0 / (100.0 + float(s["armor"]))
	var ward_pct := 100.0 - 10000.0 / (100.0 + float(s["ward"]))
	_row(v, "Armor", "%d  (−%d%% physical)" % [int(s["armor"]), int(armor_pct)])
	_row(v, "Ward", "%d  (−%d%% magic)" % [int(s["ward"]), int(ward_pct)])
	var mods := c.talent_mods()
	_row(v, "Crit / Block", "+%d%% / +%d%%" % [int(s["crit"] + mods.get("crit", 0.0)), int(s["block"] + mods.get("block", 0.0))])
	return p


func _gear_bonus() -> Dictionary:
	var out := {}
	for slot in CharacterData.SLOTS:
		var item := GameDB.get_db().get_item(c.equipped.get(slot, ""))
		for k in item.get("stats", {}).keys():
			if k in CharacterData.CORE_STATS:
				out[k] = int(out.get(k, 0)) + int(item["stats"][k])
	return out


func _row(parent: Control, key: String, value: String, bonus: int = 0, size: int = 15) -> HBoxContainer:
	var row := UiKit.hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var k := UiKit.label(key, size, MUTED)
	k.custom_minimum_size.x = 112
	row.add_child(k)
	row.add_child(UiKit.label(value, size, TEXT))
	if bonus != 0:
		row.add_child(UiKit.label("%+d" % bonus, size, BONUS))
	row.add_child(UiKit.spacer())
	parent.add_child(row)
	return row


func _rule(parent: Control) -> void:
	var r := ColorRect.new()
	r.color = Color(EDGE, 0.6)
	r.custom_minimum_size.y = 1
	parent.add_child(r)


func _dark_panel(pad: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit._box(PANEL, Color(EDGE, 0.8), 4, pad, 1))
	return p


# --------------------------------------------------------------------------- middle: the character

func _stage() -> Control:
	var stage := Stage.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(380, 0)
	var doll := ArtFigure.humanoid(c.doll_appearance())
	doll.scale = Vector2(2.4, 2.4)
	stage.add_child(doll)
	stage.doll = doll
	return stage


class Stage:
	extends Control
	## Dark vignette with a lit pedestal; keeps the doll standing at the bottom centre.
	var doll: Node2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		resized.connect(_place)

	func _place() -> void:
		if doll != null:
			doll.position = Vector2(size.x * 0.5, size.y * 0.86)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("#1b1511"))
		var c := Vector2(size.x * 0.5, size.y * 0.55)
		for i in 12:
			var k := 1.0 - i / 12.0
			draw_circle(c, size.y * 0.55 * k, Color(0.55, 0.4, 0.22, 0.035))
		var floor_y := size.y * 0.86
		draw_set_transform(Vector2(size.x * 0.5, floor_y), 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, size.x * 0.34, Color(0.0, 0.0, 0.0, 0.45))
		draw_circle(Vector2.ZERO, size.x * 0.26, Color(0.7, 0.55, 0.3, 0.12))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_rect(r, Color("#6b5233"), false, 2.0)


# --------------------------------------------------------------------------- right: talents

func _talent_column() -> Control:
	var p := _dark_panel(12)
	p.custom_minimum_size.x = 390
	var v := UiKit.vbox(8)
	p.add_child(v)
	var tree := c.talent_tree()
	var head := UiKit.hbox(8)
	var t := UiKit.label(tree.get("name", "Talents"), 20, GOLD)
	t.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(t)
	head.add_child(UiKit.spacer())
	var unspent := c.talent_points_unspent()
	head.add_child(UiKit.label("%d point%s" % [unspent, "" if unspent == 1 else "s"], 15, BONUS if unspent > 0 else MUTED))
	v.add_child(head)
	var view := TalentTreeView.new(c, editable)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.hovered.connect(_show_talent)
	view.learned.connect(_learn)
	v.add_child(view)
	if not c.spec_def().is_empty():
		view.custom_minimum_size.y = 290
		v.add_child(_spec_strip())
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.fit_content = true
	_detail.scroll_active = false
	_detail.custom_minimum_size = Vector2(360, 66)
	_detail.add_theme_color_override("default_color", TEXT)
	_detail.add_theme_font_size_override("normal_font_size", 14)
	_detail.add_theme_font_size_override("bold_font_size", 15)
	_detail.text = "[color=#a89a86]Hover a talent for details.%s[/color]" % (" Click to learn it." if editable else "")
	v.add_child(_detail)
	if editable:
		var row := UiKit.hbox(8)
		row.add_child(UiKit.label("1 point per level from level 2", 13, MUTED))
		row.add_child(UiKit.spacer())
		row.add_child(UiKit.button("Reset talents", _reset_talents, 130))
		v.add_child(row)
	return p


## The spec in brief: its name and mastery, then each pick-one-of-three row as three small icons (click to pick).
func _spec_strip() -> Control:
	var sp := c.spec_def()
	var v := UiKit.vbox(4)
	var head := UiKit.hbox(8)
	var t := UiKit.label(sp["name"], 17, GOLD)
	t.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(t)
	head.add_child(UiKit.label(sp.get("mastery", {}).get("name", ""), 13, MUTED))
	head.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(head)
	var rows := UiKit.hbox(14)
	for r in c.spec_rows():
		var cell := UiKit.hbox(3)
		cell.add_child(UiKit.label("%d" % int(r["level"]), 13, TEXT if r["open"] else MUTED))
		for o in r["options"]:
			var b := Button.new()
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(36, 36)
			var icon := SkillIcon.new(o.get("skill", ""), 34)
			if o.get("skill", "") == "":
				icon.glyph_override = TalentTreeView.glyph_for(o)
			icon.dim = r["picked"] != o["id"]
			icon.position = Vector2(1, 1)
			b.add_child(icon)
			if r["picked"] == o["id"]:
				var ring := TalentTreeView.Ring.new()
				ring.state = "max"
				ring.size = Vector2(36, 36)
				b.add_child(ring)
			b.mouse_entered.connect(_show_spec_option.bind(r, o))
			b.pressed.connect(_pick_spec.bind(int(r["level"]), o["id"]))
			cell.add_child(b)
		rows.add_child(cell)
	v.add_child(rows)
	head.mouse_entered.connect(func(): _detail.text = "[b][color=#e7c56f]%s[/color][/b]  [color=#a89a86]Mastery: %s[/color]\n%s" % [
		sp["name"], sp.get("mastery", {}).get("name", ""), c.mastery_text()])
	return v


func _show_spec_option(r: Dictionary, o: Dictionary) -> void:
	var state := "chosen" if r["picked"] == o["id"] else ("level %d row" % int(r["level"]) if r["open"] else "opens at level %d" % int(r["level"]))
	_detail.text = "[b][color=#e7c56f]%s[/color][/b]  [color=#a89a86]%s[/color]\n%s" % [o["name"], state, o.get("desc", "")]


func _pick_spec(row_level: int, option_id: String) -> void:
	if editable and c.pick_spec_option(row_level, option_id):
		Sfx.play("level_up", -8.0)
		_changed()


func _show_talent(node_id: String) -> void:
	var node := c.talent_node(node_id)
	var rank := c.talent_rank(node_id)
	var txt := "[b][color=#e7c56f]%s[/color][/b]  [color=#a89a86]Rank %d / %d[/color]\n%s" % [node.get("name", ""), rank,
		int(node.get("max_rank", 1)), node.get("desc", "")]
	if editable:
		var check := c.can_learn_talent(node_id)
		if not check["ok"]:
			txt += "  [color=#d0806a](%s)[/color]" % check["reason"]
	_detail.text = txt


func _learn(node_id: String) -> void:
	if editable and c.learn_talent(node_id):
		Sfx.play("level_up", -8.0)
		_changed()


func _allocate(stat: String) -> void:
	if c.allocate_stat(stat):
		_changed()


func _reset_stats() -> void:
	c.reset_stats()
	_changed()


func _reset_talents() -> void:
	c.reset_talents()
	_changed()


func _changed() -> void:
	changed.emit()
	_rebuild.call_deferred()
