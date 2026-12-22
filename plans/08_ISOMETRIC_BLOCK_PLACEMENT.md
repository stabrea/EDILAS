# 08 · ISOMETRIC BLOCK PLACEMENT SYSTEM

The building system · EDILAS's version of Minecraft block placement in an isometric world.

---

## OVERVIEW

Players can place and remove blocks on the isometric overworld grid. This isn't just decoration · it's a core gameplay system. Buildings attract NPCs, functional blocks enable crafting, walls protect settlements, and the quality of your structures affects the Hearth Rating (which provides gameplay buffs).

---

## GRID SYSTEM

### Diamond Grid
The isometric world uses a diamond (rotated square) grid. Each tile has:
- **X, Y coordinates** on the grid (integer positions)
- **Z layer** (height: 0 = ground, 1 = first floor, 2 = second floor, 3 = roof)
- **Block ID** or empty

### Placement Rules
1. **Support Required:** A block at Z > 0 must have a block directly below it (Z-1) OR a horizontally adjacent block at the same Z with ground support chain
2. **No Floating Blocks:** Blocks without support collapse after 2 seconds, dropping 75% resources
3. **Material Span Limits:** Maximum unsupported horizontal span per material:

| Material | Max Span (tiles) | Max Height (Z layers) | Notes |
|----------|------------------|-----------------------|-------|
| Thatch | 1 | 1 | Roof only, degrades in rain |
| Wood Plank | 3 | 3 | Standard early-game material |
| Log | 2 (pillar only) | 4 | Vertical support, not horizontal |
| Cobblestone | 3 | 3 | Same as wood, heavier aesthetic |
| Stone Brick | 5 | 4 (all Z layers) | Mid-game standard |
| Sandstone | 4 | 4 | Slightly weaker than stone |
| Clay Tile | 2 (roof only) | N/A | Roof material, not structural |
| Glass Pane | 2 | 3 | Fragile, needs adjacent support |
| Iron Beam | 7 | 4 | Bridges, wide rooms, tall towers |
| Obsidian | 8 | 4 | Fire/lava resistant, very heavy |
| Crystal Block | 6 | 4 | Emits light, mid-late game |
| Void Stone | Unlimited | 4 | Anti-corruption, endgame material |
| Living Wood | Unlimited | 4 | EDILAS-only, self-repairs 1 HP/min |

4. **Collision:** Cannot place blocks where entities (player, NPCs, enemies) currently stand
5. **Terrain Restriction:** Cannot place on water (build Bridge Planks first), lava (Obsidian foundation required), or corruption-level-5+ tiles (place Ward Stone to cleanse first)
6. **Build Zones:** Inside settlements, building is unrestricted. In the wild, building is limited to claimed areas (Settlement Flag claims 32x32 tiles). Max 3 Settlement Flags per save.
7. **Terrain Elevation:** The overworld has flat terrain within biomes. At biome boundaries and near cliffs/rivers, blocks auto-snap to the nearest valid grid position. Blocks cannot be placed on slopes steeper than 1 Z-level per 2 tiles · place Foundation Blocks to level terrain first.

### Block Durability and Destruction

Blocks have durability that determines how much damage they can absorb during raids or corruption surges:

| Material | Durability (HP) | Corruption Resist | Notes |
|----------|----------------|-------------------|-------|
| Thatch | 20 | None | Burns instantly from fire |
| Wood Plank | 50 | None | Burns in 10 seconds from fire |
| Log | 75 | None | Burns in 15 seconds |
| Cobblestone | 80 | Low | |
| Stone Brick | 120 | Medium | |
| Sandstone | 90 | Low | |
| Glass Pane | 15 | None | Shatters from any hit |
| Iron Beam | 200 | Medium | |
| Obsidian | 300 | High | Immune to fire/lava |
| Crystal Block | 150 | High | Emits light even when damaged |
| Void Stone | 500 | Immune | Cannot be corrupted |
| Living Wood | 100 | Immune | Self-repairs 1 HP/min |

**Raid Interaction:** During settlement raids (doc 13), enemies target blocks. Walls absorb damage, doors can be breached, and defensive structures (Arrow Towers, Cannons from doc 13) are placed as blocks. Players must repair damaged blocks with materials or let them collapse.

**Corruption Damage:** Blocks in corruption zones take passive damage based on corruption level:
- Level 1-2: No damage
- Level 3: 1 HP/minute to non-resistant blocks
- Level 4: 3 HP/minute
- Level 5: 10 HP/minute (destroys wood in 5 minutes)
- Blessed building materials (crafted with Purification Sprout) gain +50% corruption resistance

