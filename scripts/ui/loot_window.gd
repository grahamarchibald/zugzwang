class_name LootWindow
extends PopupPanel
## What the fallen enemy left (after a won fight, from the Loot button): coins and gear, one row each. Take a row, or
## Take all. Everything goes into the bag (never onto the hero) and is marked NEW there; hover a piece to see it
## against what you wear. The bag has room for so much (CharacterData.bag_slots): when it is full, Make room lists
## what you carry, cheapest first, to drop. Whatever still fits is gathered up when you go on; the rest is lost.

signal changed

var c: CharacterData
var enemy_name := ""
var _list: VBoxContainer
var _head: Label
var _take_all: Button
var _room: VBoxContainer


static func open(parent: Node, p_c: CharacterData, p_enemy_name: String) -> LootWindow:
	var w := LootWindow.new()
	w.c = p_c
	w.enemy_name = p_enemy_name
	parent.add_child(w)
	w.refresh()
	w.popup_centered()
	return w


func _init() -> void:
	add_theme_stylebox_override("panel", UiKit._box(UiKit.PANEL, UiKit.BORDER, 10, 16, 2))
	var v := UiKit.vbox(8)
	v.custom_minimum_size = Vector2(460, 0)
	add_child(v)
	_head = UiKit.label("", 22, UiKit.ACCENT)
	_head.add_theme_font_override("font", UiKit.font("title"))
	v.add_child(_head)
	_list = UiKit.vbox(6)
	v.add_child(_list)
	_room = UiKit.vbox(4)
	v.add_child(_room)
	var row := UiKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	_take_all = UiKit.button("Take all", take_all, 150)
	row.add_child(_take_all)
	row.add_child(UiKit.button("Close", hide, 110))


func refresh() -> void:
	_head.text = "Loot: %s      Bag %d / %d" % [enemy_name, c.bag_used(), c.bag_slots]
	for ch in _list.get_children() + _room.get_children():
		ch.queue_free()
	var coins := int(c.unclaimed.get("coins", 0))
	if coins > 0:
		_list.add_child(_row(null, "%d credits" % coins, UiKit.GOLD.darkened(0.35), "A few coins from the purse.", "coins"))
	for id: String in c.unclaimed.get("items", []):
		var item := GameDB.get_db().get_item(id)
		var cmp := Loot.compare(c, item)
		var tip := UiKit.item_summary(item)
		if cmp != "":
			tip += "\nAgainst what you wear: " + cmp
		var req := UiKit.item_requirements(item)
		if req != "":
			tip += "\n" + req
		_list.add_child(_row(item, String(item.get("name", id)), UiKit.rarity_color(item), tip, id))
	if c.unclaimed.is_empty():
		_list.add_child(UiKit.label("Nothing left.", 15, UiKit.MUTED))
	_take_all.disabled = c.unclaimed.is_empty()
	var blocked := (c.unclaimed.get("items", []) as Array).filter(func(id: String) -> bool: return not c.has_room_for(id))
	if not blocked.is_empty():
		_build_room()
	reset_size()


## The bag is full: the cheapest things you carry, junk first, each with Drop.
func _build_room() -> void:
	_room.add_child(UiKit.wrap_label("Your bag is full. Drop something to make room; whatever doesn't fit when you go on is left behind.",
		13, UiKit.BAD))
	var ids: Array = c.inventory.keys().filter(func(id: String) -> bool:
		return GameDB.get_db().get_item(id).get("slot", "") != "consumable")
	ids.sort_custom(func(a: String, b: String) -> bool:
		return Loot.sell_value(GameDB.get_db().get_item(a)) < Loot.sell_value(GameDB.get_db().get_item(b)))
	for id: String in ids.slice(0, 5):
		var item := GameDB.get_db().get_item(id)
		var h := UiKit.hbox(8)
		var n := int(c.inventory[id])
		var l := UiKit.label("%s%s  ·  worth %d" % [item.get("name", id), " x%d" % n if n > 1 else "", Loot.sell_value(item)], 14,
			UiKit.rarity_color(item))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UiKit.button("Drop", _drop.bind(id), 80))
		_room.add_child(h)


