# 07 · VISUAL ARCHITECTURE

Detailed specification for EDILAS's four rendering perspectives.

---

## PERSPECTIVE 1: ISOMETRIC OVERWORLD

### Technical Specifications
- **Tile Ratio:** 2:1 isometric (tile width = 2x tile height)
- **Tile Size:** 64x32 pixels (base tile), with objects rendered on top
- **Chunk Size:** 16x16 tiles per chunk
- **Render Distance:** 5 chunks in each direction (visible area: ~11x11 chunks)
- **Camera:** Follows player with smooth lerp (0.1 factor)
- **Depth Sorting:** Y-sort based on tile row + entity foot position
- **Block Height:** Blocks can stack up to 4 layers (ground, floor 1, floor 2, roof)
- **Transparency:** Upper layers become semi-transparent when player is underneath

### Coordinate System
```
Screen X = (tileX - tileY) * (tileWidth / 2)
Screen Y = (tileX + tileY) * (tileHeight / 2)

Tile from screen:
tileX = (screenX / (tileWidth/2) + screenY / (tileHeight/2)) / 2
tileY = (screenY / (tileHeight/2) - screenX / (tileWidth/2)) / 2
```

### Visual Layers (Bottom to Top)
1. **Terrain** · Ground tiles (grass, dirt, sand, stone, water, lava, void)
2. **Floor Objects** · Crops, flowers, path tiles, puddles, shadows
3. **Ground-Level Structures** · Walls, fences, placed blocks, furniture
4. **Entities** · Player, NPCs, enemies, animals (depth-sorted by Y position)
5. **Upper Structures** · Second floor walls, roofs (transparent when player below)
6. **Effects** · Particles, weather, corruption overlay, lighting
7. **UI Overlay** · HUD elements, tooltips, indicators

### Biome Visual Palettes

| Biome | Ground Colors | Ambient Light | Fog Color | Particle Effects |
|-------|--------------|---------------|-----------|-----------------|
| Haven | Warm greens, golden browns | Warm yellow | Light gold | Fireflies, falling leaves |
| Rotwood | Dark purples, sick greens | Dim green | Purple-green | Spores, dripping acid |
| Ashlands | Black, dark red, orange | Red-orange | Gray ash | Embers, ash flakes |
| Drowned | Blue-gray, teal, dark blue | Blue-green | Thick blue | Bubbles, water droplets |
| Bone Wastes | Bleached white, sand tan | Harsh white | Yellow-sand | Sand particles, bone dust |
| The Void | Deep purple, black, starlight | Purple glow | Black with stars | Reality fragments, static |
| EDILAS | Brilliant green, gold, white | Golden divine | None (clear) | Golden motes, flower petals |

### Day/Night Visual Cycle
- **Dawn (5:00-7:00):** Orange-pink tint, long shadows, birds begin
- **Morning (7:00-12:00):** Full brightness, warm tone
- **Afternoon (12:00-17:00):** Slightly cooler tone, shadows shift
- **Dusk (17:00-19:00):** Deep orange-red, extended shadows
- **Night (19:00-5:00):** Dark blue overlay, limited vision radius around player (torch-dependent), corrupted glow from enemies

### Character Sprites
- **Player:** 8-directional movement (N, NE, E, SE, S, SW, W, NW)
- **Animation frames per direction:** Idle (4), Walk (6), Run (8), Attack (varies by weapon, 4-8), Hurt (3), Death (6)
- **Equipment rendered on sprite:** Weapon visible, armor color changes
- **NPCs:** Same 8-direction system, unique sprites per NPC
- **Enemies:** Unique sprites per enemy type, minimum 4-direction for common, 8-direction for elites/bosses

---

## PERSPECTIVE 2: PIXEL ART ASSETS

### Item Sprites
- **Size:** 16x16 pixels for inventory icons, 32x32 for detail view
- **Style:** Clean, readable silhouettes with 2-3 color shading
- **Rarity Glow:** Items gain a subtle animated glow border matching rarity color
- **Categories with distinct visual language:**
  - Weapons: Angled, sharp shapes, metallic highlights
  - Armor: Rounded, protective shapes, material texture visible
  - Food: Warm colors, rounded shapes, steam particles on hot food
  - Materials: Raw, organic shapes, earth tones
  - Quest Items: Unique shapes with golden/magical highlights
  - Potions: Flask silhouettes with liquid color indicating effect

