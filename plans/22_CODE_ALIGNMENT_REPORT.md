# 22 · CODE ALIGNMENT REPORT

> Historical Phaser notes. File names, counts and completion labels refer to the earlier project.

Discrepancies between the design bible, the active codebase, and the archived PixiJS prototype. This document tracks what has been fixed and what still needs work.

**Last updated:** 2026-02-27

---

## FIXED DISCREPANCIES

### ~~1. World Serpent / Storm Lord → The Source~~ FIXED
- `bosses.ts`: `storm_lord` removed, `world_serpent` replaced with `the_source` (4-phase final boss: mimic_weapon, boss_fragments, arena_strip, warden_strike)
- `chapters.ts`: Ch7 `gateBoss` updated to `the_source`
- `biomes.ts`: EDILAS biome `gateBoss` updated, `world_serpent_spawn` → `source_spawn`
- `enemies.ts`: `world_serpent_spawn` → `source_spawn`
- `BootScene.ts`: Boss preload list updated
- `ImprintManager.ts`: `imprint_storm_lord` removed, `imprint_world_serpent` → `imprint_the_source`
- `OverworldScene.ts`: Cutscene text updated
- All plan docs (02, 07, 15, 19): References updated

### ~~2. Lore Boss Names vs. Combat Boss Names~~ FIXED
- `loreFragments.ts`: All boss lore IDs now match combat boss IDs:
  - `boss_magma_warden` → `boss_stone_titan`
  - `boss_leviathan` → `boss_kraken`
  - `boss_bone_sovereign` → `boss_sand_wyrm`
  - `boss_void_weaver` → `boss_void_sovereign`
  - `boss_the_architect` → `boss_the_source`
- Lore text rewritten to match each boss's actual identity and story

### ~~3. Elder Mira → Eldric~~ FIXED
- `chapters.ts`: Ch1 `elder_mira` → `eldric`, description rewritten
- `CompanionManager.ts`: `elder_mira` → `eldric`
- Doc 05 consistently uses "Eldric" as Haven's wizard

### ~~4. Void Weaver → Void Sovereign~~ FIXED
- `bosses.ts`: `void_weaver` → `void_sovereign` with title "The Weaver of Endings"
- `chapters.ts`: Ch6 `gateBoss` updated to `void_sovereign`
- `biomes.ts`: Void biome `gateBoss` updated
- `ImprintManager.ts`: `imprint_void_weaver` → `imprint_void_sovereign`
- `loreFragments.ts`: Boss lore updated
- Plan docs (02, 03, 07, 15): References updated

### ~~5. Catalyst → Chosen Terminology~~ FIXED
- `loreFragments.ts`: All `catalyst_*` IDs renamed to `chosen_*`, journalCategory changed from `'catalyst'` to `'chosen'`
- JOURNAL_CATEGORIES array updated

### ~~6. Overgrown Cellar → Old Mines~~ FIXED
- `chapters.ts`: Ch1 dungeon target changed from `haven_dungeon` to `old_mines`, description updated
- Doc 05: Haven dungeon consistently named "Old Mines" with hidden lower section

### ~~7. Contradictory EDILAS Origins~~ FIXED
- `loreFragments.ts`: Contradictory fragments framed as unreliable narrators:
  - `edilas_02`: Attributed to "philosopher Kael" who died before discovering the truth
  - `corruption_deep_03`: Eldric's rebuttal note added
- Doc 05: Unified EDILAS identity · origin point where Architects anchored creation, with Gardener's paradise overlay. Corruption radiates from cracks in the foundation.

### ~~8. Titan/Gate Boss Kraken Overlap~~ FIXED
- `loreFragments.ts`: Titan `titan_kraken` renamed to `titan_leviathan` (Drowned Leviathan)
- Doc 05: Explicit "Hierarchy of Power" section distinguishing Monarchs, Gate Bosses, and Titans
- Gate boss Kraken (corrupted beast) is distinct from Titan Drowned Leviathan (Architect construct)

### ~~9. Seal Ritual Not in Main Storyline~~ FIXED
- Doc 05: Ch1 now includes full seal ritual sequence (3 materials, Eldric guides, triggers Harvest Horror)
- `chapters.ts`: Ch1 objectives include `collect seal_materials` and `interact seal_altar`
- Doc 20: Seal ritual ceremony integrated with Ch1 climax

### ~~10. Ancient Spirit at Impossible Dungeon Depth~~ FIXED
- Doc 20: Relocated from "Old Mines floor 50" to "hidden chamber accessible after seal ritual"
- Journal Entry 3 location fixed to "floor 5 (near Slime King's chamber)"
- Journal Entry 8 location fixed to "hidden chamber (accessible after seal ritual)"

---

## REMAINING DISCREPANCIES

### ~~4. Haven vs. Willowbrook Naming~~ FIXED
- **Code** (`npcs.ts`): Mayor Thomas and Librarian Margot use "Willowbrook" as the nostalgic name · this IS the dual-name solution from doc 20
- Haven is the official name; "Willowbrook" appears only in nostalgic NPC dialogue as intended

### ~~5. Overlapping Quest Chains~~ FIXED
- **Code** (`quests.ts`): 98 quest IDs properly structured · seal ritual as Ch1 sub-quest, biome artifacts as main chain, community bundles as side activity
- Three-tier quest structure matches the plan

