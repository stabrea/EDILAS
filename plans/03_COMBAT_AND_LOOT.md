# 03 · Combat, loot and the Mark

---

## Diablo · EDILAS design ideas

### 1. Loot Color-Coding and Rarity System

| Rarity | Color | Drop Rate | Affix Count | Example |
|--------|-------|-----------|-------------|---------|
| **Common** | Gray/White | 60% | 0 | Iron Sword |
| **Uncommon** | Green | 25% | 1 | Iron Sword of Flame (+5 fire dmg) |
| **Rare** | Blue | 10% | 2-3 | Blazing Iron Sword (+12 fire, +5% crit) |
| **Epic** | Purple | 4% | 3-4 | Inferno Blade (+25 fire, +10% crit, lifesteal) |
| **Legendary** | Gold/Orange | 0.9% | 4-5 + unique effect | Ashbringer (unique fire nova on kill) |
| **Mythic** | Red | 0.1% | 5-6 + transformative effect | Architect's Edge (reality warping strikes) |

Every Legendary and Mythic item has a **unique named effect** that fundamentally changes gameplay, not just bigger numbers.

### 2. Greater Rifts → EDILAS Rift System

**EDILAS Rift System:**
- Accessible after Chapter 4 story completion
- 200+ tiers of difficulty, each with scaling enemy HP/damage
- Randomized dungeon layouts using top-down perspective
- Timed mode (clear within 10 minutes) for competitive players
- Untimed mode for explorers
- Rift Modifiers per tier (e.g., "Enemies explode on death," "No healing," "Darkness · reduced vision")
- Loot quality scales with tier · Mythic items only drop in Tier 100+
- Leaderboards for fastest clear times per tier
- Rift Keystones consumed per entry (dropped from overworld elites and dungeon bosses)

**Tier Milestone Rewards:**
| Tier | Unlock |
|------|--------|
| 10 | Tempering Station blueprint |
| 25 | Crystal Forge blueprint |
| 50 | Shadow equipment slot |
| 75 | Mythic item drop pool |
| 100 | Transcendent rank access |
| 150 | Reality-warping cosmetics |
| 200 | "Architect" title + unique weapon |

### 3. Paragon Board → EDILAS Resolve Board

**EDILAS Resolve Board:**
- Unlocks at max character level (50)
- A massive grid of nodes connected by paths
- Normal nodes: +2 STR, +5 HP, +1% crit, etc.
- Rare nodes: Meaningful bonuses like "+10% damage to corrupted enemies"
- Legendary nodes: Build-defining abilities like "Kills have 5% chance to spawn a shadow minion"
- Glyph sockets: Insertable glyphs that boost all nodes within radius
- Multiple board orientations · you choose which direction to expand
- Resolve Points earned from: rift completions, boss kills, quest completion, exploration milestones

### 4. Itemization Depth (Aspects, Tempering, Masterworking)

**EDILAS Adaptation:**
- **Imprints**: Extract unique effects from Legendary items at the Soul Altar. Apply to other gear. (Limited uses per item)
- **Tempering**: At the Tempering Station, add affixes from categories (Offensive, Defensive, Utility, Elemental). Costs rare materials. Random within category.
- **Refinement**: At the Crystal Forge, boost item stats incrementally. Every 5th refinement massively boosts one random stat. Uses crystal shards from rift completions.

### 5. The Loot Fountain

**EDILAS Adaptation:** When enemies die, loot physically drops as animated sprites that bounce and settle. Higher rarity items have a colored glow pillar (visible from far away). Legendary drops trigger a brief screen flash and unique sound. Mythic drops trigger screen shake + choir sound + golden particle explosion. Make EVERY rare drop feel like a celebration.

---

## Dead Cells · EDILAS design ideas

### 1. Weapon Identity Philosophy

**Weapon Identity Examples:**

