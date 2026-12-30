-- SPDX-License-Identifier: Apache-2.0
import STP.Proof

-- Sending one frame on a tie balances the queue but spends no potential.
example : (1 : ℕ) + 1 = 1 + 1 ∧ ¬ STP.Accounts 0 0 0 0 1 1 1 := by
  unfold STP.Accounts
  decide

theorem BadTie : STP.potential (STP.rank 0 0) 1 < STP.potential (STP.rank 0 0) 1 := by decide
