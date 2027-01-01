# Technical Design Document (DESIGN) — Eco-Reborn (Solo Edition)

> **Status:** Revised draft for review (2027-01-01). Grounded in audited code at commit `200b315`.
> **Guiding rule:** Preserve the 2017 Japanese `eco.exe` (v1.239.0.1) client and local SQLite saves. Do not switch engines or patch client binaries without a demonstrated blocker and explicit approval. All real-client packet checks below are **`[BLOCKED ON PHASE 0A]`** until the client baseline is completed.

---

## 1. System Architecture

```text
Eco Reborn.exe (C# WinForms, single-instance mutex)
  └─► Start-EcoReborn.ps1 (standard-user wrapper; path/integrity/firewall checks; reports)
        ├─► eco-reborn.exe serve-world 17831  (Gate: auth + server list -> 127.0.0.1:17832)
        ├─► eco-reborn.exe serve-login 17832  (Login: auth + char CRUD/select -> 127.0.0.1:17833)
        ├─► eco-reborn.exe serve-map   17833  (Map: tick simulation, packets, world state)
        │       └── all 3 share ──► offline/saves/world.sqlite (busy_timeout=5s)
        ├─► eco_jp/eco.exe (2017-08-31, firewalled off non-loopback via Set-RebornIsolation.ps1)
        └─► offline/target/eco-window.exe (borderless watch helper, optional)
```

### Runtime Evolution & Small-Map Scope (Phase 0B)
Today, `offline/src/main.rs:530` runs a **single-threaded sequential blocking loop** (`for stream in listener.incoming()`), handling one connection at a time with 120 s socket timeouts. In **Phase 0B**:
- Evolve `serve-map` into a **tick-driven loopback simulation loop** (fixed-timestep tick at ~100 ms / 10 Hz decoupled from TCP I/O) while keeping `serve-world` and `serve-login` lightweight on `127.0.0.1`.
- Load **only a small connected technical test map set** (`20013003.map` GM/start room + `10023000.map` Up Town hub, plus 1–2 adjacent maps) — explicitly distinguished from canonical opening-story locations ([docs/LORE.md §6](docs/LORE.md)). Expand maps progressively per chapter/region; keep story-essential dungeons in Phases 3–4 and defer non-story bulk 747-map loading to **Phase 5**.
- Replace hardcoded `PLAYER_ACTOR_ID = 16` (`map.rs:15`) immediately with a **party-ready actor registry** (`offline/src/sim.rs`, see §3).

---

## 2. Original 2017 Client Limitations & Mitigations

Every constraint below was verified in the repository source audit:

| Constraint / Drift | Source Evidence | Mitigation |
|---|---|---|
| Proprietary `eco.exe` (no source, no binary patches) | `README.md`, `SECURITY.md` | Drive behavior through server packets + reversible data tables; UI/HUD and point-and-click input stay native. |
| `0x01ff` Mode2 tail diverges from 2017 EcoServerEmulator | `offline/src/map.rs:289-299, 524-563` | Keep observed reader order (byte array 4th var, `Unknown9..13`, `ShowTinyIcon`, `DailyDungeonCleared`, `Unknown_[4]`). |
| `0x0028` slot marker requires `0xFF` (occupied) / `0x00` (empty) | `offline/src/protocol.rs:931-933` | Preserve current byte semantics. |
| `0x002a` sends `character_id = 0`; `0x00dd` requires status `1` | `offline/src/protocol.rs:469-495` | Rely on prior `0x00a7` selection; return `[1, 1, 0]` on `0x00dd`. |
| Full 16-byte zero padding on aligned encrypted frames | `offline/src/protocol.rs:1103-1108` | Keep `padding_accepted` range `0..=16`. |
| Unverified map-load speed `420`, mob actor schema, quest UI, and party HUD packets | `map.rs:54-57`, `world.rs:171` | Confirm individually via traced real-client sessions (`eco_debug.py trace`) **`[BLOCKED ON PHASE 0A]`** before scaling. |
| Destination-only movement validation | `protocol.rs:592` | Add swept collision/bounds checks in Phase 0B tick simulation. |
| Possession UI remains visible in `eco.exe` | `map.rs:272-285` | Keep `HyouiTarget = u32::MAX`, `HyouiPart = 255`; refuse possession opcodes cleanly with an English message so the client never locks. |
| Localization limits: CP932, fixed UI widths, `strtable.csv` parse boundary after line 419, hardcoded `eco.exe` strings, baked image text | `offline/translations/README.md`, `Build-EnglishUi.py` | Keep English strings CP932-safe and within UI width limits; document untranslatable strings honestly. |

---

## 3. Party-Ready Core Interfaces, Combat & 4-Person AI Party

### Designed Into Core From Phase 0B (No Rewrites Later)
Even though the minimal AI-party prototype activates in **Phase 2** (and full polish lands in **Phase 4**), **Phase 0B** establishes three small, clean abstractions in `offline/src/sim.rs` so Phase 1 combat and Phases 3–4 scaling never assume a single player:

1. **Actor Identity (`ActorRegistry`):** Replaces `PLAYER_ACTOR_ID = 16` with opaque `ActorId(u32)` entries carrying:
   - `ActorKind::{Player, Companion, Monster, Npc}`
   - `Faction::{Party, Hostile, Neutral}`
   - Map ID, tile position, direction, speed, vitals, status/buffs, and visibility scope.
