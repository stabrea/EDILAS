# EDILAS master plan

This is the design brief. Balance tables, milestones and acceptance criteria describe targets. The design predates the Godot edition, so technical references to Phaser and TypeScript concern the earlier project.

[Chapters](README.md) · [Sections 2–4, design history and playtests](HISTORY.md)

## 1. Product identity and non-negotiable creative direction

### 1.1 The promise

**EDILAS is a dark fantasy survival action RPG about preparing for dangerous expeditions into a corrupted world, returning to a warm home and community the player develops, and gradually uncovering whether the paradise they seek is worth its cost.** Exploration, combat, crafting, cooking, building, relationships, and settlement life strengthen one another. The pilgrimage gives the world purpose. The people and place you return to give the pilgrimage stakes. [D01] [D05] [D06]

A successful session should create a remembered event: “I barely escaped the mine, brought Martha the ingredient she needed, cooked something new, and added a lantern to the room I built.” The player should feel more than an increase in inventory totals.

### 1.2 Pillars translated into production rules

| Preserved pillar | Concrete rule | Reject a feature when… |
|---|---|---|
| Dangerous expeditions | Threat is readable, preparation matters, retreat is possible, rewards justify exposure. | It deals unexplained damage or only lengthens travel. |
| A warm, player-developed home | Buildings, food, light, music, residents, and remembered choices make return meaningful. | It is a detached menu that erases or ignores the world. |
| Preparation and return | Cooking, equipment, Hearth, information, and companions change expedition choices. | It creates chores with no meaningful choice or benefit. |
| Dark fantasy mystery | Discoveries pay off planted clues and change the player's understanding. | It adds disconnected lore text or contradicts existing canon without framing. |
| Mastery and transformation | Skills and weapons change behavior; power is visibly and narratively earned. | It replaces fair combat with opaque stat inflation. |
| Community with agency | Residents have needs, routines, relationships, and reactions with understandable consequences. | NPCs function only as static reward buttons. |
| Long-term replayability | Repeated play changes decisions, builds, relationships, spaces, and revelations. | The only change is a larger number or another required daily login. |

### 1.3 Influences, with boundaries

The creator identified Minecraft, Whiteout Survival, isekai/RPG anime and Chef RPG as influences. The design chapters explore additional references.

Potential design lessons

- **Minecraft:** expressive construction, readable resource transformation, functional workshops, and the desire to finish one more personal project.
- **Whiteout Survival:** evaluate collective survival pressure, a visibly developing refuge, warmth and infrastructure, and resident allocation. Do not assume mobile monetization, alliance timers, forced waiting, or online obligations belong in EDILAS.
- **Isekai/RPG anime:** an initially vulnerable protagonist, discovery of rules, meaningful skill evolution, found community, mystery, and memorable power milestones. Do not import copyrighted characters, dialogue, costumes, or an unexamined collection of tropes.
- **Chef RPG:** evaluate food as identity, discovery, community, and a business the player cares about. Do not assume its exact mechanics have been researched here.
- **Other documented influences:** identify the specific design problem each reference solves. The result should have its own language, cultures, interfaces, silhouettes, and rules.

### 1.4 Intended emotional arc

Start with vulnerability, then curiosity, competence, belonging, responsibility, doubt, and earned agency. Haven should feel safe enough to care about, not sterile or consequence-free. The wilderness should invite exploration while making the return journey matter. Bosses should produce focus and triumph. The final revelation should challenge the meaning of the player's earlier choices. Endgame should let players live with their ending, not immediately invalidate it. [D01] (emotional-experience table) [D05] [D20]

### 1.5 Positioning and scope assumptions

**Original platform proposal** single-player, offline-capable local play, keyboard/mouse first with controller accessibility, a browser development build, and optional desktop packaging after evidence supports it. This is a working proposal, not a settled platform contract. Multiplayer, live-service seasons, public leaderboards, cloud accounts, monetization, console ports, mobile release, voice acting, and mod support are **OPEN**. Do not build their infrastructure speculatively.

## 5. Proposed architecture and technical contracts

### 5.1 Durable state and presentation

**Intended experience:** moving between home, interior, dungeon, boss, dialogue and menus feels like one world. No mode transition re-rolls the day or invents a new character.

**PROPOSED task sequence:**

1. Map every existing owner and route before extracting classes. Record which fields are authoritative, derived, view-only, persistent or transient.
2. Introduce a `GameSession` (name provisional) owning seed/generator version, clock, stable IDs, inventory/equipment, world deltas, quests/story, skills, residents, settlements and economy. Domain modules may remain managers; a wholesale ECS conversion is not required.
3. Restrict scenes to presentation, active-mode interactions and owned resources. Session lifetime differs from scene lifetime. NewGame, LoadGame, EnterMode, ReturnFromMode, RecoverFromDeath and StartNGPlus become explicit commands.
4. Use typed entry/return contracts such as `{reason, sessionId, locationId, returnLocation, encounterId}`; omit raw manager reconstruction from arbitrary return paths.
5. Create a composition root that constructs and validates a session once. Thin adapters expose only required queries/commands to scenes. Replace untyped registry lookup gradually, retaining it as a bridge during migration.
6. Register subscriptions through a scope that disposes once on mode exit/session end. Make cleanup idempotent. Do not assume a `shutdown()` method is automatically bound; verify Phaser lifecycle hooks explicitly.
7. Separate ECS-hot-path entities from persistent domain records. Stable entity UUIDs or IDs in snapshots map to transient ECS indices on restore; never use an allocator's transient index as durable identity.
8. Make input, UI modal state, simulation pause, camera, audio and animation ownership explicit. Each has one authority and defined lifetimes.

**Dependencies:** source/transition audit, canonical snapshot, schema IDs, route graph.
**Quality target:** no presentation scene is the sole owner of persistent progress; no duplicate domain services after transitions.
**Acceptance ARCH-01:** enumerate all current scene routes and run 50 round trips per route in disposable sessions; snapshots remain equal except declared costs/time, resource/listener/entity counts plateau, no duplicate day/quest/reward events.
**Acceptance ARCH-02:** restart a presentation view without new-game commands and preserve session identity, selected save slot, seed, inventory, story, builds and resident state.

### 5.2 Typed commands, transactions and events

A purchase/craft/build/quest reward is a transaction, not several unrelated mutations. Validate all preconditions, compute outcome, commit once, publish one result, and give presentation a success/failure reason. Prevent double-click, held-key, retry and reentrant callbacks from duplicating effects. UI refresh is not a command.

Introduce a small typed event catalog with ownership, payload units, event ID, game-time stamp, source and replay/idempotency policy. Distinguish `DayInitialized`, `DayAdvanced`, `ChunkLoaded`, `TileVisited`, `LandmarkDiscovered`, `ConversationOpened`, `QuestAccepted`, `QuestCompleted`, `PurchaseCommitted` and `SaveCommitted`. Avoid a universal event bus that makes every manager depend on invisible side effects.

**Dependencies:** session ownership and stable content IDs.
**Quality target:** integer resource quantities, finite values, no silent debit/credit failure, exactly-once rewards.
**Acceptance ARCH-03:** duplicate request ID commits once; a rejected purchase/craft/build leaves all inputs unchanged; a simulated failure after validation cannot leave half a transaction; UI receives an actionable error code.

### 5.3 Time, units, deterministic randomness

Use one simulation clock with named units and a fixed/bounded simulation step. Render interpolation and animation can run per frame. Pause policies must cover time, hunger, processing, weather, enemy behavior, automation, resolve, notifications and audio consistently; a pause menu must not secretly progress some penalty systems through scene `update` listeners.

Separate gameplay RNG streams for world generation, combat rolls, loot, weather, dailies, social events, tavern and cosmetics. Derive seeds predictably and persist relevant states. Cosmetic random smoke must not change boss loot. Generation version is part of the save. Cosmetic variation can be nondeterministic if it cannot affect simulation or tests.

**Dependencies:** coordinate contract and session clock.
**Quality target:** no progression changes from camera or renderer settings; no ms/seconds ambiguity.
**Acceptance ARCH-04:** replay an action log with fixed seeds at 30/60/120 rendering FPS and receive equivalent domain outcomes within documented floating-point tolerance; pause freezes all designated systems, and resume advances no extra day.

### 5.4 Data and content pipeline

Retain existing TypeScript data as initial source until a schema/export pipeline is proven. Define canonical schemas for items, recipes, NPCs, dialogue, quests, encounters, biomes, landmarks, buildings, loot, audio and assets. Validate uniqueness, cross-references, enum membership, numeric ranges, reachability and cycles. Narrative strings use localization keys; stable IDs never depend on names or array indices.

Build editor-friendly content validation with source locations and deterministic reports. Authoring UI is optional; schema tooling and useful error messages come first. Separate catalog entries from release-approved content. Mark each as draft, integrated, playable, validated or retired. A manifest entry must not be counted as a finished asset or encounter.

**Dependencies:** source register, ID policy, milestone content whitelist.
**Quality target:** zero unresolved references or duplicate IDs in shipped content; no unreachable mandatory quest or impossible recipe chain.
**Acceptance DATA-01:** fixture suite rejects duplicate IDs, missing NPC/quest/boss/item IDs, broken prerequisites, impossible ingredient chains, negative prices and absent animation states with exact file/entry diagnostics.
**Acceptance DATA-02:** importing legacy IDs through a mapping preserves saved equipment/quests; unknown retired items resolve to a reversible recovery record rather than vanishing.

## 6. The first ten minutes and the reliable vertical slice

**Intended experience:** the player quickly recognizes themselves, understands one useful action, meets someone worth remembering, takes a small risk, and returns with a reason to improve home. The first interaction must communicate the actual game, not a collection of managers. [D01] [D05] (Chapter 1) [D06]

**PROPOSED opening:**

| Time band, a target to test | Player action and emotional beat | Required production work |
|---|---|---|
| 0–1 min | Recognize pilgrim, atmosphere and New Game/Continue; choose accessible text and volume. | Readable title composition, reliable pointer/focus, clear save slot state, settings before starting. |
| 1–3 min | Short rescue/arrival, identify player, walk, speak once to Marcus or Martha. | Skippable/resumable intro, camera and controls tutorial in action, no contradictory notices or repeated greetings. |
| 3–5 min | Buy/obtain seeds or ingredients, gather a visible resource, understand inventory. | One coherent shop transaction, clear item stack, contextual tool feedback and no panel overlap. |
| 5–8 min | Prepare food and light, venture to a small nearby landmark, encounter one readable threat. | One meaningful preparation choice, trustworthy collision, a route home, one attack/dodge opportunity. |
| 8–10 min | Return, receive an NPC reaction, place/use an improvement, save honestly. | Durable changes, homecoming audio/light, complete objective, verified save and Continue. |

These timings are hypotheses for pacing, not a speedrun requirement. Include an accessible route without mandatory twitch combat. A new player must be able to pause, change settings and stop without losing progress.

**Slice content proposal:** one carefully composed Haven neighborhood, a customizable home/plot, three fully presented NPCs (Marcus, Martha, Lily as starting candidates), a shop, a workbench/cooking station, one crop and gathering chain, a small wilderness loop, a short Old Mines route and one representative side-scroll encounter. A short prototype encounter may precede Harvest Horror; don't label it the final campaign boss implementation. The full Chapter 1 ritual and boss can expand this slice after the essential round trip is trustworthy.

**Tasks:** author a playable route and story beats; whitelist only slice content; integrate temporary-but-cohesive art; include one alternate route/choice; measure onboarding without hints from the developer; store a build-specific evidence bundle. Replace generic empty views with purposeful states. Avoid exposing dozens of unopened systems on day one.

**Dependencies:** state transitions, input/modal repair, save schema, visual scale/anchors, interaction transactions.
**Quality targets:** a meaningful choice within two minutes; player recognizes movement and interaction prompts without external explanation; no P1 defect on the slice route; no placeholder hero/residents on the promoted slice.
**Acceptance SLICE-01:** five unfamiliar testers independently complete preparation → expedition → return → improvement → save/quit/Continue; at least four understand why they ventured out and what changed at home. Record where they hesitate and revise rather than coaching. Small samples are formative evidence, not a scientific claim of broad appeal.
**Acceptance SLICE-02:** run intro normally, skip immediately, skip mid-dialogue and reload at each checkpoint. Same required grants/flags, no duplicated rewards, and an accessible next action in every route.

## 7. World, geography and environmental storytelling

**Intended experience:** a dangerous place with recognizable geography and human history. Procedural variation should create exploration choices while authored landmarks create memory and narrative continuity. [D05] [D14]

**PROPOSED design and tasks:**

1. Resolve Q01/Q17 with a route graph and annotated world map before changing generator topology. Keep narrative progression independent from Euclidean distance so an alternate geography remains possible.
2. Define a biome grammar for each of the seven regions: terrain, silhouette, palette, landmark vocabulary, resource tiers, enemies, shelter, weather, sound, hazards, traversability and narrative questions.
3. Protect authored locations, entry points, quest objects and readable roads from procedural scatter. Place story-critical content through validated anchors, not chance alone.
4. Generate connectivity first, then meaningful points of interest, then resources/encounters, then decoration. Record seed and generation version. Save changes as durable deltas rather than assuming a regenerated chunk is unchanged.
5. Add an encounter/ecology director with bounded density, rest spaces, sightlines, optional detours and escalation. Make returning paths legible by landmarks, light, signage and the map.
6. Use corruption as a changing ecology with visible stages, warning, countermeasures and recovery. Avoid silently deleting player homes or critical quest objects. Make protection rules explicit.
7. Design authored environmental story sequences: abandoned camps, damaged wards, grandmother's search locations, evidence of previous Chosen, and traces of the Architects. Each supports a specific reveal, resource decision or local story.
8. Track discovered vs visited vs mapped vs rumor-known locations separately. Show uncertain information honestly.

**Biome content brief:** Haven offers warm meadows and protected human activity; Rotwood uses fungal decay and purification; Ashlands combines heat, ruined forges and material strength; Drowned Depths emphasizes submerged civilization, currents and oxygen; Bone Wastes explores fossils, memory and time; Void distorts space and certainty; EDILAS presents suspicious perfection over the world's unresolved wound. Preserve that thematic progression while resolving literal geography. Do not fill every biome with reskinned resource nodes.

**Dependencies:** seed/RNG contract, coordinates, collision, map, save deltas, story route graph.
**Quality targets:** mandatory route connectivity; protected safe hubs; no unavoidable offscreen enemy hit on spawn; an identifiable landmark on each authored travel segment; density supports player visibility.
**Acceptance WORLD-01:** validate at least 100 representative seeds per generator version, including negative coordinates and boundary cases, for reachable mandatory landmarks, safe spawns, gate ordering and required resources. Persist failing seeds as fixtures.
**Acceptance WORLD-02:** return to a harvested/modified chunk after unload, save/load and scene transition; structures, depleted nodes, purification, opened chests and quest state obey their documented persistence/respawn rules.
**Acceptance WORLD-03:** scripted corruption over several days cannot erase a protected tutorial objective or strand a required NPC. The map, terrain effects and hazard calculations agree on state.

