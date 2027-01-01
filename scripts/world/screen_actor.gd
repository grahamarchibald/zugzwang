class_name ScreenActor
extends Node2D
## Someone standing in a side-on screen: their battle figure (ArtFigure), a name label under their feet and a marker
## over their head: "!" a new quest, "?" a quest to continue, "fight" a story battle waiting here.
##
## Origin = feet, in canvas pixels of the screen painting. Characters further back (smaller y) are drawn a little
## smaller (see depth_scale()). kind: "player", "npc", "foe" (a roaming foe) or "spot" (a story battle).

const NEAR_Y := 790.0
const FAR_Y := 640.0
const NEAR_SCALE := 1.32
const FAR_SCALE := 1.08

var kind := "npc"
var display_name := ""
## Story speaker id for NPCs ("" for bystanders and foes).
var speaker := ""
## The entry this actor came from (maps.json NPC/foe, or an active_spots() record).
var data: Dictionary = {}
var marker := "":
	set(v):
		marker = v
		queue_redraw()
## True when this roaming foe counts toward an unfinished active-quest goal on this map (shows a gilt "!" beside name).
var quest_foe := false:
	set(v):
		if quest_foe != v:
			quest_foe = v
			queue_redraw()
var hovered := false:
	set(v):
		if hovered != v:
			hovered = v
			queue_redraw()
var name_color := Color("#f6ead0")
## Small second line under the name ("Level 3", "Story").
var sub_text := ""
## 0.57: where this figure's name plate is moved so it doesn't sit on a neighbour's (World._spread_plates).
var plate_shift := Vector2.ZERO:
	set(v):
		if v.distance_to(plate_shift) > 0.05:
			plate_shift = v
			queue_redraw()
## How strongly the name is drawn (the hero's fades while it would cover someone's plate).
var name_alpha := 1.0:
	set(v):
		if not is_equal_approx(name_alpha, v):
			name_alpha = v
			queue_redraw()
var figure: ArtFigure
## 1 = facing right, -1 = facing left.
var facing := 1
var speed := 300.0
## Where this actor is walking to (null when standing). Setting it plans a way round the screen's props (0.63,
## Walkable.route) when `ground` is set, so the actor goes round a rope coil rather than through it; the goal itself
## moves onto free floor if it was inside one.
var goal: Variant = null:
	set(v):
		_route = PackedVector2Array()
		if v == null or ground == null:
			goal = v
			return
		_route = ground.route(position, v)
		goal = _route[_route.size() - 1]
## The screen's walkable ground (World sets it per screen; null in battles and tests = straight lines).
static var ground: Walkable = null
## Waypoints left on the way to goal (the last one is goal).
var _route := PackedVector2Array()
## Roaming: home point, how far it wanders, and the pause before its next stroll.
var home := Vector2.ZERO
var wander := 0.0
var _rest := 0.0
## Roaming foes (World._update_aggro): how far they notice the hero, how strongly to show that ring (0-1), seconds of
## chase left (-1 = no leash, 0 = not chasing), and a pause before they look again.
var aggro_range := 0.0
var ring_alpha := 0.0:
	set(v):
		if absf(ring_alpha - v) > 0.01:
			ring_alpha = v
			queue_redraw()
var chasing := 0.0
var cooldown := 0.0
## True after a loss, flight, return or decline while inside range: stays calm until the hero leaves range once.
var calm := false
var _time := 0.0
var _rng := RandomNumberGenerator.new()
## The light of the screen everyone stands in (Scenery.light_tint), set by the World before it places anyone.
static var scene_tint := Color.WHITE
## The current screen's figure scale (maps.json "fig_scale"): the Gemini paintings are framed closer on some screens,
## so their doors, barrels and tables need taller figures.
static var map_scale := 1.0


static func create(p_kind: String, p_name: String, fig: ArtFigure, at: Vector2) -> ScreenActor:
	var a := ScreenActor.new()
	a.kind = p_kind
	a.display_name = p_name
	a.figure = fig
	a.position = at
	a.home = at
	return a


func _ready() -> void:
	_rng.seed = randi()  # from the global generator: random in play, fixed per test
	_rest = _rng.randf_range(0.5, 3.0)
	if figure != null:
		add_child(figure)
		figure.show_behind_parent = true
		figure.modulate = scene_tint
	_apply_scale()


