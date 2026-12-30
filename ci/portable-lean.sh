#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Generate paired inputs only. Run Equivalence.lean against each compiled pair.
set -euo pipefail
out=${1:?usage: bash ci/portable-lean.sh /absolute/empty-directory}
[[ $out = /* && -d $out && -z $(find "$out" -mindepth 1 -print -quit) ]]
model=lean/STP/Model.lean
proof=lean/STP/Proof.lean
[[ $(grep -c '^def weight ' "$model") == 1 && $(grep -c '^theorem ' "$proof") == 8 ]]
mkdir -p "$out"/{core,matched}/STP

# Use Lean's own names and arithmetic in both arms. The sole treatment
# difference is the Mathlib import in the matched model.
sed -e 's/ℕ/Nat/g' -e '/^def weight /c\
def weight (w : Series) : Nat → Nat\
  | 0 => 0\
  | i + 1 => weight w i + w i' "$model" > "$out/matched/STP/Model.lean"
sed '/^public import Mathlib[.]/d' "$out/matched/STP/Model.lean" > "$out/core/STP/Model.lean"
sed '
  s/ℕ/Nat/g
  s/(Nat.zero_add _).le/(Nat.le_of_eq (Nat.zero_add _))/
  s/(mono i v).trans (ih absent)/Nat.le_trans (mono i v) (ih absent)/
  s/lt_of_le_of_ne/Nat.lt_of_le_of_ne/
  s/(cable.bound t _).trans_eq empty/Nat.le_trans (cable.bound t _) (Nat.le_of_eq empty)/
  s/(ih v).trans_eq same.symm/Nat.le_trans (ih v) (Nat.le_of_eq same.symm)/
  s/(feasible u v w link).trans ((Nat.add_le_add_right (ih u) w).trans offer)/Nat.le_trans (feasible u v w link) (Nat.le_trans (Nat.add_le_add_right (ih u) w) offer)/
  /unfold weight at prev ⊢/d
  s/rw \[Finset.sum_range_succ\]/rw [weight]/
  s/exact le_rfl/exact Nat.le_refl _/
  s/(mono i _).trans ih/Nat.le_trans (mono i _) ih/
  s/le_antisymm/Nat.le_antisymm/
  s/upper.trans (by/Nat.le_trans upper (by/
  s/(boot t).trans_eq start/Nat.le_trans (boot t) (Nat.le_of_eq start)/
  s/tight.symm.le.trans/Nat.le_trans (Nat.le_of_eq tight.symm)/
  s/distance n le_rfl/distance n (Nat.le_refl _)/
' "$proof" > "$out/core/STP/Proof.lean"
cp "$out/core/STP/Proof.lean" "$out/matched/STP/Proof.lean"

# Recover the original signature with the original finite sum. Import only
# one STP implementation at a time to avoid accidentally using a released proof.
{
  grep '^public import Mathlib[.]' "$model" | sed 's/^public //'
  echo 'import STP.Proof'
  echo 'namespace STP.Released'
  grep '^def weight ' "$model"
  cat <<'LEAN'
theorem weight_eq (w : Series) (n : ℕ) : STP.weight w n = weight w n := by
  induction n with
  | zero => simp [weight, STP.weight]
  | succ i ih =>
    rw [STP.weight, ih]
    unfold weight
    rw [Finset.sum_range_succ]
LEAN
  sed -n '/^theorem converges /,/ := by$/p' "$proof"
  cat <<'LEAN'
  rw [← weight_eq] at tight ⊢
  exact STP.converges edge l mass q d x w n root t steps idle mono origins cables
    feasible initial path start tight late
end STP.Released
#check STP.Released.converges
#print axioms STP.Released.weight_eq
#print axioms STP.Released.converges
LEAN
  awk '/^theorem / {print "#print axioms STP." $2}' "$proof"
} > "$out/Equivalence.lean"
