#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Measure warm rechecking only. Toolchains, packages and models are inputs.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ANTT_LIB:?}" "${BENCH_CPU:?}" "${1:?new output directory}"
[[ $BENCH_CPU =~ ^[0-9]+$ ]]
test -z "$(git status --porcelain --untracked-files=normal)"
unset LEAN_PATH
export RUN OUT ANTT_CACHE_DIR MATHLIB_PATH
RUN=$(mktemp -d)
trap 'rm -rf "$RUN"' EXIT
mkdir "$1"
OUT=$(realpath "$1")
MATHLIB_PATH=$(bash ci/packages.sh)
bash ci/environment.sh > "$OUT/environment.txt"
bash ci/check-portable.sh > "$OUT/equivalence.log"
bash ci/portable-lean.sh "$RUN"
mkdir -p "$RUN/release-proof/STP"
cp lean/STP/{Model,Proof}.lean "$RUN/release-proof/STP/"
for arm in matched core; do mv "$RUN/$arm" "$RUN/$arm-proof"; done
cmp "$RUN"/{matched,core}-proof/STP/Proof.lean
cmp <(grep -v '^public import Mathlib[.]' "$RUN/matched-proof/STP/Model.lean") "$RUN/core-proof/STP/Model.lean"
for arm in release matched core; do
  (
    cd "$RUN/$arm-proof"
    export LEAN_PATH=$PWD
    if [[ $arm != core ]]; then LEAN_PATH="$PWD:$MATHLIB_PATH"; fi
    lean -j1 -o STP/Model.olean STP/Model.lean
  )
  cp -r "$RUN/$arm-proof" "$RUN/$arm-imports"
  sed '/^public section/,$d' "$RUN/$arm-proof/STP/Proof.lean" > "$RUN/$arm-imports/STP/Proof.lean"
done
mkdir -p "$RUN"/{init,omega}-imports/STP
printf 'module\n' > "$RUN/init-imports/STP/Proof.lean"
printf 'module\nimport Lean.Elab.Tactic.Omega\n' > "$RUN/omega-imports/STP/Proof.lean"

mkdir -p "$RUN/.deps/antt"
ln -s "$(realpath "$ANTT_LIB")" "$RUN/.deps/antt/lib"
for mode in proof imports; do cp -r antt "$RUN/antt-$mode"; done
grep '^from ' antt/src/Proof.antt > "$RUN/antt-imports/src/Proof.antt"
(cd "$RUN/antt-proof"; ANTT_CACHE_DIR="$RUN/warm" antt check --no-advice -j 1 src/Proof.antt)
ANTT_CACHE_DIR=$RUN/cache
(cd "$RUN"; sha256sum Equivalence.lean */STP/*.lean antt-*/src/*.antt) > "$OUT/inputs.sha256"

go build -o "$RUN/bench" ./cmd/bench
echo 'round,tool,mode,attempt,host_busy_pct,cpu_busy_pct' > "$OUT/load.csv"
taskset -c "$BENCH_CPU" "$RUN/bench" -ablation -hook ci/ablation-hook.sh \
  -out "$OUT" -n 20 -sha "$(git rev-parse HEAD)" > "$OUT/full.log" 2>&1
for n in 0 10; do
  test "$(grep -c "^src/Proof.antt: $n declaration(s) admitted, 0 rejected, 0 with holes$" "$OUT/full.log")" = 20
done
test "$(grep -c '^src/Model.antt: .*unchanged since it was last checked' "$OUT/full.log")" = 40
go run ./cmd/ablation-report -dir "$OUT"
bash ci/probe-rss.sh > "$OUT/probe.log" 2>&1
(cd "$OUT"; sha256sum * > "$RUN/SHA256SUMS"; mv "$RUN/SHA256SUMS" .)
