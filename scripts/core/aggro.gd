class_name Aggro
extends RefCounted
## Foes in the side-on world (World._update_aggro): their "con" colour against the hero's level, notice range,
## and step-by-step aggro decisions for both roaming foes and story battle spots. Pure logic, no nodes.

## How a foe of some level looks to the hero (WoW-style "con" colours) and how it reacts:
## range (canvas px; depth counts triple, so slipping past along the back of the floor works), whether a roaming foe
## chases, and for how long (0 = until it catches you or you leave the screen).
const CON := {
	"grey": {"color": "#9a948a", "range": 0.0, "chase": false, "leash": 0.0, "speed": 0.0},
	"green": {"color": "#7ec46a", "range": 90.0, "chase": false, "leash": 0.0, "speed": 0.0},
	"yellow": {"color": "#f0d060", "range": 140.0, "chase": true, "leash": 2.6, "speed": 285.0},
	"orange": {"color": "#f09a4a", "range": 190.0, "chase": true, "leash": 0.0, "speed": 330.0},
	"red": {"color": "#ff6a5a", "range": 230.0, "chase": true, "leash": 0.0, "speed": 345.0},
}
const DIFF_MULT := {"story": 0.7, "hardcore": 1.3}
const CONTACT_DIST := 46.0
## Story foes step towards the hero when noticed, but never chase across the screen.
const SPOT_STEP_MAX := 110.0
const SPOT_STEP_SPEED := 220.0
const SPOT_LEASH := 1.6
const RETURN_SPEED := 70.0
const GIVE_UP_COOLDOWN := 4.0


## The con colour of a foe for a hero of hero_level: grey (3+ below), green (1-2 below), yellow (same), orange (+1),
## red (+2 and up).
static func con(foe_level: int, hero_level: int) -> String:
	var d := foe_level - hero_level
	if d >= 2:
		return "red"
	if d == 1:
		return "orange"
	if d == 0:
		return "yellow"
	return "green" if d >= -2 else "grey"


## Distance as foes see it: depth (y) counts triple, so the back of the floor is a real way round.
static func aware_dist(a: Vector2, b: Vector2) -> float:
	return Vector2(a.x - b.x, (a.y - b.y) * 3.0).length()


## Notice range (canvas px, aware_dist metric) for a foe of `foe_level` against `hero_level` on `difficulty`.
static func notice_range(foe_level: int, hero_level: int, difficulty: String = Difficulty.DEFAULT) -> float:
	var r := float(CON[con(foe_level, hero_level)]["range"])
	return r * float(DIFF_MULT.get(difficulty, 1.0))


## Visibility (0..1) of the foe's notice ring at aware distance `dist`.
static func ring_alpha(dist: float, rng: float, chasing: bool, calm: bool = false) -> float:
	if rng <= 0.0 or chasing:
		return 0.0
	var a := clampf(1.0 - (dist - rng) / maxf(rng, 1.0), 0.0, 1.0)
	return a * 0.4 if calm else a


## True if a foe spawning/returning with the hero already inside its range must stay calm until the hero leaves once.
static func should_start_calm(foe_pos: Vector2, hero_pos: Vector2, rng: float) -> bool:
	return rng > 0.0 and aware_dist(foe_pos, hero_pos) <= rng


