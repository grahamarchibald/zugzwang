class_name EquipmentView
extends VBoxContainer
## Equipment screen for the Journal's Equipment tab (0.39): hero figure surrounded by the 8 gear slots on the left,
## a square-cell bag grid on the right, and a fixed-size detail/action panel below. Pure UI: no Game autoload; takes
## CharacterData and callbacks for equip, unequip and drop.

signal selection_changed(slot: String, bag_id: String)

const LEFT_SLOTS: Array[String] = ["head", "shoulder", "chest", "back"]
const RIGHT_SLOTS: Array[String] = ["main_hand", "off_hand", "ranged", "trinket"]
const BAG_COLS := 9   # 0.57: nine across fills the bag panel at 1280 wide (seven left a third of it empty)
const SLOT_BTN_SIZE := 54
const BAG_BTN_SIZE := 58
const TOP_HEIGHT := 314.0
const DETAIL_HEIGHT := 168.0

var c: CharacterData
var _on_equip: Callable
var _on_unequip: Callable
var _on_drop: Callable
var selected_slot: String = ""
var selected_bag_id: String = ""

var slot_buttons: Dictionary = {}        # slot: String -> Button
var bag_buttons: Array[Button] = []      # all maxi(bag_slots, bag_used) square buttons
var detail_list_buttons: Dictionary = {} # item_id: String -> Button (when a slot is selected)
var unequip_button: Button = null
var equip_button: Button = null
var drop_button: Button = null

var _detail_host: MarginContainer = null
## 0.65: filter tab buttons (filter id -> Button), the sort button, the lock button in the detail panel, and the drop
## that waits for a yes (rare and better).
var filter_buttons: Dictionary = {}
var sort_button: Button = null
var lock_button: Button = null
var confirm_drop := ""
## Called after a lock or a bag-view change so the host can save (the Journal passes Game.save); may be empty.
var on_changed: Callable


func _init(p_char: CharacterData, p_on_equip: Callable, p_on_unequip: Callable, p_on_drop: Callable,
		p_selected_slot: String = "", p_selected_bag: String = "") -> void:
	c = p_char
	_on_equip = p_on_equip
	_on_unequip = p_on_unequip
	_on_drop = p_on_drop
	selected_slot = p_selected_slot if CharacterData.SLOTS.has(p_selected_slot) else ""
	if selected_slot == "" and p_selected_bag != "" and int(c.inventory.get(p_selected_bag, 0)) > 0:
		selected_bag_id = p_selected_bag
	add_theme_constant_override("separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	_build_ui()


## Selects a gear slot and updates the highlight and bottom detail panel.
func select_slot(slot: String) -> void:
	if not CharacterData.SLOTS.has(slot):
		return
	selected_slot = slot
	selected_bag_id = ""
	selection_changed.emit(selected_slot, selected_bag_id)
	_refresh_highlights()
	_rebuild_detail()


## Selects an occupied bag item and updates the highlight and bottom detail panel.
func select_bag(item_id: String) -> void:
	if item_id == "" or int(c.inventory.get(item_id, 0)) <= 0:
		return
	selected_slot = ""
	selected_bag_id = item_id
	selection_changed.emit(selected_slot, selected_bag_id)
	_refresh_highlights()
	_rebuild_detail()


## Moves keyboard focus to the currently selected gear slot button, if any.
func focus_selected_slot() -> void:
	if selected_slot != "" and slot_buttons.has(selected_slot):
		var btn: Button = slot_buttons[selected_slot]
		if btn.is_visible_in_tree():
			btn.grab_focus()


## Builds the custom rich tooltip Control used when hovering any gear slot, bag square or picker item.
static func build_item_tooltip(p_char: CharacterData, item_id: String, show_compare: bool,
		blocked_reason: String = "") -> Control:
	var item: Dictionary = GameDB.get_db().get_item(item_id)
	if item.is_empty():
		return null
	var rarity_col: Color = UiKit.rarity_color(item)
	var panel := PanelContainer.new()
	var sb: StyleBoxFlat = UiKit._box(UiKit.PANEL, rarity_col, 4, 10, 2)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(2, 3)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size.x = 290
	var box := UiKit.vbox(4)
	panel.add_child(box)
	var head := UiKit.hbox(8)
	var title := UiKit.label(String(item.get("name", item_id)), 16, rarity_col)
	title.add_theme_font_override("font", UiKit.font("bold"))
	head.add_child(title)
	var il: int = Loot.item_level(item)
	if il > 0:
		head.add_child(UiKit.label("iLvl %d" % il, 13, UiKit.MUTED))
	box.add_child(head)
	var summary: String = UiKit.item_summary(item)
	if summary != "":
		var sl := UiKit.wrap_label(summary, 13, UiKit.TEXT)
		sl.custom_minimum_size.x = 270
		box.add_child(sl)
	var req: String = UiKit.item_requirements(item)
	if req != "":
		var rl := UiKit.wrap_label(req, 12, UiKit.MUTED)
		rl.custom_minimum_size.x = 270
		box.add_child(rl)
	if show_compare and String(item.get("slot", "")) in CharacterData.SLOTS:
		var cmp: RichTextLabel = UiKit.compare_label(p_char, item, 13)
		if cmp != null:
			cmp.custom_minimum_size.x = 270
			box.add_child(cmp)
	if blocked_reason != "":
		var bl := UiKit.wrap_label(blocked_reason, 13, UiKit.BAD)
		bl.custom_minimum_size.x = 270
		box.add_child(bl)
	return panel


# --------------------------------------------------------------------------- layout

func _build_ui() -> void:
	slot_buttons.clear()
	bag_buttons.clear()
	var top := UiKit.hbox(16)
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(top)
	top.add_child(_build_hero_panel())
	top.add_child(_build_bag_panel())
	add_child(_build_detail_shell())
	_refresh_highlights()
	_rebuild_detail()


func _build_hero_panel() -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit._box(UiKit.PANEL_LIGHT, UiKit.BORDER, 4, 8, 2))
	frame.custom_minimum_size = Vector2(464, TOP_HEIGHT)
	var row := UiKit.hbox(10)
	frame.add_child(row)
	row.add_child(_build_slot_column(LEFT_SLOTS))
	row.add_child(_build_hero_stage())
	row.add_child(_build_slot_column(RIGHT_SLOTS))
	return frame


