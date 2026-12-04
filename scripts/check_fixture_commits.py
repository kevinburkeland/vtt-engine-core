#!/usr/bin/env python3
"""Verify that fixture modifications/deletions follow the fixture-change protocol."""

from __future__ import annotations

import re
import subprocess
import sys

FIXTURE_PREFIX = "test/fixtures/"
ALLOWLIST_PATH = "fixture_change_allowlist.tsv"
SLICE_RE = re.compile(r"^[a-z]+\d+$")
SUBJECT_RE = re.compile(r"^Fixture change \(([a-z]+\d+) Fix (\d+\.\d+)\): ")
FIX_ID_RE = re.compile(r"^\d+\.\d+$")


def run_git(args: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", *args],
        capture_output=True,
        text=True,
        check=False,
    )


def parse_allowlist(
    content: str, commit_sha: str
) -> tuple[set[tuple[str, str, str]], list[str]]:
    allowed: set[tuple[str, str, str]] = set()
    errors: list[str] = []
    for idx, raw_line in enumerate(content.splitlines(), start=1):
        stripped = raw_line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        cols = raw_line.split("\t")
        if len(cols) != 4:
            errors.append(
                f"{commit_sha} {ALLOWLIST_PATH}: line {idx} has {len(cols)} column(s), expected 4 (rule 5)"
            )
            continue
        slice_id, fix_id, path, reason = (
            cols[0].strip(),
            cols[1].strip(),
            cols[2].strip(),
            cols[3].strip(),
        )
        if not SLICE_RE.match(slice_id):
            errors.append(
                f"{commit_sha} {ALLOWLIST_PATH}: line {idx} has invalid slice '{slice_id}' (rule 5)"
            )
            continue
        if not FIX_ID_RE.match(fix_id):
            errors.append(
                f"{commit_sha} {ALLOWLIST_PATH}: line {idx} has invalid Fix id '{fix_id}' (rule 5)"
            )
            continue
        if not path.startswith(FIXTURE_PREFIX) or path == FIXTURE_PREFIX:
            errors.append(
                f"{commit_sha} {ALLOWLIST_PATH}: line {idx} path '{path}' is not under {FIXTURE_PREFIX} (rule 5)"
            )
            continue
        if not reason:
            errors.append(
                f"{commit_sha} {ALLOWLIST_PATH}: line {idx} has blank reason (rule 5)"
            )
            continue
        allowed.add((slice_id, fix_id, path))
    return allowed, errors


def read_blob(rev: str, path: str) -> tuple[str | None, str | None]:
    res = run_git(["show", f"{rev}:{path}"])
    if res.returncode != 0:
        return None, res.stderr.strip() or f"cannot read {rev}:{path}"
    return res.stdout, None


