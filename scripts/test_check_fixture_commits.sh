#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECKER="$SCRIPT_DIR/check_fixture_commits.py"

TMPDIR_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_ROOT"' EXIT

PASS_COUNT=0
FAIL_COUNT=0
CASE_FILTER="${1:-}"

init_repo() {
  local dir="$1"
  mkdir -p "$dir"
  git -C "$dir" init -q -b main
  git -C "$dir" config user.name "Test Author"
  git -C "$dir" config user.email "test@example.com"
  mkdir -p "$dir/test/fixtures" "$dir/lib"
  printf '# slice\tfix_id\tpath\treason\n' > "$dir/fixture_change_allowlist.tsv"
  printf '{"a": 1}\n' > "$dir/test/fixtures/sample.json"
  printf 'void main() {}\n' > "$dir/lib/main.dart"
  git -C "$dir" add .
  git -C "$dir" commit -q -s -m "Initial commit"
}

run_case() {
  local id="$1"
  local dir="$2"
  local base="$3"
  local head="$4"
  local expect_rc="$5"
  local expect_pattern="$6"

  if [ -n "$CASE_FILTER" ] && [ "$CASE_FILTER" != "$id" ]; then
    return
  fi

  local out rc
  set +e
  out="$(cd "$dir" && python3 -I "$CHECKER" --slice net2 "$base" "$head" 2>&1)"
  rc=$?
  set -e

  if [ "$rc" -ne "$expect_rc" ]; then
    echo "FAIL $id: expected exit $expect_rc, got $rc"
    echo "  output: $out"
    FAIL_COUNT=$((FAIL_COUNT + 1))
    return
  fi
  if [ -n "$expect_pattern" ] && ! printf '%s\n' "$out" | grep -Eq "$expect_pattern"; then
    echo "FAIL $id: output did not match /$expect_pattern/"
    echo "  output: $out"
    FAIL_COUNT=$((FAIL_COUNT + 1))
    return
  fi
  echo "PASS $id"
  PASS_COUNT=$((PASS_COUNT + 1))
}

# FC1: commit modifying a fixture with a plain subject fails
D1="$TMPDIR_ROOT/fc1"
init_repo "$D1"
BASE1="$(git -C "$D1" rev-parse HEAD)"
printf '{"a": 2}\n' > "$D1/test/fixtures/sample.json"
git -C "$D1" add test/fixtures/sample.json
git -C "$D1" commit -q -s -m "Plain subject modifying fixture"
SHA1="$(git -C "$D1" rev-parse HEAD)"
run_case "FC1" "$D1" "$BASE1" "HEAD" 1 "${SHA1}.*test/fixtures/sample\.json.*rule 1"

# FC2: right subject but no row in allowlist fails
D2="$TMPDIR_ROOT/fc2"
init_repo "$D2"
BASE2="$(git -C "$D2" rev-parse HEAD)"
printf '{"a": 2}\n' > "$D2/test/fixtures/sample.json"
git -C "$D2" add test/fixtures/sample.json
git -C "$D2" commit -q -s -m "Fixture change (net2 Fix 2.2): update sample"
SHA2="$(git -C "$D2" rev-parse HEAD)"
run_case "FC2" "$D2" "$BASE2" "HEAD" 1 "${SHA2}.*test/fixtures/sample\.json.*rule 2"

# FC3: row added in the same commit fails
D3="$TMPDIR_ROOT/fc3"
init_repo "$D3"
BASE3="$(git -C "$D3" rev-parse HEAD)"
printf 'net2\t2.2\ttest/fixtures/sample.json\tallow same commit\n' >> "$D3/fixture_change_allowlist.tsv"
printf '{"a": 2}\n' > "$D3/test/fixtures/sample.json"
git -C "$D3" add fixture_change_allowlist.tsv test/fixtures/sample.json
git -C "$D3" commit -q -s -m "Fixture change (net2 Fix 2.2): update sample with same-commit row"
SHA3="$(git -C "$D3" rev-parse HEAD)"
run_case "FC3" "$D3" "$BASE3" "HEAD" 1 "${SHA3}.*test/fixtures/sample\.json.*rule 2"

