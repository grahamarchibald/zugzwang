class_name Journal
extends Control
## The book opened over the overworld, in two modes (0.48): the journal (J: Quests, Words, Settings) and the hero
## (T: Character, Talents, Equipment, Abilities). J and T switch between them; pressing the open one's key, or Esc,
## closes it. Emits `closed` when the player closes it.

signal closed

var _tabs: TabContainer
var _header: HBoxContainer
var _xp_bar: ProgressBar
var c: CharacterData
## True once the Equipment tab (the bag) has been looked at: closing the Journal then clears the NEW marks.
var saw_bag := false
var _equip_slot: String = ""
var _equip_bag_id: String = ""
var equipment_view: Control = null
var _build_state: Dictionary = {}
const MODE_TABS := {"journal": ["Quests", "Words", "Bestiary", "Tips", "Settings"], "hero": ["Character", "Talents", "Equipment", "Abilities"]}
var mode := "journal"
## Quests tab: which quests the log lists ("all", "main", "side", "offered", "done"), and the quest whose Abandon
## button is waiting for its second press.
var quest_filter := "all"
var _confirm_abandon := ""
## 0.68: the quest clicked on the tracker, picked out in the log ("" for none).
var focus_quest := ""


## In battle (0.48.1) T opens the hero half view-only: nothing can be spent, equipped or saved.
var view_only := false


func _init(p_mode: String = "journal", p_view_only: bool = false) -> void:
	mode = p_mode
	view_only = p_view_only


func _ready() -> void:
	c = Game.character
	theme = Brand.make_theme()   # 0.72: the book is the first screen in the woodcut kit
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.04, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var book := Brand.panel("panel")
	margin.add_child(book)
	var root := UiKit.vbox(5)
	book.add_child(root)
	_header = UiKit.hbox(10)
	root.add_child(_header)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	for tab_name in ["Quests", "Character", "Talents", "Equipment", "Abilities", "Words", "Bestiary", "Tips", "Settings"]:
		var scroll := ScrollContainer.new()
		scroll.name = tab_name
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_tabs.add_child(scroll)
	_tabs.tab_changed.connect(func(i: int): if _tabs.get_child(i).name == "Equipment": saw_bag = true)
	_tabs.tab_changed.connect(func(i: int): if _tabs.get_child(i).name == "Bestiary" and _bestiary_dirty: _fill_bestiary())
	_tabs.tab_changed.connect(func(i: int): if _tabs.get_child(i).name != "Character" and not pending_stats.is_empty():
		_keep_plan()
		_fill_tab("Character", _build_character()))
	refresh()
	set_mode(mode)


## Shows the journal's tabs or the hero's (see MODE_TABS); `tab` picks one of them.
func set_mode(p_mode: String, tab: String = "") -> void:
	_keep_plan()
	mode = p_mode
	var names: Array = MODE_TABS[mode]
	for i in _tabs.get_tab_count():
		_tabs.set_tab_hidden(i, not names.has(String(_tabs.get_child(i).name)))
	var want := tab if names.has(tab) else String(names[0])
	_tabs.current_tab = _tabs.get_node(want).get_index()
	_build_header()


## 0.68: the Quests tab, scrolled to `quest_id` with its row picked out (from a click on the tracker).
func show_quest(quest_id: String) -> void:
	focus_quest = quest_id
	quest_filter = "all"
	show_tab("Quests")
	_fill_tab("Quests", _build_quests())
	if quest_id == "":
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var scroll: ScrollContainer = _tabs.get_node("Quests")
	var row := scroll.find_child("quest_" + quest_id, true, false) as Control
	if row != null:
		scroll.ensure_control_visible(row)


func show_tab(tab: String) -> void:
	for m: String in MODE_TABS:
		if (MODE_TABS[m] as Array).has(tab):
			set_mode(m, tab)


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo:
		return
	var on_bag: bool = mode == "hero" and _tabs != null and _tabs.get_current_tab_control() != null \
		and _tabs.get_current_tab_control().name == "Equipment"
	if ke.keycode == KEY_ESCAPE or (ke.keycode == KEY_J and mode == "journal") or (ke.keycode == KEY_T and mode == "hero" and not on_bag) \
			or (ke.keycode == KEY_B and on_bag):
		get_viewport().set_input_as_handled()
		_close()
	elif ke.keycode == KEY_B and not view_only:   # 0.65: B is the bag
		get_viewport().set_input_as_handled()
		show_tab("Equipment")
	elif ke.keycode in [KEY_J, KEY_T] and not view_only:
		get_viewport().set_input_as_handled()
		if ke.keycode == KEY_T and on_bag:
			show_tab("Character")
		else:
			set_mode("journal" if ke.keycode == KEY_J else "hero")


func refresh() -> void:
	var vp: Viewport = get_viewport()
	var focus_owner: Control = vp.gui_get_focus_owner() if vp != null else null
	var cur_tab: Control = _tabs.get_current_tab_control() if _tabs != null else null
	var restore_equip_focus: bool = cur_tab != null and cur_tab.name == "Equipment" \
		and equipment_view != null and focus_owner != null \
		and (focus_owner == equipment_view or equipment_view.is_ancestor_of(focus_owner))
	_build_header()
	_fill_tab("Quests", _build_quests())
	_fill_tab("Character", _build_character())
	_fill_tab("Talents", _build_talents())
	_fill_tab("Equipment", _build_equipment())
	_fill_tab("Abilities", _build_abilities())
	_fill_tab("Words", _build_words())
	_bestiary_dirty = true   # 0.64: built only when you open it (it draws a figure for every foe)
	if cur_tab != null and cur_tab.name == "Bestiary":
		_fill_bestiary()
	_title_bestiary()
	_fill_tab("Tips", _build_tips())
	_fill_tab("Settings", _build_settings())
	var stat_pts := c.stat_points_unspent()
	var tal_pts := c.talent_points_unspent()
	_tabs.set_tab_title(1, "Character (%d)" % stat_pts if stat_pts > 0 else "Character")
	_tabs.set_tab_title(2, "Talents (%d)" % tal_pts if tal_pts > 0 else "Talents")
	var fresh := c.new_items.filter(func(id): return c.inventory.has(id)).size()
	_tabs.set_tab_title(3, "Equipment (%d new)" % fresh if fresh > 0 else "Equipment")
	if restore_equip_focus and equipment_view != null:
		equipment_view.focus_selected_slot()
	if view_only:
		for tab in ["Character", "Talents", "Equipment"]:
			_lock(_tabs.get_node(tab))
		return
	Game.save()


