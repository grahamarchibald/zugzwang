class_name CharacterViews
extends RefCounted
## Shared builders for the Abilities list and the Talent tree. The hub uses them with callbacks (editable);
## the in-combat Spellbook uses them without callbacks (view only).


## Every class skill by unlock level, with an icon, cost and description. `fighter` (optional) adds live cooldowns.
static func abilities(c: CharacterData, fighter: Fighter = null) -> Control:
	var db := GameDB.get_db()
	var cd := c.class_def()
	var res_name: String = cd["resource"]["name"]
	var ch_name: String = cd.get("charges", c.spec_def().get("charges", {})).get("name", "")
	var box := UiKit.vbox(6)
	for entry in c.skill_schedule():
		var skill := db.get_skill(entry["id"])
		var known := int(entry["level"]) <= c.level
		if entry["id"] == cd.get("finisher", "") and not c.finisher_unlocked():
			known = false
		if entry.get("spec", false) or entry.has("talent") or entry.has("weapon"):
			known = c.known_skills().has(entry["id"])   # learned in the tree, granted by gear, or the spec signature / a row pick
		var p := UiKit.panel(UiKit.PANEL_LIGHT if known else UiKit.PANEL, 8)
		var row := UiKit.hbox(12)
		p.add_child(row)
		var icon := SkillIcon.new(entry["id"], 46)
		icon.dim = not known
		if fighter != null and known:
			icon.cooldown = fighter.cooldown_left(entry["id"])
		row.add_child(icon)
		var badge_txt := "Weapon" if entry.has("weapon") else ("Tree" if entry.has("talent") else "Lv %d" % int(entry["level"]))
		var lvl := UiKit.label(badge_txt, 15, UiKit.ACCENT if known else UiKit.MUTED)
		lvl.custom_minimum_size.x = 58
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
		elif entry.has("weapon"):
			var witem := db.get_item(String(entry["weapon"]))
			title.add_child(UiKit.label("From %s" % witem.get("name", "weapon"), 14, UiKit.rarity_color(witem)))
		if not known and entry.has("talent"):
			var tn := c.talent_node(entry["talent"])
			var tier := int(tn.get("tier", 0))
			title.add_child(UiKit.label("(talent tree, tier %s)" % ["I", "II", "III"][mini(tier, 2)], 14, UiKit.WARN))
		elif not known and entry.get("spec", false):
			title.add_child(UiKit.label("(a level %d row choice)" % int(entry["level"]), 14, UiKit.WARN))
		elif not known:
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
		var known := c.known_procs().any(func(k): return k["id"] == pr["id"])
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
		if not known and int(pr.get("level", 1)) > c.level:
			title.add_child(UiKit.label("(unlocks at level %d)" % int(pr.get("level", 1)), 14, UiKit.WARN))
		elif not known:
			title.add_child(UiKit.label("(needs %s from the tree)" % " or ".join(skills.map(func(sid): return db.get_skill(sid).get("name", sid))),
				14, UiKit.WARN))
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


