extends Node2D
## The exploration world: one side-on painted screen at a time (data/maps.json, art/scenes/*.svg), in the manner of
## classic browser RPG towns. Click the floor to walk there; click someone to walk up and talk; click a foe to fight it;
## walk off a screen edge or click a door to go to the next screen. WASD / arrows walk too, E talks.
##
## The screen is a "stage" in canvas pixels (1280 x 900), scaled to cover the window and pinned to its bottom edge,
## where the HUD bar sits. Health and mana recover out of combat (CharacterData.regen); resting with a healer or at
## the inn refills them at once.

const CANVAS := Vector2(1280, 900)
## How close (canvas px) the player stops beside someone to talk or fight.
const TALK_GAP := 96.0
## Clicks this close to a screen edge (inside the floor) use that edge's exit.
const EDGE_ZONE := 60.0
const KEY_SPEED := 300.0
const AGGRO_GRACE := 1.5

var c: CharacterData
var map_id := ""
var map: Dictionary = {}
var floor_rect := Rect2(40, 640, 1200, 150)
## Where feet can go on this screen: the floor minus the props painted on it (maps.json "no_walk", see Walkable).
var ground: Walkable
var stage: Node2D
var player: ScreenActor
var hud: WorldHud
var _backdrop: Backdrop
var _actors_node: Node2D
var _tags_node: Node2D
var _actors: Array = []          # NPCs and story spots
var _foes: Dictionary = {}       # "screen#i" -> ScreenActor (roaming foes on this screen)
var _ui: CanvasLayer
var _tools: Control
var _fade: ColorRect
var _busy := false
## What to do on arriving at the walk goal: {"kind": "actor"|"door"|"edge", ...} or {}.
var _pending: Dictionary = {}
var _hover: ScreenActor = null
var _seen_level := 0   ## the level shown so far: a higher one gets its moment (0.73.5)
const DOOR_REACH := 80.0
var _journal: Control = null
var _sheet: Control = null
var _rast: Uebung = null
var _mapview: Control = null
var _menu: Control = null
var _tick := 0.0
## Seconds after arriving (or coming back from a fight) before roaming foes can notice the hero.
var _grace := AGGRO_GRACE


func _ready() -> void:
	c = Game.character
	if c == null:
		Game.goto_menu()
		return
	var db := GameDB.get_db()
	if c.map_id == "" or db.get_map(c.map_id).is_empty():
		c.map_id = String(db.world_start.get("map", "abbey_yard"))
		var at: Array = db.world_start.get("at", [560, 720])
		c.map_pos = Vector2(float(at[0]), float(at[1]))
	map_id = c.map_id
	map = db.get_map(map_id)
	_seen_level = c.level
	c.visit(map_id)
	Music.for_map(map_id)
	var fl: Array = map.get("floor", [40, 640, 1240, 790])
	floor_rect = Rect2(float(fl[0]), float(fl[1]), float(fl[2]) - float(fl[0]), float(fl[3]) - float(fl[1]))
	ground = Walkable.from_map(map)
	ScreenActor.ground = ground

	ScreenActor.scene_tint = Scenery.light_tint(map_id)
	ScreenActor.map_scale = float(map.get("fig_scale", 1.0))
	stage = Node2D.new()
	add_child(stage)
	_backdrop = Backdrop.new()
	_backdrop.scene_id = c.scene_of(map_id)
	stage.add_child(_backdrop)
	_tags_node = Node2D.new()
	_tags_node.z_index = 20   # signs hang in front of the crowd, so you can read and click all of each (0.73.5)
	stage.add_child(_tags_node)
	_actors_node = Node2D.new()
	_actors_node.y_sort_enabled = true
	stage.add_child(_actors_node)

	player = ScreenActor.create("player", c.char_name, ArtFigure.humanoid(c.doll_appearance()), _clamp_floor(c.map_pos))
	player.name_color = UiKit.GOLD
	_actors_node.add_child(player)
	player.set_facing(1 if player.position.x < CANVAS.x / 2 else -1)

	_rebuild_actors()
	_sync_foes()
	_build_exit_tags()
	_build_ui()
	get_viewport().size_changed.connect(_layout)
	_layout()
	if not c.progress_notes.is_empty():
		hud.toast("\n".join(c.progress_notes), 4.0)
		c.progress_notes.clear()
	if Game.arrived:
		Game.arrived = false
		hud.show_banner(Deutsch.weave(c, String(map.get("name", "")), false), _place_sub())
	if Game.open_hall != "":
		var tab := Game.open_hall
		Game.open_hall = ""
		_open_hall.call_deferred(tab)
	else:
		_check_auto_story.call_deferred()
		_remind_talents.call_deferred()
	if SaveSystem.restored_from_backup:
		SaveSystem.restored_from_backup = false
		hud.toast.call_deferred("Your last save couldn't be read, so the one before it was loaded.", 6.0)


## The line under a screen's name: its area, or (when the screen is named after its area) the story zone.
func _place_sub() -> String:
	var area := String(map.get("area", ""))
	if area != String(map.get("name", "")):
		return area
	for z: Dictionary in GameDB.get_db().zones():
		if z.get("id", "") == map.get("zone", ""):
			return String(z.get("name", ""))
	return ""


# --------------------------------------------------------------------------- layout

## The most of the painting's top a window may cut off: what a 16:9 window shows (0.60). Wider windows used to scale
## the canvas up to fill their width, which cut off the top 40% of the scene (sky, roofs, signs) on an ultrawide and
## made everyone huge; now they keep the 16:9 framing and the sides show a soft, dim extension of the painting.
const MAX_TOP_CROP := 180.0


## Scale the canvas to cover the window and pin its bottom to the window's bottom (the HUD bar covers y > ~800).
func _layout() -> void:
	var vs := get_viewport_rect().size
	var k := world_scale(vs)
	stage.scale = Vector2(k, k)
	stage.position = Vector2(_view_x(), vs.y - CANVAS.y * k)
	_backdrop.side_room = maxf(0.0, (vs.x - CANVAS.x * k) * 0.5 / k)
	_backdrop.queue_redraw()
	_place_tags()


## The canvas scale for a window of size vs: cover it, but never cut more than MAX_TOP_CROP off the top.
static func world_scale(vs: Vector2) -> float:
	return minf(maxf(vs.x / CANVAS.x, vs.y / CANVAS.y), vs.y / (CANVAS.y - MAX_TOP_CROP))


## Left edge of the canvas on screen. In a window narrower than the painting the view follows the hero (clamped to the
## painting's edges), so exits at the sides stay in sight; otherwise the painting is centred.
func _view_x() -> float:
	var vs := get_viewport_rect().size
	var k := stage.scale.x
	var spare := vs.x - CANVAS.x * k   # zero or negative: how much of the painting is cut off
	if spare > -1.0 or player == null:
		return spare * 0.5
	return clampf(vs.x * 0.5 - player.position.x * k, spare, 0.0)


func _clamp_floor(p: Vector2) -> Vector2:
	return ground.free_point(p) if ground != null else p.clamp(floor_rect.position, floor_rect.end)


# --------------------------------------------------------------------------- people and foes

