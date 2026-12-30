-- SPDX-License-Identifier: Apache-2.0
-- Statement adapted from glebvmx/rattler-stp, d36007bd3e5a797e890fcc9c6672adee6c872787.
module

public import Mathlib.Algebra.BigOperators.Group.Finset.Basic

/-!
The indices of a trace are successful deliveries and bridge identifiers.
All arithmetic is over natural numbers. A cable points from sender to
receiver and carries the cost of the receiving port.
-/
@[expose] public section

namespace STP

abbrev Edge := ℕ → ℕ → ℕ → Prop
abbrev Trace := ℕ → ℕ → ℕ
abbrev Series := ℕ → ℕ

def rank (root cost : ℕ) := root * 4294967296 + cost
def potential (mass queued : ℕ) := mass * 256 + queued

/-- The local rule for a successful delivery. In particular, a smaller root
    may win with a larger cost. Equal fields permit no sends. -/
def Accounts (a b x y q r sent : ℕ) : Prop :=
  0 < q ∧ sent ≤ 255 ∧ r + 1 = q + sent ∧
  (if a = x then (if b = y then sent = 0 else y < b) else x < a)

/-- Decompose both masses with one common remainder. The abstract trace
    requires this accounting witness, not a particular enumeration of bridges. -/
def Delivery (l : Trace) (mass q : Series) : Prop :=
  ∀ t, 0 < q t →
    ∃ v rest a b x y sent : ℕ,
      mass t = rest + l t v ∧ mass (t + 1) = rest + l (t + 1) v ∧
      l t v = rank a b ∧ l (t + 1) v = rank x y ∧
      b < 4294967296 ∧ y < 4294967296 ∧
      Accounts a b x y (q t) (q (t + 1)) sent

def Absorbing (q : Series) : Prop := ∀ t, q t = 0 → q (t + 1) = 0

def Monotone (l : Trace) : Prop := ∀ t u, l (t + 1) u ≤ l t u

/-- A delayed offer can be worse than the sender's current rank. -/
def Origins (edge : Edge) (l : Trace) : Prop :=
  ∀ t v, l (t + 1) v = l t v ∨
    ∃ u w, edge u v w ∧ l t u + w ≤ l (t + 1) v

/-- p t a counts the advertisements of rank a outstanding on this cable. -/
structure Cable (l : Trace) (q : Series) (p : Trace) (u v w : ℕ) : Prop where
  boot : 0 < p 0 (l 0 u)
  bound : ∀ t a, p t a ≤ q t
  send : ∀ t, l (t + 1) u < l t u → l (t + 1) u < l (t + 1) v →
    0 < p (t + 1) (l (t + 1) u)
  receive : ∀ t a, 0 < p t a → p (t + 1) a = 0 → l (t + 1) v ≤ a + w

def Cables (edge : Edge) (l : Trace) (q : Series) : Prop :=
  ∀ u v w, edge u v w → ∃ p, Cable l q p u v w

def Closed (edge : Edge) (d : Series) : Prop :=
  ∀ u v w, edge u v w → d v ≤ d u + w

def Walk (edge : Edge) (x w : Series) (n : ℕ) : Prop :=
  ∀ k, k < n → edge (x k) (x (k + 1)) (w k)

def weight (w : Series) (n : ℕ) := ∑ i ∈ Finset.range n, w i

/-- v follows a parent u selected from a retained advertisement. -/
def Parent (label : Series) (v u : ℕ) : Prop :=
  ∃ ad cost, label u ≤ ad ∧ 0 < cost ∧ label v = ad + cost

end STP
