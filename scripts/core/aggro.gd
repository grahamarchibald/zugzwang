class_name Aggro
extends RefCounted
## Roaming foes in the side-on world (World._update_aggro): their "con" colour against the hero's level and how they
## react to a hero who comes near. Pure logic, no nodes.

## How a roaming foe of some level looks to the hero (WoW-style "con" colours) and how it reacts:
## range (canvas px; depth counts triple, so slipping past along the back of the floor works), whether it chases,
## and for how long (0 = until it catches you or you leave the screen).
const CON := {
	"grey": {"color": "#9a948a", "range": 0.0, "chase": false, "leash": 0.0, "speed": 0.0},
	"green": {"color": "#7ec46a", "range": 52.0, "chase": false, "leash": 0.0, "speed": 0.0},
	"yellow": {"color": "#f0d060", "range": 140.0, "chase": true, "leash": 2.6, "speed": 285.0},
	"orange": {"color": "#f09a4a", "range": 190.0, "chase": true, "leash": 0.0, "speed": 330.0},
	"red": {"color": "#ff6a5a", "range": 230.0, "chase": true, "leash": 0.0, "speed": 345.0},
}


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
