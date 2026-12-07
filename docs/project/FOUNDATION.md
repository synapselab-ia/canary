# Project foundation

Status: Phase 0; development and local testing only.

## Upstream baselines

| Component | Repository | Base | Commit |
|---|---|---|---|
| Server | synapselab-ia/canary | v3.6.1 (15.11) | fe0f932c380583871ce640a32628d397d3fa02ff |
| Client | synapselab-ia/otclient | 4.2 | 4955a3fa22d5f5456ec6c658187fd2901545b750 |
| Map editor | synapselab-ia/ots-creator | snapshot 2026-12-04 | f82e3ebd789b46665c451752fadb61e75f8a7639 |

All project work uses `development` or task branches derived from it. Preserve upstream default branches. These baselines are candidates until a successful local login and map round-trip test.

## Phase 0 acceptance criteria

- Install Git and Docker; verify Docker engine.
- Start a local-only reference server and database; verify the actual runtime protocol and image version. Upstream quickstart defaults to rolling images; do not assume they match the pinned source.
- Connect OTClient using matching, lawfully obtained assets; verify character login, movement, combat and persistence after restart.
- Test custom datapack separately from the reference global map; validate editor export and server import.
- Record repeatable run/build/test steps before implementing gameplay.

## Working rules

- Prefer GPT-assisted repository edits, small reversible commits and explicit tests. Codex is optional when local execution or broader code automation is materially useful; explain why before adopting it.
- Prefer Lua extensions before modifying the C++ engine. Server is authoritative for gameplay and persistence.
- Never commit credentials or proprietary assets without permission. Forks are public; treat all committed content as public.
- Do not expose development ports to the public internet. Do not delete database volumes without an explicit backup and approval.

## Original-world mandate (operator decision, 2026-12-05)

All playable geography, cities, dungeons, lore and visual direction must be original. The global Tibia map and Dungeon 001 are retired from project development. Do not import or adapt their layouts. Keep the separate recreational reference server and upstream code/history intact. Use a dedicated original datapack, database and map workspace; do not start the retired development stack. Existing core mechanics and temporary client assets are technical dependencies only, not approved final creative content. Establish asset provenance, licenses and replacement plans before distribution. Next phase: art direction before new playable geography.

## Compatible asset strategy (operator clarification, 2026-12-05)

Original world design does not require recreating every graphical component. Study the existing 1511 asset library, preserve its spatial and visual grammar, curate compatible existing assets for local prototyping, and create new assets only to meet identified needs. Reuse in a distributed product requires verified rights; original or licensed alternatives are required otherwise. No proprietary asset commits. Keep existing IDs and behavior stable, use isolated asset copies for tests, and validate actual sprite families, scale, anchors, flags and composition before producing new art. No mandatory global resolution increase or engine rewrite.

## MVP-first development priority (operator direction, 2026-12-05)

This supersedes the earlier sequencing requirement to approve definitive artistic direction before building playable original geography. Prioritize a functional original MMORPG MVP over cosmetic polish. Preserve the existing Render Lab for later experiments; do not prioritize shaders, cast shadows, bloom, sprite enhancement or UI redesign now. Use compatible temporary local assets, maintain native grid/projection and rights constraints. Only advance graphical work early if necessary for gameplay, accessibility/readability or a costly architectural dependency. First define core gameplay loop, intended differentiation, MVP scope and acceptance criteria; audit reusable Canary systems before rebuilding them. Then implement a small original playable region and end-to-end progression, combat, loot, NPCs, quests, economy and persistence as appropriate to approved scope. Avoid scope creep; exact features and gameplay design remain subject to operator approval. Preserve recreational OT, archived development resources and isolated Render Lab; provision original MVP runtime separately when needed. No definitive geography copying or proprietary asset commits.

## City-first MVP workspace (operator direction)

Build a complete initial city layout before implementing the core gameplay loop, using provisional native assets and existing editor automation. Operator explicitly requests replacing the disposable Render Lab 002 map and adding a fast administrator. Reuse the isolated mmorpg-render runtime for early MVP development rather than duplicating infrastructure now; archive the old map outside the active world before replacement, preserve DB and normal test account, update spawn coordinates safely. No global geography or retired Dungeon 001. City name and spatial layout provisional until approved. Keep admin account isolated and separate from normal-player gameplay tests; use native GOD group speed and privileges, no global speed change. Buildings are intended service locations, not functioning services until gameplay implementation. Preserve independent recreational OT.

## Native mapping quality gate (operator correction)

Reject direct OTBM construction for artistic composition: the operator observed malformed borders, disconnected carpet and wall joins in River Crossing III. Use native OTS Creator brushes through MCP for ground transitions, connected walls, doors, carpets, tables, doodad composites and roof borders. Direct binary edits remain acceptable for narrowly scoped verified compatibility metadata fixes. Validate real sprite previews and native path checks on a small representative architectural block before expanding to city scale. Do not equate structural validity with visual quality or approve work sight unseen.

## AI-assisted mapping on hold (operator decision, 2026-12-05)

Suspend the AI-assisted artistic mapping workstream indefinitely. This supersedes the city-first sequencing requirement as a blocker for further MVP work. Preserve the active MVP City 001, the isolated original-world runtime, the recreational OT, and all existing mapping experiments without deployment or deletion. Do not run the native architecture pilot, generate another city, or revise rejected maps unless the operator explicitly reopens this workstream. When reopened, the native mapping quality gate above remains mandatory: validate actual representative material families, joins, roofs, furniture and paths before expanding; no direct OTBM artistic composition. The pilot remains unvalidated. Other MVP work may proceed independently after operator chooses the next priority; no new gameplay design or scope is approved by this decision.