# FC4: fixture change commit that also edits a lib/ file fails
D4="$TMPDIR_ROOT/fc4"
init_repo "$D4"
BASE4="$(git -C "$D4" rev-parse HEAD)"
printf 'net2\t2.2\ttest/fixtures/sample.json\tallowed update\n' >> "$D4/fixture_change_allowlist.tsv"
git -C "$D4" add fixture_change_allowlist.tsv
git -C "$D4" commit -q -s -m "Add allowlist row"
printf '{"a": 2}\n' > "$D4/test/fixtures/sample.json"
printf 'void main() { print(1); }\n' > "$D4/lib/main.dart"
git -C "$D4" add test/fixtures/sample.json lib/main.dart
git -C "$D4" commit -q -s -m "Fixture change (net2 Fix 2.2): also edits lib"
SHA4="$(git -C "$D4" rev-parse HEAD)"
run_case "FC4" "$D4" "$BASE4" "HEAD" 1 "${SHA4}.*lib/main\.dart.*rule 3"

# FC5: new fixture file in an ordinary commit passes
D5="$TMPDIR_ROOT/fc5"
init_repo "$D5"
BASE5="$(git -C "$D5" rev-parse HEAD)"
printf '{"b": 1}\n' > "$D5/test/fixtures/added.json"
git -C "$D5" add test/fixtures/added.json
git -C "$D5" commit -q -s -m "Ordinary commit adding a new fixture"
run_case "FC5" "$D5" "$BASE5" "HEAD" 0 "Checked 1 commit\(s\), 0 fixture change commit\(s\)"

# FC6: deleted fixture without a row fails
D6="$TMPDIR_ROOT/fc6"
init_repo "$D6"
BASE6="$(git -C "$D6" rev-parse HEAD)"
git -C "$D6" rm -q test/fixtures/sample.json
git -C "$D6" commit -q -s -m "Fixture change (net2 Fix 2.2): delete sample"
SHA6="$(git -C "$D6" rev-parse HEAD)"
run_case "FC6" "$D6" "$BASE6" "HEAD" 1 "${SHA6}.*test/fixtures/sample\.json.*rule 2"

# FC7: renamed fixture without a row fails (as a delete)
D7="$TMPDIR_ROOT/fc7"
init_repo "$D7"
BASE7="$(git -C "$D7" rev-parse HEAD)"
git -C "$D7" mv test/fixtures/sample.json test/fixtures/renamed.json
git -C "$D7" commit -q -s -m "Ordinary commit renaming fixture"
SHA7="$(git -C "$D7" rev-parse HEAD)"
run_case "FC7" "$D7" "$BASE7" "HEAD" 1 "${SHA7}.*test/fixtures/sample\.json.*rule 1"

# FC8: correct fixture change commit with an earlier row passes
D8="$TMPDIR_ROOT/fc8"
init_repo "$D8"
BASE8="$(git -C "$D8" rev-parse HEAD)"
printf 'net2\t2.2\ttest/fixtures/sample.json\tallowed update\n' >> "$D8/fixture_change_allowlist.tsv"
git -C "$D8" add fixture_change_allowlist.tsv
git -C "$D8" commit -q -s -m "Add allowlist row for Fix 2.2"
printf '{"a": 2}\n' > "$D8/test/fixtures/sample.json"
git -C "$D8" add test/fixtures/sample.json
git -C "$D8" commit -q -s -m "Fixture change (net2 Fix 2.2): update sample"
run_case "FC8" "$D8" "$BASE8" "HEAD" 0 "Checked 2 commit\(s\), 1 fixture change commit\(s\)"

# FC9: malformed allowlist line fails, naming it
D9="$TMPDIR_ROOT/fc9"
init_repo "$D9"
BASE9="$(git -C "$D9" rev-parse HEAD)"
printf 'bad_row_only_two\tcolumns\n' >> "$D9/fixture_change_allowlist.tsv"
git -C "$D9" add fixture_change_allowlist.tsv
git -C "$D9" commit -q -s -m "Add malformed allowlist"
run_case "FC9" "$D9" "$BASE9" "HEAD" 1 "fixture_change_allowlist\.tsv.*line 2.*rule 5"

