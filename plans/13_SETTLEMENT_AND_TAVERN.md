# 13 · SETTLEMENT AND TAVERN MANAGEMENT

Settlement building, tavern systems, staff, raids, and production chains.

---

## SETTLEMENT SYSTEM

### Overview
Players can establish up to 3 settlements across the world by placing a Settlement Flag on claimed land. Settlements grow from camps to cities based on buildings, population, and reputation.

### Settlement Stages

| Stage | Name | Requirements | Population | Features |
|-------|------|-------------|-----------|----------|
| 1 | Camp | Settlement Flag + 1 building | 0-2 NPCs | Basic shelter, campfire |
| 2 | Outpost | 5+ buildings, 1 functional block | 3-5 NPCs | Merchant visits weekly |
| 3 | Village | 10+ buildings, 3 functional blocks, tavern | 6-10 NPCs | Daily merchants, quest board |
| 4 | Town | 20+ buildings, 6 functional blocks, walls | 11-20 NPCs | Faction presence, pylon, raids |
| 5 | City | 40+ buildings, 10+ functional blocks, all services | 20+ NPCs | Full economy, rival to Haven |

### Building Categories

**Production Buildings:**
| Building | Function | Staff Needed | Output |
|----------|----------|-------------|--------|
| Farm Plot | Grow crops | 0 (player) or 1 (farmer NPC) | Crops per season |
| Ranch | Raise animals | 1 (rancher) | Eggs, milk, wool, meat |
| Mine Shaft | Auto-mine resources | 1 (miner) | Ore, stone, gems (slower than manual) |
| Lumber Mill | Auto-chop wood | 1 (lumberjack) | Wood, fiber |
| Fishing Dock | Auto-fish | 1 (fisher) | Fish variety based on biome |
| Apiary | Produce honey | 0 | Honey every 7 days (passive) |

**Service Buildings:**
| Building | Function | Staff Needed | Benefit |
|----------|----------|-------------|---------|
| Tavern | Serve food/drinks | 1 (innkeeper) + optional staff | Gold income, reputation |
| Shop | Sell goods to NPCs | 1 (merchant) | Gold income, stock management |
| Clinic | Heal NPCs, cure status | 1 (healer) | NPC health, resident happiness |
| Library | Research, recipe discovery | 1 (scholar) | Unlock recipes, lore hints |
| Barracks | Train guards | 1 (captain) | Raid defense, patrol routes |
| Bathhouse | Rest and relaxation | 0 | +3 Hearth Rating, NPC happiness |

**Defense Buildings:**
| Building | Function | Range | Damage |
|----------|----------|-------|--------|
| Wood Wall | Basic perimeter | N/A | N/A |
| Stone Wall | Strong perimeter | N/A | N/A |
| Reinforced Gate | Main entry point | N/A | N/A |
| Arrow Tower | Ranged defense | 8 tiles | 15 per shot |
| Cannon Tower | Heavy defense | 6 tiles | 40 per shot (slow) |
| Magic Ward | AoE defense | 5 tiles radius | 25 + slow effect |
| Moat | Slows enemies | Adjacent tiles | 50% movement slow |

**Civic Buildings:**
| Building | Function | Benefit |
|----------|----------|---------|
| Town Hall | Settlement management | Unlocks upgrade menu, tax collection |
| Bulletin Board | Quest posting | NPCs post requests, bounty listings |
| Marketplace | Trade hub | Multiple merchants, better prices |
| Festival Ground | Host events | Seasonal festivals, NPC happiness |
| Statue/Monument | Decorative landmark | +5 Hearth to entire settlement |

---

## TAVERN MANAGEMENT (Travellers Rest + Tavern Keeper Inspired)

### The Tavern Loop
```
Grow/Gather ingredients → Cook food + Brew drinks → Set Menu →
   ↓
Customers arrive → Serve orders → Collect payment → Earn reputation →
   ↓
Higher reputation → Better customers → They want fancier food →
   ↓
Unlock new recipes → Upgrade kitchen → Expand seating → Hire staff →
   ↓
Tavern becomes famous → Attracts merchants, adventurers, faction reps →
   ↓
Unique rewards from VIP customers → Rare ingredients, quests, lore
```

