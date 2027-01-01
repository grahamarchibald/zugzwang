extends Control
## Battle screen: plays back BattleEngine events with simple animations and collects player input.

signal action_chosen(skill_id: String)

const EVENT_DELAY := {
	"damage": 0.32, "heal": 0.32, "status_applied": 0.18, "skip": 0.8, "cast_start": 0.8,
	"interrupted": 0.6, "phase": 1.4, "defeated": 0.8, "immune": 0.35, "dodge": 0.35, "miss": 0.35, "momentum_full": 0.3, "charges": 0.12,
	"resource": 0.12, "round_start": 0.15, "proc": 0.45, "cleanse": 0.3,
	"summon": 0.9, "flee": 0.5, "shell": 1.2, "stagger": 1.0, "read": 0.6, "counter": 0.9, "corner": 1.8, "waits": 0.8,
}
## Action-bar hotkeys, in button order (up to 20 actions: 1-= then QWER / ASDF).
const HOTKEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL,
	KEY_Q, KEY_W, KEY_E, KEY_R, KEY_A, KEY_S, KEY_D, KEY_F]
const HOTKEY_LABELS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=",
	"Q", "W", "E", "R", "A", "S", "D", "F"]
## Sound played when a skill is used, by skill id (see tools/make_sounds.py); others fall back by type.
const SKILL_SOUNDS := {
	"fireball": "fire", "fire_blast": "fire", "flame_lash": "fire", "pyre": "fire", "frostbolt": "frost",
	"frost_barrier": "frost", "ice_block": "frost", "judgment": "holy", "consecration": "holy",
	"divine_shield": "holy", "divine_protection": "holy", "rebuke": "holy", "arcane_surge": "proc",
	"counterspell": "spell_hit", "evocation": "buff",
}

var engine: BattleEngine
## Statuses with at least this many turns (a boss's start_statuses) show no countdown.
const LASTING_TURNS := 50
var player: Fighter
## The foe your actions aim at (click a foe or its nameplate, or press Tab, to change it).
var enemy: Fighter
## Every foe in the fight: one in a duel or story battle, up to three in a dungeon room.
var enemies: Array = []
var enemy_id: String
var _target_mark: Label
var speed := VisualSettings.battle_speed()
## 0.48 faster fights: the speed you chose (speed itself is raised for quick turns and auto-finish), and whether the
## hero is fighting on their own ("Make short work of it", for foes well below your level).
var _user_speed := speed
var _paced := speed   # the speed _pace last set; anything else means it was set from outside (tests, tools)
var _auto := false
var _start_hp := 0   # for bounty rules: how much health this fight cost
var _auto_btn: Button
const AUTO_GAP := 2   # every foe at least this many levels below you, and no boss: the fight can finish itself

var _arena: Control
var _sprites: Dictionary = {}   # fighter id -> ArtFigure
var _panels: Dictionary = {}    # fighter id -> {root, name, hp, res, charges, momentum, status}
var _log: RichTextLabel
var _actions: GridContainer
var _info: RichTextLabel
var _info_skill := ""   # the action the strip describes ("" = something else, or nothing)
var _round_label: Label
var _overlay: Control
var _glint: Node2D
var _loot_btn: Button
var _tally_skill := "Strike"
var _tally_by_skill: Dictionary = {}
var _tally_dealt := 0
var _tally_taken := 0
## 0.48 fight report: who hurt you with what, the biggest hits both ways, crits, healing, interrupts.
var _tally_foe_skill: Dictionary = {}     # foe id -> name of the move it is using
var _tally_taken_by: Dictionary = {}      # "Foe: Move" -> [damage, hits]
var _tally_big_dealt := [0, ""]
var _tally_big_taken := [0, ""]
var _tally_crits := 0
var _tally_healed := 0
var _tally_windups := 0                   # wind-ups foes began
var _tally_interrupts := 0                # ... and how many of them you broke
var _tally_kicks := 0                     # interrupt skills you used (0.48.1): landed = _tally_interrupts
var _tally_windup_skills: Dictionary = {} # names of moves foes wound up
var _buttons: Array = []
var _waiting_input := false
var _speed_btn: Button
var _skip_banner: PanelContainer
var _skip_banner_label: Label
var _pending_skip: Dictionary = {}
var _warning: PanelContainer
var _warning_label: RichTextLabel
var _corner_board: ChessBoard   # 0.73: the Prior's position, while a boss stands in it
var _corner_panel: PanelContainer   # with what you can hear yourself think beside it, under the foes' nameplates
var _corner_label: RichTextLabel
var _hit_stopping := false
var _inspected: Fighter = null
var _hover: Fighter = null              # the foe under the mouse
var _target_ring: TargetRing
var _target_line: Label
var _foe_col: VBoxContainer          # the foes' nameplates, top right
var _fx: Node2D                      # battle effects, over the fighters
var _self_fx_done: Dictionary = {}   # figure -> true once its skill showed an effect on it this action


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	enemy_id = Game.current_enemy_id
	if Game.character == null or (enemy_id == "" and Game.duel.is_empty()):
		Game.goto_menu()
		return
	if not Game.duel.is_empty():
		player = DuelHall.prepare_player(Game.character)
		enemy = DuelHall.make_fighter(Game.character, Game.duel)
	else:
		player = Game.character.to_fighter(0, "p1")
		enemy = Fighter.from_enemy(GameDB.get_db().get_enemy(enemy_id), 1, "e1", Game.current_enemy_level)
		Difficulty.apply(enemy, Game.character.difficulty, not Game.dungeon.is_empty())
	if player == null or enemy == null:
		push_error("Battle: missing fighter.")
		Game.duel = {}
		Game.goto_world()
		return
	enemies = [enemy]
	if Game.duel.is_empty():
		for i in Game.current_adds.size():
			var add: Array = Game.current_adds[i]
			var f := Fighter.from_enemy(GameDB.get_db().get_enemy(String(add[0])), 1, "e%d" % (i + 2), int(add[1]))
			f.make_minion()
			Difficulty.apply(f, Game.character.difficulty, not Game.dungeon.is_empty())
			enemies.append(f)
		Bestiary.see(Game.character, [enemy_id] + Game.current_adds.map(func(a: Array): return a[0]))   # 0.64
	if Game.duel.is_empty():
		var tier := int(Game.dungeon.get("tier", 0))   # delve tiers (0.49)
		for f: Fighter in enemies:
			Delve.apply_foe(f, tier)
		Delve.apply_player(player, tier)
		var elite := Bounties.elite_for_key(Game.current_roamer)   # a bounty's named elite
		if not elite.is_empty():
			enemy.display_name = String(elite["name"])
			enemy.max_hp = roundi(enemy.max_hp * float(elite.get("hp", 2.0)))
			enemy.hp = enemy.max_hp
			enemy.mods["difficulty_damage_pct"] = float(enemy.mods.get("difficulty_damage_pct", 0.0)) + float(elite.get("damage", 0.25))
			enemy.is_boss = true
			if elite.has("phases"):   # 0.50: every elite has a mechanic (a guard, a shell or a pack)
				enemy.phases = (elite["phases"] as Array).duplicate(true)
	_start_hp = player.hp
	engine = BattleEngine.new([player] + enemies, Game.rng.randi())
	if Game.duel.is_empty():
		engine.difficulty_id = Game.character.difficulty
		engine.in_dungeon = not Game.dungeon.is_empty()
	Music.for_battle(enemies.any(func(f: Fighter) -> bool: return f.is_boss), _battle_scene())
	_build_ui()
	_run_battle.call_deferred()


# --------------------------------------------------------------------------- layout

## Fighters are drawn about twice the dolls' native size, scaled to the room between the nameplates and the action bar.
const SPRITE_SCALE_MIN := 1.5
const INFO_IDLE := "[color=#a89a86]Hover an action for details. Number keys select actions; K opens your Spellbook, T your character.[/color]"
const INFO_FONT := 15
const INFO_H := 44.0   ## the hover description line under the battlefield: two lines, always
const SPRITE_SCALE_MAX := 2.4
## Dark iron-and-gilt combat HUD.
const IRON := Color("#15100c")
const IRON_EDGE := Color("#3d3127")
const GILT := Color("#b8904a")
const LIGHT := Color("#efe3cc")
const DIM := Color("#a89a86")
const BUFF_COL := "#8fd17f"
const DEBUFF_COL := "#ef6a55"
const LOG_COLORS := {
	"round": "#8f806b", "skill": "#efe3cc", "windup": "#f0a050", "hit_player": "#ef6a55", "hit_enemy": "#e8a878",
	"heal": "#8fd17f", "debuff": "#c99ae6", "buff": "#7fd1b8", "faded": "#8f806b", "good": "#8fd17f",
	"bad": "#ef6a55", "gold": "#f2c96a",
}
## Action squares: two rows under the fighters, plus one double-size button for the first action (Strike).
const SLOT := 80
const SLOT_GAP := 6

var _scenery: Scenery
var _shake_tween: Tween
var _steady := false   # this exchange stuns or skips someone: nothing shakes (see loses_turn)
const SHAKE_GAIN := 0.6     # screen shake: pixels per unit of strength,
const SHAKE_MAX := 7.0      # never more than this (the backdrop bleeds this far past the screen edge),
const SHAKE_TIME := 0.26    # over this many real seconds
var _overlay_root: Control
var _spellbook: Control
var _turn_label: Label
var _bottom: Control
var _hero_slot: Control
var _log_panel: PanelContainer
var _side_col: VBoxContainer
var _momentum_bar: ProgressBar


func _battle_scene() -> String:
	if Game.current_scene != "":
		return Game.current_scene
	if Game.current_quest_id != "":
		return Scenery.for_battle(Game.current_quest_id, Game.character.current_step(Game.current_quest_id))
	return "meadow"


static func _iron_box(pad: int, alpha: float = 0.92) -> StyleBoxFlat:
	var sb := UiKit._box(Color(IRON, alpha), GILT, 4, pad, 2)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 8
	return sb


func _build_ui() -> void:
	_scenery = Scenery.new(_battle_scene())
	_scenery.bleed = SHAKE_MAX + 1.0   # painted past the edges, so a shake never shows a bare strip
	add_child(_scenery)
	_arena = Control.new()
	_arena.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_arena)
	for f in _all():
		var sp := ArtFigure.for_fighter(f)
		_arena.add_child(sp)
		_sprites[f.id] = sp
	_target_mark = UiKit.label("▼", 30, UiKit.GOLD)
	_target_mark.add_theme_color_override("font_outline_color", Color("#0e0a07"))
	_target_mark.add_theme_constant_override("outline_size", 6)
	_target_mark.visible = enemies.size() > 1
	_target_mark.z_index = 6
	_arena.add_child(_target_mark)
	_target_ring = TargetRing.new()
	_target_ring.visible = false
	_arena.add_child(_target_ring)
	_arena.move_child(_target_ring, 0)   # under the fighters' feet
	_fx = Node2D.new()
	_fx.name = "Fx"
	_arena.add_child(_fx)
	_arena.resized.connect(_place_sprites)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.z_index = 5   # above the dolls' layered parts (weapons/shields use z 1-2)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var root := UiKit.vbox(6)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root)

	# Top: nameplates in the corners, the round banner and whose turn it is between them.
	var top := UiKit.hbox(12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	top.add_child(_make_panel(player))
	var mid_top := CenterContainer.new()
	mid_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_top.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mid_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(mid_top)
	var mid_v := UiKit.vbox(6)
	mid_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_v.custom_minimum_size.x = 360   # as wide as its widest line, so a longer one never nudges the round sign
	mid_top.add_child(mid_v)
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", _iron_box(6))
	banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	banner.custom_minimum_size.x = 120
	mid_v.add_child(banner)
	var bv := UiKit.vbox(-6)
	banner.add_child(bv)
	var round_word := UiKit.label(Deutsch.ui(Game.character, "Round").to_upper(), 13, DIM)
	round_word.add_theme_font_override("font", UiKit.font("title"))
	round_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(round_word)
	_round_label = UiKit.label("1", 36, UiKit.GOLD)
	_round_label.add_theme_font_override("font", UiKit.font("title"))
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(_round_label)
	_turn_label = UiKit.label("", 17, LIGHT)
	_turn_label.add_theme_font_override("font", UiKit.font("title"))
	_turn_label.add_theme_color_override("font_outline_color", Color("#0e0a07"))
	_turn_label.add_theme_constant_override("outline_size", 6)
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid_v.add_child(_turn_label)
	_target_line = UiKit.label("", 15, UiKit.GOLD)
	_target_line.add_theme_color_override("font_outline_color", Color("#0e0a07"))
	_target_line.add_theme_constant_override("outline_size", 6)
	_target_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_line.visible = false
	mid_v.add_child(_target_line)
	_auto_btn = UiKit.button("⏩ Make short work of it (G)", _start_auto, 300)
	_auto_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_auto_btn.tooltip_text = "These foes are well below you: let your hero finish the fight on their own, quickly. XP and loot as usual."
	_auto_btn.visible = false
	mid_v.add_child(_auto_btn)
	# Lost-turn banner: held on screen while a Stunned or Frozen fighter loses their turn.
	_skip_banner = PanelContainer.new()
	_skip_banner.add_theme_stylebox_override("panel", UiKit._box(Color("#2e200b", 0.94), Color("#ffd85a"), 4, 10, 2))
	_skip_banner.custom_minimum_size.x = 340
	_skip_banner.visible = false
	_skip_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_banner_label = UiKit.label("", 17, Color("#ffd85a"))
	_skip_banner_label.add_theme_font_override("font", UiKit.font("title"))
	_skip_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_banner.add_child(_skip_banner_label)
	# Telegraph warning: shown while the enemy winds up a big move.
	_warning = PanelContainer.new()
	var warn_sb := UiKit._box(Color("#3a120a", 0.92), Color("#ff6a3a"), 3, 10, 2)
	warn_sb.shadow_color = Color(1.0, 0.3, 0.1, 0.35)
	warn_sb.shadow_size = 10
	_warning.add_theme_stylebox_override("panel", warn_sb)
	_warning.custom_minimum_size.x = 360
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
	# 0.73.4: the lost-turn banner hangs from an empty holder under these lines instead of taking a row among them,
	# so showing it never makes the top of the screen taller.
	var hang := Control.new()
	hang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_v.add_child(hang)
	hang.add_child(_skip_banner)
	_skip_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_skip_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var right := UiKit.vbox(4)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(right)
	_foe_col = right
	for f: Fighter in enemies:
		_add_foe_panel(f)
	_build_corner()

	# Middle: the open field where the fighters stand.
	var field := Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(field)

	# Bottom: the hover description, then the action bar (chronicle | Strike | two rows of actions | menu)
	# with the Momentum bar along its foot.
	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", UiKit._box(Color(IRON, 0.8), IRON_EDGE, 3, 6, 1))
	info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(info_panel)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = false   # always two lines tall, so hovering actions never pushes the action bar around
	_info.scroll_active = false
	_info.custom_minimum_size.y = INFO_H
	_info.add_theme_color_override("default_color", LIGHT)
	_info.add_theme_font_size_override("normal_font_size", INFO_FONT)
	_info.add_theme_font_size_override("bold_font_size", INFO_FONT)
	info_panel.add_child(_info)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _iron_box(8, 0.94))
	root.add_child(bar)
	_bottom = info_panel
	_bottom.item_rect_changed.connect(_place_sprites)
	var bar_v := UiKit.vbox(6)
	bar.add_child(bar_v)
	var bar_row := UiKit.hbox(12)
	bar_v.add_child(bar_row)

	var log_panel := PanelContainer.new()
	log_panel.add_theme_stylebox_override("panel", UiKit._box(Color("#0e0a07", 0.85), IRON_EDGE, 3, 6, 1))
	log_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_panel.custom_minimum_size = Vector2(220, SLOT * 2 + SLOT_GAP)
	_log_panel = log_panel
	bar_row.add_child(log_panel)
	var lv := UiKit.vbox(2)
	log_panel.add_child(lv)
	var log_head := UiKit.hbox(2)
	lv.add_child(log_head)
	var log_title := UiKit.label("Chronicle", 13, GILT)
	log_title.add_theme_font_override("font", UiKit.font("title"))
	log_head.add_child(log_title)
	log_head.add_child(UiKit.spacer())
	for f: Array in LOG_FILTERS:
		var fb := _log_button(String(f[1]), _set_log_filter.bind(String(f[0])))
		fb.toggle_mode = true
		fb.button_pressed = f[0] == "all"
		fb.tooltip_text = String(f[2])
		_log_filter_btns[String(f[0])] = fb
		log_head.add_child(fb)
	var big := _log_button("⤢", _toggle_big_log)
	big.tooltip_text = "Open the whole chronicle (L). Hover a hit to see how it came to its number."
	log_head.add_child(big)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	if Game.character != null:
		WordCard.attach(_log, Game.character)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_color_override("default_color", LIGHT)
	for k in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		_log.add_theme_font_size_override(k, 13)
	lv.add_child(_log)

	_hero_slot = CenterContainer.new()
	_hero_slot.custom_minimum_size = Vector2(SLOT * 2 + SLOT_GAP, SLOT * 2 + SLOT_GAP)
	bar_row.add_child(_hero_slot)
	_actions = GridContainer.new()
	_actions.add_theme_constant_override("h_separation", SLOT_GAP)
	_actions.add_theme_constant_override("v_separation", SLOT_GAP)
	bar_row.add_child(_actions)
	var side := UiKit.vbox(6)
	side.custom_minimum_size.x = 132
	_side_col = side
	bar_row.add_child(side)
	for pair in [["Spellbook (K)", _toggle_spellbook], ["Character (T)", _toggle_sheet], ["Speed: %dx" % int(speed), _cycle_speed], ["Flee", _flee]]:
		var b := UiKit.button(Deutsch.ui(Game.character, pair[0]), pair[1], 132)
		b.custom_minimum_size.y = 37
		b.add_theme_font_size_override("font_size", 15)
		side.add_child(b)
		if pair[0].begins_with("Speed"):
			_speed_btn = b
	if player.uses_momentum:
		_momentum_bar = UiKit.bar(UiKit.MOMENTUM_COLOR, 20)
		(_momentum_bar.get_child(0) as Label).add_theme_font_size_override("font_size", 14)
		bar_v.add_child(_momentum_bar)
		_panels[player.id]["momentum"] = _momentum_bar
		_momentum_bar.mouse_filter = Control.MOUSE_FILTER_STOP
		_momentum_bar.tooltip_text = ("Momentum (0-100) fills as the fight goes on: +%d for each hit you land (+%d more on a crit) and " +
			"+%d for each hit you take. Agility makes it fill faster, and a Riposte hit (the attack after Defend) fills it twice as fast.\n" +
			"At 100 your finisher, %s, is ready: it spends all of it.") % [int(BattleEngine.MOMENTUM_ON_HIT),
			int(BattleEngine.MOMENTUM_ON_CRIT), int(BattleEngine.MOMENTUM_ON_TAKEN), GameDB.get_db().get_skill(player.finisher).get("name", "")]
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


