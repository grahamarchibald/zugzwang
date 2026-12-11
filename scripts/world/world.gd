extends Node2D
## The overworld: a 3/4 top-down map. Walk with WASD / arrow keys or click to move; E (or Space / Enter) talks to
## people, reads signs and starts the story battle at a marked spot. Roaming foes chase you; touching one starts a
## battle. Story steps play in a StoryPanel over the map; battles switch to the battle scene and come back here.
## The Journal (J) holds the quest log, character, talents, equipment and abilities.

const SPEED := 190.0
## Feet hitbox: half width, and height above the feet point.
const FOOT_W := 11.0
const FOOT_H := 9.0
const INTERACT_RANGE := 1.75   # tiles
const ROAM_SPEED := 52.0
const CHASE_SPEED := 118.0
const CHASE_RANGE := 3.4       # tiles
const GRACE_SECONDS := 3.0

var c: CharacterData
var db: GameDB
var map: Dictionary = {}
var map_id := ""
var T := 48
var w := 0
var h := 0

var ground: MapGround
var sorted: Node2D
var player: TopDoll
var camera: Camera2D
var hud: WorldHud

var _ui: CanvasLayer
var _fade: ColorRect
var _solid := PackedByteArray()   # 0 free, 1 blocked, 2 locked exit
var _astar := AStarGrid2D.new()
var _props: Array = []
var _actors: Array = []           # npcs and battle spots
var _roamers: Dictionary = {}     # key -> WorldActor
var _path: Array = []
var _pending_target: Node2D = null
var _busy := false
var _grace := 0.0
var _exit_armed := false
var _bump_cd := 0.0
var _journal: Control
var _menu: Control
var _sheet: Control
var _mapview: Control
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	c = Game.character
	if c == null:
		Game.goto_menu()
		return
	db = GameDB.get_db()
	T = db.tile_size
	_rng.randomize()
	map_id = c.map_id
	if map_id == "" or not db.maps.has(map_id):
		map_id = "millbrook"
		c.map_pos = Vector2.ZERO
	c.map_id = map_id
	map = db.get_map(map_id)
	var rows: Array = map["rows"]
	h = rows.size()
	w = String(rows[0]).length()

	ground = MapGround.new()
	ground.setup(rows, T, map.get("zone", "") == "dustreach")
	add_child(ground)
	sorted = Node2D.new()
	sorted.y_sort_enabled = true
	add_child(sorted)
	_build_props()
	_build_exit_tags()

	player = TopDoll.new(c.doll_appearance())
	var spawn: Array = map.get("spawn", [1, 1])
	player.position = WorldActor.feet(Vector2i(int(spawn[0]), int(spawn[1])), T) if c.map_pos == Vector2.ZERO else c.map_pos * T
	sorted.add_child(player)
	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = w * T
	camera.limit_bottom = h * T
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.offset = Vector2(0, -24)
	player.add_child(camera)
	_apply_zoom()
	get_viewport().size_changed.connect(_apply_zoom)

	if map.get("dark", false):
		var cm := CanvasModulate.new()
		cm.color = Color("#4b4556")
		add_child(cm)
		_add_light(player, Vector2(0, -26), 1.0, 4.6, Color("#ffd9a0"))

	_rebuild_actors()
	_sync_roamers()
	_build_ui()
	_exit_armed = _exit_at(_tile_of(player.position)).is_empty()
	if Game.grace:
		_grace = GRACE_SECONDS
		Game.grace = false
	if Game.arrived:
		Game.arrived = false
		var zone := _zone_name()
		hud.show_banner(map.get("name", map_id), zone)
	_check_auto_story.call_deferred()


func _zone_name() -> String:
	for chapter in db.story.get("chapters", []):
		for zone in chapter.get("zones", []):
			if zone.get("id", "") == map.get("zone", ""):
				return zone.get("name", "")
	return ""


# --------------------------------------------------------------------------- building

func _build_props() -> void:
	# Trees, cypresses and bushes come from the ground rows; everything else from the map's prop list.
	var auto := {"T": "tree", "Y": "cypress", "B": "bush"}
	for y in h:
		for x in w:
			var ch := ground.at(x, y)
			if auto.has(ch):
				_add_prop({"kind": auto[ch], "at": [x, y]})
	for p in map.get("props", []):
		_add_prop(p)


