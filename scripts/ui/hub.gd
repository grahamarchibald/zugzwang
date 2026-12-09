extends Control
## Camp / hub between battles: Story (quest log), Patrols, Character, Talents, Equipment, Abilities.

var _tabs: TabContainer
var _header: HBoxContainer
var _xp_bar: ProgressBar
var c: CharacterData


func _ready() -> void:
	c = Game.character
	if c == null:
		Game.goto_menu()
		return
	theme = UiKit.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiKit.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var root := UiKit.vbox(12)
	margin.add_child(root)
	_header = UiKit.hbox(16)
	root.add_child(_header)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	for tab_name in ["Story", "Patrols", "Character", "Talents", "Equipment", "Abilities"]:
		var scroll := ScrollContainer.new()
		scroll.name = tab_name
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_tabs.add_child(scroll)
	refresh()


func refresh() -> void:
	_build_header()
	_fill_tab("Story", _build_story())
	_fill_tab("Patrols", _build_patrols())
	_fill_tab("Character", _build_character())
	_fill_tab("Talents", _build_talents())
	_fill_tab("Equipment", _build_equipment())
	_fill_tab("Abilities", _build_abilities())
	var stat_pts := c.stat_points_unspent()
	var tal_pts := c.talent_points_unspent()
	_tabs.set_tab_title(2, "Character (%d)" % stat_pts if stat_pts > 0 else "Character")
	_tabs.set_tab_title(3, "Talents (%d)" % tal_pts if tal_pts > 0 else "Talents")
	Game.save()


func _fill_tab(tab_name: String, content: Control) -> void:
	var scroll: ScrollContainer = _tabs.get_node(tab_name)
	for child in scroll.get_children():
		child.queue_free()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)


func _build_header() -> void:
	for child in _header.get_children():
		child.queue_free()
	var cd := c.class_def()
	var title := UiKit.label("%s — Level %d %s" % [c.char_name, c.level, cd["name"]], 22, Color(cd["color"]))
	_header.add_child(title)
	_xp_bar = UiKit.bar(Color("#7a5cc4"), 20)
	_xp_bar.custom_minimum_size.x = 320
	_xp_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if c.level >= CharacterData.MAX_LEVEL:
		UiKit.set_bar(_xp_bar, 1, 1, "Max level (V1 cap %d)" % CharacterData.MAX_LEVEL)
	else:
		UiKit.set_bar(_xp_bar, c.xp, c.xp_to_next(), "XP %d / %d" % [c.xp, c.xp_to_next()])
	_header.add_child(_xp_bar)
	_header.add_child(UiKit.label("Credits: %d" % c.credits, 16, UiKit.ACCENT))
	_header.add_child(UiKit.label("Potions: %d" % int(c.inventory.get("health_potion", 0)), 16, UiKit.GOOD))
	_header.add_child(UiKit.spacer())
	_header.add_child(UiKit.button("Save & Main Menu", _on_save_and_menu))


# --------------------------------------------------------------------------- button handlers

func _on_save_and_menu() -> void:
	Game.save()
	Game.goto_menu()


func _on_allocate(stat: String) -> void:
	c.allocate_stat(stat)
	refresh()


func _on_reset_stats() -> void:
	c.reset_stats()
	refresh()


func _on_reset_talents() -> void:
	c.reset_talents()
	refresh()


func _on_learn(node_id: String) -> void:
	c.learn_talent(node_id)
	refresh()


func _on_unequip(slot: String) -> void:
	c.unequip(slot)
	refresh()


func _on_equip(item_id: String) -> void:
	c.equip(item_id)
	refresh()


# --------------------------------------------------------------------------- Story (quest log)

const STATUS_LABELS := {"available": ["NEW", UiKit.ACCENT], "in_progress": ["IN PROGRESS", UiKit.WARN],
	"done": ["DONE", UiKit.GOOD], "locked": ["LOCKED", UiKit.MUTED]}


