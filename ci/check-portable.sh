#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
cd "$(dirname "$0")/.."
unset LEAN_PATH
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
bash ci/portable-lean.sh "$out"
packages=$(bash ci/packages.sh)
test "$(git -C lean/.lake/packages/mathlib rev-parse HEAD)" = 58f6e1abecd1dd1ec62c854c5c1d0aa266502bcf
test "$(cd "$out" && lean --version | cut -d' ' -f3 | tr -d ,)" = 4.37.1
if [[ -f results/mathlib/inputs.sha256 ]]; then
  # Check the bridge and both portable pairs against the exact timed inputs.
  sed -En -e '/  Equivalence[.]lean$/p' -e 's@  (core|matched)-proof/STP/@  \1/STP/@p' \
    results/mathlib/inputs.sha256 > "$out/sources"
  test "$(wc -l < "$out/sources")" = 5
  (cd "$out" && sha256sum -c sources)
fi
for arm in core matched; do
  (
    cd "$out/$arm"
    export LEAN_PATH=$PWD
    if [[ $arm == matched ]]; then LEAN_PATH="$PWD:$packages"; fi
    lean -j1 -DwarningAsError=true -o STP/Model.olean STP/Model.lean
    lean -j1 -DwarningAsError=true -o STP/Proof.olean STP/Proof.lean
    LEAN_PATH="$PWD:$packages" lean -j1 -DwarningAsError=true ../Equivalence.lean | tee audit
    for name in Released.weight_eq Released.converges uniqueFields spend drained closedAtRest along converges transient; do
      grep -Fxq "'STP.$name' depends on axioms: [propext, Classical.choice, Quot.sound]" audit
    done
    grep -Fxq "'STP.preserved' does not depend on any axioms" audit
  )
done
