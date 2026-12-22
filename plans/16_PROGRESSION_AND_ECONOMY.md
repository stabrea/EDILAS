# 16 · PROGRESSION AND ECONOMY

Skills, careers, weapon mastery, city leveling, trading, and currencies.

---

## SKILL TREES (9 Categories)

### Structure
Each skill category has 25 levels. XP is earned by performing related actions.

| Skill | XP Source | Levels 1-10 Unlock | Levels 11-20 Unlock | Levels 21-25 (Master) |
|-------|----------|--------------------|--------------------|---------------------|
| **Farming** | Planting, harvesting, watering | Better crop quality, faster growth | Rare seeds, auto-water, crop mutation | Legendary crops, season immunity |
| **Mining** | Mining ore, breaking rocks | Better ore drops, mining speed | Gem finding, auto-smelt, rare veins | Mythic ore, titanium veins, explosive mining |
| **Combat** | Killing enemies, bosses | Damage bonus, crit chance | Combo extensions, execute threshold | Transcendent strikes, double imprints |
| **Foraging** | Gathering wild resources | Find rare plants, quality bonus | Seed drops from forage, rare herbs | Legendary herbs, corruption purification bonus |
| **Fishing** | Catching fish | Better bait, larger catches | Rare fish, treasure while fishing | Legendary fish, fishing in lava/void |
| **Cooking** | Preparing food, experimenting | More recipes, quality bonus | Seasoning mastery, shorter cook time | Mythic dishes, food lasts 2x duration |
| **Crafting** | Making items at stations | Better quality, less waste | Advanced recipes, batch crafting | Masterwork items, 0% failure rate |
| **Social** | Talking, gifting, quests | Faster heart gain, gift hints | NPC schedules visible, discount prices | Max hearts faster, unique NPC abilities |
| **Exploration** | Discovering tiles, entering areas | Map reveal range, travel speed | Trap detection, hidden door sensing | Fast travel anywhere, corruption sight |

### XP Curve
| Level | Total XP Required | XP to Next Level |
|-------|------------------|-----------------|
| 1 | 0 | 100 |
| 5 | 500 | 200 |
| 10 | 2,000 | 400 |
| 15 | 6,000 | 800 |
| 20 | 14,000 | 1,500 |
| 25 | 30,000 | · (max) |

---

## CAREER SYSTEM

### Overview
At any time, the player can specialize in a Career that provides unique bonuses and unlocks exclusive content. Only one career active at a time, but can switch (with a cooldown).

### Available Careers

| Career | Focus | Passive Bonus | Exclusive Unlock |
|--------|-------|--------------|-----------------|
| **Farmer** | Agriculture | +25% crop yield, crops never wilt | Legendary seed: Golden Starfruit |
| **Miner** | Resources | +25% ore yield, veins respawn faster | Access to Deep Core mines (unique dungeon) |
| **Warrior** | Combat | +15% damage, +10% crit | Berserker Rage ability (3x damage for 10s, 300s CD) |
| **Scholar** | Knowledge | +25% XP all skills, recipe discovery +50% | Ancient Library access (unique lore + recipes) |
| **Merchant** | Economy | +20% sell price, -15% buy price | Trade Route establishment (passive income) |
| **Alchemist** | Potions | Potions 50% more effective, 0% brew failure | Transmutation (convert items between categories) |
| **Architect** | Building | -50% build costs, +3 Hearth from all furniture | Mega-structures (buildings larger than normal max) |
| **Shadow Walker** | Stealth | Invisible to enemies at night, backstab damage 2x | Shadow Realm access (unique dimension) |
| **Beast Master** | Companions | 2 companions instead of 1, companions gain levels | Tame wild enemies as companions (limited) |

### Career Progression
Each career has 10 ranks:
- Rank 1: Basic bonus (chose career)
- Rank 3: First unique ability
- Rank 5: Passive enhancement
- Rank 7: Second unique ability
- Rank 10: Master title + ultimate ability

Career XP earned by performing career-related actions (farming for Farmer, fighting for Warrior, etc.).

---

## WEAPON MASTERY (Per Weapon Type)

### Structure
18 weapon types, each with 20 mastery levels (see Combat System document for tree example).

### Mastery XP Sources
| Action | XP |
|--------|-----|
| Kill enemy with weapon | 10 |
| Kill boss with weapon | 50 |
| Perfect parry | 5 |
| Complete combo | 3 |
| Critical hit | 2 |
| Rift floor cleared with weapon | 15 |
| 100 kills milestone | 100 bonus |

### Mastery Benefits Per 5 Levels
| Level | Benefit |
|-------|---------|
| 5 | +10% damage, new combo chain |
| 10 | +20% damage, new special attack, weapon feels faster |
| 15 | +30% damage, passive ability (weapon-specific) |
| 20 | MASTER: +50% damage, ultimate ability, weapon transforms visually |

---

## CITY LEVELING (Against the Storm / Slay the Spire Inspired)

### City Experience Sources
| Source | XP |
|--------|-----|
| Quest completed for city | 50-200 |
| Trade delivery | 25-100 |
| Resources donated | 10-50 |
| Monster bounty turned in | 30-80 |
| Building constructed in city | 20-60 |
| NPC recruited to city | 100 |
| Raid successfully defended | 200-500 |

