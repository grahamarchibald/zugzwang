class_name ArtFigure
extends Node2D
## A battle figure in the game's art style (B · Oil Painting, docs/ART.md), rigged from SVG parts.
##
## Parts, rigs and the recolour palette come from assets/art/figures.json, written by tools/make_art.py. When
## res://art/figures/<part>.svg exists (running from the editor), that file wins, so a part redrawn in Inkscape shows
## up on the next run without re-bundling.
##
## Each joint is a plain Node2D (rotate it to animate); the figure draws every part itself, sorted by depth, so it is
## one canvas item and never interleaves with other figures or effects. Parts are rasterized at the size they are
## shown (re-rasterized if that changes a lot) and shared between figures with the same colours.
##
## Origin = feet. Drawn facing right; set scale.x = -1 to face left. Native height ~125 px for a humanoid.
##
## Humanoid appearance keys: skin, hair, build (m|f: the face), hair_style (short|cropped|long|ponytail|braid|braids|
##   bun|curly), beard (none|stubble|short|full|moustache), armor (plate|leather|cloth|homespun|cloak), body, trim,
##   helm (helm|crown_helm|hood|hat|straw|scarf|bald|none), main (sword|training_sword|mace|club|dagger|scythe|staff|wand|branch|none),
##   main_color, main_rarity, off (shield|tome|dagger|none), off_color.

const DATA_PATH := "res://assets/art/figures.json"
const SRC_DIR := "res://art/figures/"
## Native pixels per art unit (a humanoid is ~280 units tall).
const UNIT := 0.45
const BOSS_SCALE := 1.2
const BACK_TINT := Color(0.6, 0.64, 0.8)
## Per-rig size (relative to UNIT) and ground-shadow radius in native pixels.
const RIG_INFO := {
	"humanoid": {"scale": 1.0, "shadow": 40.0},
	"wolf": {"scale": 0.9, "shadow": 62.0},
	"jackal": {"scale": 0.82, "shadow": 56.0},
	"bear": {"scale": 0.95, "shadow": 74.0},
	"golem": {"scale": 0.95, "shadow": 54.0},
	"warden": {"scale": 0.95, "shadow": 58.0},
	"burrowkin": {"scale": 0.95, "shadow": 42.0},
	"scarecrow": {"scale": 0.95, "shadow": 38.0},
}
## Weapon and off-hand angles in the hand (degrees), per item.
const HOLD_MAIN := {"sword": 109.0, "training_sword": 109.0, "branch": 118.0, "mace": 105.0, "club": 105.0, "dagger": 150.0, "hirschfanger": 112.0, "scythe": 100.0, "staff": 95.0, "wand": 120.0}
const HOLD_OFF := {"shield": 80.0, "tome": 85.0, "dagger": 230.0}
## Legacy enemy shapes (data/enemies.json "shape") to rigs, for enemies without a "rig".
const SHAPE_RIGS := {"beast": "wolf", "golem": "golem", "burrowkin": "burrowkin", "scarecrow": "scarecrow"}
const QUADRUPEDS := ["wolf", "jackal", "bear"]

static var _data: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _hex_re: RegEx
static var _svg_cache: Dictionary = {}   # part -> SVG text as found (file or bundle)
static var _box_cache: Dictionary = {}   # part -> Rect2 from its viewBox (origin = joint offset)

var rig_id: String = "humanoid"
var appearance: Dictionary = {}
var body_color: Color = Color("#808080")
var is_boss: bool = false
var flash: float = 0.0:
	set(v):
		flash = v
		modulate = Color(1.0 + v * 1.5, 1.0 + v * 1.5, 1.0 + v * 1.5, modulate.a)
var casting: bool = false
## Exploration: swing the legs and arms in a walk cycle while true (see _walk()).
var walking: bool = false:
	set(v):
		if walking and not v:
			_rest_pose()
		walking = v
## Walk cycle speed in strides per second.
var stride_rate: float = 1.6
var _walk_phase: float = 0.0

var _rig: Node2D
var _joints: Dictionary = {}     # joint name -> Node2D
var _rest: Dictionary = {}       # joint name -> rest rotation (radians)
var _items: Array = []           # [{joint, part, back}] sorted by depth
var _tex: Dictionary = {}        # part -> Texture2D at _raster
var _raster: float = 0.0
var _recolor: Dictionary = {}    # default hex -> this figure's hex
var _base_scale: float = UNIT
var _top: float = -125.0        # native y of the figure's highest point (before boss/rig scale is undone)
var _time: float = 0.0
var _idle_tween: Tween
var _dead: bool = false


