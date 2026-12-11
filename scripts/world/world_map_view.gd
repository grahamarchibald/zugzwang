class_name WorldMapView
extends Control
## The map (M): "Area" draws the current map with you, people, quest markers, battle spots, foes and exits;
## "Region" lays out every map, how the exits connect them, and where you are.

signal closed

const TILE_COLORS := {
	".": "#4f5f36", ",": "#55653a", "\"": "#43532f", "=": "#8c7a54", "#": "#7b766b", ":": "#a28f63", "w": "#9b8742",
	"d": "#716c42", "~": "#2f506c", "b": "#7a5a36", "^": "#4b4037", "T": "#2c3b23", "Y": "#25341f", "B": "#34462b",
	"f": "#4c4239", "X": "#1d1814", "k": "#4a4652", "W": "#1d1b22",
	"s": "#24465c", "q": "#7d7462", "p": "#6a4e30", "r": "#5a4c3c", "n": "#8a8070",
}
const ZONE_COLORS := {"thornvale": Color("#58703c"), "dustreach": Color("#8c6a35")}
const EDGE := Color("#6b5233")
const GOLD := Color("#e7c56f")
const TEXT := Color("#e8dcc8")
const MUTED := Color("#a89a86")

var c: CharacterData
var map_id := ""
var player_tile := Vector2.ZERO
var pins: Array = []
var exits: Array = []


func _init(p_char: CharacterData, p_map_id: String, p_player_tile: Vector2, p_pins: Array, p_exits: Array) -> void:
	c = p_char
	map_id = p_map_id
	player_tile = p_player_tile
	pins = p_pins
	exits = p_exits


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
	frame.custom_minimum_size = Vector2(1180, 640)
	center.add_child(frame)
	var v := UiKit.vbox(8)
	frame.add_child(v)
	var head := UiKit.hbox(12)
	var title := UiKit.label(GameDB.get_db().get_map(map_id).get("name", "Map"), 28, GOLD)
	title.add_theme_font_override("font", UiKit.font("title"))
	head.add_child(title)
	head.add_child(UiKit.label(String(GameDB.get_db().get_map(map_id).get("zone", "")).capitalize(), 16, MUTED))
	head.add_child(UiKit.spacer())
	head.add_child(UiKit.button("Close (M)", func(): closed.emit(), 120))
	v.add_child(head)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tabs)
	var area := AreaMap.new(self)
	area.name = "Area"
	tabs.add_child(area)
	var region := RegionMap.new(self)
	region.name = "Region"
	tabs.add_child(region)
	v.add_child(_legend())


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode in [KEY_M, KEY_ESCAPE]:
		closed.emit()
		get_viewport().set_input_as_handled()


func _legend() -> Control:
	var row := UiKit.hbox(18)
	for pair in [["you", "You"], ["!", "New quest"], ["?", "Quest to continue"], ["fight", "Story battle"],
			["roamer", "Roaming foe"], ["exit", "Way out"], ["locked", "Closed for now"]]:
		var item := UiKit.hbox(6)
		var sw := Swatch.new()
		sw.kind = pair[0]
		item.add_child(sw)
		item.add_child(UiKit.label(pair[1], 13, MUTED))
		row.add_child(item)
	return row


## Draws one pin kind at `p` (shared by the area map and the legend).
static func draw_pin(ci: CanvasItem, p: Vector2, kind: String, r: float) -> void:
	var ink := Color("#120d0a")
	match kind:
		"you":
			ci.draw_circle(p, r * 1.5, Color(GOLD, 0.25))
			ci.draw_circle(p, r + 1.5, ink)
			ci.draw_circle(p, r, GOLD)
			ci.draw_circle(p, r * 0.45, Color("#fff4d0"))
		"!", "?":
			ci.draw_circle(p, r + 1.5, ink)
			ci.draw_circle(p, r, GOLD if kind == "!" else Color("#cfd3d6"))
			var f := UiKit.font("bold")
			var fs := int(r * 1.6)
			var ts := f.get_string_size(kind, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			ci.draw_string(f, p + Vector2(-ts.x / 2.0, ts.y * 0.32), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		"fight":
			ci.draw_circle(p, r + 2.0, ink)
			ci.draw_circle(p, r + 0.5, Color("#b5362c"))
			for s in [-1.0, 1.0]:
				ci.draw_line(p + Vector2(-r * 0.6 * s, -r * 0.6), p + Vector2(r * 0.6 * s, r * 0.6), Color("#f6ead0"), 2.0, true)
		"roamer":
			ci.draw_circle(p, r * 0.75 + 1.5, ink)
			ci.draw_circle(p, r * 0.75, Color("#d0583c"))
		"npc":
			ci.draw_circle(p, r * 0.65 + 1.5, ink)
			ci.draw_circle(p, r * 0.65, Color("#8fb0d0"))
		"exit", "locked":
			var col := Color("#e7c56f") if kind == "exit" else Color("#7d6e5c")
			var pts := PackedVector2Array([p + Vector2(-r, -r * 0.6), p + Vector2(r, 0), p + Vector2(-r, r * 0.6)])
			ci.draw_colored_polygon(pts, col)
			ci.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), ink, 1.5, true)


