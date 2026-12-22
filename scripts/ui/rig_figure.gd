class_name RigFigure
extends Node2D
## A skinned 2D figure (0.47, see docs/art/CHARACTER_RIG.md): a Skeleton2D of 16 bones and five Polygon2D layers whose
## mesh vertices are weighted to those bones, so a bending joint stretches the paint instead of opening a gap.
## Built from assets/art/rig/<set>.json (written by tools/cut_rig.py). Plays the battle clips of data/anims.json: the
## old joint channels map onto the new bones, on top of a rest pose that matches the old figures' stance.
## Feet stand at y = 0; the figure faces right.

## Old rig channel -> new bone.
const CHANNELS := {
	"pelvis": "pelvis", "torso": "spine", "head": "head",
	"back_upper": "b_upper_arm", "back_fore": "b_fore_arm", "back_hand": "b_hand",
	"front_upper": "f_upper_arm", "front_fore": "f_fore_arm", "front_hand": "f_hand",
	"back_thigh": "b_thigh", "back_shin": "b_shin", "back_boot": "b_foot",
	"front_thigh": "f_thigh", "front_shin": "f_shin", "front_boot": "f_foot",
}
## The resting stance, in degrees (the old figures' rest angles; feet stay flat).
const REST := {
	"spine": 3.0, "head": -3.0, "b_upper_arm": -18.0, "b_fore_arm": -70.0, "f_upper_arm": -38.0, "f_fore_arm": -62.0,
	"b_thigh": 14.0, "b_shin": 6.0, "f_thigh": -12.0, "f_shin": 14.0, "b_foot": -14.0, "f_foot": -2.0,
}
## Old-rig art units -> template pixels (the old pelvis stood 139 units up; the template's hip socket stands higher).
const OLD_PELVIS := 139.0
const BACK_TINT := Color(0.78, 0.76, 0.74)

var set_name := ""
var data: Dictionary = {}
var skeleton: Skeleton2D
var bones: Dictionary = {}      # bone name -> Bone2D
var layers: Dictionary = {}     # layer name -> Polygon2D
var sockets: Dictionary = {}    # socket name -> Node2D (riding on a bone)
var _root: Node2D               # carries lean and the x/y nudges of clips
var _unit := 1.0                # template pixels per old art unit
var _clip: Dictionary = {}
var _clip_t := 0.0
var _clip_speed := 1.0

static var _cache: Dictionary = {}


static func load_set(p_set: String) -> Dictionary:
	if not _cache.has(p_set):
		var txt := FileAccess.get_file_as_string("res://assets/art/rig/%s.json" % p_set)
		var parsed: Variant = JSON.parse_string(txt) if txt != "" else null
		_cache[p_set] = parsed if parsed is Dictionary else {}
	return _cache[p_set]


## A figure of the painted set `p_set` (e.g. "placeholder_m"), `height_px` tall on screen.
static func create(p_set: String, height_px: float = 250.0) -> RigFigure:
	var f := RigFigure.new()
	f.set_name = p_set
	f.data = load_set(p_set)
	f._build()
	var full := 6.5 * float(f.data.get("px_per_head", 150))
	f.scale = Vector2.ONE * (height_px / full)
	return f


func _build() -> void:
	if data.is_empty():
		push_error("RigFigure: no rig set " + set_name)
		return
	var origin := Vector2(data["origin"][0], data["origin"][1])
	var hip := Vector2(data["bones"]["pelvis"]["from"][0], data["bones"]["pelvis"]["from"][1])
	_unit = (origin.y - hip.y) / OLD_PELVIS
	_root = Node2D.new()
	add_child(_root)
	skeleton = Skeleton2D.new()
	skeleton.name = "Skeleton"
	_root.add_child(skeleton)
	# Bones: parents first. Positions are joint-to-joint offsets; every bone rests unrotated.
	var defs: Dictionary = data["bones"]
	var pending: Array = defs.keys()
	var guard := 0
	while not pending.is_empty() and guard < 100:
		guard += 1
		for bn: String in pending.duplicate():
			var parent_name := String(defs[bn]["parent"])
			if parent_name != "" and not bones.has(parent_name):
				continue
			var b := Bone2D.new()
			b.name = bn
			var at := Vector2(defs[bn]["from"][0], defs[bn]["from"][1]) - origin
			var parent_at := Vector2.ZERO
			if parent_name != "":
				parent_at = Vector2(defs[parent_name]["from"][0], defs[parent_name]["from"][1]) - origin
			b.position = at - parent_at
			var tip := Vector2(defs[bn]["to"][0], defs[bn]["to"][1]) - Vector2(defs[bn]["from"][0], defs[bn]["from"][1])
			b.set_autocalculate_length_and_angle(false)
			b.set_length(maxf(tip.length(), 1.0))
			b.set_bone_angle(tip.angle())
			(bones[parent_name] if parent_name != "" else skeleton).add_child(b)
			b.rest = b.transform
			bones[bn] = b
			pending.erase(bn)
	# Layers, back to front, each skinned to its bones.
	var z := 0
	for ln: String in data.get("order", []):
		if not (data["layers"] as Dictionary).has(ln):
			continue
		var ld: Dictionary = data["layers"][ln]
		var poly := Polygon2D.new()
		poly.name = ln
		poly.texture = load(String(ld["png"])) as Texture2D
		var pts := PackedVector2Array()
		for v: Array in ld["vertices"]:
			pts.append(Vector2(v[0], v[1]) - origin)
		var uvs := PackedVector2Array()
		for v: Array in ld["uv"]:
			uvs.append(Vector2(v[0], v[1]))
		poly.polygon = pts
		poly.uv = uvs
		var tris: Array = []
		for t: Array in ld["triangles"]:
			tris.append(PackedInt32Array([int(t[0]), int(t[1]), int(t[2])]))
		poly.polygons = tris
		poly.z_index = z
		z += 1
		if ln.begins_with("back"):
			poly.color = BACK_TINT
		_root.add_child(poly)
		poly.skeleton = poly.get_path_to(skeleton)
		for bn: String in ld["weights"]:
			var w := PackedFloat32Array()
			for x: Variant in ld["weights"][bn]:
				w.append(float(x))
			poly.add_bone(skeleton.get_path_to(bones[bn]), w)
		layers[ln] = poly
	# Sockets: grips at the fist (60% down the hand bone), helm at the crown, cape between the shoulder blades.
	for sn: String in data.get("sockets", {}):
		var bn := String(data["sockets"][sn])
		if not bones.has(bn):
			continue
		var s := Node2D.new()
		s.name = "socket_" + sn
		var d: Dictionary = defs[bn]
		var span := Vector2(d["to"][0], d["to"][1]) - Vector2(d["from"][0], d["from"][1])
		s.position = span * (0.6 if sn.begins_with("grip") else (1.0 if sn == "helm" else 0.15))
		(bones[bn] as Node2D).add_child(s)
		sockets[sn] = s
	pose({})


