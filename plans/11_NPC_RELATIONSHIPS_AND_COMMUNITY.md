# 11 · NPC RELATIONSHIPS AND COMMUNITY

Heart system, gifts, schedules, romance, NPC housing, companions.

---

## HEART SYSTEM (Stardew Valley Inspired)

### Structure
- Every NPC has a friendship value from 0 to 1000 points
- Every 100 points = 1 heart (10 hearts max)
- Hearts are displayed as red heart icons in the relationship menu
- Romanceable NPCs have 2 additional hearts (12 total) unlocked after giving a special item

### Earning Hearts

| Action | Points | Frequency |
|--------|--------|-----------|
| Talk (first time today) | +5 | Daily |
| Talk (subsequent) | +1 | Daily (diminishing) |
| Give liked gift | +30 | 1 gift per NPC per day |
| Give loved gift | +80 | 1 gift per NPC per day |
| Give disliked gift | -20 | Ouch |
| Give hated gift | -50 | Serious damage |
| Give birthday gift (liked) | +90 (3x) | Annual |
| Give birthday gift (loved) | +240 (3x) | Annual |
| Complete NPC's quest | +100-200 | Per quest |
| Festival interaction | +20-50 | Per festival |
| Help during crisis event | +50-100 | Per event |
| Ignore for 7+ days | -10 per day | Passive decay |

### Heart Events (Cutscenes)
Each NPC has scripted events at specific heart levels:

**Example: Lily (Flower Farmer, Romanceable)**
| Hearts | Event | Description |
|--------|-------|------------|
| 2 | "Grandmother's Garden" | Lily takes you to a ruined flower field. She tells you about her grandmother who was a Chosen. Melancholy and beautiful. |
| 4 | "Night Blooming" | A rare flower blooms only at night. Lily drags you out past curfew to see it. Dangerous but magical. NPC guards catch you · player choice to lie or confess. |
| 6 | "The Letter" | Lily finds a letter from her grandmother, hidden in a wall. It describes EDILAS. Lily cries. You can comfort her (hold her) or give her space. |
| 8 | "Co-Creation" | You and Lily craft "Grandmother's Bouquet" together. A unique healing item. The crafting scene is intimate and warm. |
| 10 | "Under the Corrupted Moon" | Lily confesses her feelings. The corrupted moon hangs overhead but in this moment it doesn't feel threatening. Romance begins or stays friendship based on player choice. |
| 12 (Romance) | "Promise" | Lily gives you a pressed flower · the last one from her grandmother's garden. It becomes a permanent accessory (+5% all healing). "Come back to me. From EDILAS. Promise me." |

### Relationship Decay Prevention
- Talk to an NPC at least once every 3 days to prevent decay
- Having an NPC live in your settlement prevents decay entirely
- Marriage/max romance prevents decay

---

## GIFT SYSTEM (Category Matching)

### How It Works
Each NPC has preferences across four tiers:
- **Loved** · specific items or categories they adore
- **Liked** · acceptable gifts
- **Disliked** · items they don't want
- **Hated** · items that offend them

### Category Tags
Instead of only matching exact item IDs, the system recognizes categories:

| Category Tag | Matches |
|-------------|---------|
| `flowers` | fairy_rose, sunflower, sweet_pea, poppy, tulip, blue_jazz, summer_spangle |
| `gems` | diamond, emerald, ruby, topaz, amethyst, prismatic_shard, fire_quartz |
| `weapons` | Any item with category: 'weapon' |
| `cooked_food` | Any item with category: 'food' AND healAmount > 0 |
| `alcohol` | beer, aged_wine, mead, fire_whiskey, pale_ale, void_brew |
| `sweets` | pink_cake, honey_cake, chocolate, candy, sweet_berry_wine |
| `monster_parts` | Any drop from enemies (teeth, claws, eyes, hides) |
| `books` | rare_book, ancient_scroll, enchantment_scroll, lore_fragment |
| `fish` | Any item with category: 'fish' |
| `vegetables` | Any crop item that's a vegetable |
| `fruits` | Any crop item that's a fruit |

### NPC Preference Examples

**Lily (Flower Farmer):**
- Loved: `flowers`, fairy_rose, pink_cake, Grandmother's Bouquet
- Liked: `cooked_food`, `gems`, `sweets`
- Disliked: `monster_parts`, `weapons`, raw_fish
- Hated: rotten_food, bug_meat, void_essence

**Garrett (Blacksmith):**
- Loved: dragon_tooth, fire_ruby, lava_katana, rare ores
- Liked: `gems`, `weapons`, iron_ingot, gold_ingot
- Disliked: `flowers`, `sweets`, cloth
- Hated: joja_cola, rotten_food

**Eldric (Wizard):**
- Loved: `books`, ancient_scroll, void_essence, prismatic_shard
- Liked: `gems`, mana_crystal, enchantment_scroll
- Disliked: `weapons`, beer, junk_food
- Hated: bug_meat, `monster_parts` (finds them distasteful)

---

## NPC SCHEDULES

### Structure
Every NPC has a schedule per season. The schedule defines where they are at each hour of the day.

### Example: Lily's Schedule

**Spring:**
| Time | Location | Activity |
|------|----------|---------|
| 6:00-8:00 | Her house | Waking up, breakfast |
| 8:00-12:00 | Flower field (south of Haven) | Tending flowers |
| 12:00-13:00 | Harold's Tavern | Lunch |
| 13:00-17:00 | Flower field | More gardening |
| 17:00-19:00 | Town square | Socializing |
| 19:00-22:00 | Her house | Reading, relaxing |
| 22:00-6:00 | Her house | Sleeping |

