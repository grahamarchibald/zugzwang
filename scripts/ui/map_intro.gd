class_name MapIntro
extends Control
## The opening (0.72.5): half a minute over the title's own map. Ships sail home by the lighthouse, its lamp goes out,
## the view travels inland to the smoking mountain and pulls back to the whole map, where the title takes over.
## Plays once, on the first start (VisualSettings "intro_seen"); Settings on the title screen plays it again. Any key
## or click ends it. Everything is a function of the time (`seek`), so a test or a picture can ask for any moment.
## The pieces come from tools/make_intro.py; the last frame is exactly the title's backdrop.

signal finished

const DIR := "res://assets/art/ui/intro/"
const MAP := Vector2(2560, 1440)
const LENGTH := 31.5
## The view's middle on the map and how near it is, over time.
const CAMERA := [[0.0, 395, 985, 2.25], [5.0, 500, 790, 2.1], [8.6, 575, 700, 2.35], [13.5, 860, 890, 2.1],
	[18.6, 1800, 470, 2.1], [23.4, 2160, 330, 2.2], [25.0, 2100, 370, 2.05], [29.6, 1280, 720, 1.0]]
const LINES := [
	[1.6, 6.2, "Every night, the lamp at Möwenspitz brings the ships home."],
	[7.6, 10.4, "Tonight it went dark."],
	[11.4, 15.6, "At Saint Wendel's they need someone to go and look."],
	[16.8, 20.6, "Upriver, in Eisenfurt, a king is buying bells."],
	[21.4, 24.8, "And the Aschenberg has begun to smoke."],
	[25.8, 30.2, "You could wait and see. But it is your move."],
]
## Sounds: when, which, louder or quieter, pitch.
const CUES := [[7.05, "debuff", -8.0, 0.8], [17.2, "bell", -3.0, 1.0], [19.6, "bell", -7.0, 0.89], [22.0, "fire", -12.0, 0.6],
	[28.7, "holy", -8.0, 0.8]]
const LAMP := Vector2(577, 571)
const LAMP_OUT := 7.05
const LAMP_LIT := 28.7
const CRATER := Vector2(2256, 228)
## Where the ships come from (they end where the map has them).
const SHIPS := {"ship_a": [Vector2(116, 756), Vector2(-60, 26)], "ship_b": [Vector2(250, 958), Vector2(-150, 44)]}
## Names on the map: their place in the lettered map, and when they are written in.
const NAMES := [[Rect2(105, 455, 390, 75), 1.0], [Rect2(465, 755, 240, 55), 3.2], [Rect2(715, 845, 280, 58), 10.6],
	[Rect2(515, 1008, 215, 62), 10.9], [Rect2(912, 937, 208, 60), 11.6], [Rect2(1570, 925, 212, 60), 13.8],
	[Rect2(1845, 255, 318, 75), 16.6], [Rect2(2150, 565, 300, 80), 18.8], [Rect2(2060, 375, 352, 80), 21.0]]
const WARM := Color(1.0, 0.72, 0.34)
const EMBER := Color(1.0, 0.36, 0.12)
## Lights in the night: place, size, colour, when they come on.
const LIGHTS := [[Vector2(792, 800), 44, WARM, 0.0], [Vector2(868, 775), 54, WARM, 0.0], [Vector2(930, 800), 36, WARM, 0.0],
	[Vector2(760, 990), 40, WARM, 0.0], [Vector2(852, 962), 44, WARM, 0.0], [Vector2(962, 1012), 40, WARM, 0.0],
	[Vector2(948, 1130), 36, WARM, 0.0], [Vector2(1100, 905), 40, WARM, 0.0],
	[Vector2(628, 850), 30, EMBER, 8.4], [Vector2(690, 892), 26, EMBER, 9.0], [Vector2(560, 812), 24, EMBER, 9.5],
	[Vector2(1800, 400), 70, WARM, 0.0], [Vector2(1900, 380), 80, WARM, 0.0], [Vector2(1960, 460), 70, WARM, 0.0],
	[Vector2(1680, 580), 60, WARM, 0.0], [Vector2(1850, 600), 50, WARM, 0.0], [Vector2(1580, 430), 46, WARM, 0.0],
	[Vector2(2280, 490), 60, WARM, 0.0]]
const NIGHT := Color(0.40, 0.48, 0.74)