## Sets the figure to the rest stance plus `off` (old-rig channels in degrees; "x", "y" in old art units; "lean").
func pose(off: Dictionary) -> void:
	if skeleton == null:
		return
	for bn: String in bones:
		(bones[bn] as Bone2D).rotation = deg_to_rad(float(REST.get(bn, 0.0)))
	_root.position = Vector2.ZERO
	_root.rotation = 0.0
	for ch: String in off:
		var v := float(off[ch])
		match ch:
			"x":
				_root.position.x = v * _unit
			"y":
				_root.position.y = v * _unit
			"lean":
				_root.rotation = deg_to_rad(v)
			_:
				var bn := String(CHANNELS.get(ch, ""))
				if bn != "" and bones.has(bn):
					(bones[bn] as Bone2D).rotation = deg_to_rad(float(REST.get(bn, 0.0)) + v)


## Poses the figure at time `t` of a data/anims.json clip (no playback).
func pose_clip(clip_name: String, t: float) -> void:
	var raw := AnimLib.clip(clip_name)
	if raw.is_empty():
		return
	_clip = _compile(raw)
	pose(_sample(_clip, t))


## Plays a clip once from the start.
func play_clip(clip_name: String, speed: float = 1.0) -> void:
	var raw := AnimLib.clip(clip_name)
	if raw.is_empty():
		return
	_clip = _compile(raw)
	_clip_t = 0.0
	_clip_speed = speed


func _process(delta: float) -> void:
	if _clip.is_empty():
		return
	_clip_t += delta * _clip_speed
	pose(_sample(_clip, _clip_t))
	if _clip_t >= float(_clip["len"]) and not bool(_clip["hold"]):
		_clip = {}


## Figure height on screen in pixels (feet to the crown).
func height() -> float:
	return 6.5 * float(data.get("px_per_head", 150)) * absf(scale.y)


## Where a socket is in this figure's own coordinates.
func socket_point(sn: String) -> Vector2:
	var s: Node2D = sockets.get(sn)
	return Vector2.ZERO if s == null else s.get_relative_transform_to_parent(self).origin


static func _compile(raw: Dictionary) -> Dictionary:
	var length := float(raw.get("len", 0.5))
	var hold := bool(raw.get("hold", false))
	var keys: Array = [{"t": 0.0, "ease": "smooth", "o": {}}]
	for k: Dictionary in raw.get("keys", []):
		var o := {}
		for ch: String in k:
			if ch in ["x", "y", "lean"] or CHANNELS.has(ch):
				o[ch] = float(k[ch])
		keys.append({"t": float(k["t"]), "ease": String(k.get("ease", "smooth")), "o": o})
	if not hold:
		keys.append({"t": length, "ease": "smooth", "o": {}})
	return {"len": length, "hold": hold, "keys": keys}


static func _sample(c: Dictionary, t: float) -> Dictionary:
	var keys: Array = c["keys"]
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
	var out := {}
	var ao: Dictionary = a["o"]
	var bo: Dictionary = b["o"]
	for ch: String in ao:
		out[ch] = 0.0
	for ch: String in bo:
		out[ch] = 0.0
	for ch: String in out.keys():
		out[ch] = lerpf(float(ao.get(ch, 0.0)), float(bo.get(ch, 0.0)), u)
	return out
