extends Control
## Battle screen: plays back BattleEngine events with simple animations and collects player input.

signal action_chosen(skill_id: String)

const EVENT_DELAY := {
	"damage": 0.32, "heal": 0.32, "status_applied": 0.18, "skip": 0.6, "cast_start": 0.8,
	"interrupted": 0.6, "phase": 1.4, "defeated": 0.8, "immune": 0.35, "momentum_full": 0.3, "charges": 0.12,
	"resource": 0.12, "round_start": 0.15, "proc": 0.45, "cleanse": 0.3,
}
## Action-bar hotkeys, in button order.
const HOTKEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]
const HOTKEY_LABELS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
## Sound played when a skill is used, by skill id (see tools/make_sounds.py); others fall back by type.
const SKILL_SOUNDS := {
	"fireball": "fire", "fire_blast": "fire", "flame_lash": "fire", "pyre": "fire", "frostbolt": "frost",
	"frost_barrier": "frost", "ice_block": "frost", "judgment": "holy", "consecration": "holy",
	"divine_shield": "holy", "divine_protection": "holy", "rebuke": "holy", "arcane_surge": "proc",
	"counterspell": "spell_hit", "evocation": "buff",
}

var engine: BattleEngine
var player: Fighter
var enemy: Fighter
var enemy_id: String
var speed := 1.0

var _arena: Control
var _sprites: Dictionary = {}   # fighter id -> PaperDoll (humanoids) or FighterSprite (creatures)
var _panels: Dictionary = {}    # fighter id -> {root, name, hp, res, charges, momentum, status}
var _log: RichTextLabel
var _actions: GridContainer
var _info: RichTextLabel
var _round_label: Label
var _overlay: Control
var _buttons: Array = []
var _waiting_input := false
var _speed_btn: Button
var _warning: PanelContainer
var _warning_label: RichTextLabel
var _hit_stopping := false


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	enemy_id = Game.current_enemy_id
	if Game.character == null or enemy_id == "":
		Game.goto_menu()
		return
	player = Game.character.to_fighter(0, "p1")
	enemy = Fighter.from_enemy(GameDB.get_db().get_enemy(enemy_id), 1, "e1", Game.current_enemy_level)
	engine = BattleEngine.new([player, enemy], Game.rng.randi())
	_build_ui()
	_run_battle.call_deferred()


# --------------------------------------------------------------------------- layout

const SPRITE_SCALE := 1.45
const LOG_COLORS := {
	"round": "#8a7356", "skill": "#2e2318", "windup": "#a5621a", "hit_player": "#a3301f", "hit_enemy": "#6b3a12",
	"heal": "#3f6f2a", "debuff": "#6b3a8a", "buff": "#2f6b55", "faded": "#8a7356", "good": "#3f6f2a",
	"bad": "#a3301f", "gold": "#9c6a1c",
}

var _scenery: Scenery
var _overlay_root: Control
var _spellbook: Control


func _battle_scene() -> String:
	if Game.current_scene != "":
		return Game.current_scene
	if Game.current_quest_id != "":
		return Scenery.for_battle(Game.current_quest_id, Game.character.current_step(Game.current_quest_id))
	return "meadow"


