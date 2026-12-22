# 21 · THE RESOLVE BOARD AND PACT SYSTEM

Two critical endgame progression systems referenced throughout the design bible but never fully specified. This document defines both.

---

## THE RESOLVE BOARD

### Overview
The Resolve Board is EDILAS's Paragon/Sphere Grid equivalent · a sprawling passive ability web that unlocks at B-Rank (Level 21). It provides long-term character customization beyond the level cap and ensures no two players have identical builds.

**Inspiration:** Diablo IV's Paragon Board, Path of Exile's Passive Tree, Final Fantasy X's Sphere Grid

### Structure

The board is a hex-grid network organized into **7 Constellations** · one per biome theme. Each constellation contains 30-50 nodes arranged in concentric rings radiating from a central **Keystone Node**.

**Total Nodes:** ~280 (40 per constellation)
**Estimated completion:** 200+ hours of post-B-Rank play

### Node Types

| Type | Color | Effect | Count per Constellation | Cost |
|------|-------|--------|------------------------|------|
| **Minor** | Gray | +2 to one stat (STR/AGI/VIT/INT/PER/RES) | 20 | 1 Resolve Point |
| **Notable** | Blue | +5% to a derived stat (crit, speed, regen, resistance) | 10 | 3 Resolve Points |
| **Rare** | Purple | Conditional bonus (+10% damage to corrupted, +15% night vision, etc.) | 6 | 5 Resolve Points |
| **Legendary** | Gold | Transformative passive (see below) | 3 | 10 Resolve Points |
| **Keystone** | Red | Constellation-defining major passive (see below) | 1 | 15 Resolve Points |

### Resolve Point Sources

| Source | Points | Frequency |
|--------|--------|-----------|
| Level up (21-50) | 2 per level | 60 total |
| Rift tier completion (first time) | 1 per 5 tiers | 40 total (tiers 1-200) |
| Gate boss first kill | 5 per boss | 30 total (6 bosses) |
| Titan first kill | 10 per titan | 50 total (5 titans) |
| Daily quest full completion | 1 per day | Infinite |
| NG+ cycle completion | 20 per cycle | Infinite |
| Achievement milestones | 1-5 per achievement | ~50 total |

**Estimated points by endgame (level 50, all bosses, rift 100):** ~180 points
**Full board unlock:** ~600+ points (requires significant NG+ or daily quest dedication)

### The 7 Constellations

#### 1. Haven's Hearth (Comfort & Community)
**Keystone:** *Heart of Haven* · Hearth Rating bonuses apply at 150% effectiveness. Sanctuary buff grants +5% to all NPC relationship gain.
**Legendaries:**
- *Grandmother's Blessing* · The first hit that would kill you per day instead heals you to 25% HP
- *Community Spirit* · For each NPC at 8+ hearts, gain +2% to all stats (max +20%)
- *Builder's Vision* · See structural integrity values, hidden rooms in dungeons, and buried resources

#### 2. Rotwood's Renewal (Nature & Healing)
**Keystone:** *Cycle of Rot and Growth* · Poison damage you deal also heals you for 50% of the damage. Purification radius doubled.
**Legendaries:**
- *Living Armor* · 10% of damage taken regenerates over 30 seconds as HP
- *Spore Cloud* · When hit, 15% chance to release a poison cloud (8 tile radius, 3% HP/s, 5s)
- *Druid's Bond* · Companion abilities have 30% reduced cooldown

#### 3. Ashlands' Forge (Fire & Crafting)
**Keystone:** *Master Artisan* · All crafting has +1 quality tier chance. Functional blocks process 50% faster.
**Legendaries:**
- *Forgeborn* · Fire damage you deal is increased by 25%. Fire damage you take is reduced by 50%.
- *Tempered Steel* · Equipment loses durability 50% slower. Repair costs reduced by 50%.
- *Chain Reaction* · Critical hits have a 20% chance to trigger a fire explosion (3 tile AoE, 50% weapon damage)

#### 4. Drowned Depths' Current (Water & Exploration)
**Keystone:** *Abyssal Navigator* · Underwater movement speed +100%. Dungeon fog of war reveals 3 additional tiles.
**Legendaries:**
- *Tidal Force* · Every 4th hit deals 200% damage (like a wave building)
- *Treasure Sense* · Rare and above loot drops glow through walls within 10 tiles
- *Deep Breath* · Stamina regeneration +50% while standing still for 2+ seconds

#### 5. Bone Wastes' Memory (Death & Time)
**Keystone:** *Chrono Sense* · Boss telegraphs display 0.3 seconds earlier. Dodge i-frames +3 frames.
**Legendaries:**
- *Reaper's Tithe* · 5% of overkill damage on enemies heals you
- *Bone Collector* · Defeated enemies have a 10% chance to leave a bone construct that fights for 15 seconds
- *Time Dilation* · After a perfect parry, the world slows to 50% speed for 2 seconds (you move at full speed)

