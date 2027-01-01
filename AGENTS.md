# Eco-Reborn Solo — agent instructions

Build a private offline game, not an MMORPG. Preserve the 2017-08-31 JP client (v1.239.0.1), point-and-click play and verified ECO story. Original restoration, English localization and solo improvements remain distinct tracks. Possession remains lore only; no Possession gameplay.

## Start here

Read [PROGRESS.md](PROGRESS.md) first (verified status, current slice, next action); inspect git status and only the files relevant to that slice. Read [PRD.md](PRD.md) when changing scope/order, [DESIGN.md](DESIGN.md) when changing architecture or persistence, and [LORE.md](docs/LORE.md) when restoring story. Historical upstream plans are reference, not another roadmap.

## Hard boundaries

- **No commit, push, publication or merge without explicit user approval.** Protect any pre-existing working changes; no destructive git cleanup.
- **Client and firewall gate:** Follow [Phase 0A §0](docs/PHASE-0A-CHECKLIST.md#0-phase-0a-prerequisites-security--trust-gate) and [security instructions](offline/security/README.md) in sequence. With explicit approval, perform only the next required setup step; approve the first isolated launch only after trusted-reference, integrity, single loopback endpoint and effective firewall prerequisites pass. All later gameplay/capability work remains `[BLOCKED ON PHASE 0A]` until §0 is complete; §1 checks are then individually verified as needed, not prerequisites to the first run. Stop and ask before creating a manifest, editing `eco_jp/server.lst`, running `Repair Isolation.cmd`/UAC, installing English, launching either client/launcher, or changing firewall/policy.
- **Trust:** The local manifest must come from a separate independently trusted reference with explicit user acknowledgement. Never self-approve the playable copy or regenerate to bypass a mismatch. A matching hash is not a safety certificate.
- **Runtime:** Bind only to 127.0.0.1 (Gate 17831, Login 17832, Map 17833). Only firewall repair elevates. Keep Defender/firewall enabled, no exclusions; never weaken Full enforcement, per-install scope, path/integrity checks or the exact loopback endpoint. No online services, real credentials or telemetry. No client binary patches or engine switch without demonstrated blocker and explicit approval.
- **Data:** Keep proprietary client files, music, local manifests, saves, logs, raw traces and crash dumps out of Git and uploads. Use authorized references only, no bulk asset downloads; independently implement behavior, never copy SagaECO GPL C# code into Apache code. Record data provenance/license with any permitted new file (see [NOTICE](offline/NOTICE)). Preserve diagnostics allowlist and opt-in private traces.
- **Environment:** On Fer's Windows workspace, drive C: is read-only and tools/caches/temp stay under D:\ai-tools. Read [Windows development setup](docs/WINDOWS-DEVELOPMENT.md) before executing commands there. No global PATH, registry or policy changes. Use PathSafety for script write paths; reject out-of-workspace paths, UNC/network/removable disks and reparse points. For remote/cloud work use a separate scratch checkout, not the personal game directory.

## Lean slice workflow

1. Pick the smallest player-observable outcome in PROGRESS. State its acceptance test and evidence needed before editing. Use the current source and existing interfaces; no speculative packets, plot, broad refactors, all-map import, optional MMO systems, or new dependency without a demonstrated need.
2. Implement the narrowest connected path. One integrator owns shared `main.rs`, `protocol.rs`, `store.rs` and integration decisions. Delegate only genuinely independent work (e.g. localization evidence or separate test module), with explicit file ownership, bounded context and a clear deliverable. No overlapping edits or routine swarm.
3. Run the relevant regression first; fix failure before widening. Run the existing broader verification at integration/release, not for each small edit. See [regression-testing](.agents/skills/regression-testing/SKILL.md). Source/fixture success never implies live playability. Use throwaway saves, not a player's save.
4. Update PROGRESS once with the tested commit/base, evidence, result, remaining blocker and exact next action. Retain failed/excluded tests. Prefer a concise handoff over duplicating analysis or reading the whole repository again. Report what cannot be verified and request required approvals.

Follow PRD's order: Phase 0B source foundations → first complete opening slice (Phase 1) → minimal four-person party (Phase 2) → story and core gameplay expansion. Keep development cheats out of normal progression.

## Skills — load only when triggered

These files are ordinary Markdown; they work in Codex via `.agents/skills/` and can be read explicitly in Antigravity or another agent without skill auto-discovery. Read the linked file when its trigger matches; no duplicate copies or new plugins required.

| Trigger | Skill |
|---|---|
| Packet/opcode, client event or native HUD behavior | [protocol-evidence](.agents/skills/protocol-evidence/SKILL.md) |
| Opening route, quest, dialogue, NPC, reward, portal or story flags | [quest-restoration](.agents/skills/quest-restoration/SKILL.md) |
| English text, glossary, encoding, table build or patch | [english-localization](.agents/skills/english-localization/SKILL.md) |
| Combat, monsters, progression rates or AI companions | [combat-party-balance](.agents/skills/combat-party-balance/SKILL.md) |
| Test, bug fix, build, integration or release validation | [regression-testing](.agents/skills/regression-testing/SKILL.md) |