func _add_prop(p: Dictionary) -> void:
	var prop := Prop.new(p["kind"], p, T)
	var at: Array = p.get("at", [0, 0])
	prop.position = Vector2((int(at[0]) + prop.fw * 0.5) * T, (int(at[1]) + prop.fh) * T - 3)
	sorted.add_child(prop)
	_props.append(prop)
	if map.get("dark", false) and prop.kind in ["candles", "lantern", "campfire"]:
		_add_light(prop, Vector2(0, -30), 0.9, 2.6, Color("#ffcf8a"))


func _add_light(parent: Node2D, offset: Vector2, energy: float, scale_k: float, col: Color) -> void:
	var tex := GradientTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.55))
	tex.gradient = g
	var light := PointLight2D.new()
	light.texture = tex
	light.texture_scale = scale_k
	light.energy = energy
	light.color = col
	light.position = offset
	parent.add_child(light)


func _build_exit_tags() -> void:
	for e in map.get("exits", []):
		var tag := ExitTag.new()
		tag.text = "→ " + String(e.get("label", e["to"]))
		tag.locked = not _exit_open(e)
		var at: Array = e["at"]
		var ew := int(e.get("w", 1))
		var eh := int(e.get("h", 1))
		var center := Vector2((int(at[0]) + ew * 0.5) * T, (int(at[1]) + eh * 0.5) * T)
		# Pull the label inwards from the map edge so it is readable.
		var inward := Vector2.ZERO
		if int(at[0]) == 0:
			inward.x = 1
		elif int(at[0]) + ew >= w:
			inward.x = -1
		if int(at[1]) == 0:
			inward.y = 1
		elif int(at[1]) + eh >= h:
			inward.y = -1
		# Exits inside the map (stairs, doors) get their label just below.
		tag.position = center + (inward * T * 1.4 if inward != Vector2.ZERO else Vector2(0, T * 1.25))
		tag.z_index = 4
		add_child(tag)


## NPCs present at this point in the story, and the battle spots of current quest steps.
func _rebuild_actors() -> void:
	for a in _actors:
		a.queue_free()
	_actors.clear()
	for entry in map.get("npcs", []):
		if c.npc_present(entry):
			var a := WorldActor.make_npc(entry, T)
			sorted.add_child(a)
			_actors.append(a)
	for spot in c.active_spots(map_id):
		var a := WorldActor.make_enemy("spot", spot["enemy"], int(spot["level"]), spot["at"], T)
		a.data = spot
		a.marker = "fight"
		a.face_towards(a.position + Vector2(-1, 1))
		sorted.add_child(a)
		_actors.append(a)
	_update_markers()
	_rebuild_solid()


func _update_markers() -> void:
	for a in _actors:
		if a.kind == "npc" and a.speaker != "":
			a.marker = c.npc_quest(a.speaker).get("marker", "")


## Roamers present given story progress, minus those beaten since arriving on this map.
func _sync_roamers() -> void:
	var list: Array = map.get("roamers", [])
	for i in list.size():
		var r: Dictionary = list[i]
		var key := "%s#%d" % [map_id, i]
		var present := not Game.defeated_roamers.has(key)
		for q in r.get("requires", []):
			if not c.quests_done.has(q):
				present = false
		if present and not _roamers.has(key):
			var a := WorldActor.make_enemy("roamer", r["enemy"], int(r.get("level", 1)), r["at"], T)
			a.key = key
			a.data = r
			a.radius = float(r.get("radius", 2))
			a.wait = _rng.randf_range(0.2, 2.0)
			sorted.add_child(a)
			_roamers[key] = a
		elif not present and _roamers.has(key):
			_roamers[key].queue_free()
			_roamers.erase(key)


func _rebuild_solid() -> void:
	_solid = MapGround.static_solid(map)
	for a in _actors:
		_set_solid(a.tile.x, a.tile.y, 1)
	for e in map.get("exits", []):
		if not _exit_open(e):
			var at: Array = e["at"]
			for y in range(int(at[1]), int(at[1]) + int(e.get("h", 1))):
				for x in range(int(at[0]), int(at[0]) + int(e.get("w", 1))):
					_set_solid(x, y, 2)
	_astar.region = Rect2i(0, 0, w, h)
	_astar.cell_size = Vector2(T, T)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	_astar.fill_solid_region(_astar.region, false)
	for y in h:
		for x in w:
			if _solid[y * w + x] != 0:
				_astar.set_point_solid(Vector2i(x, y), true)


