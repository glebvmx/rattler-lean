# Matched proof and import costs

Source `92f07bd8d136f3649090b551474bc7b65b70419f` · 20 rounds · [Raw samples](samples.jsonl) · [CSV](samples.csv)

![Wall time for proof and import variants](ablation.svg)

Each cell shows the median and p95. CPU combines user and system time.

| ID | Condition | Wall (ms) | CPU (ms) | Peak RSS (MiB) |
|---|---|---:|---:|---:|
| A | release/proof | 660.172 / 892.618 | 659.975 / 890.727 | 862.770 / 862.828 |
| B | matched/proof | 662.406 / 774.366 | 662.175 / 774.108 | 864.531 / 864.543 |
| C | core/proof | 383.799 / 460.298 | 383.623 / 459.883 | 377.092 / 377.098 |
| D | antt/proof | 75.288 / 92.806 | 75.110 / 92.526 | 53.750 / 53.750 |
| A0 | release/imports | 366.832 / 494.250 | 366.439 / 492.289 | 829.379 / 829.387 |
| B0 | matched/imports | 374.752 / 495.572 | 374.533 / 495.333 | 829.375 / 829.383 |
| C0 | core/imports | 147.413 / 200.991 | 147.210 / 200.698 | 350.154 / 350.160 |
| D0 | antt/imports | 35.611 / 39.215 | 35.463 / 39.038 | 42.270 / 42.270 |
| Init | init/imports | 111.479 / 131.617 | 111.231 / 131.379 | 243.883 / 243.910 |
| Omega | omega/imports | 144.084 / 221.081 | 143.907 / 220.863 | 350.086 / 350.090 |

## What changes across comparisons?

Subtracting condition medians gives three signed differences that sum to A−D. Shares use cumulative rounding to two decimals. A zero denominator gives n/a. Paired differences subtract observations from the same round before taking the median. Their medians need not add up. Q1 and Q3 describe the middle of the observed distribution. All percentiles use nearest rank. The median averages the two middle observations.

RSS differences compare whole-process peaks. They cannot measure memory allocated by a particular proof stage.

### Wall time (ms)

| Contrast | Difference of medians | Share of A−D | Paired median | Paired Q1 to Q3 |
|---|---:|---:|---:|---:|
| A−B · Proof adaptation | -2.233 | -0.38% | -14.878 | -17.847 to 26.013 |
| B−C · Mathlib with matched proof | 278.606 | 47.63% | 285.770 | 254.199 to 293.905 |
| C−D · Remaining gap | 308.512 | 52.75% | 307.116 | 293.407 to 338.530 |
| A−D · Total | 584.885 | 100.00% | 586.550 | 570.365 to 659.148 |
| B0−C0 · Imports only | 227.339 | 38.87% | 221.383 | 214.097 to 247.360 |

The import-only contrast B0−C0 is **81.60%** of B−C. It overlaps the matched comparison and is excluded from the sum.

### CPU time (ms)

| Contrast | Difference of medians | Share of A−D | Paired median | Paired Q1 to Q3 |
|---|---:|---:|---:|---:|
| A−B · Proof adaptation | -2.200 | -0.38% | -14.880 | -17.849 to 25.998 |
| B−C · Mathlib with matched proof | 278.551 | 47.63% | 285.760 | 254.299 to 293.852 |
| C−D · Remaining gap | 308.513 | 52.75% | 307.012 | 293.377 to 338.450 |
| A−D · Total | 584.865 | 100.00% | 586.521 | 570.305 to 659.172 |
| B0−C0 · Imports only | 227.323 | 38.87% | 221.317 | 214.036 to 247.362 |

The import-only contrast B0−C0 is **81.61%** of B−C. It overlaps the matched comparison and is excluded from the sum.

### Peak RSS (MiB)

| Contrast | Difference of medians | Share of A−D | Paired median | Paired Q1 to Q3 |
|---|---:|---:|---:|---:|
| A−B · Proof adaptation | -1.762 | -0.22% | -1.766 | -1.770 to -1.762 |
| B−C · Mathlib with matched proof | 487.439 | 60.25% | 487.441 | 487.438 to 487.461 |
| C−D · Remaining gap | 323.342 | 39.97% | 323.342 | 323.312 to 323.344 |
| A−D · Total | 809.020 | 100.00% | 809.020 | 809.016 to 809.023 |
| B0−C0 · Imports only | 479.221 | 59.23% | 479.223 | 479.219 to 479.227 |

The import-only contrast B0−C0 is **98.31%** of B−C. It overlaps the matched comparison and is excluded from the sum.
