class_name ChessBoard
extends Control
## A small inked chessboard (0.73): the Prior's game in the story, and the same position over König Zark's last stand.
## Set `fen` to put up a position and call play() to move a man. While `ask` is on, the side to move can be moved by
## the player (click a man, then a square, or drag it); every try is sent out as `tried` and nothing moves by itself.

signal tried(move: String)

const LIGHT_SQ := Color("#ead9b2")
const DARK_SQ := Color("#b58a55")
const RIM := Color("#4a3522")
const MEN := "res://assets/art/ui/chess/%s%s.svg"

var fen := "":
	set(v):
		fen = v
		pos = ChessRules.parse(v) if v != "" else {}
		_picked = ""
		last_move = ""
		queue_redraw()
var pos: Dictionary = {}
var ask := false:
	set(v):
		ask = v
		_picked = ""
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if v else Control.CURSOR_ARROW
		queue_redraw()
var last_move := ""
var square := 40.0
var _picked := ""
var _over := ""
var _moving: Dictionary = {}   # {man, from, to, t}
var _tex: Dictionary = {}
var _tween: Tween


static func create(square_px: float, start_fen: String = "") -> ChessBoard:
	var b := ChessBoard.new()
	b.square = square_px
	b.custom_minimum_size = Vector2.ONE * b.side_px()
	b.size = b.custom_minimum_size
	b.fen = start_fen
	return b


func _rim() -> float:
	return roundf(square * 0.42)


func side_px() -> float:
	return square * 8.0 + 2.0 * _rim()


## Puts the man down on his new square. `seconds` 0 moves him at once.
func play(move: String, seconds: float = 0.45) -> void:
	if pos.is_empty() or move.length() < 4 or not (pos["men"] as Dictionary).has(move.substr(0, 2)):
		return
	var man := String(pos["men"][move.substr(0, 2)])
	pos = ChessRules.play(pos, move)
	last_move = move
	_picked = ""
	if _tween != null:
		_tween.kill()
	_moving = {}
	if seconds > 0.0 and is_inside_tree():
		_moving = {"man": man, "from": move.substr(0, 2), "to": move.substr(2, 2), "t": 0.0}
		_tween = create_tween()
		_tween.tween_method(func(t: float) -> void:
			_moving["t"] = t
			queue_redraw(), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)
		_tween.tween_callback(func() -> void:
			_moving = {}
			queue_redraw())
	Sfx.play("block", -14.0, 0.05, 1.5)
	queue_redraw()


func rect_of(s: String) -> Rect2:
	var a := ChessRules.at(s)
	return Rect2(Vector2(_rim() + a.x * square, _rim() + (7 - a.y) * square), Vector2.ONE * square)


func square_at(p: Vector2) -> String:
	var q := ((p - Vector2.ONE * _rim()) / square).floor()
	return ChessRules.sq(int(q.x), 7 - int(q.y))


func _gui_input(event: InputEvent) -> void:
	if not ask or pos.is_empty():
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		var s := square_at(mm.position)
		if s != _over:
			_over = s
			queue_redraw()
		return
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	var s := square_at(mb.position)
	if s == "":
		return
	var own := ChessRules.side_of(String((pos["men"] as Dictionary).get(s, ""))) == String(pos["turn"])
	if own:
		if mb.pressed:
			_picked = s
			Sfx.play("click", -10.0)
	elif _picked != "":   # a click on the square, or the end of a drag
		var move := _picked + s
		_picked = ""
		tried.emit(move)
	queue_redraw()


func _man_texture(man: String) -> Texture2D:
	var px := int(ceilf(square * 2.0))
	var key := "%s%d" % [man, px]
	if not _tex.has(key):
		var src: Texture2D = load(MEN % [ChessRules.side_of(man), man.to_upper()]) as Texture2D
		var img := src.get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]


func _draw() -> void:
	var side := side_px()
	draw_rect(Rect2(3, 4, side, side), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(0, 0, side, side), RIM)
	draw_rect(Rect2(1, 1, side - 2, side - 2), Color("#1b1815"), false, 2.0)
	var inner := Rect2(Vector2.ONE * _rim(), Vector2.ONE * square * 8.0)
	draw_rect(inner.grow(2.0), Color("#c9a25a"), false, 1.5)
	for f in 8:
		for r in 8:
			var s := ChessRules.sq(f, r)
			var rc := rect_of(s)
			var dark := (f + r) % 2 == 0
			draw_rect(rc, DARK_SQ if dark else LIGHT_SQ)
			if dark:   # hatched like a woodcut
				for k in 3:
					var o := square * (0.25 + 0.25 * k)
					draw_line(rc.position + Vector2(o, 1), rc.position + Vector2(1, o), Color("#6b4a28", 0.28), 1.0, true)
					draw_line(rc.position + Vector2(square - 1, square - o), rc.position + Vector2(square - o, square - 1), Color("#6b4a28", 0.28), 1.0, true)
			if last_move != "" and s in [last_move.substr(0, 2), last_move.substr(2, 2)]:
				draw_rect(rc, Color("#d8a62e", 0.38))
			if s == _picked:
				draw_rect(rc, Color("#c83e2b", 0.42))
			elif ask and s == _over and _picked != "":
				draw_rect(rc.grow(-1.5), Color("#c83e2b"), false, 2.0)
	draw_rect(inner, Color("#1b1815"), false, 1.5)
	if square >= 28.0:
		var font := UiKit.font("title")
		var fs := int(square * 0.27)
		for i in 8:
			var c := Color("#e8cf98")
			draw_string(font, Vector2(_rim() + i * square, side - _rim() * 0.28), ChessRules.FILES[i], HORIZONTAL_ALIGNMENT_CENTER, square, fs, c)
			draw_string(font, Vector2(0, _rim() + (7 - i) * square + square * 0.5 + fs * 0.36), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, _rim(), fs, c)
	if pos.is_empty():
		return
	for s: String in pos["men"]:
		if not _moving.is_empty() and s == String(_moving["to"]):
			continue
		draw_texture_rect(_man_texture(pos["men"][s]), rect_of(s), false)
	if not _moving.is_empty():
		var a := rect_of(String(_moving["from"]))
		var b := rect_of(String(_moving["to"]))
		draw_texture_rect(_man_texture(String(_moving["man"])), Rect2(a.position.lerp(b.position, float(_moving["t"])), a.size), false)