## 8. Exploration, navigation and meaningful discovery

**Intended experience:** choose where to go, orient yourself, recognize progress, and discover something worth describing. The renderer should never play the exploration game on the player's behalf.

**Tasks:** replace chunk-load rewards with a `DiscoveryService` or equivalent domain rule based on actual foot travel, first entry to named landmarks, route completion or deliberate survey. Keep rendering/loading invisible to progression. Use a bounded grid or region visit set, not XP every frame or step. Landmark rewards should be more meaningful than covering empty tiles. Prevent repetitive boundary farming and respawn/reload farming.

Build routes with a destination, a sightline, a risk, at least one optional detour and a return strategy. Fast travel through discovered pylons/ward stones should reduce tedious repeated travel without eliminating expedition preparation. Define cost/cooldown, companion behavior and travel during danger. Distinguish optional exploration completion from mandatory chapter access.

A real world map should answer “Where am I? What can I reach? What matters? How do I return?” Design it from the same world coordinates and discovered terrain as the game. Zoom, pan, recenter, filter icons, distinguish elevations/entrances, and show quest uncertainty. Nested biome rectangles may survive as a separate cosmology diagram; they should not be the primary navigation surface. [D17] `src/ui/MapUI.ts`

**Dependencies:** WORLD, coordinate contract, UI, progression and saved discovery sets.
**Quality targets:** camera-only motion and renderer radius changes award zero XP; one reward per discovery ID; routes readable without constant minimap staring.
**Acceptance EXP-01:** start a fresh isolated fixture, stand still five minutes, pan camera, resize, open every panel and change render radius; zero earned exploration progression absent an explicitly authored automatic reveal.
**Acceptance EXP-02:** walk to a landmark, get its reward once, leave/re-enter, reload and revisit through another scene. Reward remains once-only.
**Acceptance EXP-03:** unfamiliar testers use map/signage to return from the slice landmark without teleport or developer guidance; record failure locations and time, not a subjective “map looks good.”

## 9. Dungeons, mines, interiors and the Shadow World

**Intended experience:** changing perspective changes the kind of play while preserving character identity, controls, state and preparation. Top-down dungeons emphasize tension, visibility, route planning and resource decisions. Interiors communicate occupation and purpose. Shadow World content must do more than recolor a scene. [D07] [D09] [D14]

**Tasks:**

- Resolve Old Mines scope with authored opening floors and explicit deeper access, or another documented option. Do not ship 120 repeated floors to satisfy a count.
- Create a room grammar with entrance, exit, combat, recovery, resource, puzzle, secret and narrative rooms. Validate reachability and locks/keys; distinguish required and optional rooms.
- Define floor seeds, checkpoints, cleared-state persistence, dropped loot, chest state, fog reveal, retreat, death and boss transitions. Do not regenerate a cleared floor's rewards accidentally.
- Make traps telegraphed, interruptible where appropriate, and understandable before their first lethal consequence. Oxygen, light, purification, lava, ice and reality puzzles need their own onboarding and accessibility settings.
- Reuse durable player state through top-down and side-scroll adapters. Weapon intent remains recognizable even if movesets differ. Provide a brief safe control reminder when perspective changes.
- Bind interiors to world building IDs and resident activities, entry/exit direction and return positions. Avoid duplicate inventory/session construction.
- Define Shadow World entry/exit, counterpart coordinates, exclusive resources, safe return, corruption inversion and narrative consequences. Test pocket-reality rules explicitly; mark unexplored layers as later milestones.

**Dependencies:** transitions/save, procedural grammar, combat, map/fog, assets and input context.
**Quality targets:** every generated mandatory room path solvable; no forced retreat loses unexplained progress; one visually and mechanically distinctive dungeon per newly introduced biome before quantity expansion.
**Acceptance DUN-01:** seed corpus validates entrance→required objective→exit and secret reachability rules; no key behind its own lock; max spawn count respected.
**Acceptance DUN-02:** enter with known inventory/time/quests, clear one room, collect loot, retreat, return and reload. Every retained/reset field matches the chosen contract and rewards do not duplicate.
**Acceptance DUN-03:** switch mode during low HP, active buff and companion presence; all carried effects follow policy with no inaccessible controls. Shadow entry always has a tested safe escape or recovery path.

## 10. Survival, time, weather and failure recovery

**Intended experience:** preparation creates confidence, changing conditions create decisions, and home creates relief. Survival should not become a stack of invisible punishments that prevents learning. [D02] [D08] [D10] [D14]

**Design decisions to settle:** food as buffs versus hunger penalties; exhaustion/death costs; cold/heat exposure; darkness and resolve; corruption damage; day length; when time pauses; offline progression; daily-quest penalties. Preserve challenge while supporting Story/Normal/Hard/custom settings. A Whiteout-influenced refuge pressure loop is a proposal, not a reason to replace the documented pilgrimage with timers.

**Tasks:** define one time policy matrix for exploration, map, inventory, dialogue, shop, building, pause, cutscenes, loading and window backgrounding. Calculate hazards from a clear exposure model with buildup, warning, mitigation, recovery and maximum stack. Show both source and countermeasure. Forecast severe weather, provide shelter and alternate routes, and make clothing/food/light meaningful without making a blind first visit fatal. Put daily generation and weather RNG in saved domain state. Use one `DayAdvanced` event and explicit day initialization.

Audit resolve/sanity separately from Resolve Board progression and RES stat, which share terminology. Explain their names in UI and glossary. Mental-state visual/audio effects must respect reduced effects and never obscure essential attack tells. Define animal care, crop seasons and production as coherent calendar consumers.

**Dependencies:** clock, weather, food/Hearth, economy, accessibility, day events and saves.
**Quality targets:** each damage/drain source is explainable; pause does what the UI promises; death recovery does not strand essential gear/quest items; no forced daily-login retention design.
**Acceptance SURV-01:** controlled exposure tests verify warnings, thresholds, mitigation, stacking caps and recovery at 30/60/120 FPS.
**Acceptance SURV-02:** pause/skip dialogue/background for a fixed interval; compare time, hunger, buffs, crops, resolve, processing and raids to the policy matrix.
**Acceptance SURV-03:** die with required quest items, occupied inventory, limited gold and no nearby bed; recover to a playable state with explained, correct costs. Explicitly test the current negative-addGold deduction mismatch before considering that path repaired.

## 11. Combat, weapons, enemies and loot

**Intended experience:** responsive and legible action in which preparation and skill both matter. Different weapons change decisions, enemies teach patterns, and damage feels earned. A slash in empty space verifies none of those outcomes. [D03] [D09] [D15]

**Tasks and implementation:**

1. Define one combat command model: aim, attack start, active frames, recovery, cancel windows, stamina reservation, invulnerability, hit detection, damage resolution, stagger, status and reward. Document attack/roll/block priority and input buffering.
2. Start with a small weapon set with distinct reach, speed, recovery and resource profile. A sword, a heavy weapon and a ranged/magic option are candidates. Eighteen types remain a documented full-scope target, not a slice requirement or finished claim.
3. Unify damage and loot authority across overworld, dungeons and arenas. Prevent render/animation events from independently applying duplicate damage. Use attack-instance IDs and target hit policies.
4. Define hitboxes by world-space gameplay intent and frame data, with separately approved visual effects. Audit scaled sprites, projectiles, diagonal reach, walls and friendly interactions.
5. Build enemy roles: approach/pressure, ranged denial, flank, shield/armored, support/summon, ambush, elite. Each needs readable tells, bounded pursuit, fair spawn conditions and audio identity. Use authored combinations rather than crowding the screen with all roles.
6. Specify status effects, resistances, elemental weaknesses, elite-affix compatibility and player feedback. Prevent combinations with unavoidable damage or illegible overlapping tells.
7. Make hitstop, knockback, impact flashes, audio and camera response serve clarity. Settings must scale presentation without changing attack timing or collision. Cap effect density and avoid strobing.
8. Loot has purpose, rarity identity and acquisition rules. Display meaningful upgrades and filtering. Preserve ownership and overflow; drops must not vanish due to inventory or scene transition. Tie rare rewards to distinct activities, not just increasing percentages.
9. Character progression and build differences should alter decisions; test DPS/survival/resource envelopes with reproducible encounters rather than only damage formulas.

**Dependencies:** action routing, simulation clock, collision, authoritative damage, animation timing, inventory transactions, accessibility.
**Quality targets, proposed:** input-to-visible-action ≤100 ms at p95 on the named target Mac when the action is allowed; no offscreen untelegraphed unavoidable damage; a usable defensive response to each basic enemy attack; identical hit count under rendering FPS changes. Measure with input/video instrumentation, not subjective assurances.
**Acceptance COMBAT-01:** attack one controlled enemy; prove cost, hit timing, HP change, enemy reaction, death, once-only loot/XP and quest progress using state and video. Include misses, interrupted attacks, immunity and repeated held input.
**Acceptance COMBAT-02:** simultaneous hit/death, knockback into walls, dash through corners, two enemies in reach, projectile occlusion, weapon switch and pause on active frame produce defined results.
**Acceptance COMBAT-03:** three representative builds and difficulty settings complete the slice encounter without a mandatory exploit; new testers can explain at least one enemy tell and one weapon tradeoff.

## 12. Bosses, gate progression, duels and Titans

**Intended experience:** bosses are authored tests of learned skills and dramatic milestones. Their audiovisual presence and consequences should justify the perspective shift. [D05] [D09] [D15]

Keep the documented distinctions: **Monarchs** are recurring narrative powers; **gate bosses** physically gate progression; **Titans** are roaming, often post-game forces. Kraken is distinct from the Drowned Leviathan. Void Sovereign can be both Monarch and gate boss. The final encounter is The Source, not outdated Storm Lord/World Serpent naming. [D22]

**Full campaign gate sequence:** Harvest Horror → Blight Mother → Stone Titan → Kraken → Sand Wyrm → Void Sovereign (fight or documented deal) → The Source. These are vision/content targets, not verified playable victories.

**Tasks:** create a boss brief for arena, story purpose, skills tested, attack vocabulary, timings, phase changes, safe spaces, camera framing, assists, failure recovery and rewards. Implement one polished representative boss before scaling. Distinguish visual windup from active hit frames; give reliable punish windows. Phase transitions cannot hit the player before control returns. Accessibility reduces flashes/shake and can adjust challenge while preserving understandable patterns.

Duels need an explicit opponent list, round rules, permitted abilities, gear normalization policy and emotional context. Five documented story opponents vs three claimed in TODO is a scope discrepancy. Titans need navigation bounds, encounter ownership, telegraphed wake-up/retreat, seasonal respawn, nearby resident safety and no reset farming exploit.

**Dependencies:** combat proof, mode/state transitions, boss-ready assets, encounter data validation, story gates and saves.
**Quality targets:** every damaging attack has readable warning and an achievable response; boss defeat commits rewards/progression once; retry turnaround is short and does not replay mandatory dialogue.
**Acceptance BOSS-01:** skilled testers demonstrate a no-hit route for the chosen difficulty without frame manipulation or hidden knowledge; new testers improve across attempts and identify why they died. This is a design test, not a promise all players win in a fixed attempt count.
**Acceptance BOSS-02:** kill, simultaneous death, quit/reload at transition, retry, accept/refuse dialogue deal, and enter with full inventory. No duplicate rewards, soft lock, invalid chapter gate or lost boss item.
**Acceptance BOSS-03:** each Titan respawn preserves world/quest consistency and cannot spawn inside a protected home or required travel anchor.

## 13. Story, setting, characters and narrative production

**Intended experience:** the player cares about people before being asked to decide the world's fate. Mystery is built from evidence, emotional relationships and consequences, not a final exposition dump. [D05] [D20]

### 13.1 Canon to preserve, with contradictions still explicit

The Architects are The Gardener (growth/freedom), The Warden (testing through suffering), and The Shepherd (guidance). Their argument produced the Corruption, EDILAS's paradise layer and the Mark. The test has outlived oversight and threatens the world. Paradise conceals a wound and may be another form of control. The player is one of a chain of Chosen; grandmother, Wanderer and Ancient Spirit give that history human weight. Haven/Willowbrook is documented as official name vs older nostalgic name, not two casually interchangeable locations.

Seven Monarchs include Rot King, Ember Tyrant, Drowned Queen, Bone Emperor, Void Sovereign, Herald and Source. Do not assume all Monarchs are their region's gate boss. The Source is the final Warden avatar. Titans have a separate origin and function.

### 13.2 Seven-chapter production outline

| Chapter | Dramatic function and required playable beats | Design/production tasks and acceptance evidence |
|---|---|---|
| 1. Awakening | Rescue/arrival, Haven relationships, survival/gathering/farming, Old Mines, grandmother/ward mystery, three-material seal ritual, Harvest Horror. | Introduce useful controls through action; journal pickups and altar missing-material feedback; ritual can be skipped/replayed only according to policy without duplicate flags. Gate victory opens the correct route once. |
| 2. The Rot Spreads | Rotwood, Verdant Rest, Green Mother, purification, first artifact, Wanderer intervention, Marcus's injury. | Purification is a meaningful mechanic and environmental change; injury respects companion contracts; clues foreshadow authored truths. |
| 3. Forged in Fire | Ironhold, Forgemaster Grimm, heat preparation and forward settlement, Ember Tyrant vision, second artifact, betrayal and response. | Introduce full settlement tools at the settled point; betrayal eligibility must be narratively prepared, not randomly invalidate any favorite NPC. Forgive/banish/turn in have coherent follow-through and access alternatives. |
| 4. Depths Below | Port Duskfall, submerged history, Drowned Queen, Architect murals, third artifact, factions and rifts. | Oxygen onboarding and safe spaces; faction choice presents understandable stakes; required content remains accessible under different allegiances. |
| 5. Valley of Bones | Grimwatch, Commander Steel, memory/time, faction escalation, Wanderer reveals previous Chosen, fourth artifact. | Show consequences of earlier choices, not only tell them; time mechanics do not overwrite persistent state; route to Void remains recoverable. |
| 6. Beyond Reality | Sanctuary/High Seer, explicit Architect truth, Shadow World, Awakening, fifth artifact, Void Sovereign offer. | Controlled reality distortion with accessibility; new systems introduced in stages; accepting/refusing the deal leads to valid chapters and distinct reactions. |
| 7. The Living Pilgrimage | Prepared final expedition, echoes of prior biomes, Herald, The Source, paradise and three endings. | Fair checkpoints, sufficient supplies/recovery, no unannounced permanent point of no return; endings commit exactly once and unlock consistent continuation/NG+ routes. |

### 13.3 Endings and personal stories

- **Paradise:** accept the Gardener's overlay; the world persists without the same resolution. Define whether post-game is a memorial/new character, a pre-choice branch or an explicit metaphysical continuation.
- **Sacrifice:** destroy the Gate/overlay; release creative energy and begin healing; the player returns as a person free of the same role. Post-game must show changed life and power policy.
- **Ascension:** assume Architect power; responsibility and altered relationships matter. Reality-editing scope must be bounded and tested, not an unlimited debug menu described as content.

