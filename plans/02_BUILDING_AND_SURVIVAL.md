# 02 · Building, shelter and survival

---

## Minecraft · EDILAS design ideas

### 1. Block Placement in the Overworld
EDILAS's isometric overworld supports placing and removing blocks on a diamond grid. Players gather resources (wood, stone, ore, crystal) and place structural or decorative blocks to build homes, workshops, walls, bridges, and entire settlements.

**EDILAS Adaptation:** Unlike Minecraft's first-person 3D, EDILAS uses isometric 2D with depth layers. Blocks stack vertically (ground floor, second floor, roof) and the camera shows all layers with transparency for the current floor you're editing.

### 2. Functional Blocks (Crafting Stations)

**EDILAS's Functional Blocks:**

| Block | Function | Unlock |
|-------|----------|--------|
| **Workbench** | Basic crafting (tools, simple items) | Starting item |
| **Furnace** | Smelting ore → ingots, cooking raw food | Craft with 8 cobblestone |
| **Anvil** | Weapon/armor repair, renaming, combining | Craft with iron ingots |
| **Enchanting Table** | Add magical properties to gear | Requires ancient scroll + gems |
| **Brewing Stand** | Create potions, meads, ales | Requires glass + blaze rod equivalent |
| **Cooking Station** | Advanced food recipes with buffs | Craft with iron + wood |
| **Loom** | Weave cloth, create banners, tapestries | Craft with wood + string |
| **Sawmill** | Process wood into planks, furniture parts | Craft with iron + wood |
| **Kiln** | Fire clay into bricks, pottery, ceramics | Craft with stone + clay |
| **Arcane Workbench** | Create magical items, runes, scrolls | Quest reward from Wizard NPC |
| **Tanning Rack** | Process hides into leather | Craft with wood + rope |
| **Crystal Forge** | Infuse weapons with crystal energy | Endgame crafting station |
| **Soul Altar** | Imprint boss abilities (Solo Leveling-inspired) | Major story unlock |
| **Tempering Station** | Add random affixes to gear (Diablo-inspired) | Craft with rare materials |

### 3. The "One More Thing" Loop

**EDILAS Adaptation:** Every gameplay session should have multiple pull-forward hooks:
- "I'll just finish this quest objective" (quest system)
- "I'll just plant one more crop field" (farming)
- "I'll just clear one more dungeon floor" (dungeons)
- "I'll just give this gift to Lily" (relationships)
- "I'll just place a few more blocks on my tavern" (building)
- "I'll just try one more rift tier" (endgame)

### 4. Redstone → EDILAS Automation

**EDILAS Adaptation:** Pipe and hopper system. Place hoppers between functional blocks to auto-transfer items. Example: Hopper from storage chest → Furnace → Hopper to output chest. This creates automated smelting. Advanced players can build entire production lines.

---

## Terraria · EDILAS design ideas

### 1. Class System (Adapted)

**EDILAS Combat Styles:**

| Style | Playstyle | Stat Focus | Example Weapons |
|-------|-----------|------------|-----------------|
| **Vanguard** (Melee) | Close-range, high defense, combo-based | STR + VIT | Swords, axes, hammers, spears |
| **Marksman** (Ranged) | Distance, positioning, precision | AGI + PER | Bows, crossbows, throwing knives, guns |
| **Arcanist** (Magic) | Elemental damage, area control, glass cannon | INT + RES | Staves, wands, grimoires, orbs |
| **Shepherd** (Summoner) | Minion army, support, buffs | INT + VIT | Totems, horns, spirit bells, bone flutes |
| **Shadow** (Unique to EDILAS) | Imprinted boss abilities, transformation | RES + varies | Shadow weapons extracted from bosses |

Unlike Terraria, players aren't locked to one class. You can mix and match, but specializing gives exponentially stronger bonuses through mastery trees.

### 2. Boss-Gated Progression

**EDILAS Adaptation:** Gate Bosses guard the transition between biomes. Defeating the Harvest Horror (Haven gate boss) is required to safely explore Rotwood. Each gate boss drops a Key Fragment that, combined with artifacts, eventually opens the path to EDILAS itself.

**Gate Boss Progression:**

| Boss | Biome Gate | Unlocks |
|------|-----------|---------|
| Harvest Horror | Haven → Rotwood | Rotwood exploration, corruption purification tools |
| Blight Mother | Rotwood → Ashlands | Fire-resistant gear recipes, volcanic resources |
| Stone Titan | Ashlands → Drowned Depths | Underwater breathing, aquatic gear |
| Kraken | Drowned → Bone Wastes | Desert survival tools, sand-walking boots |
| Sand Wyrm | Bone Wastes → The Void | Void resistance, reality anchors |
| Void Sovereign | The Void → EDILAS approach | Shadow World access, final preparations |
| The Source | Final gate | The path to EDILAS itself |

