-- SPDX-License-Identifier: Apache-2.0
module

public import STP.Model
import Lean.Elab.Tactic.Omega

public section

namespace STP

/-- Equality of ranks recovers individual fields only when the costs fit. -/
theorem uniqueFields {r c s d : ℕ} (hc : c < 4294967296) (hd : d < 4294967296)
    (h : rank r c = rank s d) : r = s ∧ c = d := by
  unfold rank at h
  omega

/-- The receiver accounts for the entire change in the potential. -/
theorem spend {l : Trace} {mass q : Series} (steps : Delivery l mass q)
    (t : ℕ) (busy : 0 < q t) :
    potential (mass (t + 1)) (q (t + 1)) < potential (mass t) (q t) := by
  obtain ⟨v, rest, a, b, x, y, sent, before, after, old, new, hb, hy,
    _, cap, balance, election⟩ := steps t busy
  rw [before, after, old, new]
  unfold potential rank
  split at election
  · split at election <;> omega
  · omega

/-- Carry a disjunction through the whole trace. After the first empty
    queue we no longer need a bound on the mass. -/
theorem drained {l : Trace} {mass q : Series} (steps : Delivery l mass q)
    (idle : Absorbing q) (t : ℕ) (late : potential (mass 0) (q 0) ≤ t) : q t = 0 := by
  have budget (i : ℕ) :
      q i = 0 ∨ i + potential (mass i) (q i) ≤ potential (mass 0) (q 0) := by
    induction i with
    | zero => exact Or.inr (Nat.zero_add _).le
    | succ i ih =>
      by_cases empty : q i = 0
      · exact Or.inl (idle i empty)
      · have h := ih.resolve_left empty
        have h' := spend steps i (Nat.pos_of_ne_zero empty)
        exact Or.inr (by omega)
  rcases budget t with done | bound
  · exact done
  · unfold potential at bound late
    omega

/-- A sender may change its rank before an older announcement arrives.
    Absence of its current rank implies the edge inequality already holds. -/
theorem closedAtRest {edge : Edge} {l : Trace} {q : Series}
    (mono : Monotone l) (cables : Cables edge l q) (t : ℕ) (empty : q t = 0) :
    Closed edge (l t) := by
  intro u v w link
  obtain ⟨p, cable⟩ := cables u v w link
  have relaxed (i : ℕ) : p i (l i u) = 0 → l i v ≤ l i u + w := by
    induction i with
    | zero => exact fun h => False.elim ((Nat.ne_of_gt cable.boot) h)
    | succ i ih =>
      intro missing
      by_cases same : l (i + 1) u = l i u
      · rw [same] at missing ⊢
        by_cases absent : p i (l i u) = 0
        · exact (mono i v).trans (ih absent)
        · exact cable.receive i _ (Nat.pos_of_ne_zero absent) missing
      · have better := lt_of_le_of_ne (mono i u) same
        have quiet : ¬ l (i + 1) u < l (i + 1) v :=
          fun h => (Nat.ne_of_gt (cable.send i better h)) missing
        omega
  exact relaxed t (Nat.eq_zero_of_le_zero ((cable.bound t _).trans_eq empty))

/-- A feasible graph potential is a lower bound on every snapshot. -/
theorem preserved {edge : Edge} {l : Trace} {d : Series}
    (origins : Origins edge l) (feasible : Closed edge d) (initial : ∀ v, d v ≤ l 0 v)
    (t v : ℕ) : d v ≤ l t v := by
  induction t generalizing v with
  | zero => exact initial v
  | succ i ih =>
    rcases origins i v with same | ⟨u, w, link, offer⟩
    · exact (ih v).trans_eq same.symm
    · exact (feasible u v w link).trans ((Nat.add_le_add_right (ih u) w).trans offer)

/-- Upper bound along a finite walk, including repeated vertices. -/
theorem along {edge : Edge} {label x w : Series} {n : ℕ}
    (closed : Closed edge label) (path : Walk edge x w n) :
    label (x n) ≤ label (x 0) + weight w n := by
  induction n with
  | zero => simp [weight]
  | succ i ih =>
    have prev := ih (fun k hk => path k (Nat.lt_succ_of_lt hk))
    have last := closed _ _ _ (path i (Nat.lt_succ_self i))
    unfold weight at prev ⊢
    rw [Finset.sum_range_succ]
    omega

/-- Conditional static STP convergence. The witness path and the lower
    certificate refer only to the graph and the boot snapshot. -/
theorem converges (edge : Edge) (l : Trace) (mass q d x w : Series) (n root t : ℕ)
    (steps : Delivery l mass q) (idle : Absorbing q) (mono : Monotone l)
    (origins : Origins edge l) (cables : Cables edge l q)
    (feasible : Closed edge d) (initial : ∀ v, d v ≤ l 0 v)
    (path : Walk edge x w n) (start : l 0 (x 0) = rank root 0)
    (tight : d (x n) = rank root (weight w n))
    (late : potential (mass 0) (q 0) ≤ t) :
    q t = 0 ∧ l t (x n) = rank root (weight w n) := by
  have empty := drained steps idle t late
  have upper := along (closedAtRest mono cables t empty) path
  have boot (i : ℕ) : l i (x 0) ≤ l 0 (x 0) := by
    induction i with
    | zero => exact le_rfl
    | succ i ih => exact (mono i _).trans ih
  refine ⟨empty, le_antisymm ?_ ?_⟩
  · exact upper.trans (by
      have h := (boot t).trans_eq start
      unfold rank at h ⊢
      omega)
  · exact tight.symm.le.trans (preserved origins feasible initial t (x n))

/-- The claim is about one label function, even when messages are stale. -/
theorem transient (label x : Series) (n : ℕ) (positive : 0 < n)
    (parents : ∀ k, k < n → Parent label (x k) (x (k + 1))) : x n ≠ x 0 := by
  have distance (i : ℕ) (hi : i ≤ n) : label (x i) + i ≤ label (x 0) := by
    induction i with
    | zero => exact le_rfl
    | succ i ih =>
      obtain ⟨ad, cost, current, pos, via⟩ := parents i hi
      have earlier := ih (Nat.le_of_succ_le hi)
      omega
  intro cycle
  have bound := distance n le_rfl
  rw [cycle] at bound
  omega

end STP