### City Levels and Buff Selection
At each city level, choose ONE buff from three random options:

**Level 2 Example:**
```
Choose Haven's focus:
┌─────────────────┬─────────────────┬─────────────────┐
│   FORTIFY        │   PROVISION      │   COMMERCE       │
│                  │                  │                  │
│ +15% Wall Def    │ +20% Food Yield  │ +10% Trade Value │
│ Unlock Guard     │ Unlock Farm      │ Unlock Market    │
│ Patrols          │ Expansion        │ Stalls           │
└─────────────────┴─────────────────┴─────────────────┘
```

### Buff Categories
| Category | Focus | Example Buffs |
|----------|-------|--------------|
| **Military** | Defense, combat | Wall HP, guard strength, weapon discounts |
| **Economy** | Trade, money | Merchant prices, rare goods, passive income |
| **Production** | Crafting, farming | Craft speed, crop yield, processing efficiency |
| **Survival** | Food, healing | Food duration, healing potency, stamina regen |
| **Exploration** | Maps, travel | Reveal range, travel speed, dungeon loot |
| **Social** | NPCs, reputation | Heart gain speed, NPC happiness, festival rewards |
| **Mystic** | Magic, corruption | Enchant power, corruption resistance, mana regen |

### City Level Cap: 15
Each city can reach Level 15, with 14 chosen buffs. Different cities can have completely different buff loadouts, making each city feel unique based on player choices.

---

## TRADING ECONOMY

### Supply and Demand
Each city has dynamic prices based on:
- **Local production** · items produced locally are cheaper
- **Scarcity** · items not available locally cost more
- **Season** · seasonal items fluctuate
- **Events** · raids increase weapon prices, festivals increase food prices
- **Reputation** · higher rep = better prices (up to 25% discount)

### Inter-City Trade Routes
Establish trade routes between cities (requires Merchant career or Town Hall level 5):
- Caravans travel between cities automatically
- Buy cheap goods in one city, sell high in another
- Risk: Caravans can be raided (must protect or hire guards)
- Reward: Passive income + both cities get trade XP

### Price Fluctuation Examples
| Item | Haven Price | Ironhold Price | Port Duskfall Price | Reason |
|------|-----------|---------------|-------------------|--------|
| Iron Ore | 15g | 8g (local production) | 20g (far from mines) | Proximity to source |
| Fish | 25g | 35g (landlocked) | 12g (coastal) | Geographic advantage |
| Weapons | 100g | 70g (blacksmith city) | 110g (no forge) | Specialization |
| Herbs | 20g | 30g (barren land) | 25g | Biome resources |

---

## CURRENCIES

### Gold (Standard)
- Primary currency for all transactions
- Earned from: selling items, quest rewards, tavern income, monster drops, trade
- Spent on: buying items, building, repairs, NPC services, taxes

### Trade Tokens
- Earned from inter-city trade, specific quests, merchant career
- Used for: rare merchant-exclusive items, luxury goods, trade route establishment
- Cannot be found · must be earned through commerce

### Ancient Relics
- Found in deep dungeons, rift rewards, titan drops
- Used for: legendary item crafting, Architect station upgrades, unique enchantments
- Very rare · endgame currency

### System Coins
- Earned from: daily quests, rank-ups, Shadow Trials, boss first-kills
- Used for: System Store exclusive items
- Cannot be traded or dropped

### Essence
- Earned from: boss kills, rift completions, major achievements
- Used for: Resolve Board progression, Imprint upgrades, permanent unlocks
- Persists across NG+ cycles

---

## ITEM RARITY AND LOOT TABLES

### Loot Table Structure
Every enemy has a loot table with weighted drops:

```
Example: Corrupted Ent (Rotwood)
├── Always: 5-15 gold
├── 80%: Twisted Wood (1-3)
├── 40%: Living Bark (1)
├── 15%: Rare Mushroom (1)
├── 5%: Monster Core (1)
├── 2%: Recipe: Entwood Staff
├── 0.5%: Legendary: Living Armor Fragment
└── Elite affix bonus: +1 guaranteed rare drop
```

### Boss Loot Tables
Bosses have guaranteed drops plus bonus rolls:

```
Example: Harvest Horror
├── Guaranteed: 200-500 gold
├── Guaranteed: Rotwood Key Fragment
├── Guaranteed: 1 Epic item (weapon or armor)
├── 50%: Harvest Horror Trophy (for Soul Altar)
├── 25%: Legendary weapon/armor
├── 10%: Unique recipe
├── 5%: Mythic item (first kill only, guaranteed on first kill)
└── System reward: 25 Essence, 50 System Coins
```

### Loot Fountain Visual
When a boss dies:
1. Corpse explodes (0.5s particle burst)
2. Items physically erupt upward and bounce (0.5s)
3. Each item glows its rarity color
4. Legendary/Mythic items have a beam of light shooting upward
5. Unique sound per rarity tier (common: clink, rare: shimmer, legendary: choir sting, mythic: thunder + choir)
6. System notification: "LEGENDARY ITEM OBTAINED" with golden border
