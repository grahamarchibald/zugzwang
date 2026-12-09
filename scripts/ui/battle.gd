extends Control
## Battle screen: plays back BattleEngine events with simple animations and collects player input.

signal action_chosen(skill_id: String)

const EVENT_DELAY := {
	"damage": 0.32, "heal": 0.32, "status_applied": 0.18, "skip": 0.6, "cast_start": 0.8,
	"interrupted": 0.6, "phase": 1.4, "defeated": 0.8, "immune": 0.35, "momentum_full": 0.3, "charges": 0.12,
	"resource": 0.12, "round_start": 0.15,
}

var engine: BattleEngine
var player: Fighter
var enemy: Fighter
var enemy_id: String
var speed := 1.0

var _arena: Control
var _sprites: Dictionary = {}   # fighter id -> FighterSprite
var _panels: Dictionary = {}    # fighter id -> {root, name, hp, res, charges, momentum, status}
var _log: RichTextLabel
var _actions: GridContainer
var _info: RichTextLabel
var _round_label: Label
var _overlay: Control
var _buttons: Array = []
var _waiting_input := false
var _speed_btn: Button


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	enemy_id = Game.current_enemy_id
	if Game.character == null or enemy_id == "":
		Game.goto_menu()
		return
	player = Game.character.to_fighter(0, "p1")
	enemy = Fighter.from_enemy(GameDB.get_db().get_enemy(enemy_id), 1, "e1")
	engine = BattleEngine.new([player, enemy], Game.rng.randi())
	_build_ui()
	_run_battle.call_deferred()


# --------------------------------------------------------------------------- layout

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = UiKit.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var root := UiKit.vbox(10)
	margin.add_child(root)

	# Top: fighter panels.
	var top := UiKit.hbox(12)
	root.add_child(top)
	top.add_child(_make_panel(player))
	_round_label = UiKit.label("", 18, UiKit.MUTED)
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_round_label)
	top.add_child(_make_panel(enemy))

	# Middle: arena + log.
	var mid := UiKit.hbox(12)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(mid)
	_arena = Control.new()
	_arena.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_arena.clip_contents = true
	mid.add_child(_arena)
	var sky := ColorRect.new()
	sky.color = Color("#1b1f33")
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arena.add_child(sky)
	var ground := ColorRect.new()
	ground.color = Color("#2b2a24")
	ground.anchor_top = 0.78
	ground.anchor_right = 1.0
	ground.anchor_bottom = 1.0
	_arena.add_child(ground)
	for f in [player, enemy]:
		var sp := FighterSprite.new()
		sp.body_color = f.color
		sp.shape = f.shape if not f.is_player else "humanoid"
		sp.class_id = f.class_id
		sp.is_boss = f.is_boss
		sp.scale.x = 1 if f.team == 0 else -1
		_arena.add_child(sp)
		_sprites[f.id] = sp
	_arena.resized.connect(_place_sprites)

	var log_panel := UiKit.panel(UiKit.PANEL, 8)
	log_panel.custom_minimum_size.x = 380
	mid.add_child(log_panel)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", 14)
	_log.add_theme_font_size_override("bold_font_size", 14)
	log_panel.add_child(_log)

	# Bottom: actions + info.
	var bottom := UiKit.panel(UiKit.PANEL, 10)
	root.add_child(bottom)
	var bv := UiKit.vbox(8)
	bottom.add_child(bv)
	_actions = GridContainer.new()
	_actions.columns = 6
	_actions.add_theme_constant_override("h_separation", 8)
	_actions.add_theme_constant_override("v_separation", 8)
	bv.add_child(_actions)
	var info_row := UiKit.hbox(10)
	bv.add_child(info_row)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.add_theme_font_size_override("normal_font_size", 14)
	info_row.add_child(_info)
	_speed_btn = UiKit.button("Speed: 1x", _cycle_speed, 110)
	info_row.add_child(_speed_btn)
	info_row.add_child(UiKit.button("Flee", _flee, 90))
	_build_action_buttons()
	_update_all()


