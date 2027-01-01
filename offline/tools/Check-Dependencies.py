"""Audit exact locked crates against crates.io and OSV; fail closed on errors.

Requires Python 3.11+. This is an online maintenance check, not game runtime.
Only public package names, versions and checksums are read/sent; no save data.
"""
import concurrent.futures
import json
from pathlib import Path
import re
import sys
import time
import tomllib
import urllib.request


def request_json(url, payload=None, lines=False):
    body = json.dumps(payload).encode("utf-8") if payload is not None else None
    request = urllib.request.Request(
        url,
        data=body,
        headers={"User-Agent": "Eco-Reborn-lock-audit/1", "Content-Type": "application/json"},
    )
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=40) as response:
                data = response.read(32 * 1024 * 1024 + 1)
                if len(data) > 32 * 1024 * 1024:
                    raise ValueError("Audit response exceeded safety limit")
                if lines:
                    return [json.loads(line) for line in data.splitlines() if line]
                return json.loads(data)
        except (OSError, ValueError):
            if attempt == 2:
                raise
            time.sleep(2 ** attempt)


def registry_path(name):
    if not re.fullmatch(r"[a-zA-Z0-9_-]+", name):
        raise ValueError("Invalid locked package name")
    name = name.lower()
    if len(name) <= 2:
        return f"{len(name)}/{name}"
    if len(name) == 3:
        return f"3/{name[0]}/{name}"
    return f"{name[:2]}/{name[2:4]}/{name}"


def check_package(package):
    name, version = package["name"], package["version"]
    label = f"{name} {version}"
    versions = request_json(f"https://index.crates.io/{registry_path(name)}", lines=True)
    matches = [entry for entry in versions if entry.get("vers") == version]
    if len(matches) != 1:
        raise ValueError(f"{label}: locked version is unavailable or ambiguous")
    entry = matches[0]
    if entry.get("cksum") != package["checksum"]:
        raise ValueError(f"{label}: checksum differs from crates.io")
    if entry.get("yanked") is not False:
        raise ValueError(f"{label}: yanked or missing registry status")


def main():
    lock = Path(__file__).resolve().parents[1] / "Cargo.lock"
    packages = tomllib.loads(lock.read_text(encoding="utf-8"))["package"]
    crates = []
    for package in packages:
        if (package.get("name") == "eco-reborn" and "source" not in package
                and "checksum" not in package):
            continue
        if package.get("source") != "registry+https://github.com/rust-lang/crates.io-index":
            raise ValueError(f"Unexpected dependency source: {package.get('name')}")
        if not re.fullmatch(r"[a-f0-9]{64}", package.get("checksum", "")):
            raise ValueError(f"Missing or malformed checksum: {package.get('name')}")
        crates.append(package)
    if not crates:
        raise ValueError("No registry dependencies found")

    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as workers:
        list(workers.map(check_package, crates))
    print(f"crates.io: {len(crates)} locked packages, checksums match, none yanked.", flush=True)

    # Batches are small enough for Google's public OSV API request limits.
    findings = []
    for offset in range(0, len(crates), 100):
        batch = crates[offset:offset + 100]
        queries = [
            {"package": {"ecosystem": "crates.io", "name": p["name"]}, "version": p["version"]}
            for p in batch
        ]
        results = request_json("https://api.osv.dev/v1/querybatch", {"queries": queries}).get("results")
        if not isinstance(results, list) or len(results) != len(batch):
            raise ValueError("Malformed or incomplete OSV response")
        for package, result in zip(batch, results):
            if not isinstance(result, dict) or not isinstance(result.get("vulns", []), list):
                raise ValueError("Malformed OSV result")
            for advisory in result.get("vulns", []):
                findings.append(f"{package['name']} {package['version']}: {advisory['id']}")
    if findings:
        raise ValueError("Known advisories in locked dependencies:\n" + "\n".join(findings))
    print(f"OSV: no known advisories in {len(crates)} locked packages.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as error:
        print(f"Dependency audit failed: {error}", file=sys.stderr)
        sys.exit(1)