func _rebuild_actors() -> void:
	for a in _actors:
		if is_instance_valid(a):
			a.queue_free()
	_actors.clear()
	var db := GameDB.get_db()
	for n: Dictionary in map.get("npcs", []):
		if not c.npc_present(n):
			continue
		var sp: String = n.get("speaker", "")
		var nm: String = n.get("name", "")
		if sp != "":
			nm = String(db.get_speaker(sp).get("name", sp))
		var at: Array = n["at"]
		var a := ScreenActor.create("npc", nm, ArtFigure.humanoid(n.get("look", {})), Vector2(float(at[0]), float(at[1])))
		a.speaker = sp
		a.data = n
		_actors_node.add_child(a)
		a.set_facing(-1 if String(n.get("facing", "left")) == "left" else 1)
		_actors.append(a)
	for s: Dictionary in c.active_spots(map_id):
		var enemy := db.get_enemy(s["enemy"])
		var at: Array = s["at"]
		var a := ScreenActor.create("spot", Deutsch.weave(c, String(enemy.get("name", s["enemy"])), false), _foe_figure(s["enemy"], int(s["level"])),
			Vector2(float(at[0]), float(at[1])))
		a.data = s
		a.name_color = Color("#ffb070")
		a.sub_text = "Level %d" % int(s["level"])
		a.marker = "fight"
		var rng := Aggro.notice_range(int(s["level"]), c.level, c.difficulty)
		a.aggro_range = rng
		a.calm = Aggro.should_start_calm(a.position, player.position, rng)
		a.ring_alpha = Aggro.ring_alpha(Aggro.aware_dist(a.position, player.position), rng, false, a.calm)
		_actors_node.add_child(a)
		a.face_towards(player.position)
		_actors.append(a)
	if map.has("stash"):   # 0.65: die Truhe, the stash chest shared by every hero
		var st: Array = map["stash"]
		var ch := ScreenActor.create("chest", "Die Truhe (stash)", null, Vector2(float(st[0]), float(st[1])))
		ch.name_color = Color("#f0d890")
		ch.data = {"stash": true}
		_actors_node.add_child(ch)
		_actors.append(ch)
	for s: Dictionary in c.search_spots(map_id):   # quest search spots: a glint to click
		var at: Array = s["at"]
		var a := ScreenActor.create("search", Deutsch.weave(c, String(s["label"]), false), null, Vector2(float(at[0]), float(at[1])))
		a.data = s
		a.name_color = Color("#f0e0a0")
		a.marker = "search"
		_actors_node.add_child(a)
		_actors.append(a)
	_update_markers()


func _overlay_open() -> bool:
	return _busy or _story_open() or _journal != null or _sheet != null or _menu != null or _mapview != null or _rast != null


## Roaming foes and story battle spots notice a hero who comes too close (rules in Aggro.step).
func _update_aggro(delta: float) -> void:
	var blocked := _overlay_open()
	if not blocked:
		_grace = maxf(0.0, _grace - delta)
	var watchers: Array = []
	for a: ScreenActor in _foes.values():
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			watchers.append(a)
	for a: ScreenActor in _actors:
		if is_instance_valid(a) and not a.is_queued_for_deletion() and a.kind == "spot":
			watchers.append(a)
	for a: ScreenActor in watchers:
		var is_spot: bool = a.kind == "spot"
		var res: Dictionary = Aggro.step(
			{"chasing": a.chasing, "cooldown": a.cooldown, "calm": a.calm},
			{"foe_pos": a.position, "home": a.home, "hero_pos": player.position,
			"foe_level": int(a.data["level"]), "hero_level": c.level,
			"difficulty": c.difficulty, "is_spot": is_spot,
			"grace": _grace, "overlay_open": blocked},
			delta)
		var st: Dictionary = res["state"]
		a.chasing = float(st["chasing"])
		a.cooldown = float(st["cooldown"])
		a.calm = bool(st["calm"])
		a.aggro_range = float(res["range"])
		a.ring_alpha = float(res["ring_alpha"])
		match String(res["action"]):
			"engage":
				a.goal = null
				a.marker = "fight" if is_spot else ""
				_interact(a)
				return
			"notice":
				a.marker = "!foe"
				a.speed = float(res["speed"])
				a.goal = player.position
				a.face_towards(player.position)
				Sfx.play("hit", -10.0)
			"chase":
				a.speed = float(res["speed"])
				a.goal = player.position
			"give_up":
				a.marker = "fight" if is_spot else ""
				a.speed = float(res["speed"])
				a.goal = a.home


func _foe_figure(enemy_id: String, level: int) -> ArtFigure:
	return ArtFigure.for_fighter(Fighter.from_enemy(GameDB.get_db().get_enemy(enemy_id), 1, "e", level))


func _update_markers() -> void:
	for a: ScreenActor in _actors:
		if a.kind == "npc" and a.speaker != "":
			a.marker = c.quest_marker(a.speaker)
	_update_quest_foes()


func _update_quest_foes() -> void:
	for a: ScreenActor in _foes.values():
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			a.quest_foe = c.is_quest_foe(String(a.data.get("enemy", "")), map_id) or String(a.data.get("key", "")).begins_with("bounty#") \
				or Bounties.is_target(c, String(a.data.get("enemy", "")), map_id)


## Roaming foes: present unless beaten less than their "respawn" seconds ago.
func _sync_foes() -> void:
	var foes: Array = map.get("foes", [])
	for i in foes.size():
		var f: Dictionary = foes[i]
		var key := "%s#%d" % [map_id, i]
		var beaten: bool = Game.defeated_roamers.has(key)
		if beaten and Game.now() - float(Game.defeated_roamers[key]) >= float(f.get("respawn", 90)):
			Game.defeated_roamers.erase(key)
			beaten = false
		if beaten and _foes.has(key):
			_foes[key].queue_free()
			_foes.erase(key)
		elif not beaten and not _foes.has(key):
			if f.has("rare_chance") and randf() >= float(f["rare_chance"]) and not Bounties.forces_rare(c, String(f["enemy"]), map_id):
				Game.defeated_roamers[key] = Game.now()   # not out today: try again after its respawn time
				continue
			var enemy := GameDB.get_db().get_enemy(f["enemy"])
			var at: Array = f["at"]
			f = f.duplicate()
			var bold := Bounties.foe_level(c, String(f["enemy"]), map_id, int(f["level"]))   # a held hunt emboldens them
			f["level"] = bold
			var a := ScreenActor.create("foe", Deutsch.weave(c, String(enemy.get("name", f["enemy"])), false), _foe_figure(f["enemy"], int(f["level"])),
				Vector2(float(at[0]), float(at[1])))
			a.data = f
			a.data["key"] = key
			var cn := Aggro.con(int(f["level"]), c.level)
			a.name_color = Color(String(Aggro.CON[cn]["color"]))
			a.sub_text = "Level %d" % int(f["level"])   # just name and level: rarity and danger show in the name's colour
			if enemy.get("rare", false):
				a.name_color = Color("#d0b0ff")
			a.wander = float(f.get("wander", 70))
			a.speed = 70.0
			var frng := Aggro.notice_range(int(f["level"]), c.level, c.difficulty)
			a.aggro_range = frng
			a.calm = Aggro.should_start_calm(a.position, player.position, frng)
			a.ring_alpha = Aggro.ring_alpha(Aggro.aware_dist(a.position, player.position), frng, false, a.calm)
			_actors_node.add_child(a)
			a.set_facing(-1)
			_foes[key] = a
	_sync_elites()
	_update_quest_foes()