## Three saved build slots (Save, Load, Rename, Clear) with an inline feedback/refusal banner.
static func saved_builds(c: CharacterData, editable: bool = true, on_changed: Callable = Callable(),
		state: Dictionary = {}, context: Dictionary = {}) -> Control:
	var ctx := context.duplicate()
	if not editable and not ctx.has("in_battle"):
		ctx["in_battle"] = true
	var wrap := UiKit.panel(UiKit.PANEL_LIGHT, 10)
	wrap.name = "SavedBuilds"
	var outer := UiKit.vbox(6)
	wrap.add_child(outer)

	var top := UiKit.hbox(10)
	var heading := UiKit.label("Saved Builds", 19, UiKit.ACCENT)
	heading.add_theme_font_override("font", UiKit.font("title"))
	top.add_child(heading)
	top.add_child(UiKit.label("Save up to three loadouts (talents, row choices, attributes and gear). Loading a saved build out of combat is free.",
		13, UiKit.MUTED))
	outer.add_child(top)

	var notice := PanelContainer.new()
	notice.name = "BuildNotice"
	var notice_lbl := UiKit.wrap_label("", 13, UiKit.TEXT)
	notice_lbl.name = "BuildNoticeLabel"
	notice.add_child(notice_lbl)
	outer.add_child(notice)
	var apply_notice := func() -> void:
		var msg := String(state.get("msg", ""))
		notice.visible = msg != ""
		if msg == "":
			return
		var kind := String(state.get("kind", "ok"))
		var col: Color = UiKit.BAD if kind == "bad" else (UiKit.WARN if kind == "warn" else UiKit.GOOD)
		var bg: Color = Color("#f7dfd8") if kind == "bad" else (Color("#f7ecd2") if kind == "warn" else Color("#e4efd9"))
		notice.add_theme_stylebox_override("panel", UiKit._box(bg, col, 4, 8, 2))
		notice_lbl.text = msg
		notice_lbl.add_theme_color_override("font_color", col)
		if kind == "bad":
			notice_lbl.add_theme_font_override("font", UiKit.font("bold"))
		else:
			notice_lbl.add_theme_font_override("font", UiKit.font("body"))
	apply_notice.call()

	var cards := UiKit.hbox(10)
	outer.add_child(cards)
	for i: int in CharacterData.BUILD_SLOTS:
		var b := c.build_slot(i)
		var filled := not b.is_empty()
		var card := UiKit.panel(Color("#f7eedb") if filled else UiKit.PANEL, 8)
		card.name = "BuildSlot%d" % (i + 1)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv := UiKit.vbox(5)
		card.add_child(cv)

		var name_row := UiKit.hbox(6)
		var slot_lbl := UiKit.label("Slot %d" % (i + 1), 13, UiKit.ACCENT if filled else UiKit.MUTED)
		slot_lbl.add_theme_font_override("font", UiKit.font("bold"))
		name_row.add_child(slot_lbl)
		var name_edit := LineEdit.new()
		name_edit.name = "BuildName%d" % (i + 1)
		name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_edit.max_length = 28
		name_edit.placeholder_text = c.default_build_name(i)
		name_edit.text = String(b.get("name", "")) if filled else ""
		name_edit.editable = editable
		name_row.add_child(name_edit)
		cv.add_child(name_row)

		var summary_txt := c.describe_build(i) if filled else "Empty — saves talents, row picks, attributes and worn gear."
		var summary_lbl := UiKit.wrap_label(summary_txt, 12, UiKit.TEXT if filled else UiKit.MUTED)
		summary_lbl.custom_minimum_size.y = 32
		cv.add_child(summary_lbl)

		var btns := UiKit.hbox(6)
		cv.add_child(btns)
		if filled:
			var b_name := String(b.get("name", "Build %d" % (i + 1)))
			var load_btn := UiKit.button("Load", func() -> void:
				var res := c.load_build(i, ctx)
				if bool(res["ok"]):
					var missing: Array = res.get("missing_gear", [])
					if missing.is_empty():
						state["msg"] = "Loaded '%s'." % b_name
						state["kind"] = "ok"
					else:
						state["msg"] = "Loaded '%s'. Missing or unusable gear (kept current): %s." % [b_name, ", ".join(missing)]
						state["kind"] = "warn"
					if on_changed.is_valid():
						on_changed.call()
					else:
						apply_notice.call()
				else:
					state["msg"] = "Cannot load '%s': %s" % [b_name, String(res["reason"])]
					state["kind"] = "bad"
					apply_notice.call()
					if on_changed.is_valid():
						on_changed.call(), 72)
			load_btn.name = "LoadBuild%d" % (i + 1)
			btns.add_child(load_btn)

			var save_btn := UiKit.button("Save", func() -> void:
				if c.save_build(i, name_edit.text):
					state["msg"] = "Saved '%s' in slot %d." % [String(c.build_slot(i).get("name", "")), i + 1]
					state["kind"] = "ok"
					if on_changed.is_valid():
						on_changed.call(), 68)
			save_btn.name = "SaveBuild%d" % (i + 1)
			save_btn.disabled = not editable
			btns.add_child(save_btn)

			var do_rename := func(_submitted: String = "") -> void:
				if not editable:
					return
				if c.rename_build(i, name_edit.text):
					state["msg"] = "Renamed slot %d to '%s'." % [i + 1, String(c.build_slot(i).get("name", ""))]
					state["kind"] = "ok"
					if on_changed.is_valid():
						on_changed.call()
			name_edit.text_submitted.connect(do_rename)
			var ren_btn := UiKit.button("Rename", func() -> void: do_rename.call(""), 80)
			ren_btn.name = "RenameBuild%d" % (i + 1)
			ren_btn.disabled = not editable
			btns.add_child(ren_btn)

			var clr_btn := UiKit.button("Clear", func() -> void:
				if c.clear_build(i):
					state["msg"] = "Cleared slot %d." % (i + 1)
					state["kind"] = "ok"
					if on_changed.is_valid():
						on_changed.call(), 68)
			clr_btn.name = "ClearBuild%d" % (i + 1)
			clr_btn.disabled = not editable
			btns.add_child(clr_btn)
		else:
			var save_empty := UiKit.button("Save build", func() -> void:
				if c.save_build(i, name_edit.text):
					state["msg"] = "Saved '%s' in slot %d." % [String(c.build_slot(i).get("name", "")), i + 1]
					state["kind"] = "ok"
					if on_changed.is_valid():
						on_changed.call(), 110)
			save_empty.name = "SaveBuild%d" % (i + 1)
			save_empty.disabled = not editable
			btns.add_child(save_empty)
		cards.add_child(card)
	return wrap


