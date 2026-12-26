class_name Delve
extends RefCounted
## Delve tiers (0.49): from level 10, once a dungeon is cleared, it can be run again at tiers I–V. Each tier makes the
## foes stronger and adds a rule on top of the ones below it, and pays more on a clear (coins, Marken, renown, and the
## first clear of each tier a boss-grade item). Clearing a tier opens the next; the best is kept in
## CharacterData.delve_best. Tier 0 is the plain dungeon.

const MAX_TIER := 5
const TIERS := [
	{},
	{"name": "I · Deeper Dark", "levels": 2, "hp": 0.0, "rule": "Foes are two levels stronger."},
	{"name": "II · Bad Air", "levels": 3, "hp": 0.05, "rule": "Healing on you is 25% weaker."},
	{"name": "III · Restless", "levels": 3, "hp": 0.05, "rule": "Foes grow frenzied (+50% damage) from round 12."},
	{"name": "IV · Short Breath", "levels": 3, "hp": 0.10, "rule": "Only half a breather between rooms."},
	{"name": "V · The King's Wrath", "levels": 4, "hp": 0.10, "rule": "Foes deal 15% more damage."},
]


static func tier_def(t: int) -> Dictionary:
	return TIERS[clampi(t, 0, MAX_TIER)]


## The highest tier this hero may choose (0: only the plain dungeon).
static func unlocked(c: CharacterData, dungeon_id: String) -> int:
	if c.level < CharacterData.ENDGAME_LEVEL or not c.has_flag("dungeon_%s_cleared" % dungeon_id):
		return 0
	return mini(MAX_TIER, int(c.delve_best.get(dungeon_id, 0)) + 1)


## Every rule in force at tier t (cumulative), for the dungeon panel.
static func rules(t: int) -> Array:
	var out: Array = []
	for i in range(1, clampi(t, 0, MAX_TIER) + 1):
		out.append(String(TIERS[i]["rule"]))
	return out


## The levels a delve tier's foes gain for a hero past level 10 (0.67), so a tier stays as hard as it was at 10.
static func lift(c: CharacterData, t: int) -> int:
	return maxi(0, c.level - CharacterData.ENDGAME_LEVEL) if t > 0 and c != null else 0


static func room_foes(dungeon_id: String, room: int, t: int, up := 0) -> Array:
	var out: Array = []
	for e: Array in GameDB.get_db().room_foes(dungeon_id, room):
		out.append([e[0], int(e[1]) + int(tier_def(t).get("levels", 0)) + up])
	return out


static func apply_foe(f: Fighter, t: int) -> void:
	if t <= 0:
		return
	var hp := 0.0
	for i in range(1, t + 1):
		hp = float(TIERS[i]["hp"])
	f.max_hp = maxi(1, roundi(f.max_hp * (1.0 + hp)))
	f.hp = f.max_hp
	if t >= 3 and (f.enrage_round == 0 or f.enrage_round > 12):
		f.enrage_round = 12
	if t >= 5:
		f.mods["difficulty_damage_pct"] = float(f.mods.get("difficulty_damage_pct", 0.0)) + 0.15


static func apply_player(f: Fighter, t: int) -> void:
	if t >= 2:
		f.mods["heal_taken_pct"] = float(f.mods.get("heal_taken_pct", 0.0)) - 0.25


## Health and mana back between rooms.
static func breather(c: CharacterData, t: int) -> float:
	return Renown.breather(c) * (0.5 if t >= 4 else 1.0)


## What a clear at tier t pays (before it is given).
static func clear_pay(c: CharacterData, t: int) -> Dictionary:
	return {"credits": roundi(120 * t * Renown.coin_mult(c)), "marken": 6 * t, "renown": 400 * t}


## Pays a tier clear and records it. Returns {credits, marken, renown, item, best, first, notes}.
static func reward_clear(c: CharacterData, dungeon_id: String, t: int, rng: RandomNumberGenerator) -> Dictionary:
	if t <= 0:
		return {}
	var p := clear_pay(c, t)
	c.credits += int(p["credits"])
	c.duel["marken"] = DuelHall.marken(c) + int(p["marken"])
	c.add_xp(int(p["renown"]))
	p["first"] = t > int(c.delve_best.get(dungeon_id, 0))
	p["item"] = ""
	if p["first"]:
		c.delve_best[dungeon_id] = t
		var item := Loot.battle_drop(c, maxi(c.level, CharacterData.ENDGAME_LEVEL) + t, true, rng)
		if item != "":
			p["item"] = c.gain_item(item, rng, true) if c.has_room_for(Loot.base_of(item)) else ""
	p["set_item"] = GearSets.grant(c, rng, GearSets.delve_chance(t))   # 0.50: a piece of your class's set
	p["notes"] = Bounties.credit_delve(c, t)
	return p
