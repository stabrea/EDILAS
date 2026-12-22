# 15 · ENEMIES AND BOSSES

Enemy taxonomy, combat behaviors, elite affixes, all bosses, and titan design.

---

## ENEMY TAXONOMY

### By Biome and Level

**Haven (Lv 1-5):**
| Enemy | Level | HP | Behavior | Drops |
|-------|-------|-----|----------|-------|
| Green Slime | 1 | 15 | Wander, chase on sight | Slime gel, coins |
| Corrupted Rabbit | 2 | 20 | Flee until cornered, then lunge | Rabbit hide, meat |
| Wild Wolf | 3-4 | 35 | Pack hunt, flank player | Wolf pelt, fang |
| Corrupted Deer | 4-5 | 50 | Charge attack, flee at low HP | Venison, antler |
| Night Crawler | 5 | 45 | Night-only, ambush from shadows | Shadow silk, dark gem |

**Rotwood (Lv 5-12):**
| Enemy | Level | HP | Behavior | Drops |
|-------|-------|-----|----------|-------|
| Fungal Crawler | 5-7 | 40 | Slow, poison cloud on death | Spore cap, poison gland |
| Spore Sprite | 6-8 | 25 | Ranged spore projectiles, float | Fairy dust, glowing spore |
| Rot Wolf | 7-9 | 60 | Fast, applies poison on bite | Corrupted pelt, rot fang |
| Corrupted Ent | 8-10 | 120 | Slow, high HP, root attack | Twisted wood, living bark |
| Poison Toad | 6-8 | 45 | Tongue grab, poison spit | Toad skin, poison sac |
| Blighted Bear | 10-12 | 150 | Charge, swipe, enrage at low HP | Bear hide, beast core |
| Mycelium Network | 9-11 | 80 | Stationary, spawns minions | Mycelium thread, rare mushroom |

**Ashlands (Lv 12-20):**
| Enemy | Level | HP | Behavior | Drops |
|-------|-------|-----|----------|-------|
| Fire Imp | 12-14 | 55 | Teleport, fireball ranged | Fire shard, imp horn |
| Magma Slime | 13-15 | 70 | Leaves fire trail, splits on death | Lava gel, fire crystal |
| Ash Wraith | 14-16 | 50 | Phase through walls, life drain | Wraith essence, ash pearl |
| Lava Crawler | 15-17 | 90 | Burrows, erupts under player | Obsidian shell, heat core |
| Ember Wolf | 16-18 | 85 | Fire breath attack, pack leader buff | Ember pelt, blaze fang |
| Corrupted Phoenix | 18-20 | 200 | Flies, fire rain, resurrects once | Phoenix feather, rebirth ash |

**Drowned Depths (Lv 20-28):**
| Enemy | Level | HP | Behavior | Drops |
|-------|-------|-----|----------|-------|
| Drowned One | 20-22 | 100 | Slow, grabs, pulls underwater | Waterlogged gear, coral |
| Coral Golem | 21-23 | 180 | Slow, heavy hits, coral shield | Living coral, sea stone |
| Siren Singer | 22-24 | 70 | Ranged sonic attack, charm | Pearl, enchanted scale |
| Depth Lurker | 23-25 | 120 | Ambush from water, tentacles | Dark ink, lurker eye |
| Abyssal Jellyfish | 24-26 | 60 | Electric aura, drifts toward player | Bio-light, shock gland |
| Leviathan Spawn | 26-28 | 250 | Large, charges, tail sweep | Sea dragon scale, abyssal fang |

**Bone Wastes (Lv 28-36):**
| Enemy | Level | HP | Behavior | Drops |
|-------|-------|-----|----------|-------|
| Skeleton Warrior | 28-30 | 110 | Sword/shield combo, blocks | Ancient bone, rusty weapon |
| Sand Wraith | 29-31 | 80 | Teleports through sand, life drain | Sand glass, wraith dust |
| Bone Construct | 30-33 | 220 | Assembled from parts, throws bones | Construct core, bone plate |
| Temporal Anomaly | 32-34 | 100 | Rewinds time (heals), slows player | Time shard, paradox crystal |
| Mummy Lord | 33-35 | 180 | Curse attacks, summons minions | Ancient wrap, curse amulet |
| Death Knight | 35-36 | 300 | Combat tactics, parries, combos | Knight's soul, dark armor piece |