func _set_solid(x: int, y: int, v: int) -> void:
	if x >= 0 and y >= 0 and x < w and y < h:
		_solid[y * w + x] = v


func _cell(t: Vector2i) -> int:
	if t.x < 0 or t.y < 0 or t.x >= w or t.y >= h:
		return 1
	return _solid[t.y * w + t.x]


func _tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / T), floori(p.y / T))


func _build_ui() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	hud = WorldHud.new()
	hud_layer.add_child(hud)
	hud.journal_pressed.connect(_toggle_journal)
	hud.menu_pressed.connect(_toggle_menu)
	hud.character_pressed.connect(_toggle_sheet)
	hud.map_pressed.connect(_toggle_map)
	_ui = CanvasLayer.new()
	_ui.layer = 10
	add_child(_ui)
	var top := CanvasLayer.new()
	top.layer = 20
	add_child(top)
	top.add_child(UiKit.paper_overlay())
	_fade = ColorRect.new()
	_fade.color = Color("#1e150d")
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_fade)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.45)


# --------------------------------------------------------------------------- exits

func _exit_open(e: Dictionary) -> bool:
	for q in e.get("requires", []):
		if not c.quests_done.has(q):
			return false
	return true


func _exit_at(t: Vector2i) -> Dictionary:
	for e in map.get("exits", []):
		var at: Array = e["at"]
		if Rect2i(int(at[0]), int(at[1]), int(e.get("w", 1)), int(e.get("h", 1))).has_point(t):
			return e
	return {}


func _travel(e: Dictionary) -> void:
	_busy = true
	player.moving = false
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.3)
	tw.tween_callback(Game.travel.bind(String(e["to"]), e.get("arrive", [])))


# --------------------------------------------------------------------------- per-frame

func _process(delta: float) -> void:
	if player == null:
		return
	_bump_cd = maxf(0.0, _bump_cd - delta)
	if _grace > 0.0:
		_grace -= delta
		player.modulate.a = 0.45 + 0.45 * absf(sin(_grace * 9.0)) if _grace > 0.0 else 1.0
	if _busy:
		player.moving = false
		for r in _roamers.values():
			r.set_walking(false, Vector2.ZERO)
		hud.set_prompt("")
		return
	_move_player(delta)
	# Keep the character's position current so any save (Journal, menu) records it. Once a travel has switched
	# the character to another map, this map stops writing.
	if c.map_id == map_id:
		c.map_pos = player.position / float(T)
	_update_roamers(delta)
	var t := _best_target()
	hud.set_prompt(_prompt_for(t) if t != null else "")


func _input_dir() -> Vector2:
	var d := Vector2.ZERO
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		d.x -= 1
	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		d.x += 1
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W):
		d.y -= 1
	if Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S):
		d.y += 1
	return d.normalized()


func _move_player(delta: float) -> void:
	var dir := _input_dir()
	var moved := Vector2.ZERO
	if dir != Vector2.ZERO:
		_path.clear()
		_pending_target = null
		var before := player.position
		var step := dir * SPEED * delta
		var nx := player.position + Vector2(step.x, 0)
		if not _blocked(nx):
			player.position = nx
		var ny := player.position + Vector2(0, step.y)
		if not _blocked(ny):
			player.position = ny
		moved = player.position - before
		_face(dir)
	elif not _path.is_empty():
		var target: Vector2 = _path[0]
		var d := target - player.position
		var step_len := SPEED * delta
		if d.length() <= step_len:
			player.position = target
			_path.pop_front()
			if _path.is_empty():
				_arrived()
		else:
			player.position += d.normalized() * step_len
		moved = d
		_face(d)
	player.moving = moved.length() > 0.01
	if player.moving:
		_check_exit()


func _face(d: Vector2) -> void:
	if d.length() < 0.01:
		return
	player.facing = (("right" if d.x > 0 else "left") if absf(d.x) > absf(d.y) else ("down" if d.y > 0 else "up"))


func _blocked(p: Vector2) -> bool:
	for corner in [Vector2(-FOOT_W, -FOOT_H), Vector2(FOOT_W, -FOOT_H), Vector2(-FOOT_W, 0), Vector2(FOOT_W, 0)]:
		var t := _tile_of(p + corner)
		var v := _cell(t)
		if v == 2:
			_bump_locked(t)
		if v != 0:
			return true
	return false