Grandmother's twelve journals should form an emotional and investigative arc across the world with intentional placement. Ancient Spirit, the Wanderer, Harold's ballad, Rosalind's research, corruption-sickness healing, community restoration and NPC story reactions should intersect the main thread without requiring every player to read every page.

**Tasks:** create a canon ledger and revelation graph; assign each clue a setup, interpretation, later payoff and source; establish character voice sheets and relationship states; author scenes as data with preconditions, commands, checkpoints and cancellation semantics; review dialogue for repetition and pacing. Log alternatives when reconciling contradictions. Do not silently overwrite the creator's story to make a technical shortcut easier.

**Dependencies:** chapter/quest state, dialogue, cutscene lifecycle, localization, location graph and resident ownership.
**Quality targets:** every main reveal has earlier evidence; every irreversible choice is legible and has a recovery/save policy; people acknowledge major events without repeating all old lines; no required line is permanently skipped by advancing too quickly.
**Acceptance STORY-01:** route matrix covers all endings, betrayal outcomes, key faction options and Sovereign deal; no impossible prerequisites or missing mandatory NPC.
**Acceptance STORY-02:** unfamiliar readers/testers summarize the central question and one personal stake after the slice; later chapter testers identify earlier clues supporting the reveal.
**Acceptance STORY-03:** pause/skip/load every cutscene checkpoint; required state changes occur once and control/audio/camera return cleanly.

## 14. Quests, daily tasks, journal and objectives

**Intended experience:** quests give context and choice to actions the player wants to do, with clear feedback and a remembered result. The diary/journal supports mystery and memory rather than replacing the world with checklists. [D05] [D10] [D17] [D20]

**Tasks:** define stable quest/step/event IDs, prerequisite graph, acceptance vs completion vs reward claiming, source/target actors, alternate fulfillment, failure/recovery and localization. Quest progression consumes authoritative gameplay events, not UI opening or render-load events. Aggregate duplicate events and enforce once-only rewards. Conversation actions return result objects; a toast cannot be the sole proof of durable acceptance.

Create three scales: main-story chapters; personal/community arcs; optional repeatable contracts. Generate daily objectives once per game day from available activities and reachable content. No task should require an inaccessible boss, unintroduced mechanic or sold-out unique item. Decide Shadow Trial penalty policy with difficulty/accessibility; never treat login absence as failure. Reveal newly unlocked systems in a sequence the player can absorb.

Journal must distinguish accepted/available/completed/failed, show specific next action and location uncertainty, permit tracking/pins, and explain blocked prerequisites in player language. Journal separates lore, grandmother entries, scars, bestiary and learned recipes while avoiding spoiler leaks. Mail and research should be delivery channels with durable claims, not parallel reward duplication systems.

**Dependencies:** transaction/event catalog, story graph, localization, map and persistence.
**Quality targets:** every mandatory quest has at least one reachable next step and recovery; dailies stable on return/reload; no unexplained objective changes mid-day.
**Acceptance QUEST-01:** accept, reload, fulfill, reload, claim, reload and trigger the original event again. Rewards once, correct state, tracked step and NPC reaction.
**Acceptance QUEST-02:** full inventory, absent/dead/injured NPC, season change, alternative choice and interrupted conversation cannot discard a mandatory reward or strand progression.
**Acceptance QUEST-03:** a generated day's tasks survive all presentation transitions and never change without an explicit new-day or reroll action.

## 15. Character progression, build expression and the Mark

**Intended experience:** the character's growth reflects what the player does and changes how they play. The supernatural interface supports that transformation without drowning early play in numbers. [D10] [D16] [D21]

**Documented systems to cover:** E→S rank, core attributes, nine activity skills (Farming, Mining, Combat, Foraging, Fishing, Cooking, Crafting, Social, Exploration), careers, weapon mastery, six affinities, boss Imprints, equipment rarity/affixes, Resolve Board, Pacts, and advanced shadow/Mark abilities. Keep resolve/sanity, RES stat, Resolve points and Board clearly differentiated.

**Tasks:** build a single progression/unlock matrix with each feature's story/level/quest prerequisites, presentation and saved state. Resolve level-3/5 inventory conflict. Audit redundant layers and present only relevant choices; use progressive disclosure. Choose transparent respec and affinity-change policy. Behavioral affinity diagnosis must explain inputs and avoid locking someone into a build merely because startup rewarded exploration automatically.

Every weapon mastery tree needs a playstyle purpose and meaningful branches; every skill/career needs real use, capped bonuses, opportunity cost and a respec/migration policy. Imprints need input slots, acquisition/upgrade rules and clear combat identity. Resolve Board's approximately 280 nodes are a full-scope target; curate a small meaningful subset before generating hundreds of low-impact bonuses. Pacts must state exact changes, incompatibilities and rewards, and remain voluntary.

**Dependencies:** event correctness, combat/economy data, UI/readability, narrative gates and saves.
**Quality targets:** no level gain from renderer work; no hidden stat multiplier without inspectable explanation; at least three viable slice build directions after basic combat is stable; no mandatory daily grind to finish the story.
**Acceptance PROG-01:** deterministic action fixtures grant the correct XP once, unlock the correct feature and persist/respec without losing or duplicating points.
**Acceptance PROG-02:** compare representative melee, ranged/magic and craft/community-focused routes under explicit gear/skill assumptions; document strengths and weaknesses rather than forcing equal DPS. Each can access necessary campaign resources.
**Acceptance PROG-03:** change equipment, food, city buffs, affinity and Pacts; character sheet and actual damage/resistance calculations match a single documented stacking order. Test caps, rounding, negative values and reload.

## 16. Gathering, fishing, tools and resource ecology

**Intended experience:** gathering has tactile feedback, readable resources and decisions about route, tools and risk. Fishing and foraging offer distinct pacing and discoveries, not interchangeable progress bars. [D12] [D14] [D16]

**Tasks:** define resource node identity, tool eligibility, stamina/durability cost, work/hit feedback, skill gains, yield RNG, ownership, respawn, season/biome availability and inventory overflow. A node's sprite and collision footprint must match its interaction affordance. Preview why a tool cannot act. Preserve unique tools and essential gathering access after death.

Foraging should reward observing location/time/weather, not combing an unreadable carpet of sprites. Mining needs clear hardness/tiers and a reason to revisit deeper layers. Fishing needs a readable cast/strike/reel loop, failure explanation, input alternatives and accessibility assistance. Give rare catches contextual clues. Track caught/seen/lost fish separately in the bestiary/journal. Decide if tool upgrades change speed, yield, reach or available resources; prevent all upgrades becoming identical percentage increases.

**Dependencies:** world resource placement, item schemas, input, animation, clock, transactional inventory and saves.
**Quality targets:** every gatherable silhouette has an understandable interaction; no silent tool break that blocks required progression; inputs and outputs conserved including dropped/escrowed items.
**Acceptance GATHER-01:** gather with wrong/right/broken tool, zero stamina, full/part-full inventory, interrupted action and scene unload. Costs, node depletion, yield and XP happen exactly according to policy.
**Acceptance GATHER-02:** reload a depleted node and advance its actual respawn interval; no duplication from unloading or repeat clicks.
**Acceptance FISH-01:** complete common and rare-catch fixtures using default and assisted input, then repeat at different FPS; results depend on defined timing, not browser event frequency.

## 17. Farming, seasons and animals

**Intended experience:** the home visibly grows through care and planning; crops and animals connect meals, trade, relationships and tavern menus. Agriculture is a satisfying life path alongside the pilgrimage. [D04] [D12] [D13]

**Tasks:** define soil/plot ownership, till/plant/water/harvest commands, season boundaries, growth stages, weather effects, quality, seed return, fertility and crop failure/recovery. Introduce one crop chain completely before expanding varieties. Make watering and harvesting readable and use batch tools or staffing as earned convenience. Decide winter behavior, greenhouse rules and whether leaving for a dungeon pauses farm simulation.

Distinguish ambient animals from owned livestock. Livestock require named homes, food, care, output timing, assignment, collision/pathing and saved identity. Pets/companions require separate roles and should not block doorways. Audit whether current animal managers implement ambience, husbandry, or both before claiming the farm loop complete.

**Dependencies:** calendar, weather, gathering/tools, building plots, production/economy, save deltas.
**Quality targets:** visible growth matches simulation; new players can diagnose no-growth conditions; no required crop becomes permanently unavailable due to a skipped tutorial or season.
**Acceptance FARM-01:** plant and water a known crop, traverse scenes, sleep, change weather and reload; stage, quality and harvest follow the same deterministic fixture. Harvest once; inventory plus overflow equals produced amount.
**Acceptance FARM-02:** season change and multi-day absence apply the declared policy once. Animals retain identity, assigned home, feed and output state; no double production from reconnecting a view.

## 18. Crafting, stations, inventory transactions and automation

**Intended experience:** transforming gathered materials into useful objects is predictable, satisfying and trustworthy. Players can experiment and optimize, but they should never have to wonder whether a finished item vanished. [D08] [D12]

### 18.1 Independent source findings incorporated

**Historical Phaser review**

- `InventoryManager.addItem` (`src/systems/InventoryManager.ts:44–76`) mutates slots and returns the **leftover quantity**, not a boolean.
- Instant `CraftingManager.craft` (`src/systems/CraftingManager.ts:118–145`) removes ingredients, calls addItem and does not inspect leftovers, then fires completion callbacks with the requested output quantity.
- Queued completion (`CraftingManager.ts:170–184`) also ignores leftover output, invokes callbacks, and shifts the job off the queue. The inspected serialized queue (`:260–283`) stores recipe/timer jobs, with no explicit durable unclaimed-output ledger in this implementation.
- `craft` has no station parameter/check. `canCraft` only rejects a station mismatch when a station argument is provided (`:84–94`). `CraftingUI.ts:244–255,270,409–410,420` omits that argument; `openForStation` sets a **view filter**, which is different from authoritative permission. `UIScene.ts` also exposes the generic crafting panel; block interaction can invoke station-filtered entry.
- These facts support a **source-level risk** of lost/partial output with false completion and weak station authorization. No full-inventory loss, duplicate-ingredient exploit or wrong-station UI exploit was reproduced. Visibility, recipe discovery and other callers can affect reachability. Verify the complete route before claiming exploitability. `src/systems/CraftingManager.ts` `src/systems/InventoryManager.ts` `src/ui/CraftingUI.ts` `src/scenes/UIScene.ts` `src/scenes/controllers/BlockInteractionController.ts`

### 18.2 Recommended transaction and overflow contract

**PROPOSED:** use one authoritative crafting command with actor/session ID, recipe ID/version, positive integer batch, station instance/type and command ID. The command validates discovery, proximity/access, station power/fuel/status, materials aggregated by item identity, output identity/quality, capacity policy and available queue slots. A UI station filter does not confer permission.

Choose one explicit output policy, then apply it consistently:

| Option | Good use | Tradeoff |
|---|---|---|
| Reject before consuming unless all output can fit after ingredient removal | Instant hand crafting and simple commands | Clear and safe, but requires a capacity simulation using the **post-consumption** inventory. Space can change before queued completion. |
| Durable station output buffer/escrow, claimable partially | Timed stations, brewing, furnaces and larger batches | Recommended for queued jobs; more schema and UI work, but preserves produced output when bags fill. |
| Durable world drop with identity and recovery | Deliberate immersive overflow choice | Requires map, ownership, unload/save persistence and anti-duplication; not a cheap fallback. |
| Reserve capacity at job creation | Small tightly bounded queues | Reservation consumes capacity and must survive cancellation/migration; can be confusing. |

Recommended working default: **instant operations atomically succeed in full or reject; queued work debits ingredients into a durable job and completes into a persistent station output buffer**. Partial claiming moves only the amount accepted and leaves the remainder owned by the station. Adopt only after UI/flow review. Never silently discard leftovers or fire an acquisition event for goods that do not exist in a durable owner.

Separate events:

- `CraftJobAccepted`: ingredients reserved/consumed once; job exists durably.
- `CraftJobFinished`: produced output is durably owned by buffer/escrow; one craft XP event if the chosen design rewards production.
- `ItemAcquired`: quantity actually transferred to inventory; collect-style quests consume this event only as designed.
- `CraftOutputClaimed`: amount claimed and remaining output; no repeated completion XP.
- `CraftRejected` / `CraftBlocked`: reason visible, no false success.

Callback failures must not repeat production or duplicate rewards on the next tick. Commit state before external notifications, isolate listener failures, and store event IDs/claim state as required. Cancellation distinguishes not-started, in-progress and completed jobs; refund according to policy without duplicating already-produced goods.

### 18.3 Required discriminating crafting tests

All tests below are future work in disposable fixtures. They must assert quantities, identities, metadata, queue/buffer state, callback/event counts and persisted reload behavior. A “full inventory” fixture must account for space freed by ingredient consumption: keep surplus ingredients in existing stacks or fill freed capacity so the test actually exercises overflow.

| Test ID | Fixture/action | Verifiable result under the adopted policy |
|---|---|---|
| CRAFT-01 | Instant recipe; all slots occupied; enough surplus ingredients remain in their slots; no compatible output stack. | Reject with zero mutation, or commit to an explicitly chosen durable overflow owner. Never consume and erase output. |
| CRAFT-02 | Instant multi-output recipe with exactly one unit of remaining stack capacity and output quantity >1. | Atomic reject or full durable ownership. Assert `delivered + pending = produced`, not just a success flag. |
| CRAFT-03 | Instant ingredients exactly empty one slot and the output fits there. | Succeeds; conservative pre-check cannot incorrectly reject capacity freed by consumption. |
| CRAFT-04 | Queued job accepted with free space; fill bags before timer completes. | Job finishes into persistent output or blocks visibly by policy. Queue cannot disappear without durable output. Completion event once. |
| CRAFT-05 | Queued output partly stacks, remainder cannot fit; repeatedly claim/tick. | Exact transferred count, exact pending remainder, no repeat craft XP, no loss or duplication. |
| CRAFT-06 | Save before completion, at completed-unclaimed state, after partial claim, and after full claim; reload each. | Ingredients consumed once, job timer/version intact, pending goods preserved, callbacks/rewards not replayed. |
| CRAFT-07 | Same ingredient appears twice in a recipe; inventory can afford each row independently but not their sum. | Validator aggregates requirements and rejects; no underpayment or partial consumption. Include differing quality/variant identities if rules distinguish them. |
| CRAFT-08 | Repeat ingredient rows with sufficient total; batch 1 and batch N. | Exact aggregated debit and output; capacity/cost preview agrees with commit. |
| CRAFT-09 | Correct, wrong, absent, distant, destroyed or inaccessible station; handcraft recipe. | Command accepts only explicit authorized contexts. Trace direct domain call, generic C panel and station-specific UI separately; runtime UI exploit remains unproven until this route test. |
| CRAFT-10 | Move away or destroy station after queue creation. | Adopted rule for continued work/pause/refund is explicit; no orphaned job/output. |
| CRAFT-11 | Zero, negative, fractional, NaN, Infinity, excessive batch and unknown recipe ID. | Safe rejection; no reverse-consumption, negative inventory, loop explosion or partial mutation. |
| CRAFT-12 | Callback throws; two listeners; retry next tick and reload. | Produced goods and committed state survive; event errors recorded; economic reward once. |
| CRAFT-13 | Double-click/craft-all and duplicate request ID, with insufficient materials for two requests. | One valid transaction; second rejects/deduplicates; preview not treated as a reservation. |
| CRAFT-14 | Queue cancellation, recipe removed/changed between versions, missing output ID on migration. | Durable recovery/refund policy, old job recipe version resolved, no silent shift/delete of invalid jobs. |
| CRAFT-15 | Container transfer, automation, quality variants, equipment max-stack 1 and inventory full after scene return. | Canonical stack/identity rules; quantities conserved through every owner and save boundary. |

