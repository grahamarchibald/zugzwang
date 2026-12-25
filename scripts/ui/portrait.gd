class_name Portrait
extends Control
## A round head-and-shoulders portrait for the dialogue box (0.58): the speaker's own painted figure, as they stand
## in the world, framed in the gilt medallion. Falls back to the letter medallion for someone with no figure, and to
## the quill for the narrator.
##
## Where a speaker's figure comes from (look_for): a "look" on the speaker in data/story.json, else the "look" of
## their NPC in data/maps.json, else the foe named by the speaker's "enemy".

const RADIUS := 54.0
const WINDOW := 0.82   ## the picture's share of the radius, inside the gilt rings
const VIEW_PX := 192   ## the offscreen picture is painted at about twice the window's size, for crisp edges
const TALL_HATS := ["captain", "hat", "crown_helm"]

var mode := "quill"    ## "quill", "letter" or "figure"
var letter := ""
var color := Color("#8a6a4a")
var figure: ArtFigure
var _key := ""
var _window: Control
var _view: SubViewport   ## the figure is painted here, then drawn into the round window (a clean circular cut)
var _holder: Node2D
var _fit_wait := 0
static var _npc_looks: Dictionary = {}


func _init() -> void:
	custom_minimum_size = Vector2(110, 110)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window = Control.new()
	_window.name = "Window"
	_window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.draw.connect(_draw_window)
	add_child(_window)
	_view = SubViewport.new()
	_view.name = "View"
	_view.transparent_bg = true
	_view.size = Vector2i(VIEW_PX, VIEW_PX)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	add_child(_view)
	_holder = Node2D.new()
	_view.add_child(_holder)
	var rim := Control.new()
	rim.name = "Rim"
	rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.draw.connect(func() -> void: rim.draw_arc(size / 2.0, RADIUS * WINDOW, 0, TAU, 64, UiKit.TEXT, 2.0, true))
	add_child(rim)
	resized.connect(_fit)


## Where `speaker_id`'s figure comes from: {"look": {...}}, {"enemy": id}, or {} for none.
static func look_for(speaker_id: String) -> Dictionary:
	if speaker_id == "" or speaker_id == "narrator":
		return {}
	var db := GameDB.get_db()
	var sp := db.get_speaker(speaker_id)
	if sp.get("look", null) is Dictionary:
		return {"look": sp["look"]}
	if _npc_looks.is_empty():
		for m: Dictionary in db.maps.values():
			for n: Dictionary in m.get("npcs", []):
				var sid := String(n.get("speaker", ""))
				if sid != "" and n.get("look", null) is Dictionary and not _npc_looks.has(sid):
					_npc_looks[sid] = n["look"]
	if _npc_looks.has(speaker_id):
		return {"look": _npc_looks[speaker_id]}
	var foe := String(sp.get("enemy", ""))
	if foe != "" and not db.get_enemy(foe).is_empty():
		return {"enemy": foe}
	return {}


## A figure for a look_for() result (null for {}).
static func figure_for(src: Dictionary) -> ArtFigure:
	if src.get("look", null) is Dictionary:
		return ArtFigure.humanoid(src["look"])
	if src.has("enemy"):
		var db := GameDB.get_db()
		return ArtFigure.for_fighter(Fighter.from_enemy(db.get_enemy(String(src["enemy"])), 1, "e", 1))
	return null


func show_quill() -> void:
	_set_mode("quill", "", color, {})


func show_letter(p_letter: String, p_color: Color) -> void:
	_set_mode("letter", p_letter, p_color, {})


## The figure from `src` (a look_for() result); the letter medallion if there is none.
func show_source(src: Dictionary, p_letter: String, p_color: Color) -> void:
	_set_mode("figure" if not src.is_empty() else "letter", p_letter, p_color, src)


func _set_mode(p_mode: String, p_letter: String, p_color: Color, src: Dictionary) -> void:
	var key := "%s|%s|%s" % [p_mode, JSON.stringify(src), p_letter]
	mode = p_mode
	letter = p_letter
	color = p_color
	if key != _key:
		_key = key
		if figure != null:
			figure.queue_free()
			figure = null
		if mode == "figure":
			figure = figure_for(src)
			if figure == null:
				mode = "letter"
			else:
				_holder.add_child(figure)
				_holder.visible = false   # shown once it has been placed (its joints exist only after _ready)
				_fit_wait = 2
				set_process(true)
	queue_redraw()
	_window.queue_redraw()


func _process(_delta: float) -> void:
	if mode == "figure":
		_window.queue_redraw()   # the figure breathes; keep the picture live
	if _fit_wait <= 0:
		return
	_fit_wait -= 1
	if _fit_wait == 0:
		_fit()
		_holder.visible = true


## Scale and place the figure so its head and shoulders fill the window.
func _fit() -> void:
	if figure == null or not figure.is_inside_tree():
		return
	var h := maxf(figure.height(), 40.0)
	var head := figure.joint("head")
	var at := Vector2(0, -h * 0.82)
	if head != null:
		at = figure.to_local(head.global_position) + Vector2(0, -h * 0.02)
	# A person's head and shoulders; a creature (kobold, draugr) a little wider, so its stooped head and face show.
	var k := float(VIEW_PX) / (h * (0.37 if figure.rig_id == "humanoid" else 0.6))
	_holder.scale = Vector2(k, k)
	# The head sits about the middle, so the shoulders show below it; a tall hat moves everyone down a little more,
	# so its crown stays inside the frame.
	var drop := 0.03 + (0.07 if String(figure.appearance.get("helm", "none")) in TALL_HATS else 0.0)
	_holder.position = Vector2(VIEW_PX, VIEW_PX) / 2.0 + Vector2(0, VIEW_PX * drop) - at * k
	_window.queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	draw_circle(c, RADIUS, UiKit.TEXT)
	draw_circle(c, RADIUS - 3, Color("#c9a24f"))
	draw_circle(c, RADIUS * 0.86, UiKit.TEXT)


func _draw_window() -> void:
	var c := size / 2.0
	var r := RADIUS * WINDOW
	match mode:
		"figure":
			_window.draw_circle(c, r, color.lerp(Color("#efe2c2"), 0.7))
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in 48:
				var d := Vector2.from_angle(TAU * i / 48.0)
				pts.append(c + d * r)
				uvs.append(Vector2(0.5, 0.5) + d * 0.5)
			if _holder.visible:
				_window.draw_colored_polygon(pts, Color.WHITE, uvs, _view.get_texture())
		"letter":
			_window.draw_circle(c, r, color.darkened(0.25))
			_window.draw_circle(c + Vector2(-r * 0.25, -r * 0.3), r * 0.46, Color(1, 1, 1, 0.12))
			var f := UiKit.font("title")
			var fs := int(RADIUS * 0.85)
			var sz := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var at := c + Vector2(-sz.x / 2.0, sz.y * 0.32)
			_window.draw_string_outline(f, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, UiKit.TEXT)
			_window.draw_string(f, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#f6ead0"))
		_:
			_window.draw_circle(c, r, Color("#e2cfa3"))
			_window.draw_line(c + Vector2(-20, 22), c + Vector2(18, -24), UiKit.TEXT, 3.0, true)
			_window.draw_colored_polygon(PackedVector2Array([c + Vector2(18, -24), c + Vector2(1, -7), c + Vector2(24, -12)]),
				UiKit.ACCENT)
