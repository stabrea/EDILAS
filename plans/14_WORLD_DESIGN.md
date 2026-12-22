# 14 · WORLD DESIGN

All 7 biomes, 12 cities, 12 dungeons, corruption mechanics, and world events.

---

## BIOME MAP STRUCTURE

The world is infinite and procedurally generated using seeded noise. Biomes are arranged in concentric rings around Haven (the world center):

```
                        ┌─────────────────────┐
                        │      EDILAS          │
                        │    (1700m+)          │
                   ┌────┤                      ├────┐
                   │    │    The Void           │    │
                   │    │   (1400-1700m)        │    │
              ┌────┤    │                      │    ├────┐
              │    │    │   Bone Wastes         │    │    │
              │    │    │  (1100-1400m)         │    │    │
         ┌────┤    │    │                      │    │    ├────┐
         │    │    │    │  Drowned Depths       │    │    │    │
         │    │    │    │  (800-1100m)          │    │    │    │
    ┌────┤    │    │    │                      │    │    │    ├────┐
    │    │    │    │    │   Ashlands            │    │    │    │    │
    │    │    │    │    │  (500-800m)           │    │    │    │    │
    │    │    │    │    │                      │    │    │    │    │
    │    │    │    │    │   Rotwood             │    │    │    │    │
    │    │    │    │    │  (200-500m)           │    │    │    │    │
    │    │    │    │    │                      │    │    │    │    │
    │    │    │    │    │     HAVEN             │    │    │    │    │
    │    │    │    │    │   (0-200m)            │    │    │    │    │
    │    │    │    │    │      ★                │    │    │    │    │
    └────┘    └────┘    └──────────────────────┘    └────┘    └────┘
```

Biome boundaries have ±30 tiles of noise-driven wobble, creating organic transitions.

---

## BIOME SPECIFICATIONS