### 18.4 Stations, recipes and automation beyond the defect

Cover hand crafting, workbench, furnace, anvil, cooking station, brewing, loom, sawmill, kiln, tanning rack, arcane workbench, enchanting, tempering, crystal forge and soul/shadow stations. Assign each a distinct purpose and teaching moment. Catalog entries do not require separate minigames. Consolidate duplicated station-specific recipe lists and generic recipes only after comparing behavior and preserving IDs.

Recipe discovery should support taught, found, experimentally discovered and station-unlocked recipes. Recipe view shows required materials, station, queue time, output, quality, capacity and failure reason. Craft-all uses aggregated totals and explicit output policy. Production chains should create decisions, not waiting for its own sake.

Automation uses hoppers, pipes, sorting, storage and fuel. Retain current transfer rollback patterns where valid, but verify direction, rate, cycle detection, coordinates, pause, ownership and persistence. Make flow visible with overlays. Avoid unbounded loops and over-updating distant factories. Document pipe length mismatch (doc 08 example maximum 10 segments vs code `MAX_PIPE_CHAIN=32`) as a balance/configuration decision rather than silently changing it.

**Dependencies:** inventory/identity schema, station/world IDs, transaction service, simulation clock, save snapshots and output UI.
**Quality targets:** conservation of inputs/outputs, no silent loss/duplication, explicit command authorization, deterministic queues, useful overflow feedback.
**Acceptance AUTO-01:** ore chest→hopper→furnace→output chest with fuel input, full destination, missing fuel, removed pipe, cyclic pipe route and save/reload. Sum all durable owners before/after; no item is created or lost outside recipe conversion rules.
**Acceptance AUTO-02:** camera zoom/position, render radius and scene pause do not change transfer rates or interactable coordinates.

## 19. Cooking, brewing, quality and the tavern food identity

**Intended experience:** food is preparation, a local culture, a relationship gesture and a business product. Recipes should be recognizable and appetizing, with meaningful choices about ingredients and effects. Chef RPG is an inspiration to evaluate, not a requirement to reproduce its content. [D12] [D13]

**Tasks:** create a curated ingredient taxonomy and recipe families with biome/season provenance. Start with one complete grow/gather→cook→eat/gift/serve chain. Make four ingredient slots and optional seasoning from the bible a design candidate; usability can justify a recipe-first UI if experimentation remains meaningful. Document quality inputs, substitutions, discoveries, spoilage if any, and buff stacking. Three food roles (health, stamina, special) are a documented design; show duration and replacement clearly.

Brewing should distinguish beverages, potions and artisan transformation. Timed steps need persistent queues and output buffers, not repeated clicks at artificial wait timers. Tavern dishes need display, pricing, supply and satisfaction; ingredients consumed must match actual served orders. NPC loved gifts, remedies and festival dishes should connect food to story.

**Dependencies:** farming/gathering, ingredient identity, CRAFT contracts, food buffs, tavern economy and audio/art.
**Quality targets:** appetizing coherent icons/presentation; one understandable reason to choose one meal over another; full feedback for substitution and replacement; no mandatory optimal meal for ordinary exploration.
**Acceptance FOOD-01:** cook with known quality inputs/seasoning, apply/eat, replace filled buff slot with confirm/cancel, pause/transition/load and expire. Actual stats match preview and clock policy.
**Acceptance BREW-01:** complete a multi-step batch through storage-full and reload cases; preserve intermediate identity, time and final quantity. Serve a finished dish and reconcile raw stock, completed stock, customer payment and satisfaction.

## 20. Building, home, structural integrity and blueprints

**Intended experience:** the player creates a place that visibly belongs to them and functions in the world. A lamp, bed, workshop and garden should change how home feels and what it enables. [D01] [D08]

**Tasks:** define logical grid, height, snap rules, rotate/variant controls, preview, valid/invalid reasons, support graph, placement collision, material cost, move/remove/refund, undo and blueprint policy. Use a clear construction interface with accessible contrast and a stable camera. Decide the claimed-zone/build-anywhere issue before promising freedom. A temporary camp can offer warmth/light without automatically founding a permanent settlement.

Structural integrity needs a predictable support visualization. No unexplained chain collapse through hidden rules; offer preview, warning and recovery. Four Z layers are a documented baseline, not proof current height visuals are correct. Design roof/wall cutaway/fade so the player remains visible inside. Decoration must not block movement unintentionally. Doors, stairs, bridges, gates, storage and functional stations need gameplay footprints separate from decorative overhangs.

Hearth rating should reward a coherent lived-in space rather than infinite furniture spam. Define enclosure, light, warmth, varied comforts, diminishing returns and buff radius/duration. Sleeping/resting has honest save/time policy. Blueprints store IDs, relative transforms, material bill and version, with safe preview before placement. Building an invalid blueprint cannot consume partial costs unless explicitly presented as staged construction.

**Dependencies:** collision/projection/depth, resource transactions, world deltas, station ownership, assets, saves.
**Quality targets:** clear placement result before commit; no player/NPC trapping without recovery; visual roofs and collision footprints agree; undo conserves resources and cannot duplicate claimed outputs.
**Acceptance BUILD-01:** place/rotate/move/remove/undo each slice object on normal, water, boundary and occupied tiles; no partial debit, invalid overlap or lost station inventory.
**Acceptance BUILD-02:** support removal and collapse produce the specified refund/drop with correct persistence; cutaway works from eight approach directions and across chunk boundaries.
**Acceptance BUILD-03:** save/reload a furnished home with active workstation and a blueprint; materials, comfort, residents, pathing and pending output survive. Rest provides the exact advertised Sanctuary benefit once.

## 21. Settlements, infrastructure, staffing and raids

**Intended experience:** a refuge grows because the player makes choices about people, supply, protection and identity. It feels occupied, useful and connected to the explorable world. A dark empty grid is not an acceptable final expression of that fantasy. [D13]

**OPEN presentation decision:** A. retain a dedicated management view; B. primarily manage buildings/residents in the overworld with overlays; C. combine an explorable place with a compact strategic dashboard. Compare on clarity, state continuity, scale and production cost. Recommended prototype: an explorable settlement with a purposeful management overlay. Preserve data/simulation while replacing the weak view if the comparison supports it.

**Tasks:** resolve tier names; define founding cost/site validity, population/housing, service radius, worker roles, inventory ownership, production, morale, upgrades, resident migration and trade links. Existing city hubs, player settlements and temporary camps must be distinct entities. Visiting Haven's management entry must not silently found a new blank town.

Staff decisions should trade specialization, availability and well-being, with visible effects. Avoid presenting residents as anonymous timers; named workers have schedules and personal relationships. Infrastructure such as heat/light/food/security can express the recalled Whiteout influence if it strengthens EDILAS's own world. Set production/time policy during expeditions and pauses; no unapproved real-time offline punishment.

Raids need warning, escalation, protected story actors, defend/prepare alternatives, damage rules, repair and recovery. The player should understand why a raid occurred and what their defenses did. Prohibit silent destruction while the game claims to be paused. Let lower difficulties soften consequences without removing the settlement story.

**Dependencies:** BUILD, resident identity, time/economy, pathfinding, combat, world events, saves and UI.
**Quality targets:** every settlement has legible purpose/status, no offscreen unbounded NPC row, stable resident counts and no hidden resource ownership.
**Acceptance SETTLE-01:** found explicitly, assign worker/home, build production, advance day, collect, depart/return and reload; one output tick and correct population/morale. Viewing alone changes nothing.
**Acceptance SETTLE-02:** staffing change, full store, worker injury, lost route and raid interact predictably; no negative resources or inaccessible mandatory resident.
**Acceptance SETTLE-03:** actual input and camera behavior match on-screen instructions. Every resident/action is reachable by keyboard/controller/pointer at all supported viewports; leaving preserves the canonical session snapshot.

## 22. NPC life, dialogue, relationships, romance and companions

**Intended experience:** residents have routines and recognizable voices, remember important choices, and give the player reasons to care about home. Friendship should be more than optimizing daily gift points. [D11] [D20]

**Tasks:** implement one conversation model for greeting, line, choice, quest, shop, gift and farewell with exactly one opening and caller-aware close/resume. Author NPC profiles (desire, fear, contradiction, voice, daily work, ties, arc, gifts, boundaries). Use schedules as readable behavior with fallback positions and quest availability; avoid residents teleporting visibly or walking through walls.

Heart values/gifts are documented scaffolding; verify meaningful events and qualitative change. Relationship decay is a choice requiring clear presentation and forgiving pacing. Housing happiness, neighbor preferences and shop effects should be understandable and capped. Birthdays, festivals, grief, recovery and major chapter reactions require variation and priority rules so all lines do not fire together.

Romance must be opt-in and respect player choices, with friendship routes equally rewarding. Documented candidates include Lily, Marcus, Dr. Elena and NG+ Wanderer. Exact unlock points/confession/heart milestones vary in source phrasing and need a single chart. Marriage benefits must not make romance compulsory for efficient combat or storage. Keep content rating, player identity options and relationship boundaries OPEN for creator direction.

Companions need distinct roles, follow/assist/hold/return commands, obstacle handling, injury policy, dialogue and inventory ownership. Existing presence of a manager is not evidence companions behave through all modes. Default one companion versus Beast Master exception should be explicit. Solo boss arenas need a thoughtful story/assist policy rather than companion disappearance without explanation.

**Dependencies:** dialogue/UI, social events, resident state/schedules/pathfinding, quest graph, animation/audio and saves.
**Quality targets:** one greeting per encounter, no repeated rewards for reopening dialogue, no NPC blocks a required exit, distinct voices and consequences; resident actions readable without permanent name-label clutter.
**Acceptance NPC-01:** talk/shop/gift/quest from overworld, interior and settlement; close each with pointer, Esc, controller and interrupted transition. Correct caller resumes, no duplicated greeting or input leak.
**Acceptance NPC-02:** birthday/season/story event/romance reactions have a defined priority, save/reload reliably and never consume a unique gift on rejected interaction.
**Acceptance COMP-01:** companion crosses door/chunk/mode boundaries, becomes injured, returns home and reloads with the same identity, equipment and inventory; no duplicate entity or missing personal item.

## 23. Economy, shops, tavern operations, cities and trade

**Intended experience:** money expresses useful choices and local character. Farming, crafting, trade, combat and tavern play can support progress without all routes collapsing into one exploit. [D13] [D16]

**Tasks:** establish sources/sinks, progression prices, stock policy, taxes, repairs, salaries, construction, rare currencies and inflation. Document currencies and ownership: Gold, Trade Tokens, Ancient Relics, System Coins and Essence are goals with distinct uses; audit whether all earn/spend paths exist before showing balances. Separate item rarity/quality/affixes, and price them consistently. All pricing modifiers have order, cap, preview and receipt.

A shop transaction atomically validates stock, capacity, funds, relationship/reputation price and duplicate requests. A purchase toast shows only committed results. Sell/buyback rules protect accidental sale of unique/quest items. Dynamic supply/demand and inter-city trade should be introduced after basic prices are stable; deterministic daily price snapshots prevent reload arbitrage.

Tavern operations need one stock ledger: farm/gather ingredients → cook/brew → set menu → seat/serve → customer reaction/payment → reputation and new opportunities. Staff efficiency/personality adds manageable stories, not unpredictable loss. Define customer patience, orders, tips, dirty dishes, interruptions, closing and inventory return. Show profit after wages/ingredients, not just revenue. City leveling/buff selection and trade caravans should reward service and stewardship with understandable tradeoffs.

**Dependencies:** transaction/crafting output contracts, NPCs, calendar/RNG, settlements, UI and persistence.
**Quality targets:** no negative/NaN balances; prices explainable; ordinary progress affordable from multiple activities; no mandatory real-money economy or manipulative scarcity assumptions.
**Acceptance ECON-01:** exact seed purchase fixture reproduces intended 15g debit and +1 seed (using explicit price data, not assuming all future builds start at 700g); full inventory/insufficient funds/stock/double-click leave correct atomic results.
**Acceptance ECON-02:** simulate a documented number of in-game days with fixed seeds; reconcile customer count, ingredients, finished goods, wages, receipts, tax and closing stock. No unexplained creation/destruction.
**Acceptance ECON-03:** test trade route interruption, raid, town upgrade, faction price change and reload. Price snapshot stays stable for its declared interval; rewards cannot be claimed twice.

## 24. Replayability, factions, rifts, NG+ and optional systems

**Intended experience:** after the main question is answered, players still have places to improve, relationships to explore, builds to master and mysteries to reinterpret. Repeatability should create different decisions, not an obligation to keep playing. [D06] [D21]

**Tasks:**

- Rifts: establish authored room/encounter pool, modifier compatibility, timed/untimed modes, checkpoints, failure/reward policy and meaningful progression. A “200+ tiers” target cannot substitute for variety. Test floor/tier terminology and scaling limits.
- NG+: explicit retained/reset matrix for inventory, equipment, relationships, structures, maps, artifacts, careers, affinities, Board, ending flags and difficulty. Preserve an archived pre-NG+ save or equivalent recoverable branch. Separate three authored narrative cycles from subsequent procedural scaling.
- Factions: give Tide Guard, Depth Seekers and Free Port distinct values, material needs and NPC stakes; validate alignment, double-dealing and unification routes. Territorial simulation must not invalidate mandatory plot access.
- Titans/Monarch rematches: curated seasonal challenges with distinct rewards and a way to prepare/retry. Avoid simply increasing health.
- Festivals/community: calendar activities, restoration bundles, seasonal foods, social scenes and alternate success routes. Attendance should be optional; missed days have recovery/repeat opportunities.
- Legendary quests/bounties: generate from valid actors, places and encounter templates with motives, state and resolutions. No nonsensical combinations or claims of unlimited unique writing.
- Achievements/journal: reward breadth and mastery with clear criteria, hidden spoilers and no retroactive impossible conditions. Achievements must not drive harmful repetition.
- Shadow World, Dream sequences, ancient ruins and Rift 200 mystery: retain as authored vision; gate production behind core campaign and tested transitions. A manager or data entry is not evidence of a finished dimension.

