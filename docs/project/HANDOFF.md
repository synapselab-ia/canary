# Project handoff / current state

Updated 2026-12-05. Read this file and FOUNDATION.md before continuing work. Inspect current branch and commits before relying on this snapshot.

## Repositories and working rules

- Server: https://github.com/synapselab-ia/canary/tree/development
- Client: https://github.com/synapselab-ia/otclient/tree/development
- Map tooling: https://github.com/synapselab-ia/ots-creator/tree/development
- Preserve default upstream branches. Use isolated task branches for concurrent work and integrate reviewed changes into development; no force-push or conflicting edits.
- Read repository AGENTS.md and relevant project documentation. Use GPT-assisted small, reversible commits. Codex is optional, not required; explain concrete need and alternatives before recommending it.
- All forks are public. Do not commit secrets, proprietary client assets, private design documents, local machine data, or runtime configuration containing credentials. No public deployment of the local quickstart.
- The operator is not a programmer; provide exact PowerShell commands, working directories, expected outputs and stop conditions. Do not claim a local test ran unless the operator supplies results or a tool actually runs it.

## Completed and validated

- Windows AMD64; Git and Docker Desktop installed, hello-world succeeded.
- All three forks and development branches created; server baseline fe0f932c380583871ce640a32628d397d3fa02ff; client baseline 4955a3fa22d5f5456ec6c658187fd2901545b750; editor baseline f82e3ebd789b46665c451752fadb61e75f8a7639.
- Local server, database, login service and MyAAC started. Host ports bound to 127.0.0.1, database internal only.
- MyAAC bootstrap migration 31 fixed and operator confirmed the site loads; status DNS/port fix validated by Players Online: 0.
- Official OTClient 4.2 Windows DirectX release used. Client launches with source checkout as working directory; assets installed, character list and in-game rendering shown. Operator reports gameplay working normally. Individual combat/persistence test evidence not recorded.
- No custom gameplay, procedural map exporter or editor integration implemented yet.

## Server commits

- a4262a5: initial foundation document.
- d2ccaab: local-only Docker override and Canary tag.
- b603886: skip legacy MyAAC monsters migration when table absent.
- 1ada52b: MyAAC status checks use internal server DNS and status port.

## Local operation (Windows)

Root: C:\MMORPG. Repositories: canary, otclient, ots-creator. Client executable archive extracted separately in client-runtime.
Server PowerShell directory: C:\MMORPG\canary\docker.
Use docker compose ps, docker compose logs --tail=50 server and docker compose logs --tail=50 myaac to diagnose. Website http://127.0.0.1:8080, login endpoint http://127.0.0.1:8088/login. Never publish these development services to the internet. Do not delete DB volumes.
Client executable must be launched with C:\MMORPG\otclient as working directory (init.lua must be discoverable); check actual executable path. Client protocol 1525 for the current reference stack. Keep downloaded assets out of Git.

## Critical blocker and next work

1. The official image tagged 3.6.1 reports Canary 3.6.1 but supports protocol 15.25. The selected source tag v3.6.1 defines CLIENT_VERSION = 1511 in src/core.hpp; upstream main inspected defines 1525. Image labels did not identify a source commit. Do not assume image and source match, or treat the tag as an immutable version. Record image digest and establish a verified source/runtime pair (prefer controlled build from a pinned commit). Keep current reference stack available and do not risk its database. Official Dockerfile build requires package-cache credentials; investigate safe no-credential build or verified CI artifact. No tokens requested from user.
2. Establish a separate local development environment and repeatable code-to-runtime workflow; git pull alone does not change the precompiled runtime. Prove a minimal Lua change in game and persistence; separate reference stack from experiments.
3. Pin remaining dependencies (MyAAC develop and login-server latest are rolling); audit security and asset licensing.
4. Validate OTS Creator with actual asset IDs and OTBM import/export, before building AI map generation. No local editor/MCP access assumed.
5. Define MVP/GDD and mechanics with operator approval. Prefer server-authoritative Lua extensions and small tests before C++/client changes.

## Handoff procedure

At each validated milestone, update project status, record commit hashes, tests and failures, next action, and any changed commands. A new chat can resume by reading this file, FOUNDATION.md, AGENTS.md and current Git history. Do not infer unrecorded design decisions or local environment changes. Coordinate task ownership before concurrent edits.