## A foe's nameplate in the right-hand column; with more than one foe, clicking it picks the target.
func _add_foe_panel(f: Fighter) -> void:
	var ep := _make_panel(f, f != enemies[0])
	ep.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and enemies.size() > 1:
			_set_target(f))
	_foe_col.add_child(ep)
	for x: Fighter in enemies:
		if not _panels.has(x.id):
			continue
		var root: Control = _panels[x.id]["root"]
		root.mouse_filter = Control.MOUSE_FILTER_STOP if enemies.size() > 1 else Control.MOUSE_FILTER_IGNORE


## The first time you face more than one foe, the chronicle explains how to pick a target (once per install).
func _targeting_tip() -> void:
	if _living_foes() < 2 or bool(VisualSettings.get_value("tip_targeting", false)):
		return
	VisualSettings.set_value("tip_targeting", true)
	_log_line("Tip: your attacks hit the foe marked TARGET. Click a foe or its nameplate, or press Tab, to switch.", LOG_COLORS["gold"], true)


## A boss called a helper (0.45): it runs in from the right edge and gets a nameplate under the others.
func _summon_view(fid: String) -> void:
	var f := engine.get_fighter(fid)
	if f == null or _sprites.has(fid):
		return
	enemies.append(f)
	var sp := ArtFigure.for_fighter(f)
	_arena.add_child(sp)
	_arena.move_child(sp, _target_mark.get_index())
	_sprites[f.id] = sp
	_add_foe_panel(f)
	_place_sprites()
	var to := sp.position
	sp.position = Vector2(_arena.size.x + 80.0, to.y)
	sp.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(sp, "position", to, 0.6 / speed).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(sp, "modulate:a", 1.0, 0.3 / speed)
	_float_text(f.id, _de("Summoned!"), Color("#f0a050"), 24)
	_place_target_mark()


## A helper whose summoner fell runs off the right edge.
func _flee_view(fid: String) -> void:
	_pending_skip.erase(fid)
	var sp: Node2D = _sprites.get(fid)
	if sp == null:
		return
	sp.set("casting", false)
	sp.scale.x = absf(sp.scale.x)   # turn and run
	var tw := create_tween().set_parallel()
	tw.tween_property(sp, "position:x", _arena.size.x + 120.0, 0.9 / speed).set_ease(Tween.EASE_IN)
	tw.tween_property(sp, "modulate:a", 0.0, 0.9 / speed)
	if _panels.has(fid):
		(_panels[fid]["root"] as Control).modulate.a = 0.45


func _cycle_speed() -> void:
	_user_speed = 2.0 if _user_speed == 1.0 else (4.0 if _user_speed == 2.0 else 1.0)
	speed = _user_speed
	_paced = speed
	_speed_btn.text = "Speed: %dx" % int(_user_speed)
	VisualSettings.set_value("battle_speed", _user_speed)


## Sets the playback speed for whose turn it is: "foe", "me" or "" (quick turns from Settings; auto-finish is fastest).
func _pace(who: String) -> void:
	if not is_equal_approx(speed, _paced):
		_user_speed = speed
	var k := 1.0
	if _auto:
		k = 8.0
	elif who == "foe" and VisualSettings.fast_foes():
		k = 4.0
	elif who == "me" and VisualSettings.fast_self():
		k = 3.0
	speed = _user_speed * k
	_paced = speed


## Whether the fight may finish itself: an ordinary fight (no duel, no boss) where every foe is AUTO_GAP+ levels below.
func can_auto() -> bool:
	if not Game.duel.is_empty() or engine == null or engine.over or _auto:
		return false
	for f: Fighter in engine.fighters:
		if f.team != player.team and f.is_alive() and (f.is_boss or f.level > player.level - AUTO_GAP):
			return false
	return true


func _start_auto() -> void:
	if not can_auto():
		return
	_auto = true
	_auto_btn.visible = false
	Game.quick_win = true
	_log_line("%s makes short work of it (full XP and coins; no gear is rolled)." % player.display_name, LOG_COLORS["gold"])
	if _waiting_input:
		action_chosen.emit("__auto__")


## A corner nameplate: level badge, name, health and resource bars, statuses, and (for the enemy) its next move.
## A nameplate. `compact` (the second and third foe in a dungeon room): name, health, statuses and intent only.
func _make_panel(f: Fighter, compact: bool = false) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _iron_box(4 if compact else 8))
	p.custom_minimum_size.x = 420
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row := UiKit.hbox(10)
	p.add_child(row)
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(66, 66)
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	badge.draw.connect(_draw_level_badge.bind(badge, f))
	if compact:
		badge.custom_minimum_size = Vector2(36, 36)
	var v := UiKit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f.team == 0:
		row.add_child(badge)
		row.add_child(v)
	else:
		row.add_child(v)
		row.add_child(badge)
	var head := UiKit.hbox(8)
	v.add_child(head)
	var name_col := f.color.lightened(0.45) if f.is_player else (Color(DEBUFF_COL) if f.is_boss else LIGHT)
	if f.is_player and Game.character != null and Renown.gilded(Game.character):
		name_col = Color("#f2c96a")   # Renown rank 10: Meister
	var name_l := UiKit.label(_de(f.display_name), 15 if compact else 19, name_col)
	name_l.add_theme_font_override("font", UiKit.font("title"))
	name_l.clip_text = true
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tag: String = GameDB.get_db().get_class_def(f.class_id).get("name", "") if f.is_player else ("Boss" if f.is_boss else "")
	var tag_l := UiKit.label(tag, 14, DIM)
	var skip_badge := PanelContainer.new()
	skip_badge.visible = false
	skip_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var skip_label := UiKit.label("", 12, Color("#ffd85a"))
	skip_label.add_theme_font_override("font", UiKit.font("bold"))
	skip_badge.add_child(skip_label)
	var quest_mark: QuestFoeMark = null
	if not f.is_player:
		quest_mark = QuestFoeMark.new()
		quest_mark.visible = false
		quest_mark.mouse_entered.connect(func() -> void:
			if quest_mark.goals != "":
				_set_info("[color=#f2c96a][b]Quest target:[/b][/color]  " + quest_mark.goals))
		quest_mark.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_set_target(f))
	var charges := UiKit.label("", 15, UiKit.GOLD)
	charges.visible = f.charges_max > 0
	if f.team == 0:
		head.add_child(name_l)
		head.add_child(skip_badge)
		head.add_child(charges)
		head.add_child(tag_l)
	else:
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.add_child(tag_l)
		head.add_child(skip_badge)
		head.add_child(charges)
		head.add_child(name_l)
		head.add_child(quest_mark)
	var hp := UiKit.bar(UiKit.HP_COLOR, 14 if compact else 22)
	v.add_child(hp)
	var res: ProgressBar = null
	if not compact:
		res = UiKit.bar(UiKit.RESOURCE_COLORS.get(f.resource_type, UiKit.MUTED), 14)
		v.add_child(res)
	var momentum: ProgressBar = null
	if f.uses_momentum and not f.is_player and not compact:
		momentum = UiKit.bar(UiKit.MOMENTUM_COLOR, 12)
		v.add_child(momentum)
	var status := RichTextLabel.new()
	status.bbcode_enabled = true
	status.fit_content = true
	status.scroll_active = false
	# a fighter often carries enough effects for a second line: its room is kept, so the plate never changes height
	status.custom_minimum_size.y = 0 if compact else 38
	status.add_theme_color_override("default_color", LIGHT)
	status.add_theme_font_size_override("normal_font_size", 13)
	status.add_theme_font_size_override("bold_font_size", 13)
	v.add_child(status)
	var intent_icon: SkillIcon = null
	var intent_text: RichTextLabel = null
	if not f.is_player:
		var irow := UiKit.hbox(8)
		irow.custom_minimum_size.y = 22 if compact else 40   # room for a two-line intent, so the nameplate never changes height
		if compact:   # a pack's minions: the intent shares the name row, to keep the plate slim
			irow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head.add_child(irow)
			head.move_child(irow, 0)
		else:
			v.add_child(irow)
		intent_icon = SkillIcon.new("", 20 if compact else 28)
		irow.add_child(intent_icon)
		intent_text = RichTextLabel.new()
		intent_text.bbcode_enabled = true
		intent_text.fit_content = true
		intent_text.scroll_active = false
		intent_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		intent_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		intent_text.add_theme_color_override("default_color", LIGHT)
		intent_text.add_theme_font_size_override("normal_font_size", 14)
		intent_text.add_theme_font_size_override("bold_font_size", 14)
		irow.add_child(intent_text)
	if not f.is_player:
		p.mouse_entered.connect(func() -> void:
			if engine != null:
				_set_info(_inspect_text(f)))
	_panels[f.id] = {"root": p, "hp": hp, "res": res, "charges": charges, "momentum": momentum, "status": status,
		"intent_icon": intent_icon, "intent_text": intent_text, "tag": tag_l, "base_tag": tag,
		"skip_badge": skip_badge, "skip_label": skip_label, "quest_mark": quest_mark, "compact": compact}
	return p


## Level in a gilt ring, filled with the class colour (players), deep red (bosses) or dark leather (foes).
func _draw_level_badge(ci: Control, f: Fighter) -> void:
	var c := ci.size / 2.0
	var r := minf(c.x, c.y) - 2.0
	var fill := f.color.darkened(0.35) if f.is_player else (Color("#6e1f17") if f.is_boss else Color("#3b2c20"))
	ci.draw_circle(c + Vector2(1, 2), r + 2, Color(0, 0, 0, 0.5))
	ci.draw_circle(c, r + 1, Color("#0e0a07"))
	ci.draw_circle(c, r, GILT)
	ci.draw_circle(c, r - 4, Color("#0e0a07"))
	ci.draw_circle(c, r - 5.5, fill)
	ci.draw_arc(c, r - 9, PI * 1.1, PI * 1.9, 16, Color(1, 1, 1, 0.12), 3.0, true)
	var tf := UiKit.font("title")
	var lv := "LV"
	var ls := tf.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	ci.draw_string(tf, c + Vector2(-ls.x / 2.0, -r * 0.32), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(LIGHT, 0.75))
	var num := str(f.level)
	var ns := tf.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	ci.draw_string_outline(tf, c + Vector2(-ns.x / 2.0, r * 0.52), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 4, Color("#0e0a07"))
	ci.draw_string(tf, c + Vector2(-ns.x / 2.0, r * 0.52), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UiKit.GOLD)


func _place_sprites() -> void:
	if _arena == null or _bottom == null:
		return
	var w := _arena.size.x
	var h := _arena.size.y
	# Feet just above the description strip; the tallest fighter's head stays clear of the nameplates.
	var feet := _bottom.global_position.y - _arena.global_position.y - 16.0
	if feet <= 0.0:
		feet = h * 0.62
	var k := clampf((feet - 150.0) / 150.0, SPRITE_SCALE_MIN, SPRITE_SCALE_MAX)
	# A lone foe stands opposite you; a group spreads out to the right, the first (the leader) nearest.
	var spots := BattleFrame.fighter_spots(enemies.size())
	for f in _all():
		var sp: Node2D = _sprites[f.id]
		var kk := k if (f.team == 0 or enemies.size() == 1) else k * 0.82
		sp.scale = Vector2(1 if f.team == 0 else -1, 1) * kk   # bosses are drawn larger by ArtFigure itself
	_sprites[player.id].position = Vector2(BattleFrame.spot_x(float(spots[0]), w, h), feet)
	for i in enemies.size():
		_sprites[enemies[i].id].position = Vector2(BattleFrame.spot_x(float(spots[i + 1]), w, h), feet + (0.0 if i == 0 else -10.0 * i))
	_place_target_mark()
	_scenery.stand_ratio = (feet + 4.0) / h
	_scenery.ground_ratio = _scenery.stand_ratio - 0.17
	_scenery.cover_to = _bottom.global_position.y - _arena.global_position.y + _bottom.size.y + 24.0
	var fr := BattleFrame.frame(_scenery.scene, k, Vector2(w, h), feet + 4.0, _scenery.cover_to, 3)   # one framing for any group size
	_scenery.zoom = float(fr.get("zoom", 0.0))
	_scenery.frame_stand = float(fr.get("stand", -1.0))
	_scenery.frame_cx = float(fr.get("cx", 640.0))
	_scenery.queue_redraw()



