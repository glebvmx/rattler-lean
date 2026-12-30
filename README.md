# Cross-Verification of Spanning Tree Protocol with Lean 4 and AnTT

[Русский](README.ru.md) · [Theorem](docs/theorem.md) · [Results](results/v0.1.0/summary.md) · [Reproduce](docs/reproduce.md) · [Trust and review](docs/comparison.md)

**How many successful deliveries can a static STP network make before its queues must be empty?** We checked the same conditional bound in [Lean 4 with Mathlib](lean/STP/Proof.lean#L97) and [AnTT](antt/src/Proof.antt#L79). Both proofs also recover the exact rank at the end of a certified path.

Write a bridge's rank as $2^{32}r+c$ for root ID $r$ and cost $c$. Let $M_0$ be the initial mass of ranks and $Q_0$ the number of pending frames. For a walk from a boot candidate $r$ to $v$ with a matching graph certificate and cost $C$, the [local delivery rules](docs/theorem.md) imply

$$
t \ge 256M_0 + Q_0 \implies Q_t=0 \ \land\ L_t(v)=2^{32}r+C.
$$

The deadline can be loose. In the [two-bridge example](lean/STP/Witness.lean), two deliveries suffice. The bound is 1,099,511,627,778. A delayed message carrying the old root is still in the queue after the first delivery.

We also prove that no nonempty chain of parent pointers in a **single snapshot** can return to its start. A forwarding loop during a topology change is a different question. The study excludes timers, failures and restarts.

## Verification cost

20 observations per system and mode on the same Ryzen 9 5900X. Times below are wall-clock milliseconds. Every cold and warm sample checks the proof again.

| Mode | Lean median | Lean p95 | AnTT median | AnTT p95 |
|---|---:|---:|---:|---:|
| Cold model and proof | 1,247.664 | 1,449.283 | 83.526 | 95.995 |
| Warm model, fresh proof | 775.572 | 880.843 | 80.913 | 88.788 |
| Cached lookup only | 625.935 | 679.126 | 34.695 | 41.417 |

![Wall time by verification mode](results/v0.1.0/wall.svg)

These are end-to-end costs for two particular formalizations. Lean imports a portion of Mathlib and starts two processes in the cold case. AnTT loads ten external modules and checks the project in one process. See [CPU, peak RSS and distributions](results/v0.1.0/summary.md), [all samples](results/v0.1.0/samples.csv) and [the comparison](docs/comparison.md).

## Check the evidence

| | Lean 4.37.1 | AnTT at 3237c1496 |
|---|---|---|
| Definitions | [Model](lean/STP/Model.lean) | [Model](antt/src/Model.antt) |
| Convergence and parent safety | [Proof](lean/STP/Proof.lean) | [Proof](antt/src/Proof.antt) |
| Concrete instance | [Witness](lean/STP/Witness.lean) | [Witness](tests/antt/Witness.antt) |
| False claims | [Five controls](tests/lean) | [Five controls](tests/antt) |
| Checker output | [Axiom audit](results/v0.1.0/lean.log) | [Both kernels](results/v0.1.0/antt.log) |

GitHub Actions checks Lean, the Go tools and the published report. The separate `antt/stand` commit status covers the pinned AnTT check. The reference binaries are private. [Source reproduction](docs/reproduce.md) is a separate experiment.

Based on [rattler-stp](https://github.com/glebvmx/rattler-stp/tree/d36007bd3e5a797e890fcc9c6672adee6c872787/convergence) and [Rattler](https://github.com/glebvmx/rattler). [Apache-2.0](LICENSE) · [Attribution](NOTICE)
