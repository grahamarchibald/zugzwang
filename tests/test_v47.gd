extends TestCase
## 0.47 (engine): the skinned rig. Sets cut by tools/cut_rig.py load, every mesh vertex is weighted, and posing with
## the battle clips bends the mesh without tearing it (no triangle edge stretches badly).


func _rest_global(b: Bone2D, skel: Skeleton2D) -> Transform2D:
	var xf := b.rest
	var p := b.get_parent()
	while p is Bone2D:
		xf = (p as Bone2D).rest * xf
		p = p.get_parent()
	return xf


## Where each vertex of a layer ends up in skeleton space for the current pose (linear blend skinning).
func _deformed(f: RigFigure, ln: String) -> PackedVector2Array:
	var ld: Dictionary = f.data["layers"][ln]
	var poly: Polygon2D = f.layers[ln]
	var mats: Dictionary = {}
	for bn: String in ld["weights"]:
		var b: Bone2D = f.bones[bn]
		mats[bn] = b.get_relative_transform_to_parent(f.skeleton) * _rest_global(b, f.skeleton).affine_inverse()
	var out := PackedVector2Array()
	for i in poly.polygon.size():
		var v := poly.polygon[i]
		var acc := Vector2.ZERO
		for bn: String in ld["weights"]:
			var w := float(ld["weights"][bn][i])
			if w > 0.0:
				acc += (mats[bn] as Transform2D) * v * w
		out.append(acc)
	return out


func test_sets_load_with_bones_layers_and_sockets() -> void:
	for s in ["placeholder_m", "placeholder_f"]:
		var f := RigFigure.create(s)
		check_eq(f.bones.size(), 16, "%s: 16 bones" % s)
		check_eq(f.layers.size(), 5, "%s: 5 layers" % s)
		for sn in ["grip_f", "grip_b", "helm", "cape"]:
			check(f.sockets.has(sn), "%s: socket %s" % [s, sn])
		check_near(f.height(), 250.0, 0.5, "%s: 250 px tall" % s)
		f.free()


func test_every_vertex_is_weighted() -> void:
	for s in ["placeholder_m", "placeholder_f"]:
		var d := RigFigure.load_set(s)
		for ln: String in d["layers"]:
			var ld: Dictionary = d["layers"][ln]
			var n: int = (ld["vertices"] as Array).size()
			check(n > 20 and (ld["triangles"] as Array).size() > 20, "%s/%s has a mesh" % [s, ln])
			var bad := 0
			for i in n:
				var total := 0.0
				for bn: String in ld["weights"]:
					total += float(ld["weights"][bn][i])
				if absf(total - 1.0) > 0.01:
					bad += 1
			check_eq(bad, 0, "%s/%s weights sum to 1" % [s, ln])


func test_clips_bend_without_tearing() -> void:
	var f := RigFigure.create("placeholder_m")
	var rest_len: Dictionary = {}
	for ln: String in f.layers:
		var poly: Polygon2D = f.layers[ln]
		rest_len[ln] = poly.polygon
	for clip in ["slash", "bash", "cast_raise", "hit_heavy", "block", "shoot"]:
		for t in [0.15, 0.3, 0.5]:
			f.pose_clip(clip, t)
			for ln: String in f.layers:
				var poly: Polygon2D = f.layers[ln]
				var now := _deformed(f, ln)
				var worst := 1.0
				for tri: PackedInt32Array in poly.polygons:
					for e in 3:
						var a := tri[e]
						var b := tri[(e + 1) % 3]
						var r := (rest_len[ln][a] as Vector2).distance_to(rest_len[ln][b])
						if r > 0.0:
							var k := now[a].distance_to(now[b]) / r
							worst = maxf(worst, k)   # stretch tears paint; squash on the inside of a bend is hidden in the fold
				check(worst < 2.5, "%s @%.2f %s: edges stretch at most 2.5x (got %.2f)" % [clip, t, ln, worst])
	f.free()


func test_grip_follows_the_hand() -> void:
	var f := RigFigure.create("placeholder_m")
	var rest := f.socket_point("grip_f")
	f.pose_clip("slash", 0.17)
	check(f.socket_point("grip_f").distance_to(rest) > 20.0, "the main-hand grip moves with the arm")
	f.free()
