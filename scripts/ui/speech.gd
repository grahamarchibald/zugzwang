class_name Speech
extends Node
## Saying German words aloud ("▶ Hear it" on word cards, in the Übung quiz, a haggling shopkeeper's price, Rast).
## Two voices:
##   "built-in"  recordings that ship with the game (res://assets/voice/de.ogg + de.json, made by tools/make_voice.py
##               with espeak-ng's German voice from tools/voice_lines.txt). Always German, works on every computer.
##   "computer"  the computer's own German text-to-speech voice (on a Mac: Anna, Petra, Markus, Yannick...), only when
##               one is installed. It sounds more natural, but a computer without a German voice would read German
##               words with English sounds, which is why the game never falls back to a non-German voice.
## The choice is saved in user://settings.cfg (section "voice"). Like Music it makes its own node under the scene root.
##   Speech.say("der Hund")        speak one word or phrase
##   Speech.computer_voice()       {"id", "name", "language"} of the best German system voice, or {}

const PACK := "res://assets/voice/de.ogg"
const INDEX := "res://assets/voice/de.json"
const MODES := ["built-in", "computer"]
const TEST := "Guten Tag! Ich spreche Deutsch."   # the Sound settings "Test" line
const GAP := 0.04   # seconds between pieces of a long number

static var mode := "built-in"
static var _loaded := false
static var _inst: Speech = null
static var _index: Dictionary = {}       # lower-case text -> [start, length] in the pack
static var _pieces: Array = []           # number-word pieces, longest first (to build long number words)
static var _sys_voice: Variant = null    # computer_voice(), looked up once

var _player: AudioStreamPlayer
var _queue: Array = []                   # [[start, length], ...] still to play
var _end := 0.0


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(Music.SETTINGS) == OK:
		var m := String(cfg.get_value("voice", "mode", mode))
		if m in MODES:
			mode = m


static func set_mode(m: String) -> void:
	load_settings()
	if not m in MODES:
		return
	mode = m
	var cfg := ConfigFile.new()
	cfg.load(Music.SETTINGS)
	cfg.set_value("voice", "mode", mode)
	cfg.save(Music.SETTINGS)


## Whether "▶ Hear it" can work at all (the built-in recordings are always there; tests run headless and silent).
static func available() -> bool:
	return not _load_index().is_empty() or not computer_voice().is_empty()


## The best German voice the computer offers: de-DE before de-AT/de-CH, enhanced/premium before compact, and never a
## voice in another language. {} when there is none (or text-to-speech is off, or the game runs headless).
static func computer_voice() -> Dictionary:
	if _sys_voice == null:
		_sys_voice = {}
		if ProjectSettings.get_setting("audio/general/text_to_speech", false) and DisplayServer.get_name() != "headless":
			_sys_voice = pick_german(DisplayServer.tts_get_voices())
	return _sys_voice


## Picks the German voice from a list like DisplayServer.tts_get_voices() returns (split out for tests).
static func pick_german(voices: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -1
	for v: Dictionary in voices:
		var lang := String(v.get("language", "")).to_lower().replace("_", "-")
		if not (lang == "de" or lang.begins_with("de-")):
			continue
		var id := String(v.get("id", "")).to_lower()
		var score := 10
		if lang == "de-de":
			score += 5
		if "premium" in id or "enhanced" in id or "neural" in id:
			score += 3
		# Novelty voices (on a Mac: Grandpa, Eddy, Flo, Reed, Rocko, Sandy, Shelley...) read words oddly.
		for odd in ["eloquence", "grandma", "grandpa", "eddy", "flo", "reed", "rocko", "sandy", "shelley"]:
			if odd in id:
				score -= 6
		if score > best_score:
			best_score = score
			best = {"id": String(v.get("id", "")), "name": String(v.get("name", "")), "language": String(v.get("language", ""))}
	return best


## The voice that speaks now: "computer" when chosen and the computer has a German voice, else "built-in".
static func active_voice() -> String:
	load_settings()
	return "computer" if mode == "computer" and not computer_voice().is_empty() else "built-in"


## Says a German word or phrase in the chosen voice. Returns false when it cannot (nothing recorded for it, no voice).
static func say(text: String) -> bool:
	load_settings()
	text = text.strip_edges()
	if text == "":
		return false
	if active_voice() == "computer":
		DisplayServer.tts_stop()
		DisplayServer.tts_speak(text, computer_voice()["id"], int(Music.effects_volume * 100.0), 1.0, 0.85)
		return true
	var parts := clips_for(text)
	if parts.is_empty():
		return false
	var inst := _instance()
	if inst == null:
		return false
	inst._start(parts)
	return true


## The recorded pieces that say `text`: the whole thing when it was recorded, else each word, and a long number word
## ("dreihundertvierundzwanzig") from its pieces (drei-hundert-vier-und-zwanzig). [] when some part has no recording.
static func clips_for(text: String) -> Array:
	var idx := _load_index()
	var k := text.strip_edges().to_lower()
	if idx.has(k):
		return [idx[k]]
	var out: Array = []
	for w in k.split(" ", false):
		var word := w.strip_edges(true, true).trim_suffix(",").trim_suffix(".").trim_suffix("!").trim_suffix("?")
		if idx.has(word):
			out.append(idx[word])
			continue
		var rest := word
		while rest != "":
			var hit := ""
			for p: String in _pieces:
				if rest.begins_with(p):
					hit = p
					break
			if hit == "":
				return []
			out.append(idx[hit])
			rest = rest.substr(hit.length())
	return out


## What German number words are made of: null..neunzehn, zwanzig..neunzig, ein, und, hundert, tausend, minus.
static func number_pieces() -> Array:
	var out: Array = []
	for n in range(0, 20):
		out.append(Deutsch.number_word(n))
	for t in range(2, 10):
		out.append(Deutsch.number_word(t * 10))
	return out + ["ein", "und", "hundert", "tausend", "minus"]


static func _load_index() -> Dictionary:
	if _index.is_empty() and FileAccess.file_exists(INDEX):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		if d is Dictionary:
			_index = d
			_pieces = number_pieces().filter(func(p: String): return _index.has(p))
			_pieces.sort_custom(func(a: String, b: String): return a.length() > b.length())
	return _index


static func _instance() -> Speech:
	if _inst != null and is_instance_valid(_inst):
		return _inst
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_inst = Speech.new()
	_inst.name = "Speech"
	_inst.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(_inst)
	return _inst


func _init() -> void:
	_player = AudioStreamPlayer.new()
	add_child(_player)
	set_process(false)


func _start(parts: Array) -> void:
	if not is_inside_tree():
		_start.call_deferred(parts)
		return
	if _player.stream == null:
		_player.stream = load(PACK) if ResourceLoader.exists(PACK) else null
		if _player.stream == null:
			return
	_queue = parts.duplicate()
	_next()


func _next() -> void:
	if _queue.is_empty():
		_player.stop()
		set_process(false)
		return
	var part: Array = _queue.pop_front()
	_player.volume_db = Music.db(maxf(Music.effects_volume, 0.3)) + 4.0
	_player.play(float(part[0]))
	_end = float(part[0]) + float(part[1]) + (GAP if not _queue.is_empty() else 0.0)
	set_process(true)


func _process(_delta: float) -> void:
	if not _player.playing or _player.get_playback_position() >= _end:
		_next()