func _build_story() -> Control:
	var db := GameDB.get_db()
	var box := UiKit.vbox(8)
	for chapter in db.story.get("chapters", []):
		box.add_child(UiKit.label(chapter["name"], 22, UiKit.ACCENT))
		for zone in chapter.get("zones", []):
			var statuses: Array = zone["quests"].map(func(q): return c.quest_status(q["id"]))
			var zone_open: bool = statuses.any(func(st): return st != "locked")
			var zp := UiKit.panel(UiKit.PANEL_LIGHT if zone_open else UiKit.PANEL, 12)
			var zv := UiKit.vbox(6)
			zp.add_child(zv)
			var zh := UiKit.hbox(10)
			zh.add_child(UiKit.label(zone["name"], 20, UiKit.TEXT if zone_open else UiKit.MUTED))
			zh.add_child(UiKit.label("Levels %s" % zone.get("levels", ""), 14, UiKit.MUTED))
			zv.add_child(zh)
			if not zone_open:
				zv.add_child(UiKit.wrap_label("Locked: continue the story to travel here.", 13))
				box.add_child(zp)
				continue
			zv.add_child(UiKit.wrap_label(zone.get("description", ""), 13))
			for q in zone["quests"]:
				zv.add_child(_quest_row(q))
			box.add_child(zp)
	return box


func _quest_row(q: Dictionary) -> Control:
	var db := GameDB.get_db()
	var status := c.quest_status(q["id"])
	var row := UiKit.hbox(12)
	var tag: Array = STATUS_LABELS[status]
	var tag_l := UiKit.label(tag[0], 12, tag[1])
	tag_l.custom_minimum_size.x = 92
	row.add_child(tag_l)
	var v := UiKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title: String = q["name"]
	if q.has("branch"):
		title += "  (Branch %s)" % q["branch"]
	if q.get("optional", false):
		title += "  (Optional)"
	v.add_child(UiKit.label(title, 17, UiKit.TEXT if status != "locked" else UiKit.MUTED))
	var giver: String = db.get_speaker(q.get("giver", "")).get("name", "")
	var meta := "Lv %d · %s" % [int(q.get("level", 1)), giver]
	if status == "locked":
		var reqs: Array = q.get("requires", []) + q.get("requires_any", [])
		meta += " · Requires: " + (" or " if q.has("requires_any") else ", ").join(reqs.map(func(r): return db.get_quest(r).get("name", r)))
	v.add_child(UiKit.label(meta, 12, UiKit.MUTED))
	if status != "locked":
		v.add_child(UiKit.wrap_label(q.get("summary", ""), 13, UiKit.TEXT))
	if status == "in_progress":
		v.add_child(UiKit.label("Next: " + _step_hint(c.current_step(q["id"])), 13, UiKit.WARN))
	row.add_child(v)
	if status in ["available", "in_progress"]:
		var btn := UiKit.button("Begin" if status == "available" else "Continue", Game.start_quest.bind(q["id"]), 110)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(btn)
	return row


func _step_hint(step: Dictionary) -> String:
	match step.get("type", ""):
		"battle":
			var e := GameDB.get_db().get_enemy(step["enemy"])
			return "fight %s (Lv %d)" % [e.get("name", "?"), int(step.get("level", e.get("level", 1)))]
		"choice":
			return "make a decision"
		"reward":
			return "claim your reward"
		_:
			return "talk"


# --------------------------------------------------------------------------- Patrols

