# Agent & Developer Guidelines (`AGENTS.md`)

Concise operating rules for AI agents and developers working on **Eco-Reborn (Solo Edition)**.

---

## 1. Project Identity & Hard Rules

- **Goal:** Private, fully offline, single-player adaptation of Emil Chronicle Online (2017-08-31 JP client, `eco.exe` v1.239.0.1).
- **Do not** rebuild the client, patch client binaries, or switch engines without a demonstrated blocker and explicit user approval.
- **Do not** commit, push, publish, or merge without explicit user approval.
- **Do not** add copyrighted client files, music, local integrity manifests, saves, logs, crash dumps, or raw packet traces to Git.
- **Incremental vertical-slice rule:** Follow the unified roadmap in [PRD.md](PRD.md) (extending [offline/docs/RESTORATION-PLAN.md](offline/docs/RESTORATION-PLAN.md)). In Phase 0B validate only a **small connected technical test map set** (`20013003`, `10023000`, distinct from canonical opening-story locations) + **party-ready core interfaces**; build the **Phase 1 canonical opening story vertical slice** before scaling; prototype the **minimal 4-person AI party in Phase 2** so Phases 3–4 (including story-essential dungeons) balance around the party; do **not** bulk-import all 747 maps or build optional Phase 5 MMO systems prematurely. Treat chat cheats (`/godmode`, `/killall`, `/freebies`) strictly as **development-only tools**.
- **Three tracks & Phase 0A gate:** Keep **Track A (Original Restoration)**, **Track B (English Localization)**, and **Track C (Single-Player Improvements)** clearly separated. Treat every step requiring real-client verification as **`[BLOCKED ON PHASE 0A]`** until the client baseline is completed.
- **Canon vs. design:** Always distinguish verified ECO canon ([docs/LORE.md](docs/LORE.md)) from new single-player design decisions. Keep Possession gameplay disabled while preserving its historical lore role.

---

## 2. Windows Environment Rules (Mandatory)

- **Drive `C:` is strictly read-only.** Keep all tools, caches, temp files, and Rust toolchains under `D:\ai-tools`.
- **Do not modify system/user `PATH`, registry, or global settings.** Use session-local environment variables only.
- **Python:** Use `D:\ai-tools\python\python.exe -B` (Python 3.12.8; `-B` avoids bytecode writes).
- **Rust (`1.101.0`, `x86_64-pc-windows-gnu`, matching CI):**
  `D:\ai-tools\w64devkit\bin\gcc.exe` is 32-bit (do not use). `D:\ai-tools\w64devkit-x64\w64devkit\bin\gcc.exe` is 64-bit GCC 16.2.0 and lacks `libgcc_eh.a`. Keep `w64devkit-x64\bin` **off** `PATH` so `rustc` uses its own `self-contained` linker/`libgcc_eh.a`, and pass `CC`/`AR` explicitly for bundled SQLite (`cc-rs`):

```powershell
$env:TEMP = 'D:\ai-tools\tmp'
$env:TMP = 'D:\ai-tools\tmp'
$env:RUSTUP_HOME = 'D:\ai-tools\rustup'
$env:CARGO_HOME = 'D:\ai-tools\cargo'
$env:PATH = "D:\ai-tools\cargo\bin;$env:PATH"
$env:CC_x86_64_pc_windows_gnu = 'D:\ai-tools\w64devkit-x64\w64devkit\bin\gcc.exe'
$env:AR_x86_64_pc_windows_gnu = 'D:\ai-tools\w64devkit-x64\w64devkit\bin\ar.exe'
```

- **PowerShell scripts:** Default execution policy blocks unsigned `.ps1` files; invoke per-process via `powershell -NoProfile -ExecutionPolicy Bypass -File <script>` without changing system policy.

---

## 3. Security Boundaries (Non-Negotiable)

