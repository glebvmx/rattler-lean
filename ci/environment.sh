#!/usr/bin/env bash
set -euo pipefail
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