## View only: every button that would change the hero is greyed out (selecting an item to read it still works).
const _CHANGES := ["+", "−", "Besiegeln", "Undo", "Recommended", "Reset", "Equip", "Unequip", "Drop", "Learn", "Save", "Load",
	"Rename", "Clear", "Choose", "Sell", "Use", "Lock", "Unlock"]


func _lock(n: Node) -> void:
	var b := n as BaseButton
	if b != null and b is Button:
		var t := (b as Button).text.strip_edges()
		for w: String in _CHANGES:
			if t == w or t.begins_with(w + " ") or t.begins_with("✓ " + w):
				b.disabled = true
				b.tooltip_text = "View only during battle."
	for ch in n.get_children():
		_lock(ch)


var _bestiary_dirty := true


func _fill_bestiary() -> void:
	_bestiary_dirty = false
	_fill_tab("Bestiary", BestiaryView.create(c, func():
		_title_bestiary()
		Game.save()))


func _title_bestiary() -> void:
	var unread := int(Bestiary.counts(c)["unread"])
	_tabs.set_tab_title(_tabs.get_node("Bestiary").get_index(), "Bestiary (%d new)" % unread if unread > 0 else "Bestiary")


func _fill_tab(tab_name: String, content: Control) -> void:
	var scroll: ScrollContainer = _tabs.get_node(tab_name)
	for child in scroll.get_children():
		child.queue_free()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)


func _build_header() -> void:
	for child in _header.get_children():
		child.queue_free()
	var cd := c.class_def()
	var rt := Renown.title(c)
	var title := UiKit.label("%s — Level %d %s%s" % [c.char_name, c.level, cd["name"], ("  ·  " + rt) if rt != "" else ""], 24, UiKit.ink_tone(Color(cd["color"])))
	_header.add_child(title)
	_xp_bar = UiKit.bar(Color("#6b4f9a"), 20)
	_xp_bar.custom_minimum_size.x = 220
	_xp_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if c.level >= CharacterData.MAX_LEVEL:
		var pr := Renown.progress(c.renown_xp)
		if int(pr["rank"]) >= Renown.max_rank():
			UiKit.set_bar(_xp_bar, 1, 1, "Renown: the highest rank")
		else:
			UiKit.set_bar(_xp_bar, int(pr["into"]), int(pr["need"]), "Renown %d · %d / %d" % [int(pr["rank"]), int(pr["into"]), int(pr["need"])])
		_xp_bar.tooltip_text = "At the level cap your XP counts as renown. Each rank brings a reward: see Character → Renown."
	else:
		UiKit.set_bar(_xp_bar, c.xp, c.xp_to_next(), "XP %d / %d" % [c.xp, c.xp_to_next()])
	_header.add_child(_xp_bar)
	_header.add_child(UiKit.label("Credits: %d" % c.credits, 16, UiKit.ACCENT))
	_header.add_child(UiKit.label("Potions: %d" % int(c.inventory.get("health_potion", 0)), 16, UiKit.GOOD))
	_header.add_child(UiKit.spacer())
	if view_only:
		_header.add_child(UiKit.label("View only during battle", 15, UiKit.WARN))
		_header.add_child(UiKit.button("Close (T)", _close, 106))
		return
	var other := "hero" if mode == "journal" else "journal"
	_header.add_child(UiKit.button("Hero (T)" if other == "hero" else "Journal (J)", set_mode.bind(other), 116))
	_header.add_child(UiKit.button("Save & Quit", _on_save_and_menu, 116))
	_header.add_child(UiKit.button("Close (%s)" % ("J" if mode == "journal" else "T"), _close, 106))


# --------------------------------------------------------------------------- button handlers

func _on_save_and_menu() -> void:
	_keep_plan()
	Game.save()
	Game.goto_menu()


## 0.48: attribute points wait as a plan (with a preview) until you confirm them.
var pending_stats: Dictionary = {}


func _pending_total() -> int:
	var n := 0
	for st: String in pending_stats:
		n += int(pending_stats[st])
	return n


func _on_allocate(stat: String) -> void:
	if _pending_total() < c.stat_points_unspent():
		pending_stats[stat] = int(pending_stats.get(stat, 0)) + 1
	_fill_tab("Character", _build_character())


func _on_unallocate(stat: String) -> void:
	if int(pending_stats.get(stat, 0)) > 0:
		pending_stats[stat] = int(pending_stats[stat]) - 1
		if int(pending_stats[stat]) == 0:
			pending_stats.erase(stat)
	_fill_tab("Character", _build_character())


func _on_recommend() -> void:
	pending_stats = c.recommended_points(c.stat_points_unspent())
	_fill_tab("Character", _build_character())


func _on_confirm_stats() -> void:
	var before := StatThresholds.reached(c.final_stats())
	for st: String in pending_stats:
		for i in int(pending_stats[st]):
			c.allocate_stat(st)
	pending_stats.clear()
	_new_seals = []   # the milestones this plan reached: the rose stamps them (StatRose._stamp)
	for t: Dictionary in StatThresholds.reached(c.final_stats()):
		if not before.any(func(b: Dictionary) -> bool: return b["stat"] == t["stat"] and b["at"] == t["at"]):
			_new_seals.append("%s@%d" % [t["stat"], int(t["at"])])
	Sfx.play("shield" if not _new_seals.is_empty() else "block", -6.0)
	refresh()