const WATER := "shader_type canvas_item;
uniform sampler2D motion : filter_linear;
uniform float clock = 0.0;
uniform float amount = 1.0;
uniform vec3 tint = vec3(1.0);
void fragment() {
	vec2 px = UV * vec2(2560.0, 1440.0);
	vec4 m = texture(motion, UV);
	vec2 swell = vec2(sin(px.y * 0.045 + clock * 1.5) + sin(px.x * 0.021 - clock * 1.1),
		1.3 * sin(px.x * 0.034 + clock * 1.9) + 0.7 * sin((px.x + px.y) * 0.019 - clock * 1.3)) * 2.6;
	float rise = clamp((240.0 - px.y) / 170.0, 0.0, 1.0) * 0.8 + 0.2;
	vec2 curl = vec2(sin(px.y * 0.040 + px.x * 0.013 + clock * 1.25), cos(px.x * 0.031 + clock * 0.95)) * 7.5 * rise;
	COLOR = texture(TEXTURE, UV + (swell * m.r + curl * m.g) * amount / vec2(2560.0, 1440.0));
	// the mill's wheel turns: a circle seen a little from the side
	vec2 d = (px - vec2(1004.0, 1161.0)) / vec2(33.0, 38.5);
	if (dot(d, d) < 1.0) {
		float a = clock * 0.9 * amount;
		vec2 r = vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
		COLOR = texture(TEXTURE, (vec2(1004.0, 1161.0) + r * vec2(33.0, 38.5)) / vec2(2560.0, 1440.0));
	}
	COLOR.rgb *= tint;
}"

var time := 0.0
var playing := true
var _world: Node2D
var _paint: Node2D
var _water: ShaderMaterial
var _whole: Sprite2D          # the title's own map, faded in at the end
var _names: Array[Sprite2D] = []
var _ships := {}
var _glow: Glow
var _bars: Array[ColorRect] = []
var _line: Label
var _hint: Label
var _black: ColorRect
var _ended := false


## Only for a real player who has not seen it: never in tests and scripts.
static func due() -> bool:
	return DisplayServer.get_name() != "headless" and not OS.get_cmdline_args().has("-s") \
		and not bool(VisualSettings.get_value("intro_seen", false))


func _init() -> void:
	name = "MapIntro"
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world = Node2D.new()
	add_child(_world)
	_paint = Node2D.new()
	_world.add_child(_paint)
	var map := _sprite(load(DIR + "map.jpg"), Vector2.ZERO)
	_water = ShaderMaterial.new()
	_water.shader = Shader.new()
	_water.shader.code = WATER
	_water.set_shader_parameter("motion", load(DIR + "motion.png"))
	map.material = _water
	var lettered: Texture2D = load("res://assets/art/ui/brand/atlas.jpg")
	for n: Array in NAMES:
		var r: Rect2 = n[0]
		var s := _sprite(lettered, r.position)
		s.region_enabled = true
		s.region_rect = r
		_names.append(s)
	for id: String in SHIPS:
		_ships[id] = _sprite(load(DIR + id + ".png"), SHIPS[id][0])
	_whole = _sprite(lettered, Vector2.ZERO)
	_glow = Glow.new()
	_world.add_child(_glow)
	for i in 2:
		var bar := ColorRect.new()
		bar.color = Brand.SOOT
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
		_bars.append(bar)
	_line = Label.new()
	_line.add_theme_font_override("font", UiKit.font("italic"))
	_line.add_theme_color_override("font_color", Brand.RAG)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line)
	_hint = UiKit.label("Any key to skip", 13, Color(Brand.RAG, 0.55))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_black)
	resized.connect(func() -> void: seek(time))
	seek(time)


func _sprite(tex: Texture2D, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = at
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_paint.add_child(s)
	return s


func _process(delta: float) -> void:
	if not playing or _ended:
		return
	var was := time
	seek(time + minf(delta, 0.05))   # a slow frame (loading) must not eat the scene
	for c: Array in CUES:
		if was < float(c[0]) and time >= float(c[0]):
			Sfx.play(c[1], c[2], 0.0, c[3])
	if time >= LENGTH:
		_end(0.0)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var click := event as InputEventMouseButton
	var pad := event as InputEventJoypadButton
	if (key != null and key.pressed and not key.echo and not key.keycode in [KEY_F11, KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_META]) \
			or (click != null and click.pressed) or (pad != null and pad.pressed):
		get_viewport().set_input_as_handled()
		_end(0.45)


func _end(fade: float) -> void:
	if _ended:
		return
	_ended = true
	VisualSettings.set_value("intro_seen", true)
	if fade > 0.0:
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, fade)
		await tw.finished
	finished.emit()
	queue_free()


