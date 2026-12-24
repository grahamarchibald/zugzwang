class_name BattleFx
extends Node2D
## One battle effect, drawn in code: a projectile, a beam, a strike from above, something on the ground, an impact, an
## aura on the caster, a glow in the hand or a weapon trail. Made by the static functions below, which add it to a layer
## (a Node2D over the fighters) and return it; it frees itself when done. Presets live in data/anims.json "fx".
##
## Positions are in the layer's coordinates. k scales sizes with the fighters; rate is the battle speed. Projectiles,
## beams and strikes emit `arrived` when they reach the target (that is when the impact should show).

signal arrived

const PROJ_SHAPES := ["orb", "shard", "missile", "arrow", "blob", "rock", "hammer", "sigil", "thorn", "crescent", "phoenix"]
const SKY_STYLES := ["pillar", "lightning", "hammer", "rockfall"]
const GROUND_STYLES := ["nova", "glow", "roots", "spikes", "dust"]
const IMPACT_STYLES := ["burst", "slash", "pierce", "crush", "bite", "claw", "fire", "frost", "arcane", "holy", "shadow",
	"hex", "splash", "thorns", "blood", "lightning", "stun", "embers", "bubbles"]
const SELF_STYLES := ["motes", "aura", "bubble", "ice", "roar", "flames", "sparks", "gather", "flash", "pillar"]
const BEAM_STYLES := ["light", "drain"]

var kind := ""          # proj, beam, sky, ground, impact, self, glow, trail
var style := ""
var col := Color.WHITE
var core := Color.WHITE
var k := 1.0
var rate := 1.0
var dir := 1.0          # +1: the effect faces right (from the player toward the enemy)
var a := Vector2.ZERO   # from / centre / feet
var b := Vector2.ZERO   # to / chest
var life := 0.6         # seconds of the effect itself (particles may outlive it)
var hit_at := 0.0       # when `arrived` fires
var size := 1.0
var arc := 0.0
var big := false
var opts := {}
var t := 0.0
var _arrived := false
var _parts: Array = []
var _seed := 0.0
var _follow: Node2D = null   # glow / trail: the figure followed
var _samples: Array = []     # trail: [tip, base, age]
var _bolt: PackedVector2Array = PackedVector2Array()


# --------------------------------------------------------------------------- makers

static func _make(layer: Node, kind_: String, style_: String, fx: Dictionary, k_: float, rate_: float) -> BattleFx:
	var n := BattleFx.new()
	n.kind = kind_
	n.style = style_
	n.col = Color(String(fx.get("color", "#ffffff")))
	n.core = Color(String(fx.get("core", fx.get("color", "#ffffff"))))
	n.k = k_
	n.rate = maxf(rate_, 0.01)
	n.size = float(fx.get("size", 1.0))
	n.big = bool(fx.get("big", false))
	n.opts = fx
	n._seed = randf() * 100.0
	n.z_index = 5
	n.set_meta("layer", layer)
	return n


## Adds a made effect to its layer once its fields are set (its first particles go off then).
static func _add(n: BattleFx) -> BattleFx:
	(n.get_meta("layer") as Node).add_child(n)
	return n


## A projectile from `from` to `to`; emits `arrived` on reaching it.
static func projectile(layer: Node, from: Vector2, to: Vector2, shape: String, fx: Dictionary, k_: float, rate_: float) -> BattleFx:
	var n := _make(layer, "proj", shape, fx, k_, rate_)
	n.a = from
	n.b = to
	n.dir = signf(to.x - from.x) if to.x != from.x else 1.0
	n.hit_at = float(fx.get("time", 0.3))
	n.life = n.hit_at
	n.arc = float(fx.get("arc", {"arrow": 14.0, "blob": 46.0, "rock": 60.0, "hammer": 30.0}.get(shape, 0.0))) * k_
	return _add(n)


## A beam between two points for its time; `drain` flows from the target back to the caster.
static func beam(layer: Node, from: Vector2, to: Vector2, style_: String, fx: Dictionary, k_: float, rate_: float) -> BattleFx:
	var n := _make(layer, "beam", style_, fx, k_, rate_)
	n.a = from
	n.b = to
	n.dir = signf(to.x - from.x) if to.x != from.x else 1.0
	n.life = float(fx.get("time", 0.4)) + 0.15
	n.hit_at = n.life * 0.35
	return _add(n)


## Something from above onto a target (feet and chest points).
static func sky(layer: Node, feet: Vector2, chest: Vector2, style_: String, fx: Dictionary, k_: float, rate_: float) -> BattleFx:
	var n := _make(layer, "sky", style_, fx, k_, rate_)
	n.a = feet
	n.b = chest
	n.life = {"pillar": 0.75, "lightning": 0.5, "hammer": 0.6, "rockfall": 0.8}.get(style_, 0.6)
	n.hit_at = {"pillar": 0.1, "lightning": 0.04, "hammer": 0.22, "rockfall": 0.24}.get(style_, 0.1)
	return _add(n)


## Something on the ground around a target's feet.
static func ground(layer: Node, feet: Vector2, chest: Vector2, style_: String, fx: Dictionary, k_: float, rate_: float) -> BattleFx:
	var n := _make(layer, "ground", style_, fx, k_, rate_)
	n.a = feet
	n.b = chest
	n.life = {"nova": 0.7, "glow": 1.0, "roots": 1.0, "spikes": 0.85, "dust": 0.5}.get(style_, 0.7)
	n.hit_at = {"nova": 0.08, "glow": 0.15, "roots": 0.24, "spikes": 0.12, "dust": 0.0}.get(style_, 0.1)
	return _add(n)


## A mark where a blow or spell lands. d: the direction it came from (+1 = from the left).
static func impact(layer: Node, at: Vector2, style_: String, fx: Dictionary, k_: float, rate_: float, d: float = 1.0) -> BattleFx:
	var n := _make(layer, "impact", style_, fx, k_, rate_)
	n.a = at
	n.dir = d
	n.life = {"slash": 0.3, "pierce": 0.24, "claw": 0.32, "bite": 0.34, "stun": 0.9, "hex": 0.7, "holy": 0.45}.get(style_, 0.4)
	n.size = minf(n.size, 1.4) * (1.3 if n.big else 1.0)
	return _add(n)


## On the caster: feet and chest points, d = the way it faces.
static func on_self(layer: Node, feet: Vector2, chest: Vector2, style_: String, fx: Dictionary, k_: float, rate_: float, d: float = 1.0) -> BattleFx:
	var n := _make(layer, "self", style_, fx, k_, rate_)
	n.a = feet
	n.b = chest
	n.dir = d
	n.life = {"bubble": 1.0, "ice": 1.0, "gather": 0.6, "flash": 0.3, "roar": 0.7, "pillar": 0.8}.get(style_, 0.85)
	n.hit_at = {"gather": 0.42}.get(style_, 0.1)
	return _add(n)