func _build_patrols() -> Control:
	var db := GameDB.get_db()
	var box := UiKit.vbox(8)
	box.add_child(UiKit.wrap_label("Re-fight any foe you have beaten in the story, for XP, credits and loot. Your HP is restored after every battle; potions are not.", 14))
	var list := c.patrols()
	if list.is_empty():
		box.add_child(UiKit.label("No patrols yet. Win a story battle first.", 15, UiKit.MUTED))
	for p in list:
		var enemy := db.get_enemy(p["enemy"])
		var lvl := int(p["level"])
		var panel := UiKit.panel(UiKit.PANEL_LIGHT, 10)
		var row := UiKit.hbox(14)
		panel.add_child(row)
		var info := UiKit.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UiKit.label(p["zone"], 12, UiKit.MUTED))
		info.add_child(UiKit.label(enemy["name"], 18, UiKit.WARN if enemy.get("boss", false) else UiKit.TEXT))
		info.add_child(UiKit.wrap_label(enemy.get("description", ""), 13))
		row.add_child(info)
		var lvl_color := UiKit.GOOD if lvl < c.level else (UiKit.TEXT if lvl == c.level else (UiKit.WARN if lvl == c.level + 1 else UiKit.BAD))
		var meta := UiKit.vbox(2)
		meta.custom_minimum_size.x = 100
		meta.add_child(UiKit.label("Level %d" % lvl, 16, lvl_color))
		meta.add_child(UiKit.label("Won: %d" % int(c.victories.get(p["enemy"], 0)), 13, UiKit.MUTED))
		row.add_child(meta)
		var btn := UiKit.button("Fight", Game.start_battle.bind(p["enemy"], lvl, ""), 100)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(btn)
		box.add_child(panel)
	return box


# --------------------------------------------------------------------------- Character

func _build_character() -> Control:
	var s := c.final_stats()
	var cd := c.class_def()
	var cols := UiKit.hbox(20)
	var left := UiKit.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	left.add_child(UiKit.label("Attributes", 20, UiKit.ACCENT))
	left.add_child(UiKit.label("Unspent points: %d  (3 per level)" % c.stat_points_unspent(), 15,
		UiKit.GOOD if c.stat_points_unspent() > 0 else UiKit.MUTED))
	for stat in CharacterData.CORE_STATS:
		var row := UiKit.hbox(10)
		var name_l := UiKit.label(stat.capitalize(), 17)
		name_l.custom_minimum_size.x = 90
		row.add_child(name_l)
		var val := UiKit.label("%d" % int(s[stat]), 17, UiKit.ACCENT)
		val.custom_minimum_size.x = 44
		row.add_child(val)
		var plus := UiKit.button("+", _on_allocate.bind(stat), 36)
		plus.disabled = c.stat_points_unspent() <= 0
		row.add_child(plus)
		var alloc := int(c.stat_alloc.get(stat, 0))
		row.add_child(UiKit.label("(+%d)" % alloc if alloc > 0 else "", 13, UiKit.MUTED))
		var info := UiKit.wrap_label(UiKit.STAT_INFO[stat], 13)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		left.add_child(row)
	left.add_child(UiKit.button("Reset attribute points (free)", _on_reset_stats))
	left.add_child(UiKit.label("Class", 20, UiKit.ACCENT))
	left.add_child(UiKit.wrap_label(cd["description"], 14, UiKit.TEXT))

	var right := UiKit.vbox(6)
	right.custom_minimum_size.x = 380
	cols.add_child(right)
	right.add_child(UiKit.label("Combat stats", 20, UiKit.ACCENT))
	var armor_pct := 100.0 - 100.0 * 100.0 / (100.0 + float(s["armor"]))
	var ward_pct := 100.0 - 100.0 * 100.0 / (100.0 + float(s["ward"]))
	var res: Dictionary = cd["resource"]
	var lines := [
		["Max HP", "%d" % int(s["max_hp"])],
		[res["name"], "%d max, %s" % [int(s["resource_max"]), ("+%d/turn" % int(s["resource_regen"] + c.talent_mods().get("resource_regen", 0.0))) if res["type"] == "mana" else "builds in combat"]],
		["Weapon", "%d damage, scales with %s" % [int(s["weapon_damage"]), String(s["weapon_stat"]).capitalize()]],
		["Armor", "%d  (−%d%% physical)" % [int(s["armor"]), int(armor_pct)]],
		["Ward", "%d  (−%d%% holy/magic)" % [int(s["ward"]), int(ward_pct)]],
		["Crit bonus", "+%d%%  (base 5%% ± Focus difference)" % int(s["crit"] + c.talent_mods().get("crit", 0.0))],
		["Block bonus", "+%d%%  (base 5%% ± Finesse vs Might)" % int(s["block"] + c.talent_mods().get("block", 0.0))],
	]
	for line in lines:
		var row := UiKit.hbox(8)
		var k := UiKit.label(line[0], 15, UiKit.MUTED)
		k.custom_minimum_size.x = 110
		row.add_child(k)
		row.add_child(UiKit.label(line[1], 15))
		right.add_child(row)
	right.add_child(UiKit.label("Record", 20, UiKit.ACCENT))
	var total_wins := 0
	for k in c.victories.keys():
		total_wins += int(c.victories[k])
	right.add_child(UiKit.label("Victories: %d" % total_wins, 15))
	return cols