## Planned attribute points are kept when the screen closes, the tab changes or the game is saved: pressing + and
## then closing used to throw the plan away, which looked like lost points.
func _keep_plan() -> void:
	if view_only or pending_stats.is_empty():
		return
	for st: String in pending_stats:
		for i in int(pending_stats[st]):
			c.allocate_stat(st)
	pending_stats.clear()


func _close() -> void:
	_keep_plan()
	closed.emit()


func _on_undo_stats() -> void:
	pending_stats.clear()
	_fill_tab("Character", _build_character())


func _on_reset_stats() -> void:
	pending_stats.clear()
	c.reset_stats()
	refresh()


func _on_reset_talents() -> void:
	if c.pay_talent_reset() == "":
		Game.save()
	refresh()


func _on_pick_spec(row_level: int, option_id: String) -> void:
	c.pick_spec_option(row_level, option_id)
	refresh()


func _on_learn(node_id: String) -> void:
	c.learn_talent(node_id)
	refresh()


func _on_unequip(slot: String) -> void:
	c.unequip(slot)
	refresh()


func _on_equip(item_id: String) -> void:
	c.equip(item_id)
	refresh()


func _on_drop(item_id: String) -> void:
	var item: Dictionary = GameDB.get_db().get_item(item_id)
	var count: int = int(c.inventory.get(item_id, 0))
	if count <= 0:
		return
	c.drop_item(item_id, count if String(item.get("slot", "")) == "junk" else 1)
	refresh()


# --------------------------------------------------------------------------- Quests (log)

const STATUS_LABELS := {"available": ["NEW", UiKit.ACCENT], "in_progress": ["IN PROGRESS", UiKit.WARN],
	"done": ["DONE", UiKit.GOOD], "locked": ["LOCKED", UiKit.MUTED], "offered": ["OFFERED", UiKit.MUTED]}
const QUEST_FILTERS := [["all", "All"], ["main", "Main story"], ["side", "Side quests"], ["offered", "Offered"], ["done", "Done"]]


## The Quests tab (0.48): filters, your log (track, untrack, abandon), quests on offer, then the chapter overview.
func _build_quests() -> Control:
	var db := GameDB.get_db()
	var box := UiKit.vbox(10)
	var objs := c.objectives()
	var offers := c.offered_quests()
	var bar := UiKit.hbox(8)
	box.add_child(bar)
	for f: Array in QUEST_FILTERS:
		var label := String(f[1])
		if f[0] == "offered" and not offers.is_empty():
			label += " (%d)" % offers.size()
		var b := UiKit.button(label, func():
			quest_filter = String(f[0])
			_confirm_abandon = ""
			_fill_tab("Quests", _build_quests()), 0)
		b.toggle_mode = true
		b.button_pressed = quest_filter == f[0]
		bar.add_child(b)
	bar.add_child(UiKit.spacer())
	bar.add_child(UiKit.label("◆ on the tracker: %d of %d" % [c.tracked_objectives().size(), CharacterData.TRACK_MAX], 13, UiKit.MUTED))
	var hide := CheckBox.new()
	hide.text = "Hide untracked side quests on the map"
	hide.add_theme_font_size_override("font_size", 13)
	hide.button_pressed = c.hide_untracked
	hide.tooltip_text = "No ! or ? over givers of side quests you aren't tracking, on the screen or the map. Main story quests always show."
	hide.toggled.connect(func(on: bool) -> void:
		c.hide_untracked = on
		refresh())
	bar.add_child(hide)
	if quest_filter in ["all", "main", "side"]:
		var shown := objs.filter(func(o: Dictionary) -> bool:
			return quest_filter == "all" or (quest_filter == "side") == bool(o["side"]))
		var lp := UiKit.panel(UiKit.PANEL_LIGHT, 12)
		var lv := UiKit.vbox(6)
		lp.add_child(lv)
		lv.add_child(UiKit.label("Your log", 22, UiKit.ACCENT))
		if shown.is_empty():
			lv.add_child(UiKit.label("Nothing here right now.", 14, UiKit.MUTED))
		for o: Dictionary in shown:
			lv.add_child(_log_row(o))
		box.add_child(lp)
	var bounties := Bounties.summary(c)
	if quest_filter in ["all", "side"] and not bounties.is_empty():
		var bp := UiKit.panel(UiKit.PANEL_LIGHT, 12)
		var bv := UiKit.vbox(4)
		bp.add_child(bv)
		bv.add_child(UiKit.label("Bounties", 22, UiKit.ACCENT))
		for b: Dictionary in bounties:
			bv.add_child(UiKit.label("%s  ·  %s" % [b["title"], "done: collect at a Wardens' board" if b["ready"] else "%d / %d" % [int(b["progress"]), int(b["target"])]], 16,
				UiKit.GOOD if b["ready"] else UiKit.TEXT))
			bv.add_child(UiKit.wrap_label(String(b["text"]), 13, UiKit.MUTED))
		box.add_child(bp)
	if quest_filter in ["all", "side", "offered"] and not offers.is_empty():
		var op := UiKit.panel(UiKit.PANEL, 12)
		var ov := UiKit.vbox(6)
		op.add_child(ov)
		ov.add_child(UiKit.label("Offered to you", 20, UiKit.ACCENT))
		ov.add_child(UiKit.wrap_label("Side quests wait with whoever offers them (a ! over their head). Take them when you like; none of them are needed for the story.", 13, UiKit.MUTED))
		for o: Dictionary in offers:
			var q := db.get_quest(String(o["quest"]))
			var r := UiKit.vbox(1)
			var giver: String = db.get_speaker(String(o["giver"])).get("name", String(o["giver"]))
			var loc := c.find_npc(String(o["giver"]))
			r.add_child(UiKit.label("%s  ·  Lv %d%s" % [Deutsch.weave(c, String(o["name"]), false), int(o["level"]),
				"  ·  dropped, progress kept" if o["resume"] else ""], 16, UiKit.TEXT))
			r.add_child(UiKit.label("Ask %s%s" % [giver, (" in " + String(loc["name"])) if not loc.is_empty() else ""], 12, UiKit.WARN))
			r.add_child(UiKit.wrap_label(Deutsch.weave(c, String(q.get("summary", "")), false), 13, UiKit.TEXT))
			ov.add_child(r)
		box.add_child(op)
	if quest_filter == "done":
		var dp := UiKit.panel(UiKit.PANEL_LIGHT, 12)
		var dv := UiKit.vbox(4)
		dp.add_child(dv)
		dv.add_child(UiKit.label("Done (%d)" % c.quests_done.size(), 22, UiKit.ACCENT))
		for q in db.quests:
			if c.quests_done.has(q["id"]):
				dv.add_child(UiKit.label("✓ %s%s" % [Deutsch.weave(c, String(q["name"]), false), "  (side)" if q.get("side", false) else ""], 15, UiKit.GOOD))
		box.add_child(dp)
	if quest_filter == "all":
		box.add_child(_build_story())
	return box


