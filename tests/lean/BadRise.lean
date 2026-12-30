-- SPDX-License-Identifier: Apache-2.0
import STP.Proof

-- A rising sender has no obligation to send. Only the old rank is queued.
def label (t v : ℕ) := if v = 0 then (if t = 0 then 0 else 1) else 3
def pending (_ a : ℕ) := if a = 0 then 1 else 0

-- The cable alone does not rule out a sender that worsens its rank.
example : STP.Cable label (fun _ => 1) pending 0 1 1 where
  boot := by decide
  bound := by
    intro t a
    by_cases ha : a = 0 <;> simp [pending, ha]
  send := by
    intro t better
    cases t <;> simp [label] at better
  receive := by
    intro t a live gone
    exact False.elim ((Nat.ne_of_gt live) gone)
example : label 0 0 < label 1 0 ∧ label 1 0 + 1 < label 1 1 := by decide

theorem BadRise : 0 < pending 1 (label 1 0) := by decide