## Bounty elites (0.49): a named, much tougher foe waits on its screen while you hold its contract.
func _sync_elites() -> void:
	for e: Dictionary in Bounties.elites_on(c, map_id):
		var key := String(e["key"])
		if _foes.has(key) or Game.defeated_roamers.has(key):
			continue
		var at: Array = e["at"]
		var a := ScreenActor.create("foe", String(e["name"]), _foe_figure(String(e["enemy"]), int(e["level"])), Vector2(float(at[0]), float(at[1])))
		a.data = {"enemy": e["enemy"], "level": e["level"], "at": at, "key": key, "wander": e["wander"]}
		a.name_color = Color("#ffb347")
		a.sub_text = "Bounty  ·  Elite  ·  Level %d" % int(e["level"])
		a.wander = float(e["wander"])
		a.speed = 60.0
		var frng := Aggro.notice_range(int(e["level"]), c.level, c.difficulty)
		a.aggro_range = frng
		a.calm = true
		a.ring_alpha = Aggro.ring_alpha(Aggro.aware_dist(a.position, player.position), frng, false, true)
		a.quest_foe = true
		_actors_node.add_child(a)
		a.set_facing(-1)
		_foes[key] = a


func _all_targets() -> Array:
	var out: Array = []
	for a in _actors + _foes.values():
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			out.append(a)
	return out


# --------------------------------------------------------------------------- exits

func _exit_open(e: Dictionary) -> bool:
	for q in e.get("requires", []):
		if not c.quests_done.has(q):
			return false
	return true


func _exit_on_side(side: String) -> Dictionary:
	for e: Dictionary in map.get("exits", []):
		if e["side"] == side:
			return e
	return {}


## The exit a click at canvas point p means, {} for none (0.73.5). What you see is what you click: the whole sign of any
## exit, a door's opening, or the strip of ground (never the sky above it) at the screen's edge.
func _exit_at(p: Vector2) -> Dictionary:
	var sign_ := _sign_at(p)
	if sign_ != null:
		return sign_.exit
	for e: Dictionary in map.get("exits", []):
		if String(e["side"]) == "door" and _door_rect(e).grow(10).has_point(p):
			return e
	if p.y >= floor_rect.position.y - 40.0:
		for side: String in ["left", "right"]:
			if p.x <= floor_rect.position.x + EDGE_ZONE if side == "left" else p.x >= floor_rect.end.x - EDGE_ZONE:
				return _exit_on_side(side)
	return {}


func _sign_at(p: Vector2) -> ExitTag:
	for tag: ExitTag in _tags_node.get_children():
		if not tag.is_queued_for_deletion() and tag.hit_rect().has_point(p):
			return tag
	return null


static func _door_rect(e: Dictionary) -> Rect2:
	var r: Array = e["rect"]
	return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))


func _door_foot(e: Dictionary) -> Vector2:
	if e.get("foot") is Array:   # where you stand to use it, when that isn't just below it (a gangway's foot)
		return _clamp_floor(Vector2(float(e["foot"][0]), float(e["foot"][1])))
	var r: Array = e["rect"]
	return _clamp_floor(Vector2(float(r[0]) + float(r[2]) / 2.0, float(r[1]) + float(r[3]) + 14.0))


func _build_exit_tags() -> void:
	for ch in _tags_node.get_children():
		ch.queue_free()
	for e: Dictionary in map.get("exits", []):
		var tag := ExitTag.new()
		tag.exit = e
		tag.locked = not _exit_open(e)
		match String(e["side"]):
			"left":
				tag.text = "◀  " + Deutsch.weave(c, String(e.get("label", "")), false)
				tag.position = Vector2(floor_rect.position.x + 70, floor_rect.position.y - 22)
			"right":
				tag.text = Deutsch.weave(c, String(e.get("label", "")), false) + "  ▶"
				tag.position = Vector2(floor_rect.end.x - 70, floor_rect.position.y - 22)
			_:
				var r: Array = e["rect"]
				tag.text = Deutsch.weave(c, String(e.get("label", "")), false)
				tag.position = Vector2(float(r[0]) + float(r[2]) / 2.0, float(r[1]) - 18.0)
		var half := tag.half_width() + 10.0
		tag.position.x = clampf(tag.position.x, half, CANVAS.x - half)   # all of the sign on the painting
		tag.home = tag.position
		tag.side = String(e["side"])
		_tags_node.add_child(tag)
	_place_tags()


const PLATE_NUDGES := [0.0, -24.0, 24.0, -48.0, 48.0, -72.0, 72.0, -100.0, 100.0]


## 0.73.4: signs hang where they hang, whoever stands under them. Only a window narrower than the painting slides the
## side exits' signs, with the view (see tag_x).
func _place_tags() -> void:
	for tag: ExitTag in _tags_node.get_children():
		tag.position = Vector2(_tag_x(tag), tag.home.y)


## 0.57: in a window narrower than the painting (4:3, a tall window) the side exits are off screen; their signs
## slide in to stay just inside the edge of what is shown, so you always see which way each road goes.
func _tag_x(tag: ExitTag) -> float:
	var k := stage.scale.x
	return tag_x(tag.home.x, tag.side, tag.half_width(), maxf(0.0, -stage.position.x / k),
		minf(CANVAS.x, (get_viewport_rect().size.x - stage.position.x) / k))


## Where a sign hangs across: a side exit's sign stays within [lo, hi] (the shown part of the painting); a door's
## sign stays over its door.
static func tag_x(home_x: float, side: String, half_w: float, lo: float, hi: float) -> float:
	var m := half_w + 12.0
	if side == "right":
		return minf(home_x, maxf(hi - m, lo + m))
	if side == "left":
		return maxf(home_x, minf(lo + m, hi - m))
	return home_x


## Name plates of figures standing close would print over each other. The nearest figure (lowest on screen) keeps
## its plate under its feet; each further plate takes the spot that overlaps the plates already placed least: as it
## is, nudged sideways a little, or one row lower (or higher, over the feet). Never more than that, so a plate stays
## by its own figure. 0.73.4: worked out from where everyone stands by default, never from where the hero is or where
## a foe has strolled, so no plate moves about; the hero's own name fades out instead while it would cover another.
func _spread_plates() -> void:
	var who: Array = []
	for a: Variant in _actors + _foes.values():
		if is_instance_valid(a) and (a as ScreenActor).visible and (a as ScreenActor).display_name != "":
			who.append(a)
	who.sort_custom(func(p: ScreenActor, q: ScreenActor) -> bool: return p.home.y > q.home.y)
	var rects: Array[Rect2] = []
	for a: ScreenActor in who:
		var r := a.plate_rect()
		r.position += a.home
		rects.append(r)
	var shifts := spread_plates(rects)
	var mine := player.plate_rect()
	mine.position += player.position
	var covered := false
	for i in who.size():
		var a: ScreenActor = who[i]
		a.plate_shift = shifts[i]
		covered = covered or Rect2(rects[i].position + shifts[i] + a.position - a.home, rects[i].size).intersects(mine)
	player.name_alpha = move_toward(player.name_alpha, 0.0 if covered else 1.0, 0.34)


