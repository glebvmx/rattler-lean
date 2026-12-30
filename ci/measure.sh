#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ANTT_LIB:?}" "${BENCH_CPU:?}" "${1:?output directory}"
[[ $BENCH_CPU =~ ^[0-9]+$ ]]
test -z "$(git status --porcelain --untracked-files=normal)"
export RUN OUT ANTT_CACHE_DIR LEAN_PATH
RUN=$(mktemp -d)
trap 'rm -rf "$RUN"' EXIT
mkdir "$1"
OUT=$(realpath "$1")
echo 'round,tool,mode,attempt,host_busy_pct,cpu_busy_pct' > "$OUT/load.csv"
mkdir -p "$RUN/.deps/antt" "$RUN/obj/STP"
ln -s "$(realpath "$ANTT_LIB")" "$RUN/.deps/antt/lib"
cp -r antt "$RUN/"
(cd "$RUN/antt"; ANTT_CACHE_DIR="$RUN/cold" antt check --no-advice -j 1 src/Model.antt
 ANTT_CACHE_DIR="$RUN/warm" antt check --no-advice -j 1 src/Proof.antt)
ANTT_CACHE_DIR="$RUN/cache"
(cd lean; lake build STP.Proof)
LEAN_PATH="$RUN/obj:$(cd lean; lake env printenv LEAN_PATH)"
go build -o "$RUN/bench" ./cmd/bench
taskset -c "$BENCH_CPU" "$RUN/bench" -out "$OUT" -n "${2:-20}" -sha "$(git rev-parse HEAD)"
go run ./cmd/report -dir "$OUT"
(
  cd "$RUN"
  stat -c '%s %n' obj/STP/{Model,Proof}.olean{,.private,.server} cache/stp.{Model,Proof}.oantt
) > "$OUT/artifacts.txt"
bash ci/environment.sh > "$OUT/environment.txt"
