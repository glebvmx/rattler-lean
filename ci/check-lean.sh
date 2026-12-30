#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../lean"
test "$(lean --version | cut -d' ' -f3 | tr -d ,)" = "4.37.1"
test "$(git -C .lake/packages/mathlib rev-parse HEAD)" = 58f6e1abecd1dd1ec62c854c5c1d0aa266502bcf
lake build STP.Audit
export LEAN_PATH
LEAN_PATH=$(lake env printenv LEAN_PATH)
log=$(mktemp)
trap 'rm -f "$log"' EXIT
lean -DwarningAsError=true STP/Audit.lean | tee "$log"
for name in converges transient uniqueFields Pair.settles Fixtures.triangle; do
  grep -Fxq "'STP.$name' depends on axioms: [propext, Classical.choice, Quot.sound]" "$log"
done
for name in BadTie BadDrop BadRise BadZero BadOverflow; do
  file="../tests/lean/$name.lean"
  line=$(awk -v n="$name" '$1 == "theorem" && $2 == n {print NR}' "$file")
  test -n "$line"
  rc=0
  lean "$file" >"$log" 2>&1 || rc=$?
  if [[ $rc != 1 ]] || ! grep -Fq "$name.lean:$line:" "$log" ||
     ! grep -Fq 'error: Tactic `decide` proved that the proposition' "$log" ||
     ! grep -q 'is false' "$log" || [[ $(grep -c 'error:' "$log") != 1 ]]; then
    cat "$log"
    exit 1
  fi
  echo "$name rejected at the expected false proposition"
done