## The shift for each plate (nearest figure first), so that none sits on another: as it is, nudged sideways, one row
## lower or higher, or two rows lower (three figures in a huddle), whichever overlaps the plates already placed least
## and moves least.
static func spread_plates(rects: Array[Rect2]) -> Array[Vector2]:
	var placed: Array[Rect2] = []
	var out: Array[Vector2] = []
	for r: Rect2 in rects:
		var best := Vector2.ZERO
		var best_score := INF
		var row := r.size.y + 2.0
		for dy: float in [0.0, row, -row, 2.0 * row]:
			for dx: float in PLATE_NUDGES:
				var rr := Rect2(r.position + Vector2(dx, dy), r.size)
				var hit := 0.0
				for other: Rect2 in placed:
					hit += other.grow(2.0).intersection(rr).get_area()
				var score := hit * 4.0 + absf(dx) * 3.0 + absf(dy) * (6.0 if dy > 0.0 else 9.0)
				if score < best_score:
					best_score = score
					best = Vector2(dx, dy)
		placed.append(Rect2(r.position + best, r.size))
		out.append(best)
	return out


func _travel(e: Dictionary) -> void:
	if not _exit_open(e):
		hud.toast(String(e.get("locked", "The way is closed for now.")))
		return
	_busy = true
	player.goal = null
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.3)
	tw.tween_callback(Game.travel.bind(String(e["to"]), e.get("arrive", [])))


# --------------------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	if c == null:
		return
	_tick += delta
	_tip_tick += delta
	if _tip_tick >= 1.0:
		_tip_tick = 0.0
		tip_checks()
	if not c.is_rested() and _rast == null:   # Rast heals by answers only
		c.regen(delta)
	if _tick >= 0.1:
		_tick = 0.0
		hud.refresh_vitals()
		_sync_foes()
		_spread_plates()
		var here := _door_here()
		for tag: ExitTag in _tags_node.get_children():
			tag.set_near(not here.is_empty() and tag.exit == here)
	if c.level > _seen_level and _journal == null and _sheet == null and _menu == null and _mapview == null:
		_level_up()
	if stage.position.x != _view_x():
		stage.position.x = lerpf(stage.position.x, _view_x(), minf(1.0, delta * 8.0))
		_place_tags()
	_update_aggro(delta)
	if _busy:
		return
	var key := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if Input.is_physical_key_pressed(KEY_A):
		key.x = -1
	elif Input.is_physical_key_pressed(KEY_D):
		key.x = 1
	if Input.is_physical_key_pressed(KEY_W):
		key.y = -1
	elif Input.is_physical_key_pressed(KEY_S):
		key.y = 1
	if key != Vector2.ZERO:
		_pending = {}
		var to := ground.slide(player.position, player.position + key.normalized() * KEY_SPEED * delta * Vector2(1.0, 0.6))
		player.goal = to
		player.set_facing(int(signf(key.x)))
		# at the edge, or held up by a prop near it (a rock at the cave's mouth), you leave by that side
		var stuck := absf(to.x - player.position.x) < 0.01
		if key.x < 0 and (player.position.x <= floor_rect.position.x + 1 or stuck and player.position.x <= floor_rect.position.x + EDGE_ZONE * 2.0):
			_try_edge("left")
		elif key.x > 0 and (player.position.x >= floor_rect.end.x - 1 or stuck and player.position.x >= floor_rect.end.x - EDGE_ZONE * 2.0):
			_try_edge("right")
	elif player.goal == null and not _pending.is_empty():
		_arrive()
	c.map_pos = player.position


## A level gained out here (a quest's reward, a bounty): the moment plays on the hero, whatever gave it.
func _level_up() -> void:
	LevelUp.play(player, player.figure_height(), c, _seen_level)
	_seen_level = c.level


func _try_edge(side: String) -> void:
	var e := _exit_on_side(side)
	if not e.is_empty():
		_travel(e)


func _arrive() -> void:
	var p := _pending
	_pending = {}
	match String(p.get("kind", "")):
		"actor":
			var a: ScreenActor = p["actor"]
			if is_instance_valid(a) and not a.is_queued_for_deletion():
				_interact(a)
		"door", "edge":
			_travel(p["exit"])


# --------------------------------------------------------------------------- input

## Fast travel by cart between the hub towns you have walked into (credits), and the hearth stone home.
const STOPS := {"abbey_yard": "Saint Wendel's Abbey", "mb_square": "Mühlbach", "tf_tull": "Dornfeld", "ef_quay": "Eisenfurt"}
const HEARTH_COOLDOWN := 300.0
static var _hearth_used := -99999.0


func travel_cost() -> int:
	return 4 + 2 * c.level


func _open_travel(who: String) -> void:
	var pop := PopupPanel.new()
	pop.add_theme_stylebox_override("panel", UiKit._box(UiKit.PANEL, UiKit.BORDER, 10, 16, 2))
	var v := UiKit.vbox(8)
	pop.add_child(v)
	v.add_child(UiKit.label("%s: \"Where to? %d credits, any stop.\"" % [who, travel_cost()], 17, UiKit.ACCENT))
	for sid: String in STOPS:
		if sid == map_id or not c.explored.has(sid):
			continue
		var b := UiKit.button(String(STOPS[sid]), func():
			pop.hide()
			if c.credits < travel_cost():
				hud.toast("Not enough credits for the cart.")
				return
			c.credits -= travel_cost()
			Sfx.play("coin", -4.0)
			_go_to(sid), 260)
		b.disabled = c.credits < travel_cost()
		v.add_child(b)
	if v.get_child_count() == 1:
		v.add_child(UiKit.wrap_label("You haven't been anywhere else with a cart stop yet.", 14, UiKit.MUTED))
	v.add_child(UiKit.button("Never mind", pop.hide, 160))
	_ui.add_child(pop)
	pop.popup_centered()


func _go_to(sid: String) -> void:
	_busy = true
	player.goal = null
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.4)
	tw.tween_callback(Game.travel.bind(sid, []))


func use_hearth() -> void:
	if _overlay_open():
		return
	var left := HEARTH_COOLDOWN * Renown.hearth_mult(c) - (Game.now() - _hearth_used)
	if left > 0.0:
		hud.toast("Your hearth stone is still cold (%d:%02d)." % [int(left) / 60, int(left) % 60])
		return
	if c.home_map == map_id:
		hud.toast("You are already home.")
		return
	_hearth_used = Game.now()
	Sfx.play("cast", -4.0)
	_go_to(c.home_map)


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
			KEY_B:
				if _menu == null and _journal == null and _mapview == null and not _story_open():
					open_bag()
					get_viewport().set_input_as_handled()
				return
			KEY_M:
				if _menu == null and _journal == null and _sheet == null and not _story_open():
					_toggle_map()
					get_viewport().set_input_as_handled()
				return
			KEY_F9:
				if Game.playtest and (_tools != null or not _busy):
					_toggle_tools()
					get_viewport().set_input_as_handled()
				return
			KEY_H:
				use_hearth()
				get_viewport().set_input_as_handled()
				return
			KEY_R:
				if not _busy:
					open_rast()
					get_viewport().set_input_as_handled()
				return
			KEY_ESCAPE:
				if _journal != null:
					_toggle_journal()
				elif _sheet != null:
					_toggle_sheet()
				elif _mapview != null:
					_toggle_map()
				elif not _story_open():
					_toggle_menu()
				get_viewport().set_input_as_handled()
				return
			KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				if not _busy:
					var t := _nearest_target(TALK_GAP * 1.6)
					if t != null:
						_interact(t)
						get_viewport().set_input_as_handled()
					elif not _door_here().is_empty():   # 0.73.5: E goes through a door too
						_take_exit(_door_here(), player.position)
						get_viewport().set_input_as_handled()
				return
	var mm := event as InputEventMouseMotion
	if mm != null and not _busy:
		var at: Vector2 = (stage.make_input_local(mm) as InputEventMouse).position
		var who := _target_at(at) if _sign_at(at) == null else null
		_set_hover(who, _exit_at(at) if who == null else {})
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not _busy:
		click_at((stage.make_input_local(mb) as InputEventMouse).position)
		get_viewport().set_input_as_handled()


