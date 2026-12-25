class_name StashPanel
extends Control
## Die Truhe (0.65): the stash chest at the Tatzelwurm and on the Eisenfurt quay. Your bag on the left, the chest on
## the right; click a square to move it across (junk moves as a stack). The chest holds Bag.STASH_SLOTS and is shared
## by every hero on this computer, so one hero can put an heirloom away for another.

signal closed

var c: CharacterData
var _bag_grid: GridContainer
var _chest_grid: GridContainer
var _bag_head: Label
var _chest_head: Label
var _note: Label
## Every square built, for tests: [{"button", "id", "side"}].
var squares: Array = []

const COLS := 8
const SQ := 58


static func open(parent: Node) -> StashPanel:
	var s := StashPanel.new()
	parent.add_child(s)
	return s


func _ready() -> void:
	c = Game.character
	theme = UiKit.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.04, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var book := UiKit.framed_panel(14)
	center.add_child(book)
	var root := UiKit.vbox(8)
	book.add_child(root)
	var head := UiKit.hbox(16)
	root.add_child(head)
	var title := UiKit.vbox(0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var tl := UiKit.label("Die Truhe  ·  the stash chest", 26, UiKit.ACCENT)
	tl.add_theme_font_override("font", UiKit.font("title"))
	title.add_child(tl)
	title.add_child(UiKit.label("Shared by every hero on this computer. Click a square to move it across.", 14, UiKit.MUTED))
	head.add_child(UiKit.button("Close", func(): closed.emit(), 110))
	var row := UiKit.hbox(18)
	root.add_child(row)
	var left := UiKit.vbox(6)
	row.add_child(left)
	_bag_head = UiKit.label("", 17, UiKit.TEXT)
	left.add_child(_bag_head)
	_bag_grid = _grid()
	left.add_child(_scroll(_bag_grid))
	var right := UiKit.vbox(6)
	row.add_child(right)
	_chest_head = UiKit.label("", 17, UiKit.TEXT)
	right.add_child(_chest_head)
	_chest_grid = _grid()
	right.add_child(_scroll(_chest_grid))
	_note = UiKit.label("", 14, UiKit.MUTED)
	root.add_child(_note)
	refresh()


func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = COLS
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	return g


func _scroll(g: GridContainer) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(COLS * (SQ + 5) + 14, 5 * (SQ + 5))
	sc.add_child(g)
	return sc


func refresh() -> void:
	squares.clear()
	for g in [_bag_grid, _chest_grid]:
		for ch in g.get_children():
			g.remove_child(ch)
			ch.queue_free()
	_bag_head.text = "Your bag   %d / %d" % [c.bag_used(), c.bag_slots]
	_chest_head.text = "The chest   %d / %d" % [Bag.stash_used(), Bag.STASH_SLOTS]
	var bag_cells := Bag.cells(c, "all", String(Bag.view(c)["sort"]))
	_fill(_bag_grid, bag_cells, maxi(c.bag_slots, bag_cells.size()), "bag")
	var chest_cells := Bag.stash_cells()
	_fill(_chest_grid, chest_cells, maxi(Bag.STASH_SLOTS, chest_cells.size()), "chest")


func _fill(g: GridContainer, cells: Array[Dictionary], total: int, side: String) -> void:
	for i in total:
		var btn: Button
		if i < cells.size():
			var id := String(cells[i]["id"])
			var item := GameDB.get_db().get_item(id)
			btn = EquipmentView._ItemSquareButton.new(c, id, int(cells[i]["count"]), String(item.get("slot", "")), true, false)
			btn.pressed.connect(move.bind(id, side))
			btn.tooltip_text = String(item.get("name", id))
			squares.append({"button": btn, "id": id, "side": side})
		else:
			btn = EquipmentView._ItemSquareButton.new(c, "", 0, "", true, false)
			btn.disabled = true
			btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(SQ, SQ)
		g.add_child(btn)


## Moves one (junk: the stack) to the other side. Returns "" or why not.
func move(id: String, from_side: String) -> String:
	var why := Bag.to_stash(c, id) if from_side == "bag" else Bag.from_stash(c, id)
	_note.text = why
	_note.add_theme_color_override("font_color", UiKit.BAD if why != "" else UiKit.MUTED)
	if why == "":
		Sfx.play("click", -6.0)
		Game.save()
	refresh()
	return why


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and (ke.keycode == KEY_ESCAPE or ke.keycode == KEY_E):
		get_viewport().set_input_as_handled()
		closed.emit()