**Advanced module ledger, all UNTESTED end-to-end here:** Boons, quirks, omens, scars/scar reading, weapon echoes, enemy weaknesses, supply/demand, resource cycles, shortcuts, abilities, research, mail, bundles and the whispering voice. Each must have a purpose, access point, player explanation, owner, save policy, balancing envelope and acceptance route. Merge or defer a layer if it repeats another feature without improving play. Preserve valuable content through adapters rather than deleting names from the vision.

**Dependencies:** stable campaign/ending contracts, progression/economy, world generation, save migrations and content tooling.
**Quality targets:** each repeated activity changes at least one meaningful decision axis (route, threat, build, resource, relationship or narrative interpretation); bounded combinations; no numerical overflow at supported extremes.
**Acceptance END-01:** complete one representative rift in each modifier family, retry/checkpoint, die/quit and claim with full inventory. Rewards and locks persist correctly.
**Acceptance END-02:** transition into each NG+ mode from each ending fixture; retained/reset matrix matches and original save is recoverable.
**Acceptance END-03:** deterministic faction/festival/quest simulation over multiple seasons leaves required actors/routes available or provides authored alternatives; test supported maximum tier/cycle with finite values and acceptable performance.

## 25. UI, interaction, map, onboarding and accessibility

**Intended experience:** players understand what they can do and trust the result. The Mark is evocative without sacrificing readable text, predictable controls or practical navigation. UI should reveal the game rather than hide it behind stacked panels. [D07] [D10] [D17]

### 25.1 One interaction and modal policy

**Tasks:** create an explicit stack of gameplay, contextual interaction, dialogue/shop, map/inventory, pause/settings and blocking cutscene layers. One authority selects active input context and cursor/focus. Define whether background time continues for each. Lower layers cannot intercept clicks or receive held attack/movement after a modal opens. Esc closes one appropriate layer and restores focus, camera and simulation state exactly once.

Use a shared layout system or a deliberate UI technology boundary. Phaser-native UI can remain if it meets reflow/input/accessibility targets. A DOM overlay is an OPEN replacement option for text-heavy panels, with tradeoffs in focus, canvas integration, styling, controller navigation and screenshots. Prototype one representative panel, not every menu. Do not stack a second UI framework beside the old one indefinitely.

Pause/menu controls must work at every world camera offset. Displayed bounds, hitboxes, pointer transforms and focus targets should be inspectable in developer mode. Named UI depth/layer categories replace arbitrary z-number escalation. Dailies and quest trackers hide/collapse or reflow under full panels. No notification may cover the current dialogue choice or critical boss warning.

### 25.2 Information architecture and visual layout

Define shared tokens for typography, spacing, panel boundaries, opacity, colors, icon sizes, focus, success, error, unavailable and warning. Use one underlying grid with responsive breakpoints. Font sizes refer to rendered physical/viewport readability, not only tiny logical pixels magnified inconsistently.

**Proposed baseline targets:** normal body text equivalent to at least 16 CSS px at a 1280×720 viewport; secondary labels at least 14 except nonessential map labels that are zoomable; major targets at least 40×40 CSS px where space permits, never below an explicitly tested 32×32 desktop target; strong text contrast (target 4.5:1 ordinary text, 3:1 large text as an internal design benchmark, not a certification claim). Pixel art can remain crisp while text uses a readable font. Measure in actual scaling modes.

Every panel must support 100/125/150/200% text scale, scrolling and pseudolocalized strings with 40% expansion. Test 1280×720, 1440×900, 1920×1080 and a smaller supported window; 1024×768 is a proposed stress case until minimum viewport is settled. Ultrawide and Retina/device-pixel-ratio variants must not crop or shrink essential actions.

Map must render the actual explored world/landmarks with recenter, zoom, pan, icon legend/filter and quest pins. Show entrances, safe home, danger/unknown regions and valid travel links. Diagnose the reported dark strip with canvas/container size, camera viewport, CSS and resize-event evidence; do not label its cause before isolating it.

Inventory/shop/crafting should expose names, quantities, quality, equipment comparison, capacity, cost and result. Avoid list rows over the world HUD. Dialogue choices stay inside their box, wrap/scroll, support number keys/focus, and never put quest/shop actions outside the panel. Dedicated error messages explain insufficient gold, full inventory, wrong station, missing ritual material or blocked interaction.

### 25.3 Onboarding and action mapping

One action map covers movement, interact, attack, aim, defend, dodge, tool, inventory, map, build, pause and contextual actions. Rebinding updates all prompts. Distinguish world “E interact” from a management-view cursor interaction; either unify it or explain the mode clearly. Support keyboard-only menu navigation and controller equivalence; touch is a later platform choice unless prioritized.

Teach one action in context, give immediate feedback, then reduce guidance. Queue tutorials by relevance; never replay onboarding after a scene return. Track tutorial completion/skip separately from story flags and ensure skipped tutorials leave a readable journal/help route. Expose “what next” through NPC/world cues and an optional tracker, not simultaneous popups.

### 25.4 Accessibility and localization

Plan font scaling, remapping, reduced shake/flashes, color-independent rarity/status cues, subtitles with speaker identity, hold/toggle alternatives, adjustable timing/difficulty, volume buses, directional audio alternatives and optional aim/interaction assistance. Screen-reader support for canvas gameplay is an OPEN scope requiring a deliberate semantic UI layer; do not claim it from keyboard navigation alone.

Localize UI and narrative keys, plural/number formatting, interpolation and controller prompts. Do not translate stable IDs. Pseudolocalize early, including map labels, item tooltips and long dialogue choices. Do not rely on color alone for state, rarity, quests or hazards.

**Dependencies:** session/input ownership, UI layer choice, art/font tokens, localization and all command result contracts.
**Quality targets:** no overlaps/click-through in critical flows; visible focus; prompts reflect actual bindings; essential information remains available under reduced effects and larger text.
**Acceptance UI-01:** keyboard, controller and pointer complete New Game→shop→quest→inventory→map→pause→resume at nonzero world scroll and all viewport/text-scale combinations. Capture layout assertions and real interaction video.
**Acceptance UI-02:** hold movement/attack while opening/closing each modal; no action leaks or stuck keys. Esc and back close one layer, restore correct focus and resume only the caller.
**Acceptance UI-03:** map/dailies/shop/dialogue layers never overlap critical content; notifications queue/summarize without hiding a response. Resize mid-panel and switch to fullscreen without losing accessible controls.
**Acceptance ACCESS-01:** a keyboard-only tester and a reduced-vision/text-scale test complete the slice without developer intervention. Check actual layouts and comprehension, not just settings persistence.
**Acceptance LOC-01:** expanded strings and missing-key fallback produce no clipping, blank essential controls or overwritten IDs.

## 26. Art direction, composition and visual readability

**Intended experience:** a distinctive, cohesive dark fantasy world with warm human refuges. Players can identify their character, understand space and read danger at a glance. Visual quality begins in the slice, not after all content is added. [D01] [D07]

**Tasks:** create an art-direction sheet before generating a large asset batch: camera/projection, character scale, proportions, line treatment, palette/value hierarchy, material response, lighting, silhouettes, architecture motifs, UI language and VFX limits. Use original visual identity; reference mechanics and emotional goals instead of copying recognizable designs from influence games.

Choose one hero appearance and Haven block set for the slice. Reduce environmental scatter along routes and interactions; cluster decoration purposefully, protect negative space, and subordinate secondary labels. Provide context-sensitive labels, interaction highlighting and readable foot/shadow anchors. The player should be distinguishable through silhouette/value/color/outline options, not only a giant permanent arrow.

Haven needs authored composition: roads, doors, gathering places, an obvious home, a readable town edge, and meaningful lighting. Use warm color and small activities to create belonging. Wilderness density and occlusion must be tuned to combat sightlines. Roofs/walls get cutaway/fade/slicing policy. Remove accidental visual tangencies that make the player look as though they walk on rooftops.

Biome palettes should be distinct but harmonized. Separate decorative movement from danger cues. Fog, darkness and weather build atmosphere without hiding hitboxes or making the map unreadable. Limit bright green fallback squares to diagnostics.

**Dependencies:** coordinate/scale decision, renderer depth policy, asset inventory, animation anchors, UI typography and lighting.
**Quality targets, proposed:** at least 4 of 5 unfamiliar testers identify the player within one second in representative static and moving scenes; identify an interactable target without full-time labels; no promoted slice content with unexplained placeholders; consistent texel density and light direction. These are formative targets requiring actual evaluation.
**Acceptance ART-01:** review labeled/unlabeled screenshots in color, grayscale, color-vision variants and at minimum viewport. Record player/target recognition errors.
**Acceptance ART-02:** walk around every slice building in eight directions with occlusion debug, then normal presentation. Correct foreground/background and no player loss behind opaque roofs.
**Acceptance ART-03:** side-by-side Haven/wilderness/interior/dungeon/arena capture demonstrates a common style and clear emotional contrast without excessive clutter.

## 27. Animation, movement feel and feedback

**Intended experience:** grounded, purposeful movement and readable actions. The hero should walk, stop, attack, work and react with convincing weight; the reported dance/bounce is a priority to diagnose rather than dismiss.

**Tasks:** inspect actual sheets, frame indices, pivots, directional mapping, stride distance, playback speed and loop transitions. Do not assume file labels match animation content. Establish one animation tick and state authority. Separate idle breathing from locomotion; prevent idle/walk resetting each frame. Normalize delta units and ensure hit/hurt/death priority with interrupt rules.

Specify hero states: idle, walk, sprint, start/stop, turn, attack variants, dodge/block/parry, hurt/death, gather/tool, interact and context states (swim/jump/ladder if adopted). Eight directions are the documented target; mirrored directions can be a scoped production choice if consistent. Side-scroll uses a related pose/identity with its own physics. NPCs and enemies need proportionate coverage with clear state/facing.

Create animation briefs with frame count, duration, loop, contact frames, active hit frames, root/foot anchor, VFX/audio events and cancellation. Foot locking should match travel speed; reduce vertical bob unless it serves a deliberate action. Tool and weapon impacts synchronize with actual domain events. Avoid relying on frame-event callbacks as the sole damage authority.

**Dependencies:** action/clock model, approved hero art, movement speed/projection and combat frame data.
**Quality targets:** stable foot anchor, no slide/bounce unrelated to motion, no duplicate manager tick, no state restart flicker; essential hit timing readable with reduced effects.
**Acceptance ANIM-01:** video a loop of idle→walk→stop→turn→attack→hurt→idle in every direction, 30/60/120 FPS and variable frame duration. Annotate ground contact and action timing.
**Acceptance ANIM-02:** switch equipment/state and open/pause/close a modal at each animation phase; correct resume/interrupt, no invisible permanent attack or lost input.
**Acceptance ANIM-03:** animation manifest validation detects missing/out-of-range frames, unintended direction fallback, duplicated keys and inconsistent frame dimensions before content promotion.

## 28. Audio, music, atmosphere and polish

**Intended experience:** home sounds comforting and occupied; wilderness suggests distance and danger; dungeons constrict; bosses sharpen attention; revelations have space to land. Audio communicates, not just decorates. [D17]

**Tasks:** audit actual music/SFX owners and simplify to one music director plus clear master/music/ambient/UI/combat/dialogue buses as appropriate. Define context priorities and transitions for home, night, combat, dungeon, boss, cutscene, death, pause and low resolve. Support mute/volume/reduced effects and browser gesture-based activation without losing state. Avoid overlapping duplicate tracks or resets at every doorway.

Build a sonic palette for materials, footsteps, tools, weapons, creature tells, weather, room acoustics, cooking and community. Every important gameplay signal has visual and optional audio expression. Positional sound must use the same camera/world conversion as visuals. Cap voices and variation; repeated harvesting sounds should not become abrasive. Normalize perceived loudness and prevent clipped peaks; exact mix targets require measurement and listening on target outputs.

Original music should develop recurring Haven/Chosen/Corruption/Architect motifs. Production can use licensed placeholder tracks while evaluating, but final provenance and cohesion are required. Procedural synthesis is an option for purposeful layers; its presence is not proof of a finished score. Voice acting is OPEN and not required to make dialogue emotionally effective.

**Dependencies:** event catalog, scene/music ownership, asset rights, audio manifest, settings and accessibility.
**Quality targets:** meaningful transition without a sudden unintended volume jump; no stuck/doubled music after repeated transitions; critical tells audible at reasonable mix levels; silence used deliberately.
**Acceptance AUDIO-01:** run the slice route with repeated doorways/dialogue/pause/death, checking active voices and listening recordings. One intended music state, proper ducking and no leaked voices.
**Acceptance AUDIO-02:** start muted, activate audio after user gesture, change settings, reload and resume; state and volumes follow policy. A muted test must not unmute or change the user's system volume.
**Acceptance AUDIO-03:** mix review on headphones and ordinary laptop speakers, including dense combat, rain and dialogue. Collect listener notes and measurable clipping/voice-count data.

## 29. Asset production, provenance and integration plan

**Intended experience:** EDILAS looks and sounds authored as one game. A huge library is a resource, not a visual direction or a shipping checklist.

### 29.1 Asset register and review stages

Create an asset record with stable asset ID, type/role, original source/creator, license text and attribution obligations, commercial/derivative/redistribution terms as applicable, local source files, edited variants, palette/projection, dimensions, frame layout, pivot, collision/occlusion metadata, audio loop points, usage IDs, approval status and version. Record actual evidence; do not infer rights from a filename, a pack folder, “free,” or a historical CC0 claim.

Save editable masters, original references, source rights and review notes for every asset.

**Pipeline:** brief → rough concept/kit test → in-game scale/palette test → technical spec → production → integration → animation/audio linkage → performance/rights validation → art approval → regression capture. Keep editable masters outside runtime builds; export reproducibly. Use signed-off source/control metadata, not arbitrary replacement of same-named files.

### 29.2 Prioritized deliverables

| Priority | Deliverable | Technical/art requirements | Promotion evidence |
|---|---|---|---|
| A0 | Style/scale and typography kit | Hero, one NPC, wall/roof/door, ground, prop, UI panel and readable font in the actual projection. | Eight-direction walk/occlusion and UI scale review. |
| A1 | Slice hero and three residents | Distinct silhouettes, portraits, agreed directional frames/states, shared pivots. | No generic placeholders; identity consistent across dialogue/world/arena. |
| A1 | Haven home/neighborhood kit | Modular walls/roof cutaways, doors, light, furniture, garden, shop/station, route signs. | Player visibility, working collision and comfortable composition. |
| A1 | Wilderness/mines kit | Limited coherent terrain, nodes, landmarks, traps, entrance/exit and room props. | Traversability, resource identification, low clutter and atmosphere. |
| A1 | Basic enemy and boss kit | Required attack/hurt/death frames, telegraphs, hit VFX, distinct audio tells. | Actual fair encounter video and asset completeness check. |
| A1 | Core item/food/tool icons | Appropriate scale, readable silhouettes, quality/rarity overlay, consistent naming. | Inventory/shop/crafting at larger text and minimum viewport. |
| A1 | Slice audio suite | Home/wilderness/dungeon/boss themes or coherent licensed stand-ins, footsteps/tools/combat/UI/cooking ambience. | Audio transition and mix review, provenance complete. |
| A2 | Remaining regional kits and NPC arcs | Reuse modular foundations while adding local materials, architecture and culture. | Per-biome slice gate, no uncontrolled style mixing. |
| A3 | Endgame/alternate-state assets | Corruption stages, Shadow World, Titans, NG+ variants and endings. | Distinct gameplay/readability, memory budget and canon review. |

