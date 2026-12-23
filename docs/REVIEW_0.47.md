# Game review after 0.47: function, quality of life and fun
A pass through every menu, the battle screen, levelling and stats, and the quest chain. The visual and character
overhaul (0.47–0.49) is left out on purpose. Each item says what's wrong today and what to do about it.

Size: **S** small (under a day), **M** medium (1–2 days), **L** large (several days).

## S tier: fix first (most players will notice)
| # | Item | Today | Do | Size |
|---|---|---|---|---|
| S1 | **Quest log you control** | Every quest whose requirements are met counts as taken. After the first hubs the tracker shows 3 quests and "+15 more"; the Journal lists six "Talk to…" lines. You can't turn a quest down, drop it, or choose what's tracked. | Givers *offer* a quest (Accept / Not now). The Journal gets **Abandon** (progress kept; pick it up again from the giver), **Track** (pin up to 3), and Main / Side / All filters. A setting hides untracked side quests from the map. Main story quests can't be abandoned. | M |
| S2 | **One hero screen, not two** | `T` (character + talents) and the Journal's Character, Talents, Equipment and Abilities tabs show the same things in two layouts. | `T` becomes the only hero screen, with tabs Character · Talents · Equipment · Abilities. `J` becomes the journal: Quests · Words · Settings. | M |
| S3 | **Readable statuses** | Buffs and debuffs are coloured text on the nameplates ("Blutung 2t") with no explanation. | Status chips with an icon, turns left and stacks; hovering shows what the status does and who applied it. Hovering a foe's nameplate shows its resistances and its known moves. | M |
| S4 | **A battle report** | The results screen shows XP and loot only. On a loss you're told to "try again". | A short report: damage dealt and taken (by skill and by source), biggest hit, rounds, potions used, interrupts landed or missed. On a loss, one line on what hurt most and a hint (e.g. "Kupferkönig's Cave-In hit for 96. Interrupt it or Shield Wall"). | S |

## A tier: high value
| # | Item | Today | Do | Size |
|---|---|---|---|---|
| A1 | **Faster fights** | Speed goes up to 3×. Easy roaming fights play out in full. | Add "Instant enemy turns" and "Skip my animations" settings. Fights far below your level can be resolved in one click ("Make short work of it": full XP, no loot roll). | S |
| A2 | **Chronicle (battle log)** | Five small lines; the numbers behind a hit aren't shown. | Expandable log with filters (mine / theirs / statuses). Hovering a damage line shows the breakdown: base, crit, armour, status bonuses. | S |
| A3 | **Stat points with a preview** | All points into the main stat is nearly always right (by level 10 the main stat passes the 45 threshold). Points apply at once; a reset is free but all-or-nothing. | Pending allocation with Confirm / Undo, showing before and after for damage, HP and threshold progress. A "Recommended" button for players who don't want to think about it. Revisit threshold costs so a 15-point splash into a second stat competes with stacking the main one. | S |
| A4 | **Things to do at level 10** (done in 0.49: bounty board, delve tiers, renown ranks) | Cap is level 10; regular foes stop at level 8. After the Irrlicht there's the Duel Hall and one dungeon. | Repeatable content until 0.50 lands: a **bounty board** in Mühlbach and Eisenfurt (3 rotating hunts of rares and elites for coins and Marken), **Deep Kupferberg modifiers** (harder rooms, better drops), and level-scaled roaming foes in old zones. | M |
| A5 | **Pause menu and settings** | Esc offers Resume, Journal, Hearth, Save & quit and Difficulty. Settings live in a Journal tab and, on the title screen, an inline toggle. There's no controls list and no text size option. | Esc menu: Settings · Controls · Save now. Settings adds **UI / text scale** and key remapping (at least for the battle hotkeys). | M |
| A6 | **Safer saves** | One file per slot; a bad write or a bug can lose a hero (and Hardcore raises the stakes). | Keep the previous save as `.bak` and offer it if the main file won't load. Write to a temp file, then rename. Show "Saved" briefly. | S |

## B tier: good additions
| # | Item | Today → Do | Size |
|---|---|---|---|
| B1 | **Bestiary** | Nothing records the foes you've fought. Add a Journal page per foe: German name, level, moves, drops, times beaten. Unlocked by fighting, so it also teaches German. | M |
| B2 | **More boss mechanics** (done in 0.50) | 3 of the 20 enemies have phases. Give every quest boss and rare a phase or a mechanic (enrage, shield to break, an add, a cleanse check) and a telegraph with a real counter. | M |
| B3 | **Weaknesses and resistances** (done in 0.50) | Most foes are just more HP and damage. Light resistances (stone golems shrug off Iron, ghosts take +25% Flame) make hybrid builds and weapon skills matter. Show them in S3's inspect panel. | M |
| B4 | **Practice dummy with a damage meter** | Try talents and saved builds on a dummy in the Abbey yard or the practice ring: damage per round over 10 rounds, no risk. | S |
| B5 | **Bag quality of life** | Sort by slot or quality, lock favourite items, "sell all junk" in one click, bag full warning before loot is lost. | S |
| B6 | **Achievements and titles** | Titles exist only in the Duel Hall. Story and combat feats ("Win without a potion", "Interrupt 50 casts", "Know 500 words") grant titles and small cosmetics; never premium currency. | M |
| B7 | **First-fight hints** | One-time tips for Momentum, enemy intent, interrupts and Riposte, at the moment each first matters (as the 0.46 targeting tip does). | S |
| B8 | **Travel from the map** | The cart and hearth exist, but the map isn't clickable. Click a visited hub on the Region map to travel (cart prices apply). | S |

## C tier: later
| # | Item | Today → Do | Size |
|---|---|---|---|
| C1 | **Colour-blind options** | Known / learning / new words are green, orange and purple; buffs and debuffs are told apart by colour alone. Add symbols or an alternative palette. | S |
| C2 | **Controller support** | Full gamepad navigation of menus, battle and the world. | L |
| C3 | **New Game+ / challenge runs** | After the chapter: keep level and gear, foes +3 levels, harder modifiers (no potions, ironman). | M |
| C4 | **Hard mode for the dungeon** | Timed or scored delves with a leaderboard against your own best runs. | M |

## Done
**0.48 / 0.48.1:** S1–S4, A1–A3 and A6 in full (see `docs/DEVNOTES.md`), plus a play clock. A3's threshold retune was not needed: with the preview, the
trade-off shows (by level 10 a main stat at 45 leaves about 12 points, just short of a second stat's 30).

## Suggested order
- **0.48** (while the Gemini bodies are painted): S1–S4 and A6.
- **0.49:** A1–A5.
- **B tier:** fits around the 0.50 content milestone. B2 and B3 are natural partners for the second dungeon.
