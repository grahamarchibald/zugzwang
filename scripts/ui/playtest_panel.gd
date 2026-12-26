class_name PlaytestPanel
extends Control
## The playtest screen (F9 on the title screen). Build a test hero of any class, level, specialisation, gear and
## talents, then explore with it or fight any enemy in the arena (one real fight with a report afterwards, or twenty
## quick automatic fights). The test hero is saved apart from the three character slots.

const CLASSES := ["warrior", "paladin", "mage", "wanderer"]
const TALENTS := [["auto", "Spent automatically"], ["none", "Unspent (spend them yourself)"]]

## The last setup, kept while the game runs so the screen comes back the way you left it.
static var setup := {"class": "warrior", "level": 5, "spec": "", "gear": "story", "talents": "auto",
	"difficulty": Difficulty.DEFAULT, "enemy_level": {}}

var hero: CharacterData
var _class_opt: OptionButton
var _level_spin: SpinBox
var _spec_opt: OptionButton
var _gear_opt: OptionButton
var _talent_opt: OptionButton
var _diff_opt: OptionButton
var _summary: Label
var _report: Label
var _enemy_rows: VBoxContainer
var _sim_labels := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.05, 0.03, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var panel := UiKit.framed_panel(14)
	margin.add_child(panel)
	var root := UiKit.vbox(10)
	panel.add_child(root)

	var head := UiKit.hbox(12)
	root.add_child(head)
	head.add_child(UiKit.label("Playtest", 30, UiKit.ACCENT))
	var note := UiKit.label("A test hero, saved apart from your three characters.", 14, UiKit.MUTED)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(note)
	var gap := UiKit.spacer()
	head.add_child(gap)
	head.add_child(UiKit.button("Close (F9)", close, 140))

	var cols := UiKit.hbox(16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)

	# Left: the hero.
	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size.x = 420
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(left_scroll)
	var left := UiKit.vbox(8)
	left.custom_minimum_size.x = 400
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.add_child(left)
	left.add_child(UiKit.label("Hero", 20, UiKit.ACCENT))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	left.add_child(grid)
	_class_opt = _option(grid, "Class", CLASSES.map(func(c: String) -> String: return GameDB.get_db().get_class_def(c)["name"]))
	_class_opt.select(maxi(0, CLASSES.find(setup["class"])))
	grid.add_child(UiKit.label("Level", 15))
	_level_spin = SpinBox.new()
	_level_spin.min_value = 1
	_level_spin.max_value = CharacterData.MAX_LEVEL
	_level_spin.value = setup["level"]
	_level_spin.value_changed.connect(func(_v: float) -> void: _changed())
	grid.add_child(_level_spin)
	_spec_opt = _option(grid, "Specialisation", [])
	_gear_opt = _option(grid, "Gear", Playtest.GEAR.map(func(g: String) -> String: return Playtest.GEAR_NAMES[g]))
	_gear_opt.select(maxi(0, Playtest.GEAR.find(setup["gear"])))
	_talent_opt = _option(grid, "Talents", TALENTS.map(func(t: Array) -> String: return t[1]))
	_talent_opt.select(0 if setup["talents"] == "auto" else 1)
	_diff_opt = _option(grid, "Difficulty", Difficulty.IDS.map(func(d: String) -> String: return Difficulty.display_name(d)))
	_diff_opt.select(maxi(0, Difficulty.IDS.find(setup["difficulty"])))
	_class_opt.item_selected.connect(func(_i: int) -> void:
		setup["spec"] = ""
		_changed())
	for o: OptionButton in [_spec_opt, _gear_opt, _talent_opt, _diff_opt]:
		o.item_selected.connect(func(_i: int) -> void: _changed())

	_summary = UiKit.wrap_label("", 14, UiKit.TEXT)
	left.add_child(_summary)
	var go := UiKit.button("Explore the world with this hero", func(): Game.start_playtest(_fresh_hero()), 380)
	left.add_child(go)
	left.add_child(UiKit.wrap_label("In the world, F9 opens the playtest tools: heal, credits, level, travel.", 13))
	left.add_child(UiKit.label("Last arena fight", 18, UiKit.ACCENT))
	_report = UiKit.wrap_label("None yet.", 14, UiKit.TEXT)
	left.add_child(_report)

	# Right: the arena.
	var right := UiKit.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(UiKit.label("Arena", 20, UiKit.ACCENT))
	right.add_child(UiKit.wrap_label("Fight: one real battle from full health, then a report here. Sim ×20: twenty automatic fights played by the balance autopilot.", 13))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_enemy_rows = UiKit.vbox(4)
	_enemy_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_enemy_rows)
	_build_enemies()

	_fill_specs()
	_changed()
	_show_report(Game.arena_report)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F9 or event.keycode == KEY_ESCAPE):
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	queue_free()


func _option(grid: GridContainer, title: String, items: Array) -> OptionButton:
	grid.add_child(UiKit.label(title, 15))
	var o := OptionButton.new()
	o.custom_minimum_size.x = 250
	for it: String in items:
		o.add_item(it)
	grid.add_child(o)
	return o


func _fill_specs() -> void:
	_spec_opt.clear()
	_spec_opt.add_item("None")
	_spec_opt.set_item_metadata(0, "")
	var cid: String = CLASSES[_class_opt.selected]
	var pick := 0
	for sp in GameDB.get_db().specs_for(cid):
		_spec_opt.add_item(sp["name"])
		_spec_opt.set_item_metadata(_spec_opt.item_count - 1, sp["id"])
		if sp["id"] == setup["spec"]:
			pick = _spec_opt.item_count - 1
	_spec_opt.select(pick)


