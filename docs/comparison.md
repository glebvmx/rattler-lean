# Comparing the two proofs

The [Mathlib experiment](mathlib.md) revisits the warm measurements with a matched Lean proof, imports-only controls and Linux memory diagnostics. The numbers below refer to the original v0.1.0 series.

## What the measurements include

The [timed commit](https://github.com/glebvmx/rattler-lean/commit/973d16f2d63d3e47f91a639ef1482fd8d09a7e39) contains the proofs, controls and Go runner. The report was added afterwards so a commit never has to contain its own SHA. The [host record](../results/v0.1.0/environment.txt) gives binary hashes, OS and RAM. The work tree, toolchains, caches and temporary files were on a Kingston NV3. Both checkers used logical CPU 11 with one worker. The test host was shared. Before each sample we measured utilization for half a second and waited for less than 50% host load and 25% on the selected CPU. [137 preflight observations](../results/v0.1.0/load.csv) led to 120 samples. Contention and frequency changes during a measurement remain possible.

We ran a separate smoke round, then 20 complete rounds, alternating the leading system. Every process in the published [raw series](../results/v0.1.0/samples.jsonl) exited successfully. There is no timing-based exclusion. Raw times use UTC, the [console log](../results/v0.1.0/full.log) uses UTC+03:00. Median averages the two middle observations. Nearest-rank p95 is observation 19 of 20 after sorting, so one should expect substantial uncertainty in the tail.

| Mode | Lean | AnTT |
|---|---|---|
| Cold | Two direct Lean invocations write Model and Proof to a fresh output tree | One directory check from the external-dependencies-only seed |
| Warm | Direct Lean invocation after removing the proof outputs | Directory check seeded with dependencies and Model, no cached proof |
| Cached | Lake checks whether its STP.Proof target is current | AnTT checks a fully cached directory |

All modes include process startup. Cold refers to project checks with prepared dependencies and a running OS. We did not evict filesystem pages. Lean uses a separate prebuilt Lake tree for cached lookups. Benchmark preparation, download, dependency builds, the positive witness, negative controls and dual-kernel audit are outside the timed intervals. In [the log](../results/v0.1.0/full.log), the two AnTT file checks before round one prepare the seeds. In each round only the cached lookup can reuse Proof.

The Go runner sums monotonic elapsed intervals and user plus system CPU times for sequential processes. It takes the maximum Linux wait4 peak RSS across those calls. RSS counts resident mappings and may include shared pages. The cached row measures different build front ends and cannot establish that a proof was checked. The [full distributions](../results/v0.1.0/summary.md) show a smaller cold-to-warm difference in AnTT. One plausible contributor is Lean's second process loading imports. The experiment cannot isolate the cost of a tactic, kernel or type theory.

| Size or structure | Lean | AnTT |
|---|---:|---:|
| Model lines | 71 | 62 |
| Proof lines | 133 | 105 |
| Top-level proof declarations | 8 | 10 |
| Model object bytes | 68,208 | 17,412 |
| Proof object bytes | 365,896 | 62,062 |
| Warm median CPU, ms | 775.254 | 80.692 |
| Warm median peak RSS, MiB | 862.414 | 53.750 |

Lines include comments and blanks, excluding project glue, examples and controls. Lean nests the budget and distance inductions inside other proofs. AnTT names more intermediate results. [Object sizes](../results/v0.1.0/artifacts.txt) include the public, private and server olean data or the corresponding oantt files. Formats and retained metadata differ. The measured Lake package directory includes Git data and compiled dependencies. The AnTT library size covers source only. These two disk footprints are provided for planning, not as a ratio of logical dependencies.

## What it took to write and debug

* **Expressiveness.** Lean packages the cable obligations in a named structure and uses a finite sum. Expanding the sum takes a library lemma. AnTT represents the same requirements as a tuple and the weight computes recursively. The latter works directly in the inductive step but positional fields need extra care in review.
* **Automation.** Lean's spend proof splits the two election decisions, rewrites both masses, then calls omega. AnTT exposes the Boolean guard to grind_qf. AnTT's missing lemma compresses the case split on a changing sender and last-copy receipt. Lean spells out those cases. The shorter proof requires knowing which local facts automation sees.
* **Diagnostics.** In the Lean fixtures a beta-redex around a weighted index obscured arithmetic for omega. An explicit change exposed the multiplication. The false-control suite uses decide, which identifies the false proposition. AnTT reports TacticRefused with the declaration and the failed arithmetic tactic. A command returning an arbitrary nonzero exit code would miss a broken import.
* **Agent workflow.** Lean's named fields make a small edit easy to localize. Lake provides a pinned dependency graph and axiom queries. AnTT's small standalone project supports rapid single-file feedback. Checking the root file alone can skip children, so acceptance uses a directory check and named core declarations. Both workflows benefited from keeping the signature and concrete witnesses separate. No developer-time or token-efficiency claim was measured.

## Trust and independent review

**Lean.** The trusted path includes the Lean kernel, primitives, compiled imports, source-to-statement correspondence, distribution, compiler/runtime and platform. The [axiom audit](../results/v0.1.0/lean.log) lists propext, Classical.choice and Quot.sound for both theorems, for field uniqueness and for the instantiated convergence theorem. These are the [standard principles](https://lean-lang.org/doc/reference/latest/ValidatingProofs/) of propositional extensionality, choice and soundness of quotients. The audit does not show they are all mathematically necessary. No project postulate, admitted proof or native-evaluation axiom is accepted.

**AnTT.** The [audit](../results/v0.1.0/antt.log) checks source without cache, repeats into an empty cache, and checks the resulting core declarations with both kernels. All four named targets report zero axioms. The nat extension supplies native arithmetic. The two kernels share parts of their implementation and input format. Serialization, native operations, the statement printer, Rust toolchain, allocator, runtime and platform remain trusted. The [core checker documentation](https://github.com/glebvmx/rattler/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/core-checker.md) details these limits. The upstream account of the slower kernel's metatheory also uses Lean. The results cannot be treated as statistically independent.

**Review.** A separate AI reviewer examined the [four core files](https://github.com/glebvmx/rattler-lean/commit/6b379990a0bedb7950f3612c0570f6c37f9fb271), including the quantifiers, induction steps, feasibility certificate, non-circularity and parent hypothesis. It found no logical blocker. It flagged the distinction between rank and separate fields, now explicit in [the statement](theorem.md), and the need to confirm the arithmetic steps by kernel checks. The logs above address the latter. This is a static second review plus machine checks. No human peer review is claimed.

The Lean author and AnTT author worked separately from the shared mathematical goal and had access to existing upstream material. Neither proof imports, translates or invokes the other. Shared design errors, tooling, hardware and related AI models can correlate mistakes. The proof obligation is conditional on the specified trace. The main remaining engineering question is how to prove that every concrete message delivery refines that trace.
