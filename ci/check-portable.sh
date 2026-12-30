#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
cd "$(dirname "$0")/.."
unset LEAN_PATH
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
bash ci/portable-lean.sh "$out"
packages=$(bash ci/packages.sh)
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