func _build_ui() -> void:
	_scenery = Scenery.new(_battle_scene())
	_scenery.ground_ratio = 0.56
	_scenery.stand_ratio = 0.735
	add_child(_scenery)
	_arena = Control.new()
	_arena.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arena)
	for f in [player, enemy]:
		var sp: Node2D
		if f.is_player or not f.appearance.is_empty():
			var doll := PaperDoll.new(f.appearance)
			doll.is_boss = f.is_boss
			sp = doll
		else:
			var fs := FighterSprite.new()
			fs.body_color = f.color
			fs.shape = f.shape
			fs.is_boss = f.is_boss
			sp = fs
		var k := SPRITE_SCALE * (1.2 if f.is_boss and sp is PaperDoll else 1.0)
		sp.scale = Vector2(1 if f.team == 0 else -1, 1) * k
		_arena.add_child(sp)
		_sprites[f.id] = sp
	_arena.resized.connect(_place_sprites)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.z_index = 5   # above the dolls' layered parts (weapons/shields use z 1-2)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var root := UiKit.vbox(8)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root)

	# Top: nameplates and the round banner.
	var top := UiKit.hbox(12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	top.add_child(_make_panel(player))
	var mid_top := CenterContainer.new()
	mid_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_top.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(mid_top)
	var mid_v := UiKit.vbox(8)
	mid_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_top.add_child(mid_v)
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", UiKit._box(UiKit.WOOD, UiKit.WOOD_DARK, 3, 14, 2))
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid_v.add_child(banner)
	_round_label = UiKit.label("Round 1", 22, UiKit.GOLD)
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(_round_label)
	# Telegraph warning: shown while the enemy winds up a big move.
	_warning = PanelContainer.new()
	var warn_sb := UiKit._box(Color("#3a120a", 0.92), Color("#ff6a3a"), 3, 10, 2)
	warn_sb.shadow_color = Color(1.0, 0.3, 0.1, 0.35)
	warn_sb.shadow_size = 10
	_warning.add_theme_stylebox_override("panel", warn_sb)
	_warning.custom_minimum_size.x = 380
	_warning.visible = false
	mid_v.add_child(_warning)
	_warning_label = RichTextLabel.new()
	_warning_label.bbcode_enabled = true
	_warning_label.fit_content = true
	_warning_label.scroll_active = false
	_warning_label.add_theme_font_size_override("normal_font_size", 15)
	_warning_label.add_theme_font_size_override("bold_font_size", 17)
	_warning_label.add_theme_color_override("default_color", Color("#f6e2c8"))
	_warning.add_child(_warning_label)
	top.add_child(_make_panel(enemy))

	# Middle: open field, with the chronicle (combat log) on the right.
	var mid := UiKit.hbox(12)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mid)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(gap)
	var log_panel := UiKit.panel(Color(0.937, 0.886, 0.761, 0.92), 10)
	log_panel.custom_minimum_size = Vector2(300, 0)
	log_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	log_panel.custom_minimum_size.y = 300
	mid.add_child(log_panel)
	var lv := UiKit.vbox(4)
	log_panel.add_child(lv)
	lv.add_child(UiKit.label("Chronicle", 18, UiKit.ACCENT))
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.custom_minimum_size.y = 260
	for k in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		_log.add_theme_font_size_override(k, 14)
	lv.add_child(_log)

	# Bottom: description strip, then the wooden action bar.
	var info_panel := UiKit.panel(Color(0.937, 0.886, 0.761, 0.95), 8)
	root.add_child(info_panel)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.add_theme_font_size_override("normal_font_size", 15)
	_info.add_theme_font_size_override("bold_font_size", 15)
	info_panel.add_child(_info)
	var bar := PanelContainer.new()
	var bar_sb := UiKit._box(UiKit.WOOD_DARK, Color("#1f140a"), 4, 8, 3)
	bar_sb.shadow_color = Color(0, 0, 0, 0.4)
	bar_sb.shadow_size = 6
	bar.add_theme_stylebox_override("panel", bar_sb)
	root.add_child(bar)
	var bar_row := UiKit.hbox(8)
	bar.add_child(bar_row)
	_actions = GridContainer.new()
	_actions.columns = 10
	_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_actions.add_theme_constant_override("h_separation", 6)
	_actions.add_theme_constant_override("v_separation", 6)
	bar_row.add_child(_actions)
	var side := UiKit.vbox(4)
	bar_row.add_child(side)
	side.add_child(UiKit.button("Spellbook (K)", _toggle_spellbook, 130))
	side.add_child(UiKit.button("Character (T)", _toggle_sheet, 130))
	_speed_btn = UiKit.button("Speed: 1x", _cycle_speed, 130)
	side.add_child(_speed_btn)
	side.add_child(UiKit.button("Flee", _flee, 130))
	_build_action_buttons()

	_overlay_root = Control.new()
	_overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.z_index = 10
	add_child(_overlay_root)
	var paper := UiKit.paper_overlay()
	paper.z_index = 20
	add_child(paper)
	_update_all()


func _cycle_speed() -> void:
	speed = 2.0 if speed == 1.0 else (4.0 if speed == 2.0 else 1.0)
	_speed_btn.text = "Speed: %dx" % int(speed)


