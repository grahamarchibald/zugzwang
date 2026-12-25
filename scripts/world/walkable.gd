class_name Walkable
extends RefCounted
## 0.63: where people can stand on a screen. The floor is a rectangle (maps.json "floor"); "no_walk" marks the props
## painted on it (rope coils, crates, the well, the inn's tables), each either a rect [x0, y0, x1, y1] or a polygon
## [[x, y], ...] drawn round the prop's footprint in canvas pixels. A block covers the prop from its painted top (or
## the floor's top) down to its base, so feet are never inside a painted prop: you pass in front of tall things and
## can step behind low ones, since a figure only draws upward from its feet.
##
## route() finds a way round them: a straight line when nothing is in the way, else the shortest path over the
## corners of the (slightly grown) blocks, a visibility graph whose corner-to-corner links are worked out once.

## How far feet keep from a painted prop (canvas px, before the screen's fig_scale).
const MARGIN := 10.0
## Corners sit this much further out, so a path along an edge never grazes it.
const CORNER_PAD := 1.5
## Margins are this many times wider than they are deep: feet need room to the sides, but the floor is shallow and a
## gap between a rope coil and the lobster pots in front of it should stay walkable.
const DEPTH_SQUASH := 3.0

var floor_rect := Rect2(40, 640, 1200, 150)
## The grown blocks that feet may not enter.
var blocks: Array[PackedVector2Array] = []
var _nodes := PackedVector2Array()
var _links: Array = []   # _links[i] = PackedInt32Array of nodes visible from node i


static func from_map(map: Dictionary) -> Walkable:
	var w := Walkable.new()
	var fl: Array = map.get("floor", [40, 640, 1240, 790])
	w.floor_rect = Rect2(float(fl[0]), float(fl[1]), float(fl[2]) - float(fl[0]), float(fl[3]) - float(fl[1]))
	var grow := MARGIN * float(map.get("fig_scale", 1.0))
	for b: Array in map.get("no_walk", []):
		w.add_block(shape_of(b), grow)
	w.build()
	return w


## A no_walk entry as a polygon: [x0, y0, x1, y1] is a rect, [[x, y], ...] a polygon.
static func shape_of(b: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if b.size() == 4 and not (b[0] is Array):
		var x0 := float(b[0])
		var y0 := float(b[1])
		var x1 := float(b[2])
		var y1 := float(b[3])
		out = PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])
	else:
		for p: Array in b:
			out.append(Vector2(float(p[0]), float(p[1])))
	return out


func add_block(poly: PackedVector2Array, grow: float) -> void:
	if poly.size() >= 3:
		blocks.append(_grown(poly, grow))


## The polygon grown by `by` sideways and by/DEPTH_SQUASH up and down.
static func _grown(poly: PackedVector2Array, by: float) -> PackedVector2Array:
	var tall := Transform2D(0.0, Vector2(1.0, DEPTH_SQUASH), 0.0, Vector2.ZERO)
	var grown := Geometry2D.offset_polygon(tall * poly, by, Geometry2D.JOIN_MITER)
	return tall.affine_inverse() * (grown[0] as PackedVector2Array) if not grown.is_empty() else poly


## Corners of every block, pushed a little further out, that stand on free floor; and which corners see each other.
func build() -> void:
	_nodes = PackedVector2Array()
	for poly in blocks:
		for p in _grown(poly, CORNER_PAD * DEPTH_SQUASH):
			if floor_rect.grow(0.01).has_point(p) and not blocked(p):
				_nodes.append(p)
			else:   # a corner off the floor still helps if its clamp onto the floor's edge is free
				var q := _clamp(p)
				if q != p and not blocked(q):
					_nodes.append(q)
	_links = []
	for i in _nodes.size():
		var seen := PackedInt32Array()
		for j in _nodes.size():
			if i != j and clear(_nodes[i], _nodes[j]):
				seen.append(j)
		_links.append(seen)


func _clamp(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, floor_rect.position.x, floor_rect.end.x), clampf(p.y, floor_rect.position.y, floor_rect.end.y))


func blocked(p: Vector2) -> bool:
	for poly in blocks:
		if Geometry2D.is_point_in_polygon(p, poly):
			return true
	return false