func _build_slot_column(slots: Array[String]) -> Control:
	var col := UiKit.vbox(4)
	col.custom_minimum_size.x = 92
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	for slot: String in slots:
		var cell := UiKit.vbox(1)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		var center := CenterContainer.new()
		var item_id: String = String(c.equipped.get(slot, ""))
		var btn := _ItemSquareButton.new(c, item_id, 1, slot, false, false)
		btn.custom_minimum_size = Vector2(SLOT_BTN_SIZE, SLOT_BTN_SIZE)
		btn.pressed.connect(select_slot.bind(slot))
		slot_buttons[slot] = btn
		center.add_child(btn)
		cell.add_child(center)
		var lbl := UiKit.label(String(CharacterData.SLOT_NAMES.get(slot, slot)), 12, UiKit.TEXT if item_id != "" else UiKit.MUTED)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.custom_minimum_size.x = 90
		cell.add_child(lbl)
		col.add_child(cell)
	return col


func _build_hero_stage() -> Control:
	var stage := _HeroStage.new()
	stage.custom_minimum_size = Vector2(236, 294)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var doll := ArtFigure.humanoid(c.doll_appearance())
	doll.position = Vector2(118, 270)
	doll.scale = Vector2(1.25, 1.25)
	stage.add_child(doll)
	return stage


func _build_bag_panel() -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit._box(UiKit.PANEL_LIGHT, UiKit.BORDER, 4, 8, 2))
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size.y = TOP_HEIGHT
	var col := UiKit.vbox(4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(col)

	var head := UiKit.hbox(10)
	var title := UiKit.label("Bag", 19, UiKit.ACCENT)
	title.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(title)
	var used: int = c.bag_used()
	var cap: int = c.bag_slots
	var full: bool = used >= cap
	head.add_child(UiKit.label("%d / %d slots%s" % [used, cap, "  · full" if full else ""], 14,
		UiKit.BAD if full else (UiKit.WARN if cap - used <= 2 else UiKit.MUTED)))
	head.add_child(UiKit.spacer())
	head.add_child(UiKit.label("Double- or right-click: equip · Shift-click: drop · L: lock", 12, UiKit.MUTED))
	col.add_child(head)

	var view: Dictionary = Bag.view(c)
	var bar := UiKit.hbox(4)
	filter_buttons.clear()
	for f: String in Bag.FILTERS:
		var fb := UiKit.button(String(Bag.FILTER_NAMES[f]), _set_filter.bind(f), 0)
		fb.name = "filter_" + f
		fb.toggle_mode = true
		fb.button_pressed = String(view["filter"]) == f
		fb.custom_minimum_size.y = 26
		fb.add_theme_font_size_override("font_size", 13)
		fb.focus_mode = Control.FOCUS_NONE
		filter_buttons[f] = fb
		bar.add_child(fb)
	bar.add_child(UiKit.spacer())
	sort_button = UiKit.button("Sort: %s" % Bag.SORT_NAMES[String(view["sort"])], _cycle_sort, 0)
	sort_button.name = "SortButton"
	sort_button.custom_minimum_size.y = 26
	sort_button.add_theme_font_size_override("font_size", 13)
	sort_button.focus_mode = Control.FOCUS_NONE
	sort_button.tooltip_text = "Order the bag by slot, item level, sale value or what came in last"
	bar.add_child(sort_button)
	col.add_child(bar)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 186)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = BAG_COLS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	scroll.add_child(grid)

	var cells: Array[Dictionary] = Bag.cells(c, String(view["filter"]), String(view["sort"]))
	var filtered: bool = String(view["filter"]) != "all"
	var total: int = cells.size() if filtered else maxi(c.bag_slots, cells.size())
	var db: GameDB = GameDB.get_db()
	for i: int in total:
		var btn: _ItemSquareButton
		if i < cells.size():
			var cell: Dictionary = cells[i]
			var item_id: String = String(cell["id"])
			var count: int = int(cell["count"])
			var item: Dictionary = db.get_item(item_id)
			var is_gear: bool = String(item.get("slot", "")) in CharacterData.SLOTS
			var dimmed: bool = is_gear and not bool(c.equip_check(item_id)["ok"])
			btn = _ItemSquareButton.new(c, item_id, count, String(item.get("slot", "")), true, dimmed)
			btn.pressed.connect(select_bag.bind(item_id))
			btn.quick.connect(quick_action)
		else:
			btn = _ItemSquareButton.new(c, "", 0, "", true, false)
			btn.disabled = true
			btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(BAG_BTN_SIZE, BAG_BTN_SIZE)
		bag_buttons.append(btn)
		grid.add_child(btn)

	if filtered and cells.is_empty():
		grid.add_child(UiKit.label("Nothing here.", 14, UiKit.MUTED))
	var foot := UiKit.hbox(14)
	foot.add_child(UiKit.label("Health Potions: %d  (in your belt, max 2 per fight)" % int(c.inventory.get("health_potion", 0)),
		14, UiKit.GOOD))
	col.add_child(foot)
	# The key ring (0.65): quest pickups in progress. They never take a bag slot.
	var ring: Array = Bag.key_ring(c)
	var rl := UiKit.label("", 13, UiKit.TEXT)
	rl.name = "KeyRing"
	rl.clip_text = true
	rl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rl.mouse_filter = Control.MOUSE_FILTER_STOP
	if ring.is_empty():
		rl.text = "Key ring: empty (quest pickups go here, not in the bag)"
		rl.add_theme_color_override("font_color", UiKit.MUTED)
	else:
		rl.text = "Key ring: " + "  ·  ".join(ring.map(func(e: Dictionary) -> String:
			return "%s %d/%d" % [e["name"], int(e["have"]), int(e["need"])]))
		rl.tooltip_text = "\n".join(ring.map(func(e: Dictionary) -> String:
			return "%s %d/%d  (%s)" % [e["name"], int(e["have"]), int(e["need"]), e["quest"]]))
	col.add_child(rl)
	return frame


