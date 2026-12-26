class_name DuelHallPanel
extends Control
## The Duel Hall in Eisenfurt (DuelHall): the ladder of chess ranks with its duellists and the rival, the practice
## ring (rematches), and the quartermaster (Marken). Opened by Hall-Mistress Adelheid, Quartermaster Bertram or Falk.

signal closed

const PIECES := {"bauer": "♟", "springer": "♞", "laeufer": "♝", "turm": "♜", "dame": "♛", "grossmeister": "♚"}
const STYLE_NAMES := {"aggressive": "Aggressive: rather hits than heals", "turtle": "Turtle: braces and walls up when hurt",
	"burst": "Burst: saves up, then spends it all", "control": "Control: debuffs, slows and freezes",
	"balanced": "Balanced: plays it straight"}

var c: CharacterData
var tab := "ladder"
var _list: VBoxContainer
var _tabs_row: HBoxContainer
var _head: Label
var _marken: Label
var _note: Label


static func open(parent: Node, p_tab: String = "ladder") -> DuelHallPanel:
	var s := DuelHallPanel.new()
	s.tab = p_tab if p_tab in ["ladder", "practice", "quartermaster"] else "ladder"
	parent.add_child(s)
	return s


func _ready() -> void:
	c = Game.character
	DuelHall.join(c)
	theme = UiKit.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.07, 0.04, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 90)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	add_child(margin)
	var book := UiKit.framed_panel(14)
	margin.add_child(book)
	var root := UiKit.vbox(8)
	book.add_child(root)
	var head := UiKit.hbox(16)
	root.add_child(head)
	var title := UiKit.vbox(0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	title.add_child(UiKit.label("The Duel Hall of Eisenfurt", 26, UiKit.ACCENT))
	_head = UiKit.label("", 15, UiKit.MUTED)
	title.add_child(_head)
	_marken = UiKit.label("", 20, UiKit.WARN)
	head.add_child(_marken)
	head.add_child(UiKit.button("Leave", func(): closed.emit(), 110))
	var m := DuelHall.modifier()
	if not m.is_empty():
		var mod := UiKit.label("This week: %s (%s) · %s" % [m["de"], m["en"], m["desc"]], 14, UiKit.WARN)
		root.add_child(mod)
	_tabs_row = UiKit.hbox(6)
	root.add_child(_tabs_row)
	_note = UiKit.label("", 14, UiKit.MUTED)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	_head.text = "%s, %s  ·  %d wins, %d losses" % [c.char_name, DuelHall.title(c), int(c.duel.get("wins", 0)), int(c.duel.get("losses", 0))]
	_marken.text = "%d Marken" % DuelHall.marken(c)
	for ch in _tabs_row.get_children():
		ch.queue_free()
	for t: Array in [["ladder", "Ladder"], ["practice", "Practice ring"], ["quartermaster", "Quartermaster"]]:
		_tabs_row.add_child(UiKit.button(("✓ " if tab == t[0] else "") + t[1], func():
			tab = t[0]
			refresh(), 160))
	for ch in _list.get_children():
		ch.queue_free()
	match tab:
		"practice":
			_practice()
		"quartermaster":
			_quartermaster()
		_:
			_ladder()


# --------------------------------------------------------------------------- the ladder

func _ladder() -> void:
	_note.text = "Hall-Mistress Adelheid: \"Everyone starts as a Bauer. Beat two of the three challengers of your rank, then its holder, and you move up. Full health in the ring, one potion from the hall, and nobody dies here. Not even you.\""
	var r := DuelHall.rank(c)
	var rb := DuelHall.rival_bout(c)
	for i in DuelHall.tiers().size():
		var t := DuelHall.tier(i)
		var state := "cleared" if i < r else ("current" if i == r else "locked")
		var p := UiKit.panel(Color("#ead9b0") if state == "current" else UiKit.PANEL_LIGHT, 10)
		_list.add_child(p)
		var v := UiKit.vbox(4)
		p.add_child(v)
		var h := UiKit.hbox(10)
		v.add_child(h)
		var name_l := UiKit.label("%s  %s (%s)" % [PIECES.get(t["id"], "•"), t["de"], t["en"]], 20,
			UiKit.ACCENT if state == "current" else (UiKit.GOOD if state == "cleared" else UiKit.MUTED))
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(name_l)
		h.add_child(UiKit.label({"cleared": "✓ cleared", "current": "your rank", "locked": "locked"}[state], 14, UiKit.MUTED))
		if state == "locked":
			continue
		if state == "cleared":
			var names: Array = []
			for id in (t["challengers"] as Array) + [t["holder"]]:
				if DuelHall.beaten(c, id) > 0:
					names.append(DuelHall.duellist(id)["name"])
				else:
					v.add_child(_duellist_row({"kind": "ladder", "id": id}))
			v.add_child(UiKit.label("Beaten: " + ", ".join(names) + "  (rematches in the practice ring)", 13, UiKit.MUTED))
		if state == "current":
			for id in t["challengers"]:
				v.add_child(_duellist_row({"kind": "ladder", "id": id}))
			v.add_child(_duellist_row({"kind": "ladder", "id": t["holder"]}))
		if rb == i:
			v.add_child(_duellist_row({"kind": "rival", "id": DuelHall.RIVAL_ID}))
	if DuelHall.cleared(c):
		_list.add_child(UiKit.wrap_label("You are the Großmeister of Eisenfurt. The ladder has nobody left to beat, but the practice ring is always open, and the quartermaster keeps a cloak for you.", 15, UiKit.ACCENT))


func _duellist_row(bout: Dictionary) -> Control:
	var def := DuelHall.def_for(c, bout)
	var rival: bool = bout["kind"] == "rival"
	var p := UiKit.panel(UiKit.PANEL, 8)
	var row := UiKit.hbox(10)
	p.add_child(row)
	var fig := ArtFigure.humanoid(DuelHall.make_hero(c, def).doll_appearance())
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(60, 84)
	holder.add_child(fig)
	fig.position = Vector2(30, 80)
	fig.scale = Vector2(0.55, 0.55)
	row.add_child(holder)
	var v := UiKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var spec := GameDB.get_db().get_spec_variant(String(def.get("spec", ""))) if String(def.get("spec", "")) != "" else {}
	var role := "Rival" if rival else ("Rank-holder" if def.get("holder", false) else "Challenger")
	v.add_child(UiKit.label("%s  ·  %s" % [def["name"], role], 17, UiKit.BAD if rival else (UiKit.ACCENT if def.get("holder", false) else UiKit.TEXT)))
	v.add_child(UiKit.label("%s%s  ·  %s" % [GameDB.get_db().get_class_def(String(def["class"]))["name"],
		(" (%s)" % spec["name"]) if not spec.is_empty() else "", STYLE_NAMES.get(String(def.get("style", "")), "")], 13, UiKit.MUTED))
	if rival and String(def.get("intro", "")) != "":
		v.add_child(UiKit.wrap_label(String(def["intro"]), 13, UiKit.TEXT))
	var say := RichTextLabel.new()
	say.bbcode_enabled = true
	say.fit_content = true
	say.scroll_active = false
	say.add_theme_font_size_override("normal_font_size", 15)
	say.text = "„%s“  [color=#6e5a42](%s)[/color]" % [Deutsch.colour_line(c, String(def["de"])), def["en"]]
	WordCard.attach(say, c, func(): refresh())
	v.add_child(say)
	var side := UiKit.vbox(4)
	side.custom_minimum_size.x = 150
	row.add_child(side)
	var won := DuelHall.beaten(c, String(bout["id"])) > 0 and not rival
	if won:
		side.add_child(UiKit.label("✓ beaten", 16, UiKit.GOOD))
	else:
		var ok := DuelHall.can_fight(c, bout)
		var b := UiKit.button("Fight", func(): Game.start_duel(bout), 140)
		b.disabled = not ok["ok"]
		b.tooltip_text = String(ok["why"])
		side.add_child(b)
		side.add_child(UiKit.label("+%d Marken" % DuelHall.marken_for(c, bout), 13, UiKit.WARN))
		if not ok["ok"]:
			side.add_child(UiKit.wrap_label(String(ok["why"]), 12, UiKit.MUTED))
	return p


# --------------------------------------------------------------------------- the practice ring

func _practice() -> void:
	_note.text = "Rematch anyone you have beaten, at their full strength. A win pays %d Marken (and this week's first win its bonus)." % int(DuelHall.data().get("practice_marken", 3))
	var any := false
	for id in DuelHall.data().get("duellists", {}).keys():
		if DuelHall.beaten(c, id) > 0:
			any = true
			_list.add_child(_practice_row(id))
	if not any:
		_list.add_child(UiKit.wrap_label("Nobody to rematch yet. Win a bout on the ladder first.", 15, UiKit.MUTED))


func _practice_row(id: String) -> Control:
	var def := DuelHall.def_for(c, {"kind": "practice", "id": id})
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 8)
	var row := UiKit.hbox(10)
	p.add_child(row)
	var l := UiKit.label("%s  %s  ·  %s" % [PIECES.get(DuelHall.tier(int(def["tier"]))["id"], "•"), def["name"],
		GameDB.get_db().get_class_def(String(def["class"]))["name"]], 16)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UiKit.label("beaten %d×" % DuelHall.beaten(c, id), 13, UiKit.MUTED))
	row.add_child(UiKit.button("Rematch", func(): Game.start_duel({"kind": "practice", "id": id}), 130))
	return p