## Source-build experiment (2026-12-05)

Added a separate development stack (initial build and startup now validated), leaving the original otbr quickstart unchanged:
- a6e8c67: docker/Dockerfile.project, credential-free local C++ build from repository source and pinned vcpkg baseline.
- 5f9bff6: Dockerfile-specific build-context allowlist.
- 3a3c7cf: docker/docker-compose.project.yml, independent mmorpg-dev project and database volumes, loopback game port 7272 and HTTP login 8188. Uses already downloaded login-server image, no MyAAC for this initial experiment.
- Source protocol remains 1511 by design; reference server remains 1525. No claim that reference image matches source.
- Build first, then start isolated services only after compilation succeeds. PowerShell from C:\MMORPG\canary\docker: `$env:CANARY_SOURCE_REVISION = git rev-parse HEAD`; `docker compose -f docker-compose.project.yml config --quiet`; `docker compose -f docker-compose.project.yml build server`. Use a clean source checkout; no credentials required. First build downloads public build dependencies and may consume substantial disk/RAM/CPU. Do not delete original volumes.
- Build limited to two concurrent jobs. Operator screenshot confirms successful build in 1463.5 seconds, independent containers and database volumes, and server startup (`MMORPG Development server online!`).
- Operator verified TCP port 7272 and queried both HTTP login endpoints: 8088 advertises OpenTibiaBR Canary / 7172; 8188 advertises MMORPG Development / 7272.
- OTClient 1511 initially received the reference world's character list because the server URL still contained 8088 even when the separate port field was 8188. The explicit URL port takes precedence in EnterGame.tryHttpLogin. Operator confirmed the correction succeeded. Correct development URL: http://127.0.0.1:8188/login, port field 8188, protocol 1511, HTTP login checked. Reference URL stays http://127.0.0.1:8088/login, protocol 1525.
- Client supports `--user-dir=C:\\MMORPG\\profiles\\development` according to source; independent simultaneous processes not yet confirmed. Launch executable C:\\MMORPG\\client-runtime\\otclient_dx_x64.exe with working directory C:\\MMORPG\\otclient.
- Pending: inspect built image source-revision label, confirm combat and persistence on development stack, validate map editor and map round-trip. Reference stack has experimental local configuration changes (spell learning, rates, reload, free quests); these are not project gameplay rules and not committed. No direct local runtime execution by assistant.

## Lua deployment smoke test (v1 validated)

- 36a0345 adds `data/scripts/talkactions/player/project_probe.lua` with read-only `!devcheck` available to normal players. It reports character name, level and coordinates with marker `[MMORPG DEV v1] Lua OK`.
- For the first experiment, use a clean development checkout, pull fast-forward only, and copy only that file to the existing development container using `docker compose -f docker-compose.project.yml cp ../data/scripts/talkactions/player/project_probe.lua server:/canary/data/scripts/talkactions/player/project_probe.lua` from the docker directory. Log out before restarting only the development server with `docker compose -f docker-compose.project.yml restart -t 60 server`. No C++ build or DB volume replacement is necessary.
- This is deliberately a one-file temporary deployment in the container writable layer. Recreating the container discards that copy until the image is rebuilt or a persistent deployment mechanism is established. Do not use this approach to blindly overwrite the whole datapack, maps or runtime files. Verify the marker in game and check saved position on relog before marking complete.

- Operator screenshot confirms the exact v1 response in game: Druid 1, level 500, position 32352, 32226, 7. GitHub-to-runtime Lua deployment and in-world login validated. Persistence and combat not independently verified.

## Guarded Lua updater (operator validated)

- b57fd78 adds docker/update-project-lua.ps1: checks clean development branch, fast-forward pulls, targets only mmorpg-dev, copies explicit allowlisted project Lua files, restarts only the development server. No C++ rebuild or volume deletion.
- 4a63e06 changes smoke marker to v2 to demonstrate the updater applies new code.
- Initial installation: log out, then from C:\MMORPG\canary\docker run `git pull --ff-only origin development` and `.\update-project-lua.ps1`. Stop on errors. On future updates run the script from this directory. Check the server online log and !devcheck v2 after logging in.
- Updater only deploys the smoke file today; expand the allowlist deliberately. It does not handle deleted files, maps, C++, client changes or DB migrations. Files remain in container writable layer; rerun after recreation or establish persistent deployment. Script not executed by assistant.