# --------------------------------------------------------------------------- 0.65 quick actions

func _set_filter(f: String) -> void:
	c.bag_view["filter"] = f
	_changed()
	_rebuild()


func _cycle_sort() -> void:
	Bag.next_sort(c)
	_changed()
	_rebuild()


func _changed() -> void:
	if on_changed.is_valid():
		on_changed.call()


## Rebuilds the whole view in place (filters, sort, locks).
func _rebuild() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	_detail_host = null
	_build_ui()


## A bag square's quick action: "equip" (double- or right-click), "drop" (shift-click), "lock" (L).
func quick_action(item_id: String, action: String) -> void:
	if int(c.inventory.get(item_id, 0)) <= 0:
		return
	var item: Dictionary = GameDB.get_db().get_item(item_id)
	match action:
		"equip":
			if Bag.is_gear(item) and bool(c.equip_check(item_id)["ok"]):
				_on_equip.call(item_id)
			else:
				select_bag(item_id)
		"drop":
			if Bag.is_locked(c, item_id):
				select_bag(item_id)
				return
			if Bag.needs_confirm(item) and confirm_drop != item_id:
				confirm_drop = item_id
				select_bag(item_id)
				return
			confirm_drop = ""
			_on_drop.call(item_id)
		"lock":
			toggle_lock(item_id)


func toggle_lock(item_id: String) -> void:
	if int(c.inventory.get(item_id, 0)) <= 0:
		return
	Bag.toggle_lock(c, item_id)
	confirm_drop = ""
	_changed()
	var keep := item_id
	_rebuild()
	select_bag(keep)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or not is_visible_in_tree():
		return
	if k.keycode == KEY_L:
		var hovered := get_viewport().gui_get_hovered_control()
		var id := selected_bag_id
		if hovered is _ItemSquareButton and (hovered as _ItemSquareButton).is_bag and (hovered as _ItemSquareButton).item_id != "":
			id = (hovered as _ItemSquareButton).item_id
		if id != "":
			toggle_lock(id)
			get_viewport().set_input_as_handled()


func _build_detail_shell() -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit._box(UiKit.PANEL_LIGHT, UiKit.BORDER, 4, 8, 2))
	frame.custom_minimum_size = Vector2(0, DETAIL_HEIGHT)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	_detail_host = MarginContainer.new()
	_detail_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(_detail_host)
	return frame


func _refresh_highlights() -> void:
	for slot_key: Variant in slot_buttons.keys():
		var s: String = String(slot_key)
		var btn: _ItemSquareButton = slot_buttons[s]
		btn.set_selected(s == selected_slot)
	for btn: Button in bag_buttons:
		var sq: _ItemSquareButton = btn as _ItemSquareButton
		if sq != null:
			sq.set_selected(selected_bag_id != "" and sq.item_id == selected_bag_id)


# --------------------------------------------------------------------------- detail panel

func _rebuild_detail() -> void:
	if _detail_host == null:
		return
	for ch in _detail_host.get_children():
		ch.queue_free()
	detail_list_buttons.clear()
	unequip_button = null
	equip_button = null
	drop_button = null
	if selected_slot != "":
		_detail_host.add_child(_build_slot_detail(selected_slot))
	elif selected_bag_id != "" and int(c.inventory.get(selected_bag_id, 0)) > 0:
		_detail_host.add_child(_build_bag_detail(selected_bag_id))
	else:
		_detail_host.add_child(_build_worn_overview())


