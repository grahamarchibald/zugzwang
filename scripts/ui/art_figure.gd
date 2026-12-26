class_name ArtFigure
extends Node2D
## A battle figure in the game's art style (W · Bilderbogen, a hand-coloured woodcut; docs/ART.md), rigged from SVG parts.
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
## Humanoid appearance keys: skin, hair, build (m|f: face and body proportions), hair_style (short|cropped|long|
##   ponytail|braid|braids|bun|curly|bob|low_bun|topknot|half_up|crown_braid|warrior_braids|waves|long_curls|
##   swept_back|tousled; unknown falls back to short), beard (none|stubble|short|full|moustache),
##   armor (plate|leather|cloth|homespun|cloak), body, trim,
##   helm (helm|crown_helm|hood|hat|captain|straw|scarf|bald|none), main (sword|training_sword|mace|club|dagger|scythe|staff|wand|branch|none),
##   main_color, main_rarity, off (shield|tome|dagger|none), off_color, tier / main_tier / off_tier (0 plain, 1 trimmed,
##   2 ornate, 3 Chapter 2 body sets; see gear_tier()), size (scales the whole figure; 1.0 default), outfit (a named
##   body set such as zark_m, faceguard_m, founder_m, crier_m, burner_m, mosswife_f: an NPC's own painted clothes),
##   kit ("ch2", or {joint: "ch2"}: Chapter 2's painted heads, hair, headgear, weapons and capes; see _kit_twin).

const DATA_PATH := "res://assets/art/figures.json"
const SRC_DIR := "res://art/figures/"
## Native pixels per art unit (a humanoid is ~280 units tall).
const UNIT := 0.45
const BOSS_SCALE := 1.2
const BACK_TINT := Color(0.68, 0.64, 0.62)
const FROZEN_TINT := Color(0.58, 0.90, 1.18, 1.0)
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
	"bat": {"scale": 1.2, "shadow": 30.0},
}
## Weapon and off-hand angles in the hand (degrees), per item.
const HOLD_MAIN := {"sword": 109.0, "training_sword": 109.0, "branch": 118.0, "mace": 105.0, "club": 105.0, "dagger": 150.0, "hirschfanger": 112.0, "scythe": 100.0, "staff": 95.0, "wand": 120.0}
## Rest angles of an empty-handed figure's arms (degrees), in place of the rig's fists-up stance.
const RELAXED_ARMS := {"front_upper": -6.0, "front_fore": -14.0, "back_upper": 4.0, "back_fore": -10.0}
const HOLD_OFF := {"shield": 80.0, "tome": 85.0, "dagger": 230.0}
## Legacy enemy shapes (data/enemies.json "shape") to rigs, for enemies without a "rig".
const SHAPE_RIGS := {"beast": "wolf", "golem": "golem", "burrowkin": "burrowkin", "scarecrow": "scarecrow"}
## Chapter 2 creatures (0.66): a new painted skin on an existing skeleton. Their pieces in the part library are named
## like the base rig's with the kit in front (ashhound_body for wolf_body), cut from art/painted/src/<kit>.png.
const CREATURE_KITS := {"ashhound": "wolf", "coalgolem": "golem", "gargoyle": "bat", "feuermann": "warden"}
const QUADRUPEDS := ["wolf", "jackal", "bear"]
## How far the painted head sits lower than the drawn one, in rig units.
const PAINTED_HEAD_DROP := 10.0
## The painted bodies are drawn in profile, where the shoulders sit under the neck, not either side of it as on the
## drawn rig: the arms, the pauldron and the cloak move in so the front arm hangs from the shoulder (not the chin) and
## the cloak from the back of the neck (not behind it).
const PAINTED_JOINT_SHIFT := {
	"front_upper": Vector2(-20.0, 15.0),
	"pauldron": Vector2(-20.0, 16.0),
	"back_upper": Vector2(9.0, 2.0),
	"cape": Vector2(6.0, 9.0),
	# 0.56: the painted heads sat ahead of the painted bodies, on a long neck; set them back over the shoulders
	"head": Vector2(-5.0, 1.0),
}
## Painted heads: a figure stands about six and a half heads tall (0.72.4; the masculine head is painted bigger). Painted
## beards are a touch smaller (0.56: a full beard rested on the pauldron) and shrink about the jaw line (head units).
const PAINTED_HEAD_SCALE := {"m": 0.88, "f": 0.93}
const PAINTED_BEARD_SCALE := 0.84
const BEARD_PIVOT := Vector2(9.0, -28.0)
## Horizontal slices used when drawing a height-warped part (torso, tabard, cape).
const WARP_STRIPS := 12
## Per-build body proportions for humanoids (drawn and painted parts alike; skipped for creatures and custom painted sets).
## `height` scales the whole rig uniformly about the feet (y = 0); `offsets` nudge joints in art units; `scale` scales a
## part's drawn rect in local space without scaling child joints; `warp` maps joint-local y -> width scale around `cx`.
const BUILD_SHAPES := {
	"m": {
		"height": 1.0,
		"offsets": {
			"back_upper": Vector2(-2.2, 0.0),
			"front_upper": Vector2(1.8, 0.0),
			"pauldron": Vector2(2.0, -0.5),
			"back_thigh": Vector2(-0.5, 0.0),
			"front_thigh": Vector2(0.5, 0.0),
		},
		"scale": {
			"pauldron": Vector2(1.14, 1.04),
			"collar": Vector2(1.06, 1.0),
			"front_upper": Vector2(1.10, 1.0),
			"back_upper": Vector2(1.10, 1.0),
			"front_fore": Vector2(1.08, 1.0),
			"back_fore": Vector2(1.08, 1.0),
			"front_thigh": Vector2(1.04, 1.0),
			"back_thigh": Vector2(1.04, 1.0),
			"front_shin": Vector2(1.04, 1.0),
			"back_shin": Vector2(1.04, 1.0),
		},
		"warp": {
			"torso": {"cx": 0.0, "pts": [[-110.0, 1.04], [-86.0, 1.15], [-60.0, 1.11], [-22.0, 0.97], [0.0, 0.96], [20.0, 0.96]]},
			"tabard": {"cx": 0.0, "pts": [[-10.0, 0.96], [24.0, 0.97], [70.0, 0.98], [140.0, 1.0]]},
			"cape": {"cx": 14.0, "pts": [[-30.0, 1.05], [10.0, 1.14], [80.0, 1.02], [200.0, 1.05]]},
		},
	},
	"f": {
		"height": 0.97,
		"offsets": {
			"back_upper": Vector2(2.0, 0.0),
			"front_upper": Vector2(-1.7, 0.0),
			"pauldron": Vector2(-1.7, 0.5),
			"back_thigh": Vector2(0.5, 0.0),
			"front_thigh": Vector2(-0.4, 0.0),
		},
		"scale": {
			"pauldron": Vector2(0.82, 0.94),
			"collar": Vector2(0.92, 1.0),
			"front_upper": Vector2(0.84, 1.0),
			"back_upper": Vector2(0.84, 1.0),
			"front_fore": Vector2(0.84, 1.0),
			"back_fore": Vector2(0.84, 1.0),
			"front_thigh": Vector2(0.88, 1.0),
			"back_thigh": Vector2(0.88, 1.0),
			"front_shin": Vector2(0.86, 1.0),
			"back_shin": Vector2(0.86, 1.0),
		},
		"warp": {
			"torso": {"cx": 0.0, "pts": [[-110.0, 0.93], [-86.0, 0.82], [-62.0, 0.87], [-24.0, 0.77], [0.0, 0.92], [20.0, 0.98]]},
			"tabard": {"cx": 0.0, "pts": [[-10.0, 0.92], [22.0, 1.03], [70.0, 1.04], [140.0, 1.02]]},
			"cape": {"cx": 14.0, "pts": [[-30.0, 0.92], [10.0, 0.83], [80.0, 0.86], [200.0, 0.94]]},
		},
	},
}
## Styles with crown height switch to a flat front under any headgear so nothing pokes through.
const FLAT_UNDER_HELM := {
	"topknot": "cropped",
	"bun": "flat_sleek",
	"half_up": "flat_sleek",
	"curly": "cropped",
	"long_curls": "cropped",
	"tousled": "cropped",
	"crown_braid": "flat_sleek",
}
## Styles whose low nape knot would poke through closed helms/hoods flatten under those too.
const CLOSED_HELMS := ["helm", "crown_helm", "hood"]

## 0.54: skinned bodies (docs/art/CHARACTER_RIG.md). A body set, assets/art/rig/<set>.json written by tools/cut_rig.py,
## paints the torso and skirt, both arms and both legs as five meshes weighted to this rig's own joints, so a bending
## elbow or knee stretches the paint instead of opening a gap. Head, hair, headgear, cloaks, pauldrons and weapons stay
## separate painted parts. A set is named <armor>_t<tier>_<build> (painted on the rig templates) or <armor>_<build>
## (composed from the painted part library by tools/cut_rig.py --library); see skin_set_for().
const SKIN_DIR := "res://assets/art/rig/"
const SKIN_ARMORS := ["plate", "leather", "cloth", "homespun", "cloak"]
const MAX_SKIN_TIER := 3   # painted outfit sets go to tier 3 (Chapter 2: ash-silk, ash-hide, ash-steel)
## Width factors when a set painted for the masculine build dresses the feminine one (the inverse for the reverse).
const CROSS_BUILD_W := {"torso": 0.86, "tabard": 0.98, "back_upper": 0.78, "front_upper": 0.78, "back_fore": 0.8,
	"front_fore": 0.8, "back_hand": 0.9, "front_hand": 0.9, "back_thigh": 0.86, "front_thigh": 0.86,
	"back_shin": 0.84, "front_shin": 0.84, "back_boot": 0.9, "front_boot": 0.9}