## A glow gathering in a figure's hand while it winds up a spell.
static func hand_glow(layer: Node, fig: Node2D, fx: Dictionary, k_: float, rate_: float, seconds: float) -> BattleFx:
	var n := _make(layer, "glow", "", fx, k_, rate_)
	n._follow = fig
	n.life = maxf(seconds * rate_, 0.05)
	_add(n)
	n.a = n._local(fig.call("hand_point"))
	return n


## The swept trail of a figure's weapon between t0 and t1 seconds from now (battle-speed seconds).
static func trail(layer: Node, fig: Node2D, t0: float, t1: float, color: Color, k_: float, rate_: float) -> BattleFx:
	var n := _make(layer, "trail", "", {}, k_, rate_)
	n.col = color
	n._follow = fig
	n.hit_at = t0 * rate_
	n.life = t1 * rate_
	return _add(n)


## A point in canvas space (from a figure) in the layer's space.
func _local(canvas_point: Variant) -> Vector2:
	return (get_parent() as Node2D).to_local(canvas_point) if get_parent() is Node2D else Vector2(canvas_point)


# --------------------------------------------------------------------------- particles

func _emit(count: int, at: Vector2, spd: Vector2, angle: Vector2, lifes: Vector2, sizes: Vector2, c: Color, shape: String = "dot",
		g: float = 0.0, drag: float = 1.5, spread_pos: float = 0.0) -> void:
	for i in count:
		var ang := deg_to_rad(randf_range(angle.x, angle.y))
		var sp := randf_range(spd.x, spd.y) * k
		var p := at + Vector2(randf_range(-spread_pos, spread_pos), randf_range(-spread_pos, spread_pos)) * k
		var lf := randf_range(lifes.x, lifes.y)
		_parts.append({"p": p, "v": Vector2(cos(ang), sin(ang)) * sp, "life": lf, "age": 0.0, "size": randf_range(sizes.x, sizes.y) * k,
			"c": c, "shape": shape, "g": g * k, "drag": drag, "rot": randf() * TAU, "spin": randf_range(-8.0, 8.0)})


func _step_parts(dt: float) -> void:
	var keep: Array = []
	for q: Dictionary in _parts:
		q["age"] = float(q["age"]) + dt
		if float(q["age"]) >= float(q["life"]):
			continue
		var v: Vector2 = q["v"]
		v.y += float(q["g"]) * dt
		v *= maxf(0.0, 1.0 - float(q["drag"]) * dt)
		q["v"] = v
		q["p"] = (q["p"] as Vector2) + v * dt
		q["rot"] = float(q["rot"]) + float(q["spin"]) * dt
		keep.append(q)
	_parts = keep


func _draw_parts() -> void:
	for q: Dictionary in _parts:
		var u := float(q["age"]) / float(q["life"])
		var c: Color = q["c"]
		var al := c.a * (1.0 - u * u)
		var p: Vector2 = q["p"]
		var s := float(q["size"])
		match String(q["shape"]):
			"spark":
				var v: Vector2 = q["v"]
				var tail := v.normalized() * maxf(s * 2.5, v.length() * 0.04)
				draw_line(p - tail, p, Color(c, al), maxf(1.0, s * 0.5), true)
			"sq":
				draw_set_transform(p, float(q["rot"]))
				draw_rect(Rect2(-s * 0.5, -s * 0.5, s, s), Color(c, al))
				draw_set_transform(Vector2.ZERO)
			"diamond":
				draw_set_transform(p, float(q["rot"]))
				draw_colored_polygon(PackedVector2Array([Vector2(0, -s * 1.4), Vector2(s * 0.5, 0), Vector2(0, s * 1.4), Vector2(-s * 0.5, 0)]), Color(c, al))
				draw_set_transform(Vector2.ZERO)
			"star":
				var r := s * (1.0 - u * 0.5)
				draw_line(p - Vector2(r, 0), p + Vector2(r, 0), Color(c, al), maxf(1.0, s * 0.3), true)
				draw_line(p - Vector2(0, r), p + Vector2(0, r), Color(c, al), maxf(1.0, s * 0.3), true)
				draw_circle(p, s * 0.25, Color(1, 1, 1, al))
			"ring":
				draw_arc(p, s * (0.6 + u * 0.8), 0, TAU, 12, Color(c, al), maxf(1.0, s * 0.2), true)
			"leaf":
				draw_set_transform(p, float(q["rot"]))
				draw_colored_polygon(PackedVector2Array([Vector2(-s, 0), Vector2(0, -s * 0.45), Vector2(s, 0), Vector2(0, s * 0.45)]), Color(c, al))
				draw_set_transform(Vector2.ZERO)
			"smoke":
				draw_circle(p, s * (0.6 + u * 0.9), Color(c, al * 0.5))
			_:
				draw_circle(p, s * (1.0 - u * 0.4), Color(c, al))


# --------------------------------------------------------------------------- lifecycle

func _ready() -> void:
	_start()


func _start() -> void:
	match kind:
		"impact":
			_impact_burst()
		"self":
			_self_burst()
		"ground":
			if style == "dust":
				_emit(16, a, Vector2(80, 220), Vector2(-180, 0), Vector2(0.3, 0.55), Vector2(4, 9), Color(col, 0.6), "smoke", 0.0, 3.0, 10)
			elif style == "glow":
				_emit(14, a, Vector2(20, 60), Vector2(-120, -60), Vector2(0.5, 0.9), Vector2(2, 4), core, "dot", -40.0, 0.5, 40)


func _process(delta: float) -> void:
	var dt := delta * rate
	t += dt
	if _follow != null and not is_instance_valid(_follow):
		_follow = null
	match kind:
		"proj":
			_proj_tick(dt)
		"beam":
			_beam_tick(dt)
		"sky":
			_sky_tick(dt)
		"ground":
			_ground_tick(dt)
		"self":
			_self_tick(dt)
		"glow":
			_glow_tick(dt)
		"trail":
			_trail_tick(dt)
	if not _arrived and t >= hit_at and kind in ["proj", "beam", "sky", "ground", "self"]:
		_arrived = true
		arrived.emit()
	_step_parts(dt)
	queue_redraw()
	if t >= life and _parts.is_empty() and (kind != "trail" or _samples.is_empty()):
		if not _arrived:
			_arrived = true
			arrived.emit()
		queue_free()


## Runs the effect forward without waiting on frames (contact sheets and tests).
func advance(seconds: float, step: float = 1.0 / 60.0) -> void:
	var left := seconds
	while left > 0.0:
		var d := minf(step, left)
		_process(d / rate)
		left -= d


func _draw() -> void:
	match kind:
		"proj":
			if t < life:
				_draw_proj()
		"beam":
			_draw_beam()
		"sky":
			_draw_sky()
		"ground":
			_draw_ground()
		"impact":
			_draw_impact()
		"self":
			_draw_self()
		"glow":
			_draw_glow()
		"trail":
			_draw_trail()
	_draw_parts()


