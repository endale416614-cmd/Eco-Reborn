---
name: regression-testing
description: Use for bug fixes, source tests, builds, integration checks and release verification.
---

# Tight verification loop

Read [PROGRESS](../../../PROGRESS.md) and [AGENTS boundaries](../../../AGENTS.md#hard-boundaries). Use the existing toolchain; on Fer's Windows workspace read [Windows setup](../../../docs/WINDOWS-DEVELOPMENT.md) first. All paths below are relative to repo root unless stated.

1. Select one failing test for the changed behavior. Prefer the existing test module and smallest fixture; avoid rebuilding all targets per edit. For Rust, use the exact test name or a narrow module filter:

   ```text
   cargo test --locked --release --manifest-path offline/Cargo.toml <test-filter>
   ```

   Confirm the test count is nonzero; choose a source-only test, not one of Test-Source.py's external-reference tests. For translation or debug tools, use a targeted synthetic Python unittest file, for example:

   ```text
   python -B -m unittest discover -s offline/tools/tests -p test_translation_catalog.py -v
   python -B -m unittest discover -s offline/tools/debug -p test_eco_debug.py -v
   ```

2. Run the nearest existing integration path when touching domain/wire/save seams. Build release once when needed, then run the targeted scenario from `offline/` using the built executable (`./target/release/eco-reborn` on Linux, `./target/release/eco-reborn.exe` on Windows):

   ```text
   cargo build --locked --release --manifest-path offline/Cargo.toml
   cd offline
   ./target/release/eco-reborn autotest tests/scenarios/smoke.eco
   ```

   See [scenario commands](../../../offline/tests/scenarios/README.md) and [audit/bot tools](../../../offline/tools/tests/README.md). Use throwaway saves, spare loopback ports and no trace by default. Do not use my-character.eco or a real save without separate approval. For a new action, extend one existing scenario or add a narrowly named one. A raw packet assertion cannot substitute for a domain outcome or for rendered play.

3. Before integration, run broader existing checks applicable to the diff. At release/approval stage use the existing [verify workflow](../../../.github/workflows/verify.yml) as authority. No CI redesign required. Rust/CI:

   ```text
   cargo build --locked --release --manifest-path offline/Cargo.toml
   python -B offline/tools/Test-Source.py
   python -B offline/tools/Check-Dependencies.py
   ```

   The dependency check needs network; never mark a failed query as clean. Test-Source lists exact excluded external-reference tests (currently 10). Full reference-data tests require separately authorized fixtures; never download game assets to make a suite pass. Keep failures and exclusions visible.

   Launcher/path/security changes: existing Windows mock/inert suites `Test-RebornIsolation.ps1`, `Test-RebornLauncher.ps1`, `Test-ClientIntegrity.ps1`, `Test-Diagnostics.ps1`; compile with `offline/launcher/build.ps1 -Check`, then `Test-DesktopLauncher.ps1` (fake sessions). These use PowerShell 5.1 on Windows in CI; mocks elsewhere are not native verification. Never modify real firewall rules during automated tests. Run the targeted script before the complete launcher checks.

   Docs-only change: verify local links, skill frontmatter/name, consistency with source, git diff --check and a docs-only diff. Reuse source evidence from the unchanged base without rerunning full CI after each prose edit.

4. Real-client actions remain **[BLOCKED ON PHASE 0A]**, with separate approvals. Only [the checklist](../../../docs/PHASE-0A-CHECKLIST.md) can close native acceptance. Do not use launcher bypasses, admin game launch or private traces as shared test artifacts.

5. Inspect git status and diff, record exact base/candidate, tests and counts (including failures/exclusions), evidence class, unverified native behavior and next action in PROGRESS. One integrator owns acceptance. Stop before commit/push/PR/merge absent explicit user approval.

Done when the narrowly changed behavior passes its regression, related existing checks pass or blockers are stated, and the evidence is classified honestly.
