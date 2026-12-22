# 18 · TECHNICAL ARCHITECTURE

> Historical Phaser notes. File names, counts and completion labels refer to the earlier project.

Tech stack, ECS, managers, scenes, save system, and performance.

---

## TECH STACK

| Technology | Version | Purpose |
|-----------|---------|---------|
| **Phaser 3** | 3.87.0 | Game framework · rendering, physics, input, audio, scene management |
| **TypeScript** | 5.7.0 | Language · type safety, better tooling, maintainability |
| **bitECS** | 0.3.40 | Entity Component System · high-performance entity management for enemies, projectiles, particles |
| **Vite** | 6.2.0 | Build tool · fast dev server, HMR, production builds |
| **npm** | · | Package management |

### Why This Stack
- **Phaser 3** handles all 4 perspectives (isometric, top-down, side-scroll) through its flexible camera and scene system
- **TypeScript** catches errors at compile time · critical for a codebase with 56+ managers and 3000+ data entries
- **bitECS** provides the performance needed for hundreds of entities (enemies, projectiles, particles) without garbage collection pauses
- **Vite** enables sub-second hot reload during development

---

## PROJECT STRUCTURE

```
Edilas-Phaser/
├── src/
│   ├── main.ts                    # Entry point, Phaser config
│   ├── scenes/                    # All game scenes (8)
│   │   ├── BootScene.ts           # Asset loading, init
│   │   ├── MainMenuScene.ts       # Title screen, settings
│   │   ├── OverworldScene.ts      # Main game (isometric)
│   │   ├── DungeonScene.ts        # Procedural dungeons (top-down)
│   │   ├── BossArenaScene.ts      # Boss fights (side-scroll)
│   │   ├── SettlementScene.ts     # Settlement management
│   │   ├── DialogueScene.ts       # NPC dialogue overlay
│   │   └── UIScene.ts             # Persistent HUD
│   ├── systems/                   # Game managers (56)
│   │   ├── AbilityManager.ts
│   │   ├── AchievementManager.ts
│   │   ├── AudioManager.ts
│   │   ├── BoonManager.ts
│   │   ├── BountyContractManager.ts
│   │   ├── CareerManager.ts
│   │   ├── JournalManager.ts
│   │   ├── CombatManager.ts
│   │   ├── CompanionManager.ts
│   │   ├── CookingManager.ts
│   │   ├── CorruptionManager.ts
│   │   ├── CraftingManager.ts
│   │   ├── CutsceneManager.ts
│   │   ├── DungeonManager.ts
│   │   ├── EndgameManager.ts
│   │   ├── EquipmentManager.ts
│   │   ├── FactionManager.ts
│   │   ├── FarmingManager.ts
│   │   ├── FestivalManager.ts
│   │   ├── FishingManager.ts
│   │   ├── ImprintManager.ts
│   │   ├── InteriorManager.ts
│   │   ├── InventoryManager.ts
│   │   ├── LegendaryQuestManager.ts
│   │   ├── LightingManager.ts
│   │   ├── MailManager.ts
│   │   ├── NewGamePlusManager.ts
│   │   ├── OmenSlotManager.ts
│   │   ├── PactManager.ts
│   │   ├── ParticleManager.ts
│   │   ├── QuestManager.ts
│   │   ├── RarityManager.ts
│   │   ├── RelationshipManager.ts
│   │   ├── ResolveManager.ts
│   │   ├── ResourceCycleManager.ts
│   │   ├── RiftManager.ts
│   │   ├── RomanceManager.ts
│   │   ├── SaveManager.ts
│   │   ├── ScarReadingManager.ts
│   │   ├── SettlementManager.ts
│   │   ├── ShadowWorldManager.ts
│   │   ├── ShortcutManager.ts
│   │   ├── SkillManager.ts
│   │   ├── StorageManager.ts
│   │   ├── StoryManager.ts
│   │   ├── TemperatureManager.ts
│   │   ├── TimeManager.ts
│   │   ├── TitanManager.ts
│   │   ├── TutorialManager.ts
│   │   ├── WeaponEchoManager.ts
│   │   ├── WeaponMasteryManager.ts
│   │   ├── WeatherManager.ts
│   │   ├── QuirkManager.ts
│   │   └── CityLevelManager.ts
│   ├── ecs/                       # Entity Component System
│   │   ├── components/            # ECS component definitions
│   │   └── systems/               # ECS systems (7)
│   │       ├── AISystem.ts
│   │       ├── AnimationSystem.ts
│   │       ├── CombatSystem.ts
│   │       ├── LootSystem.ts
│   │       ├── MovementSystem.ts
│   │       ├── ProjectileSystem.ts
│   │       └── SpawnSystem.ts
│   ├── data/                      # All game data (data-driven)
│   │   ├── items.ts               # 3000+ items
│   │   ├── enemies.ts             # 100+ enemies
│   │   ├── bosses.ts              # 43+ bosses
│   │   ├── npcs.ts                # 15+ NPCs
│   │   ├── quests.ts              # 80+ quests
│   │   ├── cities.ts              # 12 cities
│   │   ├── dungeons.ts            # 12 dungeons
│   │   ├── biomes.ts              # 7 biomes
│   │   ├── recipes.ts             # 100+ recipes
│   │   ├── skills.ts              # 9 skill trees
│   │   ├── settlements.ts         # 8 settlement sites
│   │   ├── loreFragments.ts       # 35+ lore entries
│   │   ├── legendaryEffects.ts    # Legendary item effects
│   │   └── chapters.ts            # 7 story chapters
│   ├── world/                     # World generation
│   │   ├── BiomeGenerator.ts      # Biome placement via noise
│   │   ├── ChunkManager.ts        # Infinite chunk streaming
│   │   ├── TileRegistry.ts        # Tile definitions
│   │   ├── SeededRandom.ts        # Deterministic RNG
│   │   └── IsometricHelper.ts     # Coordinate conversions
│   ├── ui/                        # UI panels (12)
│   │   ├── UIBase.ts              # Base panel class
│   │   ├── InventoryUI.ts
│   │   ├── CraftingUI.ts
│   │   ├── QuestJournal.ts
│   │   ├── MapUI.ts
│   │   ├── SkillsUI.ts
│   │   ├── SettingsUI.ts
│   │   ├── ShopUI.ts
│   │   ├── BestiaryUI.ts
│   │   ├── StorageUI.ts
│   │   ├── MailUI.ts
│   │   └── CareerUI.ts
│   ├── types/                     # TypeScript interfaces
│   └── assets/                    # Sprites, audio, fonts
├── docs/                          # Documentation (23 files)
│   ├── reference/                 # 19 reference documents
│   └── design/                    # Design documents
├── package.json
├── tsconfig.json
├── vite.config.ts
└── index.html
```

