class_name BestiaryView
extends HBoxContainer
## 0.64: the Journal's Bestiary tab. Left: every foe as a numbered card (a dark silhouette until you've fought it, a
## gold star once mastered, "NEW" until you open a page you've earned). Right: the open page, with the foe's German
## name (article, gender, plural, IPA, "Hear it"), the parts the name is built from, a grammar point, a note and an
## example sentence, then field notes: what it is, its level and health, weaknesses, moves, where it lives, drops.

const CARD := Vector2(132, 168)
const COLS := 4
const CARD_INK := Color("#f3e6c4")    # text on the dark card buttons
const CARD_FAINT := Color("#c9b083")
## Where the next Bestiary opens (the last page you looked at).
static var selected := ""

var c: CharacterData
var on_change: Callable
var _grid: GridContainer
var _page: VBoxContainer
var _cards: Dictionary = {}   # enemy id -> Button


static func create(p_c: CharacterData, p_on_change: Callable = Callable()) -> BestiaryView:
	var v := BestiaryView.new()
	v.c = p_c
	v.on_change = p_on_change
	v._build()
	return v


func _build() -> void:
	add_theme_constant_override("separation", 18)
	var left_scroll := _scroll()
	left_scroll.name = "Cards"
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(left_scroll)
	var left := UiKit.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.add_child(left)
	var n := Bestiary.counts(c)
	var head := UiKit.hbox(14)
	left.add_child(head)
	var t := UiKit.label("Bestiarium", 26, UiKit.ACCENT)
	t.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(t)
	head.add_child(UiKit.label("Seen %d  ·  Beaten %d  ·  Mastered %d  ·  of %d" % [n["seen"], n["beaten"], n["mastered"], n["total"]], 16, UiKit.MUTED))
	var bar := UiKit.bar(Color("#b8862f"), 14)
	bar.name = "Progress"
	UiKit.set_bar(bar, float(n["beaten"]), float(maxi(1, n["total"])), "")
	left.add_child(bar)
	left.add_child(UiKit.wrap_label("Fight a foe to add its page; beat it to fill in the field notes; beat it %d times to master it and learn its drop chances. Every page teaches its German name." % Bestiary.MASTERED, 13, UiKit.MUTED))
	var last_fam := ""
	for e: Dictionary in Bestiary.entries():
		if e["family"] != last_fam:
			last_fam = e["family"]
			var fam := Bestiary.family(last_fam)
			var fl := RichTextLabel.new()
			fl.bbcode_enabled = true
			fl.fit_content = true
			fl.scroll_active = false
			fl.add_theme_font_size_override("normal_font_size", 17)
			fl.text = "[b]%s[/b]   [color=%s][i]%s[/i][/color]" % [fam.get("name", ""), Deutsch.GLOSS_COLOR, fam.get("de", "")]
			left.add_child(fl)
			_grid = GridContainer.new()
			_grid.columns = COLS
			_grid.add_theme_constant_override("h_separation", 8)
			_grid.add_theme_constant_override("v_separation", 8)
			left.add_child(_grid)
		_grid.add_child(_card(e))
	var right_scroll := _scroll()
	right_scroll.name = "Page"
	right_scroll.custom_minimum_size = Vector2(600, 0)
	add_child(right_scroll)
	var right := UiKit.panel(UiKit.PANEL, 16)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.add_child(right)
	_page = UiKit.vbox(10)
	right.add_child(_page)
	if selected == "" or Bestiary.entry(selected).is_empty():
		selected = _first_open()
	show_page(selected)


## Each half scrolls on its own, so the open page stays in view while you browse the cards: the view fills the
## Journal tab exactly (the tab's own scroll then has nothing to scroll).
func _scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return sc


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED:
		var p := get_parent() as Control
		if p != null:
			p.resized.connect(_fill_parent)
			_fill_parent.call_deferred()


func _fill_parent() -> void:
	var p := get_parent() as Control
	if p != null and is_instance_valid(p):
		custom_minimum_size.y = maxf(p.size.y - 4.0, 300.0)


func _first_open() -> String:
	for e: Dictionary in Bestiary.entries():
		if Bestiary.is_unread(c, e["id"]):
			return e["id"]
	for e: Dictionary in Bestiary.entries():
		if Bestiary.state(c, e["id"]) != "unknown":
			return e["id"]
	return String(Bestiary.entries()[0]["id"])