func _make_panel(f: Fighter) -> Control:
	var p := UiKit.framed_panel(8)
	p.custom_minimum_size.x = 400
	var row := UiKit.hbox(12)
	p.add_child(row)
	var medal := Control.new()
	medal.custom_minimum_size = Vector2(70, 70)
	medal.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var letter := f.display_name.replace("\"", "").substr(0, 1)
	var mcol := f.color if f.is_player else (Color("#8a3a2a") if f.is_boss else Color("#6b5a48"))
	medal.draw.connect(func(): UiKit.draw_medallion(medal, Vector2(35, 35), 33, letter, mcol))
	row.add_child(medal)
	var v := UiKit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var name_text := "%s  ·  Lv %d %s" % [f.display_name, f.level,
		GameDB.get_db().get_class_def(f.class_id).get("name", "") if f.is_player else ("· Boss" if f.is_boss else "")]
	var name_col := UiKit.ink_tone(f.color) if f.is_player else (UiKit.BAD if f.is_boss else UiKit.TEXT)
	var name_l := UiKit.label(name_text, 17, name_col)
	name_l.add_theme_font_override("font", UiKit.font("title"))
	v.add_child(name_l)
	var hp := UiKit.bar(UiKit.HP_COLOR, 20)
	v.add_child(hp)
	var res := UiKit.bar(UiKit.RESOURCE_COLORS.get(f.resource_type, UiKit.MUTED), 14)
	v.add_child(res)
	var momentum: ProgressBar = null
	if f.uses_momentum:
		momentum = UiKit.bar(UiKit.MOMENTUM_COLOR, 14)
		v.add_child(momentum)
	var charges := UiKit.label("", 17, UiKit.ACCENT)
	charges.visible = f.charges_max > 0
	v.add_child(charges)
	var status := RichTextLabel.new()
	status.bbcode_enabled = true
	status.fit_content = true
	status.custom_minimum_size.y = 20
	status.add_theme_font_size_override("normal_font_size", 14)
	status.add_theme_font_size_override("bold_font_size", 14)
	v.add_child(status)
	var intent_icon: SkillIcon = null
	var intent_text: RichTextLabel = null
	if not f.is_player:
		var irow := UiKit.hbox(8)
		v.add_child(irow)
		intent_icon = SkillIcon.new("", 30)
		irow.add_child(intent_icon)
		intent_text = RichTextLabel.new()
		intent_text.bbcode_enabled = true
		intent_text.fit_content = true
		intent_text.scroll_active = false
		intent_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		intent_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		intent_text.add_theme_font_size_override("normal_font_size", 15)
		intent_text.add_theme_font_size_override("bold_font_size", 15)
		irow.add_child(intent_text)
	_panels[f.id] = {"root": p, "hp": hp, "res": res, "charges": charges, "momentum": momentum, "status": status,
		"intent_icon": intent_icon, "intent_text": intent_text}
	return p


func _place_sprites() -> void:
	var w := _arena.size.x
	var h := _arena.size.y
	_sprites[player.id].position = Vector2(w * 0.2, h * 0.735)
	_sprites[enemy.id].position = Vector2(w * 0.56, h * 0.735)


func _build_action_buttons() -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	var order: Array = []
	for sid in player.action_ids():
		if sid not in ["defend", "use_potion"]:
			order.append(sid)
	order.append_array(["defend", "use_potion"])
	_actions.columns = maxi(10, order.size())
	var btn_w := 102 if order.size() <= 10 else 86
	var normal := UiKit._box(Color("#2a1d12"), Color("#a07a3a"), 3, 4, 2)
	var hover := UiKit._box(Color("#3a2817"), UiKit.GOLD, 3, 4, 2)
	var pressed := UiKit._box(Color("#1b120a"), UiKit.GOLD, 3, 4, 2)
	var disabled := UiKit._box(Color("#22180f"), Color("#5c4a30"), 3, 4, 2)
	for i in order.size():
		var sid: String = order[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(btn_w, 98)
		b.set_meta("skill_id", sid)
		b.set_meta("hotkey", HOTKEYS[i] if i < HOTKEYS.size() else KEY_NONE)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", pressed)
		b.add_theme_stylebox_override("disabled", disabled)
		b.pressed.connect(_on_action_pressed.bind(sid))
		b.mouse_entered.connect(_show_skill_info.bind(sid))
		var v := UiKit.vbox(0)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_top = 5
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var icon := SkillIcon.new(sid, 42)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(icon)
		var name_l := UiKit.label(_two_lines(GameDB.get_db().get_skill(sid).get("name", sid), 11 if btn_w < 100 else 13),
			13 if btn_w > 90 else 12, UiKit.BUTTON_TEXT)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.add_theme_constant_override("line_spacing", -4)
		name_l.clip_text = true
		name_l.custom_minimum_size.x = btn_w - 6
		v.add_child(name_l)
		var sub_l := UiKit.label("", 12, UiKit.GOLD)
		sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sub_l)
		var key_l := UiKit.label(HOTKEY_LABELS[i] if i < HOTKEY_LABELS.size() else "", 12, UiKit.GOLD)
		key_l.position = Vector2(6, 2)
		key_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(key_l)
		var glow := ProcGlow.new()
		b.add_child(glow)
		b.set_meta("glow", glow)
		b.set_meta("icon", icon)
		b.set_meta("name_label", name_l)
		b.set_meta("sub_label", sub_l)
		_actions.add_child(b)
		_buttons.append(b)