## Skinned bodies on or off (Settings > Visuals; tests set it directly). null until first read.
const SKIN_BODY_Z := 15   # a body set's chest: over the front leg (12-14), under the skirt (16) and collar (17)
## 0.72.4 (_fit_body): the head joint's height on the torso, how far the chin is above that joint in the painted heads,
## the air between chin and collar, how far the painted neck stands behind the joint, and the most a shoulder may move.
const HEAD_SEAT := -87.0
const CHIN_ABOVE := 12.0
const CHIN_GAP := 1.5
const NECK_BACK := 1.5
const FIT_REACH := 16.0
static var skins_setting: Variant = null
static var _skin_sets: Dictionary = {}   # set name -> loaded set ({} when missing)

static var _data: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _hex_re: RegEx
static var _svg_cache: Dictionary = {}   # part -> SVG text as found (file or bundle)
static var _box_cache: Dictionary = {}   # part -> Rect2 from its viewBox (origin = joint offset)
static var _painted: Dictionary = {}     # painted set name -> its manifest (assets/art/painted/<set>.json)

var rig_id: String = "humanoid"
## A creature's painted kit on its rig (CREATURE_KITS), "" for the rig's own parts.
var creature_kit: String = ""
var appearance: Dictionary = {}
var body_color: Color = Color("#808080")
var is_boss: bool = false
var flash: float = 0.0:
	set(v):
		flash = v
		modulate = Color(1.0 + v * 1.5, 1.0 + v * 1.5, 1.0 + v * 1.5, modulate.a)
## Winding up a spell: holds the charge pose and draws a pulsing ring.
var casting: bool = false:
	set(v):
		if v == casting:
			return
		casting = v
		if _rig == null or _dead:
			return
		if v:
			play_clip(AnimLib.react("charge", family()), 1.0)
		else:
			release_hold()
## Exploration: swing the legs and arms in a walk cycle while true (see _walk()).
var walking: bool = false:
	set(v):
		if walking and not v:
			_rest_pose()
		walking = v
## Active turn-skip visual ("", "stun" or "frozen"): stunned slumps & sways under circling stars; frozen stops & ices over.
var skip_state: String = "":
	set(v):
		var want := v if not _dead else ""
		if want == skip_state:
			return
		skip_state = want
		_apply_skip_state()
## Walk cycle speed in strides per second.
var stride_rate: float = 1.6
var _walk_phase: float = 0.0

var _rig: Node2D
var _joints: Dictionary = {}     # joint name -> Node2D
var _rest: Dictionary = {}       # joint name -> rest rotation (radians)
var _items: Array = []           # [{joint, part, back}] sorted by depth
var _tex: Dictionary = {}        # part -> Texture2D at _raster
var _layers: Dictionary = {}     # painted part -> [[tone texture, modulate]] (recolour layers)
var _raster: float = 0.0
var _recolor: Dictionary = {}    # default hex -> this figure's hex
var _base_scale: float = UNIT
var _top: float = -125.0        # native y of the figure's highest point (before boss/rig scale is undone)
var _time: float = 0.0
var _idle_tween: Tween
var _dead: bool = false
# Clip player (see play_clip): the playing clip compiled for this figure, the held pose underneath it, and every
# channel either has touched, so they go back to rest afterwards.
var _clip: Dictionary = {}
var _clip_t: float = 0.0
var _clip_speed: float = 1.0
var _frozen: bool = false
var _hold: Dictionary = {}
var _hold_w: float = 0.0
var _hold_tween: Tween
var _touched: Dictionary = {}
## Draws the ground shadow (off when rendering sheets).
var show_shadow: bool = true
var skin_name: String = ""        # the body set dressing this figure ("" = drawn from parts)
var _skin: Dictionary = {}
var _skin_bind: Dictionary = {}   # layer -> {joint: Transform2D}, sheet pixels -> joint space
var _skin_tex: Dictionary = {}    # layer -> [[texture, modulate]]
var _skin_pos: Dictionary = {}    # layer -> PackedVector2Array: the deformed mesh in this node's space
var _dressed: Dictionary = {}     # joint -> the part the skin replaced (for grip and hand points)


# --------------------------------------------------------------------------- construction

static func humanoid(look: Dictionary, boss: bool = false) -> ArtFigure:
	var f := ArtFigure.new()
	f.rig_id = "humanoid"
	f.appearance = look
	f.is_boss = boss
	return f


static func creature(rig: String, color: Color, boss: bool = false) -> ArtFigure:
	var f := ArtFigure.new()
	if CREATURE_KITS.has(rig):
		f.creature_kit = rig
		rig = String(CREATURE_KITS[rig])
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


static func painted_head_scale(build: String) -> float:
	return float(PAINTED_HEAD_SCALE.get(build, PAINTED_HEAD_SCALE["m"]))


func _build() -> void:
	if _idle_tween:
		_idle_tween.kill()
	if _rig != null:
		_rig.queue_free()
	_joints.clear()
	_rest.clear()
	_items.clear()
	_tex.clear()
	_layers.clear()
	_raster = 0.0
	_skin = {}
	_skin_bind.clear()
	_skin_tex.clear()
	_skin_pos.clear()
	_dressed.clear()
	skin_name = ""
	_dead = false
	_clip = {}
	_hold = {}
	_touched.clear()
	var rig: Dictionary = data()["rigs"].get(rig_id, {})
	var info: Dictionary = RIG_INFO.get(rig_id, RIG_INFO["humanoid"])
	var profile := _build_profile()
	var build_h := float(profile.get("height", 1.0))
	var offsets: Dictionary = profile.get("offsets", {})
	var scales: Dictionary = profile.get("scale", {})
	var warps: Dictionary = profile.get("warp", {})
	# "size" in the look scales a figure as a whole (a troll stands half again as tall as a man).
	_base_scale = UNIT * float(info["scale"]) * (BOSS_SCALE if is_boss else 1.0) * build_h * float(appearance.get("size", 1.0))
	_rig = Node2D.new()
	_rig.scale = Vector2(_base_scale, _base_scale)
	add_child(_rig)
	var depth: Array = []
	for j: Dictionary in rig.get("joints", []):
		var jn: String = j["name"]
		var n := Node2D.new()
		n.name = jn
		n.position = Vector2(j["at"][0], j["at"][1])
		if offsets.has(jn):
			n.position += offsets[jn] as Vector2
		# Painted heads (the Gemini sheets) were drawn with a longer neck than the drawn rig: sit them lower on the
		# shoulders so no bare neck shows between collar and chin. Hair, beards and helmets ride on the head joint.
		if rig_id == "humanoid" and jn == "head":
			n.position.y += PAINTED_HEAD_DROP
		if rig_id == "humanoid" and PAINTED_JOINT_SHIFT.has(jn):
			n.position += PAINTED_JOINT_SHIFT[jn] as Vector2
		if rig_id == "humanoid" and jn == "head":
			n.scale = Vector2.ONE * painted_head_scale(String(appearance.get("build", "m")))
		elif rig_id == "humanoid" and jn == "beard":
			n.scale = Vector2(PAINTED_BEARD_SCALE, PAINTED_BEARD_SCALE)
			n.position += BEARD_PIVOT * (1.0 - PAINTED_BEARD_SCALE)
		var rot := float(j["rot"])
		# Empty-handed (townsfolk, monks): arms hang relaxed at the sides instead of the fighting stance's fists at the
		# chest, which read as pushing something invisible. Clips still play on top (they add to the rest angles).
		if rig_id == "humanoid" and String(appearance.get("main", "none")) == "none" \
				and String(appearance.get("off", "none")) == "none" and RELAXED_ARMS.has(jn):
			rot = float(RELAXED_ARMS[jn])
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
		if part != "" and not _is_painted(part):
			# the painted twin, or (with a kit) the kit's painted piece even where the drawn part has no twin of its
			# own (Chapter 2's crucible and handbell stand in for the drawn brazier and censer)
			var twin := library_twin(part)
			var kitted := _kit_twin(twin if twin != "" else _lib_name(part), jn)
			if _library().has(kitted):
				part = "painted:lib/" + kitted
		if part != "" and _has_part(part):
			# Painted rear-scalp underlay above head (z=20) and below front hair (z=21) so no bare scalp strip
			# shows between front hair and hair_back on either old or new long/braided styles.
			if jn == "hair" and String(appearance.get("helm", "none")) != "bald":
				var back_part := _humanoid_part("hair_back")
				var scalp_part := "painted:lib/hair_scalp_f" if appearance.get("build", "m") == "f" else "painted:lib/hair_scalp"
				if back_part != "" and _has_part(back_part) and _has_part(scalp_part):
					depth.append({"name": "hair_scalp", "joint": n, "part": scalp_part, "back": false,
						"z": int(j["z"]), "order": depth.size(), "scale": Vector2.ONE, "warp": {}})
			depth.append({"name": jn, "joint": n, "part": part, "back": bool(j["back"]), "z": int(j["z"]),
				"order": depth.size(), "scale": scales.get(jn, Vector2.ONE), "warp": warps.get(jn, {})})
	depth.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["z"] < b["z"] or (a["z"] == b["z"] and a["order"] < b["order"]))
	_items = depth
	if rig_id == "humanoid":
		var feet_before := bottom()
		_seat_joints()
		# Seating knees and ankles shortens the legs a little: lower the pelvis so the feet stay on the ground.
		if _joints.has("pelvis"):
			(_joints["pelvis"] as Node2D).position.y += (feet_before - bottom()) / _rig.scale.y
		skin_name = skin_set_for(appearance)
		if skin_name != "":
			_dress(load_skin(skin_name))
	_recolor = _recolor_map()
	_top = 0.0
	for it: Dictionary in _items:
		if it.has("mesh"):
			continue
		var xf: Transform2D = _rig.transform * (it["joint"] as Node2D).get_relative_transform_to_parent(_rig)
		var r := part_box(it["part"])
		for corner: Vector2 in [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]:
			_top = minf(_top, (xf * _item_point(it, corner)).y)
	if not _skin.is_empty():
		_skin_deform()
		for ln: String in _skin_pos:
			for q: Vector2 in _skin_pos[ln]:
				_top = minf(_top, q.y)
	queue_redraw()


