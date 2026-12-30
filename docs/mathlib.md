# What does Mathlib cost in the STP proof?

**The Mathlib import accounts for 47.63% of the wall-time gap and 60.25% of the peak RSS gap** in this warm rerun. This estimate comes from comparing **identical proof source** with and without one import. Even without Mathlib, Lean took 5.10× the time and reached 7.02× the peak RSS of AnTT on these files.

| Warm check, 20 runs each | Median wall, ms | Median CPU, ms | Median peak RSS, MiB |
|---|---:|---:|---:|
| A · Lean as released | 660.172 | 659.975 | 862.770 |
| B · Portable Lean with Mathlib | 662.406 | 662.175 | 864.531 |
| C · Portable Lean without Mathlib | 383.799 | 383.623 | 377.092 |
| D · AnTT as released | 75.288 | 75.110 | 53.750 |

The new A/D ratios are **8.77×** and **16.05×**. The [release series](../results/v0.1.0/summary.md) gave 9.59× and 16.04×. Run times varied on this shared machine. We cannot assign exact shares retrospectively to the earlier run.

## Accounting for the gap

| Change | Wall, ms | Share | Peak RSS, MiB | Share |
|---|---:|---:|---:|---:|
| A−B · Adapt the proof while retaining Mathlib | −2.233 | −0.38% | −1.762 | −0.22% |
| B−C · Remove the Mathlib import | 278.606 | 47.63% | 487.439 | 60.25% |
| C−D · Remaining system and proof differences | 308.512 | 52.75% | 323.342 | 39.97% |
| A−D · Total | **584.885** | **100%** | **809.020** | **100%** |

Differences use unrounded medians. A negative sign means B was slightly more expensive than A. The paired middle half of A−B spans −17.847 to 26.013 ms, so the small time difference provides little evidence about the speed of the rewrite. For B−C the paired median was 285.770 ms and the middle half spanned 254.199 to 293.905 ms. In practice, changing A directly to C saved **276.373 ms and 485.678 MiB**.

![Median and p95 wall time for proof and control processes](../results/mathlib/ablation.svg)

### Where the time goes

Removing all proof declarations but keeping imports preserves **227.339 ms** of B−C, or **81.60%**. This points to the work of starting a process with the larger imported environment. The remaining 51.267 ms is the change in the incremental cost of including the proof. The experiment cannot divide that increment among individual tactics, the elaborator and the kernel.

Of the **308.512 ms** still separating C and D, **111.802 ms** is visible with only imports (147.413 vs 35.611 ms). Including the proof adds 236.387 ms in C and 39.677 ms in D. The difference of these increments is **196.710 ms**. It includes parsing, elaboration, automation, kernel work and serialization. Different proof terms, library interfaces, cache policies and AnTT's native arithmetic remain in play. No kernel-only speed ratio follows from these data.

### Why the memory ratio is large

The imports-only B0−C0 gap is **479.221 MiB**, 98.31% of B−C. Even without Mathlib, an empty Lean module reaches **243.883 MiB**. Adding only the Omega tactic import brings it to **350.086 MiB**, close to C0 at 350.154 MiB. D0 reaches 42.270 MiB. Thus 307.885 MiB of the 323.342 MiB residual is already visible with no proof declarations.

In [24 separate diagnostic runs](../results/mathlib/residency.csv) we sampled Linux process status and mappings. The table shows per-column medians over the three runs with proof declarations for each condition.

| Process | File-backed RSS, MiB | Anonymous RSS, MiB | Distinct mapped Lean modules | Under Mathlib |
|---|---:|---:|---:|---:|
| A | 782.707 | 80.008 | 2,064 | 427 |
| B | 784.469 | 65.965 | 2,064 | 427 |
| C | 317.723 | 57.270 | 932 | 0 |
| D | 34.812 | 18.422 | — | — |

Most of the observed change is in file-backed pages. Those pages can be shared or reclaimed. A 16× ratio in process RSS does **not** imply a 16× ratio in private heap use. The [probe](../ci/probe-rss.sh) takes the status snapshot with the highest observed RSS per run and counts distinct base `.olean` paths seen over the process lifetime. It requests a 5 ms sleep between polls, which also take time. Sampling can miss the peak. Mappings include partially resident files, and file-backed RSS also covers executables and shared libraries. Only the timed series uses the kernel-reported process high-water mark.