static func _ramp(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)


## The view at a moment: middle on the map (x, y) and nearness (z), on a smooth path through CAMERA.
static func camera_at(t: float) -> Vector3:
	var n := CAMERA.size()
	if t <= float(CAMERA[0][0]):
		return _key(0)
	for i in n - 1:
		var t0 := float(CAMERA[i][0])
		var t1 := float(CAMERA[i + 1][0])
		if t < t1:
			var out := Vector3.ZERO
			var before := maxi(i - 1, 0)
			var after := mini(i + 2, n - 1)
			for k in 3:
				# still at both ends; elsewhere the speed is that of the line between the neighbours
				var v0 := 0.0 if i == 0 else (_key(i + 1)[k] - _key(before)[k]) / (t1 - float(CAMERA[before][0]))
				var v1 := 0.0 if i + 1 == n - 1 else (_key(after)[k] - _key(i)[k]) / (float(CAMERA[after][0]) - t0)
				var u := (t - t0) / (t1 - t0)
				var h := t1 - t0
				out[k] = (2 * u * u * u - 3 * u * u + 1) * _key(i)[k] + (u * u * u - 2 * u * u + u) * h * v0 \
					+ (-2 * u * u * u + 3 * u * u) * _key(i + 1)[k] + (u * u * u - u * u) * h * v1
			return Vector3(out.x, out.y, maxf(1.0, out.z))
	return _key(n - 1)


static func _key(i: int) -> Vector3:
	return Vector3(CAMERA[i][1], CAMERA[i][2], CAMERA[i][3])


## Shows the scene as it is `t` seconds in.
func seek(t: float) -> void:
	time = t
	if _world == null:
		return
	var view := size
	if view.x < 1.0 or view.y < 1.0:
		return
	var cam := camera_at(t)
	var k := maxf(view.x / MAP.x, view.y / MAP.y) * cam.z
	var at := view * 0.5 - Vector2(cam.x, cam.y) * k
	at.x = clampf(at.x, view.x - MAP.x * k, 0.0)
	at.y = clampf(at.y, view.y - MAP.y * k, 0.0)
	_world.scale = Vector2(k, k)
	_world.position = at
	# everything comes to rest for the last frame
	var calm := _ramp(t, 27.0, 30.6)
	var night := lerpf(0.3, 1.0, _ramp(t, 1.0, 7.5)) * (1.0 - _ramp(t, 25.5, 29.8))
	var tint := Color.WHITE.lerp(NIGHT, night)
	_water.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))   # the shader writes its own colour
	for s: Sprite2D in _names + [_ships["ship_a"], _ships["ship_b"]]:
		s.modulate = Color(tint, s.modulate.a)
	_water.set_shader_parameter("clock", t)
	_water.set_shader_parameter("amount", 1.0 - calm)
	for i in NAMES.size():
		_names[i].modulate.a = _ramp(t, float(NAMES[i][1]), float(NAMES[i][1]) + 1.2)
	for id: String in SHIPS:
		var s: Sprite2D = _ships[id]
		var phase := 0.0 if id == "ship_a" else 1.7
		var way: Vector2 = SHIPS[id][1]
		s.position = (SHIPS[id][0] as Vector2) + way * pow(1.0 - clampf(t / 30.0, 0.0, 1.0), 1.4) \
			+ Vector2(0, sin(t * 1.3 + phase) * 3.0) * (1.0 - calm)
		s.rotation = sin(t * 0.9 + phase) * 0.012 * (1.0 - calm)
	_whole.modulate.a = _ramp(t, 29.4, 31.0)
	_glow.night = night
	_glow.time = t
	_glow.fade = 1.0 - _ramp(t, 29.8, 31.0)
	_glow.queue_redraw()
	var shut := view.y * 0.115 * _ramp(t, 0.0, 1.2) * (1.0 - _ramp(t, 30.2, 31.3))
	_bars[0].position = Vector2.ZERO
	_bars[0].size = Vector2(view.x, shut)
	_bars[1].position = Vector2(0, view.y - shut)
	_bars[1].size = Vector2(view.x, shut + 1.0)
	_line.position = Vector2(view.x * 0.05, view.y * 0.885)
	_line.size = Vector2(view.x * 0.9, view.y * 0.115)
	_line.add_theme_font_size_override("font_size", int(view.y * 0.041))
	var a := 0.0
	for l: Array in LINES:
		if t >= float(l[0]) and t < float(l[1]):
			_line.text = l[2]
			a = minf(_ramp(t, float(l[0]), float(l[0]) + 0.7), 1.0 - _ramp(t, float(l[1]) - 0.6, float(l[1])))
	_line.modulate.a = a
	_hint.position = Vector2(view.x - 190.0, 10.0)
	_hint.size = Vector2(170, 20)
	_hint.modulate.a = _ramp(t, 1.4, 2.4) * (1.0 - _ramp(t, 27.0, 28.0))
	_black.color.a = 1.0 - _ramp(t, 0.0, 2.0)