## Breaks a long skill name onto two lines at the space nearest its middle ("Intimidating\nShout").
static func _two_lines(text: String, max_chars: int) -> String:
	if text.length() <= max_chars or " " not in text:
		return text
	var best := -1
	for i in text.length():
		if text[i] == " " and (best < 0 or absf(i - text.length() / 2.0) < absf(best - text.length() / 2.0)):
			best = i
	return text.substr(0, best) + "\n" + text.substr(best + 1)


# --------------------------------------------------------------------------- state -> UI

func _update_all() -> void:
	for f in [player, enemy]:
		_update_panel(f)
	_update_buttons()
	_update_warning()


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
		var col := "#a3301f" if def.get("debuff", false) else "#3f6f2a"
		var txt: String = def.get("name", s["id"])
		if int(s["stacks"]) > 1:
			txt += " x%d" % int(s["stacks"])
		if def.get("kind", "") == "absorb":
			txt += " (%d)" % int(s["magnitude"])
		txt += " %dt" % int(s["turns"])
		parts.append("[color=%s]%s[/color]" % [col, txt])
	(p["status"] as RichTextLabel).text = "  ".join(parts)
	if p["intent_text"] != null:
		_update_intent(f, p)
	var active := engine.awaiting == f
	(p["root"] as Control).modulate = Color(1.06, 1.06, 1.0) if active else Color(0.93, 0.93, 0.93)


## The enemy's announced next move (or the wind-up it is about to release) under its nameplate.
func _update_intent(f: Fighter, p: Dictionary) -> void:
	var db := GameDB.get_db()
	var icon: SkillIcon = p["intent_icon"]
	var label: RichTextLabel = p["intent_text"]
	if not f.is_alive():
		icon.visible = false
		label.text = ""
		return
	icon.visible = true
	if not f.casting.is_empty():
		var cast := db.get_skill(f.casting["skill"])
		icon.skill_id = f.casting["skill"]
		var what := "heal" if cast.get("target", "enemy") == "self" else "hit"
		label.text = "[color=#a5621a][b]Winding up: %s![/b][/color] The %s lands on its next turn." % [cast.get("name", ""), what]
		return
	if f.intent == "":
		icon.visible = false
		label.text = ""
		return
	var skill := db.get_skill(f.intent)
	icon.skill_id = f.intent
	var txt := "[color=#6e5a42]Next:[/color] [b]%s[/b]" % skill.get("name", f.intent)
	if skill.get("wind_up", false):
		txt += "  [color=#a5621a](winds up first)[/color]"
	elif skill.get("target", "enemy") == "self":
		var heals: bool = skill.get("effects", []).any(func(e): return e.get("type", "") == "heal")
		txt += "  [color=#3f6f2a](%s)[/color]" % ("heal" if heals else "self buff")
	else:
		var est := engine.estimate_damage(f, player, f.intent)
		if est >= BattleEngine.HEAVY_INTENT_FRAC * player.max_hp:
			txt += "  [color=#a3301f][b]HEAVY ~%d[/b][/color]" % int(round(est))
		elif est > 0.0:
			txt += "  [color=#6e5a42]~%d dmg[/color]" % int(round(est))
		else:
			txt += "  [color=#6b3a8a](debuff)[/color]"
	label.text = txt