## One quest in your log: name, what to do next, and Track / Untrack / Abandon.
func _log_row(o: Dictionary) -> Control:
	var qid := String(o["quest"])
	var row := UiKit.hbox(10)
	row.name = "quest_" + qid
	var tracked := c.is_tracked(qid)
	var mark := UiKit.label("◆" if tracked else "◇", 18, UiKit.GOLD if tracked else UiKit.MUTED)
	mark.custom_minimum_size.x = 22
	row.add_child(mark)
	var v := UiKit.vbox(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var name_l := UiKit.label("%s%s" % [Deutsch.weave(c, String(o["name"]), false), "  · side" if o["side"] else "  · story"], 16)
	name_l.add_theme_font_override("font", UiKit.font("bold"))
	v.add_child(name_l)
	v.add_child(UiKit.wrap_label(Deutsch.weave(c, String(o["text"]), false), 13, UiKit.WARN))
	var tb := UiKit.button("Untrack" if tracked else "Track", func():
		c.track_quest(qid, not tracked)
		refresh(), 96)
	tb.tooltip_text = "Show it on the tracker (up to %d; a fourth replaces the oldest pin)." % CharacterData.TRACK_MAX if not tracked else "Take it off the tracker. It stays in your log."
	row.add_child(tb)
	if c.can_abandon(qid):
		var sure := _confirm_abandon == qid
		var ab := UiKit.button("Abandon?" if sure else "Abandon", func():
			if _confirm_abandon == qid:
				c.abandon_quest(qid)
				_confirm_abandon = ""
			else:
				_confirm_abandon = qid
			refresh(), 104)
		ab.tooltip_text = "Press again to drop it. What you've done so far is kept; its giver will offer it again." if sure else "Drop this side quest (asks first)."
		if sure:
			ab.add_theme_color_override("font_color", UiKit.BAD)
		row.add_child(ab)
	if qid == focus_quest:   # 0.68: clicked on the tracker: framed in gold
		row.name = "row"
		var hp := PanelContainer.new()
		hp.name = "quest_" + qid
		hp.add_theme_stylebox_override("panel", UiKit._box(Color(UiKit.GOLD, 0.12), UiKit.GOLD, 6, 6, 2))
		hp.add_child(row)
		return hp
	return row


func _build_story() -> Control:
	var db := GameDB.get_db()
	var box := UiKit.vbox(8)
	var objs: Array = []   # 0.48: "Your log" above replaces the old objectives panel
	if not objs.is_empty():
		var op := UiKit.panel(UiKit.PANEL_LIGHT, 12)
		var ov := UiKit.vbox(4)
		op.add_child(ov)
		ov.add_child(UiKit.label("Current objectives", 22, UiKit.ACCENT))
		for o in objs:
			var r := UiKit.hbox(10)
			var n := UiKit.label(o["name"], 16)
			n.add_theme_font_override("font", UiKit.font("bold"))
			n.custom_minimum_size.x = 260
			r.add_child(n)
			var t := UiKit.wrap_label(o["text"], 15, UiKit.TEXT)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(t)
			ov.add_child(r)
		box.add_child(op)
	for chapter in db.story.get("chapters", []):
		box.add_child(UiKit.label(chapter["name"], 22, UiKit.ACCENT))
		for zone in chapter.get("zones", []):
			var statuses: Array = zone["quests"].map(func(q): return c.quest_status(q["id"]))
			var zone_open: bool = statuses.any(func(st): return st != "locked")
			var zp := UiKit.panel(UiKit.PANEL_LIGHT if zone_open else UiKit.PANEL, 12)
			var zv := UiKit.vbox(6)
			zp.add_child(zv)
			var zh := UiKit.hbox(10)
			zh.add_child(UiKit.label(zone["name"], 20, UiKit.TEXT if zone_open else UiKit.MUTED))
			zh.add_child(UiKit.label("Levels %s" % zone.get("levels", ""), 14, UiKit.MUTED))
			zv.add_child(zh)
			if not zone_open:
				zv.add_child(UiKit.wrap_label("Locked: continue the story to travel here.", 13))
				box.add_child(zp)
				continue
			zv.add_child(UiKit.wrap_label(zone.get("description", ""), 13))
			for q in zone["quests"]:
				zv.add_child(_quest_row(q))
			box.add_child(zp)
	return box


func _quest_row(q: Dictionary) -> Control:
	var db := GameDB.get_db()
	var status := c.quest_status(q["id"])
	var row := UiKit.hbox(12)
	var tag: Array = STATUS_LABELS[status]
	var tag_l := UiKit.label(tag[0], 12, tag[1])
	tag_l.custom_minimum_size.x = 92
	row.add_child(tag_l)
	var v := UiKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title: String = Deutsch.weave(c, q["name"], false)
	if q.has("branch"):
		title += "  (Branch %s)" % q["branch"]
	if q.get("optional", false):
		title += "  (Optional)"
	v.add_child(UiKit.label(title, 17, UiKit.TEXT if status != "locked" else UiKit.MUTED))
	var giver: String = db.get_speaker(q.get("giver", "")).get("name", "")
	var meta := "Lv %d · %s" % [int(q.get("level", 1)), giver]
	if status == "locked":
		var reqs: Array = q.get("requires", []) + q.get("requires_any", [])
		meta += " · Requires: " + (" or " if q.has("requires_any") else ", ").join(reqs.map(func(r): return db.get_quest(r).get("name", r)))
	v.add_child(UiKit.label(meta, 12, UiKit.MUTED))
	if status != "locked":
		v.add_child(UiKit.wrap_label(Deutsch.weave(c, q.get("summary", ""), false), 13, UiKit.TEXT))
	if status in ["available", "in_progress"]:
		v.add_child(UiKit.label("Next: " + Deutsch.weave(c, c.objective_text(q["id"]), false), 13, UiKit.WARN))
	row.add_child(v)
	return row


# --------------------------------------------------------------------------- Character

## 0.72: the page is built round the compass rose (StatRose). Left, the rose; right, the combat numbers, the stat you
## are pointing at with its three milestones, and the buttons that seal or undo a plan. Class, renown and the record
## follow below.
var _stat_focus := ""
var _rose_state: Dictionary = {}
var _new_seals: Array = []


func _build_character() -> Control:
	var now := c.final_stats()
	var s := c.stats_with(pending_stats) if not pending_stats.is_empty() else now
	var left_pts := c.stat_points_unspent() - _pending_total()
	var cd := c.class_def()
	if _stat_focus == "":
		_stat_focus = String((cd.get("stat_priority", ["iron"]) as Array)[0])
	var page := UiKit.vbox(5)   # 0.73.5: everything on one screen, 720 high and up: no scrolling
	var cols := UiKit.hbox(14)
	page.add_child(cols)

	var old := _tabs.get_node("Character").find_child("StatRose", true, false) as StatRose if _tabs != null else null
	if old != null:
		_rose_state = old.state()
	var rose := StatRose.create(now, s, pending_stats, left_pts, _stat_focus, String(cd["name"]).left(1), not view_only, _rose_state, _new_seals,
		get_viewport_rect().size.y if is_inside_tree() else 720.0)
	_new_seals = []
	rose.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	rose.add.connect(_on_allocate)
	rose.remove.connect(_on_unallocate)
	cols.add_child(rose)

	var right := UiKit.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(_combat_grid(now, s, cd))
	var card := Brand.panel("card")
	card.custom_minimum_size.y = 190
	right.add_child(card)
	_fill_stat_card(card, _stat_focus, now, s)
	rose.focused.connect(func(st: String) -> void:
		_stat_focus = st
		_fill_stat_card(card, st, now, s))

	var acts := UiKit.hbox(8)
	right.add_child(acts)
	var plan := _pending_total()
	var seal := Brand.dress(UiKit.button("Besiegeln · Seal %d" % plan if plan > 0 else "Besiegeln · Seal", _on_confirm_stats, 168))
	seal.disabled = plan <= 0 or view_only
	seal.tooltip_text = "Seal the points you have planned. (Leaving the page seals them too, so none are lost.)"
	acts.add_child(seal)
	var undo := UiKit.button("Undo", _on_undo_stats, 66)
	undo.disabled = plan <= 0 or view_only
	acts.add_child(undo)
	var rec := UiKit.button("Recommended", _on_recommend, 118)
	rec.disabled = c.stat_points_unspent() <= 0 or view_only
	rec.tooltip_text = "Plan your points the usual way for your class (your main stat up to 45, then the next threshold of your second stat). You can still change the plan before sealing it."
	acts.add_child(rec)
	var again := UiKit.button("Reset (free)", _on_reset_stats, 100)
	again.disabled = view_only
	again.tooltip_text = "Take back every attribute point and place them again. Free, as often as you like."
	acts.add_child(again)
	var hint := "%d point%s to place: click a point of the compass (right-click takes it back)." % [left_pts, "" if left_pts == 1 else "s"]
	if left_pts <= 0:
		hint = "Green numbers show your plan. Press the seal to make it real." if plan > 0 else "All points placed. You get 3 more at each level."
	right.add_child(UiKit.label(hint, 14, UiKit.GOOD if left_pts > 0 or plan > 0 else UiKit.MUTED))

	page.add_child(_about_row(cd))
	return page


## The combat numbers as eight printed slips; a planned change shows in green beside the number.
func _combat_grid(now: Dictionary, s: Dictionary, cd: Dictionary) -> Control:
	var res: Dictionary = cd["resource"]
	var mods := c.talent_mods()
	var cut := func(v: float) -> int: return int(100.0 - 100.0 * 100.0 / (100.0 + v))
	# Each number is worked out for the hero as they are and as planned, so every point you plan moves something.
	var hit := func(st: Dictionary) -> float: return float(st["weapon_damage"]) + 0.6 * float(st.get(st["weapon_stat"], 0.0))
	var spell := func(st: Dictionary) -> float: return 0.9 * float(st["flame"])
	var crit := func(st: Dictionary) -> float: return 5.0 + float(st["flame"]) / 4.0 + float(st["crit"]) + float(mods.get("crit", 0.0))
	var block := func(st: Dictionary) -> float: return 5.0 + float(st["tide"]) / 3.0 + float(st["block"]) + float(mods.get("block", 0.0))
	var of := func(key: String) -> Callable: return func(st: Dictionary) -> float: return float(st[key])
	var cells := [
		["Max HP", of.call("max_hp"), "%d", "", "Constitution adds 3 for each point."],
		["Strike", hit, "%d", "with %s" % CharacterData.stat_name(String(s["weapon_stat"])), "What a plain Strike deals before armour: your weapon's %d damage, and 0.6 for each point of %s." % [int(s["weapon_damage"]), CharacterData.stat_name(String(s["weapon_stat"]))]],
		["Spells", spell, "+%d", "with Intellect", "What Intellect adds to a spell like Fireball: 0.9 for each point."],
		[String(res["name"]), of.call("resource_max"), "%d", ("+%d a turn" % int(s["resource_regen"] + mods.get("resource_regen", 0.0))) if res["type"] == "mana" else "builds in battle", "What your abilities cost."],
		["Armor", of.call("armor"), "%d", "−%d%% physical" % cut.call(float(s["armor"])), "Strength adds half a point for each point."],
		["Ward", of.call("ward"), "%d", "−%d%% spells" % cut.call(float(s["ward"])), "Softens holy and magic damage. Intellect adds half a point for each point."],
		["Crit", crit, "%d%%", "vs Constitution", "Your chance of a critical hit: 5%, and 1% for every 4 Intellect, less 1% for every 4 Constitution your foe has."],
		["Block", block, "%d%%", "vs Strength", "Your chance to block a physical hit: 5%, and 1% for every 3 Agility, less 1% for every 3 Strength your foe has."],
	]
	var grid := GridContainer.new()
	grid.name = "CombatGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for cell: Array in cells:
		var p := Brand.panel("card")
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.custom_minimum_size = Vector2(96, 68)
		p.tooltip_text = String(cell[4])
		var v := UiKit.vbox(-5)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		p.add_child(v)
		var k := UiKit.label(String(cell[0]), 13, UiKit.MUTED)
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(k)
		var val := float((cell[1] as Callable).call(s))
		var up := roundi(val) - roundi(float((cell[1] as Callable).call(now)))
		var num := UiKit.label((String(cell[2]) % roundi(val)) + ("  ▲%d" % up if up > 0 else ""), 22 if up <= 0 else 20, UiKit.GOOD if up > 0 else Brand.SOOT)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(num)
		var sub := UiKit.label(String(cell[3]), 12, UiKit.MUTED)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sub)
		grid.add_child(p)
	return grid