### Placement UI
- **Build Mode Toggle:** Press B to enter/exit Build Mode. Combat is disabled in Build Mode.
- **Block Selection:** Scrollable hotbar of available blocks (bottom of screen). Tab to switch categories.
- **Ghost Preview:** Semi-transparent block at cursor position showing where block will be placed
- **Color Coding:** Green ghost = valid placement, Red ghost = invalid (no support, collision, out of zone), Yellow ghost = valid but structurally weak (near span limit)
- **Rotate:** R key rotates asymmetric blocks (doors, windows, stairs)
- **Remove:** Hold Shift + Click to remove a block (75% resources returned)
- **Undo:** Ctrl+Z undoes the last 10 block placements (within the current Build Mode session)
- **Fill Tool:** Hold Ctrl + Click to fill a horizontal line of blocks between two endpoints (max 10 tiles). Useful for walls and floors.
- **Symmetry Mode:** Press M to toggle mirror-mode · blocks placed on one side auto-place on the mirrored side. Axis set by first two block placements.
- **Z-Layer Toggle:** Mouse wheel or 1-4 keys to select which Z layer you're editing. Non-active layers become semi-transparent.
- **Structural Overlay:** Press H to toggle a color overlay showing structural integrity · green (solid), yellow (near span limit), red (1 block from collapse).
- **Blueprint Quick-Save:** Press P to start blueprint selection mode (drag to select, name, save)

### Biome-Specific Block Visuals

Building blocks take on subtle visual differences based on biome placement:

| Biome | Wood Tint | Stone Tint | Special Effect |
|-------|-----------|------------|----------------|
| Haven | Warm brown | Light gray | Golden torchlight glow |
| Rotwood | Mossy green | Dark gray-green | Faint spore particles near blocks |
| Ashlands | Charred black | Volcanic dark red | Heat shimmer effect |
| Drowned | Waterlogged blue-gray | Barnacled gray-blue | Water drip particles |
| Bone Wastes | Bleached white | Sandy tan | Sand particle drift |
| The Void | Phase-shifted purple | Void-black with stars | Subtle reality shimmer |
| EDILAS | Luminous warm gold | White marble with gold veins | Soft golden glow |

This ensures that player-built structures feel integrated into each biome rather than visually alien.

---

## BLOCK CATEGORIES

### Structural Blocks

| Block | Material Cost | Properties | Visual |
|-------|-------------|------------|--------|
| **Wood Plank** | 2 wood | Floor/wall/ceiling, basic | Light brown |
| **Stone Brick** | 3 stone | Wall, high durability | Gray |
| **Cobblestone** | 2 stone | Floor/wall, rough | Dark gray, uneven |
| **Log** | 1 wood | Pillar/support, natural look | Brown bark texture |
| **Glass Pane** | 3 sand (smelted) | Window, transparent, fragile | Clear/tinted |
| **Iron Beam** | 2 iron ingots | Support, extends span limits | Dark metal |
| **Crystal Block** | 5 crystal shards | Decorative, emits light | Prismatic glow |
| **Thatch** | 5 fiber | Cheap roof, degrades in rain | Yellow-brown |
| **Clay Tile** | 4 clay (fired) | Roof, weather-resistant | Red-brown |
| **Sandstone** | 3 sand + 1 stone | Wall, desert aesthetic | Tan |
| **Obsidian** | 5 obsidian | Wall, fire/lava resistant | Black, glossy |
| **Void Stone** | 10 void essence | Unlimited span, anti-corruption | Black with stars |
| **Living Wood** | Only in EDILAS | Self-repairing, grows over time | Glowing green |

### Door and Access Blocks

| Block | Cost | Properties |
|-------|------|-----------|
| **Wood Door** | 4 wood | Opens/closes, basic |
| **Iron Door** | 6 iron ingots | Stronger, lockable |
| **Reinforced Gate** | 10 iron + 5 wood | Large (2-wide), very durable |
| **Trapdoor** | 3 wood | Floor hatch, opens downward |
| **Ladder** | 2 wood + 1 rope | Vertical access between Z layers |
| **Stairs** | 4 stone or 4 wood | Gradual Z transition |
| **Bridge Plank** | 3 wood | Extends over water/gaps |

### Functional Blocks (Detailed)

#### Workbench
- **Cost:** 4 wood planks
- **Function:** Opens 3x3 crafting grid. Enables basic recipes: tools, simple weapons, furniture, building materials
- **Placement:** Anywhere, indoors or outdoors
- **Interaction:** Right-click to open crafting interface
- **Upgrade Path:** Workbench → Improved Workbench (more recipes) → Master Workbench (all basic recipes)

#### Furnace
- **Cost:** 8 cobblestone
- **Function:** Smelts ore into ingots, cooks raw food, fires clay into bricks
- **Fuel:** Wood, coal, charcoal (1 wood = 8 smelt operations, 1 coal = 16)
- **Processing Time:** 10 seconds per item (real-time, continues while player does other things)
- **Visual:** Smoke particles when active, orange glow from opening
- **Output:** Auto-ejects finished items if output slot is full (drops on ground)

