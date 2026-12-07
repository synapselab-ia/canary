# CURRENT: authoral MMORPG checkpoint

Date: 2026-12-07. Status: target-bound v3 live test operator-confirmed; authoritative per-creature anatomy state next.

## Required bootstrap and isolation
Read START_HERE.md, FOUNDATION.md, root AGENTS.md; HANDOFF.md append-only history. Preserve MVP City 001, maps, DB, recreational otbr1525/8088; retired mmorpg-dev stays stopped. AI mapping suspended. Authoral mmorpg-render protocol1511, login http://127.0.0.1:8288/login, game7372. Isolated client workdir C:\MMORPG\art-lab\client-render, profile C:\MMORPG\art-lab\profile-render, exe C:\MMORPG\client-runtime\otclient_dx_x64.exe. Render Tester normal account; private login-local.txt. Separate MVP Administrator GOD account. No secrets in chat/Git.
- Approved class-light, individual technique/shared discipline progression, hybrid combat, simplified anatomy/global HP, optional auto/manual targeting, multiregion actions, weapon/region accuracy/armor coverage, clickable reusable body plans, independent left/right limbs. Anatomy v4 offline resolver 4555025, 86 checks; no native combat effects.
- Existing server stateless v1/v2 opcode240 and bilateral dock verified by operator ("deu certo"); no full lifecycle logs. Original probe and panel v1/v2/bilateral staged sources remain. Rollback order target -> bilateral -> dock; all backup directories external to active runtime.
- V3 target validation staged in tools/project/anatomy-target, server.lua 851f035, anatomy.lua db6f758, install.ps1 8d693ac, tests cc33e0b/ae3c096. Audited actual Canary Creature:getTarget/getId/getHealth/isRemoved/canSee/canSeeCreature, Monster:getType/MonsterType:name and fixture register/parser; actual OTClient attacking change event, getAttackingCreature, isDead/isRemoved. No native engine changes. Same 240 with v1/v2 compatibility. V3 server checks actual attacked ID, visible/live creature and server-defined valid region set, returns profile/ACK/reject; no persisted selection/HP/injury/damage changes. Unknown profile returns none. Client resets target-specific state on change/death/logout, ignores stale nonce and ID incl A-B-A, hides absent regions, manual retry; 180ms grace after attack event, 1250ms cooldown, 3500ms timeout, 250ms local poll. Reuses current graphics.
- New lab-only monster type definitions Anatomy Sentinel (11 regions, look128) and Anatomy Echo (4 regions head/chest/arms, look48), passive and stationary by config, zero XP/loot/attacks, nonforgeable. No automatic spawn. Register only in data-render-lab. Unknown creatures do not receive invented anatomy. Actual monster registration/spawn, PZ restrictions, visual and protocol behavior unverified.
- Exact source hashes server 0463eee39e6fe4d3f301a6520d1706085624f359 and client 2444947c123aa0485404471563b7192fe5551817 confirmed locally with git hash-object. Lua 5.4 mock tests executed: 32 server + 45 client passed, harnesses committed with repo-relative source paths. Not actual LuaJIT/OTClient/Canary integration or Windows test. Installer uses exact known stopped image caf9d77c..., labels/bind, existing bilateral hashes and previous backup chain, only changes two Lua files; no automatic start/stop, no maps, DB, profile or bot change.

## NEXT operator action
Close ALL OTClient windows, then in Windows PowerShell:
```powershell
Set-Location "C:\MMORPG\canary"; git status --short --branch; git pull --ff-only origin development
```
Only if clean development and pull succeeds:
```powershell
docker stop mmorpg-render-server-1
```
```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\tools\project\anatomy-target\install.ps1"
```
Expected TARGET ANATOMY INSTALLED or ALREADY INSTALLED. On error preserve backups, do not force, send output. After success:
```powershell
docker start mmorpg-render-server-1
```
```powershell
docker logs --tail 100 mmorpg-render-server-1
```
Expect [AuthoralAnatomyProbeV1] loaded (opcode 240; v1/v2/v3 target validation; no combat effects) and Render Lab server online; inspect any script errors. Launch:
```powershell
Start-Process -FilePath "C:\MMORPG\client-runtime\otclient_dx_x64.exe" -WorkingDirectory "C:\MMORPG\art-lab\client-render" -ArgumentList "--user-dir=C:\MMORPG\art-lab\profile-render"
```
Login 15.11/8288. Use existing MVP Administrator GOD in in-game CHAT (not Ctrl+T/PowerShell), go to a non-PZ attackable area close to Render Tester; spawn one each via /m Anatomy Sentinel and /m Anatomy Echo, move if necessary. Relog Render Tester, attack via Battle. Without target panel blank; Sentinel 11 regions, Echo only 4; individual green ACK; rapid switch clears old selection; cancel native attack clears panel. If profile query races native attack, click Consultar anatomia after cooldown. If spawn/attack fails, send exact messages and screenshot; no force spawn, map or PZ changes. Native attack may inflict native damage, no anatomical consequences yet. No automatic creature spawns and server restart removes temporary creatures. Rollback: close clients, stop only render server, same installer -Rollback, start same server; preserve backup on error. Do not undo older upgrades before target rollback.
## Following gate
Verify v3 runtime and UI before any native damage change. Next authoritative session selection state and action-specific resolution, validate actual target at attack time, reconcile v0.2 sustained combat and v0.4 bilateral model; add more body plans incrementally. No real injury state transfer between creatures. Update CURRENT and append HANDOFF each turn.

