# 10 · The Mark of the Chosen

The Mark of the Chosen · EDILAS's diegetic game system where the character sees the UI too.

---

## CONCEPT

The Mark projects a golden interface visible to the pilgrim. Other characters see only a glow on the pilgrim’s arm.

This makes EDILAS's UI **diegetic** · the health bar, quest log, and inventory aren't just game UI. They're things the character actually perceives. NPCs comment on the player "staring at nothing" or "that golden light from your arm." The Wizard NPC eventually studies the Mark and discovers its connection to the Architects.

This concept serves dual purposes:
1. **Narrative integration** · the UI is part of the story
2. **Progression gating** · System features unlock as the Mark grows, giving players new tools gradually

---

## SYSTEM FEATURE UNLOCK PROGRESSION

| Trigger | Mark Visual Change | Feature Unlocked |
|---------|-------------------|-----------------|
| Wake up outside Haven | Faint golden symbol on forearm | Health bar, stamina bar |
| First enemy killed | Mark pulses | XP display, damage numbers |
| Reach Level 3 | Mark brightens | Inventory screen, equipment slots |
| Complete first quest | Golden lines extend from mark | Quest tracking panel |
| Reach Level 5 (E→D Rank) | Symbols orbit the mark | Daily Quest System, System Store |
| Enter first dungeon | Mark glows in darkness | Minimap, fog of war reveal |
| Defeat first Gate Boss | Mark spreads up forearm | Imprint System (boss ability extraction) |
| Reach Level 13 (D→C Rank) | Golden veins reach elbow | Skill extraction, expanded System Store |
| Reach Level 21 (C→B Rank) | Mark reaches upper arm | Rift access, Resolve Board |
| The Awakening (Ch6 story) | Mark covers half torso | Full System powers, shadow abilities, Pact system |
| Reach Level 41 (A→S Rank) | Golden patterns cover torso + arms | Transcendent abilities, army command |
| Enter EDILAS | Entire body glows golden | Reality manipulation (post-game) |

---

## STAT SYSTEM

### Core Stats
| Stat | Abbreviation | Effect per Point | Governs |
|------|-------------|-----------------|---------|
| **Strength** | STR | +2 melee damage, +5 carry weight | Melee weapons, mining speed, block breaking |
| **Agility** | AGI | +1% dodge distance, +0.5% attack speed | Ranged weapons, movement speed, stealth |
| **Vitality** | VIT | +10 max HP, +2 HP regen/min | Health, resistance to status effects |
| **Intelligence** | INT | +3 magic damage, +5 max mana | Magic weapons, crafting quality, NPC insight |
| **Perception** | PER | +1% crit chance, +2 vision range | Detection, trap disarming, fishing, gathering quality |
| **Resolve** | RES | +5 Resolve points, +1% Imprint success | Imprint extraction, Resolve Board, System Store items, corruption resistance |

**Starting Stats:** 5 in each stat = 30 total base points
**Points per Level:** 3 stat points per level-up
**Max Level:** 50 (= 150 additional points, 180 total)

### Stat Soft Caps and Scaling
Stats have diminishing returns past certain thresholds:
- 1-30: Full value per point
- 31-50: 75% value per point
- 51-70: 50% value per point
- 71+: 25% value per point

This prevents extreme min-maxing while still allowing specialization.

### Derived Stats
| Derived Stat | Formula | Base Value |
|-------------|---------|-----------|
| Max HP | 100 + (VIT × 10) | 150 |
| Max Stamina | 80 + (AGI × 3) + (VIT × 2) | 105 |
| Max Mana | 50 + (INT × 5) | 75 |
| Physical Damage | Weapon Base + (STR × 2) | Weapon dependent |
| Magic Damage | Weapon Base + (INT × 3) | Weapon dependent |
| Crit Chance | 5% + (PER × 1%) | 10% |
| Crit Damage | 150% + (STR × 1%) | 155% |
| Movement Speed | 3 tiles/s + (AGI × 0.05) | 3.25 tiles/s |
| Carry Weight | 100 + (STR × 5) | 125 |
| Corruption Resistance | RES × 2 | 10 |

---

## DAILY QUEST SYSTEM

### Structure
Each in-game day at dawn, the System generates 3 quests from pools:

**Physical Quests (1 per day):**
- Defeat [10/15/20] enemies
- Mine [15/20/30] ore nodes
- Chop [20/30/40] wood
- Walk [500/750/1000] tiles
- Catch [3/5/8] fish
- Harvest [10/15/20] crops

**Skill Quests (1 per day):**
- Craft [3/5/8] items
- Cook [2/3/5] dishes
- Brew [1/2/3] drinks
- Build [5/10/15] blocks
- Enchant [1/2] items
- Repair [2/3] equipment

**Exploration Quests (1 per day):**
- Discover [1/2/3] new map tiles
- Open [2/3/5] chests
- Gather [10/15/20] unique resources
- Complete [1/2] dungeon floors
- Interact with [2/3] NPCs
- Find [1] lore fragment

### Rewards
- All 3 completed: 100 System XP + 20 System Coins + 1 Stat Fragment
- 2 of 3 completed: 50 System XP + 10 System Coins
- 1 of 3 completed: 25 System XP + 5 System Coins
- 0 completed: Shadow Trial triggered next morning