### 3. NPC Housing and Happiness

**EDILAS Adaptation:** NPCs have biome preferences, housing quality requirements, and neighbor relationships. A happy NPC provides:
- Discounted shop prices (up to 25%)
- Unique dialogue and lore
- Special quest unlocks
- Settlement production bonuses
- Pylon-equivalent fast travel between settlements with happy NPC clusters

### 4. World Evolution (Hardmode Equivalent)

**EDILAS Adaptation:** "The Awakening" · after defeating the Void Sovereign (Chapter 6 boss), the corruption accelerates massively. New enemy types appear in all biomes. Hidden ore veins crack open. Ancient structures rise from the ground. NPCs have new dialogue about the changing world. It's a soft reset that makes familiar areas dangerous and exciting again.

### 5. 5,000+ Items

**EDILAS Current State:** 3,000+ items already defined. Target: 5,000+ items across all categories, with clear tier progression so every biome/dungeon introduces a full set of new gear, tools, food, and materials.

---

## Valheim · EDILAS design ideas

### 1. Boss-Unlocks-Biome Design

**EDILAS Adaptation:** Already implemented through Gate Bosses (see Terraria section). Each gate boss drops items required to survive the next biome · fire resistance for Ashlands, water breathing for Drowned Depths, void anchors for The Void.

### 2. Structural Integrity Building System

**EDILAS Adaptation:** Simplified structural system. Blocks need support from below or adjacent connected blocks. Maximum unsupported horizontal span depends on material:

| Material | Max Unsupported Span | Max Height |
|----------|---------------------|------------|
| Wood | 3 blocks | 4 blocks |
| Stone | 5 blocks | 8 blocks |
| Iron-reinforced | 7 blocks | 12 blocks |
| Crystal | 10 blocks | 16 blocks |
| Void Stone | Unlimited | 20 blocks |

Blocks without support flash red and collapse after 2 seconds, dropping their resources.

### 3. Comfort and Rested Bonus

**EDILAS Adaptation · Hearth System:**
- Each player-built structure has a Hearth Rating based on furniture, lighting, decorations, and functional blocks inside
- Higher Hearth = longer "Sanctuary" buff when resting
- Sanctuary buff: +15% XP gain, +20% stamina regen, +10% health regen, corruption resistance
- Decorative items matter: bookshelves, rugs, paintings, flower pots all increase Hearth Rating
- This incentivizes building beautiful homes, not just functional boxes

| Hearth Level | Sanctuary Duration | Bonuses |
|-------------|-------------------|---------|
| 1 (basic fire) | 5 minutes | +5% stamina regen |
| 3 (furnished room) | 10 minutes | +10% stamina, +5% XP |
| 5 (decorated home) | 15 minutes | +15% stamina, +10% XP, +5% health |
| 8 (luxury dwelling) | 20 minutes | +20% stamina, +15% XP, +10% health, corruption resist |
| 12 (master architect) | 30 minutes | +25% all, corruption immunity while active |

### 4. Food as Buffs (Not Punishment)

**EDILAS Adaptation:** Remove the "hunger death" mechanic. Instead:
- Base health and stamina are always functional
- Food provides powerful temporary buffs (30-60 minutes)
- Up to 3 food buffs active simultaneously (one gives HP focus, one gives Stamina focus, one gives special effect)
- Cooking quality affects buff strength (raw < cooked < seasoned < masterwork)
- This makes cooking a rewarding crafting loop, not a survival chore

**Example Food Buff Stacking:**
```
Slot 1 (HP Focus): Hearty Stew · +80 HP, +10 Stamina, 45 min
Slot 2 (Stamina Focus): Trail Mix · +15 HP, +60 Stamina, 30 min
Slot 3 (Special): Fire Pepper Brew · +20 HP, +20 Stamina, Fire Resist 50%, 20 min
```

### 5. The Cozy-Danger Balance

**EDILAS Adaptation:** This is core to EDILAS's design:
- Cities and player-built structures with hearths = warm, golden-lit, NPC-filled, music shifts to hopeful melodies
- Overworld beyond walls = dark, fog, ominous ambient sound, limited visibility at night
- The contrast must be DRAMATIC. Walking through a city gate should feel like crossing from a nightmare into a dream
- The Sanctuary buff only works inside structures, creating a tangible gameplay reason to return home regularly