## The class talent tree in three themed columns (each a way to play the class), tier by tier. Every node says what
## it does, when it is worth taking and what each rank adds, and the header says which way the points lean.
## Pass `on_learn` / `on_reset` to make it editable; leave them out for a read-only view.
static func talents(c: CharacterData, on_learn: Callable = Callable(), on_reset: Callable = Callable(),
		on_pick: Callable = Callable(), on_build_changed: Callable = Callable(), build_state: Dictionary = {},
		load_context: Dictionary = {}) -> Control:
	var editable := on_learn.is_valid()
	var tree := c.talent_tree()
	var box := UiKit.vbox(10)
	var head := UiKit.hbox(12)
	head.add_child(UiKit.label(tree.get("name", "Talents"), 22, UiKit.ACCENT))
	head.add_child(UiKit.label("Points: %d unspent / %d total (1 on choosing a class, then 1 per level from 5)" % [c.talent_points_unspent(), c.talent_points_total()], 15,
		UiKit.GOOD if c.talent_points_unspent() > 0 else UiKit.MUTED))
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
	var who := c.identity()
	box.add_child(UiKit.wrap_label(("Your path so far: %s.  " % who if who != "" else "") +
		"Click a talent to read it. A tier opens once you hold one in the tier above. IV: a keystone at 10; V opens at 11; "
		+ "VI: a capstone at 15 (one of each).", 14, UiKit.TEXT))
	box.add_child(talent_board(c, on_learn))
	box.add_child(spec_panel(c, on_pick))
	box.add_child(saved_builds(c, editable, on_build_changed, build_state, load_context))
	return box


## The talent picked on the hero screen's tree; kept across the screen's rebuilds (learning rebuilds it).
static var talent_pick := ""


