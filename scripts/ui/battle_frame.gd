class_name BattleFrame
extends RefCounted
## 0.70.1: where a battle's fighters stand and how its painting is framed round them.

const CANVAS := Vector2(1280, 900)
## How far the battle's painting bleeds past the field's edges (battle.gd SHAKE_MAX + 1).
const BLEED := 8.0


## Where the fighters stand, as fractions of the field's width: [you, the leader, the others...]. 0.70.1: a group
## keeps clear of the foe panels stacked down the right edge, so the last foe's head is not hidden under them.
static func fighter_spots(foes: int) -> Array:
	match foes:
		1:
			return [0.33, 0.67]
		2:
			return [0.26, 0.6, 0.77]
		_:
			return [0.24, 0.55, 0.67, 0.79]


## The x of a fighter spot: a fraction of a 16:9 band centred in the field (0.70.1: on an ultrawide window the fighters
## used to spread to its edges, onto props the painting has off to the sides and under the foe panels).
static func spot_x(frac: float, w: float, h: float) -> float:
	var band := minf(w, h * 16.0 / 9.0)
	return w * 0.5 + (frac - 0.5) * band


## 0.70.1: battle-only paintings whose stand line is on a prop (the crypt's plinths, the kiln mounds, the meadow's
## bank) or whose fighters stand in a tree trunk: the floor row and view to use instead.
const BACKDROP_FRAMES := {
	"crypt": {"stand": 712.0},
	"kilns": {"stand": 748.0},
	"meadow": {"stand": 690.0},
	"fields": {"stand": 650.0, "zoom": 1.18, "cx": 548.0},
}


## 0.70.1: how a battle frames its painting: {zoom, stand, cx} for Scenery, or {} for a battle backdrop's own framing.
## A fight on an exploration screen's painting stands on that screen's floor, at the screen's own scale: before, the
## painting was pinned to cover the whole window, so its floor sat under the action bar and the fighters' feet landed
## on whatever was painted higher up (boats, crates, a bell, a crater's rim). The feet go near the front of the floor,
## on the first row (going forward), with the view slid least from the centre, where no group of up to `foes` stands in a
## painted prop (the screen's no_walk shapes). A screen's maps.json "battle" can fix the row ("stand") or the view
## ("cx"), or scale the zoom ("zoom").
static func frame(scene: String, k: float, size: Vector2 = Vector2(1280, 720), feet: float = 445.0,
		low: float = 535.0, foes: int = 1) -> Dictionary:
	var m: Dictionary = GameDB.get_db().maps.get(scene, {})
	if m.is_empty() or not Scenery.has_screen_painting(scene):
		return BACKDROP_FRAMES.get(scene, {}).duplicate()
	var fl: Array = m.get("floor", [40, 640, 1240, 790])
	var bt: Dictionary = m.get("battle", {})
	var fig := float(m.get("fig_scale", 1.0))
	var cx := float(bt.get("cx", 640.0))
	var walk := Walkable.from_map(m)
	var base := float(bt.get("stand", float(fl[3]) - 34.0))
	var rows: Array = [base]
	if not bt.has("stand"):
		var r := base + 6.0
		while r <= float(fl[3]) - 6.0:
			rows.append(r)
			r += 6.0
	# The view slides left or right of the screen's centre (nearest first) unless the screen fixes it.
	var views: Array = [cx]
	if not bt.has("cx"):
		for d in range(40, 480, 40):
			views.append_array([cx - d, cx + d])
	# Then the camera comes a little closer (the group narrows), as a wide window may not slide far enough.
	for step in 7:
		var zmul := float(bt.get("zoom", 1.0)) * pow(1.07, step)
		for row: float in rows:
			for v: float in views:
				var fr := {"zoom": k / ScreenActor.scale_at(row, fig) * zmul, "stand": row, "cx": v}
				if frame_clear(fr, walk, size, feet, low, foes):
					return fr
	return {"zoom": k / ScreenActor.scale_at(base, fig) * float(bt.get("zoom", 1.0)), "stand": base, "cx": cx}


## The canvas points the fighters' feet land on in a framing (for `foes` foes).
static func frame_feet(fr: Dictionary, size: Vector2, feet: float, low: float, foes: int) -> PackedVector2Array:
	var fit := Scenery.layout(size, CANVAS, float(fr["stand"]), feet, low, float(fr.get("zoom", 0.0)), float(fr.get("cx", 640.0)), BLEED)
	var out := PackedVector2Array()
	var spots := fighter_spots(foes)
	for i in spots.size():
		var y := feet - (10.0 * (i - 1) if i > 1 else 0.0)
		out.append(Vector2((spot_x(float(spots[i]), size.x, size.y) - fit.y) / fit.x, (y - fit.z) / fit.x))
	return out


static func frame_clear(fr: Dictionary, walk: Walkable, size: Vector2, feet: float, low: float, foes: int) -> bool:
	for n in range(1, foes + 1):
		for p in frame_feet(fr, size, feet, low, n):
			if walk.blocked(p):
				return false
	return true
