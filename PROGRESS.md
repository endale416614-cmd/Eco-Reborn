# Eco-Reborn — progress & handoff

Last evidence refresh: 2027-01-01. Source baseline: [main 0a07f3805491b41c8c2d2aa0bb8f3dedfa2120d9](https://github.com/ferianbagaskara/Eco-Reborn/commit/0a07f3805491b41c8c2d2aa0bb8f3dedfa2120d9) ([PR #2](https://github.com/ferianbagaskara/Eco-Reborn/pull/2), Phase 0B).
This file records observed evidence, not anticipated features. Product order lives in [PRD.md](PRD.md).

## Current milestone

| Phase | Status |
|---|---|
| 0A — Source security baseline | Complete, source/mocks only; trusted real-client baseline **pending** |
| 0B — Technical foundations | Complete, source-only; wire/UI validation outstanding |
| 1 — First canonical opening slice | Next; live acceptance **[BLOCKED ON PHASE 0A]** |
| 2 — Minimal 4-person AI party | Immediately after Phase 1 |
| 3–4 — Early regions, main story, jobs/skills, party polish | Not started at this scope |
| 5 — Optional systems | Deferred |

## Evidence at this baseline

- GitHub verify [PR run 53140264671](https://github.com/ferianbagaskara/Eco-Reborn/actions/runs/53140264671) and [post-merge main run 53141739766](https://github.com/ferianbagaskara/Eco-Reborn/actions/runs/53141739766) completed successfully. Existing workflow covers locked builds/source tests (Linux + Windows), registry/advisory checks and Windows launcher tests using mocks/inert fixtures.
- Independently reran `python -B offline/tools/Test-Source.py` with Rust 1.101.0 in a separate Linux checkout: **156 passed, 0 failed, 10 external-reference tests explicitly filtered**. Test-Source lists the excluded names; no external game data downloaded.
- Neither CI nor these tests launches the original client or operates a real Windows firewall. The client's provenance, actual rendered behavior, English installation and native host isolation have not been verified by this evidence. Historical upstream play descriptions are not current-client confirmation.

| Area | Actual implementation / open boundary |
|---|---|
| Gate/Login/Map, login/slots/create/select, map entry, position and basic movement | Existing source/loopback prototype; current live client unknown. Technical maps 20013003 and 10023000 only; not a restored opening route. |
| Tick and simulation | `main.rs::serve_with_idle_timeout` advances map ticks during idle/traffic; still handles one accepted connection at a time. `protocol.rs::Connection` owns simulation, snapshot, character lifecycle. |
| Actors, party and movement | `sim.rs`: ActorRegistry reserves current player ID, TargetRef, ThreatTable, PartyState capacity 4, tick accumulator, PortalTable and swept movement helpers. Solo roster integration and reset/synchronization tested; portal and swept checks **not** fully wired into live packet path; no active companion AI. |
| Save safety | `store.rs::Store::open` migrates existing v1–v9 saves to v10 with unique consistent SQLite VACUUM INTO backup under the save directory's backups subfolder; WAL, non-overwrite and failure tests. `character_snapshot` reads existing data into map session. Current snapshot is not generalized gameplay writes or rendered inventory/stats. |
| Quest, monster, EXP and reward | Existing narrowly scoped CLI/test primitives in world.rs, quest.rs, quest_rewards.rs, progression.rs, starter_catalog.rs and store.rs. Not a full live encounter or story system. NPC/event wire fallback remains event_unavailable; inventory end marker and level-1 stat behavior remain. |
| English | Reviewed pinned UI/item batches exist; source catalog and builder can be reused. Installed/rendered English, exact opening quest/dialogue, fonts and widths unverified. |
| Security | Manifest, isolation, standard-user launcher, path and privacy checks retained; patched bundled SQLite in Cargo.lock. Actual trusted native run still on the owner-approved checklist. |

## Next slice: one opening sequence

**Immediate preferred next action: complete owner-approved Phase 0A setup.** Request the next approval in [checklist §0](docs/PHASE-0A-CHECKLIST.md#0-phase-0a-prerequisites-security--trust-gate): establish independent source trust → manifest → verify playable copy and loopback endpoint → approve repair and confirm isolation → separately approve isolated first run and baseline report. Do not mark any gate complete on the strength of an antivirus report or file hash alone. Each gated step requires its explicit approval; first-run completion is not a prerequisite to its own approval. Then proceed to the relevant Phase 1 capability checks, not every later capability at once.

**Only while waiting on the owner/evidence: optional narrow source-only task** (actual capability work stays [BLOCKED ON PHASE 0A]):
1. Read [quest-restoration](.agents/skills/quest-restoration/SKILL.md), [protocol-evidence](.agents/skills/protocol-evidence/SKILL.md) and [LORE.md §6](docs/LORE.md#6-opening-story-vertical-slice-anchor-phase-1). Identify the exact opening route evidence needed; record unresolved map/NPC/quest/reward/monster IDs rather than assigning arbitrary ones. No external protected content fetch.
2. Trace the existing event → quest → combat/reward → warp → relog seams. Choose the **first missing source-verifiable interaction** needed for that route, not a new whole system. Reuse the current snapshot, simulation and quest/store code. Before editing, state one failing focused regression and the minimum source change; wire a protocol change only when packet evidence supports it. Otherwise validate a synthetic domain path independent of wire bytes.
3. Integrate narrowly toward PRD Phase 1 acceptance. Introduce one throwaway-save opening scenario when the required mechanics exist. A synthetic technical scenario must stay labelled synthetic; no story-restored claim.
4. Once the owner separately clears the client gate, verify those exact interactions in native order, resolve real-client blockers, then complete the opening slice **before** moving to the minimal companion prototype. Keep the four-person architecture, not full party features, in Phase 1.

Current blocker: exact 2017 opening route/IDs/text and native event/quest/combat/inventory/warp behavior are unconfirmed. Owner-approved native setup is the priority; optional source-only work can establish a narrow tested seam while waiting, but cannot resolve missing live evidence by guessing.

## Update format (one compact entry per integrated slice)

Replace the current milestone/evidence/next-action sections with the latest verified facts and keep a short prior-evidence reference if needed. Avoid a running transcript or per-agent diary.

- **Base / candidate:** commit or tested staged tree, changed files.
- **Outcome:** actual player-visible behavior (or explicitly source-only behavior), track A/B/C.
- **Verification:** command + result, evidence class (source / synthetic loopback / native client), excluded tests and failures.
- **Open:** one blocker or remaining acceptance item, required user approval; **Next:** exact smallest action and expected test.
- Update a product/design document only for a genuine decision; do not duplicate status across docs. No commit/push/PR/merge without owner approval; never include raw local evidence or sensitive data.