#### Anvil
- **Cost:** 3 iron ingots + 2 iron blocks
- **Function:** Repair equipment (costs materials), combine enchantments, rename items
- **Repair Cost:** 25-50% of crafting cost depending on damage level
- **Combine:** Place two items of same type → combine their enchantments (highest level kept, conflicting ones removed)
- **Rename:** 10 gold per rename. Named items display custom name in tooltip.

#### Enchanting Table
- **Cost:** 1 ancient scroll + 4 gems (any type) + 2 obsidian
- **Function:** Add magical enchantments to weapons, armor, tools
- **Mechanic:** Consumes Enchantment Scrolls (found in dungeons/rifts) + gems as power source
- **Enchantment Pool:** Random selection from available enchantments, weighted by gem type used:
  - Ruby → fire enchantments favored
  - Sapphire → ice enchantments favored
  - Emerald → nature/healing enchantments favored
  - Amethyst → void/shadow enchantments favored
  - Diamond → any enchantment, higher tier chance

#### Brewing Stand
- **Cost:** 3 glass bottles + 1 iron rod + 1 blaze shard (dropped by Ashlands enemies)
- **Function:** Brew potions from ingredients
- **Process:** Base liquid (water/alcohol/oil) + 1-3 ingredients → potion
- **Duration:** 30-60 seconds per brew
- **Failure Chance:** 10% base, reduced by Cooking skill level. Failed brews produce "Mystery Potion" (random effect)

#### Cooking Station
- **Cost:** 6 iron ingots + 4 wood planks
- **Function:** Cook advanced recipes with multiple ingredients
- **Slots:** 4 ingredient slots + 1 seasoning slot + 1 output slot
- **Quality:** Determined by ingredient quality + Cooking skill + recipe mastery
- **Visual:** Steam particles, sizzling sounds, food sprite appears during cooking

#### Loom
- **Cost:** 6 wood + 4 string
- **Function:** Weave cloth from fiber/wool, create banners, tapestries (decorative + Hearth bonus)
- **Products:** Cloth (armor material), colored banners (decoration), rugs (Hearth +1), tapestries (Hearth +2)

#### Sawmill
- **Cost:** 8 wood + 3 iron ingots
- **Function:** Process logs into planks efficiently (1 log → 4 planks vs 1 log → 2 planks by hand)
- **Bonus:** Also crafts furniture frames, weapon handles, building components

#### Kiln
- **Cost:** 10 stone + 3 clay
- **Function:** Fire clay into bricks, pottery, ceramics
- **Products:** Bricks (building material), flower pots (Hearth +1), vases (Hearth +1), ceramic plates (cooking bonus)

#### Arcane Workbench
- **Cost:** Quest reward from Wizard Eldric (Chapter 2)
- **Function:** Craft magical items · runes, scrolls, enchanted ammunition, ward stones
- **Special:** Requires Mana Crystals as power source (mined in Ashlands+)
- **Products:** Rune of Teleportation, Scroll of Fireball, Ward Stone (corruption protection), Mana Potion

#### Tanning Rack
- **Cost:** 6 wood + 4 rope
- **Function:** Process animal hides into leather (light armor material)
- **Process:** Raw Hide + Salt → Leather (1 hour processing)
- **Quality:** Hide quality determines leather quality

#### Crystal Forge (Endgame)
- **Cost:** Unlocked at Rift Tier 25
- **Function:** Infuse weapons and armor with crystal energy for permanent stat boosts
- **Mechanic:** Each refinement costs Crystal Shards + gold. Every 5th refinement massively boosts one random stat.
- **Max Refinements:** 25 per item

#### Soul Altar (Major Story Unlock)
- **Cost:** Unlocked in Chapter 3 story progression
- **Function:** The Imprint extraction station. Place a defeated boss's trophy → attempt extraction → gain boss ability
- **Success Rate:** 50% base + 5% per Resolve point + 10% per duplicate attempt
- **Failure:** Boss trophy consumed. Must defeat boss again for another trophy.

#### Tempering Station
- **Cost:** Unlocked at Rift Tier 10
- **Function:** Add random affixes from a chosen category to equipment
- **Categories:** Offensive (damage, crit, penetration), Defensive (HP, armor, resistance), Utility (speed, carry weight, vision), Elemental (fire/ice/poison/void damage)
- **Cost per Temper:** Rare materials + gold. Increases with each temper on same item.
- **Max Tempers:** 3 per item

#### Automation Blocks