## How bright the lamp burns: it flickers, fails, and is lit again at the end.
static func lamp_at(t: float) -> float:
	if t >= LAMP_LIT:
		return smoothstep(LAMP_LIT, LAMP_LIT + 0.7, t)
	if t >= LAMP_OUT:
		return 0.0
	if t > LAMP_OUT - 1.3:
		return 0.35 + 0.65 * absf(sin(t * 17.0) * cos(t * 7.3))
	return 1.0


## The lights: the lamp and its beam, windows, the wreckers' red lanterns on the cliffs, the crater and its sparks.
class Glow:
	extends Node2D
	var time := 0.0
	var night := 0.0
	var fade := 1.0
	var _spot: GradientTexture2D

	func _init() -> void:
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = add
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.0)])
		_spot = GradientTexture2D.new()
		_spot.gradient = g
		_spot.width = 128
		_spot.height = 128
		_spot.fill = GradientTexture2D.FILL_RADIAL
		_spot.fill_from = Vector2(0.5, 0.5)
		_spot.fill_to = Vector2(1.0, 0.5)

	func _light(at: Vector2, r: float, c: Color, a: float) -> void:
		if a > 0.004:
			draw_texture_rect(_spot, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(c, a))

	func _draw() -> void:
		if fade <= 0.0:
			return
		for i in MapIntro.LIGHTS.size():
			var l: Array = MapIntro.LIGHTS[i]
			var on := smoothstep(float(l[3]), float(l[3]) + 0.8, time) * (0.85 + 0.15 * sin(time * (3.0 + i % 4) + i * 2.1))
			_light(l[0], float(l[1]), l[2], 0.5 * on * night * fade)
			if l[2] == MapIntro.EMBER:
				_light(l[0], float(l[1]) * 0.3, l[2], on * night * fade)
		# the beam goes round: long to the side, short towards us and away
		var lamp := MapIntro.lamp_at(time) * fade
		if lamp > 0.0:
			var turn := PI if time > MapIntro.LAMP_LIT else PI + time * 1.15
			var side := cos(turn)
			var far := MapIntro.LAMP + Vector2(side * 430.0, 6.0 + 22.0 * sin(turn))
			var half := 34.0 + 34.0 * absf(side)
			var near := Color(1.0, 0.93, 0.7, (0.25 + 0.5 * maxf(night, 0.4)) * lamp)
			draw_polygon(PackedVector2Array([MapIntro.LAMP + Vector2(0, -5), far + Vector2(0, -half), far + Vector2(0, half),
				MapIntro.LAMP + Vector2(0, 5)]), PackedColorArray([near, Color(near, 0.0), Color(near, 0.0), near]))
			_light(MapIntro.LAMP, 60.0 + 50.0 * maxf(0.0, sin(turn)), Color(1.0, 0.9, 0.62), 0.9 * lamp)
		# the mountain
		var wake := smoothstep(19.5, 23.0, time) * (1.0 - smoothstep(27.0, 30.0, time))
		_light(MapIntro.CRATER, 190.0, MapIntro.EMBER, wake * (0.62 + 0.1 * sin(time * 2.3)))
		_light(MapIntro.CRATER + Vector2(0, 4), 60.0, Color(1.0, 0.62, 0.25), wake * 0.9)
		for i in 46:
			var life := fposmod(time * (0.20 + 0.013 * (i % 7)) + i * 0.618, 1.0)
			var p := MapIntro.CRATER + Vector2(sin(i * 12.9) * 24.0 + life * (40.0 + 60.0 * sin(i * 4.1)) + sin(time * 2.0 + i) * 6.0,
				-life * (120.0 + 70.0 * cos(i * 7.7)))
			_light(p, 3.5 + 2.5 * sin(i * 3.3), Color(1.0, 0.6, 0.22), wake * (1.0 - life) * 1.0)