## Big warning under the round banner while the enemy winds up a move, naming the player's counters.
func _update_warning() -> void:
	if enemy == null or not enemy.is_alive() or enemy.casting.is_empty() or engine.over:
		_warning.visible = false
		return
	var db := GameDB.get_db()
	var cast := db.get_skill(enemy.casting["skill"])
	var counters: Array = []
	var braces: Array = []
	for sid in player.action_ids():
		var sk := db.get_skill(sid)
		var stops: bool = sk.get("effects", []).any(func(e):
			return e.get("type", "") == "interrupt" or (e.get("type", "") == "apply_status" \
				and db.get_status(e.get("status", "")).get("kind", "") == "skip" and float(e.get("chance", 1.0)) >= 1.0))
		if stops:
			counters.append(sk.get("name", sid))
		elif "defensive" in sk.get("tags", []) or sid == "frost_barrier":
			braces.append(sk.get("name", sid))
	var txt := "[center][b]%s is winding up %s![/b]\n" % [enemy.display_name, cast.get("name", "")]
	if cast.get("target", "enemy") == "self":
		txt += "Interrupt it before the heal lands"
		txt += (": [color=#ffd65a]%s[/color]" % " / ".join(counters)) if not counters.is_empty() else "!"
	else:
		var opts: Array = []
		if not counters.is_empty():
			opts.append("interrupt it with [color=#ffd65a]%s[/color]" % " / ".join(counters))
		braces.append("Defend")
		opts.append("brace with [color=#9fd3e8]%s[/color]" % " / ".join(braces))
		var line := " or ".join(opts)
		txt += line.substr(0, 1).to_upper() + line.substr(1) + "."
	_warning_label.text = txt + "[/center]"
	_warning.visible = true


func _update_buttons() -> void:
	var db := GameDB.get_db()
	var enemy_casting := enemy != null and not enemy.casting.is_empty() and enemy.is_alive()
	for b in _buttons:
		var sid: String = b.get_meta("skill_id")
		var skill := db.get_skill(sid)
		var check := engine.can_use(player, sid)
		var sub := ""
		var cd := player.cooldown_left(sid)
		if cd > 0:
			sub = "%d turn%s" % [cd, "" if cd == 1 else "s"]
		elif sid == "use_potion":
			sub = "x%d" % int(player.consumables.get("health_potion", 0))
		else:
			var cost: Dictionary = skill.get("cost", {})
			if cost.has("resource"):
				sub = "%d %s" % [int(engine.resource_cost(player, skill)), player.resource_name]
			elif cost.has("charges"):
				sub = player.charges_name
			elif skill.has("momentum_cost"):
				sub = "Finisher"
			else:
				sub = "Free"
		var usable: bool = _waiting_input and check["ok"]
		b.disabled = not usable
		b.tooltip_text = skill.get("desc", "") + ("" if check["ok"] else "\n(%s)" % check["reason"])
		var icon: SkillIcon = b.get_meta("icon")
		icon.cooldown = cd
		icon.dim = not check["ok"]
		(b.get_meta("sub_label") as Label).text = sub
		var name_l: Label = b.get_meta("name_label")
		name_l.add_theme_color_override("font_color", UiKit.BUTTON_TEXT if check["ok"] else Color("#9a8b73"))
		if skill.has("momentum_cost") and check["ok"]:
			name_l.add_theme_color_override("font_color", UiKit.GOLD)
		var glow: ProcGlow = b.get_meta("glow")
		var interrupts: bool = skill.get("effects", []).any(func(e): return e.get("type", "") == "interrupt")
		if check["ok"] and not engine.proc_for(player, sid).is_empty():
			glow.mode = "proc"
		elif check["ok"] and enemy_casting and interrupts:
			glow.mode = "interrupt"
		else:
			glow.mode = ""


func _show_skill_info(sid: String) -> void:
	var skill := GameDB.get_db().get_skill(sid)
	var check := engine.can_use(player, sid)
	var txt := "[b]%s[/b]  [color=#6e5a42]%s[/color]   %s" % [skill.get("name", sid),
		UiKit.skill_cost_text(skill, player.resource_name, player.charges_name), skill.get("desc", "")]
	var proc := engine.proc_for(player, sid)
	if not proc.is_empty():
		txt += "  [color=#9c6a1c][b]%s:[/b] %s[/color]" % [proc.get("name", ""), proc.get("desc", "")]
	if not check["ok"]:
		txt += "  [color=#a3301f](%s)[/color]" % check["reason"]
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
	_info.text = "[color=#6e5a42]Hover an action for details. Number keys select actions; K opens your Spellbook.[/color]"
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
	if _waiting_input and _spellbook == null:
		action_chosen.emit(sid)