### Haven (0-200m from origin)
- **Theme:** Peaceful meadows, the last safe zone
- **Terrain:** Green grass, dirt paths, wildflowers, clean streams
- **Ambient:** Birdsong, gentle wind, distant laughter from city
- **Weather:** Mild · light rain in spring, sunny summers, colorful fall, gentle snow in winter
- **Temperature:** Comfortable (no damage)
- **Enemies:** Slimes (Lv1), Corrupted Rabbits (Lv2), Wild Wolves (Lv3-5), Corrupted Deer (Lv4)
- **Resources:** Wood, basic herbs, berries, copper ore, clay, flowers
- **Hazards:** Minimal · night-only enemy spawns outside city walls
- **Music:** Hopeful, pastoral, warm strings and flute
- **Corruption Rate:** 0% (protected by Haven's wards)

### Rotwood (200-500m)
- **Theme:** Corrupted forest, fungal decay
- **Terrain:** Twisted dark trees, purple-veined bark, glowing mushrooms, poison fog at ankle level
- **Ambient:** Creaking wood, dripping, distant shrieks, buzzing insects
- **Weather:** Perpetual mist, acid rain (damages unprotected players)
- **Temperature:** Cool, damp
- **Enemies:** Fungal Crawlers (Lv5-7), Spore Sprites (Lv6), Rot Wolves (Lv7-9), Corrupted Ents (Lv8-10), Poison Toads (Lv6), Blighted Bear (Lv10-12)
- **Resources:** Twisted wood, rare mushrooms, poison herbs, iron ore, spider silk
- **Hazards:** Poison fog (DOT without mask), quicksand pits, ambush enemies
- **Music:** Eerie, dissonant strings, slow percussion, occasional silence
- **Corruption Rate:** 15% · tiles slowly corrupt if not purified

### Ashlands (500-800m)
- **Theme:** Volcanic wasteland, fire and destruction
- **Terrain:** Black volcanic rock, lava rivers, ash-covered ground, ruined forges
- **Ambient:** Rumbling earth, hissing steam, distant explosions, crackling fire
- **Weather:** Ash rain (reduces visibility), heat waves (stamina drain), rare fire storms
- **Temperature:** Extreme heat (fire resistance required for extended stays)
- **Enemies:** Fire Imps (Lv12-14), Magma Slimes (Lv13), Ash Wraiths (Lv14-16), Lava Crawlers (Lv15), Ember Wolves (Lv16-18), Phoenix (rare, Lv20)
- **Resources:** Obsidian, fire crystals, blaze shards, gold ore, volcanic glass
- **Hazards:** Lava pools (instant high damage), geysers (erupts periodically), heat exhaustion
- **Music:** Deep drums, brass, tension building, fire crackling undertones
- **Corruption Rate:** 25%

### Drowned Depths (800-1100m)
- **Theme:** Flooded ancient ruins, underwater horror
- **Terrain:** Waterlogged stone, coral growths, sunken buildings, bioluminescent plants
- **Ambient:** Rushing water, echoing drips, whale-like calls, bubbling
- **Weather:** Constant rain, flooding events (water level rises temporarily), fog
- **Temperature:** Cold, wet (hypothermia risk without gear)
- **Enemies:** Drowned Ones (Lv20-22), Coral Golems (Lv21-23), Siren Singers (Lv22-24), Depth Lurkers (Lv23-25), Abyssal Jellyfish (Lv24-26), Leviathan Spawn (Lv26-28)
- **Resources:** Coral, pearls, abyssal ore, driftwood, ancient artifacts, rare fish
- **Hazards:** Drowning (underwater sections), water currents (push player), pressure zones
- **Music:** Haunting choir, deep reverb, underwater muffled effects, rising dread
- **Corruption Rate:** 30%

### Bone Wastes (1100-1400m)
- **Theme:** Skeletal desert, death and time
- **Terrain:** Bleached bone ground, sand dunes, massive fossil remains, shimmering heat
- **Ambient:** Howling wind, rattling bones, time distortion sounds, eerie silence
- **Weather:** Sandstorms (zero visibility, damage), extreme heat by day, freezing by night
- **Temperature:** Extreme (both heat and cold depending on time)
- **Enemies:** Skeleton Warriors (Lv28-30), Sand Wraiths (Lv29-31), Bone Constructs (Lv30-33), Temporal Anomalies (Lv32-34), Mummy Lords (Lv33-35), Death Knights (Lv35-36)
- **Resources:** Bone fragments, ancient gold, fossil crystals, time-touched ore, sand glass
- **Hazards:** Quicksand, sandstorms, temporal loops (replay areas), bone pits
- **Music:** Minimal, wind instruments, tribal drums, sudden silence, clock ticking
- **Corruption Rate:** 40%

### The Void (1400-1700m)
- **Theme:** Reality broken, existential dread
- **Terrain:** Floating islands, impossible geometry, starfield below, gravity shifts
- **Ambient:** Static noise, reversed sounds, whispers in unknown languages
- **Weather:** Reality storms (terrain rearranges), void lightning, spatial distortion
- **Temperature:** None (reality doesn't apply normally)
- **Enemies:** Phase Stalkers (Lv36-38), Void Wraiths (Lv37-40), Dimension Crawlers (Lv39-41), Reality Eaters (Lv40-42), Echo Copies (Lv41-43), Null Beings (Lv43-44)
- **Resources:** Void essence, reality shards, star metal, echo crystals, architect fragments
- **Hazards:** Gravity reversals, teleportation traps, reality tears (instant damage zones)
- **Music:** Distorted versions of previous biome music, creeping dissonance, sudden silence then blast
- **Corruption Rate:** 60%

### EDILAS (1700m+)
- **Theme:** The paradise, the truth
- **Terrain:** Impossibly green fields, crystal-clear water, white stone buildings, golden light
- **Ambient:** Birdsong (perfect), wind chimes, distant choir
- **Weather:** Always perfect (suspiciously so)
- **Temperature:** Perfect
- **Enemies:** None initially. Post-revelation: Architect Constructs (Lv44-50), Garden Guardians (Lv45-48), Shepherd Sentinels (Lv48-50)
- **Resources:** Living wood, architect stone, EDILAS crystals, golden essence
- **Hazards:** The truth. And post-game: Architect defenses.
- **Music:** The EDILAS Theme · ethereal choir, ascending strings, brings tears
- **Corruption Rate:** 0% (but is it really purity, or control?)

---

## CITIES (12 Total)

### 1. Haven (Starting City · Always Discovered)
- **Biome:** Haven
- **Population:** ~200 survivors
- **Leader:** Mayor Thomas
- **Key NPCs:** Martha (shopkeeper), Garrett (blacksmith), Lily (farmer), Harold (innkeeper), Eldric (wizard), Dr. Elena (doctor), Marcus (adventurer), Penny (pet seller), Old Silas (fisherman)
- **Buildings:** General store, blacksmith, tavern, clinic, wizard tower, farm, fish pond
- **Dungeon Access:** The Old Mines (120 floors), Skull Cavern (infinite)
- **Special:** Starting area, tutorial zone, Community Center restoration

### 2. Ironhold (Mining Fortress)
- **Biome:** Ashlands border
- **Unlock:** Defeat Harvest Horror (Ch1 gate boss)
- **Leader:** Forgemaster Grimm
- **Economy:** Ore, weapons, armor, advanced smithing
- **Special:** Master forge (unique weapon crafting), deep mines with rare ore

### 3. Verdant Rest (Hidden Forest Sanctuary)
- **Biome:** Rotwood interior
- **Unlock:** Find the hidden path in Rotwood (requires purification sprout)
- **Leader:** The Green Mother
- **Economy:** Herbs, medicine, enchantments, nature magic
- **Special:** Alchemy lab, corruption research center, rare seed merchant

### 4. Grimwatch (Military Fortress)
- **Biome:** Bone Wastes border
- **Unlock:** Reach Chapter 5, prove combat worth
- **Leader:** Commander Steel
- **Economy:** Bounties, mercenary contracts, tactical gear
- **Special:** Combat training arena, bounty board with unique targets, PvE challenge modes

### 5. Port Duskfall (Coastal Trading Hub)
- **Biome:** Drowned Depths coast
- **Unlock:** Reach Chapter 4, find the harbor
- **Leader:** The Harbor Master (identity secret)
- **Economy:** Trade goods, sea resources, information
- **Special:** Shipwreck exploration, deep-sea fishing, black market (illegal but powerful items)

### 6. Sanctuary (Hidden Temple)
- **Biome:** Between The Void and Bone Wastes
- **Unlock:** Collect 3 of 5 artifacts
- **Leader:** The High Seer
- **Economy:** Spiritual items, purification tools, lore
- **Special:** Full corruption purification station, ancient library, prophecy chamber

### 7-12. Additional Cities
(Void Dimension Access, Ancient Greenhouse, Ocean Temple, Dragon's Lair, Movie Theater, Desert Bus Stop · each with unique NPCs, shops, and unlock conditions already defined in the codebase's cities.ts)

---

## DUNGEONS (12 Total)

| # | Dungeon | Biome | Floors | Unique Mechanic | Final Boss |
|---|---------|-------|--------|----------------|-----------|
| 1 | The Old Mines | Haven | 120 | Mining resources between floors | Slime King / Shadow Lord / Frost Wyrm / Ancient Golem / Void Empress (every 20 floors) |
| 2 | Skull Cavern | Haven (deep) | Infinite | Gets harder forever, rare drops scale | Random bosses every 25 floors |
| 3 | Corrupted Grove | Rotwood | 30 | Purification puzzles | Ancient Treant |
| 4 | Blighted Marsh | Rotwood | 25 | Rising water levels | Swamp Horror |
| 5 | Scorched Wastes | Ashlands | 35 | Temperature management | Molten Guardian |
| 6 | Frozen Depths | Ashlands border | 40 | Ice physics (sliding) | Frost Guardian |
| 7 | Haunted Ruins | Bone Wastes | 50 | Ghost mechanics, transparency | Lich King |
| 8 | Sunken Temple | Drowned | 30 | Oxygen/water mechanics | Deep Leviathan |
| 9 | Crystal Caverns | Multiple | 35 | Light refraction puzzles | Geode Monarch |
| 10 | Shadow Rift | The Void | 45 | Reality warping, mirror rooms | Void Sovereign |
| 11 | Desert Tomb | Bone Wastes | 30 | Time anomalies, shifting sand | Pharaoh Lord |
| 12 | Windswept Spire | Sky (any biome) | 40 | Wind mechanics, vertical design | Sky Sovereign |

---

## CORRUPTION SYSTEM

### How Corruption Spreads
- Corruption originates from biome centers and spreads outward
- Corrupted tiles have a purple-red overlay that pulses
- Corruption spreads 1 tile per in-game day in active chunks
- Corruption can be slowed by:
  - Purification Sprout (cleanses 3x3 area)
  - Ward Stones (prevents spread in 10-tile radius)
  - Purification Totem (slowly cleanses 15-tile radius)
  - Blessed building materials (immune to corruption)

### Corruption Effects on Tiles
| Corruption Level | Visual | Gameplay Effect |
|-----------------|--------|----------------|
| 0% (Pure) | Normal tile | Normal behavior |
| 1-25% (Tainted) | Slight purple tinge | Enemies slightly stronger (+5%) |
| 26-50% (Corrupted) | Purple veins visible | Enemies stronger (+15%), resources degraded |
| 51-75% (Blighted) | Pulsing red-purple | Enemies much stronger (+30%), passive HP drain |
| 76-99% (Consumed) | Dark, writhing | Enemies extremely strong (+50%), rapid HP drain |
| 100% (Void) | Black void | Impassable without Void resistance |

### Purification Rewards
Cleansing corrupted tiles yields:
- Corruption Crystals (crafting material)
- Purification XP (separate from combat XP)
- Chance for buried treasure revealed under corruption
- NPCs in nearby cities react positively (reputation boost)
- Cleansed land can be farmed/built on

---

## WORLD EVENTS

### Dynamic Events (Random)
| Event | Trigger | Duration | Effect |
|-------|---------|----------|--------|
| **Meteor Shower** | Random (5% per night) | 1 night | Star metal deposits, alien enemies |
| **Blood Moon** | Every 28th night | 1 night | 3x enemy spawns, rare drops, red sky |
| **Merchant Caravan** | Random (10% per day) | Passes through | Rare items for sale, escort quest |
| **Wandering Titan** | Every 56 days | 7 days | World boss roams biome |
| **Corruption Surge** | Story-triggered | 3 days | Corruption spreads rapidly, defend settlements |
| **Eclipse** | Twice per year | 1 day | Darkness at noon, shadow enemies in daylight |
| **Spirit Migration** | Fall | 3 days | Ghost NPCs appear, share Old World memories |
| **Harvest Blessing** | After Haven restoration | 3 days | All crops grow 2x speed, bonus quality |
