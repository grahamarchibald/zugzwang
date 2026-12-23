# Heirlooms: legendary items made by hand

Legendary is the rarity above epic (orange). It is reserved for **heirlooms**: one-of-a-kind items written by hand for
a particular player, full of private references. They never come from a shop or a random drop. Each one drops once
per hero from a foe you choose.

The repository is private, so the names, jokes and lore can stay as they are.

## What to send for each item

Plain words are enough, and Claude turns them into data and balances them. For each item:

1. **Name.** It can be the joke itself.
2. **Kind and slot.** One of: weapon (sword, axe, mace, staff, wand, club), off hand (shield, tome), ranged (bow,
   crossbow, sling, thrown), head, shoulders, chest, cloak, or trinket (charm, lantern).
3. **Who it's for.** A class (Warrior, Paladin, Mage) or any class.
4. **The story.** What the reference is and why it's funny. Claude uses this to fit the effect to the joke.
5. **An effect idea**, if you have one. For example "every third hit is a crit, because he always tells the same story
   three times". If you don't, Claude proposes one that fits.
6. **A lore line.** One sentence shown in italics on the tooltip. This is where the inside joke usually lives.
7. **Where it drops.** A foe (wolf, bandit, golem, Jörg, the Copper King, a bounty elite …), and optionally a minimum
   level. A rare or a boss makes it feel earned; a common foe at a low chance makes it a surprise.
8. **Colour**, if it should have one.

## How it's stored

`data/heirlooms.json`:

```json
{
  "items": {
    "the_item_id": {
      "name": "…", "slot": "trinket", "type": "charm", "level": 6, "classes": [],
      "stats": {"tide": 3}, "mods": [{"type": "initiative", "value": 10}],
      "effect": "What it does, in one line.",
      "lore": "The inside joke, shown in italics.",
      "desc": "What it looks like.", "color": "#c0661a"
    }
  },
  "drops": [
    {"item": "the_item_id", "enemy": "old_greyjaw", "chance": 0.25, "min_level": 3}
  ]
}
```

- `rarity` is set to `legendary` automatically.
- A drop on a rare also counts for its base kind (`old_greyjaw` is a wolf).
- An heirloom never drops twice for the same hero.
- Effects can use any modifier the engine knows: crit damage, lifesteal, first strike, extra shots, damage when low on
  health, healing done, potion strength, momentum, rage, mana regeneration, thorns and more. Something new can be
  added to the engine if a joke needs it.
