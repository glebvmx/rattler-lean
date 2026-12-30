#!/usr/bin/env bash
set -euo pipefail
: "${RUN:?}" "${ANTT_CACHE_DIR:?}" "${BENCH_CPU:?}" "${OUT:?}"
phase=$1 tool=$2 mode=$3 round=$4
obj="$RUN/obj/STP"
if [[ $phase == verify ]]; then
  if [[ $tool == antt ]]; then
    test -s "$ANTT_CACHE_DIR/stp.Proof.oantt"
    test -s "$ANTT_CACHE_DIR/stp.Model.oantt"
  elif [[ $mode == cached ]]; then
    cmp "$RUN/proof-time" <(stat -c %y lean/.lake/build/lib/lean/STP/Proof.olean)
  else
    test -s "$obj/Model.olean"
    test -s "$obj/Proof.olean"
  fi
  exit
fi
source ci/wait-quiet.sh
if [[ $tool == lean ]]; then
  case $mode in
    cold) mkdir -p "$obj"; rm -f "$obj"/{Model,Proof}.{olean*,ir} ;;
    warm) test -s "$obj/Model.olean"; rm -f "$obj"/Proof.{olean*,ir} ;;
    cached) stat -c %y lean/.lake/build/lib/lean/STP/Proof.olean > "$RUN/proof-time" ;;
  esac
else
  if [[ $mode != cached ]]; then
    test "$ANTT_CACHE_DIR" = "$RUN/cache"
    rm -rf "$RUN/cache"
    cp -a "$RUN/$mode" "$RUN/cache"
    test ! -e "$RUN/cache/stp.Proof.oantt"
  fi
  case $mode in
    cold) test ! -e "$RUN/cache/stp.Model.oantt" ;;
    warm) test -s "$RUN/cache/stp.Model.oantt" ;;
    cached) test -s "$RUN/cache/stp.Proof.oantt" ;;
  esac
fi