# --------------------------------------------------------------------------- construction

static func humanoid(look: Dictionary, boss: bool = false) -> ArtFigure:
	var f := ArtFigure.new()
	f.rig_id = "humanoid"
	f.appearance = look
	f.is_boss = boss
	return f


static func creature(rig: String, color: Color, boss: bool = false) -> ArtFigure:
	var f := ArtFigure.new()
	f.rig_id = rig if RIG_INFO.has(rig) else "wolf"
	f.body_color = color
	f.is_boss = boss
	return f


## The figure for a battle fighter: its paper-doll look for humanoids, else its creature rig.
static func for_fighter(f: Fighter) -> ArtFigure:
	if not f.appearance.is_empty():
		return humanoid(f.appearance, f.is_boss)
	var rig: String = f.rig if f.rig != "" else String(SHAPE_RIGS.get(f.shape, ""))
	if rig == "":
		# A caster without a look of its own: a hooded robe in its colour.
		return humanoid({"armor": "cloth", "body": "#" + f.color.to_html(false), "trim": "#" + f.color.lightened(0.35).to_html(false),
			"helm": "hood", "main": "staff", "main_color": "#ffb060", "skin": "#c99872", "hair": "#2a2020"}, f.is_boss)
	return creature(rig, f.color, f.is_boss)


func _ready() -> void:
	if _rig == null:
		_build()
	_start_idle()


func set_appearance(look: Dictionary) -> void:
	appearance = look
	if _rig != null:
		_build()
		if is_inside_tree():
			_start_idle()


## Height above the feet in native pixels (before this node's own scale), e.g. for markers over its head.
func height() -> float:
	if _rig == null:
		_build()
	return -_top


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("ArtFigure: cannot read " + DATA_PATH)
			_data = {"rigs": {}, "palette": {}, "parts": {}}
	return _data


func _build() -> void:
	if _idle_tween:
		_idle_tween.kill()
	if _rig != null:
		_rig.queue_free()
	_joints.clear()
	_rest.clear()
	_items.clear()
	_tex.clear()
	_raster = 0.0
	_dead = false
	var rig: Dictionary = data()["rigs"].get(rig_id, {})
	var info: Dictionary = RIG_INFO.get(rig_id, RIG_INFO["humanoid"])
	_base_scale = UNIT * float(info["scale"]) * (BOSS_SCALE if is_boss else 1.0)
	_rig = Node2D.new()
	_rig.scale = Vector2(_base_scale, _base_scale)
	add_child(_rig)
	var depth: Array = []
	for j: Dictionary in rig.get("joints", []):
		var jn: String = j["name"]
		var n := Node2D.new()
		n.position = Vector2(j["at"][0], j["at"][1])
		var rot := float(j["rot"])
		if jn == "weapon":
			rot = float(HOLD_MAIN.get(appearance.get("main", ""), rot))
		elif jn == "offhand":
			rot = float(HOLD_OFF.get(appearance.get("off", ""), rot))
		n.rotation = deg_to_rad(rot)
		var parent: Node2D = _joints.get(String(j["parent"]), _rig)
		parent.add_child(n)
		_joints[jn] = n
		_rest[jn] = n.rotation
		var part: String = String(j["part"]) if j.has("part") else _humanoid_part(jn)
		if part != "" and data()["parts"].has(part):
			depth.append({"joint": n, "part": part, "back": bool(j["back"]), "z": int(j["z"]), "order": depth.size()})
	depth.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["z"] < b["z"] or (a["z"] == b["z"] and a["order"] < b["order"]))
	_items = depth
	_recolor = _recolor_map()
	_top = 0.0
	for it: Dictionary in _items:
		var xf: Transform2D = _rig.transform * (it["joint"] as Node2D).get_relative_transform_to_parent(_rig)
		var r := part_box(it["part"])
		for corner: Vector2 in [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]:
			_top = minf(_top, (xf * corner).y)
	queue_redraw()


