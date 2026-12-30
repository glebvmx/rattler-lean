# What converges in static STP?

A bridge can improve while its old advertisement is still in flight. A proof that treats every incoming message as the sender's current state misses exactly this case. Here the lower bound uses the provenance of old offers. The upper bound uses the **last copy** of a useful advertisement.

The reference is [rattler-stp v0.10.0](https://github.com/glebvmx/rattler-stp/blob/d36007bd3e5a797e890fcc9c6672adee6c872787/PROOFS.md#conditional-static-convergence). We retain its [statement](https://github.com/glebvmx/rattler-stp/blob/d36007bd3e5a797e890fcc9c6672adee6c872787/convergence/proofs/Network.antt#L72) and the local predicates. We wrote the two proof bodies separately. The existing AnTT signatures were adapted for a standalone project.

## Statement

All indices, labels, costs and counts are natural numbers. Fix a directed weighted relation $E(u,v,w)$, a trace $L_t(v)$, mass $M_t$, total queue $Q_t$, a graph function $D(v)$, a walk $x$ with weights $w$, length $n$, root candidate $r$ and observation $t$. Define

$$
 B=2^{32},\quad R(a,b)=Ba+b,\quad
 W_n=\sum_{i=0}^{n-1}w_i,\quad \Phi_t=256M_t+Q_t.
$$

Under the local conditions and certificate below, the [Lean theorem](../lean/STP/Proof.lean) and [AnTT theorem](../antt/src/Proof.antt) establish

$$
 t\ge\Phi_0\quad\Longrightarrow\quad
 Q_t=0\;\land\;L_t(x_n)=R(r,W_n).
$$

The deadline is independent of the chosen target. Use one certificate per target to conclude network-wide rank convergence. A minimum-ID root and shortest-path costs instantiate this interpretation when their certificates are supplied. The theorem does not construct those certificates. To decode equality of separate root and cost fields with `uniqueFields`, **both** costs must be below $B$, including $W_n$. For example $R(0,B)=R(1,0)$.

### Local conditions

1. **Delivery.** At every nonempty step there are a receiver, a common remainder, old fields $(a,b)$, new fields $(x,y)$ and a count $k$. The two masses equal that same remainder plus the respective receiver labels $R(a,b)$ and $R(x,y)$. Both costs fit in 32 bits. Require $0\le k\le255$ and $Q_{t+1}+1=Q_t+k$. Equal fields require $k=0$. Otherwise the new pair is lexicographically smaller.
2. **Absorbing, Monotone.** Empty queues stay empty. No label increases at any step. The abstract predicates do not require all labels to freeze when the queue empties.
3. **Origins.** Every changed label at $v$ is at least $L_t(u)+w$ for some $E(u,v,w)$. This allows a stale offer.
4. **Cables.** For each weighted edge there is a function $p(t,a)$ counting pending copies of rank $a$. Initially a copy of the sender's boot label is pending. Each count is bounded by $Q_t$. A sender that improves and then has a smaller label than the receiver has a copy of its new label pending. If a positive count of $a$ becomes zero, the receiver's resulting label is at most $a+w$.
5. **Graph certificate.** For all vertices $D(v)\le L_0(v)$ and on each edge $D(v)\le D(u)+w$. Each of the first $n$ steps follows $E(x_i,x_{i+1},w_i)$. Require $L_0(x_0)=R(r,0)$ and $D(x_n)=R(r,W_n)$. Neither equality refers to a future label. Length zero and repeated vertices are allowed.

### Why the bound works

A tie spends one queued message. An improvement spends at least 256 units of weighted mass while the queue can grow by at most 254. Induction gives either an empty queue or $t+\Phi_t\le\Phi_0$. At equality with the deadline even one pending frame is impossible.

When the current rank is missing from an edge's queue, the receiver already satisfies the edge inequality. Prove this by induction on deliveries. A newly improved sender must advertise if useful. An unchanged sender either had no copy at the previous step or just lost its last one. At rest every edge therefore satisfies the inequality. Summing over a walk bounds the final label from above. Origins preserves $D$ as a lower bound. Tightness makes the bounds coincide.

```mermaid
flowchart LR
  A[Local delivery accounting] --> B[Strict potential decrease]
  B --> C[Empty queues by the deadline]
  D[Pending copies and monotone labels] --> E[Edge inequality at rest]
  C --> E
  E --> F[Upper bound along a walk]
  G[Origins and feasible D] --> H[Lower bound for all snapshots]
  F --> I[Equal rank at certified target]
  H --> I
  J[Boot and tightness] --> I
```

## Snapshot safety

For a child $v$ and parent $u$, there exist a retained advertisement $a$ and cost $c$ with $L(u)\le a$, $c>0$ and $L(v)=a+c$. For every nonempty chain of such steps in one snapshot, $L(x_n)+n\le L(x_0)$, hence $x_n\ne x_0$. This theorem needs no convergence hypothesis. A triangle can have all ports designated at boot with no parent pointers. Enabling all those ports immediately could still create a forwarding loop.

## Correspondence and scope

| Concept | [Lean model](../lean/STP/Model.lean) | [AnTT model](../antt/src/Model.antt) |
|---|---|---|
| Vertex, delivery, cost, count | Mathlib naturals | Prim.Native.Nat with nat extension |
| Edges | Three arguments returning Prop | Three arguments returning Type 0 |
| Accounting | Accounts proposition with nested if | accounts Boolean equal to true |
| Local witnesses | Existentials, conjunction, disjunction | Dependent pairs, products, sums |
| Queue laws | Cable structure with four fields | Cable product with the same four obligations |
| Walk cost | Finset sum over range n | Recursion from zero with one addition per step |
| Label bounds | closedAtRest, along, preserved | missing, prefix, sandwich |
| Parent chain | Local induction inside transient | Quantitative hops followed by transient |

Both statements quantify over the same numeric data and require witnesses in the same places. AnTT can retain data in a dependent pair where Lean eliminates an existential into a proposition. This is a reviewed mathematical correspondence. No equivalence of the type theories or certified translation between kernels is claimed.

The intended application has a finite connected fixed topology, distinct bridges and unique IDs, positive receiving costs, at most 255 ports per bridge, representable offers, one cold start and reliable successful deliveries. Here mass can be the sum over bridges. The abstract proof only needs the local decomposition. Its edge relation cannot count distinct parallel cables of identical weight. It permits a different witness for each relation instance and does not reconstruct FIFO state or derive global accounting from code. Neither proof links all implementation steps to these hypotheses. Timers, faults, restarts, role tie-breaks, elapsed-time liveness and the forwarding tree are outside the result.
