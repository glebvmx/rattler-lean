-- SPDX-License-Identifier: Apache-2.0
import STP.Proof

-- Without the cost bound the carry collides with the next root field.
example : STP.rank 0 4294967296 = STP.rank 1 0 := by decide

theorem BadOverflow : (0 : ℕ) = 1 := by decide
