extends SceneTree
## UI stability check (needs a display; e.g. xvfb-run). Opens every screen and panel, moves the mouse over every
## control in turn and reports:
##  - JITTER: a panel (PanelContainer) that changes size or position while you hover something inside the screen
##    (the window "jumping" as a description box grows or shrinks);
##  - OFFSCREEN: a visible control that sticks out of the window (not clipped by a scroll area).
## Prints "ui jitter: N issue(s)". JITTER_SIZE=WxH to try another window size (default 1280x720).
## JITTER_HERO=mage|warrior|paladin does one hero only: run the three at the same time, each with its own XDG_DATA_HOME.

var issues := 0
var game: Node
var _seen := {}


func _initialize() -> void:
	var sz := OS.get_environment("JITTER_SIZE")
	if sz != "":
		var p := sz.split("x")
		root.size = Vector2i(int(p[0]), int(p[1]))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)
	await _frames(3)


func _move(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	root.push_input(ev)


func _report(kind: String, screen: String, what: String, key_part: String = "") -> void:
	var key := kind + screen + (key_part if key_part != "" else what)
	if _seen.has(key):
		return
	_seen[key] = true
	issues += 1
	print("%s [%s] %s" % [kind, screen, what])


func _name(n: Node, base: Node) -> String:
	var s := String(base.get_path_to(n))
	if s.length() > 90:
		s = "…" + s.right(89)
	var t := ""
	if n is Button:
		t = (n as Button).text
	elif n is Label:
		t = (n as Label).text
	return s + ((" \"%s\"" % t.left(30)) if t != "" else "")


func _visible_controls(n: Node, out: Array) -> void:
	for ch in n.get_children():
		var cc := ch as Control
		if cc != null and not cc.is_visible_in_tree():
			continue
		if cc != null:
			out.append(cc)
		_visible_controls(ch, out)


func _clipped(cc: Control) -> bool:
	var p := cc.get_parent()
	while p != null:
		if p is ScrollContainer or (p is Control and (p as Control).clip_contents):
			return true
		p = p.get_parent()
	return false


func _panels(base: Node) -> Dictionary:
	var out := {}
	var all: Array = []
	_visible_controls(base, all)
	for cc: Control in all:
		if cc is PanelContainer or cc is TabContainer:
			out[String(base.get_path_to(cc))] = cc.get_global_rect()
	return out


## Hover every visible control under `base` (mouse motion at its centre) and compare the panels' rects.
func probe(screen: String, base: Node) -> void:
	await _frames(4)
	_move(Vector2(2, 2))
	await _frames(3)
	var before := _panels(base)
	var all: Array = []
	_visible_controls(base, all)
	var view := Rect2(Vector2.ZERO, Vector2(root.size))
	for cc: Control in all:
		var r := cc.get_global_rect()
		if r.size.x > 2 and r.size.y > 2 and not view.encloses(r.grow(-1)) and not _clipped(cc) and cc.get_parent() != base:
			_report("OFFSCREEN", screen, "%s at %s" % [_name(cc, base), r])
	var hovers := 0
	for each: Variant in all:   # a page may rebuild itself while it is hovered: skip the controls that are gone
		if not is_instance_valid(each):
			continue
		var cc: Control = each
		if not cc.is_visible_in_tree() or cc.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if not (cc is BaseButton or cc.get_signal_connection_list("mouse_entered").size() > 0):
			continue
		var r := cc.get_global_rect()
		if r.size.x < 2 or not view.has_point(r.get_center()):
			continue
		_move(r.get_center())
		hovers += 1
		await _frames(2)
		_check_text(screen, base)
		var now := _panels(base)
		for k: String in before.keys():   # outermost panel only (paths are in tree order)
			if now.has(k) and not (now[k] as Rect2).is_equal_approx(before[k]):
				var a: Rect2 = before[k]
				var b: Rect2 = now[k]
				# A move of a few pixels with no change in size is screen shake from a battle effect still playing.
				if absf(a.size.y - b.size.y) > 1.0 or absf(a.size.x - b.size.x) > 1.0 or a.position.distance_to(b.position) > 4.0:
					_report("JITTER", screen, "%s changes %s -> %s (e.g. hovering %s)" % [k.right(50), a, b, _name(cc, base)], k)
					break
	_move(Vector2(2, 2))
	await _frames(2)
	var shots := OS.get_environment("JITTER_SHOTS")   # a folder: also save a picture of every screen probed
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
		root.get_texture().get_image().save_png(shots.path_join(screen.replace(", ", "__").replace(" ", "_").replace(":", "-") + ".png"))
	print("  probed %s: %d controls hovered" % [screen, hovers])


## The rect of the outermost panel under `base`.
func _outer(base: Node) -> Rect2:
	var all: Array = []
	_visible_controls(base, all)
	for cc: Control in all:
		if cc is PanelContainer:
			return cc.get_global_rect()
	return Rect2()


## Tabs of one window should not change the window's size.
func _same_size(screen: String, rects: Dictionary) -> void:
	var first := ""
	for k: String in rects.keys():
		if first == "":
			first = k
		elif not (rects[k] as Rect2).size.is_equal_approx((rects[first] as Rect2).size):
			_report("TABS", screen, "%s is %s but %s is %s" % [first, (rects[first] as Rect2).size, k, (rects[k] as Rect2).size], k)


## A fixed-height text box whose text no longer fits (cut off, or needs its scroll bar).
func _check_text(screen: String, base: Node) -> void:
	var all: Array = []
	_visible_controls(base, all)
	for cc: Control in all:
		var rt := cc as RichTextLabel
		if rt == null or rt.fit_content or rt.text == "":
			continue
		var need := rt.get_content_height()
		if need > rt.size.y + 2.0:
			_report("CLIPPED" if not rt.scroll_active else "SCROLLS", screen,
				"%s needs %d px, has %d: \"%s\"" % [_name(rt, base), need, int(rt.size.y), rt.get_parsed_text().left(60).replace("\n", " ")], _name(rt, base) + rt.get_parsed_text().left(20))


func _hero(cid: String, level: int, spec: String) -> CharacterData:
	var c := Playtest.build(cid, level, spec, "shop", "auto", "normal", 0)
	c.char_name = "Tester"
	return c


func _run() -> void:
	await process_frame
	game = root.get_node("Game")
	game.persist = false

	# --- title screen, new game, playtest bench
	change_scene_to_file("res://scenes/main_menu.tscn")
	await _frames(12)
	var menu: Node = current_scene
	await probe("title", menu)
	menu._show_chronik(true)
	await probe("chronik", menu)
	menu._show_chronik(false)
	menu._show_new_game(1)
	await probe("new game", menu)
	menu._show_menu()
	await _frames(3)
	menu.toggle_playtest()
	await probe("playtest", menu)
	menu.toggle_playtest()

	var only := OS.get_environment("JITTER_HERO")
	for setup: Array in [["mage", 5, ""], ["warrior", 10, "hunter:blade"], ["paladin", 10, "hospitaller"]]:
		if only != "" and setup[0] != only:
			continue
		var c := _hero(setup[0], setup[1], setup[2])
		var tag := "%s %d%s" % [setup[0], setup[1], (" " + setup[2]) if setup[2] != "" else ""]
		game.character = c
		c.map_id = "mb_square"
		c.map_pos = Vector2(600, 730)
		game.arrived = false
		change_scene_to_file("res://scenes/world.tscn")
		await _frames(14)
		var world: Node = current_scene
		await probe("world hud, " + tag, world._ui)

		world._toggle_sheet()
		await probe("hero screen, " + tag, world._journal)
		world._toggle_sheet()

		world._toggle_journal()
		await _frames(4)
		var tabs: TabContainer = world._journal._tabs
		var tab_r := {}
		for i in tabs.get_tab_count():
			tabs.current_tab = i
			await probe("journal %s, %s" % [tabs.get_child(i).name, tag], world._journal)
			tab_r[String(tabs.get_child(i).name)] = _outer(world._journal)
		_same_size("journal tabs, " + tag, tab_r)
		world._toggle_journal()

		world._toggle_map()
		await probe("map, " + tag, world._mapview)
		world._toggle_map()

		world._toggle_menu()
		await probe("pause menu, " + tag, world._menu)
		world._toggle_menu()

		var shop_r := {}
		for shop in ["smith", "market"]:
			world._open_shop(shop)
			await _frames(4)
			var sp: Node = world._ui.get_child(world._ui.get_child_count() - 1)
			await probe("shop %s, %s" % [shop, tag], sp)
			shop_r[shop] = _outer(sp)
			sp.closed.emit()
			await _frames(3)

		if setup[1] >= 10:
			DuelHall.join(c)
			var hall_r := {}
			for t in ["ladder", "practice", "quartermaster"]:
				world._open_hall(t)
				await _frames(4)
				var hp: Node = world._ui.get_child(world._ui.get_child_count() - 1)
				await probe("duel hall %s, %s" % [t, tag], hp)
				hall_r[t] = _outer(hp)
				hp.closed.emit()
				await _frames(3)
			_same_size("duel hall tabs, " + tag, hall_r)

		var st: StoryPanel = world._new_panel()
		st.chatter("Benet", "benet", Color("#8a6a4a"), "Short line.")
		await _frames(6)
		var short_r := _panels(st)
		await probe("story, short line, " + tag, st)
		st.chatter("Benet", "benet", Color("#8a6a4a"), "A much longer line that goes on and on. ".repeat(9))
		await _frames(6)
		var long_r := _panels(st)
		for k: String in short_r.keys():
			if long_r.has(k) and not (long_r[k] as Rect2).is_equal_approx(short_r[k]):
				_report("STEP", "story, " + tag, "%s: short line %s, long line %s" % [k.right(50), short_r[k], long_r[k]], k)
				break
		await probe("story, long line, " + tag, st)
		st.queue_free()
		world._busy = false
		await _frames(3)

		# --- battle: the action bar, then the view-only sheet
		game.current_enemy_id = "burrowkin_tunnelboss"
		game.current_enemy_level = c.level
		game.current_quest_id = ""
		game.current_scene = "lw_path"
		change_scene_to_file("res://scenes/battle.tscn")
		await _frames(30)
		var battle: Node = current_scene
		await probe("battle, " + tag, battle)
		# Play turns (AutoPilot picks) and watch the nameplates, the battlefield and the action bar between turns.
		var base_r := _panels(battle)
		var field_r: Rect2 = battle._arena.get_global_rect() if battle._arena != null else Rect2()
		for turn in 10:
			var guard := 0
			while not battle._waiting_input and not battle.engine.over and guard < 3000:
				await process_frame
				guard += 1
			if battle.engine.over:
				break
			var pf: Fighter = battle.engine.awaiting
			var sid := AutoPilot.choose(battle.engine, pf)
			battle._on_action_pressed(sid)
			await _frames(2)
			guard = 0
			while not battle._waiting_input and not battle.engine.over and guard < 3000:
				await process_frame
				guard += 1
			await _frames(2)
			var now := _panels(battle)
			for k: String in base_r.keys():
				if now.has(k) and not (now[k] as Rect2).is_equal_approx(base_r[k]):
					var ra: Rect2 = base_r[k]
					var rb: Rect2 = now[k]
					# (a move of a few pixels with no change in size is the screen shake on a big hit: intended)
					if absf(ra.size.y - rb.size.y) > 1.0 or ra.position.distance_to(rb.position) > 8.0 or absf(ra.size.x - rb.size.x) > 1.0:
						_report("TURN", "battle, " + tag, "%s: %s -> %s (turn %d)" % [k.right(60), ra, rb, turn + 1], k)
			if battle._arena != null and battle._arena.get_global_rect().position.distance_to(field_r.position) > 8.0:
				_report("TURN", "battle, " + tag, "battlefield moved %s -> %s (turn %d)" % [field_r, battle._arena.get_global_rect(), turn + 1], "arena")
		await _key(KEY_T)
		if battle._spellbook != null:
			await probe("battle sheet, " + tag, battle._spellbook)
			await _key(KEY_T)
	print("ui jitter: %d issue(s)" % issues)
	quit()