func _set_hover(a: ScreenActor, way: Dictionary = {}) -> void:
	for tag: ExitTag in _tags_node.get_children():
		tag.set_hovered(not way.is_empty() and tag.exit == way)
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if a != null or not way.is_empty() else Input.CURSOR_ARROW)
	if _hover == a:
		return
	if _hover != null and is_instance_valid(_hover):
		_hover.hovered = false
	_hover = a
	if a != null:
		a.hovered = true


func _target_at(p: Vector2) -> ScreenActor:
	var best: ScreenActor = null
	for a: ScreenActor in _all_targets():
		if a.hit_rect().has_point(p) and (best == null or a.position.y > best.position.y):
			best = a
	return best


func _nearest_target(reach: float) -> ScreenActor:
	var best: ScreenActor = null
	var best_d := reach
	for a: ScreenActor in _all_targets():
		var d := a.position.distance_to(player.position)
		if d < best_d:
			best_d = d
			best = a
	return best


## A click on the screen at canvas point p: a sign, someone, a door or the screen's edge, or just somewhere to walk.
func click_at(p: Vector2) -> void:
	var a := _target_at(p) if _sign_at(p) == null else null
	if a != null:
		walk_to_actor(a)
		return
	var way := _exit_at(p)
	if way.is_empty():
		_walk(_clamp_floor(p), {})
	else:
		_take_exit(way, p)


## Walks to an exit and through it. p: where the click was, so you leave by a side at the height you clicked.
func _take_exit(e: Dictionary, p: Vector2) -> void:
	if not _exit_open(e):
		hud.toast(String(e.get("locked", "The way is closed for now.")))
		return
	if String(e["side"]) == "door":
		_walk(_door_foot(e), {"kind": "door", "exit": e})
		return
	var goal := _clamp_floor(p)
	if p.y < floor_rect.position.y:   # the sign, or the ground's far edge: go straight across
		goal.y = player.position.y
	goal.x = floor_rect.position.x if e["side"] == "left" else floor_rect.end.x
	_walk(goal, {"kind": "edge", "exit": e})


## The door the hero stands at (for E, and its sign lights up), {} for none.
func _door_here() -> Dictionary:
	for e: Dictionary in map.get("exits", []):
		if String(e["side"]) == "door" and player.position.distance_to(_door_foot(e)) < DOOR_REACH:
			return e
	return {}


func walk_to_actor(a: ScreenActor) -> void:
	var side := -1.0 if player.position.x < a.position.x else 1.0
	var spot := _clamp_floor(Vector2(a.position.x + side * TALK_GAP, a.position.y))
	if spot.distance_to(player.position) < 12.0 or player.position.distance_to(a.position) <= TALK_GAP * 1.1:
		_interact(a)
		return
	if a.kind == "foe":
		a.goal = null
		a.wander = 0.0   # it waits for you
	_walk(spot, {"kind": "actor", "actor": a})


func _walk(goal: Vector2, then: Dictionary) -> void:
	_pending = then
	player.goal = goal
	if player.position.distance_to(goal) < 2.0:
		player.goal = null


func _interact(a: ScreenActor) -> void:
	_pending = {}
	player.goal = null
	player.face_towards(a.position)
	match a.kind:
		"chest":
			_open_stash()
		"spot":
			_open_story(String(a.data["quest"]), "@spot")
		"search":
			c.progress_notes.clear()
			c.search(String(a.data["quest"]), int(a.data["goal"]), int(a.data["spot"]))
			var t := String(a.data.get("text", ""))
			hud.toast((t + "\n" if t != "" else "") + "\n".join(c.progress_notes))
			c.progress_notes.clear()
			Sfx.play("coin", -6.0)
			Game.save()
			_rebuild_actors()
			hud.refresh()
		"foe":
			a.face_towards(player.position)
			# a screen may fight on a battle backdrop of its own (0.66: "battle_scene" in data/maps.json)
			_start_battle(String(a.data["enemy"]), int(a.data["level"]), "", String(map.get("battle_scene", c.scene_of(map_id))),
				String(a.data["key"]))
		_:
			a.face_towards(player.position)
			if a.speaker != "":
				var q := c.npc_quest(a.speaker)
				if q.get("talk", false):
					if a.data.get("heals", false) and not c.is_rested():
						c.restore()   # a healer tends to you first, whatever else they have to say
						if c.home_map != map_id:
							c.home_map = map_id
						Sfx.play("heal")
						hud.toast("You rest a while. Health and mana are restored.")
						Game.save()
					_open_story(String(q["quest"]), a.speaker)
					return
			if a.data.has("shop"):
				_open_shop(String(a.data["shop"]))
				return
			if a.data.has("hall"):
				_open_hall(String(a.data["hall"]))
				return
			if a.data.get("board", false):
				_open_board()
				return
			if a.data.has("dungeon"):
				_open_dungeon(String(a.data["dungeon"]), a.display_name)
				return
			if a.data.get("travel", false):
				_open_travel(a.display_name)
				return
			var lines := c.chatter_of(a.data)
			var text: String = String(lines[randi() % lines.size()]) if not lines.is_empty() else "..."
			# Townsfolk who know the way tell you about places you haven't heard of; they go on your map.
			var tells: Dictionary = a.data.get("tells", {})
			if not tells.is_empty():
				var new_places := c.reveal(tells.get("maps", []))
				if not new_places.is_empty():
					text = String(tells.get("line", text))
					var names: Array = new_places.map(func(sid): return String(GameDB.get_db().get_map(sid).get("name", sid)))
					text += "\n[i]New on your map (M): %s.[/i]" % ", ".join(names)
					Game.save()
			text = text.replace("{name}", c.char_name)
			if a.data.get("heals", false):
				if c.home_map != map_id:
					c.home_map = map_id
					text += "\n[i]Your hearth stone is bound here now: press H (or Esc → Hearth) to come back.[/i]"
				if c.is_rested():
					text += "\n[i]You're already rested.[/i]"
				else:
					c.restore()
					Sfx.play("heal")
					text += "\n[i]You rest a while. Health and mana are restored.[/i]"
					Game.save()
			var col := Color(GameDB.get_db().get_speaker(a.speaker).get("color", "#8a6a4a")) if a.speaker != "" else Color("#8a6a4a")
			_new_panel().chatter(a.display_name, a.speaker, col, text, a.data.get("look", {}) if a.data.get("look", null) is Dictionary else {})


# --------------------------------------------------------------------------- story & battles

