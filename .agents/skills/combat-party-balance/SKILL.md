---
name: combat-party-balance
description: Use for combat, monster AI, encounter tuning, progression rates or four-person companion behavior.
---

# Balance around playable slices

1. Read current [PROGRESS](../../../PROGRESS.md), [PRD](../../../PRD.md) and the simulation/save sections of [DESIGN](../../../DESIGN.md). Keep Phase 1 to one verified encounter using the existing ActorRegistry, TargetRef, ThreatTable, PartyState and current tick; do not add companions or wide content before a playable opening.
2. Model the smallest action with explicit actor ID, map, valid target/range, cooldown and result. Reuse world/progression/stats/quest rewards and store constraints. Track documented data provenance; unknown formulas or packet layouts stay unverified. Use [protocol-evidence](../protocol-evidence/SKILL.md) for native integration.
3. Test deterministic success/failure, ownership/target validity, death/revive, one-time reward, interrupted state, relog and tick bounds. Compare player time-to-kill, risk, recoverability and reward pacing in the current encounter against the solo goal; rate candidates in PRD are hypotheses, not existing settings. No cheat-assisted acceptance, forced grind or Possession.
4. Immediately after first playable opening (Phase 2), reuse the roster for three minimal server-driven companions: follow, assist, heal, regroup, down/revive, same-map/warp sync and persisted identity/state. Verify native appear/HUD acceptance first. Tune the same encounter for a four-person party; defer gear/jobs/complex skills/banter to proven later needs.
5. Run the focused simulation/reward/persistence tests, then one applicable scenario. Approved native play is **[BLOCKED ON PHASE 0A]** until security/approval gates pass; report synthetic pacing separately from human experience.

Done when the bounded encounter/party behavior has measurable, repeatable source evidence and the specified native tests are independently accounted for; record the one remaining playtest if blocked. Expand regions only after the current slice and party milestone pass.