# FC10: merge commit in the range fails
D10="$TMPDIR_ROOT/fc10"
init_repo "$D10"
BASE10="$(git -C "$D10" rev-parse HEAD)"
git -C "$D10" checkout -q -b side
printf 'void side() {}\n' > "$D10/lib/side.dart"
git -C "$D10" add lib/side.dart
git -C "$D10" commit -q -s -m "Side branch work"
git -C "$D10" checkout -q main
printf 'void main2() {}\n' > "$D10/lib/main2.dart"
git -C "$D10" add lib/main2.dart
git -C "$D10" commit -q -s -m "Main branch work"
git -C "$D10" merge -q --no-ff side -m "Merge side into main"
SHA10="$(git -C "$D10" rev-parse HEAD)"
run_case "FC10" "$D10" "$BASE10" "HEAD" 1 "${SHA10}.*rule 5"

# FC11: baseline that is not an ancestor fails
D11="$TMPDIR_ROOT/fc11"
init_repo "$D11"
git -C "$D11" checkout -q -b other
printf 'void other() {}\n' > "$D11/lib/other.dart"
git -C "$D11" add lib/other.dart
git -C "$D11" commit -q -s -m "Other branch commit"
NON_ANC="$(git -C "$D11" rev-parse HEAD)"
git -C "$D11" checkout -q main
printf 'void main3() {}\n' > "$D11/lib/main3.dart"
git -C "$D11" add lib/main3.dart
git -C "$D11" commit -q -s -m "Main commit"
run_case "FC11" "$D11" "$NON_ANC" "HEAD" 1 "not an ancestor.*rule 5"

# FC12: fixture change with a row for a different Fix id fails
D12="$TMPDIR_ROOT/fc12"
init_repo "$D12"
BASE12="$(git -C "$D12" rev-parse HEAD)"
printf 'net2\t4.3\ttest/fixtures/sample.json\tallowed for 4.3 only\n' >> "$D12/fixture_change_allowlist.tsv"
git -C "$D12" add fixture_change_allowlist.tsv
git -C "$D12" commit -q -s -m "Add allowlist row for Fix 4.3"
printf '{"a": 2}\n' > "$D12/test/fixtures/sample.json"
git -C "$D12" add test/fixtures/sample.json
git -C "$D12" commit -q -s -m "Fixture change (net2 Fix 2.2): wrong fix id"
SHA12="$(git -C "$D12" rev-parse HEAD)"
run_case "FC12" "$D12" "$BASE12" "HEAD" 1 "${SHA12}.*test/fixtures/sample\.json.*rule 2"

# FC13: two commits in the range use the same row (same slice, Fix id and path); second fails naming both commits and the row (rule 8)
D13="$TMPDIR_ROOT/fc13"
init_repo "$D13"
BASE13="$(git -C "$D13" rev-parse HEAD)"
printf 'net2\t2.2\ttest/fixtures/sample.json\tallowed once\n' >> "$D13/fixture_change_allowlist.tsv"
git -C "$D13" add fixture_change_allowlist.tsv
git -C "$D13" commit -q -s -m "Add allowlist row for net2 Fix 2.2"
printf '{"a": 2}\n' > "$D13/test/fixtures/sample.json"
git -C "$D13" add test/fixtures/sample.json
git -C "$D13" commit -q -s -m "Fixture change (net2 Fix 2.2): first edit"
SHA13_A="$(git -C "$D13" rev-parse HEAD)"
printf '{"a": 3}\n' > "$D13/test/fixtures/sample.json"
git -C "$D13" add test/fixtures/sample.json
git -C "$D13" commit -q -s -m "Fixture change (net2 Fix 2.2): second edit reusing row"
SHA13_B="$(git -C "$D13" rev-parse HEAD)"
run_case "FC13" "$D13" "$BASE13" "HEAD" 1 "${SHA13_B}.*test/fixtures/sample\.json.*net2.*2\.2.*${SHA13_A}.*rule 8"