func _build_action_buttons() -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	_info_skill = ""
	for ch in _actions.get_children() + _hero_slot.get_children():
		ch.queue_free()
	var order: Array = []
	for sid in player.action_ids():
		if sid not in ["defend", "use_potion"]:
			order.append(sid)
	order.append_array(["defend", "use_potion"])
	var rest := order.size() - 1
	var cols := maxi(5, ceili(rest / 2.0))
	var gap := 5 if cols >= 9 else SLOT_GAP
	# 0.57: size the squares to the window. The row holds the log (220), the double-size first action (2 squares and a
	# gap), `cols` squares with gaps, the side buttons (132) and four 12 px row gaps, inside 12 px screen margins and
	# the bar's 8 px padding. (Before, a fixed 852 px budget left a level-10 bar 18 px wider than a 1280 screen.)
	var slot_px := bar_slot_px(get_viewport_rect().size.x, cols, gap)
	var bar_h := slot_px * 2 + gap
	_hero_slot.custom_minimum_size = Vector2(bar_h, bar_h)
	if _log_panel != null:
		_log_panel.custom_minimum_size = Vector2(220, bar_h)
	if _side_col != null:
		var side_sep := 5 if slot_px < SLOT else 6
		_side_col.add_theme_constant_override("separation", side_sep)
		var btn_h := floori((bar_h - 3 * side_sep) / 4.0)
		for ch in _side_col.get_children():
			if ch is Button:
				(ch as Button).custom_minimum_size.y = btn_h
	_actions.columns = cols
	_actions.add_theme_constant_override("h_separation", gap)
	_actions.add_theme_constant_override("v_separation", gap)
	for i in order.size():
		var b := _make_action_button(order[i], i, i == 0, slot_px, gap)
		(_hero_slot if i == 0 else _actions).add_child(b)
		_buttons.append(b)
	# Empty sockets fill out the two rows, so the bar keeps its shape at low level.
	for i in _actions.columns * 2 - rest:
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(slot_px, slot_px)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel", UiKit._box(Color("#0e0a07", 0.7), IRON_EDGE, 4, 0, 1))
		_actions.add_child(slot)


## The side of an action square for a bar of `cols` columns in a window `view_w` wide (see _build_action_buttons).
static func bar_slot_px(view_w: float, cols: int, gap: int) -> int:
	var room := view_w - 24.0 - 16.0 - 220.0 - 132.0 - 4 * 12.0
	return clampi(floori((room - cols * gap) / float(cols + 2)), 60, SLOT)


