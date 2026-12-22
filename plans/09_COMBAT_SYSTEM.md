# 09 · COMBAT SYSTEM

All four combat modes, weapon design, mastery trees, and boss fight philosophy.

---

## COMBAT MODE 1: ISOMETRIC OVERWORLD

### Mechanics
- **Real-time** combat on the isometric grid
- **Click-to-attack** with directional aiming (attack faces mouse direction)
- **Dodge roll** with 8-directional movement (Shift + direction)
- **Stamina system** · attacks, dodges, and sprinting consume stamina. Stamina regenerates when not attacking.
- **Positional combat** · flanking enemies deals +25% damage, attacking from behind deals +50%
- **Aggro radius** · enemies aggro when player enters their detection range (varies by enemy type)

### Basic Controls (Overworld)
| Action | Key | Stamina Cost |
|--------|-----|-------------|
| Light Attack | Left Click | 5 stamina |
| Heavy Attack | Hold Left Click | 15 stamina |
| Dodge Roll | Shift + Direction | 10 stamina |
| Block | Right Click (hold) | 3 stamina per hit absorbed |
| Parry | Right Click (timed) | 0 (perfect timing rewards) |
| Ability 1-4 | 1/2/3/4 keys | Varies (cooldown-based) |
| Sprint | Hold Shift | 2 stamina/second |
| Switch Weapon | Q | 0 |

### Combo System
Certain weapon types have combo chains:
```
Sword: Light → Light → Light = 3-hit combo (3rd hit has knockback)
Sword: Light → Light → Heavy = Launching uppercut (knocks enemy airborne)
Sword: Heavy → Light = Overhead slam → quick horizontal sweep
Axe: Heavy → Heavy = Double overhead chop (massive stagger)
Daggers: Light → Light → Light → Light → Light = 5-hit flurry (5th hit crits)
Staff: Light → Ability = Quickcast (ability has reduced cooldown)
```

### Status Effects
| Effect | Application | Duration | Damage/Effect |
|--------|------------|----------|--------------|
| **Poison** | Poison weapons, enemy attacks | 10s | 3% max HP per second |
| **Burn** | Fire weapons, fire enemies | 8s | 5% max HP per second, spread to nearby |
| **Freeze** | Ice weapons, ice enemies | 5s | Slows 50%, then full freeze at 3 stacks |
| **Bleed** | Critical hits, serrated weapons | 12s | 2% max HP per second, stacks up to 5 |
| **Stun** | Shield bash, hammer, parry | 2-3s | Cannot act |
| **Corruption** | Corruption enemies, void damage | 15s | -25% healing received, vision distortion |
| **Weaken** | Curse effects, debuff abilities | 10s | -20% damage dealt |
| **Expose** | Armor-piercing attacks | 8s | +30% damage taken |

---

## COMBAT MODE 2: TOP-DOWN DUNGEONS

### Differences from Overworld
- **Tighter camera** · less room to maneuver, more claustrophobic
- **Room clearing** · doors lock until all enemies in room are defeated
- **Trap awareness** · floor traps visible with perception (spike plates, poison vents, arrow traps)
- **Environmental interaction** · push barrels into enemies, lure them into traps, use chokepoints

### Dungeon-Specific Mechanics
| Mechanic | Description |
|----------|------------|
| **Fog of War** | Only explored areas visible, creates tension |
| **Torch Radius** | Light source determines vision range |
| **Ambushes** | Enemies can hide behind corners, in shadows |
| **Boss Rooms** | Large rooms with boss encounter, transition to side-scroll for gate/major bosses |
| **Treasure Mimics** | Some chests are enemies (5% chance) |
| **Floor Hazards** | Lava pools, ice patches (slippery), poison gas, darkness zones |

---

## COMBAT MODE 3: SIDE-SCROLL BOSS FIGHTS

