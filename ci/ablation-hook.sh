#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
: "${RUN:?}" "${ANTT_CACHE_DIR:?}" "${BENCH_CPU:?}" "${OUT:?}"
phase=$1 tool=$2 mode=$3 round=$4
obj="$RUN/$tool-$mode/STP"
if [[ $phase == prepare ]]; then
  source ci/wait-quiet.sh
  if [[ $tool == antt ]]; then
    test "$ANTT_CACHE_DIR" = "$RUN/cache"
    rm -rf "$RUN/cache"
    cp -a "$RUN/warm" "$RUN/cache"
    test -s "$RUN/cache/stp.Model.oantt"
    test ! -e "$RUN/cache/stp.Proof.oantt"
  else
    rm -f "$obj"/Proof.{olean*,ir}
    if [[ $tool != init && $tool != omega ]]; then test -s "$obj/Model.olean"; fi
  fi
elif [[ $phase == verify ]]; then
  if [[ $tool == antt ]]; then
    test -s "$RUN/cache/stp.Proof.oantt"
    cmp "$RUN/warm/stp.Model.oantt" "$RUN/cache/stp.Model.oantt"
  else
    test -s "$obj/Proof.olean"
  fi
else
  exit 1
fi