# --------------------------------------------------------------------------- spellbook (view only)

func _toggle_spellbook() -> void:
	if _spellbook != null:
		_spellbook.queue_free()
		_spellbook = null
		return
	if _overlay != null:
		return
	_spellbook = ColorRect.new()
	(_spellbook as ColorRect).color = Color(0.1, 0.07, 0.04, 0.55)
	_spellbook.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_root.add_child(_spellbook)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_spellbook.add_child(center)
	var p := UiKit.framed_panel(16)
	p.custom_minimum_size = Vector2(1080, 620)
	center.add_child(p)
	var v := UiKit.vbox(8)
	p.add_child(v)
	var head := UiKit.hbox(12)
	head.add_child(UiKit.label("Spellbook", 28, UiKit.ACCENT))
	head.add_child(UiKit.label("%s · Level %d %s · view only during battle" % [Game.character.char_name, Game.character.level,
		Game.character.class_def()["name"]], 15, UiKit.MUTED))
	head.add_child(UiKit.spacer())
	head.add_child(UiKit.button("Close (K)", _toggle_spellbook, 130))
	v.add_child(head)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tabs)
	for pair in [["Abilities", CharacterViews.abilities(Game.character, player)], ["Talents", CharacterViews.talents(Game.character)]]:
		var scroll := ScrollContainer.new()
		scroll.name = pair[0]
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var content: Control = pair[1]
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(content)
		tabs.add_child(scroll)


## The character & talents screen (T), view only: it takes the spellbook's slot, so battle pauses while it is open.
func _toggle_sheet() -> void:
	if _spellbook != null:
		_toggle_spellbook()
		return
	if _overlay != null:
		return
	var sheet := CharacterSheet.new(Game.character, false)
	sheet.closed.connect(_toggle_spellbook)
	_spellbook = sheet
	_overlay_root.add_child(sheet)


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo:
		return
	if ke.keycode == KEY_T:
		_toggle_sheet()
		get_viewport().set_input_as_handled()
		return
	if ke.keycode == KEY_K or (ke.keycode == KEY_ESCAPE and _spellbook != null):
		_toggle_spellbook()
		get_viewport().set_input_as_handled()
		return
	if not _waiting_input or _spellbook != null:
		return
	for b in _buttons:
		if b.get_meta("hotkey") == ke.keycode and not b.disabled:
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
	Game.goto_world()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds / speed).timeout
	while _spellbook != null:
		await get_tree().process_frame


func _play(events: Array) -> void:
	for ev in events:
		await _play_event(ev)
	_update_all()


