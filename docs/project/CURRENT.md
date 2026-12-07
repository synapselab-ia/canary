# CURRENT: authoral MMORPG checkpoint

Date: 2026-12-07. Status: operator confirms bilateral live selection; target-bound anatomy protocol next.

## Required bootstrap and isolation
Read START_HERE.md, FOUNDATION.md, root AGENTS.md; HANDOFF.md append-only history. Preserve original MVP City 001, existing maps/DB and separate recreational OT. AI mapping suspended. Authoral mmorpg-render protocol1511, HTTP login http://127.0.0.1:8288/login, game7372. Recreational otbr1525/8088; retired mmorpg-dev stays stopped. Isolated client workdir C:\MMORPG\art-lab\client-render, profile C:\MMORPG\art-lab\profile-render, exe C:\MMORPG\client-runtime\otclient_dx_x64.exe. Render Tester normal account, password private login-local.txt. No secrets in chat/Git.
- Approved class-light, individual technique/shared discipline progression, hybrid combat, simplified anatomy/global HP, auto/manual targeting, multi-region abilities, weapon/region accuracy and armor coverage; exact balance provisional. Reusable clickable body-plan inspector, not per-monster UI.
- v0.3 offline resolver unchanged (4215f40); existing stateless probe installed in isolated data-render-lab/scripts/authoral_anatomy_probe_v1.lua. Live manual nonce2/chest ACK, auto nonce3/none ACK, invalid nonce5 REJECT confirmed; opcode201 reserved shop, opcode240 working. v0.1 head ACK in UI, hide collision; v0.2 dock replacement staged at a1e3dee and operator now says works. No screenshot of v0.2 or full lifecycle evidence yet. Original v1/v2 panel sources preserved. v2 backup/ledger at C:\MMORPG\art-lab\anatomy-panel-v2-backup, original bot loader disabled only in isolated client, bot assets retained.
- Operator requires separate left/right limbs. New FOUNDATION decision supersedes grouped body regions. 11 regions, single global HP; independent injury/armor state. Left/right from creature perspective. One hit never changes counterpart injury unless explicitly multi-region. No native combat integration yet.

## Bilateral staged changes
- tools/project/prototype-anatomy-v4.cjs (4555025): expands old grouped weights to sides, preserves total auto weights and fixed action damage allocations, rejects ambiguous legacy groups in new model, independent armor and injury. LowStrike single leg, sweep explicit bilateral arms with split budget; provisional local arm/step penalties and symmetric aggregate, not weapon-hand-specific actual combat. 86 checks passed twice on exact source (including GitHub readback via JS isolate); model example leftfoot 6.849 injury, right absent; second rightfoot adds 6.849 while left unchanged. No HP pools per part. No native runtime impact.
- tools/project/anatomy-bilateral/server.lua (0243734): versioned v1/v2 allowlists on opcode240. Preserves v1 for old client; v2 allows head/chest/abdomen, leftarm/rightarm, lefthand/righthand, leftleg/rightleg, leftfoot/rightfoot. Echo only; same render scope, char allowlist, max96 bytes, nonce limit, one response per wall-clock second, explicit version ACK/reject. Not target bound.
- anatomy.lua (4fb61d3): same dock/UI/art, v2 request+response, individual click highlight, anatomical left on right side of frontal diagram. Ten static mapping/version consistency checks passed on GitHub readback. Lua/Windows/runtime not tested this turn.
- install.ps1 (2035abf): requires all OTClients closed, render stopped, exact container image caf9d77c..., project/service/mount, original server/client hash and v2 ledger. Backs up only two Lua files to C:\MMORPG\art-lab\anatomy-bilateral-backup, writes and verifies new pair, restores on failure, supports rollback. Existing v2 ledger intentionally unchanged; undo bilateral before attempting dock v2 rollback. No bot, art, map, DB or profile changes. No automatic restart; Windows installer not executed.

## NEXT operator action
Close all OTClient windows. In Windows PowerShell:
```powershell
Set-Location "C:\MMORPG\canary"; git status --short --branch; git pull --ff-only origin development
```
Only if clean development and pull succeeds:
```powershell
docker stop mmorpg-render-server-1
```
Then in same PowerShell:
```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\tools\project\anatomy-bilateral\install.ps1"
```
Expect BILATERAL ANATOMY INSTALLED or ALREADY INSTALLED. On error stop, preserve backup and send output; if original files restored, can start original server. After success:
```powershell
docker start mmorpg-render-server-1
```
Check `docker logs --tail 100 mmorpg-render-server-1` for new marker [AuthoralAnatomyProbeV1] loaded (opcode 240; v1/v2; no combat effects) and Render Lab server online. Launch isolated client:
```powershell
Start-Process -FilePath "C:\MMORPG\client-runtime\otclient_dx_x64.exe" -WorkingDirectory "C:\MMORPG\art-lab\client-render" -ArgumentList "--user-dir=C:\MMORPG\art-lab\profile-render"
```
Log in Render Tester protocol1511/8288. Click foot on screen right (Pe E), then foot on screen left (Pe D), with cooldown; only clicked part confirmed green, other neutral. Test arms/hands/legs and auto, close/reopen/minimize/logout reset. Send screenshot and errors. Existing ACK is selection confirmation only, no actual damage. Rollback with clients closed and render server stopped: same installer with -Rollback, then start only render. Never stop recreational OT. If rollback interrupted preserve files/backup and investigate.
## Subsequent gate
After verified bilateral live UI, audit attacked-creature event and server authoritative profile, design target-bound protocol with creature ID/valid regions and reset on target switch. Integrate side-specific weapon use and actual damage only after separate reviewed gates; exact mobility/arm penalties provisional. Preserve maps and both worlds. Update CURRENT and append HANDOFF each turn.

## Bilateral live selection confirmed (2026-12-07)

Operator reports successful bilateral upgrade/test (`deu certo`) following instructions to test both feet independently. Treat independent live selection as operator-confirmed; exact screenshot, startup marker, full limb coverage, close/minimize/relog and rejection logs not supplied. Existing v2 bilateral probe still stateless and no combat effects. Do not rerun installer or change working server merely to repeat success. NEXT: audit OTClient attacking-creature change events and Canary authoritative target/creature/profile APIs on actual fork, design versioned target-bound protocol with creature ID, server-authoritative valid regions, pending/confirmed state tied to target generation and reset on switch/death/logout. Proposed panel empty without target, load actual profile on target, clear selection on switch, never transfer injuries between creatures. No new code or runtime changes this turn. Actual injury application, damage integration and exact penalties remain unimplemented; keep separate gate. Preserve both worlds, databases, maps, bot backup, and mapping hold.