| Weapon | Unique Mechanic | Playstyle Change |
|--------|----------------|-----------------|
| **Rusty Shortsword** | Fast 3-hit combo, 3rd hit has knockback | Aggressive rush, hit and retreat |
| **Executioner's Axe** | Slow, massive damage. Crits enemies below 25% HP | Finisher · pair with fast off-hand |
| **Frost Bow** | Arrows slow enemies. Fully charged shot freezes | Kite and control, setup combos |
| **Venom Daggers** | Fast attacks apply stacking poison. 5 stacks = explosion | Apply and retreat, DOT focus |
| **Spirit Staff** | Summons ghost projectiles that orbit you | Defensive casting, proximity damage |
| **Blood Katana** | Attacks drain your HP but deal 2x damage. Kills heal | High risk/reward, lifesteal berserker |
| **Bone Whip** | Long range, pulls enemies toward you | Crowd control, combo setup |
| **Riot Shield** | Perfect block reflects projectiles + stuns | Counter-based, defensive mastery |
| **Ashbringer** (Legendary) | Fire trail behind every swing. Standing in fire heals you | Zone control, area denial |
| **Void Scythe** (Mythic) | Hits enemies in a parallel dimension simultaneously | Reality-warping AoE |

### 2. Boss Cell Difficulty Tiers

**EDILAS Pact System (Already Exists · Enhance):**
Pacts are voluntary difficulty modifiers inspired by Hades' Pact of Punishment and Dead Cells' Boss Cells:

| Pact | Effect | Reward Multiplier |
|------|--------|-------------------|
| **Pact of Frailty** | Player has 50% max HP | +25% XP, +15% loot quality |
| **Pact of Fury** | Enemies attack 30% faster | +20% XP, +10% gold |
| **Pact of Darkness** | Permanent fog, reduced visibility | +30% loot quality |
| **Pact of Famine** | Food buffs last 50% shorter | +15% XP, rare material drops |
| **Pact of the Void** | Random corruption surges during dungeons | +40% loot quality |
| **Pact of Silence** | No UI · no health bar, no minimap | +50% all rewards |
| **Pact of Blood** | Enemies don't drop healing items | +35% XP |
| **Pact of Time** | Day/night cycle moves 3x faster | +20% all rewards |

Pacts stack. Running all 8 simultaneously gives massive reward multipliers and unlocks the "Architect of Pain" achievement + exclusive cosmetics.

### 3. Cells and Blueprint Progression

**EDILAS Adaptation · Essence System:**
- **Gold**: Standard currency, used for shops, repairs, building materials
- **Ancient Essence**: Permanent currency from bosses, rifts, and rare drops. Spent at the Soul Altar to:
  - Unlock new weapon blueprints for crafting
  - Upgrade Imprint slots (boss ability absorption)
  - Purchase Resolve Board nodes
  - Unlock new building block types
- Essence persists across NG+ cycles, creating a permanent sense of progression even when the story resets

### 4. Side-Scroll Combat Feel

**EDILAS Boss Fight Implementation:**
All side-scroll boss fights MUST have:
- Hitstop on heavy hits (3-5 frames)
- Screen shake on critical hits and boss abilities
- Particle effects matched to weapon element
- Dodge roll with 8 i-frames (at 60fps = 133ms of invincibility)
- Attack cancelling into dodge after the first 30% of the animation
- Boss telegraph animations (0.5-1.5 second wind-up before attacks)
- Punish windows after boss attack sequences (2-3 seconds of vulnerability)
- Phase transitions with brief invincibility + arena change

---

## Solo Leveling · EDILAS design ideas

### 1. The Mark of the Chosen IS The System
In EDILAS, the Mark on the player's arm is a literal in-world System. Other characters can see the Mark but not the interface it projects. The player sees:
- Floating stat screens
- Quest notifications
- Daily mission alerts
- System Store access
- Level-up effects

This is DIEGETIC UI · the character is aware of the interface. NPCs sometimes comment on you "staring at nothing" or "that strange light from your arm." The Wizard NPC eventually discovers the Mark is connected to the Architects who created EDILAS.

### 2. Hunter Rank Progression

**EDILAS Rank Progression:**

| Rank | Level Range | Unlock | World Impact |
|------|------------|--------|-------------|
| **E-Rank** (Novice) | 1-5 | Basic System features | Haven only |
| **D-Rank** (Apprentice) | 6-12 | Daily quests, basic System Store | Rotwood accessible |
| **C-Rank** (Professional) | 13-20 | Skill extraction, expanded Store | Ashlands accessible |
| **B-Rank** (Elite) | 21-30 | Shadow imprints, rift access | Drowned Depths accessible |
| **A-Rank** (Master) | 31-40 | Full System Store, pact system | Bone Wastes + Void accessible |
| **S-Rank** (Champion) | 41-50 | Transcendent abilities, army command | EDILAS approach |
| **National** (Transcendent) | 50+ (NG+) | Reality manipulation, shadow army | Post-game god mode |