func _cycle_speed() -> void:
	speed = 2.0 if speed == 1.0 else (4.0 if speed == 2.0 else 1.0)
	_speed_btn.text = "Speed: %dx" % int(speed)


func _make_panel(f: Fighter) -> Control:
	var p := UiKit.panel(UiKit.PANEL, 10)
	p.custom_minimum_size.x = 400
	var v := UiKit.vbox(4)
	p.add_child(v)
	var name_text := "%s  ·  Lv %d %s" % [f.display_name, f.level,
		GameDB.get_db().get_class_def(f.class_id).get("name", "") if f.is_player else ("BOSS" if f.is_boss else "")]
	var name_col := f.color.lightened(0.3) if f.is_player else (UiKit.WARN if f.is_boss else UiKit.TEXT)
	var name_l := UiKit.label(name_text, 18, name_col)
	v.add_child(name_l)
	var hp := UiKit.bar(UiKit.HP_COLOR, 22)
	v.add_child(hp)
	var res := UiKit.bar(UiKit.RESOURCE_COLORS.get(f.resource_type, UiKit.MUTED), 14)
	v.add_child(res)
	var momentum: ProgressBar = null
	if f.uses_momentum:
		momentum = UiKit.bar(UiKit.MOMENTUM_COLOR, 16)
		v.add_child(momentum)
	var charges := UiKit.label("", 15, UiKit.ACCENT)
	charges.visible = f.charges_max > 0
	v.add_child(charges)
	var status := RichTextLabel.new()
	status.bbcode_enabled = true
	status.fit_content = true
	status.custom_minimum_size.y = 22
	status.add_theme_font_size_override("normal_font_size", 13)
	v.add_child(status)
	_panels[f.id] = {"root": p, "hp": hp, "res": res, "charges": charges, "momentum": momentum, "status": status}
	return p


func _place_sprites() -> void:
	var w := _arena.size.x
	var h := _arena.size.y
	_sprites[player.id].position = Vector2(w * 0.28, h * 0.84)
	_sprites[enemy.id].position = Vector2(w * 0.72, h * 0.84)


func _build_action_buttons() -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	var order: Array = []
	for sid in player.action_ids():
		if sid not in ["defend", "use_potion"]:
			order.append(sid)
	order.append_array(["defend", "use_potion"])
	var db := GameDB.get_db()
	for i in order.size():
		var sid: String = order[i]
		var skill := db.get_skill(sid)
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 54)
		b.set_meta("skill_id", sid)
		b.set_meta("hotkey", str((i + 1) % 10) if i < 10 else "")
		b.pressed.connect(_on_action_pressed.bind(sid))
		b.mouse_entered.connect(_show_skill_info.bind(sid))
		_actions.add_child(b)
		_buttons.append(b)


# --------------------------------------------------------------------------- state -> UI

func _update_all() -> void:
	for f in [player, enemy]:
		_update_panel(f)
	_update_buttons()


func _update_panel(f: Fighter) -> void:
	var p: Dictionary = _panels[f.id]
	UiKit.set_bar(p["hp"], f.hp, f.max_hp, "%d / %d HP" % [f.hp, f.max_hp])
	UiKit.set_bar(p["res"], f.resource, f.resource_max, "%d / %d %s" % [int(f.resource), int(f.resource_max), f.resource_name])
	if f.charges_max > 0:
		var pips := ""
		for i in f.charges_max:
			pips += "◆" if i < f.charges else "◇"
		(p["charges"] as Label).text = "%s %s" % [f.charges_name, pips]
	if p["momentum"] != null:
		var fin_ready := f.momentum >= 100.0 and f.finisher != ""
		UiKit.set_bar(p["momentum"], f.momentum, 100, "Momentum %d%s" % [int(f.momentum), " — FINISHER READY" if fin_ready else ""])
	var parts: Array = []
	var db := GameDB.get_db()
	for s in f.statuses:
		var def := db.get_status(s["id"])
		var col := "#e05a4f" if def.get("debuff", false) else "#5fbf6a"
		var txt: String = def.get("name", s["id"])
		if int(s["stacks"]) > 1:
			txt += " x%d" % int(s["stacks"])
		if def.get("kind", "") == "absorb":
			txt += " (%d)" % int(s["magnitude"])
		txt += " %dt" % int(s["turns"])
		parts.append("[color=%s]%s[/color]" % [col, txt])
	if not f.casting.is_empty():
		parts.push_front("[color=#f0a030][b]Winding up: %s![/b][/color]" % db.get_skill(f.casting["skill"]).get("name", ""))
	(p["status"] as RichTextLabel).text = "  ".join(parts)
	var active := engine.awaiting == f
	(p["root"] as Control).modulate = Color(1.15, 1.15, 1.15) if active else Color.WHITE