# --------------------------------------------------------------------------- Talents

func _build_talents() -> Control:
	var box := UiKit.vbox(12)
	var tree := c.talent_tree()
	var head := UiKit.hbox(12)
	head.add_child(UiKit.label(tree.get("name", "Talents"), 20, UiKit.ACCENT))
	head.add_child(UiKit.label("Points: %d unspent / %d total (1 per level from level 2)" % [c.talent_points_unspent(), c.talent_points_total()], 15,
		UiKit.GOOD if c.talent_points_unspent() > 0 else UiKit.MUTED))
	head.add_child(UiKit.spacer())
	head.add_child(UiKit.button("Reset talents (free)", _on_reset_talents))
	box.add_child(head)
	var tiers: Array = tree.get("tier_requirements", [0])
	for tier in tiers.size():
		var req := c.tier_requirement(tier)
		var unlocked := c.talent_points_spent() >= req
		box.add_child(UiKit.label("Tier %d — %s" % [tier + 1, "unlocked" if unlocked else "requires %d points spent" % req], 15,
			UiKit.TEXT if unlocked else UiKit.MUTED))
		var row := UiKit.hbox(10)
		box.add_child(row)
		for node in tree.get("nodes", []):
			if int(node.get("tier", 0)) != tier:
				continue
			row.add_child(_talent_card(node))
	var spec_note := UiKit.panel(UiKit.PANEL_LIGHT, 10)
	spec_note.add_child(UiKit.wrap_label("Specializations unlock at level 10 (coming in V2): choose one of three specs, each with its own signature ability, mastery and talent tree. See docs/ROADMAP.md.", 14, UiKit.TEXT))
	box.add_child(spec_note)
	return box


func _talent_card(node: Dictionary) -> Control:
	var rank := c.talent_rank(node["id"])
	var max_rank := int(node.get("max_rank", 1))
	var card := UiKit.panel(UiKit.PANEL_LIGHT if rank > 0 else UiKit.PANEL, 10)
	card.custom_minimum_size = Vector2(230, 150)
	var v := UiKit.vbox(4)
	card.add_child(v)
	v.add_child(UiKit.label(node["name"], 17, UiKit.ACCENT if rank > 0 else UiKit.TEXT))
	v.add_child(UiKit.label("Rank %d / %d" % [rank, max_rank], 13, UiKit.GOOD if rank == max_rank else UiKit.MUTED))
	var desc := UiKit.wrap_label(node.get("desc", ""), 13, UiKit.TEXT)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(desc)
	var reqs: Array = node.get("requires", [])
	if not reqs.is_empty():
		v.add_child(UiKit.label("Requires: " + ", ".join(reqs.map(func(r): return c.talent_node(r).get("name", r))), 12, UiKit.MUTED))
	var check := c.can_learn_talent(node["id"])
	var btn := UiKit.button("Learn" if rank == 0 else "Rank up", _on_learn.bind(node["id"]))
	btn.disabled = not check["ok"]
	btn.tooltip_text = check["reason"]
	v.add_child(btn)
	return card


# --------------------------------------------------------------------------- Equipment