func _bump_locked(t: Vector2i) -> void:
	if _bump_cd > 0.0:
		return
	_bump_cd = 3.0
	var e := _exit_at(t)
	hud.toast(String(e.get("locked", "The way is closed for now.")))


func _check_exit() -> void:
	var e := _exit_at(_tile_of(player.position))
	if e.is_empty():
		_exit_armed = true
	elif _exit_armed and _exit_open(e):
		_travel(e)


# --------------------------------------------------------------------------- roamers

func _update_roamers(delta: float) -> void:
	for r: WorldActor in _roamers.values():
		var to_player := player.position - r.position
		var dist := to_player.length()
		if _grace <= 0.0 and dist < 30.0:
			_start_battle(r.enemy_id, r.level, "", map.get("scene", "meadow"), r.key)
			return
		var leash := (r.radius + 2.5) * T
		r.chasing = _grace <= 0.0 and dist < CHASE_RANGE * T and r.position.distance_to(r.home) < leash
		var goal: Vector2
		var speed := ROAM_SPEED
		if r.chasing:
			goal = player.position
			speed = CHASE_SPEED
		else:
			if r.wait > 0.0:
				r.wait -= delta
				r.set_walking(false, Vector2.ZERO)
				continue
			goal = r.target
			if r.position.distance_to(goal) < 4.0:
				r.wait = _rng.randf_range(1.0, 3.2)
				r.target = _roam_target(r)
				r.set_walking(false, Vector2.ZERO)
				continue
		var d := (goal - r.position).normalized() * speed * delta
		var moved := false
		if _cell(_tile_of(r.position + Vector2(d.x, 0))) == 0:
			r.position.x += d.x
			moved = true
		if _cell(_tile_of(r.position + Vector2(0, d.y))) == 0:
			r.position.y += d.y
			moved = true
		if not moved and not r.chasing:
			r.target = r.home
		r.set_walking(moved, d)


func _roam_target(r: WorldActor) -> Vector2:
	for attempt in 6:
		var p := r.home + Vector2(_rng.randf_range(-r.radius, r.radius), _rng.randf_range(-r.radius, r.radius)) * T
		if _cell(_tile_of(p)) == 0:
			return p
	return r.home


# --------------------------------------------------------------------------- interaction

func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo:
		match ke.keycode:
			KEY_J:
				if _menu == null and not _story_open():
					_toggle_journal()
					get_viewport().set_input_as_handled()
				return
			KEY_T:
				if _menu == null and _journal == null and _mapview == null and not _story_open():
					_toggle_sheet()
					get_viewport().set_input_as_handled()
				return
			KEY_M:
				if _menu == null and _journal == null and _sheet == null and not _story_open():
					_toggle_map()
					get_viewport().set_input_as_handled()
				return
			KEY_ESCAPE:
				if _journal != null:
					_toggle_journal()
				elif not _story_open():
					_toggle_menu()
				get_viewport().set_input_as_handled()
				return
			KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				if not _busy:
					var t := _best_target()
					if t != null:
						_interact(t)
						get_viewport().set_input_as_handled()
				return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and not _busy:
		Game.map_zoom = clampf(Game.map_zoom + (0.08 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -0.08), ZOOM_MIN, ZOOM_MAX)
		_apply_zoom()
		get_viewport().set_input_as_handled()
		return
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not _busy:
		_click_to(get_global_mouse_position())
		get_viewport().set_input_as_handled()


const ZOOM_MIN := 0.6
const ZOOM_MAX := 1.2


## Applies Game.map_zoom, but never zooms out past the map's edges.
func _apply_zoom() -> void:
	if camera == null:
		return
	var view := get_viewport_rect().size
	var fit := maxf(view.x / float(camera.limit_right), view.y / float(camera.limit_bottom))
	var z := maxf(Game.map_zoom, fit)
	camera.zoom = Vector2(z, z)


func _story_open() -> bool:
	for ch in _ui.get_children():
		if ch is StoryPanel and not ch.is_queued_for_deletion():
			return true
	return false


## Things you can interact with: NPCs, battle spots, signs.
func _targets() -> Array:
	var out: Array = _actors.duplicate()
	for p in _props:
		if p.kind == "sign":
			out.append(p)
	return out


func _target_tile(t: Node2D) -> Vector2i:
	if t is WorldActor:
		return t.tile
	var at: Array = t.data.get("at", [0, 0])
	return Vector2i(int(at[0]), int(at[1]))