func _update_buttons() -> void:
	var db := GameDB.get_db()
	for b in _buttons:
		var sid: String = b.get_meta("skill_id")
		var skill := db.get_skill(sid)
		var check := engine.can_use(player, sid)
		var key: String = b.get_meta("hotkey")
		var sub := ""
		var cd := player.cooldown_left(sid)
		if cd > 0:
			sub = "⟳ %d" % cd
		elif sid == "use_potion":
			sub = "x%d" % int(player.consumables.get("health_potion", 0))
		else:
			var cost: Dictionary = skill.get("cost", {})
			if cost.has("resource"):
				sub = "%d %s" % [int(engine.resource_cost(player, skill)), player.resource_name]
			elif cost.has("charges"):
				sub = player.charges_name
			elif skill.has("momentum_cost"):
				sub = "FINISHER"
		b.text = "%s%s\n%s" % ["[%s] " % key if key != "" else "", skill.get("name", sid), sub]
		b.disabled = not (_waiting_input and check["ok"])
		b.tooltip_text = skill.get("desc", "") + ("" if check["ok"] else "\n(%s)" % check["reason"])
		if skill.has("momentum_cost") and check["ok"]:
			b.add_theme_color_override("font_color", UiKit.ACCENT)
		else:
			b.remove_theme_color_override("font_color")


func _show_skill_info(sid: String) -> void:
	var skill := GameDB.get_db().get_skill(sid)
	var check := engine.can_use(player, sid)
	var txt := "[b]%s[/b]  [color=#8e90a6]%s[/color]\n%s" % [skill.get("name", sid),
		UiKit.skill_cost_text(skill, player.resource_name, player.charges_name), skill.get("desc", "")]
	if not check["ok"]:
		txt += "  [color=#e05a4f](%s)[/color]" % check["reason"]
	_info.text = txt


func _log_line(text: String, color: String = "", bold: bool = false) -> void:
	if text == "":
		return
	var t := text
	if bold:
		t = "[b]%s[/b]" % t
	if color != "":
		t = "[color=%s]%s[/color]" % [color, t]
	_log.append_text(t + "\n")


# --------------------------------------------------------------------------- battle loop

func _run_battle() -> void:
	_place_sprites()
	_info.text = "[color=#8e90a6]Hover an action for details. Number keys select actions.[/color]"
	await _play(engine.start())
	while not engine.over:
		await _play(engine.advance())
		if engine.over:
			break
		if engine.awaiting == null:
			continue
		if engine.awaiting.is_player:
			_waiting_input = true
			_update_all()
			var sid: String = await action_chosen
			_waiting_input = false
			_update_all()
			if sid == "__flee__":
				return
			await _play(engine.act(sid))
		else:
			_update_all()
			await _wait(0.35)
			await _play(engine.ai_act())
	await _wait(0.6)
	_show_results(engine.winner_team == 0)


func _on_action_pressed(sid: String) -> void:
	if _waiting_input:
		action_chosen.emit(sid)


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if not _waiting_input or ke == null or not ke.pressed or ke.echo:
		return
	var key := OS.get_keycode_string(ke.keycode)
	for b in _buttons:
		if b.get_meta("hotkey") == key and not b.disabled:
			_on_action_pressed(b.get_meta("skill_id"))
			get_viewport().set_input_as_handled()
			return


func _flee() -> void:
	if engine.over or not _waiting_input:
		return
	# Fleeing counts as a loss with no penalty except potions already used.
	Game.finish_battle(false, player)
	if _waiting_input:
		action_chosen.emit("__flee__")
	Game.goto_hub()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds / speed).timeout