### UI Elements
- **Buttons:** Beveled pixel art with hover glow
- **Panels:** Wooden frame with parchment interior (city) or dark stone with crystal interior (dungeon)
- **Health Bar:** Red with dark border, white damage preview that depletes after delay
- **Stamina Bar:** Green with yellow warning threshold
- **XP Bar:** Blue with segment markers for level thresholds
- **Font:** Custom pixel font, 8px for body, 12px for headers, 16px for titles
- **Tooltips:** Dark background, colored border matching rarity, stat comparisons in green/red

### Status Effect Icons
| Effect | Icon Design | Color |
|--------|------------|-------|
| Poison | Dripping skull | Green |
| Burn | Flame | Orange-red |
| Freeze | Snowflake | Blue-white |
| Bleed | Blood drop | Dark red |
| Stun | Stars circling | Yellow |
| Buff/Well-Fed | Upward arrow | Green |
| Sanctuary | Shield with heart | Gold |
| Corruption | Dark spiral | Purple |

---

## PERSPECTIVE 3: TOP-DOWN DUNGEONS

### Technical Specifications
- **Tile Size:** 32x32 pixels
- **Camera:** Centered on player, slight lookahead in movement direction
- **Zoom Level:** Shows roughly 15x10 tiles on screen
- **Fog of War:** Tiles not yet explored are black. Previously explored but not in vision are dark gray. Currently visible tiles are fully lit.
- **Vision Radius:** 5 tiles base, affected by torches (8 tiles), darkness modifier (3 tiles)

### Room Generation
Dungeons use a room-and-corridor algorithm:
1. Generate 10-20 rooms per floor (size: 5x5 to 15x15 tiles)
2. Connect rooms with corridors (width: 2-3 tiles)
3. Place doors between corridors and rooms
4. Populate rooms based on type:
   - **Empty rooms** (20%): Lore fragments, ambiance
   - **Combat rooms** (40%): Enemy encounters, locked until cleared
   - **Treasure rooms** (15%): Chests, rare drops, trapped
   - **Puzzle rooms** (10%): Environmental puzzles, optional but rewarding
   - **Boss rooms** (every 10th floor): Large arena, gate boss
   - **Safe rooms** (15%): Rest point, health regen, save opportunity

### Visual Style Per Dungeon Type
| Dungeon | Floor Tiles | Wall Tiles | Ambient | Unique Feature |
|---------|------------|-----------|---------|----------------|
| The Mines | Stone, ore veins | Rough rock | Dripping water | Minecart tracks |
| Skull Cavern | Dark stone, skulls | Bone-studded walls | Eerie wind | Glowing cracks |
| Corrupted Grove | Root, moss | Twisted bark | Fungal glow | Living walls that pulse |
| Blighted Marsh | Mud, shallow water | Rotting wood | Poison bubbles | Water level changes |
| Scorched Wastes | Cracked stone, lava | Obsidian | Heat shimmer | Lava flow hazards |
| Frozen Depths | Ice, snow | Frozen rock | Wind howl | Ice physics (sliding) |
| Haunted Ruins | Cracked marble | Broken pillars | Ghost whispers | Transparent ghost walls |
| Sunken Temple | Wet stone, coral | Ancient carved walls | Bubbles | Water currents |
| Crystal Caverns | Crystal floor | Prismatic walls | Harmonic hum | Light refraction puzzles |
| Shadow Rift | Void tiles | None (floating) | Static noise | Platform appears/disappears |
| Desert Tomb | Sandstone, hieroglyphs | Carved walls | Dry echo | Sand traps |
| Windswept Spire | Cloud tiles | Open sky | Wind gusts | Wind pushes player |

### Minimap
- Top-right corner, 150x150 pixel overlay
- Shows explored rooms (gray), current room (white), unexplored connections (dotted)
- Player dot (gold), enemy dots (red), treasure dots (yellow), exit dot (green)
- Boss room marked with skull icon

---

## PERSPECTIVE 4: SIDE-SCROLL BOSS ARENAS

### Technical Specifications
- **Resolution:** Full game resolution (1280x720)
- **Camera:** Horizontal tracking of player + boss (keeps both on screen, zooms out for distance)
- **Parallax Layers:** 3-4 background layers at different scroll speeds
- **Platform Layout:** Varies per boss, 3-6 platforms at different heights
- **Ground:** Always present as bottom platform
- **Arena Width:** 20-40 tiles depending on boss

