# Real-Client Validation Checklist (`[BLOCKED ON PHASE 0A]`)

> **Status:** §0 establishes the trust and isolation baseline for the preserved 2017-08-31 Japanese client (`eco.exe` v1.239.0.1). Its setup steps do not require launching the client. §1 records capability-specific native checks after §0. Existing server wire packet bytes **must remain unchanged** until the relevant behavior has verified evidence via `offline/tools/debug/eco_debug.py trace`.

---

## 0. Phase 0A Prerequisites (Security & Trust Gate)

Follow this sequence, with the separate approvals listed in [AGENTS.md](../AGENTS.md#hard-boundaries). Establish trust, generate the explicitly approved manifest, verify the playable copy and single loopback endpoint, then approve repair and verify effective firewall isolation. These preparatory steps are allowed while Phase 0A is pending only within their authorized scope. Once those prerequisites pass, ask for approval of the isolated first run (including opt-in trace); perform it as standard user and record the baseline. Do not require the first run to be completed before asking to perform that first run. A failed prerequisite stops the sequence. §0, including the first run and baseline opcode report, must pass before §1 gameplay/capability checks. Installing English remains separately approved after this baseline.

- [ ] **Trusted reference copy confirmed** outside `E:\Game\ECO\Eco-Reborn\eco_jp` (provenance recorded honestly; never self-approve the playable copy).
- [ ] **Local client integrity manifest generated** via `offline/tools/New-ClientIntegrityManifest.ps1 -AcknowledgeTrustedSource` (`offline/security/client-integrity.local.json`, git-ignored).
- [ ] **Playable client verified** with `Assert-OfflineClientIntegrity -ClientRoot (Join-Path $PWD 'eco_jp')`.
- [ ] **`eco_jp/server.lst` verified** as a single loopback endpoint (`127.0.0.1:17831`), preserving `server.lst.origin`.
- [ ] **Firewall isolation applied & verified** (`Repair Isolation.cmd` once with UAC; `offline/Set-RebornIsolation.ps1 Status` passes as standard user; Defender/firewall remain enabled).
- [ ] **Isolated first-run baseline completed** via `Eco Reborn.exe` (non-Administrator) with opt-in trace (`offline/research/local-trace/ENABLED`, as documented by the debug tool) and zero unexpected client errors or unapproved outbound traffic.
- [ ] **Baseline opcode report captured** (`python offline/tools/debug/eco_debug.py trace`) listing every unanswered client request mapped to SagaECO handlers.

---

## 1. Per-Capability Real-Client Verification Checklist

Phase 0B merged source-side foundations; none of these unchecked native gates is closed by its tests. After §0 passes, verify only the capabilities needed by the current playable slice, as separately approved per [AGENTS.md](../AGENTS.md#hard-boundaries). These checks are not prerequisites for the first isolated launch, and later checks do not block unrelated earlier slices.

### A. NPC Dialogue & Events *(Phase 1 integration; 0B source foundations complete)* — `[BLOCKED ON PHASE 0A]`
- [ ] Trigger `0x05e6` on a technical test NPC (e.g., Up Town `11000155`) and confirm message box opens, displays text, accepts dismissal, and **returns player control cleanly** (no soft-lock).
- [ ] Verify multi-page dialogue, `Select` choice menu, and close sequence opcodes (`0x05dc`, `0x05e8`, `0x03f8`, `0x03f7`, `0x03f9`, `0x05dd`).

### B. Inventory, Equipment & Gold *(Phase 1 integration; 0B source foundations complete)* — `[BLOCKED ON PHASE 0A]`
- [ ] Replace empty inventory marker `0x0203` (`[0x02, 0x00]`) with real persisted rows from `Store::character_snapshot` and verify bag/equipment/warehouse rendering.
- [ ] Verify item equip/unequip, move, drop, and use opcodes (`0x09c4` / `0x09e2` / `0x09e7` family) and gold display persist across relog.

### C. Character Stats, Level, Job & EXP *(Phase 1 integration; 0B source foundations complete)* — `[BLOCKED ON PHASE 0A]`
- [ ] Confirm `0x01ff` Mode2 tail (`Unknown9..13`, anonymous `u8`, `ShowTinyIcon`, `DailyDungeonCleared`, `Unknown_[4]`) matches live client display with no visual glitches.
- [ ] Wire live saved values into `0x13c7` (`0x023a`, `0x0244`, `0x0235`), `0x0212`, `0x0217`, `0x021c`, `0x0221`, and `0x0258`/`0x0259` stat preview; confirm client shows accurate level, job, EXP, HP/MP/SP, and derived stats after relog.

### D. Map Transitions & Movement *(Phase 1 integration; 0B source foundations complete)* — `[BLOCKED ON PHASE 0A]`
- [ ] Confirm `0x11fe` → `0x1239` speed `420` matches natural client walking speed on both technical test maps (`20013003`, `10023000`).
- [ ] Trace real-client click-to-move paths around corners and obstacles before enabling `sim::validate_swept_move` live (ensure legitimate client pathing is not falsely rejected).
- [ ] Verify full map-change warp packet sequence (depart, load screen, destination spawn, `0x01fd` → `0x11fe`, position saved) before wiring `sim::PortalTable` live.

### E. Combat & Monster Actors *(Phase 1)* — `[BLOCKED ON PHASE 0A]`
- [ ] Verify 2017 client monster appear/disappear/move/animation packet layouts (replacing unverified `world.rs:171` assumption).
- [ ] Verify player basic attack, skill cast (`0x1387`), damage numbers, monster death, EXP gain, loot drop/pickup (`0x07e4`), player death, and revive at safe/home point.

### F. Quest UI & Main-Story Flags *(Phase 1 / Phase 3)* — `[BLOCKED ON PHASE 0A]`
- [ ] Verify quest board/window opcodes (`0x1965` / `0x1991` family), quest acceptance, live hunt-count updates, timer display, and reward turn-in UI.
- [ ] Export and verify exact opening route/quest IDs and Japanese dialogue from `eco_jp` tables (`docs/LORE.md §6`) before authoring Track B English lines.

### G. Party HUD & AI Companion Actors *(Phase 2 / Phase 4)* — `[BLOCKED ON PHASE 0A]`
- [ ] Verify native PC/Partner appearance packets for rendering 3 server-controlled AI companions cleanly alongside the protagonist.
- [ ] Verify native ECO party-member HUD packets (name, level, HP/MP/SP bars, status icons, map/position sync, downed state).
- [ ] Verify `/party` macro/chat tactical commands and native party/local chat bubble rendering without stalling or desyncing `eco.exe`.

### H. Possession Refusal & English Localization *(Phase 2 / Phase 3+)* — `[BLOCKED ON PHASE 0A]`
- [ ] Trigger client Possession UI attempt and confirm server keeps `HyouiTarget = u32::MAX` / `HyouiPart = 255`, refuses cleanly with an English system message, and never locks the client.
- [ ] Install reviewed English UI patch via `offline/tools/Install-English.ps1` (after integrity gate clears), verifying CP932 glyph rendering, font readability, box widths, and backup/rollback integrity.
