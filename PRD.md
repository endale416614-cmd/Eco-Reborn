# Product Requirements Document (PRD) — Eco-Reborn (Solo Edition)

> **Status:** Revised draft for review (2027-01-01). No gameplay features beyond the audited baseline have been implemented.
> **Relationship to existing docs:** This PRD defines the private, fully offline, single-player product scope and extends [offline/docs/RESTORATION-PLAN.md](offline/docs/RESTORATION-PLAN.md) into one incremental unified roadmap (no competing roadmap). Upstream [VISION.md](VISION.md) mentions future wLAN co-op; that goal is explicitly **out of scope** for this private solo adaptation.

---

## 1. Product Vision & Scope

Deliver a private, fully offline, single-player adaptation of **Emil Chronicle Online (ECO)** running the preserved 2017-08-31 Japanese client (`eco.exe` v1.239.0.1) against the local Rust server and C# Windows launcher.

- **Preserve:** ECO's visual identity, point-and-click movement, combat feel, world, main story, and lore (see [docs/LORE.md](docs/LORE.md)).
- **Transform for solo play:** Remove MMO grinding, online accounts, external services, and multiplayer requirements.
- **Remove Possession gameplay:** Disable the Possession (憑依) gameplay mechanic without soft-locking the client, while preserving Possession's historical and metaphysical role in the lore.
- **Localize:** English interface, item text, quests, and story dialogue tied to exact Japanese source text.
- **Post-restoration flagship feature:** Support a player-controlled protagonist with three AI party companions inspired by *Final Fantasy XV* (FFXV), designed into core server interfaces from **Phase 0B**, prototyped minimally in **Phase 2** immediately after the first playable vertical slice so all future combat/dungeons are balanced around the 4-person party, and polished in **Phase 4**.

---

## 2. Current Implementation Audit (Source Evidence)