2. **Targeting, Threat & Combat Interface:** Every combat action (`Attack`, `SkillCast`, `ApplyDamage`, `ApplyHeal`, `Downed`, `Revived`) accepts `source: ActorId` and `target: TargetRef` (`Actor(ActorId) | Ground { map_id, x, y }`). Monsters maintain a generic `ThreatTable` keyed by `ActorId` (never hardcoded to "the player") so taunts, aggro transfers, and companion assists work natively when Phase 2 plugs in.
3. **4-Slot Party Roster (`PartyState`):** Holds `leader: ActorId`, `companions: [Option<ActorId>; 3]`, and `tactic: PartyTactic`. Phases 0B–1 populate `[None, None, None]` (effective party size = 1); Phase 2 fills the 3 slots with minimal AI companions so Phases 3–4 are balanced around the 4-person party.

### Phase 1 — Vertical Slice Combat
- **Authoritative server tick:** Monster positions, aggro, chase, leash, attack cooldowns, buff durations, and respawn timers run on `serve-map`'s tick loop.
- **Vertical slice first (Phase 1):** Verify spawn/appear/attack/damage/death/EXP/drop packets on a single canonical opening encounter **`[BLOCKED ON PHASE 0A]`** before scaling regional `Spawns/` (242 files, 4,421 spawns) and `MobAI.xml` in Phase 3.
- **Data-driven rules:** SagaECO `StatusFactory` and damage/hit/crit formulas re-implemented in Rust (no C# code copied), scaled by `offline/data/rates.txt`. Death revives safely at home point.

### Phase 2 (Minimal Prototype) & Phase 4 (Full Polish) — Four-Person AI Party
> Packet schemas for PC/Partner appearance on companions, native party HUD updates, and party-chat bubbles must be trace-verified **`[BLOCKED ON PHASE 0A]`** before live client integration.

- **Phase 2 Minimal Prototype (immediately after Phase 1):** 3 persistent server-driven companions plugging into `sim.rs` (`FollowFormation`, `EngageAssist`, basic heal, warp-sync, downed/revived, basic `/party focus|defensive|aggressive|regroup` controls) so all Phases 3–4 combat, quests, and story-essential dungeons are balanced around a 4-person party.
- **Phase 4 Full FFXV-Inspired Polish:** Customizable Tank / Healer / DPS / Support roles, jobs, gear, full `RoleSkillPriority` (Heal/Revive → Taunt/Guard → Buff → DPS skill → Basic attack), `/party skills on|off`, `/party banter on|off`, and cooldown-gated lore-safe contextual banter lines via native party/local chat.

---

## 4. Save / Load Architecture (`offline/src/store.rs`)

- **Current state:** Bundled `rusqlite`, `SCHEMA_VERSION = 10`, `PRAGMA foreign_keys = ON`, `busy_timeout(5s)`. Every open runs `PRAGMA quick_check`, `PRAGMA foreign_key_check`, and strict row/type validation; migrations run inside `TransactionBehavior::Exclusive`.
- **Current gap:** Live `protocol.rs` reads/writes only v1–v2 tables (`account`, `character`). Tables v3–v10 are CLI/test-only today.
- **Forward-only evolution:**
  1. **Automatic pre-migration backup:** Copy `world.sqlite` to `offline/backups/world-v<old>-<timestamp>.sqlite` before any upgrade (atomic write, verify copy).
  2. **Phase 0B live wiring:** Generalize v3–v10 tables (additive v11+ migration removing hardcoded `job=0` / `map_id=20013003` / `item_id=60060000` single-fixture limits) while keeping strict validation and rollback tests.
  3. **Additive future tables:** `character_flag` (Phase 1+ story/EcoScript), `companion` (Phase 2 minimal prototype, expanded in Phase 4), `character_skill` / `character_buff` (Phase 4).
  4. **Fail-closed safety:** Unknown `user_version` or failed integrity checks abort without modifying the save file.

---

## 5. UX, Progression, Quest & Optional Systems Architecture

- **Launcher & Display UX:** Single-instance `Eco Reborn.exe` runs `Start-EcoReborn.ps1` hidden, waits for `ECO_LAUNCHER_CLIENT_STARTED`, hides splash, and maps exit codes `3` (isolation), `4` (integrity), and `5` (elevated launch) to generic actionable dialogs. `offline/launcher-settings.txt` toggles `borderless` (`eco-window.exe`) vs. `windowed`.
- **Diagnostics & Privacy:** Session reports (`offline/reports/session-<guid>.txt`) import only allowlisted `ECO_EVENT` lines (max 2,000) — never credentials, names, IPs, paths, or raw client data. Opt-in packet tracing requires `research/local-trace/ENABLED`.
- **Progression, Rates & Dev-Only Tools:** Plain-text `offline/data/rates.txt` (`key = value`) controls solo/4-person party multipliers (default: EXP ×3, drops ×2, gold ×2, quest rewards ×2) without rebuilding. Chat cheats (`/godmode`, `/killall`, `/freebies`) are strictly **development-only tools**, not player progression features.
- **Quest & NPC Architecture (`EcoScript`):** Minimal interpreter first for the Phase 1 canonical opening vertical slice; scale to the C#→EcoScript converter (40 core APIs) in Phase 3, keeping English dialogue anchored to exact Japanese source text and matching item/NPC names to client tables.
- **Story-Essential vs. Optional Systems:** Story-essential dungeons (e.g., Ancient Ark, Infinite Corridor, chronicle climax instances) stay in **Main Story Restoration (Phases 3–4)**. Deferred optional systems (**Phase 5**): free permanent Cash Shop (`ECOShop.xml`, price `0`, time limits stripped, missing IDs audited), DEM Chip Shop (`ChipShop.xml`), remaining non-story maps of the 747 total, optional side dungeons, crafting, pets/partners, marionettes, flying garden, theater, and fishing.