For the documented eight-direction hero alone, idle 4 + walk 6 + run 8 + hurt 3 + death 6 implies 216 directional frames before attack/tool/context variants if every direction is unique. This is an illustrative production estimate from [D07], not a requirement to draw 216 independent images or an existing-completion claim. Mirroring, skeletal animation or alternate state coverage can reduce work, with style and readability tradeoffs. Budget by approved characters/states, not arbitrary total sprite counts.

### 29.3 Tooling dispositions

Refactor `scan-sprite-library.cjs` for deterministic order, clear unreadable-file failures, dimensions/frame metadata, license links, explicit input/output and safe writes. Its camelCase splitting happens after lowercasing and needs correction if that feature is retained. Refactor/replace `match-sprites.cjs` as candidate search: it currently uses a ten-item sample and keyword-hit counts; the declared richer score helper is unused. Add projection, palette, silhouette, dimensions and license constraints; require approval before mapping a runtime ID. `scripts/scan-sprite-library.cjs` `scripts/match-sprites.cjs`

AssetManager should expose required-pack readiness, shared in-flight promises, per-file errors and retry/cancellation. A failed required hero/boss asset should prevent content promotion with a useful report, not silently certify the pack as complete. Keep graceful diagnostic fallbacks for development.

**Dependencies:** art direction, schemas, build tooling, rights review and renderer budgets.
**Quality targets:** 100% of promoted assets have provenance and approved technical metadata; zero required asset/frame misses; no source/master bloat in runtime bundle; one coherent kit per milestone.
**Acceptance ASSET-01:** validate every referenced path/key/frame against release manifest, including case sensitivity and fresh cache; broken required assets fail validation with source locations.
**Acceptance ASSET-02:** concurrent pack requests resolve only when required files are ready; missing file, retry, scene exit mid-load and cached reload do not hang or produce false success.
**Acceptance ASSET-03:** a clean export reproduces runtime assets from approved sources and a credit/license report covers every promoted item. Historical CC0 statements alone do not satisfy this gate.

## 30. Save/load, continuity, recovery and user trust

**Intended experience:** saving means progress can be recovered, and all ordinary scene transitions preserve the same life/world. No “Saved!” label should be detached from the result. [D18] `src/systems/SaveManager.ts` `src/scenes/controllers/SaveController.ts`

### 30.1 Canonical snapshot and ownership

**PROPOSED snapshot domains:** schema/content/generator versions; session/profile and selected slot; world seed and relevant RNG streams; player stable ID/location/mode/checkpoint; time/day/season; health/stamina/hunger/resolve/buffs; inventory/equipment/quality/affixes/durability; world deltas/harvest/chests/purification; builds/blueprints/station inventories; queued work and unclaimed output; residents/homes/schedules/relationships/romance/companions; quests/story/choices/cutscenes/tutorial flags; discoveries/map; progression/Mark/Board/Pacts/abilities; factions/cities/trade/economy/tavern; events/weather; endgame/NG+; settings stored separately when appropriate.

Not every value should be serialized literally: derive presentation state, caches and transient entity IDs. Document which values reconstruct deterministically and how. Stable content IDs and explicit migrations prevent losing renamed items or quests. A saved mode must either resume safely or route through a documented recovery checkpoint while preserving earned progress.

### 30.2 Persistence design

Retain SaveManager's registration concept while replacing weak boundaries. Validate complete candidate data before mutating live state. Pure versioned migrations operate on copies; reject unsupported future versions gracefully. Validate finite numeric ranges, array bounds, known IDs, unique identities, required fields and references. Handle legacy items through recovery records, not silent deletion.

Select storage based on measured world-delta needs. Options include hardened localStorage for small snapshots, IndexedDB for larger/transactional data, and later desktop-file adapters. Do not migrate merely for fashion. Use a staging/commit protocol or transactional store with last-known-good backup/checksum, bounded history and truthful UI. Serializer/loader errors need structured diagnostics, not swallowed generic failure. Active save slot is a session property; manual, autosave, sleep and transition saves cannot silently write slot 1.

Separate a successful domain snapshot, successful storage commit, optional read-back verification, export/download and actual import/load. Do not call a download a backup unless the file/result is verified. Import should preview compatibility and avoid overwriting an occupied slot without the required user action. No production migration may be tested on the user's real save first.

### 30.3 Acceptance and failure tests

**Dependencies:** ARCH, data IDs, domain serializers, job/output semantics, transition graph and isolated fixtures.
**Quality targets:** zero silent loss or wrong-slot writes; recoverable prior state on any failed write/load; deterministic state comparisons; no mutation of an existing player's saves during development tests.

| Test | Action | Required result |
|---|---|---|
| SAVE-01 | Known snapshot in slot 2; manual/auto/sleep/transition save. | Slot 2 updated correctly; slots 1 and 3 byte-identical; UI reflects real result. |
| SAVE-02 | Round-trip every scene route with gold, seeds, time, quests, build, resident, queue and buff changes. | Same session identity and expected fields; no new-game starter grants or daily reroll. |
| SAVE-03 | Force storage quota/denial, serializer throw, cyclic invalid data and failed validation. | Honest failure, existing committed save retained, no half-committed output/state. |
| SAVE-04 | Malformed, truncated, old-version and future-version imports. | Safe rejection or documented pure migration; no live-state mutation until validation completes. |
| SAVE-05 | Force a loader exception after an earlier loader would have changed inventory. | Staged load aborts without leaving inventory changed; recovery path available. |
| SAVE-06 | Save/reload mid-craft, ready-unclaimed output, partial claim, boss reward, quest claim and cutscene. | Exactly-once economic/story events and owned pending goods. |
| SAVE-07 | Fresh normal browser profile, fresh private context, exported/imported disposable fixture, optional packaged build. | Documented persistence boundaries; private-context closure not advertised as durable account storage. |
| SAVE-08 | Crash/quit during staged write or migration. | Recover previous committed version or valid new version, never a mixed snapshot. |
| SAVE-09 | Same seed under changed generator/content version. | Explicit compatibility path; player builds do not move into walls due to silent regeneration. |

## 31. Performance, streaming, memory and platform reliability

**Intended experience:** responsive actions and smooth travel on a named supported Mac, with loading that preserves atmosphere and state. Performance targets are measured product constraints, not assumptions based on ECS or Phaser. [D18]

The design bible targets stable 60 FPS, load time under 5 seconds, memory under 512 MB, 200+ simultaneous entities, 11×11 visible chunks and saves under 2 MB. These are **VISION targets** and not measured results. The initial asset tree and unbounded world ambition may require revisiting some budgets. Do not promise all simultaneously without defining hardware, network, content, zoom and metrics.

**Tasks:** record exact Mac hardware/OS/browser/version/resolution/DPR, power mode and build. Establish route traces for title→new game, Haven travel, chunk boundary, dense combat, weather, building, map and save. Separate CPU simulation, rendering, GPU, asset decode, GC, layout and storage. Use production-equivalent builds for release measurements; debug overlay/DEV API overhead must be identified.

Schedule chunk generation/render work under a frame budget; protect mandatory collision/interaction readiness. Consider cached terrain batches/atlases, shared object layers, pooling, spatial queries and lower-frequency distant simulation. Do not introduce workers unless traces justify the serialization/lifecycle cost. Keep simulation independent from render visibility; preserve sensible offscreen world evolution with bounded simulation.

Use budgeted particles, lights, audio voices and texture residency. Unload unused packs according to explicit ownership, not while a screen still needs them. Measure memory growth across repeated routes. Review shader/normal-map fallback on unsupported renderer/device. Browser/background/focus/audio-permission behavior must be predictable.

**Proposed staged targets:** p95 frame time ≤16.7 ms and p99 ≤33.3 ms on the chosen target for the promoted slice; no unexplained hitch above 100 ms during ordinary play; input response target in combat section; stable memory after warmup and 50 repeated transitions, with a provisional ≤10% growth envelope to investigate, not a substitute for retained-object analysis. Cold/warm startup and download times reported separately. Adjust targets only with documented tradeoffs and creator review.

**Dependencies:** reproducible fixtures, instrumentation, asset budgets and session/scene lifetime.
**Acceptance PERF-01:** capture repeatable 10-minute route traces and report p50/p95/p99, long frames, entity/sprite/texture/audio counts and memory trend; compare same content/build/settings before/after.
**Acceptance PERF-02:** 200-entity stress fixture and one dense decorated home remain within supported settings or degrade gracefully; no dropped gameplay events.
**Acceptance PERF-03:** cold/warm loading, offline-cache behavior if supported, failed asset request, background/resume, resize and renderer fallback preserve control and save integrity. Do not claim offline support until tested.

## 32. Testing strategy and evidence discipline

**Intended experience:** a feature can be trusted because its complete journey was tested, not because its class exists or a screenshot was taken.

### 32.1 Layered verification

1. **Data validation:** IDs, references, content reachability, asset/frame specs, recipe cycles, localization and progression graphs.
2. **Domain unit/property tests:** conservation, nonnegative quantities, finite values, deterministic RNG, time, transactions, progression and migration. Use meaningful invariants, not tests that merely restate code.
3. **Integration tests:** real module graphs for transitions, event ownership, queued production, save/load, quests, residents and economy. Mock storage failure deliberately; do not mock the behavior being verified.
4. **Browser E2E:** actual input, camera offsets, modal interactions, fresh isolated storage, supported viewports/scales, errors captured before navigation and evidence of resulting state. Debug API can arrange fixtures and read state, but it cannot replace the user actions the test claims to exercise.
5. **Visual/audio/feel review:** deterministic captures plus human perception tests, animation video, legibility, mix, atmosphere and accessible alternatives. A screenshot may document a problem without proving interaction success.
6. **Soak/performance:** repeated routes, long sessions, rare event combinations, save pressure, memory and frame traces.
7. **Narrative/content QA:** authored route coverage, voice consistency, reveal/payoff, branching outcomes, localization, spoiler handling and optional-system recovery.

### 32.2 Existing harness dispositions

Keep useful manager unit tests. Current CI runs npm ci, unit tests and build; browser E2E is not part of that workflow. Test totals in old docs vary and were not rerun. Add a reproducible smoke E2E and data/schema gates, with separate longer suites.

Refactor the visual audit spec: output directory must be cross-platform and explicit; error listeners must attach **before** navigation; use real pointer/key input for interactions; screenshots need assertions or review criteria; teleporting does not verify traversal/collision. Ensure Playwright's `reuseExistingServer` cannot silently attach tests to the user's live save session. Identify test server commit/port, isolate browser profiles and storage namespaces, and use disposable fixtures. `playwright.config.ts` `playwright/visual-audit.spec.ts` `tests/SaveManager.test.ts`

### 32.3 Evidence bundle standard

For each acceptance ID record: status (not run/pass/fail/blocked), commit/build, environment/settings, fixture/seed/schema, exact actions, expected vs actual, state diff, relevant logs, screenshot/video/trace paths, performance samples, limitations and reviewer. Never include secrets or private unrelated data. Save fixtures are synthetic or explicitly authorized copies.

No acceptance test in this document has been run for this planning artifact. “Test specified” is not “test passed.” CI success at an older commit is not proof the latest UI journey works.

### 32.4 Release failure policy

P0/P1 defects on the promoted slice block promotion. Critical P2 readability/state/interaction issues also block if they invalidate the intended experience. A feature can be hidden/deferred through an approved scope decision, but not declared complete while its entry point still opens a broken view. Keep regression cases for each fixed observation and each static risk made reachable by new work.

## 33. Sequenced milestones from reliable slice to full vision

These are **PROPOSED milestones**, not completed work. They are ordered by dependency and player impact, not calendar guesses. Estimate effort only after the first diagnostic baseline and a known team/budget.

### M0. Reproducible baseline and decision preparation

**Outcome** A reproducible baseline with isolated save records.

- Engineering/QA: record HEAD, lockfile/toolchain, route graph, seed, scene state, input context, asset errors and fixture data. Capture current failures with actual input and pre-navigation error listeners.
- Design: settle the first slice route, which first-settlement experience is intended, survival/pause policy and player identity requirements. Log geography/story conflicts without rewriting canon.
- Art/audio: assemble a compact style/scale reference using existing approved material; inventory provenance and missing hero/NPC states.
- Produce a baseline dashboard: observation/risk, reproduction status, acceptance IDs, owner and dependency. Keep existing saves isolated.
- **Exit:** baseline includes O01–O11, a complete transition/save matrix and first artifact captures; known script risks have reproducible fixtures or are explicitly untested. No award-quality claim yet.
- **Cannot skip:** snapshot/slot and viewport identification. Without them later improvements are not comparable.

### M1. State, saving, inputs and modal reliability

**Outcome:** New Game, Continue, pause, dialogue and scene transitions share a trustworthy session.

- Refactor durable ownership and typed transition reasons; audit settlement, dungeon, boss, death, interior and main-menu returns.
- Correct selected-slot routing and truthful save feedback; stage/validate loads and retain recovery state.
- Define one input/modal context; fix pause hit testing after measuring it; caller-aware dialogue resume.
- Establish command/transaction boundary and output ownership before expanding production systems.
- Begin low-clutter Haven/player readability work in parallel so test routes remain usable.
- **Dependencies:** M0 and creator decisions about disruptive save/schema changes.
- **Exit:** ARCH-01/02/03, SAVE-01/02/03/05, UI-01/02 on slice paths; O03/O06 resolved with evidence; zero P0/P1 on those paths. Transition repeats show no accumulating listeners/entities.

### M2. Visible, understandable home and world interactions

**Outcome:** the current game begins to communicate its intended identity clearly.

- Settle and prototype settlement view option; replace green resident squares and offscreen row with purposeful residents/empty-state guidance.
- Unify portrait/choice/shop conversation flow. Make dailies subordinate to active panels. Replace primary map schematic with terrain/landmark navigation; investigate right strip.
- Approve hero scale/silhouette, walk/idle mapping, foot anchors and wall/roof occlusion fixtures. Reduce scatter and label noise along the slice.
- Separate discovery from loading; move dailies to stable day generation.
- **Dependencies:** M1 ownership/input, asset/coordinate decisions.
- **Exit:** NPC-01, UI-03, EXP-01/02, ART-01/02, ANIM-01; O01/O02/O04/O05/O07/O09/O10 have acceptance evidence. O08 is classified with spatial/debug evidence rather than guessed.

### M3. Reliable preparation–expedition–return vertical slice

**Outcome:** a short loop already feels like EDILAS and survives a complete stop/resume.

