# 17 · AUDIO, ATMOSPHERE, AND UI/UX

Music, sound design, UI specifications, and accessibility.

---

## MUSIC DESIGN

### Philosophy
Music in EDILAS serves the cozy-danger contrast. Safe zones have warm, inviting music. The overworld has tense, atmospheric tracks. Dungeons build dread. Boss fights are adrenaline. The transition between them must be DRAMATIC.

### Track List by Context

**Safe Zones (Cities/Settlements):**
| Track | Context | Mood | Instruments |
|-------|---------|------|------------|
| Haven's Hearth | Haven city, daytime | Warm, hopeful, home | Acoustic guitar, flute, gentle strings |
| Evening Rest | Any city, nighttime | Peaceful, winding down | Harp, soft piano, distant choir |
| The Forge | Ironhold | Industrial warmth, pride | Anvil rhythms, deep brass, steady drums |
| Green Lullaby | Verdant Rest | Mystical, natural | Wind chimes, pan flute, forest ambience |
| Port Lanterns | Port Duskfall | Mysterious, adventurous | Accordion, sea shanty undertones, creaking wood |
| Sanctuary Peace | The Sanctuary | Sacred, transcendent | Full choir, organ, bells |

**Overworld (By Biome):**
| Track | Biome | Mood | Key Elements |
|-------|-------|------|-------------|
| Meadow Winds | Haven (outside) | Cautious hope | Sparse strings, birdsong fading to silence |
| The Rot Creeps | Rotwood | Creeping dread | Discordant strings, dripping, insect buzz |
| Volcanic Fury | Ashlands | Oppressive heat, danger | Deep drums, brass stabs, rumbling bass |
| Abyssal Tide | Drowned Depths | Drowning pressure | Muffled reverb, whale song, rising water |
| Sands of Time | Bone Wastes | Desolation, mystery | Wind instruments, tribal rhythm, clock ticking |
| Reality Fracture | The Void | Existential unease | Distorted previous tracks, static, reverse audio |
| Divine Light | EDILAS | Awe, revelation | Full orchestra + choir, ascending melody |

**Dungeons:**
| Track | Dungeon Type | Mood |
|-------|-------------|------|
| Descent | The Mines | Methodical tension, pickaxe rhythm |
| Fungal Dreams | Corrupted Grove | Hallucinatory, unsettling beauty |
| Drowned Echoes | Sunken Temple | Pressure, ancient mystery |
| Bone March | Desert Tomb | Military dread, temporal distortion |
| Null Zone | Shadow Rift | Complete unease, reality questioning |

**Boss Fights:**
| Track | Boss Type | Mood |
|-------|----------|------|
| Corruption's Champion | Gate bosses | Desperate, intense, building to crescendo |
| The Monarch Awakens | Monarch encounters | Terrifying power, orchestral assault |
| Titan's Wrath | Roaming Titans | Massive scale, earth-shaking percussion |
| The Source | Final boss | Everything · hope, despair, rage, transcendence |
| EDILAS Revealed | EDILAS final scene | Emotional devastation, beauty mixed with sorrow |

### Dynamic Music System
Music transitions smoothly based on context:
- **Combat Trigger:** When enemies aggro, music fades (2s) into combat variant of current biome track
- **Victory:** When last enemy dies, brief victory sting (1s), then fade back to exploration
- **Boss Phase:** Phase transitions have musical stingers that shift the track
- **Time of Day:** Day and night have different mixes of the same track (night adds lower instruments, removes bright ones)
- **Proximity:** Approaching a city gradually fades in the city's theme while fading out the biome theme

---

## SOUND DESIGN

### Combat Sounds
| Sound | Trigger | Priority |
|-------|---------|----------|
| Sword swing (whoosh) | Melee attack | High |
| Impact (thud/slash/crunch) | Hit lands on enemy | Very High |
| Parry (metallic ring) | Successful parry | Very High |
| Critical hit (sharp crack + reverb) | Critical damage | Very High |
| Dodge roll (cloth rustle + wind) | Dodge | Medium |
| Enemy death (varies by type) | Kill | High |
| Loot drop (clink/shimmer/choir) | Item drops | Medium |
| Level up (ascending chime) | XP threshold | Very High (interrupts) |

### Ambient Sound Layers
Each biome has 3-4 ambient layers:
- **Base layer:** Constant background (wind, water, silence)
- **Event layer:** Random periodic sounds (birdcall, distant howl, thunder)
- **Proximity layer:** Sounds near specific objects (campfire crackle, waterfall, NPC chatter)
- **Danger layer:** Activates during night or near enemies (heartbeat, whispers, footsteps)

### System Notification Sounds
| Notification | Sound |
|-------------|-------|
| Daily quest generated | Soft chime (ascending) |
| Quest completed | Triumphant fanfare (2s) |
| Level up | Ascending crystal tones + choir hit |
| Rank up | Dramatic orchestral sting + System voice |
| Shadow Trial warning | Ominous horn + static |
| Imprint extraction | Dark energy pulse + crystalline ring |
| Legendary item drop | Thunder crack + choir + golden shimmer |
| Mythic item drop | Screen-shaking bass + full orchestra sting |

