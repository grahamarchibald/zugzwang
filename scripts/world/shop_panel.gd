class_name ShopPanel
extends Control
## A Mühlbach shop (Loot.SHOPS): buy from the stock (with two rolled specials that change after every quest), sell
## from the bag, compare with what you wear, and haggle: the keeper names a lower price in German words and you pick
## the number she said (Loot.haggle_question).

signal closed

var c: CharacterData
var shop := "smith"
var _tab := "buy"
var _list: VBoxContainer
var _credits: Label
var _tabs_row: HBoxContainer
var _note: Label
## 0.65: what you sold this visit, newest first ({id, price, rolled}); bought back at the price you got.
var buyback: Array = []


static func open(parent: Node, p_shop: String) -> ShopPanel:
	var s := ShopPanel.new()
	s.shop = p_shop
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
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 120)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var book := UiKit.framed_panel(14)
	margin.add_child(book)
	var root := UiKit.vbox(8)
	book.add_child(root)
	var info: Dictionary = Loot.SHOPS[shop]
	var head := UiKit.hbox(16)
	root.add_child(head)
	var title := UiKit.vbox(0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	title.add_child(UiKit.label(String(info["name"]), 26, UiKit.ACCENT))
	title.add_child(UiKit.label("%s: \"%s\"" % [info["keeper"], String(info["greeting"]).replace("{name}", c.char_name)], 15, UiKit.MUTED))
	_credits = UiKit.label("", 20, UiKit.WARN)
	head.add_child(_credits)
	head.add_child(UiKit.button("Leave", func(): closed.emit(), 110))
	_tabs_row = UiKit.hbox(6)
	root.add_child(_tabs_row)
	_note = UiKit.label("", 14, UiKit.MUTED)
	root.add_child(_note)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = UiKit.vbox(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()


func refresh() -> void:
	_credits.text = "%d credits   ·   Bag %d / %d" % [c.credits, c.bag_used(), c.bag_slots]
	for ch in _tabs_row.get_children():
		ch.queue_free()
	var tabs: Array = [["buy", "Buy"], ["sell", "Sell"]]
	if shop == "smith":
		tabs.append(["forge", "Hone & Reforge"])
	if not buyback.is_empty():
		tabs.append(["buyback", "Buy back (%d)" % buyback.size()])
	elif _tab == "buyback":
		_tab = "sell"
	for t: Array in tabs:
		_tabs_row.add_child(UiKit.button(("✓ " if _tab == t[0] else "") + t[1], func():
			_tab = t[0]
			refresh(), 110))
	for ch in _list.get_children():
		ch.queue_free()
	if _tab == "buy":
		_note.text = "Two specials with bonus stats, new after every quest. Haggle once per item: %s names a lower price in German; pick the number you heard." % Loot.SHOPS[shop]["keeper"]
		for offer in Loot.stock(c, shop):
			_list.add_child(_offer_row(offer))
	elif _tab == "forge":
		_build_forge()
	elif _tab == "buyback":
		_build_buyback()
	else:
		_note.text = "%s pays %d%% of what a thing is worth (junk: all of it)." % [Loot.SHOPS[shop]["keeper"], int(Loot.SELL_SHARE * 100)]
		var jo: Dictionary = Bag.junk_and_outgrown(c)
		if int(jo["credits"]) > 0:
			var outgrown := (jo["ids"] as Array).filter(func(id: String) -> bool:
				return GameDB.get_db().get_item(id).get("slot", "") != "junk").size()
			var sj := UiKit.button(("Sell junk and outgrown  (+%d credits)" if outgrown > 0 else "Sell all junk  (+%d credits)") % int(jo["credits"]), func():
				Bag.sell_junk_and_outgrown(c, buyback)
				Sfx.play("coin", -4.0)
				Game.save()
				refresh(), 320)
			sj.name = "SellJunkOutgrown"
			sj.tooltip_text = "Junk, and gear worse in every way than what you wear (or that your class can't wear). Locked things stay; you can buy anything back before you leave."
			_list.add_child(sj)
		var any := false
		var ids: Array = c.inventory.keys()
		ids.sort()
		for id in ids:
			var item := GameDB.get_db().get_item(id)
			if item.is_empty() or item.get("slot", "") == "consumable":
				continue
			any = true
			_list.add_child(_sell_row(id, item))
		if not any:
			_list.add_child(UiKit.wrap_label("Nothing in your bag to sell. (Gear you wear isn't for sale: take it off in the Journal first.)", 15, UiKit.MUTED))


func _row(item: Dictionary, title_suffix: String, bg: Color = UiKit.PANEL_LIGHT, compare := true) -> Array:
	var p := UiKit.panel(bg, 10)
	var row := UiKit.hbox(12)
	p.add_child(row)
	row.add_child(ItemIcon.boxed(String(item["id"]), 52.0))
	var v := UiKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	v.add_child(UiKit.label(String(item["name"]) + title_suffix, 17, UiKit.rarity_color(item)))
	var summary := UiKit.item_summary(item)
	if summary == "" and item.has("desc"):
		summary = String(item["desc"])
	v.add_child(UiKit.wrap_label(summary, 13, UiKit.TEXT))
	if item.get("slot", "") != "consumable":
		v.add_child(UiKit.label(UiKit.item_requirements(item), 12, UiKit.MUTED))
		var cmp := UiKit.compare_label(c, item, 12) if compare else null
		if cmp != null:
			v.add_child(cmp)
	return [p, row]


func _offer_row(offer: Dictionary) -> Control:
	var db := GameDB.get_db()
	var item: Dictionary = Loot.merged(offer["rolled"]) if offer.get("special", false) else db.get_item(offer["id"])
	var owned := int(c.inventory.get(offer["id"], 0))
	var suffix := "   ★ special" if offer.get("special", false) else ""
	if item.get("slot", "") == "consumable":
		suffix += "   (you have %d)" % owned
	var r := _row(item, suffix, Color("#ead9b0") if offer.get("special", false) else UiKit.PANEL_LIGHT)
	var row: HBoxContainer = r[1]
	var price := Loot.price_for(c, offer)
	var hag := Loot.haggle_result(c, offer["id"])
	var pv := UiKit.vbox(2)
	pv.custom_minimum_size.x = 120
	row.add_child(pv)
	pv.add_child(UiKit.label("%d credits" % price, 17, UiKit.GOOD if hag == "won" else UiKit.TEXT))
	if hag == "won":
		pv.add_child(UiKit.label("haggled from %d" % int(offer["price"]), 12, UiKit.MUTED))
	elif hag == "lost":
		pv.add_child(UiKit.label("no more haggling", 12, UiKit.MUTED))
	var btns := UiKit.vbox(4)
	row.add_child(btns)
	var buy := UiKit.button("Buy", _buy.bind(offer), 110)
	var full: bool = item.get("slot", "") != "bag" and not c.has_room_for(Loot.base_of(String(offer["id"])))
	buy.disabled = c.credits < price or full
	if c.credits < price:
		buy.tooltip_text = "Not enough credits"
	elif full:
		buy.text = "Bag full"
		buy.tooltip_text = "Sell something or buy a bigger bag first"
	btns.add_child(buy)
	if hag == "" and int(offer["price"]) >= 20:
		btns.add_child(UiKit.button("Haggle", _haggle.bind(offer), 110))
	if owned > 0 and item.get("slot", "") in CharacterData.SLOTS and c.can_equip(offer["id"])["ok"]:
		btns.add_child(UiKit.button("Wear it", func():
			c.equip(offer["id"])
			Sfx.play("buff", -6.0)
			Game.save()
			refresh(), 110))
	return r[0]


func _sell_row(id: String, item: Dictionary) -> Control:
	var count := int(c.inventory[id])
	var locked := Bag.is_locked(c, id)
	var tag := "   · locked" if locked else ("   · outgrown" if Bag.is_outgrown(c, id) else "")
	var r := _row(item, ((" x%d" % count) if count > 1 else "") + tag, UiKit.PANEL)
	var row: HBoxContainer = r[1]
	var pl := UiKit.label("%d credits" % Loot.sell_value(item), 17, UiKit.TEXT)
	pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pl)
	var sb := UiKit.button("Sell", func():
		Bag.sell(c, id, buyback)
		Sfx.play("click")
		Game.save()
		refresh(), 100)
	sb.disabled = locked
	sb.tooltip_text = "Locked: unlock it in your bag (B) first" if locked else ""
	sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sb)
	return r[0]