## The stat you point at: what it does, and its three milestones with their seals.
func _fill_stat_card(card: PanelContainer, stat: String, now: Dictionary, s: Dictionary) -> void:
	for ch in card.get_children():
		card.remove_child(ch)
		ch.queue_free()
	var v := UiKit.vbox(3)
	card.add_child(v)
	var head := UiKit.hbox(8)
	v.add_child(head)
	var nm := UiKit.label(CharacterData.stat_name(stat), 21, Brand.STAT_INK[stat])
	head.add_child(Brand.stat_mark(stat, 38))
	var names := UiKit.vbox(-4)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_child(nm)
	names.add_child(UiKit.label(String(CharacterData.STAT_GERMAN[stat]), 14, UiKit.MUTED))
	head.add_child(names)
	var info := UiKit.wrap_label(String(UiKit.STAT_INFO[stat]), 14, UiKit.TEXT)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.y = 52   # three lines: the card is as tall for every stat
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(info)
	for t: Dictionary in StatThresholds.TABLE[stat]:
		var at := float(t["at"])
		var have := float(now[stat]) >= at
		var soon := not have and float(s[stat]) >= at
		var row := UiKit.hbox(10)
		row.custom_minimum_size.y = 36
		row.add_child(SealMark.new(stat, have, soon))
		var tx := UiKit.vbox(-2)
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tx.alignment = BoxContainer.ALIGNMENT_CENTER
		var state := "" if have else ("  ·  with this plan" if soon else "  ·  at %d, %d to go" % [int(at), ceili(at - float(s[stat]))])
		var tl := UiKit.label(String(t["name"]) + state, 15, UiKit.TEXT if have else (UiKit.GOOD if soon else UiKit.MUTED))
		tl.add_theme_font_override("font", UiKit.font("bold"))
		tx.add_child(tl)
		var ds := UiKit.label(String(t["desc"]), 13, UiKit.TEXT if have or soon else UiKit.MUTED)
		ds.clip_text = true
		ds.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ds.tooltip_text = String(t["desc"])
		ds.mouse_filter = Control.MOUSE_FILTER_PASS
		tx.add_child(ds)
		row.add_child(tx)
		v.add_child(row)