func _env(t0: float, t1: float, fade_in: float = 0.08, fade_out: float = 0.25) -> float:
	## 0..1 envelope: up over fade_in from t0, down over fade_out before t1.
	if t < t0 or t > t1:
		return 0.0
	return clampf((t - t0) / maxf(fade_in, 0.001), 0.0, 1.0) * clampf((t1 - t) / maxf(fade_out, 0.001), 0.0, 1.0)


# --------------------------------------------------------------------------- projectiles

func _proj_pos(u: float) -> Vector2:
	var p := a.lerp(b, u) + Vector2(0, -arc * 4.0 * u * (1.0 - u))
	if style == "missile":
		var d := (b - a).normalized()
		p += Vector2(-d.y, d.x) * sin(u * TAU * 1.5 + _seed) * 16.0 * k * (1.0 - u)
	return p


func _proj_tick(_dt: float) -> void:
	if t >= life:
		return
	var u := clampf(t / life, 0.0, 1.0)
	var p := _proj_pos(u)
	var back := Vector2(-dir * 60, 0)
	match style:
		"orb", "phoenix":
			_emit(2 if style == "orb" else 4, p, Vector2(10, 60), Vector2(150, 210) if dir > 0 else Vector2(-30, 30), Vector2(0.18, 0.4), Vector2(2, 5) * size, col)
			_emit(1, p, Vector2(5, 30), Vector2(0, 360), Vector2(0.1, 0.25), Vector2(1.5, 3) * size, core)
		"shard":
			_emit(1, p, Vector2(10, 40), Vector2(0, 360), Vector2(0.2, 0.4), Vector2(2, 4) * size, core, "sq", 30.0)
		"missile", "sigil", "crescent":
			_emit(1, p, Vector2(5, 30), Vector2(0, 360), Vector2(0.2, 0.4), Vector2(3, 6), core if style != "sigil" else col, "star")
		"blob":
			if randf() < 0.4:
				_emit(1, p, Vector2(0, 20), Vector2(80, 100), Vector2(0.3, 0.5), Vector2(2, 4), col, "dot", 400.0)
		"rock":
			if randf() < 0.5:
				_emit(1, p, Vector2(10, 30), Vector2(0, 360), Vector2(0.2, 0.4), Vector2(3, 6), Color(col, 0.5), "smoke")
		"thorn":
			if randf() < 0.4:
				_emit(1, p, Vector2(10, 30), Vector2(0, 360), Vector2(0.3, 0.5), Vector2(3, 5), core, "leaf", 60.0)
		"hammer":
			_emit(1, p, Vector2(5, 20), Vector2(0, 360), Vector2(0.2, 0.35), Vector2(2, 4), core)
		"arrow":
			if big:
				_emit(2, p + back * 0.2 * k, Vector2(5, 20), Vector2(0, 360), Vector2(0.15, 0.3), Vector2(2, 4), col)


func _draw_proj() -> void:
	var u := clampf(t / life, 0.0, 1.0)
	var p := _proj_pos(u)
	var p2 := _proj_pos(minf(u + 0.02, 1.0))
	var d := (p2 - p).normalized() if p2 != p else Vector2(dir, 0)
	var perp := Vector2(-d.y, d.x)
	var r := 9.0 * k * size
	var flick := 1.0 + 0.12 * sin(t * 45.0 + _seed)
	match style:
		"orb", "phoenix":
			draw_circle(p, r * 2.1 * flick, Color(col, 0.16))
			draw_circle(p, r * 1.4 * flick, Color(col, 0.45))
			draw_circle(p, r, col)
			draw_circle(p, r * 0.55, core)
			if style == "phoenix":
				var flap := sin(t * 28.0) * 0.6
				for side: float in [-1.0, 1.0]:
					var w1 := p - d * r * 0.4 + perp * side * r * 0.3
					var w2 := p - d * r * 2.6 + perp * side * r * (2.2 + flap * side)
					var w3 := p - d * r * 1.2 + perp * side * r * 0.2
					draw_colored_polygon(PackedVector2Array([w1, w2, w3]), Color(col, 0.8))
			if bool(opts.get("spin", false)):
				for i in 3:
					var ang := t * 9.0 + i * TAU / 3.0
					var q := p + Vector2(cos(ang), sin(ang)) * r * 1.5
					draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r * 0.5), q + Vector2(r * 0.2, 0), q + Vector2(0, r * 0.5), q - Vector2(r * 0.2, 0)]), core)
		"shard":
			var tip := p + d * r * 2.6
			var tail := p - d * r * 1.6
			draw_colored_polygon(PackedVector2Array([tip, p + perp * r * 0.6, tail, p - perp * r * 0.6]), Color(col, 0.9))
			draw_colored_polygon(PackedVector2Array([tip, p + perp * r * 0.25, p - d * r * 0.6, p - perp * r * 0.25]), core)
			draw_circle(p, r * 1.6, Color(col, 0.12))
		"missile":
			draw_circle(p, r * 1.3, Color(col, 0.25))
			draw_circle(p, r * 0.7, col)
			draw_circle(p, r * 0.35, core)
		"arrow":
			var L := 30.0 * k * size
			if big:
				draw_line(p - d * L * 3.0, p, Color(col, 0.35), 7.0 * k, true)
			draw_line(p - d * L, p, Color("#6a4a2a"), 2.4 * k, true)
			draw_colored_polygon(PackedVector2Array([p + d * 7 * k, p + perp * 3.2 * k - d * 2 * k, p - perp * 3.2 * k - d * 2 * k]), Color("#c8ccd4"))
			for side: float in [-1.0, 1.0]:
				draw_line(p - d * L, p - d * (L - 8 * k) + perp * side * 4 * k, col, 2.0 * k, true)
		"blob":
			var wob := Vector2(sin(t * 30.0), cos(t * 26.0)) * r * 0.15
			draw_circle(p, r * 1.1, Color(col, 0.35))
			draw_circle(p + wob, r * 0.8, col)
			draw_circle(p - d * r * 0.9 - wob, r * 0.4, col)
			draw_circle(p + perp * r * 0.2 - d * r * 0.1, r * 0.3, core)
		"rock":
			var pts := PackedVector2Array()
			for i in 7:
				var ang := i * TAU / 7.0 + t * 12.0
				pts.append(p + Vector2(cos(ang), sin(ang)) * r * (0.9 + 0.3 * sin(i * 2.3 + _seed)))
			draw_colored_polygon(pts, col)
			draw_circle(p - Vector2(r * 0.2, r * 0.25), r * 0.35, core)
		"hammer":
			draw_circle(p, r * 2.2, Color(col, 0.18))
			draw_set_transform(p, t * 16.0 * dir)
			draw_rect(Rect2(-r * 0.18, -r * 0.2, r * 0.36, r * 2.2), Color("#7a5a30"))
			draw_rect(Rect2(-r * 1.0, -r * 1.0, r * 2.0, r * 0.9), col)
			draw_rect(Rect2(-r * 0.8, -r * 0.85, r * 1.6, r * 0.35), core)
			draw_set_transform(Vector2.ZERO)
		"sigil":
			draw_circle(p, r * 1.9, Color(col, 0.2))
			_star(p, r * 1.4, t * 6.0, Color(core, 0.95), 2.0 * k)
			draw_arc(p, r * 1.5, 0, TAU, 24, Color(col, 0.9), 1.6 * k, true)
		"thorn":
			draw_colored_polygon(PackedVector2Array([p + d * r * 1.8, p + perp * r * 0.4, p - d * r * 1.2, p - perp * r * 0.4]), col)
			draw_line(p - d * r * 1.2, p + d * r * 1.4, core, 1.2 * k, true)
		"crescent":
			draw_circle(p, r * 2.0, Color(col, 0.15))
			var ang := t * 14.0 * dir
			draw_arc(p, r * 1.4, ang, ang + PI * 1.25, 20, col, r * 0.7, true)
			draw_arc(p, r * 1.4, ang + 0.2, ang + PI * 1.05, 16, core, r * 0.25, true)