func _build_profile() -> Dictionary:
	if rig_id != "humanoid":
		return {}
	var key := String(appearance.get("build", "m"))
	return BUILD_SHAPES.get(key, BUILD_SHAPES["m"])


static func _sample_warp(pts: Array, y: float) -> float:
	if pts.is_empty():
		return 1.0
	if y <= float(pts[0][0]):
		return float(pts[0][1])
	for i in range(1, pts.size()):
		var y1 := float(pts[i][0])
		if y <= y1:
			var y0 := float(pts[i - 1][0])
			var t := 0.0 if is_equal_approx(y1, y0) else (y - y0) / (y1 - y0)
			return lerpf(float(pts[i - 1][1]), float(pts[i][1]), t)
	return float(pts[pts.size() - 1][1])


static func _item_point(it: Dictionary, p: Vector2) -> Vector2:
	var warp: Dictionary = it.get("warp", {})
	if not warp.is_empty():
		var cx := float(warp.get("cx", 0.0))
		var sx := _sample_warp(warp.get("pts", []), p.y)
		return Vector2(cx + (p.x - cx) * sx, p.y)
	var sc: Vector2 = it.get("scale", Vector2.ONE)
	return Vector2(p.x * sc.x, p.y * sc.y)


## Horizontal drawn width of a joint's part at joint-local y (in native figure pixels), or 0 if absent.
func drawn_width_at(joint_name: String, local_y: float) -> float:
	if _rig == null:
		_build()
	for it: Dictionary in _items:
		if String(it["name"]) == joint_name:
			var rect := part_box(it["part"])
			var a := _item_point(it, Vector2(rect.position.x, local_y))
			var b := _item_point(it, Vector2(rect.end.x, local_y))
			var xf: Transform2D = _rig.transform * (it["joint"] as Node2D).get_relative_transform_to_parent(_rig)
			return absf((xf * b).x - (xf * a).x)
	return 0.0


## Lowest drawn y of the figure in native pixels (feet rest near 0.0).
func bottom() -> float:
	if _rig == null:
		_build()
	var low := -INF
	for it: Dictionary in _items:
		if it.has("mesh"):
			continue
		var xf: Transform2D = _rig.transform * (it["joint"] as Node2D).get_relative_transform_to_parent(_rig)
		var r := part_box(it["part"])
		for corner: Vector2 in [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]:
			low = maxf(low, (xf * _item_point(it, corner)).y)
	return 0.0 if low == -INF else low


## Resolved hair style id: unknown or missing styles fall back to "short".
func _hair_style() -> String:
	var st := String(appearance.get("hair_style", "short"))
	return st if data()["parts"].has("humanoid/hair_" + st) else "short"


## Which part a humanoid joint shows for this appearance ("" = nothing). Armour, headgear, weapons and off-hands come in
## tiers (`tier`, `main_tier`, `off_tier`: 0 plain, 1 trimmed, 2 ornate): the highest tier drawn up to the gear's own.
func _humanoid_part(joint: String) -> String:
	var armor: String = appearance.get("armor", "cloth")
	if not armor in ["plate", "leather", "cloth", "homespun", "cloak"]:
		armor = "cloth"
	var helm: String = appearance.get("helm", "none")
	var tier := int(appearance.get("tier", 0))
	match joint:
		"pelvis":
			return ""
		"torso", "tabard":
			return _tiered("humanoid/%s_%s" % [joint, armor], tier)
		"pauldron":   # a hero shows what the shoulder slot holds (0.36); others keep the armour's own
			if appearance.has("pauldron"):
				var pa := String(appearance["pauldron"])
				return "" if pa == "none" else _tiered("humanoid/pauldron_" + pa, int(appearance.get("pauldron_tier", 0)))
			return _tiered("humanoid/pauldron_" + armor, tier)
		"cape":   # likewise the back slot: a cloak pinned at the collar
			if appearance.has("cape"):
				var ca := String(appearance["cape"])
				return "" if ca == "none" else _tiered("humanoid/cape_" + ca, int(appearance.get("cape_tier", 0)))
			return _tiered("humanoid/cape_" + armor, tier)
		"collar":   # the painted cloak has its own knot at the throat, so the drawn clasp is never shown
			return ""
		"head":
			return "humanoid/head_f" if appearance.get("build", "m") == "f" else "humanoid/head"
		"hair":
			if helm == "bald":   # cleanly bald: the drawn fringe read as a lump at the back of a painted skull
				return ""
			var st := _hair_style()
			if helm != "none" and not _open_headgear():
				if FLAT_UNDER_HELM.has(st):
					st = String(FLAT_UNDER_HELM[st])
				elif st == "low_bun" and helm in CLOSED_HELMS:
					st = "flat_sleek"
				elif helm == "straw" and st in ["bob", "waves", "swept_back", "low_bun"]:
					st = "flat_sleek"
			return "humanoid/hair_" + st
		"hair_back":
			return "" if helm == "bald" else "humanoid/hair_back_" + _hair_style()
		"beard":
			var beard := String(appearance.get("beard", "none"))
			return "" if beard == "none" else "humanoid/beard_" + beard
		"headgear":
			return _tiered("humanoid/gear_" + helm, int(appearance.get("helm_tier", tier)))
		"back_thigh", "front_thigh":
			return _tiered("humanoid/thigh_" + armor, tier)
		"back_shin", "front_shin":
			return _tiered("humanoid/shin_" + armor, tier)
		"back_boot", "front_boot":
			return _tiered("humanoid/boot_" + armor, tier)
		"back_upper", "front_upper":
			return _tiered("humanoid/upper_" + armor, tier)
		"back_fore", "front_fore":
			return _tiered("humanoid/fore_" + armor, tier)
		"back_hand", "front_hand":
			return _tiered("humanoid/hand_" + armor, tier)
		"weapon":
			return _tiered("humanoid/weapon_" + String(appearance.get("main", "none")), int(appearance.get("main_tier", 0)))
		"offhand":
			return _tiered("humanoid/off_" + String(appearance.get("off", "none")), int(appearance.get("off_tier", 0)))
	return ""


## Headgear that leaves the hair as it is: Chapter 2's crown (König Zark's open circlet of spikes, worn over his curls).
func _open_headgear() -> bool:
	var k: Variant = appearance.get("kit", "")
	var kit := String((k as Dictionary).get("headgear", "")) if k is Dictionary else String(k)
	return kit == "ch2" and String(appearance.get("helm", "none")) == "crown_helm"


## `base`_t<tier> if drawn, else the next lower tier, else `base` itself (which may not exist: nothing shows).
static func _tiered(base: String, tier: int) -> String:
	var parts: Dictionary = data()["parts"]
	for t in range(clampi(tier, 0, 2), 0, -1):
		if parts.has("%s_t%d" % [base, t]):
			return "%s_t%d" % [base, t]
	return base


## Gear tier from an item: 3 (Chapter 2's outfits) for level 11+, 2 (ornate) for epics and level 8+, 1 (trimmed)
## for rares and level 4+, else 0 (plain). Parts and pieces stop at 2 (_tiered); body sets go to 3.
static func gear_tier(item: Dictionary) -> int:
	var rarity := String(item.get("rarity", "common"))
	var level := int(item.get("level", 1))
	if level >= 11:   # Chapter 2 gear (0.66): the ash-silk, ash-hide and ash-steel outfits; parts stop at 2
		return 3
	if rarity in ["epic", "legendary"] or level >= 8:
		return 2
	if rarity == "rare" or level >= 4:
		return 1
	return 0


# --------------------------------------------------------------------------- painted sets