| Block | Cost | Function |
|-------|------|----------|
| **Hopper** | 4 iron + 2 wood | Auto-transfers items between adjacent containers/stations |
| **Storage Chest** | 8 wood | 27-slot storage |
| **Large Chest** | 16 wood + 4 iron | 54-slot storage |
| **Item Pipe** | 2 iron per segment | Connects non-adjacent hoppers (max 10 segments) |
| **Sorting Hopper** | 6 iron + 1 redstone crystal | Filters items by category |
| **Auto-Feeder** | 4 iron + 2 wood | Automatically feeds fuel into furnaces/kilns |

**Automation Example:**
```
[Storage Chest: Raw Ore] → [Hopper] → [Furnace] → [Hopper] → [Storage Chest: Ingots]
                                         ↑
                              [Auto-Feeder] ← [Storage Chest: Coal]
```

---

## DECORATIVE BLOCKS AND HEARTH SYSTEM

### Hearth Rating Calculation
Every placed decorative/comfort item within a roofed, enclosed structure contributes to Hearth Rating:

| Item | Hearth Value | Notes |
|------|-------------|-------|
| Torch | +0.5 | Basic light source |
| Lantern | +1 | Better light source |
| Crystal Lamp | +2 | Magical light, colored |
| Fireplace | +3 | Requires chimney (open roof tile above) |
| Bed | +2 | Required for sleeping/saving |
| Luxury Bed | +4 | Better rest quality |
| Bookshelf | +1 | Requires books (found in dungeons) |
| Rug | +1 | Crafted at Loom |
| Tapestry | +2 | Crafted at Loom, uses dyes |
| Painting | +1.5 | Purchased from NPC artist |
| Flower Pot | +0.5 | Requires flowers + ceramic pot |
| Table + Chair Set | +1.5 | Functional furniture |
| Barrel | +0.5 | Storage + decoration |
| Banner | +1 | Crafted at Loom, customizable |
| Music Box | +3 | Rare find, plays ambient music |
| Trophy Mount | +2 | Display defeated boss trophies |
| Aquarium | +2 | Display caught fish |
| Cooking Display | +1 | Show off best dishes |

**Hearth Level Thresholds and Bonuses:**

| Hearth Total | Level | Sanctuary Duration | Stamina Regen | XP Bonus | Special |
|-------------|-------|--------------------|---------------|----------|---------|
| 0-3 | 1 | 5 minutes | +5% | · | · |
| 4-7 | 2 | 8 minutes | +8% | +3% | · |
| 8-12 | 3 | 12 minutes | +12% | +5% | Crafting speed +10% |
| 13-18 | 4 | 16 minutes | +15% | +8% | NPC mood +10% |
| 19-25 | 5 | 20 minutes | +20% | +10% | HP regen +5/min |
| 26-35 | 6 | 25 minutes | +25% | +13% | Corruption resistance +15% |
| 36+ | 7 (Max) | 30 minutes | +30% | +15% | Corruption immunity while Sanctuary is active |

**Sanctuary Buff:** Gained by sleeping in a bed or resting at a fireplace within a Hearth-rated structure. The buff persists while exploring the overworld and only counts down in real time. Entering a dungeon pauses the timer.

---

## BUILDING TEMPLATES AND BLUEPRINTS

### Blueprint System
Players can save building designs as Blueprints:
1. Enter Build Mode
2. Select "Create Blueprint" tool
3. Drag selection box around a structure
4. Name the blueprint
5. Blueprint saved to inventory

**Using Blueprints:**
- Select blueprint from inventory
- Ghost preview shows full structure
- All required materials listed (must have in inventory)
- Place in one click · structure builds block-by-block over time (visual building animation)

### Starter Templates
NPCs teach basic building templates:
- **Marcus's Shelter** (4x4 wood cabin, Hearth 3)
- **Garrett's Forge** (6x4 stone workshop with furnace + anvil, Hearth 5)
- **Lily's Greenhouse** (5x5 glass + wood, enables winter growing, Hearth 4)
- **Harold's Tavern** (8x6 two-story, bar + kitchen + rooms, Hearth 8)

### NPC Attraction
Certain building configurations attract specific NPC types:

| Building Type | Required Blocks | Attracted NPC Type |
|--------------|----------------|-------------------|
| House (bed + door + light) | 4x4 min, enclosed | Generic villager |
| Shop (counter + storage + light) | 5x4 min | Merchant |
| Forge (anvil + furnace + light) | 5x5 min | Blacksmith |
| Library (3+ bookshelves + light) | 4x4 min | Scholar |
| Tavern (bar + cooking station + 3+ chairs) | 6x5 min | Innkeeper |
| Garden (5+ crop tiles + scarecrow) | Open area | Farmer |
| Clinic (bed + brewing stand + light) | 4x4 min | Healer |
| Barracks (weapon rack + 2+ beds) | 5x5 min | Guard |
