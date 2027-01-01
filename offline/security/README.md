# Before running a game client

**A public source repository is not a safety certificate for a separately obtained game client.**
The original ECO client is not included, downloaded, or tested by this project. There is no verified publisher
checksum provided here. Do not start an unknown executable just because it is named `eco.exe`.

## Establish a reference first

You need an independently trusted, legally obtained reference copy. Examples of evidence are your own previously
verified original archive or hashes authenticated through a source you independently trust. A checksum posted next
to an unknown download, a clean antivirus result, or a second copy of the same unknown download is not proof of
publisher authenticity. This project cannot establish that trust for you.

1. Keep that reference in a separate folder, outside the playable `eco_jp` tree. Scan it with your security software.
   Do not disable Defender or add exclusions. If you cannot establish its provenance, stop: do not create a manifest
   merely to bypass the launch gate. Consider an isolated test machine/environment; no particular VM product is required.
2. From a **normal, non-administrator** PowerShell window, explicitly create a local reference manifest:

   ```powershell
   powershell -NoProfile -File offline/tools/New-ClientIntegrityManifest.ps1 `
     -TrustedReferenceRoot "D:\TrustedReference\eco_jp" `
     -Provenance "Describe the independently verified source and verification date" `
     -AcknowledgeTrustedSource
   ```

   The path is an example, not a download source. The tool refuses the playable client folder, requires your trust
   acknowledgement, and refuses to overwrite an existing baseline. It does not copy or run any reference files.
3. Put your corresponding playable copy at `eco_jp`. Keep the generated
   `offline/security/client-integrity.local.json` private and protected from changes. It is ignored by Git.
4. Verify without starting any game or altering firewall settings:

   ```powershell
   . ./offline/ClientIntegrity.ps1
   Assert-OfflineClientIntegrity -ClientRoot (Join-Path $PWD 'eco_jp')
   ```

The launcher checks the baseline before any server starts and again just before the client starts. Missing or changed
code, added code, malformed manifests, path traversal, and reparse-point/junction/symlink paths fail closed.
After a mismatch, restore from the trusted reference and investigate. **Do not replace the baseline with hashes of the
suspicious copy.** A deliberate authorized binary update needs new independent verification; preserve the old
reference and baseline for comparison rather than silently regenerating them.

## What the manifest covers

It inventories executables, DLLs and common script/installer formats recursively, plus files beginning with the PE
`MZ` marker even if renamed. Every listed file receives a SHA256 hash. No vendor hash is invented or bundled.
The checks are an integrity comparison, **not malware detection, signature validation, or authentication**.

Game assets, normal data archives, `eco.ini`, and `server.lst` are not authenticated by this code manifest. Those
files can still contain dangerous data for an old client to parse. `server.lst` is separately constrained to the
one loopback endpoint. The optional English patch has its own reviewed source-archive checks; it changes data,
not executable code, so it does not require re-baselining the code manifest.

A malicious client could start a different program, access your files, or exploit an old runtime. Application-specific
firewall blocks do not sandbox those capabilities. A process running as your own user can modify the manifest or
race a path/hash check. There is no claim to resist a hostile administrator or same-user process. Keep the workspace
on a private fixed local disk, not a network/mapped/removable drive or an untrusted shared/writable folder, and keep backups separately.

## Firewall repair and least privilege

Only `Repair Isolation.cmd` requests UAC. The normal launcher refuses an elevated game session. Repair validates the
client and paths before touching rules and requires Domain, Private and Public profiles already enabled with no disabled interfaces or policy-disallowed local rules. ActiveStore must report Full enforcement for every rule. It never disables the
firewall, Defender, or adds antivirus exclusions.

Repair creates a second complete blocking rule set and verifies it in ActiveStore before replacing any old managed
rules. If staging fails, original rules remain. If replacement fails, staged blocks remain. Other checkouts and stale moved-folder rules remain protected; cleanup is limited to the current installation. Successful retry is
idempotent; a failed repair may leave extra blocking rules, not a falsely reported success. Paths with spaces,
apostrophes or `&` are passed as file arguments rather than interpolated PowerShell commands.

`Status` must pass before normal launch. To inspect from PowerShell:

```powershell
powershell -NoProfile -File offline/Set-RebornIsolation.ps1 Status
```

`Disable` is an explicit administrator-only uninstall operation, not part of repair. Close this installation's client and servers first; a running or unidentifiable matching process prevents removal. It removes only recognized,
path-derived local rules, not arbitrary rules sharing a group label. Pre-rebrand legacy rules and foreign policy
rules are never deleted automatically. If an unexpected rule conflicts, inspect Windows Firewall instead of
relaxing security or bypassing the launcher.

## Validation boundaries

CI contains synthetic files, mock firewall cmdlets, self-contained Rust tests, and a dependency audit. It never needs
the original client, a game account, admin firewall writes, or a live game. Windows CI checks the .NET launcher with
an inert fake session. Passing CI does not validate an unknown client or prove safety on your Windows installation.
Native UAC prompts, actual Windows Firewall policy (including duplicate-rule optimization during staging), Defender, real client execution, and full English-patch installation
require separate authorized testing. Do not run the real client until its source trust is established.
