class_name WorldMapView
extends Control
## The map (M): every screen as a card on a grid (data/maps.json "grid"), coloured by area and joined where you can
## walk between them. Shows where you are, who has a quest for you (! and ?), where a story fight waits, and which
## ways are still closed.

signal closed

const EDGE := Color("#6b5233")
const GOLD := Color("#e7c56f")
const TEXT := Color("#e8dcc8")
const MUTED := Color("#a89a86")

var c: CharacterData
var map_id := ""


func _init(p_char: CharacterData, p_map_id: String) -> void:
	c = p_char
	map_id = p_map_id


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
	head.add_child(UiKit.button("Close (M)", func(): closed.emit(), 120))
	v.add_child(head)
	var board := Board.new(self)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(board)
	var legend := UiKit.label("◉ you are here     !  new quest     ?  quest to continue     ⚔  story fight     ✕ foes about     red path: closed for now",
		14, MUTED)
	v.add_child(legend)


func _unhandled_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode in [KEY_M, KEY_ESCAPE]:
		closed.emit()
		get_viewport().set_input_as_handled()


## What a screen holds for the player right now: {"quest": "!"|"?"|"", "fight": bool, "foes": bool}.
func screen_marks(sid: String) -> Dictionary:
	var m := GameDB.get_db().get_map(sid)
	var quest := ""
	for n: Dictionary in m.get("npcs", []):
		if n.get("speaker", "") == "" or not c.npc_present(n):
			continue
		var mk := String(c.npc_quest(n["speaker"]).get("marker", ""))
		if mk == "!" or (mk == "?" and quest == ""):
			quest = mk
	return {"quest": quest, "fight": not c.active_spots(sid).is_empty(), "foes": not (m.get("foes", []) as Array).is_empty()}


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

	func _origin() -> Vector2:
		var cols := 0
		var rows := 0
		for m: Dictionary in GameDB.get_db().maps.values():
			cols = maxi(cols, int(m["grid"][0]) + 1)
			rows = maxi(rows, int(m["grid"][1]) + 1)
		return (size - Vector2(cols, rows) * CELL) / 2.0

	func _card(m: Dictionary, o: Vector2) -> Rect2:
		var g: Array = m["grid"]
		return Rect2(o + Vector2(float(g[0]), float(g[1])) * CELL + (CELL - CARD) / 2.0, CARD)

	func _draw() -> void:
		var db := GameDB.get_db()
		var o := _origin()
		var font := UiKit.font("bold")
		# Paths between screens first.
		for sid: String in db.maps.keys():
			var m: Dictionary = db.maps[sid]
			for e: Dictionary in m.get("exits", []):
				if not db.maps.has(e["to"]) or String(e["to"]) < sid:
					continue
				var a := _card(m, o).get_center()
				var b := _card(db.maps[e["to"]], o).get_center()
				var open := true
				for q in e.get("requires", []):
					if not view.c.quests_done.has(q):
						open = false
				draw_line(a, b, Color("#6b5233") if open else Color("#5a2a20"), 6.0, true)
				draw_line(a, b, Color("#c8a870") if open else Color("#8a4a3a"), 2.0, true)
				if not open:
					var mid := (a + b) / 2.0
					draw_rect(Rect2(mid - Vector2(7, 5), Vector2(14, 11)), Color("#8a4a3a"))
					draw_arc(mid + Vector2(0, -6), 5, PI, TAU, 10, Color("#8a4a3a"), 2.0, true)
		# Then the cards.
		var t := Time.get_ticks_msec() / 1000.0
		for sid: String in db.maps.keys():
			var m: Dictionary = db.maps[sid]
			var r := _card(m, o)
			var col := Color(String(db.areas.get(m.get("area", ""), "#6a5a4a")))
			var here: bool = sid == view.map_id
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
				var pulse := 0.5 + 0.5 * sin(t * 4.0)
				draw_circle(Vector2(r.end.x - 12, r.position.y + 16), 6 + pulse * 2, Color(GOLD, 0.35))
				draw_circle(Vector2(r.end.x - 12, r.position.y + 16), 5, GOLD)
			if marks["quest"] != "":
				draw_string(UiKit.font("title"), Vector2(mx, my + 4), marks["quest"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
					GOLD if marks["quest"] == "!" else Color("#cfd8e0"))
				mx += 16
			if marks["fight"]:
				var p := Vector2(mx + 7, my - 3)
				for s: float in [-1.0, 1.0]:
					draw_line(p + Vector2(-6 * s, 6), p + Vector2(6 * s, -6), Color("#e05a3a"), 2.5, true)
				mx += 20
			if marks["foes"]:
				var p2 := Vector2(r.end.x - 14, my - 3)
				draw_line(p2 + Vector2(-4, -4), p2 + Vector2(4, 4), Color("#b06a5a"), 2.0, true)
				draw_line(p2 + Vector2(-4, 4), p2 + Vector2(4, -4), Color("#b06a5a"), 2.0, true)
		# Area names under their first card.
		var named := {}
		for sid: String in db.maps.keys():
			var m: Dictionary = db.maps[sid]
			var area := String(m.get("area", ""))
			if named.has(area):
				continue
			named[area] = true
			var r := _card(m, o)
			var col := Color(String(db.areas.get(area, "#6a5a4a")))
			draw_string(UiKit.font("title"), r.position + Vector2(0, -8), area, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col.lightened(0.25))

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
