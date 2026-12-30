-- SPDX-License-Identifier: Apache-2.0
import STP.Proof

-- With zero cost the stale-advertisement inequalities permit a self-loop.
example : STP.rank 0 0 ≤ STP.rank 0 0 ∧ STP.rank 0 0 = STP.rank 0 0 + 0 := by decide

theorem BadZero : STP.rank 0 0 < STP.rank 0 0 := by decide
