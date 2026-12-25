class_name WorldMapView
extends Control
## The map (M): the screens you know as cards on a grid (data/maps.json "grid"), coloured by area and joined where you
## can walk between them. You know a screen once you have walked onto it, a townsperson has told you of it, or a quest
## you have begun goes there; the screens next to where you stand show faintly as "unexplored", and the rest stays
## blank. Shows where you are, who has a quest for you (! new, gold ? ready to hand in, grey ? under way), where a
## story fight waits, where foes roam, and which ways are still closed.

signal closed

const EDGE := Color("#6b5233")
const GOLD := Color("#e7c56f")
const TEXT := Color("#e8dcc8")
const MUTED := Color("#a89a86")

var c: CharacterData
var map_id := ""
## 0.66: each chapter has a board of its own ("board" in data/maps.json, "ch1" if none). A screen on two boards (the
## Eisenfurt quay and Duel Hall) gives its place on the other in "boards": {board: [x, y]}.
var board := "ch1"
const BOARD_NAMES := {"ch1": "Chapter 1", "ch2": "Chapter 2"}
var _board_node: Control


func _init(p_char: CharacterData, p_map_id: String) -> void:
	c = p_char
	map_id = p_map_id
	board = default_board()


## The board a screen sits on first.
static func board_of(m: Dictionary) -> String:
	return String(m.get("board", "ch1"))


## A screen's cell on the shown board, or null if it isn't on it.
func grid_of(m: Dictionary) -> Variant:
	if board_of(m) == board:
		return m["grid"]
	return (m.get("boards", {}) as Dictionary).get(board)


## The boards the map can show: the current screen's own, and every other chapter where the hero knows a screen.
func boards_here() -> Array:
	var db := GameDB.get_db()
	var own := board_of(db.get_map(map_id))
	var out := []
	for b: String in BOARD_NAMES:
		if b == own:
			out.append(b)
			continue
		for sid: String in db.maps:
			if board_of(db.maps[sid]) == b and c.map_known(sid):
				out.append(b)
				break
	return out


## The map opens on the current screen's own board; a screen that joins two chapters (Eisenfurt Quay) opens on the
## later one once the hero knows it.
func default_board() -> String:
	var here := GameDB.get_db().get_map(map_id)
	var pick := board_of(here)
	for b: String in boards_here():
		if (here.get("boards", {}) as Dictionary).has(b):
			pick = b
	return pick


func _ready() -> void:
	theme = UiKit.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.02, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var frame := PanelContainer.new()
	var sb := UiKit._box(Color("#14100d"), EDGE, 6, 14, 3)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 18
	frame.add_theme_stylebox_override("panel", sb)
	frame.custom_minimum_size = Vector2(1180, 600)
	center.add_child(frame)
	var v := UiKit.vbox(8)
	frame.add_child(v)
	var head := UiKit.hbox(12)
	var here := GameDB.get_db().get_map(map_id)
	var title := UiKit.label(String(here.get("name", "Map")), 28, GOLD)
	title.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(title)
	head.add_child(UiKit.label(String(here.get("area", "")), 16, MUTED))
	head.add_child(UiKit.spacer())
	var boards := boards_here()
	if boards.size() > 1:
		for b: String in boards:
			var btn := UiKit.button(String(BOARD_NAMES.get(b, b)), func():
				board = b
				_board_node.queue_redraw(), 130)
			head.add_child(btn)
	head.add_child(UiKit.button("Close (M)", func(): closed.emit(), 120))
	v.add_child(head)
	_board_node = Board.new(self)
	_board_node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_board_node)
	v.add_child(Legend.new())


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode in [KEY_M, KEY_ESCAPE]:
		closed.emit()
		get_viewport().set_input_as_handled()


## What a screen holds for the player right now: {"quest": "!"|"?"|"?-"|"", "fight": bool, "foes": bool}.
## "!" (a new quest) outranks "?" (ready to hand in), which outranks "?-" (under way).
func screen_marks(sid: String) -> Dictionary:
	var m := GameDB.get_db().get_map(sid)
	var quest := ""
	var rank := {"": 0, "?-": 1, "?": 2, "!": 3}
	for n: Dictionary in m.get("npcs", []):
		if n.get("speaker", "") == "" or not c.npc_present(n):
			continue
		var mk := c.quest_marker(String(n["speaker"]))
		if int(rank.get(mk, 0)) > int(rank[quest]):
			quest = mk
	return {"quest": quest, "fight": not c.active_spots(sid).is_empty(), "foes": not (m.get("foes", []) as Array).is_empty()}


## How a screen shows: "known" (a full card), "near" (next to where you stand, not explored: a faint outline) or ""
## (not shown).
func screen_state(sid: String) -> String:
	if grid_of(GameDB.get_db().get_map(sid)) == null:
		return ""
	if sid == map_id or c.map_known(sid):
		return "known"
	for e: Dictionary in GameDB.get_db().get_map(map_id).get("exits", []):
		if e["to"] == sid:
			return "near"
	for e: Dictionary in GameDB.get_db().get_map(sid).get("exits", []):
		if e["to"] == map_id:
			return "near"
	return ""