---

## SCENE ARCHITECTURE

### Scene Flow Diagram
```
MainMenuScene
    │
    ├── New Game → BootScene (asset loading)
    │                │
    │                └── OverworldScene (main game)
    │                     │ (always running)
    │                     ├── UIScene (persistent HUD overlay)
    │                     │
    │                     ├── → DungeonScene (enter dungeon)
    │                     │      │
    │                     │      ├── → BossArenaScene (boss room)
    │                     │      │      └── → Return to DungeonScene or OverworldScene
    │                     │      │
    │                     │      └── → OverworldScene (exit dungeon)
    │                     │
    │                     ├── → SettlementScene (enter settlement)
    │                     │      └── → OverworldScene (exit settlement)
    │                     │
    │                     ├── → BossArenaScene (gate boss in overworld)
    │                     │      └── → OverworldScene (victory)
    │                     │
    │                     └── → DialogueScene (talk to NPC, overlay)
    │                            └── → Closes back to calling scene
    │
    └── Continue → BootScene → OverworldScene (load save)
```

### Scene Communication
Scenes communicate through Phaser's Registry system:
- Managers are instantiated in OverworldScene
- Stored in `this.registry.set('managerName', manager)`
- Other scenes access via `this.registry.get('managerName')`
- Events fired via `this.registry.events.emit('eventName', data)`

---

## SAVE SYSTEM

### Save Data Structure
```typescript
interface SaveData {
  version: string;
  timestamp: number;
  player: {
    position: { x: number; y: number; biome: string };
    stats: { str: number; agi: number; vit: number; int: number; per: number; res: number };
    level: number;
    xp: number;
    rank: string;
    hp: number;
    stamina: number;
    mana: number;
    gold: number;
    systemCoins: number;
    essence: number;
    inventory: InventorySlot[];
    equipment: EquipmentSlots;
    abilities: string[];
    imprints: Imprint[];
    resolveBoard: ResolveNode[];
  };
  world: {
    seed: number;
    discoveredTiles: Set<string>;
    corruptionMap: Map<string, number>;
    placedBlocks: PlacedBlock[];
    time: { day: number; season: number; year: number; hour: number };
    weather: string;
  };
  npcs: {
    relationships: Map<string, number>;
    romanceStatus: Map<string, string>;
    scheduleOverrides: Map<string, any>;
    giftHistory: Map<string, string[]>;
  };
  quests: {
    active: QuestProgress[];
    completed: string[];
    failed: string[];
    dailyQuests: DailyQuest[];
    dailyCompleted: boolean[];
  };
  story: {
    chapter: number;
    flags: Map<string, boolean>;
    choices: Map<string, string>;
    betrayer: string;
  };
  settlements: Settlement[];
  skills: Map<string, number>;
  career: { id: string; rank: number; xp: number };
  weaponMastery: Map<string, number>;
  journal: { lore: string[]; scars: string[]; bestiary: Map<string, number> };
  cityLevels: Map<string, { level: number; buffs: string[] }>;
  achievements: string[];
  ngPlusCount: number;
  totalPlayTime: number;
}
```

### Save Triggers
- **Auto-save:** Every 5 real-time minutes
- **Sleep save:** When player sleeps in a bed
- **Manual save:** Settings menu option
- **Dungeon exit:** Auto-save when returning to overworld

### Save Slots
- 3 save slots
- Each slot shows: character name, level, rank, play time, last save location, chapter progress

---

## PERFORMANCE TARGETS

| Metric | Target | Strategy |
|--------|--------|----------|
| FPS | 60 stable | Object pooling, chunk streaming, frustum culling |
| Load time | <5 seconds | Asset bundling, lazy loading, sprite sheets |
| Memory | <512MB | Chunk unloading, texture compression, entity recycling |
| Entity count | 200+ simultaneous | bitECS for hot path, spatial hashing for collision |
| Chunk render | 11x11 visible | Only render visible chunks, pool tile sprites |
| Save size | <2MB | Compressed JSON, delta saves |

### Optimization Strategies
1. **Object Pooling:** Reuse sprites, particles, projectiles instead of creating/destroying
2. **Chunk Streaming:** Only load chunks within render distance, unload distant chunks
3. **Spatial Hashing:** Divide world into grid for O(1) collision checks
4. **Sprite Sheets:** All sprites packed into atlas textures (Phaser texture packer)
5. **Lazy Manager Init:** Managers not needed in current scene are suspended
6. **ECS Hot Path:** bitECS systems process entity arrays without object overhead
7. **Event Batching:** Accumulate events per frame, process once
8. **Culling:** Don't update off-screen entities (except critical ones like bosses)