**Winter (modified · no outdoor gardening):**
| Time | Location | Activity |
|------|----------|---------|
| 7:00-9:00 | Her house | Late wake-up |
| 9:00-12:00 | Greenhouse (if built) | Indoor gardening |
| 12:00-14:00 | Harold's Tavern | Extended lunch |
| 14:00-17:00 | Library (if built) | Reading flower books |
| 17:00-20:00 | Her house | Crafting dried flower arrangements |
| 20:00-7:00 | Her house | Sleeping (longer in winter) |

**Rainy Day Override:** Stays indoors at Harold's Tavern or home.
**Festival Days:** Attends festival location from 10:00-20:00.

---

## ROMANCE SYSTEM

### Requirements
1. Reach 8 hearts with a romanceable NPC
2. Obtain a "Confession Pendant" (crafted: gold ingot + gem + fairy_rose at Arcane Workbench)
3. Give the Confession Pendant during a private moment (when NPC is alone, not in a crowd)
4. NPC accepts or requests time (always accepts if at 8+ hearts)

### Romanceable NPCs
| NPC | Personality | What They Value | Gift to Win Heart |
|-----|-----------|----------------|------------------|
| **Lily** | Gentle, hopeful, quietly strong | Kindness, patience, beauty in darkness | Grandmother's seeds (quest reward) |
| **Marcus** | Brave, loyal, secretly tender | Courage, honesty, shared adventure | Sword you forged together |
| **Dr. Elena** | Intelligent, caring, overworked | Helping others, medicinal knowledge, rest | Rare medicinal herb from deep dungeon |
| **The Wanderer** (NG+ only) | Mysterious, burdened, wise | Understanding, persistence, breaking cycles | Proof you know the truth about the Architects |

### Romance Progression (Post-Confession)
| Hearts | Milestone |
|--------|-----------|
| 9 | First kiss (cutscene). Partner visits your home daily. |
| 10 | Can ask partner to move in. Shared bedroom. Morning greetings. |
| 11 | Marriage proposal available (requires crafted ring: diamond + gold + crystal). Wedding festival event · all NPCs attend. |
| 12 | Max romance. Partner gives unique permanent ability. Partner has special dialogue for every major story beat. |

### Marriage Benefits
- Partner cooks breakfast (random food buff each morning)
- Partner helps with settlement tasks (production bonus)
- Partner has unique combat assist (calls out warnings during boss fights, small stat boost)
- Shared inventory (partner carries 9 extra items for you)

---

## NPC HOUSING PREFERENCES (Terraria Inspired)

### Happiness System
NPCs who live in your settlement have happiness affected by:

| Factor | Effect |
|--------|--------|
| Biome preference met | +15% shop discount, +10% production |
| Liked neighbor nearby | +10% shop discount, +5% production |
| Loved neighbor nearby | +15% shop discount, +10% production |
| Disliked neighbor nearby | -10% price increase, -5% production |
| Hated neighbor nearby | -15% price increase, -10% production |
| Overcrowded (>3 NPCs within 10 tiles) | -5% per extra NPC |
| Beautiful home (Hearth 5+) | +10% happiness |
| Basic home (Hearth 1-2) | No bonus or penalty |
| No home assigned | -20% happiness (homeless penalty) |

### NPC Biome Preferences
| NPC | Loved Biome | Liked Biome | Disliked Biome |
|-----|------------|------------|----------------|
| Lily | Haven | Verdant Rest | Ashlands |
| Garrett | Ashlands | Ironhold | Drowned |
| Eldric | The Void | Bone Wastes | Haven (too mundane) |
| Martha | Haven | Any city | Any wilderness |
| Harold | Haven | Port Duskfall | Bone Wastes |
| Dr. Elena | Haven | Sanctuary | Rotwood |
| Marcus | Grimwatch | Ashlands | Haven (boring) |

### NPC Neighbor Preferences
| NPC | Loved Neighbor | Liked Neighbor | Disliked Neighbor |
|-----|---------------|---------------|-------------------|
| Lily | Dr. Elena | Harold | Garrett (too loud) |
| Garrett | Marcus | Any warrior | Lily (too delicate) |
| Eldric | Librarian | No one (solitary) | Harold (too noisy) |
| Martha | Everyone | Harold | No one |
| Harold | Martha | Everyone | No one |

### Pylon Fast Travel
When a cluster of 2+ happy NPCs (combined happiness > 150%) exists in a settlement, they unlock a **Pylon** for that settlement. Pylons allow instant fast-travel between settlements.

---

## COMPANION SYSTEM

### Overview
At 10 hearts, certain NPCs can become combat companions. Companions follow you in the overworld and dungeons (not in side-scroll boss fights · those are solo).

### Companion Behavior
| NPC | Combat Role | Ability | Passive |
|-----|-----------|---------|---------|
| Marcus | Frontline fighter | Shield Bash (stuns enemies 2s) | +10% melee damage to nearby enemies |
| Lily | Healer | Bloom Heal (heals 30% HP, 60s CD) | +15% potion effectiveness |
| Garrett | Tank | Iron Wall (blocks all damage for 3s, 90s CD) | +5% armor |
| Dr. Elena | Support | Antidote Cloud (cures status effects, 45s CD) | +10% status resist |
| Eldric | Ranged DPS | Arcane Blast (high damage projectile, 30s CD) | +10% magic damage |

### Companion Limits
- Only 1 companion at a time
- Companions can be "injured" (not killed) · sent home to rest for 1 in-game day
- Companions have their own simplified inventory (6 slots) · can carry loot for you
- Companion effectiveness scales with your relationship hearts (10 hearts = 100%, 8 hearts = 80%)
