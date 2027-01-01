# Fer's Windows development environment

Read this only when executing in Fer's existing Windows/Agy workspace. Source-only Linux/cloud work uses its own scratch checkout and temporary toolchain; do not copy these paths or change the user's machine.

## Established setup

- C: is strictly read-only. Tools, cache, temporary files and Rust toolchains stay under D:\ai-tools.
- No system/user PATH, registry, global policy or settings changes. Use session-local variables only.
- Python: `D:\ai-tools\python\python.exe -B` (3.12.8; `-B` avoids bytecode writes).
- Rust: 1.101.0, `x86_64-pc-windows-gnu` (version matches CI; hosted Windows target may differ).
- `D:\ai-tools\w64devkit\bin\gcc.exe` is 32-bit and must not be used. The 64-bit GCC 16.2.0 at `D:\ai-tools\w64devkit-x64\w64devkit\bin\gcc.exe` lacks libgcc_eh.a. Keep the x64 GCC bin directory off PATH so rustc uses its own self-contained linker and libgcc_eh.a; pass CC/AR explicitly for bundled SQLite.
- Verify these paths exist before use; if the environment differs, report the discrepancy without installing or reconfiguring it.

```powershell
$env:TEMP = 'D:\ai-tools\tmp'
$env:TMP = 'D:\ai-tools\tmp'
$env:RUSTUP_HOME = 'D:\ai-tools\rustup'
$env:CARGO_HOME = 'D:\ai-tools\cargo'
$env:PATH = "D:\ai-tools\cargo\bin;$env:PATH"
$env:CC_x86_64_pc_windows_gnu = 'D:\ai-tools\w64devkit-x64\w64devkit\bin\gcc.exe'
$env:AR_x86_64_pc_windows_gnu = 'D:\ai-tools\w64devkit-x64\w64devkit\bin\ar.exe'
```

The established invocation for reviewed repository scripts when the default execution policy blocks them is `powershell -NoProfile -ExecutionPolicy Bypass -File <script>` (process only; not a global policy change). Use it only as already authorized in this workspace, never with downloaded/unknown scripts and never to skip the [client approval gates](../AGENTS.md#hard-boundaries). A policy-enforced refusal is a blocker, not a reason to weaken machine security.

See [regression-testing](../.agents/skills/regression-testing/SKILL.md) for exact test entry points. Use the paths above in commands instead of global Python/Rust where needed. Keep real-client testing stopped until [Phase 0A](PHASE-0A-CHECKLIST.md) clears.