## 0.65 first-time tips: the world's moments, checked once a second (Tips.trigger ignores tips already seen or
## queued). Battle tips are triggered by the battle screen, the class and spec choice ones by the story panel.
var tips: TipHost
var _tip_tick := 0.0
func tip_checks() -> void:
	if not c.tips_on:
		return
	Tips.trigger(c, "walk")
	var marks := _actors.filter(func(a: ScreenActor) -> bool: return is_instance_valid(a))
	if marks.any(func(a: ScreenActor) -> bool: return a.marker == "!"):
		Tips.trigger(c, "quest_npc")
	if not c.objectives().is_empty():
		Tips.trigger(c, "tracker")
	if Deutsch.is_on(c) and not c.de_seen.is_empty():
		Tips.trigger(c, "german")
	if c.new_items.any(func(id: String) -> bool: return c.inventory.has(id)):
		Tips.trigger(c, "new_item")
	if c.bag_slots - c.bag_used() <= 2:
		Tips.trigger(c, "bag_full")
	if c.level >= 2 and c.stat_points_unspent() + c.talent_points_unspent() > 0:
		Tips.trigger(c, "level_up")
	if marks.any(func(a: ScreenActor) -> bool: return a.kind == "npc" and a.data.has("shop")):
		Tips.trigger(c, "shop")
	if not c.is_rested() and c.hp_frac < 0.7:
		Tips.trigger(c, "rast")
	if c.de_seen.size() >= 12:
		Tips.trigger(c, "uebung")
	if c.explored.size() >= 3:
		Tips.trigger(c, "map")
	if marks.any(func(a: ScreenActor) -> bool: return a.kind == "npc" and a.data.get("heals", false)):
		Tips.trigger(c, "hearth")
	if marks.any(func(a: ScreenActor) -> bool: return a.kind == "foe"):
		Tips.trigger(c, "roaming")
	if marks.any(func(a: ScreenActor) -> bool: return a.kind == "npc" and a.data.get("board", false)):
		Tips.trigger(c, "bounty")
	if map_id == "ef_hall":
		Tips.trigger(c, "duel_hall")
	if not c.foes_seen.is_empty():
		Tips.trigger(c, "bestiary")
	if map.has("stash"):
		Tips.trigger(c, "stash")
	if c.level >= CharacterData.MAX_LEVEL:
		Tips.trigger(c, "renown")


## The class or spec choice on screen in a story panel, as its tip id ("" for none).
func _choice_open() -> String:
	for ch in _ui.get_children():
		if ch is StoryPanel and not ch.is_queued_for_deletion():
			return String((ch as StoryPanel).choice_tip)
	return ""


func _story_open() -> bool:
	for ch in _ui.get_children():
		if ch is StoryPanel and not ch.is_queued_for_deletion():
			return true
	return false


func _new_panel() -> StoryPanel:
	_busy = true
	player.goal = null
	_set_hover(null)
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
	_build_exit_tags()
	player.figure.set_appearance(c.doll_appearance())
	hud.refresh()
	Game.save()
	_remind_talents()


## A nudge when talent points are waiting (after choosing a class, or a level-up): abilities are learned there.
func _remind_talents() -> void:
	var n := c.talent_points_unspent()
	if n > 0 and not c.is_wanderer():
		hud.toast("%d talent point%s to spend: press T to choose your next ability." % [n, "" if n == 1 else "s"], 4.0)


func _on_battle_requested(enemy_id: String, level: int, quest_id: String, scene: String) -> void:
	_start_battle(enemy_id, level, quest_id, scene if scene != "" else String(map.get("battle_scene", map_id)), "")


func _start_battle(enemy_id: String, level: int, quest_id: String, scene: String, roamer_key: String) -> void:
	_busy = true
	player.goal = null
	c.map_pos = player.position
	Game.save()
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	tw.tween_callback(Game.start_battle.bind(enemy_id, level, quest_id, scene, roamer_key))


# --------------------------------------------------------------------------- HUD, journal, sheet, map, menu

func _build_ui() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	hud = WorldHud.new()
	var sub := _place_sub()
	hud.screen_name = ("PLAYTEST  ·  " if Game.playtest else "") + Deutsch.weave(c, String(map.get("name", "")), false) + (("  ·  " + sub) if sub != "" else "")
	hud_layer.add_child(hud)
	hud.journal_pressed.connect(_hud_button.bind("journal"))
	hud.quest_clicked.connect(open_quest)
	hud.character_pressed.connect(_hud_button.bind("character"))
	hud.map_pressed.connect(_hud_button.bind("map"))
	hud.menu_pressed.connect(_hud_button.bind("menu"))
	hud.rast_pressed.connect(open_rast)
	hud.bag_pressed.connect(_hud_button.bind("bag"))
	_ui = CanvasLayer.new()
	_ui.layer = 10
	add_child(_ui)
	var top := CanvasLayer.new()
	top.layer = 20
	add_child(top)
	top.add_child(UiKit.paper_overlay())
	var tip_layer := CanvasLayer.new()
	tip_layer.layer = 15
	add_child(tip_layer)
	tips = TipHost.new()
	tips.scene = "world"
	tips.blocked = func() -> bool: return _overlay_open()
	tips.choice_open = _choice_open
	tips.anchor_rect = hud.anchor_rect
	tip_layer.add_child(tips)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 0.35)


## A HUD button: opens its panel (or closes it if it is the one open); ignored while something else is open.
func _hud_button(which: String) -> void:
	var open: Control = {"journal": _journal, "character": _journal, "bag": _journal, "map": _mapview, "menu": _menu}[which]
	if _busy and open == null:
		return
	match which:
		"journal":
			_toggle_journal()
		"bag":
			if _journal != null:
				_toggle_journal(_journal.mode)
			else:
				open_bag()
		"character":
			_toggle_sheet()
		"map":
			_toggle_map()
		_:
			_toggle_menu()


func _toggle_journal(p_mode: String = "journal") -> void:
	if _journal != null and _journal.mode != p_mode:
		_journal.set_mode(p_mode)
		return
	if _journal != null:
		if _journal.saw_bag:
			c.new_items.clear()   # looked at: no longer new
		_journal.queue_free()
		_journal = null
		_busy = false
		player.figure.set_appearance(c.doll_appearance())
		_update_markers()   # tracking or the "hide untracked" setting may have changed
		hud.refresh()
		return
	if _busy:
		return
	_busy = true
	player.goal = null
	_journal = Journal.new(p_mode)
	_journal.closed.connect(func(): if _journal != null: _toggle_journal(_journal.mode))
	_ui.add_child(_journal)


## 0.68: a quest clicked on the tracker opens the Journal's Quests tab with that quest picked out ("" just opens it).
func open_quest(quest_id: String) -> void:
	if _journal == null:
		if _busy:
			return
		_toggle_journal("journal")
	if _journal != null:
		_journal.show_quest(quest_id)


## 0.65: B (or the bag on the bar) opens the hero book at the Equipment tab.
func open_bag() -> void:
	if _busy:
		return
	_toggle_journal("hero")
	if _journal != null:
		_journal.show_tab("Equipment")


## Rast (R, or the campfire button when hurt): a vocabulary round that restores health and mana by right answers.
func open_rast() -> void:
	if _busy or c.is_rested():
		return
	_busy = true
	player.goal = null
	_set_hover(null)
	_rast = Uebung.open_rast(_ui, c, func():
		_rast = null
		_busy = false
		Game.save()
		hud.refresh())


## A Mühlbach shop (talk to Hiltrud or Udo).
func _open_shop(which: String) -> void:
	if _busy:
		return
	_busy = true
	player.goal = null
	_set_hover(null)
	var sp := ShopPanel.open(_ui, which)
	sp.closed.connect(func():
		sp.queue_free()
		_busy = false
		Game.save()
		player.figure.set_appearance(c.doll_appearance())
		hud.refresh())