def main(argv: list[str]) -> int:
    if len(argv) != 5 or argv[1] != "--slice" or not SLICE_RE.match(argv[2]):
        print(
            "Usage: check_fixture_commits.py --slice <slice> <baseline-sha> <head-ref>",
            file=sys.stderr,
        )
        return 2

    expected_slice, base_ref, head_ref = argv[2], argv[3], argv[4]

    base_res = run_git(["rev-parse", "--verify", f"{base_ref}^{{commit}}"])
    if base_res.returncode != 0:
        print(
            f"FAIL: baseline '{base_ref}' is not a valid commit (rule 5): {base_res.stderr.strip()}",
            file=sys.stderr,
        )
        return 1
    base_sha = base_res.stdout.strip()

    head_res = run_git(["rev-parse", "--verify", f"{head_ref}^{{commit}}"])
    if head_res.returncode != 0:
        print(
            f"FAIL: head '{head_ref}' is not a valid commit (rule 5): {head_res.stderr.strip()}",
            file=sys.stderr,
        )
        return 1
    head_sha = head_res.stdout.strip()

    anc_res = run_git(["merge-base", "--is-ancestor", base_sha, head_sha])
    if anc_res.returncode != 0:
        print(
            f"FAIL: {base_sha} {ALLOWLIST_PATH}: baseline is not an ancestor of {head_sha} (rule 5)",
            file=sys.stderr,
        )
        return 1

    errors: list[str] = []

    # Validate allowlist at HEAD if present
    head_allowlist, _ = read_blob(head_sha, ALLOWLIST_PATH)
    if head_allowlist is not None:
        _, head_al_errors = parse_allowlist(head_allowlist, head_sha)
        errors.extend(head_al_errors)

    rev_res = run_git(["rev-list", "--reverse", f"{base_sha}..{head_sha}"])
    if rev_res.returncode != 0:
        print(
            f"FAIL: could not list commits in {base_sha}..{head_sha} (rule 5): {rev_res.stderr.strip()}",
            file=sys.stderr,
        )
        return 1

    commits = [c for c in rev_res.stdout.splitlines() if c.strip()]
    fixture_change_count = 0
    used_rows: dict[tuple[str, str, str], str] = {}

    for sha in commits:
        parents_res = run_git(["rev-list", "--parents", "-n", "1", sha])
        if parents_res.returncode != 0:
            errors.append(f"{sha} -: could not read parents (rule 5)")
            continue
        parts = parents_res.stdout.strip().split()
        parents = parts[1:]
        if len(parents) > 1:
            errors.append(
                f"{sha} -: merge commit with {len(parents)} parents is forbidden in range (rule 5)"
            )
            continue
        if len(parents) == 0:
            errors.append(f"{sha} -: root commit has no parent (rule 5)")
            continue
        parent_sha = parents[0]

        diff_res = run_git(
            [
                "diff-tree",
                "--no-commit-id",
                "--no-renames",
                "-r",
                "--name-status",
                parent_sha,
                sha,
            ]
        )
        if diff_res.returncode != 0:
            errors.append(
                f"{sha} -: could not diff against parent {parent_sha} (rule 5)"
            )
            continue

        changes: list[tuple[str, str]] = []
        for line in diff_res.stdout.splitlines():
            if not line.strip():
                continue
            tab_parts = line.split("\t", 1)
            if len(tab_parts) != 2:
                errors.append(
                    f"{sha} -: unexpected diff-tree line '{line}' (rule 5)"
                )
                continue
            changes.append((tab_parts[0].strip(), tab_parts[1].strip()))

        mod_or_del_fixtures = [
            path
            for status, path in changes
            if path.startswith(FIXTURE_PREFIX) and status in ("M", "D")
        ]
        if not mod_or_del_fixtures:
            continue

        fixture_change_count += 1

        subj_res = run_git(["show", "-s", "--format=%s", sha])
        if subj_res.returncode != 0:
            errors.append(f"{sha} -: could not read commit subject (rule 5)")
            continue
        subject = subj_res.stdout.strip()
        m = SUBJECT_RE.match(subject)
        if not m:
            for path in mod_or_del_fixtures:
                errors.append(
                    f"{sha} {path}: fixture modified/deleted without 'Fixture change (<slice> Fix <id>): ' subject (rule 1)"
                )
            continue

        commit_slice, fix_id = m.group(1), m.group(2)

        # Rule 7: subject slice must match --slice
        if commit_slice != expected_slice:
            for path in mod_or_del_fixtures:
                errors.append(
                    f"{sha} {path}: subject slice '{commit_slice}' does not match --slice '{expected_slice}' (rule 7)"
                )

        # Rule 3: no changes outside test/fixtures/
        for _status, path in changes:
            if not path.startswith(FIXTURE_PREFIX):
                errors.append(
                    f"{sha} {path}: fixture change commit modifies path outside {FIXTURE_PREFIX} (rule 3)"
                )

        # Rule 2: every M/D fixture path must be allowlisted in parent's allowlist
        parent_allowlist, err = read_blob(parent_sha, ALLOWLIST_PATH)
        if parent_allowlist is None:
            errors.append(
                f"{sha} {ALLOWLIST_PATH}: unreadable in parent {parent_sha}: {err} (rule 5)"
            )
            continue
        allowed, al_errors = parse_allowlist(parent_allowlist, sha)
        if al_errors:
            errors.extend(al_errors)
            continue

        for path in mod_or_del_fixtures:
            row_key = (commit_slice, fix_id, path)
            if row_key not in allowed:
                errors.append(
                    f"{sha} {path}: missing allowlist row for {commit_slice} Fix {fix_id} in parent {parent_sha} (rule 2)"
                )
            elif row_key in used_rows:
                errors.append(
                    f"{sha} {path}: allowlist row ({commit_slice}, Fix {fix_id}, {path}) already used by commit {used_rows[row_key]} (rule 8)"
                )
            else:
                used_rows[row_key] = sha

    if errors:
        for e in errors:
            print(f"FAIL: {e}", file=sys.stderr)
        return 1

    print(
        f"Checked {len(commits)} commit(s), {fixture_change_count} fixture change commit(s)."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