## True when a walk from a to b stays off every block.
func clear(a: Vector2, b: Vector2) -> bool:
	if a.distance_squared_to(b) < 0.01:
		return not blocked(a)
	var line := PackedVector2Array([a, b])
	for poly in blocks:
		if not Geometry2D.intersect_polyline_with_polygon(line, poly).is_empty():
			return false
	return true


## The nearest place to p where feet can stand: on the floor and off every prop (in front of it when that is as near).
func free_point(p: Vector2) -> Vector2:
	var q := _clamp(p)
	if not blocked(q):
		return q
	var best := q
	var best_d := INF
	for poly in blocks:
		if not Geometry2D.is_point_in_polygon(q, poly):
			continue
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var c := Geometry2D.get_closest_point_to_segment(q, a, b)
			var out := c + (c - q).normalized() * CORNER_PAD if c.distance_to(q) > 0.01 else c
			var cand := _clamp(out)
			if blocked(cand):
				continue
			var d := cand.distance_to(q) * (0.9 if cand.y > q.y else 1.0)   # a nudge toward standing in front
			if d < best_d:
				best_d = d
				best = cand
	if best_d < INF:
		return best
	for r in range(4, 400, 4):   # boxed in by two props: spiral out
		for dir: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2(1, 1), Vector2(-1, 1)]:
			var cand := _clamp(q + dir * float(r))
			if not blocked(cand):
				return cand
	return q


## Waypoints from a to b (b first moved onto free floor), ending at b; a straight line when nothing is in the way.
## If no way round exists (or a itself stands in a prop) the straight line is returned, so nobody is ever stuck.
func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var goal := free_point(b)
	if blocks.is_empty() or clear(a, goal):
		return PackedVector2Array([goal])
	if blocked(a):   # standing in a prop (an old save, a shove): step out first
		var out_of := free_point(a)
		var rest := route(out_of, goal) if not blocked(out_of) else PackedVector2Array([goal])
		rest.insert(0, out_of)
		return rest
	var n := _nodes.size()
	var start := n
	var end := n + 1
	var dist := PackedFloat32Array()
	dist.resize(n + 2)
	dist.fill(INF)
	var prev := PackedInt32Array()
	prev.resize(n + 2)
	prev.fill(-1)
	var done := PackedByteArray()
	done.resize(n + 2)
	var pos := _nodes.duplicate()
	pos.append(a)
	pos.append(goal)
	var to_goal := PackedByteArray()   # which corners see the goal
	to_goal.resize(n)
	for i in n:
		to_goal[i] = 1 if clear(_nodes[i], goal) else 0
	dist[start] = 0.0
	for _i in n + 2:
		var u := -1
		var best := INF
		for v in n + 2:
			if done[v] == 0 and dist[v] < best:
				best = dist[v]
				u = v
		if u == -1 or u == end:
			break
		done[u] = 1
		var nbrs := PackedInt32Array()
		if u == start:
			for j in n:
				if clear(a, _nodes[j]):
					nbrs.append(j)
		else:
			nbrs = _links[u]
			if to_goal[u] == 1:
				nbrs = nbrs.duplicate()
				nbrs.append(end)
		for v in nbrs:
			var d := dist[u] + pos[u].distance_to(pos[v])
			if d < dist[v]:
				dist[v] = d
				prev[v] = u
	if prev[end] == -1:
		return PackedVector2Array([goal])
	var out := PackedVector2Array()
	var at := end
	while at != start and at != -1:
		out.append(pos[at])
		at = prev[at]
	out.reverse()
	return out


## Keyboard steps: the whole step if it is free, else the part along x or y that is (sliding along a prop's edge).
func slide(from: Vector2, to: Vector2) -> Vector2:
	var t := _clamp(to)
	if not blocked(t):
		return t
	var tx := _clamp(Vector2(to.x, from.y))
	if not blocked(tx):
		return tx
	var ty := _clamp(Vector2(from.x, to.y))
	if not blocked(ty):
		return ty
	return from


## Total walking length of a route from a (for tests and for choosing the nearer side of someone).
static func length_of(a: Vector2, path: PackedVector2Array) -> float:
	var total := 0.0
	var p := a
	for q in path:
		total += p.distance_to(q)
		p = q
	return total