func _build_equipment() -> Control:
	var db := GameDB.get_db()
	var cols := UiKit.hbox(20)
	var preview := UiKit.panel(Color("#1b1f33"), 8)
	preview.custom_minimum_size = Vector2(220, 300)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(200, 280)
	preview.add_child(holder)
	var doll := PaperDoll.new(c.doll_appearance())
	doll.position = Vector2(100, 262)
	doll.scale = Vector2(1.3, 1.3)
	holder.add_child(doll)
	cols.add_child(preview)
	var left := UiKit.vbox(8)
	left.custom_minimum_size.x = 440
	cols.add_child(left)
	left.add_child(UiKit.label("Equipped", 20, UiKit.ACCENT))
	for slot in CharacterData.SLOTS:
		var item := db.get_item(c.equipped.get(slot, ""))
		var p := UiKit.panel(UiKit.PANEL_LIGHT, 10)
		var row := UiKit.hbox(10)
		p.add_child(row)
		var v := UiKit.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UiKit.label(CharacterData.SLOT_NAMES[slot], 13, UiKit.MUTED))
		if item.is_empty():
			v.add_child(UiKit.label("— empty —", 16, UiKit.MUTED))
		else:
			v.add_child(UiKit.label(item["name"], 17, UiKit.rarity_color(item)))
			v.add_child(UiKit.wrap_label(UiKit.item_summary(item), 13, UiKit.TEXT))
		row.add_child(v)
		if not item.is_empty():
			row.add_child(UiKit.button("Unequip", _on_unequip.bind(slot)))
		left.add_child(p)

	var right := UiKit.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(UiKit.label("Bag", 20, UiKit.ACCENT))
	var any := false
	var ids: Array = c.inventory.keys()
	ids.sort()
	for item_id in ids:
		var item := db.get_item(item_id)
		if item.is_empty() or item.get("slot", "") == "consumable":
			continue
		any = true
		var p := UiKit.panel(UiKit.PANEL, 10)
		var row := UiKit.hbox(10)
		p.add_child(row)
		var v := UiKit.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var count := int(c.inventory[item_id])
		v.add_child(UiKit.label(item["name"] + (" x%d" % count if count > 1 else ""), 16, UiKit.rarity_color(item)))
		v.add_child(UiKit.wrap_label(UiKit.item_summary(item), 13, UiKit.TEXT))
		v.add_child(UiKit.label(UiKit.item_requirements(item), 12, UiKit.MUTED))
		row.add_child(v)
		var check := c.can_equip(item_id)
		var btn := UiKit.button("Equip", _on_equip.bind(item_id))
		btn.disabled = not check["ok"]
		btn.tooltip_text = check["reason"]
		row.add_child(btn)
		right.add_child(p)
	if not any:
		right.add_child(UiKit.wrap_label("Your bag is empty. Enemies drop gear when defeated.", 14))
	right.add_child(UiKit.label("Health Potions: %d  (max 2 per fight)" % int(c.inventory.get("health_potion", 0)), 15, UiKit.GOOD))
	return cols


# --------------------------------------------------------------------------- Abilities

func _build_abilities() -> Control:
	var db := GameDB.get_db()
	var cd := c.class_def()
	var res_name: String = cd["resource"]["name"]
	var ch_name: String = cd.get("charges", {}).get("name", "")
	var box := UiKit.vbox(6)
	box.add_child(UiKit.label("Abilities", 20, UiKit.ACCENT))
	for entry in c.skill_schedule():
		var skill := db.get_skill(entry["id"])
		var known := int(entry["level"]) <= c.level
		var p := UiKit.panel(UiKit.PANEL_LIGHT if known else UiKit.PANEL, 10)
		var row := UiKit.hbox(14)
		p.add_child(row)
		var lvl := UiKit.label("Lv %d" % int(entry["level"]), 15, UiKit.ACCENT if known else UiKit.MUTED)
		lvl.custom_minimum_size.x = 50
		row.add_child(lvl)
		var v := UiKit.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := UiKit.hbox(10)
		title.add_child(UiKit.label(skill["name"], 17, UiKit.TEXT if known else UiKit.MUTED))
		title.add_child(UiKit.label(UiKit.skill_cost_text(skill, res_name, ch_name), 13, UiKit.MUTED))
		v.add_child(title)
		v.add_child(UiKit.wrap_label(skill.get("desc", ""), 13, UiKit.TEXT if known else UiKit.MUTED))
		row.add_child(v)
		box.add_child(p)
	return box