## The class tree as icon nodes, WoW-style: three theme columns of icons with rank badges and gold links (left), and the
## picked talent's full card with its Learn button (right). Click an icon to pick it.
static func talent_board(c: CharacterData, on_learn: Callable = Callable()) -> Control:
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
	var row := UiKit.hbox(14)
	var tree := TalentTreeView.new(c, on_learn.is_valid())
	tree.select_mode = true
	tree.picked = talent_pick
	tree.node_size = 44.0   # 0.67: six rows (V opens at 11, VI holds the capstones) fit the hero screen and the spellbook
	tree.row_gap = 18.0
	tree.top = 54.0
	tree.custom_minimum_size = Vector2(640, 54 + 6 * 62)
	tree.size_flags_vertical = Control.SIZE_SHRINK_BEGIN   # keep the rows tight even when the side card is taller
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tree)
	var side := UiKit.vbox(8)
	side.custom_minimum_size = Vector2(400, 0)
	row.add_child(side)
	var fill := func() -> void:
		for ch in side.get_children():
			ch.queue_free()
		var node := c.talent_node(talent_pick)
		if node.is_empty():
			return
		var theme_name := ""
		for t: Dictionary in c.talent_tree().get("themes", []):
			if t["id"] == node.get("theme", ""):
				theme_name = String(t["name"])
		side.add_child(UiKit.label("%s  ·  tier %s" % [theme_name, ["I", "II", "III", "IV"][mini(int(node.get("tier", 0)), 3)]], 14, UiKit.MUTED))
		side.add_child(_talent_card(c, node, on_learn))
		if on_learn.is_valid():
			var check := c.can_learn_talent(node["id"])
			if not check["ok"] and c.talent_rank(node["id"]) < int(node.get("max_rank", 1)):
				side.add_child(UiKit.wrap_label(String(check["reason"]), 13, UiKit.WARN))
	tree.selected.connect(func(id: String) -> void:
		talent_pick = id
		fill.call())
	fill.call()
	return row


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
## three pick-one-of-three rows. Pass `on_pick(row_level, option_id)` to make the rows clickable.
static func spec_panel(c: CharacterData, on_pick: Callable = Callable()) -> Control:
	var db := GameDB.get_db()
	var p := UiKit.panel(UiKit.PANEL_LIGHT, 12)
	var v := UiKit.vbox(8)
	p.add_child(v)
	if c.is_wanderer():
		v.add_child(UiKit.wrap_label("Specialisations come after you choose a class: a second piece of kit, three to choose from (the Hunter comes with a bow or a blade).", 14, UiKit.TEXT))
		return p
	var sp := c.spec_def()
	if sp.is_empty():
		var head := UiKit.label("Specialisation: not chosen yet", 20, UiKit.ACCENT)
		head.add_theme_font_override("font", UiKit.font("title"))
		v.add_child(head)
		v.add_child(UiKit.wrap_label("After Two-Knife Jörg, Prior Benedikt has a second piece of kit for you in the Abbey armoury. "
			+ "Each brings a signature skill at once, a mastery, and a pick-one-of-three row at levels 6, 8 and 10 (a second skill is one of "
			+ "the choices at 8, the capstone one of the choices at 10):", 14, UiKit.TEXT))
		for other in db.specs_for(c.class_id):
			var sig := db.get_skill(other["skills"][0]["id"])
			var row := UiKit.hbox(10)
			row.add_child(SkillIcon.new(other["skills"][0]["id"], 36))
			var t := UiKit.vbox(0)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.add_child(UiKit.label("%s  (%s)" % [other["name"], CharacterData.stat_name(String(other["trait"]))], 16, UiKit.ACCENT))
			t.add_child(UiKit.wrap_label("%s Signature: %s." % [other["desc"], sig.get("name", "")], 13, UiKit.TEXT))
			row.add_child(t)
			v.add_child(row)
		return p
	var head := UiKit.hbox(10)
	var title := UiKit.label("%s" % sp["name"], 22, UiKit.ACCENT)
	title.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(title)
	head.add_child(UiKit.label("%s  ·  %s" % [sp.get("de", ""), CharacterData.stat_name(String(sp["trait"]))], 15, UiKit.MUTED))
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
	var ability: bool = node.get("skill", "") != ""
	var card := UiKit.panel(Color("#f7eedb") if rank > 0 else UiKit.PANEL, 8)
	var v := UiKit.vbox(3)
	card.add_child(v)
	var top := UiKit.hbox(8)
	var icon := SkillIcon.new(String(node.get("skill", "")), 38)
	if not ability:
		icon.glyph_override = TalentTreeView.glyph_for(node)
	icon.dim = rank == 0
	top.add_child(icon)
	var names := UiKit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UiKit.label(String(node["name"]), 16, UiKit.ACCENT if rank > 0 else UiKit.TEXT))
	names.add_child(UiKit.label("Ability" if ability else "Passive", 12, UiKit.WARN if ability else UiKit.MUTED))
	top.add_child(names)
	var pips := ""
	for i in max_rank:
		pips += "◆" if i < rank else "◇"
	top.add_child(UiKit.label(pips, 15, UiKit.GOOD if rank == max_rank else UiKit.ACCENT))
	v.add_child(top)
	var desc := String(node.get("desc", ""))
	if ability:
		var terms := skill_terms(c, node["skill"])
		if String(node.get("desc", "")).to_lower().contains("not use your turn"):   # said once is enough
			terms = terms.replace(", does not use your turn", "").replace("does not use your turn", "")
		if terms != "":
			desc += "  (%s)" % terms
	v.add_child(UiKit.wrap_label(desc, 13, UiKit.TEXT))
	v.add_child(UiKit.wrap_label("Why: " + String(node.get("why", "")), 12, UiKit.MUTED))
	var ranks: Array = node.get("ranks", [])
	for i in range(1 if ability else 0, ranks.size()):
		if not ability and max_rank == 1:
			break
		v.add_child(UiKit.wrap_label("%s Rank %d: %s" % ["✓" if i < rank else "·", i + 1, ranks[i]["text"]], 12,
			UiKit.GOOD if i < rank else UiKit.MUTED))
	var reqs: Array = node.get("requires", [])
	if not reqs.is_empty():
		v.add_child(UiKit.label("Requires: " + ", ".join(reqs.map(func(r): return c.talent_node(r).get("name", r))), 12, UiKit.MUTED))
	if on_learn.is_valid() and rank < max_rank:
		var check := c.can_learn_talent(node["id"])
		var btn := UiKit.button("Learn" if rank == 0 else "Rank %d" % (rank + 1),
			on_learn.bind(node["id"]))
		btn.disabled = not check["ok"]
		btn.tooltip_text = check["reason"]
		v.add_child(btn)
	return card
