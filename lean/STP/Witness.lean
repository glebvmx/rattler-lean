-- SPDX-License-Identifier: Apache-2.0
module

public import STP.Proof

/-!
An inhabited instance of all the convergence assumptions. Bridge 0's
announcement reaches bridge 1 first. The second delivery carries the
old rank of bridge 1 back to bridge 0. The queues then remain empty.
-/
@[expose] public section

namespace STP.Pair

def edge (u v w : ℕ) : Prop :=
  (u = 0 ∧ v = 1 ∧ w = 1) ∨ (u = 1 ∧ v = 0 ∧ w = 1)

def labels (t v : ℕ) : ℕ :=
  if v = 1 then (if t = 0 then rank 1 0 else rank 0 1) else rank 0 0

def q (t : ℕ) := 2 - t
def mass (t : ℕ) := labels t 1
def d (v : ℕ) := if v = 1 then 1 else 0

theorem deliveries : Delivery labels mass q := by
  intro t busy
  match t with
  | 0 =>
    refine ⟨1, 0, 1, 0, 0, 1, 0, ?_⟩
    unfold Accounts
    decide
  | 1 =>
    refine ⟨0, 1, 0, 0, 0, 0, 0, ?_⟩
    unfold Accounts
    decide
  | _ + 2 =>
    unfold q at busy
    omega

theorem idle : Absorbing q := by
  intro t h
  unfold q at *
  omega

theorem monotonic : Monotone labels := by
  intro t v
  by_cases hv : v = 1
  · subst v
    cases t <;> simp [labels, rank]
  · simp [labels, hv]

theorem sources : Origins edge labels := by
  intro t v
  by_cases hv : v = 1
  · subst v
    cases t with
    | zero => exact Or.inr ⟨0, 1, Or.inl ⟨rfl, rfl, rfl⟩, le_rfl⟩
    | succ i => exact Or.inl rfl
  · exact Or.inl (by simp [labels, hv])

def outbox (t a : ℕ) := if t = 0 ∧ a = rank 0 0 then 1 else 0
def reply (t a : ℕ) := if t < 2 ∧ a = rank 1 0 then 1 else 0

theorem outward : Cable labels q outbox 0 1 1 where
  boot := by decide
  bound := by
    intro t a
    unfold q outbox
    split <;> omega
  send := by
    intro t improved
    simp [labels] at improved
  receive := by
    intro t a _ _
    change 1 ≤ a + 1
    omega

theorem backward : Cable labels q reply 1 0 1 where
  boot := by decide
  bound := by
    intro t a
    unfold q reply
    split <;> omega
  send := by
    intro t _ useful
    simp [labels, rank] at useful
  receive := by
    intro t a _ _
    exact Nat.zero_le _

theorem cables : Cables edge labels q := by
  intro u v w link
  rcases link with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
  · exact ⟨outbox, outward⟩
  · exact ⟨reply, backward⟩

theorem feasible : Closed edge d := by
  intro u v w link
  rcases link with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ <;> decide

theorem initial : ∀ v, d v ≤ labels 0 v := by
  intro v
  by_cases hv : v = 1 <;> simp [labels, rank, d, hv]

theorem settles (t : ℕ) (late : potential (mass 0) (q 0) ≤ t) :
    q t = 0 ∧ labels t 1 = 1 := by
  have single : weight (fun _ => 1) 1 = 1 := by
    unfold weight
    rw [Finset.sum_range_succ]
    simp
  have path : Walk edge id (fun _ => 1) 1 := by
    intro i hi
    have eq : i = 0 := by omega
    subst i
    exact Or.inl ⟨rfl, rfl, rfl⟩
  have tight : d (id 1) = rank 0 (weight (fun _ => 1) 1) := by rw [single]; rfl
  have result := converges edge labels mass q d id (fun _ => 1) 1 0 t
    deliveries idle monotonic sources cables feasible initial path rfl tight late
  rw [single] at result
  exact result

end STP.Pair

namespace STP.Fixtures

/-- Directed triangle with a second, more expensive edge from 0 to 2.
    The edge relation distinguishes costs. It does not track port IDs. -/
def link (u v w : ℕ) : Prop :=
  (u = 0 ∧ v = 1 ∧ w = 1) ∨ (u = 1 ∧ v = 2 ∧ w = 1) ∨
  (u = 0 ∧ v = 2 ∧ (w = 2 ∨ w = 3))

/-- Both walks attain the lower certificate d(v) = v at vertex 2. -/
theorem triangle :
    Closed link id ∧ Walk link id (fun _ => 1) 2 ∧
    Walk link (fun k => 2 * k) (fun _ => 2) 1 ∧
    weight (fun _ => 1) 2 = 2 ∧ weight (fun _ => 2) 1 = 2 := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro u v w h
    change v ≤ u + w
    unfold link at h
    omega
  · intro k hk
    change link k (k + 1) 1
    unfold link
    omega
  · intro k hk
    change link (2 * k) (2 * (k + 1)) 2
    unfold link
    omega
  · unfold weight
    rw [Finset.sum_range_succ, Finset.sum_range_succ]
    simp
  · unfold weight
    rw [Finset.sum_range_succ]
    simp

theorem parallel : link 0 2 2 ∧ link 0 2 3 ∧ rank 0 2 < rank 0 3 := by
  unfold link
  decide

theorem boundary : rank 0 4294967295 < rank 1 0 := by decide

end STP.Fixtures
