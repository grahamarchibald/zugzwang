extends SceneTree
## Fuzz test (0.53): a monkey player that presses random buttons, keys and spots on the screen for a few thousand
## steps, through the world, battles, shops, the journal, the hero screen and the menus, and reports every script
## error it causes, with the last actions that led to it. It plays heroes of each class at several levels.
##   FUZZ_SEED=1 FUZZ_STEPS=1500 godot --headless --path . -s res://tests/fuzz_play.gd
## Ends "fuzz: N steps, M distinct error(s)"; exits 1 if any. Saves are off (Game.persist = false).

const KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_ESCAPE, KEY_SPACE, KEY_ENTER,
	KEY_TAB, KEY_J, KEY_M, KEY_T, KEY_K, KEY_L, KEY_G, KEY_H, KEY_R, KEY_Q, KEY_E, KEY_A, KEY_D, KEY_W, KEY_S, KEY_F9,
	KEY_MINUS, KEY_EQUAL]
## Buttons the monkey never presses: they quit the game or delete a save.
const SKIP_WORDS := ["quit", "beenden", "delete", "löschen", "exit"]
const HEROES := [["warrior", 3], ["paladin", 6], ["mage", 10], ["warrior", 8], ["mage", 4], ["paladin", 10]]


class ErrorCatcher extends Logger:
	var seen: Dictionary = {}     # "file:line message" -> count
	var fresh: Array = []         # new distinct errors since the harness last looked

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var key := "%s:%d %s %s" % [file.get_file(), line, function, rationale if rationale != "" else code]
		if not seen.has(key):
			fresh.append(key)
		seen[key] = int(seen.get(key, 0)) + 1

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _rng := RandomNumberGenerator.new()
var _trail: Array = []            # the last actions, newest last
var _reports: Array = []
var _catcher := ErrorCatcher.new()
var game: Node


func _initialize() -> void:
	OS.add_logger(_catcher)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var fuzz_seed := int(OS.get_environment("FUZZ_SEED")) if OS.get_environment("FUZZ_SEED") != "" else 1
	var steps := int(OS.get_environment("FUZZ_STEPS")) if OS.get_environment("FUZZ_STEPS") != "" else 1500
	_rng.seed = fuzz_seed
	seed(fuzz_seed)
	game = root.get_node("Game")
	game.persist = false
	Engine.time_scale = 4.0
	if OS.get_environment("FUZZ_SELFTEST") != "":
		_self_test()   # proves a broken handler is caught and the monkey carries on; the run then fails
	var per_hero := steps / HEROES.size()
	var done := 0
	for h: Array in HEROES:
		var c := Playtest.build(String(h[0]), int(h[1]), "", "story", "auto", "story")
		c.char_name = "Monkey"
		game.character = c
		game.defeated_roamers.clear()
		game.arrived = true
		game.goto_world()
		await _frames(4)
		_note("start %s level %d" % [h[0], h[1]])
		for i in per_hero:
			await _step()
			done += 1
			_collect()
	Engine.time_scale = 1.0
	await _frames(2)
	_collect()
	for r: String in _reports:
		printerr(r)
	print("fuzz: %d steps, %d distinct error(s)" % [done, _catcher.seen.size()])
	quit(1 if not _catcher.seen.is_empty() else 0)


func _self_test() -> void:
	push_error("fuzz self-test: the catcher sees this")
	var nothing: Variant = null
	nothing.call("no_such_method")


func _step() -> void:
	var roll := _rng.randf()
	if roll < 0.55:
		_press_random_button()
	elif roll < 0.8:
		_press_key(KEYS[_rng.randi() % KEYS.size()])
	else:
		_click(Vector2(_rng.randf_range(0, 1280), _rng.randf_range(0, 720)))
	await _frames(_rng.randi_range(1, 6))
	if _rng.randf() < 0.05:
		await _frames(30)   # let a walk, a battle turn or an animation play out


## Presses one visible, enabled button anywhere on screen (or picks an item / flips a box).
func _press_random_button() -> void:
	var buttons: Array = []
	_find_buttons(root, buttons)
	if buttons.is_empty():
		_note("no buttons")
		return
	var b: BaseButton = buttons[_rng.randi() % buttons.size()]
	var label := _label(b)
	if b is OptionButton:
		var ob := b as OptionButton
		if ob.item_count > 0:
			var i := _rng.randi() % ob.item_count
			_note("pick %d in %s" % [i, label])
			ob.select(i)
			ob.item_selected.emit(i)
		return
	if b.toggle_mode:
		_note("toggle %s" % label)
		b.button_pressed = not b.button_pressed
		return
	_note("press %s" % label)
	b.pressed.emit()


func _find_buttons(n: Node, out: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is BaseButton and not (n as BaseButton).disabled:
		var low := _label(n).to_lower()
		var skip := false
		for w: String in SKIP_WORDS:
			if low.contains(w):
				skip = true
		if not skip:
			out.append(n)
	for ch in n.get_children():
		_find_buttons(ch, out)


func _label(b: Node) -> String:
	var t := String(b.get("text")) if b.get("text") != null else ""
	if t == "" and b.get("tooltip_text") != null:
		t = String(b.get("tooltip_text")).get_slice("\n", 0)
	return "'%s' (%s)" % [t.substr(0, 30), b.name]


func _press_key(code: Key) -> void:
	_note("key %s" % OS.get_keycode_string(code))
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)


func _click(at: Vector2) -> void:
	_note("click %d,%d" % [int(at.x), int(at.y)])
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = at
		ev.global_position = at
		ev.pressed = down
		Input.parse_input_event(ev)


func _note(what: String) -> void:
	var scene: String = String(current_scene.name) if current_scene != null else "?"
	_trail.append("[%s] %s" % [scene, what])
	if _trail.size() > 12:
		_trail.pop_front()


func _collect() -> void:
	for key: String in _catcher.fresh:
		_reports.append("FUZZ ERROR: %s\n  after: %s" % [key, "\n         ".join(_trail)])
	_catcher.fresh.clear()


func _frames(n: int) -> void:
	for i in n:
		await process_frame