# --- the map's little icons, shared by the board and the legend

static func draw_quest(ci: CanvasItem, p: Vector2, mk: String) -> void:
	ci.draw_string(UiKit.font("title"), p + Vector2(0, 8), mk.substr(0, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
		Color("#9a9a9a") if mk == "?-" else GOLD)


static func draw_fight(ci: CanvasItem, p: Vector2) -> void:   # a sword on a red badge: a story fight waits here
	ci.draw_circle(p, 10.0, Color("#2a1f15"))
	ci.draw_circle(p, 9.0, Color("#9a3a24"))
	var blade := Color("#f2ead8")
	var hilt := Color("#e0b85a")
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7.5), p + Vector2(1.6, -5), p + Vector2(1.6, 2.5),
		p + Vector2(-1.6, 2.5), p + Vector2(-1.6, -5)]), blade)
	ci.draw_line(p + Vector2(-4.5, 3), p + Vector2(4.5, 3), hilt, 2.2, true)
	ci.draw_line(p + Vector2(0, 3), p + Vector2(0, 6.5), hilt, 2.2, true)
	ci.draw_circle(p + Vector2(0, 7), 1.4, hilt)


## A paw print: foes roam this screen.
static func draw_paw(ci: CanvasItem, p: Vector2) -> void:
	var col := Color("#c07a5a")
	ci.draw_circle(p + Vector2(0, 3), 4.0, col)
	for d: Vector2 in [Vector2(-5, -3), Vector2(-1.7, -6), Vector2(1.7, -6), Vector2(5, -3)]:
		ci.draw_circle(p + d, 1.7, col)


static func draw_here(ci: CanvasItem, p: Vector2, pulse: float) -> void:
	ci.draw_circle(p, 6 + pulse * 2, Color(GOLD, 0.35))
	ci.draw_circle(p, 5, GOLD)