class SealMark:
	extends Control
	## A milestone's seal: pressed, about to be (planned), or the empty ring.
	var stat := ""
	var have := false
	var soon := false

	func _init(p_stat: String, p_have: bool, p_soon: bool) -> void:
		stat = p_stat
		have = p_have
		soon = p_soon
		custom_minimum_size = Vector2(40, 36)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Brand.draw_seal(self, size * 0.5, 16.0, stat, have)
		if soon:
			Brand.draw_seal(self, size * 0.5, 16.0, stat, true, 0.5)


## Under the compass: the class and the record, and the renown ranks. In short lines, so the page needs no scrolling.
func _about_row(cd: Dictionary) -> Control:
	var row := UiKit.hbox(20)
	var left := UiKit.vbox(0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var wins := 0
	for k in c.victories.keys():
		wins += int(c.victories[k])
	var head := UiKit.hbox(12)
	head.add_child(UiKit.label(String(cd["name"]), 20, UiKit.ink_tone(Color(cd["color"]))))
	var rec := UiKit.label("%d victories  ·  played %s, %s of it at this level" % [wins, CharacterData.fmt_time(c.play_seconds),
		CharacterData.fmt_time(float(c.level_seconds.get(str(c.level), 0.0)))], 13, UiKit.MUTED)
	rec.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(rec)
	left.add_child(head)
	left.add_child(UiKit.tight_label(cd["description"], 13, UiKit.TEXT))
	var per: Array = []
	for lv in range(1, c.level):
		if c.level_seconds.has(str(lv)):
			per.append("L%d %s" % [lv, CharacterData.fmt_time(float(c.level_seconds[str(lv)]))])
	if not per.is_empty():
		var pl := UiKit.tight_label("Time per level: " + "  ·  ".join(per), 12, UiKit.MUTED)
		pl.tooltip_text = "Counted while you play on the map or in battle; idle time (2 minutes without input) and menus don't count."
		left.add_child(pl)
	var right := _renown_box()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.5
	row.add_child(right)
	return row


## Renown (0.49): the ten ranks and their rewards in two columns; the ones you hold in green, the next in gold.
func _renown_box() -> Control:
	var box := UiKit.vbox(0)
	var pr := Renown.progress(c.renown_xp)
	var rk := int(pr["rank"])
	var head := UiKit.hbox(12)
	head.add_child(UiKit.label("Renown", 20, UiKit.ACCENT))
	box.add_child(head)
	if c.level < CharacterData.MAX_LEVEL and c.renown_xp <= 0:
		box.add_child(UiKit.tight_label("At level %d your XP starts to count as renown: ten ranks, each with a reward." % CharacterData.MAX_LEVEL, 13, UiKit.MUTED))
		return box
	var line := "Rank %d of %d" % [rk, Renown.max_rank()]
	if c.level < CharacterData.MAX_LEVEL:   # 0.67: a hero who reached the old cap of 10 keeps the ranks earned there
		line += "  ·  kept from level 10; it grows again at level %d" % CharacterData.MAX_LEVEL
	elif rk < Renown.max_rank():
		line += "  ·  %d / %d to the next" % [int(pr["into"]), int(pr["need"])]
	var hl := UiKit.label(line, 13, UiKit.TEXT)
	hl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hl)
	var grid := UiKit.hbox(14)
	box.add_child(grid)
	var half := ceili(Renown.max_rank() / 2.0)
	for col_i in 2:
		var col := UiKit.vbox(-3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(col)
		for i in range(col_i * half, mini((col_i + 1) * half, Renown.max_rank())):
			var r: Dictionary = Renown.RANKS[i]
			var l := UiKit.label("%d %s: %s" % [i + 1, r["name"], r["reward"]], 12,
				UiKit.GOOD if i < rk else (UiKit.WARN if i == rk else UiKit.MUTED))
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.mouse_filter = Control.MOUSE_FILTER_PASS
			l.tooltip_text = "%s (%s): %s" % [r["name"], r["en"], r["reward"]]
			col.add_child(l)
	return box


# --------------------------------------------------------------------------- Talents

func _build_talents() -> Control:
	var ctx := {"in_dungeon": not Game.dungeon.is_empty(), "in_duel": not Game.duel.is_empty()}
	if view_only:
		return CharacterViews.talents(c, Callable(), Callable(), Callable(), Callable(), {}, {"in_battle": true})
	return CharacterViews.talents(c, _on_learn, _on_reset_talents, _on_pick_spec, refresh, _build_state, ctx)


# --------------------------------------------------------------------------- Equipment

func _build_equipment() -> Control:
	var view := EquipmentView.new(c, _on_equip, _on_unequip, _on_drop, _equip_slot, _equip_bag_id)
	view.on_changed = func() -> void: Game.save()
	view.selection_changed.connect(func(slot: String, bag_id: String) -> void:
		_equip_slot = slot
		_equip_bag_id = bag_id)
	equipment_view = view
	return view


# --------------------------------------------------------------------------- Abilities

func _build_abilities() -> Control:
	return CharacterViews.abilities(c)


# --------------------------------------------------------------------------- Words (German reader)

var _word_filter := ""   # "" all, or a Deutsch status
var _word_lists: Array = []   # [RichTextLabel, keys] per column, redrawn in place after a right-click
var _word_legend: RichTextLabel


func _build_settings() -> Control:
	var v := UiKit.vbox(18)
	v.add_child(_tips_help())
	v.add_child(SettingsView.new())
	return v


## Settings, Help (0.65): first-time tips on or off, and "Show all tips again".
func _tips_help() -> Control:
	var box := UiKit.hbox(16)
	box.name = "Help"
	box.add_child(UiKit.label("Help", 22, UiKit.ACCENT))
	var on := CheckBox.new()
	on.name = "TipsOn"
	on.text = "First-time tips"
	on.button_pressed = c.tips_on
	on.add_theme_font_size_override("font_size", 15)
	on.tooltip_text = "A small card the first time something new comes up: the bag, a shop, a glowing ability..."
	on.toggled.connect(func(v: bool) -> void:
		Tips.set_on(c, v)
		Game.save())
	box.add_child(on)
	var again := UiKit.button("Show all tips again", func() -> void:
		Tips.reset(c)
		Game.save()
		refresh.call_deferred(), 200)
	again.name = "TipsAgain"
	box.add_child(again)
	box.add_child(UiKit.label("%d of %d seen" % [Tips.seen(c).size(), Tips.all().size()], 14, UiKit.MUTED))
	return box


## The Tips page (0.65): every first-time tip this hero has seen, to read again.
func _build_tips() -> Control:
	var v := UiKit.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_tips_help())
	var seen := Tips.seen(c)
	if seen.is_empty():
		v.add_child(UiKit.wrap_label("No tips yet. They come the first time something new happens: your first fight, a shop, a full bag." if c.tips_on
			else "Tips are off. Turn them on above to see them as you play.", 15, UiKit.MUTED))
		return v
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for t: Dictionary in seen:
		var p := UiKit.panel(UiKit.PANEL_LIGHT, 10)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.custom_minimum_size.x = 520
		var tv := UiKit.vbox(3)
		p.add_child(tv)
		var head := UiKit.hbox(10)
		tv.add_child(head)
		var tl := UiKit.label(String(t["title"]), 17, UiKit.ACCENT)
		tl.add_theme_font_override("font", UiKit.font("bold"))
		head.add_child(tl)
		if String(t.get("de", "")) != "":
			var col := Color(String(Deutsch.GENDER_COLORS.get(String(t.get("g", "")), Deutsch.GENDER_COLORS[""])))
			var de := String(t["de"])
			var wb := UiKit.button("▶ " + de, func() -> void: Speech.say(de), 0)
			wb.flat = true
			wb.add_theme_color_override("font_color", col)
			head.add_child(wb)
			head.add_child(UiKit.label(String(t.get("en", "")), 13, UiKit.MUTED))
		var body := UiKit.wrap_label(String(t["text"]), 14, UiKit.TEXT)
		body.custom_minimum_size.x = 490
		tv.add_child(body)
		grid.add_child(p)
	return v