## The figure scale on a screen with figure scale `fig` at canvas row y (depth_scale for any screen).
static func scale_at(y: float, fig: float) -> float:
	return lerpf(FAR_SCALE, NEAR_SCALE, clampf((y - FAR_Y) / (NEAR_Y - FAR_Y), 0.0, 1.0)) * fig


static func depth_scale(y: float) -> float:
	return lerpf(FAR_SCALE, NEAR_SCALE, clampf((y - FAR_Y) / (NEAR_Y - FAR_Y), 0.0, 1.0)) * map_scale


func set_facing(dir: int) -> void:
	if dir != 0:
		facing = signi(dir)
		_apply_scale()


func face_towards(p: Vector2) -> void:
	set_facing(1 if p.x > position.x else -1)


func _apply_scale() -> void:
	if figure != null:
		var s := depth_scale(position.y)
		figure.scale = Vector2(s * facing, s)


## Height of the figure above the feet, in canvas pixels.
func figure_height() -> float:
	if kind == "chest":
		return 48.0 * depth_scale(position.y)
	if figure == null:
		return 120.0
	return figure.height() * absf(figure.scale.y)


## The clickable area around the figure, in the parent's (canvas) coordinates.
func hit_rect() -> Rect2:
	var h := maxf(figure_height(), 90.0)
	var w := maxf(h * 0.55, 80.0)
	return Rect2(position.x - w / 2.0, position.y - h, w, h + 34)


func _process(delta: float) -> void:
	_time += delta
	var from := position
	if goal != null:
		var g: Vector2 = _route[0] if not _route.is_empty() else goal
		var step := speed * delta
		var d := g - position
		if d.length() <= step:
			position = g
			if _route.size() > 1:
				_route.remove_at(0)
			else:
				goal = null
		else:
			position += d.normalized() * step
			if absf(d.x) > 2.0:
				set_facing(1 if d.x > 0 else -1)
		_apply_scale()
	if figure != null:
		# the legs go with the feet: the keyboard sets a goal one step ahead, reached within the same frame (0.73.4)
		figure.walking = goal != null or not position.is_equal_approx(from)
	if kind == "foe" and wander > 0.0 and goal == null and chasing == 0.0:
		_rest -= delta
		if _rest <= 0.0:
			_rest = _rng.randf_range(1.5, 4.5)
			goal = home + Vector2(_rng.randf_range(-wander, wander), _rng.randf_range(-14.0, 14.0))
	if marker != "":
		queue_redraw()