## Character identity and specialization (operator direction, 2026-12-06)

Avoid a rigid class-centric design. Explore playable races as a character identity axis and prioritize player-directed specialization, allowing both focused and broadly distributed builds. A race should not automatically impose a combat role (proposed safeguard, pending approval). Specific races, racial bonuses, attribute model, proficiency progression, skill trees, point budgets, respec rules and tradeoffs are not yet approved. Do not treat example fantasy races or conceptual builds as final lore or implementation requirements. Audit native vocation and protocol dependencies before replacing class mechanics; prefer a reversible compatibility layer over an engine rewrite. AI-assisted mapping remains on hold.

## Multidimensional skill progression (operator direction, 2026-12-06)

Use a hybrid progression model: each individual spell or combat technique has its own proficiency; related techniques share broader discipline mastery; outcomes also depend on relevant character stats and their interactions. Example explicitly given by operator: a punch should depend on body mass/weight and attack speed as well as punch proficiency and general unarmed/martial-arts proficiency. Distinguish strike execution speed from attack frequency when designing formulas; mass, effective striking mass, strength and timing need not be interchangeable. Avoid fixed class restrictions. A possible hierarchy of foundational attributes, general discipline, optional subdiscipline and individual technique is illustrative, not a final taxonomy. Different techniques may use overlapping disciplines and stat profiles; progression by practice and allocatable points may coexist. Exact formulas, caps, transfer rates, training rules, racial modifiers, progression curves and anti-abuse policies remain undecided. Do not implement before design review. Mapping remains suspended.

## Hybrid combat direction (operator decision, 2026-12-06)

Operator selects hybrid combat: richer internal simulation of physical and magical interactions, with accessible and fluid player-facing combat. Build on multidimensional proficiency rather than rigid classes. Candidate resolution layers are action execution, hit resolution, damage composition, target defenses/material/anatomy interactions and consequences; mixed damage channels are a proposed implementation approach. Keep simulation detail proportional to meaningful tactical decisions and understandable feedback. Exact damage taxonomy, defense formulas, hit locations, injury mechanics, targeting controls, weapon roles and balance are not approved yet. Validate scoped offline experiments before integration; preserve both servers and mapping hold.

## Simplified anatomy (operator decision, 2026-12-06)

Operator selects simplified anatomy within hybrid combat: retain a single global health pool and allow localized injuries to affect relevant capabilities. Do not require individual HP pools per body part or full anatomical simulation. Anatomical profiles should be extensible to nonhuman races and creatures. Proposed humanoid regions (head, thorax, abdomen, arms, hands, legs, feet), injury severity, functional modifiers, automatic hit localization, recovery rules and equipment coverage are illustrative design candidates, not approved mechanics. Avoid permanent disability, excessive loss of player control or cascading penalties unless explicitly reviewed. Validate localized injury behavior offline before engine integration. Preserve both servers and mapping hold.

## Player-selectable anatomical targeting (operator decision, 2026-12-06)

Support both full automatic anatomical target selection and optional manual selection of a desired region; neither mode guarantees a hit. Allow individual abilities to define one or multiple eligible/affected regions, independent of the normal targeting preference. Accuracy must depend on the weapon/action and requested region alongside relevant stats, proficiency and context. Armor effectiveness must vary with weapon/damage characteristics and anatomical coverage. These requirements refine the hybrid combat and simplified anatomy decisions. Persistent manual region selection, hotkeys, fallback behavior, targeting cost, exact hit/coverage formulas and multi-region damage allocation remain proposals to test, not approved details. Server must validate target/mode/region, reach, sight, permissions, weapon, cooldown and resources, and resolve actual hit, damage and injuries; client only sends intent. Prototype offline first, then isolated runtime; preserve both servers and mapping hold.

## Clickable anatomical inspector (operator decision, 2026-12-07)

Operator approves moving from the floating prototype to a Battle-style docked anatomy inspector occupying the former bot area of the isolated authoral client, with clickable visual body regions. Use reusable body-plan illustrations and region definitions, not a separate interface implementation per creature. Start with the seven existing grouped humanoid regions; add different body plans and creature-specific variants incrementally. The long-term inspector follows the actual attacked creature and displays only authoritative known information. The current anatomy:v1 probe is only a region-selection echo and cannot identify or validate a creature. Do not represent this demo as actual target anatomy, damage, injuries or accuracy. A future target-bound protocol must be reviewed separately. Exact art style, body-plan taxonomy, persistence and gameplay consequences remain provisional. Replacing the bot means reversible disabling in client-render only; preserve bot files, other client runtimes and servers. AI mapping remains suspended.

## Bilateral anatomical regions (operator decision, 2026-12-07)

Operator confirms docked panel v0.2 works and requires independent left and right limbs. Humanoid regions now comprise head, chest, abdomen, left/right arm, left/right hand, left/right leg and left/right foot (11 regions); later species may define their own side-aware profiles. Left and right are always the creature's anatomical perspective, not screen coordinates. A single-region hit must update only the selected region's injury and coverage, while reducing a single global HP pool. A hit to one limb can affect general function without marking its counterpart injured. Multi-region abilities may affect multiple sides only when their action definitions explicitly allocate damage to them. Preserve total automatic target probability weight and damage budget when subdividing groups. Local injury/armor must remain independent; side-specific weapon use, stance, recovery and exact penalties remain balance proposals. Do not invent local HP pools or imply current probe applies damage. Authoritative creature-bound selection and actual combat integration require later separate gates.
