# Reproduce the checks

Use Linux x86-64, Bash, Git, curl, zstd, GNU coreutils, util-linux and Go 1.24 or later. Start in a clean checkout on a trusted volume with a separate temporary directory. Keep dependencies and credentials apart. The commands below use the release source. For timings use the exact revision in [the report](../results/v0.1.0/summary.md).

The repository name is `stp-lean`. The [Go module](../go.mod) and the source and measurement revisions retain their original identities. Keep the module path when importing the tools.

## Lean

```sh
git clone https://github.com/glebvmx/stp-lean.git
cd stp-lean
git checkout --detach v0.1.0
mkdir -p .deps/lean
curl -fLSs --retry 3 -o .deps/lean.tar.zst https://github.com/leanprover/lean4/releases/download/v4.37.1/lean-4.37.1-linux.tar.zst
echo 'dd354d8f12414de3ca9c53290c70c38f4272bd6d6c9b659da24fd3438873bea1  .deps/lean.tar.zst' | sha256sum -c -
tar -xf .deps/lean.tar.zst --strip-components=1 -C .deps/lean
export PATH="$PWD/.deps/lean/bin:$PATH"
(cd lean && lake exe cache get Mathlib.Algebra.BigOperators.Group.Finset.Basic)
bash ci/guard.sh
bash ci/check-lean.sh
```

The [Lake manifest](../lean/lake-manifest.json) pins Mathlib and its dependencies. Reuse only trusted dependency caches. The script checks the four principal axiom listings, then requires five mathematically false controls to fail at their own theorem lines. A missing dependency or a crash fails the test.

## AnTT

The reference run uses preserved control A and the matching replay checker. Neither binary is shipped here. See [AnTT trusted base](https://github.com/glebvmx/rattler/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/README.md#trusted-base) for the kernel model and [the archive instructions](https://github.com/glebvmx/rattler/blob/d02b2e56673c5f1bb1422342b45fdbc02d642bc8/RECOVERY.md#restore-control-a) for the private baseline. The compact archive alone does not include the replay checker. Compare both executables with [the recorded digests](../results/v0.1.0/environment.txt) for a byte-matched run.

For a separate public source reproduction use the standalone AnTT sources in the preserved tree and a Rust installation supporting its pinned nightly, with a C compiler. This checks the same theorem with a locally built toolchain. Record the new hashes separately. It cannot establish the original binary identity.

```sh
git clone https://github.com/glebvmx/rattler.git .deps/rattler
git -C .deps/rattler checkout --detach 3237c1496bb7566637d2bacf51c67d8c984d4e56
export ANTT_LIB="$PWD/.deps/rattler/antt/lib"
(cd .deps/rattler/antt && cargo build --locked --release -p antt -p antt-core)
export PATH="$PWD/.deps/rattler/antt/target/release:$PATH"
bash ci/check-antt.sh
```

With an existing trusted installation set PATH and ANTT_LIB directly and run the last command. The script stages the library mount and positive witness in a temporary copy. It does a cache-free source check, fills an empty cache and requires both kernels to recheck named theorems with no axioms. Finally it checks each false control for the intended rejection. Only the native natural-number extension is enabled.

## Measurements

```sh
git checkout --detach 973d16f2d63d3e47f91a639ef1482fd8d09a7e39
export BENCH_CPU=11
bash ci/measure.sh "$PWD/.deps/my-run" 20
go run ./cmd/report -dir .deps/my-run
```

Choose an available CPU on your host. Use a new output path each time. Do not run a second benchmark concurrently. The [command list](../ci/bench.json), [preflight](../ci/bench-hook.sh) and [runner](../cmd/bench/main.go) are versioned. A failed series keeps its raw samples and cannot produce a valid comparison. To regenerate the published figures offline at the release revision, copy samples.jsonl into an empty directory and run the report command on that directory. The guard script also compares regenerated files byte for byte.

## Mathlib experiment

Start from the same checkout with both pinned installations from above. Put the actual Lean 4.37.1 binary directory first in `PATH` so temporary directories use the same toolchain as the project. Verify the [host record and executable hashes](../results/mathlib/environment.txt) when comparing with the reference. Set `TMPDIR` to an absolute directory on the volume you want to measure. The memory diagnostics need readable Linux `/proc` entries for your own processes.

```sh
git checkout --detach 92f07bd8d136f3649090b551474bc7b65b70419f
export BENCH_CPU=11
mkdir -p .deps/tmp
export TMPDIR="$PWD/.deps/tmp"
bash ci/guard.sh
bash ci/check-lean.sh
bash ci/check-antt.sh
flock -n .deps/series.lock bash ci/ablation.sh "$PWD/.deps/new-series"
(cd .deps/new-series && sha256sum -c SHA256SUMS)
```

The [driver](../ci/ablation.sh) checks both portable proofs, generates the [paired inputs](../ci/portable-lean.sh), times 200 processes, then [samples memory](../ci/probe-rss.sh) in 24 extra processes. Use a new directory for each run. To inspect the generated proofs independently, run `mkdir .deps/variants && bash ci/portable-lean.sh "$PWD/.deps/variants"`. The bridge is in `.deps/variants/Equivalence.lean`. To check both variants without timing, use `bash ci/check-portable.sh`.

To regenerate the [published comparison](../results/mathlib/summary.md) offline, use a checkout containing the published data. Go reads the raw measurements without invoking either proof assistant.

```sh
git switch main
report=$(mktemp -d)
cp results/mathlib/samples.jsonl "$report/"
go run ./cmd/ablation-report -dir "$report"
for f in samples.csv summary.md ablation.svg; do
  cmp "results/mathlib/$f" "$report/$f"
done
(cd results/mathlib && sha256sum -c SHA256SUMS)
```