#### 6. Void's Edge (Space & Reality)
**Keystone:** *Phase Walker* · Dodge roll can pass through enemies and thin walls. +5 tiles to all vision ranges.
**Legendaries:**
- *Dimensional Pocket* · +18 inventory slots (permanent)
- *Void Echo* · 15% chance that attacks hit twice (second hit deals 50% damage)
- *Reality Anchor* · Corruption effects on you are 75% weaker. Immune to teleportation by enemies.

#### 7. EDILAS' Light (Creation & Transcendence)
**Keystone:** *Architect's Touch* · Block placement costs 50% fewer resources. Placed structures gain +50% durability. Hearth Rating +5 in all your buildings.
**Legendaries:**
- *Golden Mark* · The System Store refreshes daily instead of weekly. All prices reduced by 25%.
- *Seed of EDILAS* · Plants grow 50% faster. Harvested crops have +25% chance of bonus yield.
- *Chosen's Radiance* · Emit light equivalent to a Crystal Lamp. Nearby allies gain +10% all stats.

### Glyph Sockets

Every constellation has **3 Glyph Sockets** · special slots that accept found Glyphs (rare drops from rifts and titans). Each glyph has a radius effect that boosts nearby nodes:

| Glyph | Radius | Effect on Nearby Nodes |
|-------|--------|----------------------|
| Glyph of Might | 3 nodes | STR minor nodes give +4 instead of +2 |
| Glyph of Swiftness | 3 nodes | AGI minor nodes give +4 instead of +2 |
| Glyph of Vitality | 3 nodes | VIT minor nodes give +4 instead of +2 |
| Glyph of Wisdom | 3 nodes | INT minor nodes give +4 instead of +2 |
| Glyph of Insight | 3 nodes | PER minor nodes give +4 instead of +2 |
| Glyph of Will | 3 nodes | RES minor nodes give +4 instead of +2 |
| Glyph of Fortune | 4 nodes | All nodes in radius also grant +1% loot quality |
| Glyph of Mastery | 4 nodes | All nodes in radius also grant +2% weapon mastery XP |
| Glyph of Corruption | 2 nodes | All nodes in radius give 3x their normal bonus, but +5% corruption damage taken |

### Respec
- **Full respec:** 100 System Coins OR 5000 gold at a Soul Altar. All points refunded.
- **Partial respec:** 10 System Coins per constellation reset. Only that constellation's points refunded.
- **NG+ respec:** Free full respec offered at each NG+ start.

---

## THE PACT SYSTEM

### Overview
Pacts are voluntary difficulty modifiers inspired by Hades' Pact of Punishment. Each pact makes the game harder in a specific way while increasing rewards. Pacts are activated at any campfire and persist until deactivated (also at a campfire).

**Unlock:** Chapter 6 · The Awakening. The System presents them as "calibration parameters" for the test.

### The 10 Pacts

#### Pact of Frailty
> *"The body is fragile. Prove that the spirit is not."*
- **Effect:** -50% max HP
- **Reward:** +25% XP gained, +15% loot quality
- **Stacks:** No

#### Pact of Fury
> *"The world moves faster. Can you keep up?"*
- **Effect:** All enemies +30% movement and attack speed
- **Reward:** +20% XP gained, +10% gold found
- **Stacks:** 3 levels (+30% / +60% / +100% enemy speed). Rewards multiply per level.

#### Pact of Darkness
> *"Walk blind. Trust your instincts."*
- **Effect:** Permanent fog of war. Vision radius halved. Minimap disabled.
- **Reward:** +30% loot quality, +20% rare drop chance
- **Stacks:** No

#### Pact of Famine
> *"Hunger sharpens the mind."*
- **Effect:** Food buff durations halved. Hunger drains 2x faster. No passive HP regen.
- **Reward:** +25% food buff effectiveness (stronger but shorter), +15% cooking quality
- **Stacks:** No

#### Pact of the Void
> *"Reality is unstable. Embrace the chaos."*
- **Effect:** Random corruption surges every 5 minutes (30-second burst of corruption enemies spawning nearby)
- **Reward:** +40% loot quality during surges, corruption-dropped items have +1 quality tier
- **Stacks:** 2 levels (every 5 min / every 3 min)

#### Pact of Silence
> *"The System goes quiet. You are alone."*
- **Effect:** No HUD (health, stamina, mana bars hidden). No damage numbers. No minimap. No quest markers.
- **Reward:** +50% ALL rewards (XP, gold, loot quality, reputation)
- **Stacks:** No

#### Pact of Blood
> *"No aid. No mercy. Only skill."*
- **Effect:** No healing drops from enemies. Potions heal 50% less. No passive regeneration.
- **Reward:** +35% XP gained, +25% weapon mastery XP
- **Stacks:** No