- Integrate one crop/gathering chain, one food buff, a functional home improvement, three residents, one shop/quest, a wilderness landmark and short mine route.
- Demonstrate real hit/damage/loot and a representative fair encounter; no debug teleport or damage injection used as player-path proof.
- Implement/verify crafting atomicity, queued output buffer, full/partial capacity and station authority. Attach conservation tests and durable job fixtures.
- Add purposeful lighting/music transitions, impact feedback and an understandable route home.
- **Dependencies:** M1/M2, approved slice assets, combat and production transactions.
- **Exit:** SLICE-01/02, COMBAT-01/02, FOOD-01, GATHER-01, BUILD-01/03 and CRAFT-01 through CRAFT-15 as applicable to promoted systems; save/Continue completed by unfamiliar testers. Performance baseline reported. If it is not enjoyable, iterate this loop before adding biomes.

### M4. Chapter 1 complete and content pipeline proven

**Outcome:** the opening narrative, relationships, preparation and first major boss work as one authored experience.

- Resolve Old Mines opening/deeper-strata design and Mark unlock chart.
- Author grandmother clues, ritual material locations, missing-material feedback, seal ceremony, Harvest Horror and meaningful aftermath.
- Introduce a compact set of distinct weapons/enemies; polish boss telegraphs, retry, reward and new-route unlock.
- Establish schemas, validators, authored encounter templates, asset manifests and content status ledger. Move hard-coded duplicate recipes/dialogue into validated definitions where justified.
- **Dependencies:** M3 and canon decisions Q02/Q03.
- **Exit:** complete Chapter 1 from fresh start in normal and assisted/story difficulty, with skip/reload and full-inventory reward cases; BOSS-01/02 and STORY-03; promoted content references/assets validated; no false completion claims.

### M5. Home, settlement, relationships and economy depth

**Outcome:** the refuge is worth returning to beyond the first hour.

- Expand building kits, Hearth, housing, station buffers and blueprints; establish a real staffed settlement loop and tavern menu/stock/payment flow.
- Give slice residents schedules, personal quests, friendship events and story reactions. Prototype romance/companion behavior without making it mandatory.
- Introduce trade/city buffs and supply/demand only after static economy and ledger reconcile. Add bounded raids and recovery.
- Curate production chains; avoid adding recipes/items faster than they can be tested and presented.
- **Dependencies:** M4 production tooling, saves and local ownership.
- **Exit:** SETTLE-01/02/03, ECON-01/02, NPC-02, COMP-01, AUTO-01/02, FARM-01/02. An in-game week of varied home/expedition play remains coherent through reload and seasonal transition fixtures.

### M6. Expand through Rotwood, Ashlands and Drowned Depths

**Outcome:** each new region changes play, preparation, relationships and understanding of the world.

- Deliver one complete regional slice at a time: distinct art/sound/hazard/resource/enemy/dungeon/boss/city/quest chain and home consequence.
- Introduce purification, heat preparation, forward base, betrayal, submerged exploration, factions and the first meaningful rifts at settled narrative milestones.
- Validate alternate faction/betrayal routes, required resource access and companion consequences. Preserve the quality of Haven as scope grows.
- **Dependencies:** M4/M5 and geography/unlock resolution Q01/Q17.
- **Exit:** WORLD/DUN/SURV gates per region; chapter route and reward matrices; region-specific performance and accessibility capture. No region is accepted solely because a biome data row exists.

### M7. Complete main campaign and ending continuity

**Outcome:** Bone Wastes, Void and EDILAS deliver the mystery and emotional payoff.

- Build memory/time mechanics, Wanderer reveal, High Seer/Architect truth, Shadow World, Awakening and Sovereign deal.
- Deliver The Source as an authored finale with tested checkpoints, supply recovery, accessibility and narrative/visual coherence.
- Implement all three endings with distinct consequences and a clear post-game/NG+ policy. Complete journals, ballad, research and significant resident reactions.
- **Dependencies:** prior chapter gates, Q15 ending contract, advanced combat and stable saves.
- **Exit:** STORY-01/02/03 across branches; all mandatory routes tested from real progression and seeded checkpoints; no unreachable ending or unclaimed unique reward. Actual campaign completion evidence required.

### M8. Replayability and advanced build/community systems

**Outcome:** sustained play has variety and personal goals after the campaign.

- Expand rift room/modifier pools, Titans/Monarch rematches, factions, festivals, legendary contracts, Board/Pacts and selected advanced systems.
- Deliver three authored NG+ cycles only as their narrative/content becomes validated; subsequent scaling must remain finite, bounded and honestly described.
- Test economy inflation, build diversity, world mutation/save compatibility and meaningful choice variation over longer sessions.
- **Dependencies:** ending continuity and production tooling capable of curating content.
- **Exit:** END-01/02/03, supported maximum tier/cycle performance and balance tests, retention through player desire to continue rather than forced penalties. Unproduced dream/multiverse/secret content remains clearly deferred.

### M9. Release-quality production and external evaluation

**Outcome:** the promoted scope meets a consistently high standard on supported platforms.

- Finish approved art/animation/audio kits and provenance; optimize measured bottlenecks, localize supported languages, complete accessibility and recovery flows.
- Review every visible entry point. Remove/disable unfinished features through an explicit scope decision rather than exposing empty screens.
- Run independent usability, combat, narrative, accessibility, economy and long-session testing. Use like-for-like competitive experience studies where appropriate, with actual evidence and attribution.
- Confirm release licensing, supported hardware, installer/update/backup behavior if packaged, dependency risks, credits and storefront claims.
- **Exit:** no P0/P1; accepted residual issues documented; performance/save/asset/accessibility gates met on supported matrix; an external test group can complete the campaign and slice without coaching.

### 33.1 Critical path and safe parallel tracks

**Critical path:** observation reproduction → durable session/save + input → readable world/UI → combat/production proof → short slice → Chapter 1 → content tooling/home depth → regional campaign → endings → replayability → release evaluation.

```mermaid
flowchart LR
    A[M0 Baseline] --> B[M1 State and input]
    B --> C[M2 Readability and interactions]
    C --> D[M3 Complete short loop]
    D --> K{Slice compelling and reliable?}
    K -->|No| C
    K -->|Yes| E[M4 Chapter 1 and content tools]
    E --> F[M5 Home and economy depth]
    F --> G[M6 Regions 2 to 4]
    G --> H[M7 Campaign and endings]
    H --> I[M8 Replayability]
    I --> J[M9 Release evaluation]
```

The loop is intentional: a weak slice returns to focused iteration rather than triggering automatic content expansion or a full rewrite. The primary sequential arrows express dependencies; they do not claim equal effort or calendar duration.

Art direction, narrative canon, asset provenance and audio palette can progress beside foundation engineering once they use agreed coordinates, IDs and budgets. Do not let parallel output invent incompatible APIs or overwrite another owner's work. For future team work assign file/module ownership and integrate through stable contracts.

### 33.2 What to defer, without losing the vision

Do not discard the full vision; keep deferred content with dependency and revisit gate. Good deferral candidates: hundreds of near-identical items, all 18 weapons at slice stage, every romance, the full 280-node Board, hundreds of rift tiers, 120 mine floors, multiplayer/cloud accounts, public leaderboards, voice acting, mobile/touch parity, console ports and mod tooling. The criterion is production evidence and player value, not whether a generator can fill a data file.

## 34. Work-package backlog, quality scorecard and production control

### 34.1 First implementation work packages

Development proposals and acceptance criteria follow.

| Package | Concrete change boundary | Source focus | Evidence of done |
|---|---|---|---|
| WP01 | Read-only reproduction harness/fixtures and state snapshot comparisons | Playwright helpers, debug API, transition routes | Baseline O03/O06 and viewport/state data with no real-save writes. |
| WP02 | Durable session bootstrap and explicit entry reasons | Overworld, transitions, settlement, dungeon, boss, ECS | ARCH-01/02 and SAVE-02 across route table. |
| WP03 | Selected-slot save service, truthful result, validation/recovery | SaveManager, SaveController, PauseMenu | SAVE-01/03/04/05/08; last-good bytes retained on failure. |
| WP04 | Input/modal stack and pause screen-space hit testing | UIScene, PauseMenu, UIBase, DialogueScene | UI-01/02 at camera origin and nonzero offsets; keyboard/controller focus. |
| WP05 | Single conversation/choice/shop renderer | NPCDialogueController, DialogueUI/Scene, ShopUI | NPC-01, no duplicate greeting, contained layout and transactions. |
| WP06 | Settlement entry/view and return coherence | SettlementScene/Manager, resident bindings | O01/O02/O03 acceptance, purposeful first-visit state and reachable controls. |
| WP07 | Hero visibility, density, scale and occlusion fixture | Player, ChunkManager, asset configs, lighting | ART-01/02, ANIM-01 and O08 classification with exact route. |
| WP08 | Map geography/layout and HUD suppression | MapUI, UIBase, DailyQuestHUD, resize logic | EXP-03/UI-03, dark strip isolated and resolved if reproduced. |
| WP09 | Discovery and day-event semantics | ChunkManager, EventWiring, Skill/Time/System managers | EXP-01/02, QUEST-03, no camera XP or day reroll. |
| WP10 | Transactional craft command and durable queued outputs | CraftingManager, InventoryManager, station/UI adapters | CRAFT-01–15 with caller-specific station tests and persistence. |
| WP11 | First fair enemy/boss and trustworthy loot | Player, ECS combat, DamageEventProcessor, arena | COMBAT-01/02/BOSS-02, video plus state and reward proof. |
| WP12 | End-to-end preparation/home loop | food, Hearth, farming, building, NPC, audio | SLICE-01/02; five unfamiliar tester notes and actual stop/Continue. |

WP02–WP04 require coordinated contracts, not necessarily a gigantic merged change. WP07 can prototype against a stable fixture while persistence work proceeds. WP10 begins with characterization tests; do not knowingly preserve output loss as the desired behavior. Each package needs rollback and compatibility notes before touching data.

### 34.2 Quality scorecard

Score the actual playable milestone, not the repository. Use 1–5 anchored ratings with evidence: 1 unusable/incoherent, 2 works with serious friction, 3 competent, 4 strong and distinctive, 5 exceptional relative to named reviewed comparators. Ratings are assessments, not objective award predictions.

| Dimension | Questions and evidence |
|---|---|
| Reliability/trust | Can players stop/resume? Do transactions and transitions preserve their work? Any P0/P1? |
| Control/feel | Input latency, consistent action mapping, fair hitboxes, grounded animation, readable feedback. |
| Visual identity/readability | Player/target recognition, coherent silhouettes/materials/palette, purposeful composition, UI scale. |
| Home/community | Visible authorship, meaningful residents, satisfying preparation and return, non-grindy routines. |
| Exploration/world | Memorable landmarks, navigation, interesting risk/reward, biome identity and meaningful discovery. |
| Combat/mastery | Learnable tells, viable weapon/build choices, fair challenge, satisfying boss arcs. |
| Story/emotion | Personal stakes, coherent mystery, character voice, choice consequences and payoff. |
| Systems/economy | Useful connections, understandable tradeoffs, conservation, viable play paths, no silent output loss. |
| Audio/atmosphere | Mix clarity, memorable motifs, contextual transitions, feedback and accessibility. |
| Replayability | Meaningful variation, earned new stories/builds/goals, bounded supported extremes. |
| Accessibility/usability | Larger text, focus, controls, reduced effects, explanations, tested alternate routes. |
| Performance | Named hardware/build, frame distributions, load times, memory plateau and graceful failure. |

**Promotion rule:** reliability, control and essential readability cannot be averaged away by strong art or a large content count. A scorecard must list build, reviewer, evidence and known limitations. Schedule iteration on the weakest player-critical dimension.

### 34.3 Budget, staffing and production questions

No budget, delivery date, team size or target device specification was provided. A future production plan should estimate in work packages after M0, using actual throughput and integration costs. Identify design, gameplay engineering, UI engineering, technical art, character/environment art, animation, narrative, audio, QA/accessibility and production responsibilities.

Track effort by approved assets/encounters/journeys and rework rate. Establish a change budget per milestone. A proposed feature must state pillar value, owning system, content cost, testing/migration cost and what it delays. Cost/quality tradeoffs belong in the decision log, not hidden in implementation.

## 35. Open decisions and proposed next choices

These options were recorded before the Godot edition. See the [design history](HISTORY.md) for the original tradeoffs.

| Decision | Options | Recommended evaluation/default, still PROPOSED | Decide by |
|---|---|---|---|
| Audience/platform/input | Browser-first; desktop-first; later additional platforms | Browser development plus offline-capable single-player desktop ambition; prove target Mac first. | M0 |
| Supported hardware/window | Specific minimum Mac/OS/browser/DPR vs broad aspiration | Name one baseline and one stress tier; benchmark before promising parity. | M0 |
| Settlement presentation | Strategic grid; explorable world; hybrid | Compare hybrid overlay with existing grid using the same residents/tasks. | M1/M2 |
| UI technology | Phaser-native; DOM; bounded hybrid | Prototype one text-heavy panel, compare focus/reflow/render/input cost. | M1 |
| Whole-game rewrite | Stabilize; selective replace; new shell; full rewrite | Selective refactor/replace until evidence warrants escalation. | After M3 evidence |
| Tile/art scale | 32×16 logic with higher-res assets; 64×32 logic; adaptive camera | Preserve logical coordinate contract first; test hero/readability/coverage before art production. | M0/M2 |
| Geography/cosmology | Metaphysical origin; changed topology; folded world | Resolve Q01 with a route/lore diagram and explicit creator choice. | Before M6 |
| Mine scope | Five-floor opening plus deep mine; single long mine; renamed separate dungeon | Prototype five-floor authored opening with deeper unlocks; preserve legacy IDs through migration. | M4 |
| Mark feature gates | Strict narrative UI locks; practical early UI + later powers | Basic usability available early; story unlocks meaningful supernatural features. | M0/M4 |
| Survival pressure | Buff-led; hunger-led; configurable hybrid | Buff-led Normal/Story with clear, bounded exposure; evaluate harder settings separately. | M0 |
| Daily penalties | Mandatory Shadow Trial; optional challenge; difficulty-specific | Keep fiction but avoid compulsory retention punishment; require explicit explanation/opt-in policy. | Before M4 progression |
| Affinity permanence | Permanent; rare reset; provisional diagnosis | User-readable diagnosis and regret test before permanence; no startup-XP bias. | M5 |
| Building freedom | Anywhere; claims; camps plus durable claims | Compare expressive field camps with limited durable settlement claims. | M2/M5 |
| Queued overflow | Persistent buffer; reserved space; durable drop | Persistent station buffer, with explicit partial claim and save semantics. | M1/M3 |
| Post-ending continuity | Pre-choice branch; new protagonist; metaphysical return; altered persistent world | Write one honest rule per ending; recoverable pre-NG+ branch. | Before M7 |
| Combat difficulty | Story/Normal/Hard/custom; fixed challenge | Adjustable assistance with fair core timings; Pacts remain voluntary. | M3 |
| Romance/identity/rating | Candidate roster, player creation, boundaries, content rating | Preserve friendship parity; creator direction before sensitive/expensive authored content. | M4/M5 |
| Online/live-service features | None; optional later; central infrastructure | No requirement inferred from Whiteout influence or leaderboards mentioned in old docs. | After core product proof |
| Art production | Curated packs; original commission; mixed pipeline | One approved art direction and rights register; mix only if cohesive. | M0/M2 |
| Voice acting | None; selective; full | Text/performance/audio fundamentals first; budget decision later. | M5+ |
| Localization/screen-reader | Initial languages and semantic scope | English + pseudolocalization first; scope assistive tech explicitly and test it. | M0/M5 |