## The stash chest (0.65).
var _stash: StashPanel = null
func _open_stash() -> void:
	if _busy:
		return
	_busy = true
	player.goal = null
	_set_hover(null)
	_stash = StashPanel.open(_ui)
	_stash.closed.connect(func():
		_stash.queue_free()
		_stash = null
		_busy = false
		Game.save()
		hud.refresh())


## The Wardens' bounty board (0.49).
func _open_board() -> void:
	if _busy:
		return
	_busy = true
	player.goal = null
	_set_hover(null)
	var bp := BountyPanel.open(_ui)
	bp.closed.connect(func():
		bp.queue_free()
		_busy = false
		Game.save()
		_sync_foes()   # a new hunt emboldens foes, an elite may now wait here
		hud.refresh())


## The Duel Hall in Eisenfurt (Adelheid: ladder, Bertram: quartermaster, Falk: the ladder with his bout).
func _open_hall(tab: String) -> void:
	if _busy:
		return
	_busy = true
	player.goal = null
	_set_hover(null)
	var hp := DuelHallPanel.open(_ui, "ladder" if tab == "rival" else tab)
	hp.closed.connect(func():
		hp.queue_free()
		_busy = false
		Game.save()
		player.figure.set_appearance(c.doll_appearance())
		hud.refresh())


## A dungeon's mouth: what lies below, and Climb down / Not yet.
func _open_dungeon(dungeon_id: String, who: String) -> void:
	if _busy:
		return
	var d := GameDB.get_db().get_dungeon(dungeon_id)
	if d.is_empty():
		return
	_busy = true
	player.goal = null
	_set_hover(null)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.02, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var p := UiKit.framed_panel(22)
	p.custom_minimum_size.x = 620
	center.add_child(p)
	var v := UiKit.vbox(10)
	p.add_child(v)
	v.add_child(UiKit.label(String(d.get("name", dungeon_id)), 30, UiKit.GOLD))
	v.add_child(UiKit.label("%s · recommended level %d" % [who, int(d.get("level", 1))], 14, UiKit.MUTED))
	v.add_child(UiKit.wrap_label(String(d.get("intro", "")), 15, UiKit.TEXT))
	var rooms: Array = d.get("rooms", [])
	v.add_child(UiKit.wrap_label("Rooms: " + ", ".join(rooms.map(func(r): return String(r.get("name", "")))), 14, UiKit.TEXT))
	if c.has_flag("dungeon_%s_cleared" % dungeon_id):
		v.add_child(UiKit.label("You have cleared it before. %s" % String(d.get("again", "It still pays in loot.")), 13, UiKit.MUTED))
	var low := c.level < int(d.get("min_level", 1))
	if low:
		v.add_child(UiKit.label("You need level %d to go down." % int(d.get("min_level", 1)), 15, UiKit.BAD))
	# Delve tiers (0.49): from level 10 after a clear, choose how deep to go. Each tier adds a rule to the ones above it.
	var top_tier := Delve.unlocked(c, dungeon_id)
	var pick := [top_tier]
	if top_tier > 0:
		v.add_child(UiKit.label("Delve tier", 18, UiKit.ACCENT))
		var tiers := UiKit.hbox(6)
		v.add_child(tiers)
		var info := UiKit.wrap_label("", 14, UiKit.TEXT)
		var show := func(t: int) -> void:
			pick[0] = t
			for i in tiers.get_child_count():
				(tiers.get_child(i) as Button).button_pressed = i == t
			if t == 0:
				info.text = "The plain delve (recommended level %d)." % int(d.get("level", 1))
			else:
				var pay := Delve.clear_pay(c, t)
				info.text = "Tier %s: foes level %d+.  %s\nA clear pays %d coins, %d Marken and %d %s%s." % [
					Delve.tier_def(t)["name"], int(d.get("level", 1)) + int(Delve.tier_def(t)["levels"]) + Delve.lift(c, t) - 2, "  ".join(Delve.rules(t)),
					int(pay["credits"]), int(pay["marken"]), int(pay["renown"]), "renown" if c.level >= CharacterData.MAX_LEVEL else "XP",
					", and the first clear of this tier a boss-grade item" if t > int(c.delve_best.get(dungeon_id, 0)) else ""]
		for t in range(0, top_tier + 1):
			var tb := UiKit.button("Plain" if t == 0 else ["", "I", "II", "III", "IV", "V"][t], func(): show.call(t), 70)
			tb.toggle_mode = true
			tiers.add_child(tb)
		v.add_child(info)
		var best := int(c.delve_best.get(dungeon_id, 0))
		v.add_child(UiKit.label("Best tier cleared: %s" % (Delve.tier_def(best)["name"] if best > 0 else "none yet") + ("" if top_tier >= Delve.MAX_TIER and best >= Delve.MAX_TIER else "  ·  clear the highest open tier to open the next"), 13, UiKit.MUTED))
		show.call(top_tier)
	elif c.level >= CharacterData.ENDGAME_LEVEL and not c.has_flag("dungeon_%s_cleared" % dungeon_id):
		v.add_child(UiKit.label("Clear it once to open the delve tiers.", 13, UiKit.MUTED))
	var row := UiKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var down := UiKit.button("Climb down", func():
		Game.save()
		Game.start_dungeon(dungeon_id, int(pick[0])), 180)
	down.disabled = low
	row.add_child(down)
	row.add_child(UiKit.button("Not yet", func():
		shade.queue_free()
		_busy = false, 140))


## Character & Talents (T).
func _toggle_sheet() -> void:
	# 0.48: the hero screen is the book's other half (Character, Talents, Equipment, Abilities); see Journal.
	_toggle_journal("hero")


## The map of all screens (M).
func _toggle_map() -> void:
	if _mapview != null:
		_mapview.queue_free()
		_mapview = null
		_busy = false
		return
	if _busy:
		return
	_busy = true
	player.goal = null
	_mapview = WorldMapView.new(c, map_id)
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
	player.goal = null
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
	v.add_child(UiKit.button("Hearth stone (H)", func(): _toggle_menu(); use_hearth(), 260))
	v.add_child(UiKit.button("Save & Main Menu", _save_and_quit, 260))
	if c.difficulty == "hardcore":
		v.add_child(UiKit.label("Difficulty: Hardcore (death is permanent)", 14, UiKit.BAD))
	else:
		var other := "story" if c.difficulty == "normal" else "normal"
		var db := UiKit.button("Difficulty: %s  ·  switch to %s" % [Difficulty.display_name(c.difficulty), Difficulty.display_name(other)], func():
			c.difficulty = other
			Game.save()
			_toggle_menu()
			_toggle_menu(), 360)
		db.tooltip_text = String(Difficulty.def(other)["blurb"])
		v.add_child(db)
	v.add_child(GermanSettings.new(c.german, func(): Game.save(); hud.refresh(); _build_exit_tags(), 14))
	v.add_child(UiKit.wrap_label("Click to walk, talk and fight · walk off an edge or click a door to travel\n"
		+ "WASD / arrows walk · E talk · T character · J journal · M map", 13))