### Overview
Major boss fights (Gate Bosses, Dungeon Final Bosses, Story Bosses) transition to side-scroll perspective for intense, pattern-based combat inspired by Dead Cells and Hollow Knight.

### Player Moveset (Detailed)
```
GROUND STATE:
├── Walk (3 tiles/sec)
├── Run (5 tiles/sec, costs stamina)
├── Light Attack (weapon-dependent, 8-15 frames)
│   └── Can chain into combo (up to 3-5 hits depending on weapon)
├── Heavy Attack (20-30 frames, super armor frames 8-20)
├── Block (hold, stamina drain per hit)
├── Parry (5-frame window, stuns boss 2s on success)
├── Dodge Roll (12 frames, 8 i-frames, 0.5s cooldown)
├── Crouch (reduce hitbox, some attacks pass overhead)
├── Interact (pick up drops, activate arena mechanics)
└── Jump → enters AIR STATE

AIR STATE:
├── Air Attack (downward slash, 10 frames)
├── Plunge Attack (Hold Down + Attack, fast fall with AoE on landing)
├── Air Dodge (8 i-frames, changes direction)
├── Double Jump (unlocked at C-Rank)
├── Wall Jump (against arena walls)
└── Ability Use (some abilities work mid-air)
```

### Boss Design Philosophy (Dead Cells Inspired)
Every boss follows three rules:
1. **Every attack is telegraphed** · the player should ALWAYS know what's coming 0.5-1.5 seconds before it hits
2. **Every attack has a punish window** · after each attack sequence, the boss is vulnerable for 1-3 seconds
3. **Damage is fair** · a skilled player should be able to no-hit any boss; an average player should beat it in 3-5 attempts

### Attack Telegraph Types
| Telegraph | Visual | Timing |
|-----------|--------|--------|
| Ground Slam | Boss raises arm, red glow on impact zone | 1.0s wind-up |
| Projectile | Boss pulls back, projectile charge visible | 0.5s wind-up |
| Dash Attack | Boss crouches, directional arrow on ground | 0.8s wind-up |
| AoE Explosion | Boss centers, expanding circle indicator | 1.5s wind-up |
| Summon | Boss raises hand, portals appear at spawn locations | 1.0s wind-up |
| Beam | Boss aims, thin line shows beam path | 0.7s wind-up, 0.3s sweep |

---

## COMBAT MODE 4: 1V1 DUELS

### Overview
Story-driven 1v1 fights against important NPCs or rivals. Uses side-scroll perspective but in smaller arenas with unique rules.

### Duel Rules
- No abilities · pure weapon skill
- Best of 3 rounds
- Stamina regeneration is faster (encouraging aggressive play)
- Parry system is amplified · perfect parries deal counter-damage
- Health doesn't regenerate between rounds

### Story Duels
| Opponent | Context | Special Rules |
|----------|---------|--------------|
| Marcus (training) | Chapter 1 tutorial | Deals reduced damage, teaches mechanics |
| Commander Steel | Chapter 5 story | Tests if you're worthy to know EDILAS's location |
| The Betrayer | Chapter 3 confrontation | Emotionally charged, opponent uses your gifted weapons |
| The Wanderer | Chapter 6 test | Previous Chosen, uses ancient techniques |
| The Herald | Chapter 7 penultimate | Corruption abilities, arena shifts |

---

## WEAPON TYPES AND MASTERY

### Weapon Categories (18 Types)