func _best_target() -> Node2D:
	var best: Node2D = null
	var best_score := INF
	var facing_v: Vector2 = {"down": Vector2.DOWN, "up": Vector2.UP, "left": Vector2.LEFT, "right": Vector2.RIGHT}[player.facing]
	for t in _targets():
		if not is_instance_valid(t):
			continue
		var tc := (Vector2(_target_tile(t)) + Vector2(0.5, 0.5)) * T
		var d := tc - (player.position + Vector2(0, -T * 0.12))
		var dist := d.length() / T
		if dist > INTERACT_RANGE:
			continue
		var score := dist - 0.4 * facing_v.dot(d.normalized())
		if score < best_score:
			best_score = score
			best = t
	return best


func _prompt_for(t: Node2D) -> String:
	if t is WorldActor:
		var a := t as WorldActor
		if a.kind == "spot":
			return "E  ·  Confront %s" % a.display_name
		return "E  ·  Talk to %s" % a.display_name
	return "E  ·  Read the sign"


func _interact(t: Node2D) -> void:
	_path.clear()
	_pending_target = null
	if t is WorldActor:
		var a := t as WorldActor
		_face(a.position - player.position)
		if a.kind == "spot":
			_open_story(String(a.data["quest"]), "@spot")
			return
		a.face_towards(player.position)
		if a.speaker != "":
			var q := c.npc_quest(a.speaker)
			if not q.is_empty():
				_open_story(String(q["quest"]), a.speaker)
				return
		var panel := _new_panel()
		panel.chatter(a.display_name, a.speaker, Color("#8a6a4a"), a.next_chatter())
		return
	hud.toast(String(t.data.get("text", "")))


func _click_to(wp: Vector2) -> void:
	var goal := _tile_of(wp)
	var target: Node2D = null
	for t in _targets():
		if is_instance_valid(t) and _target_tile(t) == goal:
			target = t
	if target == null:
		for t in _targets():
			# Clicking on the upper body of an NPC counts too.
			if is_instance_valid(t) and t is WorldActor and _target_tile(t) == goal + Vector2i(0, 1):
				target = t
				goal = _target_tile(t)
	var from := _tile_of(player.position)
	if target != null:
		var tc := (Vector2(goal) + Vector2(0.5, 0.5)) * T
		if tc.distance_to(player.position) / T <= INTERACT_RANGE:
			_interact(target)
			return
		var best: Array = []
		for n in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var nt: Vector2i = goal + n
			if _cell(nt) != 0:
				continue
			var p := _astar.get_id_path(from, nt)
			if not p.is_empty() and (best.is_empty() or p.size() < best.size()):
				best = p
		if best.is_empty():
			return
		_set_path(best)
		_pending_target = target
		return
	if _cell(goal) == 2:
		_bump_locked(goal)
		return
	if _cell(goal) != 0 or _cell(from) != 0:
		return
	_set_path(_astar.get_id_path(from, goal))
	_pending_target = null


func _set_path(ids: Array) -> void:
	_path.clear()
	for i in ids.size():
		if i == 0 and ids.size() > 1:
			continue
		_path.append(WorldActor.feet(ids[i], T))


func _arrived() -> void:
	if _pending_target != null and is_instance_valid(_pending_target):
		var t := _pending_target
		_pending_target = null
		_interact(t)


# --------------------------------------------------------------------------- story & battles

func _new_panel() -> StoryPanel:
	_busy = true
	player.moving = false
	var sp := StoryPanel.new()
	sp.closed.connect(_on_story_closed)
	sp.battle_requested.connect(_on_battle_requested)
	_ui.add_child(sp)
	return sp


func _open_story(qid: String, source: String) -> void:
	_new_panel().play(qid, source)


func _check_auto_story() -> void:
	var q := c.pending_auto_quest()
	if q != "":
		_open_story(q, "auto")


func _on_story_closed() -> void:
	_busy = false
	_rebuild_actors()
	_sync_roamers()
	for tag in get_children():
		if tag is ExitTag:
			tag.queue_free()
	_build_exit_tags()
	player.set_appearance(c.doll_appearance())
	hud.refresh()


func _on_battle_requested(enemy_id: String, level: int, quest_id: String, scene: String) -> void:
	_start_battle(enemy_id, level, quest_id, scene if scene != "" else String(map.get("scene", "meadow")), "")


func _store_position() -> void:
	c.map_id = map_id
	c.map_pos = player.position / float(T)