## The name plate's box (name and the line under it), in this actor's own space, before any plate_shift.
func plate_rect() -> Rect2:
	var w := UiKit.font("bold").get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	if sub_text != "":
		w = maxf(w, UiKit.font("body").get_string_size(sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	w += 20.0 if quest_foe else 0.0
	return Rect2(-w / 2.0 - 8.0, 7.0, w + 16.0, 21.0 + (15.0 if sub_text != "" else 0.0))


func _draw() -> void:
	if kind == "chest":
		_draw_chest()
	if ring_alpha > 0.0 and aggro_range > 0.0:   # the foe's notice range, flattened like the floor (depth x3)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.0 / 3.0))
		draw_arc(Vector2.ZERO, aggro_range, 0, TAU, 64, Color(name_color, 0.45 * ring_alpha), 3.0, true)
		draw_circle(Vector2.ZERO, aggro_range, Color(name_color, 0.07 * ring_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := UiKit.font("bold")
	var size := 17
	var w := font.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var y := 22.0 + plate_shift.y
	var qpad := 20.0 if quest_foe else 0.0
	var px := plate_shift.x
	var text_x := px - w / 2.0 + qpad * 0.5
	if kind != "player" or hovered:
		var plate := Rect2(px - (w + qpad) / 2.0 - 8, y - 15, w + qpad + 16, 21 + (15 if sub_text != "" else 0))
		draw_rect(plate, Color(0.06, 0.04, 0.03, 0.62 if hovered else 0.42))
		if hovered:
			draw_rect(plate, Color(UiKit.GOLD, 0.8), false, 1.5)
	if quest_foe:
		UiKit.draw_quest_foe_mark(self, Vector2(px - (w + qpad) / 2.0 + 7.0, y - 5.5), 8.5)
	var ink := name_color.lightened(0.2) if hovered else name_color
	draw_string_outline(font, Vector2(text_x, y), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.08, 0.05, 0.03, 0.9 * name_alpha))
	draw_string(font, Vector2(text_x, y), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(ink, ink.a * name_alpha))
	if sub_text != "":
		var f2 := UiKit.font("body")
		var w2 := f2.get_string_size(sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string_outline(f2, Vector2(px - w2 / 2.0, y + 15), sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0.08, 0.05, 0.03, 0.9 * name_alpha))
		draw_string(f2, Vector2(px - w2 / 2.0, y + 15), sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Color("#d8c8a8"), name_alpha))
	if marker == "search":
		_draw_marker(Vector2.ZERO)
	elif marker != "":
		var top := -figure_height() - 26.0 + sin(_time * 3.0) * 4.0
		_draw_marker(Vector2(0, top))


func _draw_marker(p: Vector2) -> void:
	if marker == "search":   # a quest search spot: a soft gold glint on the ground
		var g := Vector2(0, -18)
		var pulse := 0.6 + 0.4 * sin(_time * 4.0)
		draw_circle(g, 22, Color(1.0, 0.85, 0.4, 0.18 * pulse))
		for k in 4:
			var ang := k * PI / 2.0 + _time * 0.8
			draw_line(g, g + Vector2(cos(ang), sin(ang)) * (14 + 6 * pulse), Color("#fff2c0"), 2.0, true)
		draw_circle(g, 4, Color("#fff8e0"))
		return
	if marker == "fight":
		draw_circle(p, 17, Color(0.1, 0.05, 0.03, 0.75))
		draw_arc(p, 17, 0, TAU, 32, Color("#e05a3a"), 2.0, true)
		for s: float in [-1.0, 1.0]:
			draw_line(p + Vector2(-9 * s, 9), p + Vector2(8 * s, -8), Color("#f0e0c0"), 3.0, true)
			draw_line(p + Vector2(-9 * s, 3), p + Vector2(-3 * s, 9), Color("#f0e0c0"), 2.0, true)
		return
	# "!" new quest and "?" ready to hand in are gold; "?-" (a quest still under way) is a grey "?".
	var font := UiKit.font("title")
	var shown := marker.substr(0, 1)
	var col := Color("#9a9a9a") if marker == "?-" else (Color("#ff5a3a") if marker == "!foe" else UiKit.GOLD)
	var sz := 40
	var w := font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string_outline(font, p + Vector2(-w / 2.0, 14), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 8, Color("#2a1f15"))
	draw_string(font, p + Vector2(-w / 2.0, 14), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


## The stash chest (0.65): an iron-banded wooden chest standing on the floor, drawn here (no painting yet).
func _draw_chest() -> void:
	var k := depth_scale(position.y)
	var w := 62.0 * k
	var h := 36.0 * k
	var lid := 15.0 * k
	draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, w * 0.6, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var body := Rect2(-w / 2.0, -h, w, h)
	var ink := Color("#24170d")
	var wood := Color("#7a4e2a").lightened(0.1 if hovered else 0.0)
	draw_rect(body, wood)
	for i in 3:
		var y := -h + h * (0.3 + 0.3 * i)
		draw_line(Vector2(-w / 2.0, y), Vector2(w / 2.0, y), Color("#5a3a1e"), 1.2 * k)
	var lid_pts := PackedVector2Array()
	for i in 13:
		var t := float(i) / 12.0
		lid_pts.append(Vector2(-w / 2.0 + w * t, -h - sin(t * PI) * lid))
	lid_pts.append(Vector2(w / 2.0, -h))
	lid_pts.append(Vector2(-w / 2.0, -h))
	draw_colored_polygon(lid_pts, wood.darkened(0.12))
	draw_polyline(lid_pts, ink, 2.0 * k, true)
	var iron := Color("#8a8f96")
	for x in [-w * 0.32, w * 0.32]:
		draw_rect(Rect2(x - 4 * k, -h - lid * 0.75, 8 * k, h + lid * 0.75), iron)
		draw_rect(Rect2(x - 4 * k, -h - lid * 0.75, 8 * k, h + lid * 0.75), ink, false, 1.2 * k)
	draw_rect(body, ink, false, 2.0 * k)
	draw_rect(Rect2(-7 * k, -h - 4 * k, 14 * k, 16 * k), UiKit.GOLD.darkened(0.15))
	draw_rect(Rect2(-7 * k, -h - 4 * k, 14 * k, 16 * k), ink, false, 1.4 * k)
	draw_circle(Vector2(0, -h + 4 * k), 2.2 * k, ink)
