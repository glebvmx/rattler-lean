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
