# Eco-Reborn Solo — product requirements

[PROGRESS.md](PROGRESS.md) is the current evidence/status; [DESIGN.md](DESIGN.md) is the technical contract. This is the sole product roadmap for the private solo adaptation; the upstream [restoration plan](offline/docs/RESTORATION-PLAN.md) and [vision](VISION.md) remain historical references.

## Product

Restore the preserved 2017-08-31 Japanese ECO client (v1.239.0.1) as an enjoyable, private, fully offline point-and-click RPG. Use the existing local Rust server, Windows launcher and portable SQLite saves. Preserve verified ECO visual identity, main story, characters and lore; distinguish original canon from adaptation in [LORE.md](docs/LORE.md).

Three tracks run together within each playable slice:

| Track | Requirement |
|---|---|
| A — Original restoration | Reuse verified native events, maps, UI and data-driven mechanics. Grow one connected quest/story sequence at a time. |
| B — English localization | Translate the exact source cells/lines used by the slice, preserve tokens and CP932, verify rendering. No invented canon. |
| C — Single-player improvements | Remove Possession gameplay (keep lore), remove grind/multiplayer gates, preserve fair challenge, eventually 1 protagonist + 3 AI companions inspired by FFXV. |

No proprietary binaries/assets/music redistribution, online accounts, telemetry, network multiplayer, remote runtime services or client binary changes. Security remains fail-closed per [AGENTS.md](AGENTS.md#hard-boundaries). Source-only work is not proof that the actual client works.

## Roadmap and acceptance

Every phase's player-facing acceptance is real-client evidence **`[BLOCKED ON PHASE 0A]`** until the [client checklist](docs/PHASE-0A-CHECKLIST.md) clears. A source-tested foundation can be complete without passing that gate; the real-client tasks stay open. Every playable slice is delivered with regression tests and save/reload evidence. Do not skip directly to breadth.

### 0A — Trusted client baseline

Source security hardening, locked builds and mock/fixture tests exist. In checklist §0 order, the owner separately approves each required setup action: establish trusted reference, verify manifest and loopback endpoint, verify isolation, then approve the isolated first run and private baseline trace on native Windows. First-run completion is not a prerequisite for its own approval; capability checks in §1 follow the completed baseline as needed. Review [security instructions](offline/security/README.md) and follow the [checklist](docs/PHASE-0A-CHECKLIST.md). Install English only with separate approval; validate its rollback and display before claiming localization complete. Never bypass this gate.

### 0B — Source-only technical foundations

Complete at source level; see PROGRESS for the boundary. Use the existing 10 Hz map tick path, actor registry, party roster, targeting/threat, snapshot and migration backup facilities. Technical maps 20013003 and 10023000 are not the canonical opening sequence. Remaining live event, movement/warp, inventory and stat rendering checks belong on the 0A checklist and are performed only as needed for the first slice. Generalize existing storage and wire server-facing actions narrowly; no new architecture milestone or bulk map import.

### 1 — Opening story vertical slice (next)

Verify the exact 2017 opening route, map/NPC/quest/monster/reward IDs and dialogue evidence using [LORE.md §6](docs/LORE.md#6-opening-story-vertical-slice-anchor-phase-1). Do not equate community test quest 10000001 or technical room 20013003 with canon. Use a separate synthetic scenario if canon evidence is missing; it must be named technical, not the restored opening.

**Player acceptance:** Start fresh → talk and regain control → accept quest → complete a verified encounter → collect/turn in reward exactly once → transition to the next map → close and relog with saved state intact. Include reachable safe recovery from death/failure. English for those specific interactions fits the native UI. Record the approved source evidence and each real-client check.

The minimum implementation connects only the event/quest actions, inventory/equipment/gold/stat updates, monster actions and map transitions required for that outcome. Reuse current actor/targeting and quest lifecycle abstractions. Add only the NPC script/interpreter verbs needed now; no 40-function converter, mass translation, full combat/job system or cash shop upfront.

**Source acceptance:** One opening-slice.eco scenario (to be created), focused unit/transaction tests, no invented packet layouts and no regression in login, movement, logout or saves. Unknown packets and missing primary story evidence stay blocked with a precise validation task, not guessed. Synthetic closure is not real-client playability.

### 2 — Minimal four-person AI party (immediately after Phase 1)

Reuse the existing actor registry, threat table and four-slot roster; activate three companions only after the first slice is playable. Verify native appearance/HUD packet support before claiming native functionality. Start with formation-follow, assist/attack, basic heal, downed/revive, regroup, synchronized warps and persistent companion state. Tactical commands may be simple; no full job/gear/banter system yet.

**Acceptance:** Player and 3 companions traverse the same slice, survive a fair encounter, can recover after a companion falls, transition together, relog without lost/duplicated party state. Add English tactical feedback and deterministic party regression. Establish this four-person balance before expanding the story.

### 3 — Early story regions and core gameplay

Expand the verified systems in small connected slices, including story-essential dungeons as they arise. Add necessary NPC shops (buy/sell), script actions, quests, spawns, drops and progression. Restore only needed maps; translate their content, test each chapter boundary and balance around the party. Keep Possession fields empty and verify harmless refusal before any UI or story interaction can request it.

**Acceptance:** Each shipped region follows verified story prerequisites, opens/closes NPC actions, persists rewards and progress, and advances without MMO-only requirements or a grind wall.

### 4 — Main story, necessary jobs/skills and party polish

Restore main-story SAGA and post-SAGA/finale chapters in verified order, including story-essential dungeon instances. Add jobs, skill learning, combat effects and rebirth only as needed; expand the AI companion roles/gear/skill priorities and lore-safe original banter. Balance story bosses for a four-person party. Preserve verified Possession references without the mechanic.

**Acceptance:** Each chapter is playable and persists across relog; jobs/skills and any required dungeon are tested with the party, English is source-anchored, next-chapter entry is reachable. Finish the main story before optional content expansion.

### 5 — Optional systems (deferred)

Only after the core story is stable: remaining nonessential maps, side dungeons, crafting, pets/partners, marionettes, flying garden/castle, theater, fishing, stamps, long descriptions, cash shop (free/permanent if implemented), DEM chip shop. Multiplayer/online co-op remains out of scope, not the next project. Prioritize optional systems by actual solo enjoyment and verified supported client behavior; acceptance per selected slice.

## Solo balance targets

Initial candidates (not implemented defaults): EXP ×3, drops ×2, gold ×2, quest rewards ×2. Tune once actual encounter and party data exist; keep configurable rates in one future file, do not extrapolate from fixtures. Disable progression cheats in ordinary play; `/godmode`, `/killall`, `/freebies` are development-only. Story progression must never require Possession, another human or an online service.