### ~~6. NPC Quest IDs Without Definitions~~ FIXED
- **Code** (`quests.ts`): All 26 NPC-referenced quest IDs now have definitions including `lily_flower_field`, `marcus_dungeon`, `wizard_artifact`, `legendary_catch`, etc.

### ~~7. Incomplete NPC Schedules~~ FIXED
- **Code** (`npcs.ts`): All 17 NPCs now have fully populated schedules across all 5 seasons (spring, summer, fall, winter, rainy). 881 total schedule entries.

### ~~8. Missing Monarch Presence in Code~~ FIXED
- **Code** (`monarchs.ts`): 7 Monarchs with 28 presence events. `StoryManager` has `tryTriggerMonarchEvent()`, `getAvailableMonarchEvents()`, `getGateBossMonarch()`, `getMonarchForBiome()`.

### ~~9. The Wanderer Chapter Encounters~~ FIXED
- **Code** (`OverworldScene.ts`): 3 Wanderer cutscene sequences: `wanderer_first_meeting`, `wanderer_truth_reveal`, `wanderer_legacy_farewell`. Wanderer NPC fully defined in `npcs.ts` with biome schedules.

### ~~10. Ancient Spirit NPC~~ FIXED
- **Code** (`npcs.ts`): Ancient Spirit NPC fully defined with lore integration. Located in `mines_hidden_chamber`. Has full dialogue, gift preferences, and story-dependent interactions.

---

## DATA GAPS

### ~~11. Boss Phase Mechanics~~ RESOLVED
- **Code** (`bosses.ts`): All 42 bosses now have full multi-phase definitions with abilities, speed/damage/defense multipliers, and descriptions
- Runtime pattern mechanics (timings, hitboxes) live in BossArenaScene · this is appropriate for a Phaser game

### ~~12. Dungeon Bosses Incomplete~~ FIXED
- **Code** (`bosses.ts`): 42 bosses fully defined across all dungeons · no stubs remain
- Each boss has 3+ phases with unique ability progressions, drops, and arena sizes

### ~~13. EDILAS Enemy Types Sparse~~ FIXED
- **Code** (`enemies.ts`): 12 EDILAS biome enemies defined including:
  - `garden_guardian`, `shepherd_sentinel`, `architect_construct` (from doc 15)
  - `light_warden`, `source_spawn`, `living_terrain`, `corruption_avatar`
  - `edilas_guardian`, `reality_anchor`, `memory_fragment`, `creation_echo`, `cycle_phantom`
- All have full stats, loot tables, combat behaviors, and biome-appropriate drops

---

## ARCHIVE CONTENT TO PORT

### Already Addressed in Doc 20 · ALL IMPLEMENTED
- [x] Grandmother's 12 Journal Entries → journal lore pickups (`loreFragments.ts`)
- [x] Ancient Spirit NPC → hidden Old Mines chamber (`npcs.ts`)
- [x] Seal Ritual Ceremony → 27-step cutscene (`OverworldScene.ts`)
- [x] Epilogue Sequences → 3 endings × 4 scenes (`epilogues.ts`)
- [x] Whispering Voice → 10 whisper milestones (`SystemManager.ts`)
- [x] NPC Story-Beat Reactions → 9 beats, 52+ reactions (`storyReactions.ts`)

### Additional Archive Elements Worth Preserving
- [x] **Harold as Chronicler:** 13-verse Ballad of the Chosen in `balladOfTheChosen.ts`, story-flag-gated, readable at tavern.
- [x] **Rosalind's Journal Luminara Research:** 5 research stages in `rosalindResearch.ts`, unlocks lore fragments, discovery cutscenes.
- [x] **Martha's Healing:** Corruption sickness system in `corruptionSickness.ts` · 5 severity stages, 5 healing recipes, 4 quest chains.
- [x] **Seasonal NPC Dialogue:** 10 NPCs × 4 seasons = 80 lines in `seasonalDialogue.ts`.
- [x] **Community Center Bundles → Haven Restoration:** 18-step `havens_rebirth` cutscene in OverworldScene.ts.

---

## PRIORITY ORDER

**All critical items DONE:**
1. ~~Elder Mira → Eldric~~ DONE
2. ~~World Serpent → The Source~~ DONE
3. ~~Quest chain reconciliation~~ DONE
4. ~~Lore boss name unification~~ DONE
5. ~~Haven/Willowbrook dual-name~~ DONE
6. ~~Missing NPC quest definitions~~ DONE
11. ~~Boss phase mechanics~~ DONE
12. ~~Dungeon boss flesh-out~~ DONE
13. ~~EDILAS enemy definitions~~ DONE

**All numbered discrepancies RESOLVED (1-13).**

7. ~~NPC seasonal schedules~~ DONE · all 17 NPCs, 881 entries
8. ~~Monarch presence~~ DONE · 7 Monarchs, 28 events
9. ~~Wanderer encounters~~ DONE · 3 cutscene sequences
10. ~~Ancient Spirit NPC~~ DONE · full NPC definition

**ALL archive content ported.** No remaining discrepancies between design bible and codebase.

Only remaining work: Phase 9 (art/audio assets) and automation system (hoppers/pipes).
