class_name Sfx
extends Node
## Sound effects: `Sfx.play("hit")` plays res://assets/sfx/hit.wav (made by tools/make_sounds.py).
## Creates its own player node under the scene root on first use, so it needs no autoload and is
## safe to call from anywhere (including headless tests, where audio is silent).

const DIR := "res://assets/sfx/"
const VOICES := 10

static var enabled := true
static var volume_db := -6.0
static var _inst: Sfx = null

var _players: Array = []
var _streams: Dictionary = {}
var _next := 0


static func play(sound: String, volume_offset_db: float = 0.0, pitch_jitter: float = 0.05, pitch: float = 1.0) -> void:
	if not enabled or sound == "":
		return
	var inst := _instance()
	if inst != null:
		inst._play(sound, volume_offset_db, pitch_jitter, pitch)


static func _instance() -> Sfx:
	if _inst != null and is_instance_valid(_inst):
		return _inst
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_inst = Sfx.new()
	_inst.name = "Sfx"
	_inst.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(_inst)
	return _inst


func _init() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func _play(sound: String, volume_offset_db: float, pitch_jitter: float, pitch: float = 1.0) -> void:
	if not is_inside_tree():
		_play.call_deferred(sound, volume_offset_db, pitch_jitter, pitch)
		return
	var stream: AudioStream = _stream(sound)
	if stream == null:
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = stream
	p.volume_db = volume_db + volume_offset_db
	p.pitch_scale = maxf(0.2, pitch + randf_range(-pitch_jitter, pitch_jitter))
	p.play()


func _stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var path := DIR + sound + ".wav"
		_streams[sound] = load(path) if ResourceLoader.exists(path) else null
		if _streams[sound] == null:
			push_warning("Missing sound: %s" % path)
	return _streams[sound]