# FC14: commit titled Fixture change (net1 Fix 2.2) with net1 row checked with --slice net2 fails naming both tokens (rule 7)
D14="$TMPDIR_ROOT/fc14"
init_repo "$D14"
BASE14="$(git -C "$D14" rev-parse HEAD)"
printf 'net1\t2.2\ttest/fixtures/sample.json\told slice row\n' >> "$D14/fixture_change_allowlist.tsv"
git -C "$D14" add fixture_change_allowlist.tsv
git -C "$D14" commit -q -s -m "Add net1 allowlist row"
printf '{"a": 2}\n' > "$D14/test/fixtures/sample.json"
git -C "$D14" add test/fixtures/sample.json
git -C "$D14" commit -q -s -m "Fixture change (net1 Fix 2.2): replay old slice row"
SHA14="$(git -C "$D14" rev-parse HEAD)"
run_case "FC14" "$D14" "$BASE14" "HEAD" 1 "${SHA14}.*test/fixtures/sample\.json.*net1.*net2.*rule 7"

# FC15: fixture change commit with old subject form Fixture change (Fix 2.2): fails rule 1
D15="$TMPDIR_ROOT/fc15"
init_repo "$D15"
BASE15="$(git -C "$D15" rev-parse HEAD)"
printf 'net2\t2.2\ttest/fixtures/sample.json\tallowed update\n' >> "$D15/fixture_change_allowlist.tsv"
git -C "$D15" add fixture_change_allowlist.tsv
git -C "$D15" commit -q -s -m "Add allowlist row"
printf '{"a": 2}\n' > "$D15/test/fixtures/sample.json"
git -C "$D15" add test/fixtures/sample.json
git -C "$D15" commit -q -s -m "Fixture change (Fix 2.2): old subject format"
SHA15="$(git -C "$D15" rev-parse HEAD)"
run_case "FC15" "$D15" "$BASE15" "HEAD" 1 "${SHA15}.*test/fixtures/sample\.json.*rule 1"

# FC16: three-column row (old format) fails as malformed, naming the line
D16="$TMPDIR_ROOT/fc16"
init_repo "$D16"
BASE16="$(git -C "$D16" rev-parse HEAD)"
printf '2.2\ttest/fixtures/sample.json\told three column format\n' >> "$D16/fixture_change_allowlist.tsv"
git -C "$D16" add fixture_change_allowlist.tsv
git -C "$D16" commit -q -s -m "Add old three-column row"
run_case "FC16" "$D16" "$BASE16" "HEAD" 1 "fixture_change_allowlist\.tsv.*line 2.*rule 5"

# FC17: running without --slice exits non-zero with usage message, and so does --slice NET2
if [ -z "$CASE_FILTER" ] || [ "$CASE_FILTER" = "FC17" ]; then
  D17="$TMPDIR_ROOT/fc17"
  init_repo "$D17"
  BASE17="$(git -C "$D17" rev-parse HEAD)"
  fc17_ok=1
  set +e
  out17a="$(cd "$D17" && python3 -I "$CHECKER" "$BASE17" "HEAD" 2>&1)"
  rc17a=$?
  out17b="$(cd "$D17" && python3 -I "$CHECKER" --slice NET2 "$BASE17" "HEAD" 2>&1)"
  rc17b=$?
  set -e
  if [ "$rc17a" -eq 0 ] || ! printf '%s\n' "$out17a" | grep -Eqi "usage"; then
    echo "FAIL FC17: missing --slice expected non-zero + usage, got rc=$rc17a out=$out17a"
    fc17_ok=0
  fi
  if [ "$rc17b" -eq 0 ] || ! printf '%s\n' "$out17b" | grep -Eqi "usage"; then
    echo "FAIL FC17: --slice NET2 expected non-zero + usage, got rc=$rc17b out=$out17b"
    fc17_ok=0
  fi
  if [ "$fc17_ok" -eq 1 ]; then
    echo "PASS FC17"
    PASS_COUNT=$((PASS_COUNT + 1))
  else
    FAIL_COUNT=$((FAIL_COUNT + 1))
  fi
fi

if [ "$FAIL_COUNT" -ne 0 ]; then
  echo "Fixture commit check self-tests FAILED: $PASS_COUNT passed, $FAIL_COUNT failed."
  exit 1
fi
if [ -n "$CASE_FILTER" ]; then
  echo "Fixture commit check self-test $CASE_FILTER passed."
else
  echo "All fixture commit check self-tests passed (FC1 - FC17)."
fi