Baseline audited at commit `200b315` (`main`, PR #1 security hardening merged). Rust `1.101.0` (`x86_64-pc-windows-gnu`) builds cleanly (`offline/target/release/eco-reborn.exe`, 5,046,302 bytes) with `137` source-only tests passing (`10` external-reference tests excluded for missing SagaECO data). **Phase 0A source verification is complete; the real-client baseline (trusted reference manifest, firewall repair, English patch, live client launch) remains pending.**

| Capability | Status | Source Evidence |
|---|---|---|
| Loopback TCP services (`17831` Gate, `17832` Login, `17833` Map) | **Implemented (live)** | `offline/src/main.rs:479-580` (`127.0.0.1` hardcoded, sequential single-connection loop) |
| Handshake, DH + AES-128-ECB framing, salted SHA1 auth | **Implemented (live)** | `offline/src/protocol.rs:103-195, 881-897, 976-1114` |
| Character list (4 slots), creation, selection, map redirect | **Implemented (live)** | `offline/src/protocol.rs:201-315` (`0x001f`, `0x00a0`, `0x00a7`, `0x0032`, `0x002a`/`0x00dd`) |
| Map entry bootstrap (15 packets), walk, position save | **Implemented (live)** | `offline/src/map.rs` (`0x01fd`, `0x11fe`, `0x11f8`); 2 maps loaded (`20013003.map`, `10023000.map`) |
| Stance, emote, public chat, `/help`, `/unstuck` | **Implemented (live)** | `offline/src/protocol.rs:636-711`, `offline/src/commands.rs` |
| Windows launcher, isolation & integrity gates, reports | **Implemented (verified w/ mocks)** | `offline/launcher/Program.cs`, `Start-EcoReborn.ps1`, `Set-RebornIsolation.ps1`, `ClientIntegrity.ps1`, `diagnostics.ps1` |
| Autotest runner (5 scenarios) & debug/audit tools | **Implemented** | `offline/src/autotest.rs`, `offline/tests/scenarios/*.eco`, `offline/tools/debug/eco_debug.py` |
| English UI & early item names (~6,062 reviewed cells) | **Partially implemented** | `offline/translations/reviewed-batches.json` (45/50 batches pinned; 200,312 total candidates; not installed) |
| Level-1 stat preview & vitals | **Partially implemented** | `offline/src/stats.rs`, `protocol.rs:618` (hardcoded bare level-1 novice) |
| Chat **development-only tools** `/godmode`, `/freebies`, `/killall` | **Partially implemented** | `offline/src/commands.rs` (dev-only session flags; no combat/shop consumers yet) |
| NPC/portal interaction (`0x05e6`) | **Stubbed** | `map::event_unavailable` replies `"This isn't available offline yet."` |
| SQLite schema v3–v10 (quests, progress, stats, starter/reward items, gold, EP/CP) | **CLI/test-only (not wired)** | `offline/src/store.rs:7, 171-255` — live server reads/writes only v1–v2 (`account`, `character`) |
| Monster/spawn, progression (lv 1–3), quest (`10000001`), rewards, catalog, content audit | **CLI/test-only (not wired)** | `world.rs` (mob `30030018`, packet schema unverified), `progression.rs`, `quest.rs`, `quest_rewards.rs`, `starter_catalog.rs`, `content.rs` |
| HED/DAT archive reader (`archive.rs`) | **Unlinked from crate** | Not declared with `mod archive;` in `main.rs`; used by standalone `tools/*.rs` |
| Party-ready actor/targeting interfaces, warps, live inventory/equip/gold, EcoScript NPCs, NPC shops, live combat/EXP/drops, live quests/story, jobs/skills/buffs, AI party, optional cash shop & late-game MMO systems | **Missing** | Not present in `offline/src/` |

---

## 3. Functional Requirements

### A. Source Restoration (Track A — Original Restoration)

- **FR-1 Offline Loopback Lifecycle:** Launch and cleanly shut down Gate (`17831`), Login (`17832`), and Map (`17833`) on `127.0.0.1` only, with fail-closed firewall isolation, client integrity checks, and local SQLite saves.
- **FR-2 Incremental Maps, Warps & Character State:** Validate a small connected map set first (Phase 0B; do **not** bulk-import all 747 maps up front), expand chapter by chapter, execute portal warps, persist real inventory/equipment/gold, and compute live stats from saved level, job, gear, and buffs (wiring SQLite v3–v10 tables).
- **FR-3 Opening Vertical Slice & Core Systems:** Prove one connected opening sequence (NPC dialogue → quest acceptance → combat → reward → map transition → save/load) on the real client before scaling NPC scripts (`EcoScript`), NPC buy/sell shops (`ShopDB.xml`), combat (`MobAI.xml`), quests (`Quests/` + `quest.csv`), jobs, and skills (`SkillDB`).
- **FR-4 Optional Later MMO Systems:** Keep the free permanent Cash Shop (`ECOShop.xml`), DEM Chip Shop (`ChipShop.xml`), remaining 747-map bulk world/dungeons, crafting/synthesis, pets/partners, marionettes, flying garden, theater, and fishing deferred to optional Phase 5 work after core gameplay and story work.

### B. English Localization (Track B — English Localization)

- **FR-5 Source-Anchored English Translation:** Deliver reversible, CP932-safe English localization anchored to exact Japanese source text — opening-slice UI/quest/NPC text first (Phase 1), expanding region by region (Phases 2–3), with bulk descriptions/nonessential content last (Phase 5).

### C. Single-Player Adaptation (Track C — Single-Player Improvements)

- **FR-6 Possession Removal + Lore Preservation:** Disable Possession gameplay permanently. Keep client possession fields empty (`HyouiTarget = u32::MAX`, `HyouiPart = 255`), refuse possession requests cleanly with an English message so the client never locks, and retain Possession's historical role in world lore/dialogue.
- **FR-7 Anti-Grind Solo Balance & Save Continuity:** Tune rates (`offline/data/rates.txt`, default EXP ×3, drops ×2, gold ×2, quest rewards ×2), drops, and encounters so solo play never hits MMO grind walls. Preserve forward-compatible SQLite saves with automatic pre-migration backups.
- **FR-8 Party-Ready Interfaces & 4-Person AI Party:** Design actor identity, targeting, threat, combat, and 4-slot party roster interfaces to accommodate **3 AI companions from Phase 0B** (active party size = 1 initially). Deliver a **minimal AI-party prototype in Phase 2** (immediately after the Phase 1 vertical slice) so all subsequent combat, quests, and story dungeons are balanced around the 4-person party; polish full FFXV-inspired roles, gear/skills, and banter in **Phase 4** via native 2017 client packets.

---

## 4. Non-Goals

- No client binary rebuild, engine switch, or executable patching unless a demonstrated blocker arises and is explicitly approved.
- No online accounts, cloud saves, telemetry, remote server exposure, or external runtime services.
- No multiplayer/MMO requirement (wLAN co-op is deferred outside this private solo scope).
- No redistribution of proprietary ECO client binaries, assets, music, local manifests, saves, logs, or raw packet traces.
- No Possession gameplay mechanic (joining/riding another player's gear slot).
- No unsupported story inventions presented as canon.

---

## 5. Unified Incremental Roadmap (Extending `RESTORATION-PLAN.md`)

> Each phase ends in a **demonstrably playable milestone** organized into **three tracks**:
> - **Track A — Original Restoration**
> - **Track B — English Localization**
> - **Track C — Single-Player Improvements**
>
> Any deliverable or verification requiring the live 2017 `eco.exe` client is explicitly marked **`[BLOCKED ON PHASE 0A]`** until the trusted-reference manifest, firewall isolation, and isolated first-run baseline are completed.

### Phase 0A — Verified Source & Security Baseline *(Source complete; Real-client baseline pending)*
- **Track A (Restoration):** Hardened PR #1 baseline, Rust `1.101.0` GNU release build, C# launcher build, dependency audit, planning docs (`PRD.md`, `DESIGN.md`, `AGENTS.md`, `docs/LORE.md`), stale `offline/launcher/README.md` corrected.
- **Track B (Localization):** Existing ~6,062 reviewed UI/item cells retained (`reviewed-batches.json`, uninstalled).
- **Track C (Single-Player):** Solo scope, Possession-free rules, and party-ready interface design documented.
- **Real-Client Gate (`[BLOCKED ON PHASE 0A]`):** Trusted-reference manifest (`New-ClientIntegrityManifest.ps1`), `eco_jp` verification, `server.lst` confirmation, firewall isolation (`Repair Isolation.cmd`), and isolated first-run opcode trace.
- **Required Tests:** `Test-Source.py` (137 passed; 10 external-reference excluded), `Check-Dependencies.py`, `build.ps1 -Check`, 5 PowerShell suites. Later: `Assert-OfflineClientIntegrity` & `Set-RebornIsolation.ps1 Status` `[BLOCKED ON PHASE 0A]`.
- **Dependencies:** `D:\ai-tools` toolchain (done); separate trusted reference copy for real-client gates.
- **Acceptance Criteria:** Source build and mock/source tests pass; `eco_jp` and local state stay git-ignored; no client launch until manifest, isolation, and explicit approval pass.

### Phase 0B — Tick Engine, Party-Ready Interfaces & Small-Map Foundations
> **Scope guard:** Validate **only a small connected technical test map set** (`20013003.map` GM/start room + `10023000.map` Up Town hub, plus 1–2 small connected maps). These are **technical test maps**, explicitly distinct from canonical opening-story locations (see [docs/LORE.md §6](docs/LORE.md)). **Do NOT bulk-import all 747 maps yet.**
- **Track A (Restoration):**
  - Tick-driven `serve-map` simulation loop (replacing sequential blocking `listener.incoming()` loop in `main.rs:530`).
  - Clean `0x05e6` NPC/event open-show-close handshake (unstick dialogue).
  - Portal warps across the small connected map set only.
  - Wire SQLite v3–v10 tables into live runtime with automatic pre-migration backup (`offline/backups/`), generalized inventory/equipment/gold persistence, and live stat packets.
  - Real-client opcode coverage report (`eco_debug.py trace`) `[BLOCKED ON PHASE 0A]`.
- **Track B (Localization):** Keep existing reviewed UI batch ready; verify English font/table loading once client baseline clears `[BLOCKED ON PHASE 0A]`.
- **Track C (Single-Player):** Build **party-ready core interfaces from day one**: `ActorId` registry (`Player`, `Companion`, `Monster`, `Npc`), unified `TargetRef` / threat / combat interface, and 4-slot `PartyState` roster (active size = 1; ready for 3 AI companions in Phase 2).
- **Required Tests:** Unit tests for fixed-timestep tick simulation, actor registry, targeting/threat interfaces, 4-slot party bounds, pre-migration backup, inventory/gold transactions, warps, and v10→v11+ migration rollback; synthetic loopback TCP protocol tests; autotests `warp-chain.eco` and `inventory-basic.eco`; real-client NPC talk, warp, and inventory trace `[BLOCKED ON PHASE 0A]`.
- **Dependencies:** Phase 0A real-client baseline for opcode tracing; small map subset & item reference data.
- **Acceptance Criteria:** Source-side tick simulation, party-ready interfaces, pre-migration backups, and synthetic protocol tests pass without inventing unknown client packets. Once Phase 0A clears: player walks/warps across the small connected map set, opens/closes NPC talk cleanly, and persists inventory/gold/stats across relog with zero regressions on baseline tests.

### Phase 1 — Opening Story Vertical Slice *(First End-to-End Playable Milestone)*
> **Milestone goal:** Prove one complete, connected canonical opening sequence (verified airship / Fareast / Acropolis opening flow per [docs/LORE.md §6](docs/LORE.md) — never mislabeling technical test room `20013003` as canon) end-to-end before scaling: **NPC conversation → quest acceptance → combat encounter → reward → map transition → save/load**.
- **Track A (Restoration):**
  - Minimal `EcoScript` runner for opening NPC conversation, choice, flag, quest handoff, and reward.
  - Minimal quest window/board & hunt-quest acceptance/completion/turn-in (generalizing `quest.rs`/`quest_rewards.rs` beyond hardcoded `10000001`).
  - Minimal verified monster spawn, AI engage/attack/death, player attack, damage/EXP/drop/pickup, and death/revive on the opening encounter map.
  - Real-client verification of **each capability individually** (dialogue, quest UI, mob packets, reward/inventory, portal warp, relog save/load) `[BLOCKED ON PHASE 0A]`.
- **Track B (Localization):** Translate and CP932-validate **only** the opening vertical-slice UI labels, quest text, and NPC dialogue (verified against primary Japanese sources per [docs/LORE.md §6](docs/LORE.md)).
- **Track C (Single-Player):** Combat, targeting, and reward paths execute through Phase 0B's party-ready actor/threat/party interfaces; add initial `offline/data/rates.txt` multipliers.
- **Required Tests:** Vertical-slice unit tests; `opening-slice.eco` autotest covering full 6-step sequence + relog; traced real-client playthrough of the opening slice with zero unanswered opcodes `[BLOCKED ON PHASE 0A]`.
- **Dependencies:** Phase 0B tick loop, small map set, inventory/stats, party-ready interfaces; primary-source opening route & quest reference.
- **Acceptance Criteria:** A player starts fresh, follows the verified opening sequence, completes the encounter, collects rewards, transitions maps, reloads, and keeps all progress — verified in autotest and `[BLOCKED ON PHASE 0A]` on the real client.

### Phase 2 — Minimal 4-Person AI Party Prototype *(Immediately After First Vertical Slice)*
> **Why here:** Prototyping the 3 AI companions immediately after Phase 1 ensures **all future combat, quests, and story-essential dungeons (Phases 3–4) are balanced around a 4-person party** from the start instead of retrofitted later.
- **Track A (Restoration):** Verify native 2017 client actor appearance, party HUD member-state, and party-chat packet schemas via packet trace `[BLOCKED ON PHASE 0A]`.
- **Track B (Localization):** Minimal English tactical feedback strings for `/party` commands.
- **Track C (Single-Player):** Plug 3 minimal server-driven AI companions directly into Phase 0B's `ActorRegistry` / `TargetRef` / `PartyState` interfaces: follow formation, assist/attack player's target, basic heal, warp-sync across map changes, downed/revive, basic `/party focus|defensive|aggressive|regroup` controls, and minimal persistent companion state.
- **Required Tests:** AI state-machine & persistence unit tests; `party-combat.eco`, `party-warp-sync.eco`, `party-revive.eco`; traced real-client party HUD, combat, and warp session `[BLOCKED ON PHASE 0A]`.
- **Dependencies:** Phase 0B party-ready interfaces, Phase 1 verified combat loop, and native party packets `[BLOCKED ON PHASE 0A]`.
- **Acceptance Criteria:** 3 companions follow across warps, fight/assist/heal/revive autonomously, persist minimally across relogs, and provide the baseline 4-person balance target for Phases 3–4.

### Phase 3 — Core Gameplay Scaling & Early Story Regions
- **Track A (Restoration):** Scale verified Phase 1–2 systems to Up Town and adjacent early regions: full `EcoScript` converter (40 core APIs), `MobAI.xml` + region spawns, `Quests/` + `quest.csv` lifecycle, NPC buy/sell shops (`ShopDB.xml`, `0x0614`/`0x0616`/`0x0617`), and **early story-essential dungeons** tied to regional progression. Expand loaded maps incrementally per region.
- **Track B (Localization):** Translate early-region NPC scripts, shop labels, item names, and quest board entries in reviewed batches.
- **Track C (Single-Player):** Add safe Possession-request refusal handler (keeping `HyouiTarget = u32::MAX` / `HyouiPart = 255`) while preserving Possession lore references; balance `offline/data/rates.txt` and early encounters around the **4-person party**. Keep `/godmode`, `/killall`, and `/freebies` strictly flagged as **development-only tools** (plus `/unstuck` recovery).
- **Required Tests:** Converter static checks; `shop-buy.eco`, `npc-script.eco`, `hunt-quest.eco`, `combat-loop.eco`, `possession-refusal.eco`, expanded `soak.eco`; traced real-client early-region playtest `[BLOCKED ON PHASE 0A]`.
- **Dependencies:** Phase 1 vertical slice + Phase 2 minimal AI party prototype.
- **Acceptance Criteria:** Up Town, early regions, and early story-essential dungeons run stably with conversing NPCs, functional shops, multi-quest progression, safe Possession refusal, and 4-person party-balanced combat.

### Phase 4 — Main Story Chapters, Story-Essential Dungeons, Jobs, Skills & Full AI Party Polish
- **Track A (Restoration):** Skill window, skill points, `LearnSkill`, active/passive skills (`SkillDB`, `SkillList.xml`), buffs/debuffs (replacing zeroed `0x157c`), job change NPCs, 2nd jobs, rebirth (where data supports), **chapter-by-chapter SAGA 0–18 / Chronicle main-story restoration**, and **story-essential dungeons** (e.g., Ancient Ark, Infinite Corridor, chronicle climax instances; progressive chapter map loading).
- **Track B (Localization):** Translate job/skill text, story-essential dungeon text, and main-story chapters incrementally in chapter order, resolving [docs/LORE.md §7](docs/LORE.md) primary-source items before writing English dialogue.
- **Track C (Single-Player):** Rebalance story bosses and job-change gates around the **4-person party** (no MMO grind walls or multiplayer requirements); upgrade Phase 2's minimal companions to full FFXV-inspired AI (customizable roles/jobs/gear, full skill priorities, and cooldown-gated lore-safe banter).
- **Required Tests:** Skill/buff/stat derivation tests; `job-change.eco`, `skill-buff.eco`, `story-flag.eco`, `party-skill-ai.eco`; traced real-client cast/buff/job-change and story dungeon checks `[BLOCKED ON PHASE 0A]`.
- **Dependencies:** Phase 2 AI party prototype + Phase 3 scaled core gameplay; primary-source lore/script verification.
- **Acceptance Criteria:** Player changes jobs, uses skills/buffs, clears story-essential dungeons with 3 full AI companions, and advances chapter by chapter through the playable main story with persistent flags and saves.

### Phase 5 — Optional Late-Game World & Nonessential MMO Systems *(Deferred)*
> **Optional post-core work:** Only after Phases 0B–4 are stable and playable.
- **Track A (Restoration):** Remaining bulk import of non-story maps out of the 747 total, **optional non-story side dungeons**, synthesis/crafting (`SyntheseDB.xml`), pets/partners, marionettes, flying garden/castle, theater, fishing, stamps, and DEM Chip Shop (`ChipShop.xml`).
- **Track B (Localization):** Remaining bulk English translation batches (long item descriptions, optional side content, nonessential UI) with CP932/width audits (`Translation-Catalog.py check`, `Test-ClientText.ps1`).
- **Track C (Single-Player):** Optional **all-free permanent Cash Shop** (`ECOShop.xml`, missing client item IDs audited in `offline/docs/audit/cash-shop.md`, `064A/0654/0641` verified `[BLOCKED ON PHASE 0A]`).
- **Required Tests:** Content audit (`audit-content`, `scoresheet.csv`); per-system autotests (`cash-shop.eco`, dungeon/craft/pet tests); `Test-ClientText.ps1`; real-client spot checks `[BLOCKED ON PHASE 0A]`.
- **Dependencies:** Core game, story-essential dungeons, and main story playable (Phases 0B–4).
- **Acceptance Criteria:** Selected optional systems work cleanly without regressing core saves, 4-person party pacing, or loop/security invariants.