### Player Moveset (Side-Scroll Mode)
| Action | Input | Frames | Notes |
|--------|-------|--------|-------|
| Walk | Left/Right | - | 3 tiles/sec base speed |
| Run | Hold Shift + Direction | - | 5 tiles/sec |
| Jump | Space | 6 frames ascent, 8 frames descent | Variable height based on hold duration |
| Double Jump | Space (air) | Same as jump | Unlocked at C-Rank |
| Dodge Roll | Shift + Direction | 12 frames total, 8 i-frames | 0.5s cooldown |
| Light Attack | Z/Click | 8-15 frames (weapon dependent) | Cancelable into dodge after frame 4 |
| Heavy Attack | Hold Z/Click | 20-30 frames | Super armor during frames 8-20 |
| Ability 1-4 | 1/2/3/4 | Varies | Mapped to imprinted abilities |
| Heal | E | 30 frames (interruptible) | Uses healing item from inventory |
| Block | Hold X | While held | Stamina cost per hit absorbed |
| Parry | X (timed) | Must press within 5 frames of impact | Perfect parry = stun boss for 2s |

### Boss Design Template
Every boss follows this template:

```
BOSS NAME
├── Health Pool: [X] HP (scales with player level and Pact modifiers)
├── Arena: [Description of platform layout]
├── Music: [Track name and mood]
├── Phase 1 (100%-70% HP):
│   ├── Attack Pattern A: [Description, telegraph, timing]
│   ├── Attack Pattern B: [Description, telegraph, timing]
│   └── Punish Window: [When/how long player can safely attack]
├── Phase Transition (70% HP):
│   ├── Invincibility period: [Duration]
│   └── Arena Change: [What changes]
├── Phase 2 (70%-30% HP):
│   ├── All Phase 1 patterns + modified
│   ├── New Attack Pattern C: [Description]
│   └── Punish Window: [Adjusted]
├── Phase Transition (30% HP):
│   ├── Invincibility period
│   └── Major Arena Change
├── Phase 3 (30%-0% HP):
│   ├── Enraged versions of all attacks
│   ├── Desperation Attack D: [Unique, dramatic]
│   └── Final Punish Window: [Risk/reward]
├── Death Animation: [Description]
├── Drops: [Items, gold, XP, essence]
└── Imprint Ability: [What ability the player can extract]
```

### Parallax Background Examples
| Boss | Layer 1 (Far) | Layer 2 (Mid) | Layer 3 (Near) | Layer 4 (Foreground) |
|------|--------------|---------------|----------------|---------------------|
| Harvest Horror | Purple sky, dead trees | Rotting farm fields | Corrupted vines | Falling leaves |
| Blight Mother | Swamp mist | Dead forest | Floating spores | Dripping fungus |
| Stone Titan | Volcanic clouds | Lava rivers | Rock formations | Falling rocks |
| Kraken | Storm clouds | Raging sea | Ship wreckage | Spray and foam |
| Sand Wyrm | Desert sky | Sand dunes | Bone pillars | Blowing sand |
| Void Sovereign | Starfield | Floating islands | Reality cracks | Static distortion |
| The Source | Golden clouds | EDILAS landscape | White pillars | Divine particles |

---

## TRANSITION ANIMATIONS

### Overworld → Dungeon
1. Player walks onto dungeon entrance tile
2. Camera zooms in on entrance (0.5s)
3. Screen dims to black from edges inward (0.5s)
4. Loading screen with dungeon name + floor number (0.5-2s)
5. Top-down camera fades in from black (0.5s)
6. Player appears at entrance of first room

### Dungeon → Boss Arena
1. Player enters boss room door (top-down)
2. Door slams shut behind (sound effect)
3. Camera pulls back revealing arena scope (0.5s)
4. Quick wipe transition to side-scroll view (0.3s)
5. Boss entrance animation (1-3s, unique per boss)
6. Boss name + health bar appears
7. Brief pause (0.5s) before combat begins

### Boss Arena → Overworld
1. Boss death animation (2-3s)
2. Loot explosion (1s)
3. Victory fanfare + XP/loot summary screen
4. Imprint extraction prompt (if applicable)
5. Fade to black (0.5s)
6. Return to overworld at dungeon entrance
7. Fade in from black (0.5s)

### Overworld → Interior (House/Shop)
1. Player walks to door and presses interact
2. Quick fade to black (0.3s)
3. Top-down interior view fades in (0.3s)
4. Camera centered on room