func _build_words() -> Control:
	var v := UiKit.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UiKit.hbox(30)
	v.add_child(top)
	top.add_child(GermanSettings.new(c.german, func():
		Game.save()
		refresh.call_deferred()))
	var index := Deutsch.word_index()
	var met: Array = c.de_seen.keys().filter(func(k): return index.has(k))
	var info := UiKit.vbox(6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	info.add_child(UiKit.label("Words met: %d" % met.size(), 18, UiKit.ACCENT))
	_word_legend = RichTextLabel.new()
	_word_legend.bbcode_enabled = true
	_word_legend.fit_content = true
	_word_legend.add_theme_font_size_override("normal_font_size", 16)
	info.add_child(_word_legend)
	_word_lists = []
	var filters := UiKit.hbox(6)
	info.add_child(filters)
	for f: Array in [["", "All"], ["known", "Known"], ["learning", "Learning"], ["new", "New"]]:
		var b := UiKit.button(("✓ " if _word_filter == f[0] else "") + f[1], func():
			_word_filter = f[0]
			refresh(), 96)
		if f[0] != "":
			b.add_theme_color_override("font_color", Color(Deutsch.STATUS_COLORS[f[0]]).lightened(0.45))
		filters.add_child(b)
	if not met.is_empty():
		filters.add_child(UiKit.button("Übung ▸", func(): Uebung.open(self, c, [], func():
			Game.save()
			refresh.call_deferred()), 110))
	info.add_child(UiKit.wrap_label("Click a word for its meaning, gender and pronunciation; right-click to change its colour. Words start by how common they are, and turn known as you meet them; your own choice always wins.", 13, UiKit.MUTED))
	_draw_word_legend()
	if met.is_empty():
		v.add_child(UiKit.wrap_label("No German words yet. Turn the reader on above, then talk to someone." if not Deutsch.is_on(c) else "No German words yet: talk to someone.", 15))
		return v
	if _word_filter != "":
		met = met.filter(func(k): return Deutsch.status(c, index[k]) == _word_filter)
	met.sort_custom(func(a, b): return String(index[a]["de"]).to_lower() < String(index[b]["de"]).to_lower())
	if met.is_empty():
		v.add_child(UiKit.wrap_label("No words here yet.", 15))
		return v
	var cols := UiKit.hbox(24)
	v.add_child(cols)
	var per := ceili(met.size() / 3.0)
	for i in 3:
		var list := RichTextLabel.new()
		list.bbcode_enabled = true
		list.fit_content = true
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_font_size_override("normal_font_size", 15)
		WordCard.attach(list, c, _on_word_changed)
		cols.add_child(list)
		_word_lists.append([list, met.slice(i * per, (i + 1) * per)])
	_draw_word_lists()
	return v


func _draw_word_legend() -> void:
	var counts := Deutsch.counts(c)
	var parts: Array = []
	for s: String in Deutsch.STATUSES:
		parts.append("[color=%s]● %s %d[/color]" % [Deutsch.STATUS_COLORS[s], Deutsch.STATUS_NAMES[s], counts[s]])
	_word_legend.text = "     ".join(parts)
	if Deutsch.by_gender(c):
		_word_legend.text += "\n[font_size=14][color=%s]der[/color] masculine · [color=%s]die[/color] feminine · [color=%s]das[/color] neuter · [color=%s]die[/color] plural · [color=%s]little words[/color][/font_size]" % [
			Deutsch.GENDER_COLORS["m"], Deutsch.GENDER_COLORS["f"], Deutsch.GENDER_COLORS["n"], Deutsch.GENDER_COLORS["pl"], Deutsch.GENDER_COLORS[""]]


func _draw_word_lists() -> void:
	var index := Deutsch.word_index()
	for col: Array in _word_lists:
		var lines: Array = []
		for k in col[1]:
			var e: Dictionary = index[k]
			var extra := ("  (one: %s)" % e["sg"]) if e.has("sg") else ""
			lines.append("%s  —  %s%s  [color=%s]×%d[/color]" % [Deutsch.word_bb(c, e, Deutsch.with_article(c, e)), e["gloss"], extra,
				Deutsch.GLOSS_COLOR, int(c.de_seen[k])])
		(col[0] as RichTextLabel).text = "\n".join(lines)


## After a word's status changes: redraw in place (so right-clicks can keep cycling), or rebuild under a filter.
func _on_word_changed() -> void:
	if _word_filter != "":
		refresh.call_deferred()
		return
	_draw_word_legend()
	_draw_word_lists()