## Which part a humanoid joint shows for this appearance ("" = nothing).
func _humanoid_part(joint: String) -> String:
	var armor: String = appearance.get("armor", "cloth")
	if not armor in ["plate", "leather", "cloth", "homespun", "cloak"]:
		armor = "cloth"
	var helm: String = appearance.get("helm", "none")
	match joint:
		"pelvis":
			return ""
		"torso", "tabard", "pauldron":
			return "humanoid/%s_%s" % [joint, armor]
		"cape":
			return {"plate": "humanoid/cape_plate", "cloak": "humanoid/cape_cloak"}.get(armor, "")
		"head":
			return "humanoid/head_f" if appearance.get("build", "m") == "f" else "humanoid/head"
		"hair":
			return "humanoid/hair_bald" if helm == "bald" else "humanoid/hair_" + String(appearance.get("hair_style", "short"))
		"hair_back":
			return "" if helm == "bald" else "humanoid/hair_back_" + String(appearance.get("hair_style", "short"))
		"beard":
			var beard := String(appearance.get("beard", "none"))
			return "" if beard == "none" else "humanoid/beard_" + beard
		"headgear":
			return "humanoid/gear_" + helm
		"back_thigh", "front_thigh":
			return "humanoid/thigh_" + armor
		"back_shin", "front_shin":
			return "humanoid/shin_" + armor
		"back_boot", "front_boot":
			return "humanoid/boot_" + armor
		"back_upper", "front_upper":
			return "humanoid/upper_" + armor
		"back_fore", "front_fore":
			return "humanoid/fore_" + armor
		"back_hand", "front_hand":
			return "humanoid/hand_" + armor
		"weapon":
			return "humanoid/weapon_" + String(appearance.get("main", "none"))
		"offhand":
			return "humanoid/off_" + String(appearance.get("off", "none"))
	return ""


# --------------------------------------------------------------------------- colours

func _slot_colors() -> Dictionary:
	if rig_id != "humanoid":
		return {"body": body_color}
	var out := {}
	for pair: Array in [["skin", "skin"], ["hair", "hair"], ["body", "body"], ["trim", "trim"], ["main", "main_color"], ["off", "off_color"]]:
		var v: Variant = appearance.get(pair[1])
		if v is Color:
			out[pair[0]] = v
		elif v is String and String(v).begins_with("#"):
			out[pair[0]] = Color(v)
	return out


## Default hex -> this figure's hex: each slot colour redone with the recipe that made the default from its slot.
func _recolor_map() -> Dictionary:
	var slots := _slot_colors()
	var out := {}
	var palette: Dictionary = data()["palette"]
	for hexv: String in palette:
		var recipe: Array = palette[hexv]
		if not slots.has(recipe[0]):
			continue
		var c: Color = slots[recipe[0]]
		for step: Array in recipe[1]:
			c = c.lerp(Color(String(step[0])), float(step[1]))
		var to := "#" + c.to_html(false)
		if to != hexv:
			out[hexv] = to
	return out


static func _recolored(svg: String, mapping: Dictionary) -> String:
	if mapping.is_empty():
		return svg
	if _hex_re == null:
		_hex_re = RegEx.create_from_string("#[0-9a-f]{6}")
	var parts := PackedStringArray()
	var last := 0
	for m in _hex_re.search_all(svg):
		var key := m.get_string()
		if mapping.has(key):
			parts.append(svg.substr(last, m.get_start() - last))
			parts.append(mapping[key])
			last = m.get_end()
	parts.append(svg.substr(last))
	return "".join(parts)


## A part's SVG: art/figures/<part>.svg when it exists (editor runs, live edits), else the bundled copy.
static func part_svg(part: String) -> String:
	if not _svg_cache.has(part):
		var path := SRC_DIR + part + ".svg"
		var svg := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
		if svg == "":
			svg = String(data()["parts"].get(part, {}).get("svg", ""))
		_svg_cache[part] = svg
		var box := Rect2(0, 0, 1, 1)
		var m := RegEx.create_from_string("viewBox=\"(-?[\\d.]+) (-?[\\d.]+) ([\\d.]+) ([\\d.]+)\"").search(svg)
		if m != null:
			box = Rect2(float(m.get_string(1)), float(m.get_string(2)), float(m.get_string(3)), float(m.get_string(4)))
		_box_cache[part] = box
	return _svg_cache[part]


## Where the part's image sits relative to its joint, in art units.
static func part_box(part: String) -> Rect2:
	if not _box_cache.has(part):
		part_svg(part)
	return _box_cache[part]


func _texture(part: String, raster: float) -> Texture2D:
	var svg := _recolored(part_svg(part), _recolor)
	var key := "%d@%.3f" % [svg.hash(), raster]
	if not _tex_cache.has(key):
		var img := Image.new()
		if svg == "" or img.load_svg_from_string(svg, raster) != OK:
			push_error("ArtFigure: cannot rasterize " + part)
			img = Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.generate_mipmaps()
		_tex_cache[key] = ImageTexture.create_from_image(img)
	return _tex_cache[key]


