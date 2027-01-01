class_name CharacterViews
extends RefCounted
## Shared builders for the Abilities list and the Talent tree. The hub uses them with callbacks (editable);
## the in-combat Spellbook uses them without callbacks (view only).


## Every class skill by unlock level, with an icon, cost and description, then the procs: small cards in three columns,
## so all of them show at once (0.73.5). `fighter` (optional) adds live cooldowns.
const ABILITY_COLUMNS := 3


static func abilities(c: CharacterData, fighter: Fighter = null) -> Control:
	var db := GameDB.get_db()
	var cd := c.class_def()
	var res_name: String = cd["resource"]["name"]
	var ch_name: String = cd.get("charges", c.spec_def().get("charges", {})).get("name", "")
	var cards: Array = []   # [card, rough height]
	for entry in c.skill_schedule():
		var skill := db.get_skill(entry["id"])
		var known := int(entry["level"]) <= c.level
		if entry["id"] == cd.get("finisher", "") and not c.finisher_unlocked():
			known = false
		if entry.get("spec", false) or entry.has("talent") or entry.has("weapon"):
			known = c.known_skills().has(entry["id"])   # learned in the tree, granted by gear, or the spec signature / a row pick
		var english := String(skill.get("name", entry["id"]))
		var shown := Deutsch.weave(c, english, false)
		var badge := "Weapon" if entry.has("weapon") else ("Tree" if entry.has("talent") else "Lv %d" % int(entry["level"]))
		var facts: Array = [[UiKit.skill_cost_text(skill, res_name, ch_name), UiKit.MUTED]]
		if shown != english:
			facts.push_front(["(%s)" % english, UiKit.MUTED])
		if entry.get("spec", false):
			facts.append([c.spec_def().get("name", ""), UiKit.GOOD])
		elif entry.has("weapon"):
			var witem := db.get_item(String(entry["weapon"]))
			facts.append(["From %s" % witem.get("name", "weapon"), UiKit.rarity_color(witem)])
		if not known and entry.has("talent"):
			facts.append(["tier %s" % TalentTreeView.ROMAN[mini(int(c.talent_node(entry["talent"]).get("tier", 0)), TalentTreeView.ROMAN.size() - 1)], UiKit.WARN])
		elif not known and entry.get("spec", false):
			facts.append(["level %d row" % int(entry["level"]), UiKit.WARN])
		elif not known:
			facts.append(["from level %d" % int(entry["level"]), UiKit.WARN])
		cards.append(_ability_card(entry["id"], shown, badge, facts, String(skill.get("desc", "")), known,
			fighter.cooldown_left(entry["id"]) if fighter != null and known else 0))
	for pr in cd.get("procs", []):
		var st := db.get_status(pr["id"])
		var known := c.known_procs().any(func(k): return k["id"] == pr["id"])
		var skills: Array = st.get("skills", [""])
		var facts: Array = [[proc_trigger_text(pr), UiKit.MUTED]]
		if not known and int(pr.get("level", 1)) > c.level:
			facts.append(["from level %d" % int(pr.get("level", 1)), UiKit.WARN])
		elif not known:
			facts.append(["needs %s" % " or ".join(skills.map(func(sid): return db.get_skill(sid).get("name", sid))), UiKit.WARN])
		cards.append(_ability_card(skills[0], st.get("name", pr["id"]), "Proc", facts, st.get("desc", "") + " Lasts 2 turns.", known, 0,
			"A lucky break that empowers a skill. Its button glows while one is up."))
	var row := UiKit.hbox(8)
	var total := 0.0
	for card: Array in cards:
		total += float(card[1])
	var at := 0
	var left := total
	for i in ABILITY_COLUMNS:   # read down each column; the columns come out about equally tall
		var col := UiKit.vbox(4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var share := left / (ABILITY_COLUMNS - i)
		var h := 0.0
		while at < cards.size() and (i == ABILITY_COLUMNS - 1 or h == 0.0 or h + float(cards[at][1]) * 0.5 <= share):
			col.add_child(cards[at][0])
			h += float(cards[at][1])
			at += 1
		left -= h
	return row


## One ability as a card: icon, name, where it comes from, its facts on one line, and what it does.
static func _ability_card(sid: String, title: String, badge: String, facts: Array, desc: String, known: bool, cooldown: int,
		tip: String = "") -> Array:
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 5) if known else UiKit.panel(Color(UiKit.PANEL_LIGHT, 0.35), 5)
	p.tooltip_text = tip
	var row := UiKit.hbox(8)
	p.add_child(row)
	var icon := SkillIcon.new(sid, 36)
	icon.dim = not known
	icon.cooldown = cooldown
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var v := UiKit.vbox(-2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var head := UiKit.hbox(6)
	v.add_child(head)
	head.add_child(UiKit.label(title, 15, UiKit.TEXT if known else UiKit.MUTED))
	var line := UiKit.hbox(6)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(line)
	for f: Array in facts:
		var l := UiKit.label(String(f[0]), 12, f[1])
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(l)
	var b := UiKit.label(badge, 12, UiKit.ACCENT if known else UiKit.MUTED)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(b)
	v.add_child(UiKit.tight_label(desc, 13, UiKit.TEXT if known else UiKit.MUTED))
	return [p, 36.0 + 17.0 * ceilf(desc.length() / 50.0)]


## "When Frostbolt hits (25%)", "When you block (always)" ... for a classes.json proc entry.
static func proc_trigger_text(pr: Dictionary) -> String:
	var db := GameDB.get_db()
	var on: Variant = pr.get("on", "hit")
	var triggers: Array = on if on is Array else [on]
	var chance := float(pr.get("chance", 1.0))
	var pct := "always" if chance >= 1.0 else "%d%%" % int(round(chance * 100))
	var what := ""
	if triggers.has("hit"):
		if pr.has("from"):
			var names: Array = (pr["from"] as Array).map(func(sid): return db.get_skill(sid).get("name", sid))
			what = "When %s hits" % " or ".join(names)
		elif "spell" in pr.get("tags", []):
			what = "When your spells hit"
		else:
			what = "When your attacks hit"
	else:
		what = "When you %s" % " or ".join(triggers)
	var txt := "%s (%s" % [what, pct]
	if pr.has("crit_chance"):
		txt += "; always on a critical hit"
	return txt + ")"


## Three saved build slots (Save, Load, Rename, Clear) with an inline feedback/refusal banner.
static func saved_builds(c: CharacterData, editable: bool = true, on_changed: Callable = Callable(),
		state: Dictionary = {}, context: Dictionary = {}) -> Control:
	var ctx := context.duplicate()
	if not editable and not ctx.has("in_battle"):
		ctx["in_battle"] = true
	var wrap := UiKit.panel(UiKit.PANEL_LIGHT, 6)
	wrap.name = "SavedBuilds"
	var outer := UiKit.vbox(3)
	wrap.add_child(outer)

	# one heading line: what the slots are for, or the result of the last press, so a message never adds a row
	var top := UiKit.hbox(10)
	var heading := UiKit.label("Saved builds", 15, UiKit.ACCENT)
	heading.add_theme_font_override("font", UiKit.font("title"))
	top.add_child(heading)
	outer.add_child(top)
	var notice_lbl := UiKit.label("", 13, UiKit.MUTED)
	notice_lbl.name = "BuildNoticeLabel"
	notice_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice_lbl.clip_text = true
	notice_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	notice_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(notice_lbl)
	var apply_notice := func() -> void:
		var msg := String(state.get("msg", ""))
		var kind := String(state.get("kind", "ok"))
		var col: Color = UiKit.BAD if kind == "bad" else (UiKit.WARN if kind == "warn" else UiKit.GOOD)
		notice_lbl.text = msg if msg != "" else "Three slots for talents, row picks, attributes and gear. Loading is free outside a fight. Enter in a name renames it."
		notice_lbl.tooltip_text = msg
		notice_lbl.add_theme_color_override("font_color", col if msg != "" else UiKit.MUTED)
	apply_notice.call()
	var say := func(msg: String, kind: String) -> void:
		state["msg"] = msg
		state["kind"] = kind
		apply_notice.call()
		if on_changed.is_valid():
			on_changed.call()

	var cards := UiKit.hbox(10)
	outer.add_child(cards)
	for i: int in CharacterData.BUILD_SLOTS:
		var b := c.build_slot(i)
		var filled := not b.is_empty()
		var b_name := String(b.get("name", "Build %d" % (i + 1)))
		var cv := UiKit.vbox(0)
		cv.name = "BuildSlot%d" % (i + 1)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cards.add_child(cv)
		var row := UiKit.hbox(4)
		cv.add_child(row)
		var name_edit := LineEdit.new()
		name_edit.name = "BuildName%d" % (i + 1)
		name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_edit.max_length = 28
		name_edit.placeholder_text = c.default_build_name(i)
		name_edit.text = b_name if filled else ""
		name_edit.editable = editable
		name_edit.add_theme_font_size_override("font_size", 14)
		row.add_child(name_edit)
		name_edit.text_submitted.connect(func(_t: String) -> void:
			if editable and filled and c.rename_build(i, name_edit.text):
				say.call("Renamed slot %d to '%s'." % [i + 1, String(c.build_slot(i).get("name", ""))], "ok"))
		var load_btn := UiKit.button("Load", func() -> void:
			var res := c.load_build(i, ctx)
			var missing: Array = res.get("missing_gear", [])
			if not bool(res["ok"]):
				say.call("Cannot load '%s': %s" % [b_name, String(res["reason"])], "bad")
			elif missing.is_empty():
				say.call("Loaded '%s'." % b_name, "ok")
			else:
				say.call("Loaded '%s'. Missing or unusable gear (kept current): %s." % [b_name, ", ".join(missing)], "warn"), 52)
		load_btn.name = "LoadBuild%d" % (i + 1)
		load_btn.disabled = not filled
		row.add_child(load_btn)
		var save_btn := UiKit.button("Save", func() -> void:
			if c.save_build(i, name_edit.text):
				say.call("Saved '%s' in slot %d." % [String(c.build_slot(i).get("name", "")), i + 1], "ok"), 52)
		save_btn.name = "SaveBuild%d" % (i + 1)
		save_btn.disabled = not editable
		row.add_child(save_btn)
		var clr_btn := UiKit.button("Clear", func() -> void:
			if c.clear_build(i):
				say.call("Cleared slot %d." % (i + 1), "ok"), 52)
		clr_btn.name = "ClearBuild%d" % (i + 1)
		clr_btn.disabled = not editable or not filled
		row.add_child(clr_btn)
		for tight: Button in [load_btn, save_btn, clr_btn]:
			tight.add_theme_font_size_override("font_size", 14)
		var sum := UiKit.label(c.describe_build(i) if filled else "Empty", 12, UiKit.TEXT if filled else UiKit.MUTED)
		sum.clip_text = true
		sum.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sum.tooltip_text = sum.text
		sum.mouse_filter = Control.MOUSE_FILTER_PASS
		cv.add_child(sum)
	return wrap


## The class talent tree in three themed columns (each a way to play the class), tier by tier. Every node says what
## it does, when it is worth taking and what each rank adds, and the header says which way the points lean.
## Pass `on_learn` / `on_reset` to make it editable; leave them out for a read-only view.
static func talents(c: CharacterData, on_learn: Callable = Callable(), on_reset: Callable = Callable(),
		on_pick: Callable = Callable(), on_build_changed: Callable = Callable(), build_state: Dictionary = {},
		load_context: Dictionary = {}) -> Control:
	var editable := on_learn.is_valid()
	var tree := c.talent_tree()
	var box := UiKit.vbox(6)   # 0.73.5: tree, details, specialisation and builds on one screen: no scrolling
	var head := UiKit.hbox(12)
	head.add_child(UiKit.label(tree.get("name", "Talents"), 22, UiKit.ACCENT))
	var left := c.talent_points_unspent()
	head.add_child(UiKit.label("%d point%s to spend of %d" % [left, "" if left == 1 else "s", c.talent_points_total()], 15,
		UiKit.GOOD if left > 0 else UiKit.MUTED))
	if c.identity() != "":
		head.add_child(UiKit.label("Your path: %s" % c.identity(), 15, UiKit.TEXT))
	head.add_child(UiKit.spacer())
	if editable and on_reset.is_valid():
		var cost := c.talent_reset_cost()
		var rb := UiKit.button("Reset talents" + (" (%d credits)" % cost if cost > 0 else " (free)"), on_reset)
		rb.disabled = not c.has_talents_to_reset() or c.credits < cost
		rb.tooltip_text = "The first reset is free; after that each costs more (6 credits a level, up to x5)."
		head.add_child(rb)
	elif not editable:
		head.add_child(UiKit.label("View only during battle", 15, UiKit.WARN))
	box.add_child(head)
	if c.is_wanderer():
		box.add_child(UiKit.wrap_label("A Wanderer has no talent tree: your points wait for you. Choose a class at the Abbey and "
			+ "spend them on its first abilities.", 15, UiKit.TEXT))
		box.add_child(spec_panel(c, on_pick))
		box.add_child(saved_builds(c, editable, on_build_changed, build_state, load_context))
		return box
	var board := talent_board(c, on_learn, on_pick)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(board)
	box.add_child(saved_builds(c, editable, on_build_changed, build_state, load_context))
	return box


## The talent picked on the hero screen's tree; kept across the screen's rebuilds (learning rebuilds it).
static var talent_pick := ""
const TREE_TOP := 50.0
const TREE_NODE := 42.0
const TREE_ROWS := 6
const DETAIL_H := 150.0


## The class tree as icon nodes, WoW-style: three theme columns of icons with rank badges and gold links (left). On the
## right the card of whatever you point at (a talent, or an option of the specialisation), with the picked talent's
## Learn button, and under it the specialisation.
static func talent_board(c: CharacterData, on_learn: Callable = Callable(), on_pick: Callable = Callable()) -> Control:
	var nodes: Array = c.talent_tree().get("nodes", [])
	var ids := nodes.map(func(n: Dictionary) -> String: return String(n["id"]))
	if not ids.has(talent_pick):
		talent_pick = ""
		for n: Dictionary in nodes:   # start on the first talent that can be learned now, else the first one
			if on_learn.is_valid() and c.can_learn_talent(n["id"])["ok"]:
				talent_pick = String(n["id"])
				break
		if talent_pick == "" and not nodes.is_empty():
			talent_pick = String(nodes[0]["id"])
	var row := UiKit.hbox(10)
	var tree := TalentTreeView.new(c, on_learn.is_valid())
	tree.select_mode = true
	tree.picked = talent_pick
	tree.node_size = TREE_NODE   # 0.67: six rows (V opens at 11, VI holds the capstones)
	tree.row_gap = 15.0
	tree.top = TREE_TOP
	tree.custom_minimum_size = Vector2(470, TREE_TOP + TREE_ROWS * (TREE_NODE + 15.0))
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(tree)
	var side := UiKit.vbox(6)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(side)
	var card := DetailCard.new()
	side.add_child(card)
	var show_pick := func() -> void: card.show_talent(c, c.talent_node(talent_pick), on_learn)
	tree.selected.connect(func(id: String) -> void:
		talent_pick = id
		show_pick.call())
	tree.hovered.connect(func(id: String) -> void: card.show_talent(c, c.talent_node(id), on_learn))
	tree.left.connect(show_pick)
	side.add_child(spec_panel(c, on_pick, card.show_option.bind(c), show_pick))
	show_pick.call()
	return row


## The one place on the Talents page that explains things. Always the same size: long text is set a little smaller.
class DetailCard:
	extends PanelContainer
	var _icon_box := Control.new()
	var _name := UiKit.label("", 17, UiKit.ACCENT)
	var _kind := UiKit.label("", 12, UiKit.MUTED)
	var _btn_box := UiKit.hbox(0)
	var _text := RichTextLabel.new()

	func _init() -> void:
		name = "TalentDetail"
		add_theme_stylebox_override("panel", UiKit._box(Color("#f7eedb"), Color(UiKit.BORDER, 0.8), 3, 8, 1))
		custom_minimum_size.y = DETAIL_H
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var v := UiKit.vbox(3)
		add_child(v)
		var top := UiKit.hbox(8)
		v.add_child(top)
		_icon_box.custom_minimum_size = Vector2(38, 38)
		top.add_child(_icon_box)
		var names := UiKit.vbox(-4)
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.alignment = BoxContainer.ALIGNMENT_CENTER
		names.add_child(_name)
		_kind.clip_text = true
		_kind.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		names.add_child(_kind)
		top.add_child(names)
		_btn_box.custom_minimum_size = Vector2(112, 36)
		top.add_child(_btn_box)
		_text.bbcode_enabled = true
		_text.scroll_active = false
		_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_text.add_theme_color_override("default_color", UiKit.TEXT)
		_text.add_theme_constant_override("line_separation", -2)
		v.add_child(_text)
		_text.resized.connect(_fit)

	func _fit() -> void:
		for px in range(14, 9, -1):
			for f: String in ["normal_font_size", "bold_font_size", "italics_font_size"]:
				_text.add_theme_font_size_override(f, px)
			if _text.get_content_height() <= _text.size.y:
				return

	func _put(sid: String, glyph: String, dim: bool, title: String, kind: String, bb: String) -> void:
		for box: Control in [_icon_box, _btn_box]:
			for ch in box.get_children():
				box.remove_child(ch)
				ch.queue_free()
		var icon := SkillIcon.new(sid, 38)
		if sid == "":
			icon.glyph_override = glyph
		icon.dim = dim
		_icon_box.add_child(icon)
		_name.text = title
		_kind.text = kind
		_text.text = bb
		_fit()

	func show_talent(c: CharacterData, node: Dictionary, on_learn: Callable) -> void:
		if node.is_empty():
			return
		var id := String(node["id"])
		var rank := c.talent_rank(id)
		var max_rank := int(node.get("max_rank", 1))
		var ability := String(node.get("skill", "")) != ""
		var theme_name := ""
		for t: Dictionary in c.talent_tree().get("themes", []):
			if t["id"] == node.get("theme", ""):
				theme_name = String(t["name"])
		var kind := "%s · %s, tier %s · rank %d of %d" % ["Ability" if ability else "Passive", theme_name,
			TalentTreeView.ROMAN[mini(int(node.get("tier", 0)), TalentTreeView.ROMAN.size() - 1)], rank, max_rank]
		var reqs: Array = node.get("requires", [])
		if not reqs.is_empty():
			kind += " · needs " + ", ".join(reqs.map(func(r: Variant) -> String: return String(c.talent_node(r).get("name", r))))
		var desc := String(node.get("desc", ""))
		if ability:
			var terms := CharacterViews.skill_terms(c, node["skill"])
			if desc.to_lower().contains("not use your turn"):   # said once is enough
				terms = terms.replace(", does not use your turn", "").replace("does not use your turn", "")
			if terms != "":
				desc += "  (%s)" % terms
		var bb := desc + "\n[color=#6e5a42]Why: %s[/color]" % node.get("why", "")
		var ranks: Array = node.get("ranks", [])
		var steps: Array[String] = []
		for i in range(1 if ability else 0, ranks.size()):
			if ability or max_rank > 1:
				steps.append("[color=%s]%s Rank %d: %s[/color]" % ["#3f6f2a" if i < rank else "#6e5a42", "✓" if i < rank else "·", i + 1, ranks[i]["text"]])
		if not steps.is_empty():
			bb += "\n" + "   ".join(steps)
		var check := c.can_learn_talent(id)
		if on_learn.is_valid() and rank < max_rank and not check["ok"]:
			bb += "\n[color=#a8561c]%s[/color]" % check["reason"]
		_put(String(node.get("skill", "")), TalentTreeView.glyph_for(node), rank == 0 and not check["ok"], String(node["name"]), kind, bb)
		if on_learn.is_valid() and rank < max_rank:
			var btn := UiKit.button("Learn" if rank == 0 else "Rank %d" % (rank + 1), on_learn.bind(id), 112)
			btn.disabled = not check["ok"]
			_btn_box.add_child(btn)

	func show_option(level: int, title: String, state: String, desc: String, sid: String, glyph: String, dim: bool, _c: CharacterData) -> void:
		_put(sid, glyph, dim, title, ("Level %d · %s" % [level, state]) if level > 0 else state, desc)


## "costs 10 Rage, cooldown 4 turns" for a skill, with talents applied ("" for a free, instant skill).
static func skill_terms(c: CharacterData, sid: String) -> String:
	var sk := GameDB.get_db().get_skill(sid)
	var parts: Array = []
	var cost: Dictionary = sk.get("cost", {})
	if cost.has("resource"):
		var need := maxi(0, int(cost["resource"]) + int(c.talent_mods().get("skill_cost", {}).get(sid, 0.0)))
		parts.append("costs %d %s" % [need, c.class_def().get("resource", {}).get("name", "")])
	elif cost.has("charges"):   # the class's charges (Holy Power), or the spec's (the Hirschfänger's Spoor)
		var ch: Dictionary = c.class_def().get("charges", c.spec_def().get("charges", {}))
		parts.append("spends %s" % ch.get("name", "charges"))
	elif cost.has("shots"):
		var ns := int(cost["shots"])
		parts.append("uses %d Shot%s" % [ns, "" if ns == 1 else "s"])
	if sk.has("momentum_cost"):
		parts.append("spends %d Momentum" % int(sk["momentum_cost"]))
	var cd := maxi(0, int(sk.get("cooldown", 0)) + int(c.talent_mods().get("skill_cooldown", {}).get(sid, 0.0)))
	if cd > 0:
		parts.append("cooldown %d turn%s" % [cd, "" if cd == 1 else "s"])
	if sk.get("free_action", false):
		parts.append("does not use your turn")
	return ", ".join(parts)


## Everything about a talent as BBCode, for hover panels: kind, theme, what it does, why take it, the ranks.
static func talent_detail(c: CharacterData, node: Dictionary, editable: bool) -> String:
	var rank := c.talent_rank(node["id"])
	var max_rank := int(node.get("max_rank", 1))
	var theme := ""
	for t in c.talent_tree().get("themes", []):
		if t["id"] == node.get("theme", ""):
			theme = t["name"]
	var ability: bool = node.get("skill", "") != ""
	var txt := "[b][color=#e7c56f]%s[/color][/b]  [color=#a89a86]%s · %s · rank %d/%d[/color]\n" % [node.get("name", ""),
		"Ability" if ability else "Passive", theme, rank, max_rank]
	txt += String(node.get("desc", ""))
	if ability:
		var terms := skill_terms(c, node["skill"])
		if String(node.get("desc", "")).to_lower().contains("not use your turn"):   # said once is enough
			terms = terms.replace(", does not use your turn", "").replace("does not use your turn", "")
		if terms != "":
			txt += "  [color=#a89a86](%s)[/color]" % terms
	txt += "\n[color=#c8b48a][i]Why take it: %s[/i][/color]" % node.get("why", "")
	var ranks: Array = node.get("ranks", [])
	for i in range(1 if ability else 0, ranks.size()):
		var have := i < rank
		txt += "\n[color=%s]%s Rank %d: %s[/color]" % ["#9fd08a" if have else "#a89a86", "✓" if have else "·", i + 1, ranks[i]["text"]]
	if editable:
		var check := c.can_learn_talent(node["id"])
		txt += "\n" + ("[color=#9fd08a]Click to %s.[/color]" % ("learn it" if rank == 0 else "rank it up") if check["ok"]
			else "[color=#d0806a](%s)[/color]" % check["reason"])
	return txt


## The specialisation: before it is chosen, what the three on offer are; after, the mastery, the spec's skills and the
## pick-one-of-three rows. Point at an option to read it (`on_hover`), click it to choose it (`on_pick(level, id)`).
static func spec_panel(c: CharacterData, on_pick: Callable = Callable(), on_hover: Callable = Callable(),
		on_leave: Callable = Callable()) -> Control:
	var db := GameDB.get_db()
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 8)
	p.name = "SpecPanel"
	var v := UiKit.vbox(3)
	p.add_child(v)
	if c.is_wanderer():
		v.add_child(UiKit.tight_label("Specialisations come after you choose a class: a second piece of kit, three to choose from (the Hunter comes with a bow or a blade).", 14, UiKit.TEXT))
		return p
	var sp := c.spec_def()
	if sp.is_empty():
		var h0 := UiKit.label("Specialisation: not chosen yet", 17, UiKit.ACCENT)
		h0.add_theme_font_override("font", UiKit.font("title"))
		v.add_child(h0)
		v.add_child(UiKit.tight_label("After Two-Knife Jörg, Prior Benedikt has a second kit for you: a signature skill, a mastery, and one pick of three at levels 6, 8, 10 and 14.", 12, UiKit.TEXT))
		for other in db.specs_for(c.class_id):
			var sig := db.get_skill(other["skills"][0]["id"])
			var row := UiKit.hbox(8)
			row.add_child(SkillIcon.new(other["skills"][0]["id"], 32))
			var t := UiKit.vbox(-3)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.add_child(UiKit.label("%s  (%s)" % [other["name"], CharacterData.stat_name(String(other["trait"]))], 14, UiKit.ACCENT))
			t.add_child(UiKit.tight_label("%s Signature: %s." % [other["desc"], sig.get("name", "")], 12, UiKit.TEXT))
			row.add_child(t)
			v.add_child(row)
		return p
	var head := UiKit.hbox(8)
	var title := UiKit.label("%s" % sp["name"], 18, UiKit.ACCENT)
	title.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(title)
	head.add_child(UiKit.label("%s  ·  %s" % [sp.get("de", ""), CharacterData.stat_name(String(sp["trait"]))], 13, UiKit.MUTED))
	if on_pick.is_valid():
		head.add_child(UiKit.spacer())
		head.add_child(UiKit.label("Picks are free to change outside a fight", 12, UiKit.MUTED))
	v.add_child(head)
	var ms: Dictionary = sp.get("mastery", {})
	v.add_child(UiKit.tight_label(String(sp.get("desc", "")), 12, UiKit.TEXT))
	v.add_child(UiKit.tight_label("Mastery, %s: %s (grows with level)" % [ms.get("name", ""), c.mastery_text()], 12, UiKit.GOOD))
	var sig_row := UiKit.hbox(4)
	sig_row.add_child(_spec_row_label("Skills", true))
	for e in sp.get("skills", []):
		var sk := db.get_skill(e["id"])
		var known := c.known_skills().has(e["id"])
		sig_row.add_child(_spec_option(Deutsch.weave(c, sk.get("name", ""), false), e["id"], "", known, false, Callable(),
			on_hover.bind(0, sk.get("name", ""), "Skill of the %s · %s" % [sp["name"], "known" if known else "from level %d" % int(e["level"])],
				String(sk.get("desc", "")) + "  (%s)" % skill_terms(c, e["id"]) if skill_terms(c, e["id"]) != "" else String(sk.get("desc", "")), e["id"], "", not known)
			if on_hover.is_valid() else Callable(), on_leave))
	for r in range((sp.get("skills", []) as Array).size(), 3):   # keeps the columns under one another
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sig_row.add_child(gap)
	v.add_child(sig_row)
	for r in c.spec_rows():
		var row := UiKit.hbox(4)
		row.add_child(_spec_row_label("Level %d" % int(r["level"]), r["open"]))
		for o in r["options"]:
			var chosen: bool = r["picked"] == o["id"]
			var sid := String(o.get("skill", ""))
			var glyph := TalentTreeView.glyph_for(o) if sid == "" else ""
			var state := "chosen" if chosen else ("click to choose" if r["open"] and on_pick.is_valid() else ("not chosen" if r["open"] else "not open yet"))
			row.add_child(_spec_option(String(o["name"]), sid, glyph, chosen, chosen,
				on_pick.bind(int(r["level"]), o["id"]) if on_pick.is_valid() and r["open"] and not chosen else Callable(),
				on_hover.bind(int(r["level"]), o["name"], state, String(o.get("desc", "")), sid, glyph, not chosen) if on_hover.is_valid() else Callable(), on_leave))
		v.add_child(row)
	return p