func _drop(id: String) -> void:
	c.drop_item(id, int(c.inventory.get(id, 0)) if GameDB.get_db().get_item(id).get("slot", "") == "junk" else 1)
	Sfx.play("click", -6.0)
	Game.save()
	changed.emit()
	refresh()


func _row(item: Variant, text: String, color: Color, tip: String, what: String) -> Control:
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 8)
	p.tooltip_text = tip
	var h := UiKit.hbox(10)
	p.add_child(h)
	var icon := ItemSwatch.new()
	icon.item = item if item != null else {}
	icon.coins = item == null
	h.add_child(icon)
	var v := UiKit.vbox(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_row := UiKit.hbox(6)
	name_row.add_child(UiKit.label(text, 17, color))
	v.add_child(name_row)
	if item != null:
		var mark := UiKit.upgrade_mark(c, item)
		if mark != null:
			name_row.add_child(mark)
		var il := Loot.item_level(item)
		var sub: String = "%s%s · %s" % ["iLvl %d · " % il if il > 0 else "", String(item.get("rarity", "common")).capitalize(),
			CharacterData.SLOT_NAMES.get(item.get("slot", ""), "")]
		if item.get("slot", "") == "junk":
			sub = "Junk · sells for %d" % Loot.sell_value(item)
		v.add_child(UiKit.wrap_label(sub, 12, UiKit.MUTED))
		var cmp := UiKit.compare_label(c, item, 12)
		if cmp != null:
			v.add_child(cmp)
	else:
		v.add_child(UiKit.label(tip, 12, UiKit.MUTED))
	h.add_child(v)
	var fits := item == null or c.has_room_for(what)
	var take := UiKit.button("Take" if fits else "Bag full", take.bind(what), 90)
	take.disabled = not fits
	take.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(take)
	return p


func take(what: String) -> void:
	if c.take_loot(what):
		Sfx.play("coin" if what == "coins" else "click", -4.0)
		Game.save()
		changed.emit()
		refresh()
		if c.unclaimed.is_empty():
			hide()


func take_all() -> void:
	if c.unclaimed.is_empty():
		return
	var left := c.take_all_loot()
	Sfx.play("coin", -4.0)
	Game.save()
	changed.emit()
	refresh()
	if not left.is_empty():
		_room.add_child(UiKit.wrap_label("Left behind (bag full): %s" % ", ".join(left.map(func(id: String) -> String:
			return String(GameDB.get_db().get_item(id).get("name", id)))), 13, UiKit.BAD))
		return
	hide()


## A little coloured square for a loot row: the item's rarity colour (or gold coins).
class ItemSwatch:
	extends Control
	var item: Dictionary = {}
	var coins := false

	func _init() -> void:
		custom_minimum_size = Vector2(40, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
		draw_rect(r, Color("#2a1f15"))
		if coins:
			for k in 3:
				var p := r.get_center() + Vector2(-6 + k * 6, 6 - k * 5)
				draw_circle(p, 8, Color("#8a6a2a"))
				draw_circle(p, 6.5, Color("#e7c56f"))
			return
		var col := UiKit.rarity_color(item)
		draw_rect(r.grow(-3), Color(col, 0.35))
		draw_rect(r, col, false, 2.0)
		var f := UiKit.font("title")
		var glyph: String = {"main_hand": "⚔", "off_hand": "⛨", "ranged": "➶", "head": "♜", "shoulder": "♜", "chest": "♜", "back": "♜", "trinket": "✦", "junk": "•", "bag": "◫"}.get(item.get("slot", ""), "?")
		var sz := f.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
		draw_string(f, r.get_center() + Vector2(-sz.x / 2.0, 7), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#f0e0c0"))