func _play(events: Array) -> void:
	for ev in events:
		await _play_event(ev)
	_update_all()


func _play_event(ev: Dictionary) -> void:
	var t: String = ev.get("type", "")
	match t:
		"round_start":
			_round_label.text = "Round %d" % int(ev["round"])
			_log_line(ev["text"], "#6d6f86")
		"turn_start":
			_update_all()
			return
		"use_skill":
			_log_line(ev["text"], "#e6e6ee", true)
			var actor_sp: FighterSprite = _sprites.get(ev["actor"])
			actor_sp.casting = false
			if ev["actor"] != ev["target"]:
				if ev.get("melee", false):
					await _lunge(actor_sp, _sprites[ev["target"]])
				else:
					await _projectile(actor_sp, _sprites[ev["target"]], engine.get_fighter(ev["actor"]).color)
			else:
				await _self_cast(actor_sp)
		"cast_start":
			_log_line(ev["text"], "#f0a030", true)
			(_sprites[ev["actor"]] as FighterSprite).casting = true
			_float_text(ev["actor"], "Winding up!", UiKit.WARN, 22)
		"damage":
			_log_line(ev["text"], "#e07a6f" if ev["target"] == player.id else "#f0d0a0")
			var fsize := 30 if ev.get("crit", false) else 24
			var txt := "%d%s" % [int(ev["amount"]), "!" if ev.get("crit", false) else ""]
			if ev.get("blocked", false):
				txt += " BLOCK"
			if ev.get("deflected", false):
				txt += " DEFLECT"
			var col := Color("#c58cf0") if ev.get("dot", false) else (UiKit.ACCENT if ev.get("crit", false) else Color.WHITE)
			_float_text(ev["target"], txt, col, fsize if not ev.get("dot", false) else 20)
			_hit_flash(_sprites[ev["target"]])
		"heal":
			_log_line(ev["text"], "#7fd08a")
			_float_text(ev["target"], "+%d" % int(ev["amount"]), UiKit.GOOD, 26)
		"status_applied":
			_log_line(ev["text"], "#c9a0f0" if ev.get("debuff", false) else "#9fd0a8")
			_float_text(ev["target"], GameDB.get_db().get_status(ev["status"]).get("name", ""),
				UiKit.BAD if ev.get("debuff", false) else UiKit.GOOD, 16)
		"status_expired":
			_log_line(ev["text"], "#6d6f86")
		"skip":
			_log_line(ev["text"], "#c9a0f0")
			_float_text(ev["actor"], "Skips turn", UiKit.MUTED, 20)
		"interrupted":
			_log_line(ev["text"], "#5fbf6a", true)
			(_sprites[ev["target"]] as FighterSprite).casting = false
			_float_text(ev["target"], "Interrupted!", UiKit.GOOD, 24)
		"immune":
			_log_line(ev["text"], "#e0b85a")
			_float_text(ev["target"], "Immune", UiKit.ACCENT, 22)
		"defeated":
			_log_line(ev["text"], "#e05a4f", true)
			var sp: FighterSprite = _sprites[ev["target"]]
			sp.casting = false
			var tw := create_tween()
			tw.tween_property(sp, "modulate:a", 0.25, 0.6 / speed)
		"phase":
			_log_line(ev["text"], "#f0a030", true)
			_screen_flash(Color(1.0, 0.4, 0.2, 0.35))
		"momentum_full":
			_log_line(ev["text"], "#e0b85a", true)
		"battle_end":
			_log_line(ev["text"], "#e0b85a" if engine.winner_team == 0 else "#e05a4f", true)
		_:
			_log_line(ev.get("text", ""))
	_update_all()
	var d: float = EVENT_DELAY.get(t, 0.0)
	if d > 0.0:
		await _wait(d)


# --------------------------------------------------------------------------- animation helpers

func _lunge(sp: FighterSprite, target: FighterSprite) -> void:
	var start := sp.position
	var dir := signf(target.position.x - start.x)
	var tw := create_tween()
	tw.tween_property(sp, "position", start + Vector2(dir * 90, -6), 0.12 / speed)
	tw.tween_property(sp, "position", start, 0.16 / speed)
	await get_tree().create_timer(0.12 / speed).timeout


