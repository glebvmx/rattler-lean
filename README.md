# Cross-Verification of Spanning Tree Protocol with Lean 4 and AnTT

[Русский](README.ru.md) · [Reference specification](https://github.com/glebvmx/rattler-stp/tree/d36007bd3e5a797e890fcc9c6672adee6c872787/convergence)

**Research in progress.** We are checking the conditional convergence bound for
static STP in two proof assistants. Proofs, independent review and benchmark
results are pending. No release has been issued.

The clock counts successful deliveries. The model excludes timers, failures and
restarts. Parent-pointer safety alone cannot guarantee loop-free forwarding.
