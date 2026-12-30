# STP verification measurements

Source `973d16f2d63d3e47f91a639ef1482fd8d09a7e39` · 20 samples per tool and mode.

The median averages the middle pair for even sample counts. The p95 is the nearest rank at or above 95%. Each sample sums elapsed time and CPU time (user plus system) across sequential commands and takes their largest peak RSS. Cached rows measure reuse. See [the raw records](samples.jsonl) and [the per-sample totals](samples.csv).

## Wall time (ms)

![Wall time](wall.svg)

| Mode | Tool | Min | Median | p95 | Max |
|---|---|---:|---:|---:|---:|
| cold | Lean 4 | 1101.754 | 1247.664 | 1449.283 | 1562.541 |
| cold | AnTT | 78.089 | 83.526 | 95.995 | 103.347 |
| warm | Lean 4 | 680.535 | 775.572 | 880.843 | 888.226 |
| warm | AnTT | 73.199 | 80.913 | 88.788 | 93.375 |
| cached | Lean 4 | 603.512 | 625.935 | 679.126 | 680.602 |
| cached | AnTT | 33.405 | 34.695 | 41.417 | 43.947 |

## CPU time (ms)

![CPU time](cpu.svg)

| Mode | Tool | Min | Median | p95 | Max |
|---|---|---:|---:|---:|---:|
| cold | Lean 4 | 1101.146 | 1246.831 | 1448.230 | 1561.678 |
| cold | AnTT | 77.910 | 83.330 | 95.770 | 103.114 |
| warm | Lean 4 | 680.204 | 775.254 | 880.510 | 887.706 |
| warm | AnTT | 73.027 | 80.692 | 88.586 | 93.138 |
| cached | Lean 4 | 516.953 | 552.394 | 613.862 | 626.179 |
| cached | AnTT | 33.245 | 34.517 | 41.251 | 43.690 |

## Peak RSS (MiB)

![Peak RSS](rss.svg)

| Mode | Tool | Min | Median | p95 | Max |
|---|---|---:|---:|---:|---:|
| cold | Lean 4 | 862.297 | 862.414 | 862.418 | 862.418 |
| cold | AnTT | 53.750 | 53.750 | 53.750 | 53.750 |
| warm | Lean 4 | 862.363 | 862.414 | 862.449 | 862.477 |
| warm | AnTT | 53.750 | 53.750 | 53.750 | 53.750 |
| cached | Lean 4 | 644.941 | 645.037 | 655.074 | 655.102 |
| cached | AnTT | 40.770 | 40.770 | 40.770 | 40.770 |
