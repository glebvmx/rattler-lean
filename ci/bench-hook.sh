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
# Sample host and logical CPU utilization before each measurement. Retain
# every preflight, even when it delays the next sample. Never drop a timing.
for ((i=1; i<=1200; i++)); do
  grep -E "^cpu($BENCH_CPU)? " /proc/stat > "$RUN/prev"
  sleep 0.5
  if awk -v cpu="cpu$BENCH_CPU" -v id="$round,$tool,$mode,$i" '
    $1=="cpu" || $1==cpu {
      total=$2+$3+$4+$5+$6+$7+$8+$9
      if(NR==FNR){t[$1]=total; idle[$1]=$5; next}
      d=total-t[$1]; load[$1]=d>0 ? 100*(1-($5-idle[$1])/d) : 100
    }
    END {printf "%s,%.2f,%.2f\n",id,load["cpu"],load[cpu]
         exit !(cpu in t && load["cpu"]<50 && load[cpu]<25)}
  ' "$RUN/prev" /proc/stat >> "$OUT/load.csv"; then break; fi
done
((i<=1200)) || exit 1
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