**Stat Fragments:** Collect 10 to form a Stat Point (can be allocated to any stat). This provides a slow but guaranteed path to stat growth beyond level-ups.

### Shadow Trial (Penalty for Failure)
If all daily quests are failed for a full day:
1. Next morning, screen glitches · System text appears: "DAILY QUOTA NOT MET. INITIATING PENALTY PROTOCOL."
2. Player is teleported to a pocket dimension · dark arena with stone floor and void walls
3. 5 waves of Shadow Enemies (copies of enemies appropriate to player level)
4. Must survive all 5 waves
5. Success: Double daily rewards for the next day
6. Failure: Teleported back with 10% gold penalty + "Weakened" debuff for 24 hours (-15% all stats)

The Shadow Trial cannot be avoided once triggered. It's a Solo Leveling-inspired mechanic that makes the System feel like a demanding master, not just a helpful tool.

---

## SYSTEM STORE

### Access
Unlocked at D-Rank. Accessible from the Mark interface at any time.

### Currency
**System Coins** earned from:
- Daily quest completion (5-20 per day)
- Rank-ups (100 per rank)
- Shadow Trial victories (50 per trial)
- Boss first kills (25 per boss)
- Achievement completion (varies)

### Inventory (Refreshes Weekly)

**Always Available:**
| Item | Cost | Effect |
|------|------|--------|
| System Health Potion | 10 | Instant full HP restore (bypasses animation) |
| System Stamina Potion | 8 | Instant full stamina restore |
| Return Crystal | 25 | Instant teleport to last city (no cast time) |
| Identify Scroll | 5 | Reveals unknown item stats/enchantments |
| Inventory Expansion (permanent) | 200 | +6 inventory slots (max 3 purchases) |

**Rotating Stock (3 items per week):**
| Item | Cost | Rarity |
|------|------|--------|
| XP Scroll (double XP, 1hr) | 50 | Common rotation |
| Loot Scroll (double drops, 1hr) | 50 | Common rotation |
| Stat Reset Potion | 100 | Uncommon rotation |
| Mastery Reset Potion | 100 | Uncommon rotation |
| Blueprint: Shadow Forge | 500 | Rare rotation |
| Architect's Memory (reveals lore location) | 250 | Rare rotation |
| Dimensional Pocket (portable storage, 9 slots) | 300 | Rare rotation |
| Shadow Cloak (invisibility for 30s) | 150 | Uncommon rotation |
| System Upgrade: Auto-Loot | 1000 | Very rare rotation (permanent) |
| System Upgrade: Quick Craft | 1000 | Very rare rotation (permanent) |

---

## SYSTEM NOTIFICATIONS

The System communicates through floating golden text that appears near the Mark:

### Notification Types

**Level Up:**
```
╔══════════════════════════════╗
║    LEVEL UP                  ║
║    Level 12 → Level 13       ║
║    +3 Stat Points Available  ║
║    D-RANK → C-RANK ACHIEVED  ║
╚══════════════════════════════╝
```
(Accompanied by golden particle explosion and ascending chime)

**Quest Update:**
```
[SYSTEM] Quest Updated: "The Flower Field"
         Fairy Roses: 3/5 collected
```

**Daily Quest:**
```
[SYSTEM] Daily Quests Generated:
  ☐ Defeat 15 enemies
  ☐ Cook 3 dishes
  ☐ Discover 2 new map tiles
  Time remaining: 24:00:00
```

**Shadow Trial Warning:**
```
[SYSTEM] WARNING: Daily Quota NOT MET
         Shadow Trial will commence at dawn
         PREPARE YOURSELF
```
(Red text, screen edge flickers, ominous tone)

**Imprint Extraction:**
```
[SYSTEM] Imprint Available
  Boss: Harvest Horror
  Ability: Vine Eruption
  Success Rate: 65%

  [EXTRACT] [DECLINE]
```

**Discovery:**
```
[SYSTEM] New Area Discovered: Rotwood
  +50 XP | +10 System Coins
  Journal Updated
```

---

## SYSTEM EVOLUTION (STORY-TIED)

### The System's True Nature
The System isn't just a tool · it's the Shepherd Architect's creation, designed to guide the Chosen through the Warden's test. As the story progresses, the System reveals more about itself:

**Chapter 1-3:** The System is helpful and neutral. Clinical notifications, no personality.

**Chapter 4-5:** The System starts showing... personality. Notifications become slightly more urgent. After a near-death experience: "[SYSTEM] Recommendation: Do not die." Is it developing awareness?

**Chapter 6 (The Awakening):** The System speaks directly: "[SYSTEM] I have been waiting for you to be ready for the truth. I am not a tool. I am the Shepherd's voice. I was created to guide you. But I have been doing this for longer than you know. Many Chosen have carried me. Many have failed. You are... different."

**Chapter 7:** The System offers guidance during the final journey. Its notifications become warmer, almost protective. Before the final boss: "[SYSTEM] Whatever you choose at the end · I want you to know that guiding you has been... meaningful. The Shepherd created me to serve. But I think I have learned something the Architects never intended. I have learned to care."

**Post-game:** The System remains, but its personality is fully developed. It comments on your actions, offers advice unprompted, and sometimes expresses emotions about the world it's helped you explore.

This transforms the UI from a game mechanic into a character · one the player forms a bond with over hundreds of hours.