class Legend:
	extends Control
	const ITEMS := [["here", "you are here"], ["!", "new quest"], ["?", "hand in"], ["?-", "quest under way"],
		["fight", "story fight"], ["paw", "foes roam here"], ["near", "not explored yet"], ["closed", "closed for now"]]

	func _init() -> void:
		custom_minimum_size = Vector2(1140, 24)

	func _draw() -> void:
		var font := UiKit.font("body")
		var x := 6.0
		var y := 12.0
		for it: Array in ITEMS:
			var p := Vector2(x + 8, y)
			match String(it[0]):
				"here":
					WorldMapView.draw_here(self, p, 0.5)
				"fight":
					WorldMapView.draw_fight(self, p)
				"paw":
					WorldMapView.draw_paw(self, p)
				"near":
					draw_rect(Rect2(p - Vector2(9, 6), Vector2(18, 12)), Color(MUTED, 0.7), false, 1.5)
				"closed":
					draw_line(p - Vector2(9, 0), p + Vector2(9, 0), Color("#8a4a3a"), 3.0, true)
				_:
					WorldMapView.draw_quest(self, p - Vector2(5, 0), String(it[0]))
			draw_string(font, Vector2(x + 22, y + 5), String(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)
			x += 22 + font.get_string_size(String(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24


class Board:
	extends Control
	const CELL := Vector2(124, 104)
	const CARD := Vector2(112, 70)
	var view: WorldMapView

	func _init(p_view: WorldMapView) -> void:
		view = p_view
		custom_minimum_size = Vector2(1140, 470)
		resized.connect(queue_redraw)

	func _process(_delta: float) -> void:
		queue_redraw()

	## 0.57: centre the screens that are drawn (known or next to a known one), not the whole grid: early on most
	## of the grid is unknown and the known part sat pressed into a corner of a big empty board.
	func _origin() -> Vector2:
		var db := GameDB.get_db()
		var lo := Vector2(INF, INF)
		var hi := -lo
		for sid: String in db.maps.keys():
			if view.screen_state(sid) == "":
				continue
			var g: Array = view.grid_of(db.maps[sid])
			lo = lo.min(Vector2(float(g[0]), float(g[1])))
			hi = hi.max(Vector2(float(g[0]), float(g[1])))
		if lo.x == INF:
			for m: Dictionary in db.maps.values():
				if view.grid_of(m) == null:
					continue
				var g: Array = view.grid_of(m)
				lo = lo.min(Vector2(float(g[0]), float(g[1])))
				hi = hi.max(Vector2(float(g[0]), float(g[1])))
		var span := (hi - lo + Vector2.ONE) * CELL
		return ((size - span) / 2.0 - lo * CELL).round()

	func _card(m: Dictionary, o: Vector2) -> Rect2:
		var g: Array = view.grid_of(m)
		return Rect2(o + Vector2(float(g[0]), float(g[1])) * CELL + (CELL - CARD) / 2.0, CARD)

	func _draw() -> void:
		var db := GameDB.get_db()
		var o := _origin()
		var font := UiKit.font("bold")
		# Paths between screens first.
		var state := {}
		for sid: String in db.maps.keys():
			state[sid] = view.screen_state(sid)
		for sid: String in db.maps.keys():
			var m: Dictionary = db.maps[sid]
			for e: Dictionary in m.get("exits", []):
				if not db.maps.has(e["to"]) or String(e["to"]) < sid:
					continue
				if state[sid] == "" or state[e["to"]] == "" or (state[sid] == "near" and state[e["to"]] == "near"):
					continue
				var a := _card(m, o).get_center()
				var b := _card(db.maps[e["to"]], o).get_center()
				var open := true
				for q in e.get("requires", []):
					if not view.c.quests_done.has(q):
						open = false
				# Neighbours join straight; screens further apart (the barge to Eisenfurt) take an elbow through the
				# gap between rows, so the path never runs across other cards.
				var ga: Array = view.grid_of(m)
				var gb: Array = view.grid_of(db.maps[e["to"]])
				var pts := PackedVector2Array([a, b])
				if absi(int(ga[0]) - int(gb[0])) + absi(int(ga[1]) - int(gb[1])) > 1:
					var gy := o.y + float(maxi(int(ga[1]), int(gb[1]))) * CELL.y
					pts = PackedVector2Array([a, Vector2(a.x, gy), Vector2(b.x, gy), b])
				draw_polyline(pts, Color("#6b5233") if open else Color("#5a2a20"), 6.0, true)
				draw_polyline(pts, Color("#c8a870") if open else Color("#8a4a3a"), 2.0, true)
				if not open:
					var mid := (pts[pts.size() / 2 - 1] + pts[pts.size() / 2]) / 2.0
					draw_rect(Rect2(mid - Vector2(7, 5), Vector2(14, 11)), Color("#8a4a3a"))
					draw_arc(mid + Vector2(0, -6), 5, PI, TAU, 10, Color("#8a4a3a"), 2.0, true)
		# Then the cards.
		var t := Time.get_ticks_msec() / 1000.0
		for sid: String in db.maps.keys():
			if state[sid] == "":   # not known, or on the other chapter's board
				continue
			var m: Dictionary = db.maps[sid]
			var r := _card(m, o)
			var col := Color(String(db.areas.get(m.get("area", ""), "#6a5a4a")))
			var here: bool = sid == view.map_id
			if state[sid] == "near":
				draw_rect(r, Color(0.08, 0.06, 0.05, 0.85))
				_dashed_rect(r, Color(col.lightened(0.1), 0.8))
				var q := "?  unexplored"
				var qw := font.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				draw_string(font, Vector2(r.get_center().x - qw / 2.0, r.get_center().y + 5), q, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MUTED)
				continue
			draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.4))
			draw_rect(r, col.darkened(0.45))
			draw_rect(Rect2(r.position, Vector2(r.size.x, 6)), col)
			draw_rect(r, GOLD if here else col.darkened(0.1), false, 3.0 if here else 1.5)
			var lines := _wrap(String(m.get("name", sid)), font, 13, r.size.x - 10)
			for i in lines.size():
				var w := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				draw_string(font, Vector2(r.get_center().x - w / 2.0, r.position.y + 24 + i * 15), lines[i],
					HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TEXT)
			var marks := view.screen_marks(sid)
			var mx := r.position.x + 10
			var my := r.end.y - 10
			if here:
				WorldMapView.draw_here(self, Vector2(r.end.x - 12, r.position.y + 16), 0.5 + 0.5 * sin(t * 4.0))
			if marks["quest"] != "":
				WorldMapView.draw_quest(self, Vector2(mx, my - 4), marks["quest"])
				mx += 16
			if marks["fight"]:
				WorldMapView.draw_fight(self, Vector2(mx + 7, my - 3))
				mx += 20
			if marks["foes"]:
				WorldMapView.draw_paw(self, Vector2(r.end.x - 14, my - 3))
		# Area names under their first card.
		var named := {}
		for sid: String in db.maps.keys():
			var m: Dictionary = db.maps[sid]
			var area := String(m.get("area", ""))
			if named.has(area) or state[sid] != "known":
				continue
			named[area] = true
			var r := _card(m, o)
			var col := Color(String(db.areas.get(area, "#6a5a4a")))
			var tw := UiKit.font("title").get_string_size(area, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_rect(Rect2(r.position + Vector2(-4, -24), Vector2(tw + 8, 20)), Color("#1a130d"))   # over a path below
			draw_string(UiKit.font("title"), r.position + Vector2(0, -8), area, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col.lightened(0.25))

	func _dashed_rect(r: Rect2, col: Color) -> void:
		var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
		for i in 4:
			draw_dashed_line(pts[i], pts[i + 1], col, 1.5, 6.0)

	static func _wrap(text: String, font: Font, fs: int, width: float) -> Array:
		var out: Array = []
		var line := ""
		for word in text.split(" "):
			var trial := word if line == "" else line + " " + word
			if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and line != "":
				out.append(line)
				line = word
			else:
				line = trial
		if line != "":
			out.append(line)
		return out