## 0.57: with nothing selected the detail panel lists what is worn in every slot (it used to be one line of help in
## a big empty box). Each row opens its slot.
func _build_worn_overview() -> Control:
	var db: GameDB = GameDB.get_db()
	var root := UiKit.vbox(4)
	root.name = "WornOverview"
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UiKit.hbox(12)
	var title := UiKit.label("What you're wearing", 17, UiKit.ACCENT)
	title.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(title)
	head.add_child(UiKit.label("Pick a slot or a bag square to change, compare or drop gear.", 13, UiKit.MUTED))
	root.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 3   # three rows of three fit the panel's 168 px without a scrollbar on a 720-high screen
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 0)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(grid)
	for slot: String in CharacterData.SLOTS:
		var item_id := String(c.equipped.get(slot, ""))
		var row := Button.new()
		row.name = "worn_" + slot
		row.flat = true
		row.focus_mode = Control.FOCUS_NONE
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2(0, 38)
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.add_theme_stylebox_override("hover", UiKit._box(Color(UiKit.ACCENT, 0.08), Color(UiKit.ACCENT, 0.35), 3, 6, 1))
		row.pressed.connect(select_slot.bind(slot))
		var line := UiKit.hbox(8)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.offset_left = 6
		line.offset_right = -6
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(line)
		var slot_l := UiKit.label(String(CharacterData.SLOT_NAMES.get(slot, slot)), 13, UiKit.MUTED)
		slot_l.custom_minimum_size.x = 72
		line.add_child(slot_l)
		var txt := UiKit.vbox(0)
		txt.alignment = BoxContainer.ALIGNMENT_CENTER
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(txt)
		if item_id == "":
			txt.add_child(UiKit.label("—  empty", 14, UiKit.MUTED))
		else:
			var it: Dictionary = db.get_item(item_id)
			var nm := UiKit.label("%s   ·  iLvl %d" % [String(it.get("name", item_id)), Loot.item_level(it)], 14, UiKit.rarity_color(it))
			nm.add_theme_font_override("font", UiKit.font("bold"))
			txt.add_child(nm)
			var sum := UiKit.item_summary(it).replace("\n", " · ")
			if sum != "":
				var sl := UiKit.label(sum, 12, UiKit.TEXT)
				sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				sl.clip_text = true
				txt.add_child(sl)
		for ch in txt.get_children():
			(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(row)
	return root


func _build_slot_detail(slot: String) -> Control:
	var db: GameDB = GameDB.get_db()
	var root := UiKit.vbox(6)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var head := UiKit.hbox(10)
	var slot_lbl := UiKit.label(String(CharacterData.SLOT_NAMES.get(slot, slot)), 18, UiKit.ACCENT)
	slot_lbl.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(slot_lbl)
	var cur_id: String = String(c.equipped.get(slot, ""))
	if cur_id == "":
		head.add_child(UiKit.label("Empty", 15, UiKit.MUTED))
	else:
		var cur_item: Dictionary = db.get_item(cur_id)
		var nm := UiKit.label(String(cur_item.get("name", cur_id)), 15, UiKit.rarity_color(cur_item))
		nm.add_theme_font_override("font", UiKit.font("bold"))
		head.add_child(nm)
		head.add_child(UiKit.label("iLvl %d" % Loot.item_level(cur_item), 13, UiKit.MUTED))
	head.add_child(UiKit.spacer())
	if cur_id != "":
		var uchk: Dictionary = c.can_unequip(slot)
		var uok: bool = bool(uchk["ok"])
		var ureason: String = String(uchk["reason"])
		if not uok and ureason != "":
			head.add_child(UiKit.label(ureason, 13, UiKit.BAD))
		var ubtn := UiKit.button("Unequip", func() -> void: _on_unequip.call(slot), 104)
		ubtn.custom_minimum_size.y = 30
		ubtn.focus_mode = Control.FOCUS_ALL
		ubtn.disabled = not uok
		ubtn.tooltip_text = ureason if not uok else "Move this item to your bag"
		unequip_button = ubtn
		head.add_child(ubtn)
	root.add_child(head)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	var list := UiKit.vbox(4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	if cur_id != "":
		var cur_sum: String = UiKit.item_summary(db.get_item(cur_id))
		if cur_sum != "":
			list.add_child(UiKit.wrap_label(cur_sum.replace("\n", " · "), 13, UiKit.TEXT))

	var fits: Array[String] = c.bag_items_for(slot)
	if fits.is_empty():
		list.add_child(UiKit.label("Nothing in your bag fits here.", 14, UiKit.MUTED))
		return root

	for item_id: String in fits:
		var echk: Dictionary = c.equip_check(item_id)
		var ok: bool = bool(echk["ok"])
		var reason: String = String(echk["reason"])
		var row_btn := _ItemListButton.new(c, item_id, ok, reason)
		row_btn.pressed.connect(func() -> void: _on_equip.call(item_id))
		detail_list_buttons[item_id] = row_btn
		list.add_child(row_btn)
	return root


func _build_bag_detail(item_id: String) -> Control:
	var item: Dictionary = GameDB.get_db().get_item(item_id)
	var count: int = int(c.inventory.get(item_id, 0))
	var row := UiKit.hbox(14)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(scroll)

	var info := UiKit.vbox(3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(info)

	var head := UiKit.hbox(8)
	var nm := UiKit.label(String(item.get("name", item_id)) + (" x%d" % count if count > 1 else ""),
		17, UiKit.rarity_color(item))
	nm.add_theme_font_override("font", UiKit.font("bold"))
	head.add_child(nm)
	var il: int = Loot.item_level(item)
	if il > 0:
		head.add_child(UiKit.label("iLvl %d" % il, 13, UiKit.MUTED))
	var mark: Label = UiKit.upgrade_mark(c, item)
	if mark != null:
		head.add_child(mark)
	if c.new_items.has(item_id):
		head.add_child(UiKit.label("NEW", 13, UiKit.GOOD))
	info.add_child(head)

	var summary: String = UiKit.item_summary(item)
	if summary != "":
		info.add_child(UiKit.wrap_label(summary.replace("\n", " · "), 13, UiKit.TEXT))
	var req: String = UiKit.item_requirements(item)
	if req != "":
		info.add_child(UiKit.wrap_label(req, 12, UiKit.MUTED))
	var is_gear: bool = String(item.get("slot", "")) in CharacterData.SLOTS
	if is_gear:
		var cmp: RichTextLabel = UiKit.compare_label(c, item, 13)
		if cmp != null:
			info.add_child(cmp)

	var actions := UiKit.vbox(6)
	actions.custom_minimum_size.x = 180
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(actions)

	if is_gear:
		var echk: Dictionary = c.equip_check(item_id)
		var ok: bool = bool(echk["ok"])
		var reason: String = String(echk["reason"])
		var ebtn := UiKit.button("Equip", func() -> void: _on_equip.call(item_id), 160)
		ebtn.focus_mode = Control.FOCUS_ALL
		ebtn.disabled = not ok
		ebtn.tooltip_text = reason if not ok else "Wear this item"
		equip_button = ebtn
		actions.add_child(ebtn)
		if not ok and reason != "":
			actions.add_child(UiKit.wrap_label(reason, 12, UiKit.BAD))

	var is_junk: bool = String(item.get("slot", "")) == "junk"
	var is_locked: bool = Bag.is_locked(c, item_id)
	var lbtn := UiKit.button("Unlock" if is_locked else "Lock", toggle_lock.bind(item_id), 160)
	lbtn.name = "LockButton"
	lbtn.focus_mode = Control.FOCUS_ALL
	lbtn.tooltip_text = "Locked things can't be dropped or sold, and are never offered to make room (L)"
	lock_button = lbtn
	actions.add_child(lbtn)
	var asking: bool = confirm_drop == item_id
	var dlabel: String = "Drop all (%d)" % count if is_junk and count > 1 else "Drop"
	if asking:
		dlabel = "Really drop?"
	var dbtn := UiKit.button(dlabel, func() -> void:
		if Bag.needs_confirm(item) and confirm_drop != item_id:
			confirm_drop = item_id
			_rebuild_detail()
			return
		confirm_drop = ""
		_on_drop.call(item_id), 160)
	dbtn.focus_mode = Control.FOCUS_ALL
	dbtn.disabled = is_locked
	dbtn.tooltip_text = "Locked: unlock it first" if is_locked else "Throw it away (sell it at a shop instead for credits)"
	if asking:   # light text on the dark button, warm red
		dbtn.add_theme_color_override("font_color", Color("#ffc2b0"))
		dbtn.add_theme_color_override("font_hover_color", Color("#ffd8cc"))
	drop_button = dbtn
	actions.add_child(dbtn)
	if is_locked:
		var pl := Padlock.new()
		pl.custom_minimum_size = Vector2(16, 18)
		head.add_child(pl)
		head.add_child(UiKit.label("Locked", 13, UiKit.ACCENT))
	if Bag.is_outgrown(c, item_id):
		head.add_child(UiKit.label("Outgrown", 13, UiKit.MUTED))
	return row


# --------------------------------------------------------------------------- inner controls

## A little inked padlock (0.65 locks): drawn, not a font glyph.
class Padlock:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(14, 16)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var body := Rect2(Vector2(1, h * 0.45), Vector2(w - 2, h * 0.55 - 1))
		draw_arc(Vector2(w * 0.5, h * 0.45), w * 0.3, PI, TAU, 10, Color("#3a2a18"), 2.4)
		draw_rect(body, Color("#c89a3a"))
		draw_rect(body, Color("#3a2a18"), false, 1.4)
		draw_circle(body.get_center(), 1.6, Color("#3a2a18"))


class _HeroStage:
	extends Control
	## Warm parchment pedestal behind the hero figure.

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, Color("#d8e0d4"))
		draw_rect(rect, Color(UiKit.BORDER, 0.7), false, 2.0)
		var cx: float = size.x * 0.5
		var floor_y: float = size.y - 26.0
		draw_set_transform(Vector2(cx, floor_y), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, size.x * 0.34, Color(0.24, 0.18, 0.12, 0.24))
		draw_circle(Vector2.ZERO, size.x * 0.25, Color(0.95, 0.90, 0.76, 0.28))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class _ItemGlyph:
	extends Control
	## Inked silhouette icon for a gear slot, item type, consumable or junk.

	var slot: String = ""
	var item_type: String = ""
	var tint: Color = Color("#7a6852")
	var ghost: bool = false
	var dimmed: bool = false

	func _init(p_slot: String, p_type: String, p_tint: Color, p_ghost: bool, p_dimmed: bool) -> void:
		slot = p_slot
		item_type = p_type
		tint = p_tint
		ghost = p_ghost
		dimmed = p_dimmed
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.5
		var r: float = minf(size.x, size.y) * 0.34
		var alpha: float = 0.35 if ghost else (0.45 if dimmed else 1.0)
		var ink := Color(UiKit.TEXT, alpha)
		var fill := Color(UiKit.MUTED, 0.22) if ghost else Color(tint, alpha)
		var kind: String = slot if slot in ["head", "shoulder", "chest", "back", "trinket", "consumable", "junk"] else (item_type if item_type != "" else slot)
		match kind:
			"sword", "hirschfanger", "main_hand":
				draw_line(Vector2(cx - r * 0.75, cy + r * 0.75), Vector2(cx + r * 0.8, cy - r * 0.8), fill, 5.0, true)
				draw_line(Vector2(cx - r * 0.75, cy + r * 0.75), Vector2(cx + r * 0.8, cy - r * 0.8), ink, 1.8, true)
				draw_line(Vector2(cx - r * 0.55, cy + r * 0.15), Vector2(cx - r * 0.1, cy + r * 0.6), ink, 3.0, true)
			"axe":
				draw_line(Vector2(cx - r * 0.6, cy + r * 0.8), Vector2(cx + r * 0.55, cy - r * 0.75), Color("#6b4a2a", alpha), 3.4, true)
				var blade := PackedVector2Array([
					Vector2(cx + r * 0.15, cy - r * 0.75), Vector2(cx + r * 0.85, cy - r * 0.35),
					Vector2(cx + r * 0.65, cy + r * 0.25), Vector2(cx + r * 0.05, cy - r * 0.15),
				])
				draw_colored_polygon(blade, fill)
				draw_polyline(blade + PackedVector2Array([blade[0]]), ink, 1.8, true)
			"mace", "warhammer", "club":
				draw_line(Vector2(cx - r * 0.65, cy + r * 0.75), Vector2(cx + r * 0.35, cy - r * 0.35), Color("#6b4a2a", alpha), 3.4, true)
				draw_circle(Vector2(cx + r * 0.45, cy - r * 0.45), r * 0.38, fill)
				draw_arc(Vector2(cx + r * 0.45, cy - r * 0.45), r * 0.38, 0.0, TAU, 16, ink, 1.8, true)
			"staff", "wand":
				draw_line(Vector2(cx - r * 0.65, cy + r * 0.8), Vector2(cx + r * 0.5, cy - r * 0.55), Color("#6b4a2a", alpha), 3.2, true)
				draw_circle(Vector2(cx + r * 0.55, cy - r * 0.6), r * 0.28, fill)
				draw_arc(Vector2(cx + r * 0.55, cy - r * 0.6), r * 0.28, 0.0, TAU, 14, ink, 1.6, true)
			"shield", "off_hand":
				var sh := PackedVector2Array([
					Vector2(cx - r * 0.65, cy - r * 0.7), Vector2(cx + r * 0.65, cy - r * 0.7),
					Vector2(cx + r * 0.55, cy + r * 0.2), Vector2(cx, cy + r * 0.85),
					Vector2(cx - r * 0.55, cy + r * 0.2),
				])
				draw_colored_polygon(sh, fill)
				draw_polyline(sh + PackedVector2Array([sh[0]]), ink, 2.0, true)
			"tome":
				var book := Rect2(cx - r * 0.65, cy - r * 0.75, r * 1.3, r * 1.5)
				draw_rect(book, fill)
				draw_rect(book, ink, false, 2.0)
				draw_line(Vector2(cx - r * 0.35, cy - r * 0.75), Vector2(cx - r * 0.35, cy + r * 0.75), ink, 1.6)
			"bow", "crossbow", "sling", "spear", "ranged":
				draw_arc(Vector2(cx - r * 0.25, cy), r * 0.8, -PI * 0.42, PI * 0.42, 16, ink, 3.0, true)
				draw_line(Vector2(cx - r * 0.05, cy - r * 0.78), Vector2(cx - r * 0.05, cy + r * 0.78), Color(UiKit.MUTED, alpha), 1.4, true)
				draw_line(Vector2(cx - r * 0.55, cy), Vector2(cx + r * 0.75, cy), fill, 2.6, true)
			"head", "helm", "hood", "hat":
				draw_arc(Vector2(cx, cy + r * 0.1), r * 0.7, PI, TAU, 18, ink, 2.2, true)
				var helm := PackedVector2Array([
					Vector2(cx - r * 0.7, cy + r * 0.1), Vector2(cx - r * 0.55, cy - r * 0.55),
					Vector2(cx, cy - r * 0.75), Vector2(cx + r * 0.55, cy - r * 0.55),
					Vector2(cx + r * 0.7, cy + r * 0.1), Vector2(cx + r * 0.5, cy + r * 0.65),
					Vector2(cx - r * 0.5, cy + r * 0.65),
				])
				draw_colored_polygon(helm, fill)
				draw_polyline(helm + PackedVector2Array([helm[0]]), ink, 2.0, true)
				draw_line(Vector2(cx - r * 0.42, cy + r * 0.15), Vector2(cx + r * 0.42, cy + r * 0.15), ink, 2.0)
			"shoulder", "pauldrons", "mantle":
				var pa := PackedVector2Array([
					Vector2(cx - r * 0.85, cy + r * 0.45), Vector2(cx - r * 0.65, cy - r * 0.45),
					Vector2(cx, cy - r * 0.6), Vector2(cx + r * 0.65, cy - r * 0.45),
					Vector2(cx + r * 0.85, cy + r * 0.45), Vector2(cx, cy + r * 0.15),
				])
				draw_colored_polygon(pa, fill)
				draw_polyline(pa + PackedVector2Array([pa[0]]), ink, 2.0, true)
			"chest", "armour", "armor", "robe", "mail", "plate", "leather", "cloth":
				var ch := PackedVector2Array([
					Vector2(cx - r * 0.55, cy - r * 0.75), Vector2(cx - r * 0.25, cy - r * 0.55),
					Vector2(cx + r * 0.25, cy - r * 0.55), Vector2(cx + r * 0.55, cy - r * 0.75),
					Vector2(cx + r * 0.8, cy - r * 0.2), Vector2(cx + r * 0.55, cy + r * 0.8),
					Vector2(cx - r * 0.55, cy + r * 0.8), Vector2(cx - r * 0.8, cy - r * 0.2),
				])
				draw_colored_polygon(ch, fill)
				draw_polyline(ch + PackedVector2Array([ch[0]]), ink, 2.0, true)
			"back", "cloak", "cape":
				var cl := PackedVector2Array([
					Vector2(cx - r * 0.45, cy - r * 0.75), Vector2(cx + r * 0.45, cy - r * 0.75),
					Vector2(cx + r * 0.78, cy + r * 0.8), Vector2(cx, cy + r * 0.6),
					Vector2(cx - r * 0.78, cy + r * 0.8),
				])
				draw_colored_polygon(cl, fill)
				draw_polyline(cl + PackedVector2Array([cl[0]]), ink, 2.0, true)
			"trinket", "charm", "amulet", "ring":
				draw_arc(Vector2(cx, cy - r * 0.3), r * 0.42, PI, TAU, 14, ink, 1.8, true)
				draw_circle(Vector2(cx, cy + r * 0.25), r * 0.45, fill)
				draw_arc(Vector2(cx, cy + r * 0.25), r * 0.45, 0.0, TAU, 16, ink, 2.0, true)
			"potion", "consumable":
				# Cork seated inside a glass neck that joins straight into the flask bulb.
				var cork := Rect2(cx - r * 0.18, cy - r * 0.84, r * 0.36, r * 0.28)
				draw_rect(cork, Color("#8c6239", alpha))
				draw_rect(cork, ink, false, 1.6)
				var neck := Rect2(cx - r * 0.22, cy - r * 0.58, r * 0.44, r * 0.34)
				draw_rect(neck, Color("#e8dfd0", alpha))
				draw_line(Vector2(neck.position.x, neck.position.y), Vector2(neck.position.x, neck.end.y), ink, 1.8, true)
				draw_line(Vector2(neck.end.x, neck.position.y), Vector2(neck.end.x, neck.end.y), ink, 1.8, true)
				draw_line(Vector2(neck.position.x - r * 0.06, neck.position.y), Vector2(neck.end.x + r * 0.06, neck.position.y), ink, 2.0, true)
				draw_circle(Vector2(cx, cy + r * 0.22), r * 0.56, Color("#c94338", alpha))
				draw_arc(Vector2(cx, cy + r * 0.22), r * 0.56, 0.0, TAU, 18, ink, 2.0, true)
			_:
				var bag := PackedVector2Array([
					Vector2(cx - r * 0.3, cy - r * 0.65), Vector2(cx + r * 0.3, cy - r * 0.65),
					Vector2(cx + r * 0.65, cy + r * 0.1), Vector2(cx + r * 0.45, cy + r * 0.75),
					Vector2(cx - r * 0.45, cy + r * 0.75), Vector2(cx - r * 0.65, cy + r * 0.1),
				])
				draw_colored_polygon(bag, fill)
				draw_polyline(bag + PackedVector2Array([bag[0]]), ink, 1.8, true)


class _ItemSquareButton:
	extends Button
	## Square button for an equipped gear slot or a bag grid cell, with rarity border and custom rich tooltip.
	## 0.65 bag cells: double- or right-click asks to equip, shift-click to drop (signal quick); a padlock shows locks.

	signal quick(item_id: String, action: String)

	var c: CharacterData
	var item_id: String = ""
	var count: int = 0
	var slot_name: String = ""
	var is_bag: bool = false
	var dimmed: bool = false
	var _selected: bool = false

	func _init(p_char: CharacterData, p_item_id: String, p_count: int, p_slot: String,
			p_is_bag: bool, p_dimmed: bool) -> void:
		c = p_char
		item_id = p_item_id
		count = p_count
		slot_name = p_slot
		is_bag = p_is_bag
		dimmed = p_dimmed
		focus_mode = Control.FOCUS_ALL
		_setup_content()
		_apply_style()

	func set_selected(v: bool) -> void:
		_selected = v
		_apply_style()

	func _gui_input(event: InputEvent) -> void:
		if not is_bag or item_id == "":
			return
		var mb := event as InputEventMouseButton
		if mb == null or not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT or (mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click):
			accept_event()
			quick.emit(item_id, "equip")
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.shift_pressed:
			accept_event()
			quick.emit(item_id, "drop")

	func _setup_content() -> void:
		var item: Dictionary = GameDB.get_db().get_item(item_id) if item_id != "" else {}
		if item_id != "" and not item.is_empty():
			tooltip_text = String(item.get("name", item_id))
			var col := Color(String(item.get("color", "#8f7553")))
			var glyph := _ItemGlyph.new(slot_name, String(item.get("type", "")), col, false, dimmed)
			if is_bag:
				glyph.offset_top = 8
				glyph.offset_bottom = -2
			add_child(glyph)
			if is_bag:
				var mark: Label = UiKit.upgrade_mark(c, item)
				if mark != null:
					mark.add_theme_font_size_override("font_size", 18)
					mark.add_theme_color_override("font_outline_color", Color("#fbf3dc"))
					mark.add_theme_constant_override("outline_size", 3)
					mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
					mark.position = Vector2(3, -2)
					add_child(mark)
				if c.new_items.has(item_id):
					var badge := PanelContainer.new()
					var bsb: StyleBoxFlat = UiKit._box(Color("#fbf3dc"), UiKit.GOOD, 2, 2, 1)
					bsb.content_margin_left = 3
					bsb.content_margin_right = 3
					bsb.content_margin_top = 0
					bsb.content_margin_bottom = 0
					badge.add_theme_stylebox_override("panel", bsb)
					badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
					badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
					badge.offset_left = -31
					badge.offset_right = -2
					badge.offset_top = 2
					badge.offset_bottom = 16
					var nb := UiKit.label("NEW", 9, UiKit.GOOD)
					nb.add_theme_font_override("font", UiKit.font("bold"))
					nb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					nb.mouse_filter = Control.MOUSE_FILTER_IGNORE
					badge.add_child(nb)
					add_child(badge)
				if c.locked.has(item_id):
					var lk := Padlock.new()
					lk.name = "Padlock"
					lk.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
					lk.offset_left = 3
					lk.offset_top = -19
					lk.offset_right = 17
					lk.offset_bottom = -3
					add_child(lk)
				elif Bag.is_outgrown(c, item_id):
					var og := UiKit.label("▾", 14, UiKit.MUTED)
					og.mouse_filter = Control.MOUSE_FILTER_IGNORE
					og.tooltip_text = "Outgrown"
					og.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
					og.offset_left = 4
					og.offset_top = -20
					og.offset_bottom = -2
					add_child(og)
				if count > 1:
					var cl := UiKit.label(str(count), 12, UiKit.TEXT)
					cl.add_theme_font_override("font", UiKit.font("bold"))
					cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
					cl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
					cl.offset_left = -28
					cl.offset_right = -4
					cl.offset_top = -18
					cl.offset_bottom = -2
					cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
					add_child(cl)
		elif not is_bag:
			tooltip_text = "%s — empty. Click to see items in your bag that fit." % String(CharacterData.SLOT_NAMES.get(slot_name, slot_name))
			add_child(_ItemGlyph.new(slot_name, "", UiKit.MUTED, true, false))

	func _apply_style() -> void:
		var item: Dictionary = GameDB.get_db().get_item(item_id) if item_id != "" else {}
		var empty: bool = item_id == "" or item.is_empty()
		var border_col: Color = Color(UiKit.BORDER, 0.42) if empty else UiKit.rarity_color(item)
		var bg: Color = Color("#dfd0ae") if empty else (Color("#d2c29d") if dimmed else Color("#f6ebd1"))
		var bw: int = 3 if _selected else (1 if empty else 2)
		if _selected:
			border_col = UiKit.ACCENT
			bg = Color("#fbf3dc")
		var normal_sb: StyleBoxFlat = UiKit._box(bg, border_col, 4, 2, bw)
		var hover_sb: StyleBoxFlat = UiKit._box(bg.lightened(0.05), UiKit.ACCENT if not empty or not is_bag else border_col, 4, 2, maxi(2, bw))
		var focus_sb: StyleBoxFlat = UiKit._box(Color(0, 0, 0, 0), UiKit.ACCENT, 4, 0, 2)
		add_theme_stylebox_override("normal", normal_sb)
		add_theme_stylebox_override("hover", hover_sb)
		add_theme_stylebox_override("pressed", hover_sb)
		add_theme_stylebox_override("disabled", normal_sb)
		add_theme_stylebox_override("focus", focus_sb)

	func _make_custom_tooltip(_for_text: String) -> Object:
		if item_id == "":
			return null
		var reason: String = ""
		if is_bag:
			var item: Dictionary = GameDB.get_db().get_item(item_id)
			if String(item.get("slot", "")) in CharacterData.SLOTS:
				var chk: Dictionary = c.equip_check(item_id)
				if not bool(chk["ok"]):
					reason = String(chk["reason"])
		return EquipmentView.build_item_tooltip(c, item_id, is_bag, reason)


class _ItemListButton:
	extends Button
	## Clickable bag item row inside the slot-picker list, with custom comparison tooltip.

	var c: CharacterData
	var item_id: String = ""
	var blocked_reason: String = ""

	func _init(p_char: CharacterData, p_item_id: String, p_ok: bool, p_reason: String) -> void:
		c = p_char
		item_id = p_item_id
		blocked_reason = "" if p_ok else p_reason
		disabled = not p_ok
		focus_mode = Control.FOCUS_ALL
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 38)
		var item: Dictionary = GameDB.get_db().get_item(item_id)
		tooltip_text = String(item.get("name", item_id))
		var border: Color = UiKit.rarity_color(item) if p_ok else Color(UiKit.BORDER, 0.5)
		var bg: Color = Color("#f5ead0") if p_ok else Color("#d6c6a2")
		add_theme_stylebox_override("normal", UiKit._box(bg, border, 4, 4, 2))
		add_theme_stylebox_override("hover", UiKit._box(Color("#fbf3dc"), UiKit.ACCENT, 4, 4, 2))
		add_theme_stylebox_override("pressed", UiKit._box(UiKit.PANEL_LIGHT, UiKit.ACCENT, 4, 4, 2))
		add_theme_stylebox_override("disabled", UiKit._box(bg, border, 4, 4, 1))
		add_theme_stylebox_override("focus", UiKit._box(Color(0, 0, 0, 0), UiKit.ACCENT, 4, 0, 2))

		var row := UiKit.hbox(8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 8
		row.offset_right = -8
		row.offset_top = 3
		row.offset_bottom = -3
		add_child(row)

		var icon_holder := Control.new()
		icon_holder.custom_minimum_size = Vector2(28, 28)
		icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_holder.add_child(_ItemGlyph.new(String(item.get("slot", "")), String(item.get("type", "")),
			Color(String(item.get("color", "#8f7553"))), false, not p_ok))
		row.add_child(icon_holder)

		var name_col: Color = UiKit.rarity_color(item) if p_ok else UiKit.MUTED
		var nm := UiKit.label(String(item.get("name", item_id)), 15, name_col)
		nm.add_theme_font_override("font", UiKit.font("bold"))
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(nm)

		var il_lbl := UiKit.label("iLvl %d" % Loot.item_level(item), 13, UiKit.MUTED)
		il_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(il_lbl)

		var mark: Label = UiKit.upgrade_mark(c, item)
		if mark != null:
			mark.add_theme_font_size_override("font_size", 15)
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(mark)

		if c.new_items.has(item_id):
			var nl := UiKit.label("NEW", 12, UiKit.GOOD)
			nl.add_theme_font_override("font", UiKit.font("bold"))
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(nl)

		var sum_txt: String = UiKit.item_summary(item).replace("\n", " · ")
		if sum_txt != "":
			var sl := UiKit.label(sum_txt, 13, UiKit.TEXT if p_ok else UiKit.MUTED)
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl.clip_text = true
			sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(sl)
		else:
			var sp := UiKit.spacer()
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(sp)

		var tail_txt: String = blocked_reason if not p_ok else "Equip"
		var tail := UiKit.label(tail_txt, 13, UiKit.BAD if not p_ok else UiKit.ACCENT)
		tail.add_theme_font_override("font", UiKit.font("bold"))
		tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tail)

	func _make_custom_tooltip(_for_text: String) -> Object:
		return EquipmentView.build_item_tooltip(c, item_id, true, blocked_reason)