## The painted part library (assets/art/painted/lib.json, cut from Gemini sheets by tools/cut_parts.py --library): a
## drawn humanoid part with a painted twin is always swapped for it (0.53: the drawn-figures setting is gone).
static func _library() -> Dictionary:
	return painted_set("lib").get("parts", {})


## The painted stand-in for a drawn part: the same part, else the same piece at another gear finish (the painted
## set has one finish so far, so plain and ornate gear borrow it rather than mix styles). "" when there is none.
static func library_twin(part: String) -> String:
	var lib := _library()
	var name := _lib_name(part)
	if lib.has(name):
		return name
	var base := name
	if name.length() > 3 and name.substr(name.length() - 3, 2) == "_t":
		base = name.substr(0, name.length() - 3)
	for c: String in [base + "_t1", base + "_t2", base]:
		if lib.has(c):
			return c
	return ""


## The kit's version of a library piece where one is painted, else the piece itself. A creature kit renames the
## rig's pieces (wolf_body -> ashhound_body); a humanoid's look can carry "kit": "ch2" (every joint) or a dictionary
## of joint -> kit ({"head": "ch2", "headgear": "ch2"}), which picks <piece>_<kit> (weapon_sword_t2_ch2).
func _kit_twin(twin: String, joint: String) -> String:
	var lib := _library()
	if rig_id != "humanoid":
		if creature_kit != "" and twin.begins_with(rig_id + "_"):
			var alt := creature_kit + twin.substr(rig_id.length())
			if lib.has(alt):
				return alt
		return twin
	var k: Variant = appearance.get("kit", "")
	var suffix := String((k as Dictionary).get(joint, "")) if k is Dictionary else String(k)
	if suffix != "" and lib.has(twin + "_" + suffix):
		return twin + "_" + suffix
	return twin


## A drawn part's name in the part library: humanoid/weapon_sword -> weapon_sword, wolf/front_leg -> wolf_front_leg.
static func _lib_name(part: String) -> String:
	return part.trim_prefix("humanoid/") if part.begins_with("humanoid/") else part.replace("/", "_")


## A painted set's manifest ({} if there is none).
static func painted_set(set_name: String) -> Dictionary:
	if set_name == "":
		return {}
	if not _painted.has(set_name):
		var path := "res://assets/art/painted/%s.json" % set_name
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_painted[set_name] = parsed if parsed is Dictionary else {}
	return _painted[set_name]


static func _is_painted(part: String) -> bool:
	return part.begins_with("painted:")


static func _painted_entry(part: String) -> Dictionary:
	var bits := part.trim_prefix("painted:").split("/")
	return (painted_set(bits[0]).get("parts", {}) as Dictionary).get(bits[1], {})


static func _has_part(part: String) -> bool:
	return (not _painted_entry(part).is_empty()) if _is_painted(part) else data()["parts"].has(part)


# --------------------------------------------------------------------------- colours

func _slot_colors() -> Dictionary:
	if rig_id != "humanoid":
		return {"body": body_color}
	var out := {}
	for pair: Array in [["skin", "skin"], ["hair", "hair"], ["body", "body"], ["trim", "trim"], ["main", "main_color"], ["off", "off_color"],
			["cape", "cape_color"]]:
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
	if _is_painted(part):
		var r: Array = _painted_entry(part).get("rect", [0, 0, 1, 1])
		return Rect2(r[0], r[1], r[2], r[3])
	if not _box_cache.has(part):
		part_svg(part)
	return _box_cache[part]


func _texture(part: String, raster: float) -> Texture2D:
	if _is_painted(part):
		var png := String(_painted_entry(part).get("png", ""))
		return _png_texture(png) if png != "" else null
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


static func _png_texture(png: String) -> Texture2D:
	if not _tex_cache.has(png):
		var src: Texture2D = load(png) as Texture2D
		var img: Image = src.get_image() if src != null else Image.create(1, 1, false, Image.FORMAT_RGBA8)
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_tex_cache[png] = ImageTexture.create_from_image(img)
	return _tex_cache[png]


## Default slot colours for painted tone layers when the look names none (the drawn parts' defaults).
const PAINT_DEFAULTS := {"body": "#cdbf9e", "trim": "#7e2420", "hair": "#4a2d1b", "skin": "#cc946e", "cape": "#5e3b2c",
	"main": "#aab4c0", "off": "#203860"}
const PAINT_SLOTS := {"main": "body", "accent": "trim", "hair": "hair", "skin": "skin"}


## A painted part's tone layers, each [texture, modulate]: grey luminance tinted by this figure's slot colour.
func _painted_layers(part: String) -> Array:
	var e := _painted_entry(part)
	var layers: Dictionary = e.get("layers", {})
	if layers.is_empty():
		return []
	var slots := _slot_colors()
	var map: Dictionary = e.get("slots", {})
	var gain := float(e.get("gain", 1.0))
	var out: Array = []
	for key: String in layers:
		var slot := String(map.get(key, PAINT_SLOTS.get(key, "body")))
		var c: Color = slots.get(slot, Color(String(PAINT_DEFAULTS.get(slot, "#808080"))))
		out.append([_png_texture(String(layers[key])), Color(c.r * gain, c.g * gain, c.b * gain, 1.0)])
	return out


## Rasterizes the parts at (a little over) the size they are shown, in steps so small changes reuse them.
func _ensure_textures() -> void:
	var shown := absf(get_screen_transform().get_scale().y) * _base_scale
	var want := clampf(pow(2.0, roundf(log(maxf(shown * 1.25, 0.05)) / log(2.0) * 3.0) / 3.0), 0.25, 6.0)
	if is_equal_approx(want, _raster):
		return
	_raster = want
	for it: Dictionary in _items:
		if it.has("mesh"):
			continue
		var part: String = it["part"]
		_tex[part] = _texture(part, _raster)
		if _is_painted(part) and not _layers.has(part):
			_layers[part] = _painted_layers(part)


# --------------------------------------------------------------------------- drawing

func _process(delta: float) -> void:
	if skip_state != "frozen":
		_time += delta
	if _rig == null:
		return
	if skip_state == "frozen":
		_ensure_textures()
		return
	if walking:
		_walk(delta)
	elif not _dead and (not _clip.is_empty() or not _touched.is_empty()):
		_step_clip(delta)
		if skip_state == "stun" and _clip.is_empty() and _hold.is_empty():
			_apply_stun_pose()
	elif not _dead and skip_state == "stun":
		_apply_stun_pose()
	_ensure_textures()
	queue_redraw()


## The alpha mask of a part as drawn (painted PNG or rasterised SVG), cached; null if it has no image.
static var _mask_cache: Dictionary = {}
static func part_mask(part: String) -> Image:
	if _mask_cache.has(part):
		return _mask_cache[part]
	var img: Image = null
	if _is_painted(part):
		var e := _painted_entry(part)
		var png := String(e.get("png", ""))
		if png == "":
			for lay: Variant in (e.get("layers", {}) as Dictionary).values():
				png = String((lay as Dictionary).get("png", "")) if lay is Dictionary else String(lay)
				if png != "":
					break
		var tex: Texture2D = load(png) as Texture2D if png != "" else null
		img = tex.get_image() if tex != null else null
		if img != null and img.is_compressed():
			img.decompress()
	else:
		var svg := part_svg(part)
		if svg != "":
			img = Image.new()
			if img.load_svg_from_string(svg, 2.0) != OK:
				img = null
	_mask_cache[part] = img
	return img


## How far (in art units) a point in a part's own frame is from the part's nearest solid pixel: 0 when on it, up to
## `reach` (returned as reach + 1 when nothing solid lies within reach).
static func solid_distance(part: String, p: Vector2, reach: float = 12.0) -> float:
	var img := part_mask(part)
	var r := part_box(part)
	if img == null or r.size.x <= 0.0 or r.size.y <= 0.0:
		return 0.0
	var sx := img.get_width() / r.size.x
	var sy := img.get_height() / r.size.y
	var best := reach + 1.0
	var steps := 12
	for iy in range(-steps, steps + 1):
		for ix in range(-steps, steps + 1):
			var off := Vector2(ix, iy) * (reach / steps)
			if off.length() >= best:
				continue
			var q := p + off - r.position
			var px := int(q.x * sx)
			var py := int(q.y * sy)
			if px < 0 or py < 0 or px >= img.get_width() or py >= img.get_height():
				continue
			if img.get_pixel(px, py).a >= 0.5:
				best = off.length()
	return best


## Joints seated into their parent's paint (0.46): limbs need this much overlap (art units) at elbow, wrist, knee and
## ankle so bending never opens a seam; grips sit where the hand is most solid.
const SEAT_DEPTH := 5.0
const SEAT_LIMBS := ["back_fore", "front_fore", "back_hand", "front_hand", "back_shin", "front_shin", "back_boot", "front_boot"]
const SEAT_GRIPS := ["weapon", "offhand"]
static var _seat_cache: Dictionary = {}