**The Void (Lv 36-44):**
| Enemy | Level | HP | Behavior | Drops |
|-------|-------|-----|----------|-------|
| Phase Stalker | 36-38 | 130 | Phases in/out, backstab | Phase crystal, void silk |
| Void Wraith | 37-40 | 100 | Erasure touch (% HP damage) | Void essence, null fragment |
| Dimension Crawler | 39-41 | 170 | Attacks from parallel dimension | Dimension shard, reality thread |
| Reality Eater | 40-42 | 250 | Consumes terrain, grows stronger | Reality core, eaten memory |
| Echo Copy | 41-43 | Varies | Mirrors player stats/abilities | Echo crystal, mirror shard |
| Null Being | 43-44 | 400 | Immune to one damage type (rotates) | Null stone, void heart |

**EDILAS (Lv 44-50, Post-Game):**
| Enemy | Level | HP | Behavior | Drops |
|-------|-------|-----|----------|-------|
| Garden Guardian | 44-46 | 300 | Protects EDILAS, nature magic | Living seed, golden bark |
| Shepherd Sentinel | 46-48 | 350 | System-like abilities, data attacks | System fragment, shepherd code |
| Architect Construct | 48-50 | 500 | Reality manipulation, divine power | Architect shard, creation essence |

---

## ENEMY BEHAVIOR PATTERNS

| Behavior | Description | Used By |
|----------|------------|---------|
| **Wander** | Roams randomly, aggros on sight within range | Slimes, deer, wolves |
| **Chase** | Direct pursuit of player, gives up after losing sight | Most melee enemies |
| **Swoop** | Approach fast, attack, retreat, repeat | Imps, sprites, wraiths |
| **Ranged** | Maintain distance, fire projectiles, flee if approached | Archers, mages, sirens |
| **Ambush** | Hidden until player is close, surprise attack | Lurkers, crawlers, night enemies |
| **Support** | Stay near other enemies, buff/heal allies | Shamans, leaders, healers |
| **Phase** | Alternate between physical and intangible states | Wraiths, void enemies |
| **Pack** | Coordinate with nearby same-type enemies, flank | Wolves, bandits, skeleton groups |
| **Stationary** | Don't move, attack anything in range | Turrets, plants, mycelium |
| **Berserk** | Normal until low HP, then attack speed doubles | Bears, constructs, bosses (phase 3) |
| **Mimic** | Copy player's last used attack pattern | Echo Copies, some bosses |

---

## ELITE AFFIX SYSTEM

Any enemy can spawn as an Elite (5% chance, higher in rifts). Elites have:
- 3x HP
- 1.5x damage
- 1-3 random affixes
- Guaranteed rare+ loot drop
- Golden border on health bar
- Unique name (generated: "Venomous" + enemy type, "Blazing" + enemy type, etc.)

### Affix Pool
| Affix | Effect |
|-------|--------|
| **Vampiric** | Heals 10% of damage dealt |
| **Thorns** | Reflects 15% damage to attacker |
| **Teleporter** | Blinks to random position every 5 seconds |
| **Freezing** | Attacks apply slow, 3 stacks = freeze |
| **Burning** | Leaves fire trail, attacks apply burn |
| **Shielded** | Regenerating shield (must be burst through) |
| **Summoner** | Spawns 2 minions every 15 seconds |
| **Berserker** | Damage increases as HP decreases |
| **Assassin** | Turns invisible, ambushes |
| **Juggernaut** | Immune to knockback and stun |
| **Arcane** | Spawns rotating arcane beams |
| **Corrupted** | Spreads corruption on death (AoE) |

---

## GATE BOSSES (Side-Scroll, Detailed)

### Harvest Horror (Haven → Rotwood)
**Lore:** A once-beautiful scarecrow corrupted by the spreading darkness. Farmers speak of it with dread.
**Arena:** Open field with hay bales as platforms, corrupted crops as hazards.
- **Phase 1 (100-70%):** Vine Whip (horizontal sweep), Poison Seed Toss (3 arcing projectiles), Summon Scarecrows (2 minions)
- **Phase 2 (70-30%):** Floor Roots (erupting ground hazard), Spore Cloud (left side fills with poison), faster Vine Whips
- **Phase 3 (30-0%):** Berserk · all attacks chained rapidly, arena shrinks as corruption creeps from edges
- **Imprint:** Vine Eruption (line of thorns, roots enemies for 3s)

