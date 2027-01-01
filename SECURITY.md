# Security policy

Only the latest commit on `main` receives fixes. This is an early prototype, not a certified safe distribution
of the original ECO client. The proprietary client is absent and unverified.

## Local trust boundary

- The Rust services bind only to `127.0.0.1`. Game protocol behavior is unchanged by this hardening pass.
- Normal launch requires a separate, explicitly established trusted-reference code manifest; it refuses missing,
  changed, or additional executable content. Hash comparison does not establish the client's origin or safety.
- Only firewall repair asks for UAC. The game wrapper refuses to run as Administrator.
- Repair verifies staged blocking rules before replacing old rules. Failed repair retains existing/staged blocks;
  it never disables Defender, changes global firewall profiles, or adds antivirus exclusions.
- The launcher requires the exact effective application block set (all three profiles enabled, Full rule enforcement) and a single loopback `server.lst` endpoint.
- Reparse points, junctions, symlinks, and out-of-workspace runtime write paths are refused. The repository must be
  kept in a trusted local directory; checks do not defend against a hostile process with the same user privileges.
- Save files and client data remain local. Back up `offline/saves/` before updating. Do not open untrusted databases.
- Packet traces remain off unless explicitly enabled. Privacy-safe session reports exclude raw client data.

Application firewall rules are **not a sandbox**: a malicious client can access local files or launch a different
program. An old legitimate client may also contain vulnerabilities. Read [client trust, coverage and recovery
limits](offline/security/README.md) before trying it. We do not provide a verified publisher checksum, bundle an
unknown client, or claim that an antivirus scan proves safety.

## Automated checks

The lockfile uses a patched bundled SQLite release. CI checks exact registry checksums, yanked crate versions, and
known OSV advisories, plus source-only Rust tests and Windows launcher/firewall mocks. No proprietary client or
external game data is downloaded in CI. Ten reference-data tests require separately supplied authorized fixtures;
source-only success does not imply these tests or a real client session passed.

An advisory database is not exhaustive, and passing tests does not guarantee freedom from malicious code. Actual
UAC, Windows policy, Defender, and original client execution need separate authorized native testing.

## Reporting

If private vulnerability reporting is enabled on this fork, use **Security → Report a vulnerability**. Otherwise
contact the repository owner privately before posting details. Do not attach credentials, client archives, save
files, or raw traces publicly. A way to bypass the promised launch/path checks or expose a service beyond loopback
counts as a security problem. Include the affected commit and a minimal synthetic reproduction where possible.