## Moves limb joints back along the bone until they sit SEAT_DEPTH inside the parent's paint (at most 10 units), and
## grips to the nearest well-covered point of the hand (at most 8 units away). Cached per part pair and position.
func _seat_joints() -> void:
	var by_joint: Dictionary = {}
	for it: Dictionary in _items:
		by_joint[String(it.get("name", ""))] = it
	for jn: String in SEAT_LIMBS + SEAT_GRIPS:
		if not by_joint.has(jn) or not _joints.has(jn):
			continue
		var joint: Node2D = _joints[jn]
		var parent := joint.get_parent() as Node2D
		if parent == null or not by_joint.has(String(parent.name)):
			continue
		var ppart := String(by_joint[String(parent.name)]["part"])
		var key := "%s|%s|%s|%.1f,%.1f" % [jn, ppart, by_joint[jn]["part"], joint.position.x, joint.position.y]
		if not _seat_cache.has(key):
			_seat_cache[key] = _seat_point(jn, ppart, joint.position)
		joint.position = _seat_cache[key]


static func _seat_point(jn: String, ppart: String, at: Vector2) -> Vector2:
	if solid_inset(ppart, at) >= SEAT_DEPTH:
		return at
	if jn in SEAT_GRIPS:
		var best := at
		var best_score := solid_inset(ppart, at)
		for iy in range(-8, 9, 2):
			for ix in range(-8, 9, 2):
				var q := at + Vector2(ix, iy)
				var score := minf(solid_inset(ppart, q), SEAT_DEPTH) - 0.15 * Vector2(ix, iy).length()
				if score > best_score:
					best_score = score
					best = q
		return best
	var dir := -at.normalized()
	for step in range(1, 11):
		var q := at + dir * step
		if solid_inset(ppart, q) >= SEAT_DEPTH:
			return q
	return at + dir * 6.0


## How deep a point lies inside a part's solid paint: the distance (art units) to the nearest clear pixel or the edge of
## the image, up to `reach`; 0 when the point is not on solid paint.
static func solid_inset(part: String, p: Vector2, reach: float = 12.0) -> float:
	var img := part_mask(part)
	var r := part_box(part)
	if img == null or r.size.x <= 0.0 or r.size.y <= 0.0:
		return reach
	var sx := img.get_width() / r.size.x
	var sy := img.get_height() / r.size.y
	var best := reach
	var steps := 12
	for iy in range(-steps, steps + 1):
		for ix in range(-steps, steps + 1):
			var off := Vector2(ix, iy) * (reach / steps)
			if off.length() >= best:
				continue
			var q := p + off - r.position
			var px := int(q.x * sx)
			var py := int(q.y * sy)
			if px < 0 or py < 0 or px >= img.get_width() or py >= img.get_height() or img.get_pixel(px, py).a < 0.5:
				best = off.length()
	return best


func _draw() -> void:
	var info: Dictionary = RIG_INFO.get(rig_id, RIG_INFO["humanoid"])
	var k := (BOSS_SCALE if is_boss else 1.0)
	var rx: float = float(info["shadow"]) * k
	if show_shadow:   # a soft pool of shade, darkest under the feet
		var sh := Vector2(rx * 0.95, rx * 0.17)
		draw_texture_rect(_shade(), Rect2(Vector2(0, -1.5) - sh, sh * 2.0), false, Color(0, 0, 0, 0.6 if not _dead else 0.32))
	if skip_state == "frozen" and not _dead:
		_draw_freeze_ice(rx, k, true)
	if casting:
		var pulse := 0.5 + 0.5 * sin(_time * 8.0)
		var r := maxf(-_top * 0.58, 56.0)
		draw_arc(Vector2(0, _top * 0.5), r + pulse * 8, 0, TAU, 48, Color(1.0, 0.6, 0.2, 0.35 + 0.3 * pulse), 4.0)
	if _raster <= 0.0:
		return
	var glow: bool = rig_id == "humanoid" and appearance.get("main_rarity", "") in ["epic", "legendary"]
	if not _skin.is_empty():
		_skin_deform()
	for it: Dictionary in _items:
		if it.has("mesh"):
			var mtint: Color = BACK_TINT if it["back"] else Color.WHITE
			if skip_state == "frozen" and not _dead:
				mtint = mtint * FROZEN_TINT
			_draw_skin(it, mtint)
			continue
		var tex: Texture2D = _tex.get(it["part"])
		var layers: Array = _layers.get(it["part"], [])
		if tex == null and layers.is_empty():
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
		var tint: Color = BACK_TINT if it["back"] else Color.WHITE
		if skip_state == "frozen" and not _dead:
			tint = tint * FROZEN_TINT
		if tex != null:
			_draw_part(tex, rect, tint, it)
		for layer: Array in layers:
			_draw_part(layer[0], rect, (layer[1] as Color) * tint, it)
	draw_set_transform_matrix(Transform2D())
	if not _dead:
		if skip_state == "frozen":
			_draw_freeze_ice(rx, k, false)
		elif skip_state == "stun":
			_draw_stun_halo(k)


static var _shade_tex: GradientTexture2D = null


static func _shade() -> Texture2D:
	if _shade_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.0)])
		_shade_tex = GradientTexture2D.new()
		_shade_tex.gradient = g
		_shade_tex.width = 128
		_shade_tex.height = 128
		_shade_tex.fill = GradientTexture2D.FILL_RADIAL
		_shade_tex.fill_from = Vector2(0.5, 0.5)
		_shade_tex.fill_to = Vector2(1.0, 0.5)
	return _shade_tex


func _draw_part(tex: Texture2D, rect: Rect2, tint: Color, it: Dictionary) -> void:
	var warp: Dictionary = it.get("warp", {})
	if not warp.is_empty():
		var cx := float(warp.get("cx", 0.0))
		var wpts: Array = warp.get("pts", [])
		var cols := PackedColorArray([tint, tint, tint, tint])
		for i in WARP_STRIPS:
			var v0 := float(i) / float(WARP_STRIPS)
			var v1 := float(i + 1) / float(WARP_STRIPS)
			var y0 := rect.position.y + rect.size.y * v0
			var y1 := rect.position.y + rect.size.y * v1
			var s0 := _sample_warp(wpts, y0)
			var s1 := _sample_warp(wpts, y1)
			var pts := PackedVector2Array([
				Vector2(cx + (rect.position.x - cx) * s0, y0),
				Vector2(cx + (rect.end.x - cx) * s0, y0),
				Vector2(cx + (rect.end.x - cx) * s1, y1),
				Vector2(cx + (rect.position.x - cx) * s1, y1),
			])
			var uvs := PackedVector2Array([
				Vector2(0.0, v0),
				Vector2(1.0, v0),
				Vector2(1.0, v1),
				Vector2(0.0, v1),
			])
			draw_polygon(pts, cols, uvs, tex)
		return
	var sc: Vector2 = it.get("scale", Vector2.ONE)
	var dst := rect if sc == Vector2.ONE else Rect2(rect.position.x * sc.x, rect.position.y * sc.y, rect.size.x * sc.x, rect.size.y * sc.y)
	draw_texture_rect(tex, dst, false, tint)


# --------------------------------------------------------------------------- skinned bodies (0.54)

## Skinned bodies are on unless switched off in Settings.
static func skins_on() -> bool:
	if skins_setting == null:
		skins_setting = bool(VisualSettings.get_value("rig_bodies", true))
	return bool(skins_setting)


## The body set for a look: its armour at its tier and build, else the nearest tier, else the other build's, else the
## library-composed set; "" when there is none (or skinned bodies are off).
static func skin_set_for(look: Dictionary) -> String:
	if not skins_on():
		return ""
	# A named outfit (an NPC's own clothes, e.g. "zark_m" from art/rig/src_profile/) wins when it is painted.
	var outfit := String(look.get("outfit", ""))
	if outfit != "" and not load_skin(outfit).is_empty():
		return outfit
	var armor := String(look.get("armor", "cloth"))
	if not armor in SKIN_ARMORS:
		armor = "cloth"
	var build := "f" if String(look.get("build", "m")) == "f" else "m"
	var tier := clampi(int(look.get("tier", 0)), 0, MAX_SKIN_TIER)
	var tiers: Array = []
	for t in range(tier, -1, -1):
		tiers.append(t)
	for t in range(tier + 1, MAX_SKIN_TIER + 1):
		tiers.append(t)
	var names: Array = []
	for b: String in [build, "m" if build == "f" else "f"]:
		for t: int in tiers:
			names.append("%s_t%d_%s" % [armor, t, b])
	for b: String in [build, "m" if build == "f" else "f"]:
		names.append("%s_%s" % [armor, b])
	for n: String in names:
		if not load_skin(n).is_empty():
			return n
	return ""


## A body set, its arrays packed for drawing ({} if there is none).
static func load_skin(set_name: String) -> Dictionary:
	if _skin_sets.has(set_name):
		return _skin_sets[set_name]
	var path := SKIN_DIR + set_name + ".json"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var out := {}
	if parsed is Dictionary:
		out = parsed
		for ln: String in out["layers"]:
			var ld: Dictionary = out["layers"][ln]
			var v := PackedVector2Array()
			var uv := PackedVector2Array()
			var raw_v: Array = ld["verts"]
			var sz := Vector2(ld["size"][0], ld["size"][1])
			for i in range(0, raw_v.size(), 2):
				var p := Vector2(raw_v[i], raw_v[i + 1])
				v.append(p)
				uv.append(Vector2(p.x / sz.x, p.y / sz.y))
			ld["v"] = v
			ld["uv"] = uv
			ld["wb"] = PackedInt32Array(ld["wb"])
			ld["ww"] = PackedFloat32Array(ld["ww"])
			var chunks := {}
			for jn: String in ld["chunks"]:
				chunks[jn] = PackedInt32Array(ld["chunks"][jn])
			ld["chunks"] = chunks
	_skin_sets[set_name] = out
	return out