## Advances one foe's aggro state by `delta` seconds.
## `state`: {chasing: float, cooldown: float, calm: bool}
## `params`: {foe_pos, home, hero_pos, foe_level, hero_level, difficulty, is_spot, grace, overlay_open}
## Returns: {action: "none"|"notice"|"chase"|"engage"|"give_up", range: float, ring_alpha: float, speed: float, state: Dictionary}
static func step(state: Dictionary, params: Dictionary, delta: float) -> Dictionary:
	var foe_level := int(params["foe_level"])
	var hero_level := int(params["hero_level"])
	var difficulty := String(params.get("difficulty", Difficulty.DEFAULT))
	var cn := con(foe_level, hero_level)
	var rule: Dictionary = CON[cn]
	var rng := notice_range(foe_level, hero_level, difficulty)
	var foe_pos: Vector2 = params["foe_pos"]
	var home: Vector2 = params.get("home", foe_pos)
	var hero_pos: Vector2 = params["hero_pos"]
	var is_spot := bool(params.get("is_spot", false))
	var grace := float(params.get("grace", 0.0))
	var overlay_open := bool(params.get("overlay_open", false))
	var d := aware_dist(foe_pos, hero_pos)
	var chasing := float(state.get("chasing", 0.0))
	var cooldown := maxf(0.0, float(state.get("cooldown", 0.0)) - delta)
	var calm := bool(state.get("calm", false))
	if calm and (rng <= 0.0 or d > rng):
		calm = false
	if overlay_open:
		var act := "none"
		var spd := 0.0
		if chasing != 0.0:
			chasing = 0.0
			act = "give_up"
			spd = RETURN_SPEED
		return {"action": act, "range": rng, "ring_alpha": ring_alpha(d, rng, false, calm), "speed": spd,
			"state": {"chasing": chasing, "cooldown": cooldown, "calm": calm}}
	if chasing != 0.0:
		if d < CONTACT_DIST:
			return {"action": "engage", "range": rng, "ring_alpha": 0.0, "speed": 0.0,
				"state": {"chasing": 0.0, "cooldown": cooldown, "calm": true}}
		if is_spot:
			var from_home := foe_pos.distance_to(home)
			var hero_from_home := aware_dist(home, hero_pos)
			if hero_from_home > rng + 30.0:
				return {"action": "give_up", "range": rng, "ring_alpha": ring_alpha(d, rng, false, calm),
					"speed": RETURN_SPEED, "state": {"chasing": 0.0, "cooldown": GIVE_UP_COOLDOWN, "calm": calm}}
			if from_home >= SPOT_STEP_MAX:
				if hero_from_home <= rng:
					return {"action": "engage", "range": rng, "ring_alpha": 0.0, "speed": 0.0,
						"state": {"chasing": 0.0, "cooldown": cooldown, "calm": true}}
				return {"action": "give_up", "range": rng, "ring_alpha": ring_alpha(d, rng, false, calm),
					"speed": RETURN_SPEED, "state": {"chasing": 0.0, "cooldown": GIVE_UP_COOLDOWN, "calm": calm}}
			chasing -= delta
			if chasing <= 0.0:
				if hero_from_home <= rng:
					return {"action": "engage", "range": rng, "ring_alpha": 0.0, "speed": 0.0,
						"state": {"chasing": 0.0, "cooldown": cooldown, "calm": true}}
				return {"action": "give_up", "range": rng, "ring_alpha": ring_alpha(d, rng, false, calm),
					"speed": RETURN_SPEED, "state": {"chasing": 0.0, "cooldown": GIVE_UP_COOLDOWN, "calm": calm}}
			return {"action": "chase", "range": rng, "ring_alpha": 0.0,
				"speed": maxf(float(rule["speed"]), SPOT_STEP_SPEED),
				"state": {"chasing": chasing, "cooldown": cooldown, "calm": calm}}
		if float(rule["leash"]) > 0.0:
			chasing -= delta
			if chasing <= 0.0:
				return {"action": "give_up", "range": rng, "ring_alpha": ring_alpha(d, rng, false, calm),
					"speed": RETURN_SPEED, "state": {"chasing": 0.0, "cooldown": GIVE_UP_COOLDOWN, "calm": calm}}
		return {"action": "chase", "range": rng, "ring_alpha": 0.0, "speed": float(rule["speed"]),
			"state": {"chasing": chasing, "cooldown": cooldown, "calm": calm}}
	if rng > 0.0 and grace <= 0.0 and cooldown <= 0.0 and not calm and d <= rng:
		if is_spot:
			if d < CONTACT_DIST:
				return {"action": "engage", "range": rng, "ring_alpha": 0.0, "speed": 0.0,
					"state": {"chasing": 0.0, "cooldown": cooldown, "calm": true}}
			return {"action": "notice", "range": rng, "ring_alpha": 0.0,
				"speed": maxf(float(rule["speed"]), SPOT_STEP_SPEED),
				"state": {"chasing": SPOT_LEASH, "cooldown": cooldown, "calm": calm}}
		if not bool(rule["chase"]):
			return {"action": "engage", "range": rng, "ring_alpha": 0.0, "speed": 0.0,
				"state": {"chasing": 0.0, "cooldown": cooldown, "calm": true}}
		var leash := float(rule["leash"]) if float(rule["leash"]) > 0.0 else -1.0
		return {"action": "notice", "range": rng, "ring_alpha": 0.0, "speed": float(rule["speed"]),
			"state": {"chasing": leash, "cooldown": cooldown, "calm": calm}}
	return {"action": "none", "range": rng, "ring_alpha": ring_alpha(d, rng, false, calm), "speed": 0.0,
		"state": {"chasing": 0.0, "cooldown": cooldown, "calm": calm}}
