# Eco-Reborn Solo — technical design

Use this when changing architecture or persistence. [PRD.md](PRD.md) owns scope and order; [PROGRESS.md](PROGRESS.md) owns what is implemented/tested. Never infer real-client support from a source abstraction.

## Existing runtime, not a replacement engine

```text
Eco Reborn.exe (C# WinForms, single-instance)
  -> Start-EcoReborn.ps1 (normal user; path, integrity, loopback and firewall gates)
       -> eco-reborn.exe serve-world 17831
       -> eco-reborn.exe serve-login 17832
       -> eco-reborn.exe serve-map   17833
          -> shared offline/saves/world.sqlite
       -> eco_jp/eco.exe
       -> optional eco-window.exe
```

All services bind to 127.0.0.1. The original client stays unmodified. See [security policy](SECURITY.md), [client trust](offline/security/README.md) and [approval gate](AGENTS.md#hard-boundaries). Preserve launcher exit-code parity (3 isolation, 4 integrity, 5 elevated), private allowlisted reports and fail-closed path/integrity/firewall checks. Do not expose the services even for testing. Application firewall rules are not a sandbox.

## Simulation and protocol seam

- Reuse `main.rs::serve_with_idle_timeout` (map read timeout bounded by tick interval; elapsed-time stepping both during idle and traffic; finite idle expiry, bounded input). The accept loop remains sequential; no general multiplayer/server rewrite. Do not claim continuous autonomous combat or asynchronous TCP just because ticks exist.
- `protocol.rs::Connection` owns a `sim::Simulation` and character snapshot per connection, initializes them on map entry, synchronizes accepted movement, and resets state when the character/session changes. Keep network framing and accepted packet behavior unchanged until specific evidence warrants a change. See [protocol-evidence](.agents/skills/protocol-evidence/SKILL.md).
- `sim.rs`: 100 ms fixed-timestep accumulator (bounded catch-up), `ActorRegistry` with opaque ActorId distinct from persistent character IDs, reserved current wire player ID, ActorKind/Faction/Vitals, TargetRef, ThreatTable, PartyState (leader + 3 optional slots), PortalTable and swept-move helper. Retain compatible wire IDs; don't invent layouts for companions or new actors.
- `terrain.rs` owns walkability/map data. Only the two technical maps 20013003 and 10023000 are loaded by default. PortalTable/validate_swept_move are source helpers; verify actual route/wire behavior before using them live. Do not import the world to fix one portal.
- Simulation owns combat/actor state. Protocol translates verified requests to domain actions and domain results to confirmed packets. Store owns durable state. For Phase 1 implement only the needed action and output; no speculative feature framework.

## Durable state and migration

- Reuse `store.rs` (schema v10 at this baseline, exclusive forward migrations, foreign keys, 5-second busy timeout, integrity/type/ownership/row checks). Unknown versions and corrupt inputs fail closed.
- Existing `backup_before_migration` uses SQLite VACUUM INTO for a self-contained consistent snapshot including committed WAL data, with unique names under `<save-parent>/backups/<save-name>.v<version>.bak`. Preserve this fail-closed path; never copy a live sqlite file by itself. Verify restore, non-overwrite, rollback and path boundary when touching migrations.
- `character_snapshot` reads existing persisted progress/stats/inventory/gold as optional known values; absence is not zero or a permission to fabricate defaults. Live rendering and generalized writes are still incomplete. Reuse current validators and transactions; only add required tables/columns once the slice proves need. Preserve existing rows, legacy unknowns and character ownership.
- Quest lifecycle and reward transactions are deliberately narrow source-tested primitives; extend them to the verified quest only after reviewing their fixture-specific constraints. Ensure flags, reward state, inventory/gold/EXP and relog cannot double-grant or partially apply. Death, logout, failed action and interrupted writes preserve consistent progress.

## Native-client observations and guardrails

Existing code encodes prior interoperability assumptions (map-entry packet tail, occupied-slot semantics, login/selection reply sequence, frame handling). Preserve regression-tested bytes; consult current code/tests rather than maintaining a second packet spec here. These assumptions are not a fresh live validation of Fer's client. The [Phase 0A checklist](docs/PHASE-0A-CHECKLIST.md) specifies required verification of event open/show/close, inventory and stat rendering, speed, warp sequence, combat/quest UI and party HUD.

New wire integration requires role/direction, field evidence and expected client reaction. Unknown fields remain explicitly unverified. No guessed packets, packet-layout copying divorced from client version, or protocol/cryptography redesign. Preserve read limits, loopback binding, owner checks and privacy. Native client operations stay **[BLOCKED ON PHASE 0A]** until approved.

## Story actions and text

- Use existing `quest.rs`, `quest_rewards.rs`, `progression.rs`, `world.rs`, `starter_catalog.rs`, `content.rs` and `store.rs` before adding systems. The fixture quest/monster IDs are technical references, not an opening-canon commitment.
- The proposed small EcoScript domain runner expresses just the verified opening conversation/choice, condition/flag, quest, reward and transition actions. Extend verbs when the next playable slice needs them, not an upfront whole C# script converter. Reference source behavior independently with license/provenance; no GPL C# copy.
- English table localization uses exact source cell IDs, source archive checks, CP932 and control-token order; reviewed-batches.json pins included rows. Existing tools build staged tables; install with backup and separate approval only. Use [English localization](.agents/skills/english-localization/SKILL.md).
- Possession is lore, not a mechanic. Preserve empty native possession fields (HyouiTarget = u32::MAX, HyouiPart = 255) and verify a harmless refusal/return-to-control before enabling a relevant interaction. No guessed handler or soft-lock.

## Combat and party evolution

Phase 1: one observed encounter on a verified route. Server owns targeting, damage, cooldown, recovery and rewards; start with current actor IDs/threat and tested rules. Technical combat tests use deterministic fixtures until exact live evidence is established.

Phase 2: immediately after first playable slice, instantiate three minimal AI companions using current roster. Keep Follow/Assist/Heal/Downed/Regroup states and map sync simple. Add durable companion state only when needed, and verify native appearance/HUD capability first. Phase 3–4 balance progression, encounters and story dungeons around this party; expand roles/skills/gear and optional lore-safe banter later. Tuning values are candidate requirements in PRD, not implemented rate settings. Development-only cheats must not become the normal route through a fight.

## Verification seam

Use the [regression-testing skill](.agents/skills/regression-testing/SKILL.md) for existing Rust, synthetic loopback, Python and Windows mock entry points. Tests need no proprietary client; native play and screenshots remain separately approved. Choose one integrator for changes that cross simulation, protocol and store, and add focused tests at that seam before running broad checks. No second architecture/framework, unnecessary dependency or CI replacement just to organize the work.