func _card(e: Dictionary) -> Button:
	var id: String = e["id"]
	var st := Bestiary.state(c, id)
	var enemy := GameDB.get_db().get_enemy(id)
	var b := Button.new()
	b.custom_minimum_size = CARD
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = String(enemy.get("name", "?")) if st != "unknown" else "Not met yet"
	b.pressed.connect(show_page.bind(id))
	var v := UiKit.vbox(2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var top := UiKit.hbox(4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	top.add_child(UiKit.label("Nr. %03d" % int(e["no"]), 12, CARD_FAINT))
	var sp := UiKit.spacer()
	top.add_child(sp)
	if st == "mastered":
		top.add_child(UiKit.label("★", 14, Color("#f0b840")))
	elif Bestiary.is_unread(c, id):
		top.add_child(UiKit.label("NEW", 12, Color("#ff9a7a")))
	var fig := FoeFigure.create(id, st == "unknown")
	fig.custom_minimum_size = Vector2(CARD.x - 16, 104)
	v.add_child(fig)
	var name_l := UiKit.label(String(enemy.get("name", "?")) if st != "unknown" else "? ? ?", 13, CARD_INK if st != "unknown" else CARD_FAINT)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(name_l)
	_cards[id] = b
	return b


func show_page(id: String) -> void:
	selected = id
	for k: String in _cards:
		(_cards[k] as Button).set_pressed_no_signal(k == id)
	for ch in _page.get_children():
		ch.queue_free()
	var page_scroll := get_node_or_null("Page") as ScrollContainer
	if page_scroll != null:
		page_scroll.scroll_vertical = 0
	var e := Bestiary.entry(id)
	var enemy := GameDB.get_db().get_enemy(id)
	var st := Bestiary.state(c, id)
	var rk: Array = Bestiary.rank_and_text(enemy)
	var title := UiKit.hbox(10)
	_page.add_child(title)
	title.add_child(UiKit.label("Nr. %03d" % int(e["no"]), 16, UiKit.MUTED))
	var name_l := UiKit.label(String(enemy.get("name", "?")) if st != "unknown" else "? ? ?", 24, UiKit.TEXT)
	name_l.add_theme_font_override("font", UiKit.font("title"))
	title.add_child(name_l)
	if rk[0] != "" and st != "unknown":
		title.add_child(_chip(String(rk[0])))
	if st == "mastered":
		title.add_child(UiKit.label("★ mastered", 15, Color("#c8962a")))
	var fam := Bestiary.family(String(e["family"]))
	_page.add_child(UiKit.label("%s  ·  %s" % [fam.get("name", ""), fam.get("de", "")], 14, UiKit.MUTED))
	var row := UiKit.hbox(14)
	_page.add_child(row)
	var fig := FoeFigure.create(id, st == "unknown")
	fig.custom_minimum_size = Vector2(190, 210)
	row.add_child(fig)
	var facts := UiKit.vbox(4)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(facts)
	if st == "unknown":
		facts.add_child(UiKit.wrap_label("You haven't met this one yet. Its page fills in once you fight it.", 15, UiKit.MUTED))
		var w := Bestiary.where(id)
		if not w.is_empty():
			facts.add_child(UiKit.wrap_label("Rumour has it something waits in: %s." % ", ".join(w.slice(0, 2)), 14, UiKit.MUTED))
		return
	facts.add_child(UiKit.wrap_label(String(rk[1]), 15, UiKit.TEXT))
	var wins := int(c.victories.get(id, 0))
	if st == "seen":
		facts.add_child(UiKit.wrap_label("Fought, not yet beaten. Win once to fill in its field notes.", 14, UiKit.MUTED))
		facts.add_child(_habits_label(c, id))
	else:
		facts.add_child(UiKit.label("Level %d  ·  %d health  ·  beaten %d×" % [int(enemy.get("level", 1)), int(enemy.get("hp", 0)), wins], 15))
		facts.add_child(_habits_label(c, id))
		for wt: String in Bestiary.weak_text(enemy):
			facts.add_child(UiKit.label(wt, 14, Color("#2f7a34") if wt.begins_with("Weak") else Color("#a8322e")))
	_page.add_child(_language(e))
	if st == "seen":
		return
	_page.add_child(_section("Moves", ", ".join(Bestiary.moves(enemy))))
	var where := Bestiary.where(id)
	if not where.is_empty():
		_page.add_child(_section("Found", "; ".join(where)))
	var drops := Bestiary.drops(c, enemy)
	if not drops.is_empty():
		var parts: Array = []
		for d: Array in drops:
			parts.append("[color=%s]%s[/color]%s" % [UiKit.rarity_color(d[2]).to_html(false), d[0],
				(" (%d%%)" % roundi(float(d[1]) * 100.0)) if st == "mastered" else ""])
		_page.add_child(_rich_section("Drops", ", ".join(parts) + ("" if st == "mastered" else "  [color=%s](chances at ★)[/color]" % Deutsch.GLOSS_COLOR)))
	if Bestiary.is_unread(c, id):
		Bestiary.mark_read(c, id)
		if on_change.is_valid():
			on_change.call()


## The language box: the name as a German word, its parts, a grammar point, a note, an example.
func _language(e: Dictionary) -> Control:
	var box := UiKit.panel(Color("#efe3c6"), 12)
	var v := UiKit.vbox(6)
	box.add_child(v)
	var g := String(e["g"])
	var name_rt := _rich(24)
	var shown := Bestiary.german(e)
	var w := Bestiary.word_for(String(e["de"]))
	name_rt.text = "[color=%s]%s[/color]" % [Deutsch.GENDER_COLORS.get(g, "#1f6a6a"), shown] if w.is_empty() \
		else Deutsch.word_bb(c, w, shown)
	WordCard.attach(name_rt, c)
	var top := UiKit.hbox(12)
	v.add_child(top)
	name_rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_rt)
	if Speech.available():
		top.add_child(UiKit.button("▶ Hear it", func(): Speech.say(shown), 100))
	var ipa := UiKit.label("/%s/" % e["ipa"], 17, UiKit.TEXT)
	ipa.add_theme_font_override("font", UiKit.font("body"))
	v.add_child(ipa)
	var gram: Array = []
	if Deutsch.GENDER_NAMES.has(g):
		gram.append("%s (%s)" % [Deutsch.GENDER_NAMES[g], Deutsch.ARTICLES[g]])
	if String(e.get("plural", "")) != "":
		gram.append("plural: %s" % e["plural"])
	if not gram.is_empty():
		v.add_child(UiKit.label("  ·  ".join(gram), 14, Color(Deutsch.GENDER_COLORS.get(g, "#1f6a6a"))))
	var parts := _rich(15)
	WordCard.attach(parts, c)
	var lines: Array = []
	for p: Dictionary in e.get("parts", []):
		var pw := Bestiary.word_for(String(p["de"]))
		var de := String(p["de"])
		lines.append("• [b]%s[/b]  [color=%s]%s[/color]" % [Deutsch.word_bb(c, pw, de) if not pw.is_empty() else de, Deutsch.GLOSS_COLOR, p["en"]])
	parts.text = "[color=%s]Built from[/color]\n%s" % [Deutsch.GLOSS_COLOR, "\n".join(lines)]
	v.add_child(parts)
	v.add_child(_note("Grammar", String(e["grammar"])))
	v.add_child(_note("Did you know?", String(e["note"])))
	var say: Dictionary = e["say"]
	var ex := _rich(17)
	WordCard.attach(ex, c)
	ex.text = "„%s“" % Deutsch.colour_line(c, String(say["de"]))
	var ex_row := UiKit.hbox(10)
	v.add_child(ex_row)
	ex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ex_row.add_child(ex)
	if Speech.available():
		ex_row.add_child(UiKit.button("▶", func(): Speech.say(String(say["de"])), 44))
	v.add_child(UiKit.label("/%s/" % say["ipa"], 14, UiKit.MUTED))
	v.add_child(UiKit.wrap_label(String(say["en"]), 14, UiKit.MUTED))
	return box


func _rich(size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", UiKit.TEXT)
	return r


func _note(head: String, text: String) -> Control:
	var r := _rich(14)
	r.text = "[color=%s][b]%s[/b][/color]  %s" % [Deutsch.GLOSS_COLOR, head, text]
	return r


func _section(head: String, text: String) -> Control:
	return _rich_section(head, text)


func _rich_section(head: String, bb: String) -> Control:
	var r := _rich(15)
	r.text = "[b]%s[/b]   %s" % [head, bb]
	return r


func _chip(rank: String) -> Control:
	var col := {"BOSS": Color("#8a1f1a"), "MINI-BOSS": Color("#a0521a"), "RARE": Color("#2a5a9c"), "SPAR": Color("#4a6a2a")}
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit._box(col.get(rank, UiKit.MUTED), Color(0, 0, 0, 0.3), 5, 4))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(UiKit.label(rank, 12, Color("#fff4dc")))
	return p


## A foe's figure standing in a box, scaled to fit; a dark silhouette for one you haven't met.
class FoeFigure:
	extends Control
	var fig: ArtFigure
	var _holder: Node2D

	static func create(enemy_id: String, shadow: bool) -> FoeFigure:
		var f := FoeFigure.new()
		f.clip_contents = true
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var en := GameDB.get_db().get_enemy(enemy_id)
		f._holder = Node2D.new()
		f.add_child(f._holder)
		f.fig = ArtFigure.for_fighter(Fighter.from_enemy(en, 1, "e", int(en.get("level", 1))))
		f._holder.add_child(f.fig)
		if shadow:
			f._holder.modulate = Color(0.16, 0.12, 0.09, 0.92)
		f.resized.connect(f._fit)
		return f

	func _fit() -> void:
		var h := maxf(fig.height(), 40.0)
		var wide := 1.7 if fig.rig_id != "humanoid" else 0.8
		var k := minf((size.y - 10.0) / h, (size.x - 8.0) / (h * wide))
		_holder.scale = Vector2(k, k)
		_holder.position = Vector2(size.x * 0.5, size.y - 6.0)


## 0.69: whether you can read this foe's next move in a fight.
func _habits_label(c: CharacterData, id: String) -> Control:
	var left := Bestiary.habits_left(c, id)
	if left == 0:
		return UiKit.wrap_label("◆ You know its habits: its next move shows in a fight.", 14, Color("#2f7a34"))
	if left < 0:
		return UiKit.wrap_label("A boss keeps its everyday moves to itself. Only its wind-ups give it away.", 14, UiKit.MUTED)
	return UiKit.wrap_label("Win %d more time%s to learn its habits (its next move will show in a fight)." % [left, "" if left == 1 else "s"], 14, UiKit.MUTED)