### Menu System
Players set their tavern's menu each morning:
- **Food Menu:** Up to 6 dishes (selected from cooked inventory)
- **Drink Menu:** Up to 4 beverages (selected from brewed inventory)
- **Specials:** 1 daily special (bonus price, limited quantity)

### Customer Types

| Customer Type | Frequency | Preference | Spending | Special |
|--------------|-----------|-----------|----------|---------|
| **Villager** | Common | Cheap food, ale | Low (5-20g) | Tips if happy |
| **Traveler** | Common | Hearty meals | Medium (20-50g) | Shares rumors (lore hints) |
| **Adventurer** | Uncommon | Rich food, strong drinks | High (50-100g) | May offer quest |
| **Merchant** | Uncommon | Fine dining, wine | High (50-150g) | Sells rare goods after satisfied |
| **Noble** | Rare | Gourmet only | Very High (100-300g) | Reputation boost, unique requests |
| **Faction Rep** | Rare | Specific preferences | High (80-200g) | Faction reputation boost |
| **Mysterious Stranger** | Very Rare | Specific item request | Varies | Unique reward (recipe, blueprint, lore) |

### Customer Satisfaction
Each customer has satisfaction based on:
- **Food Quality:** Higher quality ingredients = higher satisfaction
- **Menu Match:** Did they find something they like?
- **Service Speed:** How long they waited (affected by staff efficiency)
- **Ambiance:** Hearth rating of the tavern
- **Cleanliness:** Tavern cleanliness rating
- **Entertainment:** Music box, bard NPC, decorations

**Satisfaction Rewards:**
| Satisfaction | Tip | Reputation | Return Chance |
|-------------|-----|-----------|--------------|
| Terrible (<20%) | 0 | -5 | 0% |
| Poor (20-40%) | 0 | -2 | 10% |
| Okay (40-60%) | 10% | +1 | 30% |
| Good (60-80%) | 20% | +3 | 60% |
| Excellent (80-95%) | 30% | +5 | 85% |
| Perfect (95%+) | 50% | +10 | 100% + brings friend |

### Staff Management (Tavern Keeper Inspired)

Hired staff work in the tavern automatically:

| Role | Function | Salary/Day | Skill Levels |
|------|----------|-----------|-------------|
| **Server** | Takes orders, serves food | 20g | Speed, Charm, Memory |
| **Cook** | Prepares food from menu | 30g | Speed, Quality, Creativity |
| **Brewer** | Maintains drink supply | 25g | Quality, Efficiency, Recipes |
| **Cleaner** | Maintains tavern cleanliness | 15g | Speed, Thoroughness |
| **Bard** | Provides entertainment | 35g | Music, Crowd Control, Repertoire |
| **Bouncer** | Handles rowdy customers | 25g | Strength, Intimidation, Patience |

**Staff Traits (Tavern Keeper Inspired):**
Each staff member has 2-3 personality traits that affect their work:

| Trait | Positive Effect | Negative Effect |
|-------|----------------|----------------|
| Diligent | +20% work speed | Overworks, needs rest days |
| Friendly | +15% customer tips | Chats too much, slower service |
| Creative | 10% chance bonus quality | Sometimes experiments (failed dish) |
| Grumpy | Scares away troublemakers | Lower customer satisfaction |
| Clumsy | Finds dropped items (bonus loot) | 5% chance to drop food (waste) |
| Perfectionist | +25% quality | -15% speed |
| Night Owl | Works better after dark | Slow in mornings |

**Staff Relationships:**
Staff members develop relationships with each other over time:
- **Positive pair:** +10% efficiency for both when working together
- **Negative pair:** -10% efficiency, occasional arguments (disruptive)
- **Romance pair:** +15% efficiency, but if one leaves, the other is devastated (-30% for 7 days)