Record each design choice with its alternatives, consequences and affected saves, assets and tests.

## Appendix C. Design coverage and supplemental systems

### C.1 Design-bible coverage map

| Source | Required territory preserved in this plan | Design/implementation and acceptance coverage |
|---|---|---|
| D01 | Original ambition, pilgrimage, creative construction, community, hybrid presentation, emotional goals | §§1–3,6,26,33–35; SLICE/ART/STORY gates. |
| D02 | Building freedom, functional blocks, comfort, food, boss gates, world evolution | §§7,10–12,18–21; BUILD/FOOD/SURV/BOSS. |
| D03 | Rarity, rifts, itemization, weapon identity, ranks/Mark, Imprints and reward presentation | §§11–12,15,23–24, C.2; COMBAT/PROG/END. |
| D04 | Seasonal relationships, restoration, artisan chains, tavern staff/atmosphere, anime mystery/power arcs | §§13–14,17–19,21–24; NPC/ECON/FARM/STORY. |
| D05 | Cosmology, characters, all seven chapters, antagonists, artifacts and endings | §§2,7,12–14,24,35; STORY/BOSS/END. |
| D06 | Minute/session/campaign loops, authored NG+ cycles, rifts, festivals, factions and hidden content | §§6–9,21,24,33; SLICE/WORLD/END. |
| D07 | Isometric/top-down/side-scroll coherence, sprite states, depth, visual layering, UI art | §§5,9,25–29,31; ART/ANIM/UI/ASSET. |
| D08 | Placement/height/support/durability, stations, automation, Hearth, blueprints and NPC attraction | §§18–22; CRAFT/AUTO/BUILD/SETTLE. |
| D09 | Four combat contexts, weapon categories/mastery, positioning, status/weaknesses, duels | §§11–12,15,27,C.2; COMBAT/BOSS/PROG. |
| D10 | Diegetic UI, unlock progression, stats, dailies, store/coins, notifications and Shadow Trial | §§10,14–15,23,25,C.2; SURV/QUEST/PROG/UI. |
| D11 | Friendship/gifts/events, schedules, romance/marriage, housing/pylons and companions | §§21–22,C.3; NPC/COMP/SETTLE. |
| D12 | Station tiers/recipe discovery, quality, production chains, food slots/seasoning and enchantment | §§16–19,23,C.2; CRAFT/FOOD/BREW/ECON. |
| D13 | Settlement stages/services/production, tavern customers/staff, raids, taxes and passive economy | §§19–23; SETTLE/ECON/AUTO. |
| D14 | Seven biomes, twelve-city/dungeon targets, geography, hazards, corruption and world events | §§2,7–10,13,21,24; WORLD/DUN/SURV/END. |
| D15 | Enemy taxonomy/behavior/elites, gate bosses and five Titans | §§11–12,24; COMBAT/BOSS/END. |
| D16 | Nine skills/careers, weapon mastery, city levels/buffs, trade/currencies/loot | §§15,23–24,C.2; PROG/ECON/END. |
| D17 | Music/SFX/ambience, HUD and every menu role, map and accessibility | §§25–29; UI/ACCESS/LOC/AUDIO/ASSET. |
| D18 | Stack/domain/scene design, registry communication, snapshots/save triggers and performance | §§4–5,30–32; ARCH/DATA/SAVE/PERF. |
| D19 | Historical phase/status claims and development priorities | §§2,4,33; retained as DOC-CLAIM, superseded by actual evidence for completion. |
| D20 | Twelve journals, Ancient Spirit, seal ritual, three epilogues, whispers, naming and NPC story reactions | §§13–14,22,24,C.3; STORY/QUEST/NPC/END. |
| D21 | Seven-constellation Resolve Board, ten Pacts, six affinities and combat-style distinction | §§15,24,C.2; PROG/END. |
| D22 | Prior naming/lore reconciliation and archived content claims | §§2,12–13; refresh against sources and route tests, do not inherit blanket “all resolved.” |

This coverage map preserves full-scope ambition without claiming that each historical count is a sensible shipping minimum. Counts become curated content budgets after the relevant core loop proves valuable.

### C.2 Combat, itemization and progression catalogs

**VISION, not implemented certification:** the eighteen documented weapon categories are swords, axes, daggers, spears, hammers, bows, crossbows, staves, wands, shields, throwing weapons, whips, claws, scythes, guns, fists, totems and dual wield. [D09] Each needs a distinguishing behavior, teachable tradeoff, mastery payoff and compatible art/audio in every supported perspective. Examples: spear spacing vs dagger commitment; shield defense vs dual-wield mobility; heavy stagger vs ranged preparation. Exact frame/cost tuning is proposed through encounter testing, not copied automatically from inspiration games.

For each promoted weapon category create a data sheet: allowed equipment slots/ammo, reach/aim, input buffer, startup/active/recovery/cancel frames, cost, damage/stagger/status, movement constraints, parry/block interaction, upgrades/mastery, animations, audio/VFX, drop/craft sources and accessibility. **Acceptance ITEM-01:** table-driven fixtures cover one representative of each shipped type, no false hit outside its actual reach, and a mastery unlock changes documented behavior. Don't count variants with renamed damage values as distinct playstyles.

Rarity and quality are separate axes. Rarity uses Common/Uncommon/Rare/Epic/Legendary/Mythic in the bible; quality uses Normal/Silver/Gold/Iridium/Mythic. The code's InventorySlot comment calls quality tier 4 **Prismatic**. That is **additional unresolved terminology Q20**, not permission to change saves. Use stable tier IDs and choose presentation labels explicitly. Affixes, enchantments, tempering, refinement and legendary effects should have one stacking/identity model. Unique effects require bespoke tests, not just a named string. [D03] [D12] `src/systems/InventoryManager.ts`

**Tasks:** validate item schema/type/category/stack policy, metadata identity, recipe/source availability, rarity/quality presentation, drops and prices. Distinguish consumable, material, quest item and equipment instance; merging two same-ID items must respect quality/affixes/durability. Test small stack limits and metadata on every transfer. **Dependencies:** inventory transactions, data validation, combat and crafting. **Quality target:** no valuable metadata lost in sorting/stacking/crafting/selling/saving. **Acceptance ITEM-02:** transfer/split/merge/sort/equip/sell/buyback/save fixtures preserve full instance identity, enforce max stack and protect critical quest items.

Core attributes documented are STR, AGI, VIT, INT, PER and RES, with rank E→S, nine activity skills and twenty-level weapon mastery. A further **arithmetic ambiguity Q21** exists in doc 10: three stat points per level, starting base 30 and level cap 50 are described as 150 additional/180 total, while a level-1 start has only 49 increments unless an initial grant is intended. Set the exact starting/grant model and test boundaries before using totals in balance. [D10] [D16]

The ten documented Pacts are Frailty, Fury, Darkness, Famine, Void, Silence, Blood, Time, Iron and Architect. Their numerical effects/rewards in doc 21 are design inputs, not approved balance. Darkened/no-HUD modes must retain accessible alternatives; equipment destruction must protect unique/story items or provide recovery; fast time must not contradict farming or pause policy. **Acceptance PROG-04:** enumerate legal Pact combinations/levels and reject incompatible or nonfinite combinations; rewards match displayed rules; deactivation restores only the affected state without duplicating healing/resources. [D21]

Board constellations reflect Haven's Hearth, Rotwood's Renewal, Ashlands' Forge, Drowned Current, Bone Wastes' Memory, Void's Edge and EDILAS' Light. Six affinities are Striker, Warden, Weaver, Stalker, Channeler and Anomaly. Careers remain a separate specialization axis (Farmer, Miner, Warrior, Scholar, Merchant, Alchemist, Architect, Shadow Walker, Beast Master). Too many simultaneously exposed axes can hurt comprehension; evaluate staged introduction and consolidate redundant effects without silently removing the documented fantasy.

### C.3 Supplemental existing-system contracts

These proposals describe design goals and tests for additional systems.

| System/source focus | Intended experience and concrete work | Dependencies and quality target | Discriminating acceptance test |
|---|---|---|---|
| Boons (`src/systems/BoonManager.ts`) | Temporary expedition choices create a run identity. Verify one-of-three offer, eligibility, stacking and end-of-run reset; avoid duplicating permanent Board bonuses. | Run ownership, RNG, combat stats, save. Offer clearly states temporary scope. | ADV-01: accept once, save mid-run, reload and end/abandon; no duplicated boon, wrong retention or replayed reward. |
| Omens (`OmenSlotManager.ts`) | Capacity-limited passive choices with explicit overcharge risk. Implement capacity UI, equip/remove validation and clearly explained damage penalty. | Item identity, progression, stat order, accessibility. No silent overcapacity. | ADV-02: equip at/beyond capacity, change capacity, die/transition/load; exact penalty and no free extra slots. |
| Weapon Echo (`WeaponEchoManager.ts`) | Skilled action sequences build a readable burst opportunity. Verify rolling kill tags, charge decay, activation and damage; decide whether this overlaps mastery/Imprints. | Combat events, clock, input, save. A player can explain how charge was earned. | ADV-03: replay a known sequence, pause/resume/weapon switch/reload; no double counting or free phantom hits. |
| Quirks (`QuirkManager.ts`) | Behavior creates character texture; crystallization is an informed commitment. Explain acquisition, positive/negative caps, decay, removal and Memstone cost. | Behavior events, progression, crafting, companion morale, clock. Avoid surprise permanent punishment. | ADV-04: duplicate behavior event, cap overflow, decay, crystallize/cancel/load; exact cost, capped entries and no accidental permanence. |
| Scar Reading (`ScarReadingManager.ts`, `scarMemories.ts`) | Find memories in the world rather than only menus. Use spatial prompts, spoiler/eligibility gates and journal record; preserve distinct narrative purpose. | Location/interaction, story, journal, accessibility. Clear without visual flashes. | ADV-05: read from world, re-read/reload/visit different corpse; once-only reward, correct lore and no soft lock. |
| Enemy weaknesses (`EnemyWeaknessManager.ts`) | Learn and exploit traits through observation/journal. Show discovered evidence without requiring random hidden guessing. | Combat/element model, bestiary, localization. UI and damage agree. | ADV-06: known/unknown weakness, immunity, status stacking, reload; correct multiplier, discovery once, no misleading tooltip. |
| Ability/Imprint managers | Boss victories open new expressions of power. Validate extraction conditions, chance/guarantee, costs, slots, upgrades and failed extraction recovery. | Boss events, rank/story gates, stats, item ownership. No paid cost without explicit outcome. | ADV-07: full slots/inventory, failed extraction, duplicate boss death and reload; correct ownership and no repeat ability grant. |
| Shortcuts/FastTravel/WardStone | The world becomes familiar and interconnected. Far-side unlocks, costs and safe destinations complement surveyed routes. | World coordinates, gates, discovery, companions, saves. No accidental chapter bypass or wall spawn. | ADV-08: unlock/pay once, travel with companion and pending combat, reload/unload; destination valid and unlock persists. |
| Resource cycles (`ResourceCycleManager.ts`) | Gathering routes change as regions recover, without arbitrary exhaustion. Verify region coordinates, depletion, regeneration and map feedback. | World generation, clock, gather events, save deltas. No camera-driven respawn. | ADV-09: deplete known region, unload/reload, advance days, negative coordinates and scene pause; one correct regrowth application. |
| Bounty contracts (`BountyContractManager.ts`) | Optional mid-expedition risk/reward with clear consequences. Explain conditions and protected items; evaluate whether random-item loss serves the game. | Combat/run scope, loot escrow, clock, saves. Explicit consent and recoverable failure. | ADV-10: success/fail/abandon/save/reload at boundary; once-only payout/penalty, no deletion of protected quest item, one active contract. |
| Supply/demand/city buffs | Local economies reward preparation and trade. Explain price/buff sources, caps, duration and city ownership. | ECON, clock, faction/city state, stat ordering. No reload reroll arbitrage. | ADV-11: repeated price queries are stable, a real supply transaction updates once; city upgrade choice and loaded buffs match receipt. |
| Mail, bundles and restoration | Deliver personal rewards and visible community change. Claim transactions, capacity/overflow, completed-state flags and accessible collection. | Quests, inventory, world presentation, calendar/save. No lost reward or duplicate claim. | ADV-12: claim with full bags, partial output, repeated click, reload and return; held reward preserved and restored world state consistent. |
| Festivals/calendar | Shared rituals make seasons memorable. Show time/location, participation, optionality and missed-event repeat/recovery. | Calendar, NPC schedules, UI, economy. No mandatory permanent missed chapter. | ADV-13: join/leave/skip/load at event start/end and cross-season; correct actors/rewards, no stranded schedules. |
| Whispers, ballad, research, story reactions | The world remembers events and slowly exposes mystery. Prioritize one message/scene and record milestone delivery; avoid competing whisper systems. | Story flags, dialogue/audio, journal, saved event IDs. No repeated spoiler or inaccessible text. | ADV-14: trigger several milestones together, interrupt/reload, revisit NPCs; appropriate order and once-only reward/delivery semantics. |
| Resolve/sanity | Danger affects mental fortitude while rest/community restore it. Separate name from Board/RES; clearly explain affliction and recovery. | SURV, lighting, story, accessibility, clock. Distortion never hides critical input/tells. | ADV-15: low/zero/max resolve, affliction/virtue, reduced effects, rest and reload; bounded stats and available recovery. |
| Interior and platform services | Spaces and optional packaging integrate without creating a second game. Route entry/exit, suspend/resume and platform-specific save/achievement adapters. | Session/save/input, supported platform decisions. No assumed online account required. | ADV-16: missing platform API, offline boot and mode return degrade gracefully; no duplicate achievement or inaccessible saved location. |

A release-facing entry point for any of these modules must remain disabled/deferred or clearly scoped until its corresponding route is tested. Do not expose a debug feature as a finished gameplay system.

### C.4 Review checklist

- Does this milestone make the expedition/home loop stronger in actual play?
- Did any code change silently settle a contradiction or alter a persistent ID?
- Are newly created items owned somewhere durable, including overflow and callbacks?
- Are camera, render, animation and UI work unable to grant gameplay progress?
- Are the player's physical location, collision footprint and rendered layer independently verifiable?
- Are art/audio references original or properly sourced, coherent and approved?
- Can the player read, navigate, pause and quit with confidence at larger text sizes?
- Are state, content, performance and emotional-quality claims tied to actual evidence?
- Are optional systems staged rather than dumped onto a new player's screen?
- Is any rebuild proposal supported by a fair comparison and explicit decision?