Each rank-up triggers a dramatic System notification visible on screen with particle effects and a unique chime. NPCs react to your rank · early game they treat you as a nobody, late game they bow or flee.

### 3. Daily Quests with Consequences

**EDILAS Daily System Quests:**
Each day, The System generates 3 daily quests:
- Physical: "Defeat 10 enemies" / "Mine 20 ore" / "Walk 500 tiles"
- Skill: "Craft 5 items" / "Cook 3 meals" / "Fish for 10 minutes"
- Exploration: "Discover a new area" / "Open 3 chests" / "Gather 15 resources"

**Completion Rewards:** System XP (separate from regular XP, goes toward rank progression), System Coins (for the System Store), stat point fragments.

**Failure Penalty:** If all 3 are ignored for a full day, the System summons a "Shadow Trial" · a forced encounter in a pocket dimension where the player must survive waves of shadow enemies. Failing the Shadow Trial costs 10% current gold and a temporary debuff. Succeeding gives double the daily rewards.

This creates a Solo Leveling-style tension: the System is an ally, but it DEMANDS growth.

### 4. Shadow Extraction → Imprint System

**EDILAS Imprint System:**
- After defeating a boss, the System offers "Imprint Extraction"
- Success rate: 50% base, increased by Resolve stat and rank
- Successful imprint stores the boss's signature ability as a usable skill
- Imprints occupy special slots (start with 1, unlock up to 5)
- Each imprint has a cooldown (60-180 seconds)
- Imprints can be leveled by defeating the same boss again

**Example Imprints:**

| Boss | Imprint Ability | Cooldown | Effect |
|------|----------------|----------|--------|
| Harvest Horror | Vine Eruption | 90s | Thorny vines erupt in a line, rooting enemies for 3s |
| Blight Mother | Toxic Spore Cloud | 120s | AoE poison cloud dealing DOT for 10s |
| Stone Titan | Earth Shield | 60s | Stone shell absorbs next 3 hits |
| Kraken | Tentacle Slam | 90s | Massive AoE slam + knockback |
| Void Sovereign | Phase Shift | 45s | Become intangible for 2s, passing through enemies |
| Ancient Dragon | Dragon's Breath | 180s | Channeled fire cone dealing massive damage for 5s |

### 5. The System Store

**EDILAS System Store:**
- Unlocks at D-Rank
- Uses "System Coins" earned from daily quests, rank-ups, and Shadow Trials
- Stock refreshes weekly
- Items are EXCLUSIVE to the store · can't be crafted or found elsewhere

**System Store Inventory Examples:**

| Item | Cost | Effect |
|------|------|--------|
| Health Potion (System) | 10 coins | Instant full heal (no animation delay) |
| Return Crystal | 25 coins | Instant teleport to last visited city |
| XP Scroll (1hr) | 50 coins | Double XP for 1 hour |
| Stat Reset Potion | 100 coins | Reallocate all stat points |
| Blueprint: Shadow Forge | 500 coins | Crafting station for shadow-infused weapons |
| Rank Skip Token | 1000 coins | Skip one rank requirement (once per playthrough) |
| Architect's Memory | 2500 coins | Reveals one hidden lore fragment location |

### 6. The Power Fantasy Escalation

**EDILAS Power Scale:**

| Phase | Player Power | Enemy Scale | Feeling |
|-------|-------------|-------------|---------|
| Early (E-D) | Struggling to kill wolves | Single enemies are threats | Vulnerability, survival |
| Mid (C-B) | Clearing dungeon rooms efficiently | Packs are manageable, elites are threats | Growing confidence |
| Late (A-S) | Devastating groups, soloing bosses | Only bosses and titans challenge you | Power fantasy kicks in |
| Post-game (National) | One-shotting former bosses, commanding shadow army | Rift enemies scale infinitely | God-mode with infinite challenge |