---

## SETTLEMENT RAIDS

### Overview
Starting at Town stage (Stage 4), settlements face periodic raids from hostile forces. Raid frequency and difficulty scale with settlement size and the current story chapter.

### Raid Types

| Raid Type | Trigger | Enemy Types | Difficulty |
|-----------|---------|------------|-----------|
| **Bandit Raid** | Stage 3+ | Bandits, archers | Low |
| **Corruption Surge** | Chapter 2+ | Corruption spawns, elites | Medium |
| **Faction Attack** | Allied with rival faction | Faction warriors, mages | Medium-High |
| **Horde Assault** | Stage 4+ | Horde beasts, alphas | High |
| **Monarch's Army** | Chapter 5+ | Corruption elite, void lord | Very High |
| **Titan Approach** | Random event | Titan + minions | Extreme |

### Raid Mechanics
1. **Warning:** 1 in-game day before raid, System notification + NPC warnings
2. **Preparation:** Player can reinforce walls, set traps, position guards, stock supplies
3. **Attack Waves:** 3-5 waves with increasing difficulty, 5 minutes between waves
4. **Breach:** If walls are destroyed, enemies enter settlement and can damage buildings
5. **Defense Options:**
   - Fight directly (player combat)
   - Command guards (strategy layer · assign positions)
   - Use defensive buildings (towers, wards)
   - Call in companion NPC for help
   - Use environmental traps (lava moat, spike pits)
6. **Victory:** Reputation boost, unique loot from raid enemies, settlement morale increase
7. **Defeat:** Buildings damaged (repairable), some NPCs injured (rest for 1-3 days), reputation hit

### Raid Preparation Structures

| Structure | Effect During Raid |
|-----------|-------------------|
| Arrow Tower | Auto-fires at nearest enemy (15 dmg, 2s interval) |
| Cannon Tower | Fires explosive shot at densest enemy cluster (40 dmg AoE, 5s interval) |
| Magic Ward | Slows all enemies in radius, damages corruption types |
| Spike Trap | Hidden floor trap, 50 damage + bleed to first enemy |
| Oil Trap | Creates flammable pool, ignite with fire attack for massive AoE |
| Barricade | Temporary wall, 200 HP, slows enemies who break through |
| Bell Tower | Alerts all guards and NPCs, boosts morale (+10% stats for defenders) |

---

## PRODUCTION ECONOMY

### Resource Flow
```
RAW RESOURCES (farming, mining, gathering, fishing, hunting)
       ↓
PROCESSING (furnace, sawmill, tanning rack, grinding station)
       ↓
CRAFTING (workbench, anvil, cooking station, brewing stand, loom)
       ↓
DISTRIBUTION:
  ├── Player Use (equipment, food buffs, building)
  ├── Tavern (serve to customers → gold + reputation)
  ├── Shop (sell to NPCs/merchants → gold)
  ├── Quests (turn in for quest completion → XP + rewards)
  └── Trade (sell to other cities via trade routes → premium gold)
```

### Passive Income Sources
| Source | Income/Day | Requirements |
|--------|-----------|-------------|
| Tavern (basic) | 50-200g | Tavern building + innkeeper + menu |
| Tavern (upgraded) | 200-500g | Better food, more seating, entertainment |
| Shop | 30-100g | Shop building + merchant + stock |
| Farm (auto) | 20-80g (seasonal) | Farm plot + farmer NPC |
| Mine (auto) | 40-120g | Mine shaft + miner NPC |
| Fishing Dock | 25-75g | Dock + fisher NPC |
| Trade Route | 100-300g | Established with another city, caravan |

### Tax System (Town Hall Required)
At Town stage, the Town Hall allows collecting taxes from resident NPCs:
- Base tax: 5g per NPC per day
- Happiness bonus: Happy NPCs pay 2x tax willingly
- Unhappy penalty: Unhappy NPCs pay 0 tax and may leave
- Tax revenue funds settlement improvements automatically (optional auto-invest toggle)