## Playtest tools (F9 in a playtest world): heal, credits, level up or down, travel anywhere, back to the playtest screen.
func _toggle_tools() -> void:
	if _tools != null:
		_tools.queue_free()
		_tools = null
		_busy = false
		return
	_busy = true
	player.goal = null
	_tools = PanelContainer.new()
	_tools.theme = UiKit.make_theme()
	_tools.add_theme_stylebox_override("panel", UiKit._parchment(14))
	_tools.position = Vector2(20, 20)
	_ui.add_child(_tools)
	var v := UiKit.vbox(6)
	_tools.add_child(v)
	v.add_child(UiKit.label("Playtest tools", 20, UiKit.ACCENT))
	v.add_child(UiKit.label("Level %d %s · %s" % [c.level, c.class_def()["name"], Difficulty.display_name(c.difficulty)], 14, UiKit.MUTED))
	var row := UiKit.hbox(6)
	v.add_child(row)
	row.add_child(UiKit.button("Heal", func():
		c.restore()
		hud.refresh_vitals()
		hud.toast("Healed."), 90))
	row.add_child(UiKit.button("+500 credits", func():
		c.credits += 500
		hud.refresh(), 130))
	row.add_child(UiKit.button("Level −1", func(): _tool_level(-1), 100))
	row.add_child(UiKit.button("Level +1", func(): _tool_level(1), 100))
	v.add_child(UiKit.label("Travel to", 15))
	var grid := GridContainer.new()
	grid.columns = 3
	v.add_child(grid)
	for mid: String in GameDB.get_db().maps:
		var mname := String(GameDB.get_db().get_map(mid).get("name", mid))
		grid.add_child(UiKit.button(mname, func():
			_toggle_tools()
			_busy = true
			Game.travel(mid), 200))
	v.add_child(UiKit.button("Back to the playtest screen", func():
		_busy = true
		Game.back_to_playtest(), 300))
	v.add_child(UiKit.label("F9 closes", 12, UiKit.MUTED))


## Playtest: moves the hero a level up or down, then spends stats and talents again the automatic way.
func _tool_level(d: int) -> void:
	var lvl := clampi(c.level + d, CharacterData.SPEC_LEVEL if c.spec_id != "" else 1, CharacterData.MAX_LEVEL)
	if lvl == c.level:
		return
	c.level = lvl
	_seen_level = mini(_seen_level, lvl)
	c.xp = 0
	c.reset_stats()
	c.auto_allocate()
	c.reset_talents()
	AutoPilot.spend_talents(c)
	c.restore()
	Game.save()
	hud.refresh()
	_toggle_tools()
	_toggle_tools()


func _save_and_quit() -> void:
	c.map_pos = player.position
	Game.save()
	_busy = true
	Game.goto_menu()


## The screen's painting, drawn in canvas pixels and rasterized at the size it is shown.
class Backdrop:
	extends Node2D
	var scene_id := ""
	var _tex: Texture2D   # held: a draw call keeps no reference to its texture

	## How far past each side of the painting the window reaches, in canvas pixels (0.60: windows wider than 16:9).
	var side_room := 0.0
	var _blur: Texture2D
	var _blur_id := ""
	const EDGE_SHADOW := 46.0

	func _draw() -> void:
		var shown := absf(get_global_transform_with_canvas().get_scale().y)
		var raster := clampf(snappedf(shown, 0.125), 0.25, 4096.0 / 1280.0)
		var tex := Scenery.painting_texture(scene_id, raster)
		_tex = tex
		if side_room > 0.5:
			_draw_sides(tex)
		if tex != null:
			draw_texture_rect(tex, Rect2(Vector2.ZERO, Vector2(1280, 900)), false)
		else:
			draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 900)), Color("#3a2a1c"))
		if side_room > 0.5:
			_draw_edge_shadows()

	## The sides of a wide window: the same painting, widened to fill it, blurred (a tiny copy drawn large) and dimmed,
	## so the scene seems to carry on out of focus instead of stopping at black bars.
	func _draw_sides(tex: Texture2D) -> void:
		var w := 1280.0 + side_room * 2.0
		var s := w / 1280.0
		var r := Rect2(-side_room, 900.0 - 900.0 * s, w, 900.0 * s)
		if tex == null:
			draw_rect(r, Color("#1e1610"))
			return
		if _blur == null or _blur_id != scene_id:
			var img := tex.get_image()
			img.resize(40, 28, Image.INTERPOLATE_BILINEAR)
			img.resize(160, 112, Image.INTERPOLATE_BILINEAR)
			_blur = ImageTexture.create_from_image(img)
			_blur_id = scene_id
		draw_texture_rect(_blur, r, false, Color(0.5, 0.45, 0.4))

	## A soft shadow just outside each edge of the painting, so the sharp scene sits in front of the blurred sides.
	func _draw_edge_shadows() -> void:
		var dark := Color(0.06, 0.04, 0.03, 0.7)
		var clear := Color(0.06, 0.04, 0.03, 0.0)
		var e := minf(EDGE_SHADOW, side_room)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(-e, 0), Vector2(-e, 900), Vector2(0, 900)]),
			PackedColorArray([dark, clear, clear, dark]))
		draw_polygon(PackedVector2Array([Vector2(1280, 0), Vector2(1280 + e, 0), Vector2(1280 + e, 900), Vector2(1280, 900)]),
			PackedColorArray([dark, clear, clear, dark]))


## A little parchment label at an exit ("◀ Garden"), with a padlock while the way is closed.
class ExitTag:
	extends Node2D
	var text := ""
	var locked := false
	var side := ""             ## "left", "right", or a door's side
	var home := Vector2.ZERO   ## where the sign hangs
	var exit: Dictionary = {}
	var hovered := false       ## the mouse is on this exit: the sign lights up and the door's opening glows
	var near := false          ## the hero stands at this door
	const CLICK_PAD := 10.0

	func set_hovered(on: bool) -> void:
		if hovered != on:
			hovered = on
			queue_redraw()

	func set_near(on: bool) -> void:
		if near != on:
			near = on
			queue_redraw()

	## The board itself, about its own middle.
	func board() -> Rect2:
		var s := UiKit.font("title").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16) + Vector2(20.0 + (16.0 if locked else 0.0), 10.0)
		return Rect2(-s / 2.0, s)

	func hit_rect() -> Rect2:
		var r := board().grow(CLICK_PAD)
		r.position += position
		return r

	func half_width() -> float:
		return UiKit.font("title").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x / 2.0 + 18.0

	func _draw() -> void:
		var f := UiKit.font("title")
		var s := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
		var pad := Vector2(10, 5)
		var r := board()
		if hovered and side == "door":
			var d: Array = exit["rect"]
			var way := Rect2(Vector2(float(d[0]), float(d[1])) - position, Vector2(float(d[2]), float(d[3])))
			for i in 6:
				draw_rect(way.grow(-i * 4.0), Color(1.0, 0.86, 0.5, 0.05))
			draw_rect(way, Color(1.0, 0.86, 0.5, 0.75), false, 2.0)
		draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.22))
		draw_rect(r, Color("#fff6dc") if hovered else Color("#efe2c2"))
		if hovered or near:
			draw_rect(r.grow(2.0), Color("#c8922e"), false, 4.0)
		draw_rect(r, Color("#5a4530"), false, 1.5)
		var col := Color("#6e5a42") if locked else Color("#9c3f1c")
		draw_string(f, Vector2(r.position.x + pad.x, r.position.y + pad.y + s.y * 0.78), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
		if locked:
			var lc := Vector2(r.end.x - pad.x - 6, r.position.y + r.size.y / 2.0 + 2)
			draw_arc(lc + Vector2(0, -5), 4, PI, TAU, 10, Color("#2e2318"), 1.8, true)
			draw_rect(Rect2(lc + Vector2(-6, -5), Vector2(12, 9)), Color("#6e5a42"))
