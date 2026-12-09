class_name WorldActor
extends Node2D
## Someone standing on an overworld map. Origin = feet (y-sorted with props and the player).
##   kind "npc":    townsperson or quest giver (data from maps.json "npcs").
##   kind "roamer": visible enemy that wanders near home and chases the player; touching it starts a battle.
##   kind "spot":   the next story battle, waiting where it happens (data from CharacterData.active_spots).
## Humanoid enemies (those with a paper-doll appearance) walk as TopDolls; creatures reuse the battle FighterSprite.

const CREATURE_SCALE := 0.52

var kind := "npc"
var data: Dictionary = {}
var tile := Vector2i.ZERO
var speaker := ""
var display_name := ""
var enemy_id := ""
var level := 1
## "", "!" (new quest), "?" (quest to continue) or "fight" (story battle).
var marker := "":
	set(v):
		marker = v
		if _marker_node != null:
			_marker_node.kind = v
			_marker_node.visible = v != ""
			_marker_node.queue_redraw()
var body: Node2D
var key := ""

# Roamer state.
var home := Vector2.ZERO
var radius := 2.0
var target := Vector2.ZERO
var wait := 0.0
var chasing := false

var _marker_node: Marker
var _marker_y := -78.0
var _t := 0.0
var _chatter_i := 0


static func make_npc(entry: Dictionary, tile_size: int) -> WorldActor:
	var a := WorldActor.new()
	a.kind = "npc"
	a.data = entry
	a.speaker = entry.get("speaker", "")
	a.display_name = entry.get("name", "")
	if a.speaker != "":
		a.display_name = GameDB.get_db().get_speaker(a.speaker).get("name", a.speaker)
	var at: Array = entry.get("at", [0, 0])
	a.tile = Vector2i(int(at[0]), int(at[1]))
	a.position = feet(a.tile, tile_size)
	var doll := TopDoll.new(entry.get("look", {}))
	doll.facing = entry.get("facing", "down")
	a.body = doll
	a.add_child(doll)
	a._add_marker()
	return a


static func make_enemy(p_kind: String, p_enemy_id: String, p_level: int, at: Array, tile_size: int) -> WorldActor:
	var a := WorldActor.new()
	a.kind = p_kind
	a.enemy_id = p_enemy_id
	a.level = p_level
	a.tile = Vector2i(int(at[0]), int(at[1]))
	a.position = feet(a.tile, tile_size)
	a.home = a.position
	a.target = a.position
	var def := GameDB.get_db().get_enemy(p_enemy_id)
	a.display_name = def.get("name", p_enemy_id)
	var look: Dictionary = def.get("appearance", {})
	if not look.is_empty():
		var doll := TopDoll.new(look)
		doll.facing = "down"
		if def.get("boss", false):
			doll.scale = Vector2(1.25, 1.25)
		a.body = doll
		a._marker_y = -78.0 * (1.25 if def.get("boss", false) else 1.0)
	else:
		var fs := FighterSprite.new()
		fs.body_color = Color(def.get("color", "#999999"))
		fs.shape = def.get("shape", "humanoid")
		fs.is_boss = def.get("boss", false)
		fs.scale = Vector2(-CREATURE_SCALE, CREATURE_SCALE)
		a.body = fs
		a._marker_y = -(150.0 if fs.is_boss else 112.0) * CREATURE_SCALE - 12.0
	a.add_child(a.body)
	a._add_marker()
	return a


## Pixel position of the feet for a character standing on a tile.
static func feet(t: Vector2i, tile_size: int) -> Vector2:
	return Vector2((t.x + 0.5) * tile_size, (t.y + 0.62) * tile_size)


func _add_marker() -> void:
	_marker_node = Marker.new()
	_marker_node.position = Vector2(0, _marker_y)
	_marker_node.z_index = 3
	_marker_node.visible = false
	add_child(_marker_node)


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	if _marker_node != null and _marker_node.visible:
		_marker_node.position.y = _marker_y + sin(_t * 3.2) * 3.0
	if kind == "spot":
		queue_redraw()


## Next line of idle chatter (cycles).
func next_chatter() -> String:
	var lines: Array = data.get("chatter", [])
	if lines.is_empty():
		return "..."
	var s: String = lines[_chatter_i % lines.size()]
	_chatter_i += 1
	return s


## Turns a TopDoll to look at a point; creatures flip to face it.
func face_towards(p: Vector2) -> void:
	var d := p - position
	if body is TopDoll:
		(body as TopDoll).facing = (("right" if d.x > 0 else "left") if absf(d.x) > absf(d.y) else ("down" if d.y > 0 else "up"))
	elif body is FighterSprite and absf(d.x) > 4:
		body.scale.x = CREATURE_SCALE * (1.0 if d.x > 0 else -1.0)


func set_walking(on: bool, dir: Vector2) -> void:
	if body is TopDoll:
		var doll := body as TopDoll
		doll.moving = on
		if on and dir.length() > 0.01:
			doll.facing = (("right" if dir.x > 0 else "left") if absf(dir.x) > absf(dir.y) else ("down" if dir.y > 0 else "up"))
	elif body is FighterSprite:
		if on and absf(dir.x) > 0.01:
			body.scale.x = CREATURE_SCALE * (1.0 if dir.x > 0 else -1.0)
		body.position.y = -absf(sin(_t * 9.0)) * 3.0 if on else 0.0


func _draw() -> void:
	if kind == "spot":
		# A red ink ring on the ground: the fight happens here.
		var pulse := 0.5 + 0.5 * sin(_t * 2.4)
		draw_set_transform(Vector2(0, -2), 0, Vector2(1, 0.42))
		draw_circle(Vector2.ZERO, 34, Color(0.64, 0.19, 0.12, 0.10 + 0.08 * pulse))
		draw_arc(Vector2.ZERO, 34, 0, TAU, 40, Color(0.55, 0.16, 0.1, 0.75), 2.5, true)
		draw_arc(Vector2.ZERO, 40 + pulse * 4, 0, TAU, 40, Color(0.55, 0.16, 0.1, 0.35 * (1.0 - pulse)), 2.0, true)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


## Floating "!" / "?" / crossed swords above an actor's head.
class Marker:
	extends Node2D
	var kind := ""

	func _draw() -> void:
		var ink := Color("#2a1f15")
		match kind:
			"!", "?":
				var col := Color("#e7c56f") if kind == "!" else Color("#cfd6dc")
				draw_circle(Vector2(0, -12), 15, ink)
				draw_circle(Vector2(0, -12), 13, col)
				draw_circle(Vector2(0, -12), 13, Color(1, 1, 1, 0.18))
				var f := UiKit.font("title")
				var s := f.get_string_size(kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
				draw_string(f, Vector2(-s.x / 2.0, -3), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)
			"fight":
				draw_circle(Vector2(0, -12), 16, ink)
				draw_circle(Vector2(0, -12), 14, Color("#a3301f"))
				for sgn in [-1.0, 1.0]:
					var a := Vector2(-8 * sgn, -20)
					var b := Vector2(8 * sgn, -4)
					draw_line(a, b, Color("#f6ead0"), 3.0, true)
					draw_line(b + Vector2(-4 * sgn, 1), b + Vector2(1 * sgn, -5), Color("#e7c56f"), 3.0, true)