| Category | Weapon Types | Speed | Damage | Range | Special |
|----------|-------------|-------|--------|-------|---------|
| **Swords** | Shortsword, Longsword, Greatsword | Med-Slow | Med-High | Med | Combo chains |
| **Axes** | Hatchet, Battleaxe, Greataxe | Slow | High | Med | Stagger bonus |
| **Daggers** | Dagger, Kris, Stiletto | Fast | Low | Short | Crit bonus, backstab |
| **Spears** | Spear, Halberd, Lance | Med | Med | Long | Reach advantage |
| **Hammers** | Mace, Warhammer, Maul | Very Slow | Very High | Med | Armor piercing |
| **Bows** | Shortbow, Longbow, Composite Bow | Med | Med | Very Long | Charged shots |
| **Crossbows** | Light Crossbow, Heavy Crossbow | Slow | High | Long | No charge needed |
| **Staves** | Wood Staff, Crystal Staff, Arcane Staff | Med | Med (Magic) | Long | Spell enhancement |
| **Wands** | Wand, Scepter, Orb | Fast | Low (Magic) | Med | Rapid casting |
| **Shields** | Buckler, Kite Shield, Tower Shield | - | Low | Short | Block/parry focused |
| **Throwing** | Knives, Javelins, Bombs | Fast | Med | Long | Consumable ammo |
| **Whips** | Leather Whip, Chain Whip, Bone Whip | Med | Med | Long | Pull/stun |
| **Claws** | Iron Claws, Beast Claws, Void Claws | Very Fast | Low | Short | Bleed application |
| **Scythes** | Sickle, War Scythe, Soul Reaper | Med | High | Long | Lifesteal bonus |
| **Guns** | Flintlock, Musket, Hand Cannon | Very Slow | Very High | Very Long | Ammo required |
| **Fists** | Gauntlets, Cestus, Power Gloves | Very Fast | Low | Very Short | Stun chain |
| **Totems** | Summoning Totem, Spirit Bell | Slow | Indirect | N/A | Summon minions |
| **Dual Wield** | Any two one-hand weapons | Varies | Varies | Varies | Cannot block, dodge bonus |

### Weapon Mastery Trees
Each weapon type has a mastery tree with 20 levels:

```
SWORD MASTERY (Example)
│
├── Level 1: Basic Proficiency (+5% damage)
├── Level 3: Quick Draw (first attack after sheathe is instant)
├── Level 5: Combo Extension (+1 hit to combos)
├── Level 7: Parry Mastery (+3 frame parry window)
├── Level 10: Heavy Slash (new heavy attack with AoE)
│   ├── Level 12: Executioner (crits below 25% HP)
│   └── Level 12: Whirlwind (360° spin attack)
├── Level 14: Counter Stance (auto-parry for 2s, high stamina cost)
├── Level 16: Blade Dance (5-hit rapid combo, invincible during)
├── Level 18: Sword Aura (attacks project a ranged slash wave)
└── Level 20: MASTER: Dimensional Slash (attack hits in 3 directions simultaneously)
```

Mastery XP is earned by using the weapon type in combat. Different actions give different XP:
- Kill with weapon: 10 XP
- Perfect parry: 5 XP
- Combo finish: 3 XP
- Boss kill: 50 XP

---

## ENEMY WEAKNESS SYSTEM

### Elemental Wheel
```
Fire → strong against → Ice → strong against → Nature
  ↑                                                  |
  └──────────── strong against ←─────────────────────┘

Void ←→ Light (mutual weakness)

Physical types: Slash, Pierce, Blunt (each enemy resistant to one, weak to another)
```

### Enemy Armor Types
| Armor Type | Weak To | Resistant To |
|-----------|---------|-------------|
| Flesh | Slash, Fire | Blunt |
| Bone | Blunt, Ice | Pierce |
| Metal | Blunt, Lightning | Slash |
| Wood/Plant | Fire, Slash | Pierce, Nature |
| Spirit | Light, Void | Physical |
| Corruption | Light, Purification | Void, Corruption |

### Weakness Discovery
The Bestiary (unlocked via Journal) tracks discovered weaknesses. First encounter with an enemy type: all weaknesses are "???". As you fight them:
- 5 kills: Resistance type revealed
- 10 kills: Weakness type revealed
- 25 kills: Full stat breakdown revealed
- 50 kills: Enemy becomes "Mastered" · permanent +10% damage bonus against that type