# --------------------------------------------------------------------------- the quartermaster

func _quartermaster() -> void:
	_note.text = "Quartermaster Bertram: \"Marken only. No coin, no credit, no favours. Each piece trades something for something: read the small print.\""
	for s: Dictionary in DuelHall.stock(c):
		var item := GameDB.get_db().get_item(String(s["item"]))
		var p := UiKit.panel(UiKit.PANEL_LIGHT, 10)
		var row := UiKit.hbox(12)
		p.add_child(row)
		row.add_child(ItemIcon.boxed(String(s["item"]), 52.0))
		var v := UiKit.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(v)
		var owned := int(c.inventory.get(s["item"], 0))
		v.add_child(UiKit.label(String(item["name"]) + ("   (you have %d)" % owned if s["item"] == "health_potion" else ""), 17, UiKit.rarity_color(item)))
		var summary := UiKit.item_summary(item)
		v.add_child(UiKit.wrap_label(summary if summary != "" else String(item.get("desc", "")), 13, UiKit.TEXT))
		if item.has("desc") and summary != "":
			v.add_child(UiKit.wrap_label(String(item["desc"]), 12, UiKit.MUTED))
		if item.get("slot", "") != "consumable":
			v.add_child(UiKit.label(UiKit.item_requirements(item), 12, UiKit.MUTED))
			var cmp := UiKit.compare_label(c, item, 12)
			if cmp != null:
				v.add_child(cmp)
		var side := UiKit.vbox(4)
		side.custom_minimum_size.x = 140
		row.add_child(side)
		side.add_child(UiKit.label("%d Marken" % int(s["marken"]), 17, UiKit.WARN))
		var b := UiKit.button("Buy", func():
			if DuelHall.buy(c, String(s["item"])):
				Sfx.play("coin", -4.0)
				Game.save()
				refresh(), 120)
		b.disabled = not s["ok"]
		side.add_child(b)
		if not s["ok"]:
			side.add_child(UiKit.wrap_label(String(s["why"]), 12, UiKit.MUTED))
		_list.add_child(p)