- **Loopback only:** Services bind strictly to `127.0.0.1` (`17831` Gate, `17832` Login, `17833` Map). Never expose services beyond loopback.
- **Client integrity gate:** `offline/security/client-integrity.local.json` must come from a separate, independently trusted reference via `offline/tools/New-ClientIntegrityManifest.ps1` with explicit user acknowledgement. **Never** self-approve an unknown binary, hash the playable `eco_jp` as its own baseline, or regenerate a manifest to bypass a mismatch.
- **Least privilege:** Only `Repair Isolation.cmd` requests UAC. Never run `eco.exe` or `Eco Reborn.exe` as Administrator. Never disable Windows Firewall, Defender, or add antivirus exclusions.
- **Approval gates — stop and ask before:** creating a client integrity manifest, editing `eco_jp/server.lst`, running `Repair Isolation.cmd`/UAC, installing the English patch, launching `eco.exe`/`Eco Reborn.exe`, or modifying firewall/policy settings.
- **Privacy & credentials:** No real account credentials. Preserve `diagnostics.rs` / `diagnostics.ps1` allowlist filtering (no names, tokens, IPs, paths, or raw client data in reports). Keep packet tracing opt-in only.
- **Path safety:** Use `PathSafety.ps1` (`Assert-OfflineSafePath`) for runtime/script write paths; reject reparse points, junctions, symlinks, UNC/network drives, and out-of-workspace writes.

---

## 4. Coding Conventions

- **Rust (`offline/src/`):** Edition 2021, MSRV `1.89`, CI-pinned `1.101.0`, always use `--locked`. Keep dependencies minimal and auditable via `Check-Dependencies.py`. Prefer data-driven systems over hand-coded content; do not copy SagaECO C# source code (data files belong in `offline/data/` with license notices). Design actor identity, targeting, threat, combat, and party interfaces for 1 player + 3 AI companions from Phase 0B.
- **SQLite saves (`store.rs`):** Forward-only additive migrations inside `TransactionBehavior::Exclusive`; take a pre-migration backup once live wiring begins (Phase 0B); validate types/FKs strictly; add rollback/corruption tests for every migration.
- **C# launcher (`offline/launcher/`):** .NET Framework 4 `csc.exe`, generic non-leaky error dialogs, preserve exit code parity (`3` isolation, `4` integrity, `5` elevated) with `Start-EcoReborn.ps1` and `LauncherChecks.cs`.
- **Translations (`offline/translations/`):** Tie every English string to its exact Japanese source cell, validate CP932 encoding and token parity via `Translation-Catalog.py check`, keep originals backed up via `Install-English.ps1`.
- **Docs & code alignment:** Keep `TODO` markers explicit for unverified protocol behavior or known limits.

---

## 5. Verification Requirements

Run relevant checks before claiming any change is complete, and report **excluded or untested coverage honestly**:

```powershell
# Dependency integrity (requires network; fail-closed)
D:\ai-tools\python\python.exe -B offline/tools/Check-Dependencies.py

# Rust server build & source-only tests (with session-local env vars from Section 2)
cargo build --locked --release --manifest-path offline/Cargo.toml
D:\ai-tools\python\python.exe -B offline/tools/Test-Source.py
# Note: 10 external-reference tests require separately supplied research/SagaECO data.

# C# launcher build & self-checks
powershell -NoProfile -ExecutionPolicy Bypass -File ./offline/launcher/build.ps1 -Check

# Windows PowerShell verification suites (mocks & inert fixtures only)
powershell -NoProfile -ExecutionPolicy Bypass -File ./offline/tests/Test-RebornIsolation.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File ./offline/tests/Test-RebornLauncher.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File ./offline/tests/Test-ClientIntegrity.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File ./offline/tests/Test-Diagnostics.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File ./offline/tests/Test-DesktopLauncher.ps1
```

For gameplay/packet changes: add or update an autotest scenario in `offline/tests/scenarios/*.eco`, run `eco-reborn autotest`, and (once Phase 0A real-client baseline clears) verify with one traced real-client session via `eco_debug.py trace`.

---

## 6. Efficient AI Workflow

1. Batch independent file reads, searches, and verification commands in parallel.
2. Check current phase status in [PRD.md](PRD.md) and `offline/src/` before proposing edits; do not rely on stale notes.
3. Prefer reading existing helper tools (`eco_debug.py`, `tools/tests/run.py`, `Test-Source.py`) over inventing ad-hoc scripts.
4. Do not scale beyond the current milestone until its real-client capability checks (or documented mock/autotest equivalents while Phase 0A is pending) pass.
5. Keep responses concise, cite exact file paths/symbols, verify `git status --short --branch` after edits, and stop immediately at approval gates or genuine blockers.