func _projectile(from: FighterSprite, to: FighterSprite, color: Color) -> void:
	var orb := Projectile.new()
	orb.color = color.lightened(0.4)
	orb.position = from.position + Vector2(signf(to.position.x - from.position.x) * 40, -80)
	_arena.add_child(orb)
	var tw := create_tween()
	tw.tween_property(orb, "position", to.position + Vector2(0, -80), 0.28 / speed)
	await tw.finished
	orb.queue_free()


func _self_cast(sp: FighterSprite) -> void:
	var tw := create_tween()
	tw.tween_property(sp, "flash", 0.6, 0.1 / speed)
	tw.tween_property(sp, "flash", 0.0, 0.2 / speed)
	await tw.finished


func _hit_flash(sp: FighterSprite) -> void:
	var start := sp.position
	var tw := create_tween()
	tw.tween_property(sp, "flash", 0.9, 0.05 / speed)
	tw.parallel().tween_property(sp, "position", start + Vector2(6, 0), 0.05 / speed)
	tw.tween_property(sp, "flash", 0.0, 0.2 / speed)
	tw.parallel().tween_property(sp, "position", start, 0.1 / speed)


func _float_text(fighter_id: String, text: String, color: Color, size: int) -> void:
	var sp: FighterSprite = _sprites.get(fighter_id)
	if sp == null:
		return
	var l := UiKit.label(text, size, color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.position = sp.position + Vector2(-30 + randf_range(-20, 20), -190 * (1.35 if sp.is_boss else 1.0))
	_arena.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y - 60, 1.0 / speed)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.0 / speed).set_delay(0.4 / speed)
	tw.tween_callback(l.queue_free)


func _screen_flash(color: Color) -> void:
	var r := ColorRect.new()
	r.color = color
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "modulate:a", 0.0, 0.8 / speed)
	tw.tween_callback(r.queue_free)


# --------------------------------------------------------------------------- results

func _show_results(won: bool) -> void:
	var result := Game.finish_battle(won, player)
	_overlay = ColorRect.new()
	(_overlay as ColorRect).color = Color(0, 0, 0, 0.6)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var p := UiKit.panel(UiKit.PANEL, 24)
	p.custom_minimum_size.x = 460
	center.add_child(p)
	var v := UiKit.vbox(10)
	p.add_child(v)
	var title := UiKit.label("VICTORY" if won else "DEFEAT", 40, UiKit.ACCENT if won else UiKit.BAD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	if won:
		v.add_child(UiKit.label("+%d XP   +%d credits" % [int(result["xp"]), int(result["credits"])], 18))
		if int(result["levels_gained"]) > 0:
			v.add_child(UiKit.label("LEVEL UP! You are now level %d." % int(result["new_level"]), 20, UiKit.GOOD))
			v.add_child(UiKit.wrap_label("New attribute and talent points to spend. Check your Abilities tab for new skills.", 14, UiKit.TEXT))
		var db := GameDB.get_db()
		if (result["loot"] as Array).is_empty():
			v.add_child(UiKit.label("No loot this time.", 15, UiKit.MUTED))
		else:
			v.add_child(UiKit.label("Loot:", 16, UiKit.MUTED))
			for item_id in result["loot"]:
				var item := db.get_item(item_id)
				v.add_child(UiKit.label("  " + item.get("name", item_id), 17, UiKit.rarity_color(item)))
	else:
		v.add_child(UiKit.wrap_label("You were defeated. No XP was lost. Spend your points, check your gear, and try again.", 15, UiKit.TEXT))
	var buttons := UiKit.hbox(10)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(buttons)
	if not won:
		buttons.add_child(UiKit.button("Retry", func(): Game.start_battle(enemy_id), 140))
	buttons.add_child(UiKit.button("Return to camp", func(): Game.goto_hub(), 180))


class Projectile:
	extends Node2D
	var color := Color.WHITE

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 14, Color(color, 0.3))
		draw_circle(Vector2.ZERO, 8, color)
