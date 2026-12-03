#!/usr/bin/env python3
"""Run Flutter tests matching locally changed files for fast developer iteration.

Usage:
    python3 scripts/run_changed_tests.py [--jobs N]
"""
from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TEST_DIR = ROOT / "test"


def changed_paths(repo_root: Path = ROOT) -> list[str]:
    """Return paths changed against HEAD (staged, unstaged, or untracked)."""
    res = subprocess.run(
        ["git", "status", "--porcelain"],
        cwd=repo_root,
        capture_output=True,
        text=True,
    )
    paths: list[str] = []
    for line in res.stdout.splitlines():
        if len(line) < 4:
            continue
        raw = line[3:].strip()
        if " -> " in raw:
            raw = raw.split(" -> ", 1)[1].strip()
        paths.append(raw.replace("\\", "/"))
    return paths


def resolve_test_targets(paths: list[str], repo_root: Path = ROOT) -> list[str]:
    """Map changed lib/ and test/ files to existing *_test.dart targets."""
    targets: set[str] = set()
    test_root = repo_root / "test"
    for rel in paths:
        if rel.startswith("test/") and rel.endswith("_test.dart") and (repo_root / rel).exists():
            targets.add(rel)
            continue
        if rel.startswith("lib/") and rel.endswith(".dart"):
            parts = Path(rel).parts
            # Map lib/features/<feature>/... -> test/features/<feature>/
            if len(parts) >= 3 and parts[1] == "features":
                feature_dir = test_root / "features" / parts[2]
                if feature_dir.is_dir():
                    for candidate in feature_dir.rglob("*_test.dart"):
                        targets.add(candidate.relative_to(repo_root).as_posix())
            # Match direct stem <name>_test.dart anywhere under test/
            stem = Path(rel).stem
            if stem:
                for candidate in test_root.rglob(f"{stem}_test.dart"):
                    targets.add(candidate.relative_to(repo_root).as_posix())

    if not targets:
        arch_dir = test_root / "architecture"
        if arch_dir.is_dir():
            return ["test/architecture"]
    return sorted(targets)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Run tests matching changed files.")
    parser.add_argument("--jobs", "-j", type=int, default=os.cpu_count() or 4)
    parser.add_argument("--flutter", default=os.environ.get("FLUTTER", "flutter"))
    args = parser.parse_args(sys.argv[1:] if argv is None else argv)

    targets = resolve_test_targets(changed_paths(ROOT), ROOT)
    if not targets:
        print("No matching test targets found; skipping.")
        return 0

    print(f"Running {len(targets)} fast target(s): {', '.join(targets[:5])}{'...' if len(targets) > 5 else ''}")
    cmd = [
        args.flutter,
        "test",
        "--no-pub",
        "-j",
        str(max(1, args.jobs)),
        "--reporter=failures-only",
        *targets,
    ]
    return subprocess.run(cmd, cwd=ROOT).returncode


if __name__ == "__main__":
    sys.exit(main())