- Operator reported successful updater test after PowerShell initially blocked unsigned scripts. Session-only `Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned` resolved the reported issue. No permanent execution policy change or elevated privileges required. Next: inspect OTS Creator setup and prove map round-trip in an isolated test before replacing any world.

## OTS Creator / first OTMAP prototype (2026-12-05)

- Official portable OTS Creator v3.4.3, SHA256 524b356bb789fd2aa00609492fcab80a03f58245e47f3bf3e9eb5d14544ddd97 matched operator download. Two generic VirusTotal ML detections; no complete security audit. Operator chose to run it. Editor opened and operator confirmed loading 1511 assets at C:\MMORPG\otclient\data\things\1511. Attach data/items/items.xml without items.otb; use client IDs. Exact attachment state not independently verified.
- a8d9fe0 / 66d93f3: first standalone OTMAP prototype in maps/project/dungeon-001/map.otmap and sectors/1000_1000.sector. 468 tiles, 132 wall placements, 96 PZ tiles, 2 Rat spawn records, floor 7. Candidate item IDs 416 (stone floor), 373 (stone wall), names confirmed in items.xml but appearance and collision not yet tested. Temple 32015,32027,7. No boss or actual gameplay content implemented.
- Pull development and open map.otmap in editor with 1511 assets. Navigate Ctrl+K to 32015,32015,7. Inspect visuals and flags; export separate OTBM and sidecars outside repo first, reopen to validate. Do not replace the global map or alter database. No direct local MCP access. Server import and round trip pending.

- Operator screenshot validates OTMAP opening and visual rendering of Dungeon 001 with 1511 assets: three rooms connected by corridors, floor 416, wall 373, two Rat spawn overlays, green protection-zone overlay, Test Haven temple marker. Wall sprite orientation/variation is intentionally crude. No collision, actual monster spawn or gameplay validation yet. Next: Save As OTBM to an isolated local folder, reopen exported OTBM, inspect sidecars, then plan safe Canary import without replacing the reference world.