## Swaps the parts of the joints a body set covers for its mesh pieces: one item per layer and joint, at that joint's
## depth, so a weapon still sits between the forearm and the fist.
func _dress(s: Dictionary) -> void:
	if s.is_empty():
		skin_name = ""
		return
	# An outfit whose shoulder socket is painted off the usual place moves its arm (and pauldron) there
	# (art/rig/sheets.json "joint_shift", written into the set by tools/cut_rig.py).
	var shift: Dictionary = s.get("joint_shift", {})
	for jn: String in shift:
		if _joints.has(jn):
			(_joints[jn] as Node2D).position += Vector2(float(shift[jn][0]), float(shift[jn][1]))
	var z_of := {}
	for j: Dictionary in _rig_data().get("joints", []):
		z_of[String(j["name"])] = int(j["z"])
	var covered := {}
	for ln: String in s["layers"]:
		for bn: String in s["layers"][ln]["bones"]:
			covered[bn] = true
	var keep: Array = []
	for it: Dictionary in _items:
		if covered.has(String(it.get("name", ""))):
			_dressed[String(it["name"])] = it["part"]
		else:
			keep.append(it)
	var order := keep.size()
	for ln: String in s["layers"]:
		var ld: Dictionary = s["layers"][ln]
		_skin_bind[ln] = _skin_binds(ld, s)
		_skin_tex[ln] = _skin_textures(ld, s)
		if ln == "body" and s.has("fit"):
			_fit_body(s)
		for jn: String in ld["chunks"]:
			if not _joints.has(jn):
				continue
			# The body's chest is drawn over the front thigh (the parts rig puts the thigh over the torso), so the top
			# of a painted trouser leg stays under the tunic instead of showing at the hip.
			var z := int(z_of.get(jn, 10))
			if ln == "body":
				z = maxi(z, SKIN_BODY_Z)
			keep.append({"name": "skin_" + jn, "joint": _joints[jn], "part": "", "mesh": ln, "tris": ld["chunks"][jn],
				"back": ln.begins_with("back"), "z": z, "order": order})
			order += 1
	keep.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["z"] < b["z"] or (a["z"] == b["z"] and a["order"] < b["order"]))
	_items = keep
	_skin = s


## 0.72.4: seats the arms and the head on the body by where its shoulder and collar are painted ("fit" in the set, from
## tools/cut_rig.py), not by one offset for every outfit. The neck goes down inside the collar, drawn behind it, and the
## chin stays just clear of the collar's front edge.
func _fit_body(s: Dictionary) -> void:
	var fit: Dictionary = s["fit"]
	var bind: Transform2D = _skin_bind["body"]["torso"]
	var sh := bind * Vector2(fit["shoulder"][0], fit["shoulder"][1])
	# the chest from back to front at the shoulder: the near arm hangs from its middle, the far one is hidden behind it
	var row := float(fit["shoulder"][1])
	var x0 := (bind * Vector2(fit["chest"][0], row)).x
	var x1 := (bind * Vector2(fit["chest"][1], row)).x
	sh.x = clampf(sh.x, lerpf(x0, x1, 0.34), lerpf(x0, x1, 0.52))
	var front: Node2D = _joints["front_upper"]
	var move := (sh - front.position).limit_length(FIT_REACH)
	for jn: String in ["front_upper", "pauldron"]:
		(_joints[jn] as Node2D).position += move
	var arm_w := 11.0 if String(appearance.get("build", "m")) == "f" else 13.0
	(_joints["back_upper"] as Node2D).position = Vector2(minf(front.position.x - 1.0, x1 - arm_w), front.position.y + 1.0)
	var head: Node2D = _joints["head"]
	var nx := float(fit["neck_x"])
	var y := HEAD_SEAT
	var rim: Array = fit["rim"]
	for i: int in [2, 3]:   # the collar at the throat and under the chin
		if rim[i] != null:
			y = minf(y, (bind * Vector2(nx, float(rim[i]))).y + CHIN_ABOVE * head.scale.y - CHIN_GAP)
	head.position = Vector2(clampf((bind * Vector2(nx, 0.0)).x + NECK_BACK, -8.0, 5.0), maxf(y, HEAD_SEAT - 9.0))
	for it: Dictionary in _items:
		if String(it.get("name", "")) == "head":
			it["z"] = SKIN_BODY_Z - 1


## Bind transforms (sheet pixels -> joint space) of one layer's joints. A limb segment's painted bone (`child`) is laid
## from the joint to its child joint, stretched to the rig's own length with the paint's width kept; a fist, a foot or a
## skirt (`dir`) keeps the paint's own size and points its painted bone along a direction in the joint's frame.
func _skin_binds(ld: Dictionary, s: Dictionary) -> Dictionary:
	var out := {}
	var upp := float(s.get("units_per_px", 0.25))
	var sb := String(s.get("build", "m"))
	var fb := "f" if String(appearance.get("build", "m")) == "f" else "m"
	var children: Dictionary = ld.get("child", {})
	var dirs: Dictionary = ld.get("dir", {})
	for bn: String in ld["bones"]:
		if not _joints.has(bn):
			continue
		var seg: Array = ld["seg"][bn]
		var a := Vector2(seg[0], seg[1])
		var u := Vector2(seg[2], seg[3]) - a
		var sig := upp
		if sb != fb:
			var cw := float(CROSS_BUILD_W.get(bn, 0.9))
			sig *= cw if fb == "f" else 1.0 / cw
		var v := Vector2.DOWN
		var k := sig
		var child: Node2D = _joints.get(String(children.get(bn, "")))
		if child != null:
			v = child.position
			k = v.length() / maxf(u.length(), 0.001)
		elif dirs.has(bn):
			v = Vector2(dirs[bn][0], dirs[bn][1])
		var uh := u.normalized()
		var vh := v.normalized()
		var up := Vector2(-uh.y, uh.x)
		var vp := Vector2(-vh.y, vh.x)
		var bind := Transform2D(vh * k * uh.x + vp * sig * up.x, vh * k * uh.y + vp * sig * up.y, Vector2.ZERO)
		bind.origin = -(bind.basis_xform(a))
		out[bn] = bind
	return out


## A layer's textures with their tints: the painted base, then grey tone layers tinted by the look's colours.
func _skin_textures(ld: Dictionary, s: Dictionary) -> Array:
	var out: Array = []
	if ld.has("png"):
		out.append([_png_texture(String(ld["png"])), Color.WHITE])
	var slots := _slot_colors()
	var gain := float(s.get("gain", 1.0))
	for key: String in ld.get("tones", {}):
		var slot := String(PAINT_SLOTS.get(key, "body"))
		var c: Color = slots.get(slot, Color(String(PAINT_DEFAULTS.get(slot, "#808080"))))
		out.append([_png_texture(String(ld["tones"][key])), Color(c.r * gain, c.g * gain, c.b * gain, 1.0)])
	return out


## Linear-blend skinning: every vertex follows its (at most two) joints, in this node's space.
func _skin_deform() -> void:
	for ln: String in _skin["layers"]:
		var ld: Dictionary = _skin["layers"][ln]
		var binds: Dictionary = _skin_bind.get(ln, {})
		var mats: Array = []
		for bn: String in ld["bones"]:
			var j: Node2D = _joints.get(bn)
			mats.append(j.get_relative_transform_to_parent(self) * (binds[bn] as Transform2D) if j != null and binds.has(bn) \
				else Transform2D())
		var verts: PackedVector2Array = ld["v"]
		var wb: PackedInt32Array = ld["wb"]
		var ww: PackedFloat32Array = ld["ww"]
		var out := PackedVector2Array()
		out.resize(verts.size())
		for i in verts.size():
			var p := verts[i]
			var q := (mats[wb[2 * i]] as Transform2D) * p * ww[2 * i]
			var w1 := ww[2 * i + 1]
			if w1 > 0.0:
				q += (mats[wb[2 * i + 1]] as Transform2D) * p * w1
			out[i] = q
		_skin_pos[ln] = out


## A body layer's mesh as it is posed now, in this node's space (for tests and tools).
func skin_points(layer: String) -> PackedVector2Array:
	if _rig == null:
		_build()
	if _skin.is_empty() or not (_skin["layers"] as Dictionary).has(layer):
		return PackedVector2Array()
	_skin_deform()
	return _skin_pos[layer]


func _draw_skin(it: Dictionary, tint: Color) -> void:
	var ln := String(it["mesh"])
	var pts: PackedVector2Array = _skin_pos.get(ln, PackedVector2Array())
	if pts.is_empty():
		return
	draw_set_transform_matrix(Transform2D())
	var uvs: PackedVector2Array = _skin["layers"][ln]["uv"]
	var cols := PackedColorArray()
	cols.resize(pts.size())
	for layer: Array in _skin_tex.get(ln, []):
		cols.fill((layer[1] as Color) * tint)
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), it["tris"], pts, cols, uvs, PackedInt32Array(),
			PackedFloat32Array(), (layer[0] as Texture2D).get_rid())