func _changed() -> void:
	var cid: String = CLASSES[_class_opt.selected]
	if cid != setup["class"] or _spec_opt.item_count == 0:
		setup["class"] = cid
		_fill_specs()
	setup["level"] = int(_level_spin.value)
	_spec_opt.disabled = setup["level"] < CharacterData.SPEC_LEVEL or cid == CharacterData.WANDERER
	setup["spec"] = "" if _spec_opt.disabled else String(_spec_opt.get_item_metadata(_spec_opt.selected))
	setup["gear"] = Playtest.GEAR[_gear_opt.selected]
	setup["talents"] = TALENTS[_talent_opt.selected][0]
	setup["difficulty"] = Difficulty.IDS[_diff_opt.selected]
	hero = _fresh_hero()
	_summary.text = summary(hero)
	for k in _sim_labels:
		_sim_labels[k].text = ""


func _fresh_hero() -> CharacterData:
	return Playtest.build(setup["class"], setup["level"], setup["spec"], setup["gear"], setup["talents"], setup["difficulty"])


## One paragraph about a test hero: level, class, spec, health, stats, talents, gear.
static func summary(c: CharacterData) -> String:
	var f := c.to_fighter()
	var st := c.final_stats()
	var spec := c.spec_def()
	var gear: Array = []
	for slot in c.equipped:
		var id := String(c.equipped[slot])
		if id != "":
			gear.append(String(GameDB.get_db().get_item(id).get("name", id)))
	return "Level %d %s%s · %s\n%d HP · Strength %d · Constitution %d · Intellect %d · Agility %d\nTalents: %d of %d spent%s\nGear: %s" % [
		c.level, c.class_def()["name"], (" (%s)" % spec["name"]) if not spec.is_empty() else "",
		Difficulty.display_name(c.difficulty), f.max_hp, int(st.get("iron", 0)), int(st.get("salt", 0)),
		int(st.get("flame", 0)), int(st.get("tide", 0)), c.talent_points_spent(), c.talent_points_total(),
		(" · " + c.identity()) if c.identity() != "" else "", ", ".join(gear) if not gear.is_empty() else "nothing"]


## Every enemy, lowest level first, each with a level to fight it at.
func _build_enemies() -> void:
	var db := GameDB.get_db()
	var story := {}
	for b in Playtest.story_battles():
		story[b["enemy"]] = maxi(int(story.get(b["enemy"], 0)), int(b["level"]))
	var ids: Array = db.enemies.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var la := _default_level(db, story, a)
		var lb := _default_level(db, story, b)
		return la < lb if la != lb else a < b)
	for id: String in ids:
		var e: Dictionary = db.enemies[id]
		var row := UiKit.hbox(8)
		_enemy_rows.add_child(row)
		var name_l := UiKit.label("%s%s" % [e.get("name", id), "  ★" if e.get("boss", false) else ""], 15)
		name_l.custom_minimum_size.x = 200
		name_l.clip_text = true
		row.add_child(name_l)
		var spin := SpinBox.new()
		spin.min_value = 1
		spin.max_value = 12
		spin.prefix = "Lv"
		spin.value = int(setup["enemy_level"].get(id, _default_level(db, story, id)))
		spin.value_changed.connect(func(v: float) -> void: setup["enemy_level"][id] = int(v))
		row.add_child(spin)
		row.add_child(UiKit.button("Fight", func(): Game.start_arena(_fresh_hero(), id, int(spin.value)), 80))
		row.add_child(UiKit.button("Sim ×20", func(): _sim(id, int(spin.value)), 90))
		var res := UiKit.label("", 14, UiKit.MUTED)
		res.clip_text = true
		res.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(res)
		_sim_labels[id] = res


static func _default_level(db: GameDB, story: Dictionary, id: String) -> int:
	return int(story.get(id, db.enemies[id].get("level", 1)))


func _sim(enemy_id: String, level: int) -> void:
	var r := Playtest.quick_sim(hero, enemy_id, level, setup["difficulty"])
	var lab: Label = _sim_labels[enemy_id]
	lab.text = sim_text(r)
	var pct: float = float(r["wins"]) / float(r["runs"])
	lab.add_theme_color_override("font_color", UiKit.GOOD if pct >= 0.75 else (UiKit.WARN if pct >= 0.5 else UiKit.BAD))


static func sim_text(r: Dictionary) -> String:
	return "%d%% wins · %.1f rounds · %d%% HP · %.1f pots" % [
		roundi(100.0 * r["wins"] / r["runs"]), r["rounds"], roundi(100.0 * r["hp_left"]), r["potions"]]


func _show_report(r: Dictionary) -> void:
	if r.is_empty():
		return
	_report.text = report_text(r)


## The arena report: result, rounds, health left, potions, damage by ability.
static func report_text(r: Dictionary) -> String:
	var res := "Fled" if r.get("fled", false) else ("Won" if r.get("won", false) else "Lost")
	var lines: Array = ["%s against %s (level %d) in %d rounds" % [res, r.get("enemy", "?"), int(r.get("level", 0)), int(r.get("rounds", 0))],
		"%d%% HP left · %d potions · %d damage dealt · %d taken" % [roundi(100.0 * float(r.get("hp_left", 0))),
			int(r.get("potions", 0)), int(r.get("dealt", 0)), int(r.get("taken", 0))]]
	var by: Dictionary = r.get("by_skill", {})
	var keys: Array = by.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(by[a]) > int(by[b]))
	var total := maxi(1, int(r.get("dealt", 0)))
	for k: String in keys:
		lines.append("   %s: %d (%d%%)" % [k, int(by[k]), roundi(100.0 * int(by[k]) / total)])
	return "\n".join(lines)
