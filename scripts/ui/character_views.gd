class_name CharacterViews
extends RefCounted
## Shared builders for the Abilities list and the Talent tree. The hub uses them with callbacks (editable);
## the in-combat Spellbook uses them without callbacks (view only).


## Every class skill by unlock level, with an icon, cost and description. `fighter` (optional) adds live cooldowns.
static func abilities(c: CharacterData, fighter: Fighter = null) -> Control:
	var db := GameDB.get_db()
	var cd := c.class_def()
	var res_name: String = cd["resource"]["name"]
	var ch_name: String = cd.get("charges", {}).get("name", "")
	var box := UiKit.vbox(6)
	for entry in c.skill_schedule():
		var skill := db.get_skill(entry["id"])
		var known := int(entry["level"]) <= c.level
		if entry["id"] == cd.get("finisher", "") and not c.finisher_unlocked():
			known = false
		if entry.get("spec", false):
			known = c.known_skills().has(entry["id"])   # the signature comes with the kit, whatever your level
		var p := UiKit.panel(UiKit.PANEL_LIGHT if known else UiKit.PANEL, 8)
		var row := UiKit.hbox(12)
		p.add_child(row)
		var icon := SkillIcon.new(entry["id"], 46)
		icon.dim = not known
		if fighter != null and known:
			icon.cooldown = fighter.cooldown_left(entry["id"])
		row.add_child(icon)
		var lvl := UiKit.label("Lv %d" % int(entry["level"]), 15, UiKit.ACCENT if known else UiKit.MUTED)
		lvl.custom_minimum_size.x = 44
		lvl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(lvl)
		var v := UiKit.vbox(1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := UiKit.hbox(10)
		var shown := Deutsch.weave(c, skill.get("name", entry["id"]), false)
		title.add_child(UiKit.label(shown, 18, UiKit.TEXT if known else UiKit.MUTED))
		if shown != skill.get("name", entry["id"]):
			title.add_child(UiKit.label("(%s)" % skill.get("name", entry["id"]), 14, UiKit.MUTED))
		title.add_child(UiKit.label(UiKit.skill_cost_text(skill, res_name, ch_name), 14, UiKit.MUTED))
		if entry.get("spec", false):
			title.add_child(UiKit.label(c.spec_def().get("name", ""), 14, UiKit.GOOD))
		if not known:
			title.add_child(UiKit.label("(unlocks at level %d)" % int(entry["level"]), 14, UiKit.WARN))
		v.add_child(title)
		v.add_child(UiKit.wrap_label(skill.get("desc", ""), 14, UiKit.TEXT if known else UiKit.MUTED))
		row.add_child(v)
		box.add_child(p)
	var procs: Array = cd.get("procs", [])
	if not procs.is_empty():
		var head := UiKit.label("Procs: lucky breaks that empower a skill. Its button glows while one is up.", 17, UiKit.ACCENT)
		head.add_theme_font_override("font", UiKit.font("title"))
		box.add_child(head)
	for pr in procs:
		var st := db.get_status(pr["id"])
		var known := int(pr.get("level", 1)) <= c.level
		var p := UiKit.panel(UiKit.PANEL_LIGHT if known else UiKit.PANEL, 8)
		var row := UiKit.hbox(12)
		p.add_child(row)
		var skills: Array = st.get("skills", [""])
		var icon := SkillIcon.new(skills[0], 46)
		icon.dim = not known
		row.add_child(icon)
		var lvl := UiKit.label("Lv %d" % int(pr.get("level", 1)), 15, UiKit.ACCENT if known else UiKit.MUTED)
		lvl.custom_minimum_size.x = 44
		lvl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(lvl)
		var v := UiKit.vbox(1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := UiKit.hbox(10)
		title.add_child(UiKit.label(st.get("name", pr["id"]), 18, UiKit.TEXT if known else UiKit.MUTED))
		title.add_child(UiKit.label(proc_trigger_text(pr), 14, UiKit.MUTED))
		if not known:
			title.add_child(UiKit.label("(unlocks at level %d)" % int(pr.get("level", 1)), 14, UiKit.WARN))
		v.add_child(title)
		v.add_child(UiKit.wrap_label(st.get("desc", "") + " Lasts 2 turns.", 14, UiKit.TEXT if known else UiKit.MUTED))
		row.add_child(v)
		box.add_child(p)
	return box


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


## The class talent tree, tier by tier, with ink lines from each talent to the ones that require it.
## Pass `on_learn` / `on_reset` to make it editable; leave them out for a read-only view.
static func talents(c: CharacterData, on_learn: Callable = Callable(), on_reset: Callable = Callable(),
		on_pick: Callable = Callable()) -> Control:
	var editable := on_learn.is_valid()
	var tree := c.talent_tree()
	var box := UiKit.vbox(10)
	var head := UiKit.hbox(12)
	head.add_child(UiKit.label(tree.get("name", "Talents"), 22, UiKit.ACCENT))
	head.add_child(UiKit.label("Points: %d unspent / %d total (1 per level from level 2)" % [c.talent_points_unspent(), c.talent_points_total()], 15,
		UiKit.GOOD if c.talent_points_unspent() > 0 else UiKit.MUTED))
	head.add_child(UiKit.spacer())
	if editable and on_reset.is_valid():
		head.add_child(UiKit.button("Reset talents (free)", on_reset))
	elif not editable:
		head.add_child(UiKit.label("View only during battle", 15, UiKit.WARN))
	box.add_child(head)

	var holder := MarginContainer.new()
	var lines := TreeLines.new()
	holder.add_child(lines)
	var tiers_box := UiKit.vbox(18)
	holder.add_child(tiers_box)
	box.add_child(holder)
	var tiers: Array = tree.get("tier_requirements", [0])
	for tier in tiers.size():
		var req := c.tier_requirement(tier)
		var unlocked := c.talent_points_spent() >= req
		var ribbon := UiKit.hbox(8)
		ribbon.add_child(UiKit.label("Tier %s" % ["I", "II", "III", "IV"][mini(tier, 3)], 18, UiKit.TEXT if unlocked else UiKit.MUTED))
		ribbon.add_child(UiKit.label("unlocked" if unlocked else "requires %d points spent" % req, 14, UiKit.GOOD if unlocked else UiKit.MUTED))
		tiers_box.add_child(ribbon)
		var row := UiKit.hbox(16)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		tiers_box.add_child(row)
		for node in tree.get("nodes", []):
			if int(node.get("tier", 0)) != tier:
				continue
			var card := _talent_card(c, node, on_learn)
			row.add_child(card)
			lines.cards[node["id"]] = card
			for r in node.get("requires", []):
				lines.links.append([r, node["id"]])
	tiers_box.sort_children.connect(lines.queue_redraw)

	box.add_child(spec_panel(c, on_pick))
	return box


## The specialisation: before it is chosen, what the three on offer are; after, the mastery, the spec's skills and the
## three pick-one-of-three rows. Pass `on_pick(row_level, option_id)` to make the rows clickable.
static func spec_panel(c: CharacterData, on_pick: Callable = Callable()) -> Control:
	var db := GameDB.get_db()
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 12)
	var v := UiKit.vbox(8)
	p.add_child(v)
	if c.is_wanderer():
		v.add_child(UiKit.wrap_label("Specialisations come after you choose a class: a second piece of kit, three to choose from.", 14, UiKit.TEXT))
		return p
	var sp := c.spec_def()
	if sp.is_empty():
		var head := UiKit.label("Specialisation: not chosen yet", 20, UiKit.ACCENT)
		head.add_theme_font_override("font", UiKit.font("title"))
		v.add_child(head)
		v.add_child(UiKit.wrap_label("After Two-Knife Jörg, Prior Benedikt has a second piece of kit for you in the Abbey armoury. "
			+ "Each brings a signature skill at once, two more skills as you grow, a mastery, and a pick-one-of-three row at levels 6, 8 and 10:", 14, UiKit.TEXT))
		for other in db.specs_for(c.class_id):
			var sig := db.get_skill(other["skills"][0]["id"])
			var row := UiKit.hbox(10)
			row.add_child(SkillIcon.new(other["skills"][0]["id"], 36))
			var t := UiKit.vbox(0)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.add_child(UiKit.label("%s  (%s)" % [other["name"], String(other["trait"]).capitalize()], 16, UiKit.ACCENT))
			t.add_child(UiKit.wrap_label("%s Signature: %s." % [other["desc"], sig.get("name", "")], 13, UiKit.TEXT))
			row.add_child(t)
			v.add_child(row)
		return p
	var head := UiKit.hbox(10)
	var title := UiKit.label("%s" % sp["name"], 22, UiKit.ACCENT)
	title.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(title)
	head.add_child(UiKit.label("%s  ·  %s" % [sp.get("de", ""), String(sp["trait"]).capitalize()], 15, UiKit.MUTED))
	v.add_child(head)
	v.add_child(UiKit.wrap_label(sp.get("desc", ""), 14, UiKit.TEXT))
	var ms: Dictionary = sp.get("mastery", {})
	var mrow := UiKit.hbox(8)
	mrow.add_child(UiKit.label("Mastery: %s" % ms.get("name", ""), 16, UiKit.GOOD))
	var mt := UiKit.wrap_label(c.mastery_text() + "  (grows with level)", 14, UiKit.TEXT)
	mt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mrow.add_child(mt)
	v.add_child(mrow)
	var skills := UiKit.hbox(14)
	for e in sp.get("skills", []):
		var known := c.known_skills().has(e["id"])
		var cell := UiKit.hbox(6)
		var icon := SkillIcon.new(e["id"], 36)
		icon.dim = not known
		cell.add_child(icon)
		cell.add_child(UiKit.label("%s\n%s" % [Deutsch.weave(c, db.get_skill(e["id"]).get("name", ""), false), "known" if known else "level %d" % int(e["level"])], 13,
			UiKit.TEXT if known else UiKit.MUTED))
		cell.tooltip_text = db.get_skill(e["id"]).get("desc", "")
		skills.add_child(cell)
	v.add_child(skills)
	for r in c.spec_rows():
		var rl := UiKit.label("Level %d: pick one%s" % [int(r["level"]), "" if r["open"] else " (opens at level %d)" % int(r["level"])], 15,
			UiKit.TEXT if r["open"] else UiKit.MUTED)
		v.add_child(rl)
		var row := UiKit.hbox(10)
		for o in r["options"]:
			row.add_child(_spec_option_card(c, r, o, on_pick))
		v.add_child(row)
	if on_pick.is_valid():
		v.add_child(UiKit.label("Row picks are free, and you can change them whenever you are out of a fight.", 12, UiKit.MUTED))
	return p


static func _spec_option_card(c: CharacterData, r: Dictionary, o: Dictionary, on_pick: Callable) -> Control:
	var chosen: bool = r["picked"] == o["id"]
	var card := UiKit.panel(Color("#f7eedb") if chosen else UiKit.PANEL, 8)
	card.custom_minimum_size = Vector2(230, 0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UiKit.hbox(8)
	card.add_child(h)
	var icon := SkillIcon.new(o.get("skill", ""), 34)
	if o.get("skill", "") == "":
		icon.glyph_override = TalentTreeView.glyph_for(o)
	icon.dim = not chosen
	h.add_child(icon)
	var t := UiKit.vbox(2)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(UiKit.label(o["name"] + ("  ✓" if chosen else ""), 15, UiKit.ACCENT if chosen else UiKit.TEXT))
	t.add_child(UiKit.wrap_label(o.get("desc", ""), 12, UiKit.TEXT if r["open"] else UiKit.MUTED))
	if on_pick.is_valid() and r["open"] and not chosen:
		var btn := UiKit.button("Choose", on_pick.bind(int(r["level"]), o["id"]))
		t.add_child(btn)
	h.add_child(t)
	return card


static func _talent_card(c: CharacterData, node: Dictionary, on_learn: Callable) -> Control:
	var rank := c.talent_rank(node["id"])
	var max_rank := int(node.get("max_rank", 1))
	var card := UiKit.panel(Color("#f7eedb") if rank > 0 else UiKit.PANEL_LIGHT, 10)
	card.custom_minimum_size = Vector2(240, 140)
	var v := UiKit.vbox(3)
	card.add_child(v)
	var top := UiKit.hbox(6)
	top.add_child(UiKit.label(node["name"], 17, UiKit.ACCENT if rank > 0 else UiKit.TEXT))
	top.add_child(UiKit.spacer())
	var pips := ""
	for i in max_rank:
		pips += "◆" if i < rank else "◇"
	top.add_child(UiKit.label(pips, 15, UiKit.GOOD if rank == max_rank else UiKit.ACCENT))
	v.add_child(top)
	var desc := UiKit.wrap_label(node.get("desc", ""), 14, UiKit.TEXT)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(desc)
	var reqs: Array = node.get("requires", [])
	if not reqs.is_empty():
		v.add_child(UiKit.label("Requires: " + ", ".join(reqs.map(func(r): return c.talent_node(r).get("name", r))), 12, UiKit.MUTED))
	if on_learn.is_valid():
		var check := c.can_learn_talent(node["id"])
		var btn := UiKit.button("Learn" if rank == 0 else "Rank up", on_learn.bind(node["id"]))
		btn.disabled = not check["ok"]
		btn.tooltip_text = check["reason"]
		v.add_child(btn)
	else:
		v.add_child(UiKit.label("Rank %d / %d" % [rank, max_rank], 13, UiKit.MUTED))
	return card


class TreeLines:
	extends Control
	## Draws ink links between talent cards (from a requirement to the talent that needs it).
	var cards: Dictionary = {}
	var links: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var origin := get_global_rect().position
		for l in links:
			var a: Control = cards.get(l[0])
			var b: Control = cards.get(l[1])
			if a == null or b == null:
				continue
			var ra := a.get_global_rect()
			var rb := b.get_global_rect()
			var p0 := Vector2(ra.get_center().x, ra.end.y) - origin
			var p1 := Vector2(rb.get_center().x, rb.position.y) - origin
			var mid := (p0.y + p1.y) / 2.0
			var pts := PackedVector2Array([p0, Vector2(p0.x, mid), Vector2(p1.x, mid), p1])
			draw_polyline(pts, Color("#5a4530"), 3.0, true)
			draw_colored_polygon(PackedVector2Array([p1, p1 + Vector2(-6, -9), p1 + Vector2(6, -9)]), Color("#5a4530"))
