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
{
  uname -smr
  lscpu | grep -E '^(Model name:|Architecture:|CPU\(s\):|Thread\(s\) per core:|Core\(s\) per socket:)'
  grep MemTotal /proc/meminfo
  echo "Logical CPU $BENCH_CPU"
  lean --version
  lake --version
  go version
  git -C lean/.lake/packages/mathlib rev-parse HEAD
  for t in lean lake antt antt-core go; do echo "$t $(sha256sum < "$(command -v "$t")" | cut -d' ' -f1)"; done
  wc -l lean/STP/{Model,Proof}.lean antt/src/{Model,Proof}.antt
  du -sb lean/.lake/packages | cut -f1 | sed 's/^/Lean Lake packages, bytes including Git metadata and builds: /'
  du -sbL "$ANTT_LIB" | cut -f1 | sed 's/^/AnTT library sources, bytes: /'
} > "$OUT/environment.txt"
