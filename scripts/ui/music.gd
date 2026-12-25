class_name Music
extends Node
## Music and ambience loops (made by tools/make_music.py into res://assets/music/*.ogg), crossfaded as the hero
## moves between areas and into battle. Like Sfx it makes its own node under the scene root on first use, so it
## needs no autoload and survives scene changes.
##   Music.for_map("mb_quay")          the area's tune and its ambience (surf and gulls on the quay)
##   Music.for_battle(boss, scene)     the battle or boss tune over the place's ambience, quieter
##   Music.play("title", "surf")       a tune and an ambience by name ("" = silence)
## Volumes (music, ambience, effects; 0..1) are saved in user://settings.cfg, not in the hero's save.

const DIR := "res://assets/music/"
const SETTINGS := "user://settings.cfg"
const FADE := 1.6
const TRACKS := ["title", "abbey", "town", "wilds", "coast", "mine", "battle", "boss"]
const AMBIENCES := ["surf", "wind", "drips", "birds", "hearth"]

## Each exploration screen: [tune, ambience, ambience loudness].
const MAPS := {
	"abbey_garden": ["abbey", "surf", 0.6], "abbey_yard": ["abbey", "surf", 0.45], "abbey_cellar": ["mine", "drips", 0.8],
	"mb_road": ["town", "birds", 0.7], "mb_square": ["town", "birds", 0.45], "mb_quay": ["town", "surf", 1.0],
	"mb_inn": ["town", "hearth", 1.0],
	"ef_quay": ["town", "surf", 0.5], "ef_hall": ["town", "hearth", 0.7],
	"mine_mouth": ["mine", "wind", 0.5], "mine_gallery": ["mine", "drips", 1.0], "mine_vein": ["mine", "drips", 1.0],
	"tf_lane": ["wilds", "birds", 0.9], "tf_tull": ["wilds", "birds", 0.8], "tf_orchard": ["wilds", "birds", 1.0],
	"lw_path": ["wilds", "birds", 1.0],
	"lw_camp": ["coast", "wind", 0.9], "lw_den": ["coast", "wind", 0.7],
	"gp_cliffs": ["coast", "surf", 1.0], "gp_cave": ["mine", "drips", 1.0], "gp_hold": ["coast", "surf", 0.6],
	# 0.66: Chapter 2
	"ef_bridge": ["town", "surf", 0.4], "ef_dom": ["town", "birds", 0.4], "ef_guild": ["town", "hearth", 0.6],
	"ef_faces": ["town", "hearth", 0.3], "ef_cellars": ["mine", "drips", 0.9],
	"ew_toll": ["wilds", "birds", 0.9], "ew_kiln": ["wilds", "hearth", 0.6], "ew_burned": ["wilds", "wind", 0.8],
	"ew_grotto": ["wilds", "drips", 0.8],
	"ab_road": ["coast", "wind", 1.0], "ab_gate": ["coast", "wind", 0.8], "ab_hall": ["mine", "hearth", 0.6],
	"ab_pit": ["mine", "hearth", 0.9], "ab_crater": ["coast", "wind", 1.0],
}
## Battle scenes that are not exploration screens.
const SCENE_AMBIENCE := {"meadow": "birds", "fields": "birds", "forest": "birds", "town": "", "cave": "drips",
	"crypt": "drips", "ruins": "wind", "menu": "surf", "bridge": "surf", "cellar": "drips", "kilns": "hearth",
	"ashslope": "wind", "mirrorhall": "hearth"}

static var music_volume := 0.6
static var ambience_volume := 0.7
static var effects_volume := 0.8
static var _loaded := false
static var _inst: Music = null

var _music: Array = []       # two players, for crossfades
var _amb: Array = []
var _music_on := 0
var _amb_on := 0
var _track := ""
var _ambience := ""
var _amb_gain := 1.0
var _streams: Dictionary = {}


## Volumes from user://settings.cfg (once).
static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		music_volume = clampf(float(cfg.get_value("sound", "music", music_volume)), 0.0, 1.0)
		ambience_volume = clampf(float(cfg.get_value("sound", "ambience", ambience_volume)), 0.0, 1.0)
		effects_volume = clampf(float(cfg.get_value("sound", "effects", effects_volume)), 0.0, 1.0)
	_apply_effects()


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("sound", "music", music_volume)
	cfg.set_value("sound", "ambience", ambience_volume)
	cfg.set_value("sound", "effects", effects_volume)
	cfg.save(SETTINGS)