# --------------------------------------------------------------------------- animation

func _rig_data() -> Dictionary:
	return data()["rigs"].get(rig_id, {})


func joint(joint_name: String) -> Node2D:
	return _joints.get(joint_name)


func _start_idle() -> void:
	if _idle_tween:
		_idle_tween.kill()
		_idle_tween = null
	if skip_state == "frozen" or _dead or _rig == null:
		return
	_idle_tween = create_tween().set_loops()
	var breathe := _base_scale * 1.018
	_idle_tween.tween_property(_rig, "scale:y", breathe, 0.95).set_trans(Tween.TRANS_SINE)
	_idle_tween.tween_property(_rig, "scale:y", _base_scale, 0.95).set_trans(Tween.TRANS_SINE)


func _apply_skip_state() -> void:
	if _rig == null:
		return
	if skip_state == "frozen":
		if _idle_tween:
			_idle_tween.kill()
			_idle_tween = null
		_clip = {}
		_hold = {}
		_hold_w = 0.0
		_pose({})
		_touched.clear()
		_rest_pose()
		_rig.scale = Vector2(_base_scale, _base_scale)
	elif skip_state == "stun":
		if not _dead and (_idle_tween == null or not _idle_tween.is_valid()):
			_start_idle()
		_apply_stun_pose()
	else:
		if not _dead:
			_rest_pose()
			_start_idle()
	queue_redraw()


func _apply_stun_pose() -> void:
	if _rig == null or _dead:
		return
	var sway := sin(_time * 3.4)
	var bob := sin(_time * 6.8)
	if rig_id in QUADRUPEDS:
		_rig.rotation = deg_to_rad(5.0 + 3.5 * sway)
		_rig.position = Vector2(2.0 * sway, 7.0 + 1.5 * bob)
		var qhead := joint("head")
		if qhead != null and _rest.has("head"):
			qhead.rotation = float(_rest["head"]) + deg_to_rad(22.0 + 6.0 * sin(_time * 3.4 + 0.5))
		return
	_rig.rotation = deg_to_rad(10.0 + 4.5 * sway)
	_rig.position = Vector2(3.0 * sway, 4.5 + 1.5 * bob)
	var pose_deg := {
		"torso": 7.0 + 3.0 * sway,
		"head": 17.0 + 6.0 * sin(_time * 3.4 + 0.6),
		"front_upper": 24.0 + 6.0 * sin(_time * 3.4 - 0.4),
		"front_fore": -14.0 + 4.0 * sway,
		"back_upper": 18.0 + 5.0 * sin(_time * 3.4 - 0.4),
		"back_fore": -10.0 + 4.0 * sway,
		"front_thigh": -12.0 - 2.0 * sway,
		"front_shin": 20.0 + 3.0 * sway,
		"back_thigh": -7.0 + 2.0 * sway,
		"back_shin": 14.0 - 2.0 * sway,
	}
	for jn: String in pose_deg.keys():
		var j := joint(jn)
		if j != null and _rest.has(jn):
			j.rotation = float(_rest[jn]) + deg_to_rad(float(pose_deg[jn]))


