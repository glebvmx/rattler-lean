#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Separate untimed Linux runs. Keep one coherent status snapshot at the
# largest observed RSS, plus the union of mapped .olean paths over the run.
set -euo pipefail
: "${RUN:?}" "${OUT:?}" "${BENCH_CPU:?}" "${MATHLIB_PATH:?}"
[[ $RUN == /* && $OUT == /* && $BENCH_CPU =~ ^[0-9]+$ ]]
csv="$OUT/residency.csv"
(set -C; echo 'round,tool,mode,samples,vmrss_kib,rssanon_kib,rssfile_kib,rssshmem_kib,mathlib_oleans,all_oleans' > "$csv")

observe() {
  awk -v root="/proc/$1/" -v exe="$2" '
    BEGIN {
      status = root "status"
      maps = root "maps"
      while (1) {
        name = state = ""
        rss = anon = file = shared = -1
        while ((getline < status) > 0) {
          if ($1 == "Name:") name = $2
          if ($1 == "State:") state = $2
          if ($1 == "VmRSS:") rss = $2 + 0
          if ($1 == "RssAnon:") anon = $2 + 0
          if ($1 == "RssFile:") file = $2 + 0
          if ($1 == "RssShmem:") shared = $2 + 0
        }
        close(status)
        if (name == "" || state == "Z" || state == "X") break
        if (name == exe && rss > 0 && anon >= 0 && file >= 0 && shared >= 0) {
          samples++
          if (rss > peak) {
            peak = rss
            row = rss "," anon "," file "," shared
          }
          # Count base module files once, even if several segments appear.
          # A mapping alone provides no evidence that all pages are resident.
          while ((getline < maps) > 0) {
            if ($0 !~ /[.]olean$/ || !index($0, "/")) continue
            path = substr($0, index($0, "/"))
            if (path in seen) continue
            seen[path] = 1
            total++
            if (path ~ /\/Mathlib(\/|[.]olean$)/) mathlib++
          }
          close(maps)
        }
        if (system("sleep 0.005") != 0) exit 1
      }
      if (!samples) exit 1
      print samples "," row "," mathlib+0 "," total+0
    }'
}

probe() (
  round=$1 tool=$2 mode=$3
  cd "$RUN/$tool-$mode"
  if [[ $tool == antt ]]; then
    export ANTT_CACHE_DIR="$RUN/probe-cache-$mode-$round"
    test ! -e "$ANTT_CACHE_DIR"
    cp -a "$RUN/warm" "$ANTT_CACHE_DIR"
    artifact="$ANTT_CACHE_DIR/stp.Proof.oantt"
    test -s "$ANTT_CACHE_DIR/stp.Model.oantt"
    test ! -e "$artifact"
    command=(antt check -j 1 src)
  else
    export LEAN_PATH="$PWD"
    if [[ $tool != core ]]; then LEAN_PATH="$PWD:$MATHLIB_PATH"; fi
    test -s STP/Model.olean
    rm -f STP/Proof.olean* STP/Proof.ir
    artifact=STP/Proof.olean
    command=(lean -j1 -o "$artifact" STP/Proof.lean)
  fi
  taskset -c "$BENCH_CPU" "${command[@]}" &
  pid=$!
  stats=$(observe "$pid" "${command[0]}") || stats=
  wait "$pid"
  test -s "$artifact"
  if [[ -z $stats ]]; then
    echo "No usable RSS sample for $round/$tool/$mode" >&2
    exit 1
  fi
  echo "$round,$tool,$mode,$stats" >> "$csv"
)

for round in 1 2 3; do
  for mode in proof imports; do
    for tool in release matched core antt; do
      probe "$round" "$tool" "$mode"
    done
  done
done