func _star(c: Vector2, r: float, rot: float, color: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 6:
		var ang := rot + (i * 2 % 5) * TAU / 5.0 - PI / 2
		pts.append(c + Vector2(cos(ang), sin(ang)) * r)
	draw_polyline(pts, color, w, true)


# --------------------------------------------------------------------------- beams

func _beam_tick(_dt: float) -> void:
	var e := _env(0.0, life, 0.06, 0.15)
	if e <= 0.0:
		return
	if style == "drain":
		_emit(2, b + Vector2(randf_range(-10, 10), randf_range(-14, 14)) * k, Vector2(0, 0), Vector2(0, 0), Vector2(0.35, 0.5), Vector2(2, 4), core)
		for q: Dictionary in _parts:
			if float(q["age"]) < 0.02:
				q["v"] = (a - (q["p"] as Vector2)) / float(q["life"])
				q["drag"] = 0.0
	else:
		var u := randf()
		_emit(1, a.lerp(b, u), Vector2(20, 60), Vector2(0, 360), Vector2(0.15, 0.3), Vector2(2, 4), core, "spark")


func _draw_beam() -> void:
	var e := _env(0.0, life, 0.06, 0.15)
	if e <= 0.0:
		return
	var w := 9.0 * k * e * (1.0 + 0.15 * sin(t * 50.0))
	if style == "drain":
		var pts := PackedVector2Array()
		for i in 21:
			var u := i / 20.0
			var p := b.lerp(a, u)
			var dd := (a - b).normalized()
			pts.append(p + Vector2(-dd.y, dd.x) * sin(u * 12.0 - t * 18.0) * 8.0 * k * sin(u * PI))
		draw_polyline(pts, Color(col, 0.35 * e), w * 1.6, true)
		draw_polyline(pts, Color(col, 0.85 * e), w * 0.6, true)
		draw_polyline(pts, Color(core, e), w * 0.2, true)
	else:
		draw_line(a, b, Color(col, 0.3 * e), w * 2.4, true)
		draw_line(a, b, Color(col, 0.9 * e), w, true)
		draw_line(a, b, Color(core, e), w * 0.35, true)
		draw_circle(b, w * 1.4, Color(core, 0.6 * e))


# --------------------------------------------------------------------------- from above

func _sky_tick(_dt: float) -> void:
	match style:
		"pillar":
			if t < life * 0.8:
				_emit(2, a + Vector2(randf_range(-24, 24) * k * size, 0), Vector2(60, 160), Vector2(-100, -80), Vector2(0.3, 0.6), Vector2(2, 4), core)
		"lightning":
			if _bolt.is_empty() or fmod(t, 0.05) < 0.017:
				_bolt = _jag(Vector2(b.x + randf_range(-40, 40) * k, b.y - 700.0), b, 11, 26.0 * k)
		"rockfall":
			for i in 5:
				var land := 0.24 + i * 0.07
				if t >= land and t - land < 0.017:
					var at := b + Vector2((i - 2) * 16.0 * k, randf_range(-20, 30) * k)
					_emit(8, at, Vector2(60, 180), Vector2(-170, -10), Vector2(0.3, 0.5), Vector2(4, 9), Color(col, 0.55), "smoke", 0.0, 3.0)
					_emit(5, at, Vector2(100, 240), Vector2(-160, -20), Vector2(0.4, 0.6), Vector2(3, 6), col, "sq", 600.0)
		"hammer":
			if t >= hit_at and t - hit_at < 0.02:
				_emit(14, b, Vector2(120, 300), Vector2(0, 360), Vector2(0.2, 0.45), Vector2(2, 4), core, "spark")


func _jag(from: Vector2, to: Vector2, n: int, amp: float) -> PackedVector2Array:
	var pts := PackedVector2Array([from])
	var dd := (to - from)
	var perp := Vector2(-dd.y, dd.x).normalized()
	for i in range(1, n):
		pts.append(from + dd * (i / float(n)) + perp * randf_range(-amp, amp))
	pts.append(to)
	return pts


func _draw_sky() -> void:
	match style:
		"pillar":
			var e := _env(0.0, life, 0.08, 0.35)
			var w := (16.0 if bool(opts.get("thin", false)) else 32.0) * k * size * (0.6 + 0.4 * e)
			var top := a.y - 900.0
			draw_rect(Rect2(a.x - w * 0.9, top, w * 1.8, a.y - top), Color(col, 0.22 * e))
			draw_rect(Rect2(a.x - w * 0.5, top, w, a.y - top), Color(col, 0.6 * e))
			draw_rect(Rect2(a.x - w * 0.16, top, w * 0.32, a.y - top), Color(core, 0.95 * e))
			_ellipse(a, Vector2(w * 2.4, w * 0.45), Color(col, 0.35 * e))
		"lightning":
			var e := _env(0.0, life, 0.01, 0.3)
			if not _bolt.is_empty():
				draw_polyline(_bolt, Color(col, 0.3 * e), 11.0 * k, true)
				draw_polyline(_bolt, Color(col, 0.9 * e), 4.0 * k, true)
				draw_polyline(_bolt, Color(core, e), 1.6 * k, true)
			draw_circle(b, 34.0 * k * e, Color(core, 0.35 * e))
		"hammer":
			var u := clampf(t / hit_at, 0.0, 1.0)
			var p := Vector2(b.x, lerpf(b.y - 420.0, b.y - 18.0 * k, u * u))
			var e := 1.0 if t < hit_at else _env(hit_at, life, 0.0, 0.35)
			var r := 16.0 * k
			draw_circle(p, r * 2.4, Color(col, 0.2 * e))
			draw_rect(Rect2(p.x - r * 0.25, p.y - r * 3.0, r * 0.5, r * 2.6), Color(Color("#7a5a30"), e))
			draw_rect(Rect2(p.x - r * 1.3, p.y - r * 0.6, r * 2.6, r * 1.3), Color(col, e))
			draw_rect(Rect2(p.x - r * 1.1, p.y - r * 0.45, r * 2.2, r * 0.45), Color(core, e))
			if t >= hit_at:
				var v := clampf((t - hit_at) / 0.3, 0.0, 1.0)
				draw_arc(b, (20.0 + 70.0 * v) * k, 0, TAU, 32, Color(core, 0.8 * (1.0 - v)), 4.0 * k, true)
		"rockfall":
			for i in 5:
				var land := 0.24 + i * 0.07
				var start := land - 0.22
				if t < start or t > land:
					continue
				var u := (t - start) / 0.22
				var p := b + Vector2((i - 2) * 16.0 * k, lerpf(-420.0, 0.0, u * u))
				var pts := PackedVector2Array()
				for j in 6:
					var ang := j * TAU / 6.0 + t * 8.0 + i
					pts.append(p + Vector2(cos(ang), sin(ang)) * (9.0 + i % 3 * 3.0) * k)
				draw_colored_polygon(pts, col)


func _ellipse(c: Vector2, r: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var ang := TAU * i / 28.0
		pts.append(c + Vector2(cos(ang) * r.x, sin(ang) * r.y))
	draw_colored_polygon(pts, color)


func _ellipse_ring(c: Vector2, r: Vector2, color: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var ang := TAU * i / 32.0
		pts.append(c + Vector2(cos(ang) * r.x, sin(ang) * r.y))
	draw_polyline(pts, color, w, true)


# --------------------------------------------------------------------------- on the ground

func _ground_tick(_dt: float) -> void:
	match style:
		"nova":
			if t < 0.3:
				_emit(2, a + Vector2(randf_range(-1, 1) * 100.0 * k * t / 0.3, 0), Vector2(20, 60), Vector2(-120, -60), Vector2(0.3, 0.5), Vector2(2, 4), core, "sq", -20.0)
		"glow":
			if randf() < 0.5 and t < life * 0.8:
				_emit(1, a + Vector2(randf_range(-80, 80) * k, 0), Vector2(30, 70), Vector2(-95, -85), Vector2(0.5, 0.8), Vector2(2, 3.5), core)
		"spikes":
			if t < 0.15:
				_emit(2, a + Vector2(randf_range(-60, 60) * k, 0), Vector2(40, 120), Vector2(-150, -30), Vector2(0.3, 0.5), Vector2(2, 4), core, "sq", 300.0)


func _draw_ground() -> void:
	match style:
		"nova":
			var u := clampf(t / 0.45, 0.0, 1.0)
			var e := 1.0 - clampf((t - 0.3) / 0.4, 0.0, 1.0)
			var rx := lerpf(14.0, 120.0, 1.0 - (1.0 - u) * (1.0 - u)) * k
			_ellipse(a, Vector2(rx, rx * 0.24), Color(col, 0.18 * e))
			_ellipse_ring(a, Vector2(rx, rx * 0.24), Color(core, 0.9 * e), 4.0 * k)
			for i in 10:
				var ang := i * TAU / 10.0 + 0.3
				var base := a + Vector2(cos(ang) * rx * 0.85, sin(ang) * rx * 0.2)
				var h := 26.0 * k * e * (0.6 + 0.4 * sin(i * 1.7))
				draw_colored_polygon(PackedVector2Array([base + Vector2(-5 * k, 0), base + Vector2(0, -h), base + Vector2(5 * k, 0)]), Color(col, 0.85 * e))
		"glow":
			var e := _env(0.0, life, 0.15, 0.45)
			var rx := 96.0 * k * (0.85 + 0.15 * sin(t * 6.0))
			_ellipse(a, Vector2(rx, rx * 0.22), Color(col, 0.28 * e))
			_ellipse(a, Vector2(rx * 0.6, rx * 0.13), Color(core, 0.35 * e))
			_ellipse_ring(a, Vector2(rx, rx * 0.22), Color(core, 0.8 * e), 2.5 * k)
		"roots":
			var grow := clampf(t / 0.28, 0.0, 1.0)
			var e := 1.0 - clampf((t - 0.65) / 0.35, 0.0, 1.0)
			for i in 6:
				var x0 := (i - 2.5) * 16.0 * k
				var h := (60.0 + (i * 37 % 4) * 12.0) * k * (1.0 - (1.0 - grow) * (1.0 - grow))
				var pts := PackedVector2Array()
				for j in 9:
					var u := j / 8.0
					var sway := sin(u * 4.0 + i * 1.3) * 12.0 * k * u
					pts.append(a + Vector2(x0 * (1.0 - u * 0.6) + sway, -h * u))
				draw_polyline(pts, Color(col, e), 6.0 * k * (1.0 - 0.0), true)
				draw_polyline(pts, Color(core, 0.8 * e), 2.0 * k, true)
				var tip := pts[pts.size() - 1]
				draw_circle(tip, 3.0 * k, Color(core, e))
			_ellipse(a, Vector2(70 * k, 12 * k), Color(col, 0.35 * e))
		"spikes":
			var grow := clampf(t / 0.12, 0.0, 1.0)
			var e := 1.0 - clampf((t - 0.5) / 0.35, 0.0, 1.0)
			for i in 9:
				var x := (i - 4) * 15.0 * k
				var h := (50.0 + (i * 53 % 5) * 14.0) * k * grow * (1.0 - absf(i - 4) / 7.0)
				var base := a + Vector2(x, 4.0 * k * absf(i - 4))
				var lean := (i - 4) * 4.0 * k
				draw_colored_polygon(PackedVector2Array([base + Vector2(-9 * k, 0), base + Vector2(lean, -h), base + Vector2(9 * k, 0)]), Color(col, 0.85 * e))
				draw_line(base + Vector2(-2 * k, 0), base + Vector2(lean, -h), Color(core, e), 2.0 * k, true)
		"dust":
			pass


# --------------------------------------------------------------------------- impacts

func _impact_burst() -> void:
	var s := size
	var fwd := Vector2(-50, 50) if dir > 0 else Vector2(130, 230)
	match style:
		"burst":
			_emit(12, a, Vector2(120, 300), Vector2(0, 360), Vector2(0.2, 0.4), Vector2(2, 4) * s, core, "spark")
		"slash", "pierce", "claw":
			_emit(int(10 * s), a, Vector2(160, 360), fwd, Vector2(0.15, 0.35), Vector2(2, 3.5) * s, core, "spark")
		"crush":
			_emit(int(12 * s), a, Vector2(140, 320), Vector2(0, 360), Vector2(0.15, 0.35), Vector2(2, 4) * s, core, "spark")
			_emit(8, a + Vector2(0, 30 * k), Vector2(40, 120), Vector2(-170, -10), Vector2(0.3, 0.5), Vector2(5, 10), Color(Color("#a89878"), 0.5), "smoke", 0.0, 3.0)
		"bite", "blood":
			_emit(int(10 * s), a, Vector2(80, 220), Vector2(-160, -20), Vector2(0.4, 0.7), Vector2(2, 4) * s, Color(col if style == "blood" else Color("#b01818")), "dot", 700.0)
		"fire":
			_emit(int(18 * s), a, Vector2(60, 220), Vector2(0, 360), Vector2(0.3, 0.6), Vector2(4, 8) * s, col, "dot", -200.0, 2.5)
			_emit(int(8 * s), a, Vector2(40, 160), Vector2(0, 360), Vector2(0.2, 0.4), Vector2(3, 6) * s, core, "dot", -150.0)
			_emit(5, a, Vector2(10, 40), Vector2(-120, -60), Vector2(0.6, 0.9), Vector2(8, 14), Color(0.2, 0.18, 0.16, 0.5), "smoke", -80.0)
		"frost":
			_emit(int(12 * s), a, Vector2(120, 280), Vector2(0, 360), Vector2(0.3, 0.5), Vector2(3, 5) * s, core, "diamond", 250.0)
			_emit(6, a, Vector2(10, 50), Vector2(0, 360), Vector2(0.5, 0.8), Vector2(10, 16), Color(col, 0.4), "smoke")
		"arcane":
			_emit(int(10 * s), a, Vector2(80, 240), Vector2(0, 360), Vector2(0.3, 0.55), Vector2(4, 8) * s, core, "star")
		"holy":
			_emit(int(12 * s), a, Vector2(40, 160), Vector2(0, 360), Vector2(0.4, 0.7), Vector2(2, 4) * s, core, "dot", -120.0)
		"shadow":
			_emit(int(12 * s), a, Vector2(30, 120), Vector2(0, 360), Vector2(0.5, 0.8), Vector2(8, 14) * s, Color(col, 0.7), "smoke", -60.0)
			_emit(6, a, Vector2(80, 200), Vector2(0, 360), Vector2(0.2, 0.4), Vector2(2, 3), core, "spark")
		"hex":
			_emit(8, a, Vector2(30, 90), Vector2(0, 360), Vector2(0.4, 0.7), Vector2(3, 5), core, "star")
		"splash":
			_emit(int(14 * s), a, Vector2(100, 260), Vector2(-170, -10), Vector2(0.4, 0.7), Vector2(3, 6) * s, col, "dot", 700.0)
		"thorns":
			_emit(int(12 * s), a, Vector2(100, 240), Vector2(0, 360), Vector2(0.2, 0.4), Vector2(2, 4) * s, col, "spark")
			_emit(6, a, Vector2(40, 120), Vector2(0, 360), Vector2(0.5, 0.8), Vector2(3, 5), core, "leaf", 120.0)
		"lightning":
			_emit(int(14 * s), a, Vector2(180, 380), Vector2(0, 360), Vector2(0.1, 0.25), Vector2(2, 4) * s, core, "spark")
		"embers":
			_emit(7, a, Vector2(20, 60), Vector2(-130, -50), Vector2(0.4, 0.7), Vector2(2, 4), col, "dot", -120.0, 1.0, 16)
		"bubbles":
			_emit(6, a, Vector2(20, 50), Vector2(-120, -60), Vector2(0.5, 0.8), Vector2(4, 7), col, "ring", -60.0, 1.0, 14)
		"stun":
			_emit(int(10 * s), a, Vector2(90, 240), Vector2(0, 360), Vector2(0.25, 0.55), Vector2(4, 7) * s, Color("#ffe070"), "star")
			_emit(int(12 * s), a, Vector2(140, 300), Vector2(0, 360), Vector2(0.15, 0.35), Vector2(2, 3.5) * s, Color("#fff8d0"), "spark")


func _draw_impact() -> void:
	var u := clampf(t / life, 0.0, 1.0)
	var e := 1.0 - u
	var s := size * k
	match style:
		"burst", "crush", "fire", "arcane", "holy", "shadow", "frost", "lightning":
			draw_arc(a, (10.0 + 60.0 * u) * s, 0, TAU, 28, Color(core if style != "shadow" else col, 0.8 * e), 3.0 * s * e + 0.5, true)
	match style:
		"slash":
			_slash_arc(a, 46.0 * s, e, 0.0)
			if big:
				_slash_arc(a + Vector2(0, 14) * s, 40.0 * s, e, 0.35)
		"pierce":
			var L := 70.0 * s
			var p0 := a - Vector2(dir * L * 0.6, 0)
			var p1 := a + Vector2(dir * L, 0)
			draw_line(p0, p1, Color(col, 0.45 * e), 10.0 * s * e + 0.5, true)
			draw_line(p0.lerp(p1, 0.3), p1, Color(core, e), 3.0 * s * e + 0.5, true)
		"crush":
			var r := (12.0 + 24.0 * minf(u * 3.0, 1.0)) * s
			var pts := PackedVector2Array()
			for i in 16:
				var ang := i * TAU / 16.0 + 0.2
				pts.append(a + Vector2(cos(ang), sin(ang)) * r * (1.0 if i % 2 == 0 else 0.42))
			draw_colored_polygon(pts, Color(core, 0.55 * e * e))
		"bite":
			var close := clampf(u * 3.0, 0.0, 1.0)
			for side: float in [-1.0, 1.0]:
				var c := a + Vector2(0, side * (24.0 - 18.0 * close) * s)
				draw_arc(c, 26.0 * s, (PI * 0.15 if side < 0 else PI * 1.15), (PI * 0.85 if side < 0 else PI * 1.85), 16, Color(Color("#f4ead0"), e), 4.0 * s, true)
				for j in 4:
					var ang := (PI * (0.25 + j * 0.17)) if side < 0 else (PI * (1.25 + j * 0.17))
					var base := c + Vector2(cos(ang), sin(ang)) * 26.0 * s
					draw_colored_polygon(PackedVector2Array([base + Vector2(-3, 0) * s, base + Vector2(3, 0) * s, base + Vector2(0, -side * 10.0) * s]), Color(Color("#f4ead0"), e))
		"claw":
			for i in 3:
				var off := Vector2((i - 1) * 16.0, (i - 1) * -6.0) * s
				var p0 := a + off + Vector2(-26 * dir, -36) * s
				var p1 := a + off + Vector2(26 * dir, 36) * s
				var grow := clampf(u * 4.0, 0.0, 1.0)
				draw_line(p0, p0.lerp(p1, grow), Color(col, 0.9 * e), 5.0 * s, true)
				draw_line(p0, p0.lerp(p1, grow), Color(Color.WHITE, 0.7 * e), 1.6 * s, true)
		"holy":
			var r := (30.0 + 50.0 * minf(u * 2.5, 1.0)) * s
			draw_colored_polygon(PackedVector2Array([a + Vector2(0, -r * 1.3), a + Vector2(r * 0.12, 0), a + Vector2(0, r * 1.3), a - Vector2(r * 0.12, 0)]), Color(core, 0.9 * e))
			draw_colored_polygon(PackedVector2Array([a + Vector2(-r, 0), a + Vector2(0, r * 0.12), a + Vector2(r, 0), a - Vector2(0, r * 0.12)]), Color(core, 0.9 * e))
			draw_circle(a, r * 0.35, Color(col, 0.5 * e))
		"hex":
			draw_circle(a, 30.0 * s, Color(col, 0.18 * e))
			_star(a, 26.0 * s * (0.8 + 0.2 * u), t * 3.0, Color(core, e), 2.5 * s)
			draw_arc(a, 28.0 * s, 0, TAU, 32, Color(col, e), 2.0 * s, true)
		"lightning":
			if fmod(t, 0.06) < 0.03:
				for i in 4:
					var ang := randf() * TAU
					draw_polyline(_jag(a, a + Vector2(cos(ang), sin(ang)) * 50.0 * s, 4, 8.0 * s), Color(core, e), 2.0 * s, true)
			draw_circle(a, 26.0 * s * e, Color(core, 0.4 * e))
		"stun":
			draw_arc(a, (12.0 + 48.0 * u) * s, 0, TAU, 28, Color(Color("#ffe070"), 0.85 * e), 2.8 * s * e + 0.5, true)
			for i in 3:
				var ang := t * 7.0 + i * TAU / 3.0
				var p := a + Vector2(cos(ang) * 26.0, sin(ang) * 8.0) * s
				var r := 6.0 * s
				var pts := PackedVector2Array()
				for j in 10:
					var aa := j * TAU / 10.0 - PI / 2
					pts.append(p + Vector2(cos(aa), sin(aa)) * (r if j % 2 == 0 else r * 0.45))
				draw_colored_polygon(pts, Color(Color("#ffe070"), e))
		"fire":
			draw_circle(a, 34.0 * s * (1.0 - u * 0.5), Color(core, 0.5 * e))
		"frost":
			draw_circle(a, 30.0 * s, Color(col, 0.25 * e))


func _slash_arc(c: Vector2, r: float, e: float, delay: float) -> void:
	var u := clampf((t - delay * life) / (life * 0.5), 0.0, 1.0)
	if u <= 0.0:
		return
	var a0 := -2.2
	var a1 := lerpf(-2.2, 0.6, 1.0 - (1.0 - u) * (1.0 - u))
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 17:
		var ang := lerpf(a0, a1, i / 16.0)
		var w := sin(PI * i / 16.0) * r * 0.22
		var v := Vector2(cos(ang) * dir, sin(ang))
		outer.append(c + v * (r + w))
		inner.append(c + v * (r - w))
	inner.reverse()
	var poly := outer + inner
	draw_colored_polygon(poly, Color(col, 0.75 * e))
	draw_polyline(outer, Color(core, e), 1.5 * k, true)


# --------------------------------------------------------------------------- on the caster

func _self_burst() -> void:
	var h := a.y - b.y
	match style:
		"motes":
			_emit(18, a + Vector2(0, -h * 0.5), Vector2(20, 60), Vector2(-120, -60), Vector2(0.6, 1.0), Vector2(2, 5), col, "dot", -90.0, 0.8, 34)
			_emit(10, a + Vector2(0, -h * 0.5), Vector2(10, 40), Vector2(-120, -60), Vector2(0.5, 0.9), Vector2(3, 5), core, "star", -60.0, 0.8, 30)
		"roar":
			_emit(10, a, Vector2(60, 160), Vector2(-175, -5), Vector2(0.3, 0.5), Vector2(5, 9), Color(Color("#a89878"), 0.5), "smoke", 0.0, 3.0)
		"aura":
			_emit(12, a + Vector2(0, -h * 0.4), Vector2(20, 50), Vector2(-120, -60), Vector2(0.5, 0.8), Vector2(2, 4), col, "dot", -60.0, 0.8, 30)
		"ice":
			_emit(14, b, Vector2(60, 160), Vector2(0, 360), Vector2(0.4, 0.7), Vector2(3, 5), core, "diamond", 150.0, 1.5, 20)
		"flash":
			_emit(8, b, Vector2(80, 180), Vector2(0, 360), Vector2(0.15, 0.3), Vector2(2, 3), core, "spark")
		"gather":
			for i in 22:
				var ang := randf() * TAU
				var from := b + Vector2(cos(ang), sin(ang)) * randf_range(70, 110) * k
				_parts.append({"p": from, "v": (b - from) / 0.4, "life": 0.4, "age": 0.0, "size": randf_range(3, 6) * k, "c": core if i % 2 else col,
					"shape": "star", "g": 0.0, "drag": 0.0, "rot": 0.0, "spin": 0.0})


func _self_tick(_dt: float) -> void:
	var h := a.y - b.y
	match style:
		"flames":
			if t < life * 0.8:
				_emit(3, a + Vector2(randf_range(-32, 32) * k, 0), Vector2(60, 140), Vector2(-100, -80), Vector2(0.3, 0.55), Vector2(4, 8), col, "dot", -160.0)
				_emit(1, a + Vector2(randf_range(-24, 24) * k, 0), Vector2(60, 120), Vector2(-100, -80), Vector2(0.25, 0.45), Vector2(3, 5), core, "dot", -160.0)
		"sparks":
			if randf() < 0.6 and t < life * 0.8:
				var p := a + Vector2(randf_range(-40, 40) * k, -randf_range(0, h * 1.1))
				_emit(3, p, Vector2(120, 260), Vector2(0, 360), Vector2(0.08, 0.18), Vector2(2, 3), core, "spark")
		"aura":
			if randf() < 0.4 and t < life * 0.7:
				_emit(1, a + Vector2(randf_range(-40, 40) * k, 0), Vector2(30, 70), Vector2(-95, -85), Vector2(0.4, 0.7), Vector2(2, 4), col, "dot", -60.0)
		"pillar":
			if t < life * 0.8:
				_emit(2, a + Vector2(randf_range(-22, 22) * k, 0), Vector2(60, 160), Vector2(-100, -80), Vector2(0.3, 0.6), Vector2(2, 4), core)
		"gather":
			if t >= 0.4 and t - 0.4 < 0.02:
				_emit(14, b, Vector2(120, 300), Vector2(0, 360), Vector2(0.2, 0.4), Vector2(3, 6), core, "star")


func _draw_self() -> void:
	var h := a.y - b.y
	var c := Vector2(a.x, a.y - h * 1.0)
	match style:
		"motes":
			var e := _env(0.0, life, 0.1, 0.5)
			_ellipse(a, Vector2(46, 10) * k, Color(col, 0.3 * e))
			draw_circle(b, 40.0 * k * e, Color(col, 0.12 * e))
		"aura":
			var e := _env(0.0, life, 0.1, 0.4)
			for i in 2:
				var u := fmod(t * 1.6 + i * 0.5, 1.0)
				_ellipse_ring(a + Vector2(0, -h * 0.9 * u), Vector2(52, 12) * k * (1.0 - u * 0.3), Color(col, 0.8 * e * (1.0 - u)), 3.0 * k)
			_ellipse(a, Vector2(50, 11) * k, Color(col, 0.3 * e))
		"bubble", "ice":
			var e := _env(0.0, life, 0.12, 0.35)
			var r := Vector2(58.0 * k, h * 1.12)
			var cc := Vector2(a.x, a.y - h * 1.02)
			if style == "ice":
				var pts := PackedVector2Array()
				for i in 6:
					var ang := i * TAU / 6.0 + PI / 6.0
					pts.append(cc + Vector2(cos(ang) * r.x * 1.05, sin(ang) * r.y * 1.02))
				draw_colored_polygon(pts, Color(col, 0.35 * e))
				pts.append(pts[0])
				draw_polyline(pts, Color(core, 0.9 * e), 3.0 * k, true)
				draw_line(cc + Vector2(-r.x * 0.5, -r.y * 0.6), cc + Vector2(-r.x * 0.1, -r.y * 0.85), Color(core, 0.8 * e), 3.0 * k, true)
			else:
				_ellipse(cc, r, Color(col, 0.14 * e))
				_ellipse_ring(cc, r, Color(col, 0.75 * e), 3.0 * k)
				draw_arc(cc, r.x * 0.7, -2.6, -1.6, 12, Color(core, 0.8 * e), 3.0 * k, true)
		"roar":
			for i in 3:
				var u := clampf((t - i * 0.1) / 0.45, 0.0, 1.0)
				if u <= 0.0 or u >= 1.0:
					continue
				var head := Vector2(a.x + dir * 12.0 * k, c.y + h * 0.12)
				var r := (20.0 + 90.0 * u) * k
				var mid := 0.0 if dir > 0 else PI
				draw_arc(head, r, mid - 0.7, mid + 0.7, 16, Color(col, 0.85 * (1.0 - u)), 4.0 * k * (1.0 - u) + 1.0, true)
		"flames":
			var e := _env(0.0, life, 0.1, 0.3)
			_ellipse(a, Vector2(50, 11) * k, Color(col, 0.35 * e))
		"sparks":
			var e := _env(0.0, life, 0.1, 0.3)
			_ellipse(a, Vector2(48, 10) * k, Color(col, 0.25 * e))
		"gather":
			var e := _env(0.0, life, 0.2, 0.2)
			draw_circle(b, (14.0 + 10.0 * sin(t * 30.0)) * k * e, Color(core, 0.6 * e))
			if bool(opts.get("ring", false)) and t > 0.4:
				var u := clampf((t - 0.4) / 0.2, 0.0, 1.0)
				draw_arc(b, (20.0 + 110.0 * u) * k, 0, TAU, 40, Color(col, 0.9 * (1.0 - u)), 5.0 * k, true)
		"flash":
			var e := 1.0 - clampf(t / life, 0.0, 1.0)
			draw_circle(b, 46.0 * k * (1.2 - e * 0.2), Color(col, 0.35 * e))
		"pillar":
			var e := _env(0.0, life, 0.1, 0.35)
			var w := 26.0 * k
			var top := a.y - 900.0
			draw_rect(Rect2(a.x - w, top, w * 2.0, a.y - top), Color(col, 0.18 * e))
			draw_rect(Rect2(a.x - w * 0.4, top, w * 0.8, a.y - top), Color(core, 0.5 * e))
			_ellipse(a, Vector2(w * 2.2, w * 0.4), Color(col, 0.4 * e))


# --------------------------------------------------------------------------- hand glow and weapon trail

func _glow_tick(_dt: float) -> void:
	if _follow != null:
		a = _local(_follow.call("hand_point"))
	if t < life and randf() < 0.7:
		var ang := randf() * TAU
		var from := a + Vector2(cos(ang), sin(ang)) * 30.0 * k
		_parts.append({"p": from, "v": (a - from) / 0.18, "life": 0.18, "age": 0.0, "size": 2.5 * k, "c": core, "shape": "dot",
			"g": 0.0, "drag": 0.0, "rot": 0.0, "spin": 0.0})


func _draw_glow() -> void:
	if t >= life:
		return
	var grow := clampf(t / maxf(life, 0.01), 0.0, 1.0)
	var r := (6.0 + 10.0 * grow) * k * (1.0 + 0.15 * sin(t * 40.0))
	draw_circle(a, r * 2.0, Color(col, 0.2))
	draw_circle(a, r, Color(col, 0.6))
	draw_circle(a, r * 0.45, core)


func _trail_tick(dt: float) -> void:
	for s: Array in _samples:
		s[2] = float(s[2]) + dt
	while not _samples.is_empty() and float(_samples[0][2]) > 0.14:
		_samples.pop_front()
	if _follow != null and t >= hit_at and t <= life:
		# Kept in the figure's own space, so a dash doesn't smear the trail across the arena.
		var tip: Vector2 = _follow.to_local(_follow.call("weapon_tip"))
		var base: Vector2 = _follow.to_local(_follow.call("weapon_base"))
		_samples.append([tip, base.lerp(tip, 0.72), 0.0])


func _draw_trail() -> void:
	if _follow == null:
		return
	var xf := (get_parent() as Node2D).get_global_transform().affine_inverse() * _follow.get_global_transform()
	for i in range(1, _samples.size()):
		var s0: Array = _samples[i - 1]
		var s1: Array = _samples[i]
		var e := 1.0 - float(s1[2]) / 0.14
		if e <= 0.0:
			continue
		var a0: Vector2 = xf * (s0[0] as Vector2)
		var a1: Vector2 = xf * (s1[0] as Vector2)
		var jump := (s0[0] as Vector2).distance_to(s1[0])
		if jump < 0.5 or jump > 70.0:
			continue   # no move, or a jump (a spin mirrors the figure): no band
		var band := PackedVector2Array([a0, a1, xf * (s1[1] as Vector2), xf * (s0[1] as Vector2)])
		if not Geometry2D.triangulate_polygon(band).is_empty():   # a twisted or flat band has no area to fill
			draw_colored_polygon(band, Color(col, 0.28 * e))
		draw_line(a0, a1, Color(Color.WHITE, 0.75 * e), 2.0 * k, true)