## Changes one volume ("music", "ambience" or "effects"), at once.
static func set_volume(which: String, value: float) -> void:
	load_settings()
	value = clampf(value, 0.0, 1.0)
	match which:
		"music":
			music_volume = value
		"ambience":
			ambience_volume = value
		"effects":
			effects_volume = value
			_apply_effects()
	var inst := _instance()
	if inst != null:
		inst._refresh_volumes()


static func _apply_effects() -> void:
	Sfx.enabled = effects_volume > 0.001
	Sfx.volume_db = -6.0 + linear_to_db(maxf(effects_volume, 0.001) / 0.8)


## Loudness of a 0..1 slider in dB (a gentle curve, so the middle of the slider is not too quiet).
static func db(volume: float) -> float:
	return linear_to_db(maxf(volume, 0.0001) ** 1.5) - 4.0


static func tune_for_map(map_id: String) -> Array:
	return MAPS.get(map_id, ["wilds", "", 1.0])


static func for_map(map_id: String) -> void:
	var m := tune_for_map(map_id)
	play(m[0], m[1], float(m[2]))


## The battle tune (the boss tune for bosses) over the place's ambience, at half its loudness.
static func for_battle(boss: bool, scene: String) -> void:
	var amb := ""
	var gain := 0.5
	if MAPS.has(scene):
		amb = MAPS[scene][1]
		gain = float(MAPS[scene][2]) * 0.5
	else:
		amb = SCENE_AMBIENCE.get(scene, "")
	play("boss" if boss else "battle", amb, gain)


static func play(track: String, ambience: String = "", ambience_gain: float = 1.0) -> void:
	load_settings()
	var inst := _instance()
	if inst != null:
		inst._play(track, ambience, ambience_gain)


static func _instance() -> Music:
	if _inst != null and is_instance_valid(_inst):
		return _inst
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_inst = Music.new()
	_inst.name = "Music"
	_inst.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(_inst)
	return _inst


func _init() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		_music.append(p)
		var a := AudioStreamPlayer.new()
		a.volume_db = -80.0
		add_child(a)
		_amb.append(a)


func _stream(sound: String) -> AudioStream:
	if sound == "":
		return null
	if not _streams.has(sound):
		var path := DIR + sound + ".ogg"
		var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		elif s == null:
			push_warning("Missing music: %s" % path)
		_streams[sound] = s
	return _streams[sound]


func _play(track: String, ambience: String, ambience_gain: float) -> void:
	if not is_inside_tree():
		_play.call_deferred(track, ambience, ambience_gain)
		return
	if track != _track:
		_track = track
		_music_on = _swap(_music, _music_on, _stream(track), db(music_volume))
	if ambience != _ambience or not is_equal_approx(ambience_gain, _amb_gain):
		var same := ambience == _ambience
		_ambience = ambience
		_amb_gain = ambience_gain
		if same:
			_refresh_volumes()
		else:
			_amb_on = _swap(_amb, _amb_on, _stream(ambience), _amb_db())


func _amb_db() -> float:
	return db(ambience_volume * _amb_gain)


## Fades the playing one out and the new one in on the other player; returns the new player's index.
func _swap(players: Array, on: int, stream: AudioStream, target_db: float) -> int:
	var old: AudioStreamPlayer = players[on]
	var nxt: AudioStreamPlayer = players[1 - on]
	var tw := create_tween() if is_inside_tree() else null
	if old.playing:
		if tw != null:
			tw.parallel().tween_property(old, "volume_db", -80.0, FADE)
			tw.chain().tween_callback(old.stop)
		else:
			old.stop()
	if stream == null:
		nxt.stop()
		return 1 - on
	nxt.stream = stream
	nxt.volume_db = -50.0
	nxt.play()
	if tw != null:
		tw.parallel().tween_property(nxt, "volume_db", target_db, FADE)
	else:
		nxt.volume_db = target_db
	return 1 - on


func _refresh_volumes() -> void:
	var m: AudioStreamPlayer = _music[_music_on]
	if m.playing:
		m.volume_db = db(music_volume)
	var a: AudioStreamPlayer = _amb[_amb_on]
	if a.playing:
		a.volume_db = _amb_db()
