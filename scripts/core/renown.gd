class_name Renown
extends RefCounted
## Renown (0.49): at the level cap, XP keeps counting as renown. Ten ranks, each with a sideways reward: titles,
## bag room, a quicker hearth, better pay. No stats, so level-10 heroes don't outgrow the content.

const RANKS := [
	{"name": "Wandersmann", "en": "Wayfarer", "reward": "The title Wandersmann."},
	{"name": "Grenzgänger", "en": "Borderwalker", "reward": "+4 bag slots."},
	{"name": "Wegwart", "en": "Waywarden", "reward": "Your hearth stone cools in half the time (2½ minutes)."},
	{"name": "Markhüter", "en": "Keeper of the Marches", "reward": "+10% coins from fights, bounties and delves."},
	{"name": "Bannerträger", "en": "Bannerbearer", "reward": "The bounty board posts a fourth contract."},
	{"name": "Schildgeselle", "en": "Shield-companion", "reward": "+4 bag slots."},
	{"name": "Recke", "en": "Champion", "reward": "Bounties pay 25% more Marken."},
	{"name": "Held der Marken", "en": "Hero of the Marches", "reward": "10% off at the Duel Hall quartermaster."},
	{"name": "Sagenheld", "en": "Hero of Legend", "reward": "Delves: you catch more breath between rooms (45% instead of 30%)."},
	{"name": "Meister", "en": "Master", "reward": "Your name shines gold in battle, and the title Meister."},
]


## Renown needed to go from rank r to r + 1 (r = 0 is no rank yet).
static func cost(r: int) -> int:
	return 1600 + 400 * r


static func max_rank() -> int:
	return RANKS.size()


## {rank, into, need}: the rank reached by `total` renown, how far into the next, and what the next costs.
static func progress(total: int) -> Dictionary:
	var r := 0
	var left := total
	while r < max_rank() and left >= cost(r):
		left -= cost(r)
		r += 1
	return {"rank": r, "into": left if r < max_rank() else 0, "need": cost(r) if r < max_rank() else 0}


static func rank_of(c: CharacterData) -> int:
	return int(progress(c.renown_xp)["rank"])


static func title(c: CharacterData) -> String:
	var r := rank_of(c)
	return String(RANKS[r - 1]["name"]) if r > 0 else ""


static func has(c: CharacterData, r: int) -> bool:
	return rank_of(c) >= r


## Bag room granted so far (ranks 2 and 6).
static func bag_bonus_for(rank: int) -> int:
	return (4 if rank >= 2 else 0) + (4 if rank >= 6 else 0)


static func coin_mult(c: CharacterData) -> float:
	return 1.1 if has(c, 4) else 1.0


static func hearth_mult(c: CharacterData) -> float:
	return 0.5 if has(c, 3) else 1.0


static func board_size(c: CharacterData) -> int:
	return 4 if has(c, 5) else 3


static func marken_mult(c: CharacterData) -> float:
	return 1.25 if has(c, 7) else 1.0


static func quartermaster_mult(c: CharacterData) -> float:
	return 0.9 if has(c, 8) else 1.0


static func breather(c: CharacterData) -> float:
	return 0.45 if has(c, 9) else 0.3


static func gilded(c: CharacterData) -> bool:
	return has(c, 10)


## Adds renown; applies new ranks' one-off rewards (bag room). Returns the ranks gained.
static func add(c: CharacterData, amount: int) -> int:
	var before := rank_of(c)
	c.renown_xp += maxi(0, amount)
	var after := rank_of(c)
	if after > before:
		c.bag_slots += bag_bonus_for(after) - bag_bonus_for(before)
	return after - before