func _draw_stun_halo(k: float) -> void:
	var hc: Vector2 = _rig.transform * Vector2(4.0, (_top / maxf(_base_scale, 0.01)) + 8.0)
	var rx := 25.0 * k
	var ry := 7.5 * k
	var ring_pts := PackedVector2Array()
	for i in 25:
		var a := TAU * float(i) / 24.0
		ring_pts.append(hc + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(ring_pts, Color(1.0, 0.86, 0.35, 0.30), 1.4 * k, true)
	for i in 4:
		var ang := _time * 3.8 + float(i) * TAU / 4.0
		var depth := 0.78 + 0.22 * sin(ang)
		var p := hc + Vector2(cos(ang) * rx, sin(ang) * ry)
		var spark_ang := ang - 0.36
		var sp_pt := hc + Vector2(cos(spark_ang) * rx, sin(spark_ang) * ry)
		draw_circle(sp_pt, 1.9 * k * depth, Color(1.0, 0.92, 0.55, 0.75 * depth))
		var r := 5.6 * k * depth
		var star_pts := PackedVector2Array()
		var out_pts := PackedVector2Array()
		for j in 10:
			var aa := float(j) * TAU / 10.0 - PI / 2.0 + _time * 1.5
			var rr := r if j % 2 == 0 else r * 0.44
			var v := Vector2(cos(aa), sin(aa))
			star_pts.append(p + v * rr)
			out_pts.append(p + v * (rr + 1.3 * k))
		draw_colored_polygon(out_pts, Color(0.16, 0.10, 0.04, 0.88))
		draw_colored_polygon(star_pts, Color(1.0, 0.85, 0.28, 0.96))
		draw_circle(p, r * 0.28, Color(1.0, 0.98, 0.86, 0.95))


func _draw_freeze_ice(rx: float, k: float, behind: bool) -> void:
	if behind:
		var sheet := PackedVector2Array()
		var rim := PackedVector2Array()
		for i in 29:
			var a := TAU * float(i) / 28.0
			var pt := Vector2(cos(a) * rx * 0.94, 3.0 + sin(a) * rx * 0.24)
			sheet.append(pt)
			rim.append(pt)
		draw_colored_polygon(sheet, Color(0.52, 0.86, 0.98, 0.40))
		draw_polyline(rim, Color(0.88, 0.98, 1.0, 0.75), 1.6 * k, true)
		var back_shards: Array = [[-0.68, -28.0, -0.44, 0.18], [0.02, -32.0, -0.20, 0.22], [0.56, -26.0, -0.18, 0.36]]
		for sh: Array in back_shards:
			var bx := rx * float(sh[0])
			var h := float(sh[1]) * k
			var poly := PackedVector2Array([
				Vector2(bx + rx * float(sh[2]), 2.0),
				Vector2(bx - 3.0 * k, h),
				Vector2(bx + rx * float(sh[3]), 2.0),
			])
			draw_colored_polygon(poly, Color(0.42, 0.76, 0.94, 0.52))
			draw_polyline(poly + PackedVector2Array([poly[0]]), Color(0.10, 0.24, 0.34, 0.65), 1.3 * k, true)
		return
	var front_shards: Array = [
		[-0.58, -30.0, -10.0, 9.0, -5.0],
		[-0.26, -38.0, -11.0, 11.0, -2.0],
		[0.04, -34.0, -10.0, 10.0, 2.0],
		[0.32, -40.0, -11.0, 11.0, 4.0],
		[0.60, -28.0, -9.0, 10.0, 6.0],
	]
	for sh: Array in front_shards:
		var bx := rx * float(sh[0])
		var by := 4.0 + absf(float(sh[0])) * 2.0
		var tip := Vector2(bx + float(sh[4]) * k, float(sh[1]) * k)
		var left_pt := Vector2(bx + float(sh[2]) * k, by)
		var right_pt := Vector2(bx + float(sh[3]) * k, by)
		var mid_pt := Vector2(bx + float(sh[4]) * 0.35 * k, by + 2.0)
		var poly := PackedVector2Array([left_pt, tip, right_pt, mid_pt])
		draw_colored_polygon(poly, Color(0.62, 0.91, 1.0, 0.62))
		draw_colored_polygon(PackedVector2Array([left_pt, tip, mid_pt]), Color(0.90, 0.99, 1.0, 0.76))
		draw_polyline(poly + PackedVector2Array([poly[0]]), Color(0.10, 0.24, 0.34, 0.78), 1.5 * k, true)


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
		_rig.position = Vector2.ZERO
		_rig.rotation = 0.0


## This figure's weapon family for animations ("blade", "bow", "quad", ...; see AnimLib).
func family() -> String:
	return AnimLib.family(weapon_kind(), rig_id)


## The weapon it holds: the paper-doll main hand, or the rig's own (a burrowkin's pick).
func weapon_kind() -> String:
	if rig_id == "humanoid":
		return String(appearance.get("main", "none"))
	for j: Dictionary in _rig_data().get("joints", []):
		if j["name"] == "weapon" and j.has("part"):
			return String(j["part"]).get_file()
	return ""


## Plays a clip (data/anims.json, by its full name: see AnimLib.clip_name) and returns its timing scaled by speed:
## {len, hits, dash, trail, shake, stop}. A hold clip stays in its last pose until release_hold().
func play_clip(clip_name: String, speed: float = 1.0) -> Dictionary:
	var raw := AnimLib.clip(clip_name)
	if raw.is_empty() or _dead:
		return {"len": 0.0, "hits": [], "dash": false, "trail": [], "shake": 0.0, "stop": 0.0}
	if _rig == null:
		_build()
	_clip = _compile(raw)
	_clip_t = 0.0
	_clip_speed = maxf(speed, 0.01)
	_frozen = false
	var k := 1.0 / _clip_speed
	var hits: Array = []
	for h: Variant in raw.get("hits", []):
		hits.append(float(h) * k)
	var trail: Array = []
	for h: Variant in raw.get("trail", []):
		trail.append(float(h) * k)
	_step_clip(0.0)
	return {"len": float(raw["len"]) * k, "hits": hits, "dash": bool(raw.get("dash", false)), "trail": trail,
		"shake": float(raw.get("shake", 0.0)), "stop": float(raw.get("stop", 0.0))}


## Poses the figure at time t (seconds) of a clip and keeps it there: for contact sheets and tests.
func pose_clip(clip_name: String, t: float) -> void:
	if _rig == null:
		_build()
	var raw := AnimLib.clip(clip_name)
	if raw.is_empty():
		return
	if _idle_tween:
		_idle_tween.kill()
	_clip = _compile(raw)
	_clip_t = t
	_frozen = true
	_pose(_sample(_clip, t))


## True while a clip plays (not counting a held pose).
func is_playing() -> bool:
	return not _clip.is_empty() and not _frozen


## Eases out of a held pose (charge, victory) back to rest.
func release_hold() -> void:
	if _hold.is_empty():
		return
	if _hold_tween:
		_hold_tween.kill()
	_hold_tween = create_tween()
	_hold_tween.tween_property(self, "_hold_w", 0.0, 0.18)
	_hold_tween.tween_callback(func() -> void: _hold = {})


func _step_clip(delta: float) -> void:
	var off := {}
	if not _clip.is_empty():
		if not _frozen:
			_clip_t += delta * _clip_speed
		off = _sample(_clip, _clip_t)
		if _clip_t >= float(_clip["len"]) and not _frozen:
			if bool(_clip["hold"]):
				if _hold_tween:
					_hold_tween.kill()
				_hold = off
				_hold_w = 1.0
				off = {}
			_clip = {}
	if not _hold.is_empty() and _hold_w > 0.0:
		for ch: String in _hold:
			off[ch] = float(off.get(ch, 0.0)) + float(_hold[ch]) * _hold_w
	_pose(off)
	if _clip.is_empty() and _hold.is_empty():
		_touched.clear()


## Sets every channel to rest plus its offset; channels touched before but absent now go back to rest.
func _pose(off: Dictionary) -> void:
	for ch: String in off:
		_touched[ch] = true
	for ch: String in _touched:
		var v := float(off.get(ch, 0.0))
		match ch:
			"x":
				_rig.position.x = v
			"y":
				_rig.position.y = v
			"lean":
				_rig.rotation = deg_to_rad(v)
			"flip":
				_rig.scale.x = _base_scale * (-1.0 if v >= 0.5 else 1.0)
			_:
				var j: Node2D = _joints.get(ch)
				if j != null:
					j.rotation = float(_rest[ch]) + deg_to_rad(v)


## A clip's keys for this figure: implicit rest at the start (and the end, unless it holds), joints it lacks dropped,
## and "aim" turned into the weapon joint's offset that points the weapon that way on screen.
func _compile(raw: Dictionary) -> Dictionary:
	var length := float(raw.get("len", 0.5))
	var hold := bool(raw.get("hold", false))
	var keys: Array = [{"t": 0.0, "ease": "smooth", "o": {}}]
	for k: Dictionary in raw.get("keys", []):
		var o := {}
		for ch: String in k:
			if ch in ["t", "ease", "aim"]:
				continue
			if ch in ["x", "y", "lean", "flip"] or _joints.has(ch):
				o[ch] = float(k[ch])
		if k.has("aim") and _joints.has("weapon"):
			o["weapon"] = _aim_offset(float(k["aim"]), o)
		keys.append({"t": float(k["t"]), "ease": String(k.get("ease", "smooth")), "o": o})
	if not hold:
		keys.append({"t": length, "ease": "smooth", "o": {}})
	return {"len": length, "hold": hold, "keys": keys}


## The weapon joint's offset (degrees) that points its business end at `aim` (0 = up, 90 = forward) given the other
## offsets of the pose. The direction is taken within half a turn of where it points at rest, so a weapon swings the
## short way to and from rest and through the top between a wind-up behind and a strike in front.
func _aim_offset(aim: float, o: Dictionary) -> float:
	var weapon: Node2D = _joints["weapon"]
	var chain := float(o.get("lean", 0.0))
	var chain_rest := 0.0
	var n: Node = weapon.get_parent()
	while n != null and n != _rig:
		var jn := String(n.name)
		chain += rad_to_deg(float(_rest.get(jn, 0.0))) + float(o.get(jn, 0.0))
		chain_rest += rad_to_deg(float(_rest.get(jn, 0.0)))
		n = n.get_parent()
	var axis := -90.0
	var part := _part_at(weapon)
	if part != "":
		axis = rad_to_deg(_far_point(part_box(part)).angle())
	var rest_w := rad_to_deg(float(_rest["weapon"]))
	var at_rest := chain_rest + rest_w + axis
	var want := at_rest + wrapf(aim - 90.0 - at_rest, -180.0, 180.0)
	return want - axis - chain - rest_w


func _sample(c: Dictionary, t: float) -> Dictionary:
	var keys: Array = c["keys"]
	var out := {}
	t = clampf(t, 0.0, float(c["len"]))
	var i := 1
	while i < keys.size() and float(keys[i]["t"]) < t:
		i += 1
	if i >= keys.size():
		return (keys[keys.size() - 1]["o"] as Dictionary).duplicate()
	var a: Dictionary = keys[i - 1]
	var b: Dictionary = keys[i]
	var span := float(b["t"]) - float(a["t"])
	var u := 1.0 if span <= 0.0 else clampf((t - float(a["t"])) / span, 0.0, 1.0)
	match String(b["ease"]):
		"in":
			u = u * u
		"out":
			u = 1.0 - (1.0 - u) * (1.0 - u)
		"lin":
			pass
		_:
			u = u * u * (3.0 - 2.0 * u)
	var ao: Dictionary = a["o"]
	var bo: Dictionary = b["o"]
	for ch: String in ao:
		out[ch] = 0.0
	for ch: String in bo:
		out[ch] = 0.0
	for ch: String in out.keys():
		var va := float(ao.get(ch, 0.0))
		var vb := float(bo.get(ch, 0.0))
		out[ch] = (vb if u >= 0.5 else va) if ch == "flip" else lerpf(va, vb, u)
	return out


func _part_at(j: Node2D) -> String:
	for it: Dictionary in _items:
		if it["joint"] == j and not it.has("mesh"):
			return it["part"]
	return String(_dressed.get(String(j.name), ""))


## The middle of a part's far end (the end away from its joint): a blade's tip, a staff's head.
static func _far_point(rect: Rect2) -> Vector2:
	var far := rect.position if rect.position.length() > rect.end.length() else rect.end
	if rect.size.y >= rect.size.x:
		return Vector2(rect.get_center().x, far.y)
	return Vector2(far.x, rect.get_center().y)


# --------------------------------------------------------------------------- points for effects (canvas coordinates)

## The tip of the weapon (a creature's jaws), where trails are drawn from.
func weapon_tip() -> Vector2:
	if _rig == null:
		_build()
	var j: Node2D = _joints.get("weapon")
	if j == null or _part_at(j) == "":
		j = _joints.get("head" if rig_id in QUADRUPEDS else "front_hand", _joints.get("front_fist"))
	if j == null:
		return chest_point()
	var part := _part_at(j)
	return j.global_transform * (_far_point(part_box(part)) if part != "" else Vector2.ZERO)


## The grip: the joint the weapon hangs from.
func weapon_base() -> Vector2:
	if _rig == null:
		_build()
	var j: Node2D = _joints.get("weapon", _joints.get("head", _joints.get("front_fist")))
	return j.global_position if j != null else chest_point()


## Where a spell leaves from: a staff's or wand's head, a bow, else the front hand (a beast's jaws).
func hand_point() -> Vector2:
	if _rig == null:
		_build()
	var kind := weapon_kind()
	if kind in ["staff", "wand", "branch"]:
		return weapon_tip()
	var j: Node2D = _joints.get("front_hand", _joints.get("front_fist"))
	if j == null:
		return weapon_tip()
	var part := _part_at(j)
	return j.global_transform * (part_box(part).get_center() if part != "" else Vector2.ZERO)


func chest_point() -> Vector2:
	return to_global(Vector2(0, _top * 0.52))


func head_point() -> Vector2:
	return to_global(Vector2(0, _top * 0.9))


# --------------------------------------------------------------------------- one-call reactions


func play_hit(speed: float = 1.0, heavy: bool = false) -> void:
	play_clip(AnimLib.react("hit_heavy" if heavy else "hit", family()), speed)
	flash_hit(speed)


## Flashes white for a moment (a hit, a damage-over-time tick).
func flash_hit(speed: float = 1.0, amount: float = 0.8) -> void:
	var tw := create_tween()
	tw.tween_property(self, "flash", amount, 0.05 / speed)
	tw.tween_property(self, "flash", 0.0, 0.2 / speed)


func play_death(speed: float = 1.0) -> void:
	skip_state = ""
	if _idle_tween:
		_idle_tween.kill()
	_clip = {}
	_hold = {}
	_hold_w = 0.0
	if _rig != null:
		_pose({})
	_touched.clear()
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
