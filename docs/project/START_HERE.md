# START HERE: authoral MMORPG development

This is the required session bootstrap for every new assistant working on the authoral MMORPG. The repository is the source of truth, not conversational memory. Read this document, CURRENT.md, FOUNDATION.md, and root AGENTS.md before writing code. HANDOFF.md is an append-only historical log containing both workstreams; do not mistake its latest recreational entry for the authoral resume point.

## Workflow and isolation

- Server source synapselab-ia/canary and client source synapselab-ia/otclient, both development. Check actual branch, SHA, dirty status and upstream on each local checkout before pull/build. Never force, reset, clean, switch or push main to resolve a mismatch. Connector changes use fresh file SHA and explicit development target; local working tree not inspected by connector.
- Authoral runtime is mmorpg-render, protocol 1511, login http://127.0.0.1:8288/login, game port 7372. Historical verified host pack C:\MMORPG\art-lab\server-render\data-render-lab, private render.env in server-render, Compose docker/docker-compose.render.yml. Verify live container labels and bind mounts each time. Active MVP City 001 must remain unchanged.
- Recreational runtime otbr is separate, protocol 1525, login http://127.0.0.1:8088/login. Retired mmorpg-dev must not be restarted. Never use unqualified Docker Compose commands for authoral work. Never use down -v, delete volumes, reseed DB, run initial prepare scripts, import global map, or overwrite local files. Preserve existing accounts and game progress.
- Authoral client historical validated workdir C:\MMORPG\art-lab\client-render and user dir C:\MMORPG\art-lab\profile-render, executable C:\MMORPG\client-runtime\otclient_dx_x64.exe. Source checkout C:\MMORPG\otclient is NOT the deployed module directory. Verify live paths through client terminal g_resources.getWorkDir() and g_resources.getWriteDir(). Never share profile/settings or alter recreational client.
- AI mapping is suspended. No map generation, deployment or editor pilot without explicit reopening. No private credentials or proprietary assets in Git, console output, or chat handoffs.
- Code review against actual fork and current runtime matters: source branch is not proof of installed binary behavior. Do not infer a Lua API from another OT distribution. Verify registration and signature in this fork, then test it. Use current source paths/function names rather than relying on old line numbers.
- Keep prototype tests independent, and distinguish mocked/offline, compiled, local integration, and operator-confirmed gameplay results. Do not label deployment, startup, login or combat as verified until evidence exists. One narrow change per step; define success, failure and rollback before activating it. Do not modify native damage before the no-damage protocol probe succeeds.

## Engine navigation (verified in development source, not installed binaries)

| Concern | Entry point |
| --- | --- |
| Client targeting | otclient modules/game_interface/gameinterface.lua, g_game.attack; src/client/protocolgamesend.cpp sendAttack |
| Client custom messages | src/client/protocolgamesend.cpp sendExtendedOpcode; src/client/protocolgameparse.cpp parseExtendedOpcode; modules/gamelib/protocolgame.lua registerExtendedOpcode/unregisterExtendedOpcode; src/client/luafunctions.cpp bindings |
| Server login negotiation | src/server/network/protocol/protocolgame.cpp sendClientLoginPreamble sends outer 0x32, subopcode 0 for eligible OTClient OS |
| Server custom requests | protocolgame.cpp parseExtendedOpcode -> src/game/game.cpp Game::parsePlayerExtendedOpcode -> src/lua/creature/creatureevent.cpp executeExtendedOpcode |
| Server reply | src/lua/functions/core/network/network_message_functions.cpp NetworkMessage:addByte/addString/sendToPlayer; no verified Player:sendExtendedOpcode binding |
| Native attack scheduler | src/creatures/players/player.cpp Player::doAttacking; src/items/weapons/weapons.cpp playerWeaponCheck/useWeapon/useFist |
| Damage/defense | src/creatures/combat/combat.hpp; src/game/game.cpp combatBlockHit/combatChangeHealth; player.cpp Player::blockHit |
| Equipment | src/items/items.hpp ItemType slots, armor, weaponType, range and hitChance |
| Progression | tools/project/prototype-progression.cjs, prototype-combat.cjs, prototype-anatomy.cjs (offline only) |
| Runtime script loading | src/canary_server.cpp core then custom datapack scripts; data/global.lua loads datapack lib |

## End-of-turn checkpoint protocol

For every authoral project turn, refresh CURRENT.md with exact checkpoint, status, affected repos/paths/commits, decisions vs assumptions, test evidence, blockers, next executable action, expected result and rollback. Append a historical entry to HANDOFF.md preserving others' updates; FOUNDATION.md changes only for operator-approved durable design directions. Recreational-only work must not overwrite CURRENT.md. Refetch the latest file before any edit, resolve conflicts without overwriting work from another session. Read back changed files. Report actual commit links in Portuguese, state unverified steps, provide a short copyable continuation prompt referencing START_HERE and CURRENT. No em dash in user responses. If current runtime facts conflict with this guide, inspect and update evidence before executing a change.