---

## UI/UX SPECIFICATIONS

### HUD Layout (Isometric Overworld)
```
┌─────────────────────────────────────────────────────────┐
│ [HP BAR]  [STAMINA BAR]                  [CLOCK] [DAY]  │
│ [MANA BAR] [XP BAR]                     [WEATHER] [$$]  │
│                                          [MINIMAP]       │
│                                          [  map  ]       │
│                         GAME                             │
│                        WORLD                             │
│                                                          │
│                                                          │
│ [QUEST TRACKER]                                          │
│ ☐ Current quest                                          │
│   Objective: 3/5                                         │
│                                                          │
│ [1][2][3][4]    [HOTBAR: 1-10 item slots]    [B][I][M]  │
│ Abilities       Items                         Menus      │
└─────────────────────────────────────────────────────────┘
```

### HUD Layout (Side-Scroll Boss Fight)
```
┌─────────────────────────────────────────────────────────┐
│ [BOSS NAME]                                              │
│ [████████████████████████████░░░░░░░] BOSS HP            │
│                                                          │
│                                                          │
│                      BOSS ARENA                          │
│                                                          │
│                                                          │
│                                                          │
│ [PLAYER HP ████████░░]  [STAMINA ██████░░]               │
│ [1][2][3][4] Abilities  [HEALING ITEMS: 3]               │
└─────────────────────────────────────────────────────────┘
```

### HUD Layout (Top-Down Dungeon)
```
┌─────────────────────────────────────────────────────────┐
│ [HP BAR] [STAMINA]                       [MINIMAP]       │
│ [MANA]                                   [rooms]         │
│                                          [....]          │
│                     DUNGEON                              │
│                      ROOM                                │
│                                                          │
│ Floor: 15/30                                             │
│ [1][2][3][4]    [HOTBAR]                                 │
└─────────────────────────────────────────────────────────┘
```

### Menu Panels

**Inventory (I key):**
- 6x6 grid (36 slots, expandable via System Store)
- Equipment slots on left (helmet, chest, legs, boots, gloves, weapon, off-hand, accessory x2, ring x2)
- Item tooltip on hover (name, description, stats, rarity, comparison to equipped)
- Right-click context menu (Use, Equip, Drop, Favorite, Info)
- Sort button (by type, rarity, value, name)
- Search/filter bar

**Crafting (C key at station):**
- Recipe list on left (categorized, searchable)
- Selected recipe shows ingredients (green if owned, red if missing)
- Output preview with stats
- "Craft" button, "Craft All" for stackables
- Quality prediction meter

**Quest Journal (J key):**
- Tabs: Active, Available, Completed, Failed
- Quest details: description, objectives with progress, rewards, giver, location
- Track button (adds to HUD tracker)
- Map pin button (marks objective on minimap/world map)

**Map (M key):**
- Full world map showing explored areas
- Fog for unexplored
- Icons for: cities, dungeons, settlements, quest objectives, NPCs
- Zoom in/out
- Fast travel buttons (if pylons active)

**Skills (K key):**
- 9 skill categories displayed as tabs
- Each tab shows the skill tree with nodes
- Current level, XP progress bar
- Node descriptions on hover

**Journal (L key):**
- Tabs: Lore Fragments, Scar Memories, Bestiary, Recipes, Achievements
- Collected entries fully readable
- Uncollected entries shown as "???" with hint of location
- Completion percentage per category

**System Store ($ icon):**
- System Coin balance displayed
- Available items grid
- Item descriptions and effects
- "Buy" button with confirmation
- Refresh timer for rotating stock

**Settings:**
- Audio: Master, Music, SFX, Ambient (individual sliders)
- Video: Fullscreen, Resolution, Particle quality, Shadow quality
- Gameplay: Auto-loot toggle, Combat text toggle, HUD opacity
- Controls: Rebindable keys
- Accessibility: Colorblind mode, font size, screen shake intensity, flash reduction

---

## ACCESSIBILITY

| Feature | Description |
|---------|------------|
| **Colorblind Mode** | Rarity colors have distinct shapes in addition to colors |
| **Font Scaling** | 3 sizes: normal, large, extra large |
| **Screen Shake Control** | Off, Reduced, Normal |
| **Flash Reduction** | Removes bright flashes, replaces with fade effects |
| **Auto-Loot** | Toggle to automatically pick up all drops |
| **Quest Tracking** | Highlighted path to objective (optional toggle) |
| **Difficulty Options** | Story Mode (reduced combat), Normal, Hard, Custom |
| **Control Remapping** | All keys rebindable |
| **Subtitles** | All dialogue subtitled with speaker names |
| **Audio Cues** | Enemy proximity indicated by sound (directional) |