## Buy back (0.65): the last few things sold here this visit, at the price they fetched.
func _build_buyback() -> void:
	_note.text = "Sold by mistake? Buy it back for what %s paid you. The list is forgotten when you leave." % Loot.SHOPS[shop]["keeper"]
	for i in buyback.size():
		var e: Dictionary = buyback[i]
		var item: Dictionary = Loot.merged(e["rolled"]) if e["rolled"] != null else GameDB.get_db().get_item(String(e["id"]))
		var r := _row(item, "", UiKit.PANEL)
		var row: HBoxContainer = r[1]
		var pl := UiKit.label("%d credits" % int(e["price"]), 17, UiKit.TEXT)
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pl)
		var b := UiKit.button("Buy back", func():
			var why := Bag.buy_back(c, buyback, i)
			if why == "":
				Sfx.play("coin", -4.0)
				Game.save()
			else:
				_note.text = why
			refresh(), 120)
		b.disabled = c.credits < int(e["price"]) or not c.has_room_for(String(e["id"]))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		_list.add_child(r[0])


## Hiltrud's services: hone a piece (up to +3: more damage / armour and a little of its stat) or reforge a rare or
## epic's bonus stats. Worn gear first, then the bag.
func _build_forge() -> void:
	_note.text = "Hone: +10%% damage or armour and a little more stat per step, up to +%d (+2 iLvl each). Reforge: new bonus stats for a rare or epic." % Loot.MAX_HONE
	var ids: Array = []
	for slot: String in CharacterData.SLOTS:
		if String(c.equipped.get(slot, "")) != "":
			ids.append(c.equipped[slot])
	var bag: Array = c.inventory.keys().filter(func(id: String) -> bool:
		return String(GameDB.get_db().get_item(id).get("slot", "")) in CharacterData.SLOTS)
	bag.sort()
	ids.append_array(bag)
	for id: String in ids:
		var item := GameDB.get_db().get_item(id)
		var worn := c.equipped.values().has(id)
		var r := _row(item, "   (worn)" if worn else "", UiKit.PANEL_LIGHT if worn else UiKit.PANEL, false)
		var row: HBoxContainer = r[1]
		var btns := UiKit.vbox(4)
		row.add_child(btns)
		var hc := Loot.hone_cost(item)
		var hb := UiKit.button("Hone +%d  (%d)" % [int(item.get("hone", 0)) + 1, hc] if hc > 0 else "Fully honed", func():
			var why := Loot.hone(c, id)
			_note.text = why if why != "" else "Hiltrud works the edge. \"Better. Don't waste it.\""
			if why == "":
				Sfx.play("buff", -4.0)
				Game.save()
				refresh(), 180)
		hb.disabled = hc <= 0 or c.credits < hc
		btns.add_child(hb)
		var rc := Loot.reforge_cost(item)
		if rc > 0:
			var rb := UiKit.button("Reforge  (%d)" % rc, func():
				var rng := RandomNumberGenerator.new()
				rng.seed = randi()  # from the global generator: random in play, fixed per test
				var why := Loot.reforge(c, id, rng)
				_note.text = why if why != "" else "New bonus: %s" % UiKit.item_summary(GameDB.get_db().get_item(id)).get_slice("Bonus: ", 1).get_slice("\n", 0)
				if why == "":
					Sfx.play("buff", -4.0)
					Game.save()
					refresh(), 180)
			rb.disabled = c.credits < rc
			btns.add_child(rb)
		_list.add_child(r[0])