static func _spec_row_label(text: String, open: bool) -> Label:
	var l := UiKit.label(text, 12, UiKit.TEXT if open else UiKit.MUTED)
	l.custom_minimum_size.x = 52
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## One option of a specialisation row: its icon and name on a small button, gold-edged when chosen.
static func _spec_option(title: String, sid: String, glyph: String, lit: bool, chosen: bool, on_press: Callable, on_hover: Callable,
		on_leave: Callable) -> Button:
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(120, 27)
	b.focus_mode = Control.FOCUS_NONE
	var idle := UiKit._box(Color("#f7eedb") if chosen else Color(UiKit.PANEL, 0.55), UiKit.GOLD.darkened(0.25) if chosen else Color(UiKit.BORDER, 0.6), 4, 0, 2 if chosen else 1)
	for st: String in ["normal", "disabled", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, idle)
	b.add_theme_stylebox_override("hover", UiKit._box(Color("#fff6e0"), UiKit.GOLD.darkened(0.2), 4, 0, 2))
	var icon := SkillIcon.new(sid, 22)
	if sid == "":
		icon.glyph_override = glyph
	icon.dim = not lit
	icon.position = Vector2(3, 2)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	var l := UiKit.label(title + ("  ✓" if chosen else ""), 13, UiKit.ACCENT if chosen else (UiKit.TEXT if on_press.is_valid() or lit else UiKit.MUTED))
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 30
	l.offset_right = -4
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	if on_press.is_valid():
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func() -> void:
			Sfx.play("click", -4.0)
			on_press.call())
	if on_hover.is_valid():
		b.mouse_entered.connect(on_hover)
		b.mouse_exited.connect(on_leave)
	return b