#### Pact of Time
> *"The world moves whether you're ready or not."*
- **Effect:** Day/night cycle runs 3x faster. Seasons change in 1/3 the time. Crops grow in real-time only.
- **Reward:** +20% all rewards. Seasonal events last 3x longer relative to the shortened seasons.
- **Stacks:** No

#### Pact of Iron
> *"What breaks stays broken."*
- **Effect:** Equipment cannot be repaired. Broken items are permanently destroyed.
- **Reward:** +30% crafting quality. Crafted items start with +1 random enchantment.
- **Stacks:** No

#### Pact of the Architect
> *"The test was never meant to be fair."*
- **Effect:** Enemies gain elite affixes at 20% rate (instead of 5%). Boss phases add +1 attack per pattern. Corruption spreads 3x faster.
- **Reward:** +100% all rewards. Ancient Essence drops from all elite enemies.
- **Stacks:** No
- **Unlock:** Requires completing NG+1 first.

### Stacking Rules

- Multiple pacts can be active simultaneously
- Reward bonuses are **multiplicative**, not additive
- Example: Pact of Frailty (+25% XP) + Pact of Blood (+35% XP) = 1.25 x 1.35 = **+68.75% XP**
- Running all 10 pacts simultaneously (with max stacks): approximately **+800% reward multiplier**

### Pact Achievements

| Achievement | Requirement | Reward |
|-------------|-------------|--------|
| *Tested* | Complete 1 pact-modified dungeon | Pact of Fury unlock (if locked) |
| *Hardened* | Complete a rift with 3+ pacts active | Unique title + cosmetic |
| *Masochist* | Kill a gate boss with 5+ pacts | Unique weapon: "Pain's Edge" |
| *Architect of Pain* | Kill The Source with all 10 pacts (max stacks) | Unique cosmetic aura + permanent +5% all stats |
| *The True Test* | Complete NG+3 with all 10 pacts | Secret ending cutscene revealing the Warden's reaction |

### Visual Indicators

When pacts are active:
- The Mark on the player's arm develops visible **red cracks** · one per active pact
- The System's notification color shifts from gold to **crimson**
- Active pact icons display on the HUD (small, top-left corner)
- Boss health bars show pact modifier icons so the player remembers what's active

---

## AFFINITY SYSTEM CLARIFICATION

The design bible references both a **Combat Style** system (Vanguard, Marksman, Arcanist, Shepherd, Shadow from doc 02) and an **Affinity** system (Striker, Warden, Weaver, Stalker, Channeler, Anomaly from doc 04). These are **two different axes of the same character build**:

### How They Interact

**Combat Style = Weapon Preference (player-chosen)**
- Determined by which weapon types the player invests mastery points in
- Vanguard (melee focus), Marksman (ranged focus), Arcanist (magic focus), Shepherd (summon focus), Shadow (imprint focus)
- Can change by switching weapon investments

**Affinity = Innate Talent (discovered at Level 10)**
- The System runs a "diagnostic" based on the player's first 10 levels of behavior
- Striker (most damage dealt), Warden (most damage blocked), Weaver (most items crafted), Stalker (most exploration done), Channeler (most magic used), Anomaly (balanced across all)
- Affects stat scaling, Resolve Board bonuses, and Imprint effectiveness
- Cannot change (but Anomaly players get 80% efficiency in everything instead of 100% in one area)

### Affinity Bonuses

| Affinity | Primary Scaling | Resolve Board Bonus | Imprint Bonus |
|----------|----------------|--------------------|----|
| Striker | STR +20% | Combat constellation legendaries cost -3 RP | Physical imprints +25% damage |
| Warden | VIT +20% | Haven constellation legendaries cost -3 RP | Defensive imprints +25% duration |
| Weaver | INT +20% | Ashlands constellation legendaries cost -3 RP | Crafting imprints +25% efficiency |
| Stalker | AGI +20% | Drowned constellation legendaries cost -3 RP | Movement imprints +25% range |
| Channeler | INT/RES +10% each | Void constellation legendaries cost -3 RP | Magic imprints +25% potency |
| Anomaly | All +8% | All legendary nodes cost -1 RP | All imprints +10% (jack of all trades) |

### Discovery Moment
At Level 10, the System displays a special notification:

> **"AFFINITY ANALYSIS COMPLETE"**
> *"Based on observed behavioral patterns, the Mark has calibrated to your nature."*
> **Your Affinity: [STRIKER / WARDEN / WEAVER / STALKER / CHANNELER / ANOMALY]**
> *"This calibration is permanent. The Mark adapts to you · not the other way around."*

This is a significant narrative moment · the System is studying the player and adapting to them, reinforcing that the Mark is an intelligent entity.