class Swatch:
	extends Control
	var kind := ""

	func _init() -> void:
		custom_minimum_size = Vector2(20, 20)

	func _draw() -> void:
		WorldMapView.draw_pin(self, size / 2.0, kind, 7.0)


class AreaMap:
	extends Control
	## The current map, tile by tile, with buildings, exits and pins.
	var view: WorldMapView
	var _t := 0.0

	func _init(p_view: WorldMapView) -> void:
		view = p_view
		clip_contents = true

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var m := GameDB.get_db().get_map(view.map_id)
		var rows: Array = m.get("rows", [])
		if rows.is_empty():
			return
		var w := String(rows[0]).length()
		var h := rows.size()
		var k := minf((size.x - 20.0) / w, (size.y - 20.0) / h)
		var o := (size - Vector2(w, h) * k) / 2.0
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1b1511"))
		draw_rect(Rect2(o - Vector2(6, 6), Vector2(w, h) * k + Vector2(12, 12)), Color("#0e0b09"))
		for y in h:
			var row := String(rows[y])
			for x in row.length():
				var col := Color(WorldMapView.TILE_COLORS.get(row[x], "#4f5f36"))
				# A little painterly noise so big fields don't look flat.
				var n := fmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)
				col = col.lightened(absf(n) * 0.06)
				draw_rect(Rect2(o + Vector2(x, y) * k, Vector2(k + 0.6, k + 0.6)), col)
		for p in m.get("props", []):
			var fp := Prop.footprint(p)
			if fp.size == Vector2i.ZERO:
				continue
			var r := Rect2(o + Vector2(fp.position) * k, Vector2(fp.size) * k)
			var building := fp.size.x >= 3 and fp.size.y >= 2
			draw_rect(r, Color("#6b3a2a") if building else Color("#3b3026"))
			draw_rect(r, Color("#120d0a"), false, 1.5)
			if building:
				draw_line(r.position + Vector2(0, r.size.y * 0.5), r.end - Vector2(0, r.size.y * 0.5), Color("#8a4c36"), 2.0)
		var f := UiKit.font("title")
		for e in view.exits:
			var at: Array = e["at"]
			var er := Rect2(o + Vector2(int(at[0]), int(at[1])) * k, Vector2(int(e["w"]), int(e["h"])) * k)
			var p := er.get_center()
			WorldMapView.draw_pin(self, p, "exit" if e["open"] else "locked", maxf(k * 0.55, 7.0))
			var label: String = e["label"] if e["label"] != "" else GameDB.get_db().get_map(e["to"]).get("name", e["to"])
			var ts := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
			var lp := p + Vector2(-ts.x / 2.0, -k * 0.9)
			lp.x = clampf(lp.x, o.x + 4, o.x + w * k - ts.x - 4)
			lp.y = clampf(lp.y, o.y + 16, o.y + h * k - 4)
			draw_string_outline(f, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color("#0e0b09"))
			draw_string(f, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD if e["open"] else Color("#9a8b73"))
		for pin in view.pins:
			var p: Vector2 = o + (pin["pos"] as Vector2) * k + Vector2(0, -k * 0.3)
			var kind: String = pin["kind"]
			if kind == "spot":
				kind = "fight"
			elif kind == "npc" and pin["marker"] in ["!", "?"]:
				kind = pin["marker"]
			WorldMapView.draw_pin(self, p, kind, maxf(k * 0.42, 6.0))
			if pin["kind"] == "npc" and pin["name"] != "" and pin["marker"] in ["!", "?"]:
				var ts := f.get_string_size(pin["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
				var lp2 := p + Vector2(-ts.x / 2.0, k * 0.95 + 8)
				draw_string_outline(f, lp2, pin["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color("#0e0b09"))
				draw_string(f, lp2, pin["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TEXT)
		var pp := o + view.player_tile * k + Vector2(0, -k * 0.3)
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		draw_arc(pp, maxf(k * 0.5, 7.0) * (1.6 + pulse * 0.6), 0, TAU, 24, Color(GOLD, 0.5 * (1.0 - pulse * 0.5)), 2.0, true)
		WorldMapView.draw_pin(self, pp, "you", maxf(k * 0.5, 7.0))


class RegionMap:
	extends Control
	## Every map as a node, laid out from the directions of the exits between them.
	var view: WorldMapView
	var _pos: Dictionary = {}   # map id -> Vector2 (grid units)

	func _init(p_view: WorldMapView) -> void:
		view = p_view
		_pos = layout()

	## Places maps on a grid by walking the exits: an exit on the west edge puts its target to the west, and so on.
	## Exits inside a map (caves, crypt stairs) go down and to the right.
	static func layout() -> Dictionary:
		var maps: Dictionary = GameDB.get_db().maps
		var ids: Array = maps.keys()
		var pos := {}
		if ids.is_empty():
			return pos
		pos[ids[0]] = Vector2.ZERO
		var queue: Array = [ids[0]]
		while not queue.is_empty():
			var id: String = queue.pop_front()
			var m: Dictionary = maps[id]
			var rows: Array = m.get("rows", [""])
			var w := String(rows[0]).length()
			var h := rows.size()
			for e in m.get("exits", []):
				var to: String = e["to"]
				if pos.has(to) or not maps.has(to):
					continue
				var at: Array = e["at"]
				var d := Vector2(1, 1)   # an exit inside the map: a cave mouth or crypt stairs
				if int(at[0]) == 0:
					d = Vector2(-1, 0)
				elif int(at[0]) + int(e.get("w", 1)) >= w:
					d = Vector2(1, 0)
				elif int(at[1]) == 0:
					d = Vector2(0, -1)
				elif int(at[1]) + int(e.get("h", 1)) >= h:
					d = Vector2(0, 1)
				# First free cell: the exit's own direction, then its neighbours, then further out.
				var tries: Array = [d] if d != Vector2(1, 1) else [Vector2(1, 0), Vector2(1, -1), Vector2(0, -1), Vector2(1, 1)]
				tries += [Vector2(d.x + d.y, d.y - d.x), Vector2(d.x - d.y, d.y + d.x), d * 2]
				var p: Vector2 = pos[id] + d
				for t in tries:
					if not (pos[id] + t) in pos.values():
						p = pos[id] + t
						break
				while p in pos.values():
					p += Vector2(0, 1) if d.y == 0 else Vector2(1, 0)
				pos[to] = p
				queue.append(to)
		for id: String in ids:
			if not pos.has(id):
				pos[id] = Vector2(pos.size(), 3)
		return pos

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1b1511"))
		if _pos.is_empty():
			return
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p in _pos.values():
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
		var span := hi - lo + Vector2.ONE
		var cell := Vector2(minf(size.x / span.x, 230.0), minf(size.y / span.y, 150.0))
		var origin := (size - span * cell) / 2.0
		var centre := func(id: String) -> Vector2: return origin + ((_pos[id] as Vector2) - lo + Vector2(0.5, 0.5)) * cell
		var db := GameDB.get_db()
		var drawn := {}
		for id: String in _pos.keys():
			for e in db.get_map(id).get("exits", []):
				var key := [id, e["to"]] if id < e["to"] else [e["to"], id]
				if drawn.has(str(key)) or not _pos.has(e["to"]):
					continue
				drawn[str(key)] = true
				var open := true
				for q in e.get("requires", []):
					open = open and view.c.quests_done.has(q)
				var a: Vector2 = centre.call(id)
				var b: Vector2 = centre.call(e["to"])
				draw_line(a, b, Color(0, 0, 0, 0.6), 9.0, true)
				draw_line(a, b, Color("#c9a36a") if open else Color("#5a4a3a"), 5.0 if open else 3.0, true)
		var f := UiKit.font("title")
		for id: String in _pos.keys():
			var m := db.get_map(id)
			var p: Vector2 = centre.call(id)
			var r := Rect2(p - Vector2(88, 34), Vector2(176, 68))
			var here := id == view.map_id
			var zc: Color = WorldMapView.ZONE_COLORS.get(m.get("zone", ""), Color("#5a5048"))
			if m.get("dark", false):
				zc = zc.darkened(0.45)
			draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.5))
			draw_rect(r, zc.darkened(0.35))
			draw_rect(r.grow(-4), zc.darkened(0.1))
			draw_rect(r, GOLD if here else Color("#120d0a"), false, 4.0 if here else 2.0)
			var title: String = m.get("name", id)
			var fs := 16
			var ts := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			if ts.x > r.size.x - 12:
				fs = 13
				ts = f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			draw_string_outline(f, p + Vector2(-ts.x / 2.0, 2), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color("#0e0b09"))
			draw_string(f, p + Vector2(-ts.x / 2.0, 2), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TEXT)
			var sub := String(m.get("zone", "")).capitalize()
			var ss := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			draw_string(f, p + Vector2(-ss.x / 2.0, 22), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(TEXT, 0.7))
			var badge := _badge(id)
			if badge != "":
				WorldMapView.draw_pin(self, r.position + Vector2(r.size.x - 6, 6), badge, 10.0)
			if here:
				var yt := "You are here"
				var ys := f.get_string_size(yt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
				draw_string_outline(f, p + Vector2(-ys.x / 2.0, -42), yt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color("#0e0b09"))
				draw_string(f, p + Vector2(-ys.x / 2.0, -42), yt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD)

	## "fight" if a story battle waits on this map, "!" / "?" if someone there has a quest for you.
	func _badge(id: String) -> String:
		if not view.c.active_spots(id).is_empty():
			return "fight"
		var best := ""
		for entry in GameDB.get_db().get_map(id).get("npcs", []):
			if not view.c.npc_present(entry):
				continue
			var mk: String = view.c.npc_quest(entry.get("speaker", "")).get("marker", "")
			if mk == "!":
				return "!"
			if mk == "?":
				best = "?"
		return best
