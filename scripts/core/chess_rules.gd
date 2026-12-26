class_name ChessRules
extends RefCounted
## Just enough chess for the boards in the story (0.73) and, later, puzzles: positions from FEN, legal moves (with
## promotion, without castling or en passant) and playing one. A position is {"men": {"e6": "K", ...}, "turn": "w"};
## capital letters are White, as in FEN. Moves are written "d8c7", promotions "d7d8Q".

const START := "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w"
const FILES := "abcdefgh"
const SLIDES := {"R": [[1, 0], [-1, 0], [0, 1], [0, -1]], "B": [[1, 1], [1, -1], [-1, 1], [-1, -1]]}
const LEAPS := [[1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1]]


static func parse(fen: String) -> Dictionary:
	var men := {}
	var parts := fen.split(" ")
	var rows := parts[0].split("/")
	for r in rows.size():
		var f := 0
		for ch in rows[r]:
			if ch.is_valid_int():
				f += int(ch)
			else:
				men[sq(f, 7 - r)] = ch
				f += 1
	return {"men": men, "turn": parts[1] if parts.size() > 1 else "w"}


static func sq(f: int, r: int) -> String:
	return FILES[f] + str(r + 1) if f >= 0 and f < 8 and r >= 0 and r < 8 else ""


static func at(s: String) -> Vector2i:
	return Vector2i(FILES.find(s[0]), int(s[1]) - 1)


static func side_of(man: String) -> String:
	return "" if man == "" else ("w" if man == man.to_upper() else "b")


## The position after `move` (which is not checked).
static func play(pos: Dictionary, move: String) -> Dictionary:
	var men: Dictionary = (pos["men"] as Dictionary).duplicate()
	var man := String(men.get(move.substr(0, 2), ""))
	men.erase(move.substr(0, 2))
	if move.length() > 4:
		man = move[4].to_upper() if side_of(man) == "w" else move[4].to_lower()
	men[move.substr(2, 2)] = man
	return {"men": men, "turn": "b" if pos["turn"] == "w" else "w"}


## Every square the man on `from` bears on (pawns: the squares they take on).
static func _reach(men: Dictionary, from: String) -> Array:
	var man := String(men[from])
	var kind := man.to_upper()
	var a := at(from)
	var out: Array = []
	if kind == "P":
		var up := 1 if side_of(man) == "w" else -1
		for d in [-1, 1]:
			out.append(sq(a.x + d, a.y + up))
	elif kind == "N":
		for d: Array in LEAPS:
			out.append(sq(a.x + int(d[0]), a.y + int(d[1])))
	else:
		var dirs: Array = []
		if kind != "B":
			dirs.append_array(SLIDES["R"])
		if kind != "R":
			dirs.append_array(SLIDES["B"])
		for d: Array in dirs:
			for n in range(1, 2 if kind == "K" else 8):
				var s := sq(a.x + int(d[0]) * n, a.y + int(d[1]) * n)
				if s == "":
					break
				out.append(s)
				if men.has(s):
					break
	return out.filter(func(s: String) -> bool: return s != "")


static func in_check(pos: Dictionary, side: String) -> bool:
	var men: Dictionary = pos["men"]
	var king: Variant = men.find_key("K" if side == "w" else "k")
	if king == null:
		return false
	for s: String in men:
		if side_of(men[s]) != side and _reach(men, s).has(king):
			return true
	return false


## The legal moves of the side to move, or only those of the man on `from`.
static func moves(pos: Dictionary, from: String = "") -> Array:
	var men: Dictionary = pos["men"]
	var side: String = pos["turn"]
	var out: Array = []
	for s: String in men:
		if side_of(men[s]) != side or (from != "" and s != from):
			continue
		var targets := _reach(men, s)
		if String(men[s]).to_upper() == "P":
			var a := at(s)
			var up := 1 if side == "w" else -1
			targets = targets.filter(func(t: String) -> bool: return men.has(t))
			if not men.has(sq(a.x, a.y + up)):
				targets.append(sq(a.x, a.y + up))
				if a.y == (1 if side == "w" else 6) and not men.has(sq(a.x, a.y + 2 * up)):
					targets.append(sq(a.x, a.y + 2 * up))
		for t: String in targets:
			if t == "" or side_of(String(men.get(t, ""))) == side:
				continue
			if in_check(play(pos, s + t), side):
				continue
			if String(men[s]).to_upper() == "P" and t[1] in ["1", "8"]:
				for k in ["Q", "R", "B", "N"]:
					out.append(s + t + k)
			else:
				out.append(s + t)
	return out