## Resume target-bound validation (2026-12-07)

Operator interrupted an unrelated rat/sprite request, explained it was sent to the wrong chat, cancelled the rat work and asked to resume the original combat development. Four standalone draft files already exist under tools/project/anatomy-rat (ac0bbbf, 284c006, 0abcd18, e45bd8e); directory inspection confirms no installer committed. Treat those files as inactive, abandoned drafts; do not install, extend, reference from live scripts, or treat rat profile as approved. No runtime changes were made. No evidence of target-bound v3 installation or live testing has been provided since the previous checkpoint. Keep tools/project/anatomy-target as the only active next gate. If v3 already installed, test existing Sentinel/Echo with Render Tester in non-PZ area, switching targets, clearing selection, and verifying 11 vs 4 parts. If not installed, use existing target installer instructions above after clean branch/status and pull. No native combat/injury integration until this gate passes; preserve maps, both servers and backups. No new tests executed in this turn.

## Target upgrade blocked by running client (2026-12-07)

Operator pasted PowerShell output showing anatomy-target/install.ps1 line 13 rejected installation because Get-Process -Name 'otclient*' detected a running process. No upgrade writes occurred before this guard. Subsequent parser/command errors came from pasting diagnostic text as commands, not from the installer. NEXT: close all OTClient windows normally, run `Get-Process -Name 'otclient*' -ErrorAction SilentlyContinue`; if any remain, close the corresponding client via Task Manager. Once none remain, retry `Set-Location "C:\MMORPG\canary"; powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\tools\project\anatomy-target\install.ps1"`. Installer requires isolated render server stopped; if it reports otherwise, stop only mmorpg-render-server-1 and retry. Start render server only after successful installation, then launch isolated client and continue existing v3 validation. No assumption of current server state, no runtime/code changes, no tests executed. Preserve both servers and backups.

## Client reopened for target validation (2026-12-07)

Operator says the client is open after prior installer guard issue. Installation success and v3 startup marker not explicitly supplied; do not assert deployment verified yet. NEXT in game: login MVP Administrator on isolated 1511/8288, use normal chat `/m Anatomy Sentinel` and `/m Anatomy Echo` outside protection zone; relog Render Tester, attack Sentinel via Battle, select leftfoot, switch attack to Echo, verify previous confirmation clears and only head/chest/leftarm/rightarm appear. Cancel attack and verify blank panel. If spawning fails, report exact message and inspect target installer result/startup logs. No new executable or runtime changes, no new tests executed. Rat draft remains inactive. Preserve both servers, maps, DB and backup chain.

## Target-bound live validation reported successful (2026-12-07)

Operator reports success (`deu certo!!`) after testing target-bound v3 with Sentinel/Echo, independent region selection and target switch. Treat target-bound UI/profile behavior as operator-confirmed, not exhaustive runtime validation: exact startup logs, screenshots, cancel/death/logout/rejection evidence not supplied. NEXT: audit server creature lifecycle, damage and readback APIs; stage isolated authoritative per-creature injury state keyed by live creature identity (never species/name alone), initialized at zero, validated region keys, bounded severity 0..100, cleanup on death/removal/logout as appropriate, and target-correlated snapshots to client. Begin with explicitly labelled no-native-damage simulation/testing, then separate reviewed native damage integration gate. Proposed provisional visual scale intact 0, mild 1–24, moderate 25–49, severe 50–74, critical 75–100; green selection contour distinct from injury fill. Exact thresholds/colors and accumulation/recovery formulas not approved final balance. Preserve global HP, existing v3, backup chain, maps, databases and separate recreational OT. Rat draft remains inactive. No new code, runtime changes or tests this turn.