- Operator reports exported OTBM reopened successfully. Sidecar filenames not yet supplied. Source inspection: config toggleMapCustom defaults true; Game::loadCustomMaps loads world/custom/*.otbm with monsters, houses, NPCs and zones. IOMap::parseTowns overwrites metadata of an existing town ID; prototype town 1 removed and replaced with unique entry waypoint. Re-export updated OTMAP before deployment. d1b28dc adds !dungeoncheck to the existing allowlisted project_probe.lua; scans the 32x32 sector at 32000,32000 across all 16 floors without mutation. Do not load the additional map until result is zero, exported sidecars and OTBM header are verified. No map runtime import yet.

- Runtime preflight: operator confirmed 6831 occupied tiles at original sector, and !dungeonfind (8f36dec) confirmed zero occupied tiles across all 16 floors at 40000,40000. Exported original OTBM and house/monster/npc XML sidecars existed, but must not be deployed. 6e07fa8 / ef5608d / bbac703 relocate all 472 records (468 tiles, two spawn areas, two monsters) to sectors/1250_1250.sector, remove old sector, update waypoint to 40015,40027,7 and bounds 40032x40032. Explicit OTB major 3 minor 0 added because Canary rejects major <3 and OTS Creator writes metadata as provided. Updated export not yet tested. Close stale editor tabs before pulling; reopen new OTMAP, export under a new local folder with basename dungeon-001, inspect header and XML sidecars before import. No server map or DB changes made.

## CURRENT RESUME POINT (2026-12-05)

Operator confirms the relocated Dungeon 001 was exported following instructions to C:\MMORPG\map-tests\dungeon-001-v2\dungeon-001.otbm. This is operator-reported; exact header, contents and sidecar names of v2 have not yet been independently checked. The original export at dungeon-001 must NOT be used. The new map is not yet installed in Canary.

Next action: inspect the v2 OTBM header (version, item major >=3, dimensions) and the monster/NPC/house XML sidecars, including coordinates; verify the exported map contains only the intended free sector at 40000,40000, no conflicting towns, and proper sidecar references. Check runtime config toggleMapCustom and custom folder, then use the isolated mmorpg-dev stack only to install and test. Verify loaded map and spawns, implement guarded entry/exit commands with safe return and rollback instructions; never replace otservbr.otbm or touch the reference stack. No C++ rebuild expected. Combat, collision and persistence still pending. Do not infer local execution or access to local OTS Creator MCP. User is not a programmer; provide exact PowerShell steps and stop conditions. User prefers Portuguese and no em dash.

## Latest checkpoint / response convention

- Operator confirms v2 export and provided screenshot of relocated map. Operator explicitly considers Dungeon 001 visually poor; it is accepted ONLY as a disposable technical smoke test, not the artistic baseline for the Labyrinth. Future visual design requires deliberate architectural composition, texture variation, terrain, lighting, detail and user review.
- 32c2c69 adds docker/test-dungeon-export.ps1, read-only validator for v2 OTBM header, binary tile positions/IDs/PZ and wall counts against source, absence of towns, expected sidecar references and two Rat spawn records, empty house and NPC XML. It has not been executed on Windows; does not validate waypoint content or in-game collision. Run from C:\MMORPG\canary\docker after git pull --ff-only origin development, session-only Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned, then .\test-dungeon-export.ps1. Expected EXPORT VALIDATED. Stop on errors and report exact output. No deployment yet.
- Next: inspect runtime custom-map loading and safely install validated export on mmorpg-dev only, with guarded entry/exit and rollback. Do not modify reference stack. User requests a GitHub checkpoint and a copyable continuation prompt at the end of every project response; confirm successful commits rather than claim unperformed updates.

## Latest resume point: Dungeon installation (2026-12-05)

- Operator reported successful execution of test-dungeon-export.ps1 for dungeon-001-v2; exact console output not supplied. Treat binary export validation as operator-reported successful.
- ecd788a adds temporary normal-player !dungeon and !dungeonexit to project_probe.lua. Entry checks floor ID 416 and PZ at 40015,40027,7. Exit works only within the sector and returns to player's existing town temple (not original position). These are local smoke-test commands, not public gameplay; remove before public deployment.
- 2bb3392 adds docker/install-dungeon-001.ps1. Run after logging out, from C:\MMORPG\canary\docker, pull development fast-forward, session RemoteSigned if required, then .\install-dungeon-001.ps1. Script revalidates export, checks clean development checkout, running isolated mmorpg-dev server, toggleMapCustom=true and no existing target files. Copies only four approved map files plus project_probe.lua, OTBM last, restarts only development server. No engine rebuild or volume removal. Not locally executed by assistant. On failure stop and inspect; partial copies possible, do not rerun blindly.
- After online log, login using HTTP 8188 / protocol 1511, !dungeon, test walking, blocked walls, Rat combat, !dungeonexit and relog to verify persistence. If exit fails do not remove map. Rollback only after all characters are confirmed outside dungeon (including offline characters): rename dungeon-001.otbm to #dungeon-001.otbm in custom folder then restart dev only; if startup failure before any player enters, same rollback safe. Source confirms custom maps prefixed # ignored. Files remain in container writable layer; container recreation loses deployed files. No change to global map, reference stack or DB schema. Map install and in-game validation still pending.

## Latest resume point: installer blocked by local Git status

- Operator pulled installer commits successfully and ran install-dungeon-001.ps1; screenshot shows "Expected clean checkout" at line 14. Guard aborted before export revalidation, container copies or restart. No dungeon files installed by this attempt.
- Next action: from C:\MMORPG\canary run git status --short and inspect actual output. Local changes may be editor-generated, but cause unconfirmed. Preserve user files, do not use git reset --hard or git clean. Resolve specific changes only after inspecting them, then rerun installer. Keep reference stack untouched. User requests checkpoint commit and continuation prompt after each technical response.

- Operator screenshot confirms exactly two tracked local modifications: maps/project/dungeon-001/map.otmap and maps/project/dungeon-001/sectors/1250_1250.sector. Likely editor rewrites, but actual diff not yet inspected. Next: close OTS Creator, run git diff --stat and git diff -- maps/project/dungeon-001/map.otmap. Preserve changes before any targeted restoration; do not overwrite validated exported OTBM. Installation remains blocked, no runtime changes.

- Operator screenshot shows git diff --stat and map diff produced only LF-to-CRLF warnings, no content changes. Root .gitattributes lacked explicit map rules; added *.otmap and *.sector text eol=lf to avoid editor/Git line-ending conflicts. Next: close editor, copy current map directory to unique backup outside repo, confirm git diff HEAD --quiet -- both paths returns 0, restore only these two paths, pull --ff-only origin development, check git status --short and git ls-files --eol for map files. If clean, rerun install-dungeon-001.ps1 from docker directory. Stop if diff nonzero or any command fails. Do not reset or clean entire repository. Local fix and installation not yet verified.

## Latest resume point: first playable custom dungeon validated (2026-12-05)

- Operator reports successfully entering Dungeon 001 and killing the Rats after the line-ending recovery instructions. This validates the custom map installation, in-world entry, movement sufficient for combat, monster spawning and combat. Exact install logs, clean-checkout status after recovery, individual wall collision tests, exit command and persistence after relog are not yet supplied. Do not claim these remaining tests passed. No reported change to reference stack.
- Next immediate test: attempt to walk through exterior walls, use !dungeonexit to return to the character's town temple, log out and log back in to confirm position persistence. If exit fails, do not remove the map. Report results. For any later rollback ensure all online and offline characters are outside the dungeon first. Existing custom files are container-local, so persistent and repeatable map deployment remains pending.
- Phase 0.8 core pipeline is demonstrated end-to-end: AI-authored OTMAP -> GitHub -> OTS Creator -> OTBM export -> validator -> Canary -> actual gameplay. Dungeon 001 is strictly a disposable technical prototype, not the visual standard. Before a larger map, establish a small visual benchmark and a validated 1511 asset palette (oriented walls/corners, compatible grounds and borders, props, natural formations, lights), then create and review a handcrafted-quality small section. Avoid assuming item IDs, visuals or collision from names alone. Agree on artistic direction before expanding. User requests a verified GitHub checkpoint and copyable continuation prompt at each technical reply.

## CURRENT RESUME POINT: original-world reset and art direction (2026-12-05)

This supersedes all earlier Dungeon 001 deployment instructions. Operator explicitly requested removing the entire Tibia global map from the original project and discarding Dungeon 001, then moving to a new chat to improve the game's overall artistic quality. Preserve the independent recreational OT (reference stack) and upstream engine/fork history. No copying existing geography, cities or dungeon designs. The global datapack is not the new game's content baseline. Temporary client assets remain for technical compatibility only; original/licensed art and provenance must be planned before distribution.

Repository changes: 93eb975 and a1a5314 remove Dungeon 001 OTMAP and sector; 7ca7e47 and 79c40b8 remove its installer/validator; 8f02208 removes dungeon-specific Lua commands, retaining !devcheck; ddadded creates empty original map workspace README; fe9c7e4 marks old docker-compose.project.yml retired. Git history and upstream assets/data retained intentionally. No actual Windows/Docker commands executed by assistant.

Local cleanup requested: close OTS Creator, log out, from C:\MMORPG\canary check git status --short then pull --ff-only origin development if clean. From docker directory run docker compose -p mmorpg-dev -f docker-compose.project.yml stop, then docker compose -p mmorpg-dev -f docker-compose.project.yml rm -f server. This removes the retired server container and its writable-layer downloaded global map and Dungeon files, not DB volumes, image or the reference stack. Stop on errors. Delete only known disposable exported files/folders C:\MMORPG\map-tests\dungeon-001 and dungeon-001-v2 if no unrelated files, and known Dungeon backup copies if desired; no broad recursive deletion. Local cleanup pending operator confirmation. Do not start old stack again: its start.sh would download global map. New project server deliberately offline until new original map/datapack is ready. Old development DB retained for archival recovery only; use fresh independent DB for original world so old positions/town IDs do not leak. No volume deletion authorized.

Next chat: focus on game-wide visual identity, not just mapping. Define art direction, sprite scale/perspective, palette, lighting, terrain, characters, UI, animation and original/licensed asset strategy; inspect OTClient and OTS Creator limitations and devise small visual proof before committing a large map. Separate engine compatibility from creative content. Then build a minimal original datapack with required lib/lib.lua, scripts/lib, monster, npc, migrations and world directories, review core dependencies and coordinate-specific scripts, disable automatic global map download/custom maps, author minimal new OTMAP/OTBM and fresh character spawn/database, reuse compiled image if practical. Do not claim this new stack exists or is validated yet. User wants no em dash, exact PowerShell steps and confirmed GitHub checkpoint plus copyable continuation prompt each reply.

## Art direction discovery (2026-12-05)

Read HANDOFF, FOUNDATION and server AGENTS. Inspected fork OTClient data/setup.otml (sprite-size 32, viewport 8 6) and src/client/lightview.cpp (tile-resolution light texture, radial colored lights, multiply composition; no demonstrated geometric shadow casting), plus OTS Creator README (modern protobuf assets, PNG import, OTOBJ, frame groups, compile and item XML integration). Upstream documentation additionally describes shaders and animated textures; exact fork/runtime support needs validation. No engine/client changes, maps or datapack created. Proposed, not approved: compare original painterly 2D and pre-rendered 3D sprites with restrained semirealistic finish; preserve grid and fixed camera, test 32px vs 64px effective tile resolution in isolated client assets before committing to HD. 64px requires compatibility investigation across renderer, modern sprite sheets, editor and protocol; no promise of configuration-only change. Build small disposable asset benchmark, not a definitive map; compare readability, animation consistency, FPS/frame times, RAM/VRAM and loading. AI concept -> controlled asset generation/render -> alpha cleanup, pivots, palette and frame consistency -> OTOBJ/appearances and matching server IDs/flags -> local validation. Public forks: no proprietary assets or private art documents. Local retired stack cleanup remains unconfirmed; read-only Docker checks requested, preserve reference stack and all DB volumes. New original datapack pending. Next: operator chooses visual language and confirms cleanup, then inspect sprite sheet dimensions and asset pipeline source before production. No local execution or model effort switch claimed.

## Art direction constraint: preserve Tibia spatial language (2026-12-05)

Operator supplied a gameplay screenshot as a structural reference and clarified that departing too far from Tibia's visual/spatial representation risks breaking the game. This supersedes any suggestion to pursue true isometry, rotating cameras, or real-time 3D as initial goals. Preserve existing oblique fixed projection, orthogonal movement grid, sprite anchoring/overlap, floor rendering, scale relationships and combat readability; use the screenshot for structural reference only, not asset or geography copying. Modernize original sprites, textures, lighting, shadows, animation and UI within these constraints. Keep 32px logical tile baseline until a controlled compatibility test proves any higher-resolution alternative; no HD implementation or specific artistic style approved yet. No runtime changes, local cleanup still unverified, new original datapack pending, recreational OT untouched. Next: establish a compatibility-first visual benchmark using original assets and compare it to baseline before expanding scope.

## Next action: compatibility-first asset pilot (2026-12-05)

Proposed sequence: verify retired local server cleanup using read-only Docker checks; build a small original sprite pilot (grass, dirt, stone floor, wall, tree and character), starting with existing 32px logical tile scale and native anchoring; import in isolated OTS Creator assets, then test HD alternatives separately before choosing a production standard. No final map or new datapack yet. First user action: PowerShell docker ps -a --filter "label=com.docker.compose.project=mmorpg-dev" and docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"; check known disposable dungeon export paths. Stopped archived DB/login containers are acceptable; retired server container must be absent and recreational stack preserved. No deletions or local execution performed in this turn. No assets generated yet.

## Local reset verified / art laboratory (2026-12-05)

Operator screenshot of read-only Docker checks confirms mmorpg-dev server container absent; mmorpg-dev login container Exited (2), DB Exited (0). Recreational otbr server, login, MyAAC and DB are running (DB healthy). Both known map-tests dungeon-001 and dungeon-001-v2 paths return False. Cleanup acceptance for retired runtime and known exports met; no claim that upstream files, archived images, DB volumes or other backups were erased. Preserve those and do not restart old stack. No local commands executed by assistant. Next: isolate a copy of client 1511 assets outside Git at C:\MMORPG\art-lab\things\1511, using non-overwriting copy and verify inventory; do not compile over original assets or change recreational client. Then inspect OTS Creator import/export with one original ground sprite at native 32px. New datapack and final maps pending; no new sprites generated yet.