func _start_battle(enemy_id: String, level: int, quest_id: String, scene: String, roamer_key: String) -> void:
	_busy = true
	player.moving = false
	_store_position()
	Game.save()
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	tw.tween_callback(Game.start_battle.bind(enemy_id, level, quest_id, scene, roamer_key))


# --------------------------------------------------------------------------- journal & menu

func _toggle_journal() -> void:
	if _journal != null:
		_journal.queue_free()
		_journal = null
		_busy = false
		player.set_appearance(c.doll_appearance())
		hud.refresh()
		return
	if _busy:
		return
	if _menu != null:
		_toggle_menu()
	_busy = true
	_journal = Journal.new()
	_journal.closed.connect(_toggle_journal)
	_ui.add_child(_journal)


## Character & Talents (T).
func _toggle_sheet() -> void:
	if _sheet != null:
		_sheet.queue_free()
		_sheet = null
		_busy = false
		Game.save()
		player.set_appearance(c.doll_appearance())
		hud.refresh()
		return
	if _busy:
		return
	_busy = true
	_sheet = CharacterSheet.new(c, true)
	_sheet.closed.connect(_toggle_sheet)
	_sheet.changed.connect(hud.refresh)
	_ui.add_child(_sheet)


## Area and region map (M).
func _toggle_map() -> void:
	if _mapview != null:
		_mapview.queue_free()
		_mapview = null
		_busy = false
		return
	if _busy:
		return
	_busy = true
	var pins: Array = []
	for a in _actors + _roamers.values():
		if is_instance_valid(a):
			pins.append({"kind": a.kind, "name": a.display_name, "marker": a.marker, "pos": a.position / T})
	var exits: Array = []
	for e in map.get("exits", []):
		exits.append({"at": e["at"], "w": int(e.get("w", 1)), "h": int(e.get("h", 1)), "to": e["to"],
			"label": e.get("label", ""), "open": _exit_open(e)})
	_mapview = WorldMapView.new(c, map_id, player.position / T, pins, exits)
	_mapview.closed.connect(_toggle_map)
	_ui.add_child(_mapview)


func _toggle_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null
		_busy = false
		return
	if _busy:
		return
	_busy = true
	_menu = ColorRect.new()
	(_menu as ColorRect).color = Color(0.1, 0.07, 0.04, 0.5)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.theme = UiKit.make_theme()
	_ui.add_child(_menu)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var p := UiKit.framed_panel(24)
	center.add_child(p)
	var v := UiKit.vbox(10)
	p.add_child(v)
	var title := UiKit.label("Paused", 34, UiKit.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(UiKit.label("%s  ·  %s" % [c.char_name, map.get("name", "")], 15, UiKit.MUTED))
	v.add_child(UiKit.button("Resume", _toggle_menu, 260))
	v.add_child(UiKit.button("Journal", func(): _toggle_menu(); _toggle_journal(), 260))
	v.add_child(UiKit.button("Save & Main Menu", _save_and_quit, 260))
	v.add_child(UiKit.wrap_label("WASD / arrows or click to move · E to talk · J journal", 13))


func _save_and_quit() -> void:
	_store_position()
	Game.save()
	_busy = true
	Game.goto_menu()


## A little parchment label at a map exit ("→ Millbrook"), with a padlock while the way is closed.
class ExitTag:
	extends Node2D
	var text := ""
	var locked := false

	func _draw() -> void:
		var f := UiKit.font("title")
		var s := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		var pad := Vector2(10, 5)
		var lock_w := 16.0 if locked else 0.0
		var r := Rect2(Vector2(-s.x / 2.0 - pad.x - lock_w / 2.0, -s.y / 2.0 - pad.y), s + pad * 2 + Vector2(lock_w, 0))
		draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.22))
		draw_rect(r, Color("#efe2c2"))
		draw_rect(r, Color("#5a4530"), false, 1.5)
		var col := Color("#6e5a42") if locked else Color("#9c3f1c")
		draw_string(f, Vector2(r.position.x + pad.x, r.position.y + pad.y + s.y * 0.78), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
		if locked:
			var lc := Vector2(r.end.x - pad.x - 6, r.position.y + r.size.y / 2.0 + 2)
			draw_arc(lc + Vector2(0, -5), 4, PI, TAU, 10, Color("#2e2318"), 1.8, true)
			draw_rect(Rect2(lc + Vector2(-6, -5), Vector2(12, 9)), Color("#6e5a42"))
