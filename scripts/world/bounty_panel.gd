class_name BountyPanel
extends Control
## The Wardens' bounty board (0.49, see Bounties): the posted contracts (take / drop / collect), what each pays, and
## your renown rank. Below level 10 the board only says to come back.

signal closed

var c: CharacterData
var _list: VBoxContainer
var _head: Label   # a wrapping label
var _note: Label
var _confirm_drop := ""


static func open(parent: Node) -> BountyPanel:
	var p := BountyPanel.new()
	parent.add_child(p)
	return p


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
		margin.add_theme_constant_override("margin_" + side, 150)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var frame := UiKit.framed_panel(18)
	margin.add_child(frame)
	var root := UiKit.vbox(10)
	frame.add_child(root)
	var top := UiKit.hbox(12)
	root.add_child(top)
	top.add_child(UiKit.label("The Wardens' Board", 28, UiKit.GOLD))
	top.add_child(UiKit.spacer())
	top.add_child(UiKit.button("Close", func(): closed.emit(), 110))
	_head = UiKit.wrap_label("", 15, UiKit.MUTED)
	root.add_child(_head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = UiKit.vbox(10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_note = UiKit.label("", 15, UiKit.GOOD)
	root.add_child(_note)
	Bounties.refresh(c, Game.rng)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()


func refresh() -> void:
	for ch in _list.get_children():
		ch.queue_free()
	var pr := Renown.progress(c.renown_xp)
	var rk := int(pr["rank"])
	_head.text = "Contracts for seasoned hands. Take one, do it anywhere, and come back to either board (Mühlbach or Eisenfurt) to be paid.\nRenown: %s%s   ·   Marken: %d" % [
		("rank %d, %s" % [rk, Renown.RANKS[rk - 1]["name"]]) if rk > 0 else "no rank yet",
		("  (%d / %d to the next)" % [int(pr["into"]), int(pr["need"])]) if rk < Renown.max_rank() else "", DuelHall.marken(c)]
	if not Bounties.open_for(c):
		_list.add_child(UiKit.wrap_label("The Warden looks you over. \"We post work for proven hands. Come back when you are level %d.\"" % int(Bounties.data().get("min_level", 10)), 17, UiKit.TEXT))
		return
	for id: String in Bounties.posted(c):
		_list.add_child(_card(id))
	var left := float(Bounties.data().get("refresh_minutes", 30)) * 60.0 - (c.play_seconds - float(c.bounty.get("posted_at", 0.0)))
	_list.add_child(UiKit.label("Contracts you haven't taken are replaced in about %s of play. Finished contracts: %d." % [
		CharacterData.fmt_time(maxf(60.0, left)), int(c.bounty.get("claimed", 0))], 13, UiKit.MUTED))


func _card(id: String) -> Control:
	var b := Bounties.def(id)
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 12)
	var row := UiKit.hbox(14)
	p.add_child(row)
	var v := UiKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var kind: String = {"hunt": "Hunt", "rare": "Rare hunt", "elite": "Elite", "rule": "Challenge", "delve": "Delve"}[String(b["type"])]
	v.add_child(UiKit.label("%s  ·  %s" % [b["title"], kind], 19, UiKit.ACCENT))
	v.add_child(UiKit.wrap_label(String(b["text"]), 14, UiKit.TEXT))
	var where := _where(b)
	if where != "":
		v.add_child(UiKit.wrap_label(where, 13, UiKit.MUTED))
	var pay := Bounties.pay(c, id)
	v.add_child(UiKit.label("Pays %d coins · %d Marken · %d %s" % [int(pay["credits"]), int(pay["marken"]), int(pay["renown"]), _renown_word()], 14, UiKit.WARN))
	var side := UiKit.vbox(6)
	side.custom_minimum_size.x = 170
	row.add_child(side)
	if Bounties.is_ready(c, id):
		side.add_child(UiKit.label("Done!", 17, UiKit.GOOD))
		side.add_child(UiKit.button("Collect", _collect.bind(id), 160))
	elif Bounties.is_taken(c, id):
		side.add_child(UiKit.label("%d / %d" % [Bounties.progress(c, id), Bounties.target(id)], 17, UiKit.GOOD))
		var sure := _confirm_drop == id
		side.add_child(UiKit.button("Drop?" if sure else "Drop", func():
			if _confirm_drop == id:
				Bounties.drop(c, id)
				_confirm_drop = ""
				Bounties.refresh(c, Game.rng)
			else:
				_confirm_drop = id
			refresh(), 160))
	else:
		side.add_child(UiKit.button("Take the contract", func():
			Bounties.take(c, id)
			_note.text = "Taken: %s." % b["title"]
			Game.save()
			refresh(), 160))
	return p


func _where(b: Dictionary) -> String:
	var db := GameDB.get_db()
	match String(b["type"]):
		"hunt", "rare":
			var names: Array = (b.get("maps", []) as Array).map(func(m): return String(db.get_map(String(m)).get("name", m)))
			return "Where: %s. While you hold it, they come at level %d." % [", ".join(names), c.level - 1] if b["type"] == "hunt" \
				else "Where: %s. While you hold it, it always shows." % ", ".join(names)
		"elite":
			return "Where: %s (level %d, much tougher than its kind)." % [db.get_map(String(b["map"])).get("name", b["map"]), c.level]
		"delve":
			return "The Deep Goldberg, at the mine's deep vein (your best tier so far: %s)." % (Delve.tier_def(int(c.delve_best.get("kupferberg", 0)))["name"] if int(c.delve_best.get("kupferberg", 0)) > 0 else "none")
	return ""


func _collect(id: String) -> void:
	var title := String(Bounties.def(id)["title"])
	var p := Bounties.claim(c, id, Game.rng)
	if p.is_empty():
		return
	Sfx.play("coin")
	_note.text = "%s: +%d coins, +%d Marken, +%d %s%s" % [title, int(p["credits"]), int(p["marken"]), int(p["renown"]), _renown_word(),
		("  ·  Renown rank %d: %s!" % [Renown.rank_of(c), Renown.RANKS[Renown.rank_of(c) - 1]["name"]]) if int(p.get("ranks", 0)) > 0 else ""]
	if String(p.get("set_item", "")) != "":
		_note.text += "  ·  The Warden hands you a set piece: %s!" % GameDB.get_db().get_item(String(p["set_item"])).get("name", "")
	Bounties.refresh(c, Game.rng)
	Game.save()
	refresh()


## 0.67: below the level cap a contract's renown is paid as XP.
func _renown_word() -> String:
	return "renown" if c.level >= CharacterData.MAX_LEVEL else "XP"