func _play_event(ev: Dictionary) -> void:
	var t: String = ev.get("type", "")
	match t:
		"round_start":
			_round_label.text = "Round %d" % int(ev["round"])
			_log_line(ev["text"], LOG_COLORS["round"])
		"turn_start":
			_update_all()
			return
		"use_skill":
			_log_line(ev["text"], LOG_COLORS["gold"] if ev.get("proc", "") != "" else LOG_COLORS["skill"], true)
			var actor_sp = _sprites.get(ev["actor"])
			actor_sp.casting = false
			Sfx.play(_skill_sound(ev["skill"], ev.get("melee", false), ev["actor"] == ev["target"]))
			if ev.get("proc", "") != "":
				_float_text(ev["actor"], ev["proc"] + "!", Color("#ffd65a"), 22)
			if ev["actor"] != ev["target"]:
				if ev.get("melee", false):
					await _lunge(actor_sp, _sprites[ev["target"]])
				else:
					await _projectile(actor_sp, _sprites[ev["target"]], engine.get_fighter(ev["actor"]).color)
			else:
				await _self_cast(actor_sp)
		"cast_start":
			_log_line(ev["text"], LOG_COLORS["windup"], true)
			_sprites[ev["actor"]].casting = true
			Sfx.play("cast")
			_float_text(ev["actor"], "Winding up!", Color("#ffc870"), 22)
			if ev["actor"] != player.id:
				_screen_flash(Color(1.0, 0.35, 0.1, 0.18))
		"proc":
			_log_line(ev["text"], LOG_COLORS["gold"], true)
			Sfx.play("proc")
			_float_text(ev["target"], GameDB.get_db().get_status(ev["status"]).get("name", "") + "!", Color("#ffd65a"), 26)
		"intent":
			pass
		"cleanse":
			_log_line(ev["text"], LOG_COLORS["buff"])
			_float_text(ev["target"], "Cleansed", Color("#b8f0b0"), 20)
		"damage":
			_log_line(ev["text"], LOG_COLORS["hit_player"] if ev["target"] == player.id else LOG_COLORS["hit_enemy"])
			var fsize := 30 if ev.get("crit", false) else 24
			var txt := "%d%s" % [int(ev["amount"]), "!" if ev.get("crit", false) else ""]
			if ev.get("blocked", false):
				txt += " BLOCK"
			if ev.get("deflected", false):
				txt += " DEFLECT"
			var col := Color("#d8b4ff") if ev.get("dot", false) else (Color("#f2c14e") if ev.get("crit", false) else Color("#fff6e4"))
			_float_text(ev["target"], txt, col, fsize if not ev.get("dot", false) else 20)
			_hit_flash(_sprites[ev["target"]])
			if ev.get("dot", false):
				Sfx.play("dot", -4.0)
			elif ev.get("crit", false):
				Sfx.play("crit")
				_shake(9.0)
				await _hit_stop(0.08)
			elif ev.get("blocked", false) or ev.get("deflected", false):
				Sfx.play("block")
			else:
				Sfx.play("hit" if ev.get("kind", "physical") == "physical" else "spell_hit")
				if int(ev["amount"]) >= int(engine.get_fighter(ev["target"]).max_hp * 0.2):
					_shake(5.0)
		"heal":
			_log_line(ev["text"], LOG_COLORS["heal"])
			Sfx.play("heal", -2.0)
			_float_text(ev["target"], "+%d" % int(ev["amount"]), Color("#9be08a"), 26)
		"status_applied":
			_log_line(ev["text"], LOG_COLORS["debuff"] if ev.get("debuff", false) else LOG_COLORS["buff"])
			_float_text(ev["target"], GameDB.get_db().get_status(ev["status"]).get("name", ""),
				Color("#ffb0a0") if ev.get("debuff", false) else Color("#b8f0b0"), 17)
			if ev.get("debuff", false):
				Sfx.play("debuff", -5.0)
		"status_expired":
			_log_line(ev["text"], LOG_COLORS["faded"])
		"skip":
			_log_line(ev["text"], LOG_COLORS["debuff"])
			_float_text(ev["actor"], "Skips turn", Color("#e0d4c0"), 20)
		"interrupted":
			_log_line(ev["text"], LOG_COLORS["good"], true)
			_sprites[ev["target"]].casting = false
			_float_text(ev["target"], "Interrupted!", Color("#b8f0b0"), 26)
			Sfx.play("interrupt")
			_shake(6.0)
		"immune":
			_log_line(ev["text"], LOG_COLORS["gold"])
			Sfx.play("block", -3.0)
			_float_text(ev["target"], "Immune", Color("#f2c14e"), 22)
		"defeated":
			_log_line(ev["text"], LOG_COLORS["bad"], true)
			var sp = _sprites[ev["target"]]
			sp.casting = false
			sp.play_death(speed)
		"phase":
			_log_line(ev["text"], LOG_COLORS["windup"], true)
			_screen_flash(Color(1.0, 0.4, 0.2, 0.35))
			Sfx.play("phase")
			_shake(12.0)
		"momentum_full":
			_log_line(ev["text"], LOG_COLORS["gold"], true)
			if ev["target"] == player.id:
				Sfx.play("buff")
		"battle_end":
			_log_line(ev["text"], LOG_COLORS["good"] if engine.winner_team == 0 else LOG_COLORS["bad"], true)
			Sfx.play("victory" if engine.winner_team == 0 else "defeat")
		_:
			_log_line(ev.get("text", ""))
	_update_all()
	var d: float = EVENT_DELAY.get(t, 0.0)
	if d > 0.0:
		await _wait(d)


# --------------------------------------------------------------------------- animation helpers