## A square action button: icon, name, hotkey (top left) and cost (top right). The first action gets a double-size one.
func _make_action_button(sid: String, i: int, big: bool, slot_px: int = SLOT, gap: int = SLOT_GAP) -> Button:
	var side := slot_px * 2 + gap if big else slot_px
	var b := Button.new()
	b.custom_minimum_size = Vector2(side, side)
	b.set_meta("skill_id", sid)
	b.set_meta("hotkey", HOTKEYS[i] if i < HOTKEYS.size() else KEY_NONE)
	var normal := UiKit._box(Color("#221912"), Color("#7a5c34"), 5, 0, 2)
	normal.shadow_color = Color(0, 0, 0, 0.45)
	normal.shadow_size = 3
	normal.shadow_offset = Vector2(0, 2)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", UiKit._box(Color("#33261a"), UiKit.GOLD, 5, 0, 2))
	b.add_theme_stylebox_override("pressed", UiKit._box(Color("#140e09"), UiKit.GOLD, 5, 0, 3))
	b.add_theme_stylebox_override("disabled", UiKit._box(Color("#17110c"), Color("#4a3a26"), 5, 0, 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(_on_action_pressed.bind(sid))
	b.mouse_entered.connect(_show_skill_info.bind(sid))
	b.mouse_exited.connect(_leave_skill_info.bind(sid))
	var icon_px := roundi(slot_px * 1.2) if big else roundi(slot_px * 0.475)
	var icon := SkillIcon.new(sid, icon_px)
	icon.position = Vector2((side - icon_px) / 2.0, roundf(side * (0.132 if big else 0.19)))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	var skill_name: String = _de(GameDB.get_db().get_skill(sid).get("name", sid))
	# One line under the icon, shrunk until it fits the square.
	var fsz := 20 if big else (11 if slot_px < SLOT else 12)
	while fsz > 8 and UiKit.font("body").get_string_size(skill_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > side - 8:
		fsz -= 1
	var name_l := UiKit.label(skill_name, fsz, UiKit.BUTTON_TEXT)
	if big:
		name_l.add_theme_font_override("font", UiKit.font("title"))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.add_theme_color_override("font_outline_color", Color("#0e0a07"))
	name_l.add_theme_constant_override("outline_size", 3)
	name_l.clip_text = true
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_h := 28 if (big and slot_px < SLOT) else (30 if big else (19 if slot_px < SLOT else 20))
	name_l.position = Vector2(2, side - name_h - (10 if big else 3))
	name_l.size = Vector2(side - 4, name_h)
	b.add_child(name_l)
	var sub_l := UiKit.label("", 14 if big else 10, UiKit.GOLD)
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sub_l.add_theme_color_override("font_outline_color", Color("#0e0a07"))
	sub_l.add_theme_constant_override("outline_size", 3)
	sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_l.position = Vector2(18, 1)
	sub_l.size = Vector2(side - 22, 16)
	b.add_child(sub_l)
	var key_l := UiKit.label(HOTKEY_LABELS[i] if i < HOTKEY_LABELS.size() else "", 15 if big else 12, UiKit.GOLD)
	key_l.add_theme_font_override("font", UiKit.font("bold"))
	key_l.add_theme_color_override("font_outline_color", Color("#0e0a07"))
	key_l.add_theme_constant_override("outline_size", 3)
	key_l.position = Vector2(5, 0)
	key_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(key_l)
	var glow := ProcGlow.new()
	b.add_child(glow)
	b.set_meta("glow", glow)
	b.set_meta("icon", icon)
	b.set_meta("name_label", name_l)
	b.set_meta("sub_label", sub_l)
	return b


# --------------------------------------------------------------------------- state -> UI

func _all() -> Array:
	return [player] + enemies


## Aims your actions at `f` (a living foe).
func _set_target(f: Fighter) -> void:
	if f == null or not f.is_alive() or engine.over:
		return
	var changed := f != enemy
	enemy = f
	_place_target_mark()
	_update_all()
	if changed:
		Sfx.play("click", -8.0)
		_pulse_target()


## True for the foe your actions aim at, when there is more than one to choose from.
func _is_target(f: Fighter) -> bool:
	return f == enemy and f.is_alive() and _living_foes() > 1 and not engine.over


func _living_foes() -> int:
	return enemies.filter(func(x: Fighter) -> bool: return x.is_alive()).size()


## The foe under the mouse on the field, or null.
func _foe_at(at: Vector2) -> Fighter:
	for f: Fighter in enemies:
		var sp: Node2D = _sprites[f.id]
		var kk := absf(sp.scale.y)
		if f.is_alive() and absf(at.x - sp.position.x) < 70.0 * kk and at.y < sp.position.y + 10.0 and at.y > sp.position.y - 260.0 * kk:
			return f
	return null


## Hovering a foe (with more than one standing) lights it up and shows the hand cursor.
func _set_hover(f: Fighter) -> void:
	if f == _hover:
		return
	if _hover != null and _sprites.has(_hover.id):
		var old: Node2D = _sprites[_hover.id]
		old.modulate = Color(1, 1, 1, old.modulate.a)
	_hover = f
	if f != null:
		var sp: Node2D = _sprites[f.id]
		sp.modulate = Color(1.3, 1.22, 1.0, sp.modulate.a)
		_set_info(_inspect_text(f))
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if f != null else Input.CURSOR_ARROW)


func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


## A quick swell of the target ring, so a new target is noticed.
func _pulse_target() -> void:
	if _target_ring == null:
		return
	_target_ring.scale = Vector2(1.5, 1.5)
	create_tween().tween_property(_target_ring, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _place_target_mark() -> void:
	if _target_mark == null or not _sprites.has(enemy.id):
		return
	var sp: Node2D = _sprites[enemy.id]
	var shown := _is_target(enemy)
	_target_mark.visible = shown
	_target_mark.position = sp.position + Vector2(-10, -(sp as ArtFigure).height() * absf(sp.scale.y) - 14.0)
	if _target_ring != null:
		_target_ring.visible = shown
		_target_ring.position = sp.position + Vector2(0, 4)
		_target_ring.radius = 62.0 * absf(sp.scale.y) / 2.0
	if _target_line != null:
		_target_line.visible = shown
		_target_line.text = "▶ Target: %s  ·  Tab or click a foe to switch" % _de(enemy.display_name)


## The first living foe winding up a move (the one the warning and interrupts are about), or null.
func _caster() -> Fighter:
	for f: Fighter in enemies:
		if f.is_alive() and not f.casting.is_empty():
			return f
	return null


func _update_all() -> void:
	if not enemy.is_alive():
		for f: Fighter in enemies:
			if f.is_alive():
				enemy = f
				if not engine.over and _living_foes() > 1:
					_float_text(f.id, "Target", UiKit.GOLD, 22)
					_pulse_target.call_deferred()
				break
		_place_target_mark()
	for f in _all():
		_update_panel(f)
	_update_buttons()
	_update_warning()
	_update_turn()
	_tip_moments()


func _update_turn() -> void:
	if engine.over or engine.awaiting == null:
		_turn_label.text = ""
	elif engine.awaiting == player:
		_turn_label.text = Deutsch.ui(Game.character, "Your turn")
		_turn_label.add_theme_color_override("font_color", UiKit.GOLD)
	else:
		_turn_label.text = "%s's turn" % _de(engine.awaiting.display_name)
		_turn_label.add_theme_color_override("font_color", Color(DEBUFF_COL))


## Active skip status (`{"id", "turns"}`) on `f`, or `{}` when `f` is free to act.
func _active_skip(f: Fighter) -> Dictionary:
	if not f.is_alive():
		return {}
	var db := GameDB.get_db()
	for s: Dictionary in f.statuses:
		if db.get_status(String(s["id"])).get("kind", "") == "skip":
			return {"id": String(s["id"]), "turns": int(s["turns"])}
	if _pending_skip.has(f.id):
		return _pending_skip[f.id]
	return {}


## Foe that `skill` aims at right now (an interrupt automatically targets a winding-up foe).
func _skill_aim_target(skill: Dictionary) -> Fighter:
	var stops: bool = skill.get("effects", []).any(func(e: Dictionary) -> bool: return e.get("type", "") == "interrupt")
	if stops and _caster() != null:
		return _caster()
	return enemy


func _update_panel(f: Fighter) -> void:
	var p: Dictionary = _panels[f.id]
	UiKit.set_bar(p["hp"], f.hp, f.max_hp, "%d / %d HP" % [f.hp, f.max_hp])
	if p["res"] != null:
		UiKit.set_bar(p["res"], f.resource, f.resource_max, "%d / %d %s" % [int(f.resource), int(f.resource_max), f.resource_name])
	if f.charges_max > 0:
		var pips := ""
		for i in f.charges_max:
			pips += "◆" if i < f.charges else "◇"
		(p["charges"] as Label).text = "%s %s" % [f.charges_name, pips]
	if p["momentum"] != null:
		var fin_ready := f.momentum >= 100.0 and f.finisher != ""
		UiKit.set_bar(p["momentum"], f.momentum, 100, "Momentum %d%s" % [int(f.momentum), " — FINISHER READY" if fin_ready else ""])
	var skip_info := _active_skip(f)
	var sp: ArtFigure = _sprites.get(f.id)
	if sp != null:
		if not f.is_alive() or skip_info.is_empty():
			sp.skip_state = ""
		else:
			sp.skip_state = "frozen" if String(skip_info["id"]) == "frozen" else "stun"
	var skip_badge: PanelContainer = p["skip_badge"]
	if skip_info.is_empty() or not f.is_alive():
		skip_badge.visible = false
	else:
		var is_frozen := String(skip_info["id"]) == "frozen"
		var bcol := Color("#8fe4ff") if is_frozen else Color("#ffd85a")
		var bg := Color("#102736", 0.94) if is_frozen else Color("#2e200b", 0.94)
		var sname: String = _de(GameDB.get_db().get_status(String(skip_info["id"])).get("name", String(skip_info["id"]))).to_upper()
		skip_badge.add_theme_stylebox_override("panel", UiKit._box(bg, bcol, 3, 4, 1))
		var sl: Label = p["skip_label"]
		sl.text = "%s %dt" % [sname, maxi(1, int(skip_info["turns"]))]
		sl.add_theme_color_override("font_color", bcol)
		skip_badge.visible = true
	if not f.is_player:
		var tag_l: Label = p["tag"]
		var base_tag := String(p["base_tag"])
		var hit_pct := engine.hit_chance(player, f, GameDB.get_db().get_skill("strike"))
		var bits: Array[String] = []
		var is_target := _is_target(f)
		if is_target:
			bits.append("◆ TARGET")
		if base_tag != "":
			bits.append(base_tag)
		if f.is_alive() and hit_pct < 95.0:
			bits.append("Hit %d%%" % roundi(hit_pct))
		tag_l.text = " · ".join(bits)
		tag_l.add_theme_color_override("font_color", UiKit.GOLD if is_target else (Color("#f0b468") if f.is_alive() and hit_pct < 95.0 else DIM))
		var root: PanelContainer = p["root"]
		if root.get_meta("targeted", false) != is_target:
			root.set_meta("targeted", is_target)
			var compact: bool = f != enemies[0]
			var box := _iron_box(4 if compact else 8)
			if is_target:
				box.border_color = UiKit.GOLD
				box.set_border_width_all(3)
				box.shadow_color = Color(UiKit.GOLD, 0.35)
				box.shadow_size = 10
			root.add_theme_stylebox_override("panel", box)
		var qmark: QuestFoeMark = p["quest_mark"]
		if qmark != null:
			var qgoals: Array[String] = []
			if f.is_alive() and Game.character != null and Game.duel.is_empty() and not Game.arena:
				var fmap := Game.character.map_id if Game.character.map_id != "" else Game.current_scene
				qgoals = Game.character.quest_foe_goals(f.enemy_id, fmap)
			qmark.visible = not qgoals.is_empty()
			qmark.goals = " · ".join(qgoals)
	var parts: Array = []
	var db := GameDB.get_db()
	for s in f.statuses:
		parts.append(_status_chip(s))
	(p["status"] as RichTextLabel).text = " ".join(parts)
	if p["intent_text"] != null:
		_update_intent(f, p)
	var active := engine.awaiting == f
	(p["root"] as Control).modulate = Color(1.06, 1.06, 1.0) if active else Color(0.93, 0.93, 0.93)
	if not f.is_alive():
		(p["root"] as Control).modulate = Color(0.6, 0.6, 0.6, 0.8)
	elif _is_target(f):
		(p["root"] as Control).modulate = Color(1.08, 1.04, 0.92)   # the target's nameplate is lit


## A status as a chip (0.48): a mark for its kind, the name, stacks or shield left, and turns left; hovering it says
## what it does and who put it there.
## Status icons (0.48.1, tools/make_status_icons.py): by status id first, then by kind; buffs and debuffs fall back to ▲/▼.
const STATUS_ICON_IDS := {"bleed": "bleed", "poison": "poison", "burn": "burn", "consecrated": "holy_fire", "chill": "chill",
	"frozen": "frozen", "stun": "stun", "sundered": "sunder", "judged": "judged", "silenced": "silence", "riposte": "riposte",
	"defending": "defend", "battle_shout": "up", "intimidated": "down", "frenzied": "rage", "enraged": "rage",
	"arcane_surge": "surge", "shield_wall": "hard", "hardened": "hard", "divine_protection": "hard"}
const STATUS_ICON_KINDS := {"absorb": "ward", "immune": "immune", "proc": "proc", "skip": "stun", "silence": "silence",
	"dot": "bleed", "vulnerable": "judged", "damage_taken_mod": "hard", "spell_empower": "surge"}
const STATUS_DIR := "res://assets/art/ui/status/"


static func status_icon(status_id: String, def: Dictionary) -> String:
	var name := String(STATUS_ICON_IDS.get(status_id, STATUS_ICON_KINDS.get(String(def.get("kind", "")), "")))
	if name == "":
		name = "down" if bool(def.get("debuff", false)) else "up"
	return STATUS_DIR + name + ".png"



func _status_chip(s: Dictionary) -> String:
	var def := GameDB.get_db().get_status(String(s["id"]))
	var debuff := bool(def.get("debuff", false))
	var col := DEBUFF_COL if debuff else BUFF_COL
	var txt := "[img=16x16]%s[/img] %s" % [status_icon(String(s["id"]), def), _de(String(def.get("name", s["id"])))]
	if int(s.get("stacks", 1)) > 1:
		txt += " ×%d" % int(s["stacks"])
	if def.get("kind", "") == "absorb":
		txt += " (%d)" % int(s.get("magnitude", 0))
	var lasting := int(s.get("turns", 0)) >= LASTING_TURNS   # 0.68: a boss's own aura lasts the whole fight
	if not lasting:
		txt += " · %d" % int(s.get("turns", 0))
	var tip := "%s: %s" % [String(def.get("name", s["id"])), String(def.get("desc", ""))]
	if def.get("kind", "") == "dot" and float(s.get("magnitude", 0.0)) > 0.0:
		tip += " (%d a turn)" % int(s["magnitude"])
	tip += "\nLasts the whole fight" if lasting else "\n%d turn%s left" % [int(s.get("turns", 0)), "" if int(s.get("turns", 0)) == 1 else "s"]
	var src := engine.get_fighter(String(s.get("source", ""))) if engine != null else null
	if src != null:
		tip += " · from %s" % src.display_name
	return "[hint=\"%s\"][bgcolor=#00000059][color=%s] %s [/color][/bgcolor][/hint]" % [tip.replace("\"", "'"), col, txt]


## What you know about a foe (0.48), shown in the info bar while you hover it or its nameplate: level, rank, armour
## and ward as damage cut, weaknesses, and the moves it has.
## The hero's Moss-Ward share (0.71), for the Inspect card.
func _hero_ward() -> float:
	for f: Fighter in engine.fighters if engine != null else []:
		if f.is_player:
			return f.mod("ash_ward")
	return 0.0


func _inspect_text(f: Fighter) -> String:
	var db := GameDB.get_db()
	var rank := "Boss" if f.is_boss else ("Helper" if f.summoned_by != "" else "Foe")
	var armor := f.get_stat("armor")
	var ward := f.get_stat("ward")
	var parts: Array = ["[b]%s[/b] · Lv %d %s" % [f.display_name, f.level, rank],
		"Armor %d (−%d%% physical) · Ward %d (−%d%% magic)" % [int(armor), roundi(100.0 - 10000.0 / (100.0 + armor)), int(ward), roundi(100.0 - 10000.0 / (100.0 + ward))]]
	var weak: Array = []
	for k: String in f.weaknesses:
		var v := float(f.weaknesses[k])
		weak.append(("[color=#8fd17f]weak to %s +%d%%[/color]" if v > 0.0 else "[color=#e0a060]resists %s %d%%[/color]") % [k, roundi(absf(v) * 100.0)])
	if f.ashen:
		weak.append("[color=#a8c890]ash-born%s[/color]" % (" (your Moss-Ward softens its blows)" if _hero_ward() > 0.0 else ""))
	if not f.immune_to.is_empty():
		weak.append("[color=#e0a060]immune to %s[/color]" % ", ".join(f.immune_to.map(func(s: Variant) -> String:
			return String(db.get_status(String(s)).get("name", s)).to_lower())))
	if not weak.is_empty():
		parts.append(", ".join(weak))
	var g := engine.guard_of(f) if engine != null else null
	if g != null:
		parts.append("[color=#ff9a6a]guarded by %s: takes %d%% less damage until it falls[/color]" % [g.display_name, roundi(BattleEngine.GUARD_CUT * 100.0)])
	if f.guard:
		parts.append("[color=#ff9a6a]guards its master: kill it first[/color]")
	if not f.shell.is_empty():
		var sh := f.get_status(BattleEngine.SHELL_STATUS)
		parts.append("[color=#ff9a6a]shell %d left, %d turn%s to break it[/color]" % [int(sh.get("magnitude", 0)), int(f.shell["turns"]), "" if int(f.shell["turns"]) == 1 else "s"])
	var moves: Array = []
	for sid in f.skills:
		var sk := db.get_skill(String(sid))
		if sk.is_empty() or String(sid) in ["strike", "defend"]:
			continue
		moves.append(_de(String(sk.get("name", sid))) + (" (wind-up)" if sk.has("wind_up") else ""))
	if not moves.is_empty():
		parts.append("Moves: " + ", ".join(moves))
	if not f.phases.is_empty():
		parts.append("[color=#e0a060]changes as it weakens[/color]")
	return "[color=#f2c96a]Inspect:[/color]  " + "  ·  ".join(parts)


## The enemy's announced next move (or the wind-up it is about to release) under its nameplate.
func _update_intent(f: Fighter, p: Dictionary) -> void:
	var db := GameDB.get_db()
	var icon: SkillIcon = p["intent_icon"]
	var label: RichTextLabel = p["intent_text"]
	if not f.is_alive():
		icon.visible = false
		label.text = ""
		return
	var skip_info := _active_skip(f)
	if not skip_info.is_empty():
		icon.visible = false
		var is_frozen := String(skip_info["id"]) == "frozen"
		var scol := "#8fe4ff" if is_frozen else "#ffd85a"
		var word := "Frozen" if is_frozen else "Stunned"
		label.text = "[color=%s][b]%s: loses its turn[/b][/color]" % [scol, _de(word)]
		return
	if f.cornered:
		icon.visible = false
		label.text = "[color=#a89a86]%s[/color] [b]%s[/b]" % [Deutsch.ui(Game.character, "Next:"), "your move"]
		return
	icon.visible = true
	if not f.casting.is_empty():
		var cast := db.get_skill(f.casting["skill"])
		icon.skill_id = f.casting["skill"]
		var what := "heal" if cast.get("target", "enemy") == "self" else "hit"
		label.text = "[color=#f0a050][b]Winding up: %s![/b][/color]" % _de(cast.get("name", "")) \
			+ ("" if bool(p.get("compact", false)) else " The %s lands on its next turn." % what)
		return
	if f.intent == "":
		icon.visible = false
		label.text = ""
		return
	if not f.habits_known:   # 0.69: you haven't learned this foe's habits yet (wind-ups still show above)
		icon.visible = false
		# 0.70.1: a pack's slim nameplate keeps to one line (the hint wrapped it to two, so the stacked plates grew
		# down over the heads of the foes standing under them); the leader's plate and Inspect still explain it.
		var hint := "" if bool(p.get("compact", false)) else "  [color=#8a7d6a]%s[/color]" % _habits_hint(f)
		label.text = "[color=#a89a86]%s[/color] [b]?[/b]%s" % [Deutsch.ui(Game.character, "Next:"), hint] + _shell_line(f)
		return
	var skill := db.get_skill(f.intent)
	icon.skill_id = f.intent
	var txt := "[color=#a89a86]%s[/color] [b]%s[/b]" % [Deutsch.ui(Game.character, "Next:"), _de(skill.get("name", f.intent))]
	if skill.get("wind_up", false):
		txt += "  [color=#f0a050](winds up first)[/color]"
	elif skill.get("target", "enemy") == "self":
		var heals: bool = skill.get("effects", []).any(func(e): return e.get("type", "") == "heal")
		txt += "  [color=#8fd17f](%s)[/color]" % ("heal" if heals else "self buff")
	else:
		var est := engine.estimate_damage(f, player, f.intent)
		if est >= BattleEngine.HEAVY_INTENT_FRAC * player.max_hp:
			txt += "  [color=#ef6a55][b]HEAVY ~%d[/b][/color]" % int(round(est))
		elif est > 0.0:
			txt += "  [color=#a89a86]~%d dmg[/color]" % int(round(est))
		else:
			txt += "  [color=#c99ae6](debuff)[/color]"
	label.text = txt + _shell_line(f)


## 0.50: the shell countdown under a foe's intent ("" without a shell).
func _shell_line(f: Fighter) -> String:
	if f.shell.is_empty():
		return ""
	var sh := f.get_status(BattleEngine.SHELL_STATUS)
	var left := int(f.shell["turns"])
	return ("\n[color=#ffb347][b]Shell %d[/b] · break it in %d turn%s[/color]" % [int(sh.get("magnitude", 0)), left, "" if left == 1 else "s"]) if left > 0 \
		else "\n[color=#ef6a55][b]The shell held: brace yourself![/b][/color]"


## 0.69: why a foe's next move is hidden, and what learns it.
func _habits_hint(f: Fighter) -> String:
	var c := Game.character
	if f.is_boss or c == null:
		return "(watch for its wind-ups)"
	var left := Bestiary.habits_left(c, f.enemy_id)
	if left < 0:
		return "(watch for its wind-ups)"
	return "(win %d more to learn its habits)" % maxi(1, left)


## Big warning under the round banner while the enemy winds up a move, naming the player's counters.
func _update_warning() -> void:
	var caster := _caster()
	if caster == null or engine.over:
		_warning.visible = false
		return
	var db := GameDB.get_db()
	var cast := db.get_skill(caster.casting["skill"])
	var counters: Array = []
	var braces: Array = []
	for sid in player.action_ids():
		var sk := db.get_skill(sid)
		var stops: bool = sk.get("effects", []).any(func(e):
			return e.get("type", "") == "interrupt" or (e.get("type", "") == "apply_status" \
				and db.get_status(e.get("status", "")).get("kind", "") == "skip" and float(e.get("chance", 1.0)) >= 1.0))
		if stops:
			counters.append(_de(sk.get("name", sid)))
		elif "defensive" in sk.get("tags", []) or sid == "frost_barrier":
			braces.append(_de(sk.get("name", sid)))
	var txt := "[center][b]%s is winding up %s![/b]\n" % [_de(caster.display_name), _de(cast.get("name", ""))]
	if cast.get("target", "enemy") == "self":
		txt += "Interrupt it before the heal lands"
		txt += (": [color=#ffd65a]%s[/color]" % " / ".join(counters)) if not counters.is_empty() else "!"
	else:
		var opts: Array = []
		if not counters.is_empty():
			opts.append("interrupt it with [color=#ffd65a]%s[/color]" % " / ".join(counters))
		braces.append(_de("Defend"))
		opts.append("brace with [color=#9fd3e8]%s[/color]" % " / ".join(braces))
		var line := " or ".join(opts)
		txt += line.substr(0, 1).to_upper() + line.substr(1) + "."
	_warning_label.text = txt + "[/center]"
	_warning.visible = true


func _update_buttons() -> void:
	var db := GameDB.get_db()
	var enemy_casting := _caster() != null
	for b in _buttons:
		var base_id: String = b.get_meta("skill_id")
		# Righteous Strike at 3 Holy Power shows (and is) Verdict: same button, new name and icon, glowing.
		var sid := player.resolve_skill(base_id)
		var skill := db.get_skill(sid)
		var check := engine.can_use(player, sid)
		var turned := sid != base_id
		var sub := ""
		var cd := player.cooldown_left(sid)
		if cd > 0:
			sub = "%d turn%s" % [cd, "" if cd == 1 else "s"]
		elif sid == "use_potion":
			sub = "x%d" % int(player.consumables.get("health_potion", 0))
		elif sid == "shot":
			sub = "x%d" % player.shots
		else:
			var cost: Dictionary = skill.get("cost", {})
			if cost.has("resource"):
				sub = "%d %s" % [int(engine.resource_cost(player, skill)), player.resource_name]
			elif cost.has("charges"):
				sub = player.charges_name
			elif cost.has("shots"):
				var ns := int(cost["shots"])
				sub = "%d Shot%s" % [ns, "" if ns == 1 else "s"]
			elif skill.has("momentum_cost"):
				var mc := int(skill["momentum_cost"])
				sub = "Finisher" if mc >= 100 else "%d Mom." % mc
			else:
				sub = "Free"
		var usable: bool = _waiting_input and check["ok"]
		b.disabled = not usable
		var heard := _heard_by(sid)   # 0.68: a listening boss is ready for this move
		(b.get_meta("sub_label") as Label).add_theme_color_override("font_color", Color("#ff7a5a") if heard != "" else UiKit.GOLD)
		var icon: SkillIcon = b.get_meta("icon")
		if icon.skill_id != sid:
			icon.skill_id = sid
			(b.get_meta("name_label") as Label).text = _de(skill.get("name", sid))
		icon.cooldown = cd
		icon.dim = not check["ok"]
		(b.get_meta("sub_label") as Label).text = ("Heard! " + sub) if heard != "" else sub
		var name_l: Label = b.get_meta("name_label")
		name_l.add_theme_color_override("font_color", UiKit.BUTTON_TEXT if check["ok"] else Color("#9a8b73"))
		if skill.has("momentum_cost") and check["ok"]:
			name_l.add_theme_color_override("font_color", UiKit.GOLD)
		var glow: ProcGlow = b.get_meta("glow")
		var interrupts: bool = skill.get("effects", []).any(func(e): return e.get("type", "") == "interrupt")
		if check["ok"] and (turned or not engine.proc_for(player, sid).is_empty()):
			glow.mode = "proc"
			Tips.trigger(Game.character, "proc")
		elif check["ok"] and enemy_casting and interrupts:
			glow.mode = "interrupt"
		else:
			glow.mode = ""
	if _info_skill != "":
		_show_skill_info(_info_skill)   # the numbers follow the fight while the mouse rests on a button


## The name of a living foe that is listening for `sid` ("" if none), see BattleEngine._listen.
func _heard_by(sid: String) -> String:
	for f in _all():
		if f.team != player.team and f.is_alive() and f.cornered and GameDB.get_db().get_skill(sid).get("target", "enemy") == "enemy":
			return f.display_name   # 0.73: he hears everything now
		if f.team != player.team and f.is_alive() and f.listens and f.heard_skill == sid:
			return f.display_name
	return ""


## The one place that says what a hovered thing is (0.73.4): the strip above the action bar. It never covers a button
## and always sits in the same spot, so the actions carry no tooltips of their own. Text too long for its two lines is
## set a little smaller.
func _set_info(bb: String, skill_id: String = "") -> void:
	_info_skill = skill_id
	if _info.text == bb:
		return
	_info.text = bb
	for px in range(INFO_FONT, 10, -1):
		_info.add_theme_font_size_override("normal_font_size", px)
		_info.add_theme_font_size_override("bold_font_size", px)
		if _info.get_content_height() <= INFO_H:
			break


## Line one: what it is and what it will do now (name, cost, cooldown, damage or healing, hit chance, why it can't be
## used). Line two: how it works, and anything that changes it this turn.
func _show_skill_info(base_id: String) -> void:
	var sid := player.resolve_skill(base_id)
	var skill := GameDB.get_db().get_skill(sid)
	var check := engine.can_use(player, sid)
	var english := String(skill.get("name", sid))
	var shown := _de(english)
	var bits: Array[String] = []
	bits.append("[b]%s[/b]" % shown if shown == english else "[b]%s[/b] [color=#a89a86](%s)[/color]" % [shown, english])
	var priced := skill.duplicate(true)
	if (priced.get("cost", {}) as Dictionary).has("resource"):
		priced["cost"]["resource"] = engine.resource_cost(player, skill)
	priced["cooldown"] = 0   # said in words below
	bits.append("[color=#e7c56f]%s[/color]" % UiKit.skill_cost_text(priced, player.resource_name, player.charges_name))
	if int(skill.get("cooldown", 0)) > 0:
		bits.append("[color=#a89a86]%d-turn cooldown[/color]" % int(skill["cooldown"]))
	var aim := _skill_aim_target(skill)
	if String(skill.get("target", "enemy")) == "enemy" and aim != null:
		var est := roundi(engine.estimate_damage(player, aim, sid) * (2.0 if skill.get("wind_up", false) else 1.0))
		var foe := " to %s" % _de(aim.display_name) if _living_foes() > 1 else ""
		if est > 0:
			bits.append("[color=#ffb08a]about %d damage%s[/color]" % [est, foe])
		var hit_pct := engine.hit_chance(player, aim, skill)
		bits.append("[color=%s]%d%% to hit[/color]" % ["#a89a86" if hit_pct >= 95.0 else "#f0b468", roundi(hit_pct)])
	var heals: bool = skill.get("effects", []).any(func(e: Dictionary) -> bool: return e.get("type", "") == "heal")
	if heals:
		bits.append("[color=#9be08a]heals %d[/color]" % engine.estimate_heal(player, sid))
	if not check["ok"]:
		bits.append("[color=#ff7a66][b]%s[/b][/color]" % check["reason"])
	var notes: Array[String] = []
	var heard := _heard_by(sid)
	if heard != "" and enemy.cornered:
		notes.append("[color=#ff7a5a]%s is waiting for it, whatever it is.[/color]" % heard)
	elif heard != "":
		notes.append("[color=#ff7a5a]%s heard this one: aimed at him, it is turned back on you.[/color]" % heard)
	var proc := engine.proc_for(player, sid)
	if not proc.is_empty():
		notes.append("[color=#f2c96a][b]%s:[/b] %s[/color]" % [proc.get("name", ""), proc.get("desc", "")])
	notes.append(battle_desc(String(skill.get("desc", ""))))
	if sid == "defend" and player.mod("riposte_bonus") > 0.0:
		notes.append("[color=#f2c96a]Der stille Zug: your Riposte is +%d%% instead.[/color]" % roundi(
			(float(GameDB.get_db().get_status("riposte").get("pct", 0.4)) + player.mod("riposte_bonus")) * 100.0))
	_set_info("  [color=#6e5a42]·[/color]  ".join(bits) + "\n" + "  ".join(notes), base_id)


## A skill's description as the battle strip says it: without the stat it scales with, since the strip already shows
## the damage itself (the Spellbook keeps that sentence).
static func battle_desc(desc: String) -> String:
	var kept: Array[String] = []
	for part: String in desc.split(". ", false):
		if not part.begins_with("Scales with"):
			kept.append(part.trim_suffix("."))
	return ". ".join(kept) + ("." if not kept.is_empty() else "")


## Back to the hint line once the mouse has left the actions; passing from one button to the next never flashes it.
func _leave_skill_info(base_id: String) -> void:
	if _info_skill != base_id:
		return
	_info_skill = ""
	var left := _info.text
	await get_tree().create_timer(0.4, true, false, true).timeout
	if is_inside_tree() and _info_skill == "" and _info.text == left:
		_set_info(INFO_IDLE)


## German words already counted this fight (each counts once per battle towards "learning" and "known").
var _de_counted: Dictionary = {}


## German reader: a name or label with its German words woven in (plain text).
func _de(text: String) -> String:
	return Deutsch.weave(Game.character, text, false) if Game.character != null else text


func _log_line(text: String, color: String = "", bold: bool = false) -> void:
	if text == "":
		return
	# The battle log joins the reader: German words in their status colours, clickable for the word card.
	var t := Deutsch.weave(Game.character, text, true, true, false, _de_counted) if Game.character != null else text
	if bold:
		t = "[b]%s[/b]" % t
	if color != "":
		t = "[color=%s]%s[/color]" % [color, t]
	var why := String(_log_ev.get("why", "")) if _log_ev.get("type", "") == "damage" else ""
	if why != "":
		t = "[hint=\"%s\"]%s[/hint]" % [why, t]
	var entry := {"t": t, "cat": _log_cat(_log_ev)}
	_log_entries.append(entry)
	if _log_filter == "all" or entry["cat"] == _log_filter or entry["cat"] == "misc":
		_log.append_text(t + "\n")
		if _log_big != null:
			(_log_big.get_meta("text") as RichTextLabel).append_text(t + "\n")


# --------------------------------------------------------------------------- chronicle (0.48)

const LOG_FILTERS := [["all", "All", "Everything"], ["me", "Me", "What you did"], ["foes", "Foes", "What your foes did"],
	["effects", "Effects", "Buffs, debuffs and damage over time"]]
var _log_entries: Array = []
var _log_filter := "all"
var _log_filter_btns: Dictionary = {}
var _log_ev: Dictionary = {}
var _log_big: PanelContainer = null


## Which filter a log line belongs to, from the event being played.
func _log_cat(ev: Dictionary) -> String:
	var t := String(ev.get("type", ""))
	if t in ["status_applied", "status_expired", "cleanse", "immune", "skip"] or ev.get("dot", false):
		return "effects"
	var who := String(ev.get("actor", ev.get("source", "")))
	if who == "":
		return "misc"
	return "me" if player != null and who == player.id else "foes"


func _log_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	b.custom_minimum_size = Vector2(0, 18)
	# 0.57: slim padding. With the theme's 10 px a side the Chronicle's five little buttons needed ~300 px, wider
	# than the 220 px log, and pushed Spellbook / Character / Speed / Flee off a 1280-wide screen at level 10.
	b.add_theme_stylebox_override("normal", UiKit._box(UiKit.WOOD, UiKit.WOOD_DARK, 3, 3, 1))
	b.add_theme_stylebox_override("hover", UiKit._box(UiKit.WOOD.lightened(0.12), GILT, 3, 3, 1))
	b.add_theme_stylebox_override("pressed", UiKit._box(UiKit.WOOD_DARK, GILT, 3, 3, 1))
	b.pressed.connect(cb)
	return b


func _set_log_filter(f: String) -> void:
	_log_filter = f
	for k: String in _log_filter_btns:
		(_log_filter_btns[k] as Button).set_pressed_no_signal(k == f)
	_refill_log(_log)
	if _log_big != null:
		_refill_log(_log_big.get_meta("text"))


func _refill_log(rt: RichTextLabel) -> void:
	rt.clear()
	for e: Dictionary in _log_entries:
		if _log_filter == "all" or e["cat"] == _log_filter or e["cat"] == "misc":
			rt.append_text(String(e["t"]) + "\n")


## The whole chronicle, large, over the arena (L or the ⤢ button).
func _toggle_big_log() -> void:
	if _log_big != null:
		_log_big.queue_free()
		_log_big = null
		return
	_log_big = PanelContainer.new()
	_log_big.add_theme_stylebox_override("panel", UiKit._box(Color("#0e0a07", 0.94), GILT, 3, 12, 2))
	_log_big.custom_minimum_size = Vector2(760, 440)
	_log_big.position = Vector2((get_viewport_rect().size.x - 760.0) / 2.0, 70.0)
	var v := UiKit.vbox(6)
	_log_big.add_child(v)
	var h := UiKit.hbox(8)
	v.add_child(h)
	var title := UiKit.label("Chronicle · %s" % String(LOG_FILTERS.filter(func(f): return f[0] == _log_filter)[0][1]), 18, GILT)
	title.add_theme_font_override("font", UiKit.font("title"))
	h.add_child(title)
	h.add_child(UiKit.spacer())
	h.add_child(UiKit.label("Hover a hit for its numbers", 13, Color("#a89a86")))
	h.add_child(UiKit.button("Close (L)", _toggle_big_log, 110))
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.scroll_following = true
	rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rt.add_theme_color_override("default_color", LIGHT)
	for k in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		rt.add_theme_font_size_override(k, 16)
	if Game.character != null:
		WordCard.attach(rt, Game.character)
	v.add_child(rt)
	_log_big.set_meta("text", rt)
	_overlay_root.add_child(_log_big)
	_refill_log(rt)


# --------------------------------------------------------------------------- first-time tips (0.65)

var tips: TipHost


func _add_tips() -> void:
	var c := Game.character
	if c == null:
		return
	tips = TipHost.new()
	tips.scene = "battle"
	tips.blocked = func() -> bool: return not ((_waiting_input and _spellbook == null) or engine.over)
	tips.anchor_rect = _tip_anchor
	add_child(tips)
	Tips.trigger(c, "battle")
	if not Game.dungeon.is_empty():
		Tips.trigger(c, "dungeon")


func _tip_anchor(anchor: String) -> Rect2:
	match anchor:
		"abilities":
			return _actions.get_global_rect() if _actions != null and _actions.is_visible_in_tree() else Rect2()
		"foe":
			return (_panels[enemy.id]["root"] as Control).get_global_rect() if _panels.has(enemy.id) else Rect2()
		"loot":
			return _loot_btn.get_global_rect() if is_instance_valid(_loot_btn) and _loot_btn.is_visible_in_tree() else Rect2()
	return Rect2()


## The fight's tip moments, after every change on screen.
func _tip_moments() -> void:
	var c := Game.character
	if c == null or not c.tips_on or engine.over:
		return
	if player.is_alive() and player.hp_frac() < 0.4 and int(player.consumables.get("health_potion", 0)) > 0:
		Tips.trigger(c, "low_health")
	for f: Fighter in enemies:
		if f.is_alive() and ((f.intent != "" and f.habits_known) or not f.casting.is_empty()):
			Tips.trigger(c, "intent")
			break


# --------------------------------------------------------------------------- battle loop

func _run_battle() -> void:
	_place_sprites()
	_set_info(INFO_IDLE)
	if not Game.duel.is_empty():
		_duel_intro()
	_add_tips()
	await _play(engine.start())
	_targeting_tip()
	while not engine.over:
		await _play(engine.advance())   # does nothing after a free action (a class defensive): you act again
		if engine.over:
			break
		if engine.awaiting == null:
			continue
		if engine.awaiting.is_player:
			var sid := "__auto__"
			if not _auto:
				_waiting_input = true
				_auto_btn.visible = can_auto()
				_update_all()
				sid = await action_chosen
				_waiting_input = false
				_update_all()
			if sid == "__flee__":
				return
			var aim := enemy
			if sid == "__auto__":
				sid = AutoPilot.choose(engine, player)
				aim = AutoPilot.aim(engine, player)
			# An interrupt goes to whoever is winding up, whatever is targeted.
			var stops: bool = GameDB.get_db().get_skill(sid).get("effects", []).any(func(e): return e.get("type", "") == "interrupt")
			if stops and _caster() != null:
				aim = _caster()
			_pace("me")
			await _play(engine.act(sid, aim.id))
			_pace("")
		else:
			_update_all()
			_pace("foe")
			await _wait(0.35)
			await _play(engine.ai_act())
			_pace("")
	_auto_btn.visible = false
	_auto = false
	_pace("")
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
	p.custom_minimum_size = Vector2(1240, 696)   # 0.73.5: the whole page shows, no scrolling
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
	var sheet := Journal.new("hero", true)   # the same hero screen as on the map, view only
	sheet.closed.connect(_toggle_spellbook)
	_spellbook = sheet
	_overlay_root.add_child(sheet)


func _unhandled_input(event: InputEvent) -> void:
	var mm := event as InputEventMouseMotion
	if mm != null:
		var under := _foe_at(_arena.get_local_mouse_position()) if not engine.over else null
		_set_hover(under if _living_foes() > 1 else null)
		if under != null and _living_foes() <= 1 and under != _inspected:
			_set_info(_inspect_text(under))   # one foe: no highlight or hand, but hovering still inspects it
		_inspected = under
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _living_foes() > 1:
		# Click a foe on the field to aim at it.
		var hit := _foe_at(_arena.get_local_mouse_position())
		if hit != null:
			_set_target(hit)
			get_viewport().set_input_as_handled()
			return
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo:
		return
	if ke.keycode == KEY_T:
		_toggle_sheet()
		get_viewport().set_input_as_handled()
		return
	if ke.keycode == KEY_L:
		_toggle_big_log()
		get_viewport().set_input_as_handled()
		return
	if ke.keycode == KEY_G and _auto_btn != null and _auto_btn.visible:
		_start_auto()
		get_viewport().set_input_as_handled()
		return
	if ke.keycode == KEY_K or (ke.keycode == KEY_ESCAPE and _spellbook != null):
		_toggle_spellbook()
		get_viewport().set_input_as_handled()
		return
	if not _waiting_input or _spellbook != null:
		return
	if ke.keycode == KEY_TAB and enemies.size() > 1:
		var living := enemies.filter(func(f: Fighter) -> bool: return f.is_alive())
		_set_target(living[(living.find(enemy) + 1) % living.size()])
		get_viewport().set_input_as_handled()
		return
	if not (ke.ctrl_pressed or ke.meta_pressed or ke.alt_pressed):
		for b in _buttons:
			if b.get_meta("hotkey") == ke.keycode and not b.disabled:
				_on_action_pressed(b.get_meta("skill_id"))
				get_viewport().set_input_as_handled()
				return


func _flee() -> void:
	if engine.over or not _waiting_input:
		return
	# Fleeing counts as a loss with no penalty except potions already used.
	Game.finish_battle(false, player, true)
	if _waiting_input:
		action_chosen.emit("__flee__")
	if Game.arena:
		Game.arena_report = _report(false, true)
		Game.back_to_playtest()
		return
	if not Game.duel.is_empty():
		Game.back_to_hall()
		return
	Game.goto_world()


## Pauses the turn's playback. Returns at once once the battle screen has left the tree (fled, or the game moved on
## while an animation was still playing; found by the 0.53 fuzz test).
func _wait(seconds: float) -> void:
	if not is_inside_tree():
		return
	if _auto:
		await get_tree().process_frame   # auto-finish: no pauses
		return
	await get_tree().create_timer(seconds / speed).timeout
	while _spellbook != null and is_inside_tree():
		await get_tree().process_frame


## True when these events stun, freeze, stagger or interrupt someone, or skip a turn (0.73.4): the whole exchange is
## then played without screen shake or slow motion. The burst, the shout and the pose carry it.
static func loses_turn(events: Array) -> bool:
	return events.any(func(ev: Dictionary) -> bool:
		if ev.get("type", "") == "status_applied":
			return GameDB.get_db().get_status(String(ev.get("status", ""))).get("kind", "") == "skip"
		return ev.get("type", "") in ["skip", "stagger", "interrupted"])


func _play(events: Array) -> void:
	if _auto:
		_play_instant(events)
		return
	for ev_item: Dictionary in events:
		if ev_item.get("type", "") == "skip":
			_pending_skip[String(ev_item.get("actor", ""))] = {
				"id": String(ev_item.get("status", "stun")),
				"turns": 1,
			}
	_steady = loses_turn(events)
	for i in events.size():
		_tally(events[i])
		await _play_event(events[i], events, i)
	_pending_skip.clear()
	_steady = false
	_skip_banner.visible = false
	_update_all()


## Auto-finish (0.48.1): the events are counted and written to the Chronicle at once; only a fall is shown.
func _play_instant(events: Array) -> void:
	for ev: Dictionary in events:
		_tally(ev)
		_log_ev = ev
		var t := String(ev.get("type", ""))
		if t == "round_start":
			_round_label.text = str(int(ev["round"]))
		if t == "defeated":
			_play_event(ev, events, 0)
			continue
		if t in ["turn_start", "intent", "intent_icon", "skip_badge", "hp_left", "by_skill", "battle_end"] or String(ev.get("text", "")) == "":
			continue
		var col := LOG_COLORS["skill"]
		if t == "round_start":
			col = LOG_COLORS["round"]
		elif t == "damage":
			col = LOG_COLORS["hit_player"] if ev.get("target", "") == player.id else LOG_COLORS["hit_enemy"]
		elif t == "heal":
			col = LOG_COLORS["heal"]
		_log_line(String(ev["text"]), col, t == "use_skill")
	_update_all()


func _play_event(ev: Dictionary, events: Array = [], idx: int = 0) -> void:
	var t: String = ev.get("type", "")
	_log_ev = ev
	match t:
		"round_start":
			_round_label.text = str(int(ev["round"]))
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
			_self_fx_done.clear()
			await _skill_visual(ev, events if not events.is_empty() else [ev], idx)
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
			_float_text(ev["target"], _de(GameDB.get_db().get_status(ev["status"]).get("name", "")) + "!", Color("#ffd65a"), 26)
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
			if ev.get("dot", false):
				_dot_visual(ev)
			else:
				_hit_reaction(ev)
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
			var hsp: ArtFigure = _sprites.get(ev["target"])
			if hsp != null and not _self_fx_done.has(hsp):
				BattleFx.on_self(_fx, _fx.to_local(hsp.global_position), _fx.to_local(hsp.chest_point()), "motes",
					AnimLib.fx("heal"), absf(hsp.scale.y), speed, signf(hsp.scale.x))
				_self_fx_done[hsp] = true
		"status_applied":
			var st_def := GameDB.get_db().get_status(String(ev["status"]))
			if st_def.get("kind", "") == "skip":
				_log_line(ev["text"], LOG_COLORS["debuff"], true)
				var is_frozen := String(ev["status"]) == "frozen"
				var shout := "FROZEN!" if is_frozen else "STUNNED!"
				var scol := Color("#9fe8ff") if is_frozen else Color("#ffd85a")
				_float_text(ev["target"], shout, scol, 34)
				var ssp: ArtFigure = _sprites.get(ev["target"])
				if ssp != null:
					var h_at := _fx.to_local(ssp.head_point())
					var kk := absf(ssp.scale.y)
					if is_frozen:
						BattleFx.impact(_fx, h_at, "frost", {"color": "#7fd8ff", "core": "#ebfbff", "big": true}, kk, speed)
						BattleFx.ground(_fx, _fx.to_local(ssp.global_position), _fx.to_local(ssp.chest_point()), "ice",
							{"color": "#7fd8ff", "core": "#ebfbff"}, kk, speed)
					else:
						BattleFx.impact(_fx, h_at, "stun", {"color": "#ffd85a", "core": "#fff6c8", "big": true}, kk, speed)
				_play_skip_sound(is_frozen, true)
				_update_all()   # 0.56: no screen shake or hit-stop here: the burst and the shout carry it
			else:
				_log_line(ev["text"], LOG_COLORS["debuff"] if ev.get("debuff", false) else LOG_COLORS["buff"])
				_float_text(ev["target"], _de(st_def.get("name", "")),
					Color("#ffb0a0") if ev.get("debuff", false) else Color("#b8f0b0"), 17)
				if ev.get("debuff", false):
					Sfx.play("debuff", -5.0)
		"status_expired":
			_pending_skip.erase(String(ev.get("target", "")))
			_log_line(ev["text"], LOG_COLORS["faded"])
		"skip":
			var is_frozen := String(ev.get("status", "stun")) == "frozen"
			var scol := Color("#8fe4ff") if is_frozen else Color("#ffd85a")
			var bg := Color("#102736", 0.94) if is_frozen else Color("#2e200b", 0.94)
			_log_line(ev["text"], LOG_COLORS["debuff"], true)
			_skip_banner.add_theme_stylebox_override("panel", UiKit._box(bg, scol, 4, 10, 2))
			_skip_banner_label.text = _de(String(ev["text"]))
			_skip_banner_label.add_theme_color_override("font_color", scol)
			_skip_banner.visible = true
			_float_text(ev["actor"], _de("Loses turn!"), scol, 24)
			var sk_sp: ArtFigure = _sprites.get(ev["actor"])
			if sk_sp != null:
				BattleFx.impact(_fx, _fx.to_local(sk_sp.head_point()), "frost" if is_frozen else "stun",
					{"color": scol.to_html(false), "core": "#ffffff"}, absf(sk_sp.scale.y), speed)
			_play_skip_sound(is_frozen, false)
			_update_all()
			await _wait(float(EVENT_DELAY["skip"]))
			_pending_skip.erase(String(ev["actor"]))
			_skip_banner.visible = false
			_update_all()
			return
		"interrupted":
			_log_line(ev["text"], LOG_COLORS["good"], true)
			_sprites[ev["target"]].casting = false
			_float_text(ev["target"], "Interrupted!", Color("#b8f0b0"), 26)
			var isp: ArtFigure = _sprites.get(ev["target"])
			if isp != null:
				BattleFx.impact(_fx, _fx.to_local(isp.head_point()), "stun", {}, absf(isp.scale.y), speed)
			Sfx.play("interrupt")
		"dodge":
			_log_line(ev["text"], LOG_COLORS["gold"])
			Sfx.play("block", -6.0)
			_float_text(ev["target"], "Dodged", Color("#e0d4c0"), 22)
			var dsp: ArtFigure = _sprites.get(ev["target"])
			if dsp != null and not dsp.is_playing():
				dsp.play_clip(AnimLib.react("evade", dsp.family()), speed)
		"miss":
			_log_line(ev["text"], LOG_COLORS["faded"])
			Sfx.play("swing", -3.0, 0.08, 1.28)
			_float_text(ev["target"], _de("Miss"), Color("#dfd3be"), 26)
		"immune":
			_log_line(ev["text"], LOG_COLORS["gold"])
			Sfx.play("block", -3.0)
			_float_text(ev["target"], "Immune", Color("#f2c14e"), 22)
		"defeated":
			_pending_skip.erase(String(ev["target"]))
			_log_line(ev["text"], LOG_COLORS["bad"], true)
			var sp = _sprites[ev["target"]]
			sp.casting = false
			sp.play_death(speed)
		"summon":
			_log_line(ev["text"], LOG_COLORS["windup"], true)
			Sfx.play("phase", -4.0)
			_summon_view(String(ev["target"]))
			_targeting_tip()
		"flee":
			_log_line(ev["text"], LOG_COLORS["good"])
			_flee_view(String(ev["target"]))
		"phase", "shell":
			_log_line(ev["text"], LOG_COLORS["windup"], true)
			var gf := engine.get_fighter(String(ev.get("target", "")))
			if gf != null and gf.guard and gf.is_alive():   # a guard steps in: aim at it (Tab switches back)
				_set_target(gf)
			_screen_flash(Color(1.0, 0.4, 0.2, 0.35))
			Sfx.play("phase" if t == "phase" else "shield")
			_shake(12.0 if t == "phase" else 6.0)
		"read":   # 0.68: Zark heard your last move
			_log_line(ev["text"], LOG_COLORS["windup"], true)
			if String(ev.get("skill", "")) != "":
				_float_text(ev["actor"], "Alle hören mit!", Color("#ff9a6a"), 22)
		"counter":
			_log_line(ev["text"], LOG_COLORS["bad"], true)
			_float_text(ev["actor"], "Gekontert!", Color("#ff6a4a"), 26)
			Sfx.play("shield")
			_shake(8.0)
		"corner":   # 0.73: he can't be beaten by force; the board the Prior showed you goes up
			_log_line(ev["text"], LOG_COLORS["windup"], true)
			_corner_board.fen = String(engine.get_fighter(String(ev["target"])).zugzwang.get("board", ""))
			_corner_board.visible = _corner_board.fen != ""
			for f: Fighter in enemies:   # his helpers have run: their nameplates make room for the board
				if f.id != String(ev["target"]) and not f.is_alive() and _panels.has(f.id):
					(_panels[f.id]["root"] as Control).visible = false
			_corner_say(String(ev["text"]))
			_screen_flash(Color(0.1, 0.12, 0.3, 0.5))
			Sfx.play("bell", -8.0, 0.0, 0.8)
		"waits":
			_log_line(ev["text"], LOG_COLORS["windup"], true)
			if String(ev.get("hint", "")) != "":
				_corner_say(String(ev["text"]))
			_float_text(ev["actor"], "...", Color("#e8dcc0"), 34)
		"zugzwang":
			_log_line(ev["text"], LOG_COLORS["gold"], true)
			_corner_say(String(ev["text"]))
			await _wait(1.2)
			_corner_board.play(String(engine.get_fighter(String(ev["target"])).zugzwang.get("losing", "")))
			await _wait(1.6)
			_zugzwang_title()
			_screen_flash(Color(1.0, 0.9, 0.6, 0.8))
			Sfx.play("bell", 2.0, 0.0, 0.6)
			Sfx.play("crit")
			_shake(16.0)
			await _wait(1.9)
		"stagger":
			_log_line(ev["text"], LOG_COLORS["gold"], true)
			_screen_flash(Color(1.0, 0.85, 0.4, 0.3))
			Sfx.play("crit")
		"momentum_full":
			_log_line(ev["text"], LOG_COLORS["gold"], true)
			if ev["target"] == player.id:
				Sfx.play("buff")
		"battle_end":
			_log_line(ev["text"], LOG_COLORS["good"] if engine.winner_team == 0 else LOG_COLORS["bad"], true)
			Sfx.play("victory" if engine.winner_team == 0 else "defeat")
			for f in _all():
				if f.is_alive() and f.team == engine.winner_team:
					_sprites[f.id].play_clip(AnimLib.react("victory", _sprites[f.id].family()), speed)
		_:
			_log_line(ev.get("text", ""))
	_update_all()
	var d: float = EVENT_DELAY.get(t, 0.0)
	if d > 0.0:
		await _wait(d)


# --------------------------------------------------------------------------- animation (data/anims.json, BattleFx)

## What followed a skill use: did it hit its target, was it dodged, blocked, a crit; did it heal its user instead.
func _outcome(events: Array, idx: int, ev: Dictionary) -> Dictionary:
	var o := {"hit": false, "dodge": false, "miss": false, "block": false, "crit": false, "heal_self": false, "immune": false}
	for j in range(idx + 1, events.size()):
		var e: Dictionary = events[j]
		var ty: String = e.get("type", "")
		if ty in ["use_skill", "turn_start", "round_start", "cast_start"]:
			break
		if e.get("target", "") != ev["target"] and not (ty == "heal" and e.get("target", "") == ev["actor"]):
			continue
		match ty:
			"damage":
				if not e.get("dot", false) and e.get("source", "") == ev["actor"]:
					o["hit"] = true
					o["crit"] = o["crit"] or e.get("crit", false)
					o["block"] = o["block"] or e.get("blocked", false) or e.get("deflected", false)
			"dodge":
				o["dodge"] = true
			"miss":
				o["miss"] = true
			"immune":
				o["immune"] = true
			"heal":
				if e.get("target", "") == ev["actor"]:
					o["heal_self"] = true
	return o


## Plays a skill: the user's clip, a dash for melee, the weapon trail, the spell's glow, projectiles, beams and strikes,
## and the impact on the target. Returns once the first blow lands (the damage numbers follow); later hits of a
## multi-hit skill land while those play.
func _skill_visual(ev: Dictionary, events: Array, idx: int) -> void:
	var actor_sp: ArtFigure = _sprites[ev["actor"]]
	var self_target: bool = ev["actor"] == ev["target"]
	var target_sp: ArtFigure = _sprites.get(ev["target"], actor_sp)
	var sid: String = ev["skill"]
	var skill := GameDB.get_db().get_skill(sid)
	var look := AnimLib.for_skill(sid, skill, actor_sp.weapon_kind(), actor_sp.rig_id)
	if "ranged" in skill.get("tags", []) and String(ev.get("ranged_type", "")) != "":
		look = AnimLib.shot_look(String(ev.get("ranged_type", "")), look)
	var fx: Dictionary = look["fx"]
	var out := _outcome(events, idx, ev)
	var k := absf(actor_sp.scale.y)
	var d := signf(target_sp.position.x - actor_sp.position.x) if not self_target else signf(actor_sp.scale.x)
	if d == 0.0:
		d = 1.0
	var info := actor_sp.play_clip(look["clip"], speed)
	var hits: Array = info["hits"]
	if hits.is_empty():
		hits = [float(info["len"]) * 0.4]
	var first: float = hits[0]
	# A glow in the hand while a spell gathers (not for arrows, stones and spit).
	var thrown: bool = String(fx.get("proj", "")) in ["arrow", "rock", "blob", "hammer"]
	var magic: bool = "spell" in skill.get("tags", [])
	for e: Dictionary in skill.get("effects", []):
		magic = magic or String(e.get("kind", "")) in ["magic", "holy"]
	if magic and not thrown and (fx.has("proj") or fx.has("beam") or fx.has("sky") or fx.has("ground")) and first > 0.08 / speed:
		BattleFx.hand_glow(_fx, actor_sp, fx, k, speed, first)
	var trail: Array = info["trail"]
	if trail.size() == 2:
		var tc := Color(String(fx.get("color", "#f4ead0")))
		BattleFx.trail(_fx, actor_sp, trail[0], trail[1], tc.lerp(Color.WHITE, 0.35), k, speed)
	if bool(info["dash"]) and not self_target:
		var start := actor_sp.position
		var gap := 125.0 * k * (1.25 if target_sp.is_boss else 1.0) * (0.45 if out["miss"] else 1.0)
		var reach := maxf(absf(target_sp.position.x - start.x) - gap, 0.0)
		var last: float = hits[hits.size() - 1]
		var tw := create_tween()
		tw.tween_property(actor_sp, "position", start + Vector2(d * reach, 0), maxf(first - 0.03 / speed, 0.04)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tw.tween_interval(last - first + 0.14 / speed)
		tw.tween_property(actor_sp, "position", start, 0.24 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# When each release happens: one per clip hit, or more for many projectiles.
	var releases: Array = []
	var n := maxi(int(look["count"]), 1) if fx.has("proj") else (hits.size() if fx.has("melee") else 1)
	for i in n:
		releases.append(hits[i] if i < hits.size() else float(hits[hits.size() - 1]) + (i - hits.size() + 1) * 0.13 / speed)
	var state := {"landed": false}
	for i in releases.size():
		_release(float(releases[i]), i, actor_sp, target_sp, fx, look, out, info, k, d, self_target, state)
	var limit := Time.get_ticks_msec() + int((first + 2.0) * 1000.0)
	while not state["landed"] and Time.get_ticks_msec() < limit and is_inside_tree():
		await get_tree().process_frame


## One release of a skill after `delay`: a projectile, beam, strike from above, ground effect, aura or melee blow,
## then the mark it leaves on the target.
func _release(delay: float, i: int, actor_sp: ArtFigure, target_sp: ArtFigure, fx: Dictionary, look: Dictionary, out: Dictionary,
		info: Dictionary, k: float, d: float, self_target: bool, state: Dictionary) -> void:
	if delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(delay).timeout
	if not is_inside_tree() or not is_instance_valid(actor_sp) or not is_instance_valid(target_sp):
		state["landed"] = true
		return
	var hand := _fx.to_local(actor_sp.hand_point())
	var chest := _fx.to_local(target_sp.chest_point())
	var feet := _fx.to_local(target_sp.global_position)
	if i == 0 and fx.has("flash"):
		_screen_flash(Color(Color(String(fx["flash"])), 0.22))
	if i == 0 and fx.has("ground_at_actor"):
		BattleFx.ground(_fx, _fx.to_local(actor_sp.global_position), hand, String(fx["ground_at_actor"]), fx, k, speed)
	if self_target or (out["heal_self"] and not out["hit"] and not out["dodge"] and not out["miss"]):
		var style := String(fx.get("self", "motes"))
		var sfx := fx if fx.has("self") else AnimLib.fx("holy_heal")
		var node := BattleFx.on_self(_fx, _fx.to_local(actor_sp.global_position), _fx.to_local(actor_sp.chest_point()), style, sfx, k, speed, d)
		_self_fx_done[actor_sp] = true
		if style == "gather":
			await node.arrived
		state["landed"] = true
		return
	if out["dodge"]:
		chest += Vector2(d * 110.0 * k, -10.0 * k)
	elif out["miss"]:
		chest += Vector2(d * 125.0 * k, -12.0 * k)
	if fx.has("self"):
		BattleFx.on_self(_fx, _fx.to_local(actor_sp.global_position), _fx.to_local(actor_sp.chest_point()), String(fx["self"]), fx, k, speed, d)
	var node: BattleFx = null
	if fx.has("proj"):
		node = BattleFx.projectile(_fx, hand, chest, String(fx["proj"]), fx, k, speed)
	elif fx.has("beam"):
		node = BattleFx.beam(_fx, hand, chest, String(fx["beam"]), fx, k, speed)
	if fx.has("sky") and i == 0:
		var sky := BattleFx.sky(_fx, feet, chest, String(fx["sky"]), fx, k, speed)
		if node == null:
			node = sky
	if fx.has("ground") and i == 0:
		var gr := BattleFx.ground(_fx, feet, chest, String(fx["ground"]), fx, k, speed)
		if node == null:
			node = gr
	if node != null:
		await node.arrived
	if not is_inside_tree() or not is_instance_valid(target_sp):
		state["landed"] = true
		return
	if out["hit"]:
		var style := String(fx.get("impact", ""))
		if fx.has("melee"):
			style = String(fx["melee"])
			if style == "auto":
				style = String(look["impact"])
			if fx.has("impact") and i == 0:
				BattleFx.impact(_fx, _fx.to_local(target_sp.chest_point()), String(fx["impact"]), fx, k, speed, d)
		if style != "":
			BattleFx.impact(_fx, _fx.to_local(target_sp.chest_point()), style, fx, k, speed, d)
		if i == 0:
			if float(info["shake"]) > 0.0:
				_shake(float(info["shake"]))
			if float(info["stop"]) > 0.0 and not out["crit"]:
				_hit_stop(float(info["stop"]))
	elif out["dodge"] and i == 0:
		target_sp.play_clip(AnimLib.react("evade", target_sp.family()), speed)
	elif out["miss"] and i == 0 and fx.has("melee"):
		var pass_at := _fx.to_local(target_sp.chest_point()) + Vector2(d * 48.0 * k, -8.0 * k)
		BattleFx.impact(_fx, pass_at, "pierce", {"color": "#e8dcc4", "core": "#fffaf0", "size": 0.9}, k, speed, d)
	state["landed"] = true


## The mark a damage-over-time tick leaves (burning embers, poison bubbles, a bleed...).
func _dot_visual(ev: Dictionary) -> void:
	var sp: ArtFigure = _sprites.get(ev["target"])
	if sp == null:
		return
	sp.flash_hit(speed, 0.45)
	var dfx := AnimLib.dot_fx(String(ev.get("status", "")))
	if dfx.is_empty():
		return
	var at := _fx.to_local(sp.chest_point()).lerp(_fx.to_local(sp.global_position), 0.25)
	BattleFx.impact(_fx, at, String(dfx["impact"]), dfx, absf(sp.scale.y), speed, 1.0)


## A target's reaction to a blow: flinch, stagger on a big hit, raise the guard on a block.
func _hit_reaction(ev: Dictionary) -> void:
	var sp: ArtFigure = _sprites.get(ev["target"])
	if sp == null:
		return
	if ev.get("blocked", false) or ev.get("deflected", false):
		sp.play_clip(AnimLib.react("block", sp.family()), speed)
		sp.flash_hit(speed, 0.3)
		var d := -signf(sp.scale.x)
		BattleFx.impact(_fx, _fx.to_local(sp.chest_point()) + Vector2(-d * 26.0, 0) * absf(sp.scale.y), "burst",
			{"color": "#ffd060", "core": "#fff4c0"}, absf(sp.scale.y), speed, d)
		return
	var f := engine.get_fighter(ev["target"])
	var heavy: bool = ev.get("crit", false) or (f != null and int(ev["amount"]) >= int(f.max_hp * 0.15))
	sp.play_hit(speed, heavy)


func _skill_sound(sid: String, melee: bool, self_target: bool) -> String:
	if SKILL_SOUNDS.has(sid):
		return SKILL_SOUNDS[sid]
	var snd: String = GameDB.get_db().get_skill(sid).get("sound", "")
	if snd != "":
		return snd   # spec skills name their sound in data/specs.json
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


## Distinct layered sound for Stunned (heavy bell-thud) and Frozen (crystalline ice lock) using existing generated SFX.
func _play_skip_sound(is_frozen: bool, landed: bool) -> void:
	if is_frozen:
		Sfx.play("frost", -1.0 if landed else -4.0, 0.03, 0.88 if landed else 1.08)
		if landed:
			Sfx.play("shield", -3.0, 0.03, 1.35)
	else:
		Sfx.play("block", -1.0 if landed else -5.0, 0.04, 0.72 if landed else 0.84)
		Sfx.play("proc", -3.5 if landed else -6.5, 0.04, 0.78 if landed else 0.92)


## Rattles the battlefield (backdrop, fighters, effects) like a camera knock; the HUD, bars and log stay still.
## 0.56: one shake at a time (a new one replaces the old), a smooth fading wobble, and on real time, so a hit-stop's
## slow motion can't freeze the field part-way out of place.
func _shake(strength: float) -> void:
	if not VisualSettings.shake_on() or _scenery == null or _still():
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	var amp := minf(strength * SHAKE_GAIN, SHAKE_MAX)
	var dir := Vector2.from_angle(randf() * TAU)
	_shake_tween = create_tween().set_ignore_time_scale(true)
	_shake_tween.tween_method(func(t: float) -> void:
		var off := dir * amp * (1.0 - t) * sin(t * TAU * 2.5) + dir.orthogonal() * amp * 0.35 * (1.0 - t) * sin(t * TAU * 1.7)
		_set_field_offset(off.round()), 0.0, 1.0, SHAKE_TIME)
	_shake_tween.tween_callback(_set_field_offset.bind(Vector2.ZERO))


## No knocks while anyone is being stunned, or stands stunned or frozen.
func _still() -> bool:
	return _steady or not _pending_skip.is_empty() or _all().any(func(f: Fighter) -> bool:
		return f != null and f.is_alive() and not _active_skip(f).is_empty())


func _set_field_offset(off: Vector2) -> void:
	if is_instance_valid(_scenery):
		_scenery.position = off
	if is_instance_valid(_arena):
		_arena.position = off


## A heartbeat of slow motion on big hits.
func _hit_stop(seconds: float) -> void:
	if _hit_stopping or _still() or not is_inside_tree():   # fled as the blow landed: no timer would end the slow motion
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
	l.position = sp.position + Vector2(-30 + randf_range(-20, 20), -135 * absf(sp.scale.y) * (1.2 if sp.is_boss else 1.0))
	_arena.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y - 60, 1.0 / speed)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.0 / speed).set_delay(0.4 / speed)
	tw.tween_callback(l.queue_free)


## 0.73: the Prior's board and a few lines beside it, shown while a boss stands cornered.
func _build_corner() -> void:
	_corner_panel = Brand.panel("card")
	_corner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner_panel.visible = false
	_foe_col.add_child(_corner_panel)
	var h := UiKit.hbox(12)
	_corner_panel.add_child(h)
	_corner_board = ChessBoard.create(21.0)
	_corner_board.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_corner_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_corner_board)
	_corner_label = RichTextLabel.new()
	_corner_label.bbcode_enabled = true
	_corner_label.scroll_active = false
	_corner_label.custom_minimum_size = Vector2(196, _corner_board.side_px())   # one size, so new words move nothing
	_corner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_corner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner_label.add_theme_font_size_override("normal_font_size", 15)
	_corner_label.add_theme_color_override("default_color", Brand.SOOT)
	h.add_child(_corner_label)


func _corner_say(text: String) -> void:
	_corner_label.text = _de(text)
	_corner_panel.visible = true


## 0.73: the word itself, once, in the logo's letters.
func _zugzwang_title() -> void:
	var l := Brand.title("Zugzwang", 120, Color("#f6e6c0"))
	l.add_theme_color_override("font_outline_color", Color("#1b1815"))
	l.add_theme_constant_override("outline_size", 18)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.offset_right = -220.0   # over the fighters, clear of the board on the right
	l.modulate.a = 0.0
	_overlay_root.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.5 / speed)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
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
	var foe_level := 0
	for f: Fighter in enemies:
		foe_level = maxi(foe_level, f.level)
	Game.last_fight = {"foe_level": foe_level, "potions": player.consumable_uses, "rounds": engine.round_num,
		"hp_lost": float(_start_hp - player.hp) / maxf(1.0, player.max_hp)}
	var result := Game.finish_battle(won, player)
	if Game.arena:
		Game.arena_report = _report(won, false)
	if _spellbook != null:
		_toggle_spellbook()
	if won and int(result.get("levels_gained", 0)) > 0 and is_inside_tree():   # 0.73.5: the moment first, then the spoils
		var me: ArtFigure = _sprites[player.id]
		var moment := LevelUp.play(me, me.height() * absf(me.scale.y), Game.character, int(result["new_level"]) - int(result["levels_gained"]))
		moment.skippable = true
		await moment.done
		if not is_inside_tree():
			return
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
	if result.get("fallen", false):
		_show_fallen(v)
		return
	if result.get("duel", false):
		_show_duel_result(v, won, result)
		return
	var title := UiKit.label(Deutsch.ui(Game.character, "Victory" if won else "Defeat"), 44, UiKit.GOOD if won else UiKit.BAD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	p.custom_minimum_size.x = 560
	var rep := RichTextLabel.new()
	rep.bbcode_enabled = true
	rep.fit_content = true
	rep.scroll_active = false
	rep.add_theme_font_size_override("normal_font_size", 14)
	rep.add_theme_font_size_override("bold_font_size", 14)
	rep.add_theme_color_override("default_color", UiKit.TEXT)
	rep.text = _report_text(won)
	if won:
		var at_cap := Game.character.level >= CharacterData.MAX_LEVEL and int(result["levels_gained"]) == 0
		v.add_child(UiKit.label(("+%d renown" if at_cap else "+%d XP") % int(result["xp"]), 18))
		if int(result.get("renown_ranks", 0)) > 0:
			Sfx.play("rank_up")
			var rk := Renown.rank_of(Game.character)
			v.add_child(UiKit.label("RENOWN RANK %d: %s" % [rk, Renown.RANKS[rk - 1]["name"]], 20, UiKit.GOOD))
			v.add_child(UiKit.wrap_label(String(Renown.RANKS[rk - 1]["reward"]), 14, UiKit.TEXT))
		if result.has("habits"):   # 0.69 earned intent
			v.add_child(UiKit.wrap_label("◆ You've learned the %s's habits: from now on its next move shows in a fight." % String(result["habits"]), 15, UiKit.GOOD))
		if int(result["levels_gained"]) > 0:
			v.add_child(UiKit.label("LEVEL UP! You are now level %d." % int(result["new_level"]), 20, UiKit.GOOD))
			v.add_child(UiKit.wrap_label("A new talent point and attribute points: press T on the map to choose your next ability.", 14, UiKit.TEXT))
		if not Game.character.unclaimed.is_empty():
			_glint = Glint.new()
			_glint.position = _sprites[enemies[0].id].position + Vector2(0, -40)
			_arena.add_child(_glint)
			_loot_btn = UiKit.button("✦ Loot %s" % (enemies[0].display_name if _lootable_count() == 1 else "the fallen"), _open_loot, 260)
			Tips.trigger(Game.character, "loot")
			v.add_child(_loot_btn)
			v.add_child(UiKit.label("Whatever you leave is gathered into your bag when you go on.", 12, UiKit.MUTED))
		else:
			v.add_child(UiKit.label("Nothing to loot.", 15, UiKit.MUTED))
	else:
		v.add_child(UiKit.wrap_label("You were defeated and limp away with a quarter of your health. No XP was lost.", 15, UiKit.TEXT))
	_rule_line(v)
	v.add_child(rep)
	var dg: Dictionary = result.get("dungeon", {})
	if not dg.is_empty():
		_rule_line(v)
		if dg.get("cleared", false):
			v.add_child(UiKit.label("%s cleared!%s" % [dg["name"], ("  Tier " + String(Delve.tier_def(int(dg.get("tier", 0)))["name"])) if int(dg.get("tier", 0)) > 0 else ""], 22, UiKit.GOLD))
			var tp: Dictionary = dg.get("tier_pay", {})
			if not tp.is_empty():
				var item_name := String(GameDB.get_db().get_item(String(tp["item"])).get("name", "")) if String(tp.get("item", "")) != "" else ""
				v.add_child(UiKit.wrap_label("+%d coins · +%d Marken · +%d %s%s%s" % [int(tp["credits"]), int(tp["marken"]), int(tp["renown"]), "renown" if Game.character.level >= CharacterData.MAX_LEVEL else "XP",
					("  ·  first clear of this tier: " + item_name) if item_name != "" else "",
					("  ·  tier %s is open" % Delve.tier_def(int(dg["tier"]) + 1)["name"]) if bool(tp.get("first", false)) and int(dg["tier"]) < Delve.MAX_TIER else ""], 15, UiKit.GOOD))
				if String(tp.get("set_item", "")) != "":
					var si := GameDB.get_db().get_item(String(tp["set_item"]))
					v.add_child(UiKit.label("Set piece: %s  (%s)" % [si.get("name", ""), GearSets.def(GearSets.set_of(si)).get("name", "")], 17, UiKit.RARITY_COLORS["epic"]))
			var fc: Dictionary = dg.get("first_clear", {})
			if not fc.is_empty():
				var names: Array = (fc.get("items", []) as Array).map(func(i): return GameDB.get_db().get_item(String(i)).get("name", i))
				v.add_child(UiKit.wrap_label("First clear: +%d coins%s." % [int(fc.get("credits", 0)),
					(" and " + ", ".join(names)) if not names.is_empty() else ""], 15, UiKit.GOOD))
		else:
			v.add_child(UiKit.label("Room %d of %d cleared. Next: %s" % [int(dg["done"]), int(dg["rooms"]), dg["next"]], 17, UiKit.GOLD))
			var br := Delve.breather(Game.character, int(Game.dungeon.get("tier", 0))) if int(Game.dungeon.get("tier", 0)) > 0 else Renown.breather(Game.character)
			v.add_child(UiKit.wrap_label(String(dg.get("next_text", "")) + ("\nYour health and mana carry over, with a short breather (+%d%%) before the next room." % roundi(br * 100) if br > 0.0 else "\nNo breather at this tier: your health and mana carry over as they are."), 14, UiKit.TEXT))
	elif not won and not Game.dungeon.is_empty():
		v.add_child(UiKit.wrap_label("The delve ends here. Retry this room, or climb out and start again from the top.", 14, UiKit.TEXT))
	var buttons := UiKit.hbox(10)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(buttons)
	if won and not dg.is_empty() and not dg.get("cleared", false):
		buttons.add_child(UiKit.button("Press on", _press_on, 160))
		buttons.add_child(UiKit.button("Climb out", _continue, 160))
		return
	if not won:
		buttons.add_child(UiKit.button(Deutsch.ui(Game.character, "Retry"), Game.retry_battle, 140))
	elif Deutsch.is_on(Game.character) and not _de_counted.is_empty():
		buttons.add_child(UiKit.button("Übung: words from this fight", func():
			Uebung.open(self, Game.character, _de_counted.keys(), Game.save), 260))
	buttons.add_child(UiKit.button(Deutsch.ui(Game.character, "Continue"), _continue, 180))


## Duel Hall: what they say before the bout, in the log (German first, the English after it).
func _duel_intro() -> void:
	var def := DuelHall.def_for(Game.character, Game.duel)
	var m := DuelHall.modifier()
	_log_line("%s · %s" % [DuelHall.tier(int(def.get("tier", 0)))["de"], def.get("name", "")], "gold", true)
	if String(def.get("intro", "")) != "":
		_log_line(String(def["intro"]), "faded")
	_log_line("„%s“  (%s)" % [def.get("de", ""), def.get("en", "")], "skill")
	if not m.is_empty():
		_log_line("%s: %s" % [m["de"], m["desc"]], "faded")


## Duel Hall: the result of a bout, Marken, a promotion, and back to the hall.
func _show_duel_result(v: VBoxContainer, won: bool, result: Dictionary) -> void:
	Sfx.play("rank_up" if result.get("promoted", false) else ("victory" if won else "defeat"))
	var title := UiKit.label(Deutsch.ui(Game.character, "Victory" if won else "Defeat"), 44, UiKit.GOOD if won else UiKit.BAD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(UiKit.wrap_label("%s: \"%s\"" % [result.get("name", ""), result.get("line", "")], 16, UiKit.TEXT))
	if won:
		var gain := "+%d Marken" % int(result["marken"])
		if int(result.get("weekly", 0)) > 0:
			gain += "  (%d of them this week's first win)" % int(result["weekly"])
		v.add_child(UiKit.label(gain, 18, UiKit.WARN))
	else:
		v.add_child(UiKit.wrap_label("Nothing is lost in the hall: your health outside the ring is as you left it. Try again, or try someone else.", 14, UiKit.MUTED))
	if result.get("promoted", false):
		var p := UiKit.label("Promoted! You are now %s." % result["title"], 22, UiKit.ACCENT)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(p)
	var buttons := UiKit.hbox(10)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(buttons)
	if not won:
		buttons.add_child(UiKit.button(Deutsch.ui(Game.character, "Retry"), Game.retry_battle, 140))
	buttons.add_child(UiKit.button("Back to the hall", Game.back_to_hall, 200))


## Hardcore: the hero is gone. No Retry; back to the title screen, where they stay as a memorial.
func _show_fallen(v: VBoxContainer) -> void:
	var c := Game.character
	Sfx.play("defeat")
	var title := UiKit.label("Fallen", 44, UiKit.BAD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(UiKit.wrap_label("%s, level %d %s, fell to %s%s." % [c.char_name, c.level, c.class_def().get("name", ""),
		c.fallen.get("enemy", "an enemy"), (" at " + String(c.fallen["place"])) if String(c.fallen.get("place", "")) != "" else ""], 17, UiKit.TEXT))
	v.add_child(UiKit.wrap_label("On Hardcore, death is permanent: this hero's story ends here. They will be remembered on the title screen.", 15, UiKit.MUTED))
	var b := UiKit.button("Back to playtest" if Game.arena else "Return to the title screen", Game.back_to_playtest if Game.arena else Game.goto_menu, 280)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)


## Opens the fallen enemy's loot (coins and gear; it all goes to the bag).
## Foes that leave loot: everyone but helpers a boss called in.
func _lootable_count() -> int:
	return enemies.filter(func(f: Fighter) -> bool: return f.summoned_by == "").size()


func _open_loot() -> void:
	var w := LootWindow.open(self, Game.character, enemies[0].display_name if _lootable_count() == 1 else "the fallen")
	w.changed.connect(_loot_changed)


func _loot_changed() -> void:
	if Game.character.unclaimed.is_empty():
		if _glint != null:
			_glint.queue_free()
			_glint = null
		if _loot_btn != null:
			_loot_btn.text = "Looted"
			_loot_btn.disabled = true


## Dungeon: on to the next room, loot gathered, health and mana as they are.
## True (and the loot window opens) the first time going on would leave loot behind for want of bag room.
var _warned_full := false
func _bag_check() -> bool:
	var c := Game.character
	var blocked := (c.unclaimed.get("items", []) as Array).filter(func(id: String) -> bool: return not c.has_room_for(id))
	if blocked.is_empty() or _warned_full:
		return false
	_warned_full = true
	_open_loot()
	return true


func _press_on() -> void:
	if _bag_check():
		return
	Game.character.take_all_loot()
	Game.save()
	Game.start_room()


func _rule_line(parent: Control) -> void:
	var r := ColorRect.new()
	r.color = Color(GILT, 0.5)
	r.custom_minimum_size.y = 1
	parent.add_child(r)


func _continue() -> void:
	if _bag_check():
		return
	Game.character.take_all_loot()   # what doesn't fit in the bag is left behind
	Game.save()
	if not Game.duel.is_empty():
		Game.back_to_hall()
		return
	if Game.arena:
		Game.back_to_playtest()
		return
	Game.goto_world()


## Playtest arena: what happened in this fight, for the report on the playtest screen.
func _report(won: bool, fled: bool) -> Dictionary:
	return {"enemy": enemy.display_name, "level": enemy.level, "won": won, "fled": fled, "rounds": engine.round_num,
		"hp_left": player.hp_frac(), "potions": player.consumable_uses, "dealt": _tally_dealt, "taken": _tally_taken,
		"by_skill": _tally_by_skill.duplicate()}


## Keeps count of damage for the playtest report: yours by ability (damage over time on its own line), and taken.
func _tally(ev: Dictionary) -> void:
	match String(ev.get("type", "")):
		"use_skill":
			var sname := String(engine.db.get_skill(String(ev.get("skill", ""))).get("name", ev.get("skill", "")))
			if ev.get("actor", "") == player.id:
				_tally_skill = sname
				var sk := engine.db.get_skill(String(ev.get("skill", "")))
				if "interrupt" in sk.get("tags", []) or (sk.get("effects", []) as Array).any(func(e): return e.get("type", "") == "interrupt"):
					_tally_kicks += 1
			else:
				_tally_foe_skill[String(ev.get("actor", ""))] = sname
		"cast_start":
			if ev.get("actor", "") != player.id:
				_tally_windups += 1
				_tally_windup_skills[String(engine.db.get_skill(String(ev.get("skill", ""))).get("name", ""))] = true
		"interrupted":
			if ev.get("target", "") != player.id:
				_tally_interrupts += 1
		"heal":
			if ev.get("target", "") == player.id:
				_tally_healed += int(ev.get("amount", 0))
		"damage":
			var amount := int(ev.get("hp_loss", 0)) + int(ev.get("absorbed", 0))
			if ev.get("source", "") == player.id and ev.get("target", "") != player.id:
				var k := "Damage over time" if ev.get("dot", false) else _tally_skill
				_tally_by_skill[k] = int(_tally_by_skill.get(k, 0)) + amount
				_tally_dealt += amount
				if ev.get("crit", false):
					_tally_crits += 1
				if amount > int(_tally_big_dealt[0]):
					_tally_big_dealt = [amount, k]
			elif ev.get("target", "") == player.id:
				var loss := int(ev.get("hp_loss", 0))
				_tally_taken += loss
				var src := engine.get_fighter(String(ev.get("source", "")))
				var what := ""
				if ev.get("dot", false):
					what = String(engine.db.get_status(String(ev.get("status", ""))).get("name", "damage over time"))
					if src != null and src.cornered:
						what = "your own moves, turned back"
				else:
					what = String(_tally_foe_skill.get(String(ev.get("source", "")), "Strike"))
				var key := ("%s: %s" % [src.display_name, what]) if src != null and src != player else what
				var cur: Array = _tally_taken_by.get(key, [0, 0])
				_tally_taken_by[key] = [int(cur[0]) + loss, int(cur[1]) + 1]
				if loss > int(_tally_big_taken[0]):
					_tally_big_taken = [loss, key]


## The fight report on the results screen (0.48): a few lines, and on a loss what hurt most and what might help.
func _report_text(won: bool) -> String:
	var lines: Array = []
	lines.append("[b]Fight report[/b]  ·  %d round%s  ·  dealt [color=#3f6f2a]%d[/color]  ·  taken [color=#9a3324]%d[/color]%s" % [
		engine.round_num, "" if engine.round_num == 1 else "s", _tally_dealt, _tally_taken,
		("  ·  healed %d" % _tally_healed) if _tally_healed > 0 else ""])
	var top: Array = _tally_by_skill.keys()
	top.sort_custom(func(a, b): return int(_tally_by_skill[a]) > int(_tally_by_skill[b]))
	if not top.is_empty():
		var bits: Array = []
		for k in top.slice(0, 3):
			bits.append("%s %d%%" % [_de(String(k)), roundi(100.0 * int(_tally_by_skill[k]) / maxf(1.0, _tally_dealt))])
		lines.append("Your damage: " + ", ".join(bits) + ("  ·  biggest hit %d (%s)" % [int(_tally_big_dealt[0]), _de(String(_tally_big_dealt[1]))] if int(_tally_big_dealt[0]) > 0 else ""))
	var extra: Array = []
	if _tally_crits > 0:
		extra.append("%d crit%s" % [_tally_crits, "" if _tally_crits == 1 else "s"])
	if _tally_windups > 0:
		extra.append("wind-ups broken %d of %d" % [_tally_interrupts, _tally_windups])
	if _tally_kicks > _tally_interrupts:
		extra.append("interrupts landed %d of %d (%d hit no wind-up)" % [_tally_interrupts, _tally_kicks, _tally_kicks - _tally_interrupts])
	if player.consumable_uses > 0:
		extra.append("potions %d" % player.consumable_uses)
	if not extra.is_empty():
		lines.append(" · ".join(extra))
	var worst := ""
	var worst_n := 0
	for k: String in _tally_taken_by:
		if int(_tally_taken_by[k][0]) > worst_n:
			worst_n = int(_tally_taken_by[k][0])
			worst = k
	if worst != "":
		lines.append("Hurt most by %s: %d in %d hit%s%s" % [worst, worst_n, int(_tally_taken_by[worst][1]), "" if int(_tally_taken_by[worst][1]) == 1 else "s",
			("  ·  biggest %d" % int(_tally_big_taken[0])) if int(_tally_big_taken[0]) > 0 else ""])
		var rest: Array = _tally_taken_by.keys().filter(func(k): return k != worst)
		rest.sort_custom(func(a, b): return int(_tally_taken_by[a][0]) > int(_tally_taken_by[b][0]))
		if not rest.is_empty():
			lines.append("Then: " + ", ".join(rest.slice(0, 3).map(func(k): return "%s %d" % [k, int(_tally_taken_by[k][0])])))
	if not won:
		var hint := _defeat_hint(worst)
		if hint != "":
			lines.append("[color=#8a5a12][b]Tip:[/b][/color] " + hint)
	return "\n".join(lines)


func _defeat_hint(worst: String) -> String:
	var c := Game.character
	var foe := enemy
	if foe != null and foe.level > player.level + 1:
		return "%s is %d levels above you. Roaming foes and side quests will catch you up." % [foe.display_name, foe.level - player.level]
	for sk: String in _tally_windup_skills:
		if worst.ends_with(sk):
			if _tally_interrupts < _tally_windups:
				return "%s is a wind-up: when the warning shows, interrupt it (the red-glowing button) or use your defensive." % sk
	if c != null and c.stat_points_unspent() + c.talent_points_unspent() > 0:
		return "You have points to spend: press T on the map."
	if int(player.consumables.get("health_potion", 0)) > 0 and player.consumable_uses < player.consumable_max:
		return "You still had potions: drink one below about 40% health."
	if c != null and c.difficulty == "normal":
		return "Story difficulty (Esc on the map) makes fights gentler, if you'd rather enjoy the tale."
	return "Rest to full before you go back in, and check your gear for upgrades."


## Sparkles over the fallen enemy while it still has loot.
class Glint:
	extends Node2D
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for i in 5:
			var a := _t * 1.3 + i * TAU / 5.0
			var p := Vector2(cos(a) * 46.0, sin(a * 1.7) * 26.0)
			var k := 0.5 + 0.5 * sin(_t * 5.0 + i * 1.9)
			var r := 3.0 + 5.0 * k
			var col := Color(1.0, 0.88, 0.45, 0.35 + 0.6 * k)
			draw_line(p - Vector2(r, 0), p + Vector2(r, 0), col, 2.0, true)
			draw_line(p - Vector2(0, r), p + Vector2(0, r), col, 2.0, true)
			draw_circle(p, 1.8, Color(1, 1, 1, 0.8 * k))


## Small gilt-and-iron quest target crest beside a foe's battle nameplate; shows goal progress on hover.
class QuestFoeMark:
	extends Control
	var goals := ""   ## what the text strip says while it is hovered

	func _init() -> void:
		custom_minimum_size = Vector2(22, 22)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		UiKit.draw_quest_foe_mark(self, size * 0.5, 8.8)


## A pulsing gold ring at the feet of the foe your actions aim at.
class TargetRing:
	extends Node2D
	var radius := 60.0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var k := 0.5 + 0.5 * sin(_t * 4.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.28))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1.0, 0.82, 0.38, 0.75 + 0.25 * k), 7.0, true)
		draw_arc(Vector2.ZERO, radius * 1.12, 0.0, TAU, 48, Color(0.95, 0.78, 0.35, 0.2 * k), 3.0, true)
