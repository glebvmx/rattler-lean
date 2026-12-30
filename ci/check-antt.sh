#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ANTT_LIB:?Set ANTT_LIB to the pinned antt/lib directory}"
test -f "$ANTT_LIB/antt-project.json"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export ANTT_CACHE_DIR="$work/cache"
mkdir -p "$work/.deps/antt"
ln -s "$(realpath "$ANTT_LIB")" "$work/.deps/antt/lib"
cp -r antt "$work/"
cp tests/antt/Witness.antt "$work/antt/src"
echo 'pub mod Witness' >>"$work/antt/src/Lib.antt"
(
  cd "$work/antt"
  antt check --no-cache src
  antt check src
)
for name in Proof.converges Proof.transient Proof.uniqueFields Witness.two-bridge; do
  antt-core --kernel both --allow-native-ext nat --show "stp.$name" "$ANTT_CACHE_DIR" >"$work/core" 2>&1 || { tail -c 800 "$work/core"; exit 1; }
  grep -Fx 'kernel: new' "$work/core"
  grep -Fx 'kernel: proved' "$work/core"
  grep -F "\"stp.$name\" :" "$work/core"
  grep -E '^-- it rests on .*axioms: none$' "$work/core"
  grep -Fx 'passed' "$work/core"
done
for name in BadTie BadDrop BadRise BadZero BadOverflow; do
  goal="bad-$(echo "${name#Bad}" | tr A-Z a-z)"
  cp tests/antt/"$name".antt "$work/antt/src/"
  echo "pub mod $name" >>"$work/antt/src/Lib.antt"
  rc=0
  (cd "$work/antt"; antt check --no-cache "src/$name.antt") >"$work/log" 2>&1 || rc=$?
  if [[ $rc != 1 ]] || ! grep -Fq "TacticRefused: in \`$goal\`:" "$work/log" ||
      ! grep -Fq '1 rejected, 0 with holes' "$work/log" ||
      [[ $(grep -c 'TacticRefused:' "$work/log") != 1 ]]; then
    cat "$work/log"
    exit 1
  fi
  echo "$name rejected at $goal"
done