func _lunge(sp, target) -> void:
	var start: Vector2 = sp.position
	sp.play_attack(speed)
	var dir := signf(target.position.x - start.x)
	var tw := create_tween()
	tw.tween_property(sp, "position", start + Vector2(dir * 130, -6), 0.12 / speed)
	tw.tween_property(sp, "position", start, 0.16 / speed)
	await get_tree().create_timer(0.12 / speed).timeout


func _projectile(from, to, color: Color) -> void:
	from.play_cast(speed)
	var orb := Projectile.new()
	orb.color = color.lightened(0.4)
	orb.position = from.position + Vector2(signf(to.position.x - from.position.x) * 55, -110)
	_arena.add_child(orb)
	var tw := create_tween()
	tw.tween_property(orb, "position", to.position + Vector2(0, -110), 0.28 / speed)
	await tw.finished
	orb.queue_free()


func _self_cast(sp) -> void:
	sp.play_cast(speed)
	await get_tree().create_timer(0.3 / speed).timeout


func _hit_flash(sp) -> void:
	sp.play_hit(speed)


func _skill_sound(sid: String, melee: bool, self_target: bool) -> String:
	if SKILL_SOUNDS.has(sid):
		return SKILL_SOUNDS[sid]
	if melee:
		return "swing"
	var skill := GameDB.get_db().get_skill(sid)
	var tags: Array = skill.get("tags", [])
	if self_target:
		if "defensive" in tags or sid == "defend":
			return "shield"
		if "item" in tags:
			return "potion"
		if "heal" in tags:
			return ""  # the heal event plays its own sound
		return "buff"
	if "spell" in tags or "interrupt" in tags:
		return "spell_hit"
	return "swing"


## Rattles the whole battle screen.
func _shake(strength: float) -> void:
	var tw := create_tween()
	for i in 5:
		var k := strength * (1.0 - i / 5.0)
		tw.tween_property(self, "position", Vector2(randf_range(-k, k), randf_range(-k, k)), 0.03 / speed)
	tw.tween_property(self, "position", Vector2.ZERO, 0.03 / speed)


## A heartbeat of slow motion on big hits.
func _hit_stop(seconds: float) -> void:
	if _hit_stopping:
		return
	_hit_stopping = true
	var before := Engine.time_scale
	Engine.time_scale = before * 0.15
	var timer := get_tree().create_timer(seconds, true, false, true)
	# Restored by the timer itself, so a battle screen freed mid-stop can't leave the game in slow motion.
	timer.timeout.connect(Engine.set.bind("time_scale", before))
	await timer.timeout
	_hit_stopping = false


func _float_text(fighter_id: String, text: String, color: Color, size: int) -> void:
	var sp = _sprites.get(fighter_id)
	if sp == null:
		return
	var l := UiKit.label(text, size, color)
	l.add_theme_font_override("font", UiKit.font("title"))
	l.add_theme_color_override("font_outline_color", Color("#1c140d"))
	l.add_theme_constant_override("outline_size", 7)
	l.position = sp.position + Vector2(-30 + randf_range(-20, 20), -150 * absf(sp.scale.y) * (1.2 if sp.is_boss else 1.0))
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
	if _spellbook != null:
		_toggle_spellbook()
	_overlay = ColorRect.new()
	(_overlay as ColorRect).color = Color(0.1, 0.07, 0.04, 0.55)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_root.add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var p := UiKit.framed_panel(22)
	p.custom_minimum_size.x = 480
	center.add_child(p)
	var v := UiKit.vbox(10)
	p.add_child(v)
	var title := UiKit.label("Victory" if won else "Defeat", 44, UiKit.GOOD if won else UiKit.BAD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	if won:
		v.add_child(UiKit.label("+%d XP   +%d credits" % [int(result["xp"]), int(result["credits"])], 18))
		if int(result["levels_gained"]) > 0:
			Sfx.play("level_up")
			v.add_child(UiKit.label("LEVEL UP! You are now level %d." % int(result["new_level"]), 20, UiKit.GOOD))
			v.add_child(UiKit.wrap_label("New attribute and talent points to spend. Open your Journal (J) on the map to spend them.", 14, UiKit.TEXT))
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
		buttons.add_child(UiKit.button("Retry", Game.retry_battle, 140))
	buttons.add_child(UiKit.button("Continue", Game.goto_world, 180))


class Projectile:
	extends Node2D
	var color := Color.WHITE

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 14, Color(color, 0.3))
		draw_circle(Vector2.ZERO, 8, color)
