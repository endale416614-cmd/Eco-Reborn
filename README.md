# Eco Reborn

An offline, single-player edition of Emil Chronicle Online (ECO) for Windows. A local server written in Rust runs next
to the final Japanese game client, so the game can be played again after the official service closed on 31 August
2017. Everything runs on your own PC: the servers listen on `127.0.0.1` only and the client is firewalled off from the
internet.

> **Early development.** Source-only foundations cover login, character creation, technical map movement, save safety and party-ready simulation. The trusted real-client baseline is pending; NPCs, live combat and story are not yet restored. See [PROGRESS.md](PROGRESS.md).

## Game client

Eco Reborn needs the last official Japanese client (2017-08-31, `eco.exe` version 1.239.0.1). This project does not
include it.

Obtain a client yourself only from a source whose provenance you can establish. This fork does not endorse or
redistribute third-party client downloads. **An unknown client is not safe merely because its archive has a hash.**
Read [client trust and isolation](offline/security/README.md) before extracting or launching anything. The launcher
requires an explicit local manifest from a separate, independently trusted reference copy; none is bundled or created
automatically. A matching hash detects changes, not malware or publisher authenticity.

Place the playable copy in `eco_jp` next to `offline`. Other client variants are not supported. Do not run vendor
launchers or change their executable code to bypass checks.

## Setup

There is no packaged release yet, so for now you build it yourself.

Requirements: Windows 10/11 x64, [Rust](https://rustup.rs/) (1.89 or newer; CI pins 1.101.0), Windows PowerShell 5.1 and the .NET Framework 4
C# compiler (both come with Windows), and Python 3.11+ for the English patch and the tools.

1. `git clone https://github.com/ferianbagaskara/Eco-Reborn.git` and put the extracted `eco_jp` folder inside it.
2. Point the client at the local server: replace the contents of `eco_jp/server.lst` with
   `Eco Reborn,127.0.0.1:17831,` (one line; keep a copy of the original).
3. Build the server: `cargo build --locked --release --manifest-path offline/Cargo.toml`
4. Build the launcher: `powershell -NoProfile -File offline/launcher/build.ps1`. This creates `Eco Reborn.exe` in
   the repository root.
5. Establish and verify the [local client integrity manifest](offline/security/README.md). Do not proceed without
   a trusted reference. This step does not run the client.
6. Run `Repair Isolation.cmd` once and approve the Windows prompt. It adds the firewall rules that keep the client and
   server off the internet. The launcher will not start without them. Run it again if you move the folder.
7. Start the game with `Eco Reborn.exe`, **not as Administrator**.

Close the elevated repair window before playing. Never disable Defender/firewall or add an exclusion to make a client run.
The firewall only blocks the listed programs, not arbitrary child processes, and is not a sandbox.

The launcher starts the three local servers, starts the game, and shuts everything down when you quit. Your save is
`offline/saves/world.sqlite`. Each session writes a privacy-safe report to `offline/reports/`. Review it before sharing; never attach raw traces, client files or saves.

### English text

The client is Japanese. `offline/translations/en/` holds about 6,000 reviewed English interface strings and item
names. After the trusted-client gate clears, and with the game closed and separate installation approval, run:

```powershell
powershell -NoProfile -File offline/tools/Install-English.ps1
```

It checks that the client tables are the unmodified originals, builds the English tables and installs them. The
originals are copied to `offline/backups/english-<time>/` first; copy them back to undo. Long item descriptions and NPC
dialogue are still Japanese.

## Vision and roadmap

Preserve ECO's original story and point-and-click feel as a private, fully offline single-player RPG. First establish the
trusted native-client baseline and one playable canonical opening sequence. Immediately afterward prototype three AI
companions alongside the protagonist; expand the story, essential dungeons, localized text and gameplay one tested
slice at a time. Possession gameplay and online/co-op play are out of scope. Optional MMO features come later.

- [PROGRESS.md](PROGRESS.md): verified current state, blocked items and next action
- [PRD.md](PRD.md): current product requirements and sole roadmap
- [DESIGN.md](DESIGN.md): architecture and implementation contract
- [AGENTS.md](AGENTS.md): lean development workflow, security gates and reusable skills

The historical upstream [vision](VISION.md) and [restoration plan](offline/docs/RESTORATION-PLAN.md) are references,
not the implementation order for this solo adaptation. Source/fixture tests do not prove native client playability.

## Repository layout

| Path | What |
|---|---|
| `offline/src/` | the server (Rust): world, login and map services, save store, autotest runner |
| `offline/launcher/` | the one-click launcher (C#, WinForms) |
| `offline/Start-EcoReborn.ps1` | service start-up, isolation checks, reports and cleanup used by the launcher |
| `offline/Set-RebornIsolation.ps1` | staged firewall repair and effective-rule checks |
| `offline/ClientIntegrity.ps1`, `offline/security/` | local trusted-reference gate and safety limits |
| `offline/data/` | map data from SagaECO (GPL-3.0, see `offline/data/NOTICE.txt`) |
| `offline/translations/` | English translations and their review notes |
| `offline/tests/` | autotest scenarios and PowerShell tests |
| `offline/tools/` | English patch builder, text export, debug and audit tools |

## Testing

- `python offline/tools/Test-Source.py` runs all self-contained Rust tests using the locked dependencies. It prints
  the ten exact existing tests requiring separately supplied external reference data; they are not silently passed.
  No client or reference game data is fetched by this command or by CI.
- `python offline/tools/Check-Dependencies.py` checks every locked crates.io dependency's published checksum, yanked
  status, and OSV advisory status. It requires network access and fails closed on query errors.
- `cargo test --locked --release --manifest-path offline/Cargo.toml` additionally runs the external-data tests if you
  separately provide an authorized SagaECO reference at `research/SagaECO` (original reference commit `ab51ddc`).
- Windows source-only checks: `Test-RebornIsolation.ps1`, `Test-RebornLauncher.ps1`, `Test-ClientIntegrity.ps1` and
  `Test-Diagnostics.ps1` under `offline/tests/`. They use synthetic files and mocked firewall/process operations.
- `.github/workflows/verify.yml` builds/tests Rust on Linux and Windows, runs the Windows script/desktop fixture
  checks, and audits dependencies weekly. Actions are pinned and the job token is read-only.
- `Run Autotests.cmd` plays scripted sessions (`offline/tests/scenarios/*.eco`) against throwaway servers and saves.
  See [offline/tests/scenarios/README.md](offline/tests/scenarios/README.md).
- `python offline/tools/debug/eco_debug.py status` shows the running services, isolation state and the newest report.

## Credits

- Protocol framing, handshake and encryption are adapted from
  [cm-MMK-2/EcoServerEmulator](https://github.com/cm-MMK-2/EcoServerEmulator) (Apache-2.0).
- Game rules, formulas and data are checked against [tarathep/SagaECO](https://github.com/tarathep/SagaECO)
  (GPL-3.0). No SagaECO code is copied; its map files ship under their own license in `offline/data/`.

Details are in [offline/NOTICE](offline/NOTICE).

## License

The code in this repository is licensed under the Apache License 2.0 (see [LICENSE](LICENSE)). The map files in
`offline/data/` are licensed under the GNU General Public License v3.0 (see `offline/data/COPYING`).

## Disclaimer

This is a non-commercial fan preservation project. It is not affiliated with, endorsed or sponsored by GungHo Online
Entertainment, HEADLOCK or BROCCOLI. Emil Chronicle Online and its content belong to their respective owners. Use a
game client you obtained yourself.