## Rasterizes the parts at (a little over) the size they are shown, in steps so small changes reuse them.
func _ensure_textures() -> void:
	var shown := absf(get_screen_transform().get_scale().y) * _base_scale
	var want := clampf(pow(2.0, roundf(log(maxf(shown * 1.25, 0.05)) / log(2.0) * 3.0) / 3.0), 0.25, 6.0)
	if is_equal_approx(want, _raster):
		return
	_raster = want
	for it: Dictionary in _items:
		var part: String = it["part"]
		_tex[part] = _texture(part, _raster)


# --------------------------------------------------------------------------- drawing

func _process(delta: float) -> void:
	_time += delta
	if _rig == null:
		return
	if walking:
		_walk(delta)
	_ensure_textures()
	queue_redraw()


func _draw() -> void:
	var info: Dictionary = RIG_INFO.get(rig_id, RIG_INFO["humanoid"])
	var k := (BOSS_SCALE if is_boss else 1.0)
	var rx: float = float(info["shadow"]) * k
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(Vector2(cos(a) * rx, 2 + sin(a) * rx * 0.2))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.38 if not _dead else 0.2))
	if casting:
		var pulse := 0.5 + 0.5 * sin(_time * 8.0)
		var r := maxf(-_top * 0.58, 56.0)
		draw_arc(Vector2(0, _top * 0.5), r + pulse * 8, 0, TAU, 48, Color(1.0, 0.6, 0.2, 0.35 + 0.3 * pulse), 4.0)
	if _raster <= 0.0:
		return
	var glow: bool = rig_id == "humanoid" and appearance.get("main_rarity", "") == "epic"
	for it: Dictionary in _items:
		var tex: Texture2D = _tex.get(it["part"])
		if tex == null:
			continue
		var joint: Node2D = it["joint"]
		draw_set_transform_matrix(joint.get_relative_transform_to_parent(self))
		var rect := part_box(it["part"])
		if glow and it["part"].begins_with("humanoid/weapon_"):
			# A soft halo around the business end (the end of the part farthest from the grip).
			var col := Color(String(appearance.get("main_color", "#ffd070")))
			var far := rect.position if rect.position.length() > rect.end.length() else rect.end
			var c := Vector2(rect.get_center().x, lerpf(0.0, far.y, 0.72)) if rect.size.y >= rect.size.x \
				else Vector2(lerpf(0.0, far.x, 0.72), rect.get_center().y)
			var r := maxf(rect.size.x, rect.size.y) * 0.3
			draw_circle(c, r, Color(col, 0.08 + 0.04 * sin(_time * 3.0)))
			draw_circle(c, r * 0.6, Color(col, 0.10))
		draw_texture_rect(tex, rect, false, BACK_TINT if it["back"] else Color.WHITE)
	draw_set_transform_matrix(Transform2D())


# --------------------------------------------------------------------------- animation

func _rig_data() -> Dictionary:
	return data()["rigs"].get(rig_id, {})


func joint(joint_name: String) -> Node2D:
	return _joints.get(joint_name)


func _start_idle() -> void:
	if _idle_tween:
		_idle_tween.kill()
	_idle_tween = create_tween().set_loops()
	var breathe := _base_scale * 1.018
	_idle_tween.tween_property(_rig, "scale:y", breathe, 0.95).set_trans(Tween.TRANS_SINE)
	_idle_tween.tween_property(_rig, "scale:y", _base_scale, 0.95).set_trans(Tween.TRANS_SINE)


## Biped: thighs swing opposite each other, the shins bend on the back swing, the arms counter-swing.
## Quadruped: diagonal pairs of legs move together. The body bobs twice per stride.
const WALK_LEGS := {
	"biped": [["front_thigh", 26.0, 0.0], ["back_thigh", 26.0, PI], ["front_upper", 16.0, PI], ["back_upper", 16.0, 0.0]],
	"quad": [["near_front", 24.0, 0.0], ["far_back", 24.0, 0.0], ["far_front", 24.0, PI], ["near_back", 24.0, PI]],
}