### Blight Mother (Rotwood → Ashlands)
**Lore:** The heart of Rotwood's fungal corruption. She was the forest's guardian spirit before the corruption took her.
**Arena:** Underground fungal cavern, mushroom platforms, dripping ceiling.
- **Phase 1:** Spore Burst (radial projectiles), Tendril Grab (floor hazard that pulls player), Mycelium Wall (temporary barrier)
- **Phase 2:** Floor becomes toxic (safe mushroom platforms only), Minion Spawn (fungal crawlers), ceiling drip acid
- **Phase 3:** Arena fills with spores (timed safe bubbles), Desperation Scream (screen-wide wave, must dodge)
- **Imprint:** Toxic Spore Cloud (AoE poison zone, 10s duration)

### Stone Titan (Ashlands → Drowned Depths)
**Lore:** An ancient golem animated by the Ember Tyrant to guard the passage. Built from volcanic rock and ancient dwarven machinery.
**Arena:** Volcanic cliff face, lava below, stone platforms.
- **Phase 1:** Slow Fist Slam (shockwave), Boulder Throw (arcing projectile), Ground Pound (cracks form in platforms)
- **Phase 2:** Splits into 3 smaller stone warriors that attack independently
- **Phase 3:** Reassembles with glowing crystal weak points · must hit exposed cores while dodging faster attacks
- **Imprint:** Earth Shield (stone shell absorbs next 3 hits, 60s CD)

### Kraken (Drowned Depths → Bone Wastes)
**Lore:** An ancient sea creature driven mad by the Drowned Queen's corruption.
**Arena:** Ship deck during storm, water on both sides, mast as high platform.
- **Phase 1:** Tentacle Slams (from sides), Ink Cloud (vision obscure), Water Spout (vertical geyser)
- **Phase 2:** Water level rises · lower platforms submerge, fight on upper deck and mast
- **Phase 3:** Full body emerges · massive horizontal sweep, eye beam (tracks player), must hit eyes
- **Imprint:** Tentacle Slam (massive AoE slam + knockback, 90s CD)

### Sand Wyrm (Bone Wastes → The Void)
**Lore:** The Bone Emperor's mount, a creature older than the corruption itself.
**Arena:** Open desert with bone pillars, sand floor.
- **Phase 1:** Burrows underground (sand trail visible), erupts under player, debris shower
- **Phase 2:** Arena becomes quicksand (bone platforms only safe), wyrm circles below
- **Phase 3:** Full body emergence · sweeping tail attack, sandstorm breath, must climb body to reach head weak point
- **Imprint:** Sand Dive (burrow underground for 3s, erupt at target location for massive damage, 120s CD)

### Void Sovereign (The Void → EDILAS approach)
**Lore:** The Monarch of The Void · a being that weaves reality like cloth. Both ruler and gate guardian, it stands between the player and the final pilgrimage.
**Arena:** Floating void platforms, no ground, starfield background.
- **Phase 1:** Reality Tear (line attack that removes platform segment), Thread Pull (yanks player to location), Dimension Fold (teleport + attack)
- **Phase 2:** Timeline Split · platforms rearrange, gravity shifts, attacks come from unexpected directions. Two temporal copies of the arena overlap.
- **Phase 3:** Erasure · creates duplicate of itself, both attack, one is vulnerable (other takes no damage). Swaps randomly. Arena fragments dissolve into void.
- **Imprint:** Phase Shift (become intangible for 2s, pass through enemies/attacks, 45s CD)

---

## ROAMING TITANS (World Bosses)

5 massive creatures that roam specific biomes. They're visible from far away (unique sprite, much larger than normal enemies). Defeating them requires preparation, specific gear, and potentially companion help.

| Titan | Biome | Level | HP | Behavior | Unique Drop |
|-------|-------|-------|-----|----------|-------------|
| **The Hollow** | Rotwood | 35 | 5000 | Corrupts tiles it walks on, spawns minions | Hollow Heart (summon titan's ghost in combat) |
| **Molten Behemoth** | Ashlands | 40 | 7000 | Leaves lava trail, ground slam earthquakes | Behemoth Core (fire immunity while held) |
| **Deep Mother** | Drowned | 42 | 6000 | Floods area, tentacle attacks from water | Deep Pearl (permanent water breathing) |
| **Time Devourer** | Bone Wastes | 45 | 8000 | Time stop zones, reverts killed enemies | Temporal Lens (slow time in area for 5s) |
| **Reality Breaker** | The Void | 50 | 10000 | Erases terrain, splits into dimensions | Reality Anchor (immune to void effects) |

Titans respawn every 56 in-game days. Each kill drops unique materials for Titan-tier crafting recipes (the strongest non-Mythic equipment in the game).
