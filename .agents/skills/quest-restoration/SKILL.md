---
name: quest-restoration
description: Use for opening routes, quest lifecycle, NPC dialogue/choices, rewards, story flags or portal restoration.
---

# Restore a playable quest slice

1. Read current [PROGRESS](../../../PROGRESS.md), the phase in [PRD](../../../PRD.md) and [LORE §6–7](../../../docs/LORE.md#6-opening-story-vertical-slice-anchor-phase-1). Select one connected player outcome. Record map/NPC/quest/monster/reward IDs, prerequisites, dialogue references and next destination with versioned authorized provenance. A missing primary source is an explicit blocker. Technical room 20013003, community fixture 10000001 and current default spawn do not establish canonical opening.
2. Trace the needed path through existing event handler, sim/terrain, quest.rs, quest_rewards.rs, progression.rs and store.rs. Use current validators and fixture-bound contracts; generalize only the required boundary. Do not build an entire script converter, import massive catalogs or create an invented story. Keep original restoration, English and solo design separate; a synthetic test scene is labelled synthetic.
3. Specify acceptance: open/close NPC UI without soft-lock, accept only eligible quest, complete a validated action, turn in once, update reward and story flag atomically, transition to valid destination, relog with progress. Include refusal/duplicate/failed-write checks. Use the protocol skill for each new wire dependency. If native fields or canon are unknown, implement/test only independent domain seams until evidence is obtained.
4. Translate only needed exact strings via [English localization](../english-localization/SKILL.md), and adapt only required solo blockers (Possession disabled, lore preserved). Observe the licensing boundary in [NOTICE](../../../offline/NOTICE); keep original client content private and independent source code separate.
5. Extend a scenario under `offline/tests/scenarios/` with throwaway state once the required operations exist. Use [regression-testing](../regression-testing/SKILL.md). Run approved real-client acceptance only after [Phase 0A](../../../docs/PHASE-0A-CHECKLIST.md); no guessed final verification.

Done for a playable slice only when both source regression and approved native end-to-end acceptance pass. Otherwise mark the specific domain seam source-tested and carry missing evidence + next action into PROGRESS.