func _buy(offer: Dictionary) -> void:
	var why := Loot.buy(c, offer)
	if why != "":
		_note.text = why
		return
	Sfx.play("potion" if offer["id"] == "health_potion" else "buff", -4.0)
	Game.save()
	refresh()


# --------------------------------------------------------------------------- haggling

func _haggle(offer: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()  # from the global generator: random in play, fixed per test
	var q := Loot.haggle_question(int(offer["price"]), rng)
	var pop := PopupPanel.new()
	pop.add_theme_stylebox_override("panel", UiKit._box(UiKit.PANEL, UiKit.BORDER, 10, 18, 2))
	var v := UiKit.vbox(10)
	v.custom_minimum_size = Vector2(460, 0)
	pop.add_child(v)
	add_child(pop)
	var keeper: String = Loot.SHOPS[shop]["keeper"]
	v.add_child(UiKit.label("Zu teuer!  (Too dear!)", 16, UiKit.MUTED))
	var line := UiKit.label("%s: \"Na gut. Für dich: %s.\"" % [keeper, String(q["words"])], 22, UiKit.ACCENT)
	line.add_theme_font_override("font", UiKit.font("body"))
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 440
	v.add_child(line)
	if Speech.available():
		var say := String(q["words"])
		v.add_child(UiKit.button("▶ Hear it", func(): Speech.say(say), 100))
		Speech.say(say)
	v.add_child(UiKit.label("What did %s offer?" % keeper, 15, UiKit.TEXT))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	v.add_child(grid)
	var buttons: Array = []
	for i in q["options"].size():
		var b := UiKit.button(str(q["options"][i]), func(): _haggle_answer(offer, q, i, buttons, v, pop), 100)
		grid.add_child(b)
		buttons.append(b)
	pop.popup_centered(Vector2i(500, 0))
	pop.popup_hide.connect(func():
		pop.queue_free()
		refresh())


func _haggle_answer(offer: Dictionary, q: Dictionary, i: int, buttons: Array, v: VBoxContainer, pop: PopupPanel) -> void:
	var right: bool = i == int(q["answer"])
	Loot.haggle(c, offer["id"], right)
	for j in buttons.size():
		(buttons[j] as Button).disabled = true
	var keeper: String = Loot.SHOPS[shop]["keeper"]
	if right:
		Sfx.play("proc", -6.0)
		v.add_child(UiKit.wrap_label("\"Abgemacht!\" (Deal!) %d credits, down from %d." % [int(q["counter"]), int(offer["price"])], 16, UiKit.GOOD))
	else:
		v.add_child(UiKit.wrap_label("\"Nein, %s: %d!\" %s won't haggle over it again today: the price stays %d." % [String(q["words"]),
			int(q["counter"]), keeper, int(offer["price"])], 16, UiKit.BAD))
	var ok := UiKit.button("OK", func(): pop.hide(), 100)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ok)
	pop.reset_size()
	pop.position = Vector2i((Vector2i(get_viewport_rect().size) - pop.size) / 2)
	Game.save()