func _walk(delta: float) -> void:
	_walk_phase = fmod(_walk_phase + delta * stride_rate * TAU, TAU)
	var quad := rig_id in QUADRUPEDS
	for spec: Array in WALK_LEGS["quad" if quad else "biped"]:
		var jn: String = spec[0]
		var j := joint(jn)
		if j == null or not _rest.has(jn):
			continue
		j.rotation = float(_rest[jn]) + deg_to_rad(float(spec[1])) * sin(_walk_phase + float(spec[2]))
	if not quad:
		for pair: Array in [["front_shin", 0.0], ["back_shin", PI]]:
			var shin := joint(pair[0])
			if shin != null and _rest.has(pair[0]):
				# Bend the knee while that leg swings forward (sin falling), straight when planted.
				shin.rotation = float(_rest[pair[0]]) + deg_to_rad(30.0) * maxf(0.0, -cos(_walk_phase + float(pair[1])))
	_rig.position.y = -absf(sin(_walk_phase)) * 3.0


func _rest_pose() -> void:
	for jn: String in _rest.keys():
		var j := joint(jn)
		if j != null:
			j.rotation = float(_rest[jn])
	if _rig != null:
		_rig.position.y = 0.0


func _swing(joint_name: String, wind: float, strike: float, speed: float) -> void:
	var j := joint(joint_name)
	if j == null:
		return
	var rest: float = _rest[joint_name]
	var tw := create_tween()
	tw.tween_property(j, "rotation", rest + deg_to_rad(wind), 0.10 / speed)
	tw.tween_property(j, "rotation", rest + deg_to_rad(strike), 0.09 / speed)
	tw.tween_property(j, "rotation", rest, 0.2 / speed)


func play_attack(speed: float = 1.0) -> void:
	var atk: Array = _rig_data().get("attack", [])
	if atk.size() == 3:
		_swing(atk[0], atk[1], atk[2], speed)
	if rig_id == "humanoid":
		_swing("front_fore", 40.0, 30.0, speed)   # straighten the elbow through the swing
	elif rig_id in QUADRUPEDS:
		var tw := create_tween()   # lunge
		tw.tween_property(_rig, "position:x", -6.0, 0.10 / speed)
		tw.tween_property(_rig, "position:x", 14.0, 0.09 / speed)
		tw.tween_property(_rig, "position:x", 0.0, 0.2 / speed)


func play_cast(speed: float = 1.0) -> void:
	var tw := create_tween()
	var arm := joint("front_upper")
	if arm != null:
		var rest: float = _rest["front_upper"]
		tw.tween_property(arm, "rotation", rest - 1.3, 0.12 / speed)
		tw.parallel().tween_property(self, "flash", 0.4, 0.12 / speed)
		tw.tween_property(arm, "rotation", rest, 0.25 / speed)
		tw.parallel().tween_property(self, "flash", 0.0, 0.25 / speed)
	else:
		tw.tween_property(self, "flash", 0.4, 0.12 / speed)
		tw.tween_property(self, "flash", 0.0, 0.25 / speed)


func play_hit(speed: float = 1.0) -> void:
	var tw := create_tween()
	var hit: String = _rig_data().get("hit", "")
	var j := joint(hit) if rig_id == "humanoid" else null
	if j != null:
		var rest: float = _rest[hit]
		tw.tween_property(j, "rotation", rest - 0.18, 0.05 / speed)
		tw.parallel().tween_property(self, "flash", 0.8, 0.05 / speed)
		tw.tween_property(j, "rotation", rest, 0.2 / speed)
	else:
		# Creatures rock back on their feet.
		tw.tween_property(_rig, "rotation", -0.08, 0.05 / speed)
		tw.parallel().tween_property(self, "flash", 0.8, 0.05 / speed)
		tw.tween_property(_rig, "rotation", 0.0, 0.2 / speed)
	tw.parallel().tween_property(self, "flash", 0.0, 0.2 / speed)


func play_death(speed: float = 1.0) -> void:
	if _idle_tween:
		_idle_tween.kill()
	_dead = true
	var tw := create_tween()
	if rig_id in QUADRUPEDS:
		# Slump to the ground.
		tw.tween_property(_rig, "scale:y", _base_scale * 0.55, 0.4 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(_rig, "rotation", 0.06, 0.4 / speed)
	else:
		# Topple backwards about the feet.
		tw.tween_property(_rig, "rotation", -1.45, 0.45 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(_rig, "position", Vector2(-24, 0), 0.45 / speed)
	tw.parallel().tween_property(self, "modulate:a", 0.35, 0.6 / speed)