## How to read the experiment

The [original warm comparison](../results/v0.1.0/summary.md) gave 775.572 versus 80.913 ms and 862.414 versus 53.750 MiB. Those are ratios of **whole processes**. We kept the released proofs and reran both endpoints in the new series so every subtraction compares measurements from the same experiment. This study covers the warm case only. A model is already checked, the proof is always fresh and the OS page cache remains warm.

| ID | What the process checks | Mathlib |
|---|---|---|
| A | [Released Lean proof](../lean/STP/Proof.lean) using a finite sum | Original import |
| B | [Portable Lean proof](../ci/portable-lean.sh) using recursion and `Nat` lemmas | Original import |
| C | Same portable proof, same definitions | No |
| D | [Released AnTT proof](../antt/src/Proof.antt) with native naturals | No |

The sole source difference between B and C is `public import Mathlib.Algebra.BigOperators.Group.Finset.Basic` in the model. Only A and B see the Lake package path. B−C therefore includes the import's transitive dependencies and any effects of the larger environment on tactics and elaboration. A−B captures the rewrite in the presence of Mathlib. There is no feasible fourth Lean cell with the original `Finset` proof and no Mathlib. This decomposition depends on the chosen order of changes.

The [generator](../ci/portable-lean.sh) replaces the sum by $W(0)=0$, $W(i+1)=W(i)+w(i)$, spells out natural-number lemmas and leaves the trace assumptions intact. Outside the timers, Lean proves equality to the released finite sum for every sequence and length by induction. It then recovers the released convergence statement over the portable definitions by rewriting **both** the tightness premise and the conclusion. The other definitions correspond by source transformation. The [audit](../results/mathlib/equivalence.log) covers both variants, their eight theorems and the bridge. Mathlib is available to the bridge only after C has compiled on its own. The [cross-system correspondence](theorem.md) still relies on mathematical review.

A0 through D0 retain each input's imports but omit proof declarations. These controls write an output module too. AnTT's D0 also emits an unused-import warning. Init compiles an empty Lean module. Omega adds just `Lean.Elab.Tactic.Omega`. All controls measure process startup and module handling together. Subtracting a control estimates the additional cost of having the proof present. Lazy loading, output size and different elaboration strategies can all affect this difference.

## Measurement and evidence

The [source commit](https://github.com/glebvmx/rattler-lean/commit/92f07bd8d136f3649090b551474bc7b65b70419f) precedes publication of the data. The [host and binary record](../results/mathlib/environment.txt) matches [v0.1.0](../results/v0.1.0/environment.txt) through the five executable hashes. Files resided on the Kingston NV3. The Ryzen 9 5900X was shared. Each process ran with one worker on logical CPU 11. We retained every observation, including slow ones. The [preflight log](../results/mathlib/load.csv) records all half-second polls with host and CPU thresholds of 50% and 25%. Activity can change during a run.

The [runner](../cmd/bench/ablation.go) rotates the ten conditions and reverses each second round. Each condition appears twice in each position and before every other condition ten times. The [hook](../ci/ablation-hook.sh) removes Lean proof objects or restores a copy of the AnTT dependency and model cache before each check. Direct invocations use `lean -j1 -o STP/Proof.olean STP/Proof.lean` or `antt check -j 1 src`. The latter also handles the library root. Preparation, toolchains, dependency and model builds, equivalence checks, cache copies, integrity checks, memory probes and the separate AnTT kernel audit all lie outside the timings.

Linux process accounting supplies CPU and peak RSS. Wall time uses the Go monotonic clock. Each median averages positions 10 and 11. Nearest-rank p95 is position 19 of 20. The [generated report](../results/mathlib/summary.md) includes paired within-round differences and quartiles. Shares divide differences of condition medians by A−D, so they add up. They are specific to this workload and machine. Small signed terms can reflect run-to-run variation.

[Raw UTC samples](../results/mathlib/samples.jsonl) · [CSV](../results/mathlib/samples.csv) · [Console, UTC+03](../results/mathlib/full.log) · [Input hashes](../results/mathlib/inputs.sha256) · [SHA-256 checks](../results/mathlib/SHA256SUMS) · [Reproduction](reproduce.md#mathlib-experiment)
