-- SPDX-License-Identifier: Apache-2.0
import STP.Proof

-- The last copy of rank 0 disappears before the receiver relaxes from 2.
def label (_ v : ℕ) := if v = 0 then 0 else 2
def pending (t a : ℕ) := if t = 0 ∧ a = 0 then 1 else 0

-- Monotonicity and the other three cable obligations still hold.
example : STP.Monotone label := fun _ _ => le_rfl
example : 0 < pending 0 (label 0 0) ∧ pending 1 (label 0 0) = 0 := by decide
example : ∀ t a, pending t a ≤ pending t 0 := by
  intro t a
  by_cases ht : t = 0
  · subst t
    by_cases ha : a = 0 <;> simp [pending, ha]
  · simp [pending, ht]
example : ∀ t, label (t + 1) 0 < label t 0 → label (t + 1) 0 < label (t + 1) 1 →
    0 < pending (t + 1) (label (t + 1) 0) := by
  intro t better
  simp [label] at better

theorem BadDrop : label 1 1 ≤ label 0 0 + 1 := by decide
