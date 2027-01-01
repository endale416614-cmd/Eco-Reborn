"""Run all Rust tests except the named tests needing external reference data.

No external game files are fetched. Each excluded test must exist; stale
exclusions are a failure, not a silent reduction in coverage. With an
authorized local SagaECO reference dataset, run cargo test --locked --release
without this wrapper to also run those tests.
"""
from pathlib import Path
import subprocess

EXTERNAL_REFERENCE_TESTS = (
    "progression::tests::accepts_supplied_sagaeco_table",
    "progression::tests::reads_all_supplied_ordinary_race_stats",
    "progression::tests::selects_login_records_case_insensitively_like_saga_login",
    "progression::tests::reads_supplied_ordinary_starter_items_and_checks_dem_groups",
    "progression::tests::rejects_mutated_or_ambiguous_starter_items",
    "quest::tests::supplied_source_fixture_replays_and_caps_progress",
    "quest::tests::timed_supplied_fixture",
    "quest::tests::lifecycle_fixture_and_state_refusals",
    "starter_catalog::tests::supplied_catalog_is_valid",
    "world::tests::real_source_spawn_and_monster_record_match_scoped_actor",
)

manifest = Path(__file__).resolve().parents[1] / "Cargo.toml"
command = ["cargo", "test", "--locked", "--release", "--manifest-path", str(manifest)]
listing = subprocess.check_output(command + ["--", "--list"], text=True)
names = {line.removesuffix(": test") for line in listing.splitlines() if line.endswith(": test")}
missing = set(EXTERNAL_REFERENCE_TESTS) - names
if missing:
    raise SystemExit(f"Review stale external-reference exclusions: {sorted(missing)}")
# Cargo's --skip matches a substring, so protect against inadvertently
# excluding a newly added test whose name contains an existing exclusion.
for name in EXTERNAL_REFERENCE_TESTS:
    if any(name in other and name != other for other in names):
        raise SystemExit(f"Ambiguous external-reference exclusion: {name}")
print(f"Running {len(names) - len(EXTERNAL_REFERENCE_TESTS)} source-only tests; "
      f"{len(EXTERNAL_REFERENCE_TESTS)} external-reference tests require separately supplied data.", flush=True)
args = []
for name in EXTERNAL_REFERENCE_TESTS:
    print(f"  External reference not supplied: {name}", flush=True)
    args.extend(["--skip", name])
subprocess.run(command + ["--"] + args, check=True)
